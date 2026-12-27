--!strict
-- The Citywide Mystery's cards (rules in shared/LineZero, the drawings client/LineZeroArt, the
-- places in the world and what opens these client/LineZero; server/LineZero checks the answers):
--
--   Cases.board()         the case board: every clue, the waits, Nora's hint, the clue to work on
--   Cases.map(k)          station k's subway map: wipe the soot off its scratched letter
--   Cases.word()          clue 1: the ten letters and times, seven slots to spell the station
--   Cases.photo(k)        clues 2 to 4: the photograph that came in the post
--   Cases.hatch()         clue 2: the carriage hatch's four dials
--   Cases.phone(call)     clue 3: a phone's two notes, or the whole tune played back on its keys
--   Cases.track()         clue 4: the signal box's levers and its boards
--   Cases.evidence(k)     what a solved clue left you
--   (and by itself)       the NEW CLUE card once a clue, and the prize card for a solved one

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LineZero = require(Shared:WaitForChild("LineZero")) :: any
local LostCarriage = require(Shared:WaitForChild("LostCarriage")) :: any
local SignalBox = require(Shared:WaitForChild("SignalBox")) :: any
local Station = require(Shared:WaitForChild("StationThirteen")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local Landscape = require(Shared:WaitForChild("Landscape")) :: any
local FarmProps = require(Shared:WaitForChild("FarmProps")) :: any
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Jobs = require(Shared:WaitForChild("Jobs")) :: any
local data = require(Shared:WaitForChild("Game"):WaitForChild("data")) :: any
local store = require(Shared:WaitForChild("Game"):WaitForChild("store")) :: any

local Client = script.Parent.Parent
local Ui = require(Client.Ui) :: any
local RewardPic = require(Client.RewardPic) :: any
local Motion = require(Client.Motion) :: any
local Juice = require(Client.Juice) :: any
local Notices = require(Client.Notices) :: any
local RaceLock = require(Client.RaceLock) :: any
local RacewayHud = require(Client.RacewayHud) :: any
local Picking = require(Client.Picking) :: any
local Sfx = require(Client.Sounds.Sfx) :: any
local Art = require(Client.LineZeroArt) :: any
local Kit = require(script.Parent.Kit) :: any
local Puzzle = require(script.Parent.StarCircle) :: any
local Jackpot = require(script.Parent.Jackpot) :: any

local Cases = {}

local INK = Color3.fromHex("#1d2b4f")
local GREEN = Color3.fromHex("#2e7d32")
local RED = Color3.fromHex("#c62828")
local WHITE = Color3.new(1, 1, 1)

local player = Players.LocalPlayer
local saved: any = nil

-- The remote, once there; previews have none.
local function remote(): RemoteEvent?
	return ReplicatedStorage:FindFirstChild("LineZero") :: RemoteEvent?
end
local function send(op: string, what: any)
	local r = remote()
	if r then
		r:FireServer(op, what)
	end
end

local function play(name: string)
	pcall(function()
		(Sfx :: any)[name]()
	end)
end

-- What this player's screen knows (server/LineZero), and the game's time for the calendar.
function Cases.view(): any
	local raw = player and player:GetAttribute("LineZero")
	if type(raw) == "string" then
		local ok, v = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if ok and type(v) == "table" then
			return v
		end
	end
	return { live = 0, solved = {}, seen = 0 }
end
function Cases.now(): number
	local shift = workspace:GetAttribute("LineZeroShift")
	return workspace:GetServerTimeNow() + (if type(shift) == "number" then shift else 0)
end
-- After dark, as the server has it (shared/Game/clock), and seconds until it is.
function Cases.night(): boolean
	local held = workspace:GetAttribute("LineZeroNight")
	if type(held) == "boolean" then
		return held
	end
	return clock.isNight(workspace:GetServerTimeNow() * 1000)
end
function Cases.untilNight(): number
	return if Cases.night() then 0 else math.max(0, clock.msUntilNight(workspace:GetServerTimeNow() * 1000) / 1000)
end
function Cases.solves(k: number): number
	local raw = workspace:GetAttribute("LineZeroSolves")
	return if type(raw) == "string" then tonumber(string.split(raw, ",")[k] or "") or 0 else 0
end
-- The city's power meter (server/LineZero), nil before it's set.
function Cases.power(): { n: number, target: number, full: boolean }?
	local raw = workspace:GetAttribute("LineZeroPower")
	local n = string.split(if type(raw) == "string" then raw else "", ",")
	local target = tonumber(n[2]) or 0
	return if target > 0 then { n = tonumber(n[1]) or 0, target = target, full = n[3] == "1" } else nil
end
local function read(v: any): number
	local n = 0
	for _, l in v.letters or {} do
		if l ~= "" then
			n += 1
		end
	end
	return n
end

-- ---------------------------------------------------------------------------------------------
-- A card with its X, put away when the player walks off.

type Card = {
	face: Frame,
	close: () -> (),
	closed: () -> boolean,
	keep: (c: RBXScriptConnection) -> (),
}
local open: Card? = nil

local function rootPos(): Vector3?
	local ch = player and player.Character
	local r = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if r then r.Position else nil
end

-- On a phone held sideways the card fills the screen's height, and Roblox's own menu and chat buttons
-- lay over its corner: there it's fitted under the top bar instead, as the menus are.
local function clearTopbar(overlay: Instance, w: number, h: number)
	local holder = overlay:FindFirstChild("Fit") :: Frame?
	local scale = holder and holder:FindFirstChildOfClass("UIScale")
	local left, bar = Ui.topbarInset()
	if not holder or not scale or bar <= 0 then
		return
	end
	local hud = Ui.scaleOf(overlay)
	local view = if workspace.CurrentCamera then workspace.CurrentCamera.ViewportSize / hud else Vector2.new(1280, 720)
	local units = bar / hud + 4
	if (view.X - w * scale.Scale) / 2 >= left / hud + 8 or (view.Y - h * scale.Scale) / 2 >= units then
		return
	end
	scale.Scale = math.min(scale.Scale, (view.Y - units - 12) / h)
	-- (In the middle of what's under the bar, 4 of it kept for the card's own edge.)
	holder.Position = UDim2.new(0.5, 0, 0.5, (units - 8) / 2)
end

local function card(ctx: any, w: number, h: number): Card
	if open then
		open.close()
	end
	local overlay, face = Puzzle.card(ctx, w, h)
	clearTopbar(overlay, w, h)
	local isClosed = false
	local conns: { RBXScriptConnection } = {}
	local c: Card
	c = {
		face = face,
		close = function()
			if isClosed then
				return
			end
			isClosed = true
			for _, k in conns do
				k:Disconnect()
			end
			Kit.dismiss(overlay)
			if open == c then
				open = nil
			end
		end,
		closed = function()
			return isClosed
		end,
		keep = function(k: RBXScriptConnection)
			table.insert(conns, k)
		end,
	}
	Ui.closeButton({ Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 14), Size = UDim2.fromOffset(44, 44), ZIndex = 60, Parent = face }, c.close)
	local from = rootPos()
	if from then
		c.keep(RunService.Heartbeat:Connect(function()
			local now = rootPos()
			if now and (now - from).Magnitude > 22 then
				c.close()
			end
		end))
	end
	open = c
	return c
end

local function title(c: Card, text: string)
	local l = Kit.title(c.face, text, 14, 32)
	l.Position = UDim2.fromOffset(70, 14)
	l.Size = UDim2.new(1, -140, 0, 42)
end

-- Pictures with their words beside them in one row, its middle at `mid` (or its left edge at `from`).
local function row(parent: Instance, y: number, size: number, gap: number, items: { { pic: string, emoji: string, words: string } }, from: number?, mid: number?)
	local PIC, NEAR = math.floor(size * 1.45), 6
	local wide: { number } = {}
	local whole = -gap
	for i, it in items do
		wide[i] = math.ceil(Ui.textWidth(it.words, size)) + 4
		whole += PIC + NEAR + wide[i] + gap
	end
	local x = from or (mid or 0) - whole / 2
	for i, it in items do
		RewardPic.draw(it.pic, it.emoji, parent, PIC, UDim2.fromOffset(x + PIC / 2, y + 18), 2)
		Ui.text({ Text = it.words, TextSize = size, TextColor3 = WHITE, Stroke = 2, Shadow = 2, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x + PIC + NEAR, y), Size = UDim2.fromOffset(wide[i], 36), Parent = parent })
		x += PIC + NEAR + wide[i] + gap
	end
end

-- What the clue pays, along the card's foot: on the left, or in the middle when it's alone there.
local function prize(c: Card, W: number, H: number, alone: boolean?)
	row(c.face, H - 66, 26, 24, {
		{ pic = "coin", emoji = "🪙", words = Ui.commas(LineZero.PAY.coins) },
		{ pic = "bucks", emoji = "💎", words = Ui.commas(LineZero.PAY.gems) },
	}, if alone then nil else 28, W / 2)
