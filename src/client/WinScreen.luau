--!strict
-- The end of a race, staged like a film's last beat instead of one card popping up whole: the race
-- stays on screen with the player's own car big on the left, the headline lands over it, and a panel
-- slides in on the right whose lines arrive one at a time (the times racing each other, the places
-- from last to first, then the prize counting up, then the buttons). Kegan, 2026-12-28.
--
-- Everything runs off one clock: every piece is a function of the time since the screen opened, so a
-- tap (or Space, Enter, A) jumps to the end with everything in its place, and Reduced Motion opens
-- settled. No piece changes size but the headline and the stars; the rest rises a little and fades in.
--
--   local s = WinScreen.open({ parent = screen, size = Vector2.new(w, h), won = true, heading = "YOU WIN!", sub = "by 0.42s" })
--   s:versus({ { name = "You", time = 9.8, won = true }, { name = "Rosa", time = 10.2 } })
--   s:loot({ { pic = "coin", value = 500 } })
--   s:buttons({ { text = "Collect", go = close } })
--   s:play()
--
-- WinScreen.frame aims a camera so the car stands in the free part of the picture, left of the panel.
-- (WinScreen.layout takes the size the screen is drawn at, the same as `size` above, not the
-- viewport's pixels: on a phone they differ.)
--
-- WinScreen.reveal brings a smaller result card in the same way, line by line.
--
-- Users: client/DragStrip, client/LapRun, client/KartRun; reveal: client/AfterDarkRace,
-- AfterDarkBattle, StoryRace, Trials, Derby, LicenceRun, Popups/IslandRace.

local UserInputService = game:GetService("UserInputService")

local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion)
local Glide = require(script.Parent.Glide)
local UIMotion = require(script.Parent.UIMotion)
local Juice = require(script.Parent.Juice)
local RewardPic = require(script.Parent.RewardPic) :: any
local Jackpot = require(script.Parent.Popups.Jackpot) :: any
local Sfx = require(script.Parent.Sounds.Sfx)

local WinScreen = {}

local GOLD = Color3.fromHex("#ffd54a")
local RED = Color3.fromHex("#c62828")
local PAD = 28 -- the panel's margin
local GAP = 14 -- between its blocks
local MARGIN = 48 -- from the panel to the screen's edge
-- Taps in the first moment are the race's own (SHIFT, the drift button), not a skip.
local TAP_GUARD = 0.6
-- For the previews (tools/emulate/winscreens): the moment to draw instead of the settled screen.
WinScreen.previewAt = nil :: number?
WinScreen.previewed = nil :: any -- the screen they opened last

-- ── The clock ────────────────────────────────────────────────────────────────────────────────────

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function quint(k: number): number
	return 1 - (1 - k) ^ 5
end
local function smooth(k: number): number
	return k * k * (3 - 2 * k)
end
local function backOut(k: number): number
	local c = 1.70158
	return 1 + (c + 1) * (k - 1) ^ 3 + c * (k - 1) ^ 2
end
WinScreen.quint, WinScreen.smooth = quint, smooth

type Beat = { at: number, time: number, set: (number) -> (), last: number }
type Cue = { at: number, fn: () -> (), done: boolean }

export type Loot = { pic: string, value: number, icon: string?, words: string? }
export type Button = { text: string, kind: string?, go: (() -> ())?, name: string? }
export type Opts = {
	parent: Instance,
	size: Vector2, -- the parent's size, in its own units
	name: string?, -- the overlay's name ("Result")
	card: string?, -- the panel's face's name ("Card")
	won: boolean,
	heading: string,
	sub: string?,
	stars: number?, -- of 3, over the car
	z: number?,
	from: number?, -- opens at this moment (a screen drawn again with newer results)
}

-- What draws in a GUI tree, with how see-through each piece is, so all of it fades in together.
local FADES = { TextLabel = { "TextTransparency", "BackgroundTransparency", "TextStrokeTransparency" }, TextButton = { "TextTransparency", "BackgroundTransparency" }, Frame = { "BackgroundTransparency" }, ImageLabel = { "ImageTransparency", "BackgroundTransparency" }, ViewportFrame = { "ImageTransparency", "BackgroundTransparency" }, UIStroke = { "Transparency" } }
local function fader(root: Instance): (number) -> ()
	local list: { { any } } = {}
	local function add(d: Instance)
		for _, prop in (FADES :: any)[d.ClassName] or {} do
			local v = (d :: any)[prop]
			if v < 1 then
				table.insert(list, { d, prop, v })
			end
		end
	end
	add(root)
	for _, d in root:GetDescendants() do
		add(d)
	end
	return function(a: number)
		for _, f in list do
			f[1][f[2]] = 1 - (1 - f[3]) * a
		end
	end
