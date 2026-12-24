--!strict
-- Taxi shifts on the HUD (client/Taxi is the world, server/Jobs runs the shift, shared/Jobs the
-- rules). No HUD button (Kegan, 2026-12-23: fewer buttons): one card in the top-centre stack
-- (client/RacewayHud.layout), only while on a shift:
--   - between fares: ON SHIFT, your rank and how many fares to the next, and that rank's prize;
--   - a pickup: who's waiting (the fare's kind on its badge), at which shop, what they say, your
--     streak and what the fare pays at five stars;
--   - a ride: where to, the meter running down, the stars you'd get arriving now (they drop as
--     time runs on and with every bump) and the exact coins they'd pay;
--   - paid: the stars, the coins, XP (and gems) it paid and a line of the rider's story; or what
--     went wrong (out of time, lost the car, the rider gave up waiting or jumped out).
-- Two small round buttons on it: ⏭ hand this fare back, ✕ end the shift (each asks once more).
-- A new taxi rank brings the Jackpot card with its exact prize (gems, the title, the gold roof
-- light, the paint, the Meridian Cab).
--
-- Courier shifts (jobs build 2, shared/Courier) use the same card in post-office red: the delivery's
-- kind and what's in the box, the drops made on a parcel route, how hot the food is, the cracks in
-- a fragile load; and their own rank card (the gold parcel rack, Express Stripe paint, the Parcel
-- Rocket).

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Jobs = require(Shared:WaitForChild("Jobs")) :: any
local Courier = require(Shared:WaitForChild("Courier")) :: any
local store = require(Shared:WaitForChild("Game"):WaitForChild("store")) :: any
local Ui = require(script.Parent.Parent.Ui)
local Motion = require(script.Parent.Parent.Motion) :: any
local RacewayHud = require(script.Parent.Parent.RacewayHud) :: any
local Taxi = require(script.Parent.Parent.Taxi) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any
local Kit = require(script.Parent.Kit)
local Jackpot = require(script.Parent.Jackpot) :: any

local TaxiHud = {}

local W, H = 332, 132
local PAD = 12
local BTN = 30
-- (The buttons' boxes: their raised faces sit their drop (3) above, so the faces centre on the badge.)
local BTN_Y = 9 + (32 - BTN) // 2 + 3
local INK = Color3.fromHex("#10131c")
local GOLD = Color3.fromHex("#ffd23f")
local YELLOW = Color3.fromHex("#fdd835")
local RED = Color3.fromHex("#ff5a6e")
local SOFT = Color3.fromHex("#dfe9ff")
local PAID_SECS = 5
local NOTE_SECS = 3.5

local NOTES = {
	late = { "⏰", "OUT OF TIME", "The meter ran out. No pay this time." },
	lost = { "💨", "LOST THEM", "The car got away. No pay this time." },
	gone = { "🙋", "THEY TOOK ANOTHER CAB", "They got tired of waiting. Here's a new fare." },
	wanted = { "🚨", "YOUR RIDER JUMPED OUT", "Nobody rides with the police on your tail." },
	nopay = { "🤔", "TOO QUICK TO BE TRUE", "That fare didn't count." },
	broke = { "💔", "IT BROKE", "Three cracks and it's broken. No pay." },
}
-- (A courier's own words for the same.)
local CNOTES = {
	late = { "⏰", "OUT OF TIME", "The clock ran out. No pay this time." },
	nopay = { "🤔", "TOO QUICK TO BE TRUE", "That delivery didn't count." },
}
local POST = Color3.fromHex("#e53935")

local function level(): number
	local ok, s = pcall(function()
		return store.useGame.getState()
	end)
	return if ok and s then tonumber(s.level) or 1 else 1
end

local function clock(t: number): string
	local s = math.max(0, math.ceil(t))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- The XP tile's own picture (as the police chase's card).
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

-- The roof light as it sits on the car: yellow (gold from rank 5) with TAXI on it, a checker band.
local function drawLight(face: Instance, size: number, at: UDim2, z: number)
	local w, h = math.floor(size * 1.5), math.floor(size * 0.62)
	local box = Ui.new("Frame", { Name = "Light", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(w, h), BackgroundColor3 = Color3.fromHex("#ffc928"), ZIndex = z, Parent = face }, {
		Ui.new("UICorner", { CornerRadius = UDim.new(0, math.floor(h * 0.3)) }),
		Ui.stroke(3, INK),
		Ui.gradient("#fff3b0", "#ffb300"),
	})
	Ui.text({ Text = "★ TAXI ★", TextSize = math.floor(h * 0.5), TextColor3 = INK, Size = UDim2.new(1, 0, 0.78, 0), ZIndex = z + 1, Parent = box })
	local band = Ui.new("Frame", { Name = "Band", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -3), Size = UDim2.new(1, -10, 0, math.max(4, math.floor(h * 0.16))), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ClipsDescendants = true, ZIndex = z + 1, Parent = box })
	for i = 0, 11, 2 do
		Ui.new("Frame", { Position = UDim2.fromScale(i / 12, 0), Size = UDim2.fromScale(1 / 12, 1), BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = z + 2, Parent = band })
	end
