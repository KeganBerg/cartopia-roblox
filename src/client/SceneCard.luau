--!strict
-- Picture cards for menus whose cards open another screen (Rusty's spots, the Arcade's games), in
-- the Race menu's card look (RaceMenu hubTile): one rounded white frame with a thin navy edge and
-- a soft shadow, a drawn scene of the place inside it instead of a big faded emoji, a dark fade up
-- from the bottom for the words, the badge top left, the name bottom left and the button bottom
-- right.
--
-- Roblox clips a frame's children along its square box, never its rounded corners, so the white
-- frame is a stroke drawn over the picture's edge: thicker (FRAME) than a square corner pokes past
-- the rounding (0.41 x CORNER), it hides it. Roblox also never clips a rotated child, so the few
-- rotated pieces (roofs, the stunt car) stay well inside the picture.
--
--   local face, card = SceneCard.card(parent, { Name = "x", LayoutOrder = 1 }, onClick)
--   local pic = SceneCard.picture(face, 50)       -- the picture, leaving 50px below it
--   SceneCard.scene(pic, "suburbs")               -- the drawn place
--   SceneCard.fade(pic)                           -- the dark fade for the words
--   SceneCard.title(pic, "Suburbs", bottom)       -- name, bottom left
--   SceneCard.tag(pic, "🔥 3× Rare", "#ff7043")   -- badge, top left
--   SceneCard.chip(pic, "✔ 2/6")                  -- small dark chip, bottom left

local Ui = require(script.Parent.Ui)

local SceneCard = {}

SceneCard.CORNER = 12
SceneCard.FRAME = 6
SceneCard.EDGE = 2.5
SceneCard.INSET = SceneCard.FRAME + SceneCard.EDGE
-- Words and buttons stay PAD in from the picture's edge.
SceneCard.PAD = 12
SceneCard.CHIP_H = 26

local WHITE = Color3.new(1, 1, 1)
local NAVY = Color3.fromHex("#0b1530")

-- One flat piece of a scene. o: x, y, w, h (scale of the parent), ax, ay (anchor), c (hex or
-- Color3), z, r (corner px, or "round"), t (transparency), rot, grad ({ top, bottom } hex), sq
-- (keeps it square: h follows w), ratio (w / h).
local function px(parent: Instance, o: { [string]: any }): Frame
	local c = o.c
	local f = Instance.new("Frame")
	f.Name = o.name or "Bit"
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(o.ax or 0, o.ay or 0)
	f.Position = UDim2.new(o.x or 0, o.ox or 0, o.y or 0, o.oy or 0)
	f.Size = UDim2.new(o.w or 0, o.ow or 0, o.h or 0, o.oh or 0)
	f.BackgroundColor3 = if typeof(c) == "Color3" then c elseif c then Color3.fromHex(c) else WHITE
	f.BackgroundTransparency = o.t or 0
	f.ZIndex = o.z or 1
	f.Rotation = o.rot or 0
	f:SetAttribute("Flat", true)
	if o.r == "round" then
		Ui.round().Parent = f
	elseif o.r then
		Ui.corner(o.r).Parent = f
	end
	if o.grad then
		Ui.gradient(o.grad[1], o.grad[2]).Parent = f
	end
	if o.sq or o.ratio then
		local a = Instance.new("UIAspectRatioConstraint")
		a.AspectRatio = o.ratio or 1
		a.Parent = f
	end
	if o.stroke then
		Ui.stroke(o.stroke[1], Color3.fromHex(o.stroke[2]), o.stroke[3]).Parent = f
	end
	f.Parent = parent
	return f
end
SceneCard.px = px

-- A group drawn in its own box (kept at `ratio` wide to tall), so its pieces keep their shape
-- whatever the card's size. x, y: where its bottom middle stands; w: its width (scale of parent).
local function group(parent: Instance, x: number, y: number, w: number, ratio: number, z: number?): Frame
	local g = px(parent, { name = "Group", x = x, y = y, w = w, ax = 0.5, ay = 1, ratio = ratio, t = 1, z = z })
	return g
end
SceneCard.group = group

-- ── The card ───────────────────────────────────────────────────────────────────────────────────

-- The card: a TextButton (the whole card grows and presses as one piece) holding a soft shadow, a
-- navy edge, the clipped face and the white frame over the face's edge. Returns the face, card.
function SceneCard.card(parent: Instance, props: { [string]: any }, onClick: (() -> ())?): (Frame, TextButton)
	local INSET, CORNER = SceneCard.INSET, SceneCard.CORNER
	local outer = CORNER + INSET
	local card = Instance.new("TextButton")
	card.Text = ""
	card.AutoButtonColor = false
	card.BackgroundTransparency = 1
	card.BorderSizePixel = 0
	for k, v in props do
		(card :: any)[k] = v
	end
	card:SetAttribute("Flat", true)
	local z = card.ZIndex
	px(card, { name = "Drop", z = z, oy = 5, w = 1, h = 1, c = "#0b1a3a", t = 0.78, r = outer })
	px(card, { name = "Edge", z = z + 1, w = 1, h = 1, c = Ui.LINE, r = outer })
	local face = px(card, { name = "Face", z = z + 2, ox = INSET, oy = INSET, w = 1, ow = -2 * INSET, h = 1, oh = -2 * INSET, c = "#2a3550", r = CORNER })
	face.ClipsDescendants = true
	local frame = px(card, { name = "Frame", z = z + 6, ox = INSET, oy = INSET, w = 1, ow = -2 * INSET, h = 1, oh = -2 * INSET, t = 1, r = CORNER })
	frame.Active = false
	Ui.stroke(SceneCard.FRAME, WHITE).Parent = frame
	card.Parent = parent
	if onClick then
		card.Activated:Connect(onClick)
	end
	return face, card
end

-- The picture: the top of the face, `below` px left under it for a strip (0: the whole face).
function SceneCard.picture(face: Frame, below: number?): Frame
	local b = below or 0
	local pic = px(face, { name = "Picture", z = face.ZIndex, w = 1, h = 1, oh = -b, t = 1 })
	return pic
end

-- The dark fade up from the bottom of the picture: the words sit on it, never on bright art.
-- from: where it starts (scale from the top).
function SceneCard.fade(pic: Frame, from: number?)
	local f = from or 0.42
	local shade = px(pic, { name = "Shade", z = pic.ZIndex + 3, w = 1, h = 1, c = NAVY })
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(f, 1),
		NumberSequenceKeypoint.new(math.min(0.98, f + (1 - f) * 0.5), 0.5),
		NumberSequenceKeypoint.new(1, 0.15),
	})
	g.Parent = shade
end

