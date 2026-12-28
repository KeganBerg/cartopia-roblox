--!strict
-- Grimsworth Manor's puzzle cards (shared/MansionPuzzles has the rules, server/Mansion checks every
-- answer; client/Mansion opens these from its prompts): the foyer clock, dinner for six, the
-- sundial's seeds, the wine rack's dials, the pipe organ, the torn photograph, the talking board,
-- and the pages and notes found about the house. Each card asks the "Mansion" remote and shows
-- what it answers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared:WaitForChild("MansionPuzzles")) :: any
local Rooms = require(Shared:WaitForChild("MansionRooms")) :: any

local Ui = require(script.Parent.Parent.Ui) :: any
local Kit = require(script.Parent.Kit) :: any
local Puzzle = require(script.Parent.StarCircle) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local Popup = {}

local GREEN = Color3.fromHex("#2e7d32")
local RED = Color3.fromHex("#c62828")
local BRASS = Color3.fromHex("#c9a227")
local WOOD = Color3.fromHex("#5a3a22")
local DARKWOOD = Color3.fromHex("#3a2416")
local PAPER = Color3.fromHex("#efe3c4")
local SEPIA = Color3.fromHex("#4a3626")
local SERIF = Font.fromEnum(Enum.Font.Fondamento)

local NOTE_SEMI = { C = 0, D = 2, E = 4, F = 5, G = 7, A = 9, B = 11, C2 = 12 }

local saved: any = nil
local showing = false

local function play(name: string)
	pcall(function()
		(Sfx :: any)[name]()
	end)
end
local function note(n: string)
	pcall(function()
		Sfx.play("arcade-ding", { speed = 0.7 * 2 ^ ((NOTE_SEMI[n] or 0) / 12), volume = 0.45 })
	end)
end

-- A card: (face, line (the status words), close, on (hook a remote answer)). remote nil = preview.
type Card = {
	face: Frame,
	line: TextLabel,
	close: () -> (),
	on: (fn: (action: string, a: any, result: string, extra: any) -> ()) -> (),
	closed: () -> boolean,
}
local function card(ctx: any, remote: RemoteEvent?, w: number, h: number, title: string, sub: string?, done: (() -> ())?): Card
	local overlay, face = Puzzle.card(ctx, w, h)
	Kit.title(face, title, 16, 28)
	if sub then
		Ui.text({ Text = sub, Body = true, TextSize = 19, TextColor3 = Puzzle.INK, TextWrapped = true, Position = UDim2.fromOffset(20, 54), Size = UDim2.new(1, -40, 0, 24), Parent = face })
	end
	local line = Ui.text({ Name = "Status", Text = " ", Body = true, TextSize = 19, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(20, h - 100), Size = UDim2.new(1, -40, 0, 26), Parent = face })
	local isClosed = false
	local conns: { RBXScriptConnection } = {}
	local c: Card
	local function close()
		if isClosed then
			return
		end
		isClosed = true
		for _, k in conns do
			k:Disconnect()
		end
		Kit.dismiss(overlay)
		showing = false
		if done then
			done()
		end
	end
	-- (Walk away from it and the card puts itself away: it stayed up outside the house in the
	-- Studio walk, 2026-12-25.)
	local function rootPos(): Vector3?
		local ch = Players.LocalPlayer and Players.LocalPlayer.Character
		local r = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
		return if r then r.Position else nil
	end
	local from = rootPos()
	if from then
		table.insert(conns, game:GetService("RunService").Heartbeat:Connect(function()
			local now = rootPos()
			if now and (now - (from :: Vector3)).Magnitude > 18 then
				close()
			end
		end))
	end
	c = {
		face = face,
		line = line,
		close = close,
		on = function(fn)
			if remote then
				table.insert(conns, remote.OnClientEvent:Connect(fn))
			end
		end,
		closed = function()
			return isClosed
		end,
	}
	return c
end
local function say(c: Card, text: string, colour: Color3?)
	c.line.Text = text
	c.line.TextColor3 = colour or Puzzle.INK
end

-- A round wooden button with a word or symbol on it.
local function knob(parent: Instance, text: string, x: number, y: number, w: number, h: number, go: () -> (), colour: Color3?, size: number?): TextButton
	local b = Ui.new("TextButton", {
		Text = "",
		AutoButtonColor = true,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = colour or WOOD,
		Parent = parent,
	}, {
		Ui.round(),
		Ui.stroke(3, DARKWOOD),
		Ui.gradient("#ffffff", "#b8b0a8"),
	}) :: TextButton
	Ui.text({ Name = "Label", Text = text, TextSize = size or 24, TextColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1), Parent = b })
	b.Activated:Connect(function()
		play("click")
		go()
	end)
	return b
end
local function label(b: Instance): TextLabel
	return (b :: any).Label
end

