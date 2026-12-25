--!strict
-- Team heists on the HUD (client/Heist is the world, server/Heists runs the crew, shared/Heists the
-- rules). No HUD button (Kegan, 2026-12-23: fewer buttons): the planning table in The Hideout opens
-- the plan card, and a crew card sits in the top-centre stack (client/RacewayHud.layout) only while
-- you're in a crew. Kept visual, few words (Kegan on a crowded menu, 2026-12-24: "wall of text",
-- "unnecessary tags"):
--   - the plan card: the heist's name, the bank it hits, the exact take (coins, XP, gems) as big
--     tiles, the crew size and the police stars, one PLAN button (or the cooldown), and JOIN for a
--     crew already waiting;
--   - the crew card: in the lobby four seats filling up, the countdown and START; in the bank the
--     next job with its icon (hack, drill, COOL, bags, drive), the alarm clock running down and the
--     bags in the van; after the alarm, the seconds before the police reach you on foot. In the
--     getaway the WANTED bar (client/Police) takes over, showing the take;
--   - the alarm panel's wires (tap a wire, then its socket);
--   - the end: CLEAN GETAWAY! with every coin, XP and gem, or BUSTED (the take's gone).

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Heists = require(Shared:WaitForChild("Heists")) :: any
local Ui = require(script.Parent.Parent.Ui)
local Motion = require(script.Parent.Parent.Motion) :: any
local RacewayHud = require(script.Parent.Parent.RacewayHud) :: any
local Heist = require(script.Parent.Parent.Heist) :: any
local RewardPic = require(script.Parent.Parent.RewardPic) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any
local Kit = require(script.Parent.Kit)
local Jackpot = require(script.Parent.Jackpot) :: any

local HeistHud = {}

local W, H = 332, 122
local PAD = 12
local BTN = 30
local INK = Color3.fromHex("#10131c")
local GOLD = Color3.fromHex("#ffd23f")
local SOFT = Color3.fromHex("#dfe9ff")
local RED = Color3.fromHex("#ff4d5e")
local GREEN = Color3.fromHex("#3df08a")

local function clock(t: number): string
	local s = math.max(0, math.ceil(t))
	return string.format("%d:%02d", s // 60, s % 60)
end

local function now(): number
	return workspace:GetServerTimeNow()
end

-- The XP tile's own picture (as the taxi's and the police chase's cards).
local function xpTile(value: number): any
	return {
		pic = "xp",
		value = value,
		colors = { "#b48bff", "#7a4cf0", "#4b2aa0" },
		draw = function(face: Frame, size: number, at: UDim2): RBXScriptConnection?
			Ui.text({ Text = "XP", TextSize = math.floor(size * 0.7), Stroke = 3, StrokeColor = INK, AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size), ZIndex = 5, Parent = face })
			return nil
		end,
	}
end

-- A cash bag drawn: a fat green sack with a tied neck and a gold $ (the heist's own picture).
local function drawBag(parent: Instance, size: number, at: UDim2, z: number): Frame
	local box = Ui.new("Frame", { Name = "Bag", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, ZIndex = z, Parent = parent })
	Ui.new("Frame", { Name = "Sack", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.98), Size = UDim2.fromScale(0.86, 0.7), BackgroundColor3 = Ui.WHITE, ZIndex = z, Parent = box }, {
		Ui.new("UICorner", { CornerRadius = UDim.new(0.45, 0) }),
		Ui.stroke(math.max(2, size * 0.04), INK),
		Ui.gradient("#6f8f5f", "#3c5233"),
	})
	Ui.new("Frame", { Name = "Neck", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.33), Size = UDim2.fromScale(0.34, 0.2), BackgroundColor3 = Color3.fromHex("#4f6a43"), ZIndex = z + 1, Parent = box }, {
		Ui.new("UICorner", { CornerRadius = UDim.new(0.4, 0) }),
		Ui.stroke(math.max(2, size * 0.04), INK),
	})
	Ui.new("Frame", { Name = "Tie", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.31), Size = UDim2.fromScale(0.42, 0.07), BackgroundColor3 = Color3.fromHex("#d9b26f"), ZIndex = z + 2, Parent = box }, {
		Ui.round(),
		Ui.stroke(math.max(1.5, size * 0.025), INK),
	})
	local patch = Ui.new("Frame", { Name = "Patch", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.fromScale(0.42, 0.42), BackgroundColor3 = Ui.WHITE, ZIndex = z + 2, Parent = box }, {
		Ui.round(),
		Ui.stroke(math.max(2, size * 0.035), INK),
		Ui.gradient("#ffe36b", "#e0a21a"),
	})
	Ui.text({ Text = "$", TextSize = math.floor(size * 0.32), TextColor3 = Color3.fromHex("#5a3d00"), Size = UDim2.fromScale(1, 1), ZIndex = z + 3, Parent = patch })
	return box
