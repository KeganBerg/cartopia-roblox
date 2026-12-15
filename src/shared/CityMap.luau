--!strict
-- The map of Meridian City (Kegan, 2026-12-14: "Add mini map when entering meridian city limits
-- and m to access the full view", "press m again to close"): what it shows and where, in the
-- map's own flat frame. client/Popups/CityMap draws it twice: the minimap in the HUD's corner
-- (inside the city limits only) and the full map (M, or a tap on the minimap; M again closes).
--
-- The map lies square to the city's streets: its avenues (u) run up the map, the highway comes in
-- at the bottom, and it reads as the city does from above (not mirrored). Map units are studs:
-- (px, py) from the map's top-left corner, py down. Secrets get nothing here (no sewer grate, no
-- manholes): only streets, the parts of town, the square, the Raceway's stadium and the subway.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		local folder = env.game:GetService("ReplicatedStorage"):WaitForChild("Shared")
		return require(folder:WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Metro = shared("Metro")
local Raceway = shared("Raceway")
local Arena = shared("Arena")

local CityMap = {}

CityMap.PAD = 60 -- land round the city's edge streets on the map
CityMap.HIGHWAY = 300 -- how much of the highway in shows under the city
CityMap.STREET = 22 -- a block's edge from its streets' middles (streets read 44 studs wide)

local U0, U1, V0, V1 = Metro.U0, Metro.U1, Metro.V0, Metro.V1
local LEFT = U1 + CityMap.PAD -- u at the map's left edge (u grows to the left: not mirrored)
local TOP = V1 + CityMap.PAD -- v at the map's top
CityMap.W = (U1 - U0) + CityMap.PAD * 2
CityMap.H = (V1 - V0) + CityMap.PAD + CityMap.HIGHWAY

-- Map (px, py) from the city's (u, v), and from the world's (x, z).
function CityMap.fromCity(u: number, v: number): (number, number)
	return LEFT - u, TOP - v
end
function CityMap.fromWorld(x: number, z: number): (number, number)
	local u, v = Metro.toCity(x, z)
	return LEFT - u, TOP - v
end

-- Which way a world heading (dx, dz) points on the map, in degrees clockwise from up (a
-- GuiObject's Rotation).
function CityMap.heading(dx: number, dz: number): number
	-- (Metro.toCity is linear: it turns directions too.)
	local du, dv = Metro.toCity(dx, dz)
	return math.deg(math.atan2(-du, dv))
end

-- The city limits: past the "MERIDIAN CITY" gantry on the highway (it stands at V0 - EDGE - 30)
-- and inside the city's edge streets. The suburbs past its walls and the highway before the
-- gantry are outside; so is anywhere deep under the streets.
CityMap.GANTRY = 40 -- the limits start this far past the city's edge, just past the gantry
function CityMap.inLimits(x: number, y: number, z: number): boolean
	if y < Metro.Y - 8 then
		return false
	end
	local u, v = Metro.toCity(x, z)
	local e = Metro.EDGE + 6
	if u < U0 - e or u > U1 + e or v > V1 + e then
		return false
	end
	if v >= V0 - e then
		return true
	end
	return math.abs(u) <= Metro.HIGHWAY_HALF + 6 and v >= V0 - Metro.EDGE - CityMap.GANTRY
end

export type Rect = { kind: string, x: number, y: number, w: number, h: number, district: string? }
export type Mark = { kind: string, x: number, y: number, name: string? }

local cache: { [string]: any } = {}

-- The flat shapes, bottom up: { kind, x, y, w, h (map units: top-left and size), district }.
--   city      the city's ground: its streets show through between the blocks
--   highway   the highway in, under the city
--   block     a block's sidewalks and yards (district: its part of town)
--   building  a building's footprint on its lot (district: its part of town)
--   park      a park; "square" for the city square
--   arena     the Raceway's stadium, over its blocks and the closed streets between them
function CityMap.rects(): { Rect }
	if cache.rects then
		return cache.rects
	end
	local out: { Rect } = {}
	local function rect(kind: string, u0: number, v0: number, u1: number, v1: number, district: string?)
		local x0, y0 = CityMap.fromCity(math.max(u0, u1), math.max(v0, v1))
		table.insert(out, { kind = kind, x = x0, y = y0, w = math.abs(u1 - u0), h = math.abs(v1 - v0), district = district })
	end
	local E = Metro.EDGE
	rect("city", U0 - E, V0 - E, U1 + E, V1 + E)
	rect("highway", -Metro.HIGHWAY_HALF, V0 - CityMap.HIGHWAY + CityMap.PAD, Metro.HIGHWAY_HALF, V0 - E)
	local U, V = Metro.U_LINES, Metro.V_LINES
	local S = CityMap.STREET
	for i = 1, #U - 1 do
		for j = 1, #V - 1 do
			local b = Metro.blockAt(i, j)
			if not b or b.arena then
				continue
			end
			local kind = if b.square then "square" elseif b.park then "park" else "block"
			-- (Blocks along the race's boulevard stand further back: Metro.inset.)
			local ins = b.inset
			rect(kind, U[i] + S + ins[3], V[j] + S + ins[1], U[i + 1] - S - ins[4], V[j + 1] - S - ins[2], b.district)
			if kind == "block" and Metro.LANDMARKS[`{U[i]},{j}`] == "arena" then
				-- Meridian Arena's drum (shared/Arena: x along u, z along v).
				local hx, hz = Arena.HX + Arena.OUTER, Arena.HZ + Arena.OUTER
				rect("building", Arena.U - hx, Arena.V - hz, Arena.U + hx, Arena.V + hz, b.district)
			end
			if kind == "block" then
				for _, l in b.lots do
					rect("building", l.u - l.w / 2, l.v - l.d / 2, l.u + l.w / 2, l.v + l.d / 2, b.district)
				end
			end
		end
	end
	local A = Raceway.ARENA
	rect("arena", A.u0 + S, A.v0 + S, A.u1 - S, A.v1 - S)
	cache.rects = out
	return out
end

-- The Raceway's lap on the map: points round its middle line, every `every` studs (closed: the
-- last joins the first).
function CityMap.track(every: number?): { { number } }
	local key = `track{every or 40}`
	if cache[key] then
		return cache[key]
	end
	local out = {}
	local step = math.max(1, math.floor((every or 40) / Raceway.STEP + 0.5))
	for k = 1, #Raceway.PATH, step do
		local p = Raceway.PATH[k]
		local x, z = Raceway.toWorld(p[1], p[2])
		local px, py = CityMap.fromWorld(x, z)
		table.insert(out, { px, py })
	end
	cache[key] = out
	return out
end

-- The parts of town worth a name on the full map: one label on each sizeable patch of downtown,
-- the market and the old town (mixed blocks have none). { kind = "district", x, y, name }.
CityMap.DISTRICTS = { downtown = "DOWNTOWN", market = "MARKET", old = "OLD TOWN", chinatown = "CHINATOWN", financial = "FINANCIAL", seaport = "SEAPORT" }
local function districtLabels(): { Mark }
	local U, V = Metro.U_LINES, Metro.V_LINES
	local ni, nj = #U - 1, #V - 1
	local function at(i: number, j: number): string?
		local b = Metro.blockAt(i, j)
		if not b or b.arena or b.park then
			return nil
		end
		return b.district
	end
	local seen: { [number]: boolean } = {}
	local out: { Mark } = {}
	for i = 1, ni do
		for j = 1, nj do
			local d = at(i, j)
			if not d or not CityMap.DISTRICTS[d] or seen[i * 100 + j] then
				continue
			end
			-- This patch: its blocks, side by side.
			local patch = {}
			local stack = { { i, j } }
			seen[i * 100 + j] = true
			while #stack > 0 do
				local c = table.remove(stack) :: { number }
				table.insert(patch, c)
				for _, s in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
					local a, b = c[1] + s[1], c[2] + s[2]
					if a >= 1 and a <= ni and b >= 1 and b <= nj and not seen[a * 100 + b] and at(a, b) == d then
						seen[a * 100 + b] = true
						table.insert(stack, { a, b })
					end
				end
			end
			if #patch < 5 then
				continue
			end
			-- Named at its most hemmed-in block (most of its own round it), nearest its middle.
			local mi, mj = 0, 0
			for _, c in patch do
				mi += c[1] / #patch
				mj += c[2] / #patch
			end
			local best, score = patch[1], -math.huge
			for _, c in patch do
				local n = 0
				for a = -1, 1 do
					for b = -1, 1 do
						if at(c[1] + a, c[2] + b) == d then
							n += 1
						end
					end
				end
				local s = n * 10 - ((c[1] - mi) ^ 2 + (c[2] - mj) ^ 2)
				if s > score then
					best, score = c, s
				end
			end
			local x, y = CityMap.fromCity((U[best[1]] + U[best[1] + 1]) / 2, (V[best[2]] + V[best[2] + 1]) / 2)
			table.insert(out, { kind = "district", x = x, y = y, name = CityMap.DISTRICTS[d] })
		end
	end
	return out
end

-- The points marked on the map:
--   station   each subway station's way in (Metro.stations), name = the station's
--   square    the city square's middle, name "MERIDIAN SQUARE"
--   raceway   the stadium's middle, name "RACEWAY"
--   arena     Meridian Arena's court, name "MERIDIAN ARENA"
--   district  a part of town's name (full map)
function CityMap.marks(): { Mark }
	if cache.marks then
		return cache.marks
	end
	local out: { Mark } = {}
	for _, st in Metro.stations() do
		local x, y = CityMap.fromWorld(st.x, st.z)
		table.insert(out, { kind = "station", x = x, y = y, name = st.name })
	end
	for _, b in { Metro.blockAt(table.find(Metro.U_LINES, 0) or 10, 1) } do
		if b and b.square then
			local x, y = CityMap.fromCity(b.u, b.v)
			table.insert(out, { kind = "square", x = x, y = y, name = "MERIDIAN SQUARE" })
		end
	end
	local A = Raceway.ARENA
	local rx, ry = CityMap.fromCity((A.u0 + A.u1) / 2, (A.v0 + A.v1) / 2)
	table.insert(out, { kind = "raceway", x = rx, y = ry, name = "RACEWAY" })
	local ax, ay = CityMap.fromWorld(Arena.toWorld(0, 0))
	table.insert(out, { kind = "arena", x = ax, y = ay, name = "MERIDIAN ARENA" })
	for _, m in districtLabels() do
		table.insert(out, m)
	end
	cache.marks = out
	return out
end

return CityMap