-- (Popups/Sandglass' cards are made of these too.)
Popup._card, Popup._say, Popup._knob = card, say, knob

local function open(): any
	if not saved or showing then
		return nil
	end
	showing = true
	return saved
end

-- ---- The foyer clock ---------------------------------------------------------------------------

function Popup.clockCard(ctx: any, remote: RemoteEvent?)
	local W, H = 540, 440
	local c = card(ctx, remote, W, H, "The Grandfather Clock", "Set it to the hour the family sat.")
	local h, m = 12, 0
	-- The dial: brass ring, paper face, twelve marks, two hands.
	local D = 190
	local dial = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 90), Size = UDim2.fromOffset(D, D), BackgroundColor3 = PAPER, Parent = c.face }, {
		Ui.round(),
		Ui.stroke(6, BRASS),
		Ui.gradient("#fbf4e0", "#dccba2"),
	})
	for k = 1, 12 do
		local a = math.rad(k * 30)
		local r = D / 2 - 20
		Ui.text({
			Text = tostring(k),
			FontFace = SERIF,
			TextSize = 20,
			TextColor3 = SEPIA,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(D / 2 + math.sin(a) * r, D / 2 - math.cos(a) * r),
			Size = UDim2.fromOffset(28, 24),
			Parent = dial,
		})
	end
	local function hand(len: number, width: number): Frame
		-- (A frame twice the hand's length, centred on the dial: only its top half is drawn.)
		local pivot = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(width, len * 2), BackgroundTransparency = 1, Parent = dial })
		Ui.new("Frame", { Size = UDim2.new(1, 0, 0.5, 0), BackgroundColor3 = SEPIA, BorderSizePixel = 0, Parent = pivot }, { Ui.corner(width) })
		return pivot
	end
	local hourHand = hand(48, 7)
	local minHand = hand(70, 4)
	Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = BRASS, Parent = dial }, { Ui.round() })
	local readout = Ui.text({ Text = "", TextSize = 30, TextColor3 = Puzzle.INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 290), Size = UDim2.fromOffset(140, 34), Parent = c.face })
	local function draw()
		hourHand.Rotation = (h % 12) * 30 + m * 0.5
		minHand.Rotation = m * 6
		readout.Text = string.format("%d:%02d", h, m)
	end
	-- Hours on the left, minutes on the right.
	local y = 120
	Ui.text({ Text = "Hour", Body = true, TextSize = 18, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(28, y - 28), Size = UDim2.fromOffset(110, 22), Parent = c.face })
	knob(c.face, "▲", 48, y, 70, 54, function()
		h = h % 12 + 1
		draw()
	end)
	knob(c.face, "▼", 48, y + 66, 70, 54, function()
		h = (h + 10) % 12 + 1
		draw()
	end)
	Ui.text({ Text = "Minute", Body = true, TextSize = 18, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(W - 138, y - 28), Size = UDim2.fromOffset(110, 22), Parent = c.face })
	knob(c.face, "▲", W - 118, y, 70, 54, function()
		m = (m + 5) % 60
		draw()
	end)
	knob(c.face, "▼", W - 118, y + 66, 70, 54, function()
		m = (m + 55) % 60
		draw()
	end)
	c.on(function(action, _a, result)
		if action ~= "clock" then
			return
		end
		if result == "right" then
			say(c, "Bong... bong... The library doors swing open!", GREEN)
			play("unlock")
			task.delay(1.8, c.close)
		elseif result == "wrong" then
			say(c, "Clunk. The hands spin back. Not that hour.", RED)
			play("error")
		end
	end)
	Kit.buttons(c.face, H - 62, {
		{ text = "Close", kind = "grey", go = c.close },
		{
			text = "Set",
			kind = "green",
			go = function()
				if remote then
					remote:FireServer("clock", h, m)
				end
			end,
		},
	})
	draw()
end

-- ---- Dinner for six ------------------------------------------------------------------------------

