--!strict
-- The suburb street round Velora and the gate streets out to it (shared/MetroEdge), laid as parts:
-- asphalt, a kerb, and a sidewalk each side, all the way round the city with rounded corners.
--
-- They used to be painted on the Terrain, whose voxels are 4 studs across and lie square to the
-- world while the city stands at 45 degrees to it: every edge of every road and sidewalk came out as
-- a ragged zigzag. Parts keep a straight edge. The ground under them is pressed down a little
-- (MetroEdge.bed, used by server/Landscape), so it never shows through.
--
--   SuburbStreets.fixed(Edge, season)  the solid pieces, world space, in shared/Metro.fixed's shape
--   SuburbStreets.paint(Edge)          the painted lines and crossings, as client/Farmland spots
--
-- Edge is shared/MetroEdge itself (it requires this module, so it's handed in). Plain arithmetic,
-- for the tests and the preview tools too.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Metro = shared("Metro")
local RoadLook = shared("RoadLook")

local SuburbStreets = {}

type Piece = { [string]: any }

SuburbStreets.CURB = 0.4 -- the sidewalk's top over the asphalt (the city's: shared/Metro)
SuburbStreets.KERB = 1.2 -- the kerb stone's width
local CURB, KERB = SuburbStreets.CURB, SuburbStreets.KERB
local THICK = 2
local ARC = 12 -- pieces round each corner
local RAMP = 8 -- the sidewalks come down to the ground over this much where the parts end
local LONGEST = 1024

-- { colour, winter colour, material }
local STONE = { "#bdbab4", "#c6c8c9", "Concrete" }
local SLAB = { "#cfcac0", "#d9dbdb", "Pavement" }

-- The street's four straight sides, each from corner to corner: { u or v runs along it?, the
-- street's middle line, out from the city (-1 or 1), from, to }.
local function sides(Edge: any): { { any } }
	local B, S = Edge.BOX, Edge.STREET
	return {
		{ true, B.v0 - S, -1, B.u0, B.u1 },
		{ true, B.v1 + S, 1, B.u0, B.u1 },
		{ false, B.u0 - S, -1, B.v0, B.v1 },
		{ false, B.u1 + S, 1, B.v0, B.v1 },
	}
end
SuburbStreets.sides = sides

-- The gate streets that meet a side, by how far along it each one is.
local function gatesOn(Edge: any, sd: { any }): { number }
	local out = {}
	for _, g in Edge.GATES do
		if g.alongU == sd[1] and g.out == sd[3] then
			table.insert(out, g.at)
		end
	end
	table.sort(out)
	return out
end
SuburbStreets.gatesOn = gatesOn

