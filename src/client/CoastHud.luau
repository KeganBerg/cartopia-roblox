--!strict
-- Coast to Coast's race screen (client/CoastRace runs the race and fills this in):
--   - on the line: the race's name, the six stages' weather, and the wait or the countdown;
--   - driving: place, mile and clock in one card at the top, the way's six stages under it with a white
--     marker where you are and a notch at each pit stop; the drivers round you down the left; the boost
--     left in the tank; on a laptop your speed on a dial;
--   - in a pit: the timing bar with its TAP, the weather still to come and the tyres going on.
-- Everything here is drawn in the HUD's own units (client/Hud Root). The driving buttons and LEAVE RACE
-- are the game's own (client/GetIn); with Root's BareRace set, the town's pieces step aside.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("CoastRace")) :: any
local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion) :: any
local Icons = require(script.Parent.Icons) :: any
local Arc = require(script.Parent.Arc) :: any
local RacewayHud = require(script.Parent.RacewayHud) :: any

local CoastHud = {}
CoastHud.__index = CoastHud

local NAVY = Color3.fromHex("#0d1733")
local RIM = Color3.fromHex("#4a659f")
local SOFT = Color3.fromHex("#b9ccff")
local GAP = Color3.fromHex("#cfdbff")
local GOLD = Color3.fromHex("#ffd23f")
local GREEN = Color3.fromHex("#7dff9a")
local DIAL = Color3.fromHex("#16275a")
local Z = 40
local TOP_W, TOP_H = 430, 88
local STRIP_W, STRIP_H = 414, 9
local ROW = 38

-- A navy card with a light blue line inside its dark edge. Returns the outer frame and the face.
local function card(props: { [string]: any }, radius: number?): (Frame, any)
	props.ZIndex = props.ZIndex or Z
	local r = radius or 20
	local shadow, face = Ui.shadowed(props, { radius = r, stroke = 3, drop = 4, dark = 0.3, color = Ui.WHITE, strokeColor = NAVY })
	Ui.gradient("#22407f", "#16275a").Parent = face
	Ui.new("Frame", { Name = "Rim", Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), BackgroundTransparency = 1, Parent = face }, { Ui.corner(r - 4), Ui.stroke(2, RIM) })
	return shadow, face
end

-- A dark trough with a gold bar in it. fill(0..1).
local function gauge(parent: Instance, props: { [string]: any }): (number) -> ()
	local h = props.Size.Y.Offset
	props.BackgroundColor3 = NAVY
	props.Parent = parent
	local trough = Ui.new("Frame", props, { Ui.corner(h / 2) })
	local inner = h - 6
	local bar = Ui.new("Frame", { Name = "Bar", Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), BackgroundTransparency = 1, Parent = trough })
	local fill = Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, Parent = bar }, { Ui.corner(inner / 2), Ui.gradient("#ffe25a", "#ff9d1e") })
	local was = 1
	return function(f: number)
		f = math.clamp(f, 0, 1)
		if math.abs(f - was) < 0.002 and (f > 0) == (was > 0) then
			return
		end
		was = f
		fill.Visible = f > 0.004
		-- (Never narrower than it's tall: a sliver of a rounded bar draws as a lens.)
		local w = math.max(inner, (trough.Size.X.Offset - 6) * f)
		fill.Size = UDim2.new(0, w, 1, 0)
	end
end

-- A tyre, its sidewall marked in the colour of what it's for.
local TYRE_COLOR = { dry = Color3.fromHex("#ffb520"), wet = Color3.fromHex("#3aa0ff"), snow = Color3.fromHex("#e8f4ff") }
local function tyre(parent: Instance, size: number, at: UDim2): (string) -> ()
	local function disc(d: number, color: Color3, host: Instance): Frame
		return Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(d, d), BackgroundColor3 = color, Parent = host }, { Ui.round() })
	end
	local box = Ui.new("Frame", { Name = "Tyre", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = parent })
	Ui.stroke(2, NAVY).Parent = disc(size, Color3.fromHex("#1b1f26"), box)
	local band = disc(size * 0.76, TYRE_COLOR.dry, box)
	disc(size * 0.62, Color3.fromHex("#1b1f26"), box)
	disc(size * 0.42, Color3.fromHex("#c4ccd6"), box)
	disc(size * 0.13, Color3.fromHex("#1b1f26"), box)
	return function(kind: string)
		band.BackgroundColor3 = (TYRE_COLOR :: any)[kind] or TYRE_COLOR.dry
	end