end

local Stage = {}
Stage.__index = Stage

export type Stage = any

function Stage.beat(self: Stage, at: number, time: number, set: (number) -> ())
	table.insert(self.beats, { at = at, time = math.max(time, 0.001), set = set, last = -1 } :: Beat)
	self.length = math.max(self.length, at + time)
end

-- fn once, as the clock passes `at` (not when it opens later than that).
function Stage.cue(self: Stage, at: number, fn: () -> ())
	table.insert(self.cues, { at = at, fn = fn, done = false } :: Cue)
end

-- g rises into its place at `at`, fading in.
function Stage.rise(self: Stage, g: GuiObject, at: number, px: number?, time: number?)
	local rest = g.Position
	local from = px or 26
	local t = time or 0.42
	local fade: ((number) -> ())? = nil
	self:beat(at, t, function(k: number)
		if k <= 0 then
			g.Visible = false
			return
		end
		if k < 1 or fade then
			fade = fade or fader(g)
			;(fade :: any)(clamp01(k * t / 0.18))
		end
		g.Visible = true
		g.Position = rest + UDim2.fromOffset(0, math.floor((1 - quint(k)) * from + 0.5))
	end)
end

-- g lands at `at` from `from` times its size.
function Stage.land(self: Stage, g: GuiObject, at: number, from: number, time: number, overshoot: boolean?)
	local s = Motion.scaleOf(g)
	local fade: ((number) -> ())? = nil
	self:beat(at, time, function(k: number)
		if k <= 0 then
			g.Visible = false
			return
		end
		if k < 1 or fade then
			fade = fade or fader(g)
			;(fade :: any)(clamp01(k * time / 0.12))
		end
		g.Visible = true
		s.Scale = from + (1 - from) * (if overshoot then backOut(k) else quint(k))
	end)
end

function Stage.set(self: Stage, t: number)
	self.t = t
	for _, b in self.beats do
		local k = clamp01((t - b.at) / b.time)
		if k ~= b.last then
			b.last = k
			b.set(k)
		end
	end
	for _, c in self.cues do
		if not c.done and t >= c.at then
			c.done = true
			task.spawn(c.fn)
		end
	end
end

-- Straight to the end, everything in its place.
function Stage.finish(self: Stage)
	if not self.settled then
		self.settled = true
		self:set(self.length + 0.01)
	end
end

-- ── The pieces ───────────────────────────────────────────────────────────────────────────────────

-- A block of the panel, h high, at the next free height. Its beat is `self.at`.
function Stage.block(self: Stage, name: string, h: number, gap: number?): Frame
	local f = Ui.new("Frame", { Name = name, Position = UDim2.fromOffset(PAD, self.y), Size = UDim2.fromOffset(self.inner, h), BackgroundTransparency = 1, Parent = self.card })
	self.y += h + (gap or GAP)
	return f
end

-- Lines a mode draws itself: draw(frame, 0) returns the height it reached.
function Stage.custom(self: Stage, name: string, draw: (Frame, number) -> number)
	local f = self:block(name, 10, 0)
	local h = draw(f, 0)
	if h <= 0 then
		f:Destroy()
		self.y -= 10
		return
	end
	f.Size = UDim2.fromOffset(self.inner, h)
	self.y += h - 10 + 4
	self:rise(f, self.at)
	self.at += 0.16
end

