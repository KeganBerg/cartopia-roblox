--!nocheck
-- Tests for the Phantom of the Highway (shared/Phantom, shared/SideQuests "phantom", server/Phantom):
-- the three routes keep to the roads and grow longer and harder, their checkpoints sit on the way,
-- the Phantom's pace is fair (a quick car driven well beats it, a slow one doesn't), the memorials
-- stand clear by the roads, the server only starts a race at midnight from the box and keeps the
-- clock honestly, and the chain plays through on the server's rules.

local Quests = require("../src/shared/SideQuests")
local Phantom = require("../src/shared/Phantom")
local Landscape = require("../src/shared/Landscape")
local Metro = require("../src/shared/Metro")
local Downtown = require("../src/shared/Downtown")
local QuestProps = require("../src/shared/QuestProps")
local RollOdds = require("../src/shared/RollOdds")
local Server = require("../src/server/SideQuests")
local Races = require("../src/server/Phantom")

local q = Quests.byId.phantom

local function memoryStore()
	local saved = {}
	return {
		GetAsync = function(_, key)
			return saved[key]
		end,
		UpdateAsync = function(_, key, fn)
			saved[key] = fn(saved[key])
			return saved[key]
		end,
	}
end

-- A car driving route k as a perfect driver in a car of this PI would (Phantom.profile), t seconds
-- after GO: where it is.
local function driver(k, pi)
	local r = Phantom.ROUTES[k]
	local s, t, total = Phantom.profile(r.path, pi)
	return function(time)
		if time >= total then
			local e = r.path[#r.path]
			return e[1], e[2], true
		end
		local i = 1
		while t[i + 1] and t[i + 1] <= time do
			i += 1
		end
		local a, b = r.path[i], r.path[math.min(#r.path, i + 1)]
		local f = if t[i + 1] and t[i + 1] > t[i] then (time - t[i]) / (t[i + 1] - t[i]) else 0
		local _ = s
		return a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, false
	end, total
end

-- Races route k at this PI through server/Phantom from the start box (a look every 0.1 s).
local function race(k, pi)
	local srv = Races.new()
	local bx, _, bz = Phantom.box()
	local now = 1000
	local e = srv:flash(1, now, { step = Phantom.RACE_STEP + k - 1, midnight = true, night = 5, car = { id = 1, x = bx, z = bz, speed = 0, driving = true } })
	assert(e and e.op == "count" and e.k == k, `race {k} didn't start: {e and e.why}`)
	local at = driver(k, pi)
	local got = {}
	local cps = 0
	for tick = 1, 3000 do
		now = 1000 + tick * 0.1
		local t = now - e.goAt
		local x, z
		if t < 0 then
			x, z = bx, bz
		else
			x, z = at(t)
		end
		local out, wins = srv:step({ [1] = { id = 1, x = x, z = z, speed = 50, driving = true } }, now)
		for _, ev in out[1] or {} do
			if ev.op == "cp" then
				cps += 1
			else
				table.insert(got, ev)
			end
		end
		if #wins > 0 then
			assert(wins[1][2] == k, "the win's race")
		end
		if #got > 0 then
			break
		end
	end
	return got[1], cps
end

return function(test)
	test("phantom: nine steps, the sighting by night, the races each need their win", function()
		assert(q and q.secret and #q.steps == 9, "the quest")
		assert(q.steps[1].needs == "Night", "the sighting is at night")
		for k = 1, 3 do
			assert(q.steps[Phantom.RACE_STEP + k - 1].needs == Phantom.KEYS[k], `race {k}'s step`)
		end
		assert(q.steps[9].needs == Phantom.KEYS[3], "its car after the third win")
		assert(q.title == "Ghost Racer" and q.prize.car == "hwyphantom" and q.prize.aura == "spectre", "the prize")
		assert(q.prize.car ~= "phantom", "Funland's car id")
		local aura
		for _, a in RollOdds.SECRET_AURAS do
			if a.id == "spectre" then
				aura = a
			end
		end
		assert(aura and aura.luck == 1.75, "the Spectre aura")
		-- The sighting's spot is on the highway; the memorials' steps at the memorials.
		local s = q.steps[1]
		assert(Phantom.nearHighway(s.x, s.z), "the sighting's on the highway")
		local sp = Phantom.spots()
		for i, id in { "rosa", "ray", "lucy", "danny" } do
			local st = q.steps[i + 1]
			assert(st.x == sp[id].x and st.z == sp[id].z, `{id}'s step`)
		end
	end)

	test("phantom: every route keeps to the roads, longer and harder each night", function()
		local last = 0
		for k, r in Phantom.ROUTES do
			assert(r.length > last + 800, `route {k} isn't longer`)
			last = r.length
			assert(k == 1 or r.pace > Phantom.ROUTES[k - 1].pace, `route {k} isn't harder`)
			for i, p in r.path do
				local onHighway = Phantom.nearHighway(p[1], p[2], -2)
				local d = Landscape.sample(p[1], p[2]).road
				assert(onHighway or d < Landscape.ROAD_HALF - 2, `route {k} point {i} ({p[1]}, {p[2]}) is {d} off the road`)
			end
			-- Its start on the highway by the box, every checkpoint on its way.
			local x0, z0 = r.path[1][1], r.path[1][2]
			local wx, _, wz = Phantom.waitAt()
			assert((x0 - wx) ^ 2 + (z0 - wz) ^ 2 < 4, `route {k} starts where the Phantom waits`)
			local prev = { x0, z0 }
			for i, cp in r.cps do
				local near = math.huge
				for _, p in r.path do
					near = math.min(near, (p[1] - cp[1]) ^ 2 + (p[2] - cp[3]) ^ 2)
				end
				assert(math.sqrt(near) < Phantom.RADIUS - 8, `route {k} checkpoint {i} is off its way`)
				local gap = math.sqrt((cp[1] - prev[1]) ^ 2 + (cp[3] - prev[2]) ^ 2)
				assert(gap <= Phantom.CHECK_EVERY + 40, `route {k} checkpoint {i} is {gap} from the last`)
				prev = { cp[1], cp[3] }
				assert(math.abs(cp[4] ^ 2 + cp[5] ^ 2 - 1) < 1e-6, "a checkpoint's way")
			end
			local e = r.path[#r.path]
			local f = r.cps[#r.cps]
			assert((e[1] - f[1]) ^ 2 + (e[2] - f[3]) ^ 2 < 10 * 10, `route {k}'s finish ring is at its end`)
			-- The race step's spot is its finish.
			local st = q.steps[Phantom.RACE_STEP + k - 1]
			assert((st.x - e[1]) ^ 2 + (st.z - e[2]) ^ 2 < 1, `race {k}'s step is at its finish`)
		end
	end)

	test("phantom: its pace is fair: a quick car driven well beats it, a slow one doesn't", function()
		for k, r in Phantom.ROUTES do
			local _, _, quick = Phantom.profile(r.path, 100)
			local _, _, slow = Phantom.profile(r.path, 40)
			assert(quick < r.time * 0.94, `route {k}: a PI 100 car only just wins ({quick} vs {r.time})`)
			assert(slow > r.time, `route {k}: a PI 40 car wins ({slow} vs {r.time})`)
			-- The Phantom moves along its way, never jumping.
			local px, _, pz = Phantom.at(k, 0)
			for t = 0.1, r.time + 1, 0.1 do
				local x, _, z = Phantom.at(k, t)
				local d = math.sqrt((x - px) ^ 2 + (z - pz) ^ 2)
				assert(d < 160 * 0.1 + 1, `route {k} jumps {d} at {t}`)
				px, pz = x, z
			end
		end
	end)

	test("phantom: the memorials stand clear by the roads, Danny's against the highway's barrier", function()
		local sp = Phantom.spots()
		for _, id in { "ray", "lucy" } do
			local s = sp[id]
			local sample = Landscape.sample(s.x, s.z)
			assert(sample.road > Landscape.ROAD_HALF + 6 and sample.road < 60, `{id} is {sample.road} from the road`)
			assert(math.abs(sample.h - s.y) < 1, `{id} isn't on the ground`)
			assert(not Landscape.inRock(s.x, s.z, 4), `{id} is in the rock`)
		end
		-- Rosa on Highvale's sidewalk: off the street, clear of its lamps, benches and trees.
		local r = sp.rosa
		assert(Downtown.inside(Landscape, r.x, r.z), "Rosa's in Highvale")
		assert(Landscape.sample(r.x, r.z).road > Landscape.ROAD_HALF + 1, "Rosa's on the street")
		for _, p in Downtown.props(Landscape) do
			local d = math.sqrt((p.x - r.x) ^ 2 + (p.z - r.z) ^ 2)
			assert(d > 6, `Rosa's by a {p.name} ({d})`)
		end
		-- Danny's on the deck against the barrier, out of the lanes.
		local d = sp.danny
		local u = Metro.toCity(d.x, d.z)
		assert(math.abs(u) > Metro.HIGHWAY_HALF - 4 and math.abs(u) < Metro.HIGHWAY_HALF - 1.4, `Danny's at u {u}`)
		-- Each faces its road (its plaque's side, -v).
		for id, s in sp do
			local fx, fz = -math.sin(s.yaw), -math.cos(s.yaw)
			local toRoad = if id == "danny" then { Metro.toWorld(0, select(2, Metro.toCity(s.x, s.z))) } else nil
			if toRoad then
				local dx, dz = toRoad[1] - s.x, toRoad[2] - s.z
				assert(fx * dx + fz * dz > 0, "Danny's faces the road")
			end
		end
		-- The QuestProps groups: one per memorial, there for everyone, a sane number of pieces.
		local groups = QuestProps.build("summer")
		local n = 0
		for _, g in groups do
			if g.quest == "phantom" then
				n += 1
				assert(g.lo == 0 and g.hi == Quests.DONE, "always there")
				assert(#g.pieces > 40 and #g.pieces <= 140, `{g.id}: {#g.pieces} pieces`)
			end
		end
		assert(n == 4, `{n} memorials`)
	end)

	test("phantom: a race starts only at midnight, stopped in the box, once a night", function()
		local srv = Races.new()
		local bx, _, bz = Phantom.box()
		local car = { id = 1, x = bx, z = bz, speed = 0, driving = true }
		assert(srv:flash(1, 0, { step = 5, midnight = true, night = 1, car = car }) == nil, "before the races")
		assert(srv:flash(1, 0, { step = 6, midnight = false, night = 1, car = car }).why == "night", "not midnight")
		assert(srv:flash(1, 0, { step = 7, midnight = true, night = 4, wonNight = 4, car = car }).why == "won", "won tonight")
		assert(srv:flash(1, 0, { step = 6, midnight = true, night = 1, car = { id = 1, x = bx + 80, z = bz, speed = 0, driving = true } }).why == "box", "out of the box")
		assert(srv:flash(1, 0, { step = 6, midnight = true, night = 1, car = { id = 1, x = bx, z = bz, speed = 40, driving = true } }).why == "box", "rolling")
		assert(srv:flash(1, 0, { step = 6, midnight = true, night = 1, car = { id = 1, x = bx, z = bz, speed = 0, driving = false } }).why == "car", "on foot")
		local e = srv:flash(1, 0, { step = 7, midnight = true, night = 5, wonNight = 4, car = car })
		assert(e.op == "count" and e.k == 2, "race 2")
		-- Leaving the box before GO: a false start.
		local out = srv:step({ [1] = { id = 1, x = bx + 90, z = bz, speed = 30, driving = true } }, 1)
		assert(out[1][1].op == "cancel" and out[1][1].why == "false", "false start")
		assert(not srv:racing(1), "off after a false start")
	end)

	test("phantom: a quick car wins each race, a slow one loses, warping is caught", function()
		for k = 1, 3 do
			local e, cps = race(k, 100)
			assert(e and e.op == "won", `race {k} at PI 100: {e and e.op}`)
			assert(cps == #Phantom.ROUTES[k].cps - 1, `race {k}: {cps} checkpoints`)
			assert(e.ms < e.ghost, "won on time")
			local l = race(k, 35)
			assert(l and l.op == "lost", `race {k} at PI 35: {l and l.op}`)
		end
		-- A warp mid-race.
		local srv = Races.new()
		local bx, _, bz = Phantom.box()
		local e = srv:flash(1, 0, { step = 6, midnight = true, night = 1, car = { id = 1, x = bx, z = bz, speed = 0, driving = true } })
		srv:step({ [1] = { id = 1, x = bx, z = bz, speed = 0, driving = true } }, e.goAt + 0.1)
		local out = srv:step({ [1] = { id = 1, x = bx + 2000, z = bz, speed = 0, driving = true } }, e.goAt + 0.2)
		assert(out[1][1].why == "warp", "a warp")
	end)

	test("phantom: played through on the server's rules", function()
		local sq = Server.new(memoryStore(), function()
			return true
		end)
		sq:load(1)
		local p = sq.progress[1]
		local night = { on = false, id = 99, mid = false }
		local function go(k)
			local s = q.steps[k]
			return sq:touch(1, s.x, s.z, s.y + 3, Server.flags(sq.progress[1], false, false, false, false, sq.state[1], night))
		end
		-- By day it isn't there.
		go(1)
		assert((p.phantom or 0) == 0, "seen by day")
		night.on = true
		go(1)
		assert(p.phantom == 2, `after the sighting: {p.phantom}`)
		for k = 2, 5 do
			go(k)
		end
		assert(p.phantom == 6, `the memorials: on {p.phantom}`)
		-- A race's finish counts only once it's won.
		go(6)
		assert(p.phantom == 6, "the finish without the win")
		for k = 1, 3 do
			sq:mark(1, Phantom.KEYS[k], 1)
			go(Phantom.RACE_STEP + k - 1)
		end
		assert(p.phantom == 9, `the races: on {p.phantom}`)
		go(9)
		assert(p.phantom == Quests.DONE, `finished on {p.phantom}`)
	end)
end
