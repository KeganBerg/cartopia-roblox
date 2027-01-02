--!strict
-- Other players getting in and out of their cars, as you see it (client/OtherCars runs it).
--
-- The server sits a player in a car in one go: their avatar's hidden, and a new car stands round it with a
-- copy of them at the wheel. New parts take Roblox up to a third of a second to draw, so on everyone
-- else's screen they vanished and a car came out of thin air. Here:
--   in   they go on standing by the car (a copy of them as they were) while its door swings open and the
--        new one's drawn, unseen, in place of the one parked there (server/LeftCars); then they slide in
--        onto the seat and the door's shut after them;
--   out  the door opens as they press the button, a copy of them at the wheel slides out through it, and it
--        swings shut behind them on the car they leave.
-- A car driven off meanwhile is simply shown as it is.

local Players = game:GetService("Players")

local CarDoor = require(script.Parent:WaitForChild("CarDoor")) :: any
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local Reach = require(script.Parent:WaitForChild("Reach"))
local Detail = require(script.Parent:WaitForChild("Detail")) :: any

local Climb = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Climb"))

local OtherBoarding = {}

local NEAR, NEAR_LOW = 90, 45 -- studs from the camera
local DRAWN = 0.4 -- seconds a new car's given to be drawn (client/CarDoor)
local STEP = 0.3 -- and then till they sit, when its door's only just begun to open
local SIT = 0.36
local OUT = 0.32 -- and to slide out again
local WIDE = 0.65 -- how far open the door is before they go through it
local LATE = 1.4 -- a driver who hasn't come by then isn't waited for
local SHAPES = 1.2 -- nor a door whose shapes aren't in
local JUMP = 60 -- studs a second: nobody walks that fast, they've been put somewhere else
local HELD = 0.6 -- and how long what put them there has to show itself
local AJAR = 0.9 -- and the longest they sit waiting for it, getting out
local AWAY = 6 -- studs a second: driving off

type Arrival = {
	car: Model,
	t: number,
	old: Model?, -- the one that stood there
	figure: Model?,
	door: any,
	shown: boolean,
	sitAt: number,
	sitting: number?,
	climb: Climb.Figure?, -- how they get in over its side
	hid: Instance?, -- their driver, put out of sight till they sit
	late: number, -- when it's no longer waited for
}

