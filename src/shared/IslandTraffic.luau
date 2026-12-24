--!strict
-- Mango Key's traffic on the Coast Road (client/IslandLife draws it): island jeeps, beach cars, a
-- camper, tuk-tuks, scooters and the little open-top Port Sol bus, going round the island both ways.
--
-- Plain arithmetic, so the tests can run the traffic for minutes and check it: everyone keeps to
-- their own lane (right-hand traffic) on the asphalt, follows the car in front at a safe gap, slows
-- for the bends, stops for a player on the road ahead (and swings round them if they stay put),
-- and the quick ones pass a slow tuk-tuk or the bus when the other lane is clear far enough ahead.
--
-- The tuk-tuks and the bus aren't game cars: their pieces are here (IslandTraffic.tuktuk and .bus,
-- in shared/FarmProps' piece shape, nose to +z like the car models, on the road at y = 0). The rest
-- are the game's real car models at the traffic's size (client/WorldLife).

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end


local Island = shared("Island")
local Kit = shared("IslandKit")

local IslandTraffic = {}

type Piece = { [string]: any }

IslandTraffic.LANE = 6.2 -- a lane's middle, this far from the road's middle line
IslandTraffic.GAP = 7 -- studs kept between bumpers when stopped
IslandTraffic.HEADWAY = 0.9 -- and seconds behind the car in front on the move
IslandTraffic.PASS_CLEAR = 760 -- the other lane clear this far ahead to start a pass
IslandTraffic.PASS_ABORT = 150 -- ... and a pass given up if something comes within this
IslandTraffic.SIDE = 5 -- studs a second a car eases across between lanes
IslandTraffic.WAIT = 3 -- seconds stopped behind a player before swinging round them
local ACCEL, BRAKE = 9, 22 -- studs/s²
local PULL = 9 -- sideways studs/s² round a bend: a bend of radius r allows √(PULL r)

-- What drives round: `kind` (car: a game model; tuktuk, bus: built here; scooter: a game bike with
-- a rider), the model, its colours, its cruising speed (studs/s), how many (phones: `phone`).
export type Kind = { kind: string, model: string?, colors: { string }, cruise: { number }, count: number, phone: number, half: number }
IslandTraffic.FLEET = {
	{ kind = "car", model = "ridgeback", colors = { "#f4f1e8", "#e8c547", "#2e8b57" }, cruise = { 44, 52 }, count = 2, phone = 1, half = 7.5 },
	{ kind = "car", model = "tusker", colors = { "#e07a3f", "#1e9bb0" }, cruise = { 44, 52 }, count = 2, phone = 1, half = 7.5 },
	{ kind = "car", model = "bug", colors = { "#ff8fb1" }, cruise = { 40, 46 }, count = 1, phone = 1, half = 6 },
	{ kind = "car", model = "woodie", colors = { "#7fd3c4" }, cruise = { 40, 46 }, count = 1, phone = 0, half = 7.5 },
	{ kind = "car", model = "buggy", colors = { "#ffd23f" }, cruise = { 44, 50 }, count = 1, phone = 1, half = 6 },
	{ kind = "car", model = "camper", colors = { "#f6efe0" }, cruise = { 36, 42 }, count = 1, phone = 0, half = 8 },
	{ kind = "tuktuk", colors = { "#ff5c8a", "#19b5a5", "#ffc93c" }, cruise = { 28, 32 }, count = 3, phone = 2, half = 5 },
	{ kind = "bus", colors = { "#5fd3b0" }, cruise = { 26, 30 }, count = 1, phone = 1, half = 11 },
	{ kind = "scooter", model = "zippy", colors = { "#ff7a59", "#7ec8e3" }, cruise = { 34, 40 }, count = 2, phone = 1, half = 3.5 },
} :: { Kind }

-- A driver's seat (studs from the vehicle's pivot on the road; client/WorldLife's Seat shape) for
-- the vehicles built here.
IslandTraffic.SEATS = {
	tuktuk = { x = 0, y = 3.05, z = 0.95, lean = 0.12, thigh = -1.4, knee = 1.5, reach = -1.25, spread = 0.38 },
	bus = { x = -1.6, y = 4.8, z = 7.55, lean = 0.05, thigh = -1.5, knee = 1.5, reach = -1.15, spread = 0.25 },
}

-- ---- The road -----------------------------------------------------------------------------------