end

export type Row = { place: number, name: string, color: Color3, gap: string, me: boolean }

-- root: the HUD's Root; forecast: this week's; touch: on a phone or tablet; onTap: TAP pressed.
function CoastHud.new(root: GuiObject, forecast: any, touch: boolean, onTap: () -> ()): any
	local self: any = setmetatable({ root = root, forecast = forecast, touch = touch, onTap = onTap, rows = {}, gone = false }, CoastHud)
	root:SetAttribute("BareRace", true)
	return self
end

local function drop(self: any, name: string)
	local g = self[name]
	if g then
		g:Destroy()
		self[name] = nil
	end
end

-- The way's six stages in their colours, a notch at each pit stop. Returns the marker's mover (0..1).
local function strip(self: any, parent: Instance, y: number): (number) -> ()
	local list = C.stages()
	local from, len = C.START, C.length()
	local holder = Ui.new("Frame", { Name = "Way", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(STRIP_W, STRIP_H), BackgroundColor3 = NAVY, Parent = parent }, { Ui.corner(STRIP_H / 2), Ui.stroke(3, NAVY) })
	for i, st in list do
		local a, b = math.floor((st.from - from) / len * STRIP_W + 0.5), math.floor((st.to - from) / len * STRIP_W + 0.5)
		local piece = Ui.new("Frame", { Name = `Stage{i}`, Position = UDim2.fromOffset(a, 0), Size = UDim2.new(0, b - a, 1, 0), BackgroundColor3 = Color3.fromHex(st.color), BorderSizePixel = 0, ZIndex = 2, Parent = holder })
		if i == 1 or i == #list then
			-- (Round at the way's own ends only: a square half laid over the inner end.)
			Ui.corner(STRIP_H / 2).Parent = piece
			local w = math.min(STRIP_H, b - a)
			Ui.new("Frame", { Name = `End{i}`, Position = UDim2.fromOffset(if i == 1 then b - w / 2 else a, 0), Size = UDim2.new(0, w / 2, 1, 0), BackgroundColor3 = Color3.fromHex(st.color), BorderSizePixel = 0, ZIndex = 2, Parent = holder })
		end
	end
	for k, pit in C.PITS do
		Ui.new("Frame", { Name = `Pit{k}`, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new((pit.s - from) / len, 0, 0.5, 0), Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 3, Parent = holder })
	end
	local dot = Ui.new("Frame", { Name = "Me", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(18, 18), BackgroundColor3 = Ui.WHITE, ZIndex = 5, Parent = holder }, { Ui.round(), Ui.stroke(3, NAVY) })
	return function(f: number)
		dot.Position = UDim2.fromScale(math.clamp(f, 0, 1), 0.5)
	end
end

local function topHolder(self: any, h: number): Frame
	drop(self, "top")
	-- (See-through: the card and the way under it, one piece of the top-centre stack, client/RacewayHud.)
	local g = Ui.new("Frame", { Name = "CoastTop", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(TOP_W, h), BackgroundTransparency = 1, ZIndex = Z, Parent = self.root })
	self.top = g
	return g
end

-- ---- On the line -----------------------------------------------------------------------------------

function CoastHud.line(self: any)
	local g = topHolder(self, 176)
	local _, face = card({ Name = "Card", Size = UDim2.fromOffset(TOP_W, 170), Parent = g })
	Ui.text({ Name = "Title", Text = "COAST TO COAST", TextSize = 28, Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 32), Stroke = 2.5, StrokeColor = NAVY, Parent = face })
	-- The weather to come, a stage at a time, on the stage's colour.
	local n = #C.stages()
	local D, STEP = 40, 58
	for i, st in C.stages() do
		local disc = Ui.new("Frame", { Name = `Sky{i}`, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, (i - (n + 1) / 2) * STEP, 0, 54), Size = UDim2.fromOffset(D, D), BackgroundColor3 = Color3.fromHex(st.color), Parent = face }, { Ui.round(), Ui.stroke(2.5, NAVY) })
		Ui.glyph(disc, self.forecast.skies[i].icon, 23, 2)
	end
	self.count = Ui.text({ Name = "Count", Text = "", TextSize = 34, TextColor3 = GOLD, Position = UDim2.fromOffset(0, 108), Size = UDim2.new(1, 0, 0, 44), Stroke = 2.5, StrokeColor = NAVY, Parent = face })
	Motion.pop(self.top.Card)
	RacewayHud.layout()
