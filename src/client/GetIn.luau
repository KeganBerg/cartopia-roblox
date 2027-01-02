--!strict
-- Getting in any car on foot, and out again (server/GetIn). Out in the world and not in a car, a
-- "Drive" prompt (E, or a tap on phones) shows over the nearest car, in town (TownLife), on the
-- roads between the plots (WorldLife) or parked; the
-- car then drives like the DRIVE button's (server/Drive, with the feel in client/CarDrive). E or
-- the EXIT button gets out on foot, and the car stays parked right where it was left, in every
-- part of the world (Kegan, 2026-12-18: no driving off, no vanishing, no going home): it's drawn
-- here as a copy of the car just driven (client-owned, so streaming never takes it back to its lot
-- in the player's town), solid to walk into and shoved like any parked car if driven into
-- (client/Crashes). It stays until the player gets in another car or calls one (one car out at a
-- time), or a car they no longer own.
--
-- In a race (client/RaceLock: a time trial, the Grand Prix, free laps at the raceway) there's no
-- getting out: EXIT gives way to LEAVE RACE, which asks first and then ends the race; E only says
-- so. Nor while another screen has the camera (a drag race, karts, an arcade game).
--
-- Calling your own car (server/GetIn "spawn", shared/CarCall): GetIn.spawn(uid) from the CARS
-- menu's DRIVE button and from the car picker (client/Panels/MyCars, the car tile over RACE or V).
-- It pulls up on the nearest clear road beside you, facing the way the camera looks, and you're in
-- it; called while driving, it takes the place of the car you're in. One car out at a time; 10 s
-- between calls.
--
-- Also Shift: a sprint on foot and a boost in a car, held (and the drag race's boost, DragStrip).
-- Phones get a SPRINT/BOOST button for it: tap to sprint on foot, hold to boost. Shift lock is off
-- (default.project.json EnableMouseLockOption) so Shift is free for this.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local data = require(Game:WaitForChild("data")) :: any
local Ui = require(script.Parent.Ui) :: any
local TownCamera = require(script.Parent.TownCamera) :: any
local TownLife = require(script.Parent.TownLife) :: any
local WorldLife = require(script.Parent.WorldLife) :: any
local CarDrive = require(script.Parent.CarDrive) :: any
local CarDoor = require(script.Parent.CarDoor) :: any
local Reach = require(script.Parent:WaitForChild("Reach"))
local ShotMode = require(script.Parent.ShotMode) :: any
local RaceLock = require(script.Parent.RaceLock)
local FootExit = require(script.Parent.FootExit)
local MenuTouch = require(script.Parent.MenuTouch)
local Confirm = require(script.Parent.Confirm) :: any
local Prefs = require(script.Parent.Prefs) :: any
local store = require(Game:WaitForChild("store")) :: any
local raceCar = require(Game:WaitForChild("raceCar")) :: any
local CarCall = require(Shared:WaitForChild("CarCall")) :: any
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Landscape = require(Shared:WaitForChild("Landscape")) :: any
local Crashes = require(script.Parent.Crashes) :: any
local Skiing = require(script.Parent.Skiing) :: any

-- Where the cars come from: the town's traffic, and the roads between the plots. Road cars'
-- uids start "visitor:road:".
local function source(uid: string): any
	return if string.find(uid, "^visitor:road:") then WorldLife else TownLife
end

local GetIn = {}
-- How much faster than normal the player walks (the admin panel's speed, for testing).
GetIn.speedScale = 1
-- Carrying something too heavy to sprint with (client/MotorCrash).
GetIn.heavy = false

local player = Players.LocalPlayer

local WALK = 16
local SPRINT = 26
local SNACK = (require(Shared:WaitForChild("Business")) :: any).SNACK -- sprint while a business treat's Snack lasts
local REACH = 14 -- how close to a car the prompt shows
local HIDDEN = CFrame.new(0, -10000, 0)

local shiftHeld = false
local buttonOn = false
-- Drift (client/CarDrive): Space or a pad's R1 held, or the phone's DRIFT button.
local spaceHeld = false
local driftOn = false
local driftHinted = false
local roadHints = false -- the way round the world still to be said (their first drive was a race)
local hint: (string, number?) -> () = function() end
-- The uid of the town car the player is in (nil on foot, or in their race car from DRIVE), and
-- a townsfolk car's paint (its parked copy has none of its own to send back on getting in again).
local riding: string? = nil
local ridingColor: string? = nil
-- The car last got out of, left parked: its own copy (`model`) where it was left.
local left: { uid: string, model: Model, color: string? }? = nil
local parkedFolder: Folder? = nil
local busy = false
-- The player's own car they drove last (for V when none is left out), and when they last called one.
local lastOwn: string? = nil
local lastCall: number? = nil
-- Listeners told when the car out changes (the CARS menu's button, the HUD's car tile).
local listeners: { () -> () } = {}
local function changed()
	for _, fn in listeners do
		task.spawn(fn)
	end
end
-- A short line at the top of the screen (set up with the buttons).
local toast: (string, number?) -> () = function(_text: string, _secs: number?) end

local function boosting(): boolean
	return shiftHeld or buttonOn
end

local function driving(): boolean
	return player:GetAttribute("Driving") == true
end

-- On skis or a snowboard in Snowcrest Peaks (client/Skiing): the phone's SPRINT is TUCK, held.
local function skiing(): boolean
	return player:GetAttribute("Ski") ~= nil and not driving()
end

local function drifting(): boolean
	return (spaceHeld or driftOn) and driving()
end

local function rootPart(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function remote(): RemoteFunction?
	local folder = ReplicatedStorage:FindFirstChild("Cartopia")
	return folder and folder:FindFirstChild("GetIn") :: RemoteFunction?
end

-- Tells the server, for the others' screens (nobody waits for an answer).
local function tell(op: string)
	local rem = remote()
	if rem then
		task.spawn(function()
			pcall(function()
				rem:InvokeServer(op)
			end)
		end)
	end
end

-- Walking pace, sped up while Shift or the button is down. In a car, client/CarDrive sets the
-- speed every step (and reads boosting()).
local function applySpeed()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid or driving() then
		return
	end
	if TownCamera.isWalking() then
		-- (A business treat's Snack: +10% sprint while it lasts, its end time in the "Snack" attribute.)
		local snack = player:GetAttribute("Snack")
		local fed = type(snack) == "number" and snack > workspace:GetServerTimeNow()
		humanoid.WalkSpeed = (if boosting() and not GetIn.heavy then SPRINT * (if fed then SNACK else 1) else WALK) * GetIn.speedScale
	end
end

-- The parked car goes: its copy is taken away and the town's (or road's) own car goes back to
-- the traffic. (Only when the player gets in, or calls, another car, or no longer owns it.)
local function giveBack()
	if left then
		local was = left
		left = nil
		local id = was.model:GetAttribute("CrashId")
		if type(id) == "number" then
			Crashes.drop(`parked:{id}`)
		end
		was.model:Destroy()
		source(was.uid).give(was.uid)
		changed()
	end
end

-- A copy of the car being driven, to leave parked: taken from the car welded round the avatar
-- (server/Drive) just before getting out, as it is (paint, mods, skin), without the driver, its
-- welds, sounds and lights, or the player's titles. Its pivot is put back on the ground under the
-- avatar, nose along +Z, as server/Drive placed it. nil: not driving.
local function snapshot(): Model?
	local character = player.Character
	local root = rootPart()
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local car = character and character:FindFirstChild("Car") :: Model?
	if not (root and humanoid and car) then
		return nil
	end
	local pose = root.CFrame * CFrame.new(0, -(root.Size.Y / 2 + humanoid.HipHeight), 0) * CFrame.Angles(0, math.pi, 0)
	local ok, copy = pcall(function()
		return car:Clone()
	end)
	if not ok or not copy then
		return nil
	end
	local rig = copy:FindFirstChild("Driver")
	if rig then
		rig:Destroy()
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("WeldConstraint") or d:IsA("JointInstance") or d:IsA("Sound") or d:IsA("Light") or d:IsA("Script") or d:IsA("LocalScript")
			or d:IsA("LayerCollector") or d:IsA("Highlight") or d:IsA("Humanoid") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = false
			d.LocalTransparencyModifier = 0
			d:SetAttribute("CarDriveI", nil)
		elseif d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") then
			-- (client/CarDrive switches these off on the driven car while its own copy shows.)
			(d :: any).Enabled = true
		end
	end
	copy.PrimaryPart = nil
	copy.WorldPivot = pose
	return copy
end

-- One invisible solid box round a parked car's body (the meshes themselves never collide, as the
-- city's parked cars: shared/PropHits), so the player walks round it and client/Crashes can shove it.
local function addHitbox(m: Model)
	local pivot = m:GetPivot()
	local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local h = d.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local p = pivot:PointToObjectSpace(d.CFrame * Vector3.new(h.X * sx, h.Y * sy, h.Z * sz))
						lo = lo:Min(p)
						hi = hi:Max(p)
					end
				end
			end
		end
	end
	if hi.X <= lo.X or hi.Z <= lo.Z then
		return
	end
	-- From just over the ground (kerbs) to the roof, a touch inside the mirrors and bumpers.
	local bottom = math.max(lo.Y, 0.6)
	local size = Vector3.new((hi.X - lo.X) * 0.9, math.max(1, hi.Y - bottom), (hi.Z - lo.Z) * 0.96)
	local hit = Instance.new("Part")
	hit.Name = "Hit"
	hit.Anchored = true
	hit.Transparency = 1
	hit.CanCollide = true
	hit.CanQuery = true
	hit.CanTouch = false
	hit.CastShadow = false
	hit.Size = size
	hit.CFrame = pivot * CFrame.new((lo.X + hi.X) / 2, bottom + size.Y / 2, (lo.Z + hi.Z) / 2)
	hit.Parent = m
end

-- Leaves car `uid` parked at `at` (nose along +Z), standing still: a car with nobody in it never
-- drives on by itself (Kegan, 2026-12-14: an empty car rolled on into the raceway's barrier).
-- `copy`: the snapshot of it taken before getting out.
local function park(uid: string, at: CFrame, copy: Model, color: string?)
	giveBack()
	-- The town's (or road's) own car stays out of the traffic, out of sight, while this one's parked.
	local own = source(uid).take(uid)
	if own then
		own:PivotTo(HIDDEN)
	end
	if not (parkedFolder and parkedFolder.Parent) then
		local f = Instance.new("Folder")
		f.Name = "ParkedCar"
		f.Parent = workspace
		parkedFolder = f
	end
	copy.Name = uid
	copy:PivotTo(at)
	-- (Along the hill it's on, as it was driven.)
	pcall(function()
		copy:PivotTo(CarDrive.lie(copy, at))
	end)
	-- Driven into, it's shoved and stays where it stops, as the city's parked cars (client/Crashes).
	copy:SetAttribute("Parked", true)
	copy:SetAttribute("ParkedUid", uid)
	addHitbox(copy)
	copy.Parent = parkedFolder
	left = { uid = uid, model = copy, color = color }
	changed()
end

-- The car to leave parked, put up unseen over the one still being driven while its door opens, so it's
-- drawn by the time it takes over (Roblox takes up to a third of a second over new parts: its wheels
-- and trim were missing for a moment, filmed in Studio 2026-12-29). Its windows wait down inside its
-- doors: exactly on the ones showing, the two flicker. What's returned shows it, as it was.
local function ready(copy: Model): () -> ()
	local sunk: { BasePart } = {}
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency > 0.05 then
			table.insert(sunk, d)
			d.CFrame += Vector3.new(0, -1.5, 0)
		end
	end
	CarDrive.show(copy, false)
	copy.Parent = workspace
	return function()
		for _, d in sunk do
			d.CFrame += Vector3.new(0, 1.5, 0)
		end
		CarDrive.show(copy, true)
	end
end

local function groundUnder(p: Vector3, skip: { Instance }): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	params.RespectCanCollide = true
	local hit = workspace:Raycast(p + Vector3.new(0, 25, 0), Vector3.new(0, -80, 0), params)
	-- Under a roof (inside a workshop or a car park), the ray from up high stops on the ceiling: look
	-- again from just over the spot's own level, as the server does (server/GetIn groundAt).
	if hit and hit.Position.Y > p.Y + CarCall.STEP then
		hit = workspace:Raycast(p + Vector3.new(0, CarCall.STEP + 2, 0), Vector3.new(0, -(2 * CarCall.STEP + 4), 0), params)
	end
	return hit and hit.Position.Y
end

local LET_GO = 0.5 -- how far open a door is as the hand leaves it
-- The player as they stand, to be seen by the car's open door from when the server sits them in it till
-- the car's drawn with its driver (or they'd be nowhere for most of a second). What's returned takes it away.
local function figure(model: Model): () -> ()
	-- (A hand on the door's handle till it's swung out of reach, theirs and then the copy's.)
	local since = os.clock()
	local function handle(): Vector3?
		local at, swung = CarDoor.handle()
		return if at and swung < LET_GO then at else nil
	end
	Reach.begin(handle)
	local character = player.Character
	local root = rootPart()
	if not character or not root then
		return function() end
	end
	local was = character.Archivable
	character.Archivable = true
	local ok, copy = pcall(function()
		return character:Clone()
	end)
	character.Archivable = was
	if not ok or not copy then
		return function() end
	end
	-- (It waits unseen over the car's roof, in a group that touches nobody: a figure with a Humanoid is solid whatever
	-- its parts say, and it shoved the player where they stood, or the car as they were sat in it.)
	local parts: { BasePart }, stood: { CFrame } = {}, {}
	local up = model:GetPivot().Position + Vector3.new(0, 11, 0) - root.Position
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
			table.insert(stood, d.CFrame)
			d.CFrame += up
			pcall(function()
				d.CollisionGroup = "Rider"
			end)
			d.Anchored = true
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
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
	copy.Name = "GettingIn"
	CarDrive.show(copy, false)
	copy.Parent = workspace
	local from = root.Position
	local watch: RBXScriptConnection
	watch = RunService.RenderStepped:Connect(function()
		if driving() or (root.Position - from).Magnitude > 3 then
			watch:Disconnect()
			workspace:BulkMoveTo(parts, stood, Enum.BulkMoveMode.FireCFrameChanged)
			CarDrive.show(copy, true)
			Reach.figure(copy, handle, since)
		end
	end)
	return function()
		watch:Disconnect()
		copy:Destroy()
	end
end

function GetIn.enter(uid: string, model: Model)
	local rem = remote()
	if busy or driving() or not rem then
		return
	end
	busy = true
	local again = left ~= nil and left.uid == uid
	local cf = model:GetPivot()
	-- (A parked townsfolk car's copy has no paint of its own to send: the paint it was got in with.)
	local color = if again and left and left.color then left.color else model:GetAttribute("Color")
	if not again then
		source(uid).take(uid)
	end
	-- (The parked copy's solid box would shove the avatar as the server sits it in the car's place.)
	local hit = if again and left then left.model:FindFirstChild("Hit") :: BasePart? else nil
	if hit then
		hit.CanCollide = false
	end
	-- (Its door swings open while the server sits you in it, and shuts after you: client/CarDrive.)
	pcall(CarDoor.open, model, model:GetAttribute("Model"))
	-- (It stays standing here, the only one to be seen, till the real one round the avatar is drawn. Then a
	-- parked copy goes for good, and a town's own hides while the player drives the real one.)
	local _, away = pcall(figure, model)
	local gone = CarDrive.over(function()
		pcall(away)
		if again then
			model:Destroy()
		else
			model:PivotTo(HIDDEN)
		end
	end, model)
	local ok, good = pcall(function()
		return rem:InvokeServer("enter", { uid = uid, model = model:GetAttribute("Model"), color = color, cf = cf })
	end)
	busy = false
	if not (ok and good == true) then
		CarDrive.stay()
		pcall(away)
		if not again then
			source(uid).give(uid)
		end
		if hit and hit.Parent then
			hit.CanCollide = true
		end
		CarDoor.shut()
		return
	end
	if again and left then
		-- In the parked car again: its copy goes as the real one takes over (`gone`).
		local id = left.model:GetAttribute("CrashId")
		if type(id) == "number" then
			Crashes.drop(`parked:{id}`)
		end
		left = nil
	else
		-- In another car: the one parked before goes back (one car out at a time).
		giveBack()
	end
	-- (Whatever happens to the real one, it doesn't stand there for long.)
	task.delay(2.5, gone)
	riding = uid
	ridingColor = if type(color) == "string" then color else nil
	if not string.find(uid, "^visitor:") then
		lastOwn = uid
	end
	applySpeed()
	changed()
end

-- Not now: in a race, or another screen (a drag race, karts) has the camera.
local function locked(): boolean
	return RaceLock.active() or TownCamera.isPaused()
end

-- Out of the car, on foot beside it (only out in the world: TOWN goes home instead).
-- After getting out: the server stands you on the driver's side, but it can't see what each
-- player's own screen builds out in the world (rocks, ice spikes, the city), so you could land
-- inside one with the camera in the dark (phone play-through 2026-12-21). If that spot isn't
-- clear, step to the first clear one round the car: the other side, behind, ahead, then wider.
local function clearOut(at: CFrame, car: Model?)
	local character = player.Character
	local root = rootPart()
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (character and root and humanoid) then
		return
	end
	local skip: { Instance } = { character }
	if car then
		table.insert(skip, car)
	end
	local over = OverlapParams.new()
	over.FilterType = Enum.RaycastFilterType.Exclude
	over.FilterDescendantsInstances = skip
	over.RespectCanCollide = true
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = skip
	ray.RespectCanCollide = true
	local up = humanoid.HipHeight + root.Size.Y / 2
	local carAt = at.Position
	-- Room for a standing avatar there (feet on the ground at `feet`), and a clear line to it from
	-- the car at chest height (the line catches Terrain, which the box doesn't).
	local function clear(spot: Vector3): boolean
		local chest = Vector3.new(spot.X, spot.Y + 2.6, spot.Z)
		if #workspace:GetPartBoundsInBox(CFrame.new(spot + Vector3.new(0, 2.9, 0)), Vector3.new(2.2, 4.6, 2.2), over) > 0 then
			return false
		end
		local from = Vector3.new(carAt.X, spot.Y + 2.6, carAt.Z)
		local d = chest - from
		return workspace:Raycast(from, d, ray) == nil
	end
	local function ground(x: number, z: number, near: number): number?
		local hit = workspace:Raycast(Vector3.new(x, near + 3.5, z), Vector3.new(0, -9, 0), ray)
		return hit and hit.Position.Y
	end
	local here = root.Position - Vector3.new(0, up, 0)
	if clear(here) then
		return
	end
	local fwd = -at.LookVector -- (the car's nose is +Z in `at`)
	fwd = Vector3.new(fwd.X, 0, fwd.Z)
	fwd = if fwd.Magnitude > 0.01 then fwd.Unit else Vector3.new(0, 0, -1)
	local side = Vector3.new(-fwd.Z, 0, fwd.X)
	local base = Vector3.new(carAt.X, here.Y, carAt.Z)
	for _, off in { -side * 7, -fwd * 9, fwd * 9, side * 10, -side * 10, -fwd * 12, fwd * 12 } do
		local p = base + off
		local y = ground(p.X, p.Z, here.Y)
		if y then
			local spot = Vector3.new(p.X, y, p.Z)
			if clear(spot) then
				character:PivotTo(CFrame.lookAt(spot + Vector3.new(0, up + 0.1, 0), spot + Vector3.new(0, up + 0.1, 0) + fwd))
				return
			end
		end
	end
end

function GetIn.exit()
	local rem = remote()
	if busy or not driving() or not rem then
		return
	end
	if locked() then
		if RaceLock.active() then
			hint(if RaceLock.word() == "LEAVE" then "🧲 Press LEAVE to go back to the hall." else "🏁 You're in a race! Press LEAVE RACE to stop.")
		end
		return
	end
	busy = true
	-- (In it only just now: till it's the one that's drawn. Straight out again there was no car to be seen for a
	-- moment: Studio, 2027-01-02.)
	local since = os.clock()
	while CarDrive.waiting() and driving() and os.clock() - since < 2 do
		task.wait()
	end
	-- The car as it is, taken before the server takes it off the avatar.
	local copy = snapshot()
	local reveal: (() -> ())? = nil
	local up = 0 -- when the copy was put up
	local watch: RBXScriptConnection? = nil
	local id = copy and copy:GetAttribute("Model")
	local drawn = CarDrive.drawn()
	local lying: CFrame? = nil
	if drawn then
		tell("opening")
		local _, wait = pcall(CarDoor.open, drawn, id)
		-- (Standing still, the door's on its way before you're out.)
		local root = rootPart()
		if copy and root and root.AssemblyLinearVelocity.Magnitude < 4 then
			pcall(function()
				copy:PivotTo(CarDrive.lie(copy, copy:GetPivot()))
				lying = copy:GetPivot()
			end)
			local show = ready(copy)
			up = os.clock()
			local shown = false
			local function appear()
				if not shown then
					shown = true
					if watch then
						watch:Disconnect()
					end
					show()
					pcall(CarDoor.ride, copy, id)
				end
			end
			reveal = appear
			-- (Shown the frame the driven one goes, a little before the server's answer is here or after.)
			watch = RunService.RenderStepped:Connect(function()
				if not CarDrive.drawn() then
					appear()
				end
			end)
		end
		if CarDoor.isOpen() and root and root.AssemblyLinearVelocity.Magnitude < 4 then
			task.wait((if type(wait) == "number" then wait else 0) + 0.18)
		end
		-- (Out over its side: seen doing it before the server stands them there.)
		if root and root.AssemblyLinearVelocity.Magnitude < 4 then
			local climb = CarDrive.climbOut()
			if climb > 0 then
				task.wait(climb)
			end
			-- (And not till the copy that stays behind is drawn, or the car blinks out: the door can be open already.)
			local rest = if reveal then CarDrive.DRAWN - (os.clock() - up) else 0
			if rest > 0 then
				task.wait(rest)
			end
		end
	end
	CarDrive.going()
	local ok, good, at, uid = pcall(function()
		return rem:InvokeServer("exit", { cf = lying })
	end)
	busy = false
	if not (ok and good == true) and driving() then
		-- Still in it (the server said no: a race had just started): the car stays as it is.
		if watch then
			watch:Disconnect()
		end
		if copy then
			copy:Destroy()
		end
		CarDrive.stayIn()
		CarDoor.shut()
		tell("stay")
		return
	end
	local was = riding
	riding = nil
	if ok and good == true and typeof(at) == "CFrame" and type(uid) == "string" and uid == was and copy then
		park(uid, at, copy, ridingColor)
		-- (Out through its door, which swings shut behind you.)
		if reveal then
			task.delay(1, reveal)
		else
			pcall(CarDoor.ride, copy, id)
		end
		CarDoor.shut(0.5)
		-- (A moment later: the server's move of the avatar has to arrive first.)
		task.delay(0.15, function()
			pcall(clearOut, at, copy)
		end)
	else
		if watch then
			watch:Disconnect()
		end
		if copy then
			copy:Destroy()
		end
		if was then
			source(was).give(was)
		end
	end
	ridingColor = nil
	applySpeed()
	changed()
end

---------------------------------------------------------------------------------------------------
-- Calling your own car to you on foot.

local function ownsCar(uid: string): boolean
	for _, c in store.useGame.getState().cars or {} do
		if c.uid == uid then
			return true
		end
	end
	return false
end

-- Where the car could pull up, best first: the nearest road (in your town, its nearest road tile;
-- out in the world, the near lane of the nearest road), then right beside you, ahead, to the left
-- and behind. On the ground, nose the way the camera looks (or along the road).
local function spotsNear(root: BasePart): { CFrame }
	local character = player.Character
	local skip: { Instance } = if character then { character } else {}
	local cam = workspace.CurrentCamera
	local look = if cam then cam.CFrame.LookVector else root.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z)
	if look.Magnitude < 0.1 then
		look = Vector3.new(0, 0, -1)
	end
	look = look.Unit
	local right = Vector3.new(-look.Z, 0, look.X)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local feet = root.Position.Y - root.Size.Y / 2 - (if humanoid then humanoid.HipHeight else 2)
	local out: { CFrame } = {}
	local function add(p: Vector3, nose: Vector3)
		if (p - root.Position).Magnitude > CarCall.RANGE then
			return
		end
		local y = groundUnder(p, skip)
		-- Not up on a roof or down a drop: about the level the player stands on.
		if not y or math.abs(y - feet) > CarCall.STEP then
			return
		end
		local at = Vector3.new(p.X, y, p.Z)
		local cf = CFrame.lookAt(at, at + Vector3.new(nose.X, 0, nose.Z)) * CFrame.Angles(0, math.pi, 0)
		-- In Velora City and the far land (built here on the client: the server has no ground or
		-- props there to check), the room for the car is checked here: nothing solid (a lamp, a
		-- tree, a wall, a parked car) in the box it would fill from just over the ground.
		if Metro.inside(at.X, at.Z) or math.max(math.abs(at.X), math.abs(at.Z)) > Landscape.REACH then
			local room = Vector3.new(CarCall.ROOM[1], CarCall.ROOM[2], CarCall.ROOM[3])
			local overlap = OverlapParams.new()
			overlap.FilterType = Enum.RaycastFilterType.Exclude
			overlap.FilterDescendantsInstances = skip
			overlap.RespectCanCollide = true
			if #workspace:GetPartBoundsInBox(cf * CFrame.new(0, 1 + room.Y / 2, 0), room, overlap) > 0 then
				return
			end
		end
		table.insert(out, cf)
	end
	local road = TownLife.roadNear(root.Position)
	if road then
		add(road, look)
	end
	local lane = WorldLife.roadsideNear(root.Position, true)
	if lane then
		add(lane.Position, lane.ZVector)
	end
	add(root.Position + right * 9, look)
	add(root.Position + look * 13, look)
	add(root.Position - right * 9, look)
	add(root.Position - look * 13, look)
	return out
end

-- What the CARS menu's button says for car `uid`: "recall" for the one you left out, "driving" for
-- the one you're in, "spawn" for the rest, or nil when you can't call a car (not out in the world).
function GetIn.stateOf(uid: string): string?
	if not TownCamera.isWalking() then
		return nil
	end
	if driving() and riding == uid then
		return "driving"
	end
	if left and left.uid == uid then
		return "recall"
	end
	return "spawn"
end

-- Calls one of your own cars to you and sits you in it (driving, it takes the place of the car
-- you're in). Returns whether it came. `say`: where a "why not" line goes (the picker's own toast,
-- over its backdrop), else the line under the top of the screen.
function GetIn.spawn(uid: string, say: ((string) -> ())?, at: CFrame?): boolean
	local rem = remote()
	local root = rootPart()
	local tell = say or function(text: string)
		toast(text)
	end
	if busy or not rem or not root or not TownCamera.isWalking() then
		return false
	end
	if driving() and riding == uid then
		return false
	end
	if locked() then
		tell(CarCall.why("racing"))
		return false
	end
	local wait = CarCall.wait(lastCall, os.clock())
	if wait > 0 then
		tell(CarCall.why("wait", wait))
		return false
	end
	busy = true
	local spots = spotsNear(root)
	-- `at`: a spot tried first (the lift a car was just built on, at Sparkplug Customs).
	if at then
		table.insert(spots, 1, at)
	end
	local ok, good, why, secs = pcall(function()
		return rem:InvokeServer("spawn", { uid = uid, spots = spots })
	end)
	busy = false
	if not (ok and good == true) then
		tell(CarCall.why(if ok then why else nil, if ok then secs else nil))
		return false
	end
	lastCall = os.clock()
	-- One car out at a time: the one you were in, or left parked (this one too: it's brought
	-- to you), goes back to the town's traffic.
	if riding and riding ~= uid then
		source(riding).give(riding)
	end
	giveBack()
	-- The town's copy of this car hides while you drive the real one.
	local m = TownLife.take(uid)
	if m then
		m:PivotTo(HIDDEN)
	end
	riding = uid
	ridingColor = nil
	lastOwn = uid
	applySpeed()
	changed()
	return true
end

-- The car V (or the HUD's car tile) calls: the one you left out, else the last you drove, else your
-- race car. nil: none.
function GetIn.callUid(): string?
	if left and not string.find(left.uid, "^visitor:") and ownsCar(left.uid) then
		return left.uid
	end
	if lastOwn and ownsCar(lastOwn) then
		return lastOwn
	end
	local s = store.useGame.getState()
	local car = raceCar.raceCarOf(s.cars or {}, s.raceCar)
	return car and car.uid
end

-- A car picked in the garage (client/Cars): DRIVE and V bring this one next.
function GetIn.choose(uid: string)
	if ownsCar(uid) then
		lastOwn = uid
	end
end

-- The car DRIVE puts you in, and the garage shows first: the one you last picked or drove, else
-- your race car. nil: none.
function GetIn.driveUid(): string?
	if lastOwn and ownsCar(lastOwn) then
		return lastOwn
	end
	local s = store.useGame.getState()
	local car = raceCar.raceCarOf(s.cars or {}, s.raceCar)
	return car and car.uid
end

-- Your car, to you, with no picker: the one you left, else the last you drove, else your race car.
function GetIn.call()
	if driving() then
		return
	end
	local uid = GetIn.callUid()
	if not uid then
		toast("Buy a car first")
		return
	end
	GetIn.spawn(uid)
end

-- Whether you can call a car right now (on foot out in the world).
function GetIn.canCall(): boolean
	return TownCamera.isWalking() and not driving()
end

-- Whether the car picker can bring a car now: out in the world, on foot or driving (a car called
-- while driving takes the place of the one you're in), but not in a race or another screen.
function GetIn.canPick(): boolean
	return TownCamera.isWalking() and not locked()
end

-- Seconds until another car can be called (0: now).
function GetIn.coolLeft(): number
	return CarCall.wait(lastCall, os.clock())
end

-- The car left parked, and where it is now (nil: none).
function GetIn.parked(): (string?, Vector3?)
	if left and left.model.Parent then
		return left.uid, left.model:GetPivot().Position
	end
	return nil, nil
end

-- The car being driven (nil on foot, or in a car not got in here, as the HUD's DRIVE race car).
function GetIn.riding(): string?
	return if driving() then riding else nil
end

-- Runs fn whenever the car you're in or left out changes.
function GetIn.onChange(fn: () -> ())
	table.insert(listeners, fn)
end

---------------------------------------------------------------------------------------------------
-- The prompt: one, moved over whichever car is nearest.

local promptPart: Part
local prompt: ProximityPrompt
local promptUid: string? = nil
local promptModel: Model? = nil
local asked: { [string]: boolean } = {} -- the cars whose doors have been asked for

local function makePrompt()
	promptPart = Instance.new("Part")
	promptPart.Name = "GetInPrompt"
	promptPart.Anchored = true
	promptPart.CanCollide = false
	promptPart.CanQuery = false
	promptPart.CanTouch = false
	promptPart.Transparency = 1
	promptPart.Size = Vector3.new(1, 1, 1)
	promptPart.CFrame = CFrame.new(0, -10000, 0)
	promptPart.Parent = workspace
	prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Drive"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = REACH
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = promptPart
	prompt.Triggered:Connect(function()
		local uid, m = promptUid, promptModel
		if uid and m then
			prompt.Enabled = false
			GetIn.enter(uid, m)
		end
	end)
end

-- The shapes of a car's door are fetched as it's walked up to (or driven, to get out of it), once a car.
local nextDoor = 0
local function wantDoor(id: any)
	if os.clock() < nextDoor then
		return
	end
	nextDoor = os.clock() + 0.25
	local rem = remote()
	if type(id) ~= "string" or not rem or not CarDoor.has(id) then
		return
	end
	-- (Asking whether they're in is what gets them ready to draw.)
	if not CarDoor.ready(id) and not asked[id] then
		asked[id] = true
		task.spawn(function()
			pcall(function()
				rem:InvokeServer("door", { model = id })
			end)
		end)
	end
end

local function stepPrompt()
	local root = rootPart()
	if busy or driving() or skiing() or not TownCamera.isWalking() or not root then
		if not driving() then
			CarDoor.near(nil)
		end
		prompt.Enabled = false
		return
	end
	local best, bestUid, bestModel = REACH, nil, nil
	local function consider(uid: string, m: Model)
		local d = (m:GetPivot().Position - root.Position).Magnitude
		if d < best then
			best, bestUid, bestModel = d, uid, m
		end
	end
	for uid, m in TownLife.cars() do
		consider(uid, m)
	end
	for uid, m in WorldLife.cars() do
		consider(uid, m)
	end
	if left and left.model.Parent then
		consider(left.uid, left.model)
	end
	promptUid, promptModel = bestUid, bestModel
	if not (bestUid and bestModel) then
		CarDoor.near(nil)
		prompt.Enabled = false
		return
	end
	local id = bestModel:GetAttribute("Model")
	local def = if type(id) == "string" then data.carDef(id) else nil
	prompt.ObjectText = if def then def.name else ""
	wantDoor(id)
	CarDoor.near(bestModel, id)
	promptPart.CFrame = bestModel:GetPivot() + Vector3.new(0, 3, 0)
	prompt.Enabled = true
end

---------------------------------------------------------------------------------------------------
-- The buttons: phones get SPRINT/BOOST; everyone gets EXIT while in a car out in the world.

local exitButton: GuiObject? = nil
local leaveButton: GuiObject? = nil
local footButton: GuiObject? = nil -- EXIT on foot (client/FootExit: up on the rooftop parkour)
local photoButton: GuiObject? = nil
local boostButton: GuiObject? = nil
local boostLabel: TextLabel? = nil
local driftButton: GuiObject? = nil
local driftWord: TextLabel? = nil
local driftIcon: TextLabel? = nil
-- The cliff lab's action button (client/LabRide): its picture for each word.
local LAB_ICONS: { [string]: string } = { GLIDE = "☁️", ["LET GO"] = "🧲", BOUNCE = "⬆️", FLIP = "🔄", HORN = "📯" }
local footText = "EXIT"
local placeExitRow: () -> () = function() end

-- EXIT/📸 row, in the HUD's units (client/Hud Race: an 84-wide holder 10 from the right and
-- bottom, its button's side ending 5 above the holder's bottom).
local RACE_BOTTOM = 15 -- the bottom of Race's raised side, from the screen's bottom
local RACE_LEFT = 94 + 12 -- Race's left side, from the screen's right, and a gap
local BTN_DROP = 5 -- Race's raised side
local EXIT_ROW_GAP = 10
local EXIT_ROW_W = 92 + EXIT_ROW_GAP + 48
local LEAVE_W = 150 -- LEAVE RACE, in EXIT's place (its right edge where EXIT's is)
-- A phone in a car (paintButtons): BOOST's size and its corner gap from the right and bottom
-- edges, in screen pixels; EXIT's row goes up to the top-right corner (placeExitRow).
local BOOST_BIG = 88
local THUMB_EDGE = 16
local THUMB_BOTTOM = 18
local CORNER_EDGE = 10 -- EXIT/📸 in the top-right corner on a phone in a car: gap from the top and right, in HUD units

-- The HUD's UIScale (client/Hud's Root), waiting a while for it when `wait`.
local function hudScaleOf(wait: boolean?): UIScale?
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return nil
	end
	local hud = if wait then pg:WaitForChild("Cartopia", 60) else pg:FindFirstChild("Cartopia")
	local root = hud and (if wait then hud:WaitForChild("Root", 60) else hud:FindFirstChild("Root"))
	return root and root:FindFirstChildOfClass("UIScale") :: any
end

-- A menu or a pop-up is up on the HUD (Ui.panel's backdrop, the Cars page, a prize card, the
-- full city map): every full-screen button layer on its Root. The drive buttons step aside under
-- it, as the HUD's own pieces do (client/Hud coverHud): they sat over the menu's sheet on phones.
local function hudRoot(): Instance?
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end
local function hudCovered(): boolean
	local root = hudRoot()
	if not root then
		return false
	end
	for _, c in root:GetChildren() do
		if c:IsA("GuiButton") and c.Visible and c.Size.X.Scale >= 1 and c.Size.Y.Scale >= 1 then
			return true
		end
	end
	return false
end

-- On foot on a phone: Roblox's jump button and SPRINT sit under the right thumb, just left of the
-- HUD's button column, the jump button's bottom level with RACE: the jump button sat on top of the
-- car tile and RACE, and SPRINT floated mid-screen (Kegan, 2026-12-21: aligned, never over the
-- HUD's buttons, natural for the hands). SPRINT goes left of the jump button when that leaves the
-- bottom dock clear, else straight above it. Roblox makes a new jump button on every screen size
-- change (and puts it back in its corner), so each new one is placed again.
local FOOT_GAP = 12
local PAIR_GAP = 14
local footTop: number? = nil -- the pair's top, in the GetIn screen's pixels
local footRight: number? = nil -- the jump button's right edge, on screen
local placingJump = false
local footWatched = setmetatable({}, { __mode = "k" })
local footAgain: () -> () = function() end
local function watchFoot(inst: Instance, prop: string)
	-- One connection per property (keyed by instance alone, only the first property was watched).
	local seen = footWatched[inst]
	if not seen then
		seen = {}
		footWatched[inst] = seen
	end
	if seen[prop] then
		return
	end
	seen[prop] = true
	inst:GetPropertyChangedSignal(prop):Connect(function()
		if not placingJump then
			task.defer(footAgain)
		end
	end)
end
local function jumpButton(): (GuiObject?, GuiObject?)
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local touchGui = pg and pg:FindFirstChild("TouchGui")
	local frame = touchGui and touchGui:FindFirstChild("TouchControlFrame")
	local jump = frame and frame:FindFirstChild("JumpButton")
	if frame and frame:IsA("GuiObject") and jump and jump:IsA("GuiObject") then
		return jump, frame
	end
	return nil, nil
end
local function placeFoot(gui: ScreenGui?, sprint: boolean)
	footTop, footRight = nil, nil
	local root = hudRoot()
	if not (gui and root) then
		return
	end
	-- RACE's left edge and bottom, on screen (the column's widest piece: the tiles over it are
	-- narrower and share its right edge).
	-- While RACE is away (a new player before the tutorial brings it, EDIT, visiting) the pair
	-- still stands where RACE's left edge and foot would be: with no RACE to go by it used to stay
	-- at its old spot mid-screen (Kegan, 2026-12-21: "Bruh").
	local race = root:FindFirstChild("Race")
	if not (race and race:IsA("GuiObject")) then
		return
	end
	watchFoot(race, "AbsolutePosition")
	watchFoot(race, "AbsoluteSize")
	watchFoot(race, "Visible")
	local left, bottom
	if race.Visible and race.AbsoluteSize.X > 0 then
		left, bottom = race.AbsolutePosition.X, race.AbsolutePosition.Y + race.AbsoluteSize.Y
	else
		local r = root :: GuiObject
		local scale = r:FindFirstChildOfClass("UIScale")
		local k = if scale then scale.Scale else 1
		local at, size = r.AbsolutePosition, r.AbsoluteSize
		local w, h = race.Size.X.Offset * k, race.Size.Y.Offset * k
		local x = at.X + race.Position.X.Scale * size.X + race.Position.X.Offset * k - race.AnchorPoint.X * w
		local y = at.Y + race.Position.Y.Scale * size.Y + race.Position.Y.Offset * k - race.AnchorPoint.Y * h
		left, bottom = x, y + h
	end
	local jump, frame = jumpButton()
	local size = if jump and jump.AbsoluteSize.X > 0 then jump.AbsoluteSize.X else 70
	local jumpRight = left - FOOT_GAP
	if jump and frame then
		watchFoot(jump, "Position")
		watchFoot(jump, "AbsoluteSize")
		local f = frame.AbsolutePosition
		local want = UDim2.fromOffset(math.floor(jumpRight - size - f.X + 0.5), math.floor(bottom - size - f.Y + 0.5))
		if jump.AnchorPoint ~= Vector2.zero or jump.Position ~= want then
			placingJump = true
			jump.AnchorPoint = Vector2.zero
			jump.Position = want
			placingJump = false
		end
	end
	local at = gui.AbsolutePosition
	footRight = jumpRight
	footTop = bottom - size - at.Y
	if not (sprint and boostButton) then
		return
	end
	-- SPRINT, the same size: left of the jump button if the bottom dock stays clear, else above it.
	local sprintRight, sprintBottom = jumpRight - size - PAIR_GAP, bottom
	local bar = root:FindFirstChild("BottomBar")
	-- The dock counts even while a menu hides it: the pair is placed once, and when the menu
	-- closed the dock came back with SPRINT 3 px from STORE (Studio, iPhone 16 Pro, 2026-12-21).
	if bar and bar:IsA("GuiObject") then
		watchFoot(bar, "Visible")
		watchFoot(bar, "AbsolutePosition")
		watchFoot(bar, "AbsoluteSize")
	end
	if bar and bar:IsA("GuiObject") and bar.AbsoluteSize.X > 0 then
		local barRight = bar.AbsolutePosition.X + bar.AbsoluteSize.X
		if sprintRight - size < barRight + FOOT_GAP then
			sprintRight, sprintBottom = jumpRight, bottom - size - PAIR_GAP
		end
	end
	boostButton.AnchorPoint = Vector2.new(1, 1)
	boostButton.Size = UDim2.fromOffset(size, size)
	boostButton.Position = UDim2.fromOffset(math.floor(sprintRight - at.X + 0.5), math.floor(sprintBottom - at.Y + 0.5))
	footTop = math.min(footTop, sprintBottom - size - at.Y)
end

local function paintButtons()
	-- (A full-screen place of its own, like the Track Lab's builder, says so with FullScreenUi.)
	local covered = hudCovered() or player:GetAttribute("FullScreenUi") == true
	-- In an experiment DRIFT is its action button, and says so (GLIDE, LET GO, BOUNCE, FLIP).
	local labAction = player:GetAttribute("LabAction") :: string?
	if boostButton then
		-- (Every car runs at one speed in the cliff lab's experiments, client/LabRide: no BOOST there.)
		boostButton.Visible = UserInputService.TouchEnabled and TownCamera.isWalking() and not covered and not (driving() and labAction)
		;(boostButton :: any).BackgroundColor3 = if buttonOn then Color3.fromHex("#ff9100") else Color3.fromHex("#1b1f24")
	end
	if boostLabel then
		boostLabel.Text = if driving() then "BOOST" elseif skiing() then "TUCK" else "SPRINT"
	end
	if driftButton then
		driftButton.Visible = UserInputService.TouchEnabled and driving() and TownCamera.isWalking() and not covered and labAction ~= ""
		if driftWord then
			Ui.setText(driftWord, labAction or "DRIFT")
		end
		if driftIcon then
			Ui.setText(driftIcon, (labAction and LAB_ICONS[labAction]) or "💨")
		end
		;(driftButton :: any).BackgroundColor3 = if driftOn then Color3.fromHex("#2ec5ff") else Color3.fromHex("#1b1f24")
	end
	local inCar = driving() and TownCamera.isWalking() and not TownCamera.isPaused()
	local onSkis = skiing() and TownCamera.isWalking() and not TownCamera.isPaused()
	local racing = (inCar or onSkis) and RaceLock.active()
	if exitButton then
		exitButton.Visible = inCar and not racing and not covered
	end
	if leaveButton then
		leaveButton.Visible = racing and not covered
		local label = leaveButton:FindFirstChildWhichIsA("TextLabel", true)
		if label and racing then
			Ui.setText(label, RaceLock.word())
		end
	end
	local onFoot = not driving() and TownCamera.isWalking() and not TownCamera.isPaused() and FootExit.current() ~= nil
	if footButton then
		footButton.Visible = onFoot and not racing and not covered
		-- (EXIT, or its own words: SKIS OFF.)
		local way = FootExit.current()
		local text = (way and way.text) or "EXIT"
		if text ~= footText then
			footText = text
			local label = footButton:FindFirstChildWhichIsA("TextLabel", true)
			if label then
				Ui.setText(label, text)
			end
			local w = if text == "EXIT" then 92 else LEAVE_W
			footButton.Size = UDim2.fromOffset(w, 48)
			-- (Its right edge stays on the row's: Ui.button turns the anchor to the middle.)
			local at = footButton.Position
			footButton.Position = UDim2.new(1, -math.floor(w * (1 - footButton.AnchorPoint.X) + 0.5), at.Y.Scale, at.Y.Offset)
		end
	end
	if photoButton then
		photoButton.Visible = inCar and not covered
		-- Beside whichever of EXIT and LEAVE RACE shows.
		-- (Worked out from its anchor each time: UIMotion turns that to the middle, and a spot kept
		-- from before put it 24 up and left, its top off a phone's screen: 2026-12-26.)
		local size, anchor = photoButton.Size, photoButton.AnchorPoint
		local right = (if racing then LEAVE_W else 92) + EXIT_ROW_GAP
		photoButton.Position = UDim2.new(1, -right - size.X.Offset * (1 - anchor.X), 1, -size.Y.Offset * (1 - anchor.Y))
	end
	-- A phone in a car: BOOST, DRIFT and EXIT under the right thumb (the town's buttons step
	-- aside meanwhile, client/Hud's phone drive mode); on foot SPRINT keeps its place by Race.
	local thumb = UserInputService.TouchEnabled and inCar
	footTop, footRight = nil, nil
	if boostButton then
		boostButton.Position = if thumb then UDim2.new(1, -THUMB_EDGE, 1, -THUMB_BOTTOM) else UDim2.new(1, -200, 1, -110)
		boostButton.Size = if thumb then UDim2.fromOffset(BOOST_BIG, BOOST_BIG) else UDim2.fromOffset(72, 72)
		boostButton.AnchorPoint = Vector2.new(1, 1)
		if UserInputService.TouchEnabled and not driving() then
			local gui = boostButton.Parent
			placeFoot(if gui and gui:IsA("ScreenGui") then gui else nil, TownCamera.isWalking())
		end
	end
	if driftButton then
		-- (Level with BOOST's middle: its bottom sat 4 below BOOST's and the pair looked
		-- mismatched, Studio phone check 2026-12-25.)
		driftButton.Position = if thumb then UDim2.new(1, -(THUMB_EDGE + BOOST_BIG + 14), 1, -(THUMB_BOTTOM + math.floor((BOOST_BIG - 72) / 2))) else UDim2.new(1, -286, 1, -110)
	end
	if inCar or onFoot or onSkis then
		placeExitRow()
	end
	-- How high the BOOST/DRIFT pair reaches, in screen pixels up from the bottom (0 when they're
	-- away): the top-centre stack keeps its cards above them (client/RacewayHud.layout).
	local top = 0
	for _, b in { boostButton, driftButton } do
		if b and b.Visible then
			top = math.max(top, -b.Position.Y.Offset + b.Size.Y.Offset)
		end
	end
	local root = hudRoot()
	if root and root:GetAttribute("DriveTop") ~= top then
		root:SetAttribute("DriveTop", top)
	end
end

local function makeButtons()
	local gui = Ui.new("ScreenGui", {
		Name = "GetIn",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local touch = UserInputService.TouchEnabled
	local boost = Ui.new("TextButton", {
		Name = "Boost",
		Text = "",
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -200, 1, -110),
		Size = UDim2.fromOffset(72, 72),
		BackgroundColor3 = Color3.fromHex("#1b1f24"),
		BackgroundTransparency = 0.25,
		Visible = false,
		Parent = gui,
	}, { Ui.round(), Ui.stroke(3, Color3.fromHex("#ff9100")) })
	Ui.text({ Text = "⚡", TextSize = 26, Position = UDim2.new(0, 0, 0.5, -26), Size = UDim2.new(1, 0, 0, 32), Parent = boost })
	boostLabel = Ui.text({ Text = "SPRINT", TextSize = 12, Position = UDim2.new(0, 0, 1, -26), Size = UDim2.new(1, 0, 0, 16), Parent = boost })
	boostButton = boost
	local function isPress(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
	end
	boost.InputBegan:Connect(function(input: InputObject)
		if isPress(input) then
			-- In a car: held for boost. On foot: tap to sprint, tap again to walk.
			buttonOn = if driving() or skiing() then true else not buttonOn
			applySpeed()
			paintButtons()
		end
	end)
	boost.InputEnded:Connect(function(input: InputObject)
		if isPress(input) and (driving() or skiing()) then
			buttonOn = false
			applySpeed()
			paintButtons()
		end
	end)
	-- DRIFT, beside BOOST on phones: held to drift.
	local driftB = Ui.new("TextButton", {
		Name = "Drift",
		Text = "",
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -286, 1, -110),
		Size = UDim2.fromOffset(72, 72),
		BackgroundColor3 = Color3.fromHex("#1b1f24"),
		BackgroundTransparency = 0.25,
		Visible = false,
		Parent = gui,
	}, { Ui.round(), Ui.stroke(3, Color3.fromHex("#2ec5ff")) })
	driftIcon = Ui.text({ Text = "💨", TextSize = 26, Position = UDim2.new(0, 0, 0.5, -26), Size = UDim2.new(1, 0, 0, 32), Parent = driftB })
	driftWord = Ui.text({ Text = "DRIFT", TextSize = 12, Position = UDim2.new(0, 0, 1, -26), Size = UDim2.new(1, 0, 0, 16), Parent = driftB })
	driftButton = driftB
	driftB.InputBegan:Connect(function(input: InputObject)
		if isPress(input) then
			driftOn = true
			paintButtons()
		end
	end)
	driftB.InputEnded:Connect(function(input: InputObject)
		if isPress(input) then
			driftOn = false
			paintButtons()
		end
	end)
	-- EXIT and 📸 sit on Race's line (client/Hud): the same raised side and soft shadow as Race,
	-- their bottoms level with its bottom (Race is at the HUD's scale); left/right unchanged.
	local row = Ui.new("Frame", { Name = "ExitRow", AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(EXIT_ROW_W, 48 + BTN_DROP), BackgroundTransparency = 1, Parent = gui })
	local shadow = Ui.button({
		Name = "Exit",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromOffset(92, 48),
		Parent = row,
	}, "red", function()
		task.spawn(GetIn.exit)
	end, { text = "EXIT", textSize = 18, textStroke = 0.6, stroke = 3, drop = BTN_DROP, soft = 4, dark = 0.3 })
	shadow.Visible = false
	exitButton = shadow
	-- LEAVE RACE, in EXIT's place while racing (client/RaceLock): asks first, as the web does
	-- before leaving a race (Confirm's askLeave), then the race ends its own way.
	local leave = Ui.button({
		Name = "LeaveRace",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromOffset(LEAVE_W, 48),
		Parent = row,
	}, "red", function()
		if not RaceLock.asks() then
			RaceLock.leave()
			return
		end
		-- On its own screen over the HUD and these buttons, so the card's backdrop covers them all.
		local over = gui.Parent and gui.Parent:FindFirstChild("LeaveRace") or Ui.new("ScreenGui", {
			Name = "LeaveRace",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			DisplayOrder = 5,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			Parent = gui.Parent,
		})
		if over:FindFirstChild("Confirm") then
			return
		end
		-- An arrival title up now steps aside (and comes back once the box is closed).
		local banner = script.Parent:FindFirstChild("PlaceBanner")
		if banner and banner:IsA("ModuleScript") then
			pcall(function()
				((require :: any)(banner) :: any).yieldFor(0.2)
			end)
		end
		Confirm.ask(over, {
			pref = "askLeave",
			icon = "🏁",
			title = if RaceLock.word() == "LEAVE" then "Leave the last run?" else "Leave the race?",
			ok = "Leave",
			z = 60,
			-- (Room for three lines: 48 cut "Your checkpoints are saved." after "are".)
			bodyHeight = 64,
			body = function(b: Frame)
				Ui.text({ Text = if RaceLock.word() == "LEAVE" then "You go back to the hall and keep your car." elseif skiing() then "You stop the run and keep your skis on." else "You stop racing and keep your car.", Body = true, TextSize = 16, TextWrapped = true, TextColor3 = Ui.INK, ZIndex = 60, Size = UDim2.fromScale(1, 1), Parent = b })
			end,
			onOk = function()
				RaceLock.leave()
			end,
		})
	end, { text = "LEAVE RACE", textSize = 18, textStroke = 0.6, stroke = 3, drop = BTN_DROP, soft = 4, dark = 0.3 })
	leave.Visible = false
	leaveButton = leave
	-- EXIT on foot, in the same spot (client/FootExit: up on the rooftop parkour): asks first, then
	-- takes you back down.
	local foot = Ui.button({
		Name = "FootExit",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromOffset(92, 48),
		Parent = row,
	}, "red", function()
		local way = FootExit.current()
		if not way then
			return
		end
		-- (Taking skis off loses nothing: straight away.)
		if way.quick then
			task.spawn(way.leave)
			return
		end
		local over = gui.Parent and gui.Parent:FindFirstChild("FootExitAsk") or Ui.new("ScreenGui", {
			Name = "FootExitAsk",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			-- (Over the arrival titles, client/PlaceBanner's 40, which also wait while it's open.)
			DisplayOrder = 41,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			Parent = gui.Parent,
		})
		if over:FindFirstChild("Confirm") then
			return
		end
		Confirm.ask(over, {
			pref = "askLeave",
			icon = way.icon,
			title = way.title,
			ok = "Leave",
			z = 60,
			bodyHeight = 48,
			body = function(b: Frame)
				Ui.text({ Text = way.body, Body = true, TextSize = 16, TextWrapped = true, TextColor3 = Ui.INK, ZIndex = 60, Size = UDim2.fromScale(1, 1), Parent = b })
			end,
			onOk = function()
				local now = FootExit.current()
				if now then
					task.spawn(now.leave)
				end
			end,
		})
	end, { text = "EXIT", textSize = 18, textStroke = 0.6, stroke = 3, drop = BTN_DROP, soft = 4, dark = 0.3 })
	foot.Visible = false
	footButton = foot

	-- 📸 beside EXIT (the web's Cruise.tsx camera button while driving your own car): the menus
	-- step aside, Roblox's own capture takes the view and offers to save it (client/ShotMode),
	-- then a white flash and "📸 Photo saved!".
	local note = Ui.text({ Name = "PhotoNote", Text = "", TextSize = 18, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 90), Size = UDim2.fromOffset(240, 36), BackgroundColor3 = Color3.fromHex("#1b2440"), BackgroundTransparency = 0.15, Visible = false, Parent = gui })
	Ui.corner(18).Parent = note
	toast = function(text: string, secs: number?)
		note.Text = text
		note.Size = UDim2.fromOffset(Ui.textWidth(text, 18) + 36, 36)
		note.Visible = true
		local mine = text
		task.delay(secs or 2.2, function()
			if note.Text == mine then
				note.Visible = false
			end
		end)
	end
	local flash = Ui.new("Frame", { Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 10, Parent = gui })
	local photo = Ui.button({
		Name = "Photo",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -(92 + EXIT_ROW_GAP), 1, 0),
		Size = UDim2.fromOffset(48, 48),
		Parent = row,
	}, "white", function()
		task.spawn(ShotMode.save, function(text: string)
			if text == "📸 Picture saved!" then
				text = "📸 Photo saved!"
			end
			toast(text)
		end)
		-- The flash once the picture's taken (it mustn't be in it).
		task.delay(0.3, function()
			flash.BackgroundTransparency = 0.2
			for i = 1, 8 do
				task.wait(0.03)
				flash.BackgroundTransparency = 0.2 + i * 0.1
			end
			flash.BackgroundTransparency = 1
		end)
	end, { text = "📸", textSize = 24, radius = 14, stroke = 3, drop = BTN_DROP, soft = 4, dark = 0.3 })
	photo.Visible = false
	photoButton = photo
	hint = toast
	placeExitRow = function()
		local hudScale = hudScaleOf()
		local s = if hudScale then hudScale.Scale else 1
		-- (Read now, as BOOST/DRIFT do: Studio's phone view turns touch on after load.)
		local touch = UserInputService.TouchEnabled
		-- Left/right as they always were; only the bottom follows Race (at the HUD's scale).
		-- On foot on a phone (the rooftop parkour's EXIT): over the SPRINT/jump pair, right edges level
		-- with the jump button (placeFoot).
		if touch and not driving() and footTop and footRight then
			row.AnchorPoint = Vector2.new(1, 1)
			row.Position = UDim2.fromOffset(math.floor(footRight - gui.AbsolutePosition.X + 0.5), math.floor(footTop - FOOT_GAP + 0.5))
			return
		end
		row.AnchorPoint = Vector2.new(1, 1)
		if touch and driving() and TownCamera.isWalking() then
			-- A phone in a car: up in the top-right corner (Kegan, 2026-12-21), out of the right
			-- thumb's way. This screen sits under Roblox's top bar, so lift it by the bar's height
			-- to the same top line as the HUD's corner pieces; the phone drive HUD keeps that
			-- corner empty (client/Hud DRIVE_HIDE) and the Velora minimap starts lower down.
			local ok, inset = pcall(function()
				return GuiService:GetGuiInset()
			end)
			local barH = if ok and typeof(inset) == "Vector2" then inset.Y else 0
			-- (Measured against the HUD's own screen when it's up: the inset Roblox reports isn't
			-- always how far apart the two screens sit, and the row's top was cut off by the screen's
			-- edge; phone play-through 2026-12-26.)
			local root = hudRoot()
			local hudGui = root and root.Parent
			if hudGui and hudGui:IsA("ScreenGui") and hudGui.AbsoluteSize.Y > 1 then
				barH = gui.AbsolutePosition.Y - hudGui.AbsolutePosition.Y
			end
			-- Edges on the HUD's own corner line (10 HUD units in from the top and right, as the
			-- coin pills and the minimap under it).
			local edge = math.floor(CORNER_EDGE * s + 0.5)
			row.Position = UDim2.new(1, -edge, 0, edge - barH + 48 + BTN_DROP)
			return
		end
		-- Coast to Coast's own race screen (client/CoastHud) has the speed in that corner: over to the left.
		local bare = hudRoot()
		if bare and bare:GetAttribute("BareRace") == true then
			row.AnchorPoint = Vector2.new(0, 1)
			-- (Past the photo button on its left: the screen's edge cut it off, Studio 2026-12-29.)
			row.Position = UDim2.new(0, math.floor(16 * s + 0.5) + 48 + EXIT_ROW_GAP, 1, -math.floor(20 * s + 0.5))
			return
		end
		-- (Clear of RACE at the HUD's scale: on a 1080p screen it grew left past 120 and touched EXIT.)
		row.Position = UDim2.new(1, if touch then -200 else -math.max(120, math.ceil(RACE_LEFT * s)), 1, -math.floor(RACE_BOTTOM * s + 0.5))
	end
	placeExitRow()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeExitRow)
	-- Menus and pop-ups coming and going on the HUD (hudCovered).
	task.spawn(function()
		local pg = player:WaitForChild("PlayerGui")
		local hud = pg:WaitForChild("Cartopia", 60)
		local root = hud and hud:WaitForChild("Root", 60)
		if root then
			local function again()
				task.defer(paintButtons)
			end
			root.ChildAdded:Connect(again)
			root.ChildRemoved:Connect(again)
			again()
		end
	end)
	task.spawn(function()
		-- The HUD's scale arrives once the HUD is built.
		local hudScale = hudScaleOf(true)
		if hudScale then
			hudScale:GetPropertyChangedSignal("Scale"):Connect(placeExitRow)
			placeExitRow()
		end
	end)
end

---------------------------------------------------------------------------------------------------

-- Sets the walking pace again at once (after speedScale changes).
function GetIn.applySpeed()
	applySpeed()
end

-- A short line at the top of the screen.
function GetIn.hint(text: string, secs: number?)
	hint(text, secs)
end

-- (For previews: tools/emulate/clicks.luau OVERLAPS=1 paints the buttons by hand.)
function GetIn.repaint()
	paintButtons()
end

function GetIn.start()
	-- Roblox's touch controls come and go (a new TouchGui, a new jump button on every screen size
	-- change): place each new jump button left of RACE again (placeFoot).
	footAgain = paintButtons
	if UserInputService.TouchEnabled then
		local pg = player:WaitForChild("PlayerGui")
		local function watchTouch(touchGui: Instance)
			task.spawn(function()
				local frame = touchGui:WaitForChild("TouchControlFrame", 30)
				if frame then
					frame.ChildAdded:Connect(function(c)
						if c.Name == "JumpButton" then
							task.defer(paintButtons)
						end
					end)
					task.defer(paintButtons)
				end
			end)
		end
		local touchGui = pg:FindFirstChild("TouchGui")
		if touchGui then
			watchTouch(touchGui)
		end
		pg.ChildAdded:Connect(function(c)
			if c.Name == "TouchGui" then
				watchTouch(c)
			end
		end)
	end
	CarDrive.start(boosting, drifting)
	Skiing.start(boosting)
	player:GetAttributeChangedSignal("LabAction"):Connect(paintButtons)
	player:GetAttributeChangedSignal("Ski"):Connect(function()
		buttonOn = false
		paintButtons()
	end)
	makePrompt()
	makeButtons()
	TownCamera.onWalking(function(on: boolean)
		if not on then
			-- Back to the town view: the town car goes back to the traffic, the sprint stops.
			-- (A car left parked stays where it is, for when they're back out in the world.)
			if riding then
				source(riding).give(riding)
				riding = nil
			end
			buttonOn = false
		end
		paintButtons()
	end)
	player:GetAttributeChangedSignal("FullScreenUi"):Connect(function()
		paintButtons()
	end)
	-- An island rental (server/IslandRentals) took the place of the car they got in: getting out
	-- of it parks nothing, and nothing goes back to the traffic.
	player:GetAttributeChangedSignal("Rental"):Connect(function()
		if player:GetAttribute("Rental") ~= nil and riding then
			source(riding).give(riding)
			riding = nil
			ridingColor = nil
			changed()
		end
	end)
	player:GetAttributeChangedSignal("Driving"):Connect(function()
		if not driving() then
			buttonOn = false
			driftOn = false
		elseif not driftHinted and TownCamera.isWalking() then
			-- The first drive this visit: how to drift. The very first drive ever (a new player)
			-- also says how to drive and where to head, one line at a time.
			driftHinted = true
			local touch = UserInputService.TouchEnabled
			local pad = UserInputService.GamepadEnabled and not touch and not UserInputService.KeyboardEnabled
			local drift = if touch then "💨 Hold DRIFT to slide round corners" elseif pad then "💨 Hold R1 to drift" else "💨 Hold SPACE to drift"
			local lines = { { drift, 2.2 } }
			if roadHints or (Prefs.loaded and not Prefs.seen("first-drive")) then
				roadHints = false
				Prefs.seeTip("first-drive")
				lines = {
					{ if touch then "🕹️ Stick to drive, BOOST for speed" elseif pad then "🎮 Left stick to drive" else "🚗 W A S D to drive   hold SHIFT to boost", 4 },
					{ drift, 3.5 },
					{ "🪧 Follow the road signs to the Hub and Velora City", 4 },
					-- (On a phone the dock steps aside while you drive: Hud DRIVE_HIDE.)
					{ if touch then "🗺️ Hop out and tap MAP to jump to the Hub or the Raceway" elseif pad then "🗺️ MAP jumps you to the Hub or the Raceway" else "🗺️ Press M for the map: jump to the Hub or the Raceway", 3.5 },
				}
			end
			-- Said as the HUD's own toasts (client/Hud): sized to the screen, wrapped, under the
			-- top-centre stack. The photo note's single line ran off a phone's screen and under
			-- the corner cards ("Follow the road signs..." cut off, 2026-12-21 phone play-through).
			local say = hint
			local okHud, Hud = pcall(function()
				return require(script.Parent:WaitForChild("Hud")) :: any
			end)
			if okHud and Hud.toast then
				say = function(text: string, _secs: number?)
					Hud.toast(text)
				end
			end
			task.spawn(function()
				task.wait(1.5)
				-- (On a race's grid: how to drive, not where to go. "Follow the road signs" came up
				-- in the middle of a new player's first race, phone play-through 2026-12-26. The
				-- way round the world is said on their first drive out of a race.)
				if #lines > 2 and RaceLock.active() then
					lines = { lines[1], lines[2] }
					driftHinted = false
					roadHints = true
				end
				for i, line in lines do
					-- (Not over an open menu: toasts sit low then, and "Hop out and tap MAP" covered
					-- the race card's green start button, Studio replay 2026-12-26.)
					while driving() and MenuTouch.open() do
						task.wait(0.5)
					end
					-- (A race from here on: where to go in the world can wait for the next drive.)
					if not driving() or (i > 2 and RaceLock.active()) then
						return
					end
					say(line[1], line[2])
					task.wait(line[2] + 0.4)
				end
			end)
		end
		applySpeed()
		paintButtons()
	end)
	-- (A business treat's Snack starts, and later ends: the sprint follows.)
	player:GetAttributeChangedSignal("Snack"):Connect(function()
		applySpeed()
		local snack = player:GetAttribute("Snack")
		if type(snack) == "number" then
			task.delay(math.max(0, snack - workspace:GetServerTimeNow()) + 0.5, applySpeed)
		end
	end)
	player.CharacterAdded:Connect(function(character: Model)
		character:WaitForChild("Humanoid", 10)
		if riding then
			source(riding).give(riding)
			riding = nil
		end
		applySpeed()
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
			shiftHeld = true
			applySpeed()
		elseif (input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonR1) and not UserInputService:GetFocusedTextBox() then
			-- (Roblox's own jump action claims Space, so it comes in "processed"; the car can't
			-- jump anyway.)
			spaceHeld = true
		elseif input.KeyCode == Enum.KeyCode.E and not processed and driving() and TownCamera.isWalking() and not TownCamera.isPaused() then
			task.spawn(GetIn.exit)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
			shiftHeld = false
			applySpeed()
		elseif input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonR1 then
			spaceHeld = false
		end
	end)
	local wasPaused = TownCamera.isPaused()
	local nextOwnCheck = 0
	RunService.RenderStepped:Connect(function()
		stepPrompt()
		local ridden = CarDrive.drawn()
		if ridden then
			-- (Nearly standing still, you may be about to get out.)
			local id, root = ridden:GetAttribute("Model"), rootPart()
			wantDoor(id)
			CarDoor.near(if root and not busy and root.AssemblyLinearVelocity.Magnitude < 6 then ridden else nil, id)
		end
		if left then
			if not left.model.Parent then
				-- (Gone with the world it stood in.)
				left = nil
				changed()
			else
				-- The town's (or road's) own copy stays hidden while this one's parked: streamed
				-- back in, a town car comes back at its lot.
				local own = source(left.uid).modelOf(left.uid)
				if own and own:GetPivot().Position.Y > HIDDEN.Position.Y + 1 then
					own:PivotTo(HIDDEN)
				end
				-- Sold, traded or given away: it goes.
				if not string.find(left.uid, "^visitor:") and os.clock() >= nextOwnCheck then
					nextOwnCheck = os.clock() + 2
					if not ownsCar(left.uid) then
						giveBack()
						tell("gone")
					end
				end
			end
		end
		-- Another screen took the camera or gave it back: EXIT hides or shows.
		if TownCamera.isPaused() ~= wasPaused then
			wasPaused = TownCamera.isPaused()
			paintButtons()
			changed()
		end
	end)
	FootExit.onChange(paintButtons)
	RaceLock.onChange(function()
		paintButtons()
		-- (It ended while LEAVE was asking: nothing left to ask.)
		local pg = player:FindFirstChildOfClass("PlayerGui")
		local over = pg and pg:FindFirstChild("LeaveRace")
		local box = over and over:FindFirstChild("Confirm")
		if box and not RaceLock.active() then
			box:Destroy()
		end
		-- (The car picker's tile hides in a race.)
		changed()
	end)
	paintButtons()
end

return GetIn
