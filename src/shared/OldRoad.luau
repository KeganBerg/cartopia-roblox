--!strict
-- What stands along the Old Meridian Road and in the Hollow Peak Tunnel (the road and the tunnel's
-- shape are shared/Landscape's: OLD_ROAD, TUNNEL): server/Landscape builds these pieces once, and
-- carves the tunnel's bore out of the mountain's Terrain.
--
--   - each portal: a stone headwall with pilasters, a dressed-stone ring round the arched opening,
--     a keystone, the tunnel's name and year, two old lanterns, the rusty gates swung open (one
--     hanging off its hinge at the east end), boulders fallen in the rock cut, icicles in winter;
--   - the tunnel: tiled walls under bare concrete, the arch's haunches and crown, ribs every RIB
--     studs, raised walkways with kerbs, sodium lamps down the crown (a couple dead), a cable tray
--     and a water main along the walls, two jet fans, SOS cabinets with extinguishers, "TO
--     HIGHVALE" / "TO RING ROAD" stencils, old crates and a drum by the east end;
--   - outside: the knocked-aside ROAD CLOSED barricades, cones and signs at both ends, leaning
--     telephone poles with sagging wires (Beams: shared/Wires), rusty guardrails where the road runs on an embankment.
--
-- Plain arithmetic (no Roblox calls), so the tests and preview tools can use it. A piece (as
-- shared/IceCave's): { n, s ("Block" | "Wedge" | "Ball" | "Cylinder": its axis along X, as
-- Roblox's), x, y, z, r (rotation, 9 numbers row by row as CFrame.new(x, y, z, r...)), w, h, d
-- (size along its X, Y, Z), c (hex), m (Enum.Material name), t (transparency)?, solid?, light? {
-- range, brightness, colour }, text?, tc? (text colour), textFace? }.
--
-- Wedges are Roblox's: full height at +Z, sloping down to nothing at -Z.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Landscape = shared("Landscape")
local PropDetail = shared("PropDetail")
local RoadLook = shared("RoadLook")

local OldRoad = {}

export type Piece = { [string]: any }
type Vec = { number }

OldRoad.NAME = "Hollow Peak Tunnel"
OldRoad.YEAR = "1931"
OldRoad.RIB = 30 -- studs between the tunnel's ribs (and its lamps, halfway between)
OldRoad.HEADWALL = 40 -- the portals' headwall, over the road
OldRoad.PIER = 34 -- how far each side of the middle the headwall reaches

local T = Landscape.TUNNEL

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

-- ---- Vectors ----------------------------------------------------------------------------------

local function v(x: number, y: number, z: number): Vec
	return { x, y, z }
end
local function add(a: Vec, b: Vec): Vec
	return { a[1] + b[1], a[2] + b[2], a[3] + b[3] }
end
local function mul(a: Vec, k: number): Vec
	return { a[1] * k, a[2] * k, a[3] * k }
end
local function cross(a: Vec, b: Vec): Vec
	return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end
local function unit(a: Vec): Vec
	local l = math.sqrt(a[1] ^ 2 + a[2] ^ 2 + a[3] ^ 2)
	return { a[1] / l, a[2] / l, a[3] / l }
end
-- Turns a about axis k (unit) by angle t.
local function turn(a: Vec, k: Vec, t: number): Vec
	local c, s = math.cos(t), math.sin(t)
	local kd = k[1] * a[1] + k[2] * a[2] + k[3] * a[3]
	local kx = cross(k, a)
	return add(add(mul(a, c), mul(kx, s)), mul(k, kd * (1 - c)))
end

local UP = v(0, 1, 0)
local A = v(T.ax, 0, T.az) -- along the tunnel
local C = v(T.cx, 0, T.cz) -- across it (to the right going along)

-- A piece with its X, Y, Z axes along X, Y (Z follows: X cross Y) at world point p.
local function piece(out: { Piece }, n: string, s: string, p: Vec, X: Vec, Y: Vec, w: number, h: number, d: number, c: string, m: string?, o: { [string]: any }?)
	local Z = cross(X, Y)
	local q: Piece = {
		n = n,
		s = s,
		x = p[1],
		y = p[2],
		z = p[3],
		r = { X[1], Y[1], Z[1], X[2], Y[2], Z[2], X[3], Y[3], Z[3] },
		w = w,
		h = h,
		d = d,
		c = c,
		m = m or "SmoothPlastic",
	}
	if o then
		for k, x in o do
			q[k] = x
		end
	end
	table.insert(out, q)
	return q
end

-- A wooden crate k x k x k, its middle at p, turned to axes X, Y: planks with corner posts and a
-- brace across two sides (shared/PropDetail).
local function crate(out: { Piece }, p: Vec, X: Vec, Y: Vec, k: number, c: string)
	piece(out, "Crate", "Block", p, X, Y, k, k, k, c, "WoodPlanks")
	local Z = cross(X, Y)
	for _, t in PropDetail.crate(k, k, k) do
		local q = { p[1] + X[1] * t.x + Y[1] * t.y + Z[1] * t.z, p[2] + X[2] * t.x + Y[2] * t.y + Z[2] * t.z, p[3] + X[3] * t.x + Y[3] * t.y + Z[3] * t.z }
		local cz, sz = math.cos(t.rz), math.sin(t.rz)
		local X2 = { X[1] * cz + Y[1] * sz, X[2] * cz + Y[2] * sz, X[3] * cz + Y[3] * sz }
		local Y2 = { Y[1] * cz - X[1] * sz, Y[2] * cz - X[2] * sz, Y[3] * cz - X[3] * sz }
		piece(out, t.n, "Block", q, X2, Y2, t.w, t.h, t.d, PropDetail.POST, "Wood")
	end
