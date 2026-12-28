--!strict
-- Scrapyard Bowl on this screen (shared/Derby, shared/DerbyRules; server/Derby runs the matches,
-- client/DerbyCars draws the cars and their damage, client/DerbyLife the crowd and Crash Callahan):
--
--   - the bowl itself, for everyone near it: the gate's boom (up while drivers can join, down for
--     the match), the start lights (red, red, green), and the big screen (what's on, the clock,
--     the cars still running);
--   - for a driver in a match: held on their spot till GO; then the card up top (the clock, every
--     car as a chip in its paint with its number, crossed out when wrecked, and your own health
--     bar), BIG HIT! on a big one, hits shaking the camera, a crumpled front slowing the car and
--     pulling its steering (CarDrive.derbyScale, CarDrive.pull), the wreck feed as toasts, and
--     LEAVE RACE in place of EXIT (client/RaceLock);
--   - the result: the top three, your place, exactly what you won, AGAIN (join the next match).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SignText = require(Shared:WaitForChild("SignText")) :: any
local DerbyData = require(Shared:WaitForChild("Derby")) :: any
local Rules = require(Shared:WaitForChild("DerbyRules")) :: any
local Crash = require(Shared:WaitForChild("Crash")) :: any
local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local RaceLock = require(script.Parent.RaceLock) :: any
local DerbyCars = require(script.Parent.DerbyCars) :: any

local Derby = {}

Derby.NEAR = 900 -- the screen, lights and boom are kept up to date within this of the bowl
Derby.AMBER = "#ffb300"
Derby.RUST = { "#4a3428", "#1d1410" }
Derby.WHY = {
	far = "Drive to Scrapyard Bowl's glowing pad to join",
	running = "A match is on! Wait on the pad for the next one",
	full = "This match is full! Wait on the pad for the next one",
	car = "Get in your car, then drive onto the pad",
	busy = "Finish what you're doing first",
}

local player = Players.LocalPlayer
local AMBER = Color3.fromHex(Derby.AMBER)

local event: RemoteEvent? = nil
local mine: string? = nil -- my car's id while I'm in a match
local hud: any = nil
local card: Frame? = nil
local lastResult: any = nil

-- (Set by client/Popups/Derby.)
Derby.onResult = nil :: ((any) -> ())?

local function hudRoot(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local h = pg and pg:FindFirstChild("Cartopia")
	return h and h:FindFirstChild("Root")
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

local function layout()
	pcall(function()
		(require(script.Parent.RacewayHud) :: any).layout()
	end)
end

local function match(): Instance?
	return ReplicatedStorage:FindFirstChild("DerbyMatch")
end

local function phase(): (string, number)
	local m = match()
	if not m then
		return "idle", 0
	end
	local p = m:GetAttribute("Phase")
	local u = m:GetAttribute("Until")
	return if type(p) == "string" then p else "idle", if type(u) == "number" then u else 0
end

local function cars(): { Configuration }
	local m = match()
	local f = m and m:FindFirstChild("Cars")
	local out = {}
	if f then
		for _, c in f:GetChildren() do
			if c:IsA("Configuration") then
				table.insert(out, c)
			end
		end
	end
	table.sort(out, function(a, b)
		return (tonumber(a:GetAttribute("Number")) or 0) < (tonumber(b:GetAttribute("Number")) or 0)
	end)
	return out
end

local function clock(s: number): string
	s = math.max(0, math.ceil(s))
	return string.format("%d:%02d", s // 60, s % 60)
end

function Derby.send(msg: any)
	if event then
		event:FireServer(msg)
	end
end

function Derby.inMatch(): boolean
	return mine ~= nil
end

-- ---- The bowl: gate, lights, big screen ---------------------------------------------------------

local world = { model = nil :: Model?, boom = nil :: Model?, pivot = nil :: CFrame?, lift = 1, lights = {} :: { BasePart }, screen = nil :: any }

local function findWorld(): boolean
	if world.model and world.model.Parent then
		return true
	end
	local m = workspace:FindFirstChild("Derby", true)
	if not (m and m:IsA("Model")) then
		return false
	end
	world.model = m
	world.boom = m:FindFirstChild("GateBoom", true) :: Model?
	world.pivot = world.boom and world.boom:GetPivot()
	world.lights = {}
	local scr = m:FindFirstChild("BigScreen")
	for _, nm in { "Red1", "Red2", "Green" } do
		local b = scr and scr:FindFirstChild(nm) :: BasePart?
		if b then
			table.insert(world.lights, b)
		end
	end
	return true
end

-- The big screen's face: a title, a big line and a row of chips.
local function screenGui(): any
	if world.screen and world.screen.gui.Parent then
		return world.screen
	end
	local m = world.model
	local scr = m and m:FindFirstChild("BigScreen")
	local face: BasePart? = nil
	if scr then
		for _, d in scr:GetChildren() do
			if d:IsA("BasePart") and d:GetAttribute("DerbyScreen") then
				face = d
			end
		end
	end
	if not face then
		return nil
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "DerbyScreenGui"
	gui.Face = Enum.NormalId.Back
	gui.CanvasSize = Vector2.new(880, 440)
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	gui.ResetOnSpawn = false
	gui.Adornee = face
	gui.Parent = face
	world.screen = Derby._screenFace(gui)
	return world.screen
end

-- The screen's face in `parent` (880 x 440): { gui, title, big, row, sig }.
function Derby._screenFace(parent: Instance): any
	local gui = parent
	local bg = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#0b0f1a"), Parent = gui })
	Ui.gradient("#1b2233", "#06080f").Parent = bg
	local title = Ui.text({ Text = "DEMOLITION DERBY", TextSize = 64, Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 0, 72), TextColor3 = AMBER, Stroke = 3, Parent = bg })
	local big = Ui.text({ Text = "JOIN ON THE GLOWING PAD", TextSize = 92, Position = UDim2.fromOffset(20, 120), Size = UDim2.new(1, -40, 0, 140), TextScaled = true, TextColor3 = Ui.WHITE, Stroke = 4, Parent = bg })
	Ui.new("UITextSizeConstraint", { MaxTextSize = 120, MinTextSize = 40, Parent = big })
	local row = Ui.new("Frame", { Position = UDim2.fromOffset(20, 300), Size = UDim2.new(1, -40, 0, 100), BackgroundTransparency = 1, Parent = bg })
	Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 12), Parent = row })
	return { gui = gui, title = title, big = big, row = row, sig = "" }
