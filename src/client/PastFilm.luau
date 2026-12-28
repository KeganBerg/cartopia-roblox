--!strict
-- "Moon Over Velora", the picture showing at the Skyline Drive-In in 1955 (shared/PastPlaces): a
-- minute of silver film on a loop, drawn in frames rather than filmed. A countdown, the title, a
-- drive by moonlight, a dance under paper lanterns, the city lights ahead, and THE END. Everyone
-- sees the same moment of it (the shared server clock).
--
--   PastFilm.attach(part)   the film on a screen's front face; PastFilm.show(film, t) draws second t
--   PastFilm.step(t)        every film that's up (client/Past calls it while they're in 1955)

local SignText = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SignText")) :: any

local PastFilm = {}

local W, H = 920, 440
PastFilm.W, PastFilm.H = W, H
PastFilm.LENGTH = 60

type Film = {
	root: Frame,
	scenes: { [string]: Frame },
	parts: { [string]: any },
	cover: Frame,
	flicker: Frame,
	scratch: Frame,
}

local function rgb(hex: string): Color3
	return Color3.fromHex(hex)
end

-- A plain frame by its middle; round: 1 for a circle or pill, less for soft corners in pixels.
local function shape(parent: Instance, x: number, y: number, w: number, h: number, colour: string, round: number?, z: number?, rot: number?): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = rgb(colour)
	f.BorderSizePixel = 0
	f.ZIndex = z or 1
	f.Rotation = rot or 0
	if round then
		local c = Instance.new("UICorner")
		c.CornerRadius = if round <= 1 then UDim.new(round / 2, 0) else UDim.new(0, round)
		c.Parent = f
	end
	f.Parent = parent
	return f
end

