--!strict
-- After Dark's rival races (Kegan's approved plan, 2026-12-24: "Build it as shown"). Five Night
-- Owls, each in their own car, race you from tonight's meet: stop in the drift box (shared/
-- AfterDark.box) and press R on the rival's car waiting beside it. 3, 2, 1, then a sprint round the
-- night city's streets and back to the box. Each Owl is quicker than the last; beat all five and
-- Nova, the crew's leader, races you out from the meet to the top of the highway and back.
--
-- The races are shared/StoryRace's (the same rival driving, checkpoints and clock: server/StoryRace
-- runs them, client/AfterDarkRace draws them), from each spot's box:
--   roof   the Rooftop's street, round downtown's blocks
--   docks  the Seaport's avenue, round the harbour's blocks
--   diner  the diner's frontage road, up onto the highway, in at the city's gate, round its first
--          blocks and back out
-- Nova's: the same way to the city's gate (or straight out of it, from the diner), down the highway
-- to its Highvale end, round, and back.
--
-- Ids "<spot>:<rival>" ("roof:blitz", "diner:nova"); a race is only built when first asked for
-- (shared/Phantom's dense lines are big: 18 of them aren't kept from the start).
--
-- Plain arithmetic: the server, the client and the tests share it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Metro = shared("Metro")
local MetroEdge = shared("MetroEdge")
local CityRoute = shared("CityRoute")
local StoryRace = shared("StoryRace")
local AfterDark = shared("AfterDark")

local AfterDarkRace = {}

local U, V = Metro.U_LINES, Metro.V_LINES

-- ---- Who ----------------------------------------------------------------------------------------
-- The five Night Owls (shared/AfterDark.OWLS: their names, faces, cars and paints) and Nova. A good
-- driver in a car of `pace` PI, `slack` times a perfect run (shared/StoryRace); `need`: the PI that
-- wins driven well (tests/afterdark checks it), shown on the card when you lose in less.
AfterDarkRace.NOVA = {
	id = "nova",
	name = "Nova",
	look = "nova",
	car = "nocturne",
	paint = "#141a3a",
	glow = "#9b5cff",
}
local PACE = {
	blitz = { pace = 45, slack = 1.2, need = 40 },
	vex = { pace = 55, slack = 1.2, need = 50 },
	echo = { pace = 65, slack = 1.2, need = 60 },
	talon = { pace = 75, slack = 1.2, need = 70 },
	shade = { pace = 85, slack = 1.2, need = 80 },
	nova = { pace = 98, slack = 1.15, need = 95 },
}
AfterDarkRace.RIVALS = {} :: { any }
for _, o in AfterDark.OWLS do
	table.insert(AfterDarkRace.RIVALS, o)
end
table.insert(AfterDarkRace.RIVALS, AfterDarkRace.NOVA)
AfterDarkRace.NOVA_IX = #AfterDarkRace.RIVALS