end

-- secs: to GO. The wait for others first, then the countdown.
function CoastHud.tick(self: any, secs: number)
	local l = self.count
	if not l then
		return
	end
	local n = math.max(1, math.ceil(secs))
	if n > C.COUNT then
		Ui.setText(l, `STARTING IN {n - C.COUNT}`)
	else
		Ui.setText(l, tostring(n))
		if l.TextSize ~= 46 then
			Ui.setTextSize(l, 46)
		end
	end
end

-- ---- Driving ---------------------------------------------------------------------------------------

function CoastHud.race(self: any)
	self.count = nil
	local g = topHolder(self, TOP_H + 4 + 12 + 18)
	local _, face = card({ Name = "Card", Size = UDim2.fromOffset(TOP_W, TOP_H), Parent = g })
	local third = TOP_W / 3
	local function cell(i: number, word: string): (TextLabel, TextLabel)
		local x = (i - 1) * third
		local c = Ui.new("Frame", { Name = word, Position = UDim2.fromOffset(x, 0), Size = UDim2.new(0, third, 1, 0), BackgroundTransparency = 1, Parent = face })
		if i > 1 then
			Ui.new("Frame", { Name = "Line", Position = UDim2.new(0, -1, 0, 16), Size = UDim2.new(0, 2, 1, -32), BackgroundColor3 = RIM, BorderSizePixel = 0, Parent = c })
		end
		Ui.text({ Name = "Word", Text = word, Body = true, Weight = "heavy", TextSize = 15, TextColor3 = SOFT, Position = UDim2.fromOffset(0, 13), Size = UDim2.new(1, 0, 0, 18), Parent = c })
		-- (The number and what it's out of, side by side and centred as one.)
		local pair = Ui.new("Frame", { Name = "Pair", Position = UDim2.fromOffset(0, 33), Size = UDim2.new(1, 0, 0, 42), BackgroundTransparency = 1, Parent = c }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local big = Ui.text({ Name = "Big", Text = "", TextSize = 36, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 42), Stroke = 2.5, StrokeColor = NAVY, LayoutOrder = 1, Parent = pair })
		local small = Ui.text({ Name = "Small", Text = "", TextSize = 21, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 36), Stroke = 2, StrokeColor = NAVY, LayoutOrder = 2, Parent = pair })
		return big, small
	end
	local place, field = cell(1, "POSITION")
	local mile, miles = cell(2, "MILE")
	local clock, none = cell(3, "TIME")
	none:Destroy()
	Ui.setText(field, `/{C.FIELD}`)
	Ui.setText(miles, `/{C.miles(C.finish())}`)
	self.place, self.mile, self.clock = place, mile, clock
	self.along = strip(self, g, TOP_H + 4 + 12)
	Motion.pop(g.Card)
	self:standings()
	self:tank()
	RacewayHud.layout()
end