end

-- A car's chip: a disc in its paint with its number, dimmed and crossed out once wrecked.
local function chip(parent: Instance, c: Configuration, size: number, order: number): Frame
	local col = Color3.fromHex(tostring(c:GetAttribute("Color") or "#e53935"))
	local out = c:GetAttribute("Out") == true or (tonumber(c:GetAttribute("Health")) or 100) <= 0
	local f = Ui.new("Frame", { Name = "Chip", Size = UDim2.fromOffset(size, size), BackgroundColor3 = if out then col:Lerp(Color3.new(0.1, 0.1, 0.1), 0.7) else col, LayoutOrder = order, Parent = parent }, { Ui.round(), Ui.stroke(math.max(2, size // 14), if c.Name == mine then AMBER else Ui.WHITE) })
	Ui.text({ Text = tostring(c:GetAttribute("Number") or ""), TextSize = math.floor(size * 0.5), Size = UDim2.fromScale(1, 1), TextColor3 = if out then Color3.fromHex("#9e9e9e") else Ui.WHITE, Stroke = math.max(1.5, size / 22), Parent = f })
	if out then
		Ui.text({ Text = "✕", TextSize = math.floor(size * 0.9), Size = UDim2.fromScale(1, 1), TextColor3 = Color3.fromHex("#ff5252"), Stroke = 2, ZIndex = 3, Parent = f })
	end
	return f
end

local function running(list: { Configuration }): number
	local n = 0
	for _, c in list do
		if c:GetAttribute("Out") ~= true and (tonumber(c:GetAttribute("Health")) or 100) > 0 then
			n += 1
		end
	end
	return n
end

local function drawScreenInto(s: any, ph: string, left: number, list: { Configuration })
	local title, big = "DEMOLITION DERBY", "JOIN ON THE GLOWING PAD"
	if ph == "lobby" then
		title = `STARTS IN {clock(left)}`
		big = `{#list} / {Rules.CARS} DRIVERS`
	elseif ph == "lights" then
		title = "GET READY"
		big = "WAIT FOR GREEN"
	elseif ph == "match" then
		title = clock(left)
		big = `{running(list)} CARS LEFT`
	elseif ph == "results" then
		title = "WINNER"
		big = if lastResult and lastResult.order and lastResult.order[1] then string.upper(lastResult.order[1].name) else "WHAT A MATCH!"
	end
	s.title.Text = title
	s.big.Text = big
	local sig = ph
	for _, c in list do
		sig ..= `|{c.Name}:{c:GetAttribute("Out")}:{c:GetAttribute("Health")}`
	end
	if sig ~= s.sig then
		s.sig = sig
		for _, ch in s.row:GetChildren() do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		if ph == "lights" or ph == "match" then
			for i, c in list do
				chip(s.row, c, 84, i)
			end
		end
	end
end

local function drawScreen(ph: string, left: number, list: { Configuration })
	local s = screenGui()
	if s then
		drawScreenInto(s, ph, left, list)
	end
end

-- The MOST WRECKS board by the pits: this week's top wreckers from the remotes folder's
-- "DerbyBoard" attribute (server/Derby, every minute), drawn as rank, name and wreck count.
local board = { gui = nil :: SurfaceGui?, raw = nil :: string?, rows = {} :: { any } }
local BOARD_INK = Color3.fromRGB(255, 244, 222)
local BOARD_GOLD = Color3.fromRGB(255, 196, 64)
local function boardRow(gui: SurfaceGui, i: number): any
	local h = 1 / 8
	local row = Instance.new("Frame")
	row.Name = "Row" .. i
	row.BackgroundColor3 = if i % 2 == 1 then Color3.fromRGB(32, 36, 42) else Color3.fromRGB(22, 25, 30)
	row.BackgroundTransparency = 0
	row.BorderSizePixel = 0
	row.Size = UDim2.new(0.94, 0, h, -4)
	row.Position = UDim2.new(0.03, 0, (i - 1) * h, 2)
	row.Parent = gui
	local function label(name: string, x: number, w: number, align: Enum.TextXAlignment, font: Enum.Font, colour: Color3): TextLabel
		local t = Instance.new("TextLabel")
		t.Name = name
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromScale(x, 0.1)
		t.Size = UDim2.fromScale(w, 0.8)
		t.TextScaled = true
		t.TextXAlignment = align
		t.Font = font
		t.TextColor3 = colour
		t.Text = ""
		SignText.mark(t, font.Name)
		t.Parent = row
		return t
	end
	return {
		frame = row,
		rank = label("Rank", 0.02, 0.1, Enum.TextXAlignment.Center, Enum.Font.LuckiestGuy, BOARD_GOLD),
		name = label("Name", 0.15, 0.6, Enum.TextXAlignment.Left, Enum.Font.BuilderSansBold, BOARD_INK),
		wrecks = label("Wrecks", 0.74, 0.22, Enum.TextXAlignment.Right, Enum.Font.LuckiestGuy, BOARD_GOLD),
	}
end
function Derby._fillBoard(gui: SurfaceGui, raw: string?)
	local list: any = nil
	if raw and raw ~= "" then
		local ok, v = pcall(function()
			return game:GetService("HttpService"):JSONDecode(raw)
		end)
		list = if ok and type(v) == "table" then v else nil
	end
	if board.gui ~= gui then
		board.gui = gui
		board.rows = {}
		for i = 1, 8 do
			board.rows[i] = boardRow(gui, i)
		end
		local empty = Instance.new("TextLabel")
		empty.Name = "Empty"
		empty.BackgroundTransparency = 1
		empty.Size = UDim2.fromScale(0.86, 0.3)
		empty.Position = UDim2.fromScale(0.07, 0.35)
		empty.TextScaled = true
		empty.Font = Enum.Font.LuckiestGuy
		empty.TextColor3 = BOARD_GOLD
		empty.Text = "WRECK A CAR TO GET ON THE BOARD!"
		SignText.mark(empty, "LuckiestGuy")
		empty.Parent = gui
	end
	local n = if list then math.min(#list, 8) else 0
	for i = 1, 8 do
		local r = board.rows[i]
		local e = list and list[i]
		r.frame.Visible = i <= n
		if i <= n and type(e) == "table" then
			r.rank.Text = tostring(i)
			r.name.Text = tostring(e.n or "Driver")
			r.wrecks.Text = "💥 " .. tostring(math.floor(tonumber(e.w) or 0))
		end
	end
	local empty = gui:FindFirstChild("Empty") :: TextLabel?
	if empty then
		empty.Visible = n == 0
	end
end
local function drawBoard()
	local m = world.model
	local face = m and m:FindFirstChild("WreckRows", true)
	local gui = face and face:FindFirstChild("Rows") :: SurfaceGui?
	if not gui then
		return
	end
	local remotes = ReplicatedStorage:FindFirstChild("Cartopia")
	local raw = remotes and remotes:GetAttribute("DerbyBoard")
	raw = if type(raw) == "string" then raw else nil
	if gui == board.gui and raw == board.raw then
		return
	end
	board.raw = raw
	Derby._fillBoard(gui, raw)
end

local function drawWorld(ph: string, untilAt: number, dt: number)
	if not findWorld() then
		return
	end
	local t = workspace:GetServerTimeNow()
	drawBoard()
	-- The boom: up while drivers can join, down for the match (eased).
	local want = if ph == "lights" or ph == "match" then 0 else 1
	world.lift += (want - world.lift) * math.min(1, dt * 2.5)
	if world.boom and world.pivot then
		world.boom:PivotTo((world.pivot :: CFrame) * CFrame.Angles(0, 0, world.lift * math.rad(78)))
	end
	-- The lights: both reds as the 3 s count down, green at GO (and for a moment after).
	local lit = { false, false, false }
	if ph == "lights" then
		local left = untilAt - t
		lit[1] = left <= Rules.LIGHTS
		lit[2] = left <= Rules.LIGHTS * 2 / 3
		lit[3] = false
		if left <= Rules.LIGHTS / 3 then
			lit[1], lit[2] = true, true
		end
	elseif ph == "match" and t - (untilAt - Rules.MATCH) < 2.5 then
		lit[3] = true
	end
	for k, b in world.lights do
		local on = lit[k]
		local key = if on then "On" else "Off"
		local hex = b:GetAttribute(key)
		if type(hex) == "string" then
			b.Color = Color3.fromHex(hex)
		end
		b.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	drawScreen(ph, untilAt - t, cars())
end

-- ---- The driver's card --------------------------------------------------------------------------

local function closeHud()
	if hud then
		hud.frame:Destroy()
		hud = nil
		layout()
	end
end

local function openHud()
	closeHud()
	local parent = hudRoot()
	if not parent then
		return
	end
	local W, H = 380, 136
	local shadow, face = Ui.shadowed({ Name = "DerbyHud", ZIndex = 40, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(W, H), Parent = parent }, { radius = 18, stroke = 3, drop = 5, dark = 0.35, color = Ui.WHITE })
	Ui.gradient(Derby.RUST[1], Derby.RUST[2]).Parent = face
	local title = Ui.text({ Text = "DEMOLITION DERBY", TextSize = 22, Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -120, 0, 28), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = AMBER, Stroke = 1.5, ZIndex = 41, Parent = face })
	local timer = Ui.text({ Text = "", TextSize = 28, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 6), Size = UDim2.fromOffset(100, 32), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Ui.WHITE, Stroke = 2, ZIndex = 41, Parent = face })
	local row = Ui.new("Frame", { Name = "Chips", Position = UDim2.fromOffset(12, 42), Size = UDim2.new(1, -24, 0, 36), BackgroundTransparency = 1, ZIndex = 41, Parent = face })
	Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), Parent = row })
	-- Your car: your number and your health on a bar (green to amber to red).
	local num = Ui.new("Frame", { Position = UDim2.fromOffset(16, 90), Size = UDim2.fromOffset(36, 36), BackgroundColor3 = AMBER, ZIndex = 41, Parent = face }, { Ui.round(), Ui.stroke(2.5, Ui.WHITE) })
	local numL = Ui.text({ Text = "", TextSize = 20, Size = UDim2.fromScale(1, 1), TextColor3 = Ui.WHITE, Stroke = 1.5, ZIndex = 42, Parent = num })
	local bar = Ui.new("Frame", { Position = UDim2.fromOffset(62, 94), Size = UDim2.new(1, -78, 0, 28), BackgroundColor3 = Color3.fromHex("#120c09"), ZIndex = 41, Parent = face }, { Ui.round() })
	local fill = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#43d14f"), ZIndex = 42, Parent = bar }, { Ui.round() })
	local hp = Ui.text({ Text = "100", TextSize = 22, Size = UDim2.fromScale(1, 1), TextColor3 = Ui.WHITE, Stroke = 2, ZIndex = 43, Parent = bar })
	-- The big words under the card: 3, 2, 1, GO!, BIG HIT!, WRECKED!
	local words = Ui.text({ Text = "", TextSize = 64, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 10), Size = UDim2.fromOffset(360, 72), TextColor3 = Ui.WHITE, Stroke = 4, Shadow = 5, ZIndex = 44, Parent = face })
	hud = { frame = shadow, title = title, timer = timer, row = row, numL = numL, num = num, fill = fill, hp = hp, words = words, sig = "", wordsAt = 0, count = -1 }
	layout()
	Motion.pop(shadow)