end

-- How wide a label should be for its lines to come out about even (never one word alone on the last).
local function even(text: string, size: number, room: number): number
	local whole = Ui.textWidth(text, size, Ui.BODY_ENUM)
	if whole <= room then
		return room
	end
	local lines = math.ceil(whole / room * 1.04)
	return math.min(room, math.ceil(whole / lines * 1.14))
end

-- One of Art's canvases, w x h, shrunk by k.
local function canvas(parent: Instance, x: number, y: number, w: number, h: number, k: number): Frame
	local hold = Ui.new("Frame", { Name = "Art", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w * k, h * k), BackgroundTransparency = 1, Parent = parent })
	local f = Ui.new("Frame", { Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, Parent = hold })
	Ui.new("UIScale", { Scale = k, Parent = f })
	return f
end

-- Runs fn now and every `gap` seconds while the card's up.
local function every(c: Card, gap: number, fn: () -> ())
	fn()
	local at = 0
	c.keep(RunService.Heartbeat:Connect(function(dt: number)
		at += dt
		if at >= gap then
			at = 0
			fn()
		end
	end))
end

-- How much taller than a sideways phone the screen is (a bigger board on a laptop).
local function roomy(ctx: any): boolean
	local hud = (ctx.gui :: Instance):FindFirstChildOfClass("UIScale") :: UIScale?
	local view = if workspace.CurrentCamera then workspace.CurrentCamera.ViewportSize else Vector2.new(1280, 720)
	return view.Y / (if hud then hud.Scale else 1) >= 740 and view.X / (if hud then hud.Scale else 1) >= 1000
end

-- ---------------------------------------------------------------------------------------------
-- The case board.

function Cases.boardCard(ctx: any)
	local v, now = Cases.view(), Cases.now()
	local k = if roomy(ctx) then 0.82 else 0.62
	local B = Art.BOARD
	local bw, bh = math.floor(B.w * k), math.floor(B.h * k)
	local W, BAR = bw + 44, 96
	local H = bh + 77 + BAR + 6
	local c = card(ctx, W, H)
	title(c, "Line Zero")
	-- The cork in its oak frame.
	local frame = Ui.new("Frame", { Name = "Cork", Position = UDim2.fromOffset(22, 71), Size = UDim2.fromOffset(bw, bh), BackgroundColor3 = Color3.fromHex("#c49a63"), Parent = c.face }, {
		Ui.corner(6),
		Ui.stroke(8, Color3.fromHex("#7a5230")),
		Ui.gradient("#ffffff", "#e6d9c8"),
	})
	local tick = Art.board(canvas(frame, 0, 0, B.w, B.h, k), { view = v, now = now, power = Cases.power() }, function(n: number)
		play("click")
		if n == 0 then
			Cases.station()
		elseif v.solved[n] then
			Cases.evidence(n)
		elseif n == 1 then
			Cases.word()
		else
			Cases.photo(n)
		end
	end)
	every(c, 1, function()
		tick(Cases.now())
	end)
	-- Nora, and what she makes of it.
	local y = bh + 86
	local StoryTalk = require(Client.StoryTalk) :: any
	StoryTalk.portrait("nora", c.face, 82, UDim2.fromOffset(20, y), 21)
	local cur = LineZero.current(v)
	local BW = if cur then 190 else 0
	local line = if cur then LineZero.hint(cur, now) elseif v.live == 0 then LineZero.SAY.before elseif (tonumber(player:GetAttribute("Station13")) or 0) >= #Station.ROOMS then LineZero.SAY.closed elseif LineZero.opened(now) then LineZero.SAY.open elseif v.live == #LineZero.CLUES then LineZero.SAY.last else LineZero.SAY.between
	-- (Her name and one line, or two, in the middle of the bar beside her picture.)
	local down = if Ui.textWidth(line, 21, Ui.BODY_ENUM) < W - 140 - BW then 13 else 0
	Ui.text({ Text = LineZero.CAST.nora.name, TextSize = 24, TextColor3 = Kit.ORANGE, Stroke = 1.5, Shadow = 2, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(116, y + 2 + down), Size = UDim2.new(1, -136 - BW, 0, 28), Parent = c.face })
	local say = Ui.text({
		Text = line,
		Body = true,
		TextSize = 21,
		TextScaled = true,
		TextWrapped = true,
		TextColor3 = INK,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(116, y + 32 + down),
		Size = UDim2.new(1, -136 - BW, 0, 56),
		Parent = c.face,
	})
	Ui.new("UITextSizeConstraint", { MaxTextSize = 21, MinTextSize = 6, Parent = say })
	if cur then
		Kit.button(c.face, if cur == 1 then "Solve it" else "The photo", W / 2 - 20 - 84, y + 14, 168, 56, "green", function()
			if cur == 1 then
				Cases.word()
			else
				Cases.photo(cur)
			end
		end, 23)
	end
	return c
end

-- ---------------------------------------------------------------------------------------------
-- Clue 1: a station's map.