end

-- ---- The tunnel's frame -------------------------------------------------------------------------

-- The world point s along the tunnel, c across, y over its road there.
local function at(s: number, c: number, y: number): Vec
	local x, z = Landscape.tunnelPoint(s, c)
	return v(x, Landscape.tunnelTop(s) + y, z)
end
-- Its road's slope, as a unit vector along it (a long piece pitched to follow it).
local GRADE = (T.top1 - T.top0) / T.len
local ALONG = unit(v(A[1], GRADE, A[3]))
local PITCHED_UP = cross(ALONG, C) -- up, square to the slope (X = C, Y = this, Z = ALONG)

-- A long piece the tunnel's whole length (and the headwalls' thickness at each end), its cross
-- section a box c0..c1 across, y0..y1 over the road (turned about the tunnel's axis by roll).
local S0, S1 = -1.5, T.len + 1.5
local function stretch(out: { Piece }, n: string, s0: number, s1: number, c0: number, c1: number, y0: number, y1: number, col: string, m: string?, o: { [string]: any }?)
	local mid = (s0 + s1) / 2
	piece(out, n, "Block", at(mid, (c0 + c1) / 2, (y0 + y1) / 2), C, PITCHED_UP, c1 - c0, y1 - y0, s1 - s0, col, m, o)
end
local function long(out: { Piece }, n: string, c0: number, c1: number, y0: number, y1: number, col: string, m: string?, o: { [string]: any }?)
	stretch(out, n, S0, S1, c0, c1, y0, y1, col, m, o)
end
-- A slab of the arch from (c0, y0) to (c1, y1) in the cross section, thick th (outward of the
-- line), from s0 to s1 along.
local function slab(out: { Piece }, n: string, c0: number, y0: number, c1: number, y1: number, th: number, s0: number, s1: number, col: string, m: string?, o: { [string]: any }?)
	local dc, dy = c1 - c0, y1 - y0
	local len = math.sqrt(dc * dc + dy * dy)
	local X = unit(add(mul(C, dc), mul(PITCHED_UP, dy)))
	-- Outward: square to the slab's line, away from the tunnel's middle (up and out).
	local Y = cross(ALONG, X)
	if Y[2] < 0 then
		Y = mul(Y, -1)
		X = mul(X, -1)
	end
	local sm = (s0 + s1) / 2
	local mid = add(at(sm, (c0 + c1) / 2, (y0 + y1) / 2), mul(Y, th / 2))
	-- (X, Y as found, Z = X cross Y: along the tunnel either way.)
	piece(out, n, "Block", mid, X, Y, len + 0.4, th, s1 - s0, col, m, o)
end

-- ---- Colours -----------------------------------------------------------------------------------

local STONE = "#a59e90" -- the portals' masonry
local DRESSED = "#8a8479" -- the dressed stone round the openings, the pilasters
local COPING = "#9c968a"
local TILE = "#ddd5c0" -- the walls' old tiles
local TILE_BAND = "#3f6f6a" -- a green-tiled band along their top
local CONCRETE = "#a7a093"
local RIB = "#8f897e"
local WALK = "#c4bdb0"
local KERB = "#e3ded2"
local RUST = "#7a4f33"
local DARK = "#35393e"
local SODIUM = "#ffb45a"
local WOOD = "#6b5440"

-- The arch's cross section (over the road, right-hand side; the left mirrors it): the wall's
-- face at c = HALF up to WALL, the haunch in to (KNEE, CROWN), the crown across.
local KNEE = 8

-- ---- The tunnel ----------------------------------------------------------------------------------

local function tunnel(out: { Piece })
	local H = T.HALF
	-- The road: a deck of parts in the one asphalt look (shared/RoadLook), under the kerbs. No
	-- Terrain floor (server/Landscape): seen from down the tunnel, Roblox drew a Terrain floor
	-- coarsely, swollen into a grey rock plug across it.
	-- The outside road's Terrain runs on under each end of it (server/Landscape FLOOR_IN), and a
	-- low ramp at each end takes a wheel from the Terrain's top (up to a few tenths lower) onto it.
	local DECK_IN, LIP = 2, 1.5
	local cw = T.ROAD + 0.6
	stretch(out, "Deck", DECK_IN, T.len - DECK_IN, -cw, cw, -3, 0, RoadLook.HEX, RoadLook.MATERIAL, { solid = true, road = true })
	for _, e in { { DECK_IN - LIP / 2, 1 }, { T.len - DECK_IN + LIP / 2, -1 } } do
		-- (A wedge is full height at its +Z: X across, Y up the slope, so Z points in along the tunnel.)
		local X = mul(C, e[2])
		piece(out, "DeckLip", "Wedge", at(e[1], 0, -0.25), X, PITCHED_UP, cw * 2, 0.5, LIP, RoadLook.HEX, RoadLook.MATERIAL, { solid = true, road = true })
	end
	for _, side in { -1, 1 } do
		-- The walkway (its top a stud over the road) with a pale kerb along its edge.
		local function cs(a: number, b: number): (number, number)
			return math.min(a * side, b * side), math.max(a * side, b * side)
		end
		local a0, a1 = cs(T.ROAD + 0.5, H + 0.2)
		long(out, "Walkway", a0, a1, -1.4, 1.0, WALK, "Concrete", { solid = true })
		a0, a1 = cs(T.ROAD, T.ROAD + 0.5)
		long(out, "Kerb", a0, a1, -1.4, 1.1, KERB, "Concrete", { solid = true })
		-- The wall: old cream tiles to head height, a green tiled band, bare concrete over it.
		a0, a1 = cs(H, H + 1.5)
		long(out, "WallTiles", a0, a1, 0.9, 8, TILE, "Marble", { solid = true })
		long(out, "WallBand", a0, a1, 8, 9, TILE_BAND, "Marble", { solid = true })
		long(out, "Wall", a0, a1, 9, T.WALL + 0.3, CONCRETE, "Concrete", { solid = true })
		-- The haunch: from the wall's top in and up to the crown.
		slab(out, "Haunch", side * H, T.WALL, side * KNEE, T.CROWN, 1.5, S0, S1, CONCRETE, "Concrete", { solid = true })
	end
	long(out, "Crown", -KNEE - 0.3, KNEE + 0.3, T.CROWN, T.CROWN + 1.5, CONCRETE, "Concrete", { solid = true })

	-- Ribs: rings a little proud of the lining, standing on the walkways.
	local s = OldRoad.RIB / 2
	local k = 0
	while s < T.len - 8 do
		k += 1
		for _, side in { -1, 1 } do
			local p = at(s, side * (H - 0.35), (1.0 + T.WALL) / 2)
			piece(out, "Rib", "Block", p, C, UP, 0.7, T.WALL - 1.0, 1.8, RIB, "Concrete")
			-- (Along the haunch, 0.5 in from its face.)
			local dc, dy = (KNEE - H) * side, T.CROWN - T.WALL
			local len = math.sqrt(dc * dc + dy * dy)
			local X = unit(add(mul(C, dc), mul(UP, dy)))
			local Y = cross(A, X)
			if Y[2] < 0 then
				Y, X = mul(Y, -1), mul(X, -1)
			end
			local mid = add(at(s, side * (H + KNEE) / 2, (T.WALL + T.CROWN) / 2), mul(Y, -0.35))
			piece(out, "Rib", "Block", mid, X, Y, len, 0.7, 1.8, RIB, "Concrete")
		end
		piece(out, "Rib", "Block", at(s, 0, T.CROWN - 0.35), C, UP, KNEE * 2 + 0.6, 0.7, 1.8, RIB, "Concrete")
		-- A sodium lamp hung from the crown halfway to the next rib; every other one has a light,
		-- and two have died.
		local ls = s + OldRoad.RIB / 2
		if ls < T.len - 6 then
			local dead = k == 4 or k == 13
			piece(out, "LampHousing", "Block", at(ls, 0, T.CROWN - 0.45), C, UP, 1.4, 0.6, 3.4, DARK, "Metal")
			piece(out, "LampLens", "Block", at(ls, 0, T.CROWN - 0.85), C, UP, 1.1, 0.2, 3.0, if dead then "#6b6256" else SODIUM, if dead then "Glass" else "Neon", {
				light = if not dead and k % 2 == 1 then { range = 30, brightness = 1.2, colour = "#ffb15c" } else nil,
			})
		end
		s += OldRoad.RIB
	end

	-- Along the walls: a cable tray on the right, a water main on the left (in long runs).
	long(out, "CableTray", H - 0.9, H - 0.1, T.WALL - 2.2, T.WALL - 1.8, DARK, "Metal")
	long(out, "Cables", H - 0.8, H - 0.2, T.WALL - 1.8, T.WALL - 1.5, "#22252a", "SmoothPlastic")
	do
		local mid = (S0 + S1) / 2
		-- (A cylinder's axis is its X: along the tunnel.)
		local X = ALONG
		local Y = cross(C, X)
		if Y[2] < 0 then
			Y = mul(Y, -1)
		end
		piece(out, "WaterMain", "Cylinder", at(mid, -(H - 0.9), T.WALL - 3.5), X, Y, S1 - S0, 1.2, 1.2, "#5d6b74", "Metal")
	end

	-- SOS cabinets (with an extinguisher beside) a third and two thirds along, on the right wall.
	for i, f in { 1 / 3, 2 / 3 } do
		local cs = T.len * f
		local side = if i == 1 then 1 else -1
		-- (Its face toward the road: the box's -X face on the right wall, +X on the left.)
		local X = mul(C, side)
		local box = at(cs, side * (H - 0.45), 3.6)
		piece(out, "SosCabinet", "Block", box, X, UP, 0.9, 3.2, 2.4, "#e8792b", "SmoothPlastic")
		-- Its door (a lighter panel proud of the face, the SOS on it), the handle, and a steel hood
		-- over the top.
		local function onFace(o: number, up: number, along: number): Vec
			local Z = cross(X, UP)
			return { box[1] - X[1] * o + Z[1] * along, box[2] + up - X[2] * o + Z[2] * along, box[3] - X[3] * o + Z[3] * along }
		end
		piece(out, "SosDoor", "Block", onFace(0.49, -0.1, 0), X, UP, 0.08, 2.8, 2.0, "#f2914a", "SmoothPlastic", {
			text = "SOS",
			textFace = "Left",
			tc = "#ffffff",
		})
		piece(out, "SosHandle", "Block", onFace(0.57, -0.1, 0.75), X, UP, 0.12, 0.5, 0.14, DARK, "Metal")
		piece(out, "SosHood", "Block", onFace(0.1, 1.67, 0), X, UP, 1.1, 0.14, 2.7, "#9aa1a8", "Metal")
		piece(out, "SosLight", "Block", at(cs, side * (H - 0.35), 5.6), X, UP, 0.5, 0.5, 0.9, "#ffcf6b", "Neon")
		piece(out, "Extinguisher", "Cylinder", at(cs + 2.2, side * (H - 0.6), 2.15), UP, mul(X, -1), 2.3, 0.8, 0.8, "#c62828", "SmoothPlastic")
		piece(out, "ExtinguisherTop", "Block", at(cs + 2.2, side * (H - 0.6), 3.45), X, UP, 0.4, 0.4, 0.4, DARK, "Metal")
	end
	-- Stencilled signs on the walls for each way through.
	for _, side in { 1, -1 } do
		local cs = if side > 0 then T.len * 0.5 - 30 else T.len * 0.5 + 30
		-- (Midway between two ribs, under the water main and the cable tray.)
		cs = math.floor(cs / OldRoad.RIB + 0.5) * OldRoad.RIB
		piece(out, "Stencil", "Block", at(cs, side * (H - 0.08), 7.6), mul(C, side), UP, 0.15, 1.9, 14, "#e9e3d3", "SmoothPlastic", {
			text = if side > 0 then "TO HIGHVALE" else "TO RING ROAD",
			-- (Read from the road: the right wall's -X face going along, the left wall's toward the
			-- other way's drivers.)
			textFace = "Left",
			tc = "#3d3a35",
		})
	end
	-- Two jet fans hung from the crown.
	for _, f in { 0.38, 0.62 } do
		local cs = T.len * f
		local X = ALONG
		local Y = cross(C, X)
		if Y[2] < 0 then
			Y = mul(Y, -1)
		end
		for _, off in { -3.6, 3.6 } do
			piece(out, "Fan", "Cylinder", at(cs, off, T.CROWN - 2.6), X, Y, 7, 3.4, 3.4, "#9aa1a8", "Metal")
			for _, e in { -3.4, 3.4 } do
				piece(out, "FanRing", "Cylinder", at(cs + e, off, T.CROWN - 2.6), X, Y, 0.5, 3.7, 3.7, "#5c636b", "Metal")
			end
			piece(out, "FanHanger", "Block", at(cs, off, T.CROWN - 0.6), C, UP, 0.3, 1.3, 3, DARK, "Metal")
		end
	end
	-- Old crates and an oil drum left on the left walkway near the east end.
	do
		local cs = T.len - 34
		local c = -(H - 1.6)
		crate(out, at(cs, c, 2.25), C, UP, 2.5, "#9b7a4e")
		crate(out, at(cs - 2.9, c, 2.0), turn(C, UP, 0.25), UP, 2.0, "#8a6a42")
		crate(out, at(cs - 0.3, c, 4.4), turn(C, UP, -0.15), UP, 1.8, "#a5855a")
		piece(out, "Drum", "Cylinder", at(cs + 3.0, c + 0.2, 2.6), UP, C, 3.2, 2.1, 2.1, "#2f5d8a", "CorrodedMetal")
	end
end

-- ---- The portals ---------------------------------------------------------------------------------

-- One portal: east = false the west one (s = 0, its outside toward -s), true the east one.
local function portal(out: { Piece }, east: boolean, season: string?)
	local sP = if east then T.len else 0
	local o = if east then 1 else -1 -- outward along s
	-- In the portal's own frame: X across (right as you face the portal from outside), Y up,
	-- Z out of the mountain toward you. Facing it from outside you look along -o * A.
	local OUT = mul(A, o)
	local RIGHT = cross(UP, OUT) -- (X cross Y = Z: RIGHT x UP = OUT)
	local top = Landscape.tunnelTop(sP)
	local x0, z0 = Landscape.tunnelPoint(sP, 0)
	local base = v(x0, top, z0)
	-- A point a across (right of the middle, facing it), y up, f out from the face.
	local function p(a: number, y: number, f: number): Vec
		return add(add(base, mul(RIGHT, a)), add(mul(UP, y), mul(OUT, f)))
	end
	local function box(n: string, a0: number, a1: number, y0: number, y1: number, f0: number, f1: number, col: string, m: string?, op: { [string]: any }?)
		return piece(out, n, "Block", p((a0 + a1) / 2, (y0 + y1) / 2, (f0 + f1) / 2), RIGHT, UP, a1 - a0, y1 - y0, f1 - f0, col, m, op)
	end
	local HW, P, H = OldRoad.HEADWALL, OldRoad.PIER, T.HALF
	-- (The headwall reaches BACK into the mountain, past where the land stops being cut down to
	-- the road (Landscape.PORTAL_IN), so no rock shows through or in front of it.)
	local BACK = 6
	local solid = { solid = true }
	-- The headwall: piers either side of the opening, the lintel over it (1.5 proud of the face,
	-- 1.5 into the mountain).
	box("Headwall", -P, -H - 1.5, -1, HW, -BACK, 1.5, STONE, "Cobblestone", solid)
	box("Headwall", H + 1.5, P, -1, HW, -BACK, 1.5, STONE, "Cobblestone", solid)
	box("Headwall", -H - 1.5, H + 1.5, T.CROWN + 1.5, HW, -BACK, 1.5, STONE, "Cobblestone", solid)
	-- The arch's corners filled (the opening is the lining's shape): wedges, full height at the
	-- wall (Z toward the wall), down to nothing at the crown.
	for _, side in { -1, 1 } do
		local Y = mul(UP, -1)
		local Z = mul(RIGHT, side)
		local X = cross(Y, Z)
		piece(out, "Headwall", "Wedge", p(side * (KNEE + H + 1.5) / 2, (T.WALL + T.CROWN + 1.5) / 2, (1.5 - BACK) / 2), X, Y, 1.5 + BACK, T.CROWN + 1.5 - T.WALL, H + 1.5 - KNEE, STONE, "Cobblestone", solid)
	end
	-- The dressed-stone ring round the opening, a stud proud of the headwall: jambs, the haunches'
	-- voussoirs, the crown and its keystone.
	for _, side in { -1, 1 } do
		box("Voussoir", if side > 0 then H else -H - 2, if side > 0 then H + 2 else -H, -1, T.WALL + 0.5, 1.5, 2.5, DRESSED, "Concrete")
		-- Along the haunch, outside the opening's edge.
		local dc, dy = (KNEE - H) * side, T.CROWN - T.WALL
		local len = math.sqrt(dc * dc + dy * dy)
		local X = unit(add(mul(RIGHT, dc), mul(UP, dy)))
		local Y = cross(OUT, X)
		if Y[2] < 0 then
			Y, X = mul(Y, -1), mul(X, -1)
		end
		local mid = add(p(side * (H + KNEE) / 2, (T.WALL + T.CROWN) / 2, 2.0), mul(Y, 1.0))
		piece(out, "Voussoir", "Block", mid, X, Y, len + 1.2, 2, 1, DRESSED, "Concrete")
	end
	box("Voussoir", -KNEE - 0.6, KNEE + 0.6, T.CROWN, T.CROWN + 2, 1.5, 2.5, DRESSED, "Concrete")
	box("Keystone", -1.6, 1.6, T.CROWN - 0.3, T.CROWN + 3.6, 1.5, 3.0, "#7d776c", "Concrete")
	-- Pilasters at the piers' edges, proud of the face, and a stepped plinth along the foot.
	for _, a in { -P + 0.5, -H - 6, H + 2, P - 4.5 } do
		box("Pilaster", a, a + 4, -1, HW, 1.5, 2.5, DRESSED, "Concrete")
		box("PilasterCap", a - 0.4, a + 4.4, HW - 2.4, HW - 1.2, 1.5, 3.0, COPING, "Concrete")
	end
	for _, side in { -1, 1 } do
		box("Plinth", if side > 0 then H + 1.8 else -P - 0.3, if side > 0 then P + 0.3 else -H - 1.8, -1, 1.6, 1.5, 3.2, DRESSED, "Concrete")
	end
	-- The coping along the top, and in winter snow on it.
	box("Coping", -P - 1.2, P + 1.2, HW, HW + 1.6, -BACK, 3.2, COPING, "Concrete")
	if season == "winter" then
		box("Snow", -P - 1.0, P + 1.0, HW + 1.6, HW + 2.4, -BACK + 0.2, 3.0, "#f4f7fa", "Snow")
	end
	-- The name panel and the year, over the opening.
	box("NamePanel", -13, 13, T.CROWN + 5.2, T.CROWN + 10.6, 1.5, 2.1, "#d3ccbb", "Concrete", {
		text = string.upper(OldRoad.NAME),
		textFace = "Back",
		tc = "#3d3a35",
	})
	box("YearPanel", -4.2, 4.2, T.CROWN + 12.2, T.CROWN + 15.4, 1.5, 2.1, "#d3ccbb", "Concrete", {
		text = OldRoad.YEAR,
		textFace = "Back",
		tc = "#3d3a35",
	})
	-- Two old lanterns on brackets either side of the opening.
	for _, side in { -1, 1 } do
		local a = side * (H + 8.5)
		box("LanternBracket", a - 0.25, a + 0.25, T.WALL + 2.6, T.WALL + 3.0, 1.5, 3.6, DARK, "Metal")
		box("Lantern", a - 0.8, a + 0.8, T.WALL + 0.5, T.WALL + 0.9, 3.0, 4.6, DARK, "Metal")
		for _, ca in { -0.7, 0.7 } do
			for _, cf in { 3.1, 4.5 } do
				box("LanternFrame", a + ca - 0.1, a + ca + 0.1, T.WALL + 0.9, T.WALL + 2.8, cf - 0.1, cf + 0.1, DARK, "Metal")
			end
		end
		box("LanternGlass", a - 0.6, a + 0.6, T.WALL + 0.9, T.WALL + 2.8, 3.2, 4.4, "#ffd08a", "Neon", {
			light = { range = 22, brightness = 0.9, colour = "#ffc27a" },
		})
		box("LanternCap", a - 1.0, a + 1.0, T.WALL + 2.8, T.WALL + 3.3, 2.8, 4.8, DARK, "Metal")
	end
	-- Moss and water stains down the masonry (thin, a hair proud).
	for i = 1, 5 do
		local a = (hash(i, if east then 2 else 1) - 0.5) * 2 * (P - 2)
		if math.abs(a) < H + 3 then
			a = (H + 3 + (P - H - 6) * hash(i, 7)) * (if a < 0 then -1 else 1)
		end
		local len = 8 + 14 * hash(i, 9)
		box("Stain", a - 0.7, a + 0.7, HW - len, HW - 0.5, 1.5, 1.56, "#5e6b4a", "SmoothPlastic", { t = 0.45 })
	end
	-- The gates: two rusty iron leaves swung right open against the rock either side (the east
	-- portal's right one hangs off its top hinge).
	for _, side in { -1, 1 } do
		local hang = east and side > 0
		-- A leaf: hinge at the opening's edge (a = side * H), swung 90 degrees out to lie along
		-- the road edge at a = side * (H + 0.8), running out from the face.
		local LEN, HT, SAG = 14, 9, 0.16
		local X = OUT -- along the leaf
		local Y = UP
		local lift = 0.6
		if hang then
			-- Sagged: its far end dropped onto the ground.
			X = turn(X, RIGHT, SAG)
			Y = turn(Y, RIGHT, SAG)
			lift += LEN * math.sin(SAG)
		end
		local hinge = p(side * (H + 2.3), lift, 3.4)
		local function g(n: string, u: number, y: number, w: number, h: number)
			local q = add(add(hinge, mul(X, u)), mul(Y, y))
			piece(out, n, "Block", q, X, Y, w, h, 0.25, RUST, "CorrodedMetal", { solid = n == "GateFrame" })
		end
		-- Its hinge straps back into the plinth (the sagged one's bottom one has sheared off).
		for _, y in if hang then { HT - 1.2 } else { 1.2, HT - 1.2 } do
			g("GateHinge", 0.3, y, 1.6, 0.45)
		end
		g("GateFrame", LEN / 2, 0.2, LEN, 0.4)
		g("GateFrame", LEN / 2, HT - 0.2, LEN, 0.4)
		g("GateFrame", LEN / 2, HT / 2 + 0.6, LEN, 0.3)
		g("GateFrame", 0.2, HT / 2, 0.4, HT)
		g("GateFrame", LEN - 0.2, HT / 2, 0.4, HT)
		local u = 1.4
		while u < LEN - 0.8 do
			g("GateBar", u, HT / 2, 0.18, HT - 0.4)
			u += 1.3
		end
		-- Spikes along the top.
		u = 0.7
		while u < LEN do
			local q = add(add(hinge, mul(X, u)), mul(Y, HT + 0.35))
			piece(out, "GateSpike", "Wedge", q, cross(Y, X), Y, 0.5, 0.7, 0.25, RUST, "CorrodedMetal")
			u += 1.3
		end
	end
	-- Boulders fallen into the rock cut, on the gravel either side.
	for i = 1, 6 do
		local side = if i % 2 == 0 then 1 else -1
		local f = 8 + 50 * hash(i, if east then 31 else 30)
		local a = side * (Landscape.OLD_HALF + 6 + 5 * hash(i, 32))
		local sz = 2.6 + 3.2 * hash(i, 33)
		local sx, sz2 = Landscape.tunnelPoint(sP + o * f, a)
		-- (The ground there: the boulder sits half sunk.)
		local g = Landscape.sample(sx, sz2).h
		piece(out, "Boulder", "Ball", v(sx, g + sz * 0.25, sz2), RIGHT, UP, sz * 1.2, sz * 0.9, sz, "#77736d", "Slate", { solid = true })
	end
	-- Icicles along the lintel in winter.
	if season == "winter" then
		-- (Under the ring's flat crown, KNEE either side of the middle, each hung from its stones.)
		for i = 0, 9 do
			local a = -KNEE + 0.4 + i * 1.6 + hash(i, 40) * 0.5
			local len = 1.2 + 2.6 * hash(i, if east then 42 else 41)
			local q = p(a, T.CROWN + 0.2 - len / 2, 2.0)
			piece(out, "Icicle", "Cylinder", q, mul(UP, -1), RIGHT, len, 0.35, 0.35, "#d8eef8", "Glass", { t = 0.25 })
		end
	end
end

-- ---- Out along the road ------------------------------------------------------------------------

-- Where the road is: its points, and the point s studs along it with its way ({ x, z, top, dx,
-- dz }).
local function roadAt(s: number): { number }
	local pts = Landscape.OLD_ROAD
	local acc = 0
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		local l = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		if acc + l >= s or i == #pts then
			local f = math.clamp((s - acc) / math.max(l, 1e-6), 0, 1)
			return { a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f, (b[1] - a[1]) / l, (b[2] - a[2]) / l }
		end
		acc += l
	end
	return { pts[1][1], pts[1][2], pts[1][3], 0, -1 }
end
function OldRoad.length(): number
	local pts = Landscape.OLD_ROAD
	local acc = 0
	for i = 2, #pts do
		acc += math.sqrt((pts[i][1] - pts[i - 1][1]) ^ 2 + (pts[i][2] - pts[i - 1][2]) ^ 2)
	end
	return acc
end
OldRoad.roadAt = roadAt

-- How far along the road the tunnel's portals are.
local function portalsAlong(): (number, number)
	local pts = Landscape.OLD_ROAD
	local acc, w, e = 0, 0, 0
	for i = 1, #pts do
		if i > 1 then
			acc += math.sqrt((pts[i][1] - pts[i - 1][1]) ^ 2 + (pts[i][2] - pts[i - 1][2]) ^ 2)
		end
		if math.abs(pts[i][1] - T.x0) < 0.01 and math.abs(pts[i][2] - T.z0) < 0.01 then
			w = acc
		end
		if math.abs(pts[i][1] - T.x1) < 0.01 and math.abs(pts[i][2] - T.z1) < 0.01 then
			e = acc
		end
	end
	return w, e
end
OldRoad.portalsAlong = portalsAlong

-- A point beside the road at s along it, off its middle by side (right +, going along) and its
-- ground: x, y, z and the road's way there.
local function beside(s: number, off: number): (number, number, number, number, number)
	local r = roadAt(s)
	local dx, dz = r[4], r[5]
	-- Right of (dx, dz), seen from above with z down: (-dz, dx).
	local x, z = r[1] - dz * off, r[2] + dx * off
	return x, Landscape.sample(x, z).h, z, dx, dz
end

-- A road-works barricade: an A-frame trestle with a striped board, standing or knocked flat.
local function barricade(out: { Piece }, x: number, y: number, z: number, yaw: number, down: boolean)
	local X = v(math.cos(yaw), 0, -math.sin(yaw))
	local Y = UP
	if down then
		-- On its back, the board up off the ground on its legs' ends.
		Y = turn(UP, X, math.pi / 2 - 0.12)
	end
	local Z = cross(X, Y)
	local function q(n: string, a: number, b: number, c: number, w: number, h: number, d: number, col: string, m: string?)
		piece(out, n, "Block", add(v(x, y, z), add(add(mul(X, a), mul(Y, b)), mul(Z, c))), X, Y, w, h, d, col, m)
	end
	-- The board: orange and white stripes, 8 long.
	for i = 0, 7 do
		q("BarrierStripe", -3.5 + i, 3.1, 0, 1.0, 0.9, 0.2, if i % 2 == 0 then "#e8792b" else "#f2efe8", "SmoothPlastic")
	end
	q("BarrierBoard", 0, 1.7, 0, 7.6, 0.5, 0.46, "#f2efe8", "WoodPlanks")
	for _, a in { -3.3, 3.3 } do
		for _, c in { -0.7, 0.7 } do
			local leg = add(v(x, y, z), add(add(mul(X, a), mul(Y, 1.75)), mul(Z, c * 0.6)))
			local LY = unit(add(Y, mul(Z, -c * 0.32)))
			piece(out, "BarrierLeg", "Block", leg, X, LY, 0.3, 3.6, 0.3, "#d8d2c4", "WoodPlanks")
		end
	end
end

-- A ROAD CLOSED sign on two posts, leaning back a little.
local function closedSign(out: { Piece }, x: number, y: number, z: number, yaw: number, lean: number)
	local X = v(math.cos(yaw), 0, -math.sin(yaw))
	local Y = turn(UP, X, lean)
	local Z = cross(X, Y)
	local base = v(x, y, z)
	piece(out, "ClosedSign", "Block", add(base, mul(Y, 4.2)), X, Y, 7.2, 3.2, 0.2, "#e8792b", "SmoothPlastic", {
		text = "ROAD CLOSED",
		textFace = "Front",
		tc = "#1b1b1b",
	})
	for _, a in { -2.6, 2.6 } do
		piece(out, "SignPost", "Block", add(base, add(mul(X, a), add(mul(Y, 2.4), mul(Z, 0.2)))), X, Y, 0.35, 4.8, 0.35, "#6d6a64", "CorrodedMetal")
	end
end

-- A traffic cone, standing or knocked on its side (its tip toward yaw).
local function cone(out: { Piece }, x: number, y: number, z: number, down: boolean, yaw: number)
	local flat = v(math.cos(yaw), 0, -math.sin(yaw))
	local axis = if down then flat else UP -- from its foot to its tip
	local P = if down then UP else flat -- square to it
	local foot = if down then v(x, y + 0.75, z) else v(x, y, z)
	piece(out, "ConeBase", "Block", add(foot, mul(axis, 0.1)), P, axis, 1.6, 0.2, 1.6, "#e8792b", "SmoothPlastic")
	for _, seg in ({ { 0.5, 1.1, "#e8792b" }, { 1.05, 0.85, "#f2efe8" }, { 1.6, 0.62, "#e8792b" }, { 2.1, 0.38, "#e8792b" } } :: { any }) do
		piece(out, "Cone", "Cylinder", add(foot, mul(axis, seg[1])), axis, P, 0.56, seg[2], seg[2], seg[3], "SmoothPlastic")
	end
end

-- A wooden telephone pole with a crossarm and three insulators; returns the insulators' tips.
local function pole(out: { Piece }, x: number, y: number, z: number, dx: number, dz: number, lean: number): { Vec }
	local D = v(dx, 0, dz)
	local ACROSS = unit(turn(v(-dz, 0, dx), D, lean)) -- the arm runs across the road
	local AX = unit(turn(UP, D, lean)) -- leaning a little across the road
	local H = 26
	piece(out, "Pole", "Cylinder", add(v(x, y - 1, z), mul(AX, H / 2)), AX, ACROSS, H, 1.1, 1.1, WOOD, "Wood", { solid = true })
	local armAt = add(v(x, y - 1, z), mul(AX, H - 2.2))
	piece(out, "Crossarm", "Block", armAt, ACROSS, AX, 7.4, 0.55, 0.55, "#5a4636", "Wood")
	local tips = {}
	for _, a in { -3.1, 0.0, 3.1 } do
		-- (The middle one stands on the pole's top, the others on the arm.)
		local base = if a == 0 then add(v(x, y - 1, z), mul(AX, H)) else add(armAt, add(mul(ACROSS, a), mul(AX, 0.35)))
		piece(out, "Insulator", "Cylinder", add(base, mul(AX, 0.35)), AX, ACROSS, 0.7, 0.42, 0.42, "#6fae8f", "Glass", { t = 0.1 })
		table.insert(tips, add(base, mul(AX, 0.75)))
	end
	return tips
end

-- A wire from a to b, sagging in the middle: an invisible anchor at a carrying the wire's far end
-- (shared/Wires draws it as one smooth Beam; straight part bits read as a jagged chain).
local function wire(out: { Piece }, a: Vec, b: Vec, sag: number)
	piece(out, "Wire", "Block", a, v(1, 0, 0), UP, 0.2, 0.2, 0.2, "#24282b", "SmoothPlastic", {
		t = 1,
		wire = { x = b[1], y = b[2], z = b[3], sag = sag },
	})
end

local function outside(out: { Piece }, _season: string?)
	local total = OldRoad.length()
	local sW, sE = portalsAlong()
	-- ---- The ring road's end: knocked-aside barricades, a leaning sign, cones ----
	do
		local s = 34
		local r = roadAt(s)
		-- (A piece turned yaw has X = (cos yaw, 0, -sin yaw): this yaw puts X across the road.)
		local across = math.atan2(-r[4], -r[5])
		-- (Dragged off the asphalt onto the verges: the way through is open.)
		local x, y, z = beside(s, 14.5)
		barricade(out, x, y, z, across + 0.35, false)
		x, y, z = beside(s + 6, -14)
		barricade(out, x, y + 0.3, z, across - 0.5, true)
		x, y, z = beside(s - 6, 17.5)
		-- (Its face toward the ring road: a piece faces -Z, so turned half round.)
		closedSign(out, x, y, z, across + math.pi + 0.6, -0.16)
		for i, c in ({ { s + 2, 11.5, false }, { s + 9, -12, true }, { s - 3, -11.8, false }, { s + 14, 12.5, true } } :: { any }) do
			x, y, z = beside(c[1], c[2])
			cone(out, x, y, z, c[3], across + i)
		end
	end
	-- ---- The Farm Loop's end: the same, knocked aside the other way ----
	do
		local s = total - 46
		local r = roadAt(s)
		local across = math.atan2(-r[4], -r[5])
		local x, y, z = beside(s, -14.5)
		barricade(out, x, y, z, across - 0.3, false)
		x, y, z = beside(s - 7, 14)
		barricade(out, x, y + 0.3, z, across + 0.6, true)
		x, y, z = beside(s + 3, -17.5)
		closedSign(out, x, y, z, across - 0.5, -0.2)
		for i, c in ({ { s - 2, -11.6, false }, { s - 10, 12, true }, { s + 5, 11.8, false } } :: { any }) do
			x, y, z = beside(c[1], c[2])
			cone(out, x, y, z, c[3], across + i * 1.3)
		end
	end
	-- ---- Telephone poles on the right, with sagging wires ----
	local function poles(from: number, to: number, salt: number)
		local last: { Vec }? = nil
		local s = from
		local k = 0
		while s <= to do
			k += 1
			local x, y, z, dx, dz = beside(s, 19)
			-- (Clear of the Country Loop where the road crosses it.)
			local d = Landscape.road(x, z)
			if d < 17 then
				last = nil
			else
				local lean = (hash(k, salt) - 0.5) * 0.14
				local tips = pole(out, x, y, z, dx, dz, lean)
				if last then
					for i = 1, 3 do
						wire(out, last[i], tips[i], 1.8 + hash(k, salt + i) * 1.2)
					end
				end
				last = tips
			end
			s += 72
		end
	end
	poles(60, sW - 70, 50)
	poles(sE + 70, total - 70, 60)
	-- ---- Rusty guardrails where the road runs on an embankment ----
	local s = sE + 8
	while s < total - 30 do
		for _, side in { -1, 1 } do
			local x, y, z, dx, dz = beside(s, side * 13.5)
			local fx, _, fz = beside(s, side * 60)
			local drop = y - Landscape.sample(fx, fz).h
			if drop > 8 then
				local x2, y2, z2 = beside(s + 10, side * 13.5)
				local d = v(x2 - x, y2 - y, z2 - z)
				local len = math.sqrt(d[1] ^ 2 + d[2] ^ 2 + d[3] ^ 2)
				local Z = unit(d)
				local X = unit(cross(UP, Z))
				local Y = cross(Z, X)
				piece(out, "Guardrail", "Block", v((x + x2) / 2, (y + y2) / 2 + 2.3, (z + z2) / 2), X, Y, 0.3, 1.1, len + 0.2, "#8a6a4f", "CorrodedMetal", { solid = true })
				piece(out, "GuardPost", "Block", v(x - dz * side * 0.35, y + 1.2, z + dx * side * 0.35), X, UP, 0.5, 2.8, 0.5, "#6b5a4a", "CorrodedMetal", { solid = true })
			end
		end
		s += 10
	end
end

-- The size (across, up) of a lettered piece's face that carries its words.
function OldRoad.face(p: Piece): (number, number)
	if p.textFace == "Left" or p.textFace == "Right" then
		return p.d, p.h
	end
	return p.w, p.h
end

-- ---- All of it -----------------------------------------------------------------------------------

local cache: { [string]: { Piece } } = {}
function OldRoad.pieces(season: string?): { Piece }
	local key = season or "-"
	if cache[key] then
		return cache[key]
	end
	local out: { Piece } = {}
	tunnel(out)
	portal(out, false, season)
	portal(out, true, season)
	outside(out, season)
	cache[key] = out
	return out
end

-- Where the Warp menu's secret row puts you (shared/Places.secretSpot): in your car on the road
-- RUN studs short of the west portal, facing it.
function OldRoad.spot(): { [string]: number }
	local sW = portalsAlong()
	local r = roadAt(sW - 70)
	return { x = r[1], y = r[3], z = r[2], dx = r[4], dz = r[5] }
end

return OldRoad
