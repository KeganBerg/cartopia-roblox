--!strict
-- The Daily Treasure Hunt on each screen (rules in shared/TreasureHunt, the server's side in
-- server/TreasureHunt, the map card client/Panels/Hunt, the prize card Popups/TreasureHunt):
--   • today's state for the map: the circle (smaller once the server's "HuntHint" says so), the
--     clues, whether today's chest is dug (the player's "Hunt" attribute), the countdown;
--   • entering today's circle: a "TREASURE NEARBY" title with clue 2 (once a day);
--   • close to the spot on foot (GLINT studs): a patch of loose earth with a golden glint and
--     sparkles; the server's Dig prompt shows only then (not from a car, not once dug); from a car
--     a line says to get out;
--   • a dig: the chest (shared/TreasureStand.chest, the tier won) rises out of the earth and
--     opens, then the prize card;
--   • at Captain Ivy's stand in the Hub: Captain Ivy herself (a client/QuestFolk figure holding a
--     map), the map table's prompt opens the map card, and the Fastest Finders board's rows.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SignText = require(Shared:WaitForChild("SignText")) :: any
local Hunt = require(Shared:WaitForChild("TreasureHunt")) :: any
local Stand = require(Shared:WaitForChild("TreasureStand")) :: any
local Places = require(Shared:WaitForChild("Places")) :: any
local QuestFolk = require(script.Parent.QuestFolk) :: any
local PlaceBanner = require(script.Parent.PlaceBanner) :: any
local Motion = require(script.Parent.Motion) :: any
local Ui = require(script.Parent.Ui) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any

local TreasureHunt = {}

local player = Players.LocalPlayer

-- Captain Ivy Marsh's look (QuestFolk / TownLife figure): a ship captain's red coat over a white
-- shirt, a navy flat cap, a leather satchel, her map in both hands.
TreasureHunt.IVY = { skin = "#a86b3c", shirt = "#fafafa", pants = "#33261d", top = "jacket", coat = "#9e2a2b", hair = "ponytail", hairColour = "#2b1d17", hat = "flat", hatColour = "#1f2a44", bag = "#6d4c41", hold = "map" }
TreasureHunt.IVY_NAME = "Captain Ivy Marsh"

-- Fired when anything the map shows changes (the record, the hint, a new day).
local changedEvent = Instance.new("BindableEvent")
TreasureHunt.changed = changedEvent.Event

-- The player's hunt record (shared/TreasureHunt.Record) from their "Hunt" attribute.
function TreasureHunt.record(): any
	return Hunt.decode(player:GetAttribute("Hunt")) or Hunt.clean(nil)
end

-- Everything the map card shows for today.
export type State = {
	day: number,
	spot: any,
	cx: number,
	cz: number,
	r: number,
	small: boolean,
	dug: boolean,
	rec: any,
	untilNext: number,
	loaded: boolean,
	seenClue2: boolean,
}
local seen2: { [number]: boolean } = {}
function TreasureHunt.state(): State
	local now = workspace:GetServerTimeNow()
	local day = Hunt.dayOf(now)
	local small = player:GetAttribute("HuntHint") == day
	local cx, cz, r = Hunt.area(day, small)
	local rec = TreasureHunt.record()
	return {
		day = day,
		spot = Hunt.spotFor(day),
		cx = cx,
		cz = cz,
		r = r,
		small = small,
		dug = not Hunt.canToday(rec, day),
		rec = rec,
		untilNext = Hunt.untilNext(now),
		loaded = player:GetAttribute("Hunt") ~= nil,
		seenClue2 = seen2[day] == true,
	}
end