end

-- The gold parcel rack as it sits on the car: gold rails, a gold-wrapped parcel with a red ribbon.
local function drawRack(face: Instance, size: number, at: UDim2, z: number)
	local w, h = math.floor(size * 1.6), math.floor(size * 1.0)
	local holder = Ui.new("Frame", { Name = "Rack", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, ZIndex = z, Parent = face })
	local rail = math.max(5, math.floor(h * 0.13))
	Ui.new("Frame", { Name = "Rail", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -math.floor(h * 0.08)), Size = UDim2.new(1, 0, 0, rail), BackgroundColor3 = Ui.WHITE, ZIndex = z + 1, Parent = holder }, {
		Ui.new("UICorner", { CornerRadius = UDim.new(0, rail // 2) }),
		Ui.stroke(2.5, INK),
		Ui.gradient("#fff3b0", "#e0a000"),
	})
	for _, fx in { 0.14, 0.86 } do
		Ui.new("Frame", { Name = "Foot", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(fx, 1), Size = UDim2.fromOffset(math.floor(rail * 1.2), math.floor(h * 0.12)), BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = z, Parent = holder })
	end
	local bw, bh = math.floor(w * 0.62), math.floor(h * 0.62)
	local box = Ui.new("Frame", { Name = "Parcel", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -math.floor(h * 0.08) - rail + 2), Size = UDim2.fromOffset(bw, bh), BackgroundColor3 = Ui.WHITE, ZIndex = z + 2, Parent = holder }, {
		Ui.new("UICorner", { CornerRadius = UDim.new(0, 5) }),
		Ui.stroke(3, INK),
		Ui.gradient("#ffe58a", "#f0a800"),
	})
	Ui.new("Frame", { Name = "Ribbon", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0, math.max(5, math.floor(bw * 0.14)), 1, 0), BackgroundColor3 = Color3.fromHex("#e53935"), BorderSizePixel = 0, ZIndex = z + 3, Parent = box })
	Ui.new("Frame", { Name = "Ribbon2", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, math.max(5, math.floor(bh * 0.16))), BackgroundColor3 = Color3.fromHex("#e53935"), BorderSizePixel = 0, ZIndex = z + 3, Parent = box })
end

-- The rank reached, big, for the card's hero (no car).
local function drawRank(rank: number, courier: boolean?): (box: Frame, w: number, h: number) -> RBXScriptConnection?
	return function(box: Frame, w: number, h: number): RBXScriptConnection?
		local size = math.min(h - 10, 150)
		local disc = Ui.new("Frame", { Name = "Rank", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.58), Size = UDim2.fromOffset(size, size), BackgroundColor3 = Ui.WHITE, ZIndex = 5, Parent = box }, {
			Ui.round(),
			Ui.stroke(5, INK),
			if courier then Ui.gradient("#ff8a80", "#d32f2f") else Ui.gradient("#ffe36b", "#f5a312"),
		})
		Ui.text({ Text = if courier then "📦" else "🚕", TextSize = math.floor(size * 0.36), Position = UDim2.fromScale(0, 0.1), Size = UDim2.new(1, 0, 0.36, 0), ZIndex = 6, Parent = disc })
		Ui.text({ Text = tostring(rank), TextSize = math.floor(size * 0.42), Stroke = 4, StrokeColor = INK, Position = UDim2.fromScale(0, 0.44), Size = UDim2.new(1, 0, 0.44, 0), ZIndex = 6, Parent = disc })
		return nil
	end
end

