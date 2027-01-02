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
-- Every building wears one of thirteen styles (Facades.STYLES): glass curtain walls, ribbon windows,
-- bright fins over dark glass, Art Deco limestone, bronze, precast concrete, brick, classic stone,
-- render, flats with balconies, brick lofts. A style sets the opening's shape in its cell, which of
-- the wall's piers and spandrels stands in front, what they're made of (real brick, stone, concrete
-- and metal: each has its own roughness), and the glass. Which one a building wears goes by its
-- colour (Facades.PAINT): a brick red building is brick, a steel blue one is glass.
-- The far picture of each style (shared/CityTextures) is drawn from these very pieces
-- (tools/citytex), so a building looks the same from across the city as from its own street.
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
-- The opening in its cell in the web's own plain window picture (towerTex: 3..13 of 16 across, 1..6 of
-- 8 up), still worn by the far stands of a race venue (client/VenueDress). Each style has its own.
Facades.LEFT, Facades.RIGHT = 3 / 16, 13 / 16
Facades.BOTTOM, Facades.TOP = 1 / 8, 6 / 8
-- The picture's tile: this many cells across and up.
Facades.TILE_U, Facades.TILE_V = 4, 8
-- The colours of windows lit at night (Facades.GLOW).
Facades.WARM = "#ffd88a"
Facades.COOL = "#cfe8ff"
Facades.BLIND_LIT = "#f6e2b8"

export type Style = {
	name: string,
	-- The opening in its cell: left, right, bottom, top (shares of it).
	l: number,
	r: number,
	b: number,
	t: number,
	frame: string, -- frames, mullions, transoms
	metal: boolean, -- frames in Metal (else SmoothPlastic)
	glass: string, -- the glass's tint
	clear: number, -- how see-through the glass is
	shine: number, -- how much sky it reflects
	wall: string, -- what the wall is made of (a Roblox material)
	-- How far behind the wall's front (PROUD) the piers and the spandrels stand. Never the same:
	-- they cross each other, and level they'd flicker.
	pierBack: number,
	bandBack: number,
	band: number, -- the spandrels' shade of the wall's colour
	bandC: string?, -- ... or their own colour
	bandM: string?, -- ... and what they're made of, if not the wall's
	mulls: { number }, -- mullions, as shares across the opening
	transoms: { number }, -- transoms, as shares down from the opening's top
	sill: string?, -- sills (a string course per floor) in this colour, or none
	lintel: string?, -- a stone course over each floor's windows
	-- Upright fins over the piers' middles: colour (the wall's if none), width, how far out, and one
	-- every so many windows.
	fin: { c: string?, w: number, out: number, every: number, m: string? }?,
	balconies: boolean?,
	blinds: number, -- share of windows with blinds
	curtains: number, -- share with curtains (after blinds)
	rooms: string, -- the rooms behind: office, flats, classic or bronze (LININGS)
	crown: string, -- the roof's edge: "parapet" (a slim metal band) or "cornice" (stone, standing out)
}