-- Tells the server the map was opened (starts today's Fastest Finders clock, once a day).
function TreasureHunt.opened()
	local remote = ReplicatedStorage:FindFirstChild("TreasureHunt")
	if remote and remote:IsA("RemoteEvent") then
		remote:FireServer("open")
	end
end

-- The player's feet and whether they're sitting (in a car).
local function where(): (Vector3?, boolean)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not hum then
		return nil, false
	end
	return root.CFrame.Position - Vector3.new(0, 3, 0), hum.Sit or hum.SeatPart ~= nil
end

-- ---- The chest in a picture ---------------------------------------------------------------------

-- The tier's chest (shared/TreasureStand.chest) in a ViewportFrame filling `holder`, lid open
-- `open` (0..1), turning slowly if `spin`. For the map card's prize list and the prize card.
function TreasureHunt.chestView(holder: GuiObject, tier: string, z: number, open: number, spin: boolean?): ViewportFrame
	local view = Ui.new("ViewportFrame", {
		Name = "Chest3D",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = z,
		Ambient = Color3.fromRGB(170, 165, 160),
		LightColor = Color3.fromRGB(255, 248, 235),
		LightDirection = Vector3.new(-0.5, -1, -0.7),
		Parent = holder,
	}) :: ViewportFrame
	local world = Instance.new("WorldModel")
	world.Parent = view
	local _, setLid = Stand.chest(tier, CFrame.new(), world, 1)
	setLid(open)
	local mid = Vector3.new(0, 1.75 + open * 0.35, 0)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.Parent = view
	view.CurrentCamera = cam
	local dist = 15.5 + open * 1.5
	local function place(a: number)
		cam.CFrame = CFrame.lookAt(mid + Vector3.new(math.sin(a), 0.5, -math.cos(a)).Unit * dist, mid)
	end
	place(-0.5)
	if spin then
		Motion.loop(view, function(t: number)
			place(-0.5 + math.sin(t * 0.6) * 0.5)
		end)
	end
	return view
end

-- ---- The glint at the spot ----------------------------------------------------------------------

-- A patch of loose earth at the spot: a dark disc, clods round it, a gold glint poking out that
-- twinkles, sparkles rising. Returns the model and its sparkle emitter.
local function glintAt(s: any): Model
	local m = Instance.new("Model")
	m.Name = "TreasureGlint"
	local base = CFrame.new(s.x, s.y, s.z)
	local function p(name: string, size: Vector3, cf: CFrame, color: string, mat: Enum.Material, shape: Enum.PartType?): Part
		local q = Instance.new("Part")
		q.Name = name
		q.Anchored = true
		q.CanCollide = false
		q.CanQuery = false
		q.CanTouch = false
		q.CastShadow = false
		q.Size = size
		q.CFrame = cf
		q.Color = Color3.fromHex(color)
		q.Material = mat
		if shape then
			q.Shape = shape
		end
		q.Parent = m
		return q
	end
	local UP = CFrame.Angles(0, 0, math.pi / 2)
	p("Earth", Vector3.new(0.3, 5.2, 5.2), base * CFrame.new(0, 0.05, 0) * UP, "#5b3e26", Enum.Material.Ground, Enum.PartType.Cylinder)
	p("EarthTop", Vector3.new(0.5, 3.4, 3.4), base * CFrame.new(0.2, 0.12, -0.1) * UP, "#6e4b2e", Enum.Material.Ground, Enum.PartType.Cylinder)
	for i = 0, 6 do
		local a = i * 0.9 + 0.3
		local r = 2.4 + (i % 3) * 0.35
		p("Clod", Vector3.new(0.55, 0.42, 0.5) * (0.8 + (i % 2) * 0.4), base * CFrame.new(math.cos(a) * r, 0.2, math.sin(a) * r) * CFrame.Angles(a, a * 2, 0), "#4a3220", Enum.Material.Ground)
	end
	-- The glint: a corner of a gold chest lid and a coin poking out of the earth.
	p("GlintCorner", Vector3.new(0.9, 0.45, 0.6), base * CFrame.new(-0.4, 0.3, 0.3) * CFrame.Angles(0.2, 0.5, 0.15), "#ffc531", Enum.Material.Foil)
	p("GlintCoin", Vector3.new(0.08, 0.55, 0.55), base * CFrame.new(0.7, 0.35, -0.4) * CFrame.Angles(0, 0.8, 0.7), "#ffd54a", Enum.Material.Foil, Enum.PartType.Cylinder)
	local star = p("GlintStar", Vector3.new(0.6, 0.6, 0.6), base * CFrame.new(-0.3, 0.75, 0.25), "#fff3b0", Enum.Material.Neon, Enum.PartType.Ball)
	star.Transparency = 0.2
	local light = Instance.new("PointLight")
	light.Color = Color3.fromHex("#ffd060")
	light.Range = 12
	light.Brightness = 1.6
	light.Shadows = false
	light.Parent = star
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = "Sparkle"
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Color = ColorSequence.new(Color3.fromHex("#fff3b0"), Color3.fromHex("#ffc531"))
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Transparency = NumberSequence.new(0.1)
	sparkle.Lifetime = NumberRange.new(1, 1.8)
	sparkle.Rate = 8
	sparkle.Speed = NumberRange.new(1.5, 3)
	sparkle.SpreadAngle = Vector2.new(25, 25)
	sparkle.Acceleration = Vector3.new(0, 1, 0)
	sparkle.EmissionDirection = Enum.NormalId.Top
	sparkle.Parent = star
	m.Parent = workspace
	return m
end

-- ---- The chest rising ---------------------------------------------------------------------------

-- The chest won rises out of the earth at the spot, its lid swings open, sparkles burst. Calls
-- `opened` once it's open (the prize card follows), sinks back after a while.
function TreasureHunt.rise(tier: string, s: any, opened: () -> ())
	local pos = where()
	local face = 0
	if pos then
		face = math.atan2(-(pos.X - s.x), -(pos.Z - s.z)) -- its front (-Z) toward the player
	end
	local ground = CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, face, 0)
	local holder = Instance.new("Model")
	holder.Name = "TreasureChest"
	holder.Parent = workspace
	local model, setLid = Stand.chest(tier, ground, holder, 1.1)
	local parts: { { part: BasePart, cf: CFrame } } = {}
	local function grab()
		parts = {}
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, { part = d, cf = d.CFrame })
			end
		end
	end
	local burst = Instance.new("Part")
	burst.Anchored = true
	burst.CanCollide = false
	burst.CanQuery = false
	burst.CanTouch = false
	burst.Transparency = 1
	burst.Size = Vector3.new(3, 0.2, 3)
	burst.CFrame = ground
	burst.Parent = holder
	local dirt = Instance.new("ParticleEmitter")
	dirt.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dirt.Color = ColorSequence.new(Color3.fromHex("#7a5636"))
	dirt.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 2.4) })
	dirt.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	dirt.Lifetime = NumberRange.new(0.6, 1.1)
	dirt.Speed = NumberRange.new(4, 8)
	dirt.SpreadAngle = Vector2.new(60, 60)
	dirt.Acceleration = Vector3.new(0, -14, 0)
	dirt.EmissionDirection = Enum.NormalId.Top
	dirt.Rate = 0
	dirt.Parent = burst
	local shine = Instance.new("ParticleEmitter")
	shine.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	shine.Color = ColorSequence.new(Color3.fromHex("#fff3b0"), Color3.fromHex(Stand.LOOKS[tier] and Stand.LOOKS[tier].glow or "#ffd060"))
	shine.LightEmission = 1
	shine.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	shine.Lifetime = NumberRange.new(0.8, 1.6)
	shine.Speed = NumberRange.new(5, 10)
	shine.SpreadAngle = Vector2.new(35, 35)
	shine.Acceleration = Vector3.new(0, -4, 0)
	shine.EmissionDirection = Enum.NormalId.Top
	shine.Rate = 0
	shine.Parent = burst
	task.spawn(function()
		local DEPTH = 3.6
		grab()
		local function lift(y: number)
			for _, p in parts do
				p.part.CFrame = CFrame.new(0, y, 0) * p.cf
			end
		end
		lift(-DEPTH)
		dirt:Emit(18)
		Sfx.step()
		-- Up out of the earth (eased), a little settle, then the lid.
		local t0 = os.clock()
		while os.clock() - t0 < 1.1 do
			local a = (os.clock() - t0) / 1.1
			local e = 1 - (1 - a) ^ 3
			lift(-DEPTH * (1 - e) + math.sin(a * math.pi) * 0.4)
			RunService.Heartbeat:Wait()
		end
		lift(0)
		task.wait(0.25)
		Sfx.advent()
		-- (setLid works from the chest's rest frame: the body is back at rest now.)
		local l0 = os.clock()
		while os.clock() - l0 < 0.6 do
			local a = (os.clock() - l0) / 0.6
			setLid(1 - (1 - a) ^ 2)
			RunService.Heartbeat:Wait()
		end
		setLid(1)
		shine:Emit(40)
		task.wait(0.5)
		opened()
		task.wait(9)
		grab()
		local s0 = os.clock()
		while os.clock() - s0 < 1.2 do
			lift(-DEPTH * ((os.clock() - s0) / 1.2) ^ 2)
			RunService.Heartbeat:Wait()
		end
		holder:Destroy()
	end)
end

-- ---- The Fastest Finders board ------------------------------------------------------------------

-- Fills the stand's board (shared/TreasureStand.BOARD) from workspace attribute "HuntBoard": the
-- heading, then up to Hunt.BOARD rows of place, name and time; "Be the first!" when empty.
local function drawBoard(board: BasePart)
	local gui = board:FindFirstChild("Words") :: SurfaceGui?
	if not gui then
		return
	end
	local old = gui:FindFirstChild("Text")
	if old then
		old:Destroy()
	end
	local holder = gui:FindFirstChild("Rows")
	if holder then
		holder:Destroy()
	end
	holder = Instance.new("Frame")
	holder.Name = "Rows"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.Parent = gui
	local data: any = nil
	local raw = workspace:GetAttribute("HuntBoard")
	if type(raw) == "string" then
		local ok, got = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if ok then
			data = got
		end
	end
	local rows = if data and data.day == Hunt.dayOf(workspace:GetServerTimeNow()) then data.rows else {}
	local W, H = board.Size.X * Stand.PPS, board.Size.Y * Stand.PPS
	local function label(text: string, x: number, y: number, w: number, h: number, size: number, color: Color3, align: Enum.TextXAlignment, font: Enum.Font)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromOffset(x, y)
		l.Size = UDim2.fromOffset(w, h)
		l.Text = text
		l.TextSize = size
		l.Font = font
		l.TextColor3 = color
		l.TextStrokeTransparency = 0
		l.TextStrokeColor3 = Color3.fromHex("#0b1a10")
		l.TextXAlignment = align
		l.TextTruncate = Enum.TextTruncate.AtEnd
		SignText.mark(l, font.Name)
		l.Parent = holder
	end
	label("TODAY'S FASTEST FINDERS", 0, 10, W, 36, 28, Color3.fromHex("#ffd54a"), Enum.TextXAlignment.Center, Enum.Font.LuckiestGuy)
	local top, rowH = 56, (H - 66) / Hunt.BOARD
	if #rows == 0 then
		label("Nobody yet today. Be the first!", 0, top + rowH * 3.5, W, rowH * 1.4, 22, Color3.new(1, 1, 1), Enum.TextXAlignment.Center, Ui.BODY_ENUM)
		return
	end
	local medal = { "#ffd54a", "#e3ecf5", "#e3a36a" }
	for i, r in rows do
		if i > Hunt.BOARD then
			break
		end
		local y = top + (i - 1) * rowH
		local c = Color3.fromHex(medal[i] or "#ffffff")
		label(`{i}`, 16, y, 40, rowH, 20, c, Enum.TextXAlignment.Center, Enum.Font.LuckiestGuy)
		label(tostring(r.n or "?"), 66, y, W - 66 - 120, rowH, 20, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, Ui.BODY_ENUM)
		label(Hunt.clock(tonumber(r.t) or 0), W - 120, y, 104, rowH, 20, c, Enum.TextXAlignment.Right, Enum.Font.LuckiestGuy)
	end
end

-- ---- Start --------------------------------------------------------------------------------------

local toastFn: ((text: string) -> ())? = nil
local function say(text: string)
	if toastFn then
		toastFn(text)
	end
end

-- Why a dig didn't work, in words.
TreasureHunt.WHY = {
	far = "Not quite here. Look for the golden glint in the ground.",
	seated = "Get out of your car to dig!",
	dug = "You've found today's chest! A new map comes at midnight.",
	["town not loaded"] = "Your town is still loading. Try again in a moment.",
	busy = "The ground's too hard right now. Try again in a moment.",
}

-- Starts it all once the HUD is up. `onDug(result, spot)` shows the prize card once the chest is
-- open (Popups/TreasureHunt).
function TreasureHunt.start(ctx: any, onDug: (result: any) -> ())
	toastFn = ctx.toast
	local remote = ReplicatedStorage:WaitForChild("TreasureHunt", math.huge) :: RemoteEvent
	local lastDay = -1
	local function fire()
		changedEvent:Fire()
	end
	player:GetAttributeChangedSignal("Hunt"):Connect(fire)
	player:GetAttributeChangedSignal("HuntHint"):Connect(fire)

	local digging = false
	remote.OnClientEvent:Connect(function(op: string, data: any)
		if op == "dug" then
			local ok, result = pcall(function()
				return HttpService:JSONDecode(data)
			end)
			if not ok or type(result) ~= "table" then
				return
			end
			digging = true
			local day = Hunt.dayOf(workspace:GetServerTimeNow())
			TreasureHunt.rise(result.tier, Hunt.spotFor(day), function()
				digging = false
				onDug(result)
			end)
		elseif op == "no" and type(data) == "string" then
			say(TreasureHunt.WHY[data] or "That didn't work. Try again.")
		end
	end)

	-- The map table's prompt at Captain Ivy's stand opens the map.
	ProximityPromptService.PromptTriggered:Connect(function(p: ProximityPrompt)
		if p.Name == Stand.PROMPT then
			ctx.open("hunt")
		end
	end)

	-- Captain Ivy and the board, once the world is in.
	local ivy: any = nil
	local board: BasePart? = nil
	task.spawn(function()
		local world = workspace:WaitForChild("World", math.huge)
		local hub = world:WaitForChild("Hub", math.huge)
		local stand = hub:WaitForChild("TreasureStand", math.huge)
		board = stand:WaitForChild(Stand.BOARD, math.huge) :: BasePart
		local deck = stand:WaitForChild("Deck", math.huge) :: BasePart
		local top = deck.CFrame.Position.Y + deck.Size.Y / 2
		local s = Stand.STAND
		local at = CFrame.new(s.x, top, s.z) * CFrame.Angles(0, s.yaw, 0) * CFrame.new(Stand.IVY.u, 0, Stand.IVY.v)
		-- (QuestFolk figures face their +z: turn her to face the front, -z, toward the road.)
		local ok, f = pcall(QuestFolk.build, "CaptainIvy", TreasureHunt.IVY, at * CFrame.Angles(0, math.pi, 0), stand)
		if ok then
			ivy = f
			QuestFolk.setHold(f, "map")
		end
		if board then
			drawBoard(board)
		end
	end)
	workspace:GetAttributeChangedSignal("HuntBoard"):Connect(function()
		if board then
			drawBoard(board)
		end
	end)

	-- Every frame: the glint and the prompt near the spot, Captain Ivy's pose; twice a second, the
	-- circle's title and a new day.
	local glint: Model? = nil
	local glintDay = -1
	local carHinted = -1
	local acc = 0
	local wasIn = false
	RunService.Heartbeat:Connect(function(dt: number)
		local now = workspace:GetServerTimeNow()
		local day = Hunt.dayOf(now)
		local pos, seated = where()
		local cam = workspace.CurrentCamera
		if ivy and cam then
			local d = (cam.CFrame.Position - ivy.base.Position).Magnitude
			if d < 220 then
				QuestFolk.update(ivy, os.clock(), if pos then pos + Vector3.new(0, 4.5, 0) else nil)
			end
		end
		local rec = TreasureHunt.record()
		local dug = not Hunt.canToday(rec, day)
		local s = Hunt.spotFor(day)
		local near = false
		if pos then
			local dx, dz = pos.X - s.x, pos.Z - s.z
			near = dx * dx + dz * dz <= Hunt.GLINT * Hunt.GLINT and math.abs(pos.Y - s.y) < 30
		end
		-- The glint while today's chest is still in the ground (on foot or not: you see it from
		-- the car window too), gone once it's dug or you move off.
		local wantGlint = near and not dug and not digging and player:GetAttribute("Hunt") ~= nil
		if wantGlint and (not glint or glintDay ~= day) then
			if glint then
				glint:Destroy()
			end
			glint = glintAt(s)
			glintDay = day
		elseif not wantGlint and glint then
			glint:Destroy()
			glint = nil
		end
		if glint then
			local star = glint:FindFirstChild("GlintStar") :: BasePart?
			if star then
				star.Transparency = 0.15 + 0.35 * (0.5 + 0.5 * math.sin(os.clock() * 5))
			end
		end
		-- The server's Dig prompt: only on foot, close, and not dug today.
		local spot = workspace:FindFirstChild("TreasureSpot")
		local prompt = spot and spot:FindFirstChild("TreasureDig") :: ProximityPrompt?
		if prompt then
			prompt.Enabled = near and not seated and not dug and not digging
		end
		if near and seated and not dug and carHinted ~= day then
			carHinted = day
			say("The treasure's right here! Get out of your car and dig.")
		end

		acc += dt
		if acc < 0.5 then
			return
		end
		acc = 0
		if day ~= lastDay then
			lastDay = day
			wasIn = false
			fire()
		end
		-- Into today's circle (not dug yet): the title with clue 2, once a day.
		local inside = pos ~= nil and not dug and Hunt.inArea(day, pos.X, pos.Z, player:GetAttribute("HuntHint") == day) and not Places.underground(pos.X, pos.Y, pos.Z)
		if inside and not wasIn and not seen2[day] and player:GetAttribute("Hunt") ~= nil then
			seen2[day] = true
			PlaceBanner.show("Treasure nearby!", s.clue2, "🗺️")
			fire()
		end
		wasIn = inside
	end)
end

return TreasureHunt