end

local function sayBig(text: string, colour: Color3?, hold: number?)
	if not hud then
		return
	end
	hud.words.Text = text
	hud.words.TextColor3 = colour or Ui.WHITE
	hud.wordsAt = os.clock() + (hold or 1.2)
	pcall(Motion.pop, hud.words)
end

local function myCfg(): Configuration?
	local m = match()
	local f = m and m:FindFirstChild("Cars")
	return f and mine and f:FindFirstChild(mine) :: Configuration?
end

local function drawHud(ph: string, untilAt: number)
	if not hud then
		return
	end
	local t = workspace:GetServerTimeNow()
	local list = cars()
	if ph == "lobby" then
		hud.title.Text = "STARTS IN"
		hud.timer.Text = clock(untilAt - t)
	elseif ph == "lights" then
		hud.title.Text = "GET READY"
		hud.timer.Text = ""
		local n = math.ceil(untilAt - t)
		if n ~= hud.count and n >= 1 and n <= 3 then
			hud.count = n
			sayBig(tostring(n), Ui.WHITE, 0.9)
			pcall(Sfx.countdown, false)
		end
	elseif ph == "match" then
		hud.title.Text = `{running(list)} CARS LEFT`
		hud.timer.Text = clock(untilAt - t)
	end
	local sig = ph
	for _, c in list do
		sig ..= `|{c.Name}:{c:GetAttribute("Out")}`
	end
	if sig ~= hud.sig then
		hud.sig = sig
		for _, ch in hud.row:GetChildren() do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		for i, c in list do
			chip(hud.row, c, 34, i)
		end
	end
	local me = myCfg()
	if me then
		local h = math.clamp(tonumber(me:GetAttribute("Health")) or 100, 0, 100)
		hud.numL.Text = tostring(me:GetAttribute("Number") or "")
		hud.num.BackgroundColor3 = Color3.fromHex(tostring(me:GetAttribute("Color") or Derby.AMBER))
		hud.fill.Size = UDim2.new(math.max(h / 100, 0.001), 0, 1, 0)
		hud.fill.Visible = h > 0
		hud.fill.BackgroundColor3 = if h > 50 then Color3.fromHex("#43d14f") elseif h > 20 then Color3.fromHex("#ffb300") else Color3.fromHex("#ff3b30")
		hud.hp.Text = if h > 0 then tostring(math.ceil(h)) else "WRECKED"
	end
	if hud.wordsAt > 0 and os.clock() > hud.wordsAt then
		hud.wordsAt = 0
		hud.words.Text = ""
	end
