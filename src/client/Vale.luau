--!strict
-- The Comet Vault on the player's screen (shared/Vale has the rules, shared/ValePlaces, ValeCaves,
-- ValeWing and ValeProps the places and things, server/Vale keeps what they've done; client/Farmland
-- draws the still things out on the mountain): Old Bertil at the lodge's front desk, the five ski
-- pins, the summit ridge's gusts, Devil's Drop's gold flags, the mark under the lake after dark,
-- the clock's sockets, the east wing's chain, every room under the mountain (built when you're
-- about to step in, cleared once you've gone), Steamvale's vents, the crevasses' cracking slabs,
-- wind and checkpoints, the Comet in its ice, and the 75 seconds' drive out with the roof coming down.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Vale = require(Shared:WaitForChild("Vale")) :: any
local Places = require(Shared:WaitForChild("ValePlaces")) :: any
local Caves = require(Shared:WaitForChild("ValeCaves")) :: any
local Wing = require(Shared:WaitForChild("ValeWing")) :: any
local Props = require(Shared:WaitForChild("ValeProps")) :: any
local SnowPlaces = require(Shared:WaitForChild("SnowPlaces")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local Farmland = require(script.Parent.Farmland) :: any
local DayNight = require(script.Parent.DayNight) :: any
local Detail = require(script.Parent.Detail) :: any
local Motion = require(script.Parent.Motion) :: any
local Ui = require(script.Parent.Ui) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local PlaceSounds = require(script.Parent.PlaceSounds) :: any
local CheckpointWarp = require(script.Parent.CheckpointWarp) :: any
local QuestFolk = require(script.Parent.QuestFolk) :: any
local RaceLock = require(script.Parent.RaceLock) :: any

local ClientVale = {}

local BUDGET = 160 -- parts built a frame
local CELL = 60 -- studs across a piece of the tunnel, drawn near you only
local SEE = 260 -- how far down the tunnel is drawn

local player = Players.LocalPlayer

-- ---- How each room looks ---------------------------------------------------------------------------

local function look(ambient: string, exposure: number, fog: string, from: number, to: number, bloom: number?): any
	return {
		ambient = Color3.fromHex(ambient),
		brightness = 0,
		exposure = exposure,
		bloom = bloom or 0.35,
		threshold = 1.4,
		saturation = 0.08,
		contrast = 0.07,
		fog = Color3.fromHex(fog),
		fogStart = from,
		fogEnd = to,
	}
end
local LIGHT = {
	steam = look("#6e5d4c", -0.15, "#7a5c47", 50, 240),
	ball = look("#525f76", -0.2, "#1a2230", 110, 420),
	cellar = look("#6a5a4b", 0, "#120d0a", 70, 260),
	crev = look("#648aa8", -0.15, "#16344c", 90, 380),
	vault = look("#557390", -0.3, "#274b66", 110, 420),
	tunnel = look("#7897b0", -0.15, "#7fb4d2", 70, 270),
} :: { [string]: any }
local BANNERS = {
	steam = { "Steamvale Cave", "Behind the hot springs", "♨️" },
	ball = { "The East Wing", "New Year's Eve, 1931", "🎹" },
	cellar = { "The Wine Cellar", "Under Hollowmere Lodge", "🍾" },
	crev = { "The Crevasses", "Deep in Vale Glacier", "🧊" },
	vault = { "The Comet Vault", "Augustin Vale's last garage", "🏆" },
} :: { [string]: { string } }
-- What each room opens onto (kept while you're in it), the one you're heading for first.
local NEXT = {
	steam = {},
	ball = { "cellar" },
	cellar = { "crev", "ball" },
	crev = { "vault", "cellar" },
	vault = { "tunnel", "crev" },
	tunnel = { "vault" },
} :: { [string]: { string } }

-- ---- Small helpers ----------------------------------------------------------------------------------

local function hudRoot(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

local function toast(text: string)
	local root = hudRoot()
	local list = root and root:FindFirstChild("Toasts")
	if not list then
		return
	end
	local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
	task.delay(4, function()
		Motion.out(t)
	end)
end

-- News of the moment (a flag passed, a checkpoint): shown at once, not after what's queued.
local function toastNow(text: string)
	pcall(function()
		(require(script.Parent.Hud) :: any).lastInput = os.clock()
	end)
	toast(text)
end

local function sfx(name: string, loud: number?)
	pcall(function()
		local f: any = (Sfx :: any)[name]
		if type(f) == "function" then
			f(loud)
		end
	end)
end

-- A soft wash of colour over the screen while the player steps through, and its clearing.
local function flash(colour: string?, fade: number?): Frame?
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "ValeFlash"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	gui.ResetOnSpawn = false
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.fromHex(colour or "#e8f6fb")
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = gui
	gui.Parent = pg
	TweenService:Create(f, TweenInfo.new(fade or 0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { BackgroundTransparency = 0 }):Play()
	return f
end
local function unflash(f: Frame?)
	if not f then
		return
	end
	local t = TweenService:Create(f, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { BackgroundTransparency = 1 })
	t.Completed:Connect(function()
		if f.Parent then
			(f.Parent :: Instance):Destroy()
		end
	end)
	t:Play()
end

type At = { x: number, y: number, z: number }
local function v3(p: At): Vector3
	return Vector3.new(p.x, p.y, p.z)
end

local function anchor(parent: Instance, name: string, at: At): Part
	local a = Instance.new("Part")
	a.Name = name
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.CanTouch = false
	a.Transparency = 1
	a.Size = Vector3.new(2, 2, 2)
	a.CFrame = CFrame.new(v3(at))
	a.Parent = parent
	return a
end
local function prompt(parent: Instance, at: At, action: string, object: string, distance: number?, go: (() -> ())?): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = 0
	p.MaxActivationDistance = distance or 10
	p.RequiresLineOfSight = false
	p.Parent = anchor(parent, "ValeSpot", at)
	if go then
		p.Triggered:Connect(go)
	end
	return p
end

-- Pieces (shared/IslandKit's shape, round (0, 0, 0)) as parts at frame.
local function parts(list: { any }, frame: CFrame, parent: Instance): { BasePart }
	local out = {}
	for _, p in list do
		local part = Farmland.makePart(p, frame) :: BasePart
		part.CastShadow = false
		part.Parent = parent
		table.insert(out, part)
	end
	return out
end
local function model(name: string, list: { any }, frame: CFrame, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = name
	-- (Moved about its own middle, not whichever part came first.)
	m.WorldPivot = frame
	parts(list, frame, m)
	m.Parent = parent
	return m
end

local function emitter(part: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	for k, x in props do
		(e :: any)[k] = x
	end
	e.Parent = part
	return e
end
local function fadeSize(a: number, b: number): NumberSequence
	return NumberSequence.new(a, b)
end
local SPARKLES = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local function sparkle(part: BasePart, colour: string)
	emitter(part, {
		Texture = SPARKLES,
		Color = ColorSequence.new(Color3.fromHex(colour)),
		LightEmission = 1,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		Size = fadeSize(0.6, 0),
		Lifetime = NumberRange.new(0.6, 1),
		Rate = 5,
		Speed = NumberRange.new(0.5, 1.5),
		SpreadAngle = Vector2.new(180, 180),
	})
end
-- One puff of powder snow at a spot.
local function puff(parent: Instance, at: Vector3, count: number, size: number)
	local a = anchor(parent, "Puff", { x = at.X, y = at.Y, z = at.Z })
	local e = emitter(a, {
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromHex("#f2f9fd")),
		LightEmission = 0.3,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
		Size = fadeSize(size * 0.5, size),
		Lifetime = NumberRange.new(0.7, 1.3),
		Rate = 0,
		Speed = NumberRange.new(5, 12),
		SpreadAngle = Vector2.new(75, 75),
		Drag = 2,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-40, 40),
	})
	e:Emit(count)
	task.delay(2, function()
		a:Destroy()
	end)
end

local function nameTag(parent: Instance, adornee: BasePart, name: string)
	local tag = Instance.new("BillboardGui")
	tag.Name = "Name"
	tag.Size = UDim2.fromScale(10, 1.2)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 2.2, 0)
	tag.LightInfluence = 0
	tag.MaxDistance = 60
	tag.Adornee = adornee
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = Ui.HEAVY
	label.TextScaled = true
	label.Text = name
	label.TextColor3 = Color3.new(1, 1, 1)
	local s = Instance.new("UIStroke")
	s.Thickness = 2
	s.Parent = label
	label.Parent = tag
	tag.Parent = parent
end

local function body(): (Model?, BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return character, root, humanoid
end
local function driving(humanoid: Humanoid?): boolean
	return player:GetAttribute("Driving") == true or (humanoid ~= nil and humanoid.SeatPart ~= nil)
end

local function state(): (any, boolean, number)
	local s = Vale.decode(player:GetAttribute("Vale") :: string?)
	local step = Quests.decode(player:GetAttribute("SideQuests") :: string?)[Vale.QUEST] or 0
	return s, step >= Quests.DONE, step
end

local function frameOf(f: any): CFrame
	return CFrame.new(f.x, f.y, f.z) * CFrame.Angles(0, f.yaw, 0)
end

-- ---- The drive's timer ------------------------------------------------------------------------------

local timer: { shadow: GuiObject, time: TextLabel, fill: Frame, big: TextLabel }? = nil
local function hideTimer()
	if timer then
		timer.shadow:Destroy()
		timer.big:Destroy()
		timer = nil
	end
end
-- (In the time trials' place on the screen and their look, client/Trials.)
-- (words, first: what it says over the time, and the time it starts at; client/SerpentDrive uses it too.)
function ClientVale.showTimer(parent: Instance, words: string?, first: string?): any
	hideTimer()
	local shadow, face = Ui.shadowed({
		Name = "ValeTimer",
		ZIndex = 40,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 136),
		Size = UDim2.fromOffset(280, 92),
		Parent = parent,
	}, { radius = 16, stroke = 2.5, drop = 4, dark = 0.3, color = Ui.WHITE })
	Ui.gradient("#24345c", "#14213d").Parent = face
	Ui.text({ Text = words or "THE ROOF IS COMING DOWN", TextSize = 15, Position = UDim2.fromOffset(0, 9), Size = UDim2.new(1, 0, 0, 18), TextColor3 = Color3.fromHex("#9fdcff"), Parent = face })
	local time = Ui.text({ Text = first or "75.0", TextSize = 40, Position = UDim2.fromOffset(0, 25), Size = UDim2.new(1, 0, 0, 42), Stroke = 2, Shadow = 3, Parent = face })
	-- How far up the tunnel.
	local track = Ui.new("Frame", { Name = "Way", Position = UDim2.fromOffset(20, 71), Size = UDim2.new(1, -40, 0, 10), BackgroundColor3 = Color3.fromHex("#0c1528"), Parent = face }, { Ui.corner(5) })
	local fill = Ui.new("Frame", { Name = "Done", Size = UDim2.fromScale(0.04, 1), BackgroundColor3 = Color3.fromHex("#ffc62e"), Parent = track }, { Ui.corner(5) })
	local big = Ui.text({ Name = "ValeGo", Text = "DRIVE!", TextSize = 64, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 250), Size = UDim2.fromOffset(500, 80), Stroke = 4, Shadow = 4, TextColor3 = Color3.fromHex("#ffe27a"), ZIndex = 40, Parent = parent })
	timer = { shadow = shadow, time = time, fill = fill, big = big }
	return timer
end

ClientVale.hideTimer = hideTimer

-- ---- All of it --------------------------------------------------------------------------------------

function ClientVale.start()
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local event = remotes:WaitForChild("Vale", 60) :: RemoteEvent?
		local function ask(action: string, id: string?)
			if event then
				event:FireServer(action, id or "")
			end
		end
		local popups = script.Parent:FindFirstChild("Popups")
		local function open(name: string)
			local card = popups and popups:FindFirstChild(name)
			if card then
				(require(card :: any) :: any).open(event)
			end
		end
		local banner: any = nil
		pcall(function()
			banner = require(script.Parent:FindFirstChild("PlaceBanner") :: any)
		end)

		-- ---- The rooms under the mountain --------------------------------------------------------
		type Room = { model: Model, ready: boolean, cells: { [string]: { list: { any }, model: Model?, x: number, z: number } }? }
		local rooms: { [string]: Room } = {}
		local dress: { [string]: (Model) -> () } = {} -- what moves in each room, and its prompts
		local undress: { [string]: () -> () } = {}
		local refresh: () -> ()

		-- Builds a room (yields; done when it returns), or waits for one that's being built.
		local function build(id: string)
			local had = rooms[id]
			if had then
				while not had.ready and rooms[id] == had do
					task.wait()
				end
				return
			end
			local m = Instance.new("Model")
			m.Name = `Vale_{id}`
			local room: Room = { model = m, ready = false, cells = nil }
			rooms[id] = room
			m.Parent = workspace
			local r = Caves.ROOMS[id]
			local frame = CFrame.new(r.x, r.y, r.z)
			local low = Detail.low()
			if id == "tunnel" then
				-- (Long: only what's near you is drawn, a cell at a time.)
				local cells = {}
				for _, p in Caves.pieces(id) do
					if not (low and p.lod == "fine") then
						local cx, cz = math.floor(p.u / CELL), math.floor(p.v / CELL)
						local key = `{cx},{cz}`
						local c = cells[key]
						if not c then
							c = { list = {}, model = nil :: Model?, x = r.x + (cx + 0.5) * CELL, z = r.z + (cz + 0.5) * CELL }
							cells[key] = c
						end
						table.insert(c.list, p)
					end
				end
				room.cells = cells
			else
				local n = 0
				for _, p in Caves.pieces(id) do
					if low and p.lod == "fine" then
						continue
					end
					local part = Farmland.makePart(p, frame) :: BasePart
					part.CastShadow = false
					part.Parent = m
					n += 1
					if n % BUDGET == 0 then
						task.wait()
						if rooms[id] ~= room then
							return
						end
					end
				end
			end
			local ok, err = pcall(dress[id], m)
			if not ok then
				warn(`Vale: {id}: {err}`)
			end
			room.ready = true
			refresh()
		end
		local function clear(id: string)
			local room = rooms[id]
			if room then
				rooms[id] = nil
				if undress[id] then
					undress[id]()
				end
				room.model:Destroy()
			end
		end
		-- The tunnel's cells round a point: those in sight made (nearest first), the rest let go.
		local function cellsAt(p: Vector3, all: boolean?)
			local room = rooms.tunnel
			if not room or not room.cells then
				return
			end
			local r = Caves.ROOMS.tunnel
			local frame = CFrame.new(r.x, r.y, r.z)
			local todo = {}
			for _, c in room.cells do
				local d = math.sqrt((c.x - p.X) ^ 2 + (c.z - p.Z) ^ 2)
				if d < SEE and not c.model then
					table.insert(todo, { c = c, d = d })
				elseif d > SEE + CELL and c.model then
					c.model:Destroy()
					c.model = nil
				end
			end
			table.sort(todo, function(a, b)
				return a.d < b.d
			end)
			for i, q in todo do
				if i > 1 and not all then
					break
				end
				local m = Instance.new("Model")
				m.Name = "Reach"
				parts(q.c.list, frame, m)
				m.Parent = room.model
				q.c.model = m
			end
		end

		-- Stepping through a door: a wash of colour, the room on the other side built, and there.
		local moving = false
		local function move(to: any, colour: string?, into: string?, words: string?)
			if moving then
				return
			end
			local character, _, humanoid = body()
			if not character or not humanoid then
				return
			end
			if driving(humanoid) then
				toast("Hop out of the car first 🚶")
				return
			elseif player:GetAttribute("Ski") ~= nil then
				toast("Take your skis off first 🎿")
				return
			end
			moving = true
			task.spawn(function()
				local f = flash(colour)
				sfx("sparkle")
				task.wait(0.4)
				local ok, err = pcall(function()
					if into then
						build(into)
					end
					if character.Parent then
						CheckpointWarp.place(character, CFrame.new(to.x, to.y, to.z) * CFrame.Angles(0, to.yaw or 0, 0))
					end
				end)
				if not ok then
					warn("Vale:", err)
				end
				task.wait(0.2)
				unflash(f)
				moving = false
				if words then
					toast(words)
				end
			end)
		end
		local function spot(p: At, yaw: number): any
			return { x = p.x, y = p.y, z = p.z, yaw = yaw }
		end
		-- Back to a safe spot after a fall, a scalding, or a slip.
		local falling = false
		local function back(to: any, colour: string, words: string)
			local character = player.Character
			if falling or moving or not character then
				return
			end
			falling = true
			sfx("error")
			task.spawn(function()
				local f = flash(colour, 0.25)
				task.wait(0.3)
				if character.Parent then
					CheckpointWarp.place(character, CFrame.new(to.x, to.y, to.z) * CFrame.Angles(0, to.yaw or 0, 0))
				end
				toast(words)
				task.wait(0.3)
				unflash(f)
				falling = false
			end)
		end

		-- ---- The pins --------------------------------------------------------------------------------
		local outer: Model? = nil
		local pins: { [string]: { model: Model, base: CFrame, take: ProximityPrompt } } = {}
		local function addPin(id: string, at: At, yaw: number, parent: Instance)
			local base = CFrame.new(v3(at)) * CFrame.Angles(0, yaw, 0)
			local m = model(`Pin_{id}`, Props.pin(id), base, parent)
			sparkle(m:FindFirstChild("PinRim") :: BasePart, "#ffe28a")
			pins[id] = {
				model = m,
				base = base,
				take = prompt(parent, at, "Take the pin", Vale.PINS[id].name, 10, function()
					ask("take", id)
				end),
			}
		end
		-- The pin you've just won, big, turning over your head.
		local function flourish(id: string)
			local _, root = body()
			local cam = workspace.CurrentCamera
			if not root or not cam then
				return
			end
			local m = model("PinWon", Props.pin(id, 1.15), CFrame.identity, workspace)
			sparkle(m:FindFirstChild("PinRim") :: BasePart, "#ffe28a")
			local t = 0
			local c: RBXScriptConnection
			c = RunService.Heartbeat:Connect(function(dt)
				t += dt
				if t > 3 or not root.Parent then
					c:Disconnect()
					m:Destroy()
					return
				end
				-- (Up with a little spin, then facing you so its height can be read.)
				local rise = 1 - (1 - math.min(1, t / 0.6)) ^ 3
				local at = root.Position + Vector3.new(0, 2.6 + 2.2 * rise + 0.15 * math.sin(t * 3), 0)
				local eye = cam.CFrame.Position
				local face = CFrame.lookAt(at, Vector3.new(eye.X, at.Y, eye.Z))
				m:PivotTo(face * CFrame.Angles(0, (1 - rise) * math.pi * 4 + 0.25 * math.sin(t * 2.2), 0))
			end)
		end

		-- ---- Out on the mountain ----------------------------------------------------------------------
		local flags: { { gold: Model, green: Model } } = {}
		local mark: Model? = nil
		local markPrompt: ProximityPrompt? = nil
		local sockets: { [string]: Model } = {}
		local chain: Model? = nil
		local snoutIce: Model? = nil
		local eastPrompt: ProximityPrompt? = nil
		local clockPrompt: ProximityPrompt? = nil
		local bertil: any = nil
		local startedAt, stepWas = -math.huge, -1 -- when the quest began, this visit
		-- Wind flags: { model, the pole's head turned so +x is downwind, which wind }.
		local streamers: { { model: Model, head: CFrame, seed: number } } = {}
		local crevStreamers: { { model: Model, head: CFrame, seed: number } } = {}
		local function streamer(list: any, head: CFrame, parent: Instance)
			table.insert(list, { model = model("WindFlag", Props.streamer(), head, parent), head = head, seed = #list })
		end

		local function buildOuter()
			if outer then
				return
			end
			local m = Instance.new("Model")
			m.Name = "CometVault"
			m.Parent = workspace
			outer = m
			-- Old Bertil, behind the front desk.
			pcall(function()
				local B = Places.BERTIL
				local f = QuestFolk.build("bertil", Quests.LOOKS.bertil, CFrame.new(B.x, B.y, B.z) * CFrame.Angles(0, B.yaw, 0), m)
				bertil = f
				nameTag(m, f.head, "Old Bertil")
				prompt(m, Places.DESK, "Talk", "Old Bertil", 11, function()
					local s, done, step = state()
					local q = Quests.byId[Vale.QUEST]
					if done then
						toast("Old Bertil: \"So Augustin made it to the top after all.\"")
						return
					end
					-- (While pins are missing he says where one of them is.)
					if step >= 1 and os.clock() - startedAt >= 8 and Vale.count(s) < #Vale.ORDER then
						for _, id in Vale.ORDER do
							if not s.have[id] then
								toast(`Old Bertil: "{Vale.PINS[id].clue}."`)
								return
							end
						end
					end
					-- (The quest's own card says it the moment it starts.)
					if step < 1 or os.clock() - startedAt < 8 then
						return
					end
					toast(if step >= 1 then Quests.hint(q, step) or q.steps[step].text else q.steps[1].text)
				end)
			end)
			-- The ridge, the Old Line and the cave: their pins and ways in.
			local ridge = frameOf(Places.RIDGE)
			addPin("ridge", Places.RIDGE_PIN, Places.RIDGE.yaw, m)
			addPin("line", Places.LINE_PIN, SnowPlaces.FRAMES.oldline.yaw + math.pi, m)
			for _, k in { 2, 4, 7, 11, 14 } do
				local s = Places.SLABS[k + 1]
				local foot = ridge * CFrame.new(s.x + s.half - 0.3, s.y, s.z + 3)
				parts(Props.pole(), foot, m)
				streamer(streamers, foot * CFrame.new(0, 5, 0) * CFrame.Angles(0, math.pi, 0), m)
			end
			prompt(m, Places.CAVE_DOOR, "Step into the cave", "Steamvale", 11, function()
				move(spot(Caves.STEAM_IN, Caves.STEAM_YAW), "#f4e6d4", "steam")
			end)
			-- Devil's Drop's twelve flags.
			local run = Places.FLAGS
			for k, q in run do
				-- (Their cloth across the run, so it shows from above.)
				local n = run[math.min(#run, k + 1)]
				local p = run[math.max(1, k - 1)]
				local frame = CFrame.new(q.x, q.y, q.z) * CFrame.Angles(0, math.atan2(n.x - p.x, n.z - p.z), 0)
				flags[k] = { gold = model("GoldFlag", Props.flag(false), frame, m), green = model("GreenFlag", Props.flag(true), frame, m) }
			end
			-- The mark under the lake's ice.
			local L = Places.LAKE_MARK
			mark = model("LakeMark", Props.mark(), CFrame.new(L.x, L.y + 0.06, L.z), m)
			markPrompt = prompt(m, { x = L.x, y = L.y + 3, z = L.z }, "Dig through the ice", "Something glows", 11, function()
				ask("take", "lake")
			end)
			-- The lobby's clock: the pins in its sockets, and the prompt.
			local lodge = frameOf(Places.CLOCK_FRAME)
			for k, id in Vale.ORDER do
				local x, y, z = Places.socket(k)
				sockets[id] = model(`Set_{id}`, Props.pin(id, 0.52), lodge * CFrame.new(x, y, z), m)
			end
			clockPrompt = prompt(m, Places.CLOCK, "Look at the clock", "Altitude Clock", 12, function()
				local s, done = state()
				if s.clock or done then
					toast("Five pins, lowest to highest. The east wing is open 🕰️")
				elseif Vale.count(s) == 0 then
					toast("Five empty sockets, each the size of a ski pin 🕰️")
				else
					open("ValeClock")
				end
			end)
			-- The east wing's doors.
			chain = model("DoorChain", SnowPlaces.eastChain(), frameOf(Places.EAST_FRAME), m)
			eastPrompt = prompt(m, Places.EAST_DOOR, "Chained shut", "The East Wing", 11, function()
				local s, done = state()
				if s.clock or done then
					move(spot(Wing.BALL_IN, Wing.BALL_YAW), "#1a2230", "ball")
				else
					toast("Chained shut since 1931. Old Bertil at the front desk might know why 🔒")
					sfx("error")
				end
			end)
			-- The ice across the glacier's mouth.
			snoutIce = model("SnoutIce", Places.snoutFalls(), frameOf(Places.SNOUT), m)
			refresh()
		end
		local function clearOuter()
			if outer then
				outer:Destroy()
			end
			outer, mark, markPrompt, chain, snoutIce, eastPrompt, clockPrompt, bertil = nil, nil, nil, nil, nil, nil, nil, nil
			table.clear(flags)
			table.clear(sockets)
			table.clear(streamers)
			pins.ridge, pins.line = nil :: any, nil :: any
		end

		-- ---- What moves in each room -------------------------------------------------------------------
		local vents: { { ParticleEmitter } } = {}
		dress.steam = function(m: Model)
			addPin("steam", Caves.STEAM_PIN, 0, m)
			prompt(m, Caves.STEAM_EXIT, "Step out", "Steamvale", 11, function()
				move(spot(Places.CAVE_OUT, Places.CAVE_OUT_YAW), "#f4fafd")
			end)
			local low = Detail.low()
			for k, q in Caves.VENTS do
				local row = {}
				for j = -2, 2 do
					local a = anchor(m, "Vent", Caves.at("steam", j * 2.2, 0.2, q.z))
					a.Size = Vector3.new(1.6, 0.2, 1.6)
					table.insert(row, emitter(a, {
						Texture = SMOKE,
						Color = ColorSequence.new(Color3.fromHex("#d9cbb9")),
						LightEmission = 0.05,
						Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.6, 0.78), NumberSequenceKeypoint.new(1, 1) }),
						Size = fadeSize(1.6, 5),
						Lifetime = NumberRange.new(0.6, 0.95),
						Rate = if low then 16 else 34,
						Speed = NumberRange.new(13, 17),
						SpreadAngle = Vector2.new(7, 7),
						Rotation = NumberRange.new(0, 360),
						RotSpeed = NumberRange.new(-60, 60),
						Enabled = false,
					}))
				end
				vents[k] = row
			end
		end
		undress.steam = function()
			table.clear(vents)
			pins.steam = nil :: any
		end

		local cellarDoor: Model? = nil
		local cellarHinge = CFrame.identity
		local pianoGlow: ParticleEmitter? = nil
		local pianoPrompt: ProximityPrompt? = nil
		local cellarPrompt: ProximityPrompt? = nil
		dress.ball = function(m: Model)
			prompt(m, Wing.BALL_EXIT, "Step out", "The East Wing", 11, function()
				move(spot(Places.EAST_OUT, Places.EAST_OUT_YAW), "#f4fafd")
			end)
			pianoPrompt = prompt(m, Wing.PIANO_PROMPT, "Play", "Vale's Piano", 11, function()
				open("ValePiano")
			end)
			local P = Wing.PIANO
			local keys = anchor(m, "PianoGlow", Caves.at("ball", P.u, P.y + 3.6, P.v - 4))
			keys.Size = Vector3.new(5, 0.4, 1.2)
			pianoGlow = emitter(keys, {
				Texture = SPARKLES,
				Color = ColorSequence.new(Color3.fromHex("#ffe2a0")),
				LightEmission = 1,
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }),
				Size = fadeSize(0.35, 0),
				Lifetime = NumberRange.new(1.2, 2),
				Rate = 7,
				Speed = NumberRange.new(0.6, 1.4),
			})
			local r = Caves.ROOMS.ball
			local d = Wing.CELLAR_DOOR
			cellarHinge = CFrame.new(d.x - 3.05, r.y, d.z + 1.6)
			cellarDoor = model("CellarDoor", Props.cellarDoor(), cellarHinge, m)
			cellarPrompt = prompt(m, d, "Locked", "Wine Cellar", 11, function()
				local s, done = state()
				if s.song or done then
					move(Wing.CELLAR_IN, "#0c0a08", "cellar")
				else
					toast("Locked, and no keyhole. Something else must open it 🎹")
					sfx("error")
				end
			end)
		end
		undress.ball = function()
			cellarDoor, pianoGlow, pianoPrompt, cellarPrompt = nil, nil, nil, nil
		end

		dress.cellar = function(m: Model)
			prompt(m, Wing.CELLAR_EXIT, "Climb up", "The Ballroom", 10, function()
				move(Wing.CELLAR_BACK, "#0c0a08", "ball")
			end)
			prompt(m, Wing.CAGE, "Ride down", "Service Lift", 10, function()
				move(Caves.CREV_IN, "#0b1a26", "crev", "Down, down, down... into the ice 🧊")
			end)
		end

		type Slab = { part: BasePart, cf: CFrame, t: number, solid: boolean }
		local slabs: { [number]: { Slab } } = {}
		local cracking: { [number]: number } = {}
		dress.crev = function(m: Model)
			for i, h in Caves.COURSE do
				if h.kind == "crack" then
					local list: { any } = {}
					Caves.hopPieces(list, h, i, 0, 0, 0)
					local made = {}
					for _, part in parts(list, CFrame.new(h.x, h.y, h.z), m) do
						table.insert(made, { part = part, cf = part.CFrame, t = part.Transparency, solid = part.CanCollide })
					end
					slabs[i] = made
				elseif h.kind == "wind" then
					for k = 0, 2 do
						-- (On its poles, shared/ValeCaves hopPieces; it blows them out over the drop.)
						streamer(crevStreamers, CFrame.new(h.x + h.w / 2 - 0.3, h.y + 4.6, h.z - h.d / 2 + 5 + k * 12), m)
					end
				end
			end
			prompt(m, Caves.CREV_BACK, "Ride up", "Service Lift", 9, function()
				local c = Wing.CAGE
				move({ x = c.x, y = Caves.ROOMS.cellar.y + 3, z = c.z - 5, yaw = 0 }, "#0b1a26", "cellar")
			end)
			prompt(m, Caves.CREV_OUT, "Squeeze through", "A crack in the ice", 11, function()
				move(Caves.VAULT_IN, "#fff3d6", "vault")
			end)
		end
		undress.crev = function()
			table.clear(slabs)
			table.clear(cracking)
			table.clear(crevStreamers)
		end

		local comet: Model? = nil
		local block: Model? = nil
		local curtain: Model? = nil
		local arm: Model? = nil
		local leverPrompt: ProximityPrompt? = nil
		local armPivot = CFrame.identity
		local function showVault(m: Model)
			-- (The Comet back in its ice, the curtain down, the lever up.)
			for _, old in { comet, block, curtain } do
				if old then
					old:Destroy()
				end
			end
			local C = Caves.CAR
			comet = (require(script.Parent.DesertHQ) :: any).build(CFrame.new(C.x, C.y + 0.14, C.z) * CFrame.Angles(0, math.pi / 2, 0), "silvercomet")
			if comet then
				comet.Name = "SilverComet"
				comet.Parent = m
			end
			block = model("CometIce", Props.block(), CFrame.new(C.x, C.y, C.z), m)
			local r = Caves.ROOMS.vault
			curtain = model("IceGate", Props.curtain(), CFrame.new(r.x + 40, r.y, r.z), m)
			if arm then
				arm:PivotTo(armPivot * CFrame.Angles(0.7, 0, 0))
			end
			if leverPrompt then
				leverPrompt.Enabled = true
			end
		end
		dress.vault = function(m: Model)
			local r = Caves.ROOMS.vault
			local L = Caves.LEVER
			armPivot = CFrame.new(L.x, r.y + 3.1, L.z)
			arm = model("Lever", Props.leverArm(), armPivot, m)
			leverPrompt = prompt(m, L, "Pull the lever", "Ice Gate", 10, function()
				ask("lever")
			end)
			prompt(m, Caves.VAULT_BACK, "Squeeze back", "The Crevasses", 9, function()
				local o = Caves.CREV_OUT
				move({ x = o.x, y = o.y, z = o.z - 6, yaw = 0 }, "#0b1a26", "crev")
			end)
			showVault(m)
		end
		undress.vault = function()
			comet, block, curtain, arm, leverPrompt = nil, nil, nil, nil, nil
		end

		type Fall = { model: Model?, down: boolean }
		local falls: { [number]: Fall } = {}
		dress.tunnel = function(_m: Model)
			local P = Caves.PATH[1]
			cellsAt(Vector3.new(P.x, P.y, P.z), true)
		end
		local function clearFalls()
			for _, f in falls do
				if f.model then
					f.model:Destroy()
				end
			end
			table.clear(falls)
		end
		undress.tunnel = clearFalls

		-- ---- Each thing as the player's progress stands --------------------------------------------------
		local night = false
		refresh = function()
			local s, done, step = state()
			if step >= 1 and stepWas == 0 then
				startedAt = os.clock()
			end
			stepWas = step
			for id, q in pins do
				local have = s.have[id] == true or done
				q.model.Parent = if have then nil else (if id == "steam" then rooms.steam and rooms.steam.model else outer)
				q.take.Enabled = not have
			end
			local mask = (player:GetAttribute("ValeFlags") :: number?) or 0
			local hunt = not (s.have.drop or done)
			for k, f in flags do
				local on = bit32.band(bit32.rshift(mask, k - 1), 1) == 1
				f.gold.Parent = if hunt and not on then outer else nil
				f.green.Parent = if hunt and on then outer else nil
			end
			local glows = night and not (s.have.lake or done)
			if mark then
				mark.Parent = if glows then outer else nil
			end
			if markPrompt then
				markPrompt.Enabled = glows
			end
			for id, m in sockets do
				m.Parent = if s.clock or done or table.find(s.set, id) then outer else nil
			end
			-- (Set out of the clock's order they'd drop straight out, so each one's in its own socket.)
			if clockPrompt then
				clockPrompt.ActionText = if not (s.clock or done) and Vale.count(s) > 0 then "Set the pins" else "Look at the clock"
			end
			local wing = s.clock or done
			if chain then
				chain.Parent = if wing then nil else outer
			end
			if eastPrompt then
				eastPrompt.ActionText = if wing then "Step inside" else "Chained shut"
			end
			if snoutIce then
				snoutIce.Parent = if s.out or done then nil else outer
			end
			local cellar = s.song or done
			if cellarDoor then
				cellarDoor:PivotTo(cellarHinge * CFrame.Angles(0, if cellar then 1.9 else 0, 0))
			end
			if cellarPrompt then
				cellarPrompt.ActionText = if cellar then "Go down" else "Locked"
			end
			if pianoPrompt then
				pianoPrompt.Enabled = not cellar
			end
			if pianoGlow then
				pianoGlow.Enabled = not cellar
			end
		end
		player:GetAttributeChangedSignal("Vale"):Connect(refresh)
		player:GetAttributeChangedSignal("SideQuests"):Connect(refresh)
		player:GetAttributeChangedSignal("ValeFlags"):Connect(refresh)

		-- ---- The drive out -------------------------------------------------------------------------------
		local running = false
		local step = 1
		local function stopRun()
			running = false
			hideTimer()
			RaceLock.set("vale", nil)
		end
		local function startRun()
			running = true
			step = 1
			clearFalls()
			local hud = hudRoot()
			if hud then
				ClientVale.showTimer(hud)
			end
			RaceLock.set("vale", function()
				ask("leave")
			end)
			-- The ice bursts, the lever goes over, the curtain sinks into the floor.
			local room = rooms.vault
			local C = Caves.CAR
			if comet then
				comet:Destroy()
				comet = nil
			end
			if room and block then
				block:Destroy()
				block = nil
				for _, u in { -10, 0, 10 } do
					puff(room.model, Vector3.new(C.x + u, C.y + 3, C.z), 14, 9)
				end
			end
			if leverPrompt then
				leverPrompt.Enabled = false
			end
			if arm then
				arm:PivotTo(armPivot * CFrame.Angles(-0.7, 0, 0))
			end
			local gate = curtain
			if gate then
				curtain = nil
				local from = gate:GetPivot()
				local t = 0
				local c: RBXScriptConnection
				c = RunService.Heartbeat:Connect(function(dt)
					t += dt / 1.6
					if t >= 1 or not gate.Parent then
						c:Disconnect()
						gate:Destroy()
						return
					end
					gate:PivotTo(from * CFrame.new(0, -21 * t * t * (3 - 2 * t), 0))
				end)
			end
			sfx("unlock")
			sfx("thunder", 0.2)
		end
		-- The roof comes down a stretch ahead, always to one side of the way.
		local function dropFall(k: number)
			local f = Caves.fallAt(k)
			local room = rooms.tunnel
			if not room then
				return
			end
			local rest = CFrame.new(f.x, f.y, f.z) * CFrame.Angles(0, f.yaw, 0)
			local m = model("RoofFall", Props.fall(f.size, k), rest * CFrame.new(0, 17, 0), room.model)
			local fall: Fall = { model = m, down = false }
			falls[k] = fall
			local t = 0
			local c: RBXScriptConnection
			c = RunService.Heartbeat:Connect(function(dt)
				if not m.Parent then
					c:Disconnect()
					return
				end
				t += dt / 0.55
				if t < 1 then
					m:PivotTo(rest * CFrame.new(0, 17 * (1 - t * t), 0) * CFrame.Angles(0, 0, 0.25 * (1 - t)))
					return
				end
				c:Disconnect()
				m:PivotTo(rest)
				fall.down = true
				puff(room.model, rest.Position + Vector3.new(0, 1, 0), 12, 8)
				sfx("thunder", 0.12)
				pcall(function()
					(require(script.Parent.CarDrive) :: any).shake(0.35)
				end)
			end)
		end

		if event then
			event.OnClientEvent:Connect(function(action: string, id: string, result: string)
				if action == "take" then
					if result == "took" then
						local pin = Vale.PINS[id]
						toast(`{pin.name}! {pin.height} m {pin.icon} ({Vale.count((state()))}/5)`)
						sfx("sparkle")
						flourish(id)
					elseif result == "day" then
						toast("Only ice by daylight. Come back after dark 🌙")
					end
				elseif action == "flags" then
					local n = tonumber(result) or 0
					if n >= Places.FLAG_COUNT then
						toastNow(`All twelve in one run! {Vale.PINS.drop.name}, {Vale.PINS.drop.height} m 🚩`)
						sfx("unlock")
						flourish("drop")
					else
						toastNow(`Gold flag {n}/{Places.FLAG_COUNT} 🚩`)
						sfx("sparkle")
					end
				elseif action == "place" and result == "open" then
					toast("The clock strikes. Chains fall somewhere to the east 🕰️")
				elseif action == "press" and result == "open" then
					toast("The cellar door swings open 🍾")
				elseif action == "lever" and result == "car" then
					toast("The Comet won't start. Try the lever again")
				elseif action == "escape" then
					if result == "go" then
						local ok, err = pcall(startRun)
						if not ok then
							warn("Vale:", err)
						end
					else
						stopRun()
						local f = flash(if result == "won" then "#ffffff" else "#d9edf7", 0.35)
						if result == "won" then
							sfx("win")
							-- (The car's heading is kept by client/CarDrive, which would turn it straight
							-- back: told the way out once the server's set it down there.)
							task.spawn(function()
								local out = v3(Places.SNOUT_OUT)
								for _ = 1, 40 do
									task.wait(0.05)
									local _, root = body()
									if root and (root.Position - out).Magnitude < 30 then
										pcall(function()
											(require(script.Parent.CarDrive) :: any).place(CFrame.new(root.Position) * CFrame.Angles(0, Places.SNOUT_YAW, 0))
										end)
										return
									end
								end
							end)
						else
							sfx("error")
						end
						task.delay(1.5, function()
							unflash(f)
							clearFalls()
							local room = rooms.vault
							if room and room.ready then
								showVault(room.model)
							end
							if result == "won" then
								toast("Out into the light, the Silver Comet with you! 🏔️")
							elseif result == "late" then
								toast("The roof came down first. Pull the lever and try again")
							else
								toast("The Comet's back in its ice. Pull the lever to try again")
							end
						end)
					end
				end
				refresh()
			end)
		end
		player.CharacterAdded:Connect(function()
			falling, moving = false, false
			stopRun()
		end)

		-- ---- Every frame -----------------------------------------------------------------------------------
		local where: string? = nil
		local check = 0
		local onRidgeAt = -math.huge
		local spin = 0
		local function fly(list: any, wind: number, whip: number, eye: Vector3)
			for _, q in list do
				if q.model.Parent and (q.head.Position - eye).Magnitude < 220 then
					-- (Hanging in the calm, flapping as it's warned, straight out in a gust.)
					local up = math.max(whip * 0.8, wind)
					local flap = math.sin(spin * (5 + 14 * up) + q.seed) * (0.08 + 0.2 * up)
					q.model:PivotTo(q.head * CFrame.Angles(0, flap, 0) * CFrame.Angles(0, 0, -1.25 * (1 - up) + flap * 0.4))
				end
			end
		end
		local function pinsTurn(eye: Vector3)
			for id, q in pins do
				if q.model.Parent and (q.base.Position - eye).Magnitude < 260 then
					q.model:PivotTo(q.base * CFrame.new(0, 0.2 * math.sin(spin * 1.7 + #id), 0) * CFrame.Angles(0, 0.5 * math.sin(spin * 0.9), 0))
				end
			end
		end
		local SHAKE, GONE, BACK = 0.9, 1.4, 4.5
		RunService.Heartbeat:Connect(function(dt)
			if not outer and next(rooms) == nil then
				return
			end
			spin += dt
			local cam = workspace.CurrentCamera
			local eye = if cam then cam.CFrame.Position else Vector3.zero
			pinsTurn(eye)
			if bertil and (Vector3.new(Places.BERTIL.x, Places.BERTIL.y, Places.BERTIL.z) - eye).Magnitude < 120 then
				pcall(QuestFolk.update, bertil, spin, eye)
			end
			local now = workspace:GetServerTimeNow()
			local wind, whip = Places.wind(now)
			fly(streamers, wind, whip, eye)
			fly(crevStreamers, wind, whip, eye)
			-- The slabs that crack: a shiver, then gone, then back.
			for i, t0 in cracking do
				local t = t0 + dt
				cracking[i] = t
				local list = slabs[i] or {}
				if t < SHAKE then
					local j = 0.06 + t * 0.18
					for _, q in list do
						q.part.CFrame = q.cf * CFrame.new((math.random() - 0.5) * j, 0, (math.random() - 0.5) * j)
					end
				elseif t < GONE then
					local k = (t - SHAKE) / (GONE - SHAKE)
					for _, q in list do
						q.part.CanCollide = false
						q.part.CFrame = q.cf + Vector3.new(0, -k * k * 14, 0)
						q.part.Transparency = q.t + (1 - q.t) * k
					end
				elseif t < BACK then
					for _, q in list do
						q.part.Transparency = 1
					end
				else
					for _, q in list do
						q.part.CFrame = q.cf
						q.part.Transparency = q.t
						q.part.CanCollide = q.solid
					end
					cracking[i] = nil
				end
			end
			for k, row in vents do
				local blow, hiss = Caves.vent(k, now)
				for _, e in row do
					local on = blow > 0.05 or hiss > 0
					if e.Enabled ~= on then
						e.Enabled = on
					end
					e.TimeScale = if blow > 0.05 then 1 else 0.35
				end
			end

			-- The player: wind, falls, steam.
			local _, root, humanoid = body()
			if not root or not humanoid or humanoid.Health <= 0 then
				return
			end
			local p = root.Position
			if where == "tunnel" or (running and where == "vault") then
				cellsAt(p)
			end
			if running then
				local ends = player:GetAttribute("ValeRun")
				local t = timer
				if t and type(ends) == "number" then
					local left = math.clamp(ends - now, 0, Caves.ESCAPE_TIME)
					Ui.setText(t.time, string.format("%.1f", left))
					t.time.TextColor3 = if left < 10 then Color3.fromHex("#ff8a80") else Color3.new(1, 1, 1)
					t.big.Visible = ends - now > Caves.ESCAPE_TIME - 1.2
					t.fill.Size = UDim2.fromScale(math.clamp(step / (#Caves.PATH - 3), 0.04, 1), 1)
				end
				if where == "tunnel" then
					step = math.max(step, Caves.stepAt(p.X, p.Y, p.Z))
					-- (Far enough ahead to be seen coming at any speed.)
					local ahead = 7 + math.floor(root.AssemblyLinearVelocity.Magnitude * 0.09)
					for k, f in Caves.FALLS do
						if not falls[k] and f.step > step and f.step - step <= ahead then
							dropFall(k)
						end
					end
				end
				return
			end
			if falling or moving or driving(humanoid) or root.Anchored or player:GetAttribute("Ski") ~= nil then
				return
			end
			if where == "steam" then
				if Caves.scalded(p.X, p.Y, p.Z, now) then
					back(spot(Caves.STEAM_IN, Caves.STEAM_YAW), "#fff3e2", "Scalding! Wait for the steam to drop, then go ♨️")
				end
			elseif where == "crev" then
				if Caves.fell(p.X, p.Y, p.Z) then
					back(Caves.backTo(check), "#0b1a26", if check > 0 then "Caught! Back to the checkpoint" else "Caught! Back to the start")
					return
				end
				local i = Caves.standing(p.X, p.Y, p.Z)
				local h = if i then Caves.COURSE[i] else nil
				if not i or not h then
					return
				end
				if h.kind == "check" then
					local n = 0
					for j = 1, i do
						if Caves.COURSE[j].kind == "check" then
							n += 1
						end
					end
					if n > check then
						check = n
						toastNow("Checkpoint! ✓")
						sfx("sparkle")
					end
				elseif h.kind == "crack" and not cracking[i] and humanoid.FloorMaterial ~= Enum.Material.Air then
					cracking[i] = 0
					sfx("step")
				elseif h.kind == "wind" and wind > 0 then
					root.CFrame += Vector3.new(Places.PUSH * 0.62 * wind * dt, 0, 0)
				end
			elseif where == nil then
				if Places.onRidge(p.X, p.Y, p.Z) then
					onRidgeAt = os.clock()
					local lx, lz = Places.toRidge(p.X, p.Z)
					if wind > 0 and not Places.sheltered(lx, lz) then
						local yaw = Places.RIDGE.yaw
						local push = Places.PUSH * wind * dt
						root.CFrame += Vector3.new(-math.cos(yaw) * push, 0, math.sin(yaw) * push)
					end
				elseif os.clock() - onRidgeAt < 8 and Places.offRidge(p.X, p.Y, p.Z) then
					onRidgeAt = -math.huge
					back(spot(Places.RIDGE_START, Places.RIDGE_YAW), "#f4fafd", "Blown off! When the red flags whip, get behind a rock 🚩")
				end
			end
		end)

		-- ---- Where they are: what's built, the light, the names ---------------------------------------------
		local function share(kind: string): (Vector3) -> number
			return function(_p: Vector3): number
				return if where ~= nil and (where == "steam") == (kind == "steam") then 1 else 0
			end
		end
		pcall(function()
			PlaceSounds.place("valeSteam", share("steam"))
			PlaceSounds.place("valeIce", share("ice"))
		end)
		local greeted: { [string]: boolean } = {}
		local leftAt: { [string]: number } = {}
		local wait = 0
		RunService.Heartbeat:Connect(function(dt)
			wait -= dt
			if wait > 0 then
				return
			end
			wait = 0.25
			local _, root = body()
			if not root then
				return
			end
			local p = root.Position
			if player:GetAttribute("InSnowcrest") == true then
				if not outer then
					task.spawn(buildOuter)
				end
			elseif outer then
				clearOuter()
			end
			local dark = clock.isNight() == true
			if dark ~= night then
				night = dark
				refresh()
			end
			local now = Caves.where(p.X, p.Y, p.Z)
			if now ~= where then
				where = now
				DayNight.setIndoor(if now then LIGHT[now] else nil)
				-- (The town's buttons step aside, and client/Horizon takes the far land away, as in the
				-- other secret places.)
				player:SetAttribute("ExploringVale", if now then true else nil)
				if now ~= "crev" and not falling then
					check = 0
				end
				local b = if now then BANNERS[now] else nil
				if now and b and not greeted[now] and banner and type(banner.show) == "function" then
					greeted[now] = true
					pcall(banner.show, b[1], b[2], b[3], true)
				end
			end
			-- The room you're in and what it opens onto; any other's cleared a little after you've gone.
			local keep: { [string]: boolean } = {}
			if now then
				keep[now] = true
				for _, id in NEXT[now] do
					keep[id] = true
				end
				if not rooms[now] then
					task.spawn(build, now)
				elseif rooms[now].ready then
					local ahead = NEXT[now][1]
					if ahead and not rooms[ahead] then
						task.spawn(build, ahead)
					end
				end
			end
			for id in rooms do
				if keep[id] or moving or falling then
					leftAt[id] = os.clock()
				elseif os.clock() - (leftAt[id] or 0) > 8 then
					clear(id)
				end
			end
		end)
	end)
end

return ClientVale