function Cases.mapCard(ctx: any, k: number)
	local v = Cases.view()
	local M, ks = Art.MAP, 0.62
	local mw, mh = math.floor(M.w * ks), math.floor(M.h * ks)
	local W, H = mw + 258, mh + 98
	local c = card(ctx, W, H)
	title(c, "Subway Map")
	local frame = Ui.new("Frame", { Name = "Map", Position = UDim2.fromOffset(24, 74), Size = UDim2.fromOffset(mw, mh), BackgroundColor3 = WHITE, Parent = c.face }, { Ui.stroke(5, Color3.fromHex("#16294a")) })
	local tick = Art.map(canvas(frame, 0, 0, M.w, M.h, ks), { here = k, ghost = if v.solved[1] or LineZero.opened(Cases.now()) then "on" else "flicker" })
	every(c, 1 / 20, function()
		tick(os.clock())
	end)
	-- The corner where something's scratched, under its soot.
	local S = 180
	local x = mw + 51
	Ui.text({ Name = "Scratched", Text = "Scratched here", TextSize = 21, TextColor3 = Kit.ORANGE, Stroke = 1.5, Shadow = 2, Position = UDim2.fromOffset(x - 10, 74), Size = UDim2.fromOffset(S + 20, 28), Parent = c.face })
	local patch = Ui.new("Frame", { Name = "Patch", Position = UDim2.fromOffset(x, 106), Size = UDim2.fromOffset(S, S), BackgroundColor3 = Color3.fromHex("#dfe3e4"), Active = true, Parent = c.face }, {
		Ui.corner(14),
		Ui.stroke(4, Color3.fromHex("#16294a")),
		Ui.gradient("#ffffff", "#c9d0d2"),
	})
	local letter = Ui.text({ Name = "Letter", Text = (v.letters or {})[k] or "", FontFace = Art.MARKER, TextSize = 130, TextColor3 = Color3.fromHex("#8c1c1c"), Rotation = -6, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = patch })
	Ui.text({ Text = "Last train", Body = true, TextSize = 21, TextColor3 = INK, Position = UDim2.fromOffset(x, 294), Size = UDim2.fromOffset(S, 26), Parent = c.face })
	Ui.text({ Name = "Time", Text = (v.times or {})[k] or "", TextSize = 40, TextColor3 = INK, Position = UDim2.fromOffset(x, 320), Size = UDim2.fromOffset(S, 44), Parent = c.face })
	local count = Ui.text({ Name = "Count", Text = "", Body = true, TextSize = 23, TextColor3 = GREEN, Position = UDim2.fromOffset(x - 10, H - 104), Size = UDim2.fromOffset(S + 20, 30), Parent = c.face })
	local say = Ui.text({ Name = "Say", Text = "", Body = true, TextSize = 21, TextColor3 = INK, Position = UDim2.fromOffset(x - 14, H - 72), Size = UDim2.fromOffset(S + 28, 44), TextWrapped = true, Parent = c.face })
	local function show()
		local now = Cases.view()
		letter.Text = (now.letters or {})[k] or ""
		count.Text = `{read(now)} of {LineZero.STATIONS} letters`
	end
	show()
	if player then
		c.keep(player:GetAttributeChangedSignal("LineZero"):Connect(show))
	end
	if letter.Text ~= "" then
		say.Text = "Already read."
		return c
	end
	-- The soot: soft overlapping puffs, each gone once a finger or the mouse has rubbed it.
	say.Text = "Rub off the soot!"
	local N = 6
	local puffs: { { f: Frame, x: number, y: number } } = {}
	local left = 0
	for i = 0, N - 1 do
		for j = 0, N - 1 do
			local px, py = (i + 0.5) / N * S, (j + 0.5) / N * S
			local d = S / N * (1.85 + ((i * 5 + j * 3) % 4) * 0.12)
			local inX, inY = math.clamp(px, d / 2, S - d / 2), math.clamp(py, d / 2, S - d / 2)
			local f = Ui.new("Frame", { Name = "Soot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(inX, inY), Size = UDim2.fromOffset(d, d), BackgroundColor3 = Color3.fromHex(({ "#3b3a3a", "#454342", "#504d4b" })[(i * 2 + j) % 3 + 1]), BorderSizePixel = 0, ZIndex = 3, Parent = patch }, { Ui.round() })
			table.insert(puffs, { f = f, x = px, y = py })
			left += 1
		end
	end
	local asked, done = false, false
	local function rub(at: Vector2)
		if done then
			return
		end
		if not asked then
			-- (The letter's on its way while they rub.)
			asked = true
			send("look", k)
		end
		local size = patch.AbsoluteSize.X
		local at2 = (at - patch.AbsolutePosition) / math.max(size, 1) * S
		for i = #puffs, 1, -1 do
			local p = puffs[i]
			if (Vector2.new(p.x, p.y) - at2).Magnitude < 34 then
				table.remove(puffs, i)
				left -= 1
				Motion.tween(p.f, 0.18, { BackgroundTransparency = 1 })
			end
		end
		if left <= N * N * 0.3 then
			done = true
			for _, p in puffs do
				Motion.tween(p.f, 0.35, { BackgroundTransparency = 1 })
			end
			play("sparkle")
			say.Text = if read(Cases.view()) >= LineZero.STATIONS then "That's every letter! Back to the board." else "Got it! Ride to the next station."
		end
	end
	local rubbing = false
	patch.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			rubbing = true
			rub(Vector2.new(input.Position.X, input.Position.Y))
		end
	end)
	c.keep(UserInputService.InputChanged:Connect(function(input: InputObject)
		if rubbing and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			rub(Vector2.new(input.Position.X, input.Position.Y))
		end
	end))
	c.keep(UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			rubbing = false
		end
	end))
	return c
end

-- ---------------------------------------------------------------------------------------------
-- Clue 1: spelling the station.

-- The status line under a puzzle: a wrong answer's wait, counted down.
local function status(c: Card, op: string, y: number, idle: string): (string, Color3?) -> ()
	local l = Ui.text({ Name = "Status", Text = idle, Body = true, TextSize = 22, TextColor3 = INK, Position = UDim2.fromOffset(20, y), Size = UDim2.new(1, -40, 0, 30), Parent = c.face })
	local function say(text: string, colour: Color3?)
		l.Text = text
		l.TextColor3 = colour or INK
	end
	local till = 0
	local r = remote()
	if r then
		c.keep(r.OnClientEvent:Connect(function(what: any, which: any, why: any, wait: any)
			if what ~= "no" or which ~= op then
				return
			end
			if why == "wrong" or why == "jam" then
				till = os.clock() + (tonumber(wait) or 5)
				play("error")
			else
				say(if why == "far" then "Step a little closer." elseif why == "done" then "You've solved this one." else "Try again in a moment.", RED)
			end
		end))
		c.keep(RunService.Heartbeat:Connect(function()
			if till > 0 then
				local left = math.ceil(till - os.clock())
				if left <= 0 then
					till = 0
					say(idle)
				else
					say(`Not right. Try again in {left}s`, RED)
				end
			end
		end))
	end
	return say
end

function Cases.wordCard(ctx: any, preset: { number }?)
	local v = Cases.view()
	local W, H = 780, 574
	local c = card(ctx, W, H)
	title(c, LineZero.CLUES[1].name)
	local n = #LineZero.WORD
	local picked: { number } = table.clone(preset or {})
	local letters, times = v.letters or {}, v.times or {}
	local stations = Metro.stations()

	-- The slots.
	local SL, GAP = 72, 12
	local x0 = (W - n * SL - (n - 1) * GAP) / 2
	local slots: { TextLabel } = {}
	local draw: () -> ()
	for i = 1, n do
		local b = Ui.new("TextButton", { Name = `Slot{i}`, Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(x0 + (i - 1) * (SL + GAP), 68), Size = UDim2.fromOffset(SL, SL), BackgroundColor3 = Color3.fromHex("#e4d6b4"), Parent = c.face }, { Ui.corner(12), Ui.stroke(3, INK) })
		slots[i] = Ui.text({ Name = "Letter", Text = "", TextSize = 46, TextColor3 = Color3.fromHex("#8c1c1c"), Size = UDim2.fromScale(1, 1), Parent = b })
		b.Activated:Connect(function()
			if picked[i] then
				play("click")
				table.remove(picked, i)
				draw()
			end
		end)
	end

	Ui.text({ Name = "Head", Text = "Last trains, 1978", TextSize = 24, TextColor3 = Kit.ORANGE, Stroke = 1.5, Shadow = 2, Position = UDim2.fromOffset(20, 152), Size = UDim2.new(1, -40, 0, 30), Parent = c.face })
	local say: (string, Color3?) -> ()
	-- The timetable: each station's letter, name and time.
	local tiles: { [number]: { b: TextButton, l: TextLabel } } = {}
	local CW, RH = (W - 60) / 2, 54
	for k = 1, LineZero.STATIONS do
		local col, row = (k - 1) // 5, (k - 1) % 5
		local x, y = 24 + col * (CW + 12), 188 + row * RH
		local b = Ui.new("TextButton", { Name = `Row{k}`, Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(CW, RH - 8), BackgroundColor3 = WHITE, Parent = c.face }, { Ui.corner(10), Ui.stroke(2, Color3.fromHex("#c6b88f")) })
		local tile = Ui.new("Frame", { Name = "Tile", Position = UDim2.fromOffset(5, 4), Size = UDim2.fromOffset(RH - 16, RH - 16), BackgroundColor3 = Color3.fromHex(if (letters[k] or "") ~= "" then "#8c1c1c" else "#b9bcc2"), Parent = b }, { Ui.corner(8) })
		Ui.text({ Name = "Letter", Text = if (letters[k] or "") ~= "" then letters[k] else "?", TextSize = 27, TextColor3 = WHITE, Size = UDim2.fromScale(1, 1), Parent = tile })
		local name = Ui.text({ Text = if stations[k] then stations[k].name else "", Body = true, TextSize = 23, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(56, 2), Size = UDim2.new(1, -150, 1, 0), Parent = b })
		Ui.text({ Name = "Time", Text = times[k] or "", TextSize = 26, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0), Size = UDim2.new(0, 90, 1, 0), Parent = b })
		tiles[k] = { b = b, l = name }
		b.Activated:Connect(function()
			if (letters[k] or "") == "" then
				play("error")
				say(`Read the map at {stations[k].name} station first.`, RED)
			elseif not table.find(picked, k) and #picked < n then
				play("click")
				table.insert(picked, k)
				draw()
			end
		end)
	end
	draw = function()
		for i, l in slots do
			l.Text = if picked[i] then letters[picked[i]] or "" else ""
		end
		for k, t in tiles do
			local used = table.find(picked, k) ~= nil
			t.b.BackgroundTransparency = if used then 0.55 else 0
			t.l.TextTransparency = if used then 0.5 else 0
		end
	end
	draw()
	local all = read(v) >= LineZero.STATIONS
	say = status(c, "word", 462, if all then "Tap the letters to spell the missing station." else `{read(v)} of {LineZero.STATIONS} letters. Read the map in each subway station.`)
	prize(c, W, H)
	if not all then
		Kit.button(c.face, "Next map", W / 2 - 28 - 190 - 12 - 90, H - 72, 180, 50, "garage", function()
			c.close()
			Cases.wayToMap(ctx)
		end, 21)
	end
	Kit.button(c.face, "Spell it", W / 2 - 28 - 95, H - 72, 190, 50, "green", function()
		if #picked < n then
			play("error")
			say(`Pick {n} letters first.`, RED)
			return
		end
		send("word", picked)
	end, 21)
	return c
end

-- ---------------------------------------------------------------------------------------------
-- Clues 2 to 4: the photograph.

local function sceneParts(k: number): { BasePart }
	local Farmland = require(Client.Farmland) :: any
	local out: { BasePart } = {}
	local S = LostCarriage.SITE
	local function add(pieces: { any }, frame: CFrame)
		for _, p in pieces do
			if p.lod ~= "fine" and p.lod ~= "mid" and p.s ~= "Mesh" and p.s ~= "Model" and not p.who and not p.text and (p.t or 0) < 1 then
				local ok, part = pcall(Farmland.makePart, p, frame)
				if ok and part then
					table.insert(out, part)
				end
			end
		end
	end
	if k == 4 then
		add(SignalBox.pieces("summer"), CFrame.new())
		return out
	end
	add(LostCarriage.pieces("summer", function()
		return 0
	end), CFrame.new(0, 0, 0))
	-- (The farm behind it, where it really stands from the carriage.)
	local farm = Landscape.FARMS[S.farm]
	add(FarmProps.pieces(farm.kind, farm.seed, "summer"), CFrame.fromMatrix(Vector3.new(farm.x - S.x, farm.y - FarmProps.SINK - S.y, farm.z - S.z), Vector3.new(farm.ax, 0, farm.az), Vector3.yAxis))
	return out
