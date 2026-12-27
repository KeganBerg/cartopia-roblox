--!strict
-- GPS round Velora City (Kegan, 2026-12-15: "users should be able to select POI and a directional
-- arrow and directional line will appear in front of the users car throughout the city to the
-- location"). Tap a place on the city's full map (client/Popups/CityMap) and client/CityGps draws
-- the way there: a line along the road ahead of you, an arrow floating in front of your car, and
-- a beam of light over the place.
--
-- Plain arithmetic in the city's own frame (shared/Metro: u across, v away from the world), so the
-- tests and the previews can use it:
--   CityRoute.places()                 the places you can pick: { id, name, icon, x, z (the map's
--                                      pin, world), u, v (where you stop: on the street outside) }
--   CityRoute.find(u, v, du?, dv?, p)  the shortest way along the streets from (u, v) to place p:
--                                      { { u, v } } from your spot on the street, corner by corner,
--                                      to the stop. (du, dv): the way you face, so it starts off
--                                      ahead of you unless turning round is much shorter.
--   CityRoute.lane(points)             that way in the world, in the right-hand lane with rounded
--                                      corners: { { x, y, z } } a few studs apart round the bends.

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
local CityServices = shared("CityServices")
local Harbour = shared("Harbour")

local CityRoute = {}

CityRoute.REACH = 160 -- how far from a street's middle you can be and still be routed from it
CityRoute.UTURN = 420 -- what turning round costs (studs): a way ahead wins unless this much longer
CityRoute.LANE = 5.5 -- the line's way right of the street's middle (where traffic drives)
CityRoute.BEND = 16 -- the corners' rounding (studs)
CityRoute.BEND_STEPS = 8 -- pieces round each corner

local U, V = Metro.U_LINES, Metro.V_LINES
local NU, NV = #U, #V
local STEP = Metro.STEP
local I_HIGHWAY = table.find(U, 0) or 1 -- the avenue the highway comes in on

local function node(i: number, j: number): number
	return (i - 1) * NV + j
end
local function nodeIJ(n: number): (number, number)
	return (n - 1) // NV + 1, (n - 1) % NV + 1
end
local function nodeUV(n: number): (number, number)
	local i, j = nodeIJ(n)
	return U[i], V[j]
end

-- A spot on a street: (u, v) on its middle line, between crossings a and b (b nil on the highway
-- in: it only leads to a).
export type Snap = { u: number, v: number, a: number, b: number?, d: number }

-- The nearest open street to (u, v) (the Raceway's closed streets aren't), or nil if none is
-- within REACH.
function CityRoute.snap(u: number, v: number): Snap?
	local best: Snap? = nil
	local function consider(pu: number, pv: number, a: number, b: number?, d: number)
		if d <= CityRoute.REACH and (not best or d < (best :: Snap).d) then
			best = { u = pu, v = pv, a = a, b = b, d = d }
		end
	end
	-- Streets running along u (V lines).
	local cu = math.clamp(u, U[1], U[NU])
	local i = math.clamp(math.floor((cu - U[1]) / STEP) + 1, 1, NU - 1)
	for j = 1, NV do
		if not Metro.closedStep(i, j, 1, 0) then
			consider(cu, V[j], node(i, j), node(i + 1, j), math.abs(v - V[j]) + math.abs(cu - u))
		end
	end
	-- Avenues running along v (U lines).
	local cv = math.clamp(v, V[1], V[NV])
	local j = math.clamp(math.floor((cv - V[1]) / STEP) + 1, 1, NV - 1)
	for k = 1, NU do
		if not Metro.closedStep(k, j, 0, 1) then
			consider(U[k], cv, node(k, j), node(k, j + 1), math.abs(u - U[k]) + math.abs(cv - v))
		end
	end
	-- The highway in, before the city's first street.
	if v < V[1] and v >= Metro.HIGHWAY_FROM then
		consider(0, v, node(I_HIGHWAY, 1), nil, math.abs(u))
	end
	return best
end

-- The street's name at a snapped spot ("Hill St"), for naming places by it.
local function titled(s: string): string
	local t = string.gsub(string.lower(s), "(%a)([%w]*)", function(a: string, b: string): string
		return string.upper(a) .. b
	end :: any)
	return t
end
local function streetName(s: Snap): string
	local ai, aj = nodeIJ(s.a)
	if s.b then
		local bi = nodeIJ(s.b)
		if bi == ai then
			return titled(Metro.AVENUES[ai] or "")
		end
	end
	return titled(Metro.STREETS[aj] or "")
end

export type Place = { id: string, name: string, icon: string, kind: string, x: number, z: number, u: number, v: number, stop: Snap }

local PLACES: { Place }? = nil
-- The places on the full map you can be routed to: the Raceway's gate, Velora Arena, City Hall, the hospital,
-- the fire station, every subway station (Velora Square's among them) and the car parks. Each
-- stops on the street outside its way in.
function CityRoute.places(): { Place }
	if PLACES then
		return PLACES
	end
	local out: { Place } = {}
	local function add(id: string, name: string, icon: string, kind: string, x: number, z: number, su: number, sv: number)
		local s = CityRoute.snap(su, sv)
		if s then
			table.insert(out, { id = id, name = name, icon = icon, kind = kind, x = x, z = z, u = s.u, v = s.v, stop = s })
		end
	end
	-- The Raceway: its pin on the stadium's middle (as the map's flag), its stop at the gate in its
	-- far wall (Raceway.GATE, off the street V_LINES[J1 + 1]).
	local A = Raceway.ARENA
	local rx, rz = Metro.toWorld((A.u0 + A.u1) / 2, (A.v0 + A.v1) / 2)
	local gu = Raceway.toCity(Raceway.GATE.x, Raceway.ORIGIN.z)
	add("raceway", "Raceway", "🏁", "raceway", rx, rz, gu, A.v1)
	-- Velora Arena: its pin on the court's middle, its stop on Velora Ave by the plaza's walk.
	local ax, az = Arena.toWorld(0, 0)
	add("arena", "Velora Arena", "🏀", "arena", ax, az, 0, Arena.V)
	-- The Seaport's ferry to Mango Key (shared/Harbour's terminal, shared/Ferry): its pin on the
	-- terminal, its stop on the street outside its ticket window (where the ferry lets you off back).
	do
		local hu, hv = Metro.harbourBlock()
		local T, off = Harbour.TERMINAL, Harbour.ARRIVE
		local fx, fz = Metro.toWorld(hu + T.u, hv + T.v)
		add("ferry", "Ferry to Mango Key", "⛴️", "ferry", fx, fz, hu + off.u, hv + off.v)
	end
	-- The city's services: the street their fronts face. (The police station, post office and bus
	-- depot stand too close to these for a pin each on the map.)
	local CIVIC = { cityhall = { "City Hall", "🏛️" }, hospital = { "Hospital", "🏥" }, firehouse = { "Fire Station", "🚒" } }
	local FACE = { ["+u"] = { 1, 0 }, ["-u"] = { -1, 0 }, ["+v"] = { 0, 1 }, ["-v"] = { 0, -1 } }
	for _, b in CityServices.buildings() do
		local c = CIVIC[b.id]
		if c then
			local f = FACE[b.face]
			-- (Its front, then out across its forecourt to the street.)
			local reach = b.front + 20
			add(b.id, c[1], c[2], "civic", b.x, b.z, b.u + f[1] * reach, b.v + f[2] * reach)
		end
	end
	-- Sal's Cabs, where taxi shifts start (shared/Jobs, the rank outside the Lollipop Lodge): its
	-- pin on the rank, its stop at the kerb in front.
	do
		local okQ, CityQuests = pcall(shared, "CityQuests")
		local f = okQ and CityQuests and CityQuests.fares()
		if f then
			local su, sv = Metro.toCity(f.rank.x, f.rank.z)
			add("taxi", "Sal's Cabs", "🚕", "taxi", f.sal.x, f.sal.z, su, sv)
		end
	end
	-- Velora Parcel Co., where courier shifts start (shared/Courier, the post office's forecourt):
	-- its pin on the depot, its stop at the kerb in front.
	do
		local okC, Courier = pcall(shared, "Courier")
		local d = okC and Courier and Courier.depots()[1]
		if d then
			local su, sv = Metro.toCity(d.cx, d.cz)
			add("parcel", "Velora Parcel Co.", "📦", "parcel", d.x, d.z, su, sv)
		end
	end
	-- Detective Quill's case board in Velora Square (shared/CaseBoard, the Citywide Mystery): its stop
	-- on the street nearest it.
	do
		local okL, LineZero = pcall(shared, "LineZero")
		if okL and LineZero then
			local b = LineZero.places().board
			local su, sv = Metro.toCity(b.x, b.z)
			add("caseboard", "Case Board", "🔍", "caseboard", b.x, b.z, su, sv)
		end
	end
	-- The subway stations (their parks): stop on the street by the station's way in.
	for _, st in Metro.stations() do
		local su, sv = Metro.toCity(st.x, st.z)
		local name = if st.name == "Velora Square" then st.name else `{st.name} Station`
		add(`station:{st.name}`, name, "🚇", "station", st.x, st.z, su, sv)
	end
	-- The car parks: the street their entrance is on. Named for that street, or (two on one street)
	-- for the nearest street across it.
	local used: { [string]: boolean } = {}
	for k, g in Metro.garages() do
		local su, sv = g[1] + g[5] * (g[3] / 2 + 20), g[2] + g[6] * (g[4] / 2 + 20)
		local x, z = Metro.toWorld(g[1], g[2])
		local s = CityRoute.snap(su, sv)
		if s then
			local name = streetName(s)
			if used[name] then
				local i = math.clamp(math.floor((s.u - U[1]) / STEP + 0.5) + 1, 1, NU)
				local j = math.clamp(math.floor((s.v - V[1]) / STEP + 0.5) + 1, 1, NV)
				local ai = nodeIJ(s.a)
				local onAvenue = s.b ~= nil and nodeIJ(s.b :: number) == ai
				name = titled(if onAvenue then Metro.STREETS[j] or name else Metro.AVENUES[i] or name)
			end
			used[name] = true
			add(`garage:{k}`, `{name} Car Park`, "🅿️", "garage", x, z, su, sv)
		end
	end
	PLACES = out
	return out
end

function CityRoute.get(id: string): Place?
	for _, p in CityRoute.places() do
		if p.id == id then
			return p
		end
	end
	return nil
end

-- The ways out of crossing n: { next crossing, ... } (open streets only).
local function around(n: number): { number }
	local i, j = nodeIJ(n)
	local out = {}
	for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local a, b = i + d[1], j + d[2]
		if a >= 1 and a <= NU and b >= 1 and b <= NV and not Metro.closedStep(i, j, d[1], d[2]) then
			table.insert(out, node(a, b))
		end
	end
	return out
end

-- How far every crossing is from the stop along the streets, and which crossing it goes on to
-- (0: straight on to the stop).
local function fromStop(stop: Snap): ({ [number]: number }, { [number]: number })
	local dist: { [number]: number } = {}
	local nxt: { [number]: number } = {}
	local done: { [number]: boolean } = {}
	local au, av = nodeUV(stop.a)
	dist[stop.a] = math.abs(au - stop.u) + math.abs(av - stop.v)
	nxt[stop.a] = 0
	if stop.b then
		local bu, bv = nodeUV(stop.b)
		dist[stop.b] = math.abs(bu - stop.u) + math.abs(bv - stop.v)
		nxt[stop.b] = 0
	end
	-- (A plain Dijkstra: under 200 crossings.)
	while true do
		local n, best = 0, math.huge
		for k, d in dist do
			if not done[k] and d < best then
				n, best = k, d
			end
		end
		if n == 0 then
			break
		end
		done[n] = true
		for _, m in around(n) do
			local d = best + STEP
			if not done[m] and d < (dist[m] or math.huge) then
				dist[m] = d
				nxt[m] = n
			end
		end
	end
	return dist, nxt
end

-- The way from (u, v) to `place` (see the top). nil when you're nowhere near a street.
function CityRoute.find(u: number, v: number, du: number?, dv: number?, place: Place): { { number } }?
	local s = CityRoute.snap(u, v)
	if not s then
		return nil
	end
	local stop = place.stop
	local dist, nxt = fromStop(stop)
	local look = if du and dv and (du * du + dv * dv) > 1e-6 then { du, dv } else nil
	local function cost(tu: number, tv: number, rest: number): number
		local ddu, ddv = tu - s.u, tv - s.v
		local len = math.abs(ddu) + math.abs(ddv)
		local c = len + rest
		if look and len > 2 then
			local dot = (ddu * look[1] + ddv * look[2]) / (len * math.sqrt(look[1] ^ 2 + look[2] ^ 2))
			if dot < -0.2 then
				c += CityRoute.UTURN
			end
		end
		return c
	end
	-- Off to either end of your street (or straight to the stop, on the same street).
	local first, best = -1, math.huge
	local ends: { number } = { s.a }
	if s.b then
		table.insert(ends, s.b :: number)
	end
	for _, n in ends do
		if dist[n] then
			local nu, nv = nodeUV(n)
			local c = cost(nu, nv, dist[n])
			if c < best then
				first, best = n, c
			end
		end
	end
	local sameStreet = (s.a == stop.a and s.b == stop.b) or (s.a == stop.b and s.b == stop.a)
	if sameStreet then
		local c = cost(stop.u, stop.v, 0)
		if c <= best then
			first, best = 0, c
		end
	end
	if first < 0 then
		return nil
	end
	local pts = { { s.u, s.v } }
	local n = first
	local guard = 0
	while n ~= 0 and guard < 400 do
		local nu, nv = nodeUV(n)
		table.insert(pts, { nu, nv })
		n = nxt[n]
		guard += 1
	end
	table.insert(pts, { stop.u, stop.v })
	-- Only the corners: drop repeats and points in a straight line.
	local out = { pts[1] }
	for k = 2, #pts do
		local p, q = out[#out], pts[k]
		if math.abs(p[1] - q[1]) + math.abs(p[2] - q[2]) < 0.5 then
			continue
		end
		if #out >= 2 then
			local o = out[#out - 1]
			local ax, ay = p[1] - o[1], p[2] - o[2]
			local bx, by = q[1] - p[1], q[2] - p[2]
			if math.abs(ax * by - ay * bx) < 1e-6 and ax * bx + ay * by > 0 then
				out[#out] = q
				continue
			end
		end
		table.insert(out, q)
	end
	return out
end

-- The road's top at city (u, v): the streets, or the highway's deck rising to them.
function CityRoute.groundY(u: number, v: number): number
	if v < V[1] - 1 and math.abs(u) <= Metro.HIGHWAY_HALF + 1 then
		return Metro.highwayY(v)
	end
	return Metro.Y
end

-- Length of a polyline of { u, v } or { x, y, z } points (flat).
function CityRoute.length(pts: { { number } }): number
	local n = 0
	local flat = #pts > 0 and #pts[1] == 3
	for k = 2, #pts do
		local a, b = pts[k - 1], pts[k]
		local dx = b[1] - a[1]
		local dz = if flat then b[3] - a[3] else b[2] - a[2]
		n += math.sqrt(dx * dx + dz * dz)
	end
	return n
end

-- The way in the world (see the top). Corners keep LANE right of the middle on both streets (they
-- meet at the lane's own corner) and are rounded by BEND.
function CityRoute.lane(pts: { { number } }): { { number } }
	local n = #pts
	if n < 2 then
		return {}
	end
	-- Each leg's way and its right side (a quarter turn: the city's frame turns into the world's
	-- without a mirror, so right stays right).
	local dirs, rights = {}, {}
	for k = 1, n - 1 do
		local du, dv = pts[k + 1][1] - pts[k][1], pts[k + 1][2] - pts[k][2]
		local len = math.max(1e-6, math.sqrt(du * du + dv * dv))
		dirs[k] = { du / len, dv / len, len }
		rights[k] = { -dv / len, du / len }
	end
	local L = CityRoute.LANE
	local off = {}
	for k = 1, n do
		local r1 = rights[math.max(1, k - 1)]
		local r2 = rights[math.min(n - 1, k)]
		local mu, mv = r1[1] + r2[1], r1[2] + r2[2]
		local m = math.sqrt(mu * mu + mv * mv)
		local ou, ov
		if m < 1e-3 then
			ou, ov = r1[1] * L, r1[2] * L
		else
			mu, mv = mu / m, mv / m
			local c = math.max(0.2, mu * r1[1] + mv * r1[2])
			ou, ov = mu * L / c, mv * L / c
		end
		off[k] = { pts[k][1] + ou, pts[k][2] + ov }
	end
	-- Round the corners: from BEND before each to BEND after, along a curve.
	local flat: { { number } } = { off[1] }
	for k = 2, n - 1 do
		local p = off[k]
		local a, b = off[k - 1], off[k + 1]
		local inU, inV = p[1] - a[1], p[2] - a[2]
		local outU, outV = b[1] - p[1], b[2] - p[2]
		local li, lo = math.sqrt(inU * inU + inV * inV), math.sqrt(outU * outU + outV * outV)
		local t = math.min(CityRoute.BEND, li * 0.45, lo * 0.45)
		if t < 1 then
			table.insert(flat, p)
			continue
		end
		local s0 = { p[1] - inU / li * t, p[2] - inV / li * t }
		local s1 = { p[1] + outU / lo * t, p[2] + outV / lo * t }
		local steps = CityRoute.BEND_STEPS
		for q = 0, steps do
			local f = q / steps
			local g = 1 - f
			table.insert(flat, {
				g * g * s0[1] + 2 * g * f * p[1] + f * f * s1[1],
				g * g * s0[2] + 2 * g * f * p[2] + f * f * s1[2],
			})
		end
	end
	table.insert(flat, off[n])
	-- Into the world, on the road.
	local out = {}
	for _, p in flat do
		local x, z = Metro.toWorld(p[1], p[2])
		table.insert(out, { x, CityRoute.groundY(p[1], p[2]), z })
	end
	return out
end

-- Where (x, z) is along a world polyline: the distance along it to the nearest point, how far
-- off it that is, and that point. Searched from leg `from` (1 when nil) to `to` (all when nil).
function CityRoute.along(line: { { number } }, x: number, z: number, from: number?, to: number?): (number, number, number, number, number)
	local bestS, bestD, bestK, bx, bz = 0, math.huge, 1, x, z
	local s = 0
	local a0 = math.max(1, from or 1)
	local a1 = math.min(#line - 1, to or #line - 1)
	for k = 1, a1 do
		local a, b = line[k], line[k + 1]
		local dx, dz = b[1] - a[1], b[3] - a[3]
		local len = math.sqrt(dx * dx + dz * dz)
		if k >= a0 and len > 1e-6 then
			local f = math.clamp(((x - a[1]) * dx + (z - a[3]) * dz) / (len * len), 0, 1)
			local px, pz = a[1] + dx * f, a[3] + dz * f
			local d = math.sqrt((x - px) ^ 2 + (z - pz) ^ 2)
			if d < bestD then
				bestS, bestD, bestK, bx, bz = s + len * f, d, k, px, pz
			end
		end
		s += len
	end
	return bestS, bestD, bestK, bx, bz
end

return CityRoute
