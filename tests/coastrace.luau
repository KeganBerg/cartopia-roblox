-- The Coast to Coast (shared/CoastRace): the way still lies on the roads, the stages, pit stops, tyres,
-- medal times, computer drivers and prizes add up.
return function(test)
	local C = require("../src/shared/CoastRace")
	local Way = require("../tools/coast/way")

	local fails: { string } = {}
	local function check(ok: boolean, what: string)
		if not ok then
			table.insert(fails, what)
		end
	end

	test("coast to coast: the way, stages, pits, tyres, medals, drivers, prizes and places add up", function()
		-- The way: still where the roads are (or run tools/coast/route.luau again).
		do
			local now = Way.simple(Way.points())
			local worst = 0
			local s = 0
			for i, p in now do
				if i > 1 then
					s += math.sqrt((p[1] - now[i - 1][1]) ^ 2 + (p[3] - now[i - 1][3]) ^ 2)
				end
				local _, _, off = C.locate(p[1], p[3], s, 300, 300)
				worst = math.max(worst, off)
			end
			check(worst < 12, `the roads have moved: run tools/coast/route.luau again ({worst} studs off)`)
			check(math.abs(C.length() / C.MILE - 14.2) < 0.1, `length {C.length() / C.MILE} miles`)
		end

		-- Stages one after the other, ending at the finish; every stage ends on a checkpoint.
		local stages, cps = C.stages(), C.checkpoints()
		check(#stages == 6 and stages[1].from == C.START and stages[6].to == C.finish(), "stages")
		for i, st in stages do
			check(st.to > st.from and (i == 1 or st.from == stages[i - 1].to), `stage {i}`)
			local found = false
			for _, c in cps do
				found = found or math.abs(c[6] - st.to) < 0.01
			end
			check(found, `a checkpoint where stage {i} ends`)
		end
		for i = 2, #cps do
			local gap = cps[i][6] - cps[i - 1][6]
			check(gap > 30 and gap < 400, `checkpoint {i} is {gap} studs on`)
		end
		-- Pit boxes: inside a checkpoint's reach never matters, but they mustn't lie past a stage end.
		for k, pit in C.PITS do
			local x, _, z = C.at(pit.s, pit.side)
			check(C.pitAt(x, z, pit.s) == k, `in pit {k}'s box`)
			local rx, _, rz = C.at(pit.s, 0)
			check(C.pitAt(rx, rz, pit.s) == nil, `on the road by pit {k}`)
		end

		-- at and locate undo each other all the way along, both ways up the highway.
		for s = 100, C.finish(), 331 do
			local x, _, z = C.at(s, -4)
			local got, right = C.locate(x, z, s + 60)
			check(math.abs(got - s) < 3 and math.abs(right + 4) < 1.5, `locate {s}: {got} {right}`)
		end

		-- The weather: every forecast ends in the sun; tyres suit the road; time only goes on.
		for _, f in C.FORECASTS do
			check(#f.skies == 6 and #f.id <= 20, f.id)
			local last = 0
			for s = C.START, C.finish(), 100 do
				local _, _, k, phase = C.sky(f, s)
				check(k >= 0 and k <= 1 and phase >= last - 1e-9, `{f.id} time at {s}`)
				last = phase
			end
			check(C.grip(C.startTyre(f), C.road(f, 1)) > 0.85, `{f.id} starts on the right tyres`)
			for k in C.PITS do
				check(table.find(C.TYRES, C.pitTyre(f, k)) ~= nil, `{f.id} pit {k}`)
			end
		end
		for _, road in C.TYRES do
			for _, t in C.TYRES do
				check(C.grip(t, road) <= C.grip(road, road), `{t} on {road}`)
			end
		end
		check(C.week(1767571199) + 1 == C.week(1767571200), "weeks turn on Monday") -- (Mon 2026-01-05 00:00 UTC)
		check(C.weekEnds(1767571200) == 1767571200 + 7 * 86400, "week end")

		-- The tap.
		check(C.tap(C.SWEEP / 2) and C.tap(C.SWEEP * 1.5) and not C.tap(0) and not C.tap(C.SWEEP), "tap")

		-- Medals: a quicker car gets less time, and Bronze can be had without boost (917 s in a PI 40 car).
		local slow, quick = C.times(40), C.times(120)
		check(slow.gold < slow.silver and slow.silver < slow.bronze and quick.gold < slow.gold, "medal times")
		check(C.medal(80, C.times(80).gold) == "gold" and C.medal(80, 5000) == nil, "medal")

		-- The computer drivers: their times kept, places spread, nobody off the road but at a pit.
		do
			local bots = C.bots(1234, 80, { [5] = true }, { { model = "miata", color = "red" }, { model = "wraith", color = "blue" } })
			check(#bots == 7, "seven drivers")
			local names = {}
			for _, b in bots do
				check(not names[b.name], `{b.name} twice`)
				names[b.name] = true
				local t0 = os.clock()
				local run = C.drive(b, 80)
				check(math.abs(run.finish - b.secs) < 0.05, `{b.name} finishes in {run.finish}, not {b.secs}`)
				if b == bots[1] then
				end
				for s = 0, C.finish(), 40 do
					local r = C.lineOf(b, s)
					local pit = false
					for _, p in C.PITS do
						pit = pit or math.abs(p.s - s) < 110
					end
					check(pit or math.abs(r + C.LANE) < C.HALF - 3, `{b.name} at {s}: {r}`)
				end
			end
			check(#C.bots(5, 60, { true, true, true, true, true, true, true, true }, { { model = "miata", color = "red" } }) == 0, "a full line")
			check(#C.bots(5, 60, { true, true, true, true, true, true, true }, { { model = "miata", color = "red" } }) == 1, "one place left")
		end

		-- The prizes.
		do
			local gold = C.times(80).gold * 1000
			local st: { [string]: number } = {}
			local e, marks = C.earned(st, "stormfront", 80, gold)
			check(e.medal == "gold" and e.firstGold and not e.allGold and not e.pb, "first Gold")
			for _, m in marks do
				check(string.match(m[1], "^[%w_]+%.[%w_]+$") ~= nil and #m[1] <= 40, `key {m[1]}`)
				st[m[1]] = m[2]
			end
			check(C.owed(st), "first Gold owed")
			st[C.GOLD_KEY] = 1
			check(not C.owed(st), "and paid")
			local again = C.earned(st, "stormfront", 80, gold + 5000)
			check(not again.firstGold and not again.pb and again.best == gold, "no first Gold twice")
			for _, f in { "deepfreeze", "monsoon", "twister" } do
				local g, ms = C.earned(st, f, 80, gold)
				check(g.allGold == (f == "twister"), `all Gold at {f}`)
				for _, m in ms do
					st[m[1]] = m[2]
				end
			end
			check(select(2, C.owed(st)), "all Gold owed")
			st[C.ALL_KEY] = 1
			check(not C.earned(st, "monsoon", 80, gold - 1000).allGold, "all Gold once")
			check(#C.PLACE_COINS == C.FIELD and C.PLACE_COINS[1] == 6000, "place coins")
		end

		-- The grid: behind the arch, on the road, nobody on top of anybody.
		for g = 1, C.FIELD do
			local s, r = C.slot(g)
			check(s > 0 and s < C.START - 8 and math.abs(r + C.LANE) < C.HALF - 4, `grid {g}`)
			for h = 1, g - 1 do
				local s2, r2 = C.slot(h)
				check(math.abs(s - s2) > 13 or math.abs(r - r2) > 9, `grid {g} and {h}`)
			end
		end

		-- The server: a whole race on the line, driven through, with a pit stop, a stray and a second player.
		do
			local S = require("../src/server/CoastRace")
			local self = S.new(function()
				return { { model = "miata", color = "red" } }
			end)
			local week = 2970 -- (which forecast doesn't matter)
			local now = 1000
			local e = self:join(1, "Ann", 80, now, week)
			check(e.op == "line" and e.goAt == now + C.WAIT + C.COUNT and e.grid == 5 and #e.bots == 7, "Ann on the line")
			check(self:join(1, "Ann", 80, now, week) == nil, "not twice")
			local e2, out2 = self:join(2, "Bo", 60, now + 5, week)
			check(e2.goAt == e.goAt and e2.grid == 6 and #e2.bots == 6 and out2[1][1].op == "field" and e2.pi == 70, "Bo beside her")
			local left = self:quit(2, now + 8)
			check(left[2][1].why == "quit" and #left[1][1].bots == 7, "Bo's place filled again")
			self:join(3, "Cy", 80, now + 10, week)
			local cars = {}
			local goAt = e.goAt
			local s = C.slot(5)
			local total, events, done, pays = 0, {}, nil, 0
			local v = 0
			local hold = 0
			local strayed, warpedTo = false, false
			cars[3] = { x = 0, z = 0, speed = 0, driving = false } -- never got in: gone after a while
			while not done and now < goAt + 1500 do
				now += 0.1
				if now >= goAt and now >= hold then
					v = math.min(v + 4, 118)
					s += v * 0.1
				end
				local right = -4
				local x, _, z = C.at(s, right)
				if math.abs(s - C.PITS[1].s) < 8 and now >= hold and not events.pit then
					x, _, z = C.at(s, C.PITS[1].side)
					v = 0
					hold = now + 0.3
				end
				if events.pit and not events.pitdone then
					x, _, z = C.at(C.PITS[1].s, C.PITS[1].side)
					local at = events.pit.at + C.SWEEP / 2
					if now >= at then
						local r = self:tap(1, at, now)
						check(r and r.ok and math.abs(r.till - events.pit.at - C.PIT_PERFECT) < 1e-6, "a perfect stop")
						check(self:tap(1, at, now) == nil, "one tap")
						events.pitdone = r
						hold = r.till
					else
						hold = now + 0.2
					end
				end
				if s > 20000 and not strayed then
					x += 260 -- (lost in a field)
					z += 260
					hold = now + 0.2
				end
				cars[1] = { x = x, z = z, speed = v, driving = true }
				local out, pay, fin = self:step(cars, now)
				for _, ev in out[1] or {} do
					events[ev.op] = ev
					events[`n_{ev.op}`] = (events[`n_{ev.op}`] or 0) + 1
					if ev.op == "back" then
						strayed = true
						s = C.checkpoints()[ev.i][6]
						v = 0
					end
				end
				for _, p in pay do
					check(p[1] == 1, "only Ann's paid")
					pays += p[2]
				end
				done = fin[1]
			end
			check(done ~= nil and done.uid == 1 and pays == 6000 and done.stageCoins == 6000, `Ann's home, paid {pays}`)
			check(events.n_stage == 6 and events.n_back == 1 and events.pitdone ~= nil and events.n_pit == 1, `stages {events.n_stage} back {events.n_back}`)
			if done then
			end
			check(next(self.runs) == nil and #self.heats == 0 and self.line == nil, "nothing left over")

			-- Eight on the line go at once; the ninth waits on a new one.
			for i = 1, 9 do
				local ev = self:join(i, `P{i}`, 80, now, week)
				if i == 8 then
					check(ev.goAt <= now + C.COUNT + 1 and #ev.bots == 0, "a full line")
				elseif i == 9 then
					check(ev.goAt == now + C.WAIT + C.COUNT and ev.grid == 5, "a new line")
				end
			end
			-- Paid for last week, and the weeks missed; never twice.
			local tops = { [week - 1] = { { id = 7 }, { id = 1 } }, [week - 3] = { { id = 1 } } }
			local owe = S.unpaid({}, 1, week, tops)
			check(#owe == 2 and owe[1][1] == week - 3 and owe[1][2] == 1 and owe[2][2] == 2, "two weeks owed")
			check(#S.unpaid({ [C.WEEK_KEY] = week - 1 }, 1, week, tops) == 0, "both had")
		end

		-- Kegan's prizes: the car at its PI, never sold, and the paint, given only by this race.
		do
			local data = require("../src/shared/Game/data")
			local car = data.carDef(C.FIRST_GOLD.car)
			check(car ~= nil and car.name == C.FIRST_GOLD.carName and car.event == true and car.roll == true, "the Sunchaser isn't in the game")
			check(car ~= nil and math.floor(car.power * 0.6 + car.grip * 0.3 + (100 - car.weight) * 0.1 + 0.5) == C.FIRST_GOLD.pi, "the Sunchaser's PI isn't what the race says")
			local paint = data.skinDef(C.ALL_GOLD.paint)
			check(paint ~= nil and paint.name == C.ALL_GOLD.paintName and paint.unlock ~= nil and paint.unlock.event == "coast", "the Sunrise paint isn't in the game's paints")
		end

		-- What stands along it: the arch where the Warp stop, banner and road signs say; the country pit stops
		-- where the land's levelled for them, and every pad on level, dry ground.
		do
			local Land = require("../src/shared/Landscape")
			local Places = require("../src/shared/Places")
			local Signposts = require("../src/shared/Signposts")
			local Route = require("../src/shared/WorldRoute")
			local A = Places.COAST
			local x, y, z, dx, dz = C.at(C.START, -C.LANE)
			check(math.abs(A.x - x) + math.abs(A.z - z) + math.abs(A.y - y) < 1.5 and A.dx * dx + A.dz * dz > 0.999, "Places.COAST isn't at the arch")
			local spot = Places.spot("coastrace")
			local s, right = C.locate(spot.x, spot.z, 40)
			check(s > 2 and s < 16 and math.abs(right) < 3, `the Warp stop is at {s}, {right}`)
			check(Places.at(spot.x, spot.z).id == "coastrace" and Places.at(x, z).id == "coastrace", "the banner")
			for i, a in Signposts.COAST do
				local d = Land.road(a[1], a[3])
				check(d < 1.5, `Coast to Coast sign {i} is {d} from the road's middle`)
			end
			for i, k in { 1, 4 } do
				local pit = C.PITS[k]
				local px, py, pz, pdx, pdz = C.at(pit.s, pit.side)
				local p = Land.PITS[i]
				check(math.abs(p.x - px) + math.abs(p.z - pz) < 1 and math.abs(p.y - py) < 0.3 and p.dx * pdx + p.dz * pdz > 0.999, `Landscape.PITS[{i}] should be {px}, {pz}, {py}, {pdx}, {pdz}`)
			end
			for k, pit in C.PITS do
				for d = -46, 46, 11.5 do
					for w = -12, 12, 6 do
						local gx, _, gz = C.at(pit.s + d, pit.side + w)
						local _, y0, _, _, _, climb = C.at(pit.s, 0)
						local h = Route.ground(gx, gz) - y0 - climb * d
						check(h < C.PAD.top and h > -0.9, `pit {k}'s ground is {h} off at {d}, {w}`)
					end
				end
			end
		end
		assert(#fails == 0, table.concat(fails, "\n       "))
	end)
end
