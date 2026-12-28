--!strict
-- The moving scenes behind the biggest secrets' prize cars (Popups/SecretPrize): the car races out
-- of the place it was found towards you, so everything beside it rushes in from the card's edges and
-- shrinks away behind it.
--
-- Drawn like client/RarityBg: soft pictures (tools/auratex, tools/auratex/scenes.mjs), no hard
-- lines, nothing past the card's rounded corners, one RenderStepped while it shows, still with
-- Reduced Motion.
--
--   if SceneBg.ready("tunnel") then
--       local bg = SceneBg.new(stage, "tunnel", { corner = 24, focus = Vector2.new(0.5, 0.27) })
--       bg:show({ color = accent })
--
-- Measures: 1 is from the scene's middle to its side at z = 1, which reaches the card's nearest
-- corner; what is z away is drawn 1/z as big; the ground lies 0.5 below the middle.

local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Tex = require(Shared:WaitForChild("AuraTextures")) :: any

local SceneBg = {}

local VIEW = 1.3 -- how far out a scene's still pictures go (tools/auratex/scenes.mjs has the same)
local PICTURE = 1024 -- their size in pixels
local GROUND = 0.5
local NEAR = 0.96 -- where things come in
local BY = 22 -- ZIndex of the farthest thing going by
local COMES_IN = 0.4 -- how far a piece goes while it comes in
local FADE_IN = 0.45
-- Roblox keeps an offset in whole pixels and draws an upright GuiObject at whole pixels too, so slow
-- pieces stepped along instead of gliding (Kegan, 2026-12-28: "smooth at 60 FPS"). Everything that
-- moves is placed by scale, which keeps fractions, and has a tilt too small to see.
local TILT = 0.01
local LONGEST = 1 / 30 -- the most a scene moves on in one frame: a hitch slows it, it never jumps
local LOAD_WAIT = 2 -- seconds a scene waits for its pictures before it starts anyway
local SLAT_W, SLAT_H = 0.94, 0.8 -- how much of its picture a bar fills, its soft edges left out
local WHITE = Color3.new(1, 1, 1)
local NIGHT = Color3.fromHex("#080b1d")
local WARM = Color3.fromHex("#ffcf87")

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

-- One layer of something: its picture, size (w, h), colour, how solid. turn: laid along the way it
-- moves.
type Layer = { key: string, w: number, h: number, color: Color3?, solid: number?, turn: boolean?, up: number? }
type Row = {
	kind: string, -- ring (round the whole scene), pair (one each side), scatter (anywhere), bar (across the ground)
	n: number,
	gap: number, -- how far apart, so n * gap is how far off they go
	far: { number }?, -- fades out from [1], gone after [2] more
	key: string?,
	x: number?,
	y: number?,
	xs: { number }?, -- scatter: between these to each side
	ys: { number }?,
	size: { number }?,
	color: Color3?,
	solid: number?,
	long: number?, -- bar: how long along the ground
	w: number?,
	layers: { Layer }?,
	spin: number?, -- scatter: degrees a second, at most
	wash: boolean?, -- its light catches the car as it goes by
	at: number?, -- how far along the first one starts
}
type Scene = {
	back: string,
	front: string?, -- what stands across the far end (the heads the cars come out of)
	over: string?, -- a still picture over the bars (the rails)
	speed: number,
	-- What stands still at the scene's far end: size in the measures above, y from the middle.
	middle: { { key: string, size: number, y: number?, wide: number?, color: Color3?, accent: boolean?, solid: number, pulse: number?, spin: number? } },
	rows: { Row },
	pool: Color3, -- the light round the car
	poolSolid: number?,
	-- What floats over the card: vy is parts of its height a second (up is less than 0).
	drift: { key: string, n: number, size: { number }, vy: { number }, color: Color3?, accent: boolean?, sway: number? }?,
}

