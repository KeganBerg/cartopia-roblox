--!nocheck
-- Tests for races whose player the server sees late (server/RacePasses): Kegan's Seaport Sprint
-- stuck at "0/28" (2026-12-28). A car is driven round each course while its place and its device's
-- reports reach the server late, held up and then all at once, or not at all; the race must count
-- every checkpoint, end, and give the time really driven. And reports alone win nothing.

local Phantom = require("../src/shared/Phantom")
local SR = require("../src/shared/StoryRace")
local ADR = require("../src/shared/AfterDarkRace")
local Island = require("../src/shared/IslandRaces")
local Story = require("../src/server/StoryRace")
local PhantomServer = require("../src/server/Phantom")
local IslandServer = require("../src/server/IslandRaces")

local Trials = require("../src/server/Trials")
local TrialRoutes = require("../src/shared/TrialRoutes")
local HubRace = require("../src/server/HubRace")
local HubEvents = require("../src/shared/HubEvents")
local HubCircuit = require("../src/shared/HubCircuit")
local Raceway = require("../src/shared/Raceway")
local RacePasses = require("../src/server/RacePasses")

local ME = 7

-- Drives `path` ({ x, z, y } from the line to the finish) as a car of this PI would, from GO at
-- `goAt`. net(t, kind): when what's sent at t ("place" or "pass") reaches the server (nil: never).
-- Returns the last event, the last "cp" that came, and the time really driven (s).
local function run(server, path, cps, radius, goAt, pi, net, o)
	o = o or {}
	local _, ts, total = Phantom.profile(path, pi)
	local function at(t)
		if t <= 0 then
			return path[1][1], path[1][2]
		end
		if t >= total then
			-- (On past the line, the way it was going.)
			local a, b = path[#path - 1], path[#path]
			local l = math.max(math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2), 1e-6)
			local d = math.min((t - total) * 40, 300)
			return b[1] + (b[1] - a[1]) / l * d, b[2] + (b[2] - a[2]) / l * d
		end
		local i = 1
		while ts[i + 1] < t do
			i += 1
		end
		local f = (t - ts[i]) / math.max(ts[i + 1] - ts[i], 1e-9)
		return path[i][1] + (path[i + 1][1] - path[i][1]) * f, path[i][2] + (path[i + 1][2] - path[i][2]) * f
	end
	local mail = {} -- { when, kind, ... }
	local function post(t, kind, a, b)
		local when = net(t - goAt, kind)
		if when then
			table.insert(mail, { goAt + when, kind, a, b })
		end
	end
	local watched, cpsSeen, last, truth = 0, 0, nil, nil
	local sx, sz = at(0)
	local lx, lz = sx, sz
	local step = 1 / 30
	for n = 0, math.ceil((total + 40) / step) do
		local now = goAt + n * step
		local x, z = at(now - goAt)
		if n % 2 == 0 then
			post(now, "place", x, z)
		end
		for i = watched + 1, math.min(watched + 2, #cps) do
			local onward = i == watched + 1 or (x - lx) * cps[i][4] + (z - lz) * cps[i][5] > 0
			if onward and (cps[i][1] - x) ^ 2 + (cps[i][3] - z) ^ 2 < (radius - 2) ^ 2 then
				watched = i
				if not o.silent then
					post(now, "pass", i, now)
				end
				if i == #cps then
					truth = now - goAt
				end
				break
			end
		end
		lx, lz = x, z
		local rest = {}
		for _, m in mail do
			if m[1] > now then
				table.insert(rest, m)
			elseif m[2] == "place" then
				sx, sz = m[3], m[4]
			else
				server:pass(ME, m[3], m[4], now)
			end
		end
		mail = rest
		if n % 3 == 0 then
			local out, done = server:step({ [ME] = { id = ME, x = sx, z = sz, speed = 40, driving = true } }, now)
			for _, e in out[ME] or {} do
				if e.op == "cp" then
					-- (One may be made up by the next: client/Trials counts it too.)
					assert(e.i > cpsSeen and e.i <= cpsSeen + 2, `checkpoint {e.i} came after {cpsSeen}`)
					cpsSeen = e.i
				elseif e.op ~= "go" and e.op ~= "count" then
					last = e
				end
			end
			if done[1] and not last then
				last = { op = "done", ms = done[1][3] }
			end
			if last then
				break
			end
		end
	end
	return last, cpsSeen, truth
end

-- What the network does (t: s from GO).
local NETS = {
	good = function(t)
		return t + 0.1
	end,
	["3 s late"] = function(t)
		return t + 3
	end,
	["7 s late"] = function(t)
		return t + 7
	end,
	["held up 6 s"] = function(t)
		return if t > 8 and t < 14 then 14 else t + 0.1
	end,
	["place held up 8 s"] = function(t, kind)
		return if kind == "place" and t > 5 and t < 13 then nil else t + 0.1
	end,
	["held up at the end"] = function(t)
		return if t > 20 then math.max(t, math.ceil(t / 4) * 4) + 0.1 else t + 0.1
	end,
}

local function story(byId, id, pi, net, o)
	local r = byId[id]
	local s = Story.new(byId)
	s.races[ME] = { id = id, goAt = 100, next = 1, x = r.path[1][1], z = r.path[1][2], lastAt = 100 }
	return r, run(s, r.path, r.cps, SR.RADIUS, 100, pi, net, o)
end

return function(test)
	test("a race counts, ends and is timed right however late the server sees the car", function()
		for name, net in NETS do
			for _, id in { "jett1", "kings1", "jett3", "steele" } do
				local r = SR.byId[id]
				local e, n, truth = select(2, story(SR.byId, id, r.pace * 1.25, net))
				assert(e and (e.op == "won" or e.op == "lost"), `{id}, {name}: {e and e.op} {e and e.why}`)
				assert(e.ms and math.abs(e.ms / 1000 - truth) < 0.35, `{id}, {name}: timed {e.ms}, drove {truth}`)
				assert(n == #r.cps - 1, `{id}, {name}: {n} of {#r.cps - 1} checkpoints`)
				assert((e.op == "won") == (truth <= r.time), `{id}, {name}: {e.op} at {truth} against {r.time}`)
			end
		end
	end)
	test("the Phantom's and the island's races too", function()
		for name, net in NETS do
			local s = PhantomServer.new()
			local r = Phantom.ROUTES[1]
			s.races[ME] = { k = 1, goAt = 100, next = 1, x = r.path[1][1], z = r.path[1][2], lastAt = 100 }
			local e, n, truth = run(s, r.path, r.cps, Phantom.RADIUS, 100, 100, net)
			assert(e and e.ms and math.abs(e.ms / 1000 - truth) < 0.35, `phantom, {name}: {e and e.op} {e and e.why} {e and e.ms} {truth}`)
			assert(n == #r.cps - 1)
			for _, race in Island.LIST do
				local cps = Island.checkpoints(race)
				local line = {}
				for _, p in cps do
					table.insert(line, { p[1], p[3], p[2] })
				end
				local path = Phantom.dense(line, 4)
				local isl = IslandServer.new()
				isl:begin(ME, race.id, 100 - Island.COUNT, path[1][1], path[1][2])
				local e2, n2, truth2 = run(isl, path, cps, race.radius, 100, 30, net)
				assert(e2 and e2.op == "done", `{race.id}, {name}: {e2 and e2.op} {e2 and e2.why}`)
				assert(math.abs(e2.ms / 1000 - truth2) < 0.35, `{race.id}, {name}: timed {e2.ms}, drove {truth2}`)
				assert(n2 == #cps - 1)
			end
		end
	end)
	test("with no reports, what the server sees still counts", function()
		local r, e, n = story(SR.byId, "jett1", 60, NETS.good, { silent = true })
		assert(e.op == "won" and n == #r.cps - 1, e.op)
	end)
	test("reports alone win nothing", function()
		local r = SR.byId.jett1
		local function fresh()
			local s = Story.new()
			s.races[ME] = { id = "jett1", goAt = 100, next = 1, x = r.path[1][1], z = r.path[1][2], lastAt = 100 }
			return s
		end
		local still = { [ME] = { id = ME, x = r.path[1][1], z = r.path[1][2], speed = 0, driving = true } }
		-- All at once: too fast for any car.
		local s = fresh()
		for i = 1, #r.cps do
			s:pass(ME, i, 100 + i * 0.1, 100 + i * 0.1)
		end
		assert(s.races[ME].passes.i <= 1, "believed a car as quick as that")
		-- The last one, rubbish, the future, before GO.
		s = fresh()
		s:pass(ME, #r.cps, 160, 160)
		s:pass(ME, "1", 110, 110)
		s:pass(ME, 1, 0 / 0, 110)
		s:pass(ME, 1, 130, 110)
		s:pass(ME, 1, 90, 110)
		s:pass(ME, 1.5, 110, 110)
		assert((s.races[ME].passes or { i = 0 }).i == 0, "believed a bad report")
		-- Well timed, from a car that never moves: no win.
		s = fresh()
		local at, last = 100, nil
		for i = 1, #r.cps do
			at += 2.2
			s:pass(ME, i, at, at)
			local out, wins = s:step(still, at)
			assert(#wins == 0, "won without driving")
		end
		-- (Nor by waiting: nothing's won later either.)
		for k = 1, 900 do
			local out, wins = s:step(still, at + k * 0.1)
			assert(#wins == 0, `won without driving, {k * 0.1} s on`)
			for _, e in out[ME] or {} do
				last = e
			end
		end
		assert(last and last.op ~= "won", "never ended")
	end)
	test("After Dark's rivals", function()
		for _, id in { "roof:blitz", "docks:nova", "diner:blitz" } do
			local r = ADR.byId[id]
			local e, _, truth = select(2, story(ADR.byId, id, r.pace * 1.3, NETS["held up 6 s"]))
			assert(e and e.ms and math.abs(e.ms / 1000 - truth) < 0.35, `{id}: {e and e.op} {e and e.why}`)
		end
	end)
	test("the street race and both Grand Prix tracks too", function()
		local function line(points)
			local path = {}
			for _, p in points do
				table.insert(path, { p.x, p.z, 0 })
			end
			return path
		end
		-- What run() drives, on these two servers' own calls. Their "cp"s and end come as events.
		local function drive(name, net, points, radius, from, new)
			local cps = {}
			for _, p in points do
				table.insert(cps, { p.x, 0, p.z, p.dx, p.dz })
			end
			local path = line(points)
			table.insert(path, 1, { from.x, from.z, 0 })
			local dense = Phantom.dense(path, 4)
			local server = new(dense[1][1], dense[1][2])
			local e, n, truth = run(server, dense, cps, radius, 100, 60, net)
			assert(e and (e.op == "finish" or e.op == "done"), `{name}: {e and e.op} {e and e.why}`)
			assert(math.abs(e.ms / 1000 - truth) < 0.35, `{name}: timed {e.ms}, drove {truth}`)
			assert(n == #cps - 1, `{name}: {n} of {#cps - 1} checkpoints`)
			assert(e.place == 1)
		end
		for name, net in NETS do
			local street = TrialRoutes.LIST[1]
			local g = TrialRoutes.start(street, 1400)
			local from = { x = g.x - g.dx * 30, z = g.z - g.dz * 30 }
			local t = Trials.new(nil, 1400)
			drive(`street, {name}`, net, t.points[street.id], TrialRoutes.RADIUS, from, function(x, z)
				local heat = { route = street.id, goAt = 100, racers = { [ME] = { phase = "count", next = 1, lastAt = 100 } }, finished = {}, of = 1, need = 1 }
				table.insert(t.heats, heat)
				local p = t:_player(ME)
				p.heat, p.x, p.z, p.at = heat, x, z, 99.9
				return {
					pass = function(_, uid, i, at, now)
						t:pass(uid, i, at, now)
					end,
					step = function(_, cars, now)
						cars[ME].name = "Me"
						return t:step({ cars[ME] }, now), {}
					end,
				}
			end)
			for _, route in { HubEvents.RACE, HubEvents.RACE2 } do
				local grid = if route == HubEvents.RACE then Raceway.WORLD_GRID[1] else HubCircuit.GRID[1]
				local race = HubRace.new(route, 1400, function()
					return true
				end)
				drive(`{route.name}, {name}`, net, race.points, race.radius, grid, function(x, z)
					race:open({ start = 0, closeAt = 600 })
					race:tick(ME, "Me", x, z, 0, true, 100 - HubRace.COUNT, "d")
					return {
						pass = function(_, uid, i, at, now)
							race:pass(uid, i, at, now)
						end,
						step = function(_, cars, now)
							local c = cars[ME]
							return { [ME] = race:tick(ME, "Me", c.x, c.z, 40, true, now, "d") }, {}
						end,
					}
				end)
			end
		end
	end)
	test("a finish whose news comes late is placed by its time", function()
		local done = {}
		assert(RacePasses.rank(done, { id = 1, ms = 30000 }) == 1)
		assert(RacePasses.rank(done, { id = 2, ms = 29000 }) == 1)
		assert(RacePasses.rank(done, { id = 3, ms = 30000 }) == 3)
		assert(done[1].id == 2 and done[2].id == 1 and done[2].place == 2 and done[3].place == 3)
	end)
end