end

-- ---- The result card ----------------------------------------------------------------------------

local function closeCard()
	if card then
		card:Destroy()
		card = nil
	end
end

local function placeWord(n: number): string
	local suf = if n % 100 >= 11 and n % 100 <= 13 then "TH" elseif n % 10 == 1 then "ST" elseif n % 10 == 2 then "ND" elseif n % 10 == 3 then "RD" else "TH"
	return `{n}{suf} PLACE`
end

function Derby.showResult(e: any)
	closeCard()
	local parent = hudRoot()
	if not parent then
		return
	end
	local RewardPic = require(script.Parent.RewardPic) :: any
	local won = e.won == true
	local W, H = 440, 380
	local shadow, face = Ui.shadowed({ Name = "DerbyResult", ZIndex = 50, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), Parent = parent }, { radius = 22, stroke = 3, drop = 6, dark = 0.35, color = Ui.WHITE })
	Ui.gradient(Derby.RUST[1], Derby.RUST[2]).Parent = face
	Ui.text({ Text = "DEMOLITION DERBY", TextSize = 20, Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 24), TextColor3 = AMBER, Stroke = 1.5, ZIndex = 51, Parent = face })
	local head = Ui.text({ Text = if won then "LAST ONE RUNNING!" else placeWord(tonumber(e.place) or 8), TextSize = 42, Position = UDim2.fromOffset(10, 46), Size = UDim2.new(1, -20, 0, 46), TextScaled = true, TextColor3 = if won then Color3.fromHex("#7CFC6A") else Ui.WHITE, Stroke = 3, Shadow = 5, ZIndex = 51, Parent = face })
	Ui.new("UITextSizeConstraint", { MaxTextSize = 42, MinTextSize = 24, Parent = head })
	-- The top three: place, chip, name, wrecks.
	local rows = Ui.new("Frame", { Position = UDim2.fromOffset(24, 100), Size = UDim2.new(1, -48, 0, 132), BackgroundTransparency = 1, ZIndex = 51, Parent = face })
	local medal = { "#ffd23f", "#cfd8dc", "#e0995e" }
	for i, r in e.order or {} do
		local y = (i - 1) * 44
		local bg = Ui.new("Frame", { Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = Color3.fromHex("#000000"), BackgroundTransparency = 0.6, ZIndex = 51, Parent = rows }, { Ui.corner(12) })
		Ui.text({ Text = tostring(i), TextSize = 26, Position = UDim2.fromOffset(8, 0), Size = UDim2.fromOffset(26, 38), TextColor3 = Color3.fromHex(medal[i] or "#ffffff"), Stroke = 2, ZIndex = 52, Parent = bg })
		local c = Ui.new("Frame", { Position = UDim2.fromOffset(40, 4), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = Color3.fromHex(tostring(r.color or "#e53935")), ZIndex = 52, Parent = bg }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
		Ui.text({ Text = tostring(r.number or ""), TextSize = 16, Size = UDim2.fromScale(1, 1), TextColor3 = Ui.WHITE, Stroke = 1.5, ZIndex = 53, Parent = c })
		local name = Ui.text({ Text = tostring(r.name or ""), TextSize = 20, Body = true, Weight = "heavy", Position = UDim2.fromOffset(80, 0), Size = UDim2.new(1, -150, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Ui.WHITE, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 52, Parent = bg })
		local _ = name
		Ui.text({ Text = `💥 {tonumber(r.wrecks) or 0}`, TextSize = 22, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0), Size = UDim2.fromOffset(64, 38), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromHex("#ffd23f"), Stroke = 1.5, ZIndex = 52, Parent = bg })
	end
	-- Exactly what it paid: coins, XP, gems (a win against other players).
	local pay = e.pay or {}
	local line = Ui.new("Frame", { Position = UDim2.fromOffset(20, 244), Size = UDim2.new(1, -40, 0, 44), BackgroundTransparency = 1, ZIndex = 51, Parent = face })
	Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), Parent = line })
	local function amount(kind: string, v: number, order: number, colour: string)
		local pic = Ui.new("Frame", { Size = UDim2.fromOffset(36, 36), BackgroundTransparency = 1, LayoutOrder = order, ZIndex = 52, Parent = line })
		RewardPic.draw(kind, if kind == "coin" then "💰" else "💎", pic, 36, UDim2.fromScale(0.5, 0.5), 52)
		local s = Ui.commas(v)
		Ui.text({ Text = s, TextSize = 28, Size = UDim2.fromOffset(Ui.textWidth(s, 28) + 14, 40), TextColor3 = Color3.fromHex(colour), Stroke = 2, LayoutOrder = order + 1, ZIndex = 52, Parent = line })
	end
	amount("coin", tonumber(pay.coins) or 0, 1, "#ffd23f")
	local xp = `+{tonumber(pay.xp) or 0} XP`
	Ui.text({ Text = xp, TextSize = 28, Size = UDim2.fromOffset(Ui.textWidth(xp, 28) + 14, 40), TextColor3 = Color3.fromHex("#9ff0ff"), Stroke = 2, LayoutOrder = 3, ZIndex = 52, Parent = line })
	if (tonumber(pay.gems) or 0) > 0 then
		amount("bucks", tonumber(pay.gems) or 0, 4, "#ffffff")
	end
	local wr = tonumber(e.wrecks) or 0
	local sub = if wr > 0 then `You wrecked {wr} {if wr == 1 then "car" else "cars"}!` else "Ram the others to wreck them!"
	Ui.text({ Text = sub, TextSize = 18, Body = true, Weight = "heavy", Position = UDim2.fromOffset(20, 290), Size = UDim2.new(1, -40, 0, 24), TextColor3 = Color3.fromHex("#ffd23f"), ZIndex = 51, Parent = face })
	-- AGAIN: back to the pad for the next match. OK: done.
	Ui.buy({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, -8, 1, -16), Size = UDim2.fromOffset(150, 44), ZIndex = 52, Parent = face }, "AGAIN", "green", function()
		closeCard()
		Derby.send({ op = "join" })
	end, 22)
	Ui.buy({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 8, 1, -16), Size = UDim2.fromOffset(150, 44), ZIndex = 52, Parent = face }, "OK", "garage", closeCard, 22)
	card = shadow
	Motion.pop(shadow)
	;(require(script.Parent.WinScreen) :: any).reveal(face, { head = { head }, rows = { rows } })
	pcall(if won then Sfx.win else Sfx.reward)
	if won then
		pcall(function()
			(require(script.Parent.Juice) :: any).celebrate(2)
		end)
	end
	local me = shadow
	task.delay(20, function()
		if card == me then
			closeCard()
		end
	end)