function SuburbStreets.fixed(Edge: any, season: string?): { Piece }
	local out: { Piece } = {}
	local winter = season == "winter"
	local Y, S, HALF, WALK = Edge.Y, Edge.STREET, Edge.STREET_HALF, Edge.WALK
	local function look(t: { string }): (string, string)
		return if winter then t[2] else t[1], t[3]
	end
	local stone, stoneM = look(STONE)
	local slab, slabM = look(SLAB)
	-- A block from (ua, va) to (ub, vb), `wide` across, its top at ya at the start and yb at the end.
	local function run(n: string, ua: number, va: number, ub: number, vb: number, wide: number, ya: number, yb: number, c: string, m: string, road: boolean?)
		local du, dv = ub - ua, vb - va
		local flat = math.sqrt(du * du + dv * dv)
		if flat < 0.05 then
			return
		end
		local count = math.ceil(flat / LONGEST)
		local rx = -math.atan2(yb - ya, flat)
		for k = 0, count - 1 do
			local f = (k + 0.5) / count
			local x, z = Metro.toWorld(ua + du * f, va + dv * f)
			table.insert(out, {
				n = n,
				s = "Block",
				x = x,
				y = ya + (yb - ya) * f - THICK / 2,
				z = z,
				w = wide,
				h = THICK,
				d = flat / count / math.cos(rx),
				ry = math.atan2(du, dv) + Metro.YAW,
				rx = rx,
				c = c,
				m = m,
				solid = true,
				road = road,
			})
		end
	end
	for _, sd in sides(Edge) do
		local alongU, line, o, from, to = sd[1], sd[2], sd[3], sd[4], sd[5]
		-- a along the side, r out from the city's ground.
		local base = line - o * S
		local function band(n: string, a0: number, a1: number, r0: number, r1: number, ya: number, yb: number, c: string, m: string, road: boolean?)
			local mid = base + o * (r0 + r1) / 2
			if alongU then
				run(n, a0, mid, a1, mid, r1 - r0, ya, yb, c, m, road)
			else
				run(n, mid, a0, mid, a1, r1 - r0, ya, yb, c, m, road)
			end
		end
		-- In front it's broken for the roadside stop, whose ground is its own parts (MetroEdge.ground).
		local stretches = { { from, to, false, false } }
		if alongU and o < 0 then
			stretches = { { from, -Edge.SOLID_U, false, true }, { Edge.SOLID_U, to, true, false } }
		end
		local gates = gatesOn(Edge, sd)
		-- A raised band (kerb or sidewalk) from a0 to a1, ramped down at the open ends, cut `half` each
		-- side of every gate street.
		local function raised(n: string, st: { any }, r0: number, r1: number, c: string, m: string, half: number?)
			local at = st[1]
			local top = Y + CURB
			if st[3] then
				band(n, at, at + RAMP, r0, r1, Y, top, c, m)
				at += RAMP
			end
			local last = if st[4] then st[2] - RAMP else st[2]
			if half then
				for _, g in gates do
					if g > at and g < last then
						band(n, at, g - half, r0, r1, top, top, c, m)
						at = g + half
					end
				end
			end
			band(n, at, last, r0, r1, top, top, c, m)
			if st[4] then
				band(n, last, last + RAMP, r0, r1, top, Y, c, m)
			end
		end
		for _, st in stretches do
			band("SuburbStreet", st[1], st[2], S - HALF, S + HALF, Y, Y, RoadLook.HEX, RoadLook.MATERIAL, true)
			raised("SuburbKerb", st, S - HALF - KERB, S - HALF, stone, stoneM, HALF)
			raised("SuburbWalk", st, S - WALK, S - HALF - KERB, slab, slabM, HALF + KERB)
			raised("SuburbKerb", st, S + HALF, S + HALF + KERB, stone, stoneM)
			raised("SuburbWalk", st, S + HALF + KERB, S + WALK, slab, slabM)
		end
		-- The gate streets: from the city's ground (Metro.Y) down to the suburb street's.
		for _, g in gates do
			local function out_(n: string, a0: number, a1: number, r1: number, lift: number, c: string, m: string, road: boolean?)
				local a = (a0 + a1) / 2
				local yb = Y + (Metro.Y - Y) * (1 - r1 / (S - HALF))
				if alongU then
					run(n, a, base, a, base + o * r1, a1 - a0, Metro.Y + lift, yb + lift, c, m, road)
				else
					run(n, base, a, base + o * r1, a, a1 - a0, Metro.Y + lift, yb + lift, c, m, road)
				end
			end
			out_("SuburbStreet", g - HALF, g + HALF, S - HALF, 0, RoadLook.HEX, RoadLook.MATERIAL, true)
			for _, s in { -1, 1 } do
				local k0, k1 = g + s * HALF, g + s * (HALF + KERB)
				out_("SuburbKerb", math.min(k0, k1), math.max(k0, k1), S - HALF - KERB, CURB, stone, stoneM)
				local w1 = g + s * WALK
				out_("SuburbWalk", math.min(k1, w1), math.max(k1, w1), S - WALK, CURB, slab, slabM)
			end
		end
	end
	-- The corners: each band as short blocks round the corner of the city's ground. (Neighbours
	-- overlap on the inside of the bend: every other one sits a hair lower, so they never flicker.)
	local B = Edge.BOX
	for _, c in { { B.u1, B.v0, -math.pi / 2 }, { B.u1, B.v1, 0 }, { B.u0, B.v1, math.pi / 2 }, { B.u0, B.v0, math.pi } } do
		for _, b in {
			{ "SuburbStreet", S - HALF, S + HALF, 0, RoadLook.HEX, RoadLook.MATERIAL, true },
			{ "SuburbKerb", S - HALF - KERB, S - HALF, CURB, stone, stoneM },
			{ "SuburbWalk", S - WALK, S - HALF - KERB, CURB, slab, slabM },
			{ "SuburbKerb", S + HALF, S + HALF + KERB, CURB, stone, stoneM },
			{ "SuburbWalk", S + HALF + KERB, S + WALK, CURB, slab, slabM },
		} :: { { any } } do
			local r = (b[2] + b[3]) / 2
			local step = math.pi / 2 / ARC
			local reach = b[3] * math.tan(step / 2) -- half a piece's length, to meet along its outer edge
			for k = 0, ARC - 1 do
				local a = c[3] + (k + 0.5) * step
				local cu, cv = c[1] + r * math.cos(a), c[2] + r * math.sin(a)
				local tu, tv = -math.sin(a), math.cos(a)
				local y = Y + b[4] - (if k % 2 == 1 then 0.03 else 0)
				run(b[1], cu - tu * reach, cv - tv * reach, cu + tu * reach, cv + tv * reach, b[3] - b[2], y, y, b[5], b[6], b[7])
			end
		end
	end
	return out
