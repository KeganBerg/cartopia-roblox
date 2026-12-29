--!strict
-- Halloran's Lab on the player's screen (shared/CliffLab has the rules, CliffHall and LabRooms the
-- rooms, LabProps the rock and the truck, server/CliffLab keeps what they've done): the slate truck
-- at night and its light signal, the FLASH button at the rock, the great hall (built once the rock
-- opens for you and you're near), its gates into the five experiments (client/LabRide drives the
-- car there), their clocks, falls, checkpoints and timer, Wendell and the tapes, the gravity wheel,
-- the 90 second run up to the ceiling, and the sixth car coming down.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lab = require(Shared:WaitForChild("CliffLab")) :: any
local Hall = require(Shared:WaitForChild("CliffHall")) :: any
local Rooms = require(Shared:WaitForChild("LabRooms")) :: any
local Props = require(Shared:WaitForChild("LabProps")) :: any
local Landscape = require(Shared:WaitForChild("Landscape")) :: any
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
local CarDrive = require(script.Parent.CarDrive) :: any
local LabRide = require(script.Parent.LabRide) :: any

local CliffLab = {}

local BUDGET = 160 -- parts built a frame
local NEAR = 320 -- studs from the rock: the hall's built (once it's open), the rock and tracks are drawn
local FAR = 480
local LAB = Landscape.LAB
local HALL = CFrame.new(LAB.x, LAB.floor, LAB.face)

local player = Players.LocalPlayer

local function look(ambient: string, exposure: number, fog: string, from: number, to: number): any
	return {
		ambient = Color3.fromHex(ambient),
		brightness = 0,
		exposure = exposure,
		bloom = 0.35,
		threshold = 1.4,
		saturation = 0.08,
		contrast = 0.07,
		fog = Color3.fromHex(fog),
		fogStart = from,
		fogEnd = to,
	}
end
local LIGHT = {
	hall = look("#8b93a3", 0, "#2a303c", 160, 620),
	feather = look("#8ba3b9", 0.05, "#1c3a50", 160, 640),
	magnet = look("#989182", 0.05, "#2c2a22", 140, 520),
	bounce = look("#92ad9e", 0.1, "#1a3326", 120, 480),
	phase = look("#948990", 0, "#2e2028", 140, 520),
	flip = look("#837b9c", 0, "#241a3a", 140, 620),
	run = look("#878a9b", 0, "#241f30", 160, 640),
} :: { [string]: any }

-- ---- Small helpers ----------------------------------------------------------------------------------

local function hudRoot(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end
-- News of the moment: shown at once, not after what's queued.
local function toast(text: string)
	pcall(function()
		(require(script.Parent.Hud) :: any).lastInput = os.clock()
	end)
	local root = hudRoot()
	local list = root and root:FindFirstChild("Toasts")
	if list then
		local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
		task.delay(4, function()
			Motion.out(t)
		end)
	end
end
local function sfx(name: string, loud: number?)
	pcall(function()
		local f: any = (Sfx :: any)[name]
		if type(f) == "function" then
			f(loud)
		end
	end)
end
local function body(): (Model?, BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return character, root, character and character:FindFirstChildOfClass("Humanoid")
end
local function driving(): boolean
	return player:GetAttribute("Driving") == true
end
local function state(): any
	return Lab.decode(player:GetAttribute("CliffLab") :: string?)
end
local function serverNow(): number
	return workspace:GetServerTimeNow()
end
-- A time as it's read off a stopwatch: 14.32, or 1:04.32.
local function stopwatch(ms: number): string
	local s = ms / 1000
	return if s < 60 then string.format("%.2f", s) else string.format("%d:%05.2f", s // 60, s % 60)
end
CliffLab.stopwatch = stopwatch

local function anchor(parent: Instance, at: Vector3): Part
	local a = Instance.new("Part")
	a.Name = "LabSpot"
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.CanTouch = false
	a.Transparency = 1
	a.Size = Vector3.one
	a.Position = at
	a.Parent = parent
	return a
end
local function prompt(parent: Instance, at: Vector3, action: string, object: string, distance: number, go: () -> ()): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = 0
	p.MaxActivationDistance = distance
	p.RequiresLineOfSight = false
	p.Parent = anchor(parent, at)
	p.Triggered:Connect(go)
	return p
end

type Tags = { [string]: { BasePart } }
-- One piece as a part: what LabRide needs to know about it goes on as attributes.
local function piece(p: any, frame: CFrame, parent: Instance, tags: Tags?): BasePart
	local part = Farmland.makePart(p, frame) :: BasePart
	part.CastShadow = false
	if p.steel then
		part:SetAttribute("Steel", true)
	end
	if p.phase then
		part:SetAttribute("Phase", p.phase)
	end
	if p.tag and tags then
		local list = tags[p.tag] or {}
		tags[p.tag] = list
		table.insert(list, part)
	end
	part.Parent = parent
	return part
end
local function each(tags: Tags?, tag: string, fn: (BasePart) -> ())
	for _, part in (tags and tags[tag]) or {} do
		fn(part)
	end
end

-- A soft wash of colour over the whole screen, and its clearing.
local function flash(colour: string, fade: number): Frame?
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "LabFlash"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	gui.ResetOnSpawn = false
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.fromHex(colour)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = gui
	gui.Parent = pg
	TweenService:Create(f, TweenInfo.new(fade, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { BackgroundTransparency = 0 }):Play()
	return f
end
local function unflash(f: Frame?)
	if f then
		local t = TweenService:Create(f, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { BackgroundTransparency = 1 })
		t.Completed:Connect(function()
			if f.Parent then
				(f.Parent :: Instance):Destroy()
			end
		end)
		t:Play()
	end
end

-- ---- What's on the screen ---------------------------------------------------------------------------

-- An experiment's timer (the time trials' place and look, client/Trials): its name, the time, and
-- the gold time to beat. set(time, line?, colour?) changes it.
function CliffLab.timerCard(parent: Instance, name: string, colour: string, line: string, keyWord: string?): any
	local hints = keyWord ~= nil and not UserInputService.TouchEnabled
	local shadow, face = Ui.shadowed({
		Name = "LabTimer",
		ZIndex = 20,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 136),
		Size = UDim2.fromOffset(250, if hints then 136 else 96),
		Parent = parent,
	}, { radius = 16, stroke = 2.5, drop = 4, dark = 0.3, color = Ui.WHITE })
	Ui.gradient("#2c3444", "#161c28").Parent = face
	Ui.text({ Name = "What", Text = name, TextSize = 17, Position = UDim2.fromOffset(0, 9), Size = UDim2.new(1, 0, 0, 19), TextColor3 = Color3.fromHex(colour), Parent = face })
	local time = Ui.text({ Name = "Time", Text = "0.00", TextSize = 38, Position = UDim2.fromOffset(0, 27), Size = UDim2.new(1, 0, 0, 40), Stroke = 2, Shadow = 3, Parent = face })
	-- On a computer: which key does this experiment's trick, on a cap at the card's foot.
	if hints and keyWord then
		local okPad, pad = pcall(function()
			return UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled
		end)
		local key = if okPad and pad then "R1" else "SPACE"
		local a, b = math.ceil(Ui.textWidth(key, 15)) + 16, math.ceil(Ui.textWidth(keyWord, 17)) + 4
		local w = a + b + 34
		local hint = Ui.new("Frame", { Name = "LabKey", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 92), Size = UDim2.fromOffset(w, 36), BackgroundColor3 = Color3.fromHex("#0c1119"), BackgroundTransparency = 0.25, Parent = face }, { Ui.round() })
		local cap = Ui.new("Frame", { Position = UDim2.fromOffset(12, 6), Size = UDim2.fromOffset(a, 24), BackgroundColor3 = Ui.WHITE, Parent = hint }, { Ui.corner(7) })
		Ui.text({ Text = key, Body = true, Weight = "heavy", TextSize = 15, TextColor3 = Color3.fromHex("#263238"), Size = UDim2.fromScale(1, 1), Parent = cap })
		Ui.text({ Name = "LabKeyWord", Text = keyWord, TextSize = 17, Position = UDim2.fromOffset(12 + a + 8, 0), Size = UDim2.fromOffset(b, 36), Parent = hint })
	end
	local under = Ui.text({ Name = "Under", Text = line, TextSize = 17, Position = UDim2.fromOffset(0, 68), Size = UDim2.new(1, 0, 0, 19), TextColor3 = Color3.fromHex("#ffd75e"), Parent = face })
	return {
		shadow = shadow,
		set = function(t: string, words: string?, c: string?)
			if time.Text ~= t then
				Ui.setText(time, t)
			end
			if words and under.Text ~= words then
				Ui.setText(under, words)
			end
			if c then
				under.TextColor3 = Color3.fromHex(c)
			end
		end,
		pop = function()
			if not Motion.reduced() then
				Motion.pop(shadow)
			end
		end,
		gone = function()
			shadow:Destroy()
		end,
	}
end

-- A tape playing, or somebody talking: who, and their words, low on the screen over the driving
-- buttons' row. Returns what takes it away.
local talking: (() -> ())? = nil
function CliffLab.speech(parent: Instance, who: string, words: string, colour: string?): () -> ()
	if talking then
		talking()
	end
	local shadow, face = Ui.shadowed({
		Name = "LabSpeech",
		ZIndex = 41,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -112),
		Size = UDim2.fromOffset(560, 118),
		Parent = parent,
	}, { radius = 16, stroke = 2.5, drop = 4, dark = 0.3, color = Ui.WHITE })
	Ui.gradient("#2c3444", "#161c28").Parent = face
	Ui.text({ Name = "Who", Text = who, TextSize = 20, Position = UDim2.fromOffset(18, 10), Size = UDim2.new(1, -36, 0, 22), TextColor3 = Color3.fromHex(colour or "#ffd75e"), Parent = face })
	local label = Ui.text({ Name = "Words", Text = words, Body = true, TextSize = 19, TextWrapped = true, Position = UDim2.fromOffset(20, 34), Size = UDim2.new(1, -40, 1, -44), Parent = face })
	Ui.new("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 13, Parent = label })
	label.TextScaled = true
	if not Motion.reduced() then
		Motion.pop(shadow)
	end
	local gone = false
	local function go()
		if not gone then
			gone = true
			if talking == go then
				talking = nil
			end
			Motion.out(shadow)
		end
	end
	talking = go
	-- (As long as it takes to read.)
	task.delay(3 + #words / 17, go)
	return go
end

-- FLASH, at the rock: hold for long, tap for short. Five little lamps show what you've sent.
-- down(on): the lamps go on and off.
function CliffLab.signalCard(parent: Instance, down: (boolean) -> ()): any
	local shadow, face = Ui.shadowed({
		Name = "LabSignal",
		ZIndex = 20,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 136),
		Size = UDim2.fromOffset(330, 132),
		Parent = parent,
	}, { radius = 16, stroke = 2.5, drop = 4, dark = 0.3, color = Ui.WHITE })
	Ui.gradient("#2c3444", "#161c28").Parent = face
	local slots = {}
	for i = 1, Lab.FLASHES do
		local slot = Ui.new("Frame", { Name = "Slot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(165 + (i - 3) * 58, 30), Size = UDim2.fromOffset(48, 22), BackgroundColor3 = Color3.fromHex("#0c1119"), Parent = face }, { Ui.corner(11) })
		slots[i] = Ui.new("Frame", { Name = "Lit", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 0), BackgroundColor3 = Color3.fromHex("#ffe9a8"), Visible = false, Parent = slot }, { Ui.corner(8) })
	end
	local key = if UserInputService.TouchEnabled then "" else "  F"
	local _, button = Ui.button({ Name = "Flash", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 54), Size = UDim2.fromOffset(210, 62), Parent = face }, "gold", nil, { text = "💡 FLASH" .. key, textSize = 26, textShadow = 2 })
	local holding = false
	local conns = {
		button.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				holding = true
				down(true)
			end
		end),
		UserInputService.InputBegan:Connect(function(input: InputObject, typing: boolean)
			if not typing and (input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonY) then
				holding = true
				down(true)
			end
		end),
		UserInputService.InputEnded:Connect(function(input: InputObject)
			local t = input.UserInputType
			if holding and (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonY) then
				holding = false
				down(false)
			end
		end),
	}
	return {
		shadow = shadow,
		show = function(sent: string, colour: string?)
			for i, lit in slots do
				local c = string.sub(sent, i, i)
				lit.Visible = c ~= ""
				lit.Size = if c == "L" then UDim2.fromOffset(40, 14) else UDim2.fromOffset(14, 14)
				lit.BackgroundColor3 = Color3.fromHex(colour or "#ffe9a8")
			end
		end,
		gone = function()
			for _, c in conns do
				c:Disconnect()
			end
			shadow:Destroy()
		end,
	}
