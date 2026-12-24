--!strict
-- The "badge" reward card (Kegan picked it 2026-12-24 over the plain Jackpot card for job ranks,
-- "Also restyle chase and cop cards"): a gold frame round a stage in the job's own colours, a big
-- gold shield on the left with the number won (the rank reached, the stars escaped) and a ribbon
-- naming it, a YOU GOT card on the right showing exactly what came with it (the car itself, the
-- paint's own swatch, the gold light, a title on its gold nameplate, the coins and XP counting up),
-- and a track along the bottom: the ten ranks with each one's prize and NEXT under the one after,
-- or the five chase stars. One big button over the bottom edge. Shrunk to fit a phone; Reduced
-- Motion (or the emulator) shows it settled.
--
--   RankUp.show(ctx, { head = "RANK UP!", theme = "taxi", big = "3", ribbon = "TAXI RANK",
--       title = "City Cabbie", track = { count = 10, at = 3, icons = { [4] = "bucks" } } }, onClose)
--
-- Users: Popups/Taxi (taxi and courier ranks), Popups/Chase (ESCAPED!), Popups/CopHud (BUSTED!).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local data = require(Game.data) :: any
local Ui = require(script.Parent.Parent.Ui)
local Motion = require(script.Parent.Parent.Motion)
local Icons = require(script.Parent.Parent.Icons)
local Thumb = require(script.Parent.Parent.Thumb) :: any
local Juice = require(script.Parent.Parent.Juice)
local RarityBg = require(script.Parent.Parent.RarityBg) :: any
local SkinShop = require(script.Parent.Parent.SkinShop) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx)
local Kit = require(script.Parent.Kit)
local Pictures = require(ReplicatedStorage.Shared.Pictures) :: any
local IconImages = require(ReplicatedStorage.Shared.IconImages) :: any

local RankUp = {}

export type Row = { pic: string, value: number } -- "coin", "bucks" or "xp", counting up
export type Opts = {
	head: string, -- the banner
	theme: string, -- "taxi", "courier", "chase", "cop" or "track": the stage and shield colours
	big: string, -- the shield's number
	ribbon: string, -- the words on the shield's ribbon
	emblem: ((box: Frame, size: number) -> ())?, -- a small picture over the number
	car: string?, -- won: the car itself
	skin: string?, -- won: a paint skin (its swatch)
	feature: { draw: (box: Frame, w: number, h: number) -> (), name: string }?, -- won: a thing of its own
	title: string?, -- won: a title, on its nameplate
	rows: { Row }?, -- won: coins, gems, XP
	-- The track: count steps, `at` reached; icons[i] the baked icon of step i's prize; stars: the
	-- chase's five stars instead.
	track: { count: number, at: number, icons: { [number]: string }?, stars: boolean? }?,
	button: string?,
}

local INK = Color3.fromHex("#2a1600")

-- Each theme's stage (top, middle, bottom), the shield's inside (top, bottom) and its ribbon (face, side).
local THEMES = {
	taxi = { stage = { "#ffd84a", "#f0a000", "#6a3a00" }, inside = { "#3d3d42", "#121214" }, ribbon = { "#3a3a40", "#0c0c0e" }, glow = "#fff4c2" },
	courier = { stage = { "#ff8a52", "#d8322a", "#6e0f2c" }, inside = { "#ff6a55", "#a81e1e" }, ribbon = { "#ff5a4a", "#8a1414" }, glow = "#ffd9a0" },
	chase = { stage = { "#ff5a7a", "#6a2bd6", "#170a3c" }, inside = { "#2a2f5a", "#0c1030" }, ribbon = { "#e53950", "#7a0f22" }, glow = "#ffd6f0" },
	cop = { stage = { "#6fd0ff", "#1f62d8", "#0a1a52" }, inside = { "#2b62d8", "#0d2a78" }, ribbon = { "#2f80ff", "#0f3a9a" }, glow = "#d8f0ff" },
	-- The Track Lab's blueprint blue (client/TrackLab showWrap).
	track = { stage = { "#7fc4ff", "#2a64c8", "#0c2358" }, inside = { "#1f4fa8", "#0c2a6a" }, ribbon = { "#2f80ff", "#103c8f" }, glow = "#e2f0ff" },
}
RankUp.THEMES = THEMES