-- ---- Prizes (Kegan's, 2026-12-24) ---------------------------------------------------------------
-- Each Night Owl's first win: 2,000 coins and 120 XP. Each Owl again later: 500 coins and 40 XP,
-- once a night. Beat Nova: the Nocturne, the title LEGEND OF THE NIGHT and 1,000 gems. Street Rep
-- with each paid win (shared/AfterDark.RANKS).
AfterDarkRace.FIRST = { coins = 2000, xp = 120 }
AfterDarkRace.AGAIN = { coins = 500, xp = 40 }
AfterDarkRace.NOVA_PRIZE = { car = "nocturne", title = "Legend of the Night", gems = 1000 }
AfterDarkRace.CAR_NAME = "Nocturne"
AfterDarkRace.REP = { first = 25, again = 10, nova = 50 }

-- Which rival is up (index into RIVALS): the next Owl not yet beaten, in order; then Nova; then
-- the next Owl not yet paid again tonight after the last you raced (all paid: on round, for fun,
-- with Nova among them). beat: Owls beaten (0..5); nova: Nova beaten; paid: bits of the Owls paid
-- again tonight (bit k-1: Owl k); last: the last rival raced (0: none).
function AfterDarkRace.up(beat: number, nova: boolean, paid: number, last: number): number
	local owls = #AfterDark.OWLS
	if beat < owls then
		return beat + 1
	end
	if not nova then
		return AfterDarkRace.NOVA_IX
	end
	local from = if last <= owls then last else 0
	for k = 1, owls do
		local i = (from + k - 1) % owls + 1
		if bit32.band(paid, bit32.lshift(1, i - 1)) == 0 then
			return i
		end
	end
	return last % #AfterDarkRace.RIVALS + 1
end

-- What a win pays (no pay: coins 0): first: the rival's first win; paid: their bit tonight.
function AfterDarkRace.pay(ix: number, first: boolean, paidTonight: boolean): { coins: number, xp: number, rep: number, nova: boolean }
	if ix == AfterDarkRace.NOVA_IX then
		if first then
			return { coins = 0, xp = 0, rep = AfterDarkRace.REP.nova, nova = true }
		end
		return { coins = 0, xp = 0, rep = 0, nova = false }
	end
	if first then
		return { coins = AfterDarkRace.FIRST.coins, xp = AfterDarkRace.FIRST.xp, rep = AfterDarkRace.REP.first, nova = false }
	end
	if not paidTonight then
		return { coins = AfterDarkRace.AGAIN.coins, xp = AfterDarkRace.AGAIN.xp, rep = AfterDarkRace.REP.again, nova = false }
	end
	return { coins = 0, xp = 0, rep = 0, nova = false }
end

-- ---- Where --------------------------------------------------------------------------------------
-- Each spot's box in the city's frame: its middle (u, v) and the way it points (du, dv).
local function boxCity(spot: any): (number, number, number, number)
	local b = spot.box
	local u, v = Metro.toCity(b.x, b.z)
	local au, av = Metro.toCity(b.x + b.dx, b.z + b.dz)
	return u, v, au - u, av - v
end

-- The streets' way from (u, v), facing (du, dv), through each waypoint (city u, v on a street) in
-- turn: corners { { u, v } } (shared/CityRoute.find leg by leg: closed streets are gone round).
local function via(u: number, v: number, du: number, dv: number, stops: { { number } }): { { number } }
	local out = { { u, v } }
	local cu, cv = u, v
	for _, w in stops do
		local snap = CityRoute.snap(w[1], w[2])
		assert(snap, `AfterDarkRace: no street at {w[1]}, {w[2]}`)
		local leg = CityRoute.find(cu, cv, du, dv, { stop = snap } :: any)
		assert(leg, `AfterDarkRace: no way from {cu}, {cv} to {w[1]}, {w[2]}`)
		for k = 2, #leg do
			table.insert(out, leg[k])
		end
		local a, b = out[#out - 1], out[#out]
		du, dv = b[1] - a[1], b[2] - a[2]
		cu, cv = b[1], b[2]
	end
	return out
end

-- Drops repeats and points in a straight line from corners (the legs meet end to end).
local function corners(pts: { { number } }): { { number } }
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

-- The road's top at city (u, v): the city's streets, the highway's deck, or the outskirts' ground
-- (the diner's frontage road and the suburb street).
local function roadY(u: number, v: number): number
	-- (The city's first street runs along its edge: its near lane's just short of V0.)
	if v >= Metro.V0 - Metro.KERB then
		return Metro.Y
	end
	if math.abs(u) <= Metro.HIGHWAY_HALF + 1 then
		return Metro.highwayY(math.max(v, Metro.HIGHWAY_FROM))
	end
	local x, z = Metro.toWorld(u, v)
	return MetroEdge.sample(x, z).h
end

-- A corner list in the world, in the right-hand lane: { x, z, y } (shared/StoryRace's line). With
-- a box: from the box's own middle (its first point) onto the lane.
local function line(pts: { { number } }, box: any?): { { number } }
	local out = {}
	if box then
		table.insert(out, { box.x, box.z, box.y })
	end
	for k, p in CityRoute.lane(pts) do
		-- (From the box: onto the lane over its first stretch, not back to the lane's first point.)
		if k == 1 and box then
			continue
		end
		local u, v = Metro.toCity(p[1], p[3])
		table.insert(out, { p[1], p[3], roadY(u, v) })
	end
	return out
end
local function append(to: { { number } }, from: { { number } })
	for _, q in from do
		table.insert(to, q)
	end
end

-- The highway from the city's gate down to its Highvale end, round, and back up (world { x, z, y }):
-- down in the right-hand lane, round in a wide turn across the deck, up in the other.
AfterDarkRace.TURN_V = Metro.HIGHWAY_FROM + 60 -- where it turns round (the top of the highway)
local function highwayRound(): { { number } }
	local out: { { number } } = {}
	local L, R = CityRoute.LANE, Metro.HIGHWAY_HALF - 6
	local function at(u: number, v: number)
		local x, z = Metro.toWorld(u, v)
		table.insert(out, { x, z, Metro.highwayY(math.max(v, Metro.HIGHWAY_FROM)) })
	end
	local v0, v1 = Metro.V0 - 10, AfterDarkRace.TURN_V
	-- (Going -v the right-hand lane is +u: CityRoute.lane's right of (du, dv) is (-dv, du).)
	local n = math.ceil((v0 - v1) / 20)
	for i = 0, n do
		local v = v0 + (v1 - v0) * i / n
		-- (Out to the deck's side over the last 40 studs, for the wide turn.)
		local f = math.clamp((v1 + 40 - v) / 40, 0, 1)
		at(L + (R - L) * f, v)
	end
	for i = 1, 11 do
		local a = math.pi * i / 12
		at(R * math.cos(a), v1 - R * math.sin(a))
	end
	for i = 0, n do
		local v = v1 + (v0 - v1) * i / n
		local f = math.clamp((v1 + 40 - v) / 40, 0, 1)
		at(-(L + (R - L) * f), v)
	end
	return out
end

-- The diner's way out to the highway and in at the city's gate (corners, city u, v), from its box:
-- up the frontage road to the suburb street, along it onto the highway's side, up into the city.
local SUBURB_V = Metro.V0 - Metro.EDGE - MetroEdge.STREET -- (MetroEdge: STREET out from the city's ground)
local function dinerOut(u: number, v: number): { { number } }
	return { { u, v }, { u, SUBURB_V }, { 0, SUBURB_V }, { 0, Metro.V0 } }
end
local function dinerBack(u: number, v: number): { { number } }
	return { { 0, Metro.V0 }, { 0, SUBURB_V }, { u, SUBURB_V }, { u, v } }
end

-- Each Owl's loop of waypoints from each spot (city u, v crossings; the box's own street first, so
-- it sets off ahead), bigger for each. The diner's are inside the city's gate.
local ROUTES: { [string]: { { { number } } } } = {
	roof = {
		{ { U[8], V[4] }, { U[8], V[5] }, { U[7], V[5] }, { U[7], V[4] } },
		{ { U[9], V[4] }, { U[9], V[5] }, { U[7], V[5] }, { U[7], V[4] } },
		{ { U[9], V[4] }, { U[9], V[6] }, { U[7], V[6] }, { U[7], V[4] } },
		{ { U[10], V[4] }, { U[10], V[6] }, { U[6], V[6] }, { U[6], V[4] } },
		{ { U[10], V[4] }, { U[10], V[3] }, { U[6], V[3] }, { U[6], V[6] }, { U[8], V[6] }, { U[8], V[4] } },
	},
	docks = {
		{ { U[18], V[10] }, { U[17], V[10] }, { U[17], V[9] }, { U[18], V[9] } },
		{ { U[18], V[10] }, { U[16], V[10] }, { U[16], V[9] }, { U[18], V[9] } },
		{ { U[18], V[10] }, { U[16], V[10] }, { U[16], V[8] }, { U[18], V[8] } },
		{ { U[18], V[10] }, { U[15], V[10] }, { U[15], V[8] }, { U[18], V[8] } },
		{ { U[18], V[10] }, { U[14], V[10] }, { U[14], V[7] }, { U[17], V[7] }, { U[17], V[9] }, { U[18], V[9] } },
	},
	diner = {
		{ { U[10], V[2] }, { U[9], V[2] }, { U[9], V[1] } },
		{ { U[10], V[3] }, { U[9], V[3] }, { U[9], V[1] } },
		{ { U[10], V[3] }, { U[8], V[3] }, { U[8], V[1] } },
		{ { U[10], V[4] }, { U[8], V[4] }, { U[8], V[1] } },
		{ { U[10], V[4] }, { U[7], V[4] }, { U[7], V[2] }, { U[9], V[2] }, { U[9], V[1] } },
	},
}

-- Where the rival's car waits by the box (shared/StoryRace's carSide: studs to the box's left;
-- negative: to its right; carAlong: ahead of its middle), in the street's other lane (the docks'
-- box is in the lane by the harbour and its left is the sidewalk, so theirs waits to its right; the
-- diner's frontage road is narrow: theirs waits just behind the box, to its left).
local CAR_SIDE = { roof = 13, docks = -11, diner = 6 }
local CAR_ALONG = { roof = 2, docks = 2, diner = -24 }

AfterDarkRace.NOVA_IN = 120 -- the docks' Nova race finishes this far in past the city's gate
local NOVA_IN = AfterDarkRace.NOVA_IN

local function build(spot: any, ix: number): any
	local rival = AfterDarkRace.RIVALS[ix]
	local p = PACE[rival.id]
	local b = spot.box
	local bu, bv, du, dv = boxCity(spot)
	local world: { { number } }
	if ix == AfterDarkRace.NOVA_IX then
		-- Out to the city's gate, round the top of the highway, back to the box.
		if spot.id == "diner" then
			-- (Up into the city round its blocks, back out at the gate and down the highway.)
			local legs = dinerOut(bu, bv)
			local city = corners(via(0, Metro.V0, 0, 1, { { U[10], V[3] }, { U[8], V[3] }, { U[8], V[1] }, { U[10], V[1] } }))
			for k = 2, #city do
				table.insert(legs, city[k])
			end
			table.insert(legs, { 0, Metro.V0 - 10 })
			world = line(corners(legs), b)
			append(world, highwayRound())
			-- (Up the highway's other lane to the suburb street, along it and down to the box.)
			append(world, line({ { 0, Metro.V0 - 10 }, { 0, SUBURB_V }, { bu, SUBURB_V }, { bu, bv } }))
		else
			-- (Off ahead first, as the Owls do, then the way to the gate.)
			local out = corners(via(bu, bv, du, dv, { ROUTES[spot.id][1][1], { U[10], V[1] } }))
			table.insert(out, { 0, Metro.V0 - 10 })
			world = line(corners(out), b)
			append(world, highwayRound())
			local back = { { 0, Metro.V0 - 10 } }
			if spot.id == "docks" then
				-- (From the docks, the far side of the city: the finish is back in through the gate.)
				table.insert(back, { 0, Metro.V0 + NOVA_IN })
			else
				for _, q in via(0, Metro.V0, 0, 1, { { bu - du * 60, bv - dv * 60 }, { bu, bv } }) do
					table.insert(back, q)
				end
			end
			append(world, line(corners(back)))
		end
	else
		local stops = table.clone(ROUTES[spot.id][ix])
		if spot.id == "diner" then
			local legs = dinerOut(bu, bv)
			local city = corners(via(0, Metro.V0, 0, 1, stops))
			for k = 2, #city do
				table.insert(legs, city[k])
			end
			for _, q in dinerBack(bu, bv) do
				table.insert(legs, q)
			end
			world = line(corners(legs), b)
		else
			-- (And back to the box: to its street behind it, then up to it.)
			table.insert(stops, { bu - du * 60, bv - dv * 60 })
			table.insert(stops, { bu, bv })
			world = line(corners(via(bu, bv, du, dv, stops)), b)
		end
	end
	return StoryRace.build({
		id = `{spot.id}:{rival.id}`,
		quest = "",
		name = string.upper(rival.name),
		rival = rival.id,
		car = rival.car,
		color = rival.paint,
		pace = p.pace,
		slack = p.slack,
		need = p.need,
		laps = 1,
		line = world,
		carSide = CAR_SIDE[spot.id],
		carAlong = CAR_ALONG[spot.id],
		giverSide = 0,
		ground = function(x: number, z: number): number
			local u, v = Metro.toCity(x, z)
			return roadY(u, v)
		end,
	})
end

-- The races by id, built when first asked for ("roof:blitz"; nil for an unknown one).
AfterDarkRace.byId = setmetatable({}, {
	__index = function(t: any, id: any): any
		if type(id) ~= "string" then
			return nil
		end
		local s, r = string.match(id, "^(%a+):(%a+)$")
		local spot = s and AfterDark.byId[s]
		if not spot then
			return nil
		end
		for ix, rv in AfterDarkRace.RIVALS do
			if rv.id == r then
				local race = build(spot, ix)
				rawset(t, id, race)
				return race
			end
		end
		return nil
	end,
}) :: { [string]: any }

function AfterDarkRace.id(spot: any, ix: number): string
	return `{spot.id}:{AfterDarkRace.RIVALS[ix].id}`
end

-- Which rival a race id is (index into RIVALS), or nil.
function AfterDarkRace.rivalOf(id: string): number?
	local r = string.match(id, ":(%a+)$")
	for ix, rv in AfterDarkRace.RIVALS do
		if rv.id == r then
			return ix
		end
	end
	return nil
end

return AfterDarkRace
