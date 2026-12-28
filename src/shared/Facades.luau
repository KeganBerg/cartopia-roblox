--!strict
-- City windows up close: the 3D glazing client/Facades builds on the tower faces of Velora City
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
--   rooms    a real room behind each window, ROOM deep (interior mapping: the towers can't be
--            walked into, so each window opens on a room with depth that shifts as you pass):
--            its back wall, side walls, floor and ceiling with a ceiling lamp, dark by day, about
--            half lit at night (warm or cool white, as the web's lit windows; the back wall and
--            ceiling glow); blinds part-way down or curtains drawn to the sides in some, the same
--            ones every visit
--   contents what's in each room (Facades.furnish: desks, cabinets and plants in offices; sofas,
--            shelves, beds and TVs in flats), built only for the chunks nearest the player
-- The whole wall (piers, spandrels) stands PROUD of the tower's face, with the rooms in its depth:
-- a solid tower can't be hollowed, so the rooms are set into a thicker skin on its face instead.
-- Plain arithmetic, so tests can count it.

local Facades = {}

-- A floor's height, and a window's width, in studs: the walk-in tower floors' storey
-- (shared/Floors), so a tower's rows of windows match its floors.
Facades.CELL = 14
-- Windows across and floors up in one chunk.
Facades.CHUNK = 4
-- The reveal: how far the wall stands proud of the glass's frames.
Facades.DEPTH = 1.2
-- How deep each window's room is, behind its frames.
Facades.ROOM = 2.8
-- How far the whole wall stands proud of the tower's face: the rooms, then the reveal.
Facades.PROUD = Facades.ROOM + Facades.DEPTH
local FRAME = 0.75
local RIM = 0.45 -- the frame's rim showing round an opening
-- How far down each side's windows stand (front, back, left, right, as client/Facades numbers them):
-- where two buildings' sides meet in an inside corner their tops and sills cross, and level with
-- each other they flickered.
Facades.DROP = { 0, 0, 0.06, 0.06 }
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
-- (A touch lighter and warmer since the rooms got depth: behind the blue glass the old ones read as
-- near-black blue-grey holes by day in Studio.)
local ROOMS = { "#2f353b", "#373c42", "#3d3731", "#2d343a", "#403a33", "#33393c" }
local BLINDS = { "#ece7dc", "#dcdfe1", "#e9dfc9" }
local CURTAINS = { "#8e3b46", "#3e5c76", "#c9a66b", "#6b7f5a", "#efe6d2", "#7a5c8e", "#b8b2a6" }

-- The rooms' linings by day (side walls, ceiling, floor), by building style: offices grey with
-- carpet, flats and classic warm with wood floors, bronze dim.
type Lining = { wall: string, ceiling: string, floor: { string } }
local LININGS: { [string]: Lining } = {
	office = { wall = "#7a8187", ceiling = "#959ba1", floor = { "#3d4349", "#46484c", "#383e45" } },
	flats = { wall = "#94877a", ceiling = "#a89d90", floor = { "#5e4532", "#6b513b", "#54402f" } },
	classic = { wall = "#7d7262", ceiling = "#93897a", floor = { "#4f3828", "#5a4231", "#47362a" } },
	bronze = { wall = "#635c53", ceiling = "#7a7268", floor = { "#3a332d", "#423a33", "#35302b" } },
}
-- A lit room's ceiling glows dimmer than its back wall (the lamp's light falling on it).
local CEILING_LIT = { [true] = "#c9a96e", [false] = "#a9b9c9" }
-- ... and its floor dimmer still.
local FLOOR_LIT = { [true] = "#7a6243", [false] = "#66717d" }
local LAMP = "#e6e9ec"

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
	-- How high up each end (x at its lowest, x at its highest) another building stands against it
	-- (Facades.ends): the end piers wrap the corner only over that. None: they wrap all the way.
	capL: number?,
	capR: number?,
	-- The first of its floors that shows: the ones below are behind a building as wide as it is.
	first: number?,
}

-- A face w across and h up, of a tower coloured wall; seed tells its windows apart, style is its
-- building's (Facades.style of the building's seed, if not given).
function Facades.face(w: number, h: number, wall: string, seed: number, style: Style?): Face
	local nU, cu = Facades.fit(w)
	local nV, cv = Facades.fit(h)
	return { w = w, h = h, nU = nU, nV = nV, cu = cu, cv = cv, wall = wall, style = style or Facades.style(seed), seed = seed }