end

-- The carriage in its field (or the signal box by its rails), faded like an old print.
local function oldPhoto(parent: Instance, k: number, x: number, y: number, w: number, h: number)
	local vp = Instance.new("ViewportFrame")
	vp.Name = "OldPhoto"
	vp.Position = UDim2.fromOffset(x, y)
	vp.Size = UDim2.fromOffset(w, h)
	vp.BorderSizePixel = 0
	vp.BackgroundColor3 = Color3.fromHex("#e2d6b4")
	vp.Ambient = Color3.fromRGB(150, 140, 120)
	vp.LightColor = Color3.fromRGB(255, 240, 205)
	vp.LightDirection = Vector3.new(-0.5, -1, -0.7)
	vp.ImageColor3 = Color3.fromHex("#fbe6bf")
	Ui.gradient("#cfd3bd", "#e8d9b0").Parent = vp
	local ground = Instance.new("Part")
	ground.Size = Vector3.new(900, 1, 900)
	ground.CFrame = CFrame.new(0, -0.6, 0)
	ground.Color = Color3.fromHex("#9aa15c")
	ground.Material = Enum.Material.SmoothPlastic
	ground.Parent = vp
	for _, p in sceneParts(k) do
		p.Parent = vp
	end
	local cam = Instance.new("Camera")
	cam.FieldOfView = 44
	cam.CFrame = if k == 4 then CFrame.lookAt(Vector3.new(24, 11, -44), Vector3.new(-1.5, 9.5, 0)) else CFrame.lookAt(Vector3.new(-34, 13, 52), Vector3.new(4, 9, -20))
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
	-- (Years in a drawer: a warm haze over it.)
	Ui.new("Frame", { Name = "Haze", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = Color3.fromHex("#e6cf98"), BackgroundTransparency = 0.72, BorderSizePixel = 0, ZIndex = 3, Parent = parent })
end

-- What's written on each print.
local CAPTIONS = { [2] = "Remember her?", [3] = "Pick up.", [4] = "It still works." }

