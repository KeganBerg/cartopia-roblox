--!strict
-- The Keeper's Pipes on this player's screen (shared/GusPipes has the layout and pieces,
-- shared/SideQuests the secret Side Quest "gus", server/SideQuests moves it on and pays it).
-- client/Sewer calls update() from its build tick while the player is under Meridian, and leave()
-- when they come up:
--
--   the vent's rusted grille in the maze's far south corner (press E to pry it open; it stays open
--   for this visit, and for good once the quest is found);
--   the pipes and Gus's home near the player (built as you walk, taken down behind you, the same
--   way client/Sewer builds the maze's cells);
--   the three valve wheels, each painted its own colour (E shuts one: server/GusPipes judges the
--   pressure run, Gus's chalkboard order against the clock; they spin shut, and spin open again on
--   a surge), their relief pipes steaming till they're shut, the pressure's countdown in the hint
--   line, the steam jets in the mains (puffing in turn: step in one and you're scalded back to the
--   pump room), the scalding steam in the burst main that stands between the pump room and Gus's
--   door till the run's done, the draft out of the duct, Gus's chest (its lid lifts once the prize
--   is paid) and his truck, the Gusher, in its bay: the exact car the quest gives.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ModelShelf = require(script.Parent.ModelShelf)
local Layout = require(Shared:WaitForChild("GusPipes")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any

local GusClient = {}

local QUEST = "gus"
local REACH = 70 -- studs past a segment's own radius that it's built at
local DROP = 24 -- and taken down this much further out (no build/take-down flicker at the edge)
local BUILD_PER_TICK = 2 -- segments built a tick at most (each is a few hundred pieces)
local HALF_PI = math.pi / 2
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local NUMERALS = { "I", "II", "III" }

type Valve = { parts: { BasePart }, offsets: { CFrame }, hub: CFrame, spin: number, turning: number, dir: number, prompt: ProximityPrompt? }
type Built = { folder: Folder, valve: number?, jets: { [number]: { ParticleEmitter } }, steam: { ParticleEmitter }, relief: { [number]: { ParticleEmitter } }, lights: { Light }, blockers: { BasePart }, lid: { BasePart }, lidHome: { CFrame }, lidHinge: CFrame?, truck: Model? }

local built: { [string]: Built } = {}
local valves: { [number]: Valve } = {}
local vent: { model: Model, leaf: { BasePart }, home: { CFrame }, hinge: CFrame, open: boolean, prompt: ProximityPrompt? }? = nil
local ventOpened = false -- pried open this visit
local step = 0
local lidOpen = 0 -- 0..1, the chest's lid
local root: Folder? = nil
local SC: any = nil -- client/Sewer's exports (make, part, prompt, say)
local remote: RemoteEvent? = nil -- server/GusPipes

-- The "gus" quest's step: 0 not found, 2 found (at the chalkboard), 3 the pressure run (server/
-- GusPipes), 4 the run done (Gus's door), 5 at the chest, 99 done.
local RUN = 3
local function readStep(): number
	local raw = Players.LocalPlayer:GetAttribute("SideQuests")
	local p = Quests.decode(if type(raw) == "string" then raw else nil)
	return p[QUEST] or 0
end
-- Which mains are shut: all once the run's done, else the run's so far (GusShut: "3,2").
local function shutSet(s: number): { [number]: boolean }
	local out = {}
	if s > RUN then
		for k = 1, #Layout.VALVES do
			out[k] = true
		end
		return out
	end
	local raw = Players.LocalPlayer:GetAttribute("GusShut")
	if s == RUN and type(raw) == "string" then
		for n in string.gmatch(raw, "%d+") do
			out[tonumber(n) :: number] = true
		end
	end
	return out
end
GusClient.shutSet = shutSet
local shutNow: { [number]: boolean } = {}

-- ---- The vent's grille ---------------------------------------------------------------------------

-- The rusted louvred grille filling the vent's opening (6 by 7), hinged at its left side so it
-- swings out into the maze when pried open, a pry bar dropped at its foot.
local function buildVent(parent: Instance)
	local W, H = Layout.DUCT_W, Layout.DUCT_H
	local m = Instance.new("Model")
	m.Name = "Vent"
	-- In the frame: l = -1 is the maze side of the end wall; the grille stands 0.3 in from it.
	local function cf(a: number, y: number, l: number): CFrame
		local w = Layout.world(a, y, l)
		local w2 = Layout.world(a, y, l + 1)
		return CFrame.lookAt(Vector3.new(w.x, w.y, w.z), Vector3.new(w2.x, w2.y, w2.z))
	end
	local base = cf(0, 0, -0.7)
	local leaf: { BasePart } = {}
	local function piece(name: string, size: Vector3, at: CFrame, colour: string, mat: string): BasePart
		local p = SC.part(m, name, size, at, colour, mat)
		table.insert(leaf, p)
		return p
	end
	local gw, gh = W - 0.2, H - 0.2
	-- (A CFrame.lookAt frame's +x is the frame's -a: frames are mirrored, so a = -x here.)
	local frameCol, slatCol = "#4a3a2c", "#5d4130"
	piece("GrilleFrame", Vector3.new(gw, 0.35, 0.3), base * CFrame.new(0, gh - 0.075, 0), frameCol, "CorrodedMetal")
	piece("GrilleFrame", Vector3.new(gw, 0.35, 0.3), base * CFrame.new(0, 0.275, 0), frameCol, "CorrodedMetal")
	for _, e in { -1, 1 } do
		piece("GrilleFrame", Vector3.new(0.35, gh - 0.3, 0.3), base * CFrame.new(e * (gw / 2 - 0.175), gh / 2 + 0.1, 0), frameCol, "CorrodedMetal")
	end
	for k = 0, 11 do
		local y = 0.75 + k * 0.5
		local s = piece("Louvre", Vector3.new(gw - 0.6, 0.38, 0.06), base * CFrame.new(0, y, 0) * CFrame.Angles(0.7, 0, 0), if k % 3 == 1 then "#6b4a30" else slatCol, "CorrodedMetal")
		s.CanCollide = false
	end
	piece("GrilleBar", Vector3.new(0.22, gh - 0.6, 0.16), base * CFrame.new(0, gh / 2 + 0.1, -0.12), frameCol, "CorrodedMetal")
	for _, e in { -1, 1 } do
		for _, y in { 0.6, gh - 0.4 } do
			piece("Bolt", Vector3.new(0.24, 0.24, 0.24), base * CFrame.new(e * (gw / 2 - 0.17), y, -0.17), "#8a6a3a", "Metal").Shape = Enum.PartType.Ball
		end
	end
	-- (A solid, see-through panel keeps players out while it's shut.)
	local stop = SC.part(m, "GrilleStop", Vector3.new(gw, gh, 0.4), base * CFrame.new(0, gh / 2 + 0.1, 0), "#000000", "SmoothPlastic", nil, true)
	stop.Transparency = 1
	table.insert(leaf, stop)
	-- The pry bar at its foot, a few flakes of rust.
	local bar = SC.part(m, "PryBar", Vector3.new(0.18, 0.18, 3.4), cf(1.6, 0.1, -2.4) * CFrame.Angles(0, 0.5, 0), "#2f3436", "Metal")
	SC.part(m, "PryClaw", Vector3.new(0.18, 0.5, 0.18), bar.CFrame * CFrame.new(0, 0.2, -1.7) * CFrame.Angles(0.5, 0, 0), "#2f3436", "Metal")
	for k = 0, 3 do
		SC.part(m, "Flake", Vector3.new(0.3, 0.04, 0.24), cf(-1.2 + k * 0.9, 0.02, -1.4 - (k % 2) * 0.5) * CFrame.Angles(0, k, 0), "#7a4a2a", "CorrodedMetal")
	end
	m.Parent = parent
	-- The hinge: the grille's left edge (seen from the maze), at its middle height.
	local hinge = base * CFrame.new(gw / 2, 0, 0)
	local home: { CFrame } = {}
	for _, p in leaf do
		table.insert(home, hinge:ToObjectSpace(p.CFrame))
	end
	local v = { model = m, leaf = leaf, home = home, hinge = hinge, open = false, prompt = nil :: ProximityPrompt? }
	local function swing(t: number)
		local turn = hinge * CFrame.Angles(0, -t * 1.75, 0)
		for k, p in leaf do
			p.CFrame = turn * home[k]
		end
	end
	local function setOpen(open: boolean, animate: boolean)
		v.open = open
		stop.CanCollide = not open
		if v.prompt then
			v.prompt.Enabled = not open
		end
		if not animate then
			swing(if open then 1 else 0)
			return
		end
		local t = Instance.new("NumberValue")
		t.Value = 0
		t.Changed:Connect(function(x)
			swing(x)
		end)
		local tw = TweenService:Create(t, TweenInfo.new(0.9, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = 1 })
		tw.Completed:Connect(function()
			t:Destroy()
		end)
		tw:Play()
	end
	v.prompt = SC.prompt(stop, "Pry open", "Vent", function()
		if v.open then
			return
		end
		ventOpened = true
		Sfx.play("arcade-wrench", { volume = 0.6 })
		task.delay(0.25, function()
			Sfx.play("rescue-clunk", { volume = 0.5, speed = 0.8 })
		end)
		setOpen(true, true)
	end)
	setOpen(ventOpened or step >= 2, false)
	;(v :: any).setOpen = setOpen
	vent = v
end

-- ---- Segments -----------------------------------------------------------------------------------

-- A steam jet's blast: a tight column straight down out of the crown to the walkway, and the
-- wisps that leak out of the split just before it goes (client: on and off in turn).
local function jetSteam(parent: BasePart): { ParticleEmitter }
	local blast = Instance.new("ParticleEmitter")
	blast.Name = "JetBlast"
	blast.Texture = SMOKE
	blast.Rotation = NumberRange.new(0, 360)
	blast.RotSpeed = NumberRange.new(-60, 60)
	blast.Rate = 60
	blast.Lifetime = NumberRange.new(0.35, 0.55)
	blast.Speed = NumberRange.new(16, 22)
	blast.SpreadAngle = Vector2.new(10, 10)
	blast.Drag = 1.5
	blast.EmissionDirection = Enum.NormalId.Bottom
	blast.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(0.6, 3.4), NumberSequenceKeypoint.new(1, 5.2) })
	blast.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.6, 0.55), NumberSequenceKeypoint.new(1, 1) })
	blast.Color = ColorSequence.new(Color3.fromHex("#f4f1ea"))
	blast.LightEmission = 0.2
	blast.LightInfluence = 0.6
	blast.Enabled = false
	blast.Parent = parent
	local wisp = Instance.new("ParticleEmitter")
	wisp.Name = "JetWisp"
	wisp.Texture = SMOKE
	wisp.Rotation = NumberRange.new(0, 360)
	wisp.Rate = 10
	wisp.Lifetime = NumberRange.new(0.6, 0.9)
	wisp.Speed = NumberRange.new(1.5, 3)
	wisp.SpreadAngle = Vector2.new(25, 25)
	wisp.EmissionDirection = Enum.NormalId.Bottom
	wisp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1.6) })
	wisp.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
	wisp.Color = ColorSequence.new(Color3.fromHex("#f4f1ea"))
	wisp.LightInfluence = 0.6
	wisp.Enabled = false
	wisp.Parent = parent
	return { blast, wisp }
