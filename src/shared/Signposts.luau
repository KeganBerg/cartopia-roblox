--!strict
-- The road signs that point the way out to the new places (shared/Places): big green overhead
-- signs on a post at the right-hand side of the road, each line a place with its picture and an
-- arrow (straight on, left, right, or bear left/right), the way real motorway signs do it.
--
-- Where they stand, in the order a driver from the towns meets them:
--   1  each road out of the ring road (4): straight on for everything out past the mountains;
--      across the road, facing the other way, "Cartopia Hub" for drivers coming home
--   2  each gorge's end at the Farm Loop (4): left or right, the shorter way round to each place
--   3  each place's turn off the Farm Loop (2 each way in): which side its road leaves on
--   4  Downtown Highvale's streets (6): from both avenues in, the way to the highway out
--   5  the highway (2): out to Velora City, and back to Highvale and the Hub (both before the
--      suburbs' slip roads)
--   6  Snowcrest Peaks (2): to the Coast to Coast race's start arch
--   7  Velora City (9, blue): from the highway's end to the Seaport's ferry to Mango Key
--      (Signposts.ferry; Kegan, 2026-12-28: "how do players from velora find the mango keys?")
-- Secrets get no signs.
--
-- Plain arithmetic (shared/Landscape's roads), so the tests and preview tools can use it;
-- server/Signposts builds them. Each sign: { x, y (the road's top under it), z, dx, dz (the way
-- the drivers who read it go), half (the road's half width: the post stands just past it),
-- rows = { { icon, text, arrow } }, deck (on the highway's raised deck: the post stands beside it,
-- down to the ground) }. arrow: degrees clockwise from straight on (-90 left, 90
-- right, -45 bear left, 45 bear right).

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Landscape = shared("Landscape")
local Metro = shared("Metro")
local Places = shared("Places")

local Signposts = {}

export type Row = { icon: string, text: string, arrow: number }
export type Sign = { x: number, y: number, z: number, dx: number, dz: number, half: number, rows: { Row }, deck: boolean?, small: boolean?, blue: boolean?, post: number? }

Signposts.CLEAR = 17 -- the panel's underside over the road's top (room for the tallest trucks)
Signposts.POST = 5 -- the post stands this far past the road's edge
Signposts.ROW = 5.2 -- a row's height on the panel (studs)
Signposts.WIDTH = 34 -- the panel's width

local HUB: Row = { icon = "⛲", text = "Cartopia Hub", arrow = 0 }
local TOWNS: Row = { icon = "🏠", text = "Towns", arrow = 0 }

-- A point `d` studs along a road (from its first point, or from its last going backwards), the
-- way along it there (unit), and the road's top.
local function along(pts: { { number } }, d: number, fromEnd: boolean?): (number, number, number, number, number)
	local n = #pts
	local i0, i1, step = 1, n, 1
	if fromEnd then
		i0, i1, step = n, 1, -1
	end
	local left = d
	local i = i0
	while i ~= i1 do
		local a, b = pts[i], pts[i + step]
		local seg = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		if seg > 1e-6 and left <= seg then
			local f = left / seg
			local dx, dz = (b[1] - a[1]) / seg, (b[2] - a[2]) / seg
			return a[1] + (b[1] - a[1]) * f, (a[3] or 0) + ((b[3] or 0) - (a[3] or 0)) * f, a[2] + (b[2] - a[2]) * f, dx, dz
		end
		left -= seg
		i += step
	end
	local a, b = pts[i1 - step], pts[i1]
	local seg = math.max(1e-6, math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2))
	return b[1], b[3] or 0, b[2], (b[1] - a[1]) / seg, (b[2] - a[2]) / seg
end
Signposts.along = along

-- Which way (x, z) lies for a driver going (dx, dz): degrees clockwise from straight on, snapped to
-- the sign arrows (0, ±45, ±90). turn: a turn off the road, never straight on.
local function arrowTo(dx: number, dz: number, tx: number, tz: number, turn: boolean?): number
	-- Right of the way (dx, dz) is (-dz, dx) (seen from above, +x right, +z down).
	local ahead = tx * dx + tz * dz
	local right = tx * -dz + tz * dx
	local deg = math.deg(math.atan2(right, ahead))
	local snaps = if turn then { -90, -45, 45, 90 } else { -90, -45, 0, 45, 90 }
	local best, bestD = 0, math.huge
	for _, s in snaps do
		if math.abs(deg - s) < bestD then
			best, bestD = s, math.abs(deg - s)
		end
	end
	return best
end
Signposts.arrowTo = arrowTo

-- The Farm Loop's points (closed: the last is the first) and the length round it to each.
local loop = Landscape.ROADS[Landscape.FARM_ROAD]
local around: { number } = { 0 }
for i = 2, #loop do
	around[i] = around[i - 1] + math.sqrt((loop[i][1] - loop[i - 1][1]) ^ 2 + (loop[i][2] - loop[i - 1][2]) ^ 2)
end
local LOOP_LEN = around[#loop]

local function nearestOnLoop(x: number, z: number): number
	local best, bestD = 1, math.huge
	for i = 1, #loop - 1 do
		local d = (loop[i][1] - x) ^ 2 + (loop[i][2] - z) ^ 2
		if d < bestD then
			best, bestD = i, d
		end
	end
	return best
end

-- Standing at loop point i, which way round is shorter to loop point j: the way along it (unit).
local function wayRound(i: number, j: number): (number, number)
	local fwd = (around[j] - around[i]) % LOOP_LEN
	local a, b = loop[i], loop[i + 1]
	local seg = math.max(1e-6, math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2))
	local tx, tz = (b[1] - a[1]) / seg, (b[2] - a[2]) / seg
	if fwd <= LOOP_LEN / 2 then
		return tx, tz
	end
	return -tx, -tz
end

local function sign(x: number, y: number, z: number, dx: number, dz: number, half: number, rows: { Row }): Sign
	return { x = x, y = y, z = z, dx = dx, dz = dz, half = half, rows = rows }
end

local cache: { Sign }? = nil

function Signposts.all(): { Sign }
	if cache then
		return cache
	end
	local out: { Sign } = {}
	local routes = Places.routes()
	local HALF = Landscape.ROAD_HALF

	-- Everything out past the mountains, straight on.
	-- (A camp only on its own road's signs: Places.routes' road. A far place only on its own turn's.)
	local function ahead(k: number): { Row }
		local rows: { Row } = {}
		for _, r in routes do
			if (not r.camp or r.road == k) and not r.far then
				table.insert(rows, { icon = r.icon, text = r.name, arrow = 0 })
			end
		end
		return rows
	end

	-- 1: the four roads in from the ring road (ROADS[2..5]), from the ring road out. (They're only
	-- ~440 studs to the Country Loop, so one sign each way covers the crossing too.)
	for k = 2, 5 do
		local road = Landscape.ROADS[k]
		local x, y, z, dx, dz = along(road, 120)
		table.insert(out, sign(x, y, z, dx, dz, HALF, ahead(k)))
		-- Coming home, across the road a little further out.
		local hx, hy, hz, hdx, hdz = along(road, 220)
		table.insert(out, sign(hx, hy, hz, -hdx, -hdz, HALF, { HUB, TOWNS }))
	end

	-- 2: the gorges' ends at the Farm Loop (ROADS[FARM_ROAD + 1 .. + 4]).
	for k = Landscape.FARM_ROAD + 1, Landscape.FARM_ROAD + 4 do
		local road = Landscape.ROADS[k]
		local x, y, z, ndx, ndz = along(road, 170, true)
		local dx, dz = -ndx, -ndz -- the way out (towards the road's end)
		local last = road[#road]
		local i = nearestOnLoop(last[1], last[2])
		local rows: { Row } = {}
		for _, r in routes do
			if (r.camp and r.road ~= k - Landscape.FARM_ROAD + 1) or r.far then
				continue
			end
			local j = nearestOnLoop(r.entry[1], r.entry[2])
			local wx, wz = wayRound(i, j)
			table.insert(rows, { icon = r.icon, text = r.name, arrow = if arrowTo(dx, dz, wx, wz) < 0 then -90 else 90 })
		end
		-- Lefts first, like a real sign.
		table.sort(rows, function(a, b)
			return a.arrow < b.arrow
		end)
		table.insert(out, sign(x, y, z, dx, dz, HALF, rows))
	end

	-- 3: each way in off the Farm Loop, from both ways round.
	local entries: { [string]: { x: number, z: number, rows: { { icon: string, text: string, ox: number, oz: number } } } } = {}
	local order: { string } = {}
	for _, r in routes do
		local key = `{math.floor(r.entry[1])},{math.floor(r.entry[2])}`
		if not entries[key] then
			entries[key] = { x = r.entry[1], z = r.entry[2], rows = {} }
			table.insert(order, key)
		end
		table.insert(entries[key].rows, { icon = r.icon, text = r.name, ox = r.out[1], oz = r.out[2] })
	end
	for _, key in order do
		local e = entries[key]
		local i = nearestOnLoop(e.x, e.z)
		for _, way in { 1, -1 } do
			-- 160 studs back round the loop from the turn, facing it.
			local want = (around[i] - way * 160) % LOOP_LEN
			local j = 1
			for q = 1, #loop - 1 do
				if around[q] <= want and around[q + 1] > want then
					j = q
					break
				end
			end
			local a, b = loop[j], loop[j + 1]
			local seg = math.max(1e-6, math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2))
			local dx, dz = way * (b[1] - a[1]) / seg, way * (b[2] - a[2]) / seg
			local rows: { Row } = {}
			for _, row in e.rows do
				table.insert(rows, { icon = row.icon, text = row.text, arrow = arrowTo(dx, dz, row.ox, row.oz, true) })
			end
			table.insert(out, sign(a[1], a[3] or 0, a[2], dx, dz, HALF, rows))
		end
	end

	-- 4: Downtown Highvale's streets, to the highway out at the grid's outer corner.
	local via: { Row } = {}
	for _, r in routes do
		if r.via == "highvale" then
			table.insert(via, { icon = r.icon, text = r.name, arrow = 0 })
		end
	end
	if #via > 0 then
		local lines = Landscape.CITY_LINES
		local inner, outer = lines[1], lines[#lines]
		local first = Landscape.CITY_STREET + 2 * #lines -- the avenues: along x = inner, then along z = inner
		local CITY_HALF = 14 -- the streets' kerb (shared/Downtown KERB)
		for a = 0, 1 do
			local road = Landscape.ROADS[first + a]
			-- On the avenue, heading in: 60 studs before the grid's first crossing.
			local x, y, z, dx, dz = along(road, 60)
			table.insert(out, sign(x, y, z, -dx, -dz, CITY_HALF, via))
			-- Down that line to the outer street, then turn towards the outer corner.
			local inX, inZ = -dx, -dz
			local tx, tz = if a == 0 then inner else outer + 70, if a == 0 then outer + 70 else inner
			-- From the crossing with the outer street to the outer corner.
			local ox, oz = if a == 0 then outer - inner else 0, if a == 0 then 0 else outer - inner
			local ol = math.max(1e-6, math.sqrt(ox * ox + oz * oz))
			local turn: { Row } = {}
			for _, row in via do
				table.insert(turn, { icon = row.icon, text = row.text, arrow = arrowTo(inX, inZ, ox / ol, oz / ol) })
			end
			table.insert(out, sign(tx, Landscape.CITY_Y, tz, inX, inZ, CITY_HALF, turn))
			-- Along the outer street, just before the corner: bear out onto the highway.
			local sx, sz = if a == 0 then outer + 70 else outer, if a == 0 then outer else outer + 70
			local gx, gz = if a == 0 then -1 else 0, if a == 0 then 0 else -1
			local hwX, hwZ = Metro.toWorld(0, Metro.HIGHWAY_FROM + 100)
			local hx, hz = hwX - outer, hwZ - outer
			local hl = math.max(1e-6, math.sqrt(hx * hx + hz * hz))
			local bear: { Row } = {}
			for _, row in via do
				table.insert(bear, { icon = row.icon, text = row.text, arrow = arrowTo(gx, gz, hx / hl, hz / hl) })
			end
			table.insert(out, sign(sx, Landscape.CITY_Y, sz, gx, gz, CITY_HALF, bear))
		end
	end

	-- 5: the highway, out (just past Highvale) and back (before the slip roads, heading home).
	do
		local deck = Metro.HIGHWAY_HALF
		-- (Clear of the suburbs' SUBURBS EXIT gantry at EXIT_FROM - 70 and the slip roads past
		-- EXIT_FROM, where the deck's sides are open: shared/Metro.)
		local exitFrom = Metro.EXIT_FROM or (Metro.HIGHWAY_FROM + 230)
		local v0 = Metro.HIGHWAY_FROM + 60
		local x0, z0 = Metro.toWorld(0, v0)
		local x1, z1 = Metro.toWorld(0, v0 + 10)
		local odx, odz = (x1 - x0) / 10, (z1 - z0) / 10
		local outRows: { Row } = {}
		for _, r in routes do
			if r.via == "highvale" then
				table.insert(outRows, { icon = r.icon, text = r.name, arrow = 0 })
			end
		end
		if #outRows > 0 then
			local hs = sign(x0, Metro.highwayY(v0), z0, odx, odz, deck, outRows)
			hs.deck = true
			table.insert(out, hs)
		end
		local v1 = exitFrom - 35
		local bx, bz = Metro.toWorld(0, v1)
		local back = sign(bx, Metro.highwayY(v1), bz, -odx, -odz, deck, {
			{ icon = "🏬", text = "Downtown Highvale", arrow = 0 },
			HUB,
		})
		back.deck = true
		table.insert(out, back)
	end

	-- 6: the Coast to Coast's start (shared/Places' coastrace): coming up Whitepine Pass, and again on
	-- the lake road past the village's arch, straight on.
	for _, a in Signposts.COAST do
		table.insert(out, sign(a[1], a[2], a[3], a[4], a[5], HALF, { { icon = "🏁", text = "Coast to Coast", arrow = 0 } }))
	end

	cache = out
	return out
end

-- { x, the road's top, z, the way the drivers go }
Signposts.COAST = {
	{ 6682.08, 64.7, -6859.64, 0.84112, 0.54085 },
	{ 6986.45, 70, -7083.28, 0.77142, 0.63633 },
}

-- The way to the Mango Key ferry, from where the highway comes into Velora City to the Seaport's
-- terminal (shared/Harbour): up Velora Ave, left on Mill St, right on Bay Ave, the terminal on the
-- right near its end. Blue, one row, a sign before each turn and one every few blocks between, each
-- where the street has room for it (no tree, lamp, awning or parked car in its way:
-- tools/check/cityfit.mjs), its post on the sidewalk behind the kerb.
Signposts.FERRY = {
	turns = { { 0, 9800 }, { 3420, 9800 }, { 3420, 12732 } }, -- (city frame u, v: Mill St, Bay Ave, the terminal)
	-- { u, v, the way the drivers go (u, v), arrow }
	at = {
		{ 0, 9692, 0, 1, -90 },
		{ 220, 9800, 1, 0, 0 },
		{ 1188, 9800, 1, 0, 0 },
		{ 2360, 9800, 1, 0, 0 },
		{ 3314, 9800, 1, 0, 90 },
		{ 3420, 9989, 0, 1, 0 },
		{ 3420, 11045, 0, 1, 0 },
		{ 3420, 11888, 0, 1, 0 },
		{ 3420, 12608, 0, 1, 45 },
	},
	post = 23, -- the post, from the street's middle
}
function Signposts.ferry(): { Sign }
	local out: { Sign } = {}
	local x0, z0 = Metro.toWorld(0, 0)
	for _, a in Signposts.FERRY.at do
		local x, z = Metro.toWorld(a[1], a[2])
		local x1, z1 = Metro.toWorld(a[3], a[4])
		local s = sign(x, Metro.Y, z, x1 - x0, z1 - z0, Metro.KERB, { { icon = "🏝️", text = "Mango Key Ferry", arrow = a[5] } })
		s.blue, s.post = true, Signposts.FERRY.post
		table.insert(out, s)
	end
	return out
end

-- The small signs at the crossroads between the towns (server/World's road grid): on every road
-- into a crossroads, a sign on a post at the right-hand corner just before it, "Cartopia Hub" with
-- the way to turn for the shortest drive there (2026-12-15 launch polish: a new player driving out
-- of their town had nothing telling them which way the Hub was). Facing the drivers, the panel
-- reaching out over the verge from the post (never over the road).
local RoadClear = shared("RoadClear")
Signposts.SMALL_WIDTH = 26 -- a crossroads sign's panel width
Signposts.SMALL_BACK = 34 -- how far before the crossroads' middle it stands
Signposts.SMALL_OUT = 3 -- the post's spot past the kerb's outer edge
Signposts.SMALL_LOW = 7 -- the panel's underside over the road's top
local GRID_HALF = RoadClear.ROAD_W / 2 + RoadClear.KERB -- a road and its kerbs, from its middle
local gridCache: { Sign }? = nil

-- What a crossroads sign's spot would stand on: anything else in the world beside the grid.
local function crowded(x: number, z: number): boolean
	local TownSquare, TownLink = shared("TownSquare"), shared("TownLink")
	local StuntPark, SoccerField = shared("StuntPark"), shared("SoccerField")
	local MotorRow, HubEvents = shared("MotorRow"), shared("HubEvents")
	local m = 4
	-- Where the old time trials' start gates and boards stood on the world's roads (shared/
	-- TrialRoutes.OLD_GATES; the race moved downtown on 2026-12-15): the signs placed round them keep
	-- their spots.
	local TrialRoutes = shared("TrialRoutes")
	for _, g in TrialRoutes.OLD_GATES do
		if (x - g[1]) ^ 2 + (z - g[2]) ^ 2 < 44 ^ 2 or (x - g[3]) ^ 2 + (z - g[4]) ^ 2 < 30 ^ 2 then
			return true
		end
	end
	return TownLink.covers(x, z, m) or TownSquare.covers(x, z, m) or StuntPark.inside(x, z, m) or SoccerField.covers(x, z, m) or shared("Dragway").covers(x, z, m) or shared("Derby").covers(x, z, m) or shared("Sparkplug").covers(x, z, m) or MotorRow.inside(x, z, m) or HubEvents.onLot(x, z, m) or HubEvents.nearArch(x, z) or RoadClear.onCountry(x, z, m)
end

-- (Each sign's y is 0: server/Signposts stands them on the grid's road top, World's RoadTop.)
function Signposts.grid(): { Sign }
	if gridCache then
		return gridCache
	end
	local out: { Sign } = {}
	local lines = RoadClear.LINES
	local inner = RoadClear.PITCH / 2
	local last = lines[#lines]
	-- Where the hub's spokes meet the ring road round it: from there, the spoke runs in.
	local spokes = { { inner, 0 }, { -inner, 0 }, { 0, inner }, { 0, -inner } }
	local function isLine(v: number): boolean
		for _, l in lines do
			if math.abs(v - l) < 1e-6 then
				return true
			end
		end
		return false
	end
	-- Whether a road leaves the crossroads (cx, cz) going (ex, ez).
	local function exit(cx: number, cz: number, ex: number, ez: number): boolean
		for _, sp in spokes do
			if math.abs(cx - sp[1]) < 1e-6 and math.abs(cz - sp[2]) < 1e-6 then
				-- Along the ring road, or in along the spoke (never back out past the ring).
				if (sp[1] ~= 0 and ex ~= 0) or (sp[2] ~= 0 and ez ~= 0) then
					return (ex * sp[1] + ez * sp[2]) < 0
				end
			end
		end
		if ex ~= 0 then
			return isLine(cz) and math.abs(cx + ex) <= last
		end
		return isLine(cx) and math.abs(cz + ez) <= last
	end
	-- How far round the grid from (x, z) to the hub: to the nearest spoke's foot, then in.
	local function toHub(x: number, z: number): number
		local best = math.huge
		for _, sp in spokes do
			best = math.min(best, math.abs(x - sp[1]) + math.abs(z - sp[2]))
		end
		return best
	end
	local stops: { { number } } = {}
	for _, a in lines do
		for _, b in lines do
			table.insert(stops, { a, b })
		end
	end
	for _, sp in spokes do
		table.insert(stops, sp)
	end
	local ways = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
	for _, c in stops do
		local cx, cz = c[1], c[2]
		for _, w in ways do
			local dx, dz = w[1], w[2]
			-- Drivers arriving going (dx, dz): only along a road that comes in from behind.
			if not exit(cx, cz, -dx, -dz) then
				continue
			end
			-- (Arriving along a spoke from the hub, they've just left it.)
			if math.abs(cx) + math.abs(cz) == inner and (cx * dx + cz * dz) > 0 then
				continue
			end
			-- The way on to the hub: in along the spoke here, else the way that brings the nearest
			-- spoke's foot closest (straight on when it's as good).
			local best, bestCost = nil, math.huge
			for k, e in { { dx, dz }, { dz, -dx }, { -dz, dx } } do
				local ex, ez = e[1], e[2]
				if exit(cx, cz, ex, ez) then
					local cost
					if math.abs(cx) + math.abs(cz) == inner and (cx * ex + cz * ez) < 0 then
						cost = -1
					else
						cost = toHub(cx + ex * 100, cz + ez * 100) + (if k == 1 then 0 else 1)
					end
					if cost < bestCost then
						best, bestCost = e, cost
					end
				end
			end
			if not best then
				continue
			end
			local arrow = arrowTo(dx, dz, best[1], best[2])
			local x, z = cx - dx * Signposts.SMALL_BACK, cz - dz * Signposts.SMALL_BACK
			local s = sign(x, 0, z, dx, dz, GRID_HALF, { { icon = HUB.icon, text = HUB.text, arrow = arrow } })
			s.small = true
			-- Not on anything else beside the road (a town's spur, the stadium's car park...).
			local px, pz = Signposts.smallFrame(s)
			local rx, rz = -dz, dx
			local clear = true
			for t = 0, Signposts.SMALL_WIDTH, 6.5 do
				if crowded(px + rx * t, pz + rz * t) then
					clear = false
					break
				end
			end
			if clear then
				table.insert(out, s)
			end
		end
	end
	gridCache = out
	return out
end

-- A crossroads sign's post (just past the kerb on the drivers' right) and its panel's middle.
function Signposts.smallFrame(s: Sign): (number, number, number, number)
	local rx, rz = -s.dz, s.dx
	local post = s.half + Signposts.SMALL_OUT
	local mid = post + Signposts.SMALL_WIDTH / 2 - 1
	return s.x + rx * post, s.z + rz * post, s.x + rx * mid, s.z + rz * mid
end

-- Whether (x, z) is within `r` of a crossroads sign (its post or panel), so verge trees keep off.
function Signposts.nearSmall(x: number, z: number, r: number): boolean
	for _, s in Signposts.grid() do
		local px, pz = Signposts.smallFrame(s)
		local rx, rz = -s.dz, s.dx
		-- Distance to the segment from the post out along the panel.
		local vx, vz = x - px, z - pz
		local t = math.clamp(vx * rx + vz * rz, 0, Signposts.SMALL_WIDTH)
		local qx, qz = px + rx * t, pz + rz * t
		if (x - qx) ^ 2 + (z - qz) ^ 2 < r * r then
			return true
		end
	end
	return false
end

-- Where a sign's post stands (on the right of the road) and the panel's middle: world x, z.
function Signposts.frame(s: Sign): (number, number, number, number)
	local rx, rz = -s.dz, s.dx -- the drivers' right
	local post = s.post or (s.half + Signposts.POST)
	-- The panel hangs over the right-hand lane(s), its outer edge in line with the road's edge.
	local mid = s.half - Signposts.WIDTH / 2 + 1
	return s.x + rx * post, s.z + rz * post, s.x + rx * mid, s.z + rz * mid
end

return Signposts
