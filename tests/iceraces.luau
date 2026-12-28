-- Snowcrest Peaks' ice races (step 4): the oval, the drift rings and the Glacier Rally's track lie
-- where a car can drive them, nothing stands on them, the medals are fair, the drift is scored and
-- capped, the Championship runs its three legs, and Kegan's prizes. Also what stands on the lake.
return function(test)
	local Snow = require("../src/shared/Snowcrest")
	local Track = require("../src/shared/SnowTrack")
	local Races = require("../src/shared/IceRaces")
	local Lake = require("../src/shared/SnowLake")
	local SnowPlaces = require("../src/shared/SnowPlaces")
	local Ice = require("../src/shared/Ice")
	local Server = require("../src/server/IceRaces")
	local IslandServer = require("../src/server/IslandRaces")

	local TIMED = { "oval", "rally" }
	local function race(id: string)
		return assert(Races.get(id))
	end

	test("iceraces: the oval and the rings are out on the ice, clear of each other; cars slide there", function()
		local L = Snow.LAKE
		local path = Races.path(race("oval"))
		for _, p in path do
			local u, v = Snow.frame(p[1], p[3])
			assert(Races.ovalOff(u, v) < 1.5, `({u}, {v}) is off the oval`)
			assert(Snow.grip(p[1], p[3]) == Ice.ICE, `({u}, {v}) isn't on the ice`)
			assert(math.abs(Snow.sample(p[1], p[3]).h - L.y) < 0.6, "the ice isn't level")
			for _, g in Races.RINGS do
				assert(math.sqrt((u - g.u) ^ 2 + (v - g.v) ^ 2) > Races.RING.outer + Races.OVAL.half + 8, "a drift ring is on the oval")
			end
		end
		local a, b = Races.RINGS[1], Races.RINGS[2]
		assert(b.u - a.u > Races.RING.outer * 2 + 20, "the rings touch")
		assert(math.abs(path[#path][6] - Races.LAP * 3) < 1, "not three laps")
		assert(Snow.grip(0, 0) == 1, "ice in the Hub")
	end)

	test("iceraces: the Glacier Rally's track runs down to the lake, drivable all the way", function()
		local p = Track.points()
		assert(#p > 150, "a short track")
		for i, q in p do
			local x, z = Snow.toWorld(q[1], q[2])
			assert(Snow.inside(x, z), `point {i} is outside the resort`)
			assert(math.abs(Snow.sample(x, z).h - q[3]) < 0.8, `point {i}: the ground is {Snow.sample(x, z).h - q[3]} off the bed`)
			if i > 1 then
				local g = math.abs(q[3] - p[i - 1][3]) / (q[4] - p[i - 1][4])
				local kicker = false
				for _, lip in Track.JUMPS do
					kicker = kicker or math.abs(q[4] - lip) < 60
				end
				assert(kicker or g < 0.36, `point {i}: a {g} slope`)
			end
		end
		assert(p[1][3] - p[#p][3] > 120, "it doesn't come down the mountain")
		assert(math.abs(p[#p][3] - Snow.LAKE.y) < 1, "it doesn't end on the lake")
	end)

	test("iceraces: nothing stands on the track, the oval or in the drift rings", function()
		local SnowTown = require("../src/shared/SnowTown")
		local SnowWoods = require("../src/shared/SnowWoods")
		local SnowSlopes = require("../src/shared/SnowSlopes")
		local SnowLifts = require("../src/shared/SnowLifts")
		for name, list in { town = SnowTown.spots("winter"), woods = SnowWoods.spots(), slopes = SnowSlopes.spots(), lifts = SnowLifts.spots(), places = SnowPlaces.spots(), lake = Lake.spots(), races = Races.spots() } do
			for _, s in list do
				local su, sv = Snow.frame(s.x, s.z)
				if Track.near(su, sv) > 90 and math.abs(su - 1000) > 420 then
					continue
				end
				local c, sn = math.cos(s.yaw or 0), math.sin(s.yaw or 0)
				for _, q in s.pieces or s.make() do
					if q.y - q.h / 2 > 9 or q.y + math.max(q.h, if q.s == "Cylinder" then q.w else 0) / 2 < 0.4 then
						continue -- (over the cars, or paint)
					end
					local u, v = Snow.frame(s.x + q.u * c + q.v * sn, s.z - q.u * sn + q.v * c)
					local what = `{name} {s.kind}: {q.n} at ({math.floor(u)}, {math.floor(v)})`
					assert(Track.near(u, v) > Track.HALF, `{what} is on the rally's track`)
					assert(Races.ovalOff(u, v) > Races.OVAL.half, `{what} is on the oval`)
					for _, g in Races.RINGS do
						local d = math.sqrt((u - g.u) ^ 2 + (v - g.v) ^ 2)
						assert(d < Races.RING.inner + 0.5 or d > Races.RING.outer, `{what} is in a drift ring`)
					end
				end
			end
		end
	end)

	test("iceraces: medals fair, checkpoints close, the car starts behind the line", function()
		assert(#Races.LIST == 4, "three races and the Championship")
		for _, id in TIMED do
			local r = race(id)
			local t = r.times
			assert(t.gold < t.silver and t.silver < t.bronze, `{id}: medal times out of order`)
			local bot = Races.botTime(r)
			assert(t.gold >= bot * 1.1 and t.gold <= bot * 1.25, `{id}: Gold {t.gold} s against the bot's {bot}`)
			assert(Races.length(r) / t.gold < IslandServer.FASTEST * 0.7, `{id}: Gold is out of reach`)
			local cps = Races.checkpoints(r)
			for i = 2, #cps do
				assert(cps[i][6] - cps[i - 1][6] < Races.STEP + 20, `{id}: checkpoint {i} is far from the last`)
			end
			assert(cps[#cps] == Races.path(r)[#Races.path(r)], `{id}: the last checkpoint isn't the finish`)
		end
		for _, r in Races.LIST do
			local sx, _, sz, dx, dz = Races.startSpot(r)
			local ax, _, az = Races.arch(r)
			local back = (ax - sx) * dx + (az - sz) * dz
			assert(back > 10 and back < 20, `{r.id}: the car starts {back} studs behind the line`)
			if r.id ~= "rally" then
				assert(#Races.calls(r) == 0, `{r.id}: pace notes on the lake`)
			end
		end
		local d = race("drift")
		assert(Races.medal(d, d.times.gold) == "gold" and Races.medal(d, d.times.bronze - 0.01) == nil, "the drift's medal() isn't more-is-better")
		assert(Races.goal(d, "gold") == "2,900" and Races.goal(race("champ"), "gold") == "ALL 3" and Races.goal(race("oval"), "gold") == "0:43", "what a medal takes, in words")
		local jumps = 0
		for _, c in Races.calls(race("rally")) do
			jumps += if c.word == "JUMP" then 1 else 0
		end
		assert(jumps == #Track.JUMPS, "a jump isn't called")
	end)

	test("iceraces: the rally can be entered from its desk on the lake; the other races only at their gates", function()
		local x, y, z = Races.desk(race("rally"))
		assert(x and Snow.grip(x, z) == Ice.ICE and math.abs(y - Snow.LAKE.y) < 0.6, "the desk isn't on the ice")
		local u, v = Snow.frame(x, z)
		assert(Races.ovalOff(u, v) > Races.OVAL.half + 5, "you'd wait for the rally on the oval")
		-- (In front of the stand it's drawn at.)
		local du, dv = Snow.frame(SnowPlaces.toWorld(Lake.STAND, Lake.DESK.x, Lake.DESK.z))
		assert((du - u) ^ 2 + (dv - v) ^ 2 < 22 ^ 2, "the desk's prompt isn't at the desk")
		assert(Races.desk(race("oval")) == nil, "the oval has a desk")
	end)

	test("iceraces: the drift counts only a real slide in a ring, and the server holds the score to what it saw", function()
		local g = Races.RINGS[1]
		local r = 40
		assert(Races.driftPoints(1, g.u + r, g.v, 50, 0.5) > 0, "a slide round a ring scores nothing")
		assert(Races.driftPoints(1, g.u + r, g.v, 50, 0.05) == 0, "driving round scores")
		assert(Races.driftPoints(1, g.u + r, g.v, 10, 0.5) == 0, "crawling scores")
		assert(Races.driftPoints(1, g.u + 90, g.v, 50, 0.5) == 0, "sliding outside scores")
		local self = Server.new()
		local sx, _, sz = Races.startSpot(race("drift"))
		local function run(claim: any)
			local e = self:begin(3, "drift", 0, sx, sz)
			assert(e.op == "count", "countdown")
			local now, done, earned = Races.COUNT, nil, 0
			while not done and now < 80 do
				now += 0.1
				local a = now * 50 / r
				local x, z = Snow.toWorld(g.u + math.cos(a) * r, g.v + math.sin(a) * r)
				if now <= Races.COUNT + 60 then
					earned += Races.driftPoints(0.1, g.u + r, g.v, 50, 0.5)
				elseif claim then
					self:score(3, if claim == "fair" then earned else claim)
				end
				local evs, fin = self:step({ [3] = { x = x, z = z, driving = true } }, now)
				assert(not evs[3] or #evs[3] == 0, "an event in the middle of a drift")
				done = fin[1]
			end
			assert(done and done[2] == "drift" and self.runs[3] == nil, "never finished")
			return done[3], earned
		end
		local fair, earned = run("fair")
		assert(math.abs(fair - earned) <= 1, `a fair {earned} came out as {fair}`)
		local cheat = run(1e9)
		assert(cheat < earned * 1.4, `{cheat} claimed where {earned} was there to earn`)
		assert(run(nil) == 0, "points for a score never sent")
		self:score(99, 5) -- (nobody's run: nothing happens)
	end)

	test("iceraces: a race in points is kept, bettered and shown the right way up", function()
		local r, m = Server.result({}, "drift", 2000)
		assert(r.medal == "silver" and r.first and r.best == 2000, "2,000 points")
		local st = {}
		for _, k in m do
			st[k[1]] = k[2]
		end
		assert(st[Races.bestKey("drift")] == 2000, "kept as something else")
		assert(not Server.result(st, "drift", 1500).pb and Server.result(st, "drift", 1500).best == 2000, "a worse run is a best")
		assert(Server.result(st, "drift", 2500).pb, "a better run isn't")
		assert(not Server.result({}, "drift", 0).first, "a best of nothing")
		assert(Races.decode(Server.medals(st)).drift.best == 2000, "IceMedals round trip")
		assert(Races.words(race("drift"), 2000) == "2,000", "in words")
	end)

	test("iceraces: the Championship runs its three legs, its medal the lowest won, ended by a leg with none", function()
		local champ = race("champ")
		assert(Races.locked(champ, Races.decode(nil)), "open with no medals")
		assert(Races.locked(champ, { oval = 3, drift = 1, rally = 2 }), "open with a Bronze")
		assert(Races.locked(champ, { oval = 2, drift = 2, rally = 3 }) == nil, "shut with Silver everywhere")
		local legs = { id = "champ", i = 1, ms = 0, rank = 3 }
		local e, over = Server.leg(legs, "oval", 42000)
		assert(e.medal == "gold" and e.i == 1 and e.of == 3 and not over and legs.i == 2, "the first leg")
		e, over = Server.leg(legs, "drift", 2100)
		assert(e.medal == "silver" and not over and legs.i == 3, "the second")
		e, over = Server.leg(legs, "rally", 24000)
		assert(over and over[1] == "champ" and over[2] == 66000 and over[3] == "silver", "the whole race")
		assert(Server.result({}, "champ", over[2], over[3]).medal == "silver", "its medal")
		legs = { id = "champ", i = 1, ms = 0, rank = 3 }
		e, over = Server.leg(legs, "oval", 200000)
		assert(e.medal == nil and over and over[3] == nil, "carried on without a medal")
		local lost, marks = Server.result({}, "champ", over[2], over[3])
		assert(lost.medal == nil and not lost.pb and #marks == 0, "a race not run to its end is kept")
	end)

	test("iceraces: Kegan's prizes: 10,000 per first Gold; Gold on all four gives Spindrift, 50,000 and Ice Racer", function()
		local P = Races.ALL_GOLD
		assert(Races.FIRST_GOLD == 10000 and P.car == "spindrift" and P.coins == 50000 and P.title == "Ice Racer", "not Kegan's prizes")
		local st = {}
		local function apply(marks)
			for _, m in marks do
				st[m[1]] = math.max(st[m[1]] or -math.huge, m[2])
			end
		end
		for id, ms in { oval = 42000, drift = 3000, rally = 24000 } do
			local r, m = Server.result(st, id, ms)
			assert(r.firstGold and not r.allGold, `{id}: first Gold`)
			apply(m)
		end
		local r, m = Server.result(st, "champ", 66000, "gold")
		assert(r.allGold and r.firstGold, "Gold on all four didn't give the prize")
		apply(m)
		assert(not Server.result(st, "champ", 65000, "gold").allGold, "the prize given twice")
		for k in st do
			assert(string.match(k, "^[%w_]+%.[%w_]+$") and #k <= 40, `save key {k} would be dropped`)
		end
		local data = require("../src/shared/Game/data")
		local car = data.carDef("spindrift")
		assert(car and car.event and car.price == 500000, "Spindrift isn't in the game")
	end)

	test("iceraces: the rivals start on the grid, keep to the track and come in on time", function()
		for _, id in TIMED do
			local r = race(id)
			local list = Races.rivals(r)
			assert(#list == (if id == "oval" then 5 else 3), `{id}: {#list} rivals`)
			for _, w in list do
				assert(math.abs(w.lane) < Races.half(r) - 3, `{w.name} drives off the track`)
				local _, _, _, _, _, d0 = Races.ghostAt(r, w.key, 0)
				local _, _, _, _, _, d1 = Races.ghostAt(r, w.key, w.secs + 0.05)
				assert(not d0 and d1, `{w.name} doesn't finish at {w.secs} s`)
				local last = -math.huge
				for t = 0, w.secs, 0.1 do
					local _, _, _, _, _, _, s = Races.ghostAt(r, w.key, t)
					assert(s >= last - 1e-6, `{w.name} goes backwards at {t} s`)
					last = s
				end
			end
		end
		assert(Races.rivals(race("oval"))[1].secs >= race("oval").times.gold, "a driver beats Gold")
		assert(#Races.rivals(race("drift")) == 0, "rivals in the drift")
	end)

	test("iceraces: the lake's stand, tower, prize, desk, walls and rings: detailed, lettered, on the ice", function()
		local min = { icestand = 200, icetower = 120, iceprize = 25, icedesk = 45, icewall = 8, iceisland = 25, icering = 20, iceflag = 3, icemast = 25, icegrid = 12, fingerpost = 5, icearch = 80, iceboard = 20, icechevron = 6 }
		local count: { [string]: number } = {}
		for _, list in { Lake.spots(), Races.spots() } do
			for _, s in list do
				local pieces = s.make()
				count[s.kind] = (count[s.kind] or 0) + 1
				assert(min[s.kind] and #pieces >= min[s.kind], `a {s.kind} is too plain ({#pieces} pieces)`)
				for _, p in pieces do
					assert(p.w > 0 and p.h > 0 and p.d > 0, `{s.kind}: {p.n} has no size`)
					assert(not p.text or p.font, `{s.kind}: "{p.text}" in the default font`)
				end
				if list ~= Races and string.sub(s.kind, 1, 3) == "ice" and s.kind ~= "icearch" and s.kind ~= "iceboard" and s.kind ~= "icechevron" then
					assert(Snow.grip(s.x, s.z) == Ice.ICE, `a {s.kind} is off the ice`)
				end
			end
		end
		assert(count.icearch == 5 and count.iceboard == 4 and count.iceisland == 2, "arches, boards, islands")
		-- The rally's way out onto the ice is open.
		local p = Track.points()
		local q = p[#p]
		for _, s in Lake.spots() do
			if s.kind == "icewall" then
				local u, v = Snow.frame(s.x, s.z)
				for k = 0, 140, 5 do
					assert((u - q[1] - q[5] * k) ^ 2 + (v - q[2] - q[6] * k) ^ 2 > 20 ^ 2, `a wall across the rally's finish at ({math.floor(u)}, {math.floor(v)})`)
				end
			end
		end
	end)
end