end

-- Steam out of a part's middle, down out of the burst main's crown (big) or a relief pipe (small).
local function steam(parent: BasePart, big: boolean): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Steam"
	e.Texture = SMOKE
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-40, 40)
	e.Rate = if big then 46 else 6
	e.Lifetime = if big then NumberRange.new(0.9, 1.5) else NumberRange.new(0.8, 1.2)
	e.Speed = if big then NumberRange.new(9, 15) else NumberRange.new(2, 3.5)
	e.SpreadAngle = if big then Vector2.new(30, 30) else Vector2.new(12, 12)
	e.Acceleration = Vector3.new(0, if big then 2 else 2.5, 0)
	e.Drag = if big then 2.2 else 1.4
	e.EmissionDirection = if big then Enum.NormalId.Bottom else Enum.NormalId.Front
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, if big then 1.4 else 0.5), NumberSequenceKeypoint.new(1, if big then 7 else 2.4) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.5, 0.7), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.fromHex("#f4f1ea"))
	e.LightEmission = 0.15
	e.LightInfluence = 0.6
	e.Parent = parent
	return e
end

-- The duct's draft: a few motes of dust drifting out toward the maze.
local function draft(parent: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Draft"
	e.Texture = SPARK
	e.Rate = 5
	e.Lifetime = NumberRange.new(3, 5)
	e.Speed = NumberRange.new(1.2, 2.2)
	e.SpreadAngle = Vector2.new(15, 15)
	e.EmissionDirection = Enum.NormalId.Front
	e.Size = NumberSequence.new(0.12)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.55), NumberSequenceKeypoint.new(0.8, 0.6), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.fromHex("#e8dcc0"))
	e.LightEmission = 0.3
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Parent = parent
end