-- A badge, top left (.rm-tag): a bright pill set PAD in, clear of the frame. Returns its width.
function SceneCard.tag(pic: Frame, text: string, color: string, x: number?): (Frame, number)
	local PAD = SceneCard.PAD
	local w = math.ceil(Ui.textWidth(text, 15)) + 24
	local base = Color3.fromHex(color)
	local f = px(pic, { name = "Tag", ox = x or (PAD - 2), oy = PAD - 2, ow = w, oh = 27, c = WHITE, r = "round", z = pic.ZIndex + 5 })
	Ui.stroke(2.5, Ui.LINE).Parent = f
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(base:Lerp(WHITE, 0.25), base)
	g.Parent = f
	Ui.text({ Text = text, TextSize = 15, Size = UDim2.fromScale(1, 1), Stroke = 2, Shadow = 2, ZIndex = pic.ZIndex + 5, Parent = f })
	return f, w
end

-- A dark chip of small words (.rm-meta), bottom left.
function SceneCard.chip(pic: Frame, text: string, color: string?): Frame
	local PAD = SceneCard.PAD
	local w = math.ceil(Ui.textWidth(text, 14) * 1.02) + 18
	local f = px(pic, { name = "Chip", ax = 0, ay = 1, ox = PAD, y = 1, oy = -PAD, ow = w, oh = SceneCard.CHIP_H, c = color or "#0b1530", t = if color then 0 else 0.3, r = 9, z = pic.ZIndex + 5 })
	Ui.stroke(1.5, Color3.fromHex(if color then "#0b1530" else "#8da2c8"), if color then 0 else 0.35).Parent = f
	Ui.text({ Text = text, TextSize = 14, Size = UDim2.fromScale(1, 1), Shadow = 2, ZIndex = pic.ZIndex + 5, Parent = f })
	return f
end

-- The card's name, bottom left over the fade, `bottom` px up from the picture's bottom. One line:
-- a long name steps its size down to fit `room` instead of wrapping up into the picture.
function SceneCard.title(pic: Frame, text: string, bottom: number, room: number?, size: number?): TextLabel
	local PAD = SceneCard.PAD
	local s = size or 22
	-- (Room for the 3px outline at both ends and a few px clear of the card's edge.)
	local fit = (room or 220) - 14
	while s > 15 and Ui.textWidth(text, s) > fit do
		s -= 1
	end
	return Ui.text({ Name = "Title", Text = text, TextSize = s, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, PAD, 1, -bottom), Size = UDim2.new(1, -2 * PAD, 0, s + 6), Stroke = 3, Shadow = 3, ZIndex = pic.ZIndex + 5, Parent = pic })
end

-- ── Pieces the scenes share ────────────────────────────────────────────────────────────────────

-- Sky (two-tone), a soft sun, two clouds, far hills and the ground from `horizon` down.
local function base(pic: Frame, o: { [string]: any })
	local hz = o.horizon or 0.55
	px(pic, { name = "Sky", w = 1, h = hz + 0.02, grad = { o.sky[1], o.sky[2] }, z = 1 })
	if o.sun ~= false then
		local sx, sy = o.sunX or 0.82, o.sunY or hz * 0.34
		px(pic, { name = "Glow", x = sx, y = sy, ax = 0.5, ay = 0.5, ow = 70, oh = 70, c = o.glow or "#fff3c4", t = 0.6, r = "round", z = 2 })
		px(pic, { name = "Sun", x = sx, y = sy, ax = 0.5, ay = 0.5, ow = 28, oh = 28, c = o.sunC or "#fff8dc", r = "round", z = 2 })
	end
	if o.stars then
		for i = 1, 10 do
			local sx, sy = ((i * 0.618) % 1) * 0.92 + 0.03, ((i * 0.377) % 1) * hz * 0.75 + 0.03
			local s = if i % 3 == 0 then 3 else 2
			px(pic, { x = sx, y = sy, ax = 0.5, ay = 0.5, ow = s, oh = s, c = "#ffffff", t = 0.15, r = "round", z = 2 })
		end
	end
	if o.clouds ~= false then
		local tint = o.cloud or "#ffffff"
		for _, c in { { 0.2, 0.28, 1 }, { 0.58, 0.5, 0.72 } } do
			local cw, ch = math.round(58 * c[3]), math.round(22 * c[3])
			local cl = px(pic, { name = "Cloud", x = c[1], y = hz * c[2], ax = 0.5, ay = 0.5, ow = cw, oh = ch, t = 1, z = 3 })
			px(cl, { x = 0.5, y = 1, ax = 0.5, ay = 1, ow = cw, oh = math.round(ch * 0.5), c = tint, t = 0.1, r = "round", z = 3 })
			px(cl, { x = 0.38, y = 1, ax = 0.5, ay = 1, ow = math.round(ch * 0.9), oh = math.round(ch * 0.9), c = tint, t = 0.1, r = "round", z = 3 })
			px(cl, { x = 0.64, y = 1, ax = 0.5, ay = 1, ow = math.round(ch * 0.7), oh = math.round(ch * 0.7), c = tint, t = 0.1, r = "round", z = 3 })
		end
	end
	if o.hills then
		for _, hl in { { 0.12, 0.5, 0.42 }, { 0.48, 0.66, 0.3 }, { 0.9, 0.56, 0.4 } } do
			px(pic, { name = "Hill", x = hl[1], y = hz, ax = 0.5, ay = 0.5, w = hl[2], h = hz * hl[3] * 2, c = o.hills, r = "round", z = 4 })
		end
	end
	px(pic, { name = "Ground", y = hz, w = 1, h = 1 - hz, grad = { o.ground[1], o.ground[2] }, z = 5 })
end
SceneCard.base = base