local L = Island.ROAD_LENGTH
IslandTraffic.LENGTH = L

-- Which side of the middle line is a +s driver's right (+1: out toward the sea).
local RIGHT = (function()
	local p = Island.ROAD[1]
	return if (-p.tz * p.nx + p.tx * p.nz) >= 0 then 1 else -1
end)()
IslandTraffic.RIGHT = RIGHT

-- The lane offset (out from the road's middle, as Island.alongRoad's n) of a driver going `dir`.
function IslandTraffic.laneOf(dir: number): number
	return RIGHT * dir * IslandTraffic.LANE
end

-- The speed each stretch allows (from its bends, the tightest within LOOK ahead either way), per
-- road point.
local LOOK = 60
local limits: { number } = (function()
	local pts = Island.ROAD
	local n = #pts
	local raw = {}
	for k = 1, n do
		local a, b = pts[(k - 2) % n + 1], pts[k % n + 1]
		local turn = math.abs(math.atan2(a.tx * b.tz - a.tz * b.tx, a.tx * b.tx + a.tz * b.tz))
		local r = if turn > 1e-4 then 2 * Island.ROAD_STEP / turn else 1e6
		raw[k] = math.sqrt(PULL * r)
	end
	local w = math.ceil(LOOK / Island.ROAD_STEP)
	local out = {}
	for k = 1, n do
		local m = math.huge
		for d = -w, w do
			m = math.min(m, raw[(k - 1 + d) % n + 1])
		end
		out[k] = m
	end
	return out
end)()

function IslandTraffic.limit(s: number): number
	local n = #limits
	return limits[math.floor((s % L) / Island.ROAD_STEP) % n + 1]
end

-- How far b is ahead of a going `dir` round the loop (0 .. L).
local function ahead(a: number, b: number, dir: number): number
	return ((b - a) * dir) % L
end
IslandTraffic.ahead = ahead

-- ---- The traffic --------------------------------------------------------------------------------