function Popup.seatingCard(ctx: any, remote: RemoteEvent?, preset: { [string]: string }?)
	local W, H = 580, 480
	local c = card(ctx, remote, W, H, "Dinner for Six", "Tap a chair to change who sits there.")
	local seating: { [string]: string } = {}
	for i, s in P.SEATS do
		seating[s] = if preset then preset[s] else P.GUESTS[i]
	end
	-- The table, long and dark, its candles; head at the hearth end (left), foot at the right.
	local TW, TH = 260, 96
	local tx, ty = (W - TW) / 2, 186
	local tableTop = Ui.new("Frame", { Position = UDim2.fromOffset(tx, ty), Size = UDim2.fromOffset(TW, TH), BackgroundColor3 = WOOD, Parent = c.face }, {
		Ui.corner(16),
		Ui.stroke(4, DARKWOOD),
		Ui.gradient("#7a5232", "#4a2e1a"),
	})
	Ui.new("Frame", { Position = UDim2.fromOffset(16, TH / 2 - 10), Size = UDim2.fromOffset(TW - 32, 20), BackgroundColor3 = PAPER, BackgroundTransparency = 0.15, Parent = tableTop }, { Ui.corner(6) })
	-- Three candlesticks down the middle (drawn: brass foot, wax, a soft flame).
	for k = 1, 3 do
		local x = TW * k / 4
		local stick = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x, TH / 2 + 2), Size = UDim2.fromOffset(18, 6), BackgroundColor3 = BRASS, Parent = tableTop }, { Ui.round() })
		local wax = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(9, 2), Size = UDim2.fromOffset(7, 22), BackgroundColor3 = PAPER, Parent = stick }, { Ui.corner(2) })
		Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(3.5, -2), Size = UDim2.fromOffset(8, 12), BackgroundColor3 = Color3.fromHex("#ffc861"), Parent = wax }, { Ui.round(), Ui.gradient("#fff2b8", "#ff9a3a") })
	end
	local CW, CH = 112, 60
	local places = {
		head = { tx - CW - 10, ty + TH / 2 - CH / 2 },
		foot = { tx + TW + 10, ty + TH / 2 - CH / 2 },
		n1 = { tx + TW * 0.27 - CW / 2, ty - CH - 10 },
		n2 = { tx + TW * 0.73 - CW / 2, ty - CH - 10 },
		s1 = { tx + TW * 0.27 - CW / 2, ty + TH + 10 },
		s2 = { tx + TW * 0.73 - CW / 2, ty + TH + 10 },
	}
	Ui.text({ Text = "North (windows)", Body = true, TextSize = 15, TextColor3 = Puzzle.INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, ty - CH - 34), Size = UDim2.fromOffset(200, 20), Parent = c.face })
	Ui.text({ Text = "Hearth", Body = true, TextSize = 15, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(places.head[1], places.head[2] - 22), Size = UDim2.fromOffset(CW, 20), Parent = c.face })
	local buttons: { [string]: TextButton } = {}
	local function draw()
		for s, b in buttons do
			local g = seating[s]
			label(b).Text = `{P.GUEST_ICONS[g] or ""} {P.GUEST_NAMES[g] or ""}`
		end
	end
	for _, s in P.SEATS do
		local pl = places[s]
		local b = knob(c.face, "", pl[1], pl[2], CW, CH, function()
			-- (Swap with whoever has the next guest: everyone always has one chair.)
			local i = table.find(P.GUESTS, seating[s]) or 1
			local nextG = P.GUESTS[i % #P.GUESTS + 1]
			for o, g in seating do
				if g == nextG then
					seating[o] = seating[s]
				end
			end
			seating[s] = nextG
			draw()
		end, Color3.fromHex("#7a4a2a"), 17)
		local l = label(b)
		l.TextWrapped = true
		l.TextScaled = true
		Ui.new("UITextSizeConstraint", { MaxTextSize = 14, MinTextSize = 11, Parent = l })
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 13), PaddingRight = UDim.new(0, 13), Parent = l })
		buttons[s] = b
	end
	c.on(function(action, _a, result)
		if action ~= "seat" then
			return
		end
		if result == "right" then
			say(c, "The candles flare... six ghosts take their seats!", GREEN)
			play("unlock")
			task.delay(1.8, c.close)
		elseif result == "wrong" then
			say(c, "A chair scrapes back. Someone's unhappy. Read the cards.", RED)
			play("error")
		end
	end)
	Kit.buttons(c.face, H - 62, {
		{ text = "Close", kind = "grey", go = c.close },
		{
			text = "Seat them",
			kind = "green",
			go = function()
				local parts = {}
				for _, s in P.SEATS do
					table.insert(parts, `{s}={seating[s]}`)
				end
				if remote then
					remote:FireServer("seat", table.concat(parts, ";"))
				end
			end,
		},
	})
	draw()
end

-- ---- The sundial ---------------------------------------------------------------------------------