end

-- ---- Joining, GO, hits, leaving ----------------------------------------------------------------

local function reset()
	local CarDrive = require(script.Parent.CarDrive) :: any
	CarDrive.held = false
	CarDrive.derbyScale = 1
	CarDrive.pull = 0
	RaceLock.set("derby", nil)
	player:SetAttribute("InDerby", nil)
	mine = nil
	closeHud()
end

local function placeWhenReady(cf: CFrame)
	local CarDrive = require(script.Parent.CarDrive) :: any
	task.spawn(function()
		for _ = 1, 40 do
			if CarDrive.isActive() then
				CarDrive.place(cf)
				return
			end
			task.wait(0.05)
		end
	end)
end

local sparks: { [number]: BasePart } = {}
local function burst(x: number, z: number, big: boolean)
	if DerbyCars.previewing then
		return
	end
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = CFrame.new(x, DerbyData.TOP + 3, z)
	p.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/fire_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex("#fff3c4"), Color3.fromHex("#ff9800"))
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.25, 0.5)
	e.Speed = NumberRange.new(18, 34)
	e.SpreadAngle = Vector2.new(70, 70)
	e.Acceleration = Vector3.new(0, -40, 0)
	e.Rate = 0
	e.Parent = p
	e:Emit(if big then 40 else 16)
	-- A puff of dust off the mud.
	local d = Instance.new("ParticleEmitter")
	d.Texture = "rbxasset://textures/particles/smoke_main.dds"
	d.Color = ColorSequence.new(Color3.fromHex("#8d7b68"))
	d.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
	d.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7) })
	d.Lifetime = NumberRange.new(0.8, 1.4)
	d.Speed = NumberRange.new(3, 8)
	d.SpreadAngle = Vector2.new(180, 30)
	d.Rate = 0
	d.Parent = p
	d:Emit(if big then 10 else 4)
	local key = #sparks + 1
	sparks[key] = p
	task.delay(2, function()
		p:Destroy()
		sparks[key] = nil
	end)