-- A cartoon car side on, standing with its wheels at (x, y), w wide (scale of parent).
local function car(parent: Instance, x: number, y: number, w: number, color: string, z: number, flip: boolean?): Frame
	local g = group(parent, x, y, w, 2.3, z)
	local body = Color3.fromHex(color)
	local dark = body:Lerp(Color3.new(0, 0, 0), 0.3)
	local fx = function(v: number): number
		return if flip then 1 - v else v
	end
	-- Shadow, cabin, body, windows, lights and wheels.
	px(g, { x = 0.5, y = 1, ax = 0.5, ay = 0.5, w = 0.95, h = 0.12, c = "#000000", t = 0.72, r = "round", z = z })
	px(g, { x = fx(0.47), y = 0.08, ax = 0.5, w = 0.5, h = 0.42, c = body, r = 6, z = z })
	px(g, { x = fx(0.355), y = 0.17, ax = 0.5, w = 0.19, h = 0.28, c = "#cfe9ff", r = 3, z = z + 1 })
	px(g, { x = fx(0.585), y = 0.17, ax = 0.5, w = 0.19, h = 0.28, c = "#cfe9ff", r = 3, z = z + 1 })
	px(g, { x = 0.5, y = 0.4, ax = 0.5, w = 0.98, h = 0.42, c = body, r = 8, z = z + 1, grad = { color, dark:ToHex() } })
	px(g, { x = fx(0.97), y = 0.5, ax = 0.5, w = 0.05, h = 0.1, c = "#fff3b0", r = 2, z = z + 2 })
	px(g, { x = fx(0.03), y = 0.5, ax = 0.5, w = 0.05, h = 0.1, c = "#ff5252", r = 2, z = z + 2 })
	px(g, { x = 0.02, y = 0.62, w = 0.96, h = 0.05, c = dark, z = z + 2 })
	for _, wx in { 0.24, 0.76 } do
		local wh = px(g, { x = wx, y = 0.84, ax = 0.5, ay = 0.5, w = 0.22, sq = true, c = "#1d1f26", r = "round", z = z + 3 })
		px(wh, { x = 0.5, y = 0.5, ax = 0.5, ay = 0.5, w = 0.45, h = 0.45, c = "#b0bec5", r = "round", z = z + 3 })
	end
	return g
end
SceneCard.car = car

-- A house: walls, a pointed roof (a turned square behind the walls), door, windows.
local function house(parent: Instance, x: number, y: number, w: number, wall: string, roof: string, z: number)
	local g = group(parent, x, y, w, 1.05, z)
	px(g, { x = 0.5, y = 0.42, ax = 0.5, ay = 0.5, w = 0.74, sq = true, c = roof, r = 3, rot = 45, z = z })
	px(g, { x = 0.5, y = 1, ax = 0.5, ay = 1, w = 0.86, h = 0.56, c = wall, z = z + 1, stroke = { 1, "#000000", 0.75 } })
	px(g, { x = 0.5, y = 1, ax = 0.5, ay = 1, w = 0.2, h = 0.3, c = "#6d4c41", r = 2, z = z + 2 })
	for _, wx in { 0.24, 0.76 } do
		px(g, { x = wx, y = 0.6, ax = 0.5, w = 0.18, h = 0.16, c = "#bfe3ff", r = 2, z = z + 2, stroke = { 1.5, "#ffffff" } })
	end
	-- A chimney on the roof.
	px(g, { x = 0.72, y = 0.12, ax = 0.5, w = 0.09, h = 0.18, c = "#8d6e63", z = z - 1 })
end

-- A round tree on a trunk.
local function tree(parent: Instance, x: number, y: number, w: number, leaf: string, z: number)
	local g = group(parent, x, y, w, 0.75, z)
	px(g, { x = 0.5, y = 1, ax = 0.5, ay = 1, w = 0.18, h = 0.4, c = "#6d4c41", z = z })
	px(g, { x = 0.5, y = 0.02, ax = 0.5, w = 1, h = 0.72, c = leaf, r = "round", z = z + 1 })
	px(g, { x = 0.36, y = 0.12, ax = 0.5, w = 0.34, h = 0.24, c = "#ffffff", t = 0.75, r = "round", z = z + 1 })
end

-- A cactus: trunk and two arms.
local function cactus(parent: Instance, x: number, y: number, w: number, z: number)
	local g = group(parent, x, y, w, 0.62, z)
	local c = "#43a047"
	px(g, { x = 0.5, y = 1, ax = 0.5, ay = 1, w = 0.3, h = 1, c = c, r = 6, z = z + 1 })
	px(g, { x = 0.12, y = 0.22, w = 0.2, h = 0.36, c = c, r = 5, z = z })
	px(g, { x = 0.12, y = 0.5, w = 0.4, h = 0.12, c = c, z = z })
	px(g, { x = 0.68, y = 0.36, w = 0.2, h = 0.3, c = c, r = 5, z = z })
	px(g, { x = 0.5, y = 0.6, w = 0.38, h = 0.12, c = c, z = z })
	px(g, { x = 0.42, y = 0.06, w = 0.07, h = 0.86, c = "#66bb6a", r = 3, z = z + 2 })
end

-- A checkered flag on a pole.
local function flag(parent: Instance, x: number, y: number, w: number, z: number)
	local g = group(parent, x, y, w, 0.62, z)
	px(g, { x = 0.06, y = 0, w = 0.07, h = 1, c = "#cfd8dc", r = 2, z = z })
	local cloth = px(g, { x = 0.13, y = 0.04, w = 0.84, h = 0.46, c = "#ffffff", z = z, stroke = { 1.5, "#263238" } })
	for i = 0, 4 do
		for j = 0, 2 do
			if (i + j) % 2 == 0 then
				px(cloth, { x = i / 5, y = j / 3, w = 0.2, h = 1 / 3, c = "#263238", z = z })
			end
		end
	end
end

-- A stack of tyres.
local function tyres(parent: Instance, x: number, y: number, w: number, n: number, z: number)
	local g = group(parent, x, y, w, 1 / (0.32 * n), z)
	for i = 0, n - 1 do
		local t = px(g, { x = 0.5, y = 1 - i / n, ax = 0.5, ay = 1, w = 1, h = 1 / n + 0.02, c = "#212121", r = 5, z = z })
		px(t, { x = 0.5, y = 0.5, ax = 0.5, ay = 0.5, w = 0.9, h = 0.18, c = "#424242", z = z })
	end
end

-- A row of lamp posts along a street.
local function lamp(parent: Instance, x: number, y: number, h: number, on: boolean, z: number)
	local g = px(parent, { x = x, y = y, ax = 0.5, ay = 1, ow = 4, h = h, c = "#37474f", z = z })
	px(g, { x = 0.5, y = 0, ax = 0.5, ay = 0.5, ow = 10, oh = 6, c = if on then "#fff59d" else "#cfd8dc", r = 3, z = z })
	if on then
		px(g, { x = 0.5, y = 0, ax = 0.5, ay = 0.5, ow = 26, oh = 26, c = "#fff59d", t = 0.75, r = "round", z = z })
	end
end

-- Bubbles (the car wash).
local function bubbles(parent: Instance, list: { { number } }, z: number)
	for _, b in list do
		local f = px(parent, { x = b[1], y = b[2], ax = 0.5, ay = 0.5, w = b[3], sq = true, c = "#e1f5fe", t = 0.45, r = "round", z = z, stroke = { 1.5, "#ffffff", 0.1 } })
		px(f, { x = 0.28, y = 0.22, w = 0.24, h = 0.24, c = "#ffffff", r = "round", z = z })
	end
end