SceneBg.SCENES = {
	-- Station 13: out of the Line Zero tunnel, iron ribs, wall lamps and sleepers going by.
	tunnel = {
		back = "tunnelwalls",
		over = "tunnelrails",
		speed = 3,
		middle = { { key = "glow", size = 0.57, accent = true, solid = 0.62, pulse = 0.12 } },
		rows = {
			{ kind = "bar", n = 18, gap = 1.15 / 3, w = 1.16, long = 0.13, color = hex("#7a5a40"), far = { 3.5, 3.5 } },
			{ kind = "ring", n = 8, gap = 1.15, key = "tunnelrib", far = { 5, 4 } },
			{
				kind = "pair", n = 8, gap = 1.15, x = 0.865, y = -0.248, far = { 5, 4 }, wash = true,
				layers = {
					{ key = "glow", w = 0.8, h = 0.62, color = WARM, solid = 0.5, turn = true },
					{ key = "glow", w = 0.26, h = 0.15, color = WARM:Lerp(WHITE, 0.75), turn = true },
				},
			},
		},
		pool = WARM,
	},
	-- The Inferno Gate: over the causeway out of the skull's mouth, lava on both sides, torches
	-- going by, embers rising.
	inferno = {
		back = "infernolava",
		front = "infernogate",
		speed = 2.4,
		middle = {
			{ key = "glow", size = 1.05, y = 0.02, color = hex("#ff5a1f"), solid = 0.5, pulse = 0.14 },
			{ key = "infernoeyes", size = 1, wide = 1.35, y = 0.05, solid = 0.7, pulse = 0.3 },
		},
		rows = {
			{
				kind = "pair", n = 6, gap = 1.4, x = 0.5, y = 0.14, far = { 4.5, 3.9 }, wash = true,
				layers = {
					{ key = "torchpost", w = 0.26, h = 0.78 },
					{ key = "glow", w = 0.8, h = 0.9, up = 0.36, color = hex("#ff7a1f"), solid = 0.5 },
					{ key = "glow", w = 0.15, h = 0.36, up = 0.43, color = hex("#ffd873") },
				},
			},
		},
		pool = hex("#ff8a3d"),
		poolSolid = 0.08,
		drift = { key = "ember", n = 16, size = { 8, 20 }, vy = { -0.2, -0.09 }, color = hex("#ffb45e"), sway = 0.02 },
	},
	-- The Temple of the Stone Serpent: down its hall, carved columns and green fire going by, the
	-- great serpent's eyes behind.
	serpent = {
		back = "serpenthall",
		front = "serpenthead",
		speed = 2.4,
		middle = {
			{ key = "glow", size = 0.9, y = -0.05, accent = true, solid = 0.42, pulse = 0.12 },
			{ key = "serpenteyes", size = 1, wide = 1.5, y = 0.08, solid = 0.75, pulse = 0.25 },
		},
		rows = {
			{ kind = "pair", n = 6, gap = 1.4, x = 0.86, y = -0.2, far = { 4.5, 3.9 }, layers = { { key = "serpentcolumn", w = 0.42, h = 1.44 } } },
			{
				kind = "pair", n = 6, gap = 1.4, at = 0.7, x = 0.78, y = -0.06, far = { 4.5, 3.9 }, wash = true,
				layers = {
					{ key = "glow", w = 0.8, h = 0.9, color = hex("#3dffa2"), solid = 0.42 },
					{ key = "glow", w = 0.15, h = 0.34, up = 0.03, color = hex("#d6ffe6") },
				},
			},
		},
		pool = hex("#9dffcb"),
		poolSolid = 0.16,
		drift = { key = "spark", n = 14, size = { 7, 15 }, vy = { -0.06, -0.02 }, color = hex("#c9ff9a"), sway = 0.03 },
	},
	-- Velora 1955: out of the ring of light at the end of Route 55, dusk over the canyon, pines and
	-- telephone poles going by.
	route55 = {
		back = "routecanyon",
		speed = 3,
		middle = {
			{ key = "glow", size = 1, color = hex("#ff9fd0"), solid = 0.55, pulse = 0.12 },
			{ key = "timering", size = 0.56, solid = 1, spin = -70 },
			{ key = "ring", size = 0.62, color = hex("#fff0dc"), solid = 0.55, pulse = 0.2 },
		},
		rows = {
			{ kind = "bar", n = 9, gap = 1, w = 0.055, long = 0.42, color = hex("#ffd56a"), far = { 5, 4 } },
			{ kind = "pair", n = 7, gap = 1.35, x = 0.84, y = 0.02, far = { 5, 4.4 }, layers = { { key = "roadpine", w = 0.62, h = 0.98 } } },
			{ kind = "pair", n = 5, gap = 1.89, at = 0.6, x = 0.64, y = -0.22, far = { 5, 4.4 }, layers = { { key = "roadpole", w = 0.6, h = 1.46 } } },
		},
		pool = hex("#ffc9a0"),
		drift = { key = "star", n = 9, size = { 14, 26 }, vy = { -0.035, -0.015 }, accent = true },
	},
	-- The Sky Climb: over the top of the clouds, they stream past on every side.
	clouds = {
		back = "skyabove",
		speed = 1.7,
		middle = {
			{ key = "glow", size = 1.1, y = -0.02, color = hex("#fff3cf"), solid = 0.75, pulse = 0.08 },
			{ key = "rays", size = 1.15, y = -0.02, color = hex("#fff6dc"), solid = 0.3, spin = 6 },
		},
		rows = {
			{ kind = "scatter", n = 20, gap = 0.36, key = "skycloud", xs = { 0.55, 1.15 }, ys = { -0.62, -0.1 }, size = { 0.5, 1 }, far = { 3.6, 3.5 }, solid = 0.95 },
			{ kind = "scatter", n = 26, gap = 0.28, key = "skycloud", xs = { 0.1, 1.2 }, ys = { 0.52, 0.78 }, size = { 0.75, 1.3 }, far = { 3.6, 3.5 }, solid = 0.95 },
		},
		pool = hex("#ffffff"),
		drift = { key = "star", n = 9, size = { 14, 26 }, vy = { -0.035, -0.015 }, accent = true },
	},
	-- Halloran's Lab: through the hall's concrete frames, the gravity core turning behind, crates
	-- floating off the floor.
	lab = {
		back = "labhall",
		speed = 2.6,
		middle = {
			{ key = "glow", size = 0.95, color = hex("#a970ff"), solid = 0.6, pulse = 0.14 },
			{ key = "labcore", size = 0.62, solid = 1, spin = 24 },
			{ key = "labring", size = 0.62, solid = 1, spin = -40 },
		},
		rows = {
			{ kind = "bar", n = 9, gap = 1, w = 0.05, long = 0.42, color = hex("#ffd23d"), far = { 5, 4 } },
			{ kind = "ring", n = 6, gap = 1.5, key = "labframe", far = { 5, 4 } },
			{ kind = "scatter", n = 9, gap = 1, key = "labcrate", xs = { 0.45, 0.75 }, ys = { -0.4, 0.3 }, size = { 0.14, 0.24 }, far = { 5, 4 }, spin = 50 },
		},
		pool = hex("#c7a6ff"),
		drift = { key = "star", n = 12, size = { 12, 22 }, vy = { -0.09, -0.04 }, accent = true },
	},
	-- Canary Deep: out along the drift on the old rails, timber sets, sleepers and lanterns going by,
	-- gems standing out of the walls.
	mine = {
		back = "minedrift",
		speed = 3,
		middle = { { key = "glow", size = 0.7, color = hex("#ffc861"), solid = 0.7, pulse = 0.12 } },
		rows = {
			{ kind = "bar", n = 16, gap = 0.45, w = 0.98, long = 0.14, color = hex("#7d5636"), far = { 3.5, 3.5 } },
			{ kind = "ring", n = 7, gap = 1.3, key = "minetimber", far = { 5, 4 } },
			{ kind = "pair", n = 6, gap = 1.5, at = 0.9, x = 1.02, y = 0.37, far = { 5, 4 }, layers = {
				{ key = "glow", w = 0.6, h = 0.55, color = hex("#a46bff"), solid = 0.4 },
				{ key = "minegems", w = 0.32, h = 0.32 },
			} },
			{
				kind = "pair", n = 7, gap = 1.3, at = 0.12, x = 0.62, y = -0.36, far = { 5, 4 }, wash = true,
				layers = {
					{ key = "glow", w = 0.75, h = 0.75, color = WARM, solid = 0.5 },
					{ key = "minelamp", w = 0.13, h = 0.195 },
				},
			},
		},
		pool = WARM,
		drift = { key = "spark", n = 12, size = { 7, 14 }, vy = { -0.05, -0.02 }, color = hex("#ffd79a"), sway = 0.025 },
	},
	-- Night at the Museum: down the great hall's red carpet with the sunrise coming in at its end, the
	-- old cars watching from their plinths, arches going over.
	gallery = {
		back = "galleryhall",
		speed = 2.6,
		middle = {
			{ key = "glow", size = 0.95, color = hex("#ffb06a"), solid = 0.7, pulse = 0.1 },
			{ key = "gallerydawn", size = 0.36, y = 0.02, solid = 1 },
			{ key = "rays", size = 0.8, color = hex("#ffe2ae"), solid = 0.22, spin = 5 },
		},
		rows = {
			{ kind = "ring", n = 6, gap = 1.5, key = "galleryarch", far = { 5, 4 } },
			{
				kind = "pair", n = 6, gap = 1.5, at = 0.75, x = 0.68, y = 0.29, far = { 5, 4 }, wash = true,
				layers = {
					{ key = "glow", w = 0.95, h = 0.75, color = hex("#a46bff"), solid = 0.42 },
					{ key = "gallerycar", w = 0.54, h = 0.54 },
				},
			},
		},
		pool = hex("#ffd9b0"),
		drift = { key = "star", n = 11, size = { 12, 24 }, vy = { -0.045, -0.015 }, accent = true },
	},
} :: { [string]: Scene }

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Every picture a scene uses.
function SceneBg.pictures(name: string): { string }
	local s = SceneBg.SCENES[name]
	local out = { s.back, "glow" }
	if s.front then
		table.insert(out, s.front)
	end
	if s.over then
		table.insert(out, s.over)
	end
	for _, m in s.middle do
		table.insert(out, m.key)
	end
	for _, row in s.rows do
		if row.key or row.kind == "bar" then
			table.insert(out, row.key or "slat")
		end
		for _, l in row.layers or {} do
			table.insert(out, l.key)
		end
	end
	if s.drift then
		table.insert(out, s.drift.key)
	end
	return out