function CoastHud.standings(self: any)
	drop(self, "list")
	local n = if self.touch then 3 else 5
	local h = n * ROW + 18
	-- (A phone: under the level dial. A laptop: half way down, clear of the coins and the chat.)
	local sh, face = card({
		Name = "CoastStandings",
		AnchorPoint = Vector2.new(0, if self.touch then 0 else 0.5),
		Position = if self.touch then UDim2.fromOffset(14, 124) else UDim2.new(0, 16, 0.5, 0),
		Size = UDim2.fromOffset(258, h),
		Parent = self.root,
	}, 18)
	self.list = sh
	self.rows = {}
	for i = 1, n do
		local bg = Ui.new("Frame", { Name = `Row{i}`, Position = UDim2.fromOffset(9, 9 + (i - 1) * ROW), Size = UDim2.new(1, -18, 0, ROW), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 1, Parent = face }, { Ui.corner(11), Ui.gradient("#ffdc63", "#ffb520") })
		self.rows[i] = {
			bg = bg,
			pos = Ui.text({ Name = "Pos", Text = "", TextSize = 21, Position = UDim2.fromOffset(6, 0), Size = UDim2.fromOffset(26, ROW), Stroke = 2, StrokeColor = NAVY, Parent = bg }),
			dot = Ui.new("Frame", { Name = "Car", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 38, 0.5, 0), Size = UDim2.fromOffset(16, 16), Parent = bg }, { Ui.round(), Ui.stroke(2, NAVY) }),
			name = Ui.text({ Name = "Driver", Text = "", Body = true, Weight = "heavy", TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(64, 0), Size = UDim2.new(1, -64 - 62, 1, 0), Parent = bg }),
			gap = Ui.text({ Name = "Gap", Text = "", Body = true, Weight = "heavy", TextSize = 16, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0), Size = UDim2.new(0, 56, 1, 0), Parent = bg }),
		}
	end
	Motion.pop(sh)
end

-- The drivers round `me` (their place in all), as many as the card holds.
function CoastHud.order(self: any, all: { Row }, me: number)
	local n = #self.rows
	local first = math.clamp(me - n // 2, 1, math.max(1, #all - n + 1))
	for i, r in self.rows do
		local o = all[first + i - 1]
		r.bg.Visible = o ~= nil
		if o then
			r.bg.BackgroundTransparency = if o.me then 0 else 1
			Ui.setText(r.pos, tostring(o.place))
			r.dot.BackgroundColor3 = o.color
			Ui.setText(r.name, if o.me then "YOU" else o.name)
			Ui.setText(r.gap, o.gap)
			Ui.setColor(r.name, if o.me then NAVY else Ui.WHITE)
			Ui.setColor(r.gap, if o.me then NAVY else GAP)
		end
	end
end

function CoastHud.tank(self: any)
	drop(self, "tankCard")
	drop(self, "dial")
	local touch = self.touch
	-- (A phone: under LEAVE RACE, which keeps its size in pixels whatever the HUD's scale.)
	local k = Ui.scaleOf(self.root)
	local s = self.root:FindFirstChildOfClass("UIScale")
	k = if s then s.Scale else k
	local W = if touch then 210 else 230
	local sh, face = card({
		Name = "CoastBoost",
		AnchorPoint = if touch then Vector2.new(1, 0) else Vector2.new(1, 1),
		Position = if touch then UDim2.new(1, -12, 0, math.floor(10 + 53 / math.max(k, 0.1) + 14)) else UDim2.new(1, -(20 + 160 + 14), 1, -24),
		Size = UDim2.fromOffset(W, 52),
		Parent = self.root,
	}, 16)
	self.tankCard = sh
	self.bolt = Icons.picture("bolt", face, 30)
	self.bolt.AnchorPoint = Vector2.new(0.5, 0.5)
	self.bolt.Position = UDim2.new(0, 30, 0.5, 0)
	self.fuel = gauge(face, { Name = "Tank", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 52, 0.5, 0), Size = UDim2.fromOffset(W - 52 - 16, 20) })
	if self.full then
		self.fuel(self.full)
	end
	Motion.pop(sh)
	if touch then
		return
	end
	local D = 160
	local dial = Ui.new("Frame", { Name = "CoastSpeed", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20, 1, -20), Size = UDim2.fromOffset(D, D), BackgroundColor3 = DIAL, ZIndex = Z, Parent = self.root }, { Ui.round(), Ui.stroke(4, NAVY) })
	self.dial = dial
	self.arc = Arc.new({ parent = dial, center = UDim2.fromScale(0.5, 0.5), radius = 63, thickness = 11, from = -225, to = 45, back = DIAL })
	self.mph = Ui.text({ Name = "Speed", Text = "0", TextSize = 46, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -8), Size = UDim2.fromOffset(110, 50), Stroke = 2.5, StrokeColor = NAVY, ZIndex = 60, Parent = dial })
	Ui.text({ Name = "Unit", Text = "MPH", Body = true, Weight = "heavy", TextSize = 15, TextColor3 = SOFT, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 26), Size = UDim2.fromOffset(80, 18), ZIndex = 60, Parent = dial })
	self.swept = -1
	self:speed(0, 1)