-- A soft glow: rings from wide and faint to small and bright, so it fades out with no hard edge.
local function glow(parent: Instance, x: number, y: number, size: number, color: string, z: number)
	for k = 1, 6 do
		local f = 1 - (k - 1) * 0.15
		px(parent, { name = "Glow", x = x, y = y, ax = 0.5, ay = 0.5, ow = math.round(size * f), oh = math.round(size * f), c = color, t = if k == 6 then 0.55 else 0.86, r = "round", z = z })
	end
end
SceneCard.glow = glow

-- ── Real cars in a scene ─────────────────────────────────────────────────────────────────────

-- A real car standing in a card's picture, as the Race menu's cards have them (Thumb.pose): seen
-- low from its front corner, wheels on a soft dark pool. car: an owned car (its whole look) or
-- { model, color }. o: x (its middle, share of the width), w (share of the width), h (share of the
-- height), bottom (px up from the picture's bottom where the wheels stand) or y (share of the
-- height), yaw (degrees, + shows its right side), z, rot (tilt, degrees: a car in the air),
-- shadow (false: none), cardW / cardH (the picture's size in px, for the first pose before layout).
function SceneCard.ride(pic: GuiObject, car: any, o: { [string]: any }): ViewportFrame?
	local Thumb = require(script.Parent.Thumb) :: any
	if not car or not car.model then
		return nil
	end
	local w, h = o.w or 0.5, o.h or 0.4
	local stand = if o.bottom then UDim2.new(o.x or 0.5, 0, 1, -o.bottom) else UDim2.fromScale(o.x or 0.5, o.y or 0.7)
	local z = o.z or (pic.ZIndex + 2)
	local pools = {}
	if o.shadow ~= false then
		local sh = px(pic, { name = "CarShadow", ax = 0.5, ay = 1, t = 1, w = w, h = h, z = z - 1 })
		sh.Position = stand
		for k = 1, 8 do
			local pool = px(sh, { name = "Pool", ax = 0.5, ay = 0.5, c = "#05070d", t = 0.8, r = "round", z = z - 1 })
			pool.Visible = false
			table.insert(pools, pool)
		end
	end
	local function shade(fp: { x0: number, x1: number, y0: number, y1: number }?)
		if not fp then
			return
		end
		local cx, cy = (fp.x0 + fp.x1) / 2, fp.y0 + (fp.y1 - fp.y0) * 0.62
		local fw, fh = (fp.x1 - fp.x0) * 1.1, math.max(0.08, (fp.y1 - fp.y0) * 0.95)
		for k, pool in pools do
			-- Rings from wide and faint to small and dark: a smooth fall-off, no hard edge.
			local f = 1 - (k - 1) * 0.1
			pool.Position = UDim2.fromScale(cx, cy)
			pool.Size = UDim2.fromScale(fw * f, fh * f)
			pool.BackgroundTransparency = if k >= 7 then 0.8 else 0.9
			pool.Visible = true
		end
	end
	local hint = (w * (o.cardW or 260)) / (h * (o.cardH or 200))
	local yaw = o.yaw or (if (o.x or 0.5) >= 0.5 then -34 else 34)
	local vp: ViewportFrame
	local posed: Model? = nil
	local function pose()
		if not posed or not vp then
			return
		end
		local abs = vp.AbsoluteSize
		shade(Thumb.pose(vp, posed, { yaw = yaw, aspect = if abs.X > 0 and abs.Y > 0 then abs.X / abs.Y else hint }))
	end
	local color = if car.color then Color3.fromHex(car.color) else nil
	vp = Thumb.new("Cars", car.model, UDim2.fromScale(w, h), if car.uid then nil else color, nil, function(m: Model)
		if car.uid then
			local Paint = require(game:GetService("ReplicatedStorage").Shared.Models.Paint) :: any
			Thumb.dress(m, car.model, Paint.jobOf(car), car.hat, car.mods, car.panels, car.trim, car.skin, car.modSkin)
		end
		posed = m
		pose()
	end)
	pose()
	vp:GetPropertyChangedSignal("AbsoluteSize"):Connect(pose)
	vp.Name = o.name or "Car"
	vp.AnchorPoint = Vector2.new(0.5, 1)
	vp.Position = stand
	vp.Rotation = o.rot or 0
	vp.ZIndex = z
	vp:SetAttribute("Flat", true)
	vp.Parent = pic
	return vp
end

-- ── The scenes ─────────────────────────────────────────────────────────────────────────────────

local SCENES: { [string]: (Frame, number, any) -> () } = {}

-- Rusty's spots.
SCENES.suburbs = function(p, z, _o)
	base(p, { sky = { "#6ec3ff", "#e3f4ff" }, hills = "#9fd39a", ground = { "#86c95e", "#4f8a3c" }, horizon = 0.56 })
	-- A quiet street of houses, trees between, a white fence in front.
	local HOUSES = { { 0.1, "#ffe0b2", "#e57373" }, { 0.34, "#bbdefb", "#5c6bc0" }, { 0.62, "#fff9c4", "#8d6e63" }, { 0.88, "#f8bbd0", "#26a69a" } }
	for i, hs in HOUSES do
		house(p, hs[1], 0.66, if i % 2 == 0 then 0.2 else 0.18, hs[2], hs[3], z + 6)
	end
	tree(p, 0.22, 0.68, 0.1, "#43a047", z + 8)
	tree(p, 0.76, 0.69, 0.11, "#2e7d32", z + 8)
	px(p, { name = "Pavement", y = 0.66, w = 1, h = 0.03, c = "#e0e0e0", z = z + 9 })
	local fence = px(p, { name = "Fence", y = 0.7, w = 1, h = 0.07, t = 1, z = z + 10 })
	px(fence, { y = 0.35, w = 1, h = 0.18, c = "#fafafa", z = z + 10 })
	for i = 0, 24 do
		px(fence, { x = i / 24, y = 0, ow = 3, h = 1, c = "#fafafa", z = z + 10 })
	end
	px(p, { name = "Road", y = 0.8, w = 1, h = 0.2, c = "#5d6470", z = z + 6 })
	for i = 0, 5 do
		px(p, { x = i / 5 + 0.05, y = 0.89, w = 0.08, oh = 3, c = "#fff59d", z = z + 7 })
	end
end

SCENES.farm = function(p, z, _o)
	base(p, { sky = { "#ffc46b", "#fff1c9" }, glow = "#ffe0a3", sunX = 0.2, hills = "#c5d68b", ground = { "#e8c55a", "#b8892e" }, horizon = 0.52 })
	-- Rows of wheat running away, a red barn and silo, hay bales.
	for i = 0, 6 do
		px(p, { name = "Row", y = 0.56 + i * 0.065, w = 1, oh = 3, c = "#a87a25", t = 0.35 + i * 0.05, z = z + 6 })
	end
	local barn = group(p, 0.68, 0.62, 0.3, 1.25, z + 7)
	px(barn, { x = 0.5, y = 0.36, ax = 0.5, ay = 0.5, w = 0.66, sq = true, c = "#5d4037", r = 3, rot = 45, z = z + 7 })
	px(barn, { x = 0.5, y = 1, ax = 0.5, ay = 1, w = 0.92, h = 0.6, c = "#d84343", z = z + 8, grad = { "#e35050", "#b72e2e" } })
	local door = px(barn, { x = 0.5, y = 1, ax = 0.5, ay = 1, w = 0.34, h = 0.4, c = "#8e2424", z = z + 9, stroke = { 2, "#ffffff" } })
	px(door, { x = 0.5, y = 0.5, ax = 0.5, ay = 0.5, w = 1.25, oh = 2, c = "#ffffff", rot = 50, z = z + 9 })
	px(door, { x = 0.5, y = 0.5, ax = 0.5, ay = 0.5, w = 1.25, oh = 2, c = "#ffffff", rot = -50, z = z + 9 })
	px(barn, { x = 0.5, y = 0.2, ax = 0.5, w = 0.18, h = 0.12, c = "#fff8e1", r = 2, z = z + 9, stroke = { 1.5, "#5d4037" } })
	local silo = group(p, 0.91, 0.62, 0.11, 0.34, z + 7)
	px(silo, { x = 0.5, y = 0.08, ax = 0.5, w = 1, h = 0.92, c = "#b0bec5", z = z + 7, grad = { "#cfd8dc", "#90a4ae" } })
	px(silo, { x = 0.5, y = 0, ax = 0.5, w = 1, h = 0.2, c = "#78909c", r = "round", z = z + 8 })
	for i = 1, 4 do
		px(silo, { y = 0.2 + i * 0.16, w = 1, oh = 1, c = "#78909c", z = z + 8 })
	end
	for _, b in { { 0.16, 0.8, 0.13 }, { 0.36, 0.86, 0.15 }, { 0.08, 0.92, 0.12 } } do
		local bale = px(p, { name = "Bale", x = b[1], y = b[2], ax = 0.5, ay = 1, w = b[3], ratio = 1.3, c = "#f4cf64", r = 8, z = z + 10, stroke = { 1.5, "#b8892e" } })
		px(bale, { x = 0.5, y = 0.5, ax = 0.5, ay = 0.5, w = 0.4, h = 0.52, c = "#e0b443", r = "round", z = z + 10 })
	end
	-- A fence post line in front of the barn.
	px(p, { y = 0.64, x = 0.45, w = 0.55, oh = 2, c = "#6d4c41", z = z + 9 })
	for i = 0, 8 do
		px(p, { x = 0.46 + i * 0.065, y = 0.6, ow = 3, h = 0.07, c = "#6d4c41", z = z + 9 })
	end
end

SCENES.downtown = function(p, z, _o)
	base(p, { sky = { "#3b4b8f", "#f6a07a" }, glow = "#ffc9a8", sunC = "#ffd7b8", sunX = 0.5, sunY = 0.46, stars = true, clouds = false, ground = { "#4a5163", "#2d3240" }, horizon = 0.7 })
	-- A skyline of towers with lit windows, a street with lamps.
	local TOWERS = { { 0.0, 0.14, 0.42, "#53627f" }, { 0.13, 0.12, 0.62, "#3f4d6b" }, { 0.24, 0.16, 0.5, "#5b6f94" }, { 0.39, 0.12, 0.78, "#34405c" }, { 0.5, 0.15, 0.56, "#4c5a7a" }, { 0.64, 0.11, 0.7, "#3a4766" }, { 0.74, 0.15, 0.46, "#56698d" }, { 0.88, 0.13, 0.6, "#404e6e" } }
	for i, t in TOWERS do
		local b = px(p, { name = "Tower", x = t[1], y = 0.72, ay = 1, w = t[2], h = t[3], c = t[4], z = z + 6 + (i % 2) })
		px(b, { w = 1, h = 0.04, c = "#2a3550", z = z + 7 })
		local cols, rows = 3, math.floor(t[3] * 12)
		for r = 0, rows - 1 do
			for c = 0, cols - 1 do
				local lit = (i * 7 + r * 3 + c * 5) % 4 ~= 0
				px(b, { x = 0.14 + c * 0.27, y = 0.08 + r * (0.9 / rows), w = 0.18, h = 0.45 / rows, c = if lit then "#ffe08a" else "#2a3550", t = if lit then 0 else 0.3, z = z + 7 + (i % 2) })
			end
		end
		if i == 4 then
			px(b, { x = 0.5, y = 0, ax = 0.5, ay = 1, ow = 2, oh = 14, c = "#cfd8dc", z = z + 7 })
			px(b, { x = 0.5, y = 0, ax = 0.5, ay = 1, ow = 5, oh = 5, oy = -12, c = "#ff5252", r = "round", z = z + 7 })
		end
	end
	px(p, { name = "Kerb", y = 0.72, w = 1, h = 0.03, c = "#9aa3b5", z = z + 9 })
	for i = 0, 5 do
		px(p, { x = i / 5 + 0.04, y = 0.86, w = 0.09, oh = 3, c = "#ffffff", t = 0.3, z = z + 9 })
	end
	for _, lx in { 0.08, 0.42, 0.76 } do
		lamp(p, lx, 0.73, 0.2, true, z + 10)
	end
end

SCENES.desert = function(p, z, _o)
	base(p, { sky = { "#ff9d5c", "#ffe0a3" }, glow = "#fff0b3", sunC = "#fff6d5", sunX = 0.5, sunY = 0.2, clouds = false, ground = { "#f2c27b", "#d48a45" }, horizon = 0.5 })
	-- Striped flat-topped mesas far off, dunes, tall cacti and pebbles in the sand.
	for _, m in { { -0.02, 0.26, 0.3 }, { 0.68, 0.34, 0.34 }, { 0.34, 0.14, 0.16 } } do
		local mesa = px(p, { name = "Mesa", x = m[1], y = 0.52, ay = 1, w = m[2], h = m[3], c = "#c8693d", r = 3, z = z + 4, grad = { "#dd7c4c", "#a9532d" } })
		px(mesa, { w = 1, h = 0.12, c = "#ee9a68", z = z + 4 })
		px(mesa, { y = 0.42, w = 1, h = 0.08, c = "#b85f36", z = z + 4 })
		px(mesa, { y = 0.7, w = 1, h = 0.06, c = "#b85f36", z = z + 4 })
	end
	px(p, { name = "Dune", x = 0.22, y = 0.6, ax = 0.5, ay = 0.5, w = 0.9, h = 0.24, c = "#f7d394", r = "round", z = z + 6 })
	px(p, { name = "Dune", x = 0.86, y = 0.66, ax = 0.5, ay = 0.5, w = 0.7, h = 0.26, c = "#ebb877", r = "round", z = z + 6 })
	cactus(p, 0.14, 0.7, 0.16, z + 8)
	cactus(p, 0.56, 0.6, 0.08, z + 7)
	cactus(p, 0.88, 0.72, 0.13, z + 8)
	-- A tumbleweed rolling by.
	px(p, { name = "Weed", x = 0.36, y = 0.64, ax = 0.5, ay = 1, w = 0.07, sq = true, t = 1, r = "round", z = z + 8, stroke = { 2, "#a1793f" } })
	for i = 0, 6 do
		px(p, { x = 0.05 + i * 0.14, y = 0.8 + (i % 3) * 0.04, ow = 6, oh = 3, c = "#b9783e", t = 0.3, r = "round", z = z + 8 })
	end
end

SCENES.track = function(p, z, _o)
	base(p, { sky = { "#8fa7b3", "#dfe6e3" }, glow = "#f0efe0", sunC = "#fafaf0", sunX = 0.86, hills = "#8ea38a", cloud = "#eef2f2", ground = { "#7c8b6a", "#5e6b4f" }, horizon = 0.5 })
	-- An old grandstand, rusting, weeds round the cracked track, the flag still flying.
	local stand = px(p, { name = "Stand", x = 0.04, y = 0.6, ay = 1, w = 0.56, h = 0.3, c = "#8a7f76", z = z + 6 })
	px(stand, { x = -0.02, y = -0.12, w = 1.04, h = 0.14, c = "#a1543a", z = z + 7 })
	for r = 0, 3 do
		px(stand, { y = 0.12 + r * 0.22, w = 1, h = 0.1, c = if r % 2 == 0 then "#b0a79e" else "#6f655d", z = z + 7 })
	end
	for i = 0, 5 do
		px(stand, { x = i / 5, y = -0.04, ax = 0.5, ow = 3, h = 1.04, c = "#5a4f48", z = z + 7 })
	end
	-- Rust patches.
	px(stand, { x = 0.62, y = 0.4, w = 0.16, h = 0.3, c = "#a1543a", t = 0.35, r = 4, z = z + 8 })
	px(stand, { x = 0.14, y = 0.66, w = 0.1, h = 0.2, c = "#a1543a", t = 0.4, r = 3, z = z + 8 })
	-- The track: grey, faded kerbs, a crack.
	px(p, { name = "Track", y = 0.62, w = 1, h = 0.26, c = "#5f6266", z = z + 6, grad = { "#6b6e72", "#4f5256" } })
	local kerb = px(p, { y = 0.62, w = 1, h = 0.03, c = "#e0e0e0", t = 0.2, z = z + 7 })
	for i = 0, 11 do
		if i % 2 == 0 then
			px(kerb, { x = i / 12, w = 1 / 12, h = 1, c = "#c0504d", t = 0.25, z = z + 7 })
		end
	end
	px(p, { x = 0.3, y = 0.7, w = 0.18, oh = 2, c = "#3a3c40", rot = 8, z = z + 7 })
	px(p, { x = 0.44, y = 0.74, w = 0.1, oh = 2, c = "#3a3c40", rot = -12, z = z + 7 })
	flag(p, 0.78, 0.62, 0.2, z + 8)
	tyres(p, 0.94, 0.66, 0.08, 3, z + 9)
	-- Weeds poking through.
	for i = 0, 9 do
		px(p, { x = 0.03 + i * 0.1, y = 0.63 + (i % 2) * 0.01, ax = 0.5, ay = 1, ow = 4, oh = 9 + (i % 3) * 3, c = "#6f9a4a", r = 2, rot = (i % 3 - 1) * 14, z = z + 8 })
	end
end

-- The Arcade's games. Each leaves the middle of its road clear for real cars (o.real, stood
-- there by the caller with SceneCard.ride); without them it draws its own cartoon ones.
SCENES.chase = function(p, z, o)
	base(p, { sky = { "#1b2350", "#4a4f8f" }, sun = false, stars = true, clouds = false, ground = { "#343a4c", "#1f2330" }, horizon = 0.44 })
	-- A city at night: towers with lit windows, a lit street, a getaway car with the police behind.
	local TOWERS = { { 0.0, 0.13, 0.26, "#2d3561" }, { 0.12, 0.11, 0.36, "#262d55" }, { 0.22, 0.14, 0.3, "#333c6b" }, { 0.35, 0.1, 0.42, "#252c52" }, { 0.44, 0.14, 0.32, "#2f3866" }, { 0.57, 0.11, 0.38, "#272e58" }, { 0.67, 0.14, 0.28, "#343d6d" }, { 0.8, 0.1, 0.4, "#262d55" }, { 0.89, 0.12, 0.3, "#2f3866" } }
	for i, t in TOWERS do
		local b = px(p, { name = "Tower", x = t[1], y = 0.45, ay = 1, w = t[2], h = t[3], c = t[4], z = z + 4 + (i % 2), grad = { t[4], "#1a1f3d" } })
		local rows = math.max(2, math.floor(t[3] * 14))
		for r = 0, rows - 1 do
			for c = 0, 1 do
				local lit = (i * 5 + r * 3 + c * 7) % 5 ~= 0
				px(b, { x = 0.2 + c * 0.38, y = 0.08 + r * (0.86 / rows), w = 0.22, h = 0.5 / rows, c = if lit then "#ffe08a" else "#1a1f3d", t = if lit then 0.05 else 0.4, z = z + 4 + (i % 2) })
			end
		end
	end
	px(p, { name = "Walk", y = 0.44, w = 1, h = 0.03, c = "#7c8598", z = z + 6 })
	px(p, { name = "Road", y = 0.47, w = 1, h = 0.53, c = "#3a3f4f", z = z + 6, grad = { "#454b5e", "#2a2e3a" } })
	px(p, { y = 0.47, w = 1, oh = 2, c = "#ffd54f", t = 0.2, z = z + 7 })
	for i = 0, 6 do
		px(p, { x = i / 6 - 0.02, y = 0.68, w = 0.08, oh = 3, c = "#ffffff", t = 0.35, z = z + 7 })
	end
	for _, lx in { 0.1, 0.5, 0.9 } do
		lamp(p, lx, 0.46, 0.18, true, z + 7)
	end
	-- The light bar's red and blue, soft over the police car.
	glow(p, 0.22, 0.42, 70, "#ff1744", z + 8)
	glow(p, 0.34, 0.42, 70, "#2979ff", z + 8)
	if not o.real then
		car(p, 0.7, 0.62, 0.3, "#e53935", z + 9)
		local cop = car(p, 0.28, 0.6, 0.26, "#f5f5f5", z + 9)
		px(cop, { x = 0.4, y = 0.4, w = 0.6, h = 0.12, c = "#263238", z = z + 12 })
		px(cop, { x = 0.42, y = -0.04, w = 0.1, h = 0.12, c = "#ff1744", r = 2, z = z + 12 })
		px(cop, { x = 0.53, y = -0.04, w = 0.1, h = 0.12, c = "#2979ff", r = 2, z = z + 12 })
	end