function Cases.photoCard(ctx: any, k: number)
	local now = Cases.now()
	local W, H = 720, 574
	local c = card(ctx, W, H)
	title(c, LineZero.CLUES[k].name)
	local PW, PH = 520, 352
	local print = Ui.new("Frame", { Name = "Print", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 68), Size = UDim2.fromOffset(PW, PH), BackgroundColor3 = Color3.fromHex("#fbf7ea"), Rotation = 0, Parent = c.face }, { Ui.corner(4), Ui.stroke(2, Color3.fromHex("#cdbf98")) })
	if k == 3 then
		Art.photo(print, 3, PW - 28, PH - 66).Position = UDim2.fromOffset(14, 14)
	else
		oldPhoto(print, k, 14, 14, PW - 28, PH - 66)
	end
	Ui.text({ Text = CAPTIONS[k], FontFace = Art.MARKER, TextSize = 30, TextColor3 = Color3.fromHex("#2b2a48"), Position = UDim2.new(0, 14, 1, -48), Size = UDim2.new(1, -28, 0, 42), Parent = print })
	local hint = Ui.text({ Name = "Hint", Text = LineZero.hint(k, now), Body = true, TextSize = 22, TextWrapped = true, TextColor3 = INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 432), Size = UDim2.fromOffset(even(LineZero.hint(k, now), 22, W - 80), 62), Parent = c.face })
	hint.TextScaled = true
	Ui.new("UITextSizeConstraint", { MaxTextSize = 22, MinTextSize = 6, Parent = hint })
	local shows = LineZero.hintLevel(k, now) >= 3
	prize(c, W, H, k ~= 3 and not shows)
	if k == 3 then
		-- (Whether they're ringing now.)
		local function moonSays(): string
			return if Cases.night() then "📞 Ringing now!" else `🌙 Dark in {LineZero.wait(Cases.untilNight())}`
		end
		local moon = Ui.text({ Name = "Night", Text = moonSays(), TextSize = 24, TextColor3 = WHITE, Stroke = 2, Shadow = 2, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(0, 300, 1, -66), Size = UDim2.new(1, -328, 0, 36), Parent = c.face })
		every(c, 1, function()
			moon.Text = moonSays()
		end)
		return c
	end
	-- (By Friday she's worked out where: a light over it shows the way.)
	if shows then
		Kit.button(c.face, "Show me", W / 2 - 28 - 95, H - 72, 190, 50, "green", function()
			c.close()
			if k == 4 then
				pcall(function()
					(require(Client.LineZero) :: any).guide("signal")
				end)
				if ctx.toast then
					ctx.toast("🚦 Follow the light to the signal box")
				end
				return
			end
			pcall(function()
				(require(Client.LineZero) :: any).guide("carriage")
			end)
			if ctx.toast then
				ctx.toast("🚃 Follow the light to Wildflower Farm")
			end
		end, 21)
	end
	return c
end

-- ---------------------------------------------------------------------------------------------
-- Clue 2: the hatch.

function Cases.hatchCard(ctx: any, preset: { number }?)
	local v = Cases.view()
	local W, H = 640, 500
	local c = card(ctx, W, H)
	title(c, "The Floor Hatch")
	local marks = v.luggage and v.luggage.marks or { 1, 2, 3, 4 }
	local digits = table.clone(preset or { 1, 1, 1, 1 })
	local DW, GAP = 108, 26
	local x0 = (W - 4 * DW - 3 * GAP) / 2
	for i = 1, 4 do
		local x = x0 + (i - 1) * (DW + GAP)
		local case = LineZero.CASES[marks[i]]
		-- (The sticker over each dial, the same as on one of the suitcases.)
		local st = Ui.new("Frame", { Name = "Sticker", Position = UDim2.fromOffset(x + (DW - 78) / 2, 68), Size = UDim2.fromOffset(78, 78), BackgroundColor3 = WHITE, Parent = c.face }, { Ui.round(), Ui.stroke(4, Color3.fromHex("#b08d57")) })
		Ui.text({ Text = case.sticker, TextSize = 46, Size = UDim2.fromScale(1, 1), Parent = st })
		local shown: TextLabel
		local function turn(by: number)
			digits[i] = (digits[i] - 1 + by) % LineZero.SEATS + 1
			shown.Text = tostring(digits[i])
			play("tab")
		end
		Puzzle.holdButton(c.face, "▲", x, 160, DW, 48, function()
			turn(1)
		end)
		local wheel = Ui.new("Frame", { Name = "Dial", Position = UDim2.fromOffset(x, 216), Size = UDim2.fromOffset(DW, 92), BackgroundColor3 = WHITE, Parent = c.face }, { Ui.corner(14), Ui.stroke(4, Color3.fromHex("#6a5414")), Ui.gradient("#f2dc86", "#a07f22") })
		shown = Ui.text({ Name = "Digit", Text = tostring(digits[i]), TextSize = 60, TextColor3 = Color3.fromHex("#3a2a10"), Size = UDim2.fromScale(1, 1), Parent = wheel })
		Puzzle.holdButton(c.face, "▼", x, 316, DW, 48, function()
			turn(-1)
		end)
	end
	status(c, "hatch", 380, "Four stickers, four suitcases. Whose are they?")
	prize(c, W, H)
	Kit.button(c.face, "Open it", W / 2 - 28 - 95, H - 72, 190, 50, "green", function()
		send("hatch", digits)
	end, 21)
	return c
end

-- ---------------------------------------------------------------------------------------------
-- Station 13's gate: four wheels, over each the thing we found whose number it wants and what that
-- points at in the ticket hall. onTry(code) sends it; Cases.gateSays tells how it went.

local gateOpen: ((result: string) -> ())? = nil
function Cases.gateSays(result: string)
	if gateOpen then
		gateOpen(result)
	end
end

function Cases.gateCard(ctx: any, onTry: (code: string) -> (), preset: { number }?)
	local v = Cases.view()
	local hall = v.hall or { wheels = { 1, 2, 3, 4 } }
	local points = hall.points
	local W, H = 640, if points then 520 else 420
	local c = card(ctx, W, H)
	title(c, "The Gate")
	local digits = table.clone(preset or { 1, 1, 1, 1 })
	local DW, GAP = 136, 12
	local x0 = (W - 4 * DW - 3 * GAP) / 2
	for i = 1, 4 do
		local x = x0 + (i - 1) * (DW + GAP)
		local k = hall.wheels[i]
		local got = v.solved[k] == true
		local size = Art.LEFT[k]
		local s = 122 / size.w
		local tile = Ui.new("Frame", { Name = "Item", Position = UDim2.fromOffset(x, 68), Size = UDim2.fromOffset(DW, 122), BackgroundColor3 = WHITE, Parent = c.face }, { Ui.corner(14), Ui.stroke(3, Color3.fromHex(if got then "#5f9a7b" else "#b9b3a2")) })
		if got then
			local art = canvas(tile, 7, 8 + (74 - size.h * s) / 2, size.w, size.h, s)
			Art.evidence(art, k, 0, 0)
		else
			Ui.text({ Text = "?", TextSize = 56, TextColor3 = Color3.fromHex("#b9b3a2"), Position = UDim2.fromOffset(0, 10), Size = UDim2.fromOffset(DW, 70), Parent = tile })
		end
		local says = Ui.text({ Name = "Points", Text = if got and points then Station.says(k, points[k]) elseif got then "Found" else LineZero.CLUES[k].name, Body = true, Weight = "heavy", TextSize = 18, TextColor3 = INK, TextWrapped = true, Position = UDim2.fromOffset(4, 82), Size = UDim2.new(1, -8, 0, 38), Parent = tile })
		says.TextScaled = true
		Ui.new("UITextSizeConstraint", { MaxTextSize = 18, MinTextSize = 6, Parent = says })
		if points then
			local shown: TextLabel
			local function turn(by: number)
				digits[i] = (digits[i] - 1 + by) % 9 + 1
				shown.Text = tostring(digits[i])
				play("tab")
			end
			local bx = x + (DW - 100) / 2
			Puzzle.holdButton(c.face, "▲", bx, 198, 100, 42, function()
				turn(1)
			end)
			local wheel = Ui.new("Frame", { Name = "Wheel", Position = UDim2.fromOffset(bx, 250), Size = UDim2.fromOffset(100, 80), BackgroundColor3 = WHITE, Parent = c.face }, { Ui.corner(14), Ui.stroke(4, Color3.fromHex("#6a5414")), Ui.gradient("#f2dc86", "#a07f22") })
			shown = Ui.text({ Name = "Digit", Text = tostring(digits[i]), TextSize = 56, TextColor3 = Color3.fromHex("#3a2a10"), Size = UDim2.fromScale(1, 1), Parent = wheel })
			Puzzle.holdButton(c.face, "▼", bx, 340, 100, 42, function()
				turn(-1)
			end)
		end
	end
	local idle = "Each has a number on it in this hall."
	local l = Ui.text({ Name = "Status", Text = idle, Body = true, TextSize = 22, TextColor3 = INK, Position = UDim2.fromOffset(20, 398), Size = UDim2.new(1, -40, 0, 30), Parent = c.face })
	if not points then
		-- (Not all four yet: what's still to solve, and where.)
		l.Text = "The gate wants all four things from Line Zero."
		l.Position = UDim2.fromOffset(20, 214)
		local wide = Ui.text({ Name = "Where", Text = "Solve the missing clues at the case board in Velora Square. They stay open, so take your time.", Body = true, TextSize = 22, TextWrapped = true, TextColor3 = INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 254), Size = UDim2.fromOffset(even("Solve the missing clues at the case board in Velora Square. They stay open, so take your time.", 22, W - 120), 64), Parent = c.face })
		wide.Name = "Where"
		Kit.button(c.face, "Got it", 0, H - 72, 190, 50, "green", c.close, 21)
		return c
	end
	local till = 0
	gateOpen = function(result: string)
		if c.closed() then
			return
		end
		if result == "open" then
			play("unlock")
			c.close()
		else
			till = os.clock() + 4
			l.TextColor3 = RED
			play("error")
		end
	end
	c.keep(RunService.Heartbeat:Connect(function()
		if till > 0 then
			local left = math.ceil(till - os.clock())
			if left <= 0 then
				till = 0
				l.Text, l.TextColor3 = idle, INK
			else
				l.Text = `Not right. Try again in {left}s`
			end
		end
	end))
	Kit.button(c.face, "Open it", 0, H - 72, 190, 50, "green", function()
		if till == 0 then
			onTry(table.concat(digits))
		end
	end, 21)
	return c
end

-- ---------------------------------------------------------------------------------------------
-- Clue 3: the phones.

-- The phone they've last answered and when the next one stops (os.clock), for client/LineZero.
Cases.run = nil :: { n: number, till: number }?

local function note(key: number)
	pcall(function()
		Sfx.play("arcade-ding", { speed = 0.7 * 2 ^ (LineZero.KEYS[key].semi / 12), volume = 0.45 })
	end)
end

-- call: what a phone they've just answered plays ({ n, notes, secs }), or nil for the last phone,
-- where the whole tune's played back.
function Cases.phoneCard(ctx: any, call: any?, preset: { number }?)
	local v = Cases.view()
	local tune: { number } = v.tune or {}
	local n = #LineZero.PHONES * LineZero.NOTES
	local W, H = 640, 470
	local c = card(ctx, W, H)
	title(c, LineZero.CLUES[3].name)

	-- The tune's ten notes: a colour once it's played back, a ♪ for one they've heard.
	local heard = if call then call.n * LineZero.NOTES else n
	local SL, GAP = 46, 10
	local x0 = (W - n * SL - (n - 1) * GAP) / 2
	local slots: { { f: Frame, l: TextLabel } } = {}
	for i = 1, n do
		local f = Ui.new("Frame", { Name = `Note{i}`, Position = UDim2.fromOffset(x0 + (i - 1) * (SL + GAP), 76), Size = UDim2.fromOffset(SL, SL), BackgroundColor3 = Color3.fromHex("#e4d6b4"), Parent = c.face }, { Ui.round(), Ui.stroke(3, INK) })
		slots[i] = { f = f, l = Ui.text({ Text = if i <= heard then "♪" else "", TextSize = 28, TextColor3 = INK, Size = UDim2.fromScale(1, 1), Parent = f }) }
	end

	-- The phone: a dark steel plate, five big keys.
	local plate = Ui.new("Frame", { Name = "Phone", Position = UDim2.fromOffset(30, 146), Size = UDim2.fromOffset(W - 60, 150), BackgroundColor3 = WHITE, Parent = c.face }, { Ui.corner(20), Ui.stroke(4, Color3.fromHex("#8e1b1b")), Ui.gradient("#4a5058", "#2a2e34") })
	local KEY, KG = 92, 18
	local kx = (W - 60 - 5 * KEY - 4 * KG) / 2
	local keys: { { b: TextButton, glow: Frame } } = {}
	local press: (number) -> () = function() end
	for i, k in LineZero.KEYS do
		local glow = Ui.new("Frame", { Name = "Glow", Position = UDim2.fromOffset(kx + (i - 1) * (KEY + KG) - 9, 20), Size = UDim2.fromOffset(KEY + 18, KEY + 18), BackgroundColor3 = Color3.fromHex(k.colour):Lerp(WHITE, 0.55), BackgroundTransparency = 1, Parent = plate }, { Ui.round() })
		local b = Ui.new("TextButton", { Name = `Key{i}`, Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(kx + (i - 1) * (KEY + KG), 29), Size = UDim2.fromOffset(KEY, KEY), BackgroundColor3 = Color3.fromHex(k.colour), Parent = plate }, { Ui.round(), Ui.stroke(4, WHITE) })
		Ui.text({ Text = tostring(i), TextSize = 46, TextColor3 = WHITE, Stroke = 2.5, Shadow = 3, Size = UDim2.fromScale(1, 1), Parent = b })
		keys[i] = { b = b, glow = glow }
		b.Activated:Connect(function()
			press(i)
		end)
	end
	-- One key lit and sounded for a moment.
	local function flash(i: number)
		local k = keys[i]
		note(i)
		k.glow.BackgroundTransparency = 0.1
		k.b.BackgroundColor3 = Color3.fromHex(LineZero.KEYS[i].colour):Lerp(WHITE, 0.4)
		task.delay(0.3, function()
			if k.b.Parent then
				k.glow.BackgroundTransparency = 1
				k.b.BackgroundColor3 = Color3.fromHex(LineZero.KEYS[i].colour)
			end
		end)
	end
	-- Plays these notes one after another, then goes on.
	local playing = 0
	local function sing(list: { number }, first: number, after: () -> ())
		playing += 1
		local mine = playing
		task.spawn(function()
			task.wait(0.5)
			for i, k in list do
				if c.closed() or playing ~= mine then
					return
				end
				flash(k)
				local s = slots[first + i - 1]
				Motion.pop(s.f)
				task.wait(0.55)
			end
			if not c.closed() and playing == mine then
				after()
			end
		end)
	end

	if call then
		local line = Ui.text({ Name = "Status", Text = "Listen…", TextSize = 28, TextColor3 = WHITE, Stroke = 2, Shadow = 2, Position = UDim2.fromOffset(20, 312), Size = UDim2.new(1, -40, 0, 40), Parent = c.face })
		-- The five phones, the ones answered lit.
		for i = 1, #LineZero.PHONES do
			local on = i <= call.n
			local d = Ui.new("Frame", { Name = `Phone{i}`, Position = UDim2.fromOffset(W / 2 - 5 * 34 + (i - 1) * 70, 376), Size = UDim2.fromOffset(60, 60), BackgroundColor3 = if on then Color3.fromHex("#37d67a") else Color3.fromHex("#b9bcc2"), Parent = c.face }, { Ui.corner(18), Ui.stroke(3, INK) })
			local t = Ui.text({ Text = "📞", TextSize = 32, Size = UDim2.fromScale(1, 1), Parent = d })
			t.TextTransparency = if on then 0 else 0.55
		end
		sing(call.notes, (call.n - 1) * LineZero.NOTES + 1, function()
			if call.secs then
				every(c, 0.5, function()
					local run = Cases.run
					if run and run.n == call.n then
						line.Text = `The next phone's ringing! {math.max(0, math.ceil(run.till - os.clock()))}s`
					end
				end)
				task.wait(2.5)
				if not c.closed() then
					c.close()
				end
			else
				line.Text = "That's all of it!"
				task.wait(1.4)
				if not c.closed() then
					Cases.phone()
				end
			end
		end)
		return c
	end

	-- Playing it back.
	local played: { number } = table.clone(preset or {})
	local function draw()
		for i, s in slots do
			local k = played[i]
			s.f.BackgroundColor3 = if k then Color3.fromHex(LineZero.KEYS[k].colour) else Color3.fromHex("#e4d6b4")
			s.l.TextColor3 = if k then WHITE else INK
		end
	end
	draw()
	local idle = "Play the whole tune back, all ten notes."
	local say = status(c, "tune", 332, idle)
	press = function(i: number)
		if #played >= n then
			return
		end
		playing += 1 -- (stops a tune that's still playing)
		flash(i)
		if tune[#played + 1] ~= i then
			table.clear(played)
			draw()
			play("error")
			say("Wrong note. Start again from the first.", RED)
			return
		end
		table.insert(played, i)
		draw()
		Motion.pop(slots[#played].f)
		say(idle)
		if #played == n then
			say("That's it!", GREEN)
			send("tune", played)
			-- (Nothing back, or a no: they can play it again.)
			task.delay(4, function()
				if not c.closed() then
					table.clear(played)
					draw()
				end
			end)
		end
	end
	prize(c, W, H)
	Kit.button(c.face, "Hear it again", W / 2 - 28 - 105, H - 72, 210, 50, "garage", function()
		table.clear(played)
		draw()
		say("Listen…")
		sing(tune, 1, function()
			say(idle)
		end)
	end, 21)
	if not preset then
		say("Listen…")
		sing(tune, 1, function()
			say(idle)
		end)
	end
	return c
end

-- ---------------------------------------------------------------------------------------------
-- Clue 4: the levers.

function Cases.trackCard(ctx: any, preset: { boolean }?, still: number?)
	local v = Cases.view()
	local t = v.track
	if not t then
		return nil
	end
	local n = (v.boards or 0) + 1
	local W, H = 860, 574
	local c = card(ctx, W, H)
	title(c, LineZero.CLUES[4].name)
	-- The three boards' lamps, lit as they're done.
	for i = 1, #LineZero.BOARDS do
		Ui.new("Frame", { Name = `Lamp{i}`, Position = UDim2.fromOffset(24 + (i - 1) * 34, 22), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = Color3.fromHex(if i < n then "#37d67a" elseif i == n then "#ffd36b" else "#9aa3a0"), Parent = c.face }, { Ui.round(), Ui.stroke(3, INK) })
	end
	local BW, BH = W - 48, 290
	local frame = Ui.new("Frame", { Name = "Board", Position = UDim2.fromOffset(24, 68), Size = UDim2.fromOffset(BW, BH), BackgroundColor3 = Color3.fromHex("#16241c"), Parent = c.face }, { Ui.corner(8), Ui.stroke(6, Color3.fromHex("#7a5230")) })
	local art = Art.track(frame, BW, BH, t)

	local pulled: { boolean } = table.clone(preset or table.create(t.levers, false))
	local levers: { { slot: Frame, knob: Frame } } = {}
	local running = false
	local function draw()
		art.set(pulled)
		for i, l in levers do
			-- (Up as it was left, down when it's pulled.)
			l.knob.Position = UDim2.fromOffset(5, if pulled[i] then 46 else 5)
			l.slot.BackgroundColor3 = if pulled[i] then Color3.fromHex(LineZero.LEVERS[i].colour):Lerp(INK, 0.45) else Color3.fromHex("#3a4048")
		end
	end
	-- The levers along the bottom left, a big one each.
	local LW, LG = 82, 14
	local y = 384
	for i = 1, t.levers do
		local spec = LineZero.LEVERS[i]
		local slot = Ui.new("TextButton", { Name = `Lever{i}`, Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(28 + (i - 1) * (LW + LG), y), Size = UDim2.fromOffset(LW, 104), BackgroundColor3 = Color3.fromHex("#3a4048"), Parent = c.face }, { Ui.corner(18), Ui.stroke(3, INK) })
		local knob = Ui.new("Frame", { Name = "Knob", Position = UDim2.fromOffset(5, 5), Size = UDim2.fromOffset(LW - 10, 53), BackgroundColor3 = Color3.fromHex(spec.colour), Parent = slot }, { Ui.corner(14), Ui.stroke(3, WHITE) })
		Ui.text({ Text = spec.letter, TextSize = 36, TextColor3 = WHITE, Stroke = 2.5, Shadow = 2, Size = UDim2.fromScale(1, 1), Parent = knob })
		levers[i] = { slot = slot, knob = knob }
		slot.Activated:Connect(function()
			if not running then
				play("tab")
				pulled[i] = not pulled[i]
				art.dark()
				draw()
			end
		end)
	end
	draw()
	local idle = "Get the light to the green lamp."
	local say = status(c, "track", 482, idle)
	-- (Beside the prize, right under the button.)
	local line = c.face:FindFirstChild("Status") :: TextLabel
	line.Position, line.Size = UDim2.new(1, -28 - 420, 1, -64), UDim2.fromOffset(420, 32)
	line.TextXAlignment = Enum.TextXAlignment.Right

	local go: (() -> ())
	go = function()
		if running then
			return
		end
		running = true
		say("Here it goes…")
		local path, home = LineZero.run(t, pulled)
		task.spawn(function()
			local len = #path - 1
			local at, last = 0, -1
			while at < len do
				if c.closed() then
					return
				end
				at = math.min(len, at + task.wait() * 3.4)
				art.light(at, path)
				-- (A soft tick at each switch it runs over.)
				if math.floor(at) > last and at < len then
					last = math.floor(at)
					note(math.min(5, path[last + 1] + 1))
				end
			end
			if home then
				art.home()
				note(5)
				say("It's home!", GREEN)
				send("track", { n, pulled })
				task.delay(4, function()
					running = false
				end)
				return
			end
			art.crash(path)
			play("error")
			say("Crash! The levers fly back.", RED)
			task.wait(1.6)
			if c.closed() then
				return
			end
			art.dark()
			table.clear(pulled)
			for i = 1, t.levers do
				pulled[i] = false
			end
			draw()
			say(idle)
			running = false
		end)
	end
	if still then
		-- (Previews: the light part of its way.)
		local path = LineZero.run(t, pulled)
		art.light(math.min(still, #path - 1), path)
	end
	prize(c, W, H)
	Kit.button(c.face, "Send the light", W / 2 - 28 - 150, y + 20, 300, 64, "green", go, 24)
	local r = remote()
	if r then
		c.keep(r.OnClientEvent:Connect(function(what: any, done: any)
			if what ~= "track" or type(done) ~= "number" then
				return
			end
			-- On to the next board, once it's reached this screen.
			task.spawn(function()
				local by = os.clock() + 3
				while (Cases.view().boards or 0) < done and os.clock() < by do
					task.wait(0.1)
				end
				task.wait(0.9)
				if not c.closed() then
					play("levelUp")
					Cases.track()
				end
			end)
		end))
	end
	return c
end

-- ---------------------------------------------------------------------------------------------
-- What a solved clue left.

function Cases.evidenceCard(ctx: any, k: number)
	local clue = LineZero.CLUES[k]
	local W, H = 600, 440
	local c = card(ctx, W, H)
	title(c, clue.name)
	local art = Ui.new("Frame", { Name = "Evidence", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 74), Size = UDim2.fromOffset(420, 250), BackgroundTransparency = 1, Parent = c.face })
	Art.evidence(art, k, 0, (250 - Art.LEFT[k].h) / 2)
	local says = Ui.text({ Name = "Story", Text = clue.story, Body = true, TextSize = 22, TextWrapped = true, TextColor3 = INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 336), Size = UDim2.fromOffset(even(clue.story, 22, W - 80), 54), Parent = c.face })
	says.TextScaled = true
	Ui.new("UITextSizeConstraint", { MaxTextSize = 22, MinTextSize = 6, Parent = says })
	local n = Cases.solves(k)
	local hall = Cases.view().hall
	if hall and hall.points then
		-- (Station 13's open: what this points at in its ticket hall.)
		Ui.text({ Name = "Points", Text = `At Station 13: {Station.says(k, hall.points[k])}`, Body = true, Weight = "heavy", TextSize = 21, TextColor3 = GREEN, Position = UDim2.fromOffset(20, 396), Size = UDim2.new(1, -40, 0, 28), Parent = c.face })
	elseif n > 0 then
		Ui.text({ Name = "Solves", Text = if n == 1 then "Solved by 1 player" else `Solved by {Ui.commas(n)} players`, Body = true, TextSize = 21, TextColor3 = GREEN, Position = UDim2.fromOffset(20, 396), Size = UDim2.new(1, -40, 0, 28), Parent = c.face })
	end
	return c
end

-- The prize card for solving clue k.
function Cases.prize(ctx: any, k: number, done: () -> ())
	local clue = LineZero.CLUES[k]
	local tiles: { any } = { { pic = "coin", value = LineZero.PAY.coins }, { pic = "bucks", value = LineZero.PAY.gems } }
	-- (The last of the four, in time: the title too.)
	local v, all = Cases.view(), not LineZero.opened(Cases.now())
	for i = 1, #LineZero.CLUES do
		all = all and (i == k or v.solved[i] == true)
	end
	if all then
		table.insert(tiles, { pic = "title", words = LineZero.FIRST_TITLE, weight = 1.8 })
	end
	return Jackpot.show(ctx, {
		head = "Clue solved!",
		banner = Jackpot.BANNER.gold,
		hero = {
			name = clue.evidence,
			draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
				local aw, ah = Art.LEFT[k].w, Art.LEFT[k].h
				local s = math.min(w / aw, h / ah) * 0.94
				local art = canvas(box, (w - aw * s) / 2, (h - ah * s) / 2, aw, ah, s)
				Art.evidence(art, k, 0, 0)
				return nil
			end,
		},
		tiles = tiles,
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

-- The city's power was full when the station opened: a potion for everyone who'd solved a clue.
function Cases.bonusPrize(ctx: any, done: () -> ())
	return Jackpot.show(ctx, {
		head = "City at full power!",
		banner = Jackpot.BANNER.gold,
		hero = {
			name = "Super Lucky Potion",
			draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
				RewardPic.draw(`potion:{LineZero.POWER.potion}`, "⚗️", box, math.min(w, h) * 0.9, UDim2.fromScale(0.5, 0.5), 5)
				return nil
			end,
		},
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

-- Station 13 itself: when it opens (or how to get there), and everything at the end of the line.
function Cases.stationCard(ctx: any)
	local W, H = 700, 496
	local c = card(ctx, W, H)
	title(c, "Station 13")
	local when = Ui.text({ Name = "When", Text = "", Body = true, Weight = "heavy", TextSize = 24, TextColor3 = GREEN, Position = UDim2.fromOffset(20, 60), Size = UDim2.new(1, -40, 0, 36), Parent = c.face })
	every(c, 1, function()
		local now = Cases.now()
		when.Text = if LineZero.opened(now) then "Open now! Ride there on any subway" else `Opens in {LineZero.wait(LineZero.OPENING - now)}`
	end)
	local prizes: any = nil
	for _, q in (require(Shared:WaitForChild("SideQuests")) :: any).LIST do
		if q.id == Station.QUEST then
			prizes = q.prize
		end
	end
	local function panel(x: number, w: number, name: string, a: string, b: string): Frame
		local f = Ui.new("Frame", { Name = name, Position = UDim2.fromOffset(x, 106), Size = UDim2.fromOffset(w, 220), BackgroundColor3 = WHITE, ClipsDescendants = true, Parent = c.face }, { Ui.corner(18), Ui.stroke(3, Color3.fromHex(b)), Ui.gradient(a, b) })
		Ui.text({ Text = name, TextSize = 26, TextColor3 = WHITE, Stroke = 2, Shadow = 2, Position = UDim2.new(0, 8, 1, -46), Size = UDim2.new(1, -16, 0, 38), ZIndex = 4, Parent = f })
		return f
	end
	local def = data.carDef(prizes.car)
	local left = panel(28, 392, "Express Zero", "#6fae93", "#1f4a36")
	pcall(function()
		local Thumb = require(Client.Thumb) :: any
		local vp = Thumb.car(prizes.car, UDim2.new(1, -20, 0, 164), { color = def and def.colors and def.colors[1] or "#b0b7bd" }, nil, nil, nil, nil, nil, nil, function(m: Model)
			-- (As big as fits, in the middle of its panel.)
			local now = m:FindFirstAncestorOfClass("ViewportFrame")
			if now then
				Thumb.pose(now, m, { yaw = 30, pitch = 14, aspect = 372 / 164, fill = 0.94, middle = true })
			end
		end)
		vp.Position = UDim2.fromOffset(10, 6)
		vp.Parent = left
	end)
	local right = panel(436, 236, "Night Signal", "#5b6fb8", "#1c2348")
	pcall(function()
		local _, spin = (require(script.Parent.SecretPrize) :: any).orb(right, prizes.aura, 116, UDim2.new(0.5, 0, 0, 90))
		if spin then
			c.keep(spin)
		end
	end)
	row(c.face, 340, 28, 30, {
		{ pic = "coin", emoji = "🪙", words = Ui.commas(prizes.coins) },
		{ pic = "bucks", emoji = "💎", words = Ui.commas(prizes.gems) },
		{ pic = "title", emoji = "🚇", words = Station.TITLE },
	}, nil, W / 2)
	local early = not LineZero.opened(Cases.now())
	Ui.text({
		Name = "How",
		Text = if early then `Solve all four clues before it opens for the title {LineZero.FIRST_TITLE}` else "All four things from the clues open its gate",
		Body = true,
		TextSize = 21,
		TextWrapped = true,
		TextColor3 = INK,
		Position = UDim2.fromOffset(28, 384),
		Size = UDim2.new(1, -56, 0, 32),
		Parent = c.face,
	})
	Kit.button(c.face, if early then "Got it" else "Show me", 0, H - 68, 190, 50, "green", function()
		c.close()
		if not early then
			Cases.wayToStation(ctx)
		end
	end, 21)
	return c
end

-- ---------------------------------------------------------------------------------------------
-- The way there.

local function cityFound(): boolean
	local raw = player:GetAttribute("FoundPlaces")
	if type(raw) ~= "string" then
		return false
	end
	local ok, list = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	return ok and type(list) == "table" and table.find(list, "meridian") ~= nil
end

-- The GPS line along Velora's streets to (x, z).
local function gps(x: number, z: number, name: string, ringOnly: boolean?)
	pcall(function()
		local CityGps = require(Client.CityGps) :: any
		local stop = (require(Client.Story) :: any).kerbStop(x, z, name)
		CityGps.setWay({
			id = "linezero",
			name = name,
			icon = "🔍",
			kind = "story",
			ringOnly = ringOnly,
			x = stop.cx,
			y = stop.cy,
			z = stop.cz,
			way = function(px: number, pz: number): { { number } }
				return Jobs.way(px, pz, stop)
			end,
			near = function(at: Vector3): boolean
				return Jobs.cityAt(at.X, at.Z) ~= nil
			end,
		})
	end)
end

function Cases.go(ctx: any)
	local at = rootPos()
	local inCity = at ~= nil and Jobs.cityAt(at.X, at.Z) == "meridian"
	if not inCity and cityFound() then
		(require(script.Parent.Warp) :: any).go("place:meridian", "Velora City")
	elseif not inCity and ctx.toast then
		ctx.toast("🔍 Drive the highway to Velora City, then follow the violet line")
	end
	local b = LineZero.places().board
	gps(b.x, b.z, "Case Board")
end

-- The way to phone n.
function Cases.wayToPhone(n: number)
	local p = LineZero.places().phones[n]
	-- (From the second on, the phone's own light and seconds stand over it.)
	gps(p.x, p.z, "Payphone", n > 1)
end
-- And no more of it.
function Cases.noWay()
	pcall(function()
		local CityGps = require(Client.CityGps) :: any
		local way = CityGps.target()
		if way and way.id == "linezero" then
			CityGps.setWay(nil)
		end
	end)
end

-- The nearest way in to the subway, for Station 13.
function Cases.wayToStation(ctx: any)
	local at = rootPos() or Vector3.zero
	if Jobs.cityAt(at.X, at.Z) ~= "meridian" then
		if cityFound() then
			(require(script.Parent.Warp) :: any).go("place:meridian", "Velora City")
			at = Vector3.new(LineZero.places().board.x, 0, LineZero.places().board.z)
		elseif ctx.toast then
			ctx.toast("🚇 Drive the highway to Velora City, then ride any subway")
			return
		end
	end
	local best: any, bd = nil, math.huge
	for _, st in Metro.stations() do
		local d = (st.x - at.X) ^ 2 + (st.z - at.Z) ^ 2
		if d < bd then
			best, bd = st, d
		end
	end
	if best then
		gps(best.x, best.z, `{best.name} station`)
		if ctx.toast then
			ctx.toast(`🚇 Ride the subway at {best.name} to Ashgate`)
		end
	end
end

-- The nearest station whose map they haven't read.
function Cases.wayToMap(ctx: any)
	local v, at = Cases.view(), rootPos() or Vector3.zero
	local best: any, bd = nil, math.huge
	for k, st in Metro.stations() do
		if ((v.letters or {})[k] or "") == "" then
			local d = (st.x - at.X) ^ 2 + (st.z - at.Z) ^ 2
			if d < bd then
				best, bd = st, d
			end
		end
	end
	if best then
		gps(best.x, best.z, `{best.name} station`)
		if ctx.toast then
			ctx.toast(`🚇 Follow the violet line to {best.name} station, or ride the subway`)
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- The NEW CLUE card, in the top-centre stack ("CaseCard", client/RacewayHud.layout).

Cases.CARD_W, Cases.CARD_H = 440, 92
Cases.SHOW_FOR = 12
Cases.FIRST_AFTER = 60 -- seconds into a session before it

local shownCard: Frame? = nil
local function closeCard()
	if shownCard then
		local s = shownCard
		shownCard = nil
		s.Name = "CaseCardOut"
		Motion.out(s)
		RacewayHud.layout()
	end
end

-- k past the last clue: Station 13's own, once it's open.
function Cases.newClue(root: Instance, ctx: any, k: number): Frame
	local opening = k > #LineZero.CLUES
	if shownCard then
		shownCard:Destroy()
		shownCard = nil
	end
	local W, H = Cases.CARD_W, Cases.CARD_H
	local shadow, face = Ui.shadowed({ Name = "CaseCard", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(W, H), Parent = root }, { radius = 18, stroke = 2.5, drop = 4, colors = "navy" })
	-- (The clue's own photo.)
	local ph = H - 24
	local pic = Ui.new("Frame", { Name = "Photo", Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(ph + 14, ph), BackgroundColor3 = Color3.fromHex("#f6f3ea"), ZIndex = 21, Parent = face }, { Ui.corner(6) })
	local inner = Ui.new("Frame", { Position = UDim2.fromOffset(5, 5), Size = UDim2.fromOffset(ph + 4, ph - 10), BackgroundTransparency = 1, ZIndex = 22, Parent = pic })
	if opening then
		inner.ClipsDescendants = true
		Art.arch(inner, ph + 4, ph - 10)
	else
		Art.photo(inner, k, ph + 4, ph - 10)
	end
	local x = ph + 40
	Ui.text({ Text = if opening then "STATION 13" else "NEW CLUE", TextSize = 26, TextColor3 = Color3.fromHex("#ffe36b"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 10), Size = UDim2.new(1, -x - 120, 0, 32), Stroke = 2, Shadow = 3, ZIndex = 21, Parent = face })
	local name = Ui.text({ Text = if opening then "Is now open!" else LineZero.CLUES[k].name, TextSize = 21, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 48), Size = UDim2.new(1, -x - 120, 0, 28), Stroke = 2, Shadow = 2, ZIndex = 21, Parent = face })
	Ui.new("UITextSizeConstraint", { MaxTextSize = 21, MinTextSize = 6, Parent = name })
	Ui.buy({ Name = "Go", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(96, 44), ZIndex = 22, Parent = face }, "GO", "green", function()
		closeCard()
		play("click")
		if opening then
			Cases.wayToStation(ctx)
		else
			Cases.go(ctx)
		end
	end, 22)
	shownCard = shadow
	RacewayHud.layout()
	Motion.pop(shadow)
	pcall(Sfx.notify)
	Juice.sparkles(face, { count = 8 })
	task.delay(Cases.SHOW_FOR, function()
		if shownCard == shadow then
			closeCard()
		end
	end)
	return shadow
end

-- ---------------------------------------------------------------------------------------------
-- Opened by client/LineZero's prompts and by each other.

local function opened(name: string): (...any) -> ()
	return function(...: any)
		if saved then
			(Cases :: any)[name](saved, ...)
		end
	end
end
Cases.board = opened("boardCard")
Cases.map = opened("mapCard")
Cases.word = opened("wordCard")
Cases.photo = opened("photoCard")
Cases.hatch = opened("hatchCard")
Cases.gate = opened("gateCard")
Cases.phone = opened("phoneCard")
Cases.track = opened("trackCard")
Cases.evidence = opened("evidenceCard")
Cases.station = opened("stationCard")
function Cases.isOpen(): boolean
	return open ~= nil
end

-- A word from the world (a hatch that won't open yet).
function Cases.say(text: string)
	if saved and saved.toast then
		saved.toast(text)
	end
end

-- They pick up phone n.
function Cases.answer(n: number)
	send("call", n)
end

function Cases.start(ctx: any)
	saved = ctx
	local root = ctx.gui and ctx.gui:FindFirstChild("Root") or ctx.gui
	local began = os.clock()
	task.spawn(function()
		local r = ReplicatedStorage:WaitForChild("LineZero", 60) :: RemoteEvent?
		if not r then
			return
		end
		r.OnClientEvent:Connect(function(what: any, k: any, why: any)
			if what == "call" and type(k) == "table" then
				-- A phone's picked up: its notes, and the next one starts ringing.
				Cases.run = if k.secs then { n = k.n, till = os.clock() + k.secs } else nil
				Cases.phone(k)
				if k.secs then
					Cases.wayToPhone(k.n + 1)
				else
					Cases.noWay()
				end
				return
			elseif what == "no" and k == "call" then
				if why == "late" or why == "quiet" then
					Cases.run = nil
				end
				Cases.say(if why == "day" then "🌙 Silent. It only rings after dark." elseif why == "late" or why == "quiet" then "📞 It just stopped ringing. Back to the first phone!" else "📞 Try again in a moment.")
				return
			end
			if what == "bonus" then
				Kit.push(ctx, "lineZero:bonus", 6, function(done)
					Juice.celebrate(2)
					Cases.bonusPrize(ctx, done)
				end)
				return
			end
			if what == "solved" and LineZero.CLUES[k] then
				if open then
					open.close()
				end
				Kit.push(ctx, `lineZero:{k}`, 6, function(done)
					Juice.celebrate(2)
					Cases.prize(ctx, k, done)
				end)
			end
		end)
	end)
	-- The NEW CLUE card: once for each clue, for the newest still to solve.
	task.spawn(function()
		local tried: { [number]: boolean } = {}
		while true do
			task.wait(4)
			-- (Never inside a secret place, Station 13 itself above all.)
			if os.clock() - began < Cases.FIRST_AFTER or shownCard or open or (require(script.Parent.Parent.Exploring) :: any).active() then
				continue
			end
			local ok, err = pcall(function()
				local s = store.useGame.getState()
				if s.level == nil or (s.tutorial or 99) < 99 or s.visiting then
					return
				end
				local v = Cases.view()
				local k = if LineZero.opened(Cases.now()) then #LineZero.CLUES + 1 else v.live
				if k < 1 or v.seen >= k or v.solved[k] or tried[k] then
					return
				end
				if player:GetAttribute("NeedsPlot") == true or RaceLock.active() or Picking.active() or Kit.menuOpen(ctx) or Kit.showing() then
					return
				end
				if (require(script.Parent.Tips) :: any).current() ~= nil then
					return
				end
				tried[k] = true
				Notices.card("linezero", function()
					send("seen", k)
					return Cases.newClue(root, ctx, k)
				end, { rank = 2 })
			end)
			if not ok then
				warn("Line Zero card:", err)
			end
		end
	end)
end

return Cases
