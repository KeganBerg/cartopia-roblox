--!strict
-- Getting in any car on foot, and out again (server/GetIn). Out in the world and not in a car, a
-- "Drive" prompt (E, or a tap on phones) shows over the nearest car, in town (TownLife), on the
-- roads between the plots (WorldLife) or parked; the
-- car then drives like the DRIVE button's (server/Drive, with the feel in client/CarDrive). E or
-- the EXIT button gets out on foot, and the car drives itself off slowly: in the player's town to
-- the nearest road and on with the traffic; elsewhere to the verge of the nearest road, where it
-- stays parked until the player walks well away, then rejoins the traffic.
--
-- Calling your own car on foot (server/GetIn "spawn", shared/CarCall): GetIn.spawn(uid) from the
-- CARS menu's DRIVE button, and V or the car tile over RACE (GetIn.call) for the car you left, or
-- else the last one you drove, or else your race car. It pulls up on the nearest clear road beside
-- you, facing the way the camera looks, and you're in it. One car out at a time; 10 s between calls.
--
-- Also Shift: a sprint on foot and a boost in a car, held (and the drag race's boost, DragStrip).
-- Phones get a SPRINT/BOOST button for it: tap to sprint on foot, hold to boost. Shift lock is off
-- (default.project.json EnableMouseLockOption) so Shift is free for this.

local PathfindingService = game:GetService("PathfindingService")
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
local ShotMode = require(script.Parent.ShotMode) :: any
local store = require(Game:WaitForChild("store")) :: any
local raceCar = require(Game:WaitForChild("raceCar")) :: any
local CarCall = require(Shared:WaitForChild("CarCall")) :: any
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Landscape = require(Shared:WaitForChild("Landscape")) :: any

-- Where the cars come from: the town's traffic, and the roads between the plots. Road cars'
-- uids start "visitor:road:".
local function source(uid: string): any
	return if string.find(uid, "^visitor:road:") then WorldLife else TownLife
end

local GetIn = {}
-- How much faster than normal the player walks (the admin panel's speed, for testing).
GetIn.speedScale = 1

local player = Players.LocalPlayer

local WALK = 16
local SPRINT = 26
local REACH = 14 -- how close to a car the prompt shows
local GIVE_BACK = 160 -- walk this far from a car you left and it rejoins the traffic
local AWAY = 9 -- a car left out drives itself off this slowly (studs a second)...
local AWAY_TURN = 1.3 -- ...turning at most this fast (radians a second)
local AWAY_GIVE_UP = 45 -- seconds: still not there, it's simply put there

local shiftHeld = false
local buttonOn = false
-- Drift (client/CarDrive): Space or a pad's R1 held, or the phone's DRIFT button.
local spaceHeld = false
local driftOn = false
local driftHinted = false
local hint: (string) -> () = function() end
-- The uid of the town car the player is in (nil on foot, or in their race car from DRIVE).
local riding: string? = nil
-- The car last got out of, left parked.
local left: { uid: string, at: Vector3 }? = nil
-- The car last got out of driving itself off: to the nearest road in town, where it rejoins the
-- traffic, or out in the world to the verge of the nearest road, where it parks.
type Away = {
	uid: string,
	model: Model,
	pos: Vector3,
	yaw: number, -- car models face +Z: the nose points (sin yaw, 0, cos yaw)
	speed: number,
	points: { Vector3 }?, -- the way there, once worked out
	i: number,
	park: CFrame?, -- where it parks (nil: it rejoins the town's traffic at the last point)
	since: number,
}
local away: Away? = nil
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
local toast: (string) -> () = function(_text: string) end

local function boosting(): boolean
	return shiftHeld or buttonOn
end

local function driving(): boolean
	return player:GetAttribute("Driving") == true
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

-- Walking pace, sped up while Shift or the button is down. In a car, client/CarDrive sets the
-- speed every step (and reads boosting()).
local function applySpeed()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid or driving() then
		return
	end
	if TownCamera.isWalking() then
		humanoid.WalkSpeed = (if boosting() then SPRINT else WALK) * GetIn.speedScale
	end
end

local function giveBack()
	away = nil
	if left then
		source(left.uid).give(left.uid)
		left = nil
		changed()
	end
end

-- Leaves car `uid` at `at` (nose along +Z), then sends it off on its own: in the player's town to
-- the nearest road, where it carries on with the traffic; anywhere else to the verge of the
-- nearest road between the plots, where it parks.
local function park(uid: string, at: CFrame)
	local m = source(uid).take(uid)
	if m then
		m:PivotTo(at)
	end
	left = { uid = uid, at = at.Position }
	away = nil
	changed()
	if not m then
		return
	end
	local road = TownLife.roadNear(at.Position)
	local target: Vector3?, spot: CFrame? = nil, nil
	if road then
		target = road
		-- A road car left in town parks at the roadside there; a town car rejoins its traffic.
		spot = if source(uid) == WorldLife then CFrame.new(road) * at.Rotation else nil
	else
		spot = WorldLife.roadsideNear(at.Position)
		target = spot and spot.Position
	end
	if not target then
		return
	end
	local nose = at.ZVector
	local trip: Away = {
		uid = uid,
		model = m,
		pos = at.Position,
		yaw = math.atan2(nose.X, nose.Z),
		speed = 0,
		points = nil,
		i = 1,
		park = spot,
		since = os.clock(),
	}
	away = trip
	-- The way round fences and buildings, worked out in the background; straight there if none.
	task.spawn(function()
		local points = { target :: Vector3 }
		local ok, path = pcall(function()
			local p = PathfindingService:CreatePath({ AgentRadius = 7, AgentHeight = 6, AgentCanJump = false, AgentCanClimb = false, WaypointSpacing = 14 })
			p:ComputeAsync(at.Position + Vector3.new(0, 2, 0), (target :: Vector3) + Vector3.new(0, 2, 0))
			return p
		end)
		if ok and path and path.Status == Enum.PathStatus.Success then
			local list = {}
			for _, w in path:GetWaypoints() do
				table.insert(list, w.Position)
			end
			if #list > 0 then
				points = list
			end
		end
		if away == trip then
			trip.points = points
		end
	end)
end

local function groundUnder(p: Vector3, skip: { Instance }): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	params.RespectCanCollide = true
	local hit = workspace:Raycast(p + Vector3.new(0, 25, 0), Vector3.new(0, -80, 0), params)
	return hit and hit.Position.Y
end

local function arrive(trip: Away)
	away = nil
	if trip.park then
		trip.model:PivotTo(trip.park)
		if left and left.uid == trip.uid then
			left.at = trip.park.Position
		end
	else
		-- Back on the town's roads: it carries on with the traffic.
		giveBack()
	end
end

-- Moves the car driving itself off on by dt: a slow, car-like drive along the way there.
local function stepAway(dt: number)
	local trip = away
	if not trip or not trip.points then
		return
	end
	if not trip.model.Parent or os.clock() - trip.since > AWAY_GIVE_UP then
		arrive(trip)
		return
	end
	local points = trip.points :: { Vector3 }
	local goal = points[trip.i]
	local to = Vector3.new(goal.X - trip.pos.X, 0, goal.Z - trip.pos.Z)
	local last = trip.i >= #points
	if to.Magnitude < (if last then 3 else 7) then
		trip.i += 1
		if trip.i > #points then
			arrive(trip)
			return
		end
		return
	end
	local want = math.atan2(to.X, to.Z)
	local diff = (want - trip.yaw + math.pi) % (2 * math.pi) - math.pi
	trip.yaw += math.clamp(diff, -AWAY_TURN * dt, AWAY_TURN * dt)
	-- Pull away gently, slow for sharp turns and coming up to the end.
	local cap = AWAY * math.max(0.35, math.cos(diff)) * (if last then math.clamp(to.Magnitude / 15, 0.3, 1) else 1)
	trip.speed = math.min(trip.speed + 6 * dt, cap)
	local nose = Vector3.new(math.sin(trip.yaw), 0, math.cos(trip.yaw))
	local pos = trip.pos + nose * trip.speed * dt
	local skip: { Instance } = { trip.model }
	if player.Character then
		table.insert(skip, player.Character)
	end
	local y = groundUnder(pos, skip)
	trip.pos = Vector3.new(pos.X, y or pos.Y, pos.Z)
	trip.model:PivotTo(CFrame.new(trip.pos) * CFrame.Angles(0, trip.yaw, 0))
	if left and left.uid == trip.uid then
		left.at = trip.pos
	end
end

function GetIn.enter(uid: string, model: Model)
	local rem = remote()
	if busy or driving() or not rem then
		return
	end
	busy = true
	if left and left.uid ~= uid then
		giveBack()
	end
	local cf = model:GetPivot()
	source(uid).take(uid)
	local ok, good = pcall(function()
		return rem:InvokeServer("enter", { uid = uid, model = model:GetAttribute("Model"), color = model:GetAttribute("Color"), cf = cf })
	end)
	busy = false
	if not (ok and good == true) then
		if not (left and left.uid == uid) then
			source(uid).give(uid)
		end
		return
	end
	if left and left.uid == uid then
		left = nil
		away = nil
	end
	-- The town's copy hides while the player drives the real one.
	model:PivotTo(CFrame.new(0, -10000, 0))
	riding = uid
	if not string.find(uid, "^visitor:") then
		lastOwn = uid
	end
	applySpeed()
	changed()
end

-- Out of the car, on foot beside it (only out in the world: TOWN goes home instead).
function GetIn.exit()
	local rem = remote()
	if busy or not driving() or not rem then
		return
	end
	busy = true
	local ok, good, at, uid = pcall(function()
		return rem:InvokeServer("exit")
	end)
	busy = false
	local was = riding
	riding = nil
	if ok and good == true and typeof(at) == "CFrame" and type(uid) == "string" and uid == was then
		park(uid, at)
	elseif was then
		source(was).give(was)
	end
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
		-- In Meridian City and the far land (built here on the client: the server has no ground or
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

-- Calls one of your own cars to you and sits you in it. Returns whether it came.
function GetIn.spawn(uid: string): boolean
	local rem = remote()
	local root = rootPart()
	if busy or not rem or not root or not TownCamera.isWalking() then
		return false
	end
	if driving() and riding == uid then
		return false
	end
	local wait = CarCall.wait(lastCall, os.clock())
	if wait > 0 then
		toast(CarCall.why("wait", wait))
		return false
	end
	busy = true
	local spots = spotsNear(root)
	local ok, good, why, secs = pcall(function()
		return rem:InvokeServer("spawn", { uid = uid, spots = spots })
	end)
	busy = false
	if not (ok and good == true) then
		toast(CarCall.why(if ok then why else nil, if ok then secs else nil))
		return false
	end
	lastCall = os.clock()
	-- One car out at a time: the one you were in, or left out, goes back to the town's traffic.
	if riding and riding ~= uid then
		source(riding).give(riding)
	end
	if left and left.uid ~= uid then
		giveBack()
	end
	left = nil
	away = nil
	-- The town's copy of this car hides while you drive the real one.
	local m = TownLife.take(uid)
	if m then
		m:PivotTo(CFrame.new(0, -10000, 0))
	end
	riding = uid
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

-- V / the car tile: your car, to you.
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

local function stepPrompt()
	local root = rootPart()
	if busy or driving() or not TownCamera.isWalking() or not root then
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
	if left then
		local m = source(left.uid).modelOf(left.uid)
		if m then
			consider(left.uid, m)
		end
	end
	promptUid, promptModel = bestUid, bestModel
	if not (bestUid and bestModel) then
		prompt.Enabled = false
		return
	end
	local id = bestModel:GetAttribute("Model")
	local def = if type(id) == "string" then data.carDef(id) else nil
	prompt.ObjectText = if def then def.name else ""
	promptPart.CFrame = bestModel:GetPivot() + Vector3.new(0, 3, 0)
	prompt.Enabled = true
end

---------------------------------------------------------------------------------------------------
-- The buttons: phones get SPRINT/BOOST; everyone gets EXIT while in a car out in the world.

local exitButton: GuiObject? = nil
local photoButton: GuiObject? = nil
local boostButton: GuiObject? = nil
local boostLabel: TextLabel? = nil
local driftButton: GuiObject? = nil
local placeExitRow: () -> () = function() end

-- EXIT/📸 row, in the HUD's units (client/Hud Race: an 84-wide holder 10 from the right and
-- bottom, its button's side ending 5 above the holder's bottom).
local RACE_BOTTOM = 15 -- the bottom of Race's raised side, from the screen's bottom
local BTN_DROP = 5 -- Race's raised side
local EXIT_ROW_GAP = 10
local EXIT_ROW_W = 92 + EXIT_ROW_GAP + 48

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

local function paintButtons()
	if boostButton then
		boostButton.Visible = UserInputService.TouchEnabled and TownCamera.isWalking()
		;(boostButton :: any).BackgroundColor3 = if buttonOn then Color3.fromHex("#ff9100") else Color3.fromHex("#1b1f24")
	end
	if boostLabel then
		boostLabel.Text = if driving() then "BOOST" else "SPRINT"
	end
	if driftButton then
		driftButton.Visible = UserInputService.TouchEnabled and driving() and TownCamera.isWalking()
		;(driftButton :: any).BackgroundColor3 = if driftOn then Color3.fromHex("#2ec5ff") else Color3.fromHex("#1b1f24")
	end
	if exitButton then
		exitButton.Visible = driving() and TownCamera.isWalking()
	end
	if photoButton then
		photoButton.Visible = driving() and TownCamera.isWalking()
	end
	if exitButton and exitButton.Visible then
		placeExitRow()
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
	Ui.text({ Text = "⚡", TextSize = 26, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 32), Parent = boost })
	boostLabel = Ui.text({ Text = "SPRINT", TextSize = 12, Position = UDim2.new(0, 0, 1, -26), Size = UDim2.new(1, 0, 0, 16), Parent = boost })
	boostButton = boost
	local function isPress(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
	end
	boost.InputBegan:Connect(function(input: InputObject)
		if isPress(input) then
			-- In a car: held for boost. On foot: tap to sprint, tap again to walk.
			buttonOn = if driving() then true else not buttonOn
			applySpeed()
			paintButtons()
		end
	end)
	boost.InputEnded:Connect(function(input: InputObject)
		if isPress(input) and driving() then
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
	Ui.text({ Text = "💨", TextSize = 26, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 32), Parent = driftB })
	Ui.text({ Text = "DRIFT", TextSize = 12, Position = UDim2.new(0, 0, 1, -26), Size = UDim2.new(1, 0, 0, 16), Parent = driftB })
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

	-- 📸 beside EXIT (the web's Cruise.tsx camera button while driving your own car): the menus
	-- step aside, Roblox's own capture takes the view and offers to save it (client/ShotMode),
	-- then a white flash and "📸 Photo saved!".
	local note = Ui.text({ Name = "PhotoNote", Text = "", TextSize = 18, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 90), Size = UDim2.fromOffset(240, 36), BackgroundColor3 = Color3.fromHex("#1b2440"), BackgroundTransparency = 0.15, Visible = false, Parent = gui })
	Ui.corner(18).Parent = note
	toast = function(text: string)
		note.Text = text
		note.Size = UDim2.fromOffset(Ui.textWidth(text, 18) + 36, 36)
		note.Visible = true
		local mine = text
		task.delay(2.2, function()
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
		-- Left/right as they always were; only the bottom follows Race (at the HUD's scale).
		row.Position = UDim2.new(1, if touch then -200 else -120, 1, -math.floor(RACE_BOTTOM * s + 0.5))
	end
	placeExitRow()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeExitRow)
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

function GetIn.start()
	CarDrive.start(boosting, drifting)
	makePrompt()
	makeButtons()
	TownCamera.onWalking(function(on: boolean)
		if not on then
			-- Back to the town view: the town car goes back to the traffic, the sprint stops.
			if riding then
				source(riding).give(riding)
				riding = nil
			end
			giveBack()
			buttonOn = false
		end
		paintButtons()
	end)
	player:GetAttributeChangedSignal("Driving"):Connect(function()
		if not driving() then
			buttonOn = false
			driftOn = false
		elseif not driftHinted and TownCamera.isWalking() then
			-- The first drive this visit: how to drift.
			driftHinted = true
			task.delay(1.5, function()
				if driving() then
					hint(if UserInputService.TouchEnabled then "💨 Hold DRIFT to slide round corners" else "💨 Hold SPACE to drift")
				end
			end)
		end
		applySpeed()
		paintButtons()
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
		elseif input.KeyCode == Enum.KeyCode.E and not processed and driving() and TownCamera.isWalking() then
			task.spawn(GetIn.exit)
		elseif input.KeyCode == Enum.KeyCode.V and not processed and GetIn.canCall() then
			task.spawn(GetIn.call)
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
	RunService.RenderStepped:Connect(function(dt: number)
		stepPrompt()
		stepAway(math.min(dt, 0.1))
		local root = rootPart()
		if left and not away and not driving() and root and (root.Position - left.at).Magnitude > GIVE_BACK then
			giveBack()
		end
	end)
	paintButtons()
end

return GetIn