end

SCENES.park = function(p, z, o)
	base(p, { sky = { "#4fc3f7", "#e1f5fe" }, hills = "#81c784", ground = { "#6a717c", "#4b515b" }, horizon = 0.28 })
	-- A car park: bays in white lines, cars parked either side of an empty bay that glows under
	-- the P sign, and the player's car lining up to back into it.
	px(p, { y = 0.28, w = 1, h = 0.03, c = "#b0b7c0", z = z + 6 })
	for i = 0, 6 do
		px(p, { x = i / 6, y = 0.34, ax = 0.5, ow = 3, h = 0.22, c = "#ffffff", z = z + 7 })
	end
	px(p, { y = 0.56, w = 1, oh = 3, c = "#ffffff", z = z + 7 })
	px(p, { x = 2.5 / 6, y = 0.34, ax = 0.5, w = 1 / 6, ow = -8, h = 0.22, c = "#64ffda", t = 0.72, z = z + 7, stroke = { 2, "#64ffda" } })
	local sign = px(p, { x = 2.5 / 6, y = 0.04, ax = 0.5, w = 0.09, sq = true, c = "#1e63c8", r = 6, z = z + 9, stroke = { 2.5, "#ffffff" } })
	Ui.text({ Text = "P", TextSize = 22, Size = UDim2.fromScale(1, 1), ZIndex = z + 9, Parent = sign })
	px(p, { x = 2.5 / 6, y = 0.16, ax = 0.5, ow = 4, h = 0.18, c = "#90a4ae", z = z + 8 })
	-- Cones down the lane.
	for _, cx in { 0.08, 0.94 } do
		local cone = px(p, { name = "Cone", x = cx, y = 0.66, ax = 0.5, ay = 1, w = 0.045, ratio = 0.7, c = "#ff7043", r = 3, z = z + 8 })
		px(cone, { y = 0.4, w = 1, h = 0.2, c = "#ffffff", z = z + 8 })
		px(cone, { x = 0.5, y = 1, ax = 0.5, ay = 0.5, w = 1.5, h = 0.14, c = "#e64a19", r = 2, z = z + 8 })
	end
	if not o.real then
		local COLORS = { "#43a047", "#fdd835", nil, "#8e24aa", "#fb8c00", "#1e88e5" }
		for i = 1, 6 do
			local col = COLORS[i]
			if col then
				car(p, (i - 0.5) / 6, 0.55, 0.15, col, z + 8)
			end
		end
	end