end

local function onEvent(e: any)
	if type(e) ~= "table" then
		return
	end
	local CarDrive = require(script.Parent.CarDrive) :: any
	if e.op == "joined" then
		closeCard()
		mine = e.id
		local at = Vector3.new(e.x, DerbyData.TOP + 3, e.z)
		placeWhenReady(CFrame.lookAt(at, at + Vector3.new(e.fx, 0, e.fz)))
		CarDrive.held = true
		-- (A clean screen in the match: the town's buttons step aside, pop-ups and tips wait:
		-- client/Exploring, Popups/Kit.)
		player:SetAttribute("InDerby", true)
		RaceLock.set("derby", function()
			Derby.send({ op = "leave" })
		end)
		openHud()
		pcall(Sfx.start)
		toast("💥 You're in! The match starts when the clock runs out")
	elseif e.op == "go" then
		if mine then
			CarDrive.held = false
			sayBig("GO!", Color3.fromHex("#7CFC6A"), 1)
			pcall(Sfx.countdown, true)
		end
	elseif e.op == "hit" then
		local me = mine
		local big = math.max(tonumber(e.da) or 0, tonumber(e.db) or 0) >= Rules.BIG
		local cam = workspace.CurrentCamera
		local near = cam and (cam.CFrame.Position - Vector3.new(e.x, cam.CFrame.Position.Y, e.z)).Magnitude < 400
		if near then
			burst(e.x, e.z, big)
			for _, pair in { { e.a, e.za, e.cb, e.ua, e.va }, { e.b, e.zb, e.ca, e.ub, e.vb } } do
				local car = DerbyCars.carOf(pair[1])
				if car then
					pcall(DerbyCars.smear, car, pair[2], pair[3], tonumber(pair[4]), tonumber(pair[5]))
				end
			end
		end
		if me and (e.a == me or e.b == me) then
			local dealt = if e.a == me then tonumber(e.db) or 0 else tonumber(e.da) or 0
			local took = if e.a == me then tonumber(e.da) or 0 else tonumber(e.db) or 0
			CarDrive.shake(math.clamp(took / 30, 0.2, 0.8))
			if dealt >= Rules.BIG then
				sayBig("BIG HIT!", AMBER, 1.1)
			end
			pcall(Sfx.play, "arcade-crash", { volume = math.clamp((dealt + took) / 80, 0.18, 0.4), speed = 0.9 + math.random() * 0.1 })
		end
	elseif e.op == "wreck" then
		if mine then
			if e.id == mine then
				sayBig("WRECKED!", Color3.fromHex("#ff5252"), 2)
				CarDrive.held = true
				toast("Your car's wrecked! Watch the end, or LEAVE RACE")
			elseif e.by == mine then
				sayBig("WRECKED IT!", Color3.fromHex("#7CFC6A"), 1.4)
				pcall(Sfx.coin)
			end
			if e.byName then
				toast(`💥 {e.byName} wrecked {e.name}`)
			else
				toast(`💥 {e.name} is out`)
			end
		end
	elseif e.op == "left" then
		reset()
	elseif e.op == "milestone" then
		-- A career milestone reached (shared/DerbyRules.MILESTONES): its card (Popups/Derby).
		if Derby.onMilestone and type(e.key) == "string" then
			pcall(Derby.onMilestone :: (string) -> (), e.key)
		end
	elseif e.op == "result" then
		lastResult = e
		reset()
		Derby.showResult(e)
		if Derby.onResult then
			pcall(Derby.onResult :: (any) -> (), e)
		end
	elseif e.op == "why" then
		local w = Derby.WHY[tostring(e.why)]
		if w then
			toast(w)
		end
	end
