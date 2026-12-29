--!strict
-- The way by road from anywhere to anywhere in the shared world, for GUIDE ME on the maps' quest and
-- clue cards (client/GuideMe; Kegan, 2026-12-28: "Go for the guide me"). shared/CityRoute only knows
-- Velora's streets; this joins every road there is into one net: the grid between the towns with the
-- hub's spokes and each town's spur, the Country Loop, the gorges, the Farm Loop, Highvale, the highway,
-- Velora's streets, the Sundown Gap and the Badlands' roads, Whitepine Pass and Snowcrest's, and Mango
-- Key's Coast Road; and the lantern track to the shack in the south-east woods. (Not the Old Velora Road: it's a secret.)
--
--   find(x, z, to) : world { x, y, z } points from (x, z): over the ground to the nearest good road,
--                    along the roads in the right-hand lane, then over the ground to the spot. With
--                    to.r it stops at the edge of that circle: inside, the looking is the player's.
--                    And at the foot (or the brink) of a cliff in between: true comes back with it.
--
--   town(x, z, roads) : the streets of the player's town whose plot (x, z) is on, for the ways after
--                    this: every town's are its player's own, so the net can't know them.
--
-- Mango Key's across the sea: from the other shore the way goes to the ferry on this one.
-- Plain Luau, so the tests can walk it (tests/worldroute).

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)("./" .. name)
end

local Landscape = shared("Landscape")
local Metro = shared("Metro")
local MetroEdge = shared("MetroEdge")
local Desert = shared("Desert")
local Snowcrest = shared("Snowcrest")
local Island = shared("Island")
local TownLink = shared("TownLink")
local TownSquare = shared("TownSquare")
local RoadClear = shared("RoadClear")
local MeadowLand = shared("MeadowLand")
local Regions = shared("MapRegions")

local Route = {}

Route.ROUGH = 2.4 -- a stud over open ground counts as this many by road
Route.STRAIGHT = 160 -- this near, just go straight there
Route.WILD = 900 -- the furthest way with no road in it at all (hills and cliffs lie further off)
Route.STEP = 14 -- studs between points over open ground, so the line lies on it
Route.CLIFF = 18 -- a rise or drop of this much in one STEP is a cliff
Route.ENDS = 60 -- a road ending this near another joins it

export type To = { x: number, z: number, r: number? }