end

SCENES.pit = function(p, z, o)
	base(p, { sky = { "#90caf9", "#e3f2fd" }, clouds = true, ground = { "#5c6066", "#44474c" }, horizon = 0.46 })
	-- Pit garages along the back, the car in its box, tyres waiting, the lollipop sign.
	local wall = px(p, { name = "Garages", y = 0.06, w = 1, h = 0.4, c = "#eceff1", z = z + 4, grad = { "#f5f7f8", "#dfe4e7" } })
	px(wall, { w = 1, h = 0.18, c = "#d32f2f", z = z + 5, grad = { "#e53935", "#c62828" } })
	for i = 0, 3 do
		local d = px(wall, { x = 0.04 + i * 0.245, y = 0.3, w = 0.2, h = 0.7, c = "#37474f", z = z + 5, grad = { "#455a64", "#263238" } })
		for k = 1, 4 do
			px(d, { y = k * 0.2, w = 1, oh = 1, c = "#546e7a", z = z + 5 })
		end
		Ui.text({ Text = tostring(i + 1), TextSize = 13, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = z + 5, Parent = px(wall, { x = 0.14 + i * 0.245, y = 0.09, ax = 0.5, ay = 0.5, ow = 18, oh = 14, t = 1, z = z + 5 }) })
	end
	-- The pit box lines.
	px(p, { x = 0.56, y = 0.47, ax = 0.5, w = 0.56, h = 0.16, c = "#fdd835", t = 0.86, z = z + 6, stroke = { 2, "#fdd835" } })
	tyres(p, 0.1, 0.64, 0.07, 3, z + 9)
	tyres(p, 0.93, 0.64, 0.07, 2, z + 9)
	-- The lollipop board.
	local lolly = px(p, { x = 0.86, y = 0.48, ax = 0.5, ay = 1, ow = 3, h = 0.16, c = "#424242", z = z + 9 })
	local disc = px(lolly, { x = 0.5, y = 0, ax = 0.5, ay = 0.5, ow = 24, oh = 24, c = "#e53935", r = "round", z = z + 9, stroke = { 2, "#ffffff" } })
	Ui.text({ Text = "GO", TextSize = 10, Size = UDim2.fromScale(1, 1), ZIndex = z + 9, Parent = disc })
	if not o.real then
		car(p, 0.56, 0.62, 0.34, "#1e88e5", z + 8)
	end