local SINK = CFrame.new(0, -1.5, 0) -- (windows exactly on windows flicker, or aren't drawn: client/CarDrive)

local arrivals: { [Player]: Arrival } = {}
-- Someone sliding out: a copy of them at the wheel, waiting there unseen from when the door starts to open.
type Ghost = { model: Model, parts: { BasePart }, at: { CFrame }, base: CFrame, side: number, id: any, t: number, climb: Climb.Figure?, from: CFrame }

-- The car they leave, drawn by a copy of it while Roblox draws the real one anew: taken off its driver, its wheels,
-- paint and load were missing for a moment (Studio, 2027-01-02). Put up unseen as the door starts to open.
type Twin = { model: Model, parts: { BasePart }, real: { BasePart }, sunk: { [number]: boolean }, car: Model, door: any, t: number }
local twins: { [Player]: Twin } = {}

local leaving: { [Player]: { car: Model, door: any, ghost: Ghost?, twin: Twin? } } = {}
local outs: { [Player]: { ghost: Ghost, character: Model, door: any, held: number } } = {}
local stood: { [Player]: CFrame } = {} -- where each was last on foot
-- The server moves someone getting in to the car's place, and that gets here before their new car does: where they
-- were till then, and them, still to be seen standing there (they stood inside the truck: Studio, 2027-01-01).
type Jump = { from: CFrame, t: number, figure: Model?, character: Model? }
local jumps: { [Player]: Jump } = {}
-- The door of a car they're sat in, standing still: put up unseen, drawn by the time they get out.
local resting: { [Player]: { car: Model, door: any, again: number } } = {}

local function loudness(d: number): number
	return math.clamp(1 - d / 70, 0, 1) * 0.6
end

local function folder(): Instance?
	return workspace:FindFirstChild("LeftCars")
end

-- The player as they were a moment ago, standing at `at` (their root's place).
local function figure(character: Model, root: BasePart, at: CFrame): Model?
	local copy = Instance.new("Model")
	copy.Name = "GettingIn"
	for _, c in character:GetChildren() do
		if c.Name ~= "Car" and (c:IsA("BasePart") or c:IsA("Accessory") or c:IsA("Humanoid") or c:IsA("Clothing") or c:IsA("BodyColors") or c:IsA("CharacterMesh") or c:IsA("ShirtGraphic")) then
			local ok, d = pcall(function()
				return c:Clone()
			end)
			if ok and d then
				d.Parent = copy
			end
		end
	end
	local any = false
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			local was = d:GetAttribute("DriveWas")
			d.Transparency = if type(was) == "number" then was elseif d.Name == "HumanoidRootPart" then 1 else d.Transparency
			d.LocalTransparencyModifier = 0
			any = any or d.Transparency < 1
			d.CFrame = at * root.CFrame:ToObjectSpace(d.CFrame)
			pcall(function()
				d.CollisionGroup = "Rider"
			end)
			d.Anchored = true
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
		elseif d:IsA("Decal") then
			d.Transparency = 0
		elseif d:IsA("Humanoid") then
			-- (Kept: Roblox only draws clothes on a figure with one.)
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			d.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			d.BreakJointsOnDeath = false
			d.RequiresNeck = false
			d.EvaluateStateMachine = false
		elseif d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("LayerCollector") or d:IsA("Highlight") or d:IsA("ForceField") then
			d:Destroy()
		end
	end
	if not any then
		copy:Destroy()
		return nil
	end
	copy.Parent = workspace
	return copy
end

local function putAway(m: Model?)
	if m and m.Parent then
		m.Parent = nil
	end
end

local function dropRest(player: Player)
	local r = resting[player]
	resting[player] = nil
	if r and r.door and CarDoor.isUp(r.door) then
		CarDoor.shutOther(r.door, 0)
	end
end

-- The new car takes over from the old one.
local function show(a: Arrival)
	if a.shown then
		return
	end
	a.shown = true
	CarDrive.show(a.car, true)
	if a.door then
		CarDoor.rideOther(a.door, a.car)
	end
	putAway(a.old)
	a.old = nil
end

local function finish(player: Player, wait: number)
	local a = arrivals[player]
	if not a then
		return
	end
	arrivals[player] = nil
	show(a)
	if a.hid and a.hid.Parent then
		CarDrive.show(a.hid :: any, true)
	end
	putAway(a.figure)
	if a.climb then
		Climb.size(a.climb.model, 1)
	end
	if a.door then
		CarDoor.shutOther(a.door, wait)
	end
end

local function ghostOf(driver: Instance, side: number, base: CFrame, car: Model, character: Instance?): Ghost?
	local ok, copy = pcall(function()
		return driver:Clone()
	end)
	if not ok or not copy then
		return nil
	end
	copy.Name = "GettingOut"
	local g: Ghost = { model = copy :: Model, parts = {}, at = {}, base = base, side = side, id = car:GetAttribute("Model"), t = 0, climb = nil, from = CFrame.identity }
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			table.insert(g.parts, d)
			table.insert(g.at, base:ToObjectSpace(d.CFrame))
		end
	end
	g.climb = Climb.figure(copy, car:GetAttribute("Model"), car:GetScale(), character)
	if g.climb then
		g.from = base:ToObjectSpace(Climb.base(g.climb))
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("WeldConstraint") or d:IsA("JointInstance") or d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	CarDrive.show(copy, false)
	copy.Parent = workspace
	return g
end

-- (The door's side is +X in the car's own frame, which `base` is: client/CarDrive's faces the other way.)
-- Puts someone sliding out where they are `share` of the way.
local function slide(g: Ghost, share: number)
	if g.climb then
		Climb.move(g.climb, g.base * g.from, 1 - share, Climb.OFF)
		return
	end
	local from = CarDoor.way(share * share, share, g.id, g.side)
	local cfs = table.create(#g.at)
	for i, at in g.at do
		cfs[i] = g.base * from * at
	end
	workspace:BulkMoveTo(g.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- They're out: seen as themselves again.
local function endOut(player: Player)
	local o = outs[player]
	if o then
		outs[player] = nil
		putAway(o.ghost.model)
		if o.character.Parent then
			CarDrive.show(o.character, true)
		end
	end
end


local function twinOf(car: Model): Twin?
	local real: { BasePart } = {}
	local driver = car:FindFirstChild("Driver")
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") and not (driver and d:IsDescendantOf(driver)) then
			table.insert(real, d)
			d:SetAttribute("Twin", #real)
		end
	end
	local ok, copy = pcall(function()
		return car:Clone()
	end)
	for _, p in real do
		p:SetAttribute("Twin", nil)
	end
	if not ok or not copy then
		return nil
	end
	copy.Name = "LeavingCar"
	local w: Twin = { model = copy, parts = table.create(#real), real = {}, sunk = {}, car = car, door = nil, t = 0 }
	local rig = copy:FindFirstChild("Driver")
	if rig then
		rig:Destroy()
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			local n = d:GetAttribute("Twin")
			d.Anchored = true
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			if type(n) == "number" then
				table.insert(w.parts, d)
				table.insert(w.real, real[n])
				w.sunk[#w.parts] = d.Transparency > 0.05
			end
		end
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("WeldConstraint") or d:IsA("JointInstance") or d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("Light") or d:IsA("LayerCollector") or d:IsA("Highlight") then
			d:Destroy()
		end
	end
	CarDrive.show(copy, false)
	copy.Parent = workspace
	return w
end

-- Puts the copy where the car is (its windows down inside its doors, while it isn't the one to be seen).
local function over(w: Twin, seen: boolean)
	local cfs = table.create(#w.parts)
	for i, p in w.real do
		cfs[i] = (if w.sunk[i] and not seen then SINK else CFrame.identity) * p.CFrame
	end
	workspace:BulkMoveTo(w.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- The real car's drawn: it's the one to be seen again, its windows back up in it.
local function untwin(player: Player)
	local w = twins[player]
	twins[player] = nil
	if not w then
		return
	end
	local ref = nil
	for i in w.parts do
		ref = ref or (if w.sunk[i] then nil else i)
	end
	if w.car.Parent and ref then
		local was, now = w.parts[ref].CFrame, w.real[ref].CFrame
		for i in w.sunk do
			if w.sunk[i] and w.real[i].Parent then
				w.real[i].CFrame = now * was:ToObjectSpace(w.parts[i].CFrame)
			end
		end
		CarDrive.show(w.car, true)
		if w.door then
			CarDoor.rideOther(w.door, w.car)
		end
	end
	putAway(w.model)
end

local function dropLeaving(player: Player)
	local l = leaving[player]
	leaving[player] = nil
	if l and l.ghost then
		putAway(l.ghost.model)
	end
	if l and l.twin then
		putAway(l.twin.model)
	end
end

-- The car they left, if that's where `at` is.
local function carOf(player: Player, at: Vector3): Model?
	local f = folder()
	for _, m in if f then f:GetChildren() else {} do
		if m:IsA("Model") and m:GetAttribute("Owner") == player.UserId then
			local off = m:GetPivot().Position - at
			if Vector3.new(off.X, 0, off.Z).Magnitude < 2 and math.abs(off.Y) < 8 then
				return m
			end
		end
	end
	return nil
end

-- They've been put somewhere else: no longer held where they were (`back`: to be seen again where they are).
local function land(player: Player, back: boolean): Jump?
	local j = jumps[player]
	jumps[player] = nil
	if j and back then
		putAway(j.figure)
		if j.character and j.character.Parent then
			CarDrive.show(j.character, true)
		end
	end
	return j
end

-- Another player on foot (called each frame): where they stand.
function OtherBoarding.foot(player: Player, root: BasePart, dt: number)
	if arrivals[player] then
		finish(player, 0)
	end
	local w = twins[player]
	if w then
		w.t += dt
		if w.t > DRAWN or not w.car.Parent then
			untwin(player)
		end
	end
	local o = outs[player]
	local was, here = stood[player], root.CFrame
	stood[player] = here
	local j = jumps[player]
	if was and not o then
		local far = (here.Position - was.Position).Magnitude
		if far > 0.6 and far > JUMP * dt then
			if not j or (not j.character and j.t > 0.1) then
				-- (More than a frame or two since: another move.)
				j = { from = was, t = 0, figure = nil, character = nil }
				jumps[player] = j
			end
		end
	end
	if j then
		j.t += dt
		local old = carOf(player, here.Position)
		if old and not o and not j.character and root.Parent then
			-- (Put in the car they left here: the new one's on its way.)
			j.character = root.Parent :: Model
			j.figure = figure(j.character :: Model, root, j.from)
		end
		if j.character and (j.character.Parent == nil or j.t > HELD or o) then
			land(player, true)
		elseif j.t > HELD or o then
			jumps[player] = nil
		elseif j.character then
			CarDrive.show(j.character, false)
		end
	end
	if o then
		local g = o.ghost
		-- (Out as soon as they'd stopped: its door wasn't up, and has only begun to open. Not through it.)
		if g.t == 0 and o.door and o.held < AJAR and CarDoor.isUp(o.door) and o.door.swing.at < WIDE then
			o.held += dt
		else
			g.t += dt
		end
		local out = if g.climb then Climb.OUT else OUT
		if g.t >= out or root.Parent ~= o.character then
			endOut(player)
		else
			-- (Themselves unseen till then, again each frame: more of them may have come.)
			CarDrive.show(o.character, false)
			slide(g, g.t / out)
		end
	end
end

-- They're in a car that wasn't here before, `d` studs from the camera (`here`: where they'll sit).
function OtherBoarding.arrive(player: Player, character: Model, root: BasePart, car: Model, d: number, here: CFrame)
	finish(player, 0)
	endOut(player)
	dropRest(player)
	untwin(player)
	local at = stood[player]
	stood[player] = nil
	local j = land(player, false)
	if j and at and j.t < HELD and (at.Position - here.Position).Magnitude < 3 then
		at = j.from
	end
	if j then
		putAway(j.figure)
		if j.character then
			CarDrive.show(j.character, true) -- (The server's hidden them by now: this only lets go.)
		end
	end
	if car:GetAttribute("Door") ~= "in" or not at or d > (if Detail.low() then NEAR_LOW else NEAR) or (at.Position - here.Position).Magnitude > 30 then
		return
	end
	local f = folder()
	local old: Model? = nil
	for _, m in if f then f:GetChildren() else {} do
		if m:IsA("Model") and m:GetAttribute("Owner") == player.UserId and (m:GetPivot().Position - car:GetPivot().Position).Magnitude < 4 then
			old = m
		end
	end
	local a: Arrival = {
		car = car, t = 0, old = old, figure = figure(character, root, at), door = nil, shown = false,
		sitAt = if old then DRAWN else DRAWN + STEP, sitting = nil, hid = nil, climb = nil, late = LATE,
	}
	arrivals[player] = a
	CarDrive.show(car, false)
	-- (With no car there before, the new one's own is put up, to open as soon as it's shown.)
	a.door = CarDoor.other(old or car, car:GetAttribute("Model"), loudness(d), old == nil)
	-- (Their hand on its handle as it opens, a moment before.)
	if a.door and a.figure then
		Reach.figure(a.figure, function()
			local at, swung = CarDoor.handle(a.door)
			return if at and swung < 0.5 then at else nil
		end, os.clock() + (if old then 0 else DRAWN - 0.25))
	end
end

-- The new car's door, whose shapes had only to come: opened once they're in and drawn. Not waited for past SHAPES.
local function late(a: Arrival, d: number)
	local id = a.car:GetAttribute("Model")
	a.door = CarDoor.other(a.car, id, loudness(d))
	if a.door then
		a.sitAt, a.late = a.t + DRAWN + STEP, a.t + LATE
	elseif CarDoor.has(id) and not CarDoor.ready(id) and a.t < SHAPES then
		a.sitAt = math.huge
	else
		a.sitAt = a.t
	end
end

-- Sat in it, standing still, near by: its door's put up, unseen (as client/CarDoor.near does your own).
local function rest(player: Player, car: Model, d: number, speed: number, dt: number)
	local r = resting[player]
	if r and (r.car ~= car or speed > AWAY or d > NEAR_LOW) then
		dropRest(player)
		return
	end
	if speed > 1 or d > NEAR_LOW or leaving[player] or (r and r.door) or not CarDoor.has(car:GetAttribute("Model")) then
		return
	end
	if not r then
		r = { car = car, door = nil, again = 1 } -- (Once the one they got in by has shut.)
		resting[player] = r
	end
	local wait = r :: any
	wait.again -= dt
	if wait.again <= 0 and CarDoor.others() < 2 then
		wait.again = 1
		wait.door = CarDoor.other(car, car:GetAttribute("Model"), 0, true)
	end
end

local function lower(car: Model)
	local parts: { BasePart }, cfs: { CFrame } = {}, {}
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency > 0.05 and d.Transparency < 1 then
			table.insert(parts, d)
			table.insert(cfs, SINK * d.CFrame)
		end
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Whether they're getting into a car that isn't to be seen yet (its body has to be placed each frame till then).
function OtherBoarding.coming(player: Player): boolean
	local a = arrivals[player]
	return a ~= nil and not a.shown
end

-- Each frame while they drive: after client/OtherCars has placed the car (`loose`: its body's placed by it,
-- so whoever's in it can be moved too).
function OtherBoarding.step(player: Player, car: Model, root: BasePart, dt: number, d: number, speed: number, loose: boolean, here: CFrame)
	-- Getting out: their screen has told the server so.
	local l = leaving[player]
	if car:GetAttribute("Door") == "out" then
		if not l and speed < AWAY and d < (if Detail.low() then NEAR_LOW else NEAR) then
			local r = resting[player]
			resting[player] = nil
			local door = if r and r.car == car and r.door and CarDoor.isUp(r.door) then r.door else nil
			if door then
				door.loud = loudness(d)
				CarDoor.openOther(door)
			else
				door = CarDoor.other(car, car:GetAttribute("Model"), loudness(d))
			end
			local driver = car:FindFirstChild("Driver")
			-- (Its door or dome isn't there to open, its shapes not in yet or enough of them up: they're just
			-- seen standing by it, not coming out through it.)
			if not door and CarDoor.has(car:GetAttribute("Model")) then
				driver = nil
			end
			leaving[player] = {
				car = car, door = door, twin = twinOf(car),
				ghost = if driver and not arrivals[player] then ghostOf(driver, if door then door.entry.side else 1, here * CFrame.Angles(0, math.pi, 0), car, root.Parent) else nil,
			}
		elseif l and l.car == car and l.twin then
			over(l.twin, false)
		end
		if l and l.car == car and l.ghost then
			-- (It rides along with them, till they've gone from the seat.)
			local g = l.ghost
			g.base = here * CFrame.Angles(0, math.pi, 0)
			slide(g, 0)
			if not car:FindFirstChild("Driver") then
				CarDrive.show(g.model, true)
			end
		end
	elseif l and l.car == car then
		-- (They stayed in after all.)
		if l.door then
			CarDoor.shutOther(l.door, 0)
		end
		dropLeaving(player)
	end
	local a = arrivals[player]
	if not a then
		rest(player, car, d, speed, dt)
		return
	end
	if a.car ~= car or speed > AWAY then
		finish(player, 0)
		return
	end
	a.t += dt
	local driver = car:FindFirstChild("Driver")
	if not a.shown then
		if a.t < DRAWN then
			-- (Again each frame: more of it may have come.)
			CarDrive.show(car, false)
			if loose and a.old then
				-- Its windows wait down inside its doors: glass hides the glass behind it however faint it is, and
				-- the parked car's windows were gone till the new one was shown (Studio, 2027-01-02). Every frame
				-- puts them back up first (client/OtherCars).
				lower(car)
			end
		else
			show(a)
			if a.door then
				CarDoor.openOther(a.door)
			else
				-- (Its door's shapes have only just come: they wait for it to be drawn.)
				late(a, d)
			end
		end
	end
	if a.shown and not a.door and not a.sitting and a.sitAt > a.t then
		late(a, d)
	end
	if a.sitting then
		a.sitting = math.min(1, a.sitting + dt / (if a.climb then Climb.IN else SIT))
		local rest = (1 - a.sitting) ^ 2
		if driver and loose and a.climb and rest > 0 then
			Climb.move(a.climb, Climb.base(a.climb), a.sitting)
		elseif driver and loose and rest > 0 then
			local base = here * CFrame.Angles(0, math.pi, 0)
			local from = CarDoor.way(rest, a.sitting, a.car:GetAttribute("Model"), if a.door then a.door.entry.side else 1)
			local parts: { BasePart }, cfs: { CFrame } = {}, {}
			for _, p in driver:GetDescendants() do
				if p:IsA("BasePart") then
					table.insert(parts, p)
					table.insert(cfs, base * from * base:ToObjectSpace(p.CFrame))
				end
			end
			workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
		if a.sitting >= 1 then
			finish(player, 0)
		end
		return
	end
	-- (Not through a door that's still opening.)
	local ajar = a.door ~= nil and CarDoor.isUp(a.door) and a.door.swing.at < WIDE
	if a.t < a.sitAt or ((not driver or ajar) and a.t < a.late) then
		if driver then
			CarDrive.show(driver :: any, false)
			a.hid = driver
		end
		return
	end
	if not driver then
		finish(player, 0.2)
		return
	end
	CarDrive.show(driver :: any, true)
	a.hid = nil
	putAway(a.figure)
	a.figure = nil
	if not a.door and CarDoor.lid(car:GetAttribute("Model")) then
		-- (Not through the glass: its dome never came.)
		finish(player, 0)
		return
	end
	a.sitting = 0
	a.climb = Climb.figure(driver, car:GetAttribute("Model"), car:GetScale(), root.Parent)
end

-- A car somebody's left: put away if it's your own (your screen has its own copy of it: client/GetIn),
-- solid if it isn't, its door swinging shut behind them.
local function came(car: Instance)
	if not car:IsA("Model") then
		return
	end
	local owner = car:GetAttribute("Owner")
	local me = Players.LocalPlayer
	if CarDrive.mine(car) or (me and owner == me.UserId) then
		-- (Not while Roblox is still putting it in its place, which it warns of.)
		task.defer(function()
			car:Destroy()
		end)
		return
	end
	local hit = car:WaitForChild("Hit", 5)
	if hit and hit:IsA("BasePart") then
		hit.CanCollide, hit.CanQuery = true, true
	end
end

-- They're out of the car they drove (`car`), or gone.
function OtherBoarding.left(player: Player, car: Model)
	finish(player, 0)
	dropRest(player)
	local l = leaving[player]
	leaving[player] = nil
	if l and l.door then
		CarDoor.shutOther(l.door, 0.5)
	end
	if l and l.twin then
		local w = l.twin
		if l.car == car and car.Parent == folder() and car.Parent then
			over(w, true)
			w.door = l.door
			if l.door then
				CarDoor.rideOther(l.door, w.model)
			end
			CarDrive.show(w.model, true)
			CarDrive.show(car, false)
			for i, p in w.real do
				if w.sunk[i] then
					p.CFrame = SINK * p.CFrame
				end
			end
			twins[player] = w
		else
			putAway(w.model)
		end
	end
	if l and l.ghost then
		local character = player.Character
		if l.car == car and character and character.Parent then
			CarDrive.show(l.ghost.model, true)
			CarDrive.show(character, false)
			outs[player] = { ghost = l.ghost, character = character, door = l.door, held = 0 }
		else
			putAway(l.ghost.model)
		end
	end
	-- (Met just now, or there's no door up: ready for when they get back in.)
	if car.Parent then
		pcall(CarDoor.ready, car:GetAttribute("Model"))
	end
end

function OtherBoarding.forget(player: Player)
	finish(player, 0)
	endOut(player)
	untwin(player)
	dropLeaving(player)
	dropRest(player)
	land(player, true)
	stood[player] = nil
end

OtherBoarding._came = came
-- How far open the door is of the car they're getting in (tools/emulate/boarding.luau).
function OtherBoarding._ajar(player: Player): number?
	local a = arrivals[player]
	return if a and a.door then a.door.swing.at else nil
end

function OtherBoarding.start()
	task.spawn(function()
		local f = workspace:WaitForChild("LeftCars", 1e6)
		if f then
			f.ChildAdded:Connect(came)
			for _, c in f:GetChildren() do
				task.spawn(came, c)
			end
		end
	end)
end

return OtherBoarding