-- A new rank's card: everything it brought, exactly.
local function rankCard(ctx: any, got: any, done: () -> ())
	local rank = tonumber(got.ranked) or tonumber(got.rank) or 1
	local courier = got.kind == "courier"
	local tiles = {}
	if (tonumber(got.rankGems) or 0) > 0 then
		table.insert(tiles, { pic = "bucks", value = got.rankGems })
	end
	if type(got.title) == "string" then
		table.insert(tiles, { pic = "title", emoji = if courier then "📦" else "🚕", words = string.upper(got.title), weight = 1.8 })
	end
	if got.light and courier then
		table.insert(tiles, {
			pic = "rack",
			label = "GOLD RACK",
			weight = 1.4,
			colors = { "#ffe36b", "#f5a312", "#b8680a" },
			draw = function(face: Frame, size: number, at: UDim2): RBXScriptConnection?
				drawRack(face, size, at, 5)
				return nil
			end,
		})
	elseif got.light then
		table.insert(tiles, {
			pic = "light",
			label = "GOLD LIGHT",
			weight = 1.4,
			colors = { "#ffe36b", "#f5a312", "#b8680a" },
			draw = function(face: Frame, size: number, at: UDim2): RBXScriptConnection?
				drawLight(face, size, at, 5)
				return nil
			end,
		})
	end
	if type(got.skin) == "string" then
		table.insert(tiles, { pic = "skin", emoji = if courier then "⚡" else "🏁", words = if courier then "EXPRESS STRIPE PAINT" else "CHECKERED CAB PAINT", weight = 1.8 })
	end
	Jackpot.show(ctx, {
		head = if courier then `COURIER RANK {rank}!` else `TAXI RANK {rank}!`,
		banner = Jackpot.BANNER.gold,
		cars = if type(got.car) == "string" then { got.car } else nil,
		hero = if type(got.car) == "string" then nil else { draw = drawRank(rank, courier), name = `RANK {rank} OF {Jobs.TOP_RANK}` },
		tiles = tiles,
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

---------------------------------------------------------------------------------------------------
-- The card.

type Card = {
	shadow: Frame,
	face: any,
	badge: Frame,
	icon: TextLabel,
	name: TextLabel,
	line: TextLabel,
	say: TextLabel,
	meter: Frame,
	fill: Frame,
	fillGrad: UIGradient,
	time: TextLabel,
	stars: TextLabel,
	starRow: Frame,
	starLabels: { TextLabel },
	pay: Frame,
	payText: TextLabel,
	skip: any,
	skipText: TextLabel,
	stop: any,
	stopText: TextLabel,
	band: Frame,
	stripes: Frame,
}

-- A small round button on the card (⏭ or ✕); grows to ask "SKIP?" / "END?" before it acts. (Its
-- raised face sits its drop above its box: put down so the face centres on the badge's line.)
local function roundButton(face: Instance, name: string, glyph: string, x: number, color: string): (any, TextLabel, any)
	local shadow, bface = Ui.shadowed({ Name = name, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, x, 0, BTN_Y), Size = UDim2.fromOffset(BTN, BTN), ZIndex = 23, Parent = face }, { radius = BTN // 2, stroke = 2.5, drop = 3, color = Color3.fromHex(color), class = "TextButton" })
	bface.AutoButtonColor = false
	bface.Text = ""
	local label = Ui.text({ Name = "Glyph", Text = glyph, TextSize = 16, Body = true, Weight = "heavy", Stroke = 2, StrokeColor = INK, Size = UDim2.fromScale(1, 1), ZIndex = 24, Parent = bface })
	return shadow, label, bface
end

local function build(root: Instance): Card
	local shadow, face = Ui.shadowed({ Name = "JobCard", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(W, H), Visible = false, ZIndex = 20, Parent = root }, { radius = 18, stroke = 2.5, drop = 4, colors = "navy" })
	face.ClipsDescendants = true
	-- The cab's checker band along the bottom edge.
	local band = Ui.new("Frame", { Name = "Checker", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 7), BackgroundColor3 = YELLOW, BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 21, Parent = face })
	for i = 0, 40 do
		if i % 2 == 0 then
			Ui.new("Frame", { Position = UDim2.fromOffset(i * 9, 0), Size = UDim2.fromOffset(9, 7), BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 22, Parent = band })
		end
	end
	-- (A courier's: post-office red and white stripes, slanted.)
	local stripes = Ui.new("Frame", { Name = "Stripes", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 7), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ClipsDescendants = true, Visible = false, ZIndex = 21, Parent = face })
	for i = 0, 24 do
		Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(i * 16, 3), Size = UDim2.fromOffset(8, 20), Rotation = 35, BackgroundColor3 = POST, BorderSizePixel = 0, ZIndex = 22, Parent = stripes })
	end
	-- The fare's badge (its kind's icon on a yellow disc), then the rider's name.
	local badge = Ui.new("Frame", { Name = "Badge", Position = UDim2.fromOffset(PAD, 9), Size = UDim2.fromOffset(32, 32), BackgroundColor3 = YELLOW, ZIndex = 22, Parent = face }, {
		Ui.round(),
		Ui.stroke(2.5, INK),
	})
	local icon = Ui.text({ Name = "Icon", Text = "🚕", TextSize = 19, Size = UDim2.fromScale(1, 1), ZIndex = 23, Parent = badge })
	local nameX = PAD + 32 + 8
	local name = Ui.text({ Name = "Name", Text = "", TextSize = 22, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Stroke = 2, StrokeColor = INK, Position = UDim2.fromOffset(nameX, 9), Size = UDim2.new(1, -(nameX + PAD + BTN * 2 + 8), 0, 32), ZIndex = 22, Parent = face })
	local line = Ui.text({ Name = "Line", Text = "", TextSize = 17, Body = true, Weight = "heavy", TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(PAD, 46), Size = UDim2.new(1, -PAD * 2, 0, 22), ZIndex = 22, Parent = face })
	local say = Ui.text({ Name = "Say", Text = "", TextSize = 16, Body = true, TextColor3 = SOFT, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(PAD, 69), Size = UDim2.new(1, -PAD * 2, 0, 20), ZIndex = 22, Parent = face })
	-- The bottom row: the meter (or rank bar) with its time, the stars, the pay.
	local payW = 108
	local meter = Ui.new("Frame", { Name = "Meter", Position = UDim2.fromOffset(PAD, 94), Size = UDim2.new(1, -(PAD * 2 + payW + 8), 0, 24), BackgroundColor3 = Color3.fromHex("#0b1226"), ClipsDescendants = true, ZIndex = 22, Parent = face }, {
		Ui.round(),
		Ui.stroke(2, Color3.fromHex("#0b1226")),
	})
	local fill = Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 23, Parent = meter }, { Ui.round() })
	local fillGrad = Ui.new("UIGradient", { Color = ColorSequence.new(Color3.fromHex("#7dffb0"), Color3.fromHex("#22b45a")), Parent = fill })
	local time = Ui.text({ Name = "Time", Text = "", TextSize = 16, Stroke = 2, StrokeColor = INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.5, -10, 1, 0), ZIndex = 24, Parent = meter })
	local stars = Ui.text({ Name = "Stars", Text = "", TextSize = 17, Body = true, Weight = "heavy", TextColor3 = GOLD, Stroke = 2, StrokeColor = INK, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.new(0.5, -10, 1, 0), ZIndex = 24, Parent = meter })
	-- The stars: five, gold when lit, slate when not (as the police chase's).
	local starRow = Ui.new("Frame", { Name = "StarRow", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -3, 0.5, 0), Size = UDim2.fromOffset(5 * 17 + 10, 18), BackgroundColor3 = Color3.fromHex("#0b1226"), BackgroundTransparency = 0.15, ZIndex = 24, Parent = meter }, { Ui.round() })
	local starLabels = {}
	for i = 1, 5 do
		starLabels[i] = Ui.text({ Name = `Star{i}`, Text = "★", TextSize = 17, Body = true, Weight = "heavy", TextColor3 = GOLD, Position = UDim2.fromOffset(5 + (i - 1) * 17, 0), Size = UDim2.fromOffset(17, 18), ZIndex = 25, Parent = starRow })
	end
	local pay, pface = Ui.shadowed({ Name = "Pay", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -PAD, 0, 94), Size = UDim2.fromOffset(payW, 24), ZIndex = 22, Parent = face }, { radius = 12, stroke = 2, drop = 2, color = Color3.fromHex("#2fae58") })
	Ui.gradient("#3fc46a", "#23924a").Parent = pface
	local payText = Ui.text({ Name = "Amount", Text = "", TextSize = 16, Stroke = 2, StrokeColor = INK, Size = UDim2.fromScale(1, 1), ZIndex = 23, Parent = pface })
	local skip, skipText = roundButton(face, "Skip", "⏭", -(PAD + BTN + 6), "#5a6fa8")
	local stop, stopText = roundButton(face, "End", "✕", -PAD, "#e2475b")
	return {
		shadow = shadow,
		face = face,
		badge = badge,
		icon = icon,
		name = name,
		line = line,
		say = say,
		meter = meter,
		fill = fill,
		fillGrad = fillGrad,
		time = time,
		stars = stars,
		starRow = starRow,
		starLabels = starLabels,
		pay = pay,
		payText = payText,
		skip = skip,
		skipText = skipText,
		stop = stop,
		stopText = stopText,
		band = band,
		stripes = stripes,
	}