end

SCENES.wash = function(p, z, o)
	base(p, { sky = { "#4dd0e1", "#e0f7fa" }, ground = { "#90a4ae", "#607d8b" }, horizon = 0.6, hills = false })
	-- The wash tunnel, brushes spinning, a car going through, bubbles everywhere.
	local arch = px(p, { name = "Tunnel", x = 0.5, y = 0.64, ax = 0.5, ay = 1, w = 0.8, h = 0.6, c = "#1e88e5", r = 14, z = z + 4, grad = { "#42a5f5", "#1565c0" } })
	px(arch, { x = 0.5, y = 1, ax = 0.5, ay = 1, w = 0.82, h = 0.78, c = "#0d2a4f", r = 10, z = z + 4, grad = { "#14386a", "#0a1f3c" } })
	local sign = px(arch, { x = 0.5, y = 0.04, ax = 0.5, w = 0.44, h = 0.12, c = "#ffeb3b", r = 4, z = z + 5 })
	Ui.text({ Text = "WASH", TextSize = 12, TextColor3 = Color3.fromHex("#0d47a1"), Size = UDim2.fromScale(1, 1), ZIndex = z + 5, Parent = sign })
	for _, bx in { 0.17, 0.83 } do
		local brush = px(arch, { x = bx, y = 0.24, ax = 0.5, w = 0.1, h = 0.72, c = "#e91e63", r = 6, z = z + 6 })
		for k = 0, 4 do
			px(brush, { y = k * 0.2 + 0.05, w = 1, h = 0.08, c = "#f8bbd0", z = z + 6 })
		end
	end
	bubbles(p, { { 0.3, 0.26, 0.07 }, { 0.44, 0.18, 0.05 }, { 0.66, 0.24, 0.08 }, { 0.76, 0.16, 0.05 }, { 0.56, 0.32, 0.04 }, { 0.06, 0.36, 0.06 }, { 0.95, 0.4, 0.05 }, { 0.2, 0.14, 0.04 } }, z + 10)
	-- Wet floor shine.
	px(p, { x = 0.5, y = 0.66, ax = 0.5, w = 0.6, oh = 3, c = "#ffffff", t = 0.6, r = "round", z = z + 7 })
	if not o.real then
		car(p, 0.5, 0.62, 0.3, "#fb8c00", z + 8)
	end