-- The two times racing each other: both bars fill together, the winner's gets home first.
function Stage.versus(self: Stage, rows: { { name: string, time: number, won: boolean? } })
	local best = math.huge
	for _, r in rows do
		best = math.min(best, r.time)
	end
	local H = 56
	local f = self:block("Times", #rows * H + (#rows - 1) * 10)
	self:rise(f, self.at)
	local go = self.at + 0.18
	local RUN = 0.85
	for i, r in rows do
		local behind = if r.time < math.huge then r.time - best else 5
		local share = if r.won then 1 else 1 - math.clamp(0.05 + behind * 0.09, 0.05, 0.42)
		local row = Ui.new("Frame", { Name = `Time{i}`, Position = UDim2.fromOffset(0, (i - 1) * (H + 10)), Size = UDim2.new(1, 0, 0, H), BackgroundColor3 = Color3.fromHex("#c3d0e1"), ClipsDescendants = true, Parent = f }, { Ui.corner(16) })
		local bar = Ui.new("Frame", { Name = "Bar", Size = UDim2.fromScale(share, 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Parent = row }, { Ui.corner(16), if r.won then Ui.gradient("#5fdc6b", "#2a9d3c") else Ui.gradient("#8fa6c4", "#647d9e") })
		Ui.text({ Name = "Name", Text = r.name, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -170, 1, 0), Stroke = 2.5, ZIndex = 2, Parent = row })
		local final = if r.time < math.huge then string.format("%.2fs", r.time) else "DNF"
		local label = Ui.text({ Name = "Seconds", Text = final, TextSize = 30, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 0), Size = UDim2.new(0, 140, 1, 0), Stroke = 2.5, ZIndex = 2, Parent = row })
		self:beat(go, RUN, function(k: number)
			local p = k ^ 1.35
			bar.Size = UDim2.fromScale(math.max(0.001, share * p), 1)
			Ui.setText(label, if k >= 1 or r.time == math.huge then final else string.format("%.2fs", r.time * p))
		end)
		if r.won then
			self:beat(go + RUN, 0.35, function(k: number)
				label.TextColor3 = Ui.WHITE:Lerp(GOLD, smooth(k))
			end)
		end
	end
	self.at = go + RUN * 0.8
end