export type Car = {
	i: number,
	kind: Kind,
	s: number, -- along the road (Island.alongRoad's s)
	dir: number, -- +1 or -1 round
	v: number,
	cruise: number,
	lat: number, -- its offset from the middle line now
	half: number,
	pass: Car?, -- the car it's passing
	round: Block?, -- swinging round a player (where they stood)
	waited: number,
	color: string,
}

-- A player on the road (or anything else the traffic must not drive into): where along it and
-- how far off its middle, and how much room it takes.
export type Block = { s: number, lat: number, half: number }

-- The fleet, spread round the loop: half each way. `phone`: the smaller fleet. `seed` shuffles.
function IslandTraffic.fleet(phone: boolean, seed: number?): { Car }
	-- (A small seeded generator of its own: plain Luau has no Random.)
	local state = (seed or 11) * 7919 + 17
	local function roll(): number
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
	local rng = {
		NextNumber = function(_, a: number, b: number): number
			return a + (b - a) * roll()
		end,
		NextInteger = function(_, a: number, b: number): number
			return math.min(b, a + math.floor(roll() * (b - a + 1)))
		end,
	}
	local list: { Car } = {}
	for _, k in IslandTraffic.FLEET do
		for j = 1, (if phone then k.phone else k.count) do
			local i = #list + 1
			table.insert(list, {
				i = i,
				kind = k,
				s = 0,
				dir = 1,
				v = 0,
				cruise = rng:NextNumber(k.cruise[1], k.cruise[2]),
				lat = 0,
				half = k.half,
				pass = nil,
				waited = 0,
				color = k.colors[(j - 1) % #k.colors + 1],
			})
		end
	end
	-- Interleaved round the loop, alternating directions, evenly spaced (so nobody starts on top of
	-- anybody).
	local n = #list
	local order = {}
	for i = 1, n do
		order[i] = i
	end
	for i = n, 2, -1 do
		local j = rng:NextInteger(1, i)
		order[i], order[j] = order[j], order[i]
	end
	for slot, i in order do
		local c = list[i]
		c.dir = if slot % 2 == 0 then 1 else -1
		c.s = (slot - 0.5) / n * L
		c.lat = IslandTraffic.laneOf(c.dir)
		c.v = c.cruise * 0.6
	end
	return list
end

-- Who or what is nearest ahead of c in the lane it's in now (within `reach`): how far to their
-- back bumper from its front, and how fast they're going its way (oncoming: 0).
local slotTaken: (Car, { Car }, { Block }, number) -> Car?
local function nearestAhead(c: Car, cars: { Car }, blocks: { Block }, lat: number, reach: number): (number, number, Car?)
	local best, bv, who = math.huge, 0, nil
	for _, o in cars do
		-- (One moving across into this lane counts from the moment it starts.)
		local oo = IslandTraffic.laneOf(o.dir)
		local goingTo = if o.pass or o.round then -oo else oo
		if o ~= c and (math.abs(o.lat - lat) < 5.5 or math.abs(goingTo - lat) < 1) then
			local d = ahead(c.s, o.s, c.dir)
			if d < reach and d < L / 2 then
				local gap = d - c.half - o.half
				-- (Something coming the other way: each of them brakes for half the room between.)
				if o.dir ~= c.dir then
					gap = (gap + IslandTraffic.GAP) / 2 - IslandTraffic.GAP / 2
				end
				if gap < best then
					best, bv, who = gap, if o.dir == c.dir then o.v else 0, o
				end
			end
		end
	end
	for _, b in blocks do
		if math.abs(b.lat - lat) < 4.2 then
			local d = ahead(c.s, b.s, c.dir)
			if d < reach and d < L / 2 then
				local gap = d - c.half - b.half
				if gap < best then
					best, bv, who = gap, 0, nil
				end
			end
		end
	end
	return best, bv, who
end
IslandTraffic.nearestAhead = nearestAhead

-- Anything coming the other way (or standing) in the lane at `lat` within `reach` ahead of c.
local function laneBusy(c: Car, cars: { Car }, blocks: { Block }, lat: number, reach: number): boolean
	for _, o in cars do
		if o ~= c and math.abs(o.lat - lat) < 4 then
			local d = ahead(c.s, o.s, c.dir)
			if o.dir ~= c.dir and d < reach then
				return true
			end
			-- (A car of its own going its way in that lane, alongside or just ahead, too.)
			if o.dir == c.dir and (d < 60 or d > L - 30) then
				return true
			end
		end
	end
	for _, b in blocks do
		if math.abs(b.lat - lat) < 5 then
			local d = ahead(c.s, b.s, c.dir)
			if d < reach or d > L - 20 then
				return true
			end
		end
	end
	return false
end

-- A car (or player) alongside c in the lane at `lat`, close enough that it can't move in there.
slotTaken = function(c: Car, cars: { Car }, blocks: { Block }, lat: number): Car?
	for _, o in cars do
		if o ~= c and math.abs(o.lat - lat) < 4.5 then
			local d = ahead(c.s, o.s, c.dir)
			if d > L / 2 then
				d -= L
			end
			local room = o.half + c.half + IslandTraffic.GAP + 6
			-- (One coming up behind faster needs room to slow down for it.)
			if d < 0 and o.dir == c.dir then
				room += math.max(0, o.v - c.v) * 2.5
			end
			if math.abs(d) < room then
				return o
			end
		end
	end
	for _, b in blocks do
		if math.abs(b.lat - lat) < 5 then
			local d = ahead(c.s, b.s, c.dir)
			if d > L / 2 then
				d -= L
			end
			if math.abs(d) < b.half + c.half + IslandTraffic.GAP + 2 then
				return c -- (anything non-nil: a player's there)
			end
		end
	end
	return nil
end

-- One step of everyone's driving (dt seconds).
function IslandTraffic.step(cars: { Car }, blocks: { Block }, dt: number)
	for _, c in cars do
		local own = IslandTraffic.laneOf(c.dir)
		local other = -own
		-- The speed it wants: its cruise, eased off for the bend ahead.
		local want = math.min(c.cruise, IslandTraffic.limit(c.s + c.dir * 20), IslandTraffic.limit(c.s))
		local gap, lv, who = nearestAhead(c, cars, blocks, c.lat, 400)
		-- Passing: a slower car in front, the other lane clear far enough.
		if c.pass then
			local p = c.pass :: Car
			local by = ahead(p.s, c.s, c.dir) -- how far its middle is past theirs
			if by < L / 2 and by > p.half + c.half + IslandTraffic.GAP + 4 then
				-- Past: back in once its own lane is free alongside (a line of slow ones: on past
				-- the next).
				local next = slotTaken(c, cars, blocks, own)
				c.pass = next
			elseif by > L / 2 and L - by > p.half + c.half + IslandTraffic.GAP + 4 and laneBusy(c, cars, blocks, other, IslandTraffic.PASS_ABORT) then
				-- Something's coming before it's level: drop back in behind (if there's room).
				if not slotTaken(c, cars, blocks, own) then
					c.pass = nil
				end
			end
		elseif who and who.dir == c.dir and gap < 30 and who.v > 8 and who.v < c.cruise - 8 and not c.round then
			if not laneBusy(c, cars, blocks, other, IslandTraffic.PASS_CLEAR) and not slotTaken(c, cars, blocks, other) and not slotTaken(c, cars, blocks, 0) then
				c.pass = who
			end
		end
		-- Round a player who stays put on the road in front.
		if c.round then
			local r = c.round :: Block
			local by = ahead(r.s, c.s, c.dir)
			-- (Gone: the player's moved off.)
			local still = false
			for _, bl in blocks do
				if math.abs(ahead(r.s, bl.s, 1) - L / 2) > L / 2 - 8 then
					still = true
				end
			end
			local past = by < L / 2 and by > r.half + c.half + IslandTraffic.GAP + 4
			local coming = not past and laneBusy(c, cars, blocks, other, IslandTraffic.PASS_ABORT)
			if (past or not still or coming) and not slotTaken(c, cars, blocks, own) then
				c.round = nil
				c.waited = 0
			end
		elseif not who and gap < 20 and c.v < 2 then
			c.waited += dt
			if c.waited > IslandTraffic.WAIT and not laneBusy(c, cars, blocks, other, 260) and not slotTaken(c, cars, blocks, other) then
				-- (The block it's stopped for: the nearest ahead in its lane.)
				local best, bb = math.huge, nil
				for _, bl in blocks do
					local d = ahead(c.s, bl.s, c.dir)
					if math.abs(bl.lat - c.lat) < 5 and d < best then
						best, bb = d, bl
					end
				end
				c.round = if bb then { s = bb.s, lat = bb.lat, half = bb.half } else nil
			end
		elseif gap > 30 then
			c.waited = 0
		end
		-- Stuck nose to nose in the other lane: back in as soon as there's room.
		if (c.pass or c.round) and c.v < 1 and math.abs(c.lat - other) < 3 and gap < 30 then
			if not slotTaken(c, cars, blocks, own) then
				c.pass, c.round = nil, nil
			end
		end
		local target = if c.pass or c.round then other else own
		if c.lat ~= target then
			local step = IslandTraffic.SIDE * dt
			c.lat = if math.abs(target - c.lat) <= step then target else c.lat + step * (if target > c.lat then 1 else -1)
			-- (Moving across, it minds what's ahead in both lanes.)
			local g2, v2 = nearestAhead(c, cars, blocks, target, 400)
			local g1, v1 = nearestAhead(c, cars, blocks, c.lat, 400)
			if g2 < g1 then
				gap, lv = g2, v2
			else
				gap, lv = g1, v1
			end
		end
		if c.pass then
			want = math.max(want, math.min(c.cruise + 6, IslandTraffic.limit(c.s)))
		end
		-- Following: no closer than GAP stopped, HEADWAY seconds on the move.
		if gap < math.huge then
			local room = gap - IslandTraffic.GAP
			local follow = if room <= 0 then 0 else lv + room / IslandTraffic.HEADWAY
			-- (And never faster than it could still stop behind them if they stopped as hard as it can.)
			local tau = 0.4
			follow = math.min(follow, -BRAKE * tau + math.sqrt(BRAKE * BRAKE * tau * tau + lv * lv + 2 * BRAKE * math.max(0, room)))
			want = math.min(want, math.max(0, follow))
		end
		if want > c.v then
			c.v = math.min(want, c.v + ACCEL * dt * (1 - 0.6 * c.v / math.max(want, 1)))
		else
			c.v = math.max(want, c.v - BRAKE * dt)
		end
		c.s = (c.s + c.dir * c.v * dt) % L
	end
end

-- Where a car is drawn: its pivot on the road (x, y, z) facing (fx, fz), and its nose-up pitch.
function IslandTraffic.pose(c: Car, latRate: number?): (number, number, number, number, number, number)
	local x, z, y, tx, tz, nx, nz = Island.alongRoad(c.s, c.lat)
	local fx, fz = tx * c.dir, tz * c.dir
	-- Easing across a lane, it's turned a little that way.
	if latRate and latRate ~= 0 and c.v > 1 then
		local k = latRate / c.v
		fx, fz = fx + nx * k, fz + nz * k
		local m = math.sqrt(fx * fx + fz * fz)
		fx, fz = fx / m, fz / m
	end
	local _, _, y1 = Island.alongRoad(c.s + c.dir * 4, c.lat)
	local _, _, y0 = Island.alongRoad(c.s - c.dir * 4, c.lat)
	return x, y, z, fx, fz, math.atan2(y1 - y0, 8)
end

-- A player's position as a Block on the road, or nil if they aren't on (or right by) it.
function IslandTraffic.blockAt(x: number, z: number, half: number): Block?
	local d, side, k = Island.road(x, z, Island.ROAD_HALF + 4)
	if not d then
		return nil
	end
	-- (Along: the nearest road point's s, nudged onto the segment.)
	local p = Island.ROAD[k]
	local along = (x - p.x) * p.tx + (z - p.z) * p.tz
	return { s = (p.s + along) % L, lat = d * side, half = half }
end

-- ---- The tuk-tuk and the bus ---------------------------------------------------------------------

local box, post, rod = Kit.box, Kit.post, Kit.rod
local shade = Kit.shade
local HALF_PI = math.pi / 2

local function wheel(out: { Piece }, n: string, x: number, z: number, r: number, wide: number)
	box(out, n .. "Tyre", "Cylinder", x, r, z, wide, r * 2, r * 2, "#1d1f22", "SmoothPlastic")
	local side = if x < 0 then -1 else 1
	box(out, n .. "Rim", "Cylinder", x + side * (wide / 2 + 0.02), r, z, 0.06, r * 1.15, r * 1.15, "#d9dde2", "Metal")
	box(out, n .. "Hub", "Cylinder", x + side * (wide / 2 + 0.08), r, z, 0.08, r * 0.45, r * 0.45, "#8a9097", "Metal")
end

-- A tuk-tuk: three wheels, a little cab with the driver up front on a saddle, a bench seat behind,
-- a striped canopy on four posts and a fringe round it. About 10 studs long, painted `color`.
function IslandTraffic.tuktuk(color: string): { Piece }
	local out: { Piece } = {}
	local dark = shade(color, 0.72)
	local trim = "#f6f1e4"
	-- Wheels: one up front under the cowl, two at the back.
	wheel(out, "TukFront", 0, 3.4, 0.95, 0.7)
	wheel(out, "TukRearL", -1.95, -2.7, 0.95, 0.7)
	wheel(out, "TukRearR", 1.95, -2.7, 0.95, 0.7)
	-- Chassis: the floor pan, the axle, the fork to the front wheel.
	box(out, "TukFloor", "Block", 0, 1.45, -0.9, 4.2, 0.35, 6.4, "#2b2f33", "Metal")
	box(out, "TukAxle", "Cylinder", 0, 0.95, -2.7, 3.2, 0.3, 0.3, "#3a3f44", "Metal")
	rod(out, "TukFork", { 0, 0.95, 3.4 }, { 0, 2.9, 2.6 }, 0.32, "#3a3f44", "Metal")
	box(out, "TukMudguard", "Block", 0, 2.05, 3.35, 0.95, 0.18, 1.9, color, "SmoothPlastic", { rx = 0.25 })
	-- The cab's nose: a rounded cowl over the fork, the headlamp, the windscreen frame.
	box(out, "TukCowl", "Block", 0, 2.35, 2.35, 2.5, 1.85, 1.3, color, "SmoothPlastic")
	box(out, "TukCowlTop", "Wedge", 0, 3.55, 2.25, 2.5, 0.6, 1.1, color, "SmoothPlastic", { ry = math.pi })
	box(out, "TukLamp", "Cylinder", 0, 2.75, 3.06, 0.2, 0.62, 0.62, "#fff3c4", "Neon", { ry = HALF_PI })
	box(out, "TukLampRim", "Cylinder", 0, 2.75, 3.02, 0.14, 0.78, 0.78, "#c9ced3", "Metal", { ry = HALF_PI })
	box(out, "TukBadge", "Block", 0, 2.05, 3.02, 1.2, 0.28, 0.06, trim, "SmoothPlastic")
	box(out, "TukScreen", "Block", 0, 4.75, 2.05, 2.6, 1.85, 0.08, "#bfe6f2", "Glass", { t = 0.55 })
	post(out, "TukScreenL", -1.33, 3.85, 2.05, 2.0, 0.16, "#2b2f33", "Metal")
	post(out, "TukScreenR", 1.33, 3.85, 2.05, 2.0, 0.16, "#2b2f33", "Metal")
	box(out, "TukBar", "Cylinder", 0, 3.9, 1.65, 2.1, 0.14, 0.14, "#2b2f33", "Metal")
	box(out, "TukGripL", "Cylinder", -1.0, 3.9, 1.65, 0.45, 0.24, 0.24, "#1d1f22", "SmoothPlastic")
	box(out, "TukGripR", "Cylinder", 1.0, 3.9, 1.65, 0.45, 0.24, 0.24, "#1d1f22", "SmoothPlastic")
	-- The driver's saddle on its box, and the cab's sides down to the floor.
	box(out, "TukSaddleBox", "Block", 0, 2.1, 0.95, 1.3, 1.0, 1.5, dark, "SmoothPlastic")
	box(out, "TukSaddle", "Block", 0, 2.75, 0.95, 1.25, 0.32, 1.35, "#3b2a22", "Fabric")
	for _, sd in { -1, 1 } do
		box(out, "TukSide", "Block", sd * 2.05, 2.35, -0.9, 0.16, 1.5, 6.4, color, "SmoothPlastic")
		box(out, "TukStripe", "Block", sd * 2.15, 2.6, -0.9, 0.06, 0.3, 6.4, trim, "SmoothPlastic")
		box(out, "TukSill", "Block", sd * 2.05, 1.6, -0.9, 0.24, 0.24, 6.5, dark, "SmoothPlastic")
		-- The back corner posts and the cab's front ones up to the canopy.
		post(out, "TukPostB", sd * 1.98, 3.05, -3.95, 3.0, 0.2, "#2b2f33", "Metal")
		post(out, "TukPostF", sd * 1.98, 3.05, 0.25, 3.0, 0.2, "#2b2f33", "Metal")
		-- A tail lamp each side.
		box(out, "TukTail", "Block", sd * 1.55, 2.3, -4.18, 0.5, 0.36, 0.1, "#ff3b3b", "Neon")
		-- The rear quarter: the side rises behind the bench, its top edge rolled round.
		box(out, "TukQuarter", "Block", sd * 2.05, 3.65, -3.2, 0.16, 1.1, 1.75, color, "SmoothPlastic")
		box(out, "TukQuarterRoll", "Cylinder", sd * 2.05, 4.2, -3.2, 1.75, 0.3, 0.3, dark, "SmoothPlastic", { ry = HALF_PI })
		-- A grab rail along the bench.
		box(out, "TukRail", "Cylinder", sd * 2.05, 3.75, -1.85, 3.6, 0.12, 0.12, "#c9ced3", "Metal", { ry = HALF_PI })
	end
	-- The back: its panel, the bench and its back.
	box(out, "TukBack", "Block", 0, 2.45, -4.05, 4.25, 1.7, 0.16, color, "SmoothPlastic")
	box(out, "TukBumper", "Block", 0, 1.55, -4.25, 4.0, 0.3, 0.3, "#c9ced3", "Metal")
	box(out, "TukBench", "Block", 0, 2.5, -2.75, 3.75, 0.45, 1.6, "#f2e3c6", "Fabric")
	box(out, "TukBenchBack", "Block", 0, 3.25, -3.7, 3.75, 1.4, 0.4, "#f2e3c6", "Fabric", { rx = -0.12 })
	box(out, "TukBenchBase", "Block", 0, 1.95, -2.75, 3.6, 0.7, 1.4, dark, "SmoothPlastic")
	-- The canopy: a roof in the body's colour with a white stripe, and a fringe round its edge.
	box(out, "TukCanopy", "Block", 0, 6.15, -1.85, 4.6, 0.3, 5.2, color, "SmoothPlastic")
	box(out, "TukCanopyStripe", "Block", 0, 6.31, -1.85, 1.3, 0.04, 5.2, trim, "SmoothPlastic")
	for _, sd in { -1, 1 } do
		box(out, "TukFringe", "Block", sd * 2.32, 5.85, -1.85, 0.06, 0.34, 5.2, trim, "Fabric")
	end
	box(out, "TukFringeF", "Block", 0, 5.85, 0.77, 4.6, 0.34, 0.06, trim, "Fabric")
	box(out, "TukFringeB", "Block", 0, 5.85, -4.47, 4.6, 0.34, 0.06, trim, "Fabric")
	-- A spare wheel on the back, and the mirror.
	box(out, "TukSpare", "Cylinder", 0, 2.85, -4.35, 0.5, 1.4, 1.4, "#1d1f22", "SmoothPlastic", { ry = HALF_PI })
	box(out, "TukSpareHub", "Cylinder", 0, 2.85, -4.62, 0.06, 0.6, 0.6, "#c9ced3", "Metal", { ry = HALF_PI })
	rod(out, "TukMirrorArm", { 1.33, 5.4, 2.05 }, { 1.75, 5.65, 2.15 }, 0.08, "#2b2f33", "Metal")
	box(out, "TukMirror", "Block", 1.85, 5.7, 2.15, 0.36, 0.26, 0.06, "#c9ced3", "Metal")
	return out
end

-- The Port Sol bus: a little open-top island bus with a striped canopy on posts, five rows of
-- benches, rails along both sides, a rounded nose with a grille and lamps, and PORT SOL up front.
-- About 23 studs long.
function IslandTraffic.bus(color: string): { Piece }
	local out: { Piece } = {}
	local dark = shade(color, 0.7)
	local trim = "#fbf7ec"
	local W = 7.2 -- body width
	for _, z in { 6.6, -6.4 } do
		for _, sd in { -1, 1 } do
			wheel(out, if z > 0 then "BusFront" else "BusRear", sd * 3.25, z, 1.45, 1.0)
		end
	end
	-- The body: a lower hull, its skirt, the deck on top, the nose and the tail.
	-- (The hull sits over the wheels; skirts fill between and outside them, so each wheel shows in
	-- its own arch.)
	box(out, "BusHull", "Block", 0, 3.45, 0, W, 1.3, 19.6, color, "SmoothPlastic")
	box(out, "BusStripe", "Block", 0, 3.45, 0, W + 0.08, 0.35, 19.6, trim, "SmoothPlastic")
	for _, z in { { 0.1, 9.0 }, { 9.45, 1.9 }, { -9.0, 1.6 } } do
		box(out, "BusSkirt", "Block", 0, 2.2, z[1], W, 1.2, z[2], color, "SmoothPlastic")
		box(out, "BusSkirtLip", "Block", 0, 1.55, z[1], W + 0.06, 0.18, z[2], dark, "SmoothPlastic")
	end
	box(out, "BusChassis", "Block", 0, 1.9, 0, W - 1.4, 0.5, 19.0, "#2b2f33", "Metal")
	box(out, "BusDeck", "Block", 0, 3.95, -1.0, W - 0.4, 0.3, 16.6, "#b98a5a", "WoodPlanks")
	box(out, "BusNose", "Block", 0, 2.95, 10.75, W - 0.4, 2.7, 2.0, color, "SmoothPlastic")
	box(out, "BusHood", "Wedge", 0, 4.6, 10.55, W - 0.4, 0.6, 1.6, color, "SmoothPlastic")
	box(out, "BusGrille", "Block", 0, 2.75, 11.78, 3.0, 1.2, 0.08, "#2b2f33", "Metal")
	for i = -2, 2 do
		box(out, "BusGrilleBar", "Block", i * 0.55, 2.75, 11.83, 0.1, 1.1, 0.06, "#c9ced3", "Metal")
	end
	box(out, "BusBumperF", "Block", 0, 1.75, 11.9, W, 0.45, 0.4, "#c9ced3", "Metal")
	box(out, "BusBumperB", "Block", 0, 1.75, -9.95, W, 0.45, 0.4, "#c9ced3", "Metal")
	box(out, "BusTail", "Block", 0, 2.8, -9.85, W, 2.0, 0.3, dark, "SmoothPlastic")
	for _, sd in { -1, 1 } do
		box(out, "BusLamp", "Cylinder", sd * 2.55, 3.2, 11.8, 0.16, 0.8, 0.8, "#fff3c4", "Neon", { ry = HALF_PI })
		box(out, "BusLampRim", "Cylinder", sd * 2.55, 3.2, 11.76, 0.1, 1.0, 1.0, "#c9ced3", "Metal", { ry = HALF_PI })
		box(out, "BusTailLamp", "Block", sd * 2.9, 3.2, -10.03, 0.7, 0.45, 0.08, "#ff3b3b", "Neon")
		box(out, "BusArch", "Block", sd * (W / 2 + 0.04), 3.0, 6.6, 0.12, 0.2, 3.2, dark, "SmoothPlastic")
		box(out, "BusArchR", "Block", sd * (W / 2 + 0.04), 3.0, -6.4, 0.12, 0.2, 3.2, dark, "SmoothPlastic")
	end
	-- The driver's cab up front: windscreen, wheel, seat.
	box(out, "BusScreen", "Block", 0, 5.9, 9.55, W - 0.6, 2.4, 0.08, "#bfe6f2", "Glass", { t = 0.55, rx = 0.18 })
	box(out, "BusDash", "Block", 0, 4.55, 9.2, W - 0.6, 0.9, 0.9, "#2b2f33", "SmoothPlastic")
	box(out, "BusWheel", "Cylinder", -1.6, 5.35, 8.6, 0.12, 1.3, 1.3, "#1d1f22", "SmoothPlastic", { ry = HALF_PI, rx = 0.5 })
	rod(out, "BusColumn", { -1.6, 4.6, 9.0 }, { -1.6, 5.3, 8.65 }, 0.16, "#2b2f33", "Metal")
	box(out, "BusDriverSeat", "Block", -1.6, 4.4, 7.6, 1.6, 0.5, 1.5, "#3b2a22", "Fabric")
	box(out, "BusDriverBack", "Block", -1.6, 5.25, 6.85, 1.6, 1.4, 0.3, "#3b2a22", "Fabric")
	-- Five rows of benches, each a cushion, a back and two legs.
	for r = 0, 4 do
		local z = 5.0 - r * 3.05
		box(out, "BusBench", "Block", 0, 4.55, z, W - 1.2, 0.4, 1.3, "#f2e3c6", "Fabric")
		box(out, "BusBenchBack", "Block", 0, 5.35, z - 0.75, W - 1.2, 1.3, 0.25, "#f2e3c6", "Fabric", { rx = -0.1 })
		box(out, "BusBenchLegs", "Block", 0, 4.2, z, W - 1.6, 0.4, 0.3, "#5a5f66", "Metal")
	end
	-- Rails along both sides at waist height, on posts that hold the canopy too.
	for _, sd in { -1, 1 } do
		box(out, "BusRail", "Cylinder", sd * (W / 2 - 0.12), 5.75, -1.3, 15.6, 0.14, 0.14, "#c9ced3", "Metal", { ry = HALF_PI })
		for k = 0, 3 do
			post(out, "BusPost", sd * (W / 2 - 0.12), 4.1, 6.5 - k * 5.0, 5.05, 0.2, "#e8e8e8", "Metal")
		end
	end
	-- The canopy: white and the bus's colour in stripes, a fringe round it, PORT SOL up front.
	local CL = 17.2
	box(out, "BusCanopy", "Block", 0, 9.3, -1.0, W + 0.4, 0.3, CL, trim, "SmoothPlastic")
	for k = -1, 1 do
		box(out, "BusCanopyStripe", "Block", k * 2.5, 9.46, -1.0, 1.25, 0.04, CL, color, "SmoothPlastic")
	end
	for _, sd in { -1, 1 } do
		box(out, "BusFringe", "Block", sd * (W / 2 + 0.23), 9.0, -1.0, 0.06, 0.34, CL, color, "Fabric")
	end
	box(out, "BusFringeB", "Block", 0, 9.0, -9.63, W + 0.4, 0.34, 0.06, color, "Fabric")
	box(out, "BusSign", "Block", 0, 9.95, 7.5, 5.2, 1.0, 0.2, dark, "SmoothPlastic", {
		text = "PORT SOL",
		ry = math.pi,
		both = true,
		tw = 4,
	})
	return Kit.dressSigns(out)
end

-- The pieces of one of the fleet built here (tuktuk, bus), or nil for a game car.
function IslandTraffic.pieces(k: Kind, color: string): { Piece }?
	local out = if k.kind == "tuktuk" then IslandTraffic.tuktuk(color) elseif k.kind == "bus" then IslandTraffic.bus(color) else nil
	if out then
		-- (They're drawn whole wherever they are: one moving model, no near/far split.)
		for _, p in out do
			p.lod = "both"
		end
	end
	return out
end

return IslandTraffic
