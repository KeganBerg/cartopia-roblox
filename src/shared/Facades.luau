--!strict
-- City windows up close: the 3D glazing client/Facades builds on the tower faces of Meridian City
-- (shared/Metro, drawn by client/Horizon) and Downtown Highvale (shared/Downtown, drawn by
-- client/Farmland) round the camera, in place of the flat window picture (Catalog.TEXTURES tower).
--
-- From afar a tower wears the web's window picture: a 64 px tile of 4 windows across and 8 floors
-- up, each window 10 x 5 px in its 16 x 8 px cell. Here each face is fitted with whole cells about
-- CELL studs a side (Facades.fit), and the picture is tiled to that same grid, so the windows built
-- up close stand exactly where the picture's were: no window cut by a face's edge, a floor line at
-- the face's foot and at its top, and nothing jumps as detail comes and goes.
--
-- Up close a face is built in chunks of CHUNK windows across and CHUNK floors up (Facades.chunk),
-- in the face's own frame: x across it (its middle 0), y up from its foot, z out of it. Each chunk:
--   wall     piers between the windows and spandrels between the floors, standing DEPTH proud of
--            the face, so the glass sits back in a real reveal; the face's end piers wrap its corner
--   frames   a thinner frame layer behind the wall, showing as a rim round each opening; a mullion
--            down each window and, in some styles, a transom across it; sills under them
--   glass    one tinted, reflective, see-through pane over the whole chunk, behind the frames
--   rooms    a backing behind each window: the room, dark by day, about half lit at night (warm
--            or cool white, as the web's lit windows); blinds part-way down or curtains drawn to
--            the sides in some, the same ones every visit
-- Plain arithmetic, so tests can count it.

local Facades = {}

-- A floor's height, and a window's width, in studs: the walk-in tower floors' storey
-- (shared/Floors), so a tower's rows of windows match its floors.
Facades.CELL = 14
-- Windows across and floors up in one chunk.
Facades.CHUNK = 4
-- How far the wall stands proud of the face; the frames' depth.
Facades.DEPTH = 1.2
local FRAME = 0.75
local RIM = 0.45 -- the frame's rim showing round an opening
-- The opening in its cell, as the picture draws it (towerTex: 3..13 of 16 across, 1..6 of 8 up).
Facades.LEFT, Facades.RIGHT = 3 / 16, 13 / 16
Facades.BOTTOM, Facades.TOP = 1 / 8, 6 / 8
-- The picture's tile: this many cells across and up.
Facades.TILE_U, Facades.TILE_V = 4, 8
-- Share of windows lit at night (towerGlowTex: half), and the lit colours (warm 70%, cool).
Facades.LIT = 0.5
Facades.WARM = "#ffd88a"
Facades.COOL = "#cfe8ff"
Facades.BLIND_LIT = "#f6e2b8"

export type Style = {
	name: string,
	frame: string, -- frames, mullions, transoms
	metal: boolean, -- frames in Metal (else SmoothPlastic)
	glass: string, -- the glass's tint
	sill: string?, -- sills (a string course per floor) in this colour, or none
	transom: boolean,
	blinds: number, -- share of windows with blinds
	curtains: number, -- share with curtains (after blinds)
	stone: boolean, -- the wall in Concrete
}

-- Styles a tower may wear, picked by its place (Facades.style).
Facades.STYLES = {
	{ name = "office", frame = "#2f3a42", metal = true, glass = "#33617a", transom = false, blinds = 0.32, curtains = 0, stone = false },
	{ name = "flats", frame = "#f2efe8", metal = false, glass = "#45606f", sill = "#e6e1d6", transom = true, blinds = 0.16, curtains = 0.34, stone = false },
	{ name = "classic", frame = "#22302a", metal = false, glass = "#3d5560", sill = "#d9d2c3", transom = true, blinds = 0.28, curtains = 0.16, stone = true },
	{ name = "bronze", frame = "#5a4632", metal = true, glass = "#4d4a3e", transom = false, blinds = 0.4, curtains = 0, stone = false },
} :: { Style }

-- Rooms by day, through the glass.
local ROOMS = { "#1f2a33", "#26303a", "#2e2a26", "#1c2630", "#33302b", "#232b2e" }
local BLINDS = { "#ece7dc", "#dcdfe1", "#e9dfc9" }
local CURTAINS = { "#8e3b46", "#3e5c76", "#c9a66b", "#6b7f5a", "#efe6d2", "#7a5c8e", "#b8b2a6" }

local function hash(a: number, b: number): number
	local n = bit32.bxor(math.floor(a) * 73856093 % 4294967296, math.floor(b) * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end
Facades.hash = hash

-- How many whole cells about `cell` studs fit along `length`, and the size of each.
function Facades.fit(length: number, cell: number?): (number, number)
	local c = cell or Facades.CELL
	local n = math.max(1, math.floor(length / c + 0.5))
	return n, length / n
end

-- A tower's style, from a number that tells it apart (its place).
function Facades.style(seed: number): Style
	return Facades.STYLES[1 + math.floor(hash(seed, 7) * #Facades.STYLES)]
end

export type Face = {
	w: number, -- across
	h: number, -- up
	nU: number,
	nV: number,
	cu: number,
	cv: number,
	wall: string, -- the tower's colour
	style: Style,
	seed: number,
}

-- A face w across and h up, of a tower coloured wall; seed tells its windows apart, style is its
-- building's (Facades.style of the building's seed, if not given).
function Facades.face(w: number, h: number, wall: string, seed: number, style: Style?): Face
	local nU, cu = Facades.fit(w)
	local nV, cv = Facades.fit(h)
	return { w = w, h = h, nU = nU, nV = nV, cu = cu, cv = cv, wall = wall, style = style or Facades.style(seed), seed = seed }
end

-- Chunks across and up a face.
function Facades.chunks(f: Face): (number, number)
	return math.ceil(f.nU / Facades.CHUNK), math.ceil(f.nV / Facades.CHUNK)
end

-- A chunk's rectangle in the face's frame: x0, x1, y0, y1.
function Facades.rect(f: Face, ci: number, cj: number): (number, number, number, number)
	local C = Facades.CHUNK
	local i0, j0 = ci * C, cj * C
	local i1, j1 = math.min(i0 + C, f.nU), math.min(j0 + C, f.nV)
	return -f.w / 2 + i0 * f.cu, -f.w / 2 + i1 * f.cu, j0 * f.cv, j1 * f.cv
end

-- The lit windows of the far window picture at night (the web's towerGlowTex, drawn with its own
-- steady random numbers: 4 windows across, 8 floors down from the tile's top; W warm, C cool, .
-- dark). The rooms built up close light exactly these windows, so when a face's real windows
-- replace the picture (or the picture comes back) not one lit window changes.
Facades.GLOW = { "W.C.", "CW.C", ".W..", "W.WW", "....", ".W.W", "WW.W", "W..W" }

-- How far a face's picture of lit windows is slid (whole windows across, floors down), so towers
-- side by side don't light the same windows. faceSeed: the face's seed (Facades.face).
function Facades.glowShift(faceSeed: number): (number, number)
	local h = hash(faceSeed * 13 + 5, 977)
	local n = math.floor(h * 32)
	return n % Facades.TILE_U, n // Facades.TILE_U
end

-- A window's room: lit at night or not, and the colour it shows by night. i across from the face's
-- left (as you look at it), j up from its foot.
function Facades.lit(f: Face, i: number, j: number): string?
	local ox, oy = Facades.glowShift(f.seed)
	local row = Facades.GLOW[(f.nV - 1 - j + oy) % Facades.TILE_V + 1]
	local c = string.sub(row, (i + ox) % Facades.TILE_U + 1, (i + ox) % Facades.TILE_U + 1)
	if c == "W" then
		return Facades.WARM
	elseif c == "C" then
		return Facades.COOL
	end
	return nil
end

-- The order a lit window comes on at dusk (0 first .. 1 last): steady, from where it is.
function Facades.dusk(f: Face, i: number, j: number): number
	return hash(f.seed * 31 + i, j * 7 + 3)
end

export type Piece = {
	n: string,
	x: number,
	y: number,
	z: number,
	w: number,
	h: number,
	d: number,
	c: string,
	m: string?, -- material (SmoothPlastic if nil)
	t: number?, -- transparency
	r: number?, -- reflectance
	shadow: boolean?,
	lit: string?, -- rooms and blinds: the colour they glow at night (Neon), if they're lit
	on: number?, -- ... and when in the evening they come on (Facades.dusk: 0 first .. 1 last)
}

-- The pieces of one chunk (ci across, cj up, from 0), in the face's frame.
function Facades.chunk(f: Face, ci: number, cj: number): { Piece }
	local out: { Piece } = {}
	local s = f.style
	local C, D = Facades.CHUNK, Facades.DEPTH
	local cu, cv = f.cu, f.cv
	local i0, j0 = ci * C, cj * C
	local i1, j1 = math.min(i0 + C, f.nU) - 1, math.min(j0 + C, f.nV) - 1
	local x0, x1, y0, y1 = Facades.rect(f, ci, cj)
	local wallM = if s.stone then "Concrete" else nil
	local frameM = if s.metal then "Metal" else nil
	-- (The face's end piers wrap round its corner.)
	local wrapL = if i0 == 0 then D else 0
	local wrapR = if i1 == f.nU - 1 then D else 0
	local function ox(i: number): (number, number)
		local l = -f.w / 2 + i * cu
		return l + Facades.LEFT * cu, l + Facades.RIGHT * cu
	end
	local function oy(j: number): (number, number)
		return j * cv + Facades.BOTTOM * cv, j * cv + Facades.TOP * cv
	end
	local function add(p: Piece)
		table.insert(out, p)
	end

	-- The glass over the whole chunk, between the rooms and the frames.
	add({ n = "Glass", x = (x0 + x1) / 2, y = (y0 + y1) / 2, z = 0.5, w = x1 - x0, h = y1 - y0, d = 0.1, c = s.glass, t = 0.42, r = 0.32 })

	-- Piers: from the chunk's left edge to the first opening, between openings, to its right edge.
	for i = i0, i1 + 1 do
		local a = if i == i0 then x0 - wrapL else select(2, ox(i - 1))
		local b = if i == i1 + 1 then x1 + wrapR else (ox(i))
		add({ n = "Pier", x = (a + b) / 2, y = (y0 + y1) / 2, z = D / 2, w = b - a, h = y1 - y0, d = D, c = f.wall, m = wallM })
		-- The frame layer behind it, a rim wider into each opening it borders.
		-- (Never past the face's corner: there it'd show through the wrapped pier's end.)
		local fa = if i == i0 then x0 else a - RIM
		local fb = if i == i1 + 1 then x1 else b + RIM
		add({ n = "Frame", x = (fa + fb) / 2, y = (y0 + y1) / 2, z = FRAME / 2, w = fb - fa, h = y1 - y0, d = FRAME, c = s.frame, m = frameM })
	end
	-- Spandrels: from the chunk's foot to the first floor's opening, between floors, to its top.
	for j = j0, j1 + 1 do
		local a = if j == j0 then y0 else select(2, oy(j - 1))
		local b = if j == j1 + 1 then y1 else (oy(j))
		add({ n = "Spandrel", x = (x0 - wrapL + x1 + wrapR) / 2, y = (a + b) / 2, z = D / 2, w = x1 - x0 + wrapL + wrapR, h = b - a, d = D, c = f.wall, m = wallM, shadow = true })
		local fa = if j == j0 then a else a - RIM
		local fb = if j == j1 + 1 then b else b + RIM
		add({ n = "Frame", x = (x0 + x1) / 2, y = (fa + fb) / 2, z = FRAME / 2, w = x1 - x0, h = fb - fa, d = FRAME, c = s.frame, m = frameM })
	end
	-- A mullion down the middle of each column of windows (hidden in the spandrels between floors).
	for i = i0, i1 do
		local a, b = ox(i)
		add({ n = "Mullion", x = (a + b) / 2, y = (y0 + y1) / 2, z = 0.45, w = 0.4, h = y1 - y0, d = 0.9, c = s.frame, m = frameM })
	end
	for j = j0, j1 do
		local a, b = oy(j)
		if s.transom then
			-- A transom a third of the way down: a fanlight over the two lower panes.
			add({ n = "Transom", x = (x0 + x1) / 2, y = b - (b - a) * 0.3, z = 0.45, w = x1 - x0, h = 0.4, d = 0.9, c = s.frame, m = frameM })
		end
		if s.sill then
			-- A sill under the floor's windows, standing out past the wall.
			add({ n = "Sill", x = (x0 - wrapL + x1 + wrapR) / 2, y = a - 0.35, z = (D + 0.7) / 2, w = x1 - x0 + wrapL + wrapR, h = 0.7, d = D + 0.7, c = s.sill :: string, m = "Concrete", shadow = true })
		end
	end
	-- The rooms, and what hangs in their windows.
	for i = i0, i1 do
		local a, b = ox(i)
		local ow = b - a
		for j = j0, j1 do
			local lo, hi = oy(j)
			local oh = hi - lo
			local lit = Facades.lit(f, i, j)
			local on = if lit then Facades.dusk(f, i, j) else nil
			local k = hash(f.seed * 17 + i * 3, j * 13 + 5)
			local room = ROOMS[1 + math.floor(hash(f.seed + i, j) * #ROOMS)]
			add({ n = "Room", x = (a + b) / 2, y = (lo + hi) / 2, z = 0.18, w = ow, h = oh, d = 0.3, c = room, lit = lit, on = on })
			if k < s.blinds then
				-- Blinds part-way down.
				local down = 0.25 + 0.75 * hash(f.seed + i * 5, j * 3 + 1)
				local bh = oh * down
				add({ n = "Blind", x = (a + b) / 2, y = hi - bh / 2, z = 0.38, w = ow - 0.2, h = bh, d = 0.06, c = BLINDS[1 + math.floor(k * 97) % #BLINDS], lit = if lit then Facades.BLIND_LIT else nil, on = on })
			elseif k < s.blinds + s.curtains then
				-- Curtains drawn to the sides (now and then only one).
				local cw = ow * (0.18 + 0.12 * hash(f.seed + i, j * 11))
				local colour = CURTAINS[1 + math.floor(hash(f.seed * 3, i * 5 + j) * #CURTAINS)]
				local both = hash(f.seed + j, i * 7) < 0.75
				add({ n = "Curtain", x = a + cw / 2, y = (lo + hi) / 2, z = 0.38, w = cw, h = oh - 0.2, d = 0.08, c = colour, m = "Fabric" })
				if both then
					add({ n = "Curtain", x = b - cw / 2, y = (lo + hi) / 2, z = 0.38, w = cw, h = oh - 0.2, d = 0.08, c = colour, m = "Fabric" })
				end
			end
		end
	end
	return out
end

return Facades