local STONE = "#d9d2c3"
Facades.STYLES = {
	-- Glass curtain walls: floor-to-ceiling panes between slim metal mullions, dark glass over each
	-- floor's edge.
	{ name = "glass", l = 0.035, r = 0.965, b = 0.13, t = 0.95, frame = "#8fa0ac", metal = true, glass = "#2c6288", clear = 0.3, shine = 0.38, wall = "Metal", pierBack = 0.1, bandBack = 0.35, band = 1, bandC = "#1f4560", bandM = "Glass", mulls = { 1 / 3, 2 / 3 }, transoms = {}, blinds = 0.13, curtains = 0, rooms = "office", crown = "parapet" },
	{ name = "teal", l = 0.05, r = 0.95, b = 0.2, t = 0.94, frame = "#2b3a3d", metal = true, glass = "#2f7674", clear = 0.3, shine = 0.38, wall = "Metal", pierBack = 0.1, bandBack = 0.35, band = 1, bandC = "#1d4a4b", bandM = "Glass", mulls = { 0.5 }, transoms = { 0.72 }, blinds = 0.13, curtains = 0, rooms = "office", crown = "parapet" },
	-- The same in pale mirrored glass.
	{ name = "silver", l = 0.03, r = 0.97, b = 0.1, t = 0.95, frame = "#dfe6ea", metal = true, glass = "#8fb2c6", clear = 0.24, shine = 0.42, wall = "Metal", pierBack = 0.1, bandBack = 0.35, band = 1, bandC = "#a7bcc9", bandM = "Glass", mulls = { 0.5 }, transoms = {}, blinds = 0.1, curtains = 0, rooms = "office", crown = "parapet" },
	-- Ribbon windows: pale bands right round the building, dark glass between.
	{ name = "ribbon", l = 0.02, r = 0.98, b = 0.34, t = 0.86, frame = "#2f3a42", metal = true, glass = "#35596c", clear = 0.36, shine = 0.32, wall = "Concrete", pierBack = 1.3, bandBack = 0, band = 1, mulls = { 0.25, 0.5, 0.75 }, transoms = {}, blinds = 0.2, curtains = 0, rooms = "office", crown = "parapet" },
	-- Bright upright fins over dark glass.
	{ name = "fins", l = 0.08, r = 0.92, b = 0.16, t = 0.92, frame = "#39424a", metal = true, glass = "#3a5468", clear = 0.34, shine = 0.34, wall = "Metal", pierBack = 0.25, bandBack = 0.4, band = 1, bandC = "#2b333a", bandM = "Metal", mulls = { 0.5 }, transoms = {}, fin = { c = "#dfe4e6", w = 0.9, out = 0.55, every = 1, m = "SmoothPlastic" }, blinds = 0.14, curtains = 0, rooms = "office", crown = "parapet" },
	-- Art Deco: limestone piers running the building's whole height, darker panels set back between.
	{ name = "deco", l = 0.2, r = 0.8, b = 0.2, t = 0.84, frame = "#3b3026", metal = true, glass = "#3b5058", clear = 0.4, shine = 0.3, wall = "Limestone", pierBack = 0, bandBack = 0.42, band = 0.66, mulls = { 0.5 }, transoms = { 0.3 }, fin = { w = 1.5, out = 0.5, every = 2 }, blinds = 0.24, curtains = 0.06, rooms = "classic", crown = "cornice" },
	{ name = "bronze", l = 0.11, r = 0.89, b = 0.15, t = 0.86, frame = "#3d3024", metal = true, glass = "#4d4a3e", clear = 0.36, shine = 0.34, wall = "Metal", pierBack = 0, bandBack = 0.32, band = 0.8, mulls = { 0.5 }, transoms = {}, blinds = 0.2, curtains = 0, rooms = "bronze", crown = "parapet" },
	-- Precast concrete with wide windows.
	{ name = "office", l = 0.13, r = 0.87, b = 0.16, t = 0.78, frame = "#2f3a42", metal = true, glass = "#33617a", clear = 0.42, shine = 0.3, wall = "Concrete", pierBack = 0.3, bandBack = 0, band = 1, mulls = { 1 / 3, 2 / 3 }, transoms = {}, blinds = 0.22, curtains = 0, rooms = "office", crown = "parapet" },
	-- Brick, stone sills and lintels, white sashes.
	{ name = "brick", l = 0.22, r = 0.78, b = 0.17, t = 0.77, frame = "#eceae4", metal = false, glass = "#45606f", clear = 0.42, shine = 0.26, wall = "Brick", pierBack = 0.22, bandBack = 0, band = 1, mulls = { 0.5 }, transoms = { 0.5 }, sill = STONE, lintel = STONE, blinds = 0.24, curtains = 0.3, rooms = "flats", crown = "cornice" },
	{ name = "classic", l = 0.2, r = 0.8, b = 0.14, t = 0.8, frame = "#22302a", metal = false, glass = "#3d5560", clear = 0.42, shine = 0.28, wall = "Limestone", pierBack = 0.14, bandBack = 0, band = 1, mulls = { 0.5 }, transoms = { 0.3 }, sill = STONE, lintel = STONE, blinds = 0.28, curtains = 0.16, rooms = "classic", crown = "cornice" },
	-- Painted render, and the same as flats with balconies.
	{ name = "render", l = 0.21, r = 0.79, b = 0.14, t = 0.78, frame = "#f2efe8", metal = false, glass = "#45606f", clear = 0.42, shine = 0.26, wall = "Concrete", pierBack = 0.14, bandBack = 0, band = 1, mulls = { 0.5 }, transoms = { 0.3 }, sill = "#ece8de", blinds = 0.16, curtains = 0.34, rooms = "flats", crown = "cornice" },
	{ name = "flats", l = 0.14, r = 0.86, b = 0.11, t = 0.82, frame = "#454d54", metal = true, glass = "#45687a", clear = 0.4, shine = 0.3, wall = "Concrete", pierBack = 0.25, bandBack = 0, band = 1, mulls = { 0.5 }, transoms = {}, balconies = true, blinds = 0.16, curtains = 0.34, rooms = "flats", crown = "parapet" },
	-- Warehouse lofts: dark brick, tall steel factory windows.
	{ name = "loft", l = 0.12, r = 0.88, b = 0.15, t = 0.87, frame = "#1f2427", metal = true, glass = "#46616a", clear = 0.44, shine = 0.26, wall = "Brick", pierBack = 0, bandBack = 0.25, band = 0.9, mulls = { 0.25, 0.5, 0.75 }, transoms = { 0.34, 0.67 }, sill = "#8d8a84", blinds = 0.14, curtains = 0.1, rooms = "flats", crown = "cornice" },
} :: { Style }

-- What each style's towers are painted: every one of these colours belongs to one style alone, so a
-- building's colour says what it's built of, wherever it's drawn from.
Facades.PAINT = {
	glass = { "#6f818e", "#7c8d99", "#5f7483" },
	silver = { "#c9d3d9", "#bccad2" },
	teal = { "#3a4a4d", "#46575a" },
	ribbon = { "#dcdad2", "#cfd6da", "#d8cfc0", "#bcc8cd" },
	fins = { "#4b565f", "#565f66" },
	deco = { "#d8c9a8", "#cdb994", "#dccdb4", "#c9bda6" },
	bronze = { "#6b5138", "#7a5c3f", "#5c4634" },
	office = { "#b9bab4", "#c9c3b6", "#a9b1b3", "#bfb2a0" },
	brick = { "#a4553d", "#934a36", "#b0674a", "#84442f" },
	classic = { "#dcd2bd", "#d2c8b6", "#cbbfa8" },
	render = {},
	flats = { "#e3ddd2", "#d5d9d6", "#dccbb8", "#cbd6d2" },
	loft = { "#6a3d30", "#59443b", "#754636" },
} :: { [string]: { string } }
-- The low streets' buildings (shared/Metro ROW_FAMILIES), by what they're painted.
Facades.PAINT_ROWS = {
	brick = { "#8e4330", "#a8573c", "#7a3b2a", "#b06a4a", "#6e3426", "#9a4a32", "#9e2a22", "#b5382b", "#8a2a1f", "#a63a2c" },
	render = { "#e7c9c3", "#e9dcc0", "#cfe0d6", "#d9e3ec", "#f1e4ef", "#efe3c8", "#f2d0a4", "#c5d8c2", "#4f7f6a", "#3f6f5c", "#5e8c74", "#46786a", "#d6a54a", "#c98f3a", "#e0b75e", "#cf9b52" },
	classic = { "#e6dfd2", "#d9c7a5", "#cfc6b6", "#c2b8a3", "#d7c4a3" },
	loft = { "#3e4a52", "#2f3e46", "#4a3b35", "#38464f", "#5d4037" },
	office = { "#d8d6d0", "#bfc2c4", "#9ea3a8", "#a7a39a" },
} :: { [string]: { string } }
local BY_NAME: { [string]: Style } = {}
for _, s in Facades.STYLES do
	BY_NAME[s.name] = s
