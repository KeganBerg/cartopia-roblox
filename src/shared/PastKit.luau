--!strict
-- What Velora of 1955 is built from (shared/PastTown lays it out): brick shop buildings with
-- cornices, sash windows and neon signs, small painted houses, cast-iron street lamps, parking
-- meters, phone booths and the like, as pieces in shared/IslandKit's shape, each in its caller's
-- frame. A building's frame: u across its front, v in from its glass (the street is at -v), y up
-- from the sidewalk. Plain arithmetic, so the tests and preview tools can use it.
--
-- lod: "near" (close up), "both" (near, and the simple shape further off), "fine" (the smallest
-- trimmings, only right up close).

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Kit = shared("IslandKit")
local Interiors = shared("Interiors")

local Past = {}

type Piece = { [string]: any }
type Out = { Piece }

local HALF_PI = math.pi / 2
local box, post, span, rod, hash, shade = Kit.box, Kit.post, Kit.span, Kit.rod, Kit.hash, Kit.shade
local DEPTH = Interiors.DEPTH

Past.H1 = 16.4 -- the shop floor's storey (the room inside is 15.6 high)
Past.H2 = 12 -- each storey over it
local H1, H2 = Past.H1, Past.H2

local STONE = "#d8cdb6"
local IRON = "#2c3a35"
local CHROME = "#cfd8de"
local PANE = "#5f8fa8"
local GLASS = "#a9d7e6"
Past.STONE, Past.IRON, Past.CHROME = STONE, IRON, CHROME

-- ---- Neon ---------------------------------------------------------------------------------------

-- Neon tubing round a rectangle on a face looking down -v: w by h, its middle at (u, y), the
-- corners rounded off by short slanting pieces.
function Past.neonFrame(out: Out, u: number, y: number, v: number, w: number, h: number, c: string, lod: string?)
	local t, r = 0.22, math.min(0.9, h * 0.2)
	local e = { lod = lod or "near", lamp = c }
	for _, s in { -1, 1 } do
		box(out, "NeonTube", "Block", u, y + s * h / 2, v, w - 2 * r, t, t, c, "Neon", e)
		box(out, "NeonTube", "Block", u + s * w / 2, y, v, t, h - 2 * r, t, c, "Neon", e)
		for _, q in { -1, 1 } do
			local p = box(out, "NeonBend", "Block", u + s * (w / 2 - r / 2), y + q * (h / 2 - r / 2), v, r * 1.45, t, t, c, "Neon", e)
			p.rz = -s * q * math.pi / 4
		end
	end
end

-- A sign hung out over the sidewalk edge-on: a tall panel read from up and down the street, its
-- letters one under another, neon round it and an arrow or star on top. (u: along the front.)
function Past.blade(out: Out, u: number, y0: number, word: string, c: string, neon: string, tc: string)
	local n = #word
	local ls = 2.3
	local h = n * ls + 1.8
	local d = 3.4
	local v = -0.9 - d / 2
	local y = y0 + h / 2
	box(out, "BladeSign", "Block", u, y, v, 0.9, h, d, c, "Metal", { lod = "both" })
	box(out, "BladeCap", "Block", u, y + h / 2 + 0.2, v, 1.1, 0.4, d + 0.3, CHROME, "Metal", { lod = "near" })
	box(out, "BladeCap", "Block", u, y - h / 2 - 0.2, v, 1.1, 0.4, d + 0.3, CHROME, "Metal", { lod = "near" })
	for k = 1, n do
		local ch = string.sub(word, k, k)
		if ch ~= " " then
			local p = box(out, "BladeLetter", "Block", u, y0 + h - 0.9 - (k - 0.5) * ls, v, d - 0.9, ls, 1, c, "Metal", { lod = "near", text = ch, tc = tc, font = "LuckiestGuy", ts = "none", glow = true, both = true, noFrame = true, pad = 0.05, dressed = true })
			p.ry = HALF_PI
		end
	end
	for _, s in { -1, 1 } do
		for _, e in { -1, 1 } do
			box(out, "NeonTube", "Block", u + s * 0.56, y, v + e * (d / 2 - 0.2), 0.16, h - 0.5, 0.18, neon, "Neon", { lod = "near", lamp = neon })
		end
	end
	for _, q in { 0.22, 0.78 } do
		box(out, "BladeArm", "Block", u, y0 + h * q, -0.5, 0.35, 0.35, 1.1, IRON, "Metal", { lod = "near" })
	end
end

-- A row of round bulbs from (u0, y, v) to (u1, y, v), as under a picture house's marquee.
function Past.bulbs(out: Out, a: { number }, b: { number }, step: number, c: string?, size: number?)
	local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2)
	local n = math.max(1, math.floor(len / step + 0.5))
	local s = size or 0.5
	for i = 0, n do
		local t = i / n
		box(out, "MarqueeBulb", "Ball", a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, s, s, s, c or "#ffe2a0", "Neon", { lod = "fine", lamp = c or "#ffe2a0" })
	end
end

-- ---- Shop buildings -----------------------------------------------------------------------------

export type Shop = {
	name: string,
	kind: string?, -- shared/Interiors' room behind the glass (nil: a shut one, its blinds down)
	w: number, -- the front, wall to wall
	up: number, -- storeys over the shop
	wall: string,
	trim: string,
	paint: string, -- the shopfront's own paint
	front: string, -- "awning" | "tile" | "wood"
	top: string, -- the roofline: "bracket" | "step" | "corbel" | "deco"
	head: string, -- over the windows: "flat" | "key" | "arch"
	stripe: { string }?,
	neon: string,
	tc: string,
	blade: string?, -- a neon blade sign's word
	extra: string?,
	year: string?,
	side: number?, -- the side (-1 | 1, along u) that stands open to a street: windows on it too
	ghost: string?, -- a painted advert fading on its side wall
}

-- An upstairs sash window whose middle is at (u, y) on a wall whose face is at v (looking to -v if
-- s = -1, +v if 1).
local function sash(out: Out, u: number, y: number, v: number, s: number, w: number, h: number, trim: string, head: string, seed: number)
	local function put(n: string, a: number, yy: number, off: number, ww: number, hh: number, d: number, c: string, m: string?, e: { [string]: any }?)
		return box(out, n, "Block", u + a, y + yy, v + s * off, ww, hh, d, c, m, e)
	end
	put("UpperGlass", 0, 0, 0.12, w, h, 0.24, PANE, "Glass", { lod = "both", t = 0.15, room = "home" })
	local frame = "#f3ecdc"
	for _, e in { -1, 1 } do
		put("SashSide", e * (w / 2 + 0.14), 0, 0.22, 0.34, h + 0.4, 0.44, frame, "Wood", { lod = "near" })
	end
	put("SashTop", 0, h / 2 + 0.12, 0.22, w, 0.34, 0.42, frame, "Wood", { lod = "near" })
	put("SashRail", 0, 0.1, 0.3, w, 0.34, 0.3, frame, "Wood", { lod = "near" })
	put("SashBar", 0, h / 4, 0.27, 0.16, h / 2 - 0.3, 0.16, frame, "Wood", { lod = "fine" })
	-- (Net curtains or a roller blind behind the glass now and then.)
	local k = hash(seed, 71)
	if k < 0.3 then
		put("RollerBlind", 0, h / 2 - h * 0.2, 0.26, w - 0.2, h * 0.38, 0.06, "#e9dcb8", "Fabric", { lod = "fine" })
	end
	put("Sill", 0, -h / 2 - 0.25, 0.42, w + 1.2, 0.5, 0.9, trim, "Limestone", { lod = "near" })
	if head == "arch" then
		-- A low brick-and-stone arch: five wedge stones fanned over the window.
		for i = -2, 2 do
			local a = i * 0.2
			local r = w * 1.35
			local p = put("ArchStone", math.sin(a) * r, h / 2 + 0.75 - (1 - math.cos(a)) * r, 0.3, w * 0.29, if i == 0 then 1.5 else 1.15, if i == 0 then 0.75 else 0.6, trim, "Limestone", { lod = "near" })
			p.rz = -a
		end
	else
		put("Lintel", 0, h / 2 + 0.75, 0.3, w + 1.1, 1, 0.6, trim, "Limestone", { lod = "near" })
		if head == "key" then
			put("Keystone", 0, h / 2 + 0.95, 0.42, 0.95, 1.5, 0.8, trim, "Limestone", { lod = "near" })
			put("LintelCap", 0, h / 2 + 1.36, 0.42, w + 1.6, 0.24, 0.95, trim, "Limestone", { lod = "fine" })
		end
	end
end
Past.sash = sash