local function showSteam(b: Built)
	local open = step > RUN
	for _, e in b.steam do
		e.Enabled = not open
	end
	for _, l in b.lights do
		l.Enabled = not open
	end
	for _, p in b.blockers do
		p.CanCollide = not open
		p.CanQuery = false
	end
	for k, list in b.relief do
		for _, e in list do
			e.Enabled = not shutNow[k]
		end
	end
end

local function buildSegment(seg: any): Built
	local f = Instance.new("Folder")
	f.Name = "Gus_" .. seg.id
	local b: Built = { folder = f, jets = {}, steam = {}, relief = {}, lights = {}, blockers = {}, lid = {}, lidHome = {} }
	local wheel: { BasePart } = {}
	local hubAt: CFrame? = nil
	local hubPart: BasePart? = nil
	local valveK = table.find(Layout.VALVES, seg.id)
	for _, piece in seg.pieces do
		local part = SC.make(piece, f)
		if piece.steam == "burst" then
			part.CanQuery = false
			table.insert(b.steam, steam(part, true))
		elseif piece.steam == "relief" then
			part.CanQuery = false
			local list = b.relief[piece.valve] or {}
			table.insert(list, steam(part, false))
			b.relief[piece.valve] = list
		elseif piece.steam == "jet" then
			part.CanQuery = false
			b.jets[piece.jet] = jetSteam(part)
		elseif piece.steam == "glow" then
			part.CanQuery = false
			local l = part:FindFirstChildOfClass("PointLight")
			if l then
				table.insert(b.lights, l)
			end
		end
		if piece.blocker then
			table.insert(b.blockers, part)
		end
		if piece.fx == "draft" then
			part.CanQuery = false
			draft(part)
		end
		if piece.lid then
			table.insert(b.lid, part)
		end
		if valveK and string.sub(piece.n, 1, 5) == "Wheel" then
			table.insert(wheel, part)
			if piece.n == "WheelHub" then
				hubAt = part.CFrame
				hubPart = part
			end
		end
	end
	-- The valve's wheel turns round its hub's axis (the hub cylinder's own x).
	if valveK and hubAt then
		local hub = hubAt * CFrame.Angles(0, -HALF_PI, 0)
		local offsets = {}
		for _, p in wheel do
			table.insert(offsets, hub:ToObjectSpace(p.CFrame))
		end
		local v: Valve = { parts = wheel, offsets = offsets, hub = hub, spin = 0, turning = 0, dir = 1, prompt = nil }
		local k = valveK
		if hubPart then
			v.prompt = SC.prompt(hubPart, "Shut", `Main {NUMERALS[k]}`, function()
				if remote and step == RUN and not shutNow[k] then
					remote:FireServer("turn", k)
				end
			end)
			;(v.prompt :: ProximityPrompt).Enabled = step == RUN and not shutNow[k]
		end
		valves[valveK] = v
		b.valve = valveK
	end
	-- The chest's lid: hinged along its back top edge.
	if #b.lid > 0 then
		local body = f:FindFirstChild("ChestBody") :: BasePart?
		local lid = b.lid[1]
		if body then
			local back = (body.CFrame.LookVector * -1) -- (+l: the wall behind it)
			local top = body.CFrame.Position + Vector3.new(0, body.Size.Y / 2, 0) + back * (body.Size.Z / 2)
			b.lidHinge = CFrame.fromMatrix(top, lid.CFrame.RightVector, Vector3.yAxis)
			for _, p in b.lid do
				table.insert(b.lidHome, (b.lidHinge :: CFrame):ToObjectSpace(p.CFrame))
			end
		end
	end
	-- Gus's truck in its bay: the quest's own car, so you see exactly what you win.
	if seg.id == "home" then
		task.spawn(function()
			local quest = Quests.byId[QUEST]
			local carId = quest and quest.prize and quest.prize.car or "gusher"
			local lib = ReplicatedStorage:WaitForChild("ModelLibrary", 120)
			local cars = lib and lib:WaitForChild("Cars", 60)
			if cars then
				ModelShelf.want("Cars", carId)
				cars:WaitForChild(carId, 30)
			end
			if not f.Parent then
				return
			end
			local ok, err = pcall(function()
				local Kit = require(script.Parent.ArcadeKit) :: any
				-- (Until the publish has converted the Gusher, the sewer's own truck stands in: never a
				-- grey box.)
				local probe = Kit.library("Cars", carId)
				if probe then
					probe:Destroy()
				else
					carId = "sludgecat"
				end
				local okData, Data = pcall(function()
					return require(Shared:WaitForChild("Game"):WaitForChild("data")) :: any
				end)
				local def = okData and Data and Data.carDef and Data.carDef(carId)
				local col = if def and def.colors and def.colors[1] then def.colors[1] else "#2f5f86"
				local m = Kit.car({ model = carId, color = col }, 1.6, 0.9, f)
				m.Name = "Gusher"
				-- Parked nose out of the bay toward his door, a little turned to show its side.
				local t = Layout.TRUCK
				local at = Layout.world(t.a, Layout.ROOM.home.y, t.l)
				local ahead = Layout.world(t.a - 0.35, Layout.ROOM.home.y, t.l - 1)
				m:PivotTo(CFrame.lookAt(Vector3.new(at.x, at.y + 0.05, at.z), Vector3.new(ahead.x, at.y + 0.05, ahead.z)))
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						d.Anchored = true
						d.CanTouch = false
					end
				end
				b.truck = m
			end)
			if not ok then
				warn("GusPipes: prize truck:", err)
			end
		end)
	end
	showSteam(b)
	f.Parent = root
	return b
end

local function setLid(t: number)
	lidOpen = t
	for _, b in built do
		if b.lidHinge then
			local turn = (b.lidHinge :: CFrame) * CFrame.Angles(t * 1.25, 0, 0)
			for k, p in b.lid do
				p.CFrame = turn * b.lidHome[k]
			end
		end
	end
end

-- ---- Called by client/Sewer -----------------------------------------------------------------------

-- Which mains are shut changed (the run, or the step): wheels spin shut or back open, relief
-- pipes steam or stop, prompts on or off. quiet: on joining or rebuilding, no sounds or spinning.
local function showShut(quiet: boolean)
	local was = shutNow
	shutNow = shutSet(step)
	for k, v in valves do
		local now = shutNow[k] == true
		if not quiet and now ~= (was[k] == true) then
			v.turning = 1.8
			v.dir = if now then 1 else -1
			if now then
				Sfx.play("rescue-clunk", { volume = 0.9 })
			end
		end
		if v.prompt then
			v.prompt.Enabled = step == RUN and not now
		end
	end
	for _, b in built do
		showSteam(b)
	end
end

-- The step changed (quietly: on joining or rebuilding, no sounds or spinning).
local function setStep(s: number, quiet: boolean)
	local before = step
	step = s
	showShut(quiet)
	if not quiet and before <= RUN and s > RUN then
		Sfx.play("rescue-home", { volume = 0.5 })
	end
	if vent and s >= 2 and not vent.open then
		(vent :: any).setOpen(true, false)
	end
	if s >= Quests.DONE and lidOpen < 1 then
		if quiet then
			setLid(1)
		else
			local t = Instance.new("NumberValue")
			t.Changed:Connect(setLid)
			TweenService:Create(t, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = 1 }):Play()
			task.delay(1.4, function()
				t:Destroy()
			end)
		end
	end