end

-- Steering and speed from the car's hurt front (and the mud wallow), every frame in a match.
local function feel()
	local CarDrive = require(script.Parent.CarDrive) :: any
	local me = myCfg()
	if not me then
		CarDrive.derbyScale = 1
		CarDrive.pull = 0
		return
	end
	local front = tonumber(me:GetAttribute("Front")) or 0
	local left = tonumber(me:GetAttribute("Left")) or 0
	local right = tonumber(me:GetAttribute("Right")) or 0
	local scale = Rules.power(front)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and DerbyData.inWallow(root.CFrame.Position.X, root.CFrame.Position.Z) then
		scale *= DerbyData.WALLOW_SPEED
	end
	CarDrive.derbyScale = scale
	CarDrive.pull = Rules.pull(front, left, right)
end

-- The Scrap Crew, for client/Crashes to bump this player's car off (they're not players).
local function crewBodies(): { any }
	local out = {}
	for _, c in DerbyCars.list() do
		if c.crew then
			local cf: CFrame = c.cf
			local f = cf.LookVector * -1 -- (the drawn car's nose is +Z)
			local health = tonumber(c.spec:GetAttribute("Health")) or 100
			table.insert(out, {
				box = Crash.box(cf.X, cf.Z, f.X, f.Z, DerbyCars.HL - 0.5, DerbyCars.HW - 0.3),
				body = { vx = f.X * (if health > 0 then c.speed else 0), vz = f.Z * (if health > 0 then c.speed else 0), w = 0, m = Crash.mass(DerbyCars.HL, DerbyCars.HW), i = math.huge },
				at = cf.Position,
				floor = DerbyData.TOP,
			})
		end
	end
	return out
end

function Derby.start()
	DerbyCars.start()
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia", 60)
		if not remotes then
			return
		end
		local e = remotes:WaitForChild("Derby", 60) :: RemoteEvent?
		if e then
			event = e
			e.OnClientEvent:Connect(function(msg: any)
				local ok, err = pcall(onEvent, msg)
				if not ok then
					warn("Derby:", err)
				end
			end)
		end
		local pose = remotes:WaitForChild("DerbyPose", 60) :: UnreliableRemoteEvent?
		if pose then
			pose.OnClientEvent:Connect(function(t: number, list: any)
				if type(t) == "number" and type(list) == "table" then
					DerbyCars.setPoses(t, list)
				end
			end)
		end
	end)
	-- The crew are bumped like other cars while a match is on near you.
	local Crashes = require(script.Parent.Crashes) :: any
	local hooked = false
	RunService.Heartbeat:Connect(function(dt: number)
		local ph, untilAt = phase()
		local cam = workspace.CurrentCamera
		local eye = cam and cam.CFrame.Position
		local near = eye ~= nil and (Vector3.new(DerbyData.CX, eye.Y, DerbyData.CZ) - eye).Magnitude < Derby.NEAR
		if near then
			local ok, err = pcall(drawWorld, ph, untilAt, dt)
			if not ok then
				warn("Derby world:", err)
			end
		end
		if mine then
			pcall(drawHud, ph, untilAt)
			pcall(feel)
		end
		local want = near and (ph == "match" or ph == "lights")
		if want and not hooked and Crashes.racers == nil then
			hooked = true
			Crashes.racers = crewBodies
		elseif not want and hooked then
			hooked = false
			if Crashes.racers == crewBodies then
				Crashes.racers = nil
			end
		end
	end)
end

-- Previews (tools/emulate/derbyhud.luau): the driver's card in a phase as I'm car `id`, or the
-- screen's face drawn into `frame`.
function Derby._hud(ph: string, untilAt: number, id: string)
	mine = id
	openHud()
	drawHud(ph, untilAt)
end
function Derby._say(text: string, colour: string?)
	sayBig(text, if colour then Color3.fromHex(colour) else nil, 99)
end
function Derby._screen(frame: Frame, ph: string, left: number, result: any?)
	lastResult = result
	local s = Derby._screenFace(frame)
	world.screen = s
	drawScreenInto(s, ph, left, cars())
end

return Derby