local function group(parent: Instance, name: string, z: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = UDim2.fromOffset(W, H)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ZIndex = z or 1
	f.Parent = parent
	return f
end

local function fade(f: Frame, top: string, bottom: string)
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(rgb(top), rgb(bottom))
	g.Rotation = 90
	g.Parent = f
end

local function words(parent: Instance, text: string, x: number, y: number, w: number, h: number, colour: string, z: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromOffset(x, y)
	l.Size = UDim2.fromOffset(w, h)
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextColor3 = rgb(colour)
	l.TextScaled = true
	l.Font = Enum.Font.LuckiestGuy
	l.ZIndex = z or 5
	SignText.mark(l, "LuckiestGuy")
	l.Parent = parent
	return l
end

local function night(scene: Frame, moonX: number, moonY: number, moon: number)
	fade(shape(scene, W / 2, H / 2, W + 20, H + 20, "#ffffff"), "#1f242c", "#a9b1b8")
	for i = 1, 16 do
		local s = 2 + i % 3
		shape(scene, (i * 173) % W, (i * 67) % 190 + 8, s, s, "#e6eaec", 1)
	end
	for i = 0, 11 do -- (its glow, soft: many faint discs rather than a ring or two)
		local k = 1.85 - i * 0.07
		shape(scene, moonX, moonY, moon * k, moon * k, "#dfe4e6", 1).BackgroundTransparency = 0.965
	end
	shape(scene, moonX, moonY, moon, moon, "#f4f5f1", 1)
	shape(scene, moonX - moon * 0.18, moonY - moon * 0.12, moon * 0.2, moon * 0.2, "#dfe1dd", 1)
	shape(scene, moonX + moon * 0.16, moonY + moon * 0.2, moon * 0.14, moon * 0.14, "#dfe1dd", 1)
	shape(scene, moonX + moon * 0.2, moonY - moon * 0.2, moon * 0.09, moon * 0.09, "#dfe1dd", 1)
end

-- A strip twice the screen's width that slides left and starts over: `draw` fills one width of it.
local function strip(scene: Frame, z: number, draw: (g: Frame, x0: number) -> ()): Frame
	local g = group(scene, "Strip", z)
	draw(g, 0)
	draw(g, W)
	return g
end

-- The open car side on, heading right, its two in the front: bones for `drive` to move.
local function car(scene: Frame, z: number): { [string]: any }
	local g = Instance.new("Frame")
	g.Name = "Car"
	g.AnchorPoint = Vector2.new(0.5, 0.5)
	g.Size = UDim2.fromOffset(400, 170)
	g.BackgroundTransparency = 1
	g.ZIndex = z
	g.Parent = scene
	-- (The two of them, behind the door.)
	local scarf = shape(g, 150, 48, 52, 12, "#f1f3f2", 1, 1, 8)
	shape(g, 186, 78, 44, 52, "#c9cfd2", 16, 2)
	shape(g, 187, 44, 34, 38, "#e4e1da", 1, 3)
	shape(g, 180, 38, 40, 34, "#3a3f46", 1, 2)
	shape(g, 240, 78, 48, 54, "#2a2f36", 16, 2)
	shape(g, 242, 42, 34, 38, "#d6d2ca", 1, 3)
	shape(g, 240, 30, 50, 8, "#15181c", 1, 5)
	shape(g, 239, 20, 32, 20, "#15181c", 6, 5)
	-- Its body: a long low hull, the bonnet, a tail fin, chrome down the side.
	shape(g, 200, 112, 372, 52, "#eceff0", 22, 6)
	shape(g, 312, 100, 140, 40, "#eceff0", 20, 6)
	shape(g, 58, 90, 96, 22, "#eceff0", 8, 6, 14)
	shape(g, 200, 118, 340, 7, "#8b949b", 1, 7)
	shape(g, 176, 98, 2, 44, "#a4acb2", nil, 7)
	shape(g, 262, 98, 2, 44, "#a4acb2", nil, 7)
	shape(g, 284, 64, 6, 58, "#59626a", 1, 6, -24)
	shape(g, 24, 100, 16, 16, "#6b747b", 1, 8)
	shape(g, 376, 104, 18, 24, "#ffffff", 1, 8)
	shape(g, 200, 136, 392, 9, "#aab2b8", 1, 7)
	local beam = shape(g, 500, 116, 230, 46, "#ffffff", nil, 1, 4)
	local bg = Instance.new("UIGradient")
	bg.Transparency = NumberSequence.new(0.45, 1)
	bg.Parent = beam
	local wheels = {}
	for i, x in { 92, 308 } do
		shape(g, x, 128, 66, 58, "#15181c", 1, 7)
		shape(g, x, 138, 58, 58, "#1d2126", 1, 8)
		shape(g, x, 138, 42, 42, "#f3f4f2", 1, 9)
		shape(g, x, 138, 28, 28, "#7d868d", 1, 10)
		wheels[i] = shape(g, x, 138, 24, 5, "#e6eaec", 1, 11)
	end
	return { frame = g, scarf = scarf, wheels = wheels }
end

local function road(scene: Frame, z: number): Frame
	shape(scene, W / 2, 400, W + 20, 110, "#23272d", nil, z)
	shape(scene, W / 2, 347, W + 20, 5, "#6e767d", nil, z)
	return strip(scene, z + 1, function(g, x0)
		for i = 0, 4 do
			shape(g, x0 + 60 + i * W / 5, 410, 84, 8, "#d5d9da", 1, 1)
		end
	end)
end

local function build(root: Frame): Film
	local scenes: { [string]: Frame } = {}
	local parts: { [string]: any } = {}

	-- The countdown: a grey leader, two rings, a hand sweeping round.
	local s = group(root, "Count")
	scenes.count = s
	fade(shape(s, W / 2, H / 2, W + 20, H + 20, "#ffffff"), "#8e959b", "#b9bfc3")
	shape(s, W / 2, H / 2, W + 20, 3, "#3a4048")
	shape(s, W / 2, H / 2, 3, H + 20, "#3a4048")
	for _, d in { 330, 270 } do
		local ring = shape(s, W / 2, H / 2, d, d, "#ffffff", 1, 2)
		ring.BackgroundTransparency = 1
		local st = Instance.new("UIStroke")
		st.Thickness = 5
		st.Color = rgb("#f2f4f4")
		st.Parent = ring
	end
	parts.hand = group(s, "Hand", 2)
	parts.hand.AnchorPoint = Vector2.new(0.5, 0.5)
	parts.hand.Position = UDim2.fromOffset(W / 2, H / 2)
	parts.hand.Size = UDim2.fromOffset(330, 330)
	shape(parts.hand, 165, 82, 5, 165, "#3a4048", 1, 2)
	parts.number = words(s, "3", W / 2, H / 2 + 6, 220, 190, "#22262c", 4)

	-- The title, over the moon.
	s = group(root, "Title")
	scenes.title = s
	night(s, W / 2, 190, 300)
	parts.titleHills = strip(s, 2, function(g, x0)
		for i = 0, 3 do
			shape(g, x0 + 110 + i * W / 4, 480, 380, 220 + (i % 2) * 50, "#2b3038", 1)
		end
	end)
	parts.titleWords = words(s, "MOON OVER\nVELORA", W / 2, 205, 620, 210, "#ffffff", 5)
	local st = Instance.new("UIStroke")
	st.Thickness = 7
	st.Color = rgb("#1b1f25")
	st.Parent = parts.titleWords

	-- The drive: moon, far hills, near trees and poles, the open car.
	s = group(root, "Drive")
	scenes.drive = s
	night(s, 690, 105, 120)
	parts.far = strip(s, 2, function(g, x0)
		for i = 0, 3 do
			shape(g, x0 + 115 + i * W / 4, 370, 340, 170 + (i % 2) * 60, "#6d767e", 1)
		end
	end)
	parts.near = strip(s, 3, function(g, x0)
		for i = 0, 4 do
			local x = x0 + 92 + i * W / 5
			shape(g, x, 318, 9, 60, "#2c3138")
			shape(g, x, 268, 74 + (i % 3) * 14, 84, "#363c44", 1)
			shape(g, x + 30, 288, 56, 52, "#363c44", 1)
		end
	end)
	parts.poles = strip(s, 4, function(g, x0)
		for i = 0, 1 do
			local x = x0 + 200 + i * W / 2
			shape(g, x, 225, 11, 250, "#1b1f24")
			shape(g, x, 122, 86, 8, "#1b1f24", 1)
			shape(g, x, 146, 66, 7, "#1b1f24", 1)
		end
	end)
	parts.dashes = road(s, 5)
	parts.car = car(s, 8)

	-- The dance: a terrace by moonlight, a string of paper lanterns, the two of them turning.
	s = group(root, "Dance")
	scenes.dance = s
	night(s, W / 2, 190, 270)
	parts.lanterns = {}
	for i = 0, 8 do
		local x = 30 + i * 107
		local y = 46 + math.sin((i % 4) / 4 * math.pi) * 30
		shape(s, x, y - 24, 2, 26, "#2c3138", nil, 3)
		parts.lanterns[i + 1] = { f = shape(s, x, y, 34, 40, "#f1ede0", 1, 4), x = x, y = y }
	end
	shape(s, W / 2, 415, W + 20, 90, "#30363e", nil, 3)
	shape(s, W / 2, 371, W + 20, 6, "#8b949b", nil, 4)
	for i = 0, 14 do
		shape(s, 20 + i * 63, 344, 8, 50, "#59626a", 4, 2)
	end
	shape(s, W / 2, 318, W + 20, 9, "#59626a", nil, 2)
	local pair = group(s, "Pair", 6)
	pair.AnchorPoint = Vector2.new(0.5, 1)
	pair.Size = UDim2.fromOffset(240, 270)
	parts.pair = pair
	parts.shade = shape(s, W / 2, 404, 210, 20, "#1b1f24", 1, 5)
	-- (Him: suit and hat; her: a full skirt that swings.)
	shape(pair, 80, 218, 24, 96, "#1d2127", 8, 2, 3)
	shape(pair, 104, 218, 24, 96, "#1d2127", 8, 2, -4)
	shape(pair, 92, 128, 62, 108, "#1d2127", 20, 3)
	shape(pair, 96, 60, 38, 42, "#d6d2ca", 1, 4)
	shape(pair, 94, 44, 58, 9, "#101317", 1, 5)
	shape(pair, 93, 32, 37, 24, "#101317", 7, 5)
	shape(pair, 150, 250, 10, 30, "#e4e1da", 5, 2)
	shape(pair, 166, 250, 10, 30, "#e4e1da", 5, 2)
	shape(pair, 152, 128, 40, 74, "#aab4bb", 16, 4)
	parts.skirt = shape(pair, 158, 200, 116, 84, "#aab4bb", 34, 4)
	shape(pair, 158, 170, 60, 50, "#aab4bb", 20, 4)
	shape(pair, 150, 74, 34, 38, "#e4e1da", 1, 5)
	shape(pair, 159, 70, 38, 42, "#3a3f46", 1, 4)
	shape(pair, 172, 90, 22, 28, "#3a3f46", 1, 4)
	shape(pair, 124, 112, 72, 15, "#1d2127", 1, 6, 6)
	shape(pair, 60, 96, 74, 13, "#1d2127", 1, 2, -24)
	shape(pair, 26, 80, 14, 14, "#d6d2ca", 1, 3)

	-- The city ahead: towers with their windows lit sliding by behind the car.
	s = group(root, "City")
	scenes.city = s
	night(s, 170, 100, 110)
	parts.towers = strip(s, 2, function(g, x0)
		for i = 0, 7 do
			local h = 120 + (i * 53) % 130
			local x = x0 + 58 + i * W / 8
			shape(g, x, 350 - h / 2, 96, h, if i % 2 == 0 then "#3b424b" else "#4d555e")
			if i % 3 == 1 then
				shape(g, x, 350 - h - 18, 6, 40, "#3b424b", 1)
			end
			for r = 0, math.floor(h / 34) - 1 do
				for c = -1, 1 do
					if (i * 7 + r * 5 + c * 3) % 4 ~= 0 then
						shape(g, x + c * 27, 350 - h + 22 + r * 32, 13, 17, "#f1ede0", nil, 2)
					end
				end
			end
		end
	end)
	parts.cityDashes = road(s, 5)
	parts.cityCar = car(s, 8)

	-- And they drove off into the moon.
	s = group(root, "End")
	scenes.fin = s
	night(s, W / 2, 200, 320)
	shape(s, W / 2, 470, W + 40, 160, "#2b3038", nil, 2)
	parts.finWords = words(s, "THE END", W / 2, 206, 560, 150, "#ffffff", 5)
	st = Instance.new("UIStroke")
	st.Thickness = 7
	st.Color = rgb("#1b1f25")
	st.Parent = parts.finWords

	local cover = shape(root, W / 2, H / 2, W + 40, H + 40, "#0d0f12", nil, 20)
	local flicker = shape(root, W / 2, H / 2, W + 40, H + 40, "#ffffff", nil, 21)
	local scratch = shape(root, 100, H / 2, 2, H, "#f4f5f1", nil, 22)
	return { root = root, scenes = scenes, parts = parts, cover = cover, flicker = flicker, scratch = scratch }
end

local ORDER = { { "count", 0 }, { "title", 4 }, { "drive", 11 }, { "dance", 27 }, { "city", 42 }, { "fin", 54 } }
local DIP = 0.45

local function slide(g: Frame, x: number)
	g.Position = UDim2.fromOffset(-(x % W), 0)
end

local function drive(c: { [string]: any }, x: number, t: number)
	c.frame.Position = UDim2.fromOffset(x, 330 + math.sin(t * 5) * 1.6)
	c.frame.Rotation = math.sin(t * 2.3) * 0.5
	c.scarf.Rotation = 8 + math.sin(t * 9) * 7
	c.scarf.Size = UDim2.fromOffset(50 + math.sin(t * 7) * 6, 12)
	for _, w in c.wheels do
		w.Rotation = (t * 420) % 360
	end
end

function PastFilm.show(film: Film, now: number)
	local t = now % PastFilm.LENGTH
	local at = 1
	for i, s in ORDER do
		if t >= (s[2] :: number) then
			at = i
		end
	end
	local name, from = ORDER[at][1] :: string, ORDER[at][2] :: number
	local to = if ORDER[at + 1] then ORDER[at + 1][2] :: number else PastFilm.LENGTH
	for k, f in film.scenes do
		f.Visible = k == name
	end
	local p, s = film.parts, t - from
	if name == "count" then
		local left = 3 - math.floor(s / (to / 3))
		p.number.Text = tostring(math.clamp(left, 1, 3))
		p.hand.Rotation = (s / (to / 3) % 1) * 360
	elseif name == "title" then
		slide(p.titleHills, s * 10)
		p.titleWords.Size = UDim2.fromOffset(600 + s * 7, 203 + s * 2.4)
	elseif name == "drive" then
		slide(p.far, s * 16)
		slide(p.near, s * 120)
		slide(p.poles, s * 260)
		slide(p.dashes, s * 420)
		drive(p.car, 330 + s * 11, t)
	elseif name == "dance" then
		local sway = math.sin(s * 1.6)
		p.pair.Position = UDim2.fromOffset(W / 2 + sway * 46, 404 - math.abs(math.cos(s * 1.6)) * 5)
		p.pair.Rotation = sway * 3.5
		p.shade.Position = UDim2.fromOffset(W / 2 + 6 + sway * 46, 404)
		p.skirt.Rotation = -math.cos(s * 1.6) * 6
		p.skirt.Size = UDim2.fromOffset(116 + math.abs(math.cos(s * 1.6)) * 14, 84)
		for i, l in p.lanterns do
			l.f.Position = UDim2.fromOffset(l.x + math.sin(s * 1.1 + i) * 2.5, l.y)
			l.f.Rotation = math.sin(s * 1.1 + i) * 5
		end
	elseif name == "city" then
		slide(p.towers, s * 46)
		slide(p.cityDashes, s * 420)
		drive(p.cityCar, 300 + s * 26, t)
	else
		p.finWords.Size = UDim2.fromOffset(530 + s * 9, 142 + s * 2.4)
	end
	-- Each scene comes up out of the dark and goes back into it; the lamp breathes, and an old
	-- scratch runs down the film now and then.
	local dark = math.max(1 - s / DIP, 1 - (to - t) / DIP, 0)
	film.cover.BackgroundTransparency = 1 - math.clamp(dark, 0, 1)
	film.flicker.BackgroundTransparency = 0.95 + 0.03 * math.sin(t * 23) * math.sin(t * 7.3)
	film.scratch.Visible = math.sin(t * 0.9) > 0.8
	film.scratch.BackgroundTransparency = 0.7
	film.scratch.Position = UDim2.fromOffset(180 + math.floor(t * 0.143) * 211 % 600 + math.sin(t * 11) * 2, H / 2)
	film.root.Position = UDim2.fromOffset(math.sin(t * 9) * 0.8, math.sin(t * 6.1) * 1.1)
end

-- The film drawn into anything a frame can go in (a screen's SurfaceGui, a preview's ScreenGui).
function PastFilm.new(parent: Instance): Film
	local root = Instance.new("Frame")
	root.Name = "Film"
	root.Size = UDim2.fromOffset(W, H)
	root.BackgroundColor3 = rgb("#0d0f12")
	root.BorderSizePixel = 0
	root.ClipsDescendants = true
	root.Parent = parent
	return build(root)
end

local up: { [BasePart]: Film } = {}

function PastFilm.attach(part: BasePart)
	if up[part] then
		return
	end
	local g = Instance.new("SurfaceGui")
	g.Name = "Film"
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	g.CanvasSize = Vector2.new(W, H)
	g.LightInfluence = 0
	g.ClipsDescendants = true
	g.MaxDistance = 600
	up[part] = PastFilm.new(g)
	g.Parent = part
end

function PastFilm.step(t: number)
	for part, film in up do
		if part:IsDescendantOf(workspace) then
			PastFilm.show(film, t)
		else
			up[part] = nil
		end
	end
end

return PastFilm