-- The roofline across a front W wide at height y (its wall's top), the face at v = -0.6.
local function roofline(out: Out, W: number, y: number, style: string, wall: string, trim: string, year: string?, name: string)
	local f = -0.6
	local function put(n: string, u: number, yy: number, v: number, w: number, h: number, d: number, c: string, m: string?, e: { [string]: any }?)
		return box(out, n, "Block", u, y + yy, v, w, h, d, c, m, e)
	end
	if style == "bracket" then
		put("Frieze", 0, -1.1, f - 0.15, W, 2, 0.4, trim, "Wood", { lod = "near" })
		put("FriezeBead", 0, -2.2, f - 0.25, W, 0.25, 0.6, trim, "Wood", { lod = "near" })
		put("Crown", 0, 0.35, f - 1, W + 1, 0.7, 2.6, trim, "Wood", { lod = "both" })
		put("CrownLip", 0, 0.9, f - 1.25, W + 1.5, 0.45, 3.1, trim, "Wood", { lod = "both" })
		local n = math.floor(W / 4.2)
		for k = 0, n do
			local u = -W / 2 + 0.7 + k * (W - 1.4) / n
			put("Bracket", u, -0.75, f - 0.9, 0.7, 1.4, 1.5, shade(trim, 0.86), "Wood", { lod = "near" })
			put("BracketFoot", u, -1.75, f - 0.5, 0.55, 0.8, 0.8, shade(trim, 0.86), "Wood", { lod = "fine" })
		end
		local m = math.floor(W / 1.1)
		for k = 1, m - 1 do
			put("Dentil", -W / 2 + k * W / m, -0.2, f - 0.55, 0.5, 0.45, 0.8, trim, "Wood", { lod = "fine" })
		end
	elseif style == "step" then
		-- A stepped gable of brick with stone coping, the year in its middle.
		local steps = { { 1, 2 }, { 0.62, 4 }, { 0.3, 5.6 } }
		local from = 0
		for i, s in steps do
			put("StepWall", 0, (from + s[2]) / 2, -0.2, W * s[1], s[2] - from, 0.8, wall, "Brick", { lod = "both" })
			local inner = if steps[i + 1] then W * steps[i + 1][1] else 0
			if inner > 0 then
				for _, e in { -1, 1 } do
					put("Coping", e * (W * s[1] + inner) / 4, s[2] + 0.2, -0.2, (W * s[1] - inner) / 2 + 0.5, 0.45, 1.3, trim, "Limestone", { lod = "both" })
				end
			else
				put("Coping", 0, s[2] + 0.2, -0.2, W * s[1] + 0.6, 0.45, 1.3, trim, "Limestone", { lod = "both" })
			end
			from = s[2]
		end
		put("DateStone", 0, 3.2, f - 0.12, 6.4, 1.9, 0.35, trim, "Limestone", { lod = "near", text = year or "1922", tc = "#fff6df", ts = "#5a4630", font = "LuckiestGuy", noFrame = true, dressed = true, tw = 4 })
		put("StepBand", 0, 0.1, f - 0.15, W, 0.5, 0.5, trim, "Limestone", { lod = "near" })
	elseif style == "corbel" then
		-- Brick courses stepping out under a flat stone coping, with a row of little brick teeth.
		for i = 0, 2 do
			put("Course", 0, -1.6 + i * 0.55, f - 0.1 - i * 0.22, W, 0.55, 0.35 + i * 0.44, shade(wall, 0.92 + i * 0.05), "Brick", { lod = "near" })
		end
		local n = math.floor(W / 1.8)
		for k = 0, n - 1 do
			put("Tooth", -W / 2 + (k + 0.5) * W / n, -2.1, f - 0.15, 0.8, 0.5, 0.5, shade(wall, 0.9), "Brick", { lod = "fine" })
		end
		put("ParapetWall", 0, 1.1, -0.35, W, 2.2, 1.1, wall, "Brick", { lod = "both" })
		put("Coping", 0, 2.4, -0.35, W + 0.6, 0.5, 1.8, trim, "Limestone", { lod = "both" })
		if #name <= 12 then
			put("NameStone", 0, 1.05, f - 0.42, math.min(W - 6, 3 + #name * 0.95), 1.5, 0.25, trim, "Limestone", { lod = "near", text = name, tc = "#fff6df", ts = "#5a4630", font = "LuckiestGuy", noFrame = true, dressed = true, tw = 4 })
		end
	else -- "deco"
		put("ParapetWall", 0, 1.4, -0.3, W, 2.8, 1, wall, "SmoothPlastic", { lod = "both" })
		-- (A stepped tablet behind the fins, so they stand on something.)
		for i, q in { { 11.6, 1.6 }, { 8.6, 2.7 }, { 5.6, 3.8 } } do
			put("DecoTablet", 0, 2.8 + q[2] / 2, -0.3, q[1], q[2], 1 + i * 0.06, wall, "SmoothPlastic", { lod = "both" })
			put("TabletCap", 0, 2.8 + q[2] + 0.12, -0.3, q[1] + 0.3, 0.24, 1.3 + i * 0.06, trim, "SmoothPlastic", { lod = "near" })
		end
		for i = -3, 3 do
			local h = 7.6 - math.abs(i) * 1.15
			put("DecoFin", i * 1.5, h / 2 - 1.6, f - 0.35, 0.75, h, 0.7, trim, "SmoothPlastic", { lod = "both" })
		end
		for k = 0, 2 do
			put("DecoLine", 0, -0.4 - k * 0.7, f - 0.12, W, 0.28, 0.3, trim, "SmoothPlastic", { lod = "near" })
		end
		put("Coping", 0, 2.95, -0.3, W + 0.5, 0.4, 1.5, trim, "SmoothPlastic", { lod = "both" })
	end
end

-- The glass front of the shop floor: the piers, the windows and their bulkheads, the open doorway
-- and the sign band over it.
local function shopfront(out: Out, s: Shop, seed: number)
	local W = s.w
	local function put(n: string, shape: string, a: number, y: number, b: number, w: number, h: number, d: number, c: string, m: string?, e: { [string]: any }?): Piece
		return box(out, n, shape, a, y, b, w, h, d, c, m, e)
	end
	local tile = s.front == "tile"
	local fm = if tile then "SmoothPlastic" else "Wood"
	local paint = s.paint
	local dark, pale = shade(paint, 0.72), shade(paint, 1.18)
	for _, sx in { -1, 1 } do
		local g0, g1 = 3.4, W / 2 - 1.5
		local gw, ga = g1 - g0, sx * (3.4 + W / 2 - 1.5) / 2
		put("Pier", "Block", sx * (W / 2 - 0.75), 12.6 / 2, -0.3, 1.5, 12.6, 1.1, if tile then paint else s.wall, if tile then "SmoothPlastic" else "Brick", { lod = "both", solid = true })
		if tile then
			for k = 1, 5 do
				put("TileJoint", "Block", sx * (W / 2 - 0.75), k * 2.1, -0.86, 1.5, 0.06, 0.04, dark, "SmoothPlastic", { lod = "fine" })
			end
		else
			put("PierFoot", "Block", sx * (W / 2 - 0.75), 0.6, -0.42, 1.8, 1.2, 1.3, s.trim, "Limestone", { lod = "near" })
			put("PierCap", "Block", sx * (W / 2 - 0.75), 12.2, -0.42, 1.8, 0.7, 1.3, s.trim, "Limestone", { lod = "near" })
		end
		put("Bulkhead", "Block", ga, 1.2, -0.2, gw, 2.4, 0.7, paint, fm, { lod = "both", solid = true })
		if tile then
			put("ChromeStrip", "Block", ga, 0.35, -0.6, gw, 0.18, 0.1, CHROME, "Metal", { lod = "near" })
			put("ChromeStrip", "Block", ga, 1.25, -0.6, gw, 0.18, 0.1, CHROME, "Metal", { lod = "fine" })
		else
			local np = math.max(2, math.floor(gw / 3))
			for k = 0, np - 1 do
				local pa = ga - gw / 2 + (k + 0.5) * gw / np
				put("PanelRaise", "Block", pa, 1.25, -0.6, gw / np - 0.7, 1.4, 0.14, pale, "Wood", { lod = "near" })
				put("PanelIn", "Block", pa, 1.25, -0.68, gw / np - 1.3, 0.85, 0.1, paint, "Wood", { lod = "fine" })
			end
		end
		put("WindowSill", "Block", ga, 2.5, -0.46, gw + 0.1, 0.3, 0.97, if tile then CHROME else pale, if tile then "Metal" else "Wood", { lod = "near" })
		put("ShopGlass", "Block", ga, 2.6 + 4.6, -0.1, gw, 9.3, 0.3, GLASS, "Glass", { lod = "both", t = 0.6, solid = true })
		-- Small panes along the top of the window, and one upright in its middle.
		put("TransomRail", "Block", ga, 9.6, -0.28, gw, 0.3, 0.4, if tile then CHROME else paint, if tile then "Metal" else "Wood", { lod = "near" })
		local tn = math.max(3, math.floor(gw / 1.9))
		if not tile then
			for k = 1, tn - 1 do
				put("TransomBar", "Block", ga - gw / 2 + k * gw / tn, 10.8, -0.28, 0.16, 2.2, 0.3, paint, "Wood", { lod = "fine" })
			end
		end
		put("Mullion", "Block", ga, 6.1, -0.28, 0.28, 6.9, 0.36, if tile then CHROME else paint, if tile then "Metal" else "Wood", { lod = "near" })
		put("GlassHead", "Block", ga, 12.15, -0.28, gw, 0.6, 0.6, paint, fm, { lod = "near" })
		put("DoorPost", "Block", sx * 3.2, 6.2, -0.3, 0.55, 12.4, 0.85, paint, fm, { lod = "both" })
		-- The door, folded back against the window: glass in a frame, a brass push bar.
		put("DoorLeaf", "Block", sx * 3.05, 5.1, 1.55, 0.25, 9.8, 0.35, dark, "Wood", { lod = "near" })
		put("DoorLeaf", "Block", sx * 3.05, 5.1, 3.75, 0.25, 9.8, 0.35, dark, "Wood", { lod = "near" })
		put("DoorLeaf", "Block", sx * 3.05, 1, 2.65, 0.24, 1.7, 1.9, dark, "Wood", { lod = "near" })
		put("DoorLeaf", "Block", sx * 3.05, 9.6, 2.65, 0.24, 0.8, 1.9, dark, "Wood", { lod = "near" })
		put("DoorPane", "Block", sx * 3.05, 5.5, 2.65, 0.12, 7.4, 1.9, GLASS, "Glass", { lod = "near", t = 0.55 })
		put("PushBar", "Block", sx * 2.82, 4.4, 2.65, 0.14, 0.22, 2, "#d4a72c", "Metal", { lod = "fine" })
	end
	put("DoorHead", "Block", 0, 10.25, -0.3, 6, 0.4, 0.8, paint, fm, { lod = "near" })
	put("Transom", "Block", 0, 11.3, -0.15, 5.9, 1.8, 0.24, GLASS, "Glass", { lod = "near", t = 0.5 })
	put("DoorTop", "Block", 0, 12.4, -0.3, 6.9, 0.45, 0.85, paint, fm, { lod = "near" })
	put("Doormat", "Block", 0, 0.06, -1.6, 4.4, 0.1, 2, "#4a3a2e", "Fabric", { lod = "fine" })
	-- The sign band and its sign.
	put("SignBand", "Block", 0, (12.6 + H1) / 2, -0.35, W - 0.1, H1 - 12.6, 0.9, paint, fm, { lod = "both", solid = true })
	local sw = math.min(W - 3.4, 4 + #s.name * 1.15)
	if tile then
		put("SignBack", "Block", 0, 14.55, -0.92, sw + 1.6, 3, 0.3, dark, "SmoothPlastic", { lod = "near" })
		put("ShopSign", "Block", 0, 14.55, -1.1, sw, 2.3, 0.2, dark, "SmoothPlastic", { lod = "both", text = s.name, tc = s.tc, font = "LuckiestGuy", ts = "none", glow = true, noFrame = true, dressed = true })
		Past.neonFrame(out, 0, 14.55, -1.14, sw + 1.1, 2.6, s.neon)
		-- A flat canopy with a chrome edge and a line of neon round it.
		put("Canopy", "Block", 0, 12.35, -3.2, W - 0.6, 0.55, 5.2, "#eef1f2", "Metal", { lod = "both" })
		put("CanopyEdge", "Block", 0, 12.35, -5.85, W - 0.5, 0.7, 0.2, CHROME, "Metal", { lod = "near" })
		put("NeonLine", "Block", 0, 12.35, -6, W - 0.9, 0.2, 0.2, s.neon, "Neon", { lod = "both", lamp = s.neon })
		for _, sx in { -1, 1 } do
			put("NeonLine", "Block", sx * (W / 2 - 0.22), 12.35, -3.4, 0.2, 0.2, 4.8, s.neon, "Neon", { lod = "near", lamp = s.neon })
			rod(out, "CanopyStay", { sx * (W / 2 - 2.4), 15.6, -0.8 }, { sx * (W / 2 - 2.4), 12.6, -5 }, 0.16, "#8d979d", "Metal", { lod = "near" })
		end
		for k = 0, math.floor(W / 5) do
			put("CanopyLight", "Cylinder", -W / 2 + 2 + k * (W - 4) / math.floor(W / 5), 12.04, -3.4, 0.14, 1, 1, "#fff1cf", "Neon", { lod = "fine", rz = HALF_PI, lamp = "#ffe2a8" })
		end
	else
		put("BandTop", "Block", 0, H1 - 0.1, -0.77, W + 0.5, 0.5, 1.66, pale, "Wood", { lod = "both" })
		put("BandFoot", "Block", 0, 12.72, -0.75, W + 0.1, 0.3, 1.2, pale, "Wood", { lod = "near" })
		put("ShopSign", "Block", 0, 14.45, -0.95, sw, 2.5, 0.3, dark, "Wood", { lod = "both", text = s.name, tc = s.tc, font = "LuckiestGuy", ts = "none", glow = true })
		-- Gooseneck lamps leaning over the sign.
		local nl = if sw > 18 then 3 else 2
		for k = 0, nl - 1 do
			local a = (k - (nl - 1) / 2) * sw / nl
			rod(out, "GooseNeck", { a, H1 + 0.1, -0.9 }, { a, H1 + 1.1, -1.9 }, 0.16, IRON, "Metal", { lod = "fine" })
			rod(out, "GooseNeck", { a, H1 + 1.1, -1.9 }, { a, H1 + 0.5, -2.6 }, 0.16, IRON, "Metal", { lod = "fine" })
			put("GooseShade", "Cylinder", a, H1 + 0.3, -2.7, 0.4, 1.3, 1.3, IRON, "Metal", { lod = "fine", rz = HALF_PI })
			put("GooseBulb", "Ball", a, H1 + 0.02, -2.7, 0.6, 0.6, 0.6, "#fff1cf", "Neon", { lod = "fine", lamp = "#ffdf9e" })
		end
	end
	if s.front == "awning" then
		-- A striped canvas awning over each window, let out over the sidewalk.
		local stripes = s.stripe or { "#c62828", "#f8f1e2" }
		for _, sx in { -1, 1 } do
			local g0, g1 = 3.5, W / 2 - 0.9
			local n = math.max(5, math.floor((g1 - g0) / 1.3))
			local bw = (g1 - g0) / n
			for k = 0, n - 1 do
				local a = sx * (g0 + (k + 0.5) * bw)
				local odd = k % 2 == 1
				put("Awning", "Block", a, 11.15, -2.95, if odd then bw else bw + 0.04, if odd then 0.22 else 0.18, 5.3, stripes[k % 2 + 1], "Fabric", { lod = "both", rx = -0.42 })
				put("Valance", "Block", a, 9.55, -5.38, if odd then bw else bw + 0.04, 0.95, if odd then 0.14 else 0.1, stripes[k % 2 + 1], "Fabric", { lod = "near" })
				put("Scallop", "Cylinder", a, 9.08, -5.38, 0.12, bw, bw, stripes[k % 2 + 1], "Fabric", { lod = "fine", ry = HALF_PI })
			end
			for _, e in { g0 + 0.1, g1 - 0.1 } do
				rod(out, "AwningArm", { sx * e, 9.6, -0.7 }, { sx * e, 9.75, -5.2 }, 0.14, "#8d979d", "Metal", { lod = "fine" })
			end
		end
	end
end

-- One shop building, its glass at v = 0.
function Past.shop(out: Out, s: Shop, seed: number)
	local W, D = s.w, DEPTH
	local top = H1 + s.up * H2
	local mat = if s.top == "deco" then "SmoothPlastic" else "Brick"
	local function put(n: string, shape: string, a: number, y: number, b: number, w: number, h: number, d: number, c: string, m: string?, e: { [string]: any }?): Piece
		return box(out, n, shape, a, y, b, w, h, d, c, m, e)
	end
	-- Party walls and the back, up past the roof as a parapet.
	for _, sx in { -1, 1 } do
		put("SideWall", "Block", sx * (W / 2 + 0.4), (top + 2) / 2, D / 2 + 0.2, 0.8, top + 2, D + 1.4, s.wall, mat, { lod = "both", solid = true })
		put("SideCoping", "Block", sx * (W / 2 + 0.4), top + 2.15, D / 2 + 0.2, 1.3, 0.35, D + 1.8, s.trim, "Limestone", { lod = "near" })
		put("Quoin", "Block", sx * (W / 2 + 0.4), H1 + (top - H1) / 2, -0.55, 0.95, math.max(0.1, top - H1), 0.2 + (seed % 2) * 0.05, s.trim, if mat == "Brick" then "Limestone" else mat, { lod = "near" })
	end
	put("BackWall", "Block", 0, (top + 2) / 2, D + 0.5, W, top + 2, 0.8, s.wall, mat, { lod = "both", solid = true })
	-- (Behind the glass until the room itself is furnished, client/Interiors: a floor, and a papered
	-- back wall with the lights on. The furnished room's own floor and wall stand just before them.)
	put("ShopSlab", "Block", 0, -0.12, D / 2 - 0.3, W - 0.1, 0.3, D + 0.9, "#8a7a66", "WoodPlanks", { lod = "both" })
	put("ShopPaper", "Block", 0, 6.3, D + 0.03, W - 0.1, 12.6, 0.1, "#ecd3a0", "SmoothPlastic", { lod = "both", lamp = "#c99a58" })
	put("BackCoping", "Block", 0, top + 2.15, D + 0.5, W, 0.35, 1.3, s.trim, "Limestone", { lod = "near" })
	put("RoofDeck", "Block", 0, top + 0.1, D / 2 + 0.2, W, 0.8, D + 0.6, "#4b474a", "Slate", { lod = "both", solid = true })
	shopfront(out, s, seed)
	if s.up > 0 then
		-- (One block, face to back: client/WindowRooms cuts the rooms behind the windows into it.)
		put("UpperBlock", "Block", 0, (H1 + top) / 2, (D + 0.1 - 0.6) / 2, W, top - H1, D + 0.7, s.wall, mat, { lod = "both", solid = true })
	end
	-- The front wall over the shop, with its windows.
	local nw = math.max(2, math.floor(W / 7.4 + 0.3))
	local ww, wh = if nw * 4.6 > W - 5 then 3.4 else 3.9, 6.6
	if s.up == 0 then
		put("FrontWall", "Block", 0, H1 + 1.6, -0.15, W, 3.2, 0.9, s.wall, mat, { lod = "both", solid = true })
	end
	for f = 0, s.up - 1 do
		local mid = H1 + f * H2 + 4.85 -- (its lintel clear of the roofline over it)
		for i = 0, nw - 1 do
			sash(out, -W / 2 + (i + 0.5) * W / nw, mid, -0.6, -1, ww, wh, s.trim, s.head, seed * 31 + f * 7 + i)
		end
		if f > 0 then
			put("BeltCourse", "Block", 0, H1 + f * H2 + 0.1, -0.72, W, 0.55, 0.4, s.trim, "Limestone", { lod = "near" })
		end
	end
	roofline(out, W, if s.up == 0 then H1 + 3.2 else top, s.top, s.wall, s.trim, s.year, s.name)
	-- Up on the roof: a brick chimney, a vent, and on some a skylight or a water tank on legs.
	local rx, rz = (hash(seed, 1) - 0.5) * (W - 10), if s.up >= 2 then 9 else 10 + hash(seed, 2) * 12
	put("Chimney", "Block", rx, top + 3, rz, 2.4, 6, 2, shade(s.wall, 0.85), "Brick", { lod = "near" })
	put("ChimneyCap", "Block", rx, top + 6.2, rz, 3, 0.5, 2.6, s.trim, "Limestone", { lod = "near" })
	for _, e in { -0.55, 0.55 } do
		post(out, "ChimneyPot", rx + e, top + 6.4, rz, 1.2, 0.7, "#b8653f", "SmoothPlastic", { lod = "fine" })
	end
	if s.up >= 2 and hash(seed, 3) < 0.45 then
		local tx, tz = -rx, 20
		for _, a in { -1.8, 1.8 } do
			for _, b in { -1.8, 1.8 } do
				put("TankLeg", "Block", tx + a, top + 2.6, tz + b, 0.4, 5.2, 0.4, "#5a4a3a", "Wood", { lod = "near" })
			end
		end
		post(out, "RoofTank", tx, top + 5.2, tz, 6.4, 6, "#8a6a48", "WoodPlanks", { lod = "both" })
		for _, h in { 6.2, 8.4, 10.6 } do
			post(out, "TankHoop", tx, top + h, tz, 0.22, 6.15, "#3a3a3a", "Metal", { lod = "near" })
		end
		post(out, "TankRoof", tx, top + 11.6, tz, 0.6, 6.6, "#55483c", "Wood", { lod = "near" })
		post(out, "TankRoof", tx, top + 12.2, tz, 0.7, 4.2, "#55483c", "Wood", { lod = "near" })
		post(out, "TankRoof", tx, top + 12.9, tz, 0.7, 1.8, "#55483c", "Wood", { lod = "near" })
	else
		put("SkylightBase", "Block", -rx * 0.7, top + 0.9, 20, 5, 1, 4, "#6b6f72", "Metal", { lod = "near" })
		for _, e in { -1, 1 } do
			put("SkylightPane", "Block", -rx * 0.7, top + 1.9, 20 + e * 1, 4.8, 0.16, 2.5, PANE, "Glass", { lod = "near", t = 0.2, rx = e * 0.6 })
		end
	end
	-- The back: a door, its lamp and step, a downpipe, windows and an iron fire escape.
	local bv = D + 0.9
	put("BackDoor", "Block", -W / 4, 4.2, bv + 0.1, 3.8, 8, 0.35, shade(s.paint, 0.8), "WoodPlanks", { lod = "near" })
	put("BackDoorFrame", "Block", -W / 4, 4.4, bv + 0.02, 4.7, 8.8, 0.3, s.trim, "Wood", { lod = "near" })
	put("BackStep", "Block", -W / 4, 0.35, bv + 1, 5.4, 0.7, 2, "#a9a08f", "Concrete", { lod = "near", solid = true })
	put("BackLamp", "Ball", -W / 4, 9.8, bv + 0.6, 0.8, 0.8, 0.8, "#fff1c9", "Neon", { lod = "near", lamp = "#ffd27a" })
	post(out, "Downpipe", W / 2 - 0.8, 0.3, bv + 0.25, top, 0.45, "#6b6f72", "Metal", { lod = "near" })
	for k = 0, 1 do
		post(out, "AshCan", W / 4 + k * 2.5, 0, bv + 1.6, 2.7, 2, "#8d979d", "Metal", { lod = "near", solid = true })
		post(out, "AshCanLid", W / 4 + k * 2.5, 2.7, bv + 1.6, 0.25, 2.2, "#79848a", "Metal", { lod = "near" })
		put("AshCanGrip", "Block", W / 4 + k * 2.5, 3.05, bv + 1.6, 0.7, 0.2, 0.2, "#5d666b", "Metal", { lod = "fine" })
	end
	for f = 0, s.up - 1 do
		for _, e in { -1, 1 } do
			sash(out, e * W / 4, H1 + f * H2 + 6, bv, 1, 3.6, 6.2, s.trim, "flat", seed * 17 + f * 3 + e)
		end
		-- (The fire escape: a slatted landing at each floor, rails, and a steep stair down.)
		local y = H1 + f * H2 + 1.6
		put("EscapeLanding", "Block", W / 4, y, bv + 2.2, 8.4, 0.25, 3.8, IRON, "DiamondPlate", { lod = "near" })
		put("EscapeRail", "Block", W / 4, y + 3, bv + 4, 8.4, 0.2, 0.2, IRON, "Metal", { lod = "near" })
		put("EscapeRail", "Block", W / 4, y + 1.6, bv + 4, 8.4, 0.14, 0.14, IRON, "Metal", { lod = "fine" })
		for k = 0, 4 do
			put("EscapeBar", "Block", W / 4 - 4.1 + k * 2.05, y + 1.5, bv + 4, 0.16, 3, 0.16, IRON, "Metal", { lod = "fine" })
		end
		if f > 0 then
			for _, e in { 1.1, 2.9 } do
				span(out, "EscapeStair", "Block", { W / 4 + 3.6, y, bv + e }, { W / 4 - 3.2, y - H2 + 0.2, bv + e }, 0.18, 0.5, IRON, "Metal", { lod = "near" })
			end
			for k = 1, 9 do
				put("EscapeTread", "Block", W / 4 + 3.6 - k * 0.68, y - k * H2 / 10, bv + 2, 0.7, 0.12, 1.8, IRON, "Metal", { lod = "fine" })
			end
		end
	end
	-- An old painted advert on a wall that can be seen.
	if s.ghost and s.up > 0 then
		-- (All of it over the roof next door: a storey up, its parapet and coping 2.4 over that.)
		local h = math.min(8.4, top - H1 + 4)
		for _, sx in { -1, 1 } do
			if sx == s.side then
				continue
			end
			local p = put("PaintedAd", "Block", sx * (W / 2 + 0.84), top - h / 2 - 1, D * 0.5, 22, h, 0.12, shade(s.wall, 0.8), "SmoothPlastic", { lod = "near", text = s.ghost, tc = "#efe0bd", ts = "#4a3020", tw = 3, font = "LuckiestGuy", noFrame = true, dressed = true })
			p.ry = -sx * HALF_PI
		end
	end
	if s.side then
		-- Its open side: a row of windows a floor, a shop window's worth of painted panel below.
		local sd = s.side :: number
		local face = sd * (W / 2 + 0.8)
		local own: Out = {}
		for f = 0, math.max(0, s.up - 1) do
			for i = 0, 2 do
				if s.up > 0 then
					sash(own, -10 + i * 10, H1 + f * H2 + 6, 0, -1, 3.6, 6.2, s.trim, "flat", seed * 13 + f * 5 + i)
				end
			end
		end
		for i = 0, 2 do
			box(own, "SideSill", "Block", -10 + i * 10, 4.6, -0.3, 7.2, 0.5, 0.9, s.trim, "Limestone", { lod = "near" })
			box(own, "SideGlass", "Block", -10 + i * 10, 8.4, -0.1, 6.2, 7.2, 0.24, "#ffe3b0", "Glass", { lod = "both", t = 0.15, lamp = "#ffd890" })
			box(own, "SideFrame", "Block", -10 + i * 10, 8.4, -0.02, 7, 8, 0.2, s.paint, "Wood", { lod = "near" })
			box(own, "SideBar", "Block", -10 + i * 10, 8.4, -0.28, 0.22, 7.2, 0.16, s.paint, "Wood", { lod = "near" })
			box(own, "SideBar", "Block", -10 + i * 10, 10, -0.28, 6.2, 0.24, 0.16, s.paint, "Wood", { lod = "fine" })
		end
		-- (Drawn looking to -v, then turned to look out along u.)
		for _, p in own do
			local u0, v0 = p.u, p.v
			p.room = nil
			p.u, p.v = face - sd * v0, D / 2 + sd * u0
			p.ry = (p.ry or 0) - sd * HALF_PI
			table.insert(out, p)
		end
	end
	if s.blade then
		Past.blade(out, W / 2 - 1.6, H1 + 2.4, s.blade, shade(s.paint, 0.55), s.neon, s.tc)
	end
	Past.extra(out, s, seed)
end

-- Each shop's own touch out on the sidewalk.
function Past.extra(out: Out, s: Shop, seed: number)
	local W = s.w
	local x = s.extra
	local side = W / 2 - 3.2
	if x == "barber" then
		-- The striped pole in its glass, either side of the door.
		for _, sx in { -1, 1 } do
			local u = sx * 4.6
			box(out, "PoleArm", "Block", u, 6.1, -0.8, 0.4, 0.5, 0.9, CHROME, "Metal", { lod = "near" })
			post(out, "PoleFoot", u, 5, -1.5, 0.7, 1.5, CHROME, "Metal", { lod = "near" })
			-- (They climb, client/SignLife: one more waits down in the foot.)
			for k = -1, 8 do
				post(out, "PoleStripe", u, 5.7 + k * 0.42, -1.5, 0.44, 1, ({ "#d9303a", "#f7f4ec", "#2b55b0" })[k % 3 + 1], "SmoothPlastic", { lod = "near", live = "barber", liveK = k })
			end
			post(out, "PoleGlass", u, 5.7, -1.5, 3.8, 1.2, "#dff1f7", "Glass", { lod = "fine", t = 0.65 })
			post(out, "PoleCap", u, 9.5, -1.5, 0.7, 1.5, CHROME, "Metal", { lod = "near" })
			box(out, "PoleBall", "Ball", u, 10.5, -1.5, 1.2, 1.2, 1.2, "#fff4d6", "Neon", { lod = "near", lamp = "#ffe7b0" })
		end
	elseif x == "fruit" then
		for k = 0, 3 do
			local a = side - k * 2.9 - (if k > 1 then W - 12.5 - 2.9 else 0)
			local c = ({ "#d9303a", "#f39c1f", "#7fb53c", "#f4d03f" })[k + 1]
			box(out, "FruitStand", "Block", a, 1.5, -2, 2.6, 0.2, 2.2, "#8a6a40", "WoodPlanks", { lod = "near", rx = -0.3, solid = true })
			for _, e in { -1.1, 1.1 } do
				box(out, "FruitLeg", "Block", a + e, 0.75, -1.3, 0.2, 1.9, 0.2, "#6b4a2c", "Wood", { lod = "fine" })
				box(out, "FruitLeg", "Block", a + e, 0.6, -2.7, 0.2, 1.2, 0.2, "#6b4a2c", "Wood", { lod = "fine" })
				box(out, "FruitSide", "Block", a + e * 1.15, 1.8, -2, 0.16, 0.7, 2.2, "#8a6a40", "Wood", { lod = "near", rx = -0.3 })
			end
			box(out, "FruitFront", "Block", a, 1.4, -3.05, 2.6, 0.6, 0.16, "#8a6a40", "Wood", { lod = "near" })
			for f = 0, 8 do
				local fu, fv = a - 0.8 + (f % 3) * 0.8, -1.35 - math.floor(f / 3) * 0.62
				box(out, "Fruit", "Ball", fu, 2.3 - math.floor(f / 3) * 0.2, fv, 0.75, 0.75, 0.75, c, "SmoothPlastic", { lod = "fine" })
			end
		end
	elseif x == "flowers" then
		for k = 0, 5 do
			local a = (if k < 3 then side - k * 2 else -side + (k - 3) * 2)
			post(out, "FlowerPail", a, 0, -2, 1.7, 1.5, "#9aa5ab", "Metal", { lod = "near" })
			post(out, "PailRim", a, 1.6, -2, 0.16, 1.65, "#7d888e", "Metal", { lod = "fine" })
			for f = 0, 4 do
				local an = f * 1.256 + k
				box(out, "Bloom", "Ball", a + math.sin(an) * 0.5, 2.6 + (f % 2) * 0.35, -2 + math.cos(an) * 0.5, 0.72, 0.72, 0.72, ({ "#e53975", "#ffffff", "#f9d649", "#c04ad6", "#ff6f61", "#7a5ad0" })[(k + f // 3) % 6 + 1], "SmoothPlastic", { lod = "fine" })
				rod(out, "Stem", { a, 1.6, -2 }, { a + math.sin(an) * 0.45, 2.5, -2 + math.cos(an) * 0.45 }, 0.1, "#4c8a3a", "Grass", { lod = "fine" })
			end
		end
	elseif x == "tvs" then
		-- (The appliance shop's radio horn over the door.)
		rod(out, "HornNeck", { 4.4, 12.9, -1 }, { 4.4, 12.9, -2 }, 0.3, IRON, "Metal", { lod = "near" })
		for k = 0, 3 do
			local p = box(out, "Horn", "Cylinder", 4.4, 12.9, -2.1 - k * 0.3, 0.34, 0.7 + k * 0.45, 0.7 + k * 0.45, "#8d979d", "Metal", { lod = "near" })
			p.ry = HALF_PI
		end
	elseif x == "bikes" then
		Past.bicycle(out, side - 1, 0, -2.4, 0.12, "#c62828")
		Past.bicycle(out, -side + 1, 0, -2.4, -0.1, "#1f6f8b")
	elseif x == "bench" then
		Kit.bench(out, side - 1.6, 0, -1.9, math.pi)
	elseif x == "gumball" then
		for k = 0, 1 do
			local a = side + 0.5 - k * 1.9
			post(out, "GumFoot", a, 0, -1.6, 0.3, 1.3, "#c62828", "Metal", { lod = "near" })
			post(out, "GumStem", a, 0.3, -1.6, 1.9, 0.35, CHROME, "Metal", { lod = "near" })
			box(out, "GumBase", "Block", a, 2.7, -1.6, 1.1, 1.1, 1.1, "#c62828", "Metal", { lod = "near", solid = true })
			box(out, "GumDoor", "Block", a, 2.5, -2.18, 0.5, 0.4, 0.1, CHROME, "Metal", { lod = "fine" })
			box(out, "GumGlobe", "Ball", a, 3.85, -1.6, 1.4, 1.4, 1.4, "#dff1f7", "Glass", { lod = "near", t = 0.55 })
			for f = 0, 6 do
				local an = f * 0.9
				box(out, "Gumball", "Ball", a + math.sin(an) * 0.36, 3.6 + (f % 3) * 0.2, -1.6 + math.cos(an) * 0.36, 0.3, 0.3, 0.3, ({ "#e53935", "#fdd835", "#1e88e5", "#43a047", "#fb8c00" })[f % 5 + 1], "SmoothPlastic", { lod = "fine" })
			end
			post(out, "GumCap", a, 4.45, -1.6, 0.3, 0.8, "#c62828", "Metal", { lod = "near" })
		end
	elseif x == "clock" then
		-- A clock on an iron arm over the sidewalk (client/StreetClocks draws its face).
		rod(out, "ClockArm", { side - 1, H1 - 1.4, -0.8 }, { side - 1, H1 - 1.4, -4 }, 0.3, IRON, "Metal", { lod = "near" })
	end
end

function Past.bicycle(out: Out, u: number, y: number, v: number, turn: number, c: string)
	local cu, su = math.cos(turn), math.sin(turn)
	local function at(a: number, h: number, o: number?): { number }
		return { u + a * cu + (o or 0) * su, y + h, v - a * su + (o or 0) * cu }
	end
	for _, w in { -1.75, 1.75 } do
		for k = 0, 11 do
			local a0, a1 = k / 12 * math.pi * 2, (k + 1) / 12 * math.pi * 2
			rod(out, "BikeTyre", at(w + math.cos(a0) * 1.15, 1.2 + math.sin(a0) * 1.15), at(w + math.cos(a1) * 1.15, 1.2 + math.sin(a1) * 1.15), 0.2, "#24211f", "Rubber", { lod = "near" })
		end
		for k = 0, 3 do
			local a = k / 4 * math.pi
			rod(out, "BikeSpoke", at(w + math.cos(a) * 1.05, 1.2 + math.sin(a) * 1.05), at(w - math.cos(a) * 1.05, 1.2 - math.sin(a) * 1.05), 0.05, CHROME, "Metal", { lod = "fine" })
		end
	end
	for _, q in { { -1.75, 1.2, -0.6, 2.7 }, { -1.75, 1.2, 0, 1.1 }, { 0, 1.1, -0.6, 2.9 }, { 0, 1.1, 1.3, 2.7 }, { -0.6, 2.7, 1.25, 3 }, { 1.2, 3.4, 1.75, 1.2 } } do
		rod(out, "BikeFrame", at(q[1], q[2]), at(q[3], q[4]), 0.2, c, "Metal", { lod = "near" })
	end
	rod(out, "BikeBar", at(1.1, 3.6, -0.75), at(1.1, 3.6, 0.75), 0.14, CHROME, "Metal", { lod = "near" })
	local s = at(-0.65, 3.1)
	box(out, "BikeSaddle", "Block", s[1], s[2], s[3], 1.1, 0.3, 0.55, "#4a2f20", "Fabric", { lod = "near", ry = turn })
end

-- ---- Street furniture ---------------------------------------------------------------------------

-- A cast-iron street lamp: a fluted post and two frosted globes on curling arms along the kerb
-- (dir: which way they reach, an angle in the frame).
function Past.lamp(out: Out, u: number, y: number, v: number, dir: number)
	local du, dv = math.sin(dir), math.cos(dir)
	post(out, "LampFoot", u, y, v, 0.7, 2, IRON, "Metal", { lod = "near", solid = true })
	post(out, "LampBell", u, y + 0.7, v, 1.6, 1.3, IRON, "Metal", { lod = "near" })
	post(out, "LampPost", u, y + 0.5, v, 13, 0.6, IRON, "Metal", { lod = "both", solid = true })
	post(out, "LampRing", u, y + 2.4, v, 0.3, 1, IRON, "Metal", { lod = "fine" })
	post(out, "LampRing", u, y + 11.4, v, 0.3, 1, IRON, "Metal", { lod = "fine" })
	box(out, "LampFinial", "Ball", u, y + 14, v, 0.8, 0.8, 0.8, "#c9a24a", "Metal", { lod = "near" })
	for _, s in { -1, 1 } do
		rod(out, "LampArm", { u, y + 12.4, v }, { u + du * s * 1.7, y + 11.9, v + dv * s * 1.7 }, 0.3, IRON, "Metal", { lod = "near" })
		rod(out, "LampArm", { u + du * s * 1.7, y + 11.9, v + dv * s * 1.7 }, { u + du * s * 2.2, y + 12.7, v + dv * s * 2.2 }, 0.3, IRON, "Metal", { lod = "near" })
		post(out, "LampCup", u + du * s * 2.2, y + 12.6, v + dv * s * 2.2, 0.5, 1, IRON, "Metal", { lod = "near" })
		box(out, "LampGlobe", "Ball", u + du * s * 2.2, y + 13.7, v + dv * s * 2.2, 1.8, 1.8, 1.8, "#fff4d6", "SmoothPlastic", { lod = "both", lamp = "#ffdf9e" })
		post(out, "GlobeCap", u + du * s * 2.2, y + 14.5, v + dv * s * 2.2, 0.35, 0.7, IRON, "Metal", { lod = "fine" })
	end
end

-- A parking meter, its window facing the angle `face`.
function Past.meter(out: Out, u: number, y: number, v: number, face: number)
	local fu, fv = math.sin(face), math.cos(face)
	post(out, "MeterPost", u, y, v, 3.6, 0.28, "#79848a", "Metal", { lod = "near", solid = true })
	box(out, "MeterHead", "Block", u, y + 4.1, v, 0.95, 1.3, 0.62, "#8b949a", "Metal", { lod = "near", ry = face })
	local p = box(out, "MeterDome", "Cylinder", u, y + 4.75, v, 0.62, 0.95, 0.95, "#8b949a", "Metal", { lod = "near" })
	p.ry = face + HALF_PI
	box(out, "MeterGlass", "Block", u + fu * 0.33, y + 4.75, v + fv * 0.33, 0.6, 0.4, 0.06, "#dfeef2", "Glass", { lod = "fine", ry = face })
	box(out, "MeterFlag", "Block", u + fu * 0.34, y + 4.7, v + fv * 0.34, 0.3, 0.2, 0.06, "#c62828", "SmoothPlastic", { lod = "fine", ry = face })
	box(out, "MeterSlot", "Block", u + fu * 0.33, y + 4, v + fv * 0.33, 0.34, 0.5, 0.06, "#3a4247", "Metal", { lod = "fine", ry = face })
end

function Past.hydrant(out: Out, u: number, y: number, v: number)
	local c = "#c8372d"
	post(out, "HydrantFoot", u, y, v, 0.3, 1.5, c, "Metal", { lod = "near" })
	post(out, "HydrantBody", u, y, v, 2.2, 1, c, "Metal", { lod = "near", solid = true })
	post(out, "HydrantRing", u, y + 1.9, v, 0.25, 1.3, c, "Metal", { lod = "fine" })
	box(out, "HydrantDome", "Ball", u, y + 2.25, v, 1, 1, 1, c, "Metal", { lod = "near" })
	post(out, "HydrantNut", u, y + 2.7, v, 0.35, 0.35, "#e5c04a", "Metal", { lod = "fine" })
	rod(out, "HydrantCap", { u - 0.85, y + 1.45, v }, { u + 0.85, y + 1.45, v }, 0.6, "#e5c04a", "Metal", { lod = "near" })
	rod(out, "HydrantCap", { u, y + 1.2, v - 0.8 }, { u, y + 1.2, v }, 0.7, "#e5c04a", "Metal", { lod = "fine" })
end

-- A rounded street letter box on four legs, its flap to the angle `face`.
function Past.mailbox(out: Out, u: number, y: number, v: number, face: number)
	local c = "#2f5f4a"
	local fu, fv = math.sin(face), math.cos(face)
	local su, sv = fv, -fu
	for _, a in { -0.8, 0.8 } do
		for _, b in { -0.7, 0.7 } do
			box(out, "MailLeg", "Block", u + su * a + fu * b, y + 0.4, v + sv * a + fv * b, 0.24, 0.8, 0.24, c, "Metal", { lod = "fine", ry = face })
		end
	end
	box(out, "MailBody", "Block", u, y + 2.2, v, 2.1, 2.9, 1.9, c, "Metal", { lod = "near", ry = face, solid = true })
	box(out, "MailTop", "Cylinder", u, y + 3.65, v, 2.1, 1.9, 1.9, c, "Metal", { lod = "near", ry = face })
	box(out, "MailFlap", "Block", u + fu * 0.86, y + 3.95, v + fv * 0.86, 1.6, 0.7, 0.2, shade(c, 0.8), "Metal", { lod = "near", ry = face, rx = -0.6 })
	-- (A part's words show on its -z side: turned half round to look out to the front.)
	box(out, "MailWord", "Block", u + fu * 0.98, y + 2.5, v + fv * 0.98, 1.7, 0.75, 0.06, shade(c, 0.8), "Metal", { lod = "fine", ry = face + math.pi, text = "MAIL", tc = "#f6efd8", font = "LuckiestGuy", ts = "none", noFrame = true, dressed = true })
end

-- A red and cream telephone booth, its folding door to the angle `face`.
function Past.phoneBooth(out: Out, u: number, y: number, v: number, face: number)
	local c, k = "#b8372f", "#f4ead2"
	local fu, fv = math.sin(face), math.cos(face)
	local su, sv = fv, -fu
	local function put(n: string, a: number, h: number, b: number, w: number, hh: number, d: number, col: string, m: string?, e: { [string]: any }?)
		local p = box(out, n, "Block", u + su * a + fu * b, y + h, v + sv * a + fv * b, w, hh, d, col, m, e)
		p.ry = (p.ry or 0) + face
		return p
	end
	put("BoothFloor", 0, 0.15, 0, 4, 0.3, 4, "#6b6f72", "Metal", { lod = "near", solid = true })
	for _, a in { -1.85, 1.85 } do
		for _, b in { -1.85, 1.85 } do
			put("BoothPost", a, 4.4, b, 0.35, 8.6, 0.35, c, "Metal", { lod = "both", solid = true })
		end
		put("BoothGlass", a, 5.2, 0, 0.12, 6, 3.4, GLASS, "Glass", { lod = "near", t = 0.6, solid = true })
		put("BoothPanel", a, 1.2, 0, 0.2, 1.9, 3.4, c, "Metal", { lod = "near" })
		put("BoothRail", a, 5.2, 0, 0.2, 0.2, 3.4, c, "Metal", { lod = "fine" })
	end
	put("BoothGlass", 0, 5.2, -1.85, 3.4, 6, 0.12, GLASS, "Glass", { lod = "near", t = 0.6, solid = true })
	put("BoothPanel", 0, 1.2, -1.85, 3.4, 1.9, 0.2, c, "Metal", { lod = "near", solid = true })
	-- (The door stands folded open.)
	put("BoothDoor", -1.4, 4.6, 1.7, 0.18, 7.8, 0.9, c, "Metal", { lod = "near" })
	put("BoothDoor", -1.1, 4.6, 1.7, 0.18, 7.8, 0.9, c, "Metal", { lod = "near" })
	put("BoothRoof", 0, 9.1, 0, 4.4, 0.9, 4.4, c, "Metal", { lod = "both" })
	put("BoothRoof", 0, 9.75, 0, 3.4, 0.45, 3.4, c, "Metal", { lod = "near" })
	for i = 0, 3 do
		local an = i * HALF_PI
		put("BoothSign", math.sin(an) * 2.23, 9.1, math.cos(an) * 2.23, 3.4, 0.7, 0.1, k, "SmoothPlastic", { lod = "near", ry = an + math.pi, text = "TELEPHONE", tc = "#b8372f", ts = "none", font = "LuckiestGuy", glow = true, noFrame = true, dressed = true })
	end
	put("PhoneBack", 0, 4.6, -1.65, 1.8, 2.6, 0.2, "#2b2b2b", "Metal", { lod = "near" })
	put("PhoneBox", 0, 4.8, -1.4, 1.2, 1.8, 0.5, "#1d1d1f", "Metal", { lod = "near" })
	put("PhoneDial", 0, 4.6, -1.12, 0.7, 0.7, 0.08, CHROME, "Metal", { lod = "fine" })
	put("PhoneSet", -0.8, 4.9, -1.35, 0.25, 1.3, 0.35, "#1d1d1f", "SmoothPlastic", { lod = "near" })
	put("PhoneShelf", 0, 3.1, -1.35, 2.4, 0.16, 0.9, "#6b4a2c", "Wood", { lod = "near" })
	put("PhoneBook", 0.5, 3.35, -1.35, 0.9, 0.3, 0.7, "#f2c230", "SmoothPlastic", { lod = "fine" })
	put("BoothLight", 0, 8.55, 0, 2, 0.12, 2, "#fff1cf", "Neon", { lod = "near", lamp = "#ffe7b0" })
end

-- A wooden telephone pole with two crossarms and glass insulators.
function Past.pole(out: Out, u: number, y: number, v: number, along: number)
	local du, dv = math.sin(along + HALF_PI), math.cos(along + HALF_PI)
	post(out, "PhonePole", u, y - 2, v, 32, 1, "#5f4632", "Wood", { lod = "both", solid = true })
	for i, h in { 28, 25.4 } do
		local r = if i == 1 then 4 else 3
		span(out, "Crossarm", "Block", { u - du * r, y + h, v - dv * r }, { u + du * r, y + h, v + dv * r }, 0.45, 0.5, "#54402e", "Wood", { lod = "near" })
		for _, e in { -r + 0.4, -r + 1.6, r - 1.6, r - 0.4 } do
			post(out, "Insulator", u + du * e, y + h + 0.25, v + dv * e, 0.6, 0.4, "#6fb6a4", "Glass", { lod = "fine" })
		end
	end
end

-- Telephone wires from one pole's crossarm to another's.
function Past.wires(out: Out, a: { number }, b: { number }, along: number)
	local du, dv = math.sin(along + HALF_PI), math.cos(along + HALF_PI)
	for _, e in { -3.6, 3.6 } do
		box(out, "PhoneWire", "Block", a[1] + du * e, a[2] + 28.7, a[3] + dv * e, 0.1, 0.1, 0.1, "#1d1d1f", "SmoothPlastic", { lod = "near", t = 1, wire = { u = b[1] + du * e, y = b[2] + 28.7, v = b[3] + dv * e, sag = 2.4 } })
	end
end

-- A hanging traffic light over a crossing is newer than this town: a post with a round-topped
-- signal at the corner, facing `face`.
function Past.signal(out: Out, u: number, y: number, v: number, face: number)
	local fu, fv = math.sin(face), math.cos(face)
	post(out, "SignalPost", u, y, v, 10, 0.5, IRON, "Metal", { lod = "both", solid = true })
	post(out, "SignalFoot", u, y, v, 1.2, 1.3, IRON, "Metal", { lod = "near" })
	box(out, "SignalBox", "Block", u, y + 11.4, v, 1.5, 3.8, 1.3, "#d9a520", "Metal", { lod = "near", ry = face })
	box(out, "SignalTop", "Cylinder", u, y + 13.3, v, 1.3, 1.5, 1.5, "#d9a520", "Metal", { lod = "near", ry = face + HALF_PI })
	for i, c in { "#e2362b", "#f2b632", "#36b45a" } do
		local h = y + 12.6 - (i - 1) * 1.15
		local lens = box(out, "SignalLens", "Cylinder", u + fu * 0.66, h, v + fv * 0.66, 0.1, 0.8, 0.8, c, if i == 3 then "Neon" else "Glass", { lod = "near" })
		lens.ry = face + HALF_PI
		box(out, "SignalHood", "Block", u + fu * 0.95, h + 0.45, v + fv * 0.95, 0.95, 0.1, 0.7, "#a87c12", "Metal", { lod = "fine", ry = face })
	end
end

-- A park tree in its iron-ringed bed.
function Past.streetTree(out: Out, u: number, y: number, v: number, seed: number, sc: number?)
	box(out, "TreeBed", "Block", u, y + 0.08, v, 4, 0.16, 4, "#5a4633", "Ground", { lod = "near" })
	for i = 0, 3 do
		local a = i * HALF_PI
		box(out, "TreeKerb", "Block", u + math.sin(a) * 2.1, y + 0.18, v + math.cos(a) * 2.1, 4.4, 0.36, 0.3, "#b8ad98", "Concrete", { lod = "near", ry = a })
	end
	box(out, "Tree", "Model", u, y, v, 1, 1, 1, "#4c7a3a", nil, { tree = "oak", sc = sc or (1.05 + 0.3 * hash(seed, 9)), ry = hash(seed, 8) * 6, lod = "both", solid = true, season = "summer" })
end

-- ---- Houses -------------------------------------------------------------------------------------

export type House = { wall: string, trim: string, roof: string, door: string, seed: number }

-- A small clapboard house of the time, its front (the porch and path) at -v: gabled, a chimney, a
-- picket fence, a mailbox, a swing or bird bath on the lawn. About 26 wide, 24 deep; its lot 40 by 52.
function Past.house(out: Out, h: House)
	local W, D, E = 24, 20, 11 -- its walls and eaves
	local s = h.seed
	local function put(n: string, shape: string, a: number, y: number, b: number, w: number, hh: number, d: number, c: string, m: string?, e: { [string]: any }?): Piece
		return box(out, n, shape, a, y, b, w, hh, d, c, m, e)
	end
	put("HouseFoot", "Block", 0, 0.6, D / 2, W + 0.5, 1.6, D + 0.5, "#a39885", "Brick", { lod = "both", solid = true })
	put("HouseWalls", "Block", 0, 1.4 + (E - 1.4) / 2, D / 2, W, E - 1.4, D, h.wall, "WoodPlanks", { lod = "both", solid = true })
	for _, sx in { -1, 1 } do
		for _, b in { 0, D } do
			put("CornerBoard", "Block", sx * W / 2, 1.4 + (E - 1.4) / 2, b, 0.7, E - 1.4, 0.7, h.trim, "Wood", { lod = "near" })
		end
	end
	-- The roof: two slopes over a ridge along the front, gabled ends.
	local PITCH = 0.62
	local run = D / 2 + 1.6
	local rise = D / 2 * math.tan(PITCH)
	local top = E + rise
	for _, sz in { -1, 1 } do
		local len = run / math.cos(PITCH)
		put("HouseRoof", "Block", 0, top - run * math.tan(PITCH) / 2 + 0.3, D / 2 + sz * run / 2, W + 3, 0.6, len + 0.3, h.roof, "RoofShingles", { lod = "both", rx = sz * PITCH, solid = true })
		put("Gutter", "Block", 0, top - run * math.tan(PITCH) + 0.05, D / 2 + sz * (run + 0.2), W + 3, 0.4, 0.5, h.trim, "Metal", { lod = "near" })
		for _, sx in { -1, 1 } do
			put("Gable", "Wedge", sx * (W / 2 - 0.4), E + rise / 2, D / 2 - sz * -D / 4, 0.8, rise, D / 2, h.wall, "WoodPlanks", { lod = "both", ry = if sz == 1 then math.pi else 0 })
			put("BargeBoard", "Block", sx * (W / 2 + 1.5), top - run * math.tan(PITCH) / 2 + 0.1, D / 2 + sz * run / 2, 0.3, 0.8, len + 0.3, h.trim, "Wood", { lod = "near", rx = sz * PITCH })
		end
	end
	put("RidgeCap", "Block", 0, top + 0.55, D / 2, W + 3, 0.4, 0.9, shade(h.roof, 0.8), "RoofShingles", { lod = "near" })
	for _, sx in { -1, 1 } do
		put("AtticVent", "Block", sx * (W / 2 + 0.05), E + rise * 0.45, D / 2, 0.2, 2.4, 2.2, h.trim, "Wood", { lod = "near" })
		put("AtticSlat", "Block", sx * (W / 2 + 0.12), E + rise * 0.45, D / 2, 0.2, 1.8, 1.6, "#4a4540", "WoodPlanks", { lod = "fine" })
	end
	local cx = if hash(s, 1) < 0.5 then -7 else 7
	put("Chimney", "Block", cx, top + 0.6, D / 2 + 3, 2.6, 7, 2.4, "#9c4b38", "Brick", { lod = "both" })
	put("ChimneyCap", "Block", cx, top + 4.2, D / 2 + 3, 3.2, 0.5, 3, STONE, "Limestone", { lod = "near" })
	-- A television aerial on the ridge: everybody's getting one.
	rod(out, "AerialMast", { -cx, top, D / 2 }, { -cx, top + 5.4, D / 2 }, 0.16, "#8d979d", "Metal", { lod = "near" })
	rod(out, "AerialBoom", { -cx, top + 5.1, D / 2 - 0.9 }, { -cx, top + 3.35, D / 2 + 0.7 }, 0.12, "#8d979d", "Metal", { lod = "fine" })
	for k = 0, 3 do
		rod(out, "AerialRod", { -cx - 1.6 + k * 0.25, top + 5 - k * 0.5, D / 2 - 0.7 + k * 0.4 }, { -cx + 1.6 - k * 0.25, top + 5 - k * 0.5, D / 2 - 0.7 + k * 0.4 }, 0.1, "#8d979d", "Metal", { lod = "fine" })
	end
	-- Windows: two on the front, one each side of the porch, with shutters and flower boxes; two a side.
	local function window(u: number, v: number, turn: number, w: number)
		local fu, fv = math.sin(turn), math.cos(turn)
		local su, sv = fv, -fu
		local function q(n: string, a: number, y: number, o: number, ww: number, hh: number, d: number, c: string, m: string?, e: { [string]: any }?)
			local p = box(out, n, "Block", u + su * a + fu * o, y, v + sv * a + fv * o, ww, hh, d, c, m, e)
			p.ry = turn
			return p
		end
		q("HouseGlass", 0, 6.4, 0.1, w, 4.8, 0.2, PANE, "Glass", { lod = "both", t = 0.15 }).lamp = if hash(s, math.floor(u * 3 + v)) < 0.72 then "#ffd890" else nil
		q("HouseFrame", 0, 6.4, 0.04, w + 0.8, 5.6, 0.16, h.trim, "Wood", { lod = "near" })
		q("HouseBar", 0, 6.4, 0.26, 0.18, 4.8, 0.14, h.trim, "Wood", { lod = "fine" })
		q("HouseBar", 0, 6.4, 0.27, w, 0.24, 0.14, h.trim, "Wood", { lod = "near" })
		q("HouseSill", 0, 3.7, 0.4, w + 1.1, 0.3, 0.8, h.trim, "Wood", { lod = "near" })
		for _, e in { -1, 1 } do
			q("Shutter", e * (w / 2 + 1), 6.4, 0.16, 1.2, 5.2, 0.22, h.door, "WoodPlanks", { lod = "near" })
		end
	end
	window(-7.4, 0, math.pi, 4.6)
	window(7.4, 0, math.pi, 4.6)
	for _, b in { 6, 14 } do
		window(-W / 2, b, -HALF_PI, 3.4)
		window(W / 2, b, HALF_PI, 3.4)
	end
	window(-6, D, 0, 3.6)
	window(6, D, 0, 3.6)
	-- The porch: a deck and steps, posts, a little gable roof, the door with its lamp.
	put("PorchDeck", "Block", 0, 0.9, -2.6, 9, 0.5, 5.2, "#9a8566", "WoodPlanks", { lod = "both", solid = true })
	for k = 0, 1 do
		put("PorchStep", "Block", 0, 0.55 - k * 0.38, -5.7 - k * 1, 4.6, 0.4, 1.1, "#9a8566", "WoodPlanks", { lod = "near", solid = true })
	end
	for _, sx in { -1, 1 } do
		put("PorchPost", "Block", sx * 4, 5.2, -4.7, 0.6, 8.2, 0.6, h.trim, "Wood", { lod = "both", solid = true })
		put("PorchRail", "Block", sx * 3.1, 3.4, -4.7, 1.6, 0.25, 0.3, h.trim, "Wood", { lod = "near" })
		put("PorchRail", "Block", sx * 4, 3.4, -2.4, 0.3, 0.25, 4.4, h.trim, "Wood", { lod = "near" })
		for k = 0, 5 do
			put("PorchBaluster", "Block", sx * 4, 2.3, -0.6 - k * 0.75, 0.16, 2.1, 0.16, h.trim, "Wood", { lod = "fine" })
		end
		put("PorchRoof", "Block", sx * 2.55, 10.35, -2.6, 5.7, 0.4, 6.2, h.roof, "RoofShingles", { lod = "both", rz = -sx * 0.42 })
	end
	put("PorchBeam", "Block", 0, 9.2, -4.7, 9, 0.6, 0.6, h.trim, "Wood", { lod = "near" })
	for _, sx in { -1, 1 } do
		put("PorchGable", "Wedge", sx * 2.1, 10.3, -4.7, 0.3, 1.8, 4.2, h.wall, "WoodPlanks", { lod = "near", ry = -sx * HALF_PI })
	end
	put("DoorFrame", "Block", 0, 5.3, -0.08, 4.8, 8.4, 0.3, h.trim, "Wood", { lod = "near" })
	put("HouseDoor", "Block", 0, 5.1, -0.2, 3.7, 7.7, 0.3, h.door, "Wood", { lod = "both" })
	for _, q in { { 2.9, 2.2 }, { 5, 1.4 } } do
		put("DoorPanel", "Block", 0, q[1], -0.38, 2.6, q[2], 0.1, shade(h.door, 0.82), "Wood", { lod = "fine" })
	end
	put("DoorLight", "Block", 0, 7.4, -0.38, 2.4, 1.5, 0.1, "#ffe6b0", "Glass", { lod = "near", lamp = "#ffd890" })
	put("DoorKnob", "Ball", 1.4, 4.7, -0.5, 0.36, 0.36, 0.36, "#d4a72c", "Metal", { lod = "fine" })
	post(out, "PorchLampStem", 0, 9, -2.4, 0.7, 0.14, IRON, "Metal", { lod = "fine" })
	put("PorchLamp", "Ball", 0, 8.7, -2.4, 0.9, 0.9, 0.9, "#fff1cf", "Neon", { lod = "near", lamp = "#ffdf9e" })
	-- The garden: a path, a picket fence with its gate open, a letter box, something on the lawn.
	put("GardenPath", "Block", 0, 0.08, -11.2, 4, 0.16, 10, "#c9bda6", "Slate", { lod = "both" })
	local fz = -15.6
	for _, sx in { -1, 1 } do
		for _, y in { 0.9, 2.3 } do
			put("FenceRail", "Block", sx * 11, y, fz, 17, 0.25, 0.2, "#f6f2e6", "Wood", { lod = "near" })
		end
		for k = 0, 11 do
			local a = sx * (2.9 + k * 1.48)
			put("Picket", "Block", a, 1.5, fz - 0.18, 0.62, 2.8, 0.16, "#f6f2e6", "Wood", { lod = "near" })
			local tip = put("PicketTip", "Block", a, 2.9, fz - 0.18, 0.44, 0.44, 0.15, "#f6f2e6", "Wood", { lod = "fine" })
			tip.rz = math.pi / 4
		end
		put("GatePost", "Block", sx * 2.4, 1.8, fz, 0.6, 3.6, 0.6, "#f6f2e6", "Wood", { lod = "near" })
		put("GateBall", "Ball", sx * 2.4, 3.85, fz, 0.7, 0.7, 0.7, "#f6f2e6", "Wood", { lod = "fine" })
	end
	post(out, "LetterPost", 4.6, 0, fz - 1.2, 3.2, 0.35, "#7a5a3a", "Wood", { lod = "near" })
	put("LetterBox", "Block", 4.6, 3.4, fz - 1.2, 0.9, 0.7, 1.7, "#8b949a", "Metal", { lod = "near" })
	put("LetterBoxTop", "Cylinder", 4.6, 3.75, fz - 1.2, 1.7, 0.9, 0.9, "#8b949a", "Metal", { lod = "near", ry = HALF_PI })
	put("LetterFlag", "Block", 5.15, 4.1, fz - 0.8, 0.1, 0.8, 0.4, "#d9303a", "SmoothPlastic", { lod = "fine" })
	for k = 0, 3 do
		local a = ({ -10.4, -5, 5, 10.4 })[k + 1]
		put("Shrub", "Ball", a, 1.5, -1.6, 3.4, 2.6, 2.6, if k % 2 == 0 then "#4f7f3c" else "#5b8c46", "Grass", { lod = "near" })
		for f = 0, 3 do
			put("Bloom", "Ball", a - 0.9 + f * 0.6, 2.2 + (f % 2) * 0.35, -2.7, 0.5, 0.5, 0.5, ({ "#ef6f93", "#ffffff", "#f2b632" })[(k + s) % 3 + 1], "SmoothPlastic", { lod = "fine" })
		end
	end
	local pick = s % 3
	if pick == 0 then
		for k = 0, 1 do
			local a, b = 8 + k * 2.6, -9.6 + k * 1.4
			for _, e in { -0.2, 0.2 } do
				rod(out, "FlamingoLeg", { a + e, 0, b }, { a + e, 1.6, b }, 0.1, "#3a3a3a", "Metal", { lod = "fine" })
			end
			put("FlamingoBody", "Ball", a, 2.1, b, 0.9, 1, 1.6, "#ff8fa8", "SmoothPlastic", { lod = "near" })
			rod(out, "FlamingoNeck", { a, 2.3, b - 0.6 }, { a, 3.5, b - 0.9 }, 0.25, "#ff8fa8", "SmoothPlastic", { lod = "near" })
			put("FlamingoHead", "Ball", a, 3.6, b - 1, 0.5, 0.5, 0.5, "#ff8fa8", "SmoothPlastic", { lod = "near" })
			put("FlamingoBeak", "Block", a, 3.45, b - 1.35, 0.16, 0.2, 0.4, "#2b2b2b", "SmoothPlastic", { lod = "fine" })
		end
	elseif pick == 1 then
		post(out, "BathFoot", -8.5, 0, -9.4, 0.4, 1.8, STONE, "Limestone", { lod = "near" })
		post(out, "BathStem", -8.5, 0.4, -9.4, 2, 0.7, STONE, "Limestone", { lod = "near" })
		post(out, "BathBowl", -8.5, 2.4, -9.4, 0.5, 2.8, STONE, "Limestone", { lod = "near" })
		post(out, "BathWater", -8.5, 2.82, -9.4, 0.12, 2.3, "#7fc4dc", "Glass", { lod = "near", t = 0.25 })
	else
		Past.bicycle(out, 8.4, 0, -8.8, 0.5, "#2f7d8c")
	end
end

-- The ring of light people come and go through time by (client/Past opens and turns it): its frame
-- is its middle, facing +z, RING studs in radius. The rim, a lighter one inside it and the pane of
-- light they frame; then the arms of the swirl, which turn on their own.
Past.RING = 16
function Past.ring(): (Out, Out)
	local still: Out, turning: Out = {}, {}
	local R = Past.RING
	local n = 44
	for i = 0, n - 1 do
		local an = i / n * math.pi * 2
		local c, s = math.cos(an), math.sin(an)
		box(still, "RingRim", "Cylinder", c * R, s * R, 0, 2 * math.pi * R / n + 0.5, 1.5, 1.5, "#e9b25c", "Neon", { rz = an + HALF_PI })
		box(still, "RingInner", "Cylinder", c * (R - 1.7), s * (R - 1.7), 0, 2 * math.pi * (R - 1.7) / n + 0.3, 0.5, 0.5, "#8fd6d2", "Neon", { rz = an + HALF_PI })
	end
	box(still, "RingLight", "Cylinder", 0, 0, -0.4, 0.3, R * 2 - 3, R * 2 - 3, "#e8c890", "Neon", { ry = HALF_PI, t = 0.55 })
	for arm = 0, 5 do
		for k = 0, 13 do
			local f = k / 13
			local r = 1.2 + (R - 3.4) * f
			local an = arm / 6 * math.pi * 2 + f * 2.7
			local len = 1.2 + 2.6 * f
			-- (Each lies along the spiral: mostly round, a little outward.)
			box(turning, "RingArm", "Egg", math.cos(an) * r, math.sin(an) * r, 0.2, len, 0.35 + 0.75 * f, 0.5, if arm % 2 == 0 then "#e9b25c" else "#8fd6d2", "Neon", { rz = an + HALF_PI - 0.35, t = 0.15 + 0.35 * f })
		end
	end
	box(turning, "RingHeart", "Ball", 0, 0, 0.2, 3, 3, 3, "#f0d6a0", "Neon")
	return still, turning
end

return Past