local FADE = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })

-- Big white words with a thick dark outline.
local function outlined(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local p: { [string]: any } = { Text = text, TextSize = size, TextColor3 = Ui.WHITE, Stroke = math.max(2, math.floor(size / 11)), StrokeColor = INK, ZIndex = 6, Parent = parent }
	for k, v in props or {} do
		p[k] = v
	end
	return Ui.text(p)
end

local function grad(parent: Instance, a: string, b: string, rotation: number?)
	Ui.new("UIGradient", { Rotation = rotation or 90, Color = ColorSequence.new(Color3.fromHex(a), Color3.fromHex(b)), Parent = parent })
end

-- Pops g in after `delay` from `from` (0 = from nothing) with a small overshoot.
local function popLater(g: GuiObject, delay: number, from: number?, time: number?)
	if not Motion.live() then
		return
	end
	local s = Motion.scaleOf(g)
	s.Scale = from or 0
	local was = g.Visible
	g.Visible = false
	task.delay(delay, function()
		if g.Parent then
			g.Visible = was
			Motion.tween(s, time or 0.45, { Scale = 1 }, "Back")
		end
	end)
end

-- A number counting up from 0, easing out, with a pulse as it lands.
local function countUp(label: TextLabel, value: number, delay: number, prefix: string?)
	local pre = prefix or ""
	label.Text = pre .. Ui.commas(value)
	if not Motion.live() or value <= 0 then
		return
	end
	label.Text = pre .. "0"
	local landed = false
	Motion.loop(label, function(t: number)
		if landed then
			return
		end
		local k = math.clamp((t - delay) / 0.9, 0, 1)
		label.Text = pre .. Ui.commas(math.floor(value * (1 - (1 - k) ^ 4) + 0.5))
		if k >= 1 then
			landed = true
			local s = Motion.scaleOf(label)
			s.Scale = 1.2
			Motion.tween(s, 0.35, { Scale = 1 }, "Back")
		end
	end)
end

-- ── The shield ───────────────────────────────────────────────────────────────────────────────────

-- One shield shape (rounded shoulders, straight sides, then curving in to a point at the bottom) in
-- `color`, x, y, w, h in the parent: a box over the top, the curve under it drawn as thin rows (a
-- turned square can't take a gradient that lines up, nor clip). top/bottom: an optional gradient
-- down the whole height, each row its own colour (no UIGradient), so it runs on unbroken.
local SIDE = 0.46 -- how far down the straight sides run
local function shieldShape(parent: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3, z: number, top: string?, bottom: string?): Frame
	local holder = Ui.new("Frame", { Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, ZIndex = z, Parent = parent })
	local y0 = math.floor(h * SIDE)
	local a = if top then Color3.fromHex(top) else color
	local b = if bottom then Color3.fromHex(bottom) else color
	local function at(yy: number): Color3
		local k = math.clamp(yy / h, 0, 1)
		return Color3.new(a.R + (b.R - a.R) * k, a.G + (b.G - a.G) * k, a.B + (b.B - a.B) * k)
	end
	local r = math.floor(w * 0.14)
	-- The rounded shoulders: a box as deep as its corners, in the colour there (the rows
	-- below are drawn over its lower half).
	Ui.new("Frame", { Name = "Top", Size = UDim2.fromOffset(w, r * 2), BackgroundColor3 = at(r / 2), BorderSizePixel = 0, ZIndex = z, Parent = holder }, {
		Ui.corner(r),
	})
	local rows = Ui.new("Frame", { Name = "Rows", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = z, Parent = holder })
	local function row(yy: number, hh: number, half: number)
		Ui.new("Frame", { Position = UDim2.fromOffset(math.floor(w / 2 - half + 0.5), math.floor(yy)), Size = UDim2.fromOffset(math.floor(half * 2 + 0.5), math.ceil(hh) + 1), BackgroundColor3 = at(yy + hh / 2), BorderSizePixel = 0, ZIndex = z, Parent = rows })
	end
	-- Then rows down the straight sides (3 apart; flat, or their colour, which hardly changes)...
	local yy = r
	local flat = not (top and bottom)
	while yy < y0 do
		local hh = if flat then y0 - yy else math.min(3, y0 - yy)
		row(yy, hh, w / 2)
		yy += hh
	end
	-- ...and 1.5 apart round the curve, each as wide as the shield is there.
	local step = 1.5
	while yy < h - 0.5 do
		local t = (yy + step / 2 - y0) / (h - y0)
		-- (Full width at the top of the curve, easing in faster near the bottom, a blunt tip.)
		row(yy, step, (w / 2) * math.max(0.035, math.cos(t * math.pi / 2) ^ 0.75))
		yy += step
	end
	return holder
end

-- The gold shield with the number on it, a ribbon across its foot, the emblem over the number.
-- SHIELD_W x SHIELD_H: the baked picture (tools/icons/build.mjs badges: smooth edges, the theme's
-- emblem drawn in a medallion near the top, its drop shadow included).
local SHIELD_W, SHIELD_H = 176, 220
-- Where things sit on it (in its own box): the medallion's foot, the number's middle, the ribbon.
local MEDAL_FOOT, NUMBER_Y, RIBBON_Y, RIBBON_H = 86, 114, 142, 38
local function picture(holder: Frame, theme: string): boolean
	local id = IconImages.badges or 0
	local at = IconImages.badgeAt and (IconImages.badgeAt[theme] or IconImages.badgeAt.taxi)
	if id == 0 or not at then
		return false
	end
	local img = Instance.new("ImageLabel")
	img.Name = "Shield"
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromOffset(SHIELD_W, SHIELD_H)
	img.ImageRectOffset = at
	img.ImageRectSize = Vector2.new(IconImages.badgeW, IconImages.badgeH)
	img.ZIndex = 5
	Pictures.set(img, "Image", id)
	-- (For the previews: tools/emulate/render.mjs finds the picture by this.)
	img:SetAttribute("Key", "icons:badges")
	img.Parent = holder
	return true
end
local function shield(parent: Instance, cx: number, y: number, o: Opts, th: any): Frame
	local W, H = SHIELD_W, SHIELD_H
	local holder = Ui.new("Frame", { Name = "Badge", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(cx, y), Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1, ZIndex = 4, Parent = parent })
	if not picture(holder, o.theme) then
		-- Until the picture is uploaded: the shield drawn in rows, the emblem over the number.
		local w, h = 168, 210
		local x0 = (W - w) // 2
		shieldShape(holder, "Drop", x0, 8, w, h, Color3.fromHex("#5a3000"), 4)
		shieldShape(holder, "Edge", x0, 0, w, h, INK, 4)
		shieldShape(holder, "Gold", x0 + 5, 5, w - 10, h - 12, Ui.WHITE, 5, "#fff1a0", "#c27400")
		shieldShape(holder, "Inside", x0 + 17, 17, w - 34, h - 40, Ui.WHITE, 6, th.inside[1], th.inside[2])
		if o.emblem then
			local e = Ui.new("Frame", { Name = "Emblem", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(W / 2, 52), Size = UDim2.fromOffset(64, 34), BackgroundTransparency = 1, ZIndex = 8, Parent = holder })
			o.emblem(e, 30)
		end
	end
	-- The number, between the medallion and the ribbon.
	local size = 60
	while size > 40 and Ui.textWidth(o.big, size) > W - 64 do
		size -= 4
	end
	outlined(holder, o.big, size, { Name = "Big", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(W / 2, NUMBER_Y), Size = UDim2.fromOffset(W - 40, RIBBON_Y - MEDAL_FOOT), Stroke = 5, ZIndex = 9 })
	-- The ribbon across the foot, exactly as wide as the shield (so its ends line up with the
	-- shield's sides and the track's first pip); the words as big as fit with 16 each side.
	local rw = W
	local rs = 20
	while rs > 13 and Ui.textWidth(o.ribbon, rs) * 1.2 > rw - 32 do
		rs -= 1
	end
	local ribbon, rface = Ui.shadowed({ Name = "Ribbon", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(W / 2, RIBBON_Y), Size = UDim2.fromOffset(rw, RIBBON_H), ZIndex = 10, Parent = holder }, {
		radius = 12,
		drop = 4,
		color = Ui.WHITE,
		baseColor = Color3.fromHex(th.ribbon[2]),
	})
	ribbon.ZIndex = 10
	rface.ZIndex = 10
	grad(rface, th.ribbon[1], th.ribbon[2])
	Ui.stroke(2.5, INK).Parent = rface
	outlined(rface, o.ribbon, rs, { Name = "Words", Size = UDim2.fromScale(1, 1), Stroke = 2, ZIndex = 11 })
	return holder
end

-- ── What's won ──────────────────────────────────────────────────────────────────────────────────

-- A title on its gold nameplate, tipped a little: the words as big as fit w.
function RankUp.plate(parent: Instance, words: string, at: UDim2, w: number, size: number, z: number): Frame
	local text = string.upper(words)
	local s = size
	while s > 14 and Ui.textWidth(text, s) > w - 46 do
		s -= 1
	end
	local pw = math.min(w, Ui.textWidth(text, s) + 46)
	local ph = math.floor(s * 1.5 + 10)
	local plate, face = Ui.shadowed({ Name = "Plate", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(pw, ph), ZIndex = z, Parent = parent }, {
		radius = 12,
		drop = 4,
		color = Ui.WHITE,
		baseColor = Color3.fromHex("#8f5a00"),
	})
	plate.Rotation = -4
	plate.ZIndex = z
	face.ZIndex = z
	grad(face, "#ffe880", "#eaa400")
	Ui.stroke(2.5, INK).Parent = face
	Ui.new("Frame", { Name = "Gloss", Position = UDim2.fromOffset(6, 3), Size = UDim2.new(1, -12, 0, math.floor(ph * 0.4)), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = z, Parent = face }, {
		Ui.corner(8),
		Ui.new("UIGradient", { Rotation = 90, Transparency = FADE }),
	})
	outlined(face, text, s, { Name = "Words", Size = UDim2.fromScale(1, 1), ZIndex = z + 1 })
	return plate
end

-- The XP picture for a row.
local function rowPic(kind: string, parent: Instance, size: number, at: UDim2, z: number)
	if kind == "xp" then
		local disc = Ui.new("Frame", { Name = "XP", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size), BackgroundColor3 = Ui.WHITE, ZIndex = z, Parent = parent }, {
			Ui.corner(size // 2),
			Ui.stroke(2.5, INK),
		})
		grad(disc, "#c6a2ff", "#6b3fd6")
		outlined(disc, "XP", math.floor(size * 0.33), { Size = UDim2.fromScale(1, 1), Stroke = 2, ZIndex = z + 1 })
		return
	end
	local icon = Icons.picture(if kind == "coin" then "coin" else "bucks", parent, size)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = at
	icon.ZIndex = z
end

-- The YOU GOT card: w x h at x, y in parent, filled with what o won; its numbers count up from `at`.
local function prizeCard(parent: Instance, x: number, y: number, w: number, h: number, o: Opts, conns: { RBXScriptConnection }, at: number): GuiObject
	local card, face = Ui.shadowed({ Name = "Prize", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), ZIndex = 4, Parent = parent }, {
		radius = 20,
		drop = 6,
		color = Ui.WHITE,
		baseColor = Color3.fromHex("#c48a12"),
	})
	card.ZIndex = 4
	face.ZIndex = 4
	face.ClipsDescendants = true
	grad(face, "#fff7dc", "#ffd35c")
	Ui.stroke(3, Ui.WHITE).Parent = face
	Ui.text({ Name = "Got", Text = "YOU GOT", Body = true, Weight = "heavy", TextSize = 15, TextColor3 = Color3.fromHex("#9a5c00"), Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 20), ZIndex = 5, Parent = face })
	local PIC_Y, PIC_H = 32, h - 32 - 52
	local NAME_Y = h - 50
	local pic = Ui.new("Frame", { Name = "Pic", Position = UDim2.fromOffset(10, PIC_Y), Size = UDim2.fromOffset(w - 20, PIC_H), BackgroundTransparency = 1, ZIndex = 5, Parent = face })
	local function name(text: string)
		-- As big as fits on one line; a long name (a paint's) goes on two, split near its middle.
		-- (Measured with room to spare: Luckiest Guy's outline and wide capitals run past the measure.)
		local function wide(t: string, size: number): number
			return Ui.textWidth(t, size) * 1.2
		end
		local s = 26
		while s > 19 and wide(text, s) > w - 30 do
			s -= 1
		end
		if wide(text, s) > w - 30 then
			local best: number? = nil
			for i = 1, #text do
				if string.sub(text, i, i) == " " and (best == nil or math.abs(i - #text / 2) < math.abs(best - #text / 2)) then
					best = i
				end
			end
			if best then
				local a1, b1 = string.sub(text, 1, best - 1), string.sub(text, best + 1)
				s = 20
				while s > 14 and math.max(wide(a1, s), wide(b1, s)) > w - 30 do
					s -= 1
				end
				text = a1 .. "\n" .. b1
			end
		end
		outlined(face, text, s, { Name = "Name", Position = UDim2.fromOffset(8, NAME_Y - 2), Size = UDim2.new(1, -16, 0, 44), LineHeight = 0.9, ZIndex = 6 })
	end
	local rows = o.rows or {}
	if o.car then
		-- The car itself, turned to show it off; its title (if any) on a plate at its feet.
		local def = data.carDef(o.car)
		local ok, vp = pcall(function()
			return Thumb.car(o.car, UDim2.fromScale(1, 1), { color = (def.colors or { "#1a1a1a" })[1] }, nil, nil, nil, nil, nil, nil, function(m: Model)
				local v = m:FindFirstAncestorOfClass("ViewportFrame")
				if v then
					Thumb.pose(v, m, { yaw = 30, pitch = 14, aspect = (w - 20) / PIC_H, fill = 0.96, middle = true })
				end
			end)
		end)
		if ok and vp then
			vp.ZIndex = 5
			vp.Parent = pic
		end
		name(if def then string.upper(def.name) else "NEW CAR")
		if o.title then
			RankUp.plate(face, o.title, UDim2.new(0.5, 0, 0, PIC_Y + PIC_H - 10), w - 70, 17, 7)
		end
	elseif o.skin then
		-- The paint's own swatch, big and round, the light sweeping over it.
		local def = data.skinDef(o.skin)
		local d = math.min(PIC_H - 8, 104)
		local disc = Ui.new("Frame", { Name = "Swatch", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(d, d), BackgroundColor3 = Ui.WHITE, ZIndex = 6, Parent = pic }, {
			Ui.corner(d // 2),
			Ui.stroke(4, INK),
		})
		SkinShop.swatch(disc, o.skin, def and def.swatch)
		Ui.new("UIStroke", { Thickness = 3, Color = Ui.WHITE, Transparency = 0.3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = Ui.new("Frame", { Name = "Rim", Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), BackgroundTransparency = 1, ZIndex = 7, Parent = disc }, { Ui.corner(d // 2 - 4) }) })
		name(if def then `{string.upper(def.name)} PAINT` else "NEW PAINT")
	elseif o.feature then
		o.feature.draw(pic, w - 20, PIC_H)
		name(o.feature.name)
	elseif o.title and #rows == 0 then
		RankUp.plate(pic, o.title, UDim2.fromScale(0.5, 0.5), w - 40, 26, 6)
		name("NEW TITLE")
	end
	-- Coins, gems and XP: one big, or a short list counting up (with the title's plate under them).
	local list = not (o.car or o.skin or o.feature) and #rows > 0
	if list and #rows == 1 and not o.title then
		local r = rows[1]
		rowPic(r.pic, pic, 76, UDim2.fromScale(0.5, 0.5), 6)
		local n = outlined(face, Ui.commas(r.value), 34, { Name = "Name", Position = UDim2.fromOffset(8, NAME_Y - 4), Size = UDim2.new(1, -16, 0, 40) })
		countUp(n, r.value, at + 0.2)
	elseif list then
		-- The rows (and the plate under them) as one block, centred between YOU GOT and the
		-- card's foot (12 clear, as YOU GOT is from its top).
		local PLATE_H, PLATE_GAP = 40, 10
		local regionTop, regionBottom = 30, h - 16 -- (the plate's drop and tilt stand 4 lower)
		local area = regionBottom - regionTop - (if o.title then PLATE_H + PLATE_GAP else 0)
		local rh = math.min(46, math.floor(area / #rows))
		local blockH = rh * #rows + (if o.title then PLATE_GAP + PLATE_H else 0)
		local top = regionTop + math.floor((regionBottom - regionTop - blockH) / 2)
		-- (Each row: the picture, then the number; the block centred on its widest number.)
		local widest = 0
		for _, r in rows do
			widest = math.max(widest, Ui.textWidth(Ui.commas(r.value), 30))
		end
		local block = rh + 10 + widest
		local x0 = math.floor((w - block) / 2)
		for i, r in rows do
			local ry = top + (i - 1) * rh
			rowPic(r.pic, face, rh - 4, UDim2.fromOffset(x0 + rh // 2, ry + rh // 2), 6)
			local n = outlined(face, Ui.commas(r.value), 30, { Name = `Row{i}`, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x0 + rh + 10, ry), Size = UDim2.fromOffset(widest + 20, rh) })
			countUp(n, r.value, at + 0.2 + (i - 1) * 0.15)
		end
		if o.title then
			RankUp.plate(face, o.title, UDim2.fromOffset(w / 2, top + rh * #rows + PLATE_GAP + PLATE_H / 2), w - 30, 20, 7)
		end
	end
	-- A shine crossing the card now and then.
	Ui.shine(face, 3.2)
	return card
end

-- ── The track ───────────────────────────────────────────────────────────────────────────────────

local function track(parent: Instance, x: number, y: number, w: number, t: any, th: any)
	local n = t.count
	local holder = Ui.new("Frame", { Name = "Track", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 70), BackgroundTransparency = 1, ZIndex = 4, Parent = parent })
	if t.stars then
		-- The chase's five stars, the ones escaped with lit gold.
		local size = 46
		local gap = 14
		local rowW = n * size + (n - 1) * gap
		for i = 1, n do
			local lit = i <= t.at
			local l = Ui.text({ Name = `Star{i}`, Text = "★", Body = true, Weight = "heavy", TextSize = size + 10, TextColor3 = Ui.WHITE, Stroke = 4, StrokeColor = INK, Position = UDim2.fromOffset((w - rowW) / 2 + (i - 1) * (size + gap), 12), Size = UDim2.fromOffset(size, size), ZIndex = 5, Parent = holder })
			if lit then
				l.TextColor3 = Color3.fromHex("#ffc531")
			else
				l.TextColor3 = Color3.fromHex("#3b2f55")
				l.TextTransparency = 0.15
			end
			popLater(l, 0.9 + i * 0.08, 0.3, 0.35)
		end
		return holder
	end
	local PIP, NOW = 40, 50
	-- (The end pips' outer edges, outline included, line up with the block's: the shield's left,
	-- the card's right. The pip reached now is bigger, with a thicker outline.)
	local function half(i: number): number
		return if i == t.at then NOW / 2 + 4 else PIP / 2 + 2.5
	end
	local left, right = half(1), w - half(n)
	local function xOf(i: number): number
		return left + (right - left) * (i - 1) / (n - 1)
	end
	local cy = NOW / 2
	Ui.new("Frame", { Name = "Rail", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(left, cy), Size = UDim2.fromOffset(right - left, 8), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.62, BorderSizePixel = 0, ZIndex = 4, Parent = holder }, { Ui.corner(4) })
	local fill = Ui.new("Frame", { Name = "Fill", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(left, cy), Size = UDim2.fromOffset(xOf(t.at) - left, 8), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 4, Parent = holder }, { Ui.corner(4) })
	grad(fill, "#ffe066", "#ffb31a", 0)
	for i = 1, n do
		local now = i == t.at
		local size = if now then NOW else PIP
		local pip = Ui.new("Frame", { Name = `Pip{i}`, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(xOf(i), cy), Size = UDim2.fromOffset(size, size), BackgroundColor3 = Ui.WHITE, ZIndex = 5, Parent = holder }, {
			Ui.corner(size // 2),
		})
		if now then
			grad(pip, "#ffffff", "#ffe27a")
			Ui.stroke(4, Ui.WHITE).Parent = pip
			outlined(pip, tostring(i), 24, { Name = "N", Size = UDim2.fromScale(1, 1), Stroke = 3, ZIndex = 6 })
		elseif i < t.at then
			grad(pip, "#ffe27a", "#f2a51a")
			Ui.stroke(2.5, Color3.fromHex("#9a5c00")).Parent = pip
			outlined(pip, tostring(i), 17, { Name = "N", Size = UDim2.fromScale(1, 1), Stroke = 2, ZIndex = 6 })
		else
			pip.BackgroundColor3 = Color3.fromHex("#2e2440")
			Ui.stroke(if i == t.at + 1 then 3 else 2, if i == t.at + 1 then Color3.fromHex("#7dffb0") else Color3.fromHex("#5a4c70")).Parent = pip
			local kind = t.icons and t.icons[i]
			if kind then
				local icon = Icons.picture(kind, pip, 26)
				icon.AnchorPoint = Vector2.new(0.5, 0.5)
				icon.Position = UDim2.fromScale(0.5, 0.5)
				icon.ZIndex = 6
			else
				outlined(pip, tostring(i), 17, { Name = "N", Size = UDim2.fromScale(1, 1), Stroke = 2, ZIndex = 6 })
			end
			if i == t.at + 1 then
				outlined(holder, "NEXT", 15, { Name = "Next", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(xOf(i), cy + PIP / 2 + 4), Size = UDim2.fromOffset(70, 18), TextColor3 = Color3.fromHex("#7dffb0"), Stroke = 2, StrokeColor = Color3.fromHex("#0a2a14") })
			end
		end
		popLater(pip, 0.8 + i * 0.05, 0.3, 0.3)
	end
	return holder
end

-- ── The card ─────────────────────────────────────────────────────────────────────────────────────

local RIBBON = 34 -- how far the banner stands above the card

function RankUp.show(ctx: any, o: Opts, onClose: () -> ()): Instance
	local th = THEMES[o.theme] or THEMES.taxi
	local overlay: Instance
	local conns: { RBXScriptConnection } = {}
	local function close()
		if Kit.closing(overlay) then
			return
		end
		for _, c in conns do
			c:Disconnect()
		end
		Kit.dismiss(overlay)
		onClose()
	end
	overlay = Kit.overlay(ctx, false, close)
	task.delay(0.25, function()
		if overlay.Parent ~= nil then
			Sfx.win()
		end
	end)

	-- Measured, not by eye (Kegan 2026-12-24 "alignment still looks bad"): the shield and the
	-- YOU GOT card are one block centred on the card, GAP apart; the card's face starts level with
	-- the shield's top edge and ends level with its point (its drop with the shield's shadow); the
	-- track runs exactly as wide as the block, TRACK_GAP under it; NEXT has BTN_GAP clear above the
	-- button, which stands over the bottom edge.
	local W = 660
	local GAP, PRIZE_W = 44, 316 -- (PRIZE_W with the card's outline)
	local BLOCK_W = SHIELD_W + GAP + PRIZE_W
	local BLOCK_X = (W - BLOCK_W) // 2
	local ROW_Y = 58
	local BADGE_X, BADGE_Y = BLOCK_X + SHIELD_W // 2, ROW_Y
	local SHIELD_TOP, SHIELD_TIP = 7, 213 -- the picture's top edge and point (its shadow ends 6 under it)
	-- (A shadowed card's face sits its drop above its frame, which ends at the drop's foot.)
	local PRIZE_DROP = 6
	-- (And its white outline stands 3 outside its face.)
	local PRIZE_LINE = 3
	local PRIZE_X, PRIZE_Y = BLOCK_X + SHIELD_W + GAP + PRIZE_LINE, ROW_Y + SHIELD_TOP + PRIZE_LINE + PRIZE_DROP
	local PRIZE_H = SHIELD_TIP - SHIELD_TOP - 2 * PRIZE_LINE
	local TRACK_GAP = 24
	local TRACK_Y = ROW_Y + SHIELD_H + TRACK_GAP
	local TRACK_H = 70 -- the pips (50 tall at most) and NEXT under them
	local BTN_H, BTN_OVER, BTN_GAP = 66, 26, 24
	local h = if o.track then TRACK_Y + TRACK_H + BTN_GAP + (BTN_H - BTN_OVER) else ROW_Y + SHIELD_H + BTN_GAP + (BTN_H - BTN_OVER)

	local hud = (ctx.gui :: Instance):FindFirstChildOfClass("UIScale") :: UIScale?
	local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local hs = if hud then hud.Scale else 1
	local fit = math.min(1, (view.X / hs - 24) / (W + 10), (view.Y / hs - 20) / (h + RIBBON + BTN_OVER + 14))
	local holder = Ui.new("Frame", { Name = "RankUpFit", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, math.floor((RIBBON - BTN_OVER) * fit / 2)), Size = UDim2.fromOffset(W, h), BackgroundTransparency = 1, ZIndex = 2, Parent = overlay })
	Ui.new("UIScale", { Scale = fit, Parent = holder })

	local card, face = Ui.shadowed({ Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, h), ZIndex = 2, Parent = holder }, {
		radius = 30,
		drop = 10,
		color = Ui.WHITE,
		colors = "gold",
		baseColor = Color3.fromHex("#b8680a"),
		class = "TextButton",
	})
	face.Selectable = false
	if Motion.live() then
		local s = Motion.scaleOf(card)
		s.Scale = 0.35
		Motion.tween(s, 0.5, { Scale = 1 }, "Back")
	end

	-- The stage in the theme's colours, golden rays turning behind the shield.
	local stage = Ui.new("Frame", { Name = "Stage", Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 1, -20), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 2, Parent = face }, {
		Ui.corner(22),
	})
	Ui.new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex(th.stage[1])),
			ColorSequenceKeypoint.new(0.5, Color3.fromHex(th.stage[2])),
			ColorSequenceKeypoint.new(1, Color3.fromHex(th.stage[3])),
		}),
		Parent = stage,
	})
	local bg = RarityBg.new(stage, { corner = 22, focus = Vector2.new((BADGE_X - 10) / (W - 20), (BADGE_Y + 90) / (h - 20)), ownBase = true })
	bg:show({ rank = "legendary", color = Color3.fromHex(th.glow) })

	-- The banner across the top edge.
	local headSize = 38
	while headSize > 26 and Ui.textWidth(o.head, headSize) + 110 > W - 40 do
		headSize -= 2
	end
	local bw = Ui.textWidth(o.head, headSize) + 110
	local banner, bface = Ui.shadowed({ Name = "Banner", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -RIBBON), Size = UDim2.fromOffset(bw, 70), ZIndex = 8, Parent = face }, {
		radius = 20,
		drop = 6,
		color = Ui.WHITE,
		baseColor = Color3.fromHex("#b8680a"),
	})
	banner.ZIndex = 8
	bface.ZIndex = 8
	grad(bface, "#ffe066", "#f5a312")
	Ui.stroke(3, INK).Parent = bface
	outlined(bface, o.head, headSize, { Name = "Title", Size = UDim2.fromScale(1, 1), ZIndex = 9 })
	popLater(banner, 0.2, 1.5, 0.45)

	local badge = shield(face, BADGE_X, BADGE_Y, o, th)
	popLater(badge, 0.35, 0.2, 0.55)
	local prize = prizeCard(face, PRIZE_X, PRIZE_Y, PRIZE_W - 2 * PRIZE_LINE, PRIZE_H, o, conns, 0.7)
	popLater(prize, 0.6, 0.3, 0.45)
	if o.track then
		track(face, BLOCK_X, TRACK_Y, BLOCK_W, o.track, th)
	end

	local btnText = o.button or "Awesome!"
	local btn = Ui.buy({ Name = "Done", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, BTN_OVER - BTN_H), Size = UDim2.fromOffset(math.max(260, Ui.textWidth(btnText, 34) + 70), BTN_H), ZIndex = 8, Parent = face }, btnText, "green", close, 34)
	btn.ZIndex = 8
	local btnFace = btn:FindFirstChild("Face") :: GuiObject?
	if btnFace then
		Ui.shine(btnFace, 2.2)
	end
	popLater(btn, 1.4, 0.3, 0.4)

	task.delay(0.45, function()
		if Kit.closing(overlay) then
			return
		end
		local at = Juice.centerOf(badge)
		if at then
			Juice.confetti(at, { count = 60, power = 1 })
			Juice.sparkles(at, { count = 10, spread = 2.2 })
		end
		Juice.celebrate(2)
	end)
	return overlay
end

return RankUp