function Popup.sundialCard(ctx: any, remote: RemoteEvent?, state: any?)
	local W, H = 540, 480
	local c = card(ctx, remote, W, H, "The Sundial", "Pick a seed, then the cup to plant it in.")
	local player = Players.LocalPlayer
	local function now(): any
		return state or P.decodeAttr(player:GetAttribute("Mansion") :: string?)
	end
	local chosen: string? = nil
	-- The dial: a stone disc, its gnomon pointing north, four cups at the compass points.
	local D = 210
	local cx, cy = W / 2, 92 + D / 2
	local stone = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(D, D), BackgroundColor3 = Color3.fromHex("#b8b0a0"), Parent = c.face }, {
		Ui.round(),
		Ui.stroke(4, Color3.fromHex("#6e665a")),
		Ui.gradient("#d8d0c0", "#9a9284"),
	})
	-- (Hour lines carved round it, the gnomon's shadow-blade to the north.)
	for k = 0, 11 do
		local a = math.rad(k * 30)
		Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(D / 2 + math.sin(a) * (D / 2 - 12), D / 2 - math.cos(a) * (D / 2 - 12)), Size = UDim2.fromOffset(3, 12), Rotation = k * 30, BackgroundColor3 = Color3.fromHex("#6e665a"), BorderSizePixel = 0, Parent = stone })
	end
	Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(D / 2, D / 2 + 4), Size = UDim2.fromOffset(10, D / 2 - 46), BackgroundColor3 = BRASS, Parent = stone }, { Ui.corner(4), Ui.gradient("#f0d878", "#8a6a1a") })
	local cups: { [string]: TextButton } = {}
	local CUP = 66
	local offs = { north = { 0, -1 }, east = { 1, 0 }, south = { 0, 1 }, west = { -1, 0 } }
	local LETTER = { north = "N", east = "E", south = "S", west = "W" }
	local tray = Ui.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, cy + D / 2 + 14), Size = UDim2.new(1, 0, 0, 70), Parent = c.face })
	local draw: () -> ()
	for _, d in P.DIRS do
		local o = offs[d]
		local r = D / 2 - CUP / 2 - 4
		local b = knob(stone, LETTER[d], D / 2 + o[1] * r - CUP / 2, D / 2 + o[2] * r - CUP / 2, CUP, CUP, function()
			local s = now()
			if s.planted[d] then
				return
			end
			if not chosen then
				say(c, "Pick a seed first (from below).", RED)
				return
			end
			if remote then
				remote:FireServer("plant", d, chosen)
			end
			chosen = nil
			draw()
		end, Color3.fromHex("#4a3a2a"), 22)
		cups[d] = b
	end
	draw = function()
		local s = now()
		for d, b in cups do
			local col = s.planted[d]
			b.BackgroundColor3 = if col then Color3.fromHex(P.SEED_COLOURS[col]) else Color3.fromHex("#4a3a2a")
			label(b).Text = if col then "🌱" else LETTER[d]
		end
		for _, k in tray:GetChildren() do
			k:Destroy()
		end
		local list = {}
		for _, col in P.SEEDS do
			if s.seeds[col] then
				table.insert(list, col)
			end
		end
		if #list == 0 then
			local planted = 0
			for _ in s.planted do
				planted += 1
			end
			if planted < 4 then
				say(c, "Your pockets are empty. The seeds are by the snapping plants.")
			end
		end
		local SW, SG = 118, 12
		local x0 = (W - (SW * #list + SG * math.max(0, #list - 1))) / 2
		for i, col in list do
			local b = knob(tray, "", x0 + (i - 1) * (SW + SG), 0, SW, 60, function()
				chosen = col
				draw()
			end, Color3.fromHex(P.SEED_COLOURS[col]), 17)
			label(b).Text = P.SEED_NAMES[col]
			label(b).TextColor3 = if col == "white" or col == "gold" then SEPIA else Color3.new(1, 1, 1)
			local st = b:FindFirstChildOfClass("UIStroke")
			if st and chosen == col then
				st.Color = BRASS
				st.Thickness = 5
			end
		end
	end
	c.on(function(action, _a, result)
		if action ~= "plant" then
			return
		end
		if result == "planted" then
			say(c, "It takes root. A green shoot stirs.")
			play("sparkle")
		elseif result == "wrong" then
			say(c, "The soil spits it out, and the rest pop back into your hands!", RED)
			play("error")
		elseif result == "done" then
			say(c, "All four bloom at once... the kitchen door clicks open!", GREEN)
			play("unlock")
			task.delay(1.8, c.close)
		end
		task.defer(draw)
	end)
	local watch = player:GetAttributeChangedSignal("Mansion"):Connect(function()
		if not c.closed() then
			draw()
		end
	end)
	Kit.buttons(c.face, H - 62, {
		{
			text = "Close",
			kind = "grey",
			go = function()
				watch:Disconnect()
				c.close()
			end,
		},
	})
	draw()
end

-- ---- The wine rack's dials ---------------------------------------------------------------------

function Popup.codeCard(ctx: any, remote: RemoteEvent?)
	local W, H = 500, 420
	local c = card(ctx, remote, W, H, "The Wine Rack", "Three brass dials under a little lock.")
	local digits = { 0, 0, 0 }
	local shown: { TextLabel } = {}
	local DW, G = 90, 26
	local x0 = (W - (DW * 3 + G * 2)) / 2
	for i = 1, 3 do
		local x = x0 + (i - 1) * (DW + G)
		knob(c.face, "▲", x, 92, DW, 46, function()
			digits[i] = (digits[i] + 1) % 10
			shown[i].Text = tostring(digits[i])
		end)
		local wheel = Ui.new("Frame", { Position = UDim2.fromOffset(x, 146), Size = UDim2.fromOffset(DW, 86), BackgroundColor3 = BRASS, Parent = c.face }, {
			Ui.corner(12),
			Ui.stroke(4, Color3.fromHex("#6a5414")),
			Ui.gradient("#f0d878", "#8a6a1a"),
		})
		shown[i] = Ui.text({ Text = "0", FontFace = SERIF, TextSize = 56, TextColor3 = SEPIA, Size = UDim2.fromScale(1, 1), Parent = wheel })
		knob(c.face, "▼", x, 240, DW, 46, function()
			digits[i] = (digits[i] + 9) % 10
			shown[i].Text = tostring(digits[i])
		end)
	end
	c.on(function(action, _a, result)
		if action ~= "code" then
			return
		end
		if result == "right" then
			say(c, "Click. The whole rack swings back on hinges!", GREEN)
			play("unlock")
			task.delay(1.8, c.close)
		elseif result == "wrong" then
			say(c, "The lock won't give. Somewhere, a bottle clinks...", RED)
			play("error")
		end
	end)
	Kit.buttons(c.face, H - 62, {
		{ text = "Close", kind = "grey", go = c.close },
		{
			text = "Turn",
			kind = "green",
			go = function()
				if remote then
					remote:FireServer("code", `{digits[1]}{digits[2]}{digits[3]}`)
				end
			end,
		},
	})
end

-- ---- The pipe organ ------------------------------------------------------------------------------

function Popup.organCard(ctx: any, remote: RemoteEvent?, tune: { string })
	local W, H = 600, 470
	local c = card(ctx, remote, W, H, "The Pipe Organ", "Play the music box's tune back, note by note.")
	-- The tune as the box lit it up: its symbols, in order.
	local SY = 50
	local sx0 = (W - (SY * #tune + 8 * math.max(0, #tune - 1))) / 2
	for i, s in tune do
		Ui.new("Frame", { Position = UDim2.fromOffset(sx0 + (i - 1) * (SY + 8), 88), Size = UDim2.fromOffset(SY, SY), BackgroundColor3 = PAPER, Parent = c.face }, {
			Ui.corner(10),
			Ui.stroke(2, SEPIA),
			Ui.text({ Text = P.SYMBOL_ICONS[s] or "?", TextSize = 28, Size = UDim2.fromScale(1, 1) }),
		})
	end
	local played: { string } = {}
	local typed = Ui.text({ Text = "", TextSize = 26, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(20, 146), Size = UDim2.new(1, -40, 0, 32), Parent = c.face })
	local function draw()
		local names = {}
		for _, n in played do
			table.insert(names, P.NOTE_NAMES[n] or n)
		end
		typed.Text = if #names > 0 then table.concat(names, "  ") else "♪"
	end
	-- Eight white keys, C to C, ivory on ebony.
	local KW, KH = 62, 150
	local kx0 = (W - KW * 8) / 2
	local bed = Ui.new("Frame", { Position = UDim2.fromOffset(kx0 - 10, 186), Size = UDim2.fromOffset(KW * 8 + 20, KH + 16), BackgroundColor3 = DARKWOOD, Parent = c.face }, { Ui.corner(10), Ui.gradient("#5a3a22", "#2a180c") })
	for i, n in P.NOTES do
		local key = Ui.new("TextButton", {
			Text = "",
			AutoButtonColor = true,
			Position = UDim2.fromOffset(10 + (i - 1) * KW + 2, 6),
			Size = UDim2.fromOffset(KW - 4, KH),
			BackgroundColor3 = Color3.fromHex("#f6efdc"),
			Parent = bed,
		}, {
			Ui.corner(6),
			Ui.gradient("#ffffff", "#d8cdb0"),
		}) :: TextButton
		Ui.text({ Text = if n == "C2" then "High\nC" else n, FontFace = SERIF, TextSize = if n == "C2" then 18 else 26, TextColor3 = SEPIA, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.fromOffset(KW - 8, 44), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = key })
		key.Activated:Connect(function()
			note(n)
			if #played < #tune then
				table.insert(played, n)
				draw()
			end
		end)
	end
	c.on(function(action, _a, result)
		if action ~= "organ" then
			return
		end
		if result == "right" then
			say(c, "The pipes sing... and the nursery door creaks open upstairs!", GREEN)
			play("unlock")
			task.delay(1.8, c.close)
		elseif result == "wrong" then
			say(c, "A sour chord. Wind the music box for a new tune.", RED)
			play("error")
			task.delay(1.6, c.close)
		end
	end)
	Kit.buttons(c.face, H - 62, {
		{ text = "Close", kind = "grey", go = c.close },
		{
			text = "Undo",
			kind = "garage",
			go = function()
				table.remove(played)
				draw()
			end,
		},
		{
			text = "Play",
			kind = "green",
			go = function()
				if #played < #tune then
					say(c, `The tune has {#tune} notes.`, RED)
					return
				end
				if remote then
					remote:FireServer("organ", table.concat(played, ","))
				end
			end,
		},
	})
	draw()
end

-- ---- The torn photograph -------------------------------------------------------------------------

-- The family's photograph (sepia, on a studio backdrop): Lord Cornelius standing in his top hat with
-- his cane, Lady Isadora seated in her plumed hat, little Rose with her bow at her side, and Pip the
-- dog at their feet, drawn at size S. (Each piece one above the last: equal ZIndex has no order.)
local function picture(parent: Instance, S: number)
	local k = S / 300
	local z = 0
	local function box(x: number, y: number, w: number, h: number, colour: string, r: number?, grad: { string }?, rot: number?): Frame
		z += 1
		local f = Ui.new("Frame", { Position = UDim2.fromOffset(x * k, y * k), Size = UDim2.fromOffset(w * k, h * k), Rotation = rot or 0, BackgroundColor3 = Color3.fromHex(colour), BorderSizePixel = 0, ZIndex = z, Parent = parent })
		if r then
			Ui.new("UICorner", { CornerRadius = UDim.new(0, r * k), Parent = f })
		end
		if grad then
			local g = Ui.gradient(grad[1], grad[2])
			g.Parent = f
		end
		return f
	end
	local function eyes(cx: number, y: number, gap: number)
		box(cx - gap / 2 - 1.5, y, 3, 3, "#2a1c10", 2)
		box(cx + gap / 2 - 1.5, y, 3, 3, "#2a1c10", 2)
	end
	-- The studio: a painted backdrop with an arched window, a heavy drape, a patterned floor.
	box(0, 0, 300, 300, "#cdb48e", nil, { "#e2cfa8", "#a88a62" })
	box(196, 24, 72, 120, "#d8c6a0", 36, { "#ecdcb8", "#c4ac84" })
	box(230, 24, 4, 120, "#a88a62")
	box(196, 80, 72, 4, "#a88a62")
	box(0, 0, 52, 214, "#7a5a3c", 20, { "#9a7a56", "#5a3e26" })
	box(40, 120, 18, 20, "#c9a257", 8)
	box(0, 210, 300, 90, "#8a6a48", nil, { "#a0805a", "#5e4430" })
	box(0, 210, 300, 3, "#5e4430")
	-- Isadora's chair (its carved back behind her).
	box(134, 96, 66, 76, "#4a3020", 14, { "#5e3e28", "#3a2416" })
	box(130, 168, 74, 12, "#3a2416", 4)
	box(136, 178, 6, 48, "#3a2416", 2)
	box(192, 178, 6, 48, "#3a2416", 2)
	-- Lord Cornelius, standing to her right: legs, coat, shirt front and tie, head, whiskers, hat, cane.
	box(76, 196, 15, 58, "#241810", 4)
	box(97, 196, 15, 58, "#241810", 4)
	box(72, 250, 22, 8, "#140c06", 4)
	box(95, 250, 22, 8, "#140c06", 4)
	box(66, 96, 56, 112, "#2e2216", 12, { "#40301e", "#1e140c" })
	box(86, 98, 16, 46, "#efe3c4", 3)
	box(84, 96, 8, 40, "#1e140c", 2, nil, 14)
	box(96, 96, 8, 40, "#1e140c", 2, nil, -14)
	box(89, 100, 10, 6, "#140c06", 2)
	box(56, 110, 14, 70, "#2e2216", 7, nil, 8)
	box(118, 110, 14, 62, "#2e2216", 7, nil, -10)
	box(121, 166, 12, 12, "#e4cca4", 6)
	box(126, 150, 4, 106, "#5a4026", 2)
	box(124, 146, 8, 8, "#c9a257", 4)
	box(80, 62, 28, 34, "#e4cca4", 14)
	eyes(94, 75, 9)
	box(86, 84, 16, 5, "#6a5038", 3)
	box(78, 70, 6, 18, "#8a7058", 3)
	box(104, 70, 6, 18, "#8a7058", 3)
	box(82, 28, 24, 36, "#1e140c", 3, { "#2e2216", "#140c06" })
	box(82, 52, 24, 4, "#5a4026")
	box(74, 60, 40, 6, "#1e140c", 3)
	-- Lady Isadora, seated: skirt, bodice, collar, head, hair, hat and plume.
	box(126, 176, 82, 58, "#5a3e2c", 26, { "#6e4e38", "#3e2a1c" })
	box(142, 120, 48, 64, "#5a3e2c", 14, { "#6e4e38", "#4a3222" })
	box(160, 122, 12, 30, "#efe3c4", 3)
	box(150, 160, 32, 8, "#3e2a1c", 4)
	box(154, 84, 26, 30, "#e8d0aa", 13)
	eyes(167, 96, 8)
	box(162, 106, 10, 3, "#a05a4a", 2)
	box(150, 80, 34, 12, "#5a4026", 6)
	box(144, 72, 46, 10, "#3e2a1c", 5)
	box(152, 60, 30, 16, "#3e2a1c", 6)
	box(180, 44, 7, 30, "#8a7058", 4, nil, 20)
	box(166, 170, 14, 10, "#e8d0aa", 5)
	-- Little Rose at her side: legs, dress and sash, head, hair, bow.
	box(222, 226, 8, 24, "#efe3c4", 3)
	box(236, 226, 8, 24, "#efe3c4", 3)
	box(220, 246, 12, 6, "#2a1c10", 3)
	box(234, 246, 12, 6, "#2a1c10", 3)
	box(214, 170, 38, 62, "#e8dcc4", 14, { "#f4ecd8", "#c8b89a" })
	box(214, 186, 38, 6, "#a07060", 3)
	box(210, 176, 8, 32, "#e8dcc4", 4, nil, 10)
	box(248, 176, 8, 32, "#e8dcc4", 4, nil, -10)
	box(220, 138, 26, 34, "#5a4026", 12)
	box(222, 142, 22, 26, "#f0dab6", 11)
	eyes(233, 152, 7)
	box(229, 161, 8, 3, "#b06a5a", 2)
	box(214, 134, 14, 10, "#c87a6a", 5, nil, -20)
	box(238, 134, 14, 10, "#c87a6a", 5, nil, 20)
	-- Pip, sitting at their feet, ears up.
	box(22, 232, 40, 36, "#7a5a3a", 16, { "#8a6a48", "#5e4430" })
	box(56, 252, 22, 8, "#7a5a3a", 4, nil, -30)
	box(26, 210, 26, 24, "#7a5a3a", 11)
	box(24, 204, 8, 14, "#5a4026", 4, nil, -12)
	box(44, 204, 8, 14, "#5a4026", 4, nil, 12)
	eyes(39, 218, 8)
	box(36, 226, 6, 4, "#2a1c10", 2)
	box(28, 262, 10, 8, "#5e4430", 4)
	box(46, 262, 10, 8, "#5e4430", 4)
	-- Old photograph: faded at the edges.
	box(0, 0, 300, 300, "#2a1c10").BackgroundTransparency = 0.86
end

function Popup.photoCard(ctx: any, remote: RemoteEvent?, board: string?)
	local W, H = 520, 540
	local c = card(ctx, remote, W, H, "The Torn Photograph", "Slide the pieces back together.")
	local S = 300
	local T = S / 3
	local x0, y0 = (W - S) / 2, 102
	Ui.new("Frame", { Position = UDim2.fromOffset(x0 - 12, y0 - 12), Size = UDim2.fromOffset(S + 24, S + 24), BackgroundColor3 = BRASS, Parent = c.face }, {
		Ui.corner(8),
		Ui.stroke(3, Color3.fromHex("#6a5414")),
		Ui.gradient("#f0d878", "#8a6a1a"),
	})
	local bed = Ui.new("Frame", { Position = UDim2.fromOffset(x0, y0), Size = UDim2.fromOffset(S, S), BackgroundColor3 = Color3.fromHex("#2a1c10"), Parent = c.face })
	local tiles: { [number]: TextButton } = {}
	local b: { number } = {}
	local whole = false
	local function place(animate: boolean)
		for i, t in b do
			local tile = tiles[t]
			if tile then
				local pos = UDim2.fromOffset(((i - 1) % 3) * T, ((i - 1) // 3) * T)
				tile.Visible = t ~= 0 or whole
				if animate then
					tile:TweenPosition(pos, Enum.EasingDirection.Out, Enum.EasingStyle.Quad, 0.15, true)
				else
					tile.Position = pos
				end
			end
		end
	end
	for t = 0, 8 do
		local piece = if t == 0 then 9 else t
		local tile = Ui.new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(T, T), ClipsDescendants = true, BackgroundColor3 = Color3.fromHex("#2a1c10"), BorderSizePixel = 0, Parent = bed }) :: TextButton
		local inner = Ui.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(-((piece - 1) % 3) * T, -((piece - 1) // 3) * T), Size = UDim2.fromOffset(S, S), Parent = tile })
		picture(inner, S)
		Ui.new("UIStroke", { Thickness = 1.5, Color = Color3.fromHex("#2a1c10"), ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = tile })
		tile.Activated:Connect(function()
			local i = table.find(b, t)
			if i and remote and not whole then
				remote:FireServer("slide", i)
			end
		end)
		tiles[t] = tile
	end
	local function read(text: string?)
		if not text or #text ~= 9 then
			return
		end
		b = {}
		for i = 1, 9 do
			table.insert(b, tonumber(string.sub(text, i, i)) or 0)
		end
	end
	read(board or "123456780")
	c.on(function(action, _a, result, extra)
		if action ~= "slide" then
			return
		end
		read(extra)
		if result == "slid" then
			play("step")
		elseif result == "done" then
			whole = true
			say(c, "The family, whole again. Above you, the attic hatch drops open!", GREEN)
			play("unlock")
			task.delay(2.2, c.close)
		end
		place(result == "slid" or result == "done")
	end)
	if remote then
		remote:FireServer("slide", 0)
	end
	Kit.buttons(c.face, H - 62, { { text = "Close", kind = "grey", go = c.close } })
	place(false)
end

-- ---- The talking board ---------------------------------------------------------------------------

function Popup.boardCard(ctx: any, remote: RemoteEvent?, question: string?)
	local W, H = 600, 520
	local c = card(ctx, remote, W, H, "The Talking Board", nil)
	local qid: string? = question
	local asked = Ui.text({ Text = "The planchette trembles...", FontFace = SERIF, TextSize = 26, TextColor3 = SEPIA, TextWrapped = true, Position = UDim2.fromOffset(20, 54), Size = UDim2.new(1, -40, 0, 64), Parent = c.face })
	local count = Ui.text({ Text = "", Body = true, TextSize = 16, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(20, 118), Size = UDim2.new(1, -40, 0, 20), Parent = c.face })
	local answer = ""
	local slot = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 142), Size = UDim2.fromOffset(320, 44), BackgroundColor3 = PAPER, Parent = c.face }, {
		Ui.corner(10),
		Ui.stroke(2, SEPIA),
	})
	local typed = Ui.text({ Text = "", FontFace = SERIF, TextSize = 30, TextColor3 = SEPIA, Size = UDim2.fromScale(1, 1), Parent = slot })
	local answered = 0
	local function show()
		local q = qid and P.question(qid)
		asked.Text = if q then q.ask else "The planchette trembles..."
		count.Text = if q then `Question {answered + 1} of {P.ASKED}` else ""
		typed.Text = answer
	end
	-- The board: letters A to Z and 0 to 9 on dark wood, in the old serif.
	local CH = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
	local COLS, KW, KH, G = 9, 54, 46, 6
	local kx0 = (W - (COLS * KW + (COLS - 1) * G)) / 2
	local wood = Ui.new("Frame", { Position = UDim2.fromOffset(kx0 - 10, 196), Size = UDim2.fromOffset(COLS * KW + (COLS - 1) * G + 20, 4 * KH + 3 * G + 20), BackgroundColor3 = DARKWOOD, Parent = c.face }, {
		Ui.corner(14),
		Ui.gradient("#5a3a22", "#2a180c"),
	})
	for i = 1, #CH do
		local ch = string.sub(CH, i, i)
		local col, row = (i - 1) % COLS, (i - 1) // COLS
		local k = Ui.new("TextButton", {
			Text = "",
			AutoButtonColor = true,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(10 + col * (KW + G), 10 + row * (KH + G)),
			Size = UDim2.fromOffset(KW, KH),
			Parent = wood,
		}) :: TextButton
		Ui.text({ Text = ch, FontFace = SERIF, TextSize = 30, TextColor3 = Color3.fromHex("#f0dca8"), Size = UDim2.fromScale(1, 1), Parent = k })
		k.Activated:Connect(function()
			play("click")
			if #answer < 12 then
				answer ..= ch
				show()
			end
		end)
	end
	c.on(function(action, _a, result, extra)
		if action == "ask" and result == "ask" then
			qid = extra
			answered = 0
			show()
		elseif action == "answer" then
			if result == "right" then
				answered += 1
				qid = extra
				answer = ""
				say(c, "YES. The candles burn brighter.", GREEN)
				play("sparkle")
			elseif result == "wrong" then
				answered = 0
				qid = extra
				answer = ""
				say(c, "NO. The candles gutter... three new questions. Wait a moment.", RED)
				play("error")
			elseif result == "wait" then
				say(c, "The board is still. Wait a moment...", RED)
			elseif result == "done" then
				say(c, "GOODBYE. Behind you, the Vanishing Cabinet's doors swing open!", GREEN)
				play("unlock")
				task.delay(2.2, c.close)
			end
			show()
		end
	end)
	if remote then
		remote:FireServer("ask")
	end
	Kit.buttons(c.face, H - 62, {
		{ text = "Close", kind = "grey", go = c.close },
		{
			text = "Delete",
			kind = "garage",
			go = function()
				answer = string.sub(answer, 1, -2)
				show()
			end,
		},
		{
			text = "Answer",
			kind = "green",
			go = function()
				if #answer > 0 and remote then
					remote:FireServer("answer", answer)
				end
			end,
		},
	})
	show()
end

-- ---- Pages and notes -----------------------------------------------------------------------------

-- A page of old paper with words in a hand.
function Popup.noteCard(ctx: any, title: string, body: string, signed: string?)
	local W, H = 520, 400
	local c = card(ctx, nil, W, H, title, nil)
	c.line.Visible = false
	local paper = Ui.new("Frame", { Position = UDim2.fromOffset(24, 58), Size = UDim2.new(1, -48, 0, H - 136), BackgroundColor3 = PAPER, Parent = c.face }, {
		Ui.corner(8),
		Ui.stroke(2, Color3.fromHex("#b8a47c")),
		Ui.gradient("#f6ecd2", "#dccaa0"),
	})
	local text = Ui.text({
		Text = body,
		FontFace = SERIF,
		TextSize = 24,
		TextColor3 = SEPIA,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(18, 14),
		Size = UDim2.new(1, -36, 1, if signed then -48 else -28),
		Parent = paper,
	})
	text.TextScaled = true
	Ui.new("UITextSizeConstraint", { MaxTextSize = 24, MinTextSize = 15, Parent = text })
	if signed then
		Ui.text({ Text = signed, FontFace = SERIF, TextSize = 22, TextColor3 = SEPIA, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 18, 1, -10), Size = UDim2.new(1, -36, 0, 28), Parent = paper })
	end
	Kit.buttons(c.face, H - 62, { { text = "Close", kind = "grey", go = c.close } })
end

-- ---- Opened from client/Mansion ------------------------------------------------------------------

function Popup.clock(remote: RemoteEvent?)
	local ctx = open()
	if ctx then
		Popup.clockCard(ctx, remote)
	end
end
function Popup.seating(remote: RemoteEvent?)
	local ctx = open()
	if ctx then
		Popup.seatingCard(ctx, remote)
	end
end
function Popup.sundial(remote: RemoteEvent?)
	local ctx = open()
	if ctx then
		Popup.sundialCard(ctx, remote)
	end
end
function Popup.code(remote: RemoteEvent?)
	local ctx = open()
	if ctx then
		Popup.codeCard(ctx, remote)
	end
end
function Popup.organ(remote: RemoteEvent?, tune: { string })
	local ctx = open()
	if ctx then
		Popup.organCard(ctx, remote, tune)
	end
end
function Popup.photo(remote: RemoteEvent?)
	local ctx = open()
	if ctx then
		Popup.photoCard(ctx, remote)
	end
end
function Popup.board(remote: RemoteEvent?)
	local ctx = open()
	if ctx then
		Popup.boardCard(ctx, remote)
	end
end
function Popup.note(title: string, body: string)
	local ctx = open()
	if ctx then
		Popup.noteCard(ctx, title, body)
	end
end
-- Diary page k (shared/MansionRooms DIARY).
function Popup.page(k: number)
	local pg = Rooms.DIARY[k]
	local ctx = pg and open()
	if ctx then
		Popup.noteCard(ctx, `Diary Page {k} of {#Rooms.DIARY}`, pg.text, "C. G.")
	end
end

function Popup.start(ctx: any)
	saved = ctx
end

return Popup