end

-- ---- Paint ------------------------------------------------------------------------------------

local SINK = 0.6 -- (client/Farmland sets each spot this far into the ground: FarmProps.SINK)
local RUN = 128 -- studs of street to a spot
local UP = 0.06 -- the paint's top over the asphalt
local WHITE = "#eef0f0"

export type Spot = { x: number, y: number, z: number, yaw: number, city: boolean, make: () -> { Piece } }

-- White dashes down the middle of the street, a stop line and a zebra crossing at the mouth of
-- every gate street with dashes behind them, and drains let into the gutter.
function SuburbStreets.paint(Edge: any): { Spot }
	local spots: { Spot } = {}
	local Y, S, HALF = Edge.Y, Edge.STREET, Edge.STREET_HALF
	-- A spot at (u, v), its own v axis along (du, dv).
	local function spot(u: number, v: number, du: number, dv: number, draw: ((Piece, number, number) -> ()) -> ())
		local x, z = Metro.toWorld(u, v)
		table.insert(spots, {
			x = x,
			y = Y,
			z = z,
			yaw = math.atan2(du, dv) + Metro.YAW,
			city = true,
			make = function()
				local out: { Piece } = {}
				draw(function(p, a, b)
					p.u, p.v = a, b
					p.s = p.s or "Block"
					p.y = SINK + UP - 0.15 + (p.y or 0)
					p.h = p.h or 0.3
					p.c = p.c or WHITE
					p.lod = p.lod or "near"
					table.insert(out, p)
				end)
				return out
			end,
		})
	end
	for _, sd in sides(Edge) do
		local alongU, line, o, from, to = sd[1], sd[2], sd[3], sd[4], sd[5]
		local base = line - o * S
		local gates = gatesOn(Edge, sd)
		local pieces = if alongU and o < 0 then { { from, -Edge.SOLID_U }, { Edge.SOLID_U, to } } else { { from, to } }
		for _, st in pieces :: { { number } } do
			local n = math.max(1, math.round((st[2] - st[1]) / RUN))
			local len = (st[2] - st[1]) / n
			for k = 0, n - 1 do
				local a0 = st[1] + k * len
				local mid = a0 + len / 2
				local make = function(put: (Piece, number, number) -> ())
					local dashes = math.round(len / 21)
					for j = 0, dashes - 1 do
						local b = -len / 2 + (j + 0.5) * len / dashes
						put({ n = "Dash", w = 0.6, d = 8 }, 0, b)
					end
					for _, s in { -1, 1 } do
						put({ n = "Drain", w = 1, d = 2.4, y = -0.02, c = "#3b4045", m = "DiamondPlate", lod = "fine" }, s * (HALF - 0.55), s * len * 0.22)
					end
				end
				if alongU then
					spot(mid, line, 1, 0, make)
				else
					spot(line, mid, 0, 1, make)
				end
			end
		end
		for _, g in gates do
			-- (Its v axis runs out from the city; the street falls Metro.Y - Y over its length.)
			local long = S - HALF
			local r = long / 2
			local make = function(put: (Piece, number, number) -> ())
				local function at(b: number): number
					return (Metro.Y - Y) * (1 - (b + r) / long)
				end
				-- The crossing, on the line of the suburb street's inner sidewalk.
				for j = -3, 3 do
					local b = r - 3.1
					put({ n = "Zebra", w = 1.6, d = 3.6, y = at(b) }, j * 3, b)
				end
				-- (Drivers keep right: the lane out of the city is on its right.)
				put({ n = "StopLine", w = HALF - 1.4, d = 0.9, y = at(r - 7.6) }, -(HALF + 0.4) / 2, r - 7.6)
				-- A stop sign on that sidewalk, for the drivers coming out.
				do
					local a, b = -(HALF + 2.6), r - 8.6
					local up = at(b) + CURB
					put({ n = "SignPost", s = "Cylinder", w = 7.6, h = 0.26, d = 0.26, rz = math.pi / 2, y = up + 3.7, c = "#9aa2a9", m = "Metal", solid = true }, a, b)
					for j = 0, 3 do
						-- (An eight-sided plate: four strips turned an eighth each, white behind, red before.)
						put({ n = "StopPlate", w = 1.16, h = 2.8, d = 0.08 + j * 0.004, rz = j * math.pi / 4, y = up + 6.6, c = "#f4f4f2", m = "SmoothPlastic" }, a, b - 0.18)
						put({ n = "StopPlate", w = 1.05, h = 2.54, d = 0.08 + j * 0.004, rz = j * math.pi / 4, y = up + 6.6, c = "#c22a2a", m = "SmoothPlastic" }, a, b - 0.23)
					end
					put({ n = "StopWord", w = 2.2, h = 0.95, d = 0.06, y = up + 6.6, c = "#c22a2a", m = "SmoothPlastic", text = "STOP", tc = "#ffffff", ts = "none", font = "Oswald" }, a, b - 0.27)
				end
				for j = 0, 4 do
					local b = r - 16 - j * 21
					put({ n = "Dash", w = 0.6, d = 8, y = at(b) }, 0, b)
				end
			end
			if alongU then
				spot(g, base + o * r, 0, o, make)
			else
				spot(base + o * r, g, o, 0, make)
			end
		end
	end
	-- Round the corners.
	local B = Edge.BOX
	for _, c in { { B.u1, B.v0, -math.pi / 2 }, { B.u1, B.v1, 0 }, { B.u0, B.v1, math.pi / 2 }, { B.u0, B.v0, math.pi } } do
		local mid = c[3] + math.pi / 4
		spot(c[1] + S * math.cos(mid), c[2] + S * math.sin(mid), -math.sin(mid), math.cos(mid), function(put: (Piece, number, number) -> ())
			for j = 0, 10 do
				-- (In the spot's frame: v along the street at the bend's middle, u straight out from the city.)
				local a = (j + 0.5) / 11 * math.pi / 2 - math.pi / 4
				put({ n = "Dash", w = 0.6, d = 8, ry = -a }, S * math.cos(a) - S, S * math.sin(a))
			end
		end)
	end
	return spots
end

return SuburbStreets