end

-- A building's body, for Facades.ends: its middle (x, z), its foot and top, its size along its own
-- two sides and its turn.
export type Body = { x: number, z: number, y0: number, y1: number, w: number, d: number, yaw: number }

-- Works out where a face's end piers may wrap its corners (f.capL, f.capR). Shops' buildings stand
-- wall to wall: a pier wrapped round a corner there ran PROUD studs into the next building's
-- windows, two walls in one plane, and flickered. And which floor shows first (f.first): the ones
-- under it are inside the building against it. at: the face's foot in its middle, and the way x
-- runs across it (ax, az). others: the bodies near it. True if anything changed.
function Facades.ends(f: Face, at: { x: number, y: number, z: number, ax: number, az: number }, others: { Body }): boolean
	local P = Facades.PROUD
	-- (Out of the face is x across it turned a quarter: x across is up x out.)
	local nx, nz = -at.az, at.ax
	-- The highest building over a spot (across the face, half its skin's depth out), its windows'
	-- skin counted (skin), over the face's foot.
	local function cap(across: number, skin: number): number?
		local px, pz = at.x + at.ax * across + nx * P / 2, at.z + at.az * across + nz * P / 2
		local high = 0
		for _, o in others do
			if o.y0 <= at.y + 1 and o.y1 > at.y + 0.5 then
				local c, s = math.cos(o.yaw), math.sin(o.yaw)
				local dx, dz = px - o.x, pz - o.z
				-- (In its own frame.)
				if math.abs(dx * c - dz * s) < o.w / 2 + skin - 0.01 and math.abs(dx * s + dz * c) < o.d / 2 + skin - 0.01 then
					high = math.max(high, o.y1 - at.y)
				end
			end
		end
		return if high > 0 then high else nil
	end
	local l, r = cap(-f.w / 2 - P / 2, P), cap(f.w / 2 + P / 2, P)
	local behind = math.min(cap(-f.w / 2 + 0.5, 0) or 0, cap(0, 0) or 0, cap(f.w / 2 - 0.5, 0) or 0)
	local first = math.min(f.nV, math.floor(behind / f.cv + 0.01))
	local changed = l ~= f.capL or r ~= f.capR or first ~= (f.first or 0)
	f.capL, f.capR, f.first = l, r, first
	return changed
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
	s: string?, -- shape: "Ball" (else a block)
	lit: string?, -- rooms and blinds: the colour they glow at night (Neon), if they're lit
	on: number?, -- ... and when in the evening they come on (Facades.dusk: 0 first .. 1 last)
}