end

-- Scalded by a jet: back to the pump room (its floor built first, so the fade never lands on
-- nothing). The run's clock keeps going.
local scalding = false
local function scald()
	if scalding or not SC or not SC.travel then
		return
	end
	scalding = true
	for _, seg in Layout.segments() do
		if seg.id == "pump" and not built.pump and root then
			built.pump = buildSegment(seg)
		end
	end
	SC.say("Scalded! Back to the pump room.", 3)
	local r = Layout.ROOM.pump
	local at = Layout.world(r.a, r.y, r.l - 3)
	local ahead = Layout.world(r.a, r.y, r.l + 3)
	task.spawn(function()
		SC.travel(CFrame.lookAt(Vector3.new(at.x, at.y, at.z), Vector3.new(ahead.x, at.y, ahead.z)))
		task.wait(0.6)
		scalding = false
	end)
end

local started = false
local function start()
	if started then
		return
	end
	started = true
	step = readStep()
	shutNow = shutSet(step)
	local player = Players.LocalPlayer
	player:GetAttributeChangedSignal("SideQuests"):Connect(function()
		local s = readStep()
		if s ~= step then
			setStep(s, false)
		end
	end)
	player:GetAttributeChangedSignal("GusShut"):Connect(function()
		showShut(false)
	end)
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia", 30)
		local r = remotes and remotes:WaitForChild("GusPipes", 30) :: RemoteEvent?
		if not r then
			return
		end
		remote = r
		r.OnClientEvent:Connect(function(what: string, why: string?)
			if not SC then
				return
			end
			if what == "surge" then
				Sfx.play("rescue-rumble", { volume = 0.5 })
				SC.say(if why == "late" then "Too slow! The pressure blew every main open again." else "Wrong main! The surge blew every main open again.", 4)
			elseif what == "done" then
				SC.say("All three shut! The burst main's steam is dying away.", 4)
			end
		end)
	end)
	local tick = 0
	RunService.Heartbeat:Connect(function(dt)
		-- Valve wheels spinning shut (or back open on a surge).
		for _, v in valves do
			if v.turning > 0 then
				v.turning -= dt
				v.spin += dt * 4 * v.dir
				for k, p in v.parts do
					if p.Parent then
						p.CFrame = v.hub * CFrame.Angles(v.spin, 0, 0) * v.offsets[k]
					end
				end
			end
		end
		if not root then
			return
		end
		-- The jets: puffing in turn on the server's clock; a player in one that's blasting is scalded.
		local t = workspace:GetServerTimeNow()
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		for _, b in built do
			for k, list in b.jets do
				local st = Layout.jetState(k, t)
				list[1].Enabled = st == "on"
				list[2].Enabled = st == "warn"
				if st == "on" and hrp and Layout.inJet(k, hrp.Position.X, hrp.Position.Y, hrp.Position.Z) then
					scald()
				end
			end
		end
		-- The pressure's countdown, in the hint line.
		tick += dt
		if tick > 0.5 then
			tick = 0
			local blows = player:GetAttribute("GusBlows")
			if step == RUN and type(blows) == "number" and SC then
				local left = math.max(0, math.ceil(blows - t))
				local n = 0
				for _ in shutNow do
					n += 1
				end
				SC.say(string.format("Pressure rising! %d:%02d to shut the rest (%d/3)", left // 60, left % 60, n), 1)
			end
		end
	end)
end

-- Builds what's near p (world position) into `under` (client/Sewer's folder down there), takes
-- down what's far. sc: client/Sewer's exports.
function GusClient.update(under: Folder, p: Vector3, sc: any)
	SC = sc
	start()
	if not root or root.Parent ~= under then
		local r = Instance.new("Folder")
		r.Name = "GusPipes"
		r.Parent = under
		root = r
		built = {}
		valves = {}
		vent = nil
		lidOpen = 0
	end
	-- The vent's grille, when near the maze's south corner or in the duct.
	local vw = Layout.world(0, 0, 0)
	local toVent = Vector2.new(p.X - vw.x, p.Z - vw.z).Magnitude
	if toVent < 110 and not vent then
		buildVent(root :: Folder)
	elseif toVent > 140 and vent then
		vent.model:Destroy()
		vent = nil
	end
	-- Segments near.
	local made = 0
	for _, seg in Layout.segments() do
		local d = (Vector3.new(seg.x, seg.y, seg.z) - p).Magnitude
		local b = built[seg.id]
		if not b and d < seg.r + REACH and made < BUILD_PER_TICK then
			built[seg.id] = buildSegment(seg)
			made += 1
			if seg.id == "home" and step >= Quests.DONE then
				setLid(1)
			end
		elseif b and d > seg.r + REACH + DROP then
			b.folder:Destroy()
			built[seg.id] = nil
			if b.valve then
				valves[b.valve] = nil
			end
		end
	end
	-- Hints: the steam's wall, a valve that isn't next.
	if Layout.inside(p.X, p.Y, p.Z) then
		local a, l = Layout.toFrame(p.X, p.Z)
		if step <= RUN and math.abs(a) < 6 and math.abs(l - Layout.STEAM_L) < 9 then
			SC.say(if step < RUN then "Scalding steam! Gus's chalkboard says how to stop it." else "Scalding steam! Shut the three mains in Gus's order.")
		end
		-- (Before the board's been read: the wheels won't budge yet.)
		for _, id in Layout.VALVES do
			local r = Layout.ROOM[id]
			if step == 2 and math.abs(a - r.a) < r.w / 2 and math.abs(l - r.l) < r.d / 2 then
				SC.say("Stuck fast! Read Gus's chalkboard in the pump room first.")
			end
		end
	end
end

-- Whether (x, y, z) is in the pipes (client/Sewer: its safety net and fog leave them be).
function GusClient.inside(x: number, y: number, z: number, margin: number?): boolean
	return Layout.inside(x, y, z, margin)
end

-- The player came up out of the sewer: everything down there is gone (client/Sewer destroyed the
-- folder).
function GusClient.leave()
	root = nil
	built = {}
	valves = {}
	vent = nil
	lidOpen = 0
	ventOpened = false
end

return GusClient