end

-- Whether they're all uploaded (a build before its first publish keeps the ordinary glow).
function SceneBg.ready(name: string?): boolean
	if not name or not SceneBg.SCENES[name] then
		return false
	end
	for _, key in SceneBg.pictures(name) do
		if not Tex[key] or Tex[key].id == 0 then
			return false
		end
	end
	return true
end

local function picture(parent: Instance, key: string, z: number, color: Color3?): ImageLabel
	local img = Ui.new("ImageLabel", {
		Name = key,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ImageColor3 = color or WHITE,
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Stretch,
		ZIndex = z,
		Parent = parent,
	})
	Pictures.set(img, "Image", Tex[key].id)
	return img
end

function SceneBg.new(card: GuiObject, name: string, opts: { corner: number?, focus: Vector2? }?)
	local scene = SceneBg.SCENES[name]
	local o: any = opts or {}
	local corner = o.corner or 16
	local focus = o.focus or Vector2.new(0.5, 0.27)
	-- (Seeded, so a scene's clouds and crates are always the same well-spread lot.)
	local seed = Random.new(13)
	local function between(r: { number }): number
		return seed:NextNumber(r[1], r[2])
	end

	local root = Ui.new("Frame", { Name = "SceneBg", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 0, Visible = false, Parent = card })
	-- (AbsoluteSize is in screen pixels; this 100-unit probe turns it back into the card's own units.)
	local probe = Ui.new("Frame", { Name = "Probe", Size = UDim2.fromOffset(100, 100), BackgroundTransparency = 1, Visible = false, Parent = root })
	-- (Every layer has a ZIndex of its own: pieces that share one are drawn in no promised order. The
	-- far end is 2-9, or 11-19 over a front picture; what goes by is 22 and up, nearer over farther.)
	local stills = { picture(root, scene.back, 1) }
	if scene.front then
		table.insert(stills, picture(root, scene.front, 10))
	end
	if scene.over then
		table.insert(stills, picture(root, scene.over, 21))
	end
	for _, img in stills do
		Ui.corner(corner).Parent = img
	end
	local middles = {}
	for i, m in scene.middle do
		middles[i] = picture(root, m.key, if scene.front and m.key ~= "glow" then 10 + i else 1 + i, m.color)
	end

	-- What goes by: each piece of each row, made once and moved.
	local rows: { { row: Row, items: { any } } } = {}
	for _, row in scene.rows do
		local items = {}
		for i = 1, row.n do
			if row.kind == "bar" then
				items[i] = picture(root, "slat", 20, row.color)
			elseif row.kind == "ring" then
				items[i] = picture(root, row.key :: string, BY, row.color)
			elseif row.kind == "scatter" then
				local side = if i % 2 == 0 then 1 else -1
				items[i] = { img = picture(root, row.key :: string, BY, row.color), x = side * between(row.xs :: { number }), y = between(row.ys :: { number }), s = between(row.size :: { number }), turn = seed:NextNumber(0, 360), spin = seed:NextNumber(-1, 1) * (row.spin or 0) }
			else
				local both = {}
				for _, side in { -1, 1 } do
					for k, l in row.layers or {} do
						table.insert(both, { side = side, layer = l, k = k, img = picture(root, l.key, BY + k, l.color) })
					end
				end
				items[i] = both
			end
		end
		table.insert(rows, { row = row, items = items })
	end

	-- The light round the car, and its shadow on the ground.
	local pool = picture(root, "glow", 300, scene.pool)
	local under = picture(root, "glow", 301, Color3.new(0, 0, 0))
	-- A soft dark band along the bottom, under the name and the rewards.
	local shade = Ui.new("Frame", { Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = NIGHT, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 302, Parent = root }, {
		Ui.corner(corner),
		Ui.new("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.46, 1), NumberSequenceKeypoint.new(0.66, 0.3), NumberSequenceKeypoint.new(1, 0.1) }),
		}),
	})
	local sparks = {}
	local d = scene.drift or { key = "star", n = 9, size = { 14, 26 }, vy = { -0.035, -0.015 }, accent = true }
	if Tex[d.key] and Tex[d.key].id ~= 0 then
		for i = 1, d.n do
			sparks[i] = { img = picture(root, d.key, 303, d.color), x = seed:NextNumber(0.06, 0.94), y = seed:NextNumber(), s = between(d.size), ph = seed:NextNumber(0, math.pi * 2), sp = seed:NextNumber(1.4, 2.4), vy = between(d.vy) }
		end
	end

	local clock = 0 -- how long the scene has run, in the frames' own time
	local conn: RBXScriptConnection? = nil

	-- A moving piece, its middle at x, y and w by h (card units), as see-through as `clear`. One that
	-- can't be seen isn't drawn at all.
	local laid = Vector2.zero -- the card's size, in its own units
	local function put(img: ImageLabel, x: number, y: number, w: number, h: number, clear: number, turn: number?)
		if clear > 0.995 then
			img.Visible = false
			return
		end
		img.Visible = true
		img.Position = UDim2.fromScale(x / laid.X, y / laid.Y)
		img.Size = UDim2.fromScale(w / laid.X, h / laid.Y)
		img.Rotation = if turn and math.abs(turn) > TILT then turn else TILT
		img.ImageTransparency = clear
	end

	local function step()
		local unit = probe.AbsoluteSize.X / 100
		if unit <= 0 then
			return
		end
		local size = root.AbsoluteSize / unit
		if size.X < 4 or size.Y < 4 then
			return
		end
		local still = Motion.reduced()
		local t = if still then 1.3 else clock
		local a = if still then 1 else ease(t / FADE_IN)
		local function see(v: number): number -- how solid (0-1) a layer is, as its transparency
			return 1 - math.clamp(v, 0, 1) * a
		end
		local fx, fy = size.X * focus.X, size.Y * focus.Y
		-- To the nearest corner, less the bit its rounding takes off.
		local reach = math.sqrt(math.min(fx, size.X - fx) ^ 2 + math.min(fy, size.Y - fy) ^ 2) - corner * 0.45 - 2
		if size ~= laid then
			laid = size
			-- The piece of the still pictures the card shows, its own shape and its own rounded corners.
			local px = PICTURE / (2 * VIEW * reach)
			for _, img in stills do
				img.Position, img.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
				img.ImageRectOffset, img.ImageRectSize = Vector2.new(PICTURE / 2 - fx * px, PICTURE / 2 - fy * px), size * px
			end
		end
		for _, img in stills do
			img.ImageTransparency = see(1)
		end

		-- The far end: breathing, turning.
		local breathe = if still then 0.5 else math.sin(t * 2.1) * 0.5 + 0.5
		for i, m in scene.middle do
			local s = 2 * m.size * reach
			put(middles[i], fx, fy + (m.y or 0) * reach, s * (m.wide or 1), s, see(m.solid + (m.pulse or 0) * breathe), if still or not m.spin then nil else (t * (m.spin :: number)) % 360)
		end

		-- It pulls in fast and settles to a steady run. Each piece comes in at the card's edge and
		-- goes away behind the car.
		local gone = scene.speed * (t + 0.9 * (1 - math.exp(-2.2 * t)))
		local wash = 0
		for _, r in rows do
			local row = r.row
			local far = row.far or { 5, 4 }
			for i, item in r.items do
				local z = NEAR + ((i - 1) * row.gap + (row.at or 0) + gone) % (row.n * row.gap)
				local s = reach / z
				local on = ease((z - NEAR) / COMES_IN) * (1 - ease((z - far[1]) / far[2])) * (row.solid or 1)
				-- (In steps finer than any row's gap, so two of a row never share one.)
				local over = BY + 4 * math.max(0, math.floor((12 - z) * 4))
				if row.wash then
					wash += math.max(0, 1 - math.abs(z - 1.5) / 0.6) ^ 2
				end
				if row.kind == "bar" then
					local w, long = row.w or 1, row.long or 0.1
					local h = GROUND * reach * (1 / z - 1 / (z + long))
					put(item, fx, fy + GROUND * s - h / 2, s * w / SLAT_W, h / SLAT_H, see(on))
				elseif row.kind == "ring" then
					item.ZIndex = over
					put(item, fx, fy, s * 2, s * 2, see(on))
				elseif row.kind == "scatter" then
					item.img.ZIndex = over
					put(item.img, fx + item.x * s, fy + item.y * s, item.s * s, item.s * s, see(on), if row.spin then (item.turn + (if still then 0 else t * item.spin)) % 360 else nil)
				else
					for _, p in item do
						local l: Layer = p.layer
						local x, y = p.side * (row.x or 1), (row.y or 0) - (l.up or 0)
						p.img.ZIndex = over + p.k
						put(p.img, fx + x * s, fy + y * s, l.w * s, l.h * s, see(on * (l.solid or 1)), if l.turn then math.deg(math.atan(y / x)) else nil)
					end
				end
			end
		end

		-- The car's own light, a touch brighter as each pair of lamps goes by.
		put(pool, fx, fy + reach * 0.12, reach * 1.5, reach * 0.9, see((scene.poolSolid or 0.2) + 0.14 * math.min(1, wash)))
		put(under, fx, size.Y * 0.45, reach * 1.25, reach * 0.34, see(0.75))
		shade.BackgroundTransparency = 1 - a

		for _, sp in sparks do
			local tw = math.max(0, math.sin(t * sp.sp + sp.ph)) ^ 2
			local y = (sp.y + t * sp.vy) % 1
			local sz = sp.s * (0.55 + 0.45 * tw)
			put(sp.img, size.X * (sp.x + (d.sway or 0) * math.sin(t * sp.sp * 0.7 + sp.ph)), corner + (size.Y - corner * 2) * y, sz, sz, see(tw * math.min(1, y * 8, (1 - y) * 8)), (t * 40 + sp.ph * 57) % 90)
		end
	end

	local self = {}
	self.frame = root

	local function stop()
		if conn then
			conn:Disconnect()
			conn = nil
		end
	end

	-- color: the secret's own, for the parts of the scene marked accent.
	function self.show(_: any, l: { color: Color3 })
		for i, m in scene.middle do
			if m.accent then
				middles[i].ImageColor3 = l.color
			end
		end
		if d.accent then
			for _, sp in sparks do
				sp.img.ImageColor3 = WHITE:Lerp(l.color, 0.25)
			end
		end
		clock = 0
		root.Visible = true
		step()
		if conn then
			return
		end
		-- It starts once its pictures are here: they used to come in one by one, each a hitch.
		local waiting = Pictures.onClient
		if waiting then
			task.spawn(function()
				pcall(ContentProvider.PreloadAsync, ContentProvider, root:GetDescendants())
				waiting = false
			end)
		end
		local waited = 0
		conn = RunService.RenderStepped:Connect(function(dt: number)
			if not root.Parent then
				stop()
				return
			end
			if waiting and waited < LOAD_WAIT then
				waited += dt
				return
			end
			clock += math.min(dt, LONGEST)
			step()
		end)
	end

	function self.destroy(_: any)
		stop()
		root:Destroy()
	end

	root.Destroying:Connect(stop)
	return self
end

return SceneBg