end
Facades.BY_NAME = BY_NAME
local BY_PAINT: { [string]: Style } = {}
for _, set in { Facades.PAINT, Facades.PAINT_ROWS } do
	for name, list in set do
		for _, hex in list do
			assert(not BY_PAINT[hex], `colour {hex} belongs to two styles`)
			BY_PAINT[hex] = BY_NAME[name]
		end
	end
end
-- A building in any other colour (Highvale's) wears one of these, by its seed.
local OTHERS = { "office", "render", "classic", "flats" }

-- Which styles stand where: the skyline's towers, the middle heights and the low blocks, and the
-- districts with a look of their own.
local TALL = { "glass", "deco", "teal", "fins", "bronze", "glass", "ribbon", "deco" }
local MIDDLE = { "ribbon", "brick", "office", "glass", "fins", "flats", "classic", "bronze", "loft", "deco", "flats", "teal" }
local LOW = { "brick", "classic", "flats", "office", "loft", "ribbon" }
local LOOKS: { [string]: { string } } = {
	financial = { "glass", "fins", "bronze", "deco", "teal", "classic" },
	seaport = { "brick", "loft", "flats", "ribbon" },
	chinatown = { "brick", "flats", "classic", "loft" },
	old = { "brick", "classic", "loft", "flats" },
}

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

-- A building's style, by its colour (Facades.PAINT) or, painted any other, by a number that tells it
-- apart (its place).
function Facades.style(seed: number, hex: string?): Style
	local painted = hex and BY_PAINT[string.lower(hex)]
	return painted or BY_NAME[OTHERS[1 + math.floor(hash(seed, 7) * #OTHERS)]]
end

-- The colour (and so the style) of a tower h tall in a district: never the style of the one before
-- it on its block (last: that one's colour).
function Facades.paint(seed: number, h: number, district: string?, last: string?): string
	local pool = LOOKS[district or ""] or (if h > 260 then TALL elseif h > 110 then MIDDLE else LOW)
	local k = math.floor(hash(seed, 61) * #pool)
	local before = last and BY_PAINT[last]
	local name = pool[1 + k]
	for step = 1, #pool do
		if not (before and before.name == name) then
			break
		end
		name = pool[1 + (k + step) % #pool]
	end
	local list = Facades.PAINT[name]
	return list[1 + math.floor(hash(seed, 67) * #list)]
end

-- The tallest towers' colours, so no two near each other are built alike: from the street the four at
-- the city's middle were one blue glass from end to end. places: { u, v, h, seed }, tallest first;
-- each takes the style the towers already done round it wear least.
local SKYLINE = { "glass", "deco", "silver", "bronze", "teal", "fins", "ribbon", "classic" }
-- (Much alike from far off: pale stone, blue glass, dark glass.)
local KIN = { deco = 1, classic = 1, ribbon = 2, glass = 3, silver = 4, teal = 5, fins = 5, bronze = 6 } :: { [string]: number }
function Facades.skyline(places: { { number } }): { string }
	local out, worn = {}, {}
	for k, p in places do
		local best, least = SKYLINE[1], math.huge
		for i, name in SKYLINE do
			local near = hash(p[4], 400 + i) * 0.35
			for q = 1, k - 1 do
				local like = if worn[q] == name then 1 elseif KIN[worn[q]] == KIN[name] then 0.5 else 0
				if like > 0 then
					local o = places[q]
					near += like * (380 / math.max(150, math.sqrt((o[1] - p[1]) ^ 2 + (o[2] - p[2]) ^ 2))) ^ 2
				end
			end
			if near < least then
				best, least = name, near
			end
		end
		worn[k] = best
		local list = Facades.PAINT[best]
		out[k] = list[1 + math.floor(hash(p[4], 67) * #list)]
	end
	return out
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
	-- How high up another building stands right in front of it, across an alley: no balconies there.
	front: number?,
	-- What stands against it (Facades.ends): each from x0 to x1 across it and y0 to y1 up, its own
	-- windows' skin counted. A window it would cut into is set clear of it (Facades.opening).
	cover: { { number } }?,
}

-- A face w across and h up, of a tower coloured wall; seed tells its windows apart, style is its
-- building's (Facades.style of the building's seed, if not given).
function Facades.face(w: number, h: number, wall: string, seed: number, style: Style?): Face
	local nU, cu = Facades.fit(w)
	local nV, cv = Facades.fit(h)
	return { w = w, h = h, nU = nU, nV = nV, cu = cu, cv = cv, wall = wall, style = style or Facades.style(seed, wall), seed = seed }
end

-- The most one front stands out past the one it meets on the same street, and a little (shared/Metro's
-- steps).
Facades.STEP = 14
-- A front standing out less than this past its own building's wall has a plain side, no windows.
Facades.SHALLOW = 5

-- Two buildings closer than this (studs) have an alley between them (shared/Metro's are 8), too
-- narrow for real windows down both sides.
local ALLEY = 11

-- A building's body, for Facades.ends: its middle (x, z), its foot and top, its size along its own
-- two sides and its turn.
export type Body = { x: number, z: number, y0: number, y1: number, w: number, d: number, yaw: number, seed: number? }

-- Works out where a face's end piers may wrap its corners (f.capL, f.capR). Shops' buildings stand
-- wall to wall: a pier wrapped round a corner there ran PROUD studs into the next building's
-- windows, two walls in one plane, and flickered. And which floor shows first (f.first): the ones
-- under it are inside the building against it. blind: the building's sides left as plain wall (the
-- ways out of them, { x, z }): no windows on those, and no pier wraps round onto one. at: the face's foot in its middle, and the way x
-- runs across it (ax, az). others: the bodies near it. True if anything changed.
function Facades.ends(f: Face, at: { x: number, y: number, z: number, ax: number, az: number }, others: { Body }, blind: { { number } }?): boolean
	local P = Facades.PROUD
	-- (Out of the face is x across it turned a quarter: x across is up x out.)
	local nx, nz = -at.az, at.ax
	-- The highest building over a spot (across the face, half its skin's depth out), its windows'
	-- skin counted (skin), over the face's foot.
	-- (mine: only the parts of this very building, or only the others.)
	local own = (f.seed - 1) // 4
	local function cap(across: number, skin: number, out: number?, mine: boolean?): number?
		local off = out or P / 2
		local px, pz = at.x + at.ax * across + nx * off, at.z + at.az * across + nz * off
		local high = 0
		for _, o in others do
			if o.y0 <= at.y + 1 and o.y1 > at.y + 0.5 and (mine == nil or mine == (o.seed == own)) then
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
	-- (Across an alley too: two corners wrapped into it shut its mouth.)
	local l, r = cap(-f.w / 2 - P / 2, P + ALLEY - P * 1.5), cap(f.w / 2 + P / 2, P + ALLEY - P * 1.5)
	-- (Nor round one that stands out past the front it meets: its side is a plain wall back to it,
	-- shared/Metro's "Return", and a pier wrapped round there would stand in the other's windows.
	-- One of the same building's with room for windows down its side has them, and its corner's whole.)
	local function past(a: number?, across: number): number?
		local b, c = cap(across, 0, -Facades.STEP, false), cap(across, 0, -Facades.SHALLOW, true)
		b = if b and c then math.max(b, c) else b or c
		return if a and b then math.max(a, b) else a or b
	end
	l, r = past(l, -f.w / 2 - 0.5), past(r, f.w / 2 + 0.5)
	-- (A strip STEP wide at most may show at either end, where the two fronts don't line up; of a
	-- bay out of its own building's wall, any strip that shows is its side, and is built.)
	local function buried(edge: number, mine: boolean?): number
		local low = math.min(cap(-f.w / 2 + edge, 0, nil, mine) or 0, cap(0, 0, nil, mine) or 0, cap(f.w / 2 - edge, 0, nil, mine) or 0)
		-- (And every window between: bays out of a long wall can stand over all three of those.)
		for i = 0, f.nU - 1 do
			if low <= 0 then
				break
			end
			local across = (i + 0.5) * f.cu - f.w / 2
			if math.abs(across) < f.w / 2 - edge then
				low = math.min(low, cap(across, 0, nil, mine) or 0)
			end
		end
		return low
	end
	local behind = math.max(buried(math.min(Facades.STEP, f.w * 0.4), false), buried(math.min(0.5, f.w * 0.1)))
	-- (So does a wall PROUD thick down both its sides, over the fire escapes and dumpsters: a face
	-- looking into one keeps its flat picture, up to where the other building ends.)
	local facing = math.huge
	for _, across in { -0.45, -0.25, 0.25, 0.45 } do
		facing = math.min(facing, cap(f.w * across, 0, ALLEY) or 0)
	end
	behind = math.max(behind, math.min(facing, f.h))
	local first = math.min(f.nV, math.floor(behind / f.cv + 0.01))
	-- (What stands within a balcony's reach of it and another's the other way.)
	local front = 0
	if f.style.balconies then
		local out = P + Facades.BALCONY + P / 2
		for _, across in { -0.45, -0.25, 0, 0.25, 0.45 } do
			for _, o in others do
				if o.y0 - at.y < f.h and o.y1 > at.y + 0.5 then
					local px, pz = at.x + at.ax * across * f.w + nx * out, at.z + at.az * across * f.w + nz * out
					local c, s = math.cos(o.yaw), math.sin(o.yaw)
					local dx, dz = px - o.x, pz - o.z
					local reach = P + Facades.BALCONY
					if math.abs(dx * c - dz * s) < o.w / 2 + reach and math.abs(dx * s + dz * c) < o.d / 2 + reach then
						front = math.max(front, o.y1 - at.y)
					end
				end
			end
		end
	end
	for _, b in blind or {} do
		local along = b[1] * at.ax + b[2] * at.az
		if b[1] * nx + b[2] * nz > 0.9 then
			first = f.nV
		elseif along < -0.9 then
			l = f.h + 1
		elseif along > 0.9 then
			r = f.h + 1
		end
	end
	-- What cuts into its windows: whatever stands out past its wall, or on it.
	local cover = {}
	for _, o in others do
		local dx, dz = o.x - at.x, o.z - at.z
		local across, out = dx * at.ax + dz * at.az, dx * nx + dz * nz
		-- (Its own two sides along this face and out of it. One at a slant isn't on this block.)
		local along = math.abs(math.cos(o.yaw) * at.ax - math.sin(o.yaw) * at.az)
		local ha, ho = o.w / 2, o.d / 2
		if along < 0.5 then
			ha, ho = ho, ha
		end
		if along > 0.01 and along < 0.99 or out + ho < 0.5 or out - ho > P then
			continue
		end
		local same = o.seed == own
		-- (Its side's own windows stand PROUD out of it; another building's side is a plain wall. And
		-- another's roof has its parapet over it. 0.75, not 0.6: a reveal ended on the very line of the next corner's pier.)
		local skin = if same then P else 0.75
		local x0, x1, y0, y1 = across - ha - skin, across + ha + skin, o.y0 - at.y, o.y1 - at.y + (if same then 0 else 2.6)
		if x1 > -f.w / 2 + 0.1 and x0 < f.w / 2 - 0.1 and y1 > 0.1 and y0 < f.h then
			table.insert(cover, { x0, x1, y0, y1 })
		end
	end
	table.sort(cover, function(a, b)
		for k = 1, 4 do
			if a[k] ~= b[k] then
				return a[k] < b[k]
			end
		end
		return false
	end)
	local moved = #cover ~= #(f.cover or {})
	for k, c in cover do
		for q = 1, 4 do
			moved = moved or math.abs(c[q] - (f.cover :: any)[k][q]) > 0.01
		end
	end
	f.cover = cover
	local changed = moved or l ~= f.capL or r ~= f.capR or first ~= (f.first or 0) or front ~= (f.front or 0)
	f.capL, f.capR, f.first, f.front = l, r, first, front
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

-- The narrowest a window by an inside corner may be; narrower, it's wall.
local NARROW = 4

-- A window's opening across the face (from, to), i across and j up: the style's own, or where another
-- wall comes out of this one (Facades.ends), what's clear of it with the same margin beside it as
-- any window's. None where too little is left, or a roof stands across it.
function Facades.opening(f: Face, i: number, j: number): (number?, number?)
	local s = f.style
	local left = -f.w / 2 + i * f.cu
	local a, b = left + s.l * f.cu, left + s.r * f.cu
	local ml, mr = s.l * f.cu, (1 - s.r) * f.cu
	local lo, hi = (j + s.b) * f.cv, (j + s.t) * f.cv
	local from, to = a, b
	for _, c in f.cover or {} do
		if c[4] > lo + 0.05 and c[3] < hi - 0.05 and c[2] + ml > from and c[1] - mr < to then
			if c[1] - mr <= from and c[2] + ml >= to then
				return nil, nil
			elseif c[1] + c[2] < a + b then
				from = math.max(from, c[2] + ml)
			else
				to = math.min(to, c[1] - mr)
			end
		end
	end
	if to - from < NARROW then
		return nil, nil
	end
	return from, to
end

-- The lit windows of the far pictures at night: 16 windows across, 16 floors down from the tile's
-- top; W warm, C cool, . dark. Some on every floor and in every column, so no dark bands run round a
-- tower where the tile repeats, and about a third of them in uneven runs: a smaller, regular tile
-- read as a zigzag weave on a tall tower. The rooms built up close light exactly these windows, so
-- when a face's real windows replace the picture (or the picture comes back) not one changes.
Facades.GLOW = {
	"..WW.WC......WWC",
	".........WWW...W",
	"W...WWC.....W...",
	".W.W....WW.C...W",
	".....WW..W....W.",
	".W.W...W...W.W..",
	"CCW.W...........",
	".......WWW.WWW..",
	"W..W..W........W",
	"....CW....C.CW.W",
	"..W...WW.WW.....",
	"W.WW.......C...C",
	"....WWW......WW.",
	".W.......C.W.W..",
	".W..WW.C...W....",
	"W.W.....WW..C...",
}
Facades.GLOW_U, Facades.GLOW_V = 16, 16

-- How far a face's picture of lit windows is slid (whole windows across, floors down), so towers
-- side by side don't light the same windows. faceSeed: the face's seed (Facades.face).
function Facades.glowShift(faceSeed: number): (number, number)
	local h = hash(faceSeed * 13 + 5, 977)
	local n = math.floor(h * Facades.GLOW_U * Facades.GLOW_V)
	return n % Facades.GLOW_U, n // Facades.GLOW_U
end

-- A window's room: lit at night or not, and the colour it shows by night. i across from the face's
-- left (as you look at it), j up from its foot.
function Facades.lit(f: Face, i: number, j: number): string?
	local ox, oy = Facades.glowShift(f.seed)
	local row = Facades.GLOW[(f.nV - 1 - j + oy) % Facades.GLOW_V + 1]
	local at = (i + ox) % Facades.GLOW_U + 1
	local c = string.sub(row, at, at)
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
	k: number?, -- walls: how much darker than the building's own colour (1 the same)
	on: number?, -- ... and when in the evening they come on (Facades.dusk: 0 first .. 1 last)
}

local function shade(hex: string, k: number): string
	if k == 1 then
		return hex
	end
	local r, g, b = tonumber(string.sub(hex, 2, 3), 16) :: number, tonumber(string.sub(hex, 4, 5), 16) :: number, tonumber(string.sub(hex, 6, 7), 16) :: number
	return string.format("#%02x%02x%02x", math.floor(r * k), math.floor(g * k), math.floor(b * k))
end

-- Which windows of a style with balconies have one: 4 across and 8 floors down, as the picture's
-- tile, so the far picture's balconies are the ones built up close.
Facades.BALCONIES = { "X..X", "X..X", ".XX.", "X..X", "X..X", ".XX.", ".XX.", "X..X" }
Facades.BALCONY = 3.2 -- how far one stands out from the wall
function Facades.balcony(f: Face, i: number, j: number): boolean
	if not f.style.balconies or j < 2 or (Facades.opening(f, i, j)) ~= -f.w / 2 + (i + f.style.l) * f.cu or select(2, Facades.opening(f, i, j)) ~= -f.w / 2 + (i + f.style.r) * f.cu or j * f.cv < (f.front or 0) or (i == 0 and f.capL ~= nil) or (i == f.nU - 1 and f.capR ~= nil) then
		return false
	end
	local row = Facades.BALCONIES[(f.nV - 1 - j) % Facades.TILE_V + 1]
	return string.sub(row, i % Facades.TILE_U + 1, i % Facades.TILE_U + 1) == "X"
end

-- The pieces of one chunk (ci across, cj up, from 0), in the face's frame. low (phones and low
-- graphics, client/Detail): the rooms without their ceiling lamps, and one floor along each row
-- (seen from the street a room's floor hardly shows), about a quarter fewer parts. foot: the chunk
-- under it isn't built (it's inside a lower building), so the wall under its first windows is its own.
function Facades.chunk(f: Face, ci: number, cj: number, low: boolean?, foot: boolean?): { Piece }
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
	local wallM = if s.wall ~= "SmoothPlastic" then s.wall else nil
	local frameM = if s.metal then "Metal" else nil
	local lining = LININGS[s.rooms] or LININGS.office
	-- (The face's end piers wrap round its corner, over any building standing against it there. Each
	-- stops CUT short of the side face's own wall, which wraps the other way: level with it, brick
	-- and stone flickered.)
	local CUT = 0.08
	local pierZ, bandZ = P - s.pierBack, P - s.bandBack
	local endL, endR = i0 == 0, i1 == f.nU - 1
	local function wrapL(z: number): number
		return if endL and not f.capL then z - CUT else 0
	end
	local function wrapR(z: number): number
		return if endR and not f.capR then z - CUT else 0
	end
	-- Only the wall comes out to the chunk's own edges. What's set in it (frames, glass, linings)
	-- stops IN short of them, inside the wall: level with it they flickered, most of all along the
	-- wall's underside over the shops.
	local IN = 0.12
	local gx0, gx1, gy0, gy1 = x0 + IN, x1 - IN, y0 + IN, y1 - IN
	local gy, gh = (gy0 + gy1) / 2, gy1 - gy0
	local function ox(i: number): (number, number)
		local l = -f.w / 2 + i * cu
		return l + s.l * cu, l + s.r * cu
	end
	local function oy(j: number): (number, number)
		return j * cv + s.b * cv, j * cv + s.t * cv
	end
	local function add(p: Piece)
		table.insert(out, p)
	end
	-- The rooms' linings sit between the tower's face and the frames (a little clear of both).
	local LZ0, LZ1 = 0.05, R - 0.05
	local LZ, LD = (LZ0 + LZ1) / 2, LZ1 - LZ0
	local SKIN = 0.12 -- how far a lining stands into its opening from the wall it covers

	-- The glass over the whole chunk, between the rooms and the frames.
	add({ n = "Glass", x = (gx0 + gx1) / 2, y = gy, z = R + 0.5, w = gx1 - gx0 - 0.1, h = gh - 0.1, d = 0.1, c = s.glass, t = s.clear, r = s.shine })

	-- Piers: between openings and at the face's ends, solid from the tower's face out. The one on a
	-- line between two chunks is all the left one's: split down the middle, its bricks didn't meet.
	for i = i0, i1 + 1 do
		local a = if i == i0 then x0 else select(2, ox(i - 1))
		local b = if i == i1 + 1 then x1 else (ox(i))
		if i > i0 or endL then
			local pa = if i == i0 then a - wrapL(pierZ) else a
			local pb = if i == i1 + 1 then (if endR then b + wrapR(pierZ) else (ox(i))) else b
			add({ n = "Pier", x = (pa + pb) / 2, y = (y0 + y1) / 2, z = pierZ / 2, w = pb - pa, h = y1 - y0, d = pierZ, c = f.wall, m = wallM, k = 1 })
		end
		-- The frame layer in front of the rooms, a rim wider into each opening it borders.
		-- (Never past the face's corner: there it'd show through the wrapped pier's end.)
		local fa = if i == i0 then gx0 else a - RIM
		local fb = if i == i1 + 1 then gx1 else b + RIM
		add({ n = "Frame", x = (fa + fb) / 2, y = gy, z = R + FRAME / 2, w = fb - fa, h = gh, d = FRAME, c = s.frame, m = frameM })
		-- The rooms' side walls: one lining down the pier's sides that face openings.
		local la = if i == i0 then gx0 else a - SKIN
		local lb = if i == i1 + 1 then gx1 else b + SKIN
		add({ n = "RoomWall", x = (la + lb) / 2, y = gy, z = LZ, w = lb - la, h = gh, d = LD, c = lining.wall })
	end
	-- Where a lower building stands against an end, the corner's own piece from its roof up.
	local cw = pierZ - CUT
	for _, e in { { endL, f.capL, x0 - cw / 2 }, { endR, f.capR, x1 + cw / 2 } } :: { { any } } do
		local from = if e[1] and e[2] then math.max(y0, e[2]) else y1
		if from < y1 - 0.05 then
			add({ n = "Corner", x = e[3], y = (from + y1) / 2, z = pierZ / 2, w = cw, h = y1 - from, d = pierZ, c = f.wall, m = wallM, k = 1 })
		end
	end
	-- Fins: thin ones over every pier's middle, or broad ones every other.
	-- (At the face's very foot and top the fins, the bands and the piers stop each a little short of
	-- the next: level, their undersides flickered over the shops.)
	local atFoot, atTop = cj == 0 or first >= j0 or foot == true, j1 == f.nV - 1
	local fin = s.fin
	if fin then
		local fy0, fy1 = y0 + (if atFoot then 0.1 else 0), y1 - (if atTop then 0.1 else 0)
		for i = i0, i1 do
			if i + 1 < f.nU and (i + 1) % fin.every == 0 then
				add({ n = "Fin", x = -f.w / 2 + (i + 1) * cu, y = (fy0 + fy1) / 2, z = P / 2 + fin.out / 2, w = fin.w, h = fy1 - fy0, d = P + fin.out, c = fin.c or f.wall, m = if fin.m == "SmoothPlastic" then nil else fin.m or wallM, k = if fin.c then nil else 1 })
			end
		end
	end
	-- Spandrels: under the first floor's windows at the face's foot, between floors, and over the
	-- last's (up to the next chunk's first window: one piece, not half of one from each).
	local bandM = if s.bandM then s.bandM else wallM
	for j = j0, j1 + 1 do
		local lowest, top = j == j0, j == j1 + 1
		local a = if lowest then y0 + (if atFoot then 0.05 else 0) else select(2, oy(j - 1))
		local b = if top then y1 - (if atTop then 0.05 else 0) else (oy(j))
		if not lowest or atFoot then
			local sb = if top and j1 < f.nV - 1 then (oy(j)) else b
			add({ n = "Spandrel", x = (x0 - wrapL(bandZ) + x1 + wrapR(bandZ)) / 2, y = (a + sb) / 2, z = bandZ / 2, w = x1 - x0 + wrapL(bandZ) + wrapR(bandZ), h = sb - a, d = bandZ, c = s.bandC or shade(f.wall, s.band), m = bandM, k = if s.bandC then nil else s.band, shadow = true })
		end
		local fa = if lowest then gy0 else a - RIM
		local fb = if top then gy1 else b + RIM
		add({ n = "Frame", x = (gx0 + gx1) / 2, y = (fa + fb) / 2, z = R + FRAME / 2 + 0.02, w = gx1 - gx0, h = fb - fa, d = FRAME, c = s.frame, m = frameM })
	end
	if low then
		-- One floor along each row of rooms (its ends hidden in the piers).
		for j = j0, j1 do
			local lo = oy(j)
			local fl = lining.floor[1 + math.floor(hash(f.seed * 7 + j, 31) * #lining.floor)]
			add({ n = "RoomFloor", x = (gx0 + gx1) / 2, y = lo - 0.15 + SKIN / 2, z = LZ, w = gx1 - gx0, h = 0.3 + SKIN, d = LD, c = fl })
		end
	end
	-- Mullions down each column of windows (hidden in the spandrels between floors: only on a glass
	-- wall do they run on over them), a run of floors with the same opening at a time. Where another
	-- wall stands in the window (Facades.opening) the pier beside it is that much wider.
	local md = math.min(0.94, (if s.bandM == "Glass" then P else bandZ - 0.08) - R)
	for i = i0, i1 do
		local a, b = ox(i)
		local from = j0
		for j = j0, j1 do
			local l, r = Facades.opening(f, i, j)
			if j < j1 then
				local l2, r2 = Facades.opening(f, i, j + 1)
				if l2 == l and r2 == r then
					continue
				end
			end
			local ya = if from == j0 then gy0 else from * cv
			local yb = if j == j1 then gy1 else (j + 1) * cv
			if l and r then
				for _, at in s.mulls do
					add({ n = "Mullion", x = l + (r - l) * at, y = (ya + yb) / 2, z = R + md / 2, w = if #s.mulls > 1 then 0.3 else 0.4, h = yb - ya, d = md, c = s.frame, m = frameM })
				end
			end
			for _, side in { { a, l or b, 1 }, { r or b, if l then b else a, -1 } } do
				local sa, sb = side[1] :: number, side[2] :: number
				if sb - sa > 0.05 then
					local top = if j == j1 then y1 else yb
					local foot = if from == j0 then y0 else ya
					add({ n = "Nook", x = (sa + sb) / 2, y = (foot + top) / 2, z = pierZ / 2, w = sb - sa, h = top - foot, d = pierZ, c = f.wall, m = wallM, k = 1 })
					if l then
						add({ n = "Frame", x = if side[3] == 1 then sb + RIM / 2 else sa - RIM / 2, y = (ya + yb) / 2, z = R + FRAME / 2, w = RIM, h = yb - ya, d = FRAME, c = s.frame, m = frameM })
					end
				end
			end
			from = j + 1
		end
	end
	for j = j0, j1 do
		local a, b = oy(j)
		for _, at in s.transoms do
			-- Transoms across the floor's windows.
			add({ n = "Transom", x = (gx0 + gx1) / 2, y = b - (b - a) * at, z = R + 0.45, w = gx1 - gx0, h = if #s.transoms > 1 then 0.3 else 0.4, d = 0.9, c = s.frame, m = frameM })
		end
		-- (Their backs a hair off the tower's face: where they wrap a corner over a
		-- lower roof they show, level with the corner's own.)
		-- Stone courses: a sill under the floor's windows, standing out past the wall: a touch over the
		-- spandrel's top, round the corner as far as out from the wall, or just short of a building
		-- beside it; and a lintel over them, barely proud.
		for _, course in { { "Sill", s.sill, a - 0.3, 0.7, 0.7 }, { "Lintel", s.lintel, b + 0.4, 0.9, 0.15 } } :: { { any } } do
			if course[2] then
				local z = P + course[5]
				local under = course[3] - 0.4
				local sl = if not endL then x0 elseif f.capL and f.capL > under then gx0 else x0 - z + CUT
				local sr = if not endR then x1 elseif f.capR and f.capR > under then gx1 else x1 + z - CUT
				add({ n = course[1], x = (sl + sr) / 2, y = course[3], z = (z + 0.06) / 2, w = sr - sl, h = course[4], d = z - 0.06, c = course[2], m = "Limestone", shadow = course[1] == "Sill" })
			end
		end
	end
	if s.balconies then
		-- Balconies: a slab, a glass front and sides, a metal rail.
		local OUT = Facades.BALCONY
		for i = i0, i1 do
			local a, b = ox(i)
			for j = j0, j1 do
				if Facades.balcony(f, i, j) then
					local y = oy(j)
					local x, w = (a + b) / 2, b - a + 1.6
					add({ n = "BalconySlab", x = x, y = y - 0.35, z = P + OUT / 2 - 0.1, w = w, h = 0.5, d = OUT + 0.2, c = "#e9e6de", m = "Concrete", shadow = true })
					add({ n = "BalconyGlass", x = x, y = y + 1.4, z = P + OUT - 0.15, w = w - 0.3, h = 2.9, d = 0.12, c = "#a9c9d3", t = 0.5, r = 0.2 })
					add({ n = "BalconyRail", x = x, y = y + 2.95, z = P + OUT - 0.15, w = w, h = 0.2, d = 0.3, c = "#59636b", m = "Metal" })
					if not low then
						for _, e in { -1, 1 } do
							add({ n = "BalconySide", x = x + e * (w / 2 - 0.12), y = y + 1.45, z = P + OUT / 2 - 0.1, w = 0.14, h = 3.1, d = OUT - 0.4, c = "#59636b", m = "Metal", t = 0.35 })
						end
					end
				end
			end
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
			-- (What hangs in it fits what's left of it beside another wall.)
			local wa, wb = Facades.opening(f, i, j)
			if not wa or not wb then
				continue
			end
			local a, b = wa :: number, wb :: number
			local ow = b - a
			if k < s.blinds then
				-- Blinds part-way down.
				local down = 0.25 + 0.75 * hash(f.seed + i * 5, j * 3 + 1)
				local bh = oh * down
				-- (Never ending level with the transom's edges: they'd flicker.)
				for _, at in s.transoms do
					if math.abs(math.abs(bh - oh * at) - 0.2) < 0.03 or math.abs(math.abs(bh - oh * at) - 0.15) < 0.03 then
						bh += 0.08
					end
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
local BLOOM = { "#e0455e", "#f2b632", "#d977c8", "#f4f1ea", "#e8743b" }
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
	local office = f.style.rooms == "office" or f.style.rooms == "bronze"
	local BACK = 0.22 -- the back wall's face
	for i = i0, i1 do
		local l = -f.w / 2 + i * cu
		local a, b = l + f.style.l * cu, l + f.style.r * cu
		local ow = b - a
		for j = j0, j1 do
			if j < (f.first or 0) then
				continue
			end
			local lo = j * cv + f.style.b * cv
			local oh = (f.style.t - f.style.b) * cv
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

-- What people have put out on their window sills, in the same frame as the rooms' contents: flower
-- boxes and air-conditioners in some of the windows of the older walls (those with sills). winter: the
-- boxes hold evergreens and berries.
Facades.SILL_OUT = 5.3 -- how far out they reach
function Facades.sills(f: Face, ci: number, cj: number, winter: boolean?): { Piece }
	local out: { Piece } = {}
	if not f.style.sill or f.style.balconies then
		return out
	end
	local C, P = Facades.CHUNK, Facades.PROUD
	for i = ci * C, math.min(ci * C + C, f.nU) - 1 do
		for j = cj * C, math.min(cj * C + C, f.nV) - 1 do
			if j < (f.first or 0) then
				continue
			end
			local a, b = Facades.opening(f, i, j)
			if not a or not b or b - a < f.cu * (f.style.r - f.style.l) - 0.1 then
				continue
			end
			local lo = (j + f.style.b) * f.cv
			local h = hash(f.seed * 13 + i * 31, j * 19 + 5)
			local h2 = hash(f.seed * 7 + j * 3, i * 41 + 11)
			local function add(n: string, x: number, y: number, z: number, w: number, hh: number, d: number, c: string, m: string?, shape: string?)
				table.insert(out, { n = n, x = x, y = lo + y, z = z, w = w, h = hh, d = d, c = c, m = m, s = shape })
			end
			if h < 0.15 then
				-- An air-conditioner in one half of the sash, on a bracket.
				local x = if h2 < 0.5 then a + 1.75 else b - 1.75
				add("SillCooler", x, 1.05, P + 0.1, 2.7, 1.8, 2.3, "#c9cdc9", "Metal")
				add("SillGrille", x, 1.05, P + 1.28, 2.2, 1.3, 0.08, "#565e62", "DiamondPlate")
				add("SillBracket", x, -0.2, P + 0.7, 0.3, 0.5, 0.9, "#3c444b", "Metal")
			elseif h < 0.33 then
				-- A flower box along the sill, green with blooms standing in it.
				local w = math.min(b - a - 0.4, 6.4)
				local mid = (a + b) / 2
				add("SillBox", mid, 0.45, P + 0.72, w, 0.85, 0.95, if h2 < 0.5 then "#6d4a33" else "#3f5a4c", "WoodPlanks")
				local n = math.max(3, math.floor(w / 1.15))
				local bloom = if winter then "#b3261e" else BLOOM[1 + math.floor(h2 * 997) % #BLOOM]
				for k = 1, n do
					local x = mid - w / 2 + (k - 0.5) * w / n
					local up = 1.1 + hash(k * 5 + i, j + 3) * 0.3
					add("SillLeaves", x, up, P + 0.72, 1.1, 1.1, 1.1, LEAF[1 + k % #LEAF], "Grass", "Ball")
					add("SillBloom", x + 0.15, up + 0.42, P + 0.98, if winter then 0.32 else 0.55, if winter then 0.32 else 0.55, if winter then 0.32 else 0.55, bloom, "Fabric", "Ball")
				end
			end
		end
	end
	return out
end

return Facades