end

-- The board of best times on a wall-sized face: a row for each experiment, in its gate's colour.
-- rows: { [id] = { { name, ms } } }; mine: { [id] = ms }.
function CliffLab.timesBoard(part: BasePart, rows: { [string]: { any } }, mine: { [string]: number }, gold: { [string]: boolean })
	local gui = part:FindFirstChild("Times") :: SurfaceGui?
	if gui then
		gui:ClearAllChildren()
	else
		local g = Instance.new("SurfaceGui")
		g.Name = "Times"
		g.Face = Enum.NormalId.Front
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 30
		g.LightInfluence = 0
		g.Parent = part
		gui = g
	end
	local W, H = Props.BOARD.w * 30, Props.BOARD.h * 30
	local function cell(text: string, x: number, y: number, w: number, h: number, size: number, colour: string, align: Enum.TextXAlignment?)
		local l = Ui.text({ Text = text, TextSize = size, TextColor3 = Color3.fromHex(colour), TextXAlignment = align or Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Parent = gui })
		return l
	end
	cell("BEST TIMES", 0, 16, W, 60, 54, "#ffffff")
	local X = { 34, 340, 466, 610 }
	cell("GOLD", X[2], 84, 130, 30, 24, "#ffd75e")
	cell("YOU", X[3], 84, 140, 30, 24, "#9fdcff")
	cell("FASTEST", X[4], 84, W - X[4] - 30, 30, 24, "#c9d2de")
	for i, g in Hall.GATES do
		local y = 120 + (i - 1) * 86
		local row = Ui.new("Frame", { BackgroundColor3 = Color3.fromHex(g.c), BackgroundTransparency = 0.84, Position = UDim2.fromOffset(22, y), Size = UDim2.fromOffset(W - 44, 78), BorderSizePixel = 0, ZIndex = 0, Parent = gui }, { Ui.corner(14) })
		local _ = row
		cell(g.name, X[1], y, 304, 78, 40, g.c, Enum.TextXAlignment.Left)
		cell(string.format("%d.00", Lab.GOLD[g.id]), X[2], y, 130, 78, 34, "#ffd75e")
		cell(if mine[g.id] then stopwatch(mine[g.id]) else "...", X[3], y, 140, 78, 34, if gold[g.id] then "#ffd75e" else "#ffffff")
		for k = 1, 2 do
			local r = rows[g.id] and rows[g.id][k]
			-- (A lone name sits in the row's middle.)
			local ry = if rows[g.id] and rows[g.id][2] then y + 4 + (k - 1) * 36 else y + 22
			if r then
				-- (A long name shrinks to fit instead of ending in dots.)
				cell(r.name, X[4] + 6, ry, 254, 34, math.min(26, math.floor(254 / (0.62 * #r.name))), if k == 1 then "#ffffff" else "#aeb8c6", Enum.TextXAlignment.Left)
				cell(stopwatch(r.ms), X[4] + 268, ry, W - X[4] - 304, 34, 26, if k == 1 then "#ffffff" else "#aeb8c6", Enum.TextXAlignment.Right)
			elseif k == 1 then
				cell("Nobody yet", X[4], y, W - X[4] - 30, 78, 26, "#8a95a5")
			end
		end
	end
end

-- ---- All of it --------------------------------------------------------------------------------------

local function run()
	local remotes = ReplicatedStorage:WaitForChild("Cartopia")
	local event = remotes:WaitForChild("CliffLab", 60) :: RemoteEvent?
	if not event then
		return
	end
	local function ask(action: string, id: string?)
		event:FireServer(action, id or "")
	end
	local banner: any = nil
	pcall(function()
		banner = require(script.Parent:FindFirstChild("PlaceBanner") :: any)
	end)
	local popups = script.Parent:FindFirstChild("Popups")
	local function speak(who: string, words: string, colour: string?)
		local root = hudRoot()
		if root then
			CliffLab.speech(root, who, words, colour)
		end
	end

	-- ---- Rooms, built when they're wanted ----------------------------------------------------------
	type Room = { model: Model, tags: Tags, ready: boolean }
	local rooms: { [string]: Room } = {}
	local dress: { [string]: (Room) -> () } = {}
	local undress: { [string]: () -> () } = {}
	-- Builds one (yields; there when it returns), or waits for one that's being built.
	local function build(id: string): Room?
		local had = rooms[id]
		if had then
			while not had.ready and rooms[id] == had do
				task.wait()
			end
			return rooms[id]
		end
		local m = Instance.new("Model")
		m.Name = `CliffLab_{id}`
		local room: Room = { model = m, tags = {}, ready = false }
		rooms[id] = room
		m.Parent = workspace
		local list, frame
		if id == "hall" then
			list, frame = Hall.all(), HALL
			for _, p in Props.board() do
				table.insert(list, p)
			end
		else
			local r = Rooms.ROOMS[id]
			list, frame = Rooms.pieces(id), CFrame.new(r.x, r.y, r.z)
		end
		local low = Detail.low()
		local n = 0
		for _, p in list do
			if low and p.lod == "fine" then
				continue
			end
			piece(p, frame, m, room.tags)
			n += 1
			if n % BUDGET == 0 then
				task.wait()
				if rooms[id] ~= room then
					return nil
				end
			end
		end
		if dress[id] then
			local ok, err = pcall(dress[id], room)
			if not ok then
				warn(`Cliff lab: {id}: {err}`)
			end
		end
		room.ready = true
		return room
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

	-- Behind a wash of colour: whatever `during` does (it may yield).
	local covered = false
	local function behind(colour: string, fade: number, during: () -> ())
		if covered then
			return
		end
		covered = true
		task.spawn(function()
			local f = flash(colour, fade)
			task.wait(fade + 0.03)
			local ok, err = pcall(during)
			if not ok then
				warn(`Cliff lab: {err}`)
			end
			task.wait(0.12)
			covered = false
			unflash(f)
		end)
	end
	-- Puts the player down on their wheels (or feet) at `at`, looking along `look`.
	local function putAt(at: Vector3, look: Vector3)
		local character, root, humanoid = body()
		if not (character and root and humanoid) then
			return
		end
		local from = at + Vector3.new(0, root.Size.Y / 2 + humanoid.HipHeight + 0.2, 0)
		local cf = CFrame.lookAt(from, from + look)
		if driving() then
			CarDrive.place(cf)
		else
			CheckpointWarp.place(character, cf)
		end
	end
	local function roomFrame(id: string, c: any): CFrame
		local x, y, z = Rooms.at(id, c.u, c.y, c.v)
		local yaw = c.yaw or 0
		local at = Vector3.new(x, y + 0.05, z)
		return CFrame.lookAt(at, at + Vector3.new(math.sin(yaw), 0, math.cos(yaw)))
	end

	-- ---- The rock and the tyre tracks --------------------------------------------------------------------
	-- The door is the cliff itself: Terrain the server leaves over the mouth (shared/Landscape
	-- labSkin), cleared here, on this player's screen alone, from the top down so it seems to sink.
	-- (Terrain streams out and in again whole, so it's looked at now and then and cleared again.)
	local outside: Model? = nil
	local tunnelTags: Tags? = nil
	local truckAt: Vector3? = nil
	local doored: Tags? = nil
	local rockAt = 0 -- how far down it is now, 0..1
	local rockWant = 0
	local tunnel: Model? = nil -- the way in seen past the truck, before the hall is the player's
	local HIGH = 28 -- how much of it goes, up from the floor
	local ROCK = Lab.ROCK
	local REGION = Region3.new(Vector3.new(ROCK.x, ROCK.y, ROCK.z), Vector3.new(ROCK.x + ROCK.nx * 4, ROCK.y + ROCK.ny * 4, ROCK.z + ROCK.nz * 4))
	-- What it's made of when shut, from the server (Lab.packRock): Terrain read here while it's still
	-- streaming in, or part cleared, can't be told from the real thing.
	local stone: any, full: any, shutSum = nil, nil, 0
	local left = 0 -- how much of it stands now
	local stop: Part? = nil -- holds cars at the rock while it's shut: they climbed its foot
	local function readRock(): number
		local _, had = workspace.Terrain:ReadVoxels(REGION, 4)
		local sum = 0
		-- (Counted, not looped over with `in`: both tables also hold a Size.)
		for x = 1, #had do
			for y = 1, #had[x] do
				for _, q in had[x][y] do
					sum += q
				end
			end
		end
		return sum
	end
	-- Leaves the bottom (1 - k) of it standing. (Its lowest row, once open, is bare earth, level
	-- with the track, then just under the tunnel's concrete.)
	local function carve(k: number)
		if not full then
			return
		end
		local stands = (1 - k) * HIGH / 4
		local mats, now = {}, {}
		left = 0
		for x = 1, ROCK.nx do
			mats[x], now[x] = {}, {}
			for y = 1, ROCK.ny do
				mats[x][y], now[x][y] = {}, {}
				for z = 1, ROCK.nz do
					local most = if y == 1 then 1 - k * (if z <= 2 then 0.5 else 0.75) else math.clamp(stands - (y - 2), 0, 1)
					local q = math.min(full[x][y][z], most)
					now[x][y][z] = q
					mats[x][y][z] = if q <= 0 then Enum.Material.Air elseif y == 1 and k > 0.7 and (z > 1 or x >= 4 and x <= 6) then Enum.Material.Ground else stone[x][y][z]
					left += q
				end
			end
		end
		workspace.Terrain:WriteVoxels(REGION, 4, mats, now)
	end
	local looked = 0
	local function lookRock()
		if os.clock() < looked then
			return
		end
		looked = os.clock() + 0.5
		if not full then
			local mats, had, sum = Lab.unpackRock(ReplicatedStorage:GetAttribute(Lab.ROCK_KEY))
			if not mats then
				return -- (The server hasn't got to it.)
			end
			for x = 1, ROCK.nx do
				for y = 1, ROCK.ny do
					for z = 1, ROCK.nz do
						mats[x][y][z] = Enum.Material:FromValue(mats[x][y][z]) or Enum.Material.Rock
					end
				end
			end
			stone, full, shutSum = mats, had, sum
		end
		local sum = readRock()
		if sum < 12 then
			return -- (Not here yet.)
		end
		-- Just streamed in, or left with a hole in it: put as it should be.
		if rockAt > 0 and sum > left + 1.5 or rockAt == 0 and sum < shutSum - 0.5 then
			carve(rockAt * rockAt * (3 - 2 * rockAt))
		end
	end
	local function buildOutside()
		local m = Instance.new("Model")
		m.Name = "CliffLabRock"
		for _, p in Props.stones() do
			piece(p, HALL, m)
		end
		local wall = Instance.new("Part")
		wall.Name = "RockStop"
		wall.Anchored = true
		wall.Transparency = 1
		wall.CanQuery = false
		wall.CanTouch = false
		wall.CastShadow = false
		wall.Size = Vector3.new(46, 60, 14)
		wall.CFrame = HALL * CFrame.new(0, 20, -4.1) -- (A car's nose reaches past what stops it.)
		wall.Parent = m
		stop = wall
		m.Parent = workspace
		outside = m
		rockAt = if state().door then 1 else 0
		rockWant = rockAt
		looked = 0
	end
	local dust: ParticleEmitter? = nil
	local function moveRock(dt: number)
		lookRock()
		if stop then
			stop.CanCollide = rockAt < 0.95
		end
		if rockAt == rockWant then
			if dust then
				dust.Enabled = false
			end
			return
		end
		if not dust and outside then
			local a = anchor(outside, HALL * Vector3.new(0, 1, -2))
			a.Size = Vector3.new(38, 1, 4)
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"
			e.Color = ColorSequence.new(Color3.fromHex("#a59c8c"))
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
			e.Size = NumberSequence.new(3, 8)
			e.Lifetime = NumberRange.new(1, 1.8)
			e.Rate = 28
			e.Speed = NumberRange.new(2, 6)
			e.SpreadAngle = Vector2.new(60, 60)
			e.Parent = a
			dust = e
		end
		if dust then
			dust.Enabled = true
		end
		local step = dt / Lab.DOOR_TIME
		rockAt = if rockAt < rockWant then math.min(rockAt + step, rockWant) else math.max(rockAt - step, rockWant)
		carve(rockAt * rockAt * (3 - 2 * rockAt))
	end
	-- The steel doors at the tunnel's far end slide apart for a car (or the truck) that comes near.
	local apart = 0
	local function moveDoors(dt: number, p: Vector3)
		local room = rooms.hall
		local tags: Tags? = if room and room.ready then room.tags else tunnel and tunnelTags
		if not tags or not tags["leaf:-1"] then
			return
		end
		local at = HALL * Vector3.new(0, 6, Hall.V0 - 5)
		local near = (p - at).Magnitude < 75 or truckAt ~= nil and (truckAt - at).Magnitude < 75 or Lab.where(p.X, p.Y, p.Z) == "hall"
		-- (Not yet let in: they open for the truck, and shut behind it.)
		if not state().door then
			near = truckAt ~= nil and (truckAt - at).Magnitude < 40
		end
		local want = if near then 1 else 0
		if apart == want and tags == doored then
			return
		end
		doored = tags
		apart = if apart < want then math.min(apart + dt / 1.1, 1) else math.max(apart - dt / 1.1, 0)
		local e = apart * apart * (3 - 2 * apart)
		for _, q in { -1, 1 } do
			for i, part in tags[`leaf:{q}`] or {} do
				local home = part:GetAttribute("Home") :: Vector3?
				if not home then
					home = part.Position
					part:SetAttribute("Home", home)
				end
				part.Position = (home :: Vector3) + Vector3.new(q * e * (Hall.TUNNEL_W + 0.5), 0, 0)
			end
		end
	end

	-- ---- The slate truck ------------------------------------------------------------------------------------
	type Truck = { model: Model, run: number, spooked: boolean, tags: Tags, beam: SpotLight, said: boolean }
	local truck: Truck? = nil
	local function dropTruck()
		if not state().door then
			rockWant = 0
		end
		if truck then
			truck.model:Destroy()
			truck = nil
		end
		truckAt = nil
		-- Somebody who slipped in behind it, with nowhere to go: back out in front as the rock closes.
		local _, root = body()
		if tunnel and not state().door and root then
			local u, h, v = Lab.into(root.Position.X, root.Position.Y, root.Position.Z)
			if math.abs(u) < 22 and v > -4 and v < 90 and h > -20 and h < 40 then
				behind("#0d121b", 0.25, function()
					putAt(Vector3.new(Lab.OUTSIDE.x, Lab.OUTSIDE.y, Lab.OUTSIDE.z), Vector3.zAxis)
				end)
				toast("Shut out! The rock only lets you in if you flash the truck's lights back 💡")
			end
		end
		if tunnel then
			tunnel:Destroy()
			tunnel, tunnelTags = nil, nil
		end
	end
	-- The old canvas-topped truck the past drives, painted slate (blocks till its shapes are in). Its
	-- headlamps' glass is what glows.
	local function realTruck(m: Model, tags: Tags): boolean
		local ok, car = pcall(function()
			local Builder = require(ReplicatedStorage.Shared.Models.Builder) :: any
			local RealCar = require(ReplicatedStorage.Shared.RealCar) :: any
			if not Builder.has("svc:truck55") or not (Builder.previewMeshes or Builder.complete("svc:truck55")) then
				return nil
			end
			-- (Its nose is +Z, the props' -Z.)
			return RealCar.build({ model = "svc:truck55", color = Color3.fromHex("#5b6573"), cf = CFrame.Angles(0, math.pi, 0), scale = Props.TRUCK_LONG / 20.6 })
		end)
		if not ok or not car then
			return false
		end
		local beams = {}
		for _, d in car:GetDescendants() do
			if d:IsA("BasePart") then
				local c = string.lower(d.Color:ToHex())
				if c == "d39b55" or c == "8d5a3b" then
					d.Color = Color3.fromHex(if c == "d39b55" then "#737e8d" else "#434b57") -- (its canvas and boards too)
				elseif c == "fffde7" then
					table.insert(beams, d)
				end
			end
		end
		tags.beam = beams
		car.Parent = m
		return true
	end
	local function makeTruck(n: number): Truck
		local m = Instance.new("Model")
		m.Name = "SlateTruck"
		m.WorldPivot = CFrame.identity
		local tags: Tags = {}
		if not realTruck(m, tags) then
			for _, p in Props.truck() do
				local part = piece(p, CFrame.identity, m, tags)
				part.CanCollide = false
				part.CanQuery = false
			end
		end
		local a = anchor(m, Vector3.new(0, 3.7, -11))
		local beam = Instance.new("SpotLight")
		beam.Face = Enum.NormalId.Front
		beam.Angle = 62
		beam.Range = 58
		beam.Brightness = 2.2
		beam.Color = Color3.fromHex("#ffeec2")
		beam.Parent = a
		m.Parent = workspace
		return { model = m, run = n, spooked = false, tags = tags, beam = beam, said = false }
	end
	local function moveTruck(p: Vector3)
		local s = state()
		local dark = clock.isNight() == true
		if s.door or (not dark and not truck) then
			if truck or tunnel then
				dropTruck()
			end
			return
		end
		local at = serverNow()
		local n, t = math.floor(at / Lab.EVERY), at % Lab.EVERY
		local tr = truck
		if tr and tr.run ~= n then
			dropTruck()
			tr = nil
		end
		local pattern = Lab.pattern(Quests.nightId(DateTime.now().UnixTimestampMillis))
		local way, d, full, open = Lab.truck(t, pattern, tr ~= nil and tr.spooked)
		if not way then
			dropTruck()
			return
		end
		local x, y, z, yaw = Lab.along(way, d)
		local spot = Vector3.new(x, y, z)
		truckAt = spot
		if (spot - p).Magnitude > 1400 then
			dropTruck()
			return
		end
		local mine = tr
		if not mine then
			if not dark then
				return
			end
			mine = makeTruck(n)
			truck = mine
		end
		local T = mine :: Truck
		-- (Pitched to the slope between its axles.)
		local _, y1 = Lab.along(way, d + 8)
		local _, y0 = Lab.along(way, d - 8)
		T.model:PivotTo(CFrame.new(x, (y0 + y1) / 2, z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.atan2(y1 - y0, 16), 0, 0))
		-- (Turned down once it's in the tunnel: it lit the steel doors up white.)
		T.beam.Brightness = if z > LAB.face - 8 then 0.4 elseif full then 9 else 2.2
		T.beam.Range = if full then 60 else 46
		local glow = if full then Color3.fromHex("#ffffff") else Color3.fromHex("#e8cf8e")
		each(T.tags, "beam", function(part)
			part.Color = glow
			part.Material = if full then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end)
		if not T.spooked then
			rockWant = open
			if open > 0 and not tunnel then
				local m = Instance.new("Model")
				m.Name = "CliffLabTunnel"
				local tags: Tags = {}
				tunnelTags = tags
				for _, q in Hall.tunnel() do
					if q.lod ~= "fine" then
						local part = piece(q, HALL, m, tags)
						part.CanCollide = part.CanCollide or q.n == "Leaf"
					end
				end
				m.Parent = workspace
				tunnel = m
			end
			-- Somebody on its tail, or waiting on its track: it drives on by.
			if t < Lab.AT_TURN then
				local off = Landscape.labTrack(p.X, p.Z)
				local tail = (spot - p).Magnitude
				if tail < Lab.NOTICE or (off < 16 and t > Lab.AT_TURN - 3) then
					T.spooked = true
					if tail < 160 then
						toast("The truck saw you! It drives on. Hang further back next time 🚚")
					end
				elseif not T.said and tail < 130 and driving() then
					T.said = true
					toast("A slate-grey truck, out this late? Follow it, but not too close 🚚")
				end
			end
		end
	end

	-- ---- Flashing back -------------------------------------------------------------------------------------
	local signal: any = nil
	local sent = ""
	local downAt: number? = nil
	local head: SpotLight? = nil
	local quiet = 0 -- no signalling until then (what you sent is being looked at)
	local function lamp(on: boolean)
		if head and (not on or not head.Parent) then
			(head.Parent or head :: any):Destroy()
			head = nil
		end
		if on and not head and outside then
			local _, root = body()
			if root then
				local a = anchor(outside, root.Position)
				a.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 1, 0), HALL * Vector3.new(0, 12, -7))
				local l = Instance.new("SpotLight")
				l.Face = Enum.NormalId.Front
				l.Angle = 64
				l.Range = 60
				l.Brightness = 8
				l.Color = Color3.fromHex("#fff3cf")
				l.Parent = a
				head = l
			end
		end
	end
	local function dropSignal()
		if signal then
			signal.gone()
			signal = nil
		end
		lamp(false)
		sent, downAt = "", nil
	end
	local function press(on: boolean)
		if os.clock() < quiet or not signal then
			lamp(false)
			return
		end
		if on then
			if not downAt then
				downAt = os.clock()
				lamp(true)
				sfx("click")
			end
			return
		end
		local from = downAt
		downAt = nil
		lamp(false)
		if from then
			sent ..= if os.clock() - from >= Lab.LONG then "L" else "S"
			signal.show(sent)
			if #sent >= Lab.FLASHES then
				quiet = os.clock() + 1.2
				ask("signal", sent)
			end
		end
	end
	local function watchSignal(p: Vector3)
		local P = Lab.SPOT
		local there = driving() and not state().door and outside ~= nil and (p - Vector3.new(P.x, P.y, P.z)).Magnitude < Lab.SPOT_REACH and rockWant == 0
		if there and not signal then
			local root = hudRoot()
			if root then
				sent = ""
				signal = CliffLab.signalCard(root, press)
				signal.show("")
			end
		elseif not there and signal then
			dropSignal()
		end
	end

	-- ---- In an experiment ------------------------------------------------------------------------------------
	type Try = {
		id: string, room: Room, check: number, from: number?, asked: number, going: boolean, done: boolean,
		rings: { [number]: boolean }, lane: number, leg: number, was: Vector3, ended: number?, coreAsked: number,
	}
	local try: Try? = nil
	local card: any = nil
	local tint: Highlight? = nil
	local function paintCar(colour: string?)
		local character = player.Character
		tint = nil
		-- (Every one of them: a copy made of the car while it's tinted, client/CarDrive's for one,
		-- brings the tint and its tag along.)
		for _, d in CollectionService:GetTagged("LabTint") do
			d:Destroy()
		end
		local car = character and character:FindFirstChild("Car")
		if colour and car then
			local h = Instance.new("Highlight")
			h.Name = "LabTint"
			h:AddTag("LabTint")
			h.FillColor = Color3.fromHex(Rooms.PHASE_COLOUR[colour])
			h.FillTransparency = 0.45
			h.OutlineColor = h.FillColor
			h.OutlineTransparency = 0.2
			h.DepthMode = Enum.HighlightDepthMode.Occluded
			h.Adornee = car
			h.Parent = car
			tint = h
		end
	end
	local function dropCard()
		if card then
			card.gone()
			card = nil
		end
	end
	local function stopTry()
		try = nil
		dropCard()
		paintCar(nil)
		LabRide.stop()
		RaceLock.set("cliffLab", nil)
	end
	-- Back in the hall: in the car before the gate, or on foot if they got out.
	local function toHall(id: string?)
		build("hall")
		stopTry()
		local x, y, z = Lab.world(0, 0, Hall.V0 + 40)
		if id then
			x, y, z = Lab.gateOut(id)
		end
		-- (Away from the gate, looking up the hall.)
		putAt(Vector3.new(x, y, z), if id then Vector3.new(1, 0, 0.35).Unit else Vector3.zAxis)
	end
	local function leave()
		local t = try
		if t and not covered then
			behind("#0d121b", 0.25, function()
				ask("quit")
				toHall(if t.id ~= "run" then t.id else nil)
			end)
		end
	end

	local function startCard(id: string)
		dropCard()
		local root = hudRoot()
		if not root then
			return
		end
		if id == "run" then
			card = CliffLab.timerCard(root, "THE LAST RUN", "#ffb37a", "Up to the sixth car")
			return
		end
		for _, g in Hall.GATES do
			if g.id == id then
				card = CliffLab.timerCard(root, g.name, g.c, string.format("🥇 Gold %d.00", Lab.GOLD[id]), if LabRide.ACTIONS[id] ~= "" then LabRide.ACTIONS[id] else nil)
			end
		end
	end
	local HOW = {
		feather = "Everything floats. Take the ramp, fly through all four rings, then hold GLIDE for a soft landing",
		magnet = "The wheels grip steel. Drive up the wall and over the ceiling. LET GO drops you",
		bounce = "The car won't stop bouncing. Hold BOUNCE as you land to go twice as high",
		phase = "Drive through an arch to take its colour. A car goes through walls of its own colour",
		flip = "FLIP sends you to the ceiling and back. Cross over before every gap and fan",
		run = "All five in one drive! 90 seconds up to the sixth car",
	} :: { [string]: string }
	local onRide: (string, any) -> ()
	local function begin(id: string)
		if covered or try then
			return
		end
		ask(if id == "run" then "run" else "enter", id)
		if id == "run" then
			return -- (once the server says go)
		end
		behind(Rooms.COLOUR[id], 0.35, function()
			local room = build(id)
			if room and driving() then
				CliffLab.enter(id, room)
			end
		end)
		sfx("sparkle")
	end
	-- The way Magnet Mile's lane runs under the car (shared/LabDrive's lead).
	local function lane(s: any): any
		local r = Rooms.ROOMS.magnet
		local du, dy, dv = Rooms.lane(s.pos.X - r.x, s.pos.Y - r.y, s.pos.Z - r.z, s.up.X, s.up.Y)
		return vector.create(du, dy, dv)
	end
	-- And the hall's steel road: straight on, round its middle.
	local function road(s: any): any
		local off = s.pos.Z - LAB.face - Hall.ROAD.v
		return vector.create(s.up.Y, -s.up.X, if math.abs(off) > 4 then math.clamp(-(off - 4 * math.sign(off)) * 0.06, -0.4, 0.4) else 0)
	end
	function CliffLab.enter(id: string, room: Room)
		local start = Rooms.STARTS[id]
		local cf = roomFrame(id, start)
		try = {
			id = id, room = room, check = 0, from = nil, asked = 0, going = false, done = false,
			rings = {}, lane = 1, leg = 1, was = cf.Position, ended = nil, coreAsked = 0,
		}
		LabRide.start({ room.model }, cf, if id == "run" then "flip" else id, onRide, if id == "magnet" then lane else nil)
		local s = LabRide.state()
		if s and id == "flip" then
			s.top = Rooms.FLIP.lanes[1].top
		elseif s and id == "run" then
			s.top = 85
		end
		RaceLock.set("cliffLab", leave, id ~= "run", "LEAVE")
		startCard(id)
		toast(HOW[id])
	end
	-- After a fall: the last checkpoint, or the start with the clock back at nothing.
	local function back(words: string?)
		local t = try
		if not t or t.done or covered then
			return
		end
		sfx("jet")
		behind("#0d121b", 0.2, function()
			if try ~= t or not LabRide.state() then
				return
			end
			if t.id == "run" then
				LabRide.place(roomFrame("run", Rooms.LEGS[t.leg].back))
				LabRide.setMode(Rooms.LEGS[t.leg].id)
				local s = LabRide.state()
				if s and t.leg == 1 then
					s.top = 85
				end
				paintCar(nil)
			elseif t.check > 0 then
				LabRide.place(roomFrame(t.id, Rooms.CHECKS[t.id][t.check]))
			else
				LabRide.place(roomFrame(t.id, Rooms.STARTS[t.id]))
				t.from, t.going, t.asked = nil, false, 0
				t.rings = {}
				if t.id == "feather" then
					for i = 1, #Rooms.RINGS do
						each(t.room.tags, `ring:{i}`, function(part)
							part.Color = Color3.fromHex(Rooms.COLOUR.feather)
						end)
					end
				end
			end
			t.was = (LabRide.state() :: any).pos
			t.ended = nil
		end)
		if words then
			toast(words)
		end
	end
	onRide = function(name: string, _s: any)
		if name == "out" then
			-- Out of the car part way: back to the hall on foot.
			local t = try
			if t then
				t.done = true
				task.spawn(function()
					while covered do
						task.wait()
					end
					behind("#0d121b", 0.25, function()
						ask("quit")
						toHall(if t.id ~= "run" and t.id ~= "road" then t.id else nil)
					end)
				end)
			end
		elseif name == "flip" or name == "bigbounce" then
			sfx("sweep")
		elseif name == "land" then
			sfx("step")
		elseif name == "wall" then
			CarDrive.shake(0.25)
		end
	end

	local function gotCore(t: Try)
		local at = serverNow()
		if at - t.coreAsked < 0.7 or not t.going then
			return
		end
		t.coreAsked = at
		if not t.ended then
			t.ended = at
		end
		-- (It pulls up beside it, so a fast car hasn't left before the server's looked.)
		LabRide.brake()
		ask("core", tostring(math.floor(((t.ended :: number) - (t.from or at)) * 1000 + 0.5)))
	end
	-- Each frame of an experiment, after the car has moved.
	local function tick(t: Try, dt: number)
		local s = LabRide.state()
		if not s or covered or t.done then
			return
		end
		local now = serverNow()
		if t.id == "road" then
			-- (On the hall's steel road, up the wall and over: the end of the last run.)
			local U = Lab.UPSIDE
			if (s.pos - Vector3.new(U.x, U.y, U.z)).Magnitude < 22 and now - t.coreAsked > 0.5 then
				t.coreAsked = now
				t.ended = t.ended or now
				-- (She's reached: it pulls up under her, whatever's held down.)
				LabRide.brake()
				ask("up")
			elseif t.ended and now - t.ended > 4 then
				-- (Never heard back: another go.)
				t.ended = nil
				LabRide.place(CliffLab.roadStart())
			elseif s.grounded and s.up.Y > 0.9 and (s.pos.Y > LAB.floor + 26 or s.pos.X - LAB.x < -40 or math.abs(s.pos.Z - LAB.face - Hall.ROAD.v) > 60) then
				-- (Down on the hall's floor, or up on the walkway.)
				LabRide.place(CliffLab.roadStart())
			end
			return
		end
		local r = Rooms.ROOMS[t.id]
		local u, y, v = s.pos.X - r.x, s.pos.Y - r.y, s.pos.Z - r.z
		local w = t.was
		local wu, wy, wv = w.X - r.x, w.Y - r.y, w.Z - r.z
		t.was = s.pos
		if t.ended then
			-- At the core: ask till the server says it's theirs. Never heard: back to try again.
			if now - t.ended < 5 then
				gotCore(t)
			else
				back("The core slipped. Take it again")
			end
			return
		end
		-- Rolling: the clock starts, and the server's told (again until it's heard).
		if t.id ~= "run" and not t.from and math.abs(s.feel.speed) > 3 then
			t.from = now
		end
		if t.from and not t.going and now - t.asked > 0.5 then
			t.asked = now
			ask("go", t.id)
		end
		if t.id == "feather" then
			local i = Rooms.ringed(wu, wy + 2.5, wv, u, y + 2.5, v)
			if i and not t.rings[i] then
				t.rings[i] = true
				sfx("coin")
				each(t.room.tags, `ring:{i}`, function(part)
					part.Color = Color3.fromHex("#fff2b0")
				end)
			end
		elseif t.id == "flip" then
			if t.lane < 3 and v > Rooms.FLIP.long - 16 then
				t.lane += 1
				t.check = t.lane - 1
				local speed = s.feel.speed
				LabRide.place(roomFrame("flip", Rooms.CHECKS.flip[t.check]))
				local s2 = LabRide.state()
				s2.top = Rooms.FLIP.lanes[t.lane].top
				s2.feel.speed = speed
				t.was = s2.pos
				sfx("sparkle")
				return
			elseif Rooms.fanned(t.lane, y, v) then
				CarDrive.shake(0.5)
				back("Caught by a fan! Flip sooner 🔄")
				return
			end
		end
		if t.id == "phase" or t.id == "run" then
			local colour: string? = nil
			if t.id == "phase" then
				for _, a in Rooms.ARCHES do
					if math.abs(u - (a[1] - 2.5) * Rooms.CELL) < Rooms.ARCH - 2 and math.abs(v - a[2] * Rooms.CELL) < Rooms.ARCH - 2 then
						colour = Rooms.PHASES[a[3]]
					end
				end
			elseif Rooms.LEGS[t.leg].id == "phase" then
				for _, p in Rooms.RUN_PAIRS do
					if math.abs(v - p[1]) < 4 and math.abs(math.abs(u) - 11.5) < 9 then
						colour = if u > 0 then p[3] else p[4]
					end
				end
			end
			if colour and s.colour ~= colour then
				s.colour = colour
				paintCar(colour)
				sfx("equip")
			end
		end
		if t.id == "run" then
			local n = Rooms.LEGS[t.leg + 1]
			if n and v > n.v then
				t.leg += 1
				LabRide.setMode(n.id)
				if n.id ~= "phase" then
					paintCar(nil)
				end
				sfx("sparkle")
				if n.id == "magnet" then
					-- Out of the last tunnel, onto the hall's steel road.
					behind(Rooms.COLOUR.magnet, 0.2, function()
						build("hall")
						if try == t and rooms.hall and LabRide.state() then
							t.id = "road"
							LabRide.start({ rooms.hall.model }, CliffLab.roadStart(), "magnet", onRide, road)
							toast("Up the steel road, over the ceiling! 🧲")
						end
					end)
					return
				end
				toast(if n.id == "bounce" then "Bounce: hold the button as you land" elseif n.id == "feather" then "Light as a feather: over the ramp" else "Pick the arch that matches the wall ahead")
			end
		else
			local c = Rooms.passed(t.id, u, y, v, t.check)
			if c > t.check then
				t.check = c
				sfx("sparkle")
				each(t.room.tags, `check:{c}`, function(part)
					part.Color = Color3.fromHex("#5be584")
				end)
				toast("Checkpoint ✅")
			end
			if Rooms.atCore(t.id, u, y, v) and t.check >= #Rooms.CHECKS[t.id] then
				local shut = false
				if t.id == "feather" then
					for i = 1, #Rooms.RINGS do
						shut = shut or not t.rings[i]
					end
				end
				if shut then
					back("The core stays shut. Fly through all four rings")
				else
					gotCore(t)
				end
			end
		end
		if Rooms.fell(t.id, u, y, v, t.check) then
			back()
		end
	end
	function CliffLab.roadStart(): CFrame
		local R = Hall.ROAD
		local x, y, z = Lab.world(R.from - 24, 0.05, R.v)
		return CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(x + 1, y, z))
	end

	-- What moves in the rooms whether or not anything's happening.
	local spin = 0
	local function animate(dt: number)
		spin += dt
		local t = try
		if not t then
			return
		end
		local tags = t.room.tags
		if t.id == "magnet" then
			for _, kind in { "A", "B" } do
				local on, left = Rooms.beat(kind, serverNow())
				-- (Going off soon: it flickers softly, or just dims with reduced flashing on.)
				local dim = on and left < 0.7 and (Motion.calmFlash() or math.sin(spin * 16) > 0)
				local c = Color3.fromHex(if not on then "#2a3140" elseif dim then "#9a8748" else "#ffe27a")
				each(tags, `beat:{kind}`, function(part)
					if part.Color ~= c then
						part.Color = c
						part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
						part:SetAttribute("Steel", on)
					end
				end)
			end
		elseif t.id == "flip" then
			for i = 1, 3 do
				if i == t.lane then
					for k = 1, 4 do
						for b, part in tags[`fan:{i * 10 + k}`] or {} do
							part.CFrame = CFrame.new(part.Position) * CFrame.Angles(0, spin * 5 + b * math.pi / 3, 0)
						end
					end
				end
			end
		end
		for i, part in tags.coreRing or {} do
			part.CFrame = CFrame.new(part.Position) * CFrame.Angles(spin * 0.7, spin * 0.9 + i, i * math.pi / 3)
		end
	end
	for _, id in Lab.ORDER do
		dress[id] = function(room: Room)
			-- Its stopped clock, at the minute this player's core was pulled.
			local hour, minute = Rooms.hands(Lab.times(player.UserId)[id])
			local r = Rooms.ROOMS[id]
			local frame = CFrame.new(r.x, r.y, r.z)
			piece(Rooms.hand(id, "hour", hour), frame, room.model)
			piece(Rooms.hand(id, "minute", minute), frame, room.model)
			if state().cores[id] then
				-- (Already carried off: it glows on faintly, and can be raced for again.)
				for _, tag in { "core", "coreRing" } do
					each(room.tags, tag, function(part)
						part.Transparency = 0.45
					end)
				end
			end
		end
	end

	-- ---- The hall --------------------------------------------------------------------------------------------
	local wendell: any = nil
	local sixth: Model? = nil
	local desk: ProximityPrompt? = nil
	local takeIt: ProximityPrompt? = nil
	local lowering = false
	local said = 0
	local DOWN = Vector3.new(Lab.DOWN.x, Lab.DOWN.y, Lab.DOWN.z)
	local boards = ReplicatedStorage:WaitForChild("CliffLabBoards", 30)
	-- Where the sixth car is: k = 0 on the ceiling, wheels up, to 1 on the floor.
	local function sixthAt(k: number): CFrame
		local U = Hall.UPSIDE
		local top = HALL * Vector3.new(U.u, U.y - 0.1, U.v)
		local e = k * k * (3 - 2 * k)
		local over = math.clamp((e - 0.12) / 0.5, 0, 1)
		over = over * over * (3 - 2 * over)
		-- (It turns about its middle, a little over its wheels.)
		local mid = top:Lerp(DOWN, e) + Vector3.new(0, -2.4 + 4.8 * over, 0)
		return CFrame.new(mid) * CFrame.Angles(0, 0, math.pi * (1 - over)) * CFrame.new(0, -2.4, 0)
	end
	local function drawTimes()
		local room = rooms.hall
		local face = room and room.tags.times and room.tags.times[1]
		if not face then
			return
		end
		local rows = {}
		for _, id in Lab.ORDER do
			local v = boards and boards:FindFirstChild(id)
			local ok, got = pcall(function()
				return HttpService:JSONDecode((v :: any).Value)
			end)
			rows[id] = if ok and type(got) == "table" then got else {}
		end
		local s = state()
		CliffLab.timesBoard(face, rows, s.best, s.gold)
	end
	local function refresh()
		local s = state()
		if s.door then
			rockWant = 1
		end
		local room = rooms.hall
		if not room or not room.ready then
			return
		end
		for i, id in Lab.ORDER do
			each(room.tags, `core:{id}`, function(part)
				part.Color = Color3.fromHex(if s.cores[id] then Rooms.COLOUR[id] else "#2a323d")
				part.Material = if s.cores[id] then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end)
			if s.wheel then
				local which = Lab.wheelOrder(player.UserId)[i]
				for _, tag in { `socket:{i}`, `desk:{i}` } do
					each(room.tags, tag, function(part)
						part.Color = Color3.fromHex(Rooms.COLOUR[which])
						part.Material = Enum.Material.Neon
					end)
				end
			end
		end
		each(room.tags, "glow", function(part)
			part.Color = Color3.fromHex(if s.wheel then "#b06bff" else "#3a3050")
			part.Material = if s.wheel then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end)
		each(room.tags, "wheelLight", function(part)
			local l = part:FindFirstChildOfClass("PointLight")
			if l then
				l.Enabled = s.wheel
			end
		end)
		if desk then
			desk.Enabled = not s.up
			desk.ActionText = if s.wheel then "Start the last run" else "Set the cores"
			desk.ObjectText = "Gravity wheel"
		end
		if takeIt then
			takeIt.Enabled = s.up and not s.out and not lowering
		end
		if sixth and not lowering then
			sixth:PivotTo(sixthAt(if s.up then 1 else 0))
			if s.out then
				sixth:Destroy()
				sixth = nil
			end
		end
		drawTimes()
	end
	-- The cores have woken the wheel, and you've reached her: down she comes.
	local function lower()
		local car = sixth
		if not car or lowering then
			return
		end
		lowering = true
		sfx("sparkle")
		local t = 0
		local c: RBXScriptConnection
		c = RunService.Heartbeat:Connect(function(dt)
			t += dt / 5.5
			if t >= 1 or not car.Parent then
				c:Disconnect()
				lowering = false
				if car.Parent then
					CarDrive.shake(0.3)
					sfx("unlock")
				end
				refresh()
				return
			end
			car:PivotTo(sixthAt(t))
		end)
	end
	local function world(u: number, y: number, v: number): Vector3
		return HALL * Vector3.new(u, y, v)
	end
	dress.hall = function(room: Room)
		local m = room.model
		local s = state()
		-- Wendell, in the canteen by his kettle.
		pcall(function()
			local at = world(-Hall.W - 15, Hall.DECK, Hall.roomV(5) - 1)
			wendell = QuestFolk.build("wendell", Quests.LOOKS.wendell, CFrame.lookAt(at, at - Vector3.xAxis), m)
			prompt(m, at + Vector3.new(0, 3, 0), "Talk", "Wendell", 11, function()
				said += 1
				speak("Wendell", Lab.wendell(state(), said), "#ffcf8a")
				sfx("message")
			end)
		end)
		-- The tapes, and things to read.
		for n, log in Lab.LOGS do
			each(room.tags, `log:{n}`, function(part)
				prompt(m, part.Position, "Play the tape", log.title, 9, function()
					each(room.tags, `logLamp:{n}`, function(l)
						l.Color = Color3.fromHex("#5be584")
					end)
					speak(log.title, log.text, "#ffd75e")
					sfx("click")
				end)
			end)
		end
		for tag, q in { book = { "Read", "Visitor book" }, safe = { "Look inside", "Halloran's safe" }, locker = { "Open", "Locker 5" } } :: { [string]: { string } } do
			local part = room.tags[tag] and room.tags[tag][1]
			if part then
				prompt(m, part.Position, q[1], q[2], 9, function()
					speak(q[2], Lab.NOTES[tag], "#9fdcff")
					sfx("click")
				end)
			end
		end
		-- The wheel's desk.
		desk = prompt(m, world(Hall.WHEEL.u, 5.5, Hall.WHEEL.v - 19), "Set the cores", "Gravity wheel", 22, function()
			local now = state()
			if now.wheel then
				if try or covered then
					return
				elseif not driving() then
					toast("Bring your car to the desk first 🚗")
					return
				end
				begin("run")
			elseif Lab.count(now) < #Lab.ORDER then
				toast(`The wheel needs all five cores. You have {Lab.count(now)} of 5`)
			else
				local wheel = popups and popups:FindFirstChild("LabWheel")
				if wheel then
					(require(wheel :: any) :: any).open(event)
				end
			end
		end)
		-- The sixth car.
		if not s.out then
			pcall(function()
				local car = (require(script.Parent.DesertHQ) :: any).build(CFrame.identity, Lab.CAR) :: Model?
				if car then
					car.Name = "TheUpside"
					car.WorldPivot = CFrame.identity
					car.Parent = m
					sixth = car
				end
			end)
		end
		takeIt = prompt(m, DOWN + Vector3.new(0, 3, 0), "Drive her out", Lab.CAR_NAME, 16, function()
			if not covered then
				behind("#0d121b", 0.25, function()
					ask("take")
					task.wait(0.8)
				end)
			end
		end)
		task.defer(refresh)
	end
	undress.hall = function()
		wendell, sixth, desk, takeIt, lowering = nil, nil, nil, nil, false
	end

	-- ---- What the server says ------------------------------------------------------------------------------------
	event.OnClientEvent:Connect(function(action: string, id: string, result: string, more: any)
		if action == "signal" then
			if result == "open" then
				if signal then
					signal.show(sent, "#5be584")
				end
				sfx("unlock")
				rockWant = 1
				toast("The rock answers. It's sinking into the ground! ⛰️")
				task.delay(0.8, dropSignal)
			elseif result == "wrong" then
				if signal then
					signal.show(sent, "#ff6b6b")
				end
				sfx("error")
				toast("Nothing. Watch the truck's lights again: tap for short, hold for long")
				task.delay(0.9, function()
					sent = ""
					if signal then
						signal.show("")
					end
				end)
			end
		elseif action == "go" then
			local t = try
			if t and t.id == id then
				t.going = true
			end
		elseif action == "core" then
			local t = try
			if not t or t.id ~= (if more then more.id else t.id) or t.done then
				return
			end
			if result ~= "core" then
				return -- (it asks again while they're there)
			end
			t.done = true
			local n = Lab.count(state())
			sfx(if more.first then "unlock" else "reward")
			if card then
				card.set(
					stopwatch(more.ms),
					if more.gold then (if more.newGold then "🥇 GOLD!" else "🥇 Gold again") elseif more.pb then "Your best yet!" else string.format("🥇 Gold %d.00", Lab.GOLD[t.id]),
					if more.gold then "#ffd75e" else "#ffffff"
				)
				card.pop()
			end
			-- The core lifts off its stand and is yours.
			LabRide.brake()
			local lifted = table.clone(t.room.tags.core or {})
			for _, part in t.room.tags.coreRing or {} do
				table.insert(lifted, part)
			end
			for _, part in lifted do
				if not Motion.reduced() then
					TweenService:Create(part, TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.In), { Position = part.Position + Vector3.new(0, 9, 0), Transparency = 1 }):Play()
				else
					part.Transparency = 1
				end
			end
			if more.first then
				toast(if n >= #Lab.ORDER then "All five cores! The gravity wheel is waiting" else `Core {n} of 5! Did you see when its clock stopped?`)
			end
			task.delay(2.6, function()
				if try == t then
					behind("#0d121b", 0.3, function()
						toHall(t.id)
						clear(t.id)
					end)
				end
			end)
		elseif action == "gold" then
			if more and more.coins > 0 then
				toast(`Gold time! 💰 {Ui.commas(more.coins)}`)
			end
			if more and more.all then
				toast(`All five golds! 💰 {Ui.commas(Lab.ALL_GOLD.coins)}, 💎 {Lab.ALL_GOLD.gems} and the title {Lab.ALL_GOLD.title}`)
				sfx("win")
			end
		elseif action == "set" and result == "open" then
			toast("The gravity wheel wakes! Bring your car for the last run 🎡")
		elseif action == "run" then
			if result == "go" then
				behind(Rooms.COLOUR.run, 0.35, function()
					local room = build("run")
					if room and driving() then
						CliffLab.enter("run", room)
					end
				end)
			elseif result == "car" then
				toast("Bring your car to the desk first 🚗")
			elseif result == "late" and try and (try.id == "run" or try.id == "road") then
				sfx("lose")
				toast("Out of time. The desk will start it again")
				local t = try
				t.done = true
				task.spawn(function()
					while covered do
						task.wait()
					end
					behind("#0d121b", 0.3, function()
						toHall(nil)
					end)
				end)
			end
		elseif action == "up" and result == "up" then
			local t = try
			if t then
				t.done = true
			end
			LabRide.brake()
			sfx("win")
			toast("You reached her! The wheel lets the sixth car go")
			task.delay(1, function()
				behind("#efe6ff", 0.4, function()
					toHall(nil)
				end)
				task.wait(0.8)
				lower()
			end)
		elseif action == "take" and result ~= "take" then
			toast("She won't start from here. Stand by her door and try again")
		elseif action == "take" then
			if sixth then
				sixth:Destroy()
				sixth = nil
			end
			toast("Drive her out through the tunnel 🌅")
		elseif action == "out" then
			toast("Out in the open, for the first time since 1986 🌅")
		end
		refresh()
	end)
	player:GetAttributeChangedSignal("CliffLab"):Connect(refresh)
	if boards then
		for _, v in boards:GetChildren() do
			if v:IsA("StringValue") then
				v.Changed:Connect(drawTimes)
			end
		end
	end
	player.CharacterAdded:Connect(function()
		covered = false
		if try then
			ask("quit")
			stopTry()
		end
	end)

	-- ---- Every frame ---------------------------------------------------------------------------------------------
	local where: string? = nil
	pcall(function()
		PlaceSounds.place("cliffLab", function(_p: Vector3): number
			return if where then 1 else 0
		end)
	end)
	local greeted = false
	local wait = 0
	local leftAt = 0
	local gateWait = 0
	RunService.Heartbeat:Connect(function(dt)
		local _, root = body()
		if not root then
			return
		end
		local p = root.Position
		if outside then
			moveRock(dt)
			moveDoors(dt, p)
		end
		if truck or (wait <= dt and p.Z > 4300) then
			moveTruck(p)
		end
		local t = try
		if t then
			tick(t, dt)
			animate(dt)
			if card and not t.done then
				if t.id == "run" or t.id == "road" then
					local ends = player:GetAttribute("LabRun")
					local left = math.max((if type(ends) == "number" then ends - serverNow() else Lab.RUN_TIME), 0)
					card.set(string.format("%.1f", left), nil, if left < 15 then "#ff8a7a" else nil)
				else
					card.set(stopwatch(if t.from then ((t.ended or serverNow()) - t.from) * 1000 else 0))
				end
			end
		end
		if wendell and rooms.hall then
			pcall(QuestFolk.update, wendell, os.clock(), p)
		end
		wait -= dt
		if wait > 0 then
			return
		end
		wait = 0.1
		-- The rock and its tracks when you're about; the hall once it's yours.
		local far = (p - HALL.Position).Magnitude
		local now = if state().door then Lab.where(p.X, p.Y, p.Z) else nil
		if (far < NEAR * 2 or now) and not outside then
			buildOutside()
		elseif far > NEAR * 2 + 200 and not now and outside then
			outside:Destroy()
			outside, dust, stop = nil, nil, nil
		end
		local s = state()
		if s.door and (far < NEAR or now) and not rooms.hall then
			task.spawn(build, "hall")
		elseif rooms.hall and far > FAR and not now and not covered then
			clear("hall")
		end
		-- (An experiment that's over is cleared a little after you've gone.)
		if t then
			leftAt = os.clock()
		elseif os.clock() - leftAt > 8 and not covered then
			for id in rooms do
				if id ~= "hall" then
					clear(id)
				end
			end
		end
		watchSignal(p)
		if now ~= where then
			where = now
			DayNight.setIndoor(if now then LIGHT[now] else nil)
			player:SetAttribute("ExploringLab", if now then true else nil)
			if now == "hall" and not greeted and banner and type(banner.show) == "function" then
				greeted = true
				pcall(banner.show, "Halloran's Lab", "Gravity works, shut since 1986", "🧲", true)
			end
		end
		-- Fallen out of an experiment with nothing driving the car (it can't, but if it does): the hall.
		if now and now ~= "hall" and not t and not covered then
			behind("#0d121b", 0.25, function()
				toHall(nil)
			end)
		end
		-- Into a gate.
		gateWait -= 0.1
		if now == "hall" and not t and not covered and gateWait <= 0 and rooms.hall and rooms.hall.ready then
			local id = Lab.gateAt(p.X, p.Y, p.Z)
			if id then
				gateWait = 1.5
				if player:GetAttribute("Rental") == Lab.CAR then
					toast(if state().out then "She's only lent for the way out. Bring your own car 🚗" else "Get her out into the open first 🌅")
				elseif driving() then
					begin(id)
				else
					toast("The gates only work on cars. Drive in 🚗")
				end
			end
		end
	end)
	refresh()
end

function CliffLab.start()
	task.spawn(run)
end

return CliffLab
