--!strict
-- The lifts in the tall towers' lobbies (Velora City and Downtown Highvale): press E at a lift's
-- call panel and pick a floor (Panels/Lift); the screen dips to black, the floor is built (shared/
-- Floors) inside the tower at its real height, and you step out of the lift there, looking out over
-- the city. The lift on every floor goes on to any other, the roof or back down to the lobby.
--
-- Only the floor you're on is ever built, on your own screen: while you're up there, the tower's own
-- body around it lets you through and casts no shadow on it (it isn't drawn from inside anyway, so
-- the floor's glass looks straight out), and anything standing on the roof where the roof terrace
-- goes is hidden. All of it comes back the moment you leave the floor, by lift or any other way.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Downtown = require(Shared:WaitForChild("Downtown")) :: any
local Landscape = require(Shared:WaitForChild("Landscape")) :: any
local Floors = require(Shared:WaitForChild("Floors")) :: any
local Interiors = require(Shared:WaitForChild("Interiors")) :: any
local SeasonDress = require(Shared:WaitForChild("SeasonDress")) :: any
local SEASON = (require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any).SEASON
local HomeView = require(script.Parent:WaitForChild("HomeView")) :: any

local InsidePeople = require(script.Parent:WaitForChild("InsidePeople"))
local TowerTrims = require(script.Parent:WaitForChild("TowerTrims"))

local Lifts = {}
-- (client/Story sets it: whether the floor at (x, y, z) is where the mission under way wants you.)
Lifts.wantAt = nil :: ((x: number, y: number, z: number) -> boolean)?

type Tower = { unit: any, yaw: number, base: number, top: number, segs: { { number } }, floors: { any }? }
type Here = { tower: Tower, index: number, model: Model?, frame: CFrame?, hidden: { [BasePart]: { any } }, watch: RBXScriptConnection?, zoom: number? }

local me = Players.LocalPlayer
local here: Here? = nil
local busy = false

local function root(): BasePart?
	local c = me.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function floorsOf(t: Tower): { any }
	if not t.floors then
		t.floors = Floors.plan(t, t.unit.seed)
	end
	return t.floors :: { any }
end

-- A black screen to ride the lift behind.
local fade: Frame? = nil
local function dip(to: number, time: number)
	if not fade then
		local gui = Instance.new("ScreenGui")
		gui.Name = "LiftFade"
		gui.IgnoreGuiInset = true
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 50
		local f = Instance.new("Frame")
		f.BackgroundColor3 = Color3.new(0, 0, 0)
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.Size = UDim2.fromScale(1, 1)
		f.Parent = gui
		gui.Parent = me:WaitForChild("PlayerGui")
		fade = f
	end
	local tween = TweenService:Create(fade :: Frame, TweenInfo.new(time, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { BackgroundTransparency = to })
	tween:Play()
	tween.Completed:Wait()
end

-- Put back what this floor hid or let through, and take the floor away.
local INDOOR_ZOOM = 14 -- the walking camera's furthest on a tower floor

-- On a storey the camera stays inside its glass and under its ceiling: Roblox's camera passes
-- through see-through glass, so near a window it would swing outside and look back in. Run just
-- after the camera's own update; f: the floor (W, D), frame: its frame.
local function keepIn(frame: CFrame, f: any)
	local hw, hd, top = f.W / 2 - 0.8, f.D / 2 - 0.8, Floors.H - 0.5
	RunService:BindToRenderStep("LiftsKeepIn", Enum.RenderPriority.Camera.Value + 2, function()
		local cam = workspace.CurrentCamera
		-- (Not a scripted camera: furnishing's view from over the flat, the telescope.)
		if not cam or cam.CameraType == Enum.CameraType.Scriptable then
			return
		end
		local cf = cam.CFrame
		local p = frame:PointToObjectSpace(cf.Position)
		local q = Vector3.new(math.clamp(p.X, -hw, hw), math.clamp(p.Y, 0.5, top), math.clamp(p.Z, -hd, hd))
		if q ~= p then
			cam.CFrame = CFrame.new(frame:PointToWorldSpace(q)) * cf.Rotation
		end
	end)
end

local function leave()
	local h = here
	if not h then
		return
	end
	here = nil
	RunService:UnbindFromRenderStep("LiftsKeepIn")
	pcall(HomeView.left)
	if h.zoom and me.CameraMaxZoomDistance == INDOOR_ZOOM then
		me.CameraMaxZoomDistance = h.zoom
	end
	if h.watch then
		h.watch:Disconnect()
	end
	for part, was in h.hidden do
		if part.Parent then
			part.CanCollide = was[1]
			part.CastShadow = was[2]
			part.LocalTransparencyModifier = was[3]
		end
	end
	if h.model then
		h.model:Destroy()
	end
end

local pick: (Tower, string) -> ()
-- Every tower with lifts, by its lobby's seed (filled once the world's up).
local all: { [number]: Tower } = {}

-- On the roof: everything the city draws on and round the tower's top (client/Horizon's cornice
-- slab, client/Farmland's roof plant, coping, tanks and the tower's warning lamps) is hidden and let
-- through, so the roof you see is the one you stand on (shared/Rooftops builds its own parapet and
-- plant). Most of those parts can't be found by a spatial query (CanQuery off), so the whole
-- workspace is looked through once, and parts drawn later while you're up here (streamed detail)
-- are caught as they come. Only the tower's mast and spire stay: they rise out of the lift's hut.
local KEEP = { Spire = true, Mast = true, Light = true }
local function hideRoof(frame: CFrame, f: any, mine: Instance, hidden: { [BasePart]: { any } }): RBXScriptConnection
	local hw, hd = f.W / 2 + 7, f.D / 2 + 7
	local function check(d: Instance)
		if not d:IsA("BasePart") or d:IsA("Terrain") or not d.Anchored or hidden[d] or KEEP[d.Name] or d:IsDescendantOf(mine) then
			return
		end
		-- (Things other features put on a roof on purpose, such as a parkour run's course, carry
		-- the RoofKeep attribute, on the part or a model or folder it's in: never hidden.)
		local a: Instance? = d
		while a and a ~= workspace do
			if a:GetAttribute("RoofKeep") then
				return
			end
			a = a.Parent
		end
		local cf = frame:ToObjectSpace(d.CFrame)
		local s = d.Size / 2
		local p = cf.Position
		local ex = math.abs(cf.XVector.X) * s.X + math.abs(cf.YVector.X) * s.Y + math.abs(cf.ZVector.X) * s.Z
		local ey = math.abs(cf.XVector.Y) * s.X + math.abs(cf.YVector.Y) * s.Y + math.abs(cf.ZVector.Y) * s.Z
		local ez = math.abs(cf.XVector.Z) * s.X + math.abs(cf.YVector.Z) * s.Y + math.abs(cf.ZVector.Z) * s.Z
		-- (Over the roof's top, 0.3 up to the hut's roof; the tower's own body ends at 0. A landmark
		-- tower's crown goes all the way up: half of it would hang in the air.)
		if p.Y + ey < 0.3 or (p.Y - ey > 14 and d.Name ~= "TowerCrown") or math.abs(p.X) - ex > hw or math.abs(p.Z) - ez > hd then
			return
		end
		hidden[d] = { d.CanCollide, d.CastShadow, d.LocalTransparencyModifier }
		d.CanCollide = false
		d.CastShadow = false
		d.LocalTransparencyModifier = 1
	end
	for _, d in workspace:GetDescendants() do
		check(d)
	end
	-- (A new part is looked at once whoever made it has placed it, unless you've left by then.)
	local conn: RBXScriptConnection
	conn = workspace.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			task.defer(function()
				if conn.Connected then
					check(d)
				end
			end)
		end
	end)
	return conn
end

local function prompt(part: BasePart, t: Tower, label: string)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = "Ride"
	p.ObjectText = "Lift"
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.HoldDuration = 0
	p.MaxActivationDistance = 9
	p.RequiresLineOfSight = false
	p.Triggered:Connect(function()
		pick(t, label)
	end)
	p.Parent = part
end

-- The floor counter while you ride: the floors you pass tick by in the middle of the dark screen.
local counter: TextLabel? = nil
local function count(labels: { string }, time: number)
	local f = fade
	if not f then
		return
	end
	if not counter then
		local l = Instance.new("TextLabel")
		l.Name = "Floor"
		l.BackgroundTransparency = 1
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.fromScale(0.5, 0.5)
		l.Size = UDim2.fromScale(0.5, 0.22)
		l.Text = ""
		l.TextScaled = true
		l.TextColor3 = Color3.fromHex("#ffe082")
		l.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
		local size = Instance.new("UITextSizeConstraint")
		size.MaxTextSize = 120
		size.Parent = l
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.Color = Color3.fromHex("#3e2723")
		stroke.Parent = l
		l.Parent = f
		counter = l
	end
	local l = counter :: TextLabel
	local stroke = l:FindFirstChildOfClass("UIStroke")
	l.TextTransparency = 0
	if stroke then
		stroke.Transparency = 0
	end
	local step = math.max(0.07, time / math.max(1, #labels))
	for _, label in labels do
		l.Text = label
		task.wait(step)
	end
end
local function hideCount()
	local l = counter
	if not l then
		return
	end
	local info = TweenInfo.new(0.2, Enum.EasingStyle.Sine)
	TweenService:Create(l, info, { TextTransparency = 1 }):Play()
	local stroke = l:FindFirstChildOfClass("UIStroke")
	if stroke then
		TweenService:Create(stroke, info, { Transparency = 1 }):Play()
	end
	task.wait(0.2)
end

-- The labels from floor index a to b, the lobby being "G".
local function between(t: Tower, a: number, b: number): { string }
	local list = floorsOf(t)
	local out = {}
	local step = if b >= a then 1 else -1
	for i = a, b, step do
		table.insert(out, if i == 0 then "G" else list[i].label)
	end
	return out
end

-- The lift you step out of opens: its two doors slide apart onto the lit car behind, stay open a
-- moment and slide shut. (The doors of the pair nearest where you stand, in the floor or lobby.)
local function open(container: Instance, near: Vector3): boolean
	local doors: { BasePart } = {}
	local frames: { BasePart } = {}
	for _, d in container:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Name == "LiftDoor" then
				table.insert(doors, d)
			elseif d.Name == "LiftFrame" then
				table.insert(frames, d)
			end
		end
	end
	local best: BasePart?, far = nil, math.huge
	for _, fr in frames do
		local dist = (fr.Position - near).Magnitude
		if dist < far then
			best, far = fr, dist
		end
	end
	if not best or far > 14 then
		return false
	end
	local fr = best :: BasePart
	local pair: { BasePart } = {}
	for _, d in doors do
		local p = fr.CFrame:PointToObjectSpace(d.Position)
		if math.abs(p.X) < fr.Size.X / 2 and math.abs(p.Z) < 1 then
			table.insert(pair, d)
		end
	end
	if #pair == 0 then
		return false
	end
	-- The car: a warm lit panel just in front of the frame, hidden inside the shut doors.
	local out = if fr.CFrame:PointToObjectSpace(pair[1].Position).Z >= 0 then 1 else -1
	local car = Instance.new("Part")
	car.Name = "LiftCar"
	car.Anchored = true
	car.CanCollide = false
	car.CanQuery = false
	car.CanTouch = false
	car.CastShadow = false
	car.Material = Enum.Material.SmoothPlastic
	car.Color = Color3.fromHex("#f3e2c4")
	car.Size = Vector3.new(pair[1].Size.X * 2, pair[1].Size.Y, 0.04)
	local mid = fr.CFrame:PointToObjectSpace(pair[1].Position)
	car.CFrame = fr.CFrame * CFrame.new(0, mid.Y, out * (fr.Size.Z / 2 + 0.03))
	local light = Instance.new("PointLight")
	light.Color = Color3.fromHex("#ffe0b2")
	light.Brightness = 0.8
	light.Range = 9
	light.Shadows = false
	light.Parent = car
	car.Parent = fr.Parent
	local shut: { [BasePart]: CFrame } = {}
	local slide = TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, d in pair do
		shut[d] = d.CFrame
		local side = if fr.CFrame:PointToObjectSpace(d.Position).X >= 0 then 1 else -1
		local move = fr.CFrame:VectorToWorldSpace(Vector3.new(side * (d.Size.X - 0.1), 0, 0))
		TweenService:Create(d, slide, { CFrame = d.CFrame + move }):Play()
	end
	task.delay(3.2, function()
		local close = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
		for d, cf in shut do
			if d.Parent then
				TweenService:Create(d, close, { CFrame = cf }):Play()
			end
		end
		task.wait(0.85)
		car:Destroy()
	end)
	return true
end

-- The roof's telescope: look through it out over the skyline, drag to look around; jump, walk
-- off or press E again to stop.
local looking = false
local function telescope(part: BasePart, frame: CFrame)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = "Look"
	p.ObjectText = "Telescope"
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.HoldDuration = 0
	p.MaxActivationDistance = 7
	p.RequiresLineOfSight = false
	p.Triggered:Connect(function()
		if looking or busy then
			return
		end
		local r = root()
		local hum = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
		if not r or not hum then
			return
		end
		looking = true
		p.Enabled = false
		local UserInputService = game:GetService("UserInputService")
		local cam = workspace.CurrentCamera
		local was = { cam.CameraType, cam.FieldOfView }
		-- Out over the city, away from the middle of the roof.
		local off = frame:PointToObjectSpace(part.Position)
		local out = frame:VectorToWorldSpace(Vector3.new(off.X, 0, off.Z))
		if out.Magnitude < 0.1 then
			out = frame.LookVector
		end
		local yaw0 = math.atan2(-out.X, -out.Z)
		local yaw, pitch = yaw0, -0.12
		local eye = part.Position + Vector3.new(0, 1.2, 0)
		cam.CameraType = Enum.CameraType.Scriptable
		local zoom = TweenService:Create(cam, TweenInfo.new(0.6, Enum.EasingStyle.Sine), { FieldOfView = 22 })
		zoom:Play()
		local from = r.Position
		local conns: { RBXScriptConnection } = {}
		local function stop()
			if not looking then
				return
			end
			looking = false
			for _, c in conns do
				c:Disconnect()
			end
			RunService:UnbindFromRenderStep("LiftTelescope")
			zoom:Cancel()
			cam.FieldOfView = was[2]
			cam.CameraType = was[1]
			p.Enabled = true
		end
		RunService:BindToRenderStep("LiftTelescope", Enum.RenderPriority.Camera.Value + 1, function()
			local rr = root()
			if not rr or (rr.Position - from).Magnitude > 4 or not part.Parent then
				stop()
				return
			end
			cam.CFrame = CFrame.new(eye) * CFrame.fromOrientation(pitch, yaw, 0)
		end)
		table.insert(conns, UserInputService.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch
				or (input.UserInputType == Enum.UserInputType.MouseMovement and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1))
			then
				yaw = math.clamp(yaw - input.Delta.X * 0.003, yaw0 - 1.6, yaw0 + 1.6)
				pitch = math.clamp(pitch - input.Delta.Y * 0.003, -0.7, 0.35)
			end
		end))
		table.insert(conns, UserInputService.JumpRequest:Connect(stop))
		table.insert(conns, UserInputService.InputBegan:Connect(function(input, used)
			if not used and (input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonX) then
				stop()
			end
		end))
	end)
	p.Parent = part
end

-- Builds floor `index` of tower t round its real place (the roof for the top one) and makes it
-- the one you're on: the tower's body lets you through, on the roof whatever stands where the
-- terrace goes is hidden. Used by the lift, and by the roof watcher in Lifts.start when you reach
-- a tower's top some other way. Returns the floor, its frame and its model.
local function buildFloor(t: Tower, index: number): (any, CFrame, Model)
	local f = floorsOf(t)[index]
	local frame = CFrame.new(f.x, f.y, f.z) * CFrame.Angles(0, f.yaw, 0)
	local folder = workspace:FindFirstChild("TowerFloor") or Instance.new("Folder")
	folder.Name = "TowerFloor"
	folder.Parent = workspace
	local make = (require(script.Parent:WaitForChild("Interiors")) :: any).make
	local m = Instance.new("Model")
	m.Name = `{f.kind} {f.label}`
	local calls: { BasePart } = {}
	-- A home storey: its corridors, flats and glass are client/HomeView's, built now.
	if f.homes then
		local okHome, whyNot = pcall(HomeView.arrive, t.unit.seed, f.label)
		if not okHome then
			warn("Lifts: homes", whyNot)
		end
	end
	local pieces, spots = Floors.room(f)
	for _, piece in pieces do
		local part = make(piece, frame)
		if piece.n == "LiftCall" then
			table.insert(calls, part)
		end
		part.Parent = m
		if f.kind == "roof" then
			-- (Out in the weather: the terrace's planters and trees in the season, snow in winter.)
			SeasonDress.part(part, SEASON)
		end
	end
	-- What's in the floor's way: the tower's body lets you through and casts no shadow on it;
	-- on the roof, whatever stands where the terrace goes is hidden.
	local hidden: { [BasePart]: { any } } = {}
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { m, me.Character :: any, workspace:FindFirstChild("HomeView") :: any }
	local roof = f.kind == "roof"
	local watch: RBXScriptConnection? = nil
	if roof then
		watch = hideRoof(frame, f, m, hidden)
	else
		local size = Vector3.new(f.W, Floors.H, f.D)
		local centre = frame * CFrame.new(0, Floors.H / 2, 0)
		for _, part in workspace:GetPartBoundsInBox(centre, size, params) do
			if part:IsA("Terrain") or not part.Anchored then
				continue
			end
			if math.max(part.Size.X, part.Size.Y, part.Size.Z) > 24 then
				hidden[part] = { part.CanCollide, part.CastShadow, part.LocalTransparencyModifier }
				part.CanCollide = false
				part.CastShadow = false
			end
		end
		-- (And the tower's outside trim across this storey: a ledge band through the room,
		-- client/TowerTrims.)
		for _, part in TowerTrims.find(centre, size + Vector3.new(0, 2, 0)) do
			if not hidden[part] then
				hidden[part] = { part.CanCollide, part.CastShadow, part.LocalTransparencyModifier }
				part.CanCollide = false
				part.LocalTransparencyModifier = 1
			end
		end
	end
	m.Parent = folder
	-- Who's up here (client/InsidePeople).
	InsidePeople.fill(m, frame, spots, f.seed)
	-- (Indoors the camera can't pull out past the glass, which it sees through: zoom capped.)
	local zoom = me.CameraMaxZoomDistance
	if not roof and zoom > INDOOR_ZOOM then
		me.CameraMaxZoomDistance = INDOOR_ZOOM
	end
	if not roof then
		keepIn(frame, f)
	end
	here = { tower = t, index = index, model = m, frame = frame, hidden = hidden, watch = watch, zoom = if not roof then zoom else nil }
	for _, c in calls do
		prompt(c, t, f.label)
	end
	local scope = m:FindFirstChild("Telescope")
	if scope and scope:IsA("BasePart") then
		telescope(scope, frame)
	end
	return f, frame, m
end

-- Ride to the tower's floor index (0: the lobby). at: where on the floor to step out (its frame's
-- a, b), else out of the lift.
local function go(t: Tower, index: number, at: Vector2?, look: Vector2?)
	if busy then
		return
	end
	local r = root()
	if not r then
		return
	end
	-- (Someone's home: a penthouse that's theirs is private, client/HomeView.)
	local f0 = if index > 0 then floorsOf(t)[index] else nil
	if f0 and f0.homes then
		local ok, may, why = pcall(HomeView.mayRide, t.unit.seed, f0.label)
		if ok and not may then
			local Hud = require(script.Parent:WaitForChild("Hud")) :: any
			if Hud.toast then
				Hud.toast(why or "🔒 Private")
			end
			return
		end
	end
	busy = true
	pcall(function()
		local Sfx = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Sfx")) :: any
		Sfx.click()
	end)
	dip(0, 0.35)
	-- The floors you pass tick by while the floor is built.
	local from = if here and here.tower == t then here.index else 0
	local ticking = true
	task.spawn(function()
		count(between(t, from, index), math.clamp(0.25 * math.abs(index - from), 0.6, 1.4))
		ticking = false
	end)
	leave()
	local arrive: (() -> ())? = nil
	-- (Built in a pcall: if anything goes wrong the screen still comes back and the lift still
	-- works, rather than staying black.)
	local ok, err = pcall(function()
		local target: CFrame
		if index == 0 then
			-- Out of the lobby's lifts, facing the street door.
			local u = t.unit
			local frame = CFrame.new(u.x, u.y, u.z) * CFrame.Angles(0, u.yaw, 0)
			target = frame * CFrame.new(0, 3, Interiors.DEPTH - 5)
			local spot = target.Position
			arrive = function()
				-- (The lobby may still be being furnished as you get there.)
				for _ = 1, 15 do
					local shops = workspace:FindFirstChild("ShopInsides")
					if shops and open(shops, spot - frame.LookVector * 4) then
						return
					end
					task.wait(0.1)
				end
			end
		else
			local f, frame, m = buildFloor(t, index)
			local spot = (frame * CFrame.new(Floors.SPAWN[1], 0, Floors.SPAWN[2])).Position
			arrive = function()
				open(m, spot)
			end
			-- Out of the lift, facing into the floor (or where you were going on it: your home).
			-- (Facing look, a direction in the floor frame, when given: into your home.)
			local face = if at and look then CFrame.lookAt(Vector3.new(at.X, 3, at.Y), Vector3.new(at.X + look.X, 3, at.Y + look.Y)) else nil
			target = if face then frame * face elseif at then frame * CFrame.new(at.X, 3, at.Y) else frame * CFrame.new(Floors.SPAWN[1], 3, Floors.SPAWN[2]) * CFrame.Angles(0, math.pi, 0)
		end
		r.AssemblyLinearVelocity = Vector3.zero
		r.CFrame = target
	end)
	if not ok then
		warn("Lifts:", err)
	end
	while ticking do
		task.wait()
	end
	hideCount()
	-- The lift's ding at your floor (client/PlaceSounds), or the game's chime if that can't play.
	pcall(function()
		local PlaceSounds = require(script.Parent:WaitForChild("PlaceSounds")) :: any
		if not PlaceSounds.ding() then
			local Sfx = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Sfx")) :: any
			Sfx.notify()
		end
	end)
	if arrive then
		task.spawn(pcall, arrive)
	end
	dip(1, 0.45)
	busy = false
end

pick = function(t: Tower, label: string)
	if busy then
		return
	end
	local Hud = require(script.Parent:WaitForChild("Hud")) :: any
	if not Hud.open then
		return
	end
	local list = {}
	local want = nil
	for _, f in floorsOf(t) do
		table.insert(list, { label = f.label, name = f.name, kind = f.kind })
		-- (The floor a mission wants you on, client/Story: starred, and the list opens at it.)
		if Lifts.wantAt and f.y and Lifts.wantAt(f.x, f.y, f.z) then
			want = f.label
		end
	end
	Hud.open("lift", {
		floors = list,
		here = label,
		want = want,
		pick = function(index: number)
			task.spawn(go, t, index)
		end,
	})
end

-- Every tower with lifts (set once the city's lobbies are known, in Lifts.start).
local allTowers: { Tower } = {}

-- To the tower floor (or roof) at `pos`, the way the lift takes you: the floor is built round you
-- and you step out of its lift. For warping to a friend who is up a tower (client/Popups/Warp):
-- without it you'd land on the tower's bare top or inside its body, as no floor is drawn on your
-- screen until you ride a lift. false: `pos` isn't on any tower floor.
function Lifts.joinAt(pos: Vector3): boolean
	for _, t in allTowers do
		for index, f in floorsOf(t) do
			local frame = CFrame.new(f.x, f.y, f.z) * CFrame.Angles(0, f.yaw, 0)
			local p = frame:PointToObjectSpace(pos)
			local top = if f.kind == "roof" then 20 else Floors.H + 1
			if math.abs(p.X) <= f.W / 2 + 2 and math.abs(p.Z) <= f.D / 2 + 2 and p.Y > -3 and p.Y < top then
				task.spawn(go, t, index)
				return true
			end
		end
	end
	return false
end

-- Whether you're up a tower (on a floor or the roof), not in its lobby or out in the street.
function Lifts.up(): boolean
	return here ~= nil
end

-- Rides straight to a tower's floor (by its lobby's seed and the floor's label), stepping out at
-- at (the floor frame's a, b): the HOMES menu's GO HOME. False when there's no such floor.
function Lifts.ride(seed: number, label: string, at: Vector2?, look: Vector2?): boolean
	local t = all[seed]
	if not t then
		return false
	end
	for i, f in floorsOf(t) do
		if f.label == label then
			task.spawn(go, t, i, at, look)
			return true
		end
	end
	return false
end

function Lifts.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local towers: { [number]: Tower } = all
		for _, t in Metro.lobbies() do
			towers[t.unit.seed] = t
		end
		for _, t in Downtown.lobbies(Landscape) do
			towers[t.unit.seed] = t
		end
		for _, t in towers do
			table.insert(allTowers, t)
		end
		-- The lobbies' call panels, as client/Interiors furnishes each lobby.
		local shops = workspace:WaitForChild("ShopInsides", math.huge)
		local function hook(m: Instance)
			if m.Name ~= "lobby" then
				return
			end
			local t = towers[m:GetAttribute("Seed") :: any]
			if not t then
				return
			end
			for _, part in m:GetChildren() do
				if part.Name == "CallPanel" and part:IsA("BasePart") then
					prompt(part, t, "G")
				end
			end
		end
		shops.ChildAdded:Connect(hook)
		for _, m in shops:GetChildren() do
			hook(m)
		end
		-- Off the floor some other way (respawned, teleported, fell): put the tower back.
		local wait = 0
		RunService.Heartbeat:Connect(function(dt)
			wait -= dt
			if wait > 0 or busy then
				return
			end
			wait = 0.5
			local h = here
			if not h or not h.frame then
				return
			end
			local r = root()
			local f = floorsOf(h.tower)[h.index]
			local p = if r then (h.frame :: CFrame):PointToObjectSpace(r.Position) else nil
			-- (A roof stays a little longer than a floor: it's also built as you come up to it.)
			local m, lo, hi = if f.kind == "roof" then 40 else 8, if f.kind == "roof" then -20 else -12, if f.kind == "roof" then 60 else 30
			if not p or math.abs(p.X) > f.W / 2 + m or math.abs(p.Z) > f.D / 2 + m or p.Y < lo or p.Y > hi then
				leave()
			end
		end)
		-- On a tower's top some other way (a rooftop run, climbing, flying, a fall from higher up):
		-- build its roof round you as you come up to it, as the lift would, so you never stand on
		-- the bare top of the tower. Nothing moves you; it just appears.
		local look = 0
		RunService.Heartbeat:Connect(function(dt)
			look -= dt
			if look > 0 or busy or here then
				return
			end
			look = 0.5
			local r = root()
			if not r then
				return
			end
			local pos = r.Position
			for _, t in allTowers do
				-- (Only towers whose top is about your height get their floors planned.)
				if pos.Y < t.top - 8 or pos.Y > t.top + 45 then
					continue
				end
				local list = floorsOf(t)
				local f = list[#list]
				if not f or f.kind ~= "roof" then
					continue
				end
				local frame = CFrame.new(f.x, f.y, f.z) * CFrame.Angles(0, f.yaw, 0)
				local p = frame:PointToObjectSpace(pos)
				if math.abs(p.X) <= f.W / 2 + 24 and math.abs(p.Z) <= f.D / 2 + 24 and p.Y > -6 and p.Y < 40 then
					buildFloor(t, #list)
					return
				end
			end
		end)
	end)
end

return Lifts