-- The middle of the town plot (x, z) is on, or nil (the hub, the arena's and beyond them).
local function plot(x: number, z: number): (number?, number?)
	local gx, gz = math.round(x / RoadClear.PITCH), math.round(z / RoadClear.PITCH)
	if (gx == 0 and gz == 0) or math.max(math.abs(gx), math.abs(gz)) > RoadClear.RINGS or TownSquare.spare(gx, gz) then
		return nil, nil
	end
	return gx * RoadClear.PITCH, gz * RoadClear.PITCH
end
Route.plot = plot

-- The ground's top at (x, z), wherever it is.
function Route.ground(x: number, z: number): number
	if math.max(math.abs(x), math.abs(z)) < Landscape.INNER then
		-- (On a town's land, level with its streets.)
		local ox, oz = plot(x, z)
		if ox and math.max(math.abs(x - ox), math.abs(z - oz)) <= TownLink.NEAR then
			return TownLink.TOWN_TOP
		end
		-- (The towns' plain: the meadow, or the roads' and the hub's top.)
		return math.max(TownLink.ROAD_TOP, MeadowLand.MEADOW_TOP + MeadowLand.groundTop(x, z))
	elseif Desert.inside(x, z) then
		return Desert.sample(x, z).h
	elseif Snowcrest.inside(x, z) then
		return Snowcrest.sample(x, z).h
	elseif Island.inBox(x, z, 300) then
		return Island.sample(x, z).h
	elseif Metro.inside(x, z) then
		local u, v = Metro.toCity(x, z)
		return if v < Metro.V0 then Metro.highwayY(v) else Metro.Y
	elseif MetroEdge.inside(x, z) then
		return MetroEdge.sample(x, z).h
	end
	return Landscape.sample(x, z).h
end

-- ---- The net ---------------------------------------------------------------------------------------

type Net = { x: { number }, y: { number }, z: { number }, near: { { number } }, segs: { { number } } }
local NET: Net? = nil

-- rest: called now and then while it's built, to let a frame go by (Route.warm).
local function build(rest: (() -> ())?): Net
	local X, Y, Z = {}, {}, {}
	local near: { { number } } = {}
	local segs: { { number } } = {} -- { a, b, which road }
	local spots: { [string]: number } = {}
	local roadOf: { number } = {}
	local ends: { number } = {}
	local road = 0
	local function node(x: number, y: number, z: number): number
		local key = `{math.floor(x + 0.5)},{math.floor(z + 0.5)}`
		local n = spots[key]
		if not n then
			table.insert(X, x)
			table.insert(Y, y)
			table.insert(Z, z)
			table.insert(near, {})
			n = #X
			spots[key] = n
			roadOf[n] = road
		end
		return n
	end
	local function join(a: number, b: number)
		if a ~= b and not table.find(near[a], b) then
			table.insert(near[a], b)
			table.insert(near[b], a)
		end
	end
	-- (pts: { x, y, z }. loose: an end that stops short of another road is joined to it.)
	local function line(pts: { { number } }, loose: boolean?)
		if rest then
			rest()
		end
		road += 1
		local last: number? = nil
		for k, p in pts do
			local n = node(p[1], p[2], p[3])
			if last and last ~= n then
				join(last, n)
				table.insert(segs, { last, n, road })
			end
			if loose and (k == 1 or k == #pts) then
				table.insert(ends, n)
			end
			last = n
		end
	end
	local function land(pts: { { number } }): { { number } }
		local out = {}
		for _, p in pts do
			table.insert(out, { p[1], p[3], p[2] })
		end
		return out
	end

	-- The grid between the towns, a point at every crossroads (and where the hub's spokes meet it),
	-- the spokes, and each town's spur.
	local TOP = TownLink.ROAD_TOP
	local stops = table.clone(RoadClear.LINES)
	table.insert(stops, 0)
	for gx = -RoadClear.RINGS, RoadClear.RINGS do
		-- (Where the spurs come out: OFFSET to a side of each town's middle.)
		table.insert(stops, gx * RoadClear.PITCH + TownLink.OFFSET)
		table.insert(stops, gx * RoadClear.PITCH - TownLink.OFFSET)
	end
	table.sort(stops)
	for _, l in RoadClear.LINES do
		local a, b = {}, {}
		for _, s in stops do
			table.insert(a, { l, TOP, s })
			table.insert(b, { s, TOP, l })
		end
		line(a)
		line(b)
	end
	local inner = RoadClear.PITCH / 2
	for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		line({ { d[1] * RoadClear.HUB / 2, TOP, d[2] * RoadClear.HUB / 2 }, { d[1] * inner, TOP, d[2] * inner } })
	end
	for gx = -RoadClear.RINGS, RoadClear.RINGS do
		for gz = -RoadClear.RINGS, RoadClear.RINGS do
			if (gx ~= 0 or gz ~= 0) and not TownSquare.spare(gx, gz) then
				local x0, z0, x1, z1, dx, dz = TownLink.spurXZ(gx * RoadClear.PITCH, gz * RoadClear.PITCH)
				local on = RoadClear.ROAD_W / 2
				line({ { x0, TownLink.TOWN_TOP, z0 }, { x1 + dx * on, TOP, z1 + dz * on } })
			end
		end
	end

	-- The countryside's loops, joins and gorges, then Highvale's streets (a point at each crossing)
	-- and its two avenues.
	local C = Landscape.CITY_LINES
	local avenues = Landscape.CITY_STREET + 2 * #C
	for k, r in Landscape.ROADS do
		if k < Landscape.CITY_STREET or k >= avenues then
			line(land(r), true)
		end
	end
	for _, l in C do
		local a, b = {}, {}
		for _, s in C do
			table.insert(a, { l, Landscape.CITY_Y, s })
			table.insert(b, { s, Landscape.CITY_Y, l })
		end
		line(a)
		line(b)
	end

	-- The highway, on to Velora's streets (but the Raceway's shut ones).
	local U, V = Metro.U_LINES, Metro.V_LINES
	local n = math.ceil((V[1] - Metro.HIGHWAY_FROM) / 40)
	local deck = {}
	for k = 0, n do
		local v = Metro.HIGHWAY_FROM + (V[1] - Metro.HIGHWAY_FROM) * k / n
		local x, z = Metro.toWorld(0, v)
		table.insert(deck, { x, if k == n then Metro.Y else Metro.highwayY(math.min(v, Metro.V0)), z })
	end
	line(deck, true)
	for i, u in U do
		for j, v in V do
			local x, z = Metro.toWorld(u, v)
			for _, d in { { 1, 0 }, { 0, 1 } } do
				local u2, v2 = U[i + d[1]], V[j + d[2]]
				if u2 and v2 and not Metro.closedStep(i, j, d[1], d[2]) then
					local x2, z2 = Metro.toWorld(u2, v2)
					line({ { x, Metro.Y, z }, { x2, Metro.Y, z2 } })
				end
			end
		end
	end

	-- The Badlands and Snowcrest, each with its road out to the Farm Loop.
	line(land(Landscape.SUNDOWN_ROAD), true)
	for _, r in Landscape.DESERT_ROADS do
		line(land(r), true)
	end
	line(land(Landscape.WHITEPINE_ROAD), true)
	for _, r in Landscape.SNOW_ROADS do
		line(land(r), true)
	end

	-- The lantern track to the shack in the south-east woods.
	local track = {}
	for _, p in Landscape.SHACK_TRACK do
		table.insert(track, { p[1], Landscape.sample(p[1], p[2]).h, p[2] })
	end
	line(track, true)

	-- Mango Key's Coast Road, right round.
	local coast = {}
	for _, p in Island.ROAD do
		table.insert(coast, { p.x, p.y, p.z })
	end
	table.insert(coast, coast[1])
	line(coast)

	-- Roads that cross with a point each close by, and ends that stop just short of another road.
	local CELL = 16
	local cells: { [string]: { number } } = {}
	for k = 1, #X do
		local key = `{X[k] // CELL},{Z[k] // CELL}`
		local list = cells[key] or {}
		table.insert(list, k)
		cells[key] = list
	end
	for k = 1, #X do
		if rest and k % 50 == 0 then
			rest()
		end
		local cx, cz = X[k] // CELL, Z[k] // CELL
		for i = -1, 1 do
			for j = -1, 1 do
				for _, m in cells[`{cx + i},{cz + j}`] or {} do
					if m > k and roadOf[m] ~= roadOf[k] and (X[m] - X[k]) ^ 2 + (Z[m] - Z[k]) ^ 2 < 14 * 14 and math.abs(Y[m] - Y[k]) < 5 then
						join(k, m)
					end
				end
			end
		end
	end
	for _, e in ends do
		if rest then
			rest()
		end
		if #near[e] > 1 then
			continue
		end
		local best, bestD, bx, by, bz = nil, Route.ENDS, 0, 0, 0
		for _, s in segs do
			local a, b = s[1], s[2]
			if s[3] == roadOf[e] or a == e or b == e then
				continue
			end
			local dx, dz = X[b] - X[a], Z[b] - Z[a]
			local f = math.clamp(((X[e] - X[a]) * dx + (Z[e] - Z[a]) * dz) / math.max(1e-6, dx * dx + dz * dz), 0, 1)
			local px, pz = X[a] + dx * f, Z[a] + dz * f
			local d = math.sqrt((X[e] - px) ^ 2 + (Z[e] - pz) ^ 2)
			if d < bestD then
				best, bestD, bx, by, bz = s, d, px, Y[a] + (Y[b] - Y[a]) * f, pz
			end
		end
		if best then
			road = best[3]
			local m = node(bx, by, bz)
			join(best[1], m)
			join(m, best[2])
			join(m, e)
		end
	end
	return { x = X, y = Y, z = Z, near = near, segs = segs }
end

local function net(): Net
	if not NET then
		NET = build()
	end
	return NET :: Net
end
Route.net = net
Route._build = build

-- The same, ahead of time and a little at a time (client/GuideMe), so the first GUIDE ME doesn't stop
-- the game while every road in the world is joined up.
function Route.warm(rest: () -> ())
	if not NET then
		local n = build(rest)
		-- (Asked for meanwhile: that one's in use.)
		NET = NET or n
	end
end

-- One town's streets at a time, at the end of the net's lists: { its key, how many points and pieces
-- there were before it, the net's own points it joins }.
type Town = { key: string, n: number, segs: number, joined: { number } }
local TOWN: Town? = nil

-- roads: "tx,tz" tiles, the lane out to the spur among them (server/TownView's "Life" and "Link").
function Route.town(x: number, z: number, roads: { string })
	local ox, oz = plot(x, z)
	local key = if ox then `{ox},{oz}|{table.concat(roads, ";")}` else ""
	if key == "" or (TOWN and TOWN.key == key) then
		return
	end
	local N = net()
	local was = TOWN
	if was then
		for _, m in was.joined do
			for k = #N.near[m], 1, -1 do
				if N.near[m][k] > was.n then
					table.remove(N.near[m], k)
				end
			end
		end
		for _, list in { N.x, N.y, N.z, N.near } :: { { any } } do
			for k = #list, was.n + 1, -1 do
				list[k] = nil
			end
		end
		for k = #N.segs, was.segs + 1, -1 do
			N.segs[k] = nil
		end
	end
	local t: Town = { key = key, n = #N.x, segs = #N.segs, joined = {} }
	TOWN = t
	local at: { [string]: number } = {}
	for _, r in roads do
		local tx, tz = string.match(r, "^(-?%d+),(-?%d+)$")
		if tx and not at[r] then
			local mid = (TownLink.GRID - 1) / 2
			table.insert(N.x, (ox :: number) + ((tonumber(tx) :: number) - mid) * TownLink.TILE)
			table.insert(N.y, TownLink.TOWN_TOP)
			table.insert(N.z, (oz :: number) + ((tonumber(tz) :: number) - mid) * TownLink.TILE)
			table.insert(N.near, {})
			at[r] = #N.x
		end
	end
	for r, a in at do
		local tx, tz = string.match(r, "^(-?%d+),(-?%d+)$")
		for _, d in { { 1, 0 }, { 0, 1 } } do
			local b = at[`{(tonumber(tx) :: number) + d[1]},{(tonumber(tz) :: number) + d[2]}`]
			if b then
				table.insert(N.near[a], b)
				table.insert(N.near[b], a)
				-- (All one road: -1.)
				table.insert(N.segs, { a, b, -1 })
			end
		end
	end
	-- The tile at the edge of its land meets the spur.
	local way = at[(TownLink.entry(ox, oz))]
	if way then
		local sx, sz = TownLink.spurXZ(ox, oz)
		for m = 1, t.n do
			if (N.x[m] - sx) ^ 2 + (N.z[m] - sz) ^ 2 < 1 then
				table.insert(N.near[way], m)
				table.insert(N.near[m], way)
				table.insert(N.segs, { way, m, -1 })
				table.insert(t.joined, m)
			end
		end
	end
end

-- The nearest spot on each of the few nearest roads to (x, z): { segment, x, y, z, how far }.
type Snap = { seg: { number }, x: number, y: number, z: number, d: number }
local SNAPS = 5
local function snaps(x: number, z: number, lands: string): { Snap }
	local N = net()
	local best: { [number]: Snap } = {}
	for _, s in N.segs do
		local a, b = s[1], s[2]
		local ax, az = N.x[a], N.z[a]
		local dx, dz = N.x[b] - ax, N.z[b] - az
		local f = math.clamp(((x - ax) * dx + (z - az) * dz) / math.max(1e-6, dx * dx + dz * dz), 0, 1)
		local px, pz = ax + dx * f, az + dz * f
		local d = (x - px) ^ 2 + (z - pz) ^ 2
		local was = best[s[3]]
		if not was or d < was.d then
			best[s[3]] = { seg = s, x = px, y = N.y[a] + (N.y[b] - N.y[a]) * f, z = pz, d = d }
		end
	end
	local out: { Snap } = {}
	for _, s in best do
		s.d = math.sqrt(s.d)
		table.insert(out, s)
	end
	table.sort(out, function(p, q)
		return p.d < q.d
	end)
	-- (A road on another land is over a cliff or the sea from here, unless it's right by.)
	local keep = {}
	for _, s in out do
		if #keep < SNAPS and (s.d < 40 or Regions.at(s.x, s.z).id == lands) then
			table.insert(keep, s)
		end
	end
	return keep
end

-- ---- The way ---------------------------------------------------------------------------------------

-- Over open ground from a to b (both { x, z }), points STEP apart lying on it; a itself left out.
-- stop: no further than a cliff (true when it met one).
local function wild(out: { { number } }, ax: number, az: number, bx: number, bz: number, stop: boolean?): boolean
	local d = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
	local n = math.max(1, math.ceil(d / Route.STEP))
	for k = 1, n do
		local x, z = ax + (bx - ax) * k / n, az + (bz - az) * k / n
		local y = Route.ground(x, z)
		if stop and k > 1 and math.abs(y - out[#out][2]) > Route.CLIFF then
			return true
		end
		table.insert(out, { x, y, z })
	end
	return false
end

-- Along the net: from any of `from` to any of `to`, the cheapest. The points, or nil, and its cost.
local function along(from: { Snap }, to: { Snap }): ({ { number } }?, number)
	local N = net()
	local START, GOAL = #N.x + 1, #N.x + 2
	local rough = Route.ROUGH
	local function flat(ax: number, az: number, bx: number, bz: number): number
		return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
	end
	-- What leads off the start, and onto the goal: { node, cost, which snap }.
	local first, last = {}, {} :: { [number]: { number } }
	for k, s in from do
		for e = 1, 2 do
			table.insert(first, { s.seg[e], s.d * rough + flat(s.x, s.z, N.x[s.seg[e]], N.z[s.seg[e]]), k })
		end
	end
	for k, s in to do
		for e = 1, 2 do
			local m = s.seg[e]
			local c = s.d * rough + flat(s.x, s.z, N.x[m], N.z[m])
			if not last[m] or c < last[m][1] then
				last[m] = { c, k }
			end
		end
	end
	local cost: { [number]: number } = { [START] = 0 }
	local back: { [number]: number } = {}
	local via: { [number]: number } = {}
	local done: { [number]: boolean } = {}
	-- (A small heap: { cost, node }.)
	local heap: { { number } } = {}
	local function push(c: number, m: number)
		table.insert(heap, { c, m })
		local i = #heap
		while i > 1 and heap[i // 2][1] > heap[i][1] do
			heap[i], heap[i // 2] = heap[i // 2], heap[i]
			i //= 2
		end
	end
	local function pop(): { number }
		local top = heap[1]
		local tail = table.remove(heap) :: { number }
		if #heap > 0 then
			heap[1] = tail
			local i = 1
			while true do
				local c = i * 2
				if c > #heap then
					break
				end
				if c < #heap and heap[c + 1][1] < heap[c][1] then
					c += 1
				end
				if heap[c][1] >= heap[i][1] then
					break
				end
				heap[i], heap[c] = heap[c], heap[i]
				i = c
			end
		end
		return top
	end
	local function offer(m: number, c: number, b: number, k: number?)
		if c < (cost[m] or math.huge) then
			cost[m] = c
			back[m] = b
			if k then
				via[m] = k
			end
			push(c, m)
		end
	end
	for _, f in first do
		offer(f[1], f[2], START, f[3])
	end
	-- (On the same piece of road already: straight along it.)
	local bestC, bestF, bestT = math.huge, 0, 0
	for i, a in from do
		for j, b in to do
			if a.seg == b.seg then
				local c = (a.d + b.d) * rough + flat(a.x, a.z, b.x, b.z)
				if c < bestC then
					bestC, bestF, bestT = c, i, j
				end
			end
		end
	end
	if bestF > 0 then
		cost[GOAL] = bestC
	end
	while #heap > 0 do
		local t = pop()
		local c, m = t[1], t[2]
		if done[m] then
			continue
		end
		if c >= (cost[GOAL] or math.huge) then
			break
		end
		done[m] = true
		local e = last[m]
		if e and c + e[1] < (cost[GOAL] or math.huge) then
			cost[GOAL] = c + e[1]
			back[GOAL] = m
			via[GOAL] = e[2]
		end
		for _, o in N.near[m] do
			if not done[o] then
				offer(o, c + flat(N.x[m], N.z[m], N.x[o], N.z[o]), m)
			end
		end
	end
	local total = cost[GOAL]
	if not total then
		return nil, math.huge
	end
	if not back[GOAL] then
		local a, b = from[bestF], to[bestT]
		return { { a.x, a.y, a.z }, { b.x, b.y, b.z } }, total
	end
	local t = to[via[GOAL]]
	local rev = { { t.x, t.y, t.z } }
	local m = back[GOAL]
	local head = m
	while m ~= START do
		table.insert(rev, { N.x[m], N.y[m], N.z[m] })
		head = m
		m = back[m]
	end
	local s = from[via[head]]
	table.insert(rev, { s.x, s.y, s.z })
	local out = {}
	for k = #rev, 1, -1 do
		local p, q = rev[k], out[#out]
		if not q or math.abs(p[1] - q[1]) + math.abs(p[3] - q[3]) > 1 then
			table.insert(out, p)
		end
	end
	return out, total
end

-- Where the way ends for someone at (x, z): the spot itself, or the ferry when the sea's between.
function Route.stop(x: number, z: number, to: To): (To, boolean)
	local here, there = Regions.at(x, z).id == "island", Regions.at(to.x, to.z).id == "island"
	if here == there then
		return to, false
	end
	local Ferry = shared("Ferry")
	local p = if here then Ferry.portTicket() else Ferry.meridianArrive()
	return { x = p.x, z = p.z }, true
end

-- The way (see the top). Empty when they're there (inside the circle).
function Route.find(x: number, z: number, want: To): ({ { number } }, boolean)
	local to = Route.stop(x, z, want)
	local d = math.sqrt((to.x - x) ^ 2 + (to.z - z) ^ 2)
	local r = to.r or 0
	if d <= math.max(r, 1) then
		return {}, false
	end
	local cliff = false
	local out: { { number } } = { { x, Route.ground(x, z), z } }
	local lands, landt = Regions.at(x, z).id, Regions.at(to.x, to.z).id
	local straight = if d - r <= Route.STRAIGHT then 0 elseif lands == landt and d <= Route.WILD then d * Route.ROUGH else math.huge
	local mid: { { number } }?, c = nil, math.huge
	if straight > 0 then
		mid, c = along(snaps(x, z, lands), snaps(to.x, to.z, landt))
	end
	if mid and c < straight and #mid >= 2 then
		local lane = (shared("Jobs") :: any).lane(mid)
		wild(out, x, z, lane[1][1], lane[1][3])
		for k = 2, #lane do
			table.insert(out, lane[k])
		end
		local e = lane[#lane]
		cliff = wild(out, e[1], e[3], to.x, to.z, true)
	else
		cliff = wild(out, x, z, to.x, to.z, true)
	end
	if r <= 0 then
		return out, cliff
	end
	-- Up to the circle's edge, the first time the way meets it.
	local cut = { out[1] }
	for k = 2, #out do
		local a, b = out[k - 1], out[k]
		if (b[1] - to.x) ^ 2 + (b[3] - to.z) ^ 2 <= r * r then
			-- (Where the piece from a to b crosses it.)
			local dx, dz, ex, ez = b[1] - a[1], b[3] - a[3], a[1] - to.x, a[3] - to.z
			local A, B = math.max(1e-6, dx * dx + dz * dz), ex * dx + ez * dz
			local f = math.clamp((-B - math.sqrt(math.max(0, B * B - A * (ex * ex + ez * ez - r * r)))) / A, 0, 1)
			table.insert(cut, { a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f })
			return cut, false
		end
		table.insert(cut, b)
	end
	return cut, cliff
end

return Route