end

-- Sets the pay chip's words and fits it to them.
local function setPay(c: Card, text: string)
	if c.payText.Text ~= text then
		c.payText.Text = text
		local w = math.clamp(Ui.textWidth(text, 16) + 22, 84, 150)
		c.pay.Size = UDim2.fromOffset(w, 24)
		c.meter.Size = UDim2.new(1, -(PAD * 2 + w + 8), 0, 24)
	end
end

-- The five stars lit to n (nil: hidden, the words label shows instead).
local function setStars(c: Card, n: number?)
	c.starRow.Visible = n ~= nil
	-- (The words stop short of the stars; with none they have the whole meter.)
	c.time.Size = if n then UDim2.new(1, -(10 + 5 * 17 + 10 + 3 + 6), 1, 0) else UDim2.new(1, -20, 1, 0)
	if n then
		c.stars.Text = ""
		for i, l in c.starLabels do
			l.TextColor3 = if i <= n then GOLD else Color3.fromHex("#4a5672")
		end
	end
end

-- The card's height: one more line for a rider's story (paid), the bottom row moving down.
local function setTall(c: Card, tall: boolean)
	local extra = if tall then 20 else 0
	local grew = c.shadow.Size.Y.Offset ~= H + extra
	c.shadow.Size = UDim2.fromOffset(W, H + extra)
	-- (Taller or shorter: the cards under it in the top stack move with it.)
	if grew then
		task.defer(RacewayHud.layout)
	end
	c.say.Size = UDim2.new(1, -PAD * 2, 0, 20 + extra)
	c.say.TextWrapped = tall
	c.say.TextTruncate = if tall then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd
	c.say.TextYAlignment = Enum.TextYAlignment.Top
	c.meter.Position = UDim2.fromOffset(PAD, 94 + extra)
	c.pay.Position = UDim2.new(1, -PAD, 0, 94 + extra)
end

-- Shows or hides the pay chip (the meter takes the whole row without it).
local function showPay(c: Card, on: boolean)
	if c.pay.Visible ~= on then
		c.pay.Visible = on
		if on then
			local text = c.payText.Text
			c.payText.Text = ""
			setPay(c, text)
		else
			c.meter.Size = UDim2.new(1, -PAD * 2, 0, 24)
		end
	end