end

SCENES.delivery = function(p, z, o)
	base(p, { sky = { "#ffb74d", "#ffe0b2" }, glow = "#fff3e0", sunX = 0.86, sunY = 0.14, hills = "#ffcc80", ground = { "#6d6f78", "#4b4d55" }, horizon = 0.46 })
	-- The pizza shop with its striped awning, a delivery car leaving with the order.
	local shop = px(p, { name = "Shop", x = 0.03, y = 0.48, ay = 1, w = 0.4, h = 0.4, c = "#fff3e0", z = z + 6, stroke = { 1.5, "#bf8a5a" } })
	local board = px(shop, { x = 0.5, y = 0.06, ax = 0.5, w = 0.84, h = 0.22, c = "#c62828", r = 4, z = z + 7 })
	Ui.text({ Text = "PIZZA", TextSize = 14, Size = UDim2.fromScale(1, 1), ZIndex = z + 7, Parent = board })
	local awn = px(shop, { x = -0.04, y = 0.36, w = 1.08, h = 0.14, c = "#ffffff", z = z + 8 })
	for k = 0, 5 do
		if k % 2 == 0 then
			px(awn, { x = k / 6, w = 1 / 6, h = 1, c = "#e53935", z = z + 8 })
		end
	end
	px(shop, { x = 0.08, y = 0.56, w = 0.48, h = 0.38, c = "#4e342e", z = z + 7, stroke = { 1.5, "#bf8a5a" } })
	px(shop, { x = 0.66, y = 0.52, w = 0.24, h = 0.48, c = "#795548", z = z + 7 })
	-- The neighbour, and trees.
	house(p, 0.56, 0.48, 0.16, "#c5e1a5", "#6d8b4a", z + 5)
	tree(p, 0.74, 0.48, 0.1, "#66bb6a", z + 6)
	tree(p, 0.94, 0.48, 0.12, "#43a047", z + 6)
	px(p, { y = 0.46, w = 1, h = 0.04, c = "#bdbdbd", z = z + 7 })
	for i = 0, 5 do
		px(p, { x = i / 5 + 0.02, y = 0.7, w = 0.08, oh = 3, c = "#fff59d", z = z + 7 })
	end
	-- Pizza boxes stacked by the door.
	for i = 0, 2 do
		px(p, { name = "Box", x = 0.4, y = 0.5 - i * 0.035, ax = 0.5, ay = 1, w = 0.09, h = 0.035, c = "#ffcc80", r = 2, z = z + 9, stroke = { 1, "#8d6e63" } })
	end
	if not o.real then
		local van = car(p, 0.7, 0.66, 0.32, "#43a047", z + 9)
		local box = px(van, { x = 0.3, y = -0.16, w = 0.34, h = 0.24, c = "#ffcc80", r = 2, z = z + 8, stroke = { 1.5, "#8d6e63" } })
		px(box, { x = 0.5, y = 0.5, ax = 0.5, ay = 0.5, w = 0.4, h = 0.3, c = "#e53935", r = "round", z = z + 8 })
	end
end

SCENES.stunt = function(p, z, o)
	base(p, { sky = { "#7e57c2", "#ffab91" }, glow = "#ffe0b2", sunX = 0.86, sunY = 0.3, hills = "#9575cd", ground = { "#8d6e63", "#5d4037" }, horizon = 0.6 })
	-- A ramp, a car flying off it toward the target, the trick's stars.
	local ramp = group(p, 0.14, 0.64, 0.26, 1.9, z + 6)
	for i = 0, 6 do
		local hh = (i + 1) / 7
		px(ramp, { x = i / 7, y = 1, ay = 1, w = 1 / 7 + 0.005, h = hh * 0.9, c = if i % 2 == 0 then "#ffca28" else "#ffb300", z = z + 6 })
	end
	px(ramp, { x = 0, y = 1, ay = 1, w = 1, h = 0.06, c = "#6d4c41", z = z + 7 })
	-- The target: rings on the ground, far right.
	for i, c in { "#e53935", "#ffffff", "#e53935" } do
		px(p, { x = 0.84, y = 0.66, ax = 0.5, ay = 0.5, w = 0.28 - (i - 1) * 0.085, h = 0.1 - (i - 1) * 0.03, c = c, r = "round", z = z + 6 + i })
	end
	-- Motion arcs behind the car.
	for i = 0, 2 do
		px(p, { x = 0.26 - i * 0.03, y = 0.28 + i * 0.05, w = 0.1, oh = 2, c = "#ffffff", t = 0.35, rot = -16, z = z + 8 })
	end
	-- Stars of the trick.
	for _, st in { { 0.74, 0.12 }, { 0.36, 0.1 }, { 0.84, 0.3 } } do
		px(p, { x = st[1], y = st[2], ax = 0.5, ay = 0.5, ow = 8, oh = 8, c = "#fff176", rot = 45, z = z + 9 })
	end
	if not o.real then
		local flyer = car(p, 0.54, 0.36, 0.26, "#00bcd4", z + 9)
		flyer.Rotation = -18
	end
end

-- Draws scene `kind` into the picture (nothing for an unknown kind). Pieces use ZIndex from the
-- picture's own up, under the fade and the words.
-- o.real: the caller stands real cars in the scene (SceneCard.ride), so the Arcade scenes leave
-- out their drawn ones.
function SceneCard.scene(pic: Frame, kind: string, o: { real: boolean? }?): boolean
	local draw = SCENES[kind]
	if not draw then
		return false
	end
	local layer = px(pic, { name = "Scene", w = 1, h = 1, t = 1, z = pic.ZIndex })
	draw(layer, pic.ZIndex, o or {})
	return true
end

function SceneCard.has(kind: string): boolean
	return SCENES[kind] ~= nil
end

return SceneCard