-- Everyone over the line, from last to first; mine stands out.
function Stage.places(self: Stage, rows: { { place: string, name: string, time: string, me: boolean?, rival: boolean?, color: string? } }, name: string?)
	local H = if #rows <= 5 then 42 else 33
	local size = if #rows <= 5 then 22 else 20
	local f = self:block(name or "Places", #rows * H)
	local step = math.min(0.13, 0.6 / math.max(1, #rows))
	for i, r in rows do
		local bg = Ui.new("Frame", { Name = `Place{i}`, Position = UDim2.fromOffset(0, (i - 1) * H), Size = UDim2.new(1, 0, 0, H - 4), BackgroundColor3 = if r.me then Ui.PICK else Ui.WHITE, Parent = f }, { Ui.corner(12), Ui.stroke(2, if r.me then Color3.fromHex("#2f8df0") else Ui.EDGE) })
		Ui.text({ Name = "Place", Text = r.place, TextSize = size + 2, TextColor3 = if i == 1 then Color3.fromHex("#e08a00") else Ui.INK, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(0, 46, 1, 0), Parent = bg })
		if r.color then
			Ui.new("Frame", { Name = "Paint", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 60, 0.5, 0), Size = UDim2.fromOffset(18, 18), BackgroundColor3 = Color3.fromHex(r.color), Parent = bg }, { Ui.round(), Ui.stroke(2, Ui.LINE) })
		end
		Ui.text({ Name = "Name", Text = r.name, Body = true, Weight = "heavy", TextSize = size, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = if r.rival then RED else Ui.INK, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(if r.color then 90 else 62, 0), Size = UDim2.new(1, -200, 1, 0), Parent = bg })
		Ui.text({ Name = "Time", Text = r.time, TextSize = size, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0), Size = UDim2.new(0, 110, 1, 0), Parent = bg })
		self:rise(bg, self.at + (#rows - i) * step)
	end
	self.at += #rows * step + 0.12
end

-- A round button (client/Snapshot's camera) on the panel's corner, clear of what's in it.
function Stage.corner(self: Stage, b: GuiObject)
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.new(1, -8, 0, 4)
end

-- How it went, as small cells side by side (a picture and its words).
function Stage.stats(self: Stage, cells: { { icon: string, text: string } })
	local gap = 10
	local w = (self.inner - gap * (#cells - 1)) / #cells
	local f = self:block("Stats", 46)
	for i, c in cells do
		local size = Ui.fitSize(c.text, 20, w - 56, 14)
		local tw = Ui.textWidth(c.text, size)
		local cell = Ui.new("Frame", { Name = `Stat{i}`, Position = UDim2.fromOffset(math.floor((i - 1) * (w + gap)), 0), Size = UDim2.fromOffset(math.floor(w), 46), BackgroundColor3 = Ui.WHITE, Parent = f }, { Ui.corner(14), Ui.stroke(2, Ui.EDGE) })
		local x = math.floor((w - (30 + 8 + tw)) / 2)
		Ui.emojiIcon({ Text = c.icon, TextSize = 24, Position = UDim2.fromOffset(x, 0), Size = UDim2.new(0, 30, 1, 0), Parent = cell })
		Ui.text({ Name = "Value", Text = c.text, TextSize = size, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x + 38, 0), Size = UDim2.new(0, tw + 6, 1, 0), Parent = cell })
		self:rise(cell, self.at + (i - 1) * 0.07)
	end
	self.at += 0.2
end

-- What the rival says about it.
function Stage.quote(self: Stage, text: string)
	local words = Ui.translate(text)
	local lines = math.ceil(Ui.textWidth(words, 20, Enum.Font.BuilderSansBold) / (self.inner - 40))
	local f = self:block("Quote", 22 + math.max(1, lines) * 24)
	f.BackgroundTransparency = 0
	f.BackgroundColor3 = Ui.WHITE
	Ui.corner(16).Parent = f
	Ui.stroke(2, Ui.EDGE).Parent = f
	Ui.text({ Name = "Words", Text = text, Body = true, Weight = "heavy", TextSize = 20, TextWrapped = true, TextColor3 = Ui.INK, Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -36, 1, 0), Parent = f })
	self:rise(f, self.at)
	self.at += 0.14
end

-- A line of advice.
function Stage.hint(self: Stage, text: string, color: Color3?)
	-- (On one line if it goes at a readable size, else wrapped.)
	local size = Ui.fitSize(text, 20, self.inner, 17, Enum.Font.BuilderSansBold)
	local lines = math.ceil(Ui.textWidth(text, size, Enum.Font.BuilderSansBold) / self.inner)
	local f = self:block("Hint", math.max(1, lines) * 24)
	Ui.text({ Name = "Words", Text = text, Body = true, Weight = "heavy", TextSize = size, TextWrapped = lines > 1, TextColor3 = color or RED, Size = UDim2.fromScale(1, 1), Parent = f })
	self:rise(f, self.at)
	self.at += 0.12
end

local LOOK = {
	coin = Jackpot.TILE.coin,
	bucks = Jackpot.TILE.bucks,
	trophy = Jackpot.TILE.title,
	xp = { "#8be36b", "#35a43f", "#1f6b29" },
	lost = Jackpot.TILE.parts,
}

-- What the race paid, a chunky tile each, its number counting up.
function Stage.loot(self: Stage, tiles: { Loot })
	local shown = {}
	for _, l in tiles do
		if l.value ~= 0 then
			table.insert(shown, l)
		end
	end
	if #shown == 0 then
		return
	end
	local gap = 12
	local w = math.floor(math.min(240, (self.inner - gap * (#shown - 1)) / #shown))
	local H = 104
	local f = self:block("Loot", H, GAP + 6)
	local x0 = math.floor((self.inner - (w * #shown + gap * (#shown - 1))) / 2)
	for i, l in shown do
		local c = if l.value < 0 then LOOK.lost else (LOOK :: any)[l.pic] or LOOK.coin
		local at = self.at + (i - 1) * 0.1
		local tile, face = Jackpot.block(f, `Loot{i}`, UDim2.fromOffset(x0 + (i - 1) * (w + gap) + w / 2, 6), UDim2.fromOffset(w, H - 6), c[1], c[2], c[3], 18, 1)
		RewardPic.draw(l.pic, l.icon or "🎁", face, 50, UDim2.new(0.5, 0, 0, 34), 3)
		local words = `{if l.value < 0 then "-" else "+"}{Ui.commas(math.abs(l.value))}{l.words or ""}`
		local size = Ui.fitSize(words, 30, w - 14, 16)
		local label = Ui.text({ Name = "Value", Text = words, TextSize = size, Stroke = 2.5, Position = UDim2.new(0, 0, 1, -40), Size = UDim2.new(1, 0, 0, 36), ZIndex = 4, Parent = face })
		self:rise(tile, at, 34)
		if l.value > 0 then
			local held = false
			self:beat(at + 0.12, 0.7, function(k: number)
				if k > 0 and k < 1 and not held then
					held = true
					Glide.hold(label, words)
				end
				Ui.setText(label, if k >= 1 then words else `+{Ui.commas(math.floor(l.value * (1 - (1 - k) ^ 4) + 0.5))}{l.words or ""}`)
			end)
			self:cue(at + 0.82, function()
				UIMotion.bump(label)
			end)
		end
	end
	if shown[1].value > 0 then
		self:cue(self.at + 0.15, Sfx.coin)
	end
	self.at += (#shown - 1) * 0.1 + 0.24
end

-- The buttons along the panel's foot, each as wide as its words need; the size of the words is
-- the same on all of them.
function Stage.buttons(self: Stage, list: { Button })
	local gap, H = 12, 60
	local room = self.inner - gap * (#list - 1)
	local size = 26
	local widths: { number } = {}
	local total = 0
	repeat
		size -= 1
		total = 0
		for i, b in list do
			widths[i] = Ui.textWidth(b.text, size) + 36
			total += widths[i]
		end
	until total <= room or size <= 14
	self.y += 2
	local f = self:block("Buttons", H, 0)
	local spare = math.max(0, room - total) / #list
	if #list == 1 then
		spare = math.max(0, math.min(room, 280) - total)
	end
	local x = if #list == 1 then (room - total - spare) / 2 else 0
	for i, b in list do
		local w = math.floor(widths[i] + spare)
		local shadow, face = Ui.buy({ Position = UDim2.fromOffset(math.floor(x), 0), Size = UDim2.fromOffset(w, H), Parent = f }, b.text, b.kind or "green", b.go, size)
		face.Name = b.name or `Button{i}`
		shadow.Name = `{face.Name}Base`
		x += w + gap
	end
	self:rise(f, self.at)
	self.at += 0.1
end

-- ── The screen ───────────────────────────────────────────────────────────────────────────────────

-- Where the panel stands and the picture's free part, for a screen of this size (its own units):
-- the panel's width, whether it stands under the car instead of beside it (a phone held upright),
-- and where the car goes (-1 to 1, right and up from the middle).
function WinScreen.layout(size: Vector2): { width: number, tall: boolean, carX: number, carY: number }
	local tall = size.X < size.Y
	if tall then
		return { width = math.min(560, size.X - 32), tall = true, carX = 0, carY = 0.42 }
	end
	local width = math.floor(math.clamp(size.X * 0.44, 460, 560))
	local free = size.X - width - MARGIN
	return { width = width, tall = false, carX = free / size.X - 1, carY = -0.28 }
end

function WinScreen.open(o: Opts): Stage
	local at = WinScreen.layout(o.size)
	local overlay = Ui.new("Frame", { Name = o.name or "Result", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = o.z or 45, Parent = o.parent })
	overlay:SetAttribute("NoMotion", true)
	-- A soft shade down from the top, for the headline.
	Ui.new("Frame", { Name = "Shade", Size = UDim2.fromScale(1, 0.62), BackgroundColor3 = Color3.fromHex("#0a1630"), BorderSizePixel = 0, ZIndex = 0, Parent = overlay }, {
		Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.45, 0.62), NumberSequenceKeypoint.new(1, 1) }) }),
	})
	-- Taps anywhere but the panel: straight to the end.
	local skip = Ui.new("TextButton", { Name = "SkipTap", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = overlay })
	skip.Selectable = false
	skip:SetAttribute("NoMotion", true)

	-- The headline and its line, in the middle of the free part.
	local free = if at.tall then o.size.X else o.size.X - at.width - MARGIN
	local mid = free / 2
	local wide = free - 48
	local top = if at.tall then 70 else math.floor(math.clamp(o.size.Y * 0.1, 34, 84))
	local big = Ui.fitSize(o.heading, if at.tall then 72 else math.floor(math.clamp(o.size.Y * 0.14, 76, 108)), wide, 34)
	local heading = Ui.text({ Name = "Title", Text = o.heading, TextSize = big, TextColor3 = if o.won then GOLD else Ui.WHITE, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(mid, top + big / 2), Size = UDim2.fromOffset(wide, big + 12), Stroke = math.max(4, math.floor(big / 16)), Shadow = math.max(4, math.floor(big / 14)), ZIndex = 3, Parent = overlay })
	local y = top + big + 12
	local sub: TextLabel? = nil
	if o.sub and o.sub ~= "" then
		local size = Ui.fitSize(o.sub, 32, wide, 18)
		sub = Ui.text({ Name = "Sub", Text = o.sub, TextSize = size, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(mid, y), Size = UDim2.fromOffset(wide, size + 10), Stroke = 3, Shadow = 3, ZIndex = 3, Parent = overlay })
		y += size + 18
	end

	-- The panel.
	local base, card = Ui.shadowed({ Name = "Panel", AnchorPoint = Vector2.new(if at.tall then 0.5 else 1, if at.tall then 1 else 0.5), Position = if at.tall then UDim2.new(0.5, 0, 1, -28) else UDim2.new(1, -MARGIN, 0.5, 0), Size = UDim2.fromOffset(at.width, 300), ZIndex = 4, Parent = overlay }, { radius = 28, stroke = 4, drop = 8, color = Ui.SHEET, class = "TextButton" })
	card.Name = o.card or "Card"
	card.Selectable = false
	card:SetAttribute("NoMotion", true)

	local self: Stage = setmetatable({
		overlay = overlay,
		base = base,
		card = card,
		heading = heading,
		opts = o,
		tall = at.tall,
		inner = at.width - PAD * 2,
		y = PAD,
		at = 0.62, -- when the next block arrives
		t = 0,
		beats = {},
		cues = {},
		length = 0,
		settled = false,
	}, Stage)
	self:land(heading, 0, 1.7, 0.3)
	if sub then
		self:rise(sub, 0.24, 18)
	end
	if o.stars then
		local S, G = 52, 8
		for i = 1, 3 do
			local on = i <= o.stars
			local star = Ui.text({ Name = `Star{i}`, Text = "★", TextSize = 50, TextColor3 = if on then GOLD else Color3.fromHex("#5b6f8e"), Stroke = 4, Shadow = 4, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(mid + (i - 2) * (S + G), y + S / 2), Size = UDim2.fromOffset(S, S), ZIndex = 3, Parent = overlay })
			self:land(star, 0.5 + (i - 1) * 0.16, if on then 1.8 else 1, 0.32)
		end
	end
	skip.Activated:Connect(function()
		self:skip()
	end)
	if WinScreen.previewAt then
		WinScreen.previewed = self
	end
	return self
end

function Stage.skip(self: Stage)
	if os.clock() - (self.born or os.clock()) >= TAP_GUARD then
		self:finish()
	end
end

-- Everything's in: fits the panel to the screen, then runs the clock.
function Stage.play(self: Stage)
	local o: Opts = self.opts
	local h = self.y + PAD
	local base: Frame = self.base
	base.Size = UDim2.fromOffset(self.inner + PAD * 2, h)
	-- (A long one on a short phone: shrunk to fit, about its own edge.)
	local room = if self.tall then o.size.Y * 0.62 else o.size.Y - 40
	Ui.new("UIScale", { Name = "Fit", Scale = math.min(1, room / (h + 8)), Parent = base })
	local rest = base.Position
	local away = if self.tall then UDim2.fromOffset(0, h + 60) else UDim2.fromOffset(self.inner + PAD * 2 + MARGIN + 30, 0)
	self:beat(0.3, 0.55, function(k: number)
		base.Visible = k > 0
		local e = 1 - quint(k)
		base.Position = rest + UDim2.fromOffset(math.floor(away.X.Offset * e + 0.5), math.floor(away.Y.Offset * e + 0.5))
	end)
	if not Motion.live() then
		if WinScreen.previewAt then
			self:set(WinScreen.previewAt)
		else
			self:finish()
		end
		return
	end
	local from = o.from or 0
	if o.won and from <= 0.22 then
		self:cue(0.22, function()
			local p = Juice.centerOf(self.heading)
			if p then
				Juice.confetti(p, { count = 50, power = 1 })
			end
		end)
	end
	self:run(from)
end

-- The clock, from `from` seconds in, until everything's in place or the player skips to it.
function Stage.run(self: Stage, from: number)
	for _, c in self.cues do
		c.done = c.at < from
	end
	self.born = os.clock() - from
	self:set(from)
	Motion.loop(self.overlay, function(t: number)
		if not self.settled then
			if from + t > self.length then
				self:finish()
			else
				self:set(from + t)
			end
		end
	end)
	-- Space, Enter or A skips too. (Keys still down from the race don't count: only new presses do.)
	local conn = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		local tap = self.taps and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1)
		if not processed and (tap or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.ButtonA) then
			self:skip()
		end
	end)
	self.overlay.Destroying:Connect(function()
		conn:Disconnect()
	end)
end

-- ── A finished card ──────────────────────────────────────────────────────────────────────────────

-- A result card in the middle of the screen (client/AfterDarkRace, StoryRace, Trials...), already
-- drawn whole: its lines arrive in order, from the top, instead of the card popping up full. `head`
-- (the headline or the medal) lands, a `rows` frame's own rows come in one at a time from the last
-- place to the first, everything else rises. A tap (once the race's own are over), Space, Enter or A
-- puts it all in place. Call it last; without motion it leaves the card as it is.
function WinScreen.reveal(face: GuiObject, o: { head: { GuiObject }?, rows: { GuiObject }? }?)
	if not Motion.live() and not WinScreen.previewAt then
		return
	end
	local opts = o or {}
	local tall = face.Size.Y.Scale * ((face.Parent :: any).Size.Y.Offset :: number) + face.Size.Y.Offset
	local lines: { { g: GuiObject, y: number } } = {}
	for _, d in face:GetChildren() do
		if d:IsA("GuiObject") and d.Visible then
			local h = d.Size.Y.Scale * tall + d.Size.Y.Offset
			-- (Not the card's own ring or background.)
			if h < tall * 0.85 then
				table.insert(lines, { g = d, y = d.Position.Y.Scale * tall + d.Position.Y.Offset - d.AnchorPoint.Y * h })
			end
		end
	end
	table.sort(lines, function(a, b)
		return a.y < b.y
	end)
	local self: Stage = setmetatable({ overlay = face, heading = face, beats = {}, cues = {}, length = 0, t = 0, settled = false, taps = true }, Stage)
	local at, last = 0.1, -math.huge
	for _, l in lines do
		-- (Side by side: together.)
		if l.y - last > 12 then
			at += 0.13
			last = l.y
		end
		if table.find(opts.head or {}, l.g) then
			self:land(l.g, at, 1.45, 0.3)
		elseif table.find(opts.rows or {}, l.g) then
			local rows: { GuiObject } = {}
			for _, r in l.g:GetChildren() do
				if r:IsA("GuiObject") then
					table.insert(rows, r)
				end
			end
			for i, r in rows do
				self:rise(r, at + (#rows - i) * 0.09, 18)
			end
			at += #rows * 0.09
		else
			self:rise(l.g, at, 18)
		end
	end
	if WinScreen.previewAt then
		WinScreen.previewed = self
		return
	end
	self:run(0)
end

-- ── The camera ───────────────────────────────────────────────────────────────────────────────────

-- A camera at `from` aimed so that `subject` stands at (x, y) in the picture (-1 to 1 from its middle,
-- right and up), for this field of view and the picture's width over its height.
function WinScreen.frame(from: Vector3, subject: Vector3, fov: number, aspect: number, x: number, y: number): CFrame
	local tan = math.tan(math.rad(fov) / 2)
	local turned = CFrame.lookAt(Vector3.zero, subject - from) * CFrame.Angles(0, math.atan(x * tan * aspect), 0) * CFrame.Angles(-math.atan(y * tan), 0, 0)
	-- (Level: turning a camera that looks down tips the horizon. By its direction, never a point one
	-- stud ahead: race strips stand at x = -30000 and farther, where a place is only kept to 1/512 of a
	-- stud, and the picture of a slow camera would slide and snap three pixels every half second.)
	return CFrame.lookAt(Vector3.zero, turned.LookVector) + from
end

return WinScreen