end
HeistHud.drawBag = drawBag

-- The police stars (red and blue, as the WANTED bar's), n of them.
local function starsText(n: number): string
	return string.rep("★", n)
end

---------------------------------------------------------------------------------------------------
-- The plan card (the planning table's E).

local planOpen: Instance? = nil

local function tile(parent: Instance, x: number, y: number, size: number, colors: { string }, draw: (face: Frame) -> (), value: string)
	local shadow, face = Ui.shadowed({ Name = "Tile", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size), ZIndex = 4, Parent = parent }, { radius = 16, stroke = 3, drop = 4, colors = "navy" })
	face.BackgroundColor3 = Ui.WHITE
	local navy = face:FindFirstChildWhichIsA("UIGradient")
	if navy then
		navy:Destroy()
	end
	Ui.gradient(colors[1], colors[2]).Parent = face
	draw(face)
	Ui.text({ Name = "Value", Text = value, TextSize = 22, Stroke = 3, StrokeColor = INK, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(1, -6, 0, 26), ZIndex = 7, Parent = face })
	return shadow
end

local planPick = 1
local function planCard(ctx: any, info: any, pick: number?)
	if planOpen and planOpen.Parent then
		Kit.dismiss(planOpen)
	end
	local list = info.heists or {}
	planPick = math.clamp(pick or planPick, 1, math.max(1, #list))
	local h = list[planPick]
	if not h then
		return
	end
	local d = Heists.BY_ID[h.id]
	local lobbies = {}
	for _, l in info.lobbies or {} do
		if l.heist == h.id then
			table.insert(lobbies, l)
		end
	end
	local inCrew = info.crew ~= nil
	-- (Three tabs need a wider card.)
	local CW = if #list > 2 then 450 else 360
	local rows = math.min(#lobbies, 2)
	-- (More than one heist offered: a tab for each along the top, its icon and short name.)
	local tabs = if #list > 1 then 56 else 0
	local CH = 352 + rows * 54 + tabs
	local overlay = Kit.overlay(ctx, false, function()
		if planOpen then
			Kit.dismiss(planOpen)
		end
	end)
	planOpen = overlay
	local _, face = Kit.card(overlay, CW, CH)
	local function close()
		Kit.dismiss(overlay)
	end
	Ui.closeButton({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(38, 38), ZIndex = 8, Parent = face }, close)
	if tabs > 0 then
		local n = math.min(#list, 3)
		local tw = if n > 2 then 116 else 130
		for i = 1, n do
			local e = list[i]
			local ed = Heists.BY_ID[e.id]
			local short = if e.id == "corner" then "CORNER"
				elseif e.id == "reserve" then "RESERVE"
				elseif e.id == "diamond" then "DIAMONDS"
				else string.upper(ed.name)
			Kit.button(face, `{ed.icon} {short}`, (i - (n + 1) / 2) * (tw + 12) - 28, 14, tw, 40, if i == planPick then "garage" else "grey", function()
				if i ~= planPick then
					pcall(Sfx.click)
					planCard(ctx, info, i)
				end
			end, 16)
		end
	end
	Kit.title(face, string.upper(d.name), 18 + tabs, 28)
	Kit.line(face, `📍 {string.upper(h.bank or "")}`, 60 + tabs, 18)
	-- The take: big tiles, exactly what each escaper gets at your level.
	local tiles = {}
	table.insert(tiles, {
		colors = { "#ffd75a", "#f0a21a" },
		value = Ui.commas(h.coins or 0),
		draw = function(f: Frame)
			RewardPic.draw("coin", "💰", f, 52, UDim2.new(0.5, 0, 0, 36), 6)
		end,
	})
	table.insert(tiles, {
		colors = { "#b48bff", "#7a4cf0" },
		value = Ui.commas(h.xp or 0),
		draw = function(f: Frame)
			Ui.text({ Text = "XP", TextSize = 36, Stroke = 3, StrokeColor = INK, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 36), Size = UDim2.fromOffset(60, 44), ZIndex = 6, Parent = f })
		end,
	})
	if (h.gems or 0) > 0 then
		table.insert(tiles, {
			colors = { "#76d8ff", "#2a8fe0" },
			value = Ui.commas(h.gems),
			draw = function(f: Frame)
				RewardPic.draw("bucks", "💎", f, 52, UDim2.new(0.5, 0, 0, 36), 6)
			end,
		})
	end
	local size = 96
	local gap = 14
	local total = #tiles * size + (#tiles - 1) * gap
	for i, t in tiles do
		tile(face, math.floor((CW - total) / 2) + (i - 1) * (size + gap), 100 + tabs, size, t.colors, t.draw, t.value)
	end
	-- Who and how hot: the crew size and the police stars, as pictures.
	local info2 = Ui.new("Frame", { Name = "Facts", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 216 + tabs), Size = UDim2.fromOffset(250, 34), BackgroundTransparency = 1, ZIndex = 4, Parent = face })
	Ui.text({ Text = `👥 {d.crewMin}-{d.crewMax}`, TextSize = 24, Body = true, Weight = "heavy", TextColor3 = Color3.fromHex("#1b2a4a"), Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(0.5, 1), ZIndex = 5, Parent = info2 })
	local stars = Ui.text({ Text = `🚨 {starsText(d.stars)}`, TextSize = 24, Body = true, Weight = "heavy", TextColor3 = Color3.fromHex("#e2475b"), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.5, 1), ZIndex = 5, Parent = info2 })
	stars.TextStrokeTransparency = 1
	-- PLAN, or why not yet.
	local y = 264 + tabs
	local label, kind, go = "PLAN THE JOB", "green", function()
		Heist.send("plan", h.id)
		pcall(Sfx.click)
		close()
	end
	if inCrew then
		label, kind, go = "IN A CREW", "grey", function() end
	elseif h.locked then
		-- (What it waits on: escapes from the heist before it, as a count.)
		local need = h.need
		local nd = need and Heists.BY_ID[need.id]
		label = if nd then `🔒 {nd.icon} {need.have}/{need.of}` else "🔒 LOCKED"
		kind, go = "grey", function() end
	elseif (h.wait or 0) > 0 then
		label, kind, go = `⏱ {clock(h.wait)}`, "grey", function() end
	elseif h.busy then
		label, kind, go = "ANOTHER CREW'S IN", "grey", function() end
	end
	Kit.button(face, label, 0, y, 240, 50, kind, go, 22)
	y += 62
	-- Crews waiting in the lobby: JOIN.
	for i = 1, rows do
		local l = lobbies[i]
		local can = not inCrew and not h.locked and (h.wait or 0) <= 0 and l.count < l.max
		Kit.button(face, `JOIN {string.upper(l.leader)}  👥 {l.count}/{l.max}`, 0, y, 300, 44, if can then "garage" else "grey", function()
			if can then
				Heist.send("join", l.id)
				pcall(Sfx.click)
				close()
			end
		end, 18)
		y += 54
	end
	-- (When the corner bank moves on.)
	if h.nextBank then
		Kit.line(face, `🔄 {clock(h.nextBank)}`, CH - 30, 15)
	end
end

---------------------------------------------------------------------------------------------------
-- The alarm panel's wires: tap a wire on the left, then the socket of its colour on the right.

local wiresOpen: Instance? = nil
local function wiresCard(ctx: any, seed: number)
	if wiresOpen and wiresOpen.Parent then
		return
	end
	local overlay = Kit.overlay(ctx, false, nil)
	overlay.BackgroundTransparency = 0.55
	wiresOpen = overlay
	local CW, CH = 330, 300
	local _, face = Kit.card(overlay, CW, CH, 30)
	local function close()
		Kit.dismiss(overlay)
		wiresOpen = nil
	end
	Ui.closeButton({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(38, 38), ZIndex = 8, Parent = face }, close)
	Kit.title(face, "MATCH THE WIRES", 16, 26)
	local board = Ui.new("Frame", { Name = "Board", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 62), Size = UDim2.fromOffset(270, 220), BackgroundColor3 = Color3.fromHex("#1f2a3a"), ZIndex = 4, Parent = face }, {
		Ui.corner(16),
		Ui.stroke(3, INK),
	})
	local sockets = Heists.sockets(seed)
	local picked: number? = nil
	local done: { [number]: boolean } = {}
	local leftAt: { Vector2 } = {}
	local rightAt: { Vector2 } = {}
	local plugs: { any } = {}
	local ROW = 48
	for i = 1, 4 do
		leftAt[i] = Vector2.new(34, 30 + (i - 1) * ROW + 6)
		rightAt[i] = Vector2.new(236, 30 + (i - 1) * ROW + 6)
	end
	local function line(a: Vector2, b: Vector2, colour: string)
		local mid = (a + b) / 2
		local len = (b - a).Magnitude
		Ui.new("Frame", { Name = "Run", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(mid.X, mid.Y), Size = UDim2.fromOffset(len, 8), Rotation = math.deg(math.atan2(b.Y - a.Y, b.X - a.X)), BackgroundColor3 = Color3.fromHex(colour), ZIndex = 5, Parent = board }, { Ui.round(), Ui.stroke(2, INK) })
	end
	local function finished(): boolean
		for i = 1, 4 do
			if not done[i] then
				return false
			end
		end
		return true
	end
	-- The wires (left) and the sockets (right), each a big round button.
	for i = 1, 4 do
		local colour = Heists.WIRES[i]
		local p = Ui.new("TextButton", { Name = `Wire{i}`, Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(leftAt[i].X, leftAt[i].Y), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = Color3.fromHex(colour), ZIndex = 6, Parent = board }, {
			Ui.round(),
			Ui.stroke(3, INK),
		})
		plugs[i] = p
		Ui.onTap(p, function()
			if done[i] then
				return
			end
			picked = i
			for k, q in plugs do
				Motion.scaleOf(q).Scale = if k == i then 1.2 else 1
			end
			pcall(Sfx.click)
		end)
		local want = sockets[i]
		local s = Ui.new("TextButton", { Name = `Socket{i}`, Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(rightAt[i].X, rightAt[i].Y), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = Color3.fromHex("#0b111b"), ZIndex = 6, Parent = board }, {
			Ui.round(),
			Ui.stroke(5, Color3.fromHex(Heists.WIRES[want])),
		})
		Ui.onTap(s, function()
			local w = picked
			if not w or done[w] then
				return
			end
			if w == want then
				done[w] = true
				picked = nil
				Motion.scaleOf(plugs[w]).Scale = 1
				line(leftAt[w], rightAt[i], Heists.WIRES[w])
				s.BackgroundColor3 = Color3.fromHex(Heists.WIRES[w])
				pcall(Sfx.play, "arcade-ding", { volume = 0.18, speed = 1 + w * 0.08 })
				if finished() then
					Heist.send("hack")
					task.delay(0.5, close)
				end
			else
				pcall(Sfx.play, "arcade-bump", { volume = 0.15, speed = 0.8 })
				pcall(Motion.pop, s, 0.18, 1.15)
			end
		end)
	end
end

---------------------------------------------------------------------------------------------------
-- The crew card in the top stack.

type Card = {
	shadow: Frame,
	face: any,
	badge: Frame,
	icon: TextLabel,
	name: TextLabel,
	line: TextLabel,
	seats: Frame,
	seatDots: { Frame },
	meter: Frame,
	fill: Frame,
	fillGrad: UIGradient,
	time: TextLabel,
	chip: Frame,
	chipText: TextLabel,
	go: any,
	goFace: any,
	goText: TextLabel,
	stop: any,
	stopText: TextLabel,
}

local function build(root: Instance): Card
	local shadow, face = Ui.shadowed({ Name = "HeistCard", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(W, H), Visible = false, ZIndex = 20, Parent = root }, { radius = 18, stroke = 2.5, drop = 4, colors = "navy" })
	face.ClipsDescendants = true
	-- A gold band along the bottom edge (the vault's).
	Ui.new("Frame", { Name = "Band", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 21, Parent = face }, { Ui.gradient("#ffe36b", "#c98a12") })
	local badge = Ui.new("Frame", { Name = "Badge", Position = UDim2.fromOffset(PAD, 9), Size = UDim2.fromOffset(32, 32), BackgroundColor3 = Ui.WHITE, ZIndex = 22, Parent = face }, {
		Ui.round(),
		Ui.stroke(2.5, INK),
		Ui.gradient("#ffe36b", "#e0a21a"),
	})
	local icon = Ui.text({ Name = "Icon", Text = "🏦", TextSize = 19, Size = UDim2.fromScale(1, 1), ZIndex = 23, Parent = badge })
	local nameX = PAD + 32 + 8
	local name = Ui.text({ Name = "Name", Text = "", TextSize = 22, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Stroke = 2, StrokeColor = INK, Position = UDim2.fromOffset(nameX, 9), Size = UDim2.new(1, -(nameX + PAD + BTN + 8), 0, 32), ZIndex = 22, Parent = face })
	local line = Ui.text({ Name = "Line", Text = "", TextSize = 18, Body = true, Weight = "heavy", TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(PAD, 47), Size = UDim2.new(1, -PAD * 2, 0, 24), ZIndex = 22, Parent = face })
	-- The lobby's four seats.
	local seats = Ui.new("Frame", { Name = "Seats", Position = UDim2.fromOffset(PAD, 44), Size = UDim2.fromOffset(4 * 36, 32), BackgroundTransparency = 1, ZIndex = 22, Parent = face })
	local seatDots = {}
	for i = 1, 4 do
		seatDots[i] = Ui.new("Frame", { Name = `Seat{i}`, Position = UDim2.fromOffset((i - 1) * 36, 0), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = Color3.fromHex("#24304d"), ZIndex = 23, Parent = seats }, {
			Ui.round(),
			Ui.stroke(2.5, INK),
		})
		Ui.text({ Name = "Who", Text = "👤", TextSize = 16, Size = UDim2.fromScale(1, 1), ZIndex = 24, Parent = seatDots[i] })
	end
	-- The bottom row: the meter (alarm clock, drill, lobby countdown) and a chip (bags in the van).
	local chipW = 96
	local meter = Ui.new("Frame", { Name = "Meter", Position = UDim2.fromOffset(PAD, 82), Size = UDim2.new(1, -(PAD * 2 + chipW + 8), 0, 24), BackgroundColor3 = Color3.fromHex("#0b1226"), ClipsDescendants = true, ZIndex = 22, Parent = face }, {
		Ui.round(),
		Ui.stroke(2, Color3.fromHex("#0b1226")),
	})
	local fill = Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 23, Parent = meter }, { Ui.round() })
	local fillGrad = Ui.new("UIGradient", { Color = ColorSequence.new(Color3.fromHex("#7dffb0"), Color3.fromHex("#22b45a")), Parent = fill })
	local time = Ui.text({ Name = "Time", Text = "", TextSize = 16, Stroke = 2, StrokeColor = INK, Size = UDim2.fromScale(1, 1), ZIndex = 24, Parent = meter })
	local chip, cface = Ui.shadowed({ Name = "Bags", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -PAD, 0, 82), Size = UDim2.fromOffset(chipW, 24), ZIndex = 22, Parent = face }, { radius = 12, stroke = 2, drop = 2, color = Color3.fromHex("#2fae58") })
	Ui.gradient("#3fc46a", "#23924a").Parent = cface
	local chipText = Ui.text({ Name = "Amount", Text = "", TextSize = 16, Stroke = 2, StrokeColor = INK, Size = UDim2.fromScale(1, 1), ZIndex = 23, Parent = cface })
	-- The big action button on the right of the middle row (START, COOL!).
	local go, goFace = Ui.button({ Name = "Go", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -PAD, 0, 43), Size = UDim2.fromOffset(110, 32), ZIndex = 23, Parent = face }, "green", nil, { radius = 12, stroke = 2, drop = 3 })
	local goText = Ui.text({ Name = "Label", Text = "START", TextSize = 18, Stroke = 2, StrokeColor = INK, Size = UDim2.fromScale(1, 1), ZIndex = 25, Parent = goFace })
	-- ✕ leave the crew (asks once more).
	local stop, sface = Ui.shadowed({ Name = "Leave", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -PAD, 0, 9), Size = UDim2.fromOffset(BTN, BTN), ZIndex = 23, Parent = face }, { radius = BTN // 2, stroke = 2.5, drop = 3, color = Color3.fromHex("#e2475b"), class = "TextButton" })
	sface.AutoButtonColor = false
	sface.Text = ""
	local stopText = Ui.text({ Name = "Glyph", Text = "✕", TextSize = 16, Body = true, Weight = "heavy", Stroke = 2, StrokeColor = INK, Size = UDim2.fromScale(1, 1), ZIndex = 24, Parent = sface })
	return { shadow = shadow, face = face, badge = badge, icon = icon, name = name, line = line, seats = seats, seatDots = seatDots, meter = meter, fill = fill, fillGrad = fillGrad, time = time, chip = chip, chipText = chipText, go = go, goFace = goFace, goText = goText, stop = stop, stopText = stopText }
end

local function meterColors(c: Card, top: string, bottom: string)
	c.fillGrad.Color = ColorSequence.new(Color3.fromHex(top), Color3.fromHex(bottom))
end

local function setChip(c: Card, text: string?)
	c.chip.Visible = text ~= nil
	if text then
		if c.chipText.Text ~= text then
			c.chipText.Text = text
			local w = math.clamp(Ui.textWidth(text, 16) + 24, 80, 140)
			c.chip.Size = UDim2.fromOffset(w, 24)
		end
		c.meter.Size = UDim2.new(1, -(PAD * 2 + c.chip.Size.X.Offset + 8), 0, 24)
	else
		c.meter.Size = UDim2.new(1, -PAD * 2, 0, 24)
	end
end

local function setGo(c: Card, text: string?, colors: string?)
	c.go.Visible = text ~= nil
	if text then
		c.goText.Text = text
		c.go.Size = UDim2.fromOffset(math.max(96, Ui.textWidth(text, 18) + 30), 32)
		-- (The button's own gradient carries its colour: swap it, white face under it.)
		local pair = Ui.colors(if colors == "red" then "red" else "green")
		local grad = c.goFace:FindFirstChildWhichIsA("UIGradient")
		if grad then
			grad:Destroy()
		end
		c.goFace.BackgroundColor3 = Ui.WHITE
		Ui.gradient(pair[1], pair[2]).Parent = c.goFace
		c.line.Size = UDim2.new(1, -(PAD * 2 + c.go.Size.X.Offset + 8), 0, 24)
	else
		c.line.Size = UDim2.new(1, -PAD * 2, 0, 24)
	end
end

function HeistHud.make(root: Instance, ctx: any): any
	local c = build(root)
	local shown = false
	local asking = false
	local askUntil = 0
	local goAction: (() -> ())? = nil
	local stopFace = c.stop:FindFirstChildWhichIsA("TextButton", true) :: any
	if stopFace then
		stopFace.Activated:Connect(function()
			if asking and os.clock() < askUntil then
				asking = false
				Heist.send("leave")
				pcall(Sfx.click)
				return
			end
			asking, askUntil = true, os.clock() + 3
			pcall(Sfx.click)
		end)
	end
	Ui.onTap(c.goFace, function()
		local f = goAction
		if f then
			f()
			pcall(Sfx.click)
		end
	end)
	local api = {}
	-- (Previews: LEAVE? asking.)
	function api._ask()
		asking, askUntil = true, os.clock() + 3
	end
	local wasPhase: string? = nil
	function api.update(v: any)
		local on = v ~= nil and v.out == nil and not v.wanted and not Kit.menuOpen(ctx)
		if on ~= shown then
			shown = on
			c.shadow.Visible = on
			if on then
				pcall(Motion.pop, c.shadow)
			end
			RacewayHud.layout()
		end
		if not on then
			return
		end
		if v.phase ~= wasPhase then
			wasPhase = v.phase
			pcall(Sfx.notify)
		end
		if asking and os.clock() >= askUntil then
			asking = false
		end
		local leaveW = if asking then Ui.textWidth("LEAVE?", 15) + 20 else BTN
		c.stop.Size = UDim2.fromOffset(leaveW, BTN)
		c.stopText.Text = if asking then "LEAVE?" else "✕"
		c.stopText.TextSize = if asking then 15 else 16
		local nameX = PAD + 32 + 8
		c.name.Size = UDim2.new(1, -(nameX + PAD + leaveW + 8), 0, 32)
		-- (A long bank's name shrinks to fit beside LEAVE? rather than run under it or lose its end.)
		local nameW = W - (nameX + PAD + leaveW + 8)
		local function setName(text: string)
			c.name.Text = text
			c.name.TextSize = Ui.fitSize(text, 22, nameW - 4, 14)
		end
		local t = now()
		local d = Heists.BY_ID[v.heist]
		-- The lobby: seats, the countdown, START for the planner.
		if v.phase == "lobby" then
			c.icon.Text = d and d.icon or "🏦"
			setName(string.upper(d and d.name or "Heist"))
			c.seats.Visible = true
			c.line.Visible = false
			for i, dot in c.seatDots do
				dot.Visible = i <= (v.max or 4)
				local filled = i <= (v.crew or 1)
				dot.BackgroundColor3 = if filled then Color3.fromHex("#ffd23f") else Color3.fromHex("#24304d")
				local who = dot:FindFirstChild("Who") :: TextLabel?
				if who then
					who.TextTransparency = if filled then 0 else 0.7
					-- (The Gold Bag badge: 25 heists got away with.)
					who.Text = if filled and v.gold and v.gold[i] then "💰" else "👤"
				end
			end
			local left = (v.lobbyUntil or t) - t
			c.fill.Size = UDim2.fromScale(math.clamp(left / Heists.LOBBY, 0, 1), 1)
			meterColors(c, "#5ad1ff", "#2f6bff")
			c.time.Text = `⏱ {clock(left)}`
			setChip(c, `👥 {v.crew}/{v.max}`)
			if v.leader then
				setGo(c, "START")
				goAction = function()
					Heist.send("start")
				end
			else
				setGo(c, nil)
				goAction = nil
			end
			return
		end
		c.seats.Visible = false
		c.line.Visible = true
		c.icon.Text = d and d.icon or "🏦"
		setName(string.upper(v.bank or ""))
		setChip(c, `💰 {v.loaded or 0}/{v.bags or 0}`)
		goAction = nil
		setGo(c, nil)
		c.line.TextColor3 = Ui.WHITE
		-- After the alarm: the police are coming.
		if v.alarm then
			c.icon.Text = "🚨"
			local grace = (v.alarmedAt or t) + Heists.FOOT_GRACE - t
			c.line.Text = if (v.loaded or 0) > 0 then "🚐 Get in and drive!" else "🏃 Get out of here!"
			c.fill.Size = UDim2.fromScale(math.clamp(grace / Heists.FOOT_GRACE, 0, 1), 1)
			meterColors(c, "#ff8a8a", "#ff2b3c")
			c.time.Text = `🚓 {clock(grace)}`
			return
		end
		-- Inside: the next job, the alarm clock.
		local left = (v.alarmAt or t) - t
		local f = math.clamp(left / Heists.ALARM, 0, 1)
		c.fill.Size = UDim2.fromScale(f, 1)
		if f > 0.45 then
			meterColors(c, "#7dffb0", "#22b45a")
		elseif f > 0.15 then
			meterColors(c, "#ffe36b", "#f5a312")
		else
			meterColors(c, "#ff8a8a", "#ff2b3c")
		end
		c.time.Text = `⏰ {clock(left)}`
		-- (The Reserve: the cameras' loop on the chip till the vault's open, a warning when seen.)
		local looped = v.loopUntil and v.loopUntil > t
		if v.site == "reserve" and looped and v.vault ~= "open" then
			setChip(c, `📺 {clock(v.loopUntil - t)}`)
		end
		if v.site == "reserve" and (tonumber(v.seen) or 0) > 0 then
			c.line.Text = "👁 They can see you!"
			c.line.TextColor3 = Color3.fromHex("#ff6b6b")
			return
		end
		if not v.hacked then
			c.line.Text = if v.site == "reserve" or v.site == "exchange" then "🔌 Hack the panel by the dock" else "🔌 Hack the alarm panel"
		elseif v.site == "exchange" and v.vault ~= "open" then
			-- (The keys: one each side of the cage, turned together.)
			local turned = v.keys or {}
			if turned[1] or turned[2] then
				c.line.Text = "🔑 Turn the other key, quick!"
			else
				c.line.Text = "🔑 Jump the lasers, turn both keys"
			end
		elseif v.site == "reserve" and not looped and v.vault ~= "open" and not v.drill then
			c.line.Text = "📺 Loop the cameras, then drill"
		elseif v.vault ~= "open" and not v.drill then
			c.line.Text = "🔩 Drill the vault door"
		elseif v.vault ~= "open" then
			local heat = tonumber(v.heat) or 0
			if Heists.canCool(heat) then
				c.line.Text = if heat >= 1 then "🔥 Jammed!" else "🔥 Too hot!"
				setGo(c, "COOL!", "red")
				goAction = function()
					Heist.send("cool")
				end
			else
				c.line.Text = `🔩 Drilling {math.floor((tonumber(v.progress) or 0) * 100)}%`
			end
		elseif v.carrying then
			c.line.Text = "🚐 Throw it in the van"
		elseif (v.left or 0) > 0 then
			c.line.Text = "💰 Grab a bag"
		else
			c.line.Text = "🚐 Get in and drive!"
		end
	end
	return api
end

---------------------------------------------------------------------------------------------------
-- The end of the heist: what it paid, exactly.

local prizeOpen: Instance? = nil -- (the last end card: gone once the next heist rolls out)
local prizeDone: (() -> ())? = nil
local function prizeCard(ctx: any, got: any, done: () -> ())
	prizeDone = done
	local d = Heists.BY_ID[got.heist] or Heists.LIST[1]
	if got.busted or got.lost then
		prizeOpen = Jackpot.show(ctx, {
			head = if got.busted then "BUSTED!" else "THE TRAIL WENT COLD",
			banner = Jackpot.BANNER.silver,
			hero = {
				draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
					local size = math.min(h - 10, 140)
					local disc = Ui.new("Frame", { Name = "Bust", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.56), Size = UDim2.fromOffset(size, size), BackgroundColor3 = Ui.WHITE, ZIndex = 5, Parent = box }, {
						Ui.round(),
						Ui.stroke(5, INK),
						Ui.gradient("#8fa3c4", "#4a5b7a"),
					})
					drawBag(disc, math.floor(size * 0.62), UDim2.fromScale(0.5, 0.52), 6)
					-- (A red line through the bag: the take's gone.)
					Ui.new("Frame", { Name = "Cross", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.new(0.9, 0, 0, math.max(6, size * 0.07)), Rotation = -30, BackgroundColor3 = RED, ZIndex = 10, Parent = disc }, { Ui.round(), Ui.stroke(2, INK) })
					return nil
				end,
				name = "TAKE LOST",
			},
			button = "OK",
			sound = function()
				pcall(Sfx.play, "arcade-bump", { volume = 0.2, speed = 0.6 })
			end,
		}, done)
		return
	end
	local tiles = {}
	if (tonumber(got.coins) or 0) > 0 then
		table.insert(tiles, { pic = "coin", value = got.coins })
	end
	if (tonumber(got.xp) or 0) > 0 then
		table.insert(tiles, xpTile(got.xp))
	end
	if (tonumber(got.gems) or 0) > 0 then
		table.insert(tiles, { pic = "bucks", value = got.gems })
	end
	-- (Part 4's prizes: a new title, the Gold Bag badge, the Bullion on the hero spot.)
	if type(got.title) == "string" then
		table.insert(tiles, { pic = "title", emoji = if got.title == "Diamond Hands" then "💎" else "💰", words = string.upper(got.title), weight = 1.8 })
	end
	if got.badge == true then
		table.insert(tiles, { pic = "title", emoji = "💰", words = "GOLD BAG", weight = 1.8 })
	end
	local car = if type(got.car) == "string" then got.car else nil
	prizeOpen = Jackpot.show(ctx, {
		head = if got.owed then "YOUR CREW GOT AWAY!" elseif (tonumber(got.bags) or 0) > 0 then "CLEAN GETAWAY!" else "GOT AWAY!",
		banner = Jackpot.BANNER.gold,
		cars = if car then { car } else nil,
		hero = if car then nil else {
			draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
				local size = math.min(h - 10, 150)
				drawBag(box, size, UDim2.fromScale(0.5, 0.56), 5)
				return nil
			end,
			name = `{got.bags or 0}/{got.total or d.bags}`,
		},
		tiles = tiles,
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

---------------------------------------------------------------------------------------------------

local NOTES = {
	jam = "🔥 The drill jammed! Tap COOL",
	alarm = "🚨 Alarm! The police are on their way",
	open = "💰 The vault's open! Carry the bags to the van",
	hacked = "🔌 Alarm panel hacked! Now drill the vault",
	hackedLoop = "🔌 Panel hacked! Loop the cameras, then drill",
	panel = "🔌 Hack the alarm panel first",
	wait = "⏱ Lie low a while before the next job",
	busy = "🏦 Another crew's on that bank right now",
	full = "👥 That crew's full",
	locked = "🔒 Not yet",
	crew = "👥 You're already in a crew",
	gone = "👥 That crew already left",
	disband = "👥 The crew broke up",
	loop = "📺 Cameras looped! They're blind for a while",
	guard = "👮 A guard saw you! The alarm's going off",
	camera = "📷 A camera saw you! The alarm's going off",
	laser = "🔴 You hit a laser! The alarm's going off",
	key = "🔑 Key turned! Turn the other one together",
	hackedKeys = "🔌 Panel hacked! Jump the lasers to the keys",
	keysFirst = "🔑 Turn both keys at the same time",
}

function HeistHud.start(ctx: any)
	local player = Players.LocalPlayer
	local card = HeistHud.make(ctx.gui, ctx)
	Heist.start()
	Heist.onTable = function(info: any)
		pcall(planCard, ctx, info)
	end
	local hackSeen: number? = nil
	RunService.RenderStepped:Connect(function()
		local v = Heist.view()
		local ok, err = pcall(card.update, v)
		if not ok then
			warn(`[Cartopia] heist card: {err}`)
		end
		-- The wires go once the panel's hacked (by anyone) or the heist's over.
		if wiresOpen and wiresOpen.Parent and (not v or v.hacked or v.phase ~= "inside") then
			Kit.dismiss(wiresOpen)
			wiresOpen = nil
		end
		-- The wires come up when the panel's prompt is pressed (once each time).
		local seed = v and v.hacking
		if type(seed) == "number" and seed ~= hackSeen then
			hackSeen = seed
			pcall(wiresCard, ctx, seed)
		elseif seed == nil then
			hackSeen = nil
		end
	end)
	local seenNote = player:GetAttribute("HeistNote")
	player:GetAttributeChangedSignal("HeistNote"):Connect(function()
		local raw = player:GetAttribute("HeistNote")
		if raw == seenNote or type(raw) ~= "string" then
			return
		end
		seenNote = raw
		local what = string.match(raw, "^%d+|(.*)$")
		if what == "roll" then
			-- (Last heist's end card, if it's still up.)
			if prizeOpen and prizeOpen.Parent and not Kit.closing(prizeOpen) then
				Kit.dismiss(prizeOpen)
				local f = prizeDone
				if f then
					pcall(f)
				end
			end
			prizeOpen, prizeDone = nil, nil
			local Prefs = require(script.Parent.Parent.Prefs) :: any
			if Prefs.loaded and not Prefs.seen("heist") then
				Prefs.seeTip("heist")
				ctx.toast("🔌 Hack the panel, 🔩 drill the vault, 💰 carry the bags to the van, then lose the police!")
			end
		elseif what and NOTES[what] then
			ctx.toast(NOTES[what])
		end
	end)
	local seenPrize = player:GetAttribute("HeistPrize")
	player:GetAttributeChangedSignal("HeistPrize"):Connect(function()
		local raw = player:GetAttribute("HeistPrize")
		if raw == seenPrize or type(raw) ~= "string" then
			return
		end
		seenPrize = raw
		local json = string.match(raw, "^%d+|(.*)$")
		if not json then
			return
		end
		local ok, got = pcall(HttpService.JSONDecode, HttpService, json)
		if not ok or type(got) ~= "table" then
			return
		end
		if not got.busted and not got.lost then
			pcall(Sfx.coins)
		end
		Kit.push(ctx, "heistPrize", 0, function(done)
			prizeCard(ctx, got, done)
		end)
	end)
end

-- (Previews.)
HeistHud._planCard = planCard
HeistHud._prizeCard = prizeCard
HeistHud._wiresCard = wiresCard

return HeistHud