end

-- f: the tank, 0..1.
function CoastHud.boost(self: any, f: number)
	self.full = f
	if self.fuel then
		self.fuel(f)
	end
	if self.pitTank then
		self.pitTank(f)
	end
end

function CoastHud.speed(self: any, mph: number, top: number)
	if not self.arc or not self.dial then
		return
	end
	Ui.setText(self.mph, tostring(math.floor(mph + 0.5)))
	local f = math.floor(math.clamp(mph / math.max(top, 1), 0, 1) * 90 + 0.5) / 90
	if f ~= self.swept then
		self.swept = f
		self.arc:paint(if f <= 0 then { { t = 0, color = NAVY } } elseif f >= 1 then { { t = 0, color = GOLD } } else { { t = 0, color = GOLD }, { t = f, color = NAVY } })
	end
end

-- s: studs along the way; secs: since GO.
function CoastHud.show(self: any, place: number, s: number, secs: number)
	if not self.place then
		return
	end
	Ui.setText(self.place, tostring(place))
	Ui.setColor(self.place, if place == 1 then GOLD else Ui.WHITE)
	Ui.setText(self.mile, C.miles(s))
	Ui.setText(self.clock, string.format("%s.%d", C.short(secs), math.floor(secs * 10) % 10))
	self.along((s - C.START) / C.length())
end

-- ---- In a pit --------------------------------------------------------------------------------------

