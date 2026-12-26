--!nocheck
-- Tests for the hub's hourly events: the timetable (shared/HubEvents), the Meet Lot's layout, the
-- race's grid and heats, the throws, and the Grand Prix's races at the raceway (server/HubRace).

local Ev = require("../src/shared/HubEvents")
local HubRace = require("../src/server/HubRace")
local TrialRoutes = require("../src/shared/TrialRoutes")
local StuntPark = require("../src/shared/StuntPark")
local SoccerField = require("../src/shared/SoccerField")
local MotorRow = require("../src/shared/MotorRow")
local Raceway = require("../src/shared/Raceway")

local PITCH = 1400
-- Two grid slots at the raceway (the pole and the one beside it).
local GA, GB = Raceway.WORLD_GRID[1], Raceway.WORLD_GRID[2]
-- World spots 200 and 80 studs past the line, along the main straight.
local function past(d: number)
	local x, z = Raceway.toWorld(Raceway.START.x, Raceway.START.z + d)
	return { x = x, z = z }
end
local OFF200, OFF80 = past(200), past(80)

return function(test)
	test("the timetable: meet at :00, race at :20, fight at :40, starting soon 2 minutes before", function()
		local h = 1765000800 -- a whole hour (UTC)
		assert(h % 3600 == 0)
		local s = Ev.state(h + 30)
		assert(s.id == "meet" and s.phase == "live" and s.from == h and s.to == h + 600, "meet live")
		assert(s.nextId == "race" and s.nextAt == h + 1200, "race next")
		s = Ev.state(h + 700)
		assert(s.id == nil and s.nextId == "race", "nothing on at :11")
		s = Ev.state(h + 1200 - 60)
		assert(s.id == "race" and s.phase == "soon" and s.from == h + 1200, "race soon")
		s = Ev.state(h + 2400 + 5)
		assert(s.id == "snow" and s.phase == "live" and s.to == h + 2400 + 480, "fight live")
		s = Ev.state(h + 3600 - 30)
		assert(s.id == "meet" and s.phase == "soon" and s.from == h + 3600, "next hour's meet soon")
		assert(Ev.clock(65) == "1:05" and Ev.clock(-3) == "0:00")
	end)

	test("event times read as clock times like 2:20 PM", function()
		assert(Ev.ampm(0, 0) == "12:00 AM")
		assert(Ev.ampm(1, 30) == "1:30 AM")
		assert(Ev.ampm(12, 5) == "12:05 PM")
		assert(Ev.ampm(14, 20) == "2:20 PM")
		assert(Ev.ampm(23, 40) == "11:40 PM")
		local hour = 1796792400 -- an hour on the dot (UTC)
		assert(Ev.nextStart("race", hour) == hour + 20 * 60)
		assert(Ev.nextStart("race", hour + 20 * 60) == hour + 3600 + 20 * 60, "running now: the next one")
		assert(Ev.nextStart("meet", hour + 1) == hour + 3600)
		assert(Ev.localTime(hour + 40 * 60):match("^%d+:40 [AP]M$"))
		assert(Ev.signText(hour + 1):match("^NEXT AT %d+:%d%d [AP]M$"))
	end)

	test("the fight is snowballs in winter, water balloons otherwise", function()
		assert(Ev.fight("winter") == "Snowball Fight")
		assert(Ev.fight("summer") == "Water Balloon Fight")
		assert(Ev.fight(nil) == "Water Balloon Fight")
	end)

	test("rank puts the best first, ties to whoever got there first", function()
		local rows = Ev.rank({ [1] = 3, [2] = 5, [3] = 5 }, { [2] = 20, [3] = 10 })
		assert(rows[1].id == 3 and rows[2].id == 2 and rows[3].id == 1 and rows[3].place == 3)
	end)

	test("the Meet Lot sits off the hub's +x, +z corner, clear of everything else", function()
		local L = Ev.LOT
		for k = 0, 35 do
			local a = k * math.pi / 18
			local x, z = L.x + math.cos(a) * L.r, L.z + math.sin(a) * L.r
			assert(x > 160 + 25 or z > 160 + 25, "off the hub's square")
			assert(x > 25 and z > 25, "off the spoke roads")
			assert(x < 700 - 25 and z < 700 - 25, "inside the ring road")
			assert(not StuntPark.inside(x, z, 20) and not SoccerField.inside(x, z, 20) and not MotorRow.inside(x, z, 20), "clear of the other hub features")
		end
		assert(Ev.onLot(L.x, L.z) and Ev.onLot(175, 175), "the lot and its path")
		assert(not Ev.onLot(155, 155), "the path stops at the square")
		assert(not Ev.onLot(0, 0) and not Ev.onLot(-380, 380) and not Ev.onLot(380, -380) and not Ev.onLot(-380, -380))
	end)

	test("the bays are on the lot, apart, and bayAt finds them", function()
		for i = 1, Ev.BAYS do
			local x, z, dx, dz = Ev.bay(i)
			assert(Ev.bayAt(x, z) == i, `bay {i} found`)
			-- Its outer end is still on the lot.
			local ox, oz = x - dx * (Ev.BAY_OUT - Ev.BAY_IN) / 2, z - dz * (Ev.BAY_OUT - Ev.BAY_IN) / 2
			assert((ox - Ev.LOT.x) ^ 2 + (oz - Ev.LOT.z) ^ 2 < (Ev.LOT.r - 8) ^ 2, "on the lot")
			for j = i + 1, Ev.BAYS do
				local x2, z2 = Ev.bay(j)
				assert((x - x2) ^ 2 + (z - z2) ^ 2 > Ev.BAY_W ^ 2, "bays apart")
			end
		end
		assert(Ev.bayAt(Ev.LOT.x, Ev.LOT.z) == nil, "the stage isn't a bay")
	end)

	test("the Grand Prix is 3 laps of the raceway, its grid on the main straight behind the line", function()
		local g = Raceway.GRID_BOX
		assert(Ev.RACE.raceway and Ev.RACE.laps == 3, "3 laps at the raceway")
		assert(#Ev.RACE.points % 3 == 0 and #Ev.RACE.points >= 3 * 8, "checkpoints for every lap")
		local last = Ev.RACE.points[#Ev.RACE.points]
		assert(math.abs(last.x - Raceway.WORLD_START.x) < 1 and math.abs(last.z - Raceway.WORLD_START.z) < 1, "it finishes on the line")
		assert(g.z1 < Raceway.START.z and g.x0 >= Raceway.START.x - Raceway.HALF and g.x1 <= Raceway.START.x + Raceway.HALF, "behind the line, on the track")
		for i, s in Raceway.WORLD_GRID do
			assert(Ev.onGrid(s.x, s.z), `slot {i} is on the grid`)
			for j = i + 1, #Raceway.WORLD_GRID do
				local o = Raceway.WORLD_GRID[j]
				assert((s.x - o.x) ^ 2 + (s.z - o.z) ^ 2 >= 8 ^ 2, "slots apart")
			end
		end
		-- The Hub's gate is on its -z road, clear of the trial gates.
		for _, r in TrialRoutes.LIST do
			local s = TrialRoutes.start(r, PITCH)
			assert((s.x - Ev.ARCH.x) ^ 2 + (s.z - Ev.ARCH.z) ^ 2 > 200 ^ 2, `clear of {r.id}'s gate`)
		end
		assert(Ev.inGate(Ev.ARCH.x, Ev.ARCH.z) and not Ev.inGate(Ev.ARCH.x, Ev.ARCH.z + 40), "drive through the gate")
	end)

	test("a throw flies forward and falls", function()
		local vx, vy, vz = Ev.throwVelocity(0, 0, 1)
		assert(math.abs(vz - Ev.THROW.speed) < 1e-6 and vy == Ev.THROW.lift and vx == 0)
		local _, y1 = Ev.ballAt({ 0, 5, 0 }, { vx, vy, vz }, 0.1)
		local _, y2, z2 = Ev.ballAt({ 0, 5, 0 }, { vx, vy, vz }, 2)
		assert(y1 > 5 and y2 < 5 and z2 > 200)
		local _, uy = Ev.throwVelocity(0, 1, 0)
		assert(uy <= 60 + Ev.THROW.lift, "not straight up")
		assert(Ev.inArena(0, 100) and not Ev.inArena(0, 300))
	end)

	-- Drives a car along the race's checkpoints, a little at a time.
	local function drive(race, id, name, t, speed)
		local x, z = GA.x, GA.z
		local out = {}
		for _, p in race.points do
			local dx, dz = p.x - x, p.z - z
			local len = math.sqrt(dx * dx + dz * dz)
			local steps = math.max(1, math.ceil(len / (speed * 0.1)))
			for k = 1, steps do
				t += 0.1
				local e = race:tick(id, name, x + dx * k / steps, z + dz * k / steps, speed, true, t, "d")
				for _, ev in e do
					table.insert(out, ev)
				end
			end
			x, z = p.x, p.z
		end
		return out, t
	end

	test("the Grand Prix grid waits for a car: the first one starts the countdown, solo works", function()
		local race = HubRace.new(Ev.RACE, PITCH, Ev.onGrid)
		race:open({ start = 1000, closeAt = 1600 })
		assert(race:gridOpen(1000) and not race:racing(1000), "open, waiting")
		assert(#race:tick(1, "Ann", GA.x, GA.z, 0, true, 1100, "d") == 1, "Ann joins whenever she gets there")
		local goAt = race.heat.goAt
		assert(goAt == 1100 + HubRace.COUNT and race.heat.stop == goAt + (Ev.RACE.run or HubRace.RUN), "her stop starts the countdown")
		local e = race:tick(2, "Bo", GB.x, GB.z, 0, true, 1105, "d")
		assert(e[1].op == "count" and e[1].goAt == goAt, "Bo joins the same countdown")
		e = race:tick(1, "Ann", GA.x, GA.z, 0, true, goAt, "d")
		assert(e[1].op == "go" and race:racing(goAt))
		-- Alone: one car on the grid races by itself.
		local solo = HubRace.new(Ev.RACE, PITCH, Ev.onGrid)
		solo:open({ start = 0, closeAt = 600 })
		solo:tick(7, "Cy", GA.x, GA.z, 0, true, 5, "d")
		solo:tick(7, "Cy", GA.x, GA.z, 0, true, 5 + HubRace.COUNT, "d")
		local out = drive(solo, 7, "Cy", 5 + HubRace.COUNT, 90)
		assert(out[#out].op == "done" and out[#out].place == 1 and out[#out].of == 1, "Cy finishes first of one")
		-- Too near the event's end for a countdown: the grid's shut.
		local late = HubRace.new(Ev.RACE, PITCH, Ev.onGrid)
		late:open({ start = 0, closeAt = 600 })
		assert(not late:gridOpen(600 - HubRace.COUNT + 1))
		assert(#late:tick(1, "Ann", GA.x, GA.z, 0, true, 600 - HubRace.COUNT + 1, "d") == 0)
	end)

	test("the Grand Prix banner says what to do near the grid, and hides when racing or far", function()
		local live = { id = "race", phase = "live", heat = { open = true } }
		assert(string.find(Ev.raceHint(live, GA.x, GA.z, true, false, 0) :: string, "start a race"), "waiting")
		assert(string.find(Ev.raceHint(live, GA.x, GA.z, false, false, 0) :: string, "Call your car"), "on foot at the grid")
		local Lab = require("../src/shared/TrackLab")
		local both = { id = "race", phase = "live", heats = { raceway = { open = true }, hub = { open = true } } }
		assert(Ev.raceHint(both, Lab.CX, Lab.CZ, true, false, 0) ~= nil, "driving past the Track Lab")
		assert(Ev.raceHint(both, Lab.CX, Lab.CZ, false, false, 0) == nil, "on foot at the Track Lab")
		assert(Ev.raceHint(live, 0, 0, true, false, 0) == nil, "not in the hub any more")
		local _, where = Ev.raceHint(live, GA.x, GA.z, true, false, 0)
		assert(where and string.find(where, "Raceway") and string.find(where, "Winner"), "says where and what you win")
		assert(Ev.raceHint(live, GA.x, GA.z, true, true, 0) == nil, "already racing")
		assert(Ev.raceHint(live, 900, 900, true, false, 0) == nil, "far away")
		local counting = { id = "race", phase = "live", heat = { open = true, goAt = 12 } }
		assert(string.find(Ev.raceHint(counting, GA.x, GA.z, true, false, 2) :: string, "GO in 10"), "countdown")
		assert(string.find(Ev.raceHint(counting, GA.x, GA.z, true, false, 13) :: string, "Race on"), "race running")
		assert(Ev.raceHint({ id = "meet", phase = "live" }, GA.x, GA.z, true, false, 0) == nil)
	end)

	test("the Grand Prix: join on the grid, start together, places by finish", function()
		local race = HubRace.new(Ev.RACE, PITCH, Ev.onGrid)
		race:open({ start = 0, goAt = 45, stop = 190 })
		local e = race:tick(1, "Ann", GA.x, GA.z, 0, true, 5, "d")
		assert(#e == 1 and e[1].op == "count" and e[1].goAt == 45 and e[1].info.name == "Grand Prix" and e[1].info.laps == 3, "Ann joins")
		e = race:tick(2, "Bo", GB.x, GB.z, 2, true, 10, "d")
		assert(e[1].op == "count", "Bo joins")
		assert(#race:tick(3, "Cy", GB.x, GB.z, 2, false, 10, "d") == 0, "on foot doesn't join")
		assert(#race:tick(3, "Cy", OFF200.x, OFF200.z, 2, true, 10, "d") == 0, "off the grid doesn't join")
		-- GO.
		e = race:tick(1, "Ann", GA.x, GA.z, 0, true, 45, "d")
		assert(e[1].op == "go")
		race:tick(2, "Bo", GB.x, GB.z, 0, true, 45, "d")
		local a = drive(race, 1, "Ann", 45, 110)
		local done = a[#a]
		assert(done.op == "done" and done.place == 1 and done.race and done.of == 2, "Ann wins")
		local b = drive(race, 2, "Bo", 45, 90)
		done = b[#b]
		assert(done.op == "done" and done.place == 2 and #done.server == 2 and done.server[1].name == "Ann", "Bo second")
		assert(#done.all == 2 and done.all[1].name == "Ann", "today's best")
		assert(#race:tick(3, "Cy", GA.x, GA.z, 0, true, 60, "d") == 0, "too late to join")
	end)

	test("leaving the grid before GO is a false start, and a time too quick doesn't count", function()
		local race = HubRace.new(Ev.RACE, PITCH, Ev.onGrid)
		race:open({ start = 0, goAt = 45, stop = 190 })
		race:tick(1, "Ann", GA.x, GA.z, 0, true, 5, "d")
		local e = race:tick(1, "Ann", OFF80.x, OFF80.z, 30, true, 6, "d")
		assert(e[1].op == "cancel" and e[1].why == "false")
		assert(#race:tick(1, "Ann", GA.x, GA.z, 0, true, 7, "d") == 0, "can't rejoin the same heat")
		-- A car twice as fast as any can be.
		race:tick(2, "Bo", GA.x, GA.z, 0, true, 5, "d")
		race:tick(2, "Bo", GA.x, GA.z, 0, true, 45, "d")
		local out = drive(race, 2, "Bo", 45, HubRace.FASTEST * 2)
		assert(out[#out].op == "cancel", "too quick")
	end)

	test("closing a heat calls off everyone still racing", function()
		local race = HubRace.new(Ev.RACE, PITCH, Ev.onGrid)
		race:open({ start = 0, goAt = 45, stop = 190 })
		race:tick(1, "Ann", GA.x, GA.z, 0, true, 5, "d")
		local out = race:open({ start = 200, goAt = 245, stop = 390 })
		assert(out[1] and out[1][1].op == "cancel" and out[1][1].why == "time")
		assert(not race:running(1))
	end)

	test("the owner's own Hub event wins over the timetable while it's on", function()
		local HostEvents = require("../src/shared/HostEvents")
		local h = 1765000800
		local storms = {}
		local Storms = { addExtra = function(at, ef)
			table.insert(storms, { at, ef })
		end }
		-- A race at :50, over at :00 or later; junk in the list is stepped over, the newest event counts.
		local from = h + 3000
		HostEvents.apply({
			{ kind = "hubevent", from = (h + 100) * 1000, to = (h + 200) * 1000, payload = { id = "snow" } },
			{ kind = "hubevent", from = from * 1000, to = (from + 600) * 1000, payload = { id = "race" } },
			{ kind = "storm", from = h * 1000, to = (h + 420) * 1000, payload = { ef = 3 } },
			{ kind = "storm", from = h * 1000, to = 0, payload = {} },
			{ kind = "night", from = h * 1000, to = (h + 60) * 1000, payload = {} }, "junk", {},
		}, Storms, Ev)
		assert(#storms == 1 and storms[1][1] == h and storms[1][2] == 3)
		local s = Ev.state(from + 5)
		assert(s.id == "race" and s.phase == "live" and s.from == from and s.to == from + 600)
		assert(Ev.state(from - 5).id ~= "race" and Ev.state(from + 605).id ~= "race")
		-- The timetable's own run of the same event sits out if they'd overlap.
		Ev.setExtra("race", h + 1000, h + 1600)
		assert(Ev.state(h + 1100).id == "race" and Ev.state(h + 1100).nextId ~= "race")
		assert(Ev.state(h + 1700).id ~= "race")
		HostEvents.apply(nil, Storms, Ev)
		Ev.setExtra(nil)
		assert(Ev.state(h + 1205).id == "race" and Ev.state(h + 1205).from == h + 1200)
	end)
end