-- The pieces of one chunk (ci across, cj up, from 0), in the face's frame. low (phones and low
-- graphics, client/Detail): the rooms without their ceiling lamps, and one floor along each row
-- (seen from the street a room's floor hardly shows), about a quarter fewer parts.
function Facades.chunk(f: Face, ci: number, cj: number, low: boolean?): { Piece }
	local out: { Piece } = {}
	local s = f.style
	local C, D, R = Facades.CHUNK, Facades.DEPTH, Facades.ROOM
	local P = R + D -- the wall's front
	local cu, cv = f.cu, f.cv
	local i0, j0 = ci * C, cj * C
	local i1, j1 = math.min(i0 + C, f.nU) - 1, math.min(j0 + C, f.nV) - 1
	local x0, x1, y0, y1 = Facades.rect(f, ci, cj)
	-- (From the first floor that shows.)
	local first = f.first or 0
	if first > j0 then
		if first > j1 then
			return out
		end
		j0, y0 = first, first * f.cv
	end
	local wallM = if s.stone then "Concrete" else nil
	local frameM = if s.metal then "Metal" else nil
	local lining = LININGS[s.name] or LININGS.office
	-- (The face's end piers wrap round its corner, over any building standing against it there.)
	local endL, endR = i0 == 0, i1 == f.nU - 1
	local wrapL = if endL and not f.capL then P else 0
	local wrapR = if endR and not f.capR then P else 0
	-- Only the wall comes out to the chunk's own edges. What's set in it (frames, glass, linings)
	-- stops IN short of them, inside the wall: level with it they flickered, most of all along the
	-- wall's underside over the shops.
	local IN = 0.12
	local gx0, gx1, gy0, gy1 = x0 + IN, x1 - IN, y0 + IN, y1 - IN
	local gy, gh = (gy0 + gy1) / 2, gy1 - gy0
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
	-- The rooms' linings sit between the tower's face and the frames (a little clear of both).
	local LZ0, LZ1 = 0.05, R - 0.05
	local LZ, LD = (LZ0 + LZ1) / 2, LZ1 - LZ0
	local SKIN = 0.12 -- how far a lining stands into its opening from the wall it covers

	-- The glass over the whole chunk, between the rooms and the frames.
	add({ n = "Glass", x = (gx0 + gx1) / 2, y = gy, z = R + 0.5, w = gx1 - gx0, h = gh, d = 0.1, c = s.glass, t = 0.42, r = 0.32 })

	-- Piers: from the chunk's left edge to the first opening, between openings, to its right edge,
	-- solid from the tower's face to the wall's front.
	for i = i0, i1 + 1 do
		local a = if i == i0 then x0 - wrapL else select(2, ox(i - 1))
		local b = if i == i1 + 1 then x1 + wrapR else (ox(i))
		add({ n = "Pier", x = (a + b) / 2, y = (y0 + y1) / 2, z = P / 2, w = b - a, h = y1 - y0, d = P, c = f.wall, m = wallM })
		-- The frame layer in front of the rooms, a rim wider into each opening it borders.
		-- (Never past the face's corner: there it'd show through the wrapped pier's end.)
		local fa = if i == i0 then gx0 else a - RIM
		local fb = if i == i1 + 1 then gx1 else b + RIM
		add({ n = "Frame", x = (fa + fb) / 2, y = gy, z = R + FRAME / 2, w = fb - fa, h = gh, d = FRAME, c = s.frame, m = frameM })
		-- The rooms' side walls: one lining down the pier's sides that face openings.
		local la = if i == i0 then b - 0.3 else a - SKIN
		local lb = if i == i1 + 1 then a + 0.3 else b + SKIN
		add({ n = "RoomWall", x = (la + lb) / 2, y = gy, z = LZ, w = lb - la, h = gh, d = LD, c = lining.wall })
	end
	-- Where a lower building stands against an end, the corner's own piece from its roof up.
	for _, e in { { endL, f.capL, x0 - P / 2 }, { endR, f.capR, x1 + P / 2 } } :: { { any } } do
		local from = if e[1] and e[2] then math.max(y0, e[2]) else y1
		if from < y1 - 0.05 then
			add({ n = "Corner", x = e[3], y = (from + y1) / 2, z = P / 2, w = P, h = y1 - from, d = P, c = f.wall, m = wallM })
		end
	end
	-- Spandrels: from the chunk's foot to the first floor's opening, between floors, to its top.
	for j = j0, j1 + 1 do
		local a = if j == j0 then y0 else select(2, oy(j - 1))
		local b = if j == j1 + 1 then y1 else (oy(j))
		add({ n = "Spandrel", x = (x0 - wrapL + x1 + wrapR) / 2, y = (a + b) / 2, z = P / 2, w = x1 - x0 + wrapL + wrapR, h = b - a, d = P, c = f.wall, m = wallM, shadow = true })
		local fa = if j == j0 then gy0 else a - RIM
		local fb = if j == j1 + 1 then gy1 else b + RIM
		add({ n = "Frame", x = (gx0 + gx1) / 2, y = (fa + fb) / 2, z = R + FRAME / 2, w = gx1 - gx0, h = fb - fa, d = FRAME, c = s.frame, m = frameM })
	end
	if low then
		-- One floor along each row of rooms (its ends hidden in the piers).
		for j = j0, j1 do
			local lo = oy(j)
			local fl = lining.floor[1 + math.floor(hash(f.seed * 7 + j, 31) * #lining.floor)]
			add({ n = "RoomFloor", x = (gx0 + gx1) / 2, y = lo - 0.15 + SKIN / 2, z = LZ, w = gx1 - gx0, h = 0.3 + SKIN, d = LD, c = fl })
		end
	end
	-- A mullion down the middle of each column of windows (hidden in the spandrels between floors).
	for i = i0, i1 do
		local a, b = ox(i)
		add({ n = "Mullion", x = (a + b) / 2, y = gy, z = R + 0.45, w = 0.4, h = gh, d = 0.9, c = s.frame, m = frameM })
	end
	for j = j0, j1 do
		local a, b = oy(j)
		if s.transom then
			-- A transom a third of the way down: a fanlight over the two lower panes.
			add({ n = "Transom", x = (gx0 + gx1) / 2, y = b - (b - a) * 0.3, z = R + 0.45, w = gx1 - gx0, h = 0.4, d = 0.9, c = s.frame, m = frameM })
		end
		if s.sill then
			-- A sill under the floor's windows, standing out past the wall: a touch over the spandrel's
			-- top, round the corner as far as out from the wall, or just short of a building beside it.
			local sl = if not endL then x0 elseif f.capL and f.capL > a - 0.7 then gx0 else x0 - P - 0.7
			local sr = if not endR then x1 elseif f.capR and f.capR > a - 0.7 then gx1 else x1 + P + 0.7
			add({ n = "Sill", x = (sl + sr) / 2, y = a - 0.3, z = (P + 0.7) / 2, w = sr - sl, h = 0.7, d = P + 0.7, c = s.sill :: string, m = "Concrete", shadow = true })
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
			-- Its back wall (glowing when lit), its ceiling, and the lamp in the ceiling.
			add({ n = "Room", x = (a + b) / 2, y = (lo + hi) / 2, z = 0.12, w = ow, h = oh, d = 0.2, c = room, lit = lit, on = on })
			add({ n = "RoomCeiling", x = (a + b) / 2, y = hi + 0.15 - SKIN / 2, z = LZ, w = ow, h = 0.3 + SKIN, d = LD, c = lining.ceiling, lit = if lit then CEILING_LIT[lit == Facades.WARM] else nil, on = on })
			if not low then
				local fl = lining.floor[1 + math.floor(hash(f.seed * 7 + j, i * 31) * #lining.floor)]
				add({ n = "RoomFloor", x = (a + b) / 2, y = lo - 0.15 + SKIN / 2, z = LZ, w = ow, h = 0.3 + SKIN, d = LD, c = fl, lit = if lit then FLOOR_LIT[lit == Facades.WARM] else nil, on = on })
				add({ n = "RoomLamp", x = (a + b) / 2, y = hi - SKIN - 0.06, z = R * 0.45, w = ow * 0.42, h = 0.12, d = R * 0.32, c = LAMP, lit = lit, on = on })
			end
			if k < s.blinds then
				-- Blinds part-way down.
				local down = 0.25 + 0.75 * hash(f.seed + i * 5, j * 3 + 1)
				local bh = oh * down
				-- (Never ending level with the transom's edges: they'd flicker.)
				if s.transom and (math.abs(bh - oh * 0.3 - 0.2) < 0.03 or math.abs(bh - oh * 0.3 + 0.2) < 0.03) then
					bh += 0.08
				end
				add({ n = "Blind", x = (a + b) / 2, y = hi - bh / 2, z = R + 0.38, w = ow - 0.2, h = bh, d = 0.06, c = BLINDS[1 + math.floor(k * 97) % #BLINDS], lit = if lit then Facades.BLIND_LIT else nil, on = on })
			elseif k < s.blinds + s.curtains then
				-- Curtains drawn to the sides (now and then only one).
				local cw = ow * (0.18 + 0.12 * hash(f.seed + i, j * 11))
				local colour = CURTAINS[1 + math.floor(hash(f.seed * 3, i * 5 + j) * #CURTAINS)]
				local both = hash(f.seed + j, i * 7) < 0.75
				add({ n = "Curtain", x = a + cw / 2, y = (lo + hi) / 2, z = R + 0.38, w = cw, h = oh - 0.2, d = 0.08, c = colour, m = "Fabric" })
				if both then
					add({ n = "Curtain", x = b - cw / 2, y = (lo + hi) / 2, z = R + 0.38, w = cw, h = oh - 0.2, d = 0.08, c = colour, m = "Fabric" })
				end
			end
		end
	end
	return out
end

-- ---- What's in the rooms --------------------------------------------------------------------------

local WOOD = { "#8a6a4a", "#6e5038", "#a68462", "#5a4434" }
local DESK = { "#d9d6cf", "#a68462", "#3b3f44", "#c9c2b4" }
local SEAT = { "#2b2f35", "#3c4a5c", "#5c3b3b", "#2f4a3c" }
local SOFA = { "#5c6f82", "#8e5a4a", "#6b7f5a", "#b8a58a", "#4a4f63", "#7a5c8e" }
local LEAF = { "#3f6b3a", "#4d7a3f", "#35603a" }
local ART = { "#e07a5f", "#3d85c6", "#f2cc8f", "#81b29a", "#c06c84" }
local SHADE = "#efe3c8"
local SCREEN = "#1b2228"

-- The contents of one chunk's rooms (ci across, cj up), in the face's frame: a few pieces each, set
-- on the room's floor between its back wall and the frames, picked steadily per window by the
-- building's style (offices: desks, cabinets, meeting tables, whiteboards; flats and classic:
-- sofas, shelves, beds, TVs). Lamps and screens glow in the lit rooms at night. low: only each
-- room's two main pieces (each room's are listed most telling first).
function Facades.furnish(f: Face, ci: number, cj: number, low: boolean?): { Piece }
	local out: { Piece } = {}
	local C, R = Facades.CHUNK, Facades.ROOM
	local cu, cv = f.cu, f.cv
	local i0, j0 = ci * C, cj * C
	local i1, j1 = math.min(i0 + C, f.nU) - 1, math.min(j0 + C, f.nV) - 1
	local office = f.style.name == "office" or f.style.name == "bronze"
	local BACK = 0.22 -- the back wall's face
	for i = i0, i1 do
		local l = -f.w / 2 + i * cu
		local a, b = l + Facades.LEFT * cu, l + Facades.RIGHT * cu
		local ow = b - a
		for j = j0, j1 do
			if j < (f.first or 0) then
				continue
			end
			local lo = j * cv + Facades.BOTTOM * cv
			local oh = (Facades.TOP - Facades.BOTTOM) * cv
			local lit = Facades.lit(f, i, j)
			local on = if lit then Facades.dusk(f, i, j) else nil
			local h1 = hash(f.seed * 23 + i * 7, j * 17 + 3)
			local h2 = hash(f.seed * 5 + j * 11, i * 29 + 7)
			-- (Off to one side of the window or the other, so rooms side by side don't match.)
			local side = if h2 < 0.5 then -1 else 1
			local mid = (a + b) / 2 + side * ow * 0.12
			local count = 0
			local function add(n: string, x: number, y: number, z: number, w: number, h: number, d: number, c: string, glow: string?, m: string?, shape: string?)
				count += 1
				if low and count > 2 then
					return
				end
				-- (Kept inside the room: its floor, ceiling and walls.)
				w = math.min(w, ow - 0.4)
				h = math.min(h, oh - 0.4)
				x = math.clamp(x, a + 0.2 + w / 2, b - 0.2 - w / 2)
				table.insert(out, { n = n, x = x, y = lo + y, z = z, w = w, h = h, d = d, c = c, lit = if glow and lit then glow else nil, on = if glow and lit then on else nil, m = m, s = shape })
			end
			local function pick(list: { string }, h: number): string
				return list[1 + math.floor(h * 997) % #list]
			end
			if office then
				if h1 < 0.4 then
					-- A desk against the back wall with a screen on it, its chair in front.
					local top = 2.4
					add("Desk", mid, top - 0.12, BACK + 0.7, 3.6, 0.24, 1.3, pick(DESK, h2))
					add("Screen", mid, top + 0.65, BACK + 0.45, 1.8, 1.1, 0.14, SCREEN, "#9fd2ff")
					add("DeskPanel", mid, (top - 0.24) / 2, BACK + 0.12, 3.4, top - 0.24, 0.16, pick(DESK, h2))
					add("ChairBack", mid + side * 0.3, 2.3, BACK + 1.85, 1.4, 1.9, 0.25, pick(SEAT, h1))
				elseif h1 < 0.62 then
					-- A plant and filing cabinets.
					add("Pot", mid + side * 1.6, 0.5, BACK + 0.6, 1.0, 1.0, 1.0, "#c7b8a3")
					add("Leaves", mid + side * 1.6, 1.9, BACK + 0.6, 1.8, 1.8, 1.8, pick(LEAF, h2), nil, "Grass", "Ball")
					add("Cabinet", mid - side * 1.2, 2.2, BACK + 0.5, 2.0, 4.4, 1.0, "#8d949a", nil, "Metal")
					add("Leaves", mid + side * 1.45, 2.9, BACK + 0.7, 1.3, 1.3, 1.3, pick(LEAF, h1), nil, "Grass", "Ball")
				elseif h1 < 0.82 then
					-- A meeting table with chairs either side.
					add("Table", mid, 2.3, BACK + 1.1, 4.4, 0.24, 1.6, pick(WOOD, h2))
					add("ChairBack", mid - 1.4, 2.4, BACK + 2.1, 1.2, 1.8, 0.25, pick(SEAT, h1))
					add("ChairBack", mid + 1.4, 2.4, BACK + 2.1, 1.2, 1.8, 0.25, pick(SEAT, h1))
				else
					-- A framed whiteboard on the back wall over a low cabinet. (Off-white in a grey
					-- aluminium frame: a bare bright panel read as a hole in the wall.)
					add("Credenza", mid, 0.9, BACK + 0.5, 3.4, 1.8, 0.9, pick(WOOD, h2))
					add("BoardFrame", mid, 4.2, BACK + 0.05, 4.0, 2.5, 0.1, "#8d949a", nil, "Metal")
					add("Whiteboard", mid, 4.2, BACK + 0.11, 3.6, 2.1, 0.06, "#cfd3d1")
				end
			else
				if h1 < 0.3 then
					-- A sofa against the back wall, a floor lamp beside it.
					local c = pick(SOFA, h2)
					add("Sofa", mid, 0.6, BACK + 0.85, 4.2, 1.2, 1.4, c, nil, "Fabric")
					add("SofaBack", mid, 1.45, BACK + 0.25, 4.2, 1.7, 0.4, c, nil, "Fabric")
					add("Art", mid, 4.6, BACK + 0.04, 2.2, 1.5, 0.08, pick(ART, h1))
					add("LampShade", mid + side * 2.8, 4.1, BACK + 0.6, 0.9, 0.8, 0.9, SHADE, "#ffd88a")
				elseif h1 < 0.52 then
					-- A bookshelf, full, and a picture.
					add("Shelf", mid - side * 0.9, 2.6, BACK + 0.45, 2.8, 5.2, 0.8, pick(WOOD, h2))
					add("Books", mid - side * 0.9, 2.9, BACK + 0.8, 2.4, 3.8, 0.12, pick(ART, h2))
					add("Art", mid + side * 1.9, 4.2, BACK + 0.04, 1.3, 1.7, 0.08, pick(ART, h1))
				elseif h1 < 0.72 then
					-- A bed with its headboard to the back wall, a bedside lamp.
					local c = pick(SOFA, h1)
					add("Headboard", mid, 1.3, BACK + 0.15, 4.0, 2.6, 0.3, pick(WOOD, h2))
					add("Bed", mid, 0.55, BACK + 1.3, 4.0, 1.1, R - BACK - 0.9, c, nil, "Fabric")
					add("LampShade", mid + side * 2.6, 1.9, BACK + 0.4, 0.7, 0.6, 0.7, SHADE, "#ffd88a")
				else
					-- A TV on a low unit, a plant.
					add("TvUnit", mid, 0.6, BACK + 0.5, 3.6, 1.2, 1.0, pick(WOOD, h2))
					add("Tv", mid, 2.3, BACK + 0.18, 3.0, 1.7, 0.14, SCREEN, "#8fb8ff")
					add("Pot", mid + side * 2.6, 0.45, BACK + 0.6, 0.9, 0.9, 0.9, "#c7b8a3")
					add("Leaves", mid + side * 2.6, 1.6, BACK + 0.6, 1.5, 1.5, 1.5, pick(LEAF, h1), nil, "Grass", "Ball")
				end
			end
		end
	end
	return out
end

return Facades