-- k: which pit; tyreKind: the set going on.
function CoastHud.pit(self: any, k: number, tyreKind: string)
	self:pitDone()
	if self.tankCard then
		self.tankCard.Visible = false
	end
	if self.dial then
		self.dial.Visible = false
	end
	local W, H = 620, 144
	local sh, face = card({ Name = "CoastPit", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.fromOffset(W, H), Parent = self.root })
	self.pitCard = sh
	-- (Between a small phone's stick and its buttons.)
	local room = (self.root.Size.X.Offset - 420) / W
	local small = self.touch and room < 1
	if small then
		Ui.new("UIScale", { Name = "Fit", Scale = math.max(0.62, room), Parent = sh })
	end
	local bolt = Icons.picture("bolt", face, 36)
	bolt.AnchorPoint = Vector2.new(0.5, 0.5)
	bolt.Position = UDim2.fromOffset(40, 42)
	self.pitTank = gauge(face, { Name = "Tank", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(68, 42), Size = UDim2.fromOffset(176, 24) })
	self.pitTank(self.full or 1)
	-- The weather from here on, two stages of it.
	local at = C.stageAt(C.PITS[k].s)
	local skies = self.forecast.skies
	for i = 0, 1 do
		local sky = skies[at + i]
		if sky then
			local cell = Ui.new("Frame", { Name = `Sky{i + 1}`, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(282 + i * 52, 42), Size = UDim2.fromOffset(44, 44), BackgroundColor3 = Color3.fromHex(C.stages()[at + i].color), Parent = face }, { Ui.round(), Ui.stroke(2.5, NAVY) })
			Ui.glyph(cell, sky.icon, 25, 2)
		end
	end
	tyre(face, 46, UDim2.fromOffset(406, 42))(tyreKind)
	-- The bar: red to yellow to the green in the middle, and back.
	local BX, BW = 22, 408
	local bar = Ui.new("Frame", { Name = "Bar", Position = UDim2.fromOffset(BX, 82), Size = UDim2.fromOffset(BW, 38), BackgroundColor3 = Ui.WHITE, Parent = face }, {
		Ui.corner(11),
		Ui.stroke(3, NAVY),
		Ui.new("UIGradient", { Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#d8362e")),
			ColorSequenceKeypoint.new(0.28, Color3.fromHex("#f08a2a")),
			ColorSequenceKeypoint.new(0.42, Color3.fromHex("#f3c02f")),
			ColorSequenceKeypoint.new(0.58, Color3.fromHex("#f3c02f")),
			ColorSequenceKeypoint.new(0.72, Color3.fromHex("#f08a2a")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#d8362e")),
		}) }),
	})
	Ui.new("Frame", { Name = "Green", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(C.GREEN * 2, 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 2, Parent = bar }, { Ui.gradient("#62e27d", "#24ab4e") })
	self.marker = Ui.new("Frame", { Name = "Marker", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(0, 10, 1, 18), BackgroundColor3 = Ui.WHITE, ZIndex = 4, Parent = bar }, { Ui.corner(5), Ui.stroke(3, NAVY) })
	local tap, tapFace = Ui.button({ Name = "Tap", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -20, 0.5, 0), Size = UDim2.fromOffset(142, 100), Parent = face }, "green", function()
		self.onTap()
	end, { text = if self.touch then "TAP" else "SPACE", textSize = if self.touch then 40 else 32, stroke = 3, drop = 5, dark = 0.3 })
	self.tapButton, self.tapFace = tap, tapFace
	if not small then
		Motion.pop(sh)
	end
end

-- The marker, secs into the stop.
function CoastHud.mark(self: any, secs: number)
	if self.marker then
		self.marker.Position = UDim2.fromScale(C.marker(math.max(secs, 0)), 0.5)
	end
end

-- The tap judged: PERFECT! or SLOW STOP where the button was, while the crew finish.
function CoastHud.judged(self: any, ok: boolean)
	local b = self.tapButton
	if not b then
		return
	end
	self.marker = nil
	local at, size = b.Position, b.Size
	local host = b.Parent
	b:Destroy()
	self.tapButton = nil
	local word = Ui.text({ Name = "Judged", Text = if ok then "PERFECT!" else "SLOW\nSTOP", TextSize = if ok then 30 else 32, TextColor3 = if ok then GREEN else GOLD, AnchorPoint = Vector2.new(1, 0.5), Position = at, Size = size, Stroke = 2.5, StrokeColor = NAVY, Parent = host })
	Motion.pop(word)
end

function CoastHud.pitDone(self: any)
	self.marker, self.tapButton, self.pitTank = nil, nil, nil
	local g = self.pitCard
	self.pitCard = nil
	if g then
		Motion.out(g)
	end
	if self.tankCard then
		self.tankCard.Visible = true
	end
	if self.dial then
		self.dial.Visible = true
	end
end

function CoastHud.destroy(self: any)
	if self.gone then
		return
	end
	self.gone = true
	for _, n in { "top", "list", "tankCard", "dial", "pitCard" } do
		drop(self, n)
	end
	self.root:SetAttribute("BareRace", nil)
	RacewayHud.layout()
end

return CoastHud