end

local function meterColors(c: Card, top: string, bottom: string)
	c.fillGrad.Color = ColorSequence.new(Color3.fromHex(top), Color3.fromHex(bottom))
end

---------------------------------------------------------------------------------------------------

function TaxiHud.make(root: Instance, ctx: any): any
	local c = build(root)
	local shown = false
	local paid: any = nil
	local paidUntil = 0
	local note: { string }? = nil
	local noteUntil = 0
	local saying: string? = nil
	local sayUntil = 0
	local lastJob: any = nil
	local asking: string? = nil -- "skip" / "end": the button asking once more
	local askUntil = 0
	local function ask(which: string)
		if asking == which and os.clock() < askUntil then
			asking = nil
			Taxi.send(if which == "end" then "end" else "skip")
			pcall(Sfx.click)
			return
		end
		asking, askUntil = which, os.clock() + 3
		pcall(Sfx.click)
	end
	local function hookButton(b: any, which: string)
		local face = b:FindFirstChildWhichIsA("TextButton", true) or b
		if face:IsA("GuiButton") then
			face.Activated:Connect(function()
				ask(which)
			end)
		end
	end
	hookButton(c.skip, "skip")
	hookButton(c.stop, "end")
	local function say(text: string, secs: number?)
		saying, sayUntil = text, os.clock() + (secs or 4)
	end
	local api = {}
	api._ask = ask
	-- A paid fare: the card shows what it paid for a few seconds.
	function api.paid(got: any)
		paid, paidUntil = got, os.clock() + PAID_SECS
		note = nil
		pcall(Motion.pop, c.shadow, 0.25, 1.08)
		pcall(Sfx.coins)
	end
	function api.note(what: string)
		local j = lastJob
		local courier = (j and j.kind == "courier") or Taxi.state().kind == "courier"
		local n = (courier and CNOTES[what]) or NOTES[what]
		if n then
			note, noteUntil = n, os.clock() + NOTE_SECS
			paid = nil
			pcall(Sfx.play, "arcade-bump", { volume = 0.18, speed = 0.7 })
			return
		end
		if courier and j then
			if what == "picked" then
				say(`📦 Got it! {j.item or ""}`, 4)
				pcall(Sfx.play, "arcade-ding", { volume = 0.2 })
			elseif what == "bump" then
				if j.twist == "fragile" then
					say(`💥 Crack! {math.min(Courier.CRACKS, (j.bumps or 0) + 1)} of {Courier.CRACKS}. Careful!`, 3)
				else
					say("💥 Careful with the load!", 3)
				end
				pcall(Motion.pop, c.shadow, 0.18, 1.04)
			elseif string.sub(what, 1, 5) == "stop:" then
				local k = tonumber(string.sub(what, 6)) or 1
				say(`📦 Dropped {k} of {#j.to}. On to the next!`, 3)
				pcall(Sfx.play, "arcade-ding", { volume = 0.2 })
			end
			return
		end
		local r = j and Taxi.rider(j.rider)
		if what == "picked" and r then
			say(`"{r.hello}"`, 6)
			pcall(Sfx.play, "arcade-ding", { volume = 0.2 })
		elseif what == "bump" then
			say(`"{Jobs.BUMP[math.random(#Jobs.BUMP)]}"`, 3)
			pcall(Motion.pop, c.shadow, 0.18, 1.04)
		elseif what == "snap" then
			say("📸 Snap! The paparazzi got a photo", 3)
		elseif what == "saw" then
			local m = j and Jobs.landmark(j.landmark)
			say(`📸 "Wow, the {if m then m.name else "sights"}!" Tourist bonus`, 4)
			pcall(Sfx.play, "arcade-ding", { volume = 0.2, speed = 1.2 })
		elseif string.sub(what, 1, 5) == "stop:" then
			local k = tonumber(string.sub(what, 6)) or 1
			say(`👋 Drop-off {k} of {if j then #j.to else 3}. "Thanks! See you!"`, 4)
			pcall(Sfx.play, "arcade-ding", { volume = 0.2 })
		end
	end
	function api.update(s: any)
		local on = s.shift ~= nil and not Kit.menuOpen(ctx)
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
		local now = os.clock()
		local j = s.job
		if j and (not lastJob or lastJob.id ~= j.id) then
			-- (A new fare: nothing left over from the last one.)
			saying = nil
			pcall(Sfx.notify)
		end
		lastJob = j
		if asking and now >= askUntil then
			asking = nil
		end
		-- The buttons: ⏭ only with a fare; each grows into its question when tapped once.
		local hasFare = j ~= nil
		c.skip.Visible = hasFare
		local function setButton(b: any, label: TextLabel, which: string, glyph: string, words: string, x: number)
			local open = asking == which
			local w = if open then Ui.textWidth(words, 15) + 20 else BTN
			b.Size = UDim2.fromOffset(w, BTN)
			label.Text = if open then words else glyph
			label.TextSize = if open then 15 else 16
			return x - w - 6
		end
		local x = -PAD
		local edge = setButton(c.stop, c.stopText, "end", "✕", "END SHIFT?", x)
		c.stop.Position = UDim2.new(1, x, 0, BTN_Y)
		if hasFare then
			c.skip.Position = UDim2.new(1, edge, 0, BTN_Y)
			edge = setButton(c.skip, c.skipText, "skip", "⏭", if s.kind == "courier" then "NEW JOB?" else "NEW FARE?", edge)
		end
		local nameX = PAD + 32 + 8
		c.name.Size = UDim2.new(1, -(nameX - edge) - 6, 0, 32)
		local courier = s.kind == "courier"
		c.band.Visible = not courier
		c.stripes.Visible = courier
		c.badge.BackgroundColor3 = if courier then POST else YELLOW
		-- What the card shows.
		if paid and now < paidUntil and paid.kind == "courier" then
			local t = Courier.BY_TYPE[paid.twist]
			c.icon.Text = "✅"
			c.name.Text = "DELIVERED!"
			c.line.Text = `{if t then t.icon else "📦"} {paid.item or ""}  +{paid.xp} XP`
			local sayText = "Thanks for the speedy delivery!"
			if paid.drops then
				sayText = if paid.late then `{paid.drops} of {paid.of} dropped before the clock ran out` else `All {paid.of} drops made on time: bonus!`
			elseif paid.heat then
				sayText = `Arrived {math.floor(paid.heat * 100 + 0.5)}% hot`
			elseif paid.cracks then
				sayText = if paid.cracks == 0 then "Not a scratch on it!" else `Arrived with {paid.cracks} crack{if paid.cracks == 1 then "" else "s"}`
			end
			c.say.Text = sayText
			c.time.Text = if (paid.tip or 0) > 0 then `Tip +{Ui.commas(paid.tip)}` else ""
			setStars(c, tonumber(paid.stars) or 1)
			setTall(c, false)
			showPay(c, true)
			c.fill.Size = UDim2.fromScale(1, 1)
			meterColors(c, "#ffe36b", "#f5a312")
			setPay(c, `💰 {Ui.commas(paid.coins or 0)}`)
			return
		end
		if paid and now < paidUntil then
			local r = Taxi.rider(paid.rider)
			c.icon.Text = "✅"
			c.name.Text = "PAID!"
			c.line.Text = `"{Jobs.THANKS[(paid.done or 1) % #Jobs.THANKS + 1]}"  +{paid.xp} XP` .. (if (paid.gems or 0) > 0 then `  💎 {paid.gems}` else "")
			c.say.Text = `{r.name}: "{paid.story or ""}"`
			c.time.Text = if (paid.tip or 0) > 0 then `Tip +{Ui.commas(paid.tip)}` else ""
			setStars(c, tonumber(paid.stars) or 1)
			setTall(c, true)
			showPay(c, true)
			c.fill.Size = UDim2.fromScale(1, 1)
			meterColors(c, "#ffe36b", "#f5a312")
			setPay(c, `💰 {Ui.commas(paid.coins or 0)}`)
			return
		end
		paid = nil
		setTall(c, false)
		showPay(c, true)
		if note and now < noteUntil then
			c.icon.Text = note[1]
			c.name.Text = note[2]
			c.line.Text = note[3]
			c.say.Text = ""
			c.time.Text = ""
			c.stars.Text = ""
			setStars(c, nil)
			c.fill.Size = UDim2.fromScale(0, 1)
			setPay(c, "💰 0")
			return
		end
		note = nil
		local lv = level()
		if courier then
			-- Between deliveries: your courier rank, the next one and its prize.
			if not j then
				local rank = s.crank or 1
				local nextAt = Jobs.nextAt(rank)
				local done = s.cdone or 0
				c.icon.Text = "📦"
				c.name.Text = "ON SHIFT"
				c.line.Text = "Finding you a delivery..."
				local prize = Jobs.COURIER_PRIZES[rank + 1]
				local what = ""
				if prize then
					what = if prize.car then "the Parcel Rocket" elseif prize.title then `the {prize.title} title` elseif prize.light then "a gold parcel rack" elseif prize.skin then "Express Stripe paint" elseif prize.gems then `💎 {prize.gems}` else ""
				end
				c.say.Text = if nextAt then `Rank {rank + 1} wins {what}` else `Top rank: {Jobs.COURIER_NAMES[rank]}`
				if nextAt then
					local from = Jobs.RANK_AT[rank]
					c.fill.Size = UDim2.fromScale(math.clamp((done - from) / math.max(1, nextAt - from), 0, 1), 1)
					c.time.Text = `{done - from}/{nextAt - from} deliveries`
				else
					c.fill.Size = UDim2.fromScale(1, 1)
					c.time.Text = `{done} deliveries`
				end
				meterColors(c, "#b48bff", "#7a4cf0")
				c.stars.Text = `Rank {rank}`
				setStars(c, nil)
				showPay(c, false)
				return
			end
			local t = Taxi.target(j)
			local kind = Courier.BY_TYPE[j.twist] or Courier.TYPES[1]
			local dailyTag = if j.daily then "  2x" else ""
			c.icon.Text = kind.icon
			c.name.Text = string.upper(kind.name)
			local made = #(j.done or {})
			if j.phase == "pickup" then
				local where = if t then t.name else "the pickup"
				c.line.Text = if j.twist == "freight" then `⚓ Pick up at the harbour: {where}` elseif j.twist == "farm" then `🚜 Pick up at {where}` else `📍 Pick up at {where}`
				c.say.Text = if saying and now < sayUntil then saying else `{j.item or kind.name}: {kind.line}`
				c.time.Text = if (j.streak or 0) > 0 then `🔥 {j.streak} in a row` else "Drive through the ring"
				setStars(c, nil)
				c.fill.Size = UDim2.fromScale(1, 1)
				meterColors(c, "#5ad1ff", "#2f6bff")
				local p = Courier.pay(j, 5, j.streak or 0, lv, j.daily == true, { drops = #j.to, ontime = true, heat = 1, cracks = 0 })
				setPay(c, `💰 {Ui.commas(p.coins)}{dailyTag}`)
				return
			end
			local took = workspace:GetServerTimeNow() - (j.rideAt or 0)
			local left = (j.limit or 60) - took
			local starsNow = Jobs.stars(math.max(0, took), j.limit or 60, j.bumps or 0)
			if j.any then
				c.line.Text = `📦 {made} of {#j.to} dropped. Next: {if t then t.name else ""}`
			else
				c.line.Text = `🏁 To {if t then t.name else "the door"}`
			end
			local heat = if j.twist == "food" then Courier.heat(math.max(0, took), j.limit or 60) else nil
			if saying and now < sayUntil then
				c.say.Text = saying
			elseif heat then
				c.say.Text = `{if heat > 0.66 then "🔥 Piping hot" elseif heat > 0.33 then "♨️ Still warm" else "🧊 Going cold"}: {j.item or ""}`
			elseif j.twist == "fragile" then
				c.say.Text = `{j.item or "Fragile"}: {j.bumps or 0} of {Courier.CRACKS} cracks`
			else
				c.say.Text = `{j.item or kind.name}: {kind.line}`
			end
			c.time.Text = `⏱ {clock(left)}`
			setStars(c, starsNow)
			local f = math.clamp(left / math.max(1, j.limit or 60), 0, 1)
			c.fill.Size = UDim2.fromScale(f, 1)
			if f > 0.45 then
				meterColors(c, "#7dffb0", "#22b45a")
			elseif f > 0.15 then
				meterColors(c, "#ffe36b", "#f5a312")
			else
				meterColors(c, "#ff8a8a", "#ff2b3c")
			end
			local p = Courier.pay(j, starsNow, j.streak or 0, lv, j.daily == true, { drops = #j.to, ontime = true, heat = heat, cracks = j.bumps or 0 })
			setPay(c, `💰 {Ui.commas(p.coins)}{dailyTag}`)
			return
		end
		if not j then
			-- Between fares: your rank, the next one and its prize.
			local rank = s.rank or 1
			local nextAt = Jobs.nextAt(rank)
			c.icon.Text = "🚕"
			c.name.Text = "ON SHIFT"
			c.line.Text = "Finding you a fare..."
			local prize = Jobs.TAXI_PRIZES[rank + 1]
			local what = ""
			if prize then
				what = if prize.car then "the Meridian Cab" elseif prize.title then `the {prize.title} title` elseif prize.light then "a gold roof light" elseif prize.skin then "Checkered Cab paint" elseif prize.gems then `💎 {prize.gems}` else ""
			end
			c.say.Text = if nextAt then `Rank {rank + 1} wins {what}` else `Top rank: {Jobs.RANK_NAMES[rank]}`
			if nextAt then
				local from = Jobs.RANK_AT[rank]
				local f = math.clamp((s.done - from) / math.max(1, nextAt - from), 0, 1)
				c.fill.Size = UDim2.fromScale(f, 1)
				c.time.Text = `{s.done - from}/{nextAt - from} fares`
			else
				c.fill.Size = UDim2.fromScale(1, 1)
				c.time.Text = `{s.done} fares`
			end
			meterColors(c, "#b48bff", "#7a4cf0")
			c.stars.Text = `Rank {rank}`
			setStars(c, nil)
			showPay(c, false)
			return
		end
		local t = Taxi.target(j)
		local r = Taxi.rider(j.rider)
		local twist = Jobs.BY_TWIST[j.twist] or Jobs.TWISTS[1]
		c.icon.Text = twist.icon
		c.name.Text = string.upper(r.name)
		local dailyTag = if j.daily then "  2x" else ""
		if j.phase == "pickup" then
			c.line.Text = `📍 Pick up at {if t then t.name else "the kerb"}`
			c.say.Text = if saying and now < sayUntil then saying elseif twist.id ~= "regular" then `{twist.name}: {twist.line}` else "Pull up in the yellow ring"
			c.time.Text = if (j.streak or 0) > 0 then `🔥 {j.streak} in a row` else "Waiting for you"
			setStars(c, nil)
			c.fill.Size = UDim2.fromScale(1, 1)
			meterColors(c, "#5ad1ff", "#2f6bff")
			local p = Jobs.pay(j, 5, j.streak or 0, lv, j.daily == true, false)
			setPay(c, `💰 {Ui.commas(p.coins)}{dailyTag}`)
			return
		end
		-- The ride: the meter and the stars you'd get now.
		local took = workspace:GetServerTimeNow() - (j.rideAt or 0)
		local left = (j.limit or 60) - took
		local starsNow = Jobs.stars(math.max(0, took), j.limit or 60, j.bumps or 0)
		local last = (j.k or 1) >= #j.to
		if j.twist == "follow" then
			c.line.Text = "👀 Follow that car! Don't lose it"
		elseif j.twist == "group" then
			c.line.Text = `{if last then "🏁" else "📍"} Stop {j.k} of {#j.to}: {if t then t.name else ""}`
		else
			c.line.Text = `🏁 To {if t then t.name else "the stop"}`
		end
		if saying and now < sayUntil then
			c.say.Text = saying
		elseif j.twist == "tourist" and not j.saw then
			local m = Jobs.landmark(j.landmark)
			c.say.Text = `📸 Drive past {if m then m.name else "a landmark"} for a bonus`
		elseif j.twist == "celebrity" then
			c.say.Text = "🌟 Lose the paparazzi! Every photo costs a star"
		elseif left < 15 then
			c.say.Text = `"{Jobs.LATE[(j.id % #Jobs.LATE) + 1]}"`
		else
			c.say.Text = `{twist.name}: {twist.line}`
		end
		c.time.Text = `⏱ {clock(left)}`
		setStars(c, starsNow)
		local f = math.clamp(left / math.max(1, j.limit or 60), 0, 1)
		c.fill.Size = UDim2.fromScale(f, 1)
		if f > 0.45 then
			meterColors(c, "#7dffb0", "#22b45a")
		elseif f > 0.15 then
			meterColors(c, "#ffe36b", "#f5a312")
		else
			meterColors(c, "#ff8a8a", "#ff2b3c")
		end
		local p = Jobs.pay(j, starsNow, j.streak or 0, lv, j.daily == true, j.saw == true)
		setPay(c, `💰 {Ui.commas(p.coins)}{dailyTag}`)
	end
	return api
end

function TaxiHud.start(ctx: any)
	local player = Players.LocalPlayer
	local card = TaxiHud.make(ctx.gui, ctx)
	Taxi.start()
	Taxi.onSnap = function()
		card.note("snap")
	end
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(card.update, Taxi.state())
		if not ok then
			warn(`[Cartopia] taxi card: {err}`)
		end
	end)
	-- The server's messages.
	local seenNote = player:GetAttribute("TaxiNote")
	player:GetAttributeChangedSignal("TaxiNote"):Connect(function()
		local raw = player:GetAttribute("TaxiNote")
		if raw == seenNote or type(raw) ~= "string" then
			return
		end
		seenNote = raw
		local what = string.match(raw, "^%d+|(.*)$")
		if not what then
			return
		end
		local courier = player:GetAttribute("JobKind") == "courier"
		if what == "left" then
			ctx.toast(if courier then "📦 Shift over: you left the city" else "🚕 Shift over: you left the city")
		elseif what == "foot" then
			ctx.toast(if courier then "📦 Shift over: you left your car too long" else "🚕 Shift over: you left your cab too long")
		elseif string.sub(what, 1, 5) ~= "rank:" then
			card.note(what)
		end
	end)
	-- A paid fare: on the card; a new rank: its prize card.
	local seenPrize = player:GetAttribute("TaxiPrize")
	player:GetAttributeChangedSignal("TaxiPrize"):Connect(function()
		local raw = player:GetAttribute("TaxiPrize")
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
		card.paid(got)
		if got.ranked then
			-- (One key per rank: two rank-ups queued close together both show, the lower first.)
			Kit.push(ctx, `{if got.kind == "courier" then "courierRank" else "taxiRank"}{got.ranked}`, 0, function(done)
				rankCard(ctx, got, done)
			end)
		end
	end)
	-- The first shift: how it works, once.
	player:GetAttributeChangedSignal("TaxiShift"):Connect(function()
		if player:GetAttribute("TaxiShift") == nil then
			return
		end
		local Prefs = require(script.Parent.Parent.Prefs) :: any
		if player:GetAttribute("JobKind") == "courier" then
			if Prefs.loaded and not Prefs.seen("courier") then
				Prefs.seeTip("courier")
				ctx.toast("📦 Follow the GPS, drive through the orange ring to grab the load, then stop at each door. Fast and smooth = more ★ and tips")
			end
		elseif Prefs.loaded and not Prefs.seen("taxi") then
			Prefs.seeTip("taxi")
			ctx.toast("🚕 Follow the GPS to your rider, stop in the yellow ring, then race the meter. Fast and smooth = more ★ and tips")
		end
	end)
end

-- (Previews: the rank card on its own.)
TaxiHud._rankCard = rankCard

return TaxiHud
