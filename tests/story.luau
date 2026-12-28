--!nocheck
-- Tests for the story, "Velora Nights" (shared/Story, shared/StoryRace, server/StoryRace,
-- server/StoryPaint, Maya's garage in shared/Harbour): the chapters' missions chain one after
-- another, every spot is in Velora on its streets (or in its tunnels), Jett's race keeps to the
-- roads and is fair (a starter car driven well beats him), the server starts a race only on its
-- step, stopped in the box, and a won race finishes the mission with the chapter's prize; the drift
-- duel counts only real slides; the roadblocks leave a way round; the truck runs from Cruz Customs
-- to the drain; Gus, the ledger and the way out are in open tunnel; Cruz Orange opens with Chapter 1.

local Quests = require("../src/shared/SideQuests")
local Story = require("../src/shared/Story")
local SR = require("../src/shared/StoryRace")
local Phantom = require("../src/shared/Phantom")
local Metro = require("../src/shared/Metro")
local Harbour = require("../src/shared/Harbour")
local CityRoute = require("../src/shared/CityRoute")
local Server = require("../src/server/SideQuests")
local Races = require("../src/server/StoryRace")
local StoryPaint = require("../src/server/StoryPaint")
local Sewer = require("../src/shared/Sewer")
local Chase = require("../src/shared/Chase")
local CityStreets = require("../src/shared/CityStreets")
local RollOdds = require("../src/shared/RollOdds")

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

-- How far city (u, v) is from the nearest street's middle line (either way).
local function offStreet(u, v)
	local best = math.huge
	for _, l in Metro.U_LINES do
		best = math.min(best, math.abs(u - l))
	end
	for _, l in Metro.V_LINES do
		best = math.min(best, math.abs(v - l))
	end
	return best
end

local function inCity(x, z)
	local u, v = Metro.toCity(x, z)
	return u >= Metro.U_LINES[1] - 1 and u <= Metro.U_LINES[#Metro.U_LINES] + 1 and v >= Metro.V_LINES[1] - 1 and v <= Metro.V_LINES[#Metro.V_LINES] + 1
end

-- A car driving race r as a perfect driver in a car of this PI would, t seconds after GO.
local function driver(r, pi)
	local _, t, total = Phantom.profile(r.path, pi)
	return function(time)
		if time >= total then
			local e = r.path[#r.path]
			return e[1], e[2]
		end
		local i = 1
		while t[i + 1] and t[i + 1] <= time do
			i += 1
		end
		local a, b = r.path[i], r.path[math.min(#r.path, i + 1)]
		local f = if t[i + 1] and t[i + 1] > t[i] then (time - t[i]) / (t[i + 1] - t[i]) else 0
		return a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f
	end, total
end

-- Races r through server/StoryRace from its box at this PI (a look every 0.1 s), taking `slow`
-- times as long as a perfect driver would (1: perfect): the end events.
local function race(r, pi, slow)
	local srv = Races.new()
	local b = r.box
	local now = 1000
	local e = srv:race(1, r.id, now, true, { id = 1, x = b.x, z = b.z, speed = 0, driving = true })
	assert(e and e.op == "count", `race didn't start: {e and e.why}`)
	local at = driver(r, pi)
	local got, wins, cps = {}, {}, 0
	for tick = 1, 4000 do
		now = 1000 + tick * 0.1
		local t = now - e.goAt
		local x, z
		if t < 0 then
			x, z = b.x, b.z
		else
			x, z = at(t / (slow or 1))
		end
		local out, won = srv:step({ [1] = { id = 1, x = x, z = z, speed = 50, driving = true } }, now)
		for _, ev in out[1] or {} do
			if ev.op == "cp" then
				cps += 1
			else
				table.insert(got, ev)
			end
		end
		for _, w in won do
			table.insert(wins, w)
		end
		if not srv:racing(1) then
			break
		end
	end
	return got, wins, cps
end

return function(test)
	test("story: the chapters' missions, four each, each opening once the one before is done", function()
		local list = Story.quests()
		assert(#list >= 16 and #list % 4 == 0, `{#list} missions`)
		local ids = {}
		for k, q in list do
			assert(not ids[q.id], `{q.id} twice`)
			ids[q.id] = true
			assert(Quests.byId[q.id] == q, `{q.id} not in the Side Quests`)
			assert(q.story and q.story.ch == (k - 1) // 4 + 1 and q.story.m == (k - 1) % 4 + 1, `{q.id}'s place`)
			assert(q.giver and q.giver.city and q.giver.drawn and Story.CAST[q.giver.cast], `{q.id}'s giver`)
			assert(q.talk and #q.talk.start > 0 and #q.talk.finish > 0, `{q.id}'s lines`)
			for _, l in q.talk.start do
				assert(Story.CAST[l.who] and #l.line <= 70, `{q.id}: a line too long or nobody's: {l.line}`)
				assert(not string.find(l.line, "·"), "no middle dots")
			end
			if k > 1 then
				assert(q.after and q.after.id == list[k - 1].id and q.after.step == Quests.DONE, `{q.id} doesn't wait for the one before`)
			end
			for _, st in q.steps do
				assert(st.text and #st.text > 0, `{q.id} has a step with no words`)
			end
		end
		-- Each chapter's last mission carries its prize (and only that one).
		for k, q in list do
			local n = (k - 1) // 4 + 1
			if k % 4 == 0 then
				assert(q.story.chapter == n and q.prize == Story.CHAPTERS[n].prize and q.stay, `{q.id} carries Chapter {n}'s prize`)
			else
				assert(q.story.chapter == nil and q.prize == nil, `{q.id} has a prize`)
			end
		end
		-- Kegan's prizes (2026-12-24).
		local C = Story.CHAPTERS
		assert(C[1].prize.coins == 25000 and C[1].prize.gems == 250 and C[1].prize.paint == "cruzorange", "Kegan's Chapter 1 prize")
		assert(C[2].prize.coins == 50000 and C[2].prize.gems == 500 and C[2].prize.title == "Street Name", "Kegan's Chapter 2 prize")
		assert(C[3].prize.coins == 100000 and C[3].prize.gems == 1000 and C[3].prize.aura == "sewerglow", "Kegan's Chapter 3 prize")
		local glow = RollOdds.tierOf("sewerglow", "auras")
		assert(glow and glow.secret and glow.luck == 1.3 and RollOdds.AURA_NAMES.sewerglow == "Sewer Glow", "Sewer Glow x1.3")
		-- The pay: Kegan's 600 + 200 a level, like any Side Quest.
		local pay = Quests.reward(list[1], 5)
		assert(pay.coins == 600 + 200 * 5 and pay.bucks == nil, `pay {pay.coins}`)
	end)

	test("story: every spot is in Velora, Maya and Jett on the sidewalk, the timed runs fair", function()
		for _, q in Story.quests() do
			-- (A race out of the city's streets, the Old Road, is where the STORY card's GO warps you.)
			local away = q.race ~= nil and SR.byId[q.race].where ~= nil
			assert(away or inCity(q.giver.x, q.giver.z) or Sewer.inside(q.giver.x, q.giver.y + 2, q.giver.z), `{q.id}'s giver is out of the city`)
			for k, st in q.steps do
				assert(away or inCity(st.x, st.z) or Sewer.inside(st.x, st.y + 2, st.z), `{q.id} step {k} is out of the city`)
				if st.timed then
					-- (Following the Kings' truck, racing the fire truck, chasing a car: as long as their drive.)
					local most = if st.truck or st.driver then 200 else 120
					assert(st.timed >= 30 and st.timed <= most, `{q.id} step {k}: {st.timed} s`)
					assert(st.needs == `Leg:{q.id}` and st.late and st.restart == "giver", `{q.id} step {k}'s clock`)
				end
			end
		end
		-- Jett stands past the kerb, clear of the road.
		local g = SR.byId.jett1.giver
		local gu, gv = Metro.toCity(g.x, g.z)
		assert(offStreet(gu, gv) > Metro.KERB + 5 and offStreet(gu, gv) < 23, `Jett isn't on the sidewalk ({offStreet(gu, gv)})`)
		-- (Play-test: the box starts the mission too, and Jett's car is clear of yours in the box.)
		local r = SR.byId.jett1
		assert((r.box.x - g.x) ^ 2 + (r.box.z - g.z) ^ 2 < (g.reach - 6) ^ 2, "pulling into the box doesn't reach Jett")
		-- (Studio play-test 2: the quest's own giver must carry that reach, and the box start it.)
		local q = Quests.byId.story1d
		assert(q.giver.reach == g.reach, "the race's quest giver lost its reach")
		local progress = { story1a = Quests.DONE, story1b = Quests.DONE, story1c = Quests.DONE }
		local started = false
		for _, ch in Quests.move(progress, r.box.x, r.box.z) do
			if ch.id == "story1d" and ch.event == "start" then
				started = true
			end
		end
		assert(started, "pulling into Jett's box doesn't start his race")
		-- (And Auntie Mei / Sal, standing in for their own quests' givers, only start the story's.)
		for _, sid in { "story2a", "story2c" } do
			local sq = Quests.byId[sid]
			local own = Quests.byId[sq.covers]
			local pr = {}
			for _, o in Story.quests() do
				if o.id == sid then
					break
				end
				pr[o.id] = Quests.DONE
			end
			for _, ch in Quests.move(pr, own.giver.x, own.giver.z) do
				assert(ch.id ~= own.id, `talking to {own.giver.name} for the story started {own.id}`)
			end
		end
		local cu, cv = Metro.toCity(r.carAt.x, r.carAt.z)
		assert(offStreet(cu, cv) + 6.25 < Metro.KERB, `Jett's car is over the kerb ({offStreet(cu, cv)})`)
		assert((r.carAt.x - r.box.x) ^ 2 + (r.carAt.z - r.box.z) ^ 2 > 12.5 ^ 2, "Jett's car is in the box")
		-- Maya stands on her garage's apron, outside its walls, by Laurel Ave.
		local m = Story.maya()
		local hu, hv = Metro.harbourBlock()
		local C = Harbour.CRUZ
		local du, dv = m.u - hu - C.u, m.v - hv - C.v
		assert(du < -C.w / 2 and du > -C.w / 2 - 8 and math.abs(dv) < C.d / 2, `Maya isn't on the apron ({du}, {dv})`)
		-- The car park to hide in is one of the city's.
		local hide = Story.chapter1().hide
		local found = false
		for _, p in CityRoute.places() do
			if p.kind == "garage" and p.name == hide.name then
				found = true
			end
		end
		assert(found, "the car park isn't one of Velora's")
	end)

	test("story: Maya's garage stands in the harbour block, detailed, its doors to Laurel Ave", function()
		local out = {}
		Harbour.build(out, function() end, false)
		local n, kinds = 0, {}
		for _, p in out do
			if type(p.n) == "string" and string.sub(p.n, 1, 4) == "Cruz" then
				n += 1
				kinds[p.n] = true
			end
		end
		local distinct = 0
		for _ in kinds do
			distinct += 1
		end
		assert(n >= 80 and distinct >= 25, `Cruz Customs: {n} pieces, {distinct} kinds`)
	end)

	test("story: Jett's race keeps to the roads and a starter car driven well beats him", function()
		local r = SR.byId.jett1
		assert(r.quest == "story1d" and SR.forQuest("story1d") == r, "the race's mission")
		assert(#r.cps >= 10, `{#r.cps} checkpoints`)
		for i, p in r.path do
			local u, v = Metro.toCity(p[1], p[2])
			assert(offStreet(u, v) < Metro.KERB, `path point {i} is off the road`)
		end
		local _, _, starter = Phantom.profile(r.path, 30)
		assert(starter < r.time * 0.97, `a PI 30 car's best {starter} vs Jett {r.time}`)
		assert(r.time < 200, `the race is {r.time} s`)
		-- Where Jett is: waiting beside the box, then along the line, at the end at the finish.
		local x0, _, z0 = SR.at(r, 0)
		assert(math.abs(x0 - r.carAt.x) < 1e-6 and math.abs(z0 - r.carAt.z) < 1e-6, "Jett waits beside the box")
		local x1, _, z1 = SR.at(r, r.time)
		local e = r.path[#r.path]
		assert((x1 - e[1]) ^ 2 + (z1 - e[2]) ^ 2 < 1, "Jett crosses the line at his time")
		assert(SR.inBox(r, r.box.x, r.box.z) and not SR.inBox(r, r.box.x + 60, r.box.z), "the box")
		assert(SR.key(r) == "story.story1d", SR.key(r))
	end)

	test("story: every rival turns smoothly through the corners and rolls to a stop past the line", function()
		local ADR = require("../src/shared/AfterDarkRace")
		local RD = require("../src/shared/RivalDriver")
		local all = {}
		for _, r in SR.LIST do
			table.insert(all, r)
		end
		for _, spot in { "roof", "docks", "diner" } do
			for _, rival in ADR.RIVALS do
				table.insert(all, ADR.byId[`{spot}:{rival.id}`])
			end
		end
		local dt = 1 / 30
		for _, r in all do
			local body = { pitch = 0, roll = 0 }
			local lx, lz, lh, lw
			for t = dt, r.time + 3, dt do
				local x, _, z, dx, dz, slope, v, pull = SR.at(r, t)
				local h = math.atan2(dz, dx)
				if lx then
					local moved = math.sqrt((x - lx) ^ 2 + (z - lz) ^ 2) / dt
					-- (Pulling out from beside the box takes them a little further than the line does.)
					assert(moved < v * (if t < 4 then 1.45 else 1.1) + 12, `{r.id}: jumps at {t}: {moved} at speed {v}`)
					local w = ((h - lh + math.pi) % (2 * math.pi) - math.pi) / dt
					-- (It used to snap round corners in steps, 15 radians a second.)
					assert(math.abs(w) < 6, `{r.id}: spins at {t}: {w}`)
					lw = w
				end
				assert(math.abs(slope) < 0.4, `{r.id}: slope {slope} at {t}`)
				RD.lean(body, h, v, pull, dt)
				assert(math.abs(body.roll) <= 0.06 and math.abs(body.pitch) <= 0.045, `{r.id}: tips over`)
				lx, lz, lh = x, z, h
			end
			assert(lw and math.abs(lw) < 1e-3, `{r.id}: still turning after it stopped`)
			local _, _, _, _, _, _, v = SR.at(r, r.time + 3)
			local x, _, z = SR.at(r, r.time + 3)
			local e = r.path[#r.path]
			local past = math.sqrt((x - e[1]) ^ 2 + (z - e[2]) ^ 2)
			assert(v < 1e-6 and past > 10 and past < 110, `{r.id}: stops {past} past the line`)
		end
	end)

	test("story: a race starts only on its step, stopped in the box; quick wins, slow loses", function()
		local r = SR.byId.jett1
		local srv = Races.new()
		local b = r.box
		assert(srv:race(1, r.id, 0, false, { id = 1, x = b.x, z = b.z, speed = 0, driving = true }) == nil, "raced off its step")
		local e = srv:race(1, r.id, 0, true, { id = 1, x = b.x, z = b.z, speed = 0, driving = false })
		assert(e and e.why == "car", "raced on foot")
		e = srv:race(1, r.id, 0, true, { id = 1, x = b.x + 80, z = b.z, speed = 0, driving = true })
		assert(e and e.why == "box", "raced from outside the box")
		e = srv:race(1, r.id, 0, true, { id = 1, x = b.x, z = b.z, speed = 30, driving = true })
		assert(e and e.why == "box", "raced rolling")
		-- A starter (PI 30) driven well wins, even a little off the perfect line; driven badly
		-- (a third slower than perfect) it loses.
		local got, wins = race(r, 30, 1.08)
		assert(#got == 1 and got[1].op == "won" and #wins == 1, `quick: {got[1] and got[1].op}`)
		got, wins = race(r, 30, 1.33)
		assert(#got == 1 and got[1].op == "lost" and #wins == 0, `slow: {got[1] and got[1].op}`)
		-- Leaving the box before GO is a false start.
		local s2 = Races.new()
		s2:race(2, r.id, 0, true, { id = 2, x = b.x, z = b.z, speed = 0, driving = true })
		local out = s2:step({ [2] = { id = 2, x = b.x + 60, z = b.z, speed = 20, driving = true } }, 1)
		assert(out[2] and out[2][1].op == "cancel" and out[2][1].why == "false", "false start")
	end)

	test("story: a checkpoint missed on a wide corner is made up by the next one, but no more than one", function()
		-- (A straight course, 200 studs between checkpoints; round the ones in skip.)
		local cps = {}
		for i = 1, 8 do
			cps[i] = { i * 200, 0, 0, 1, 0 }
		end
		local r = { id = "line", time = 100, box = { x = 0, y = 0, z = 0, dx = 1, dz = 0 }, cps = cps }
		local function run(skip)
			local srv = Races.new({ line = r })
			srv:race(1, r.id, 0, true, { id = 1, x = 0, z = 0, speed = 0, driving = true })
			local last = 0
			for i = 1, 6 do
				local away = if table.find(skip, i) then 120 else 0
				local out = srv:step({ [1] = { id = 1, x = i * 200, z = away, speed = 60, driving = true } }, SR.COUNT + i)
				for _, ev in out[1] or {} do
					last = if ev.op == "cp" then ev.i else last
				end
			end
			return last
		end
		assert(run({}) == 6, "every checkpoint counts")
		assert(run({ 3 }) == 6, `one missed: made up by the next ({run({ 3 })})`)
		assert(run({ 3, 4 }) == 2, `two missed: go back for them ({run({ 3, 4 })})`)
	end)

	test("story: the chapters played through on the server's rules, each prize paid once", function()
		local paid = {}
		local sq = Server.new(memoryStore(), function(_, quest)
			table.insert(paid, quest.id)
			return true
		end)
		sq:load(1)
		local p = sq.progress[1]
		local legs = {}
		local driving = true
		local function at(x, y, z)
			local f = Server.flags(p, false, false, false, false, sq.state[1], { on = false, id = 1 }, legs)
			f.Driving = driving
			return sq:touch(1, x, z, y + 3, f)
		end
		local list = Story.quests()
		for _, q in list do
			local g = q.giver
			-- (One that starts in your car doesn't start on foot: play-test 3, the getaway's clock.)
			if q.driving then
				driving = false
				at(g.x, g.y, g.z)
				assert((p[q.id] or 0) == 0, `{q.id} started on foot`)
				driving = true
			end
			at(g.x, g.y, g.z)
			assert(p[q.id] == 1, `{q.id} didn't start ({p[q.id]})`)
			legs[q.id] = true
			for k, st in q.steps do
				if st.anywhere then
					-- (Jett's race: nothing till it's won; then anywhere.)
					at(st.x, st.y, st.z)
					assert(p[q.id] == k, `{q.id} moved on without the win`)
					sq:mark(1, SR.key(SR.forQuest(q.id)), 1)
					at(g.x + 500, g.y, g.z)
				else
					at(st.x, st.y, st.z)
				end
			end
			legs[q.id] = nil
			if not q.stay then
				at(g.x, g.y, g.z)
			end
			assert(p[q.id] == Quests.DONE, `{q.id} on {p[q.id]}`)
		end
		assert(#paid == #list, `paid {table.concat(paid, ",")}`)
		for n = 1, #list // 4 do
			assert(paid[n * 4] == `story{n}d`, `chapter {n} ends on {paid[n * 4]}`)
			assert(Story.chapterDone(n, p), `Chapter {n} done`)
		end
		assert(Story.next(p) == nil, "every chapter done")
	end)

	test("story: Cruz Orange opens with Chapter 1, at the paint shop's usual price", function()
		local data = { FINISHES = { { id = "gloss", unlockLevel = 1 }, { id = "matte", unlockLevel = 3 } }, STRIPES = { false, "#ffffff" } }
		local function price(_, car, job)
			return { coins = if job.color ~= car.color then 1500 else 0, bucks = 0, free = false }
		end
		local s = { level = 5, coins = 5000, bucks = 0, cars = { { uid = "a", model = "rover", color = "#1e88e5" } } }
		local job = { color = "#ff6a13", finish = "gloss", stripe = false }
		assert(StoryPaint.ours(job) and not StoryPaint.ours({ color = "#1e88e5" }), "ours")
		local why = StoryPaint.check(s, "a", job, {}, data, price)
		assert(why == "locked", `before Chapter 1: {why}`)
		local done = { story1d = Quests.DONE }
		local ok, cost = StoryPaint.check(s, "a", job, done, data, price)
		assert(ok == nil and cost.coins == 1500, `after Chapter 1: {ok}`)
		assert(StoryPaint.check(s, "b", job, done, data, price) == "car", "someone else's car")
		s.coins = 100
		assert(StoryPaint.check(s, "a", job, done, data, price) == "coins", "too few coins")
		assert(Story.paintById("cruzorange").color == "#ff6a13", "Cruz Orange")
	end)
	test("story: the drift duel counts only real slides, against the clock", function()
		local r = SR.byId.jett2
		assert(r.kind == "drift" and r.quest == "story2d" and r.target == 8 and r.duration == 45, "the duel")
		-- A slide: going one way, nose 20 degrees off it; straight driving and backing up aren't.
		local a = math.rad(20)
		assert(Races.sliding({ id = 1, x = 0, z = 0, speed = 40, driving = true, fx = math.sin(a), fz = math.cos(a), vx = 0, vz = 40 }), "a slide")
		assert(not Races.sliding({ id = 1, x = 0, z = 0, speed = 40, driving = true, fx = 0, fz = 1, vx = 0, vz = 40 }), "straight")
		assert(not Races.sliding({ id = 1, x = 0, z = 0, speed = 10, driving = true, fx = math.sin(a), fz = math.cos(a), vx = 0, vz = 10 }), "too slow")
		assert(not Races.sliding({ id = 1, x = 0, z = 0, speed = 40, driving = true, fx = 0, fz = -1, vx = 0, vz = 40 }), "backing up")
		local function duel(slideEvery)
			local srv = Races.new()
			local b = r.box
			local e = srv:race(1, r.id, 0, true, { id = 1, x = b.x, z = b.z, speed = 0, driving = true })
			assert(e and e.op == "count", "the duel didn't start")
			local got, wins = {}, {}
			for tick = 1, 600 do
				local now = tick * 0.1
				local t = now - e.goAt
				local slide = t > 0 and tick % slideEvery == 0
				local car = { id = 1, x = b.x + math.max(0, t) * 3, z = b.z, speed = if t > 0 then 40 else 0, driving = true, fx = if slide then math.sin(a) else 0, fz = if slide then math.cos(a) else 1, vx = 0, vz = 1 }
				local out, won = srv:step({ [1] = car }, now)
				for _, ev in out[1] or {} do
					if ev.op ~= "drift" then
						table.insert(got, ev)
					end
				end
				for _, w in won do
					table.insert(wins, w)
				end
				if not srv:racing(1) then
					break
				end
			end
			return got, wins
		end
		-- Sliding most of the time beats Jett's 8 seconds; a slide now and then doesn't.
		local got, wins = duel(1)
		assert(#got == 1 and got[1].op == "won" and #wins == 1, `drifting: {got[1] and got[1].op}`)
		got, wins = duel(7)
		assert(#got == 1 and got[1].op == "lost" and #wins == 0, `barely drifting: {got[1] and got[1].op}`)
		-- Its box is on a street and Jett on the sidewalk by it.
		local g = r.giver
		local gu, gv = Metro.toCity(g.x, g.z)
		assert(offStreet(gu, gv) > Metro.KERB + 5 and offStreet(gu, gv) < 23, `Jett isn't on the sidewalk ({offStreet(gu, gv)})`)
	end)

	test("story: Sal's roadblocks leave a way round, and the clock's for the way round", function()
		local c2 = Story.chapter2()
		assert(#c2.fares == 3, "three fares")
		local d = CityStreets.MERIDIAN
		for k, f in c2.fares do
			assert(#f.blocks == 2, `fare {k} has {#f.blocks} roadblocks, not 2`)
			assert(f.round >= f.direct and f.round <= f.direct * 1.5 + 200, `fare {k}: round {f.round} vs {f.direct}`)
			-- (With its blocks shut, the way still gets there.)
			local set = {}
			for _, b in f.blocks do
				set[b.key] = true
				assert(b.half > 8 and b.half < 40, `fare {k}: a block's street half-width {b.half}`)
			end
			d.blocked = set
			local from = if k == 1 then c2.rank else c2.fares[k - 1].stop
			local ax, az = CityStreets.toLocal(d, from.x, from.z)
			local bx, bz = CityStreets.toLocal(d, f.stop.x, f.stop.z)
			local pts = Chase.route(d, ax, az, bx, bz)
			d.blocked = nil
			assert(#pts > 1, `fare {k}: no way round`)
			for i = 2, #pts - 1 do
				local i1, j1 = Chase.crossing(d, pts[i - 1][1], pts[i - 1][2])
				local i2, j2 = Chase.crossing(d, pts[i][1], pts[i][2])
				assert(not set[Chase.stretch(i1, j1, i2, j2)], `fare {k}: the way goes through a roadblock`)
			end
			assert(f.time >= math.ceil((14 + f.round / 34) / 5) * 5, `fare {k}: {f.time} s for {f.round} studs`)
		end
		-- Mei's van is outside one of the city's car parks, at the kerb; Mei on the sidewalk by it.
		local vu, vv = Metro.toCity(c2.van.x, c2.van.z)
		assert(offStreet(vu, vv) > 8 and offStreet(vu, vv) < Metro.KERB, `the van isn't at the kerb ({offStreet(vu, vv)})`)
		local mu, mv = Metro.toCity(c2.meiVan.x, c2.meiVan.z)
		assert(offStreet(mu, mv) > Metro.KERB and offStreet(mu, mv) < 23, `Mei isn't on the sidewalk ({offStreet(mu, mv)})`)
		-- While her mission's the one to do, her own stand-in (and Sal's) leave theirs out.
		local p = { story1a = 99, story1b = 99, story1c = 99, story1d = 99 }
		assert(Story.covered(p).dumplings and not Story.covered(p).fares, "Mei stands in for Dumpling Dash's giver")
		p.story2a, p.story2b = 99, 99
		assert(Story.covered(p).fares and not Story.covered(p).dumplings, "Sal stands in for his fares' giver")
	end)

	test("story: the Kings' truck drives from Cruz Customs to the drain on the streets", function()
		local tr = Story.truck()
		assert(tr.time > 40 and tr.time < 170, `the truck takes {tr.time} s`)
		for i, p in tr.path do
			local u, v = Metro.toCity(p[1], p[2])
			assert(offStreet(u, v) < Metro.KERB, `truck path point {i} is off the road`)
		end
		local m = Story.maya()
		local a = tr.path[1]
		assert((a[1] - m.x) ^ 2 + (a[2] - m.z) ^ 2 < 200 ^ 2, "the truck starts by Cruz Customs")
		local e = tr.path[#tr.path]
		local g = Sewer.GRATE
		assert((e[1] - g.x) ^ 2 + (e[2] - g.z) ^ 2 < 200 ^ 2, "the truck stops by the drain")
		local x0, _, z0 = Story.truckAt(0)
		local x1, _, z1 = Story.truckAt(tr.time + 10)
		assert((x0 - a[1]) ^ 2 + (z0 - a[2]) ^ 2 < 1 and (x1 - e[1]) ^ 2 + (z1 - e[2]) ^ 2 < 1, "truckAt runs start to end")
		local q = Quests.byId.story3a
		assert(q.steps[1].hidden and q.steps[1].timed >= tr.time + Story.TRUCK.ahead - 5, "a hidden stop, time to follow")
	end)

	test("story: Gus, the ledger's pages and the ladder out are in open tunnel", function()
		local c3 = Story.chapter3()
		local function inTunnel(st, what)
			assert(Sewer.inside(st.x, st.y + 2, st.z), `{what} isn't in the tunnels`)
			local i, j = Sewer.toCell(st.x, st.z)
			local ci, cj = math.floor(i + 0.5), math.floor(j + 0.5)
			local u, v = Sewer.cellCity(ci, cj)
			local su, sv = Metro.toCity(st.x, st.z)
			-- (On the walkway: off the channel's line through the cell's middle both ways.)
			assert(math.abs(su - u) > Sewer.CHANNEL + 0.8 and math.abs(sv - v) > Sewer.CHANNEL + 0.8, `{what} stands in the water channel`)
			assert(math.abs(su - u) < Sewer.HALF - 1 and math.abs(sv - v) < Sewer.HALF - 1, `{what} is in a wall`)
			return ci, cj
		end
		local gi, gj = inTunnel(c3.gus, "Gus")
		local cells = { [`{gi},{gj}`] = true }
		for k, p in c3.pages do
			local i, j = inTunnel(p.at, `page {k}`)
			assert(not cells[`{i},{j}`], `page {k} shares a cell`)
			cells[`{i},{j}`] = true
		end
		-- None by the valves, the ladders or Gus's log pages (the sewer's own quest).
		local maze = Sewer.maze()
		for key in cells do
			for _, list in { maze.valves, maze.ladders } do
				for _, c in list do
					assert(key ~= `{c[1]},{c[2]}`, `{key} is the sewer quest's`)
				end
			end
		end
		assert(c3.floodTime >= 30 and c3.floodTime <= 90, `the flood gives {c3.floodTime} s`)
		-- Maya by the drain, on the square.
		local g = Sewer.GRATE
		assert((c3.mayaDrain.x - g.x) ^ 2 + (c3.mayaDrain.z - g.z) ^ 2 < 10 ^ 2, "Maya by the drain")
	end)

	test("story: Chapter 4's fire, rescues, getaway and Steele's roof are fair and in their places", function()
		local CityQuests = require("../src/shared/CityQuests")
		local c4 = Story.chapter4()
		-- The fire truck takes a quarter longer than a starter car's fair time; the step's clock is
		-- its time, so arriving first is beating it.
		local fair = CityQuests.driveTime(c4.reyes, c4.front)
		assert(c4.fireTime >= fair * 1.2 and c4.fireTime <= 200, `fire truck {c4.fireTime} s vs {fair}`)
		assert(Story.byId.story4a.steps[1].timed == c4.fireTime and Story.byId.story4a.steps[1].driver == "fire", "4a's clock is the fire truck's")
		local x, _, z = Story.driverAt("fire", c4.fireTime)
		assert((x - c4.front.x) ^ 2 + (z - c4.front.z) ^ 2 < 40 ^ 2, "the fire truck doesn't end at the hotel")
		-- The three people on the hotel's sidewalk, apart from each other and from Reyes.
		for k, a in c4.people do
			local u, v = Metro.toCity(a.x, a.z)
			assert(offStreet(u, v) > Metro.KERB + 1, `person {k} is in the road ({offStreet(u, v)})`)
			for j, b in c4.people do
				assert(j == k or (a.x - b.x) ^ 2 + (a.z - b.z) ^ 2 > 10 ^ 2, `people {k} and {j} too close`)
			end
			assert((a.x - c4.reyesFire.x) ^ 2 + (a.z - c4.reyesFire.z) ^ 2 > 8 ^ 2, `person {k} on Reyes`)
		end
		-- The getaway runs out of the city, in time a starter car can keep up with.
		local q = Story.byId.story4c
		assert(q.steps[1].hidden and q.steps[1].driver == "getaway", "4c follows the car")
		assert(q.steps[1].timed >= c4.getawayRoute.time + 10 and q.steps[1].timed <= 200, `getaway {q.steps[1].timed}`)
		local T = c4.tower
		-- (Out of the city: it ends by the city's edge, at a gate; Reyes then waits at the tower.)
		local hu, hv = Metro.toCity(c4.hideout.x, c4.hideout.z)
		local edge = math.min(math.abs(hu - Metro.U0), math.abs(hu - Metro.U1), math.abs(hv - Metro.V0), math.abs(hv - Metro.V1))
		assert(edge < 60, `the getaway ends {edge} studs from the city's edge`)
		assert((c4.reyesTower.x - T.lobby.x) ^ 2 + (c4.reyesTower.z - T.lobby.z) ^ 2 < 60 ^ 2, "Reyes isn't at Steele Tower")
		assert(c4.hotel.district == "seaport", "the fire isn't at the docks")
		-- Steele on his roof, clear of its things, by the lift; the step only up there.
		assert(T.clear, "no clear spot for Steele on the roof")
		assert(T.top > Metro.Y + 200, "Steele's tower isn't tall")
		local roofStep = Story.byId.story4d.steps[2]
		assert(roofStep.band[1] > Metro.Y + 100 and roofStep.meet == "steele", "the roof step")
		assert(Story.CHAPTERS[4].prize.title == "Hero of Velora" and Story.CHAPTERS[4].prize.coins == 150000 and Story.CHAPTERS[4].prize.gems == 1500, "Kegan's Chapter 4 prize")
		assert(Story.byId.story4d.prize == Story.CHAPTERS[4].prize, "4d carries the prize")
	end)

	test("story: Chapter 5's races are where the plan says, the final only after dark", function()
		local OldRoad = require("../src/shared/OldRoad")
		local Raceway = require("../src/shared/Raceway")
		local want = { story5a = "kings1", story5b = "kings2", story5c = "jett3", story5d = "steele" }
		for qid, rid in want do
			local q, r = Story.byId[qid], SR.byId[rid]
			assert(q and r and q.race == rid and r.quest == qid, `{qid} races {rid}`)
			assert(q.giver.reach == r.giver.reach, `{qid}'s box doesn't start it`)
		end
		-- 5.1 out of the city and down the highway to its Highvale end.
		local h = SR.byId.kings1
		local _, sv = Metro.toCity(h.box.x, h.box.z)
		local last = h.path[#h.path]
		local _, ev = Metro.toCity(last[1], last[2])
		assert(sv > Metro.V0 and ev < Metro.HIGHWAY_FROM + 100, `highway run from v {sv} to {ev}`)
		-- 5.2 on the Raceway's track, from its start line, two laps.
		local w = SR.byId.kings2
		local sx, sz = Raceway.toWorld(Raceway.at(40))
		assert((w.box.x - sx) ^ 2 + (w.box.z - sz) ^ 2 < 4, "the Raceway duel doesn't start just past the line")
		-- (Its box clear of the Grand Prix grid, quick check 5: the GP's false start showed in its countdown.)
		for a = 0, 7 do
			local ang = a * math.pi / 4
			assert(not Raceway.onGrid(w.box.x + math.cos(ang) * SR.BOX, w.box.z + math.sin(ang) * SR.BOX), "the duel's box reaches the grid")
		end
		assert(math.abs(w.s[#w.s] - 2 * Raceway.LENGTH) < 40, "not two laps")
		assert(w.where == "raceway", "GO takes you to the Raceway")
		-- 5.3 the Old Road from where the Warp leaves you, through the tunnel and back; Jett beside
		-- the road, not on it.
		local o = SR.byId.jett3
		local spot = OldRoad.spot()
		-- (Just up the road from where the Warp leaves you, straight ahead, so you drive into it the
		-- right way with Jett's car clear of yours. Play-test 3: warped in beside his car.)
		local ahead = (o.box.x - spot.x) * spot.dx + (o.box.z - spot.z) * spot.dz
		assert(not SR.inBox(o, spot.x, spot.z) and ahead > 30 and ahead < 90, `Jett's box isn't just ahead of the Warp ({ahead})`)
		assert(o.box.dx * spot.dx + o.box.dz * spot.dz > 0.9, "Jett's box faces back toward the Warp")
		local wPortal, ePortal = OldRoad.portalsAlong()
		assert(o.s[#o.s] > 2 * (ePortal - wPortal), "the showdown doesn't go through the tunnel and back")
		local last3 = o.path[#o.path]
		assert((last3[1] - o.box.x) ^ 2 + (last3[2] - o.box.z) ^ 2 < 30 ^ 2, "the showdown doesn't come back")
		assert(o.where == "oldroad", "GO takes you to the Old Road")
		-- (The Warp's way there opens for it alone, before you've found the tunnel.)
		local before = {}
		for _, q in Story.quests() do
			if q.id == "story5c" then
				break
			end
			before[q.id] = Quests.DONE
		end
		assert(Story.opensSecret(before, "tunnel") and not Story.opensSecret(before, "icecave"), "the story's way to the tunnel")
		before.story5c = Quests.DONE
		assert(not Story.opensSecret(before, "tunnel"), "the tunnel's way stays open after Jett's race")
		-- Every race a fair length (not over in a blink), the rivals quicker chapter by chapter.
		for _, id in { "kings1", "kings2", "jett3", "steele" } do
			assert(SR.byId[id].time >= 20 and SR.byId[id].time <= 120, `{id}: {SR.byId[id].time} s`)
		end
		-- A race won counts wherever you've driven on to, at any height (play-test 4: on down the
		-- highway into Highvale, out of the city's height band).
		local q5 = Quests.byId.story5a
		local st5 = q5.steps[1]
		assert(st5.band ~= nil and Quests.at(st5, 0, 0, -400, { [st5.needs] = true }), "the highway win doesn't count in Highvale")
		assert(not Quests.at(st5, 0, 0, -400, {}), "counted before it was won")
		-- The PI each says wins does win, driven well but not perfectly; the starter doesn't (play-test 3).
		for _, id in { "kings1", "kings2", "jett3", "steele" } do
			local r = SR.byId[id]
			local _, _, mine = Phantom.profile(r.path, r.need)
			assert(mine * 1.12 < r.time, `{id}: a PI {r.need} car loses ({mine * 1.12} vs {r.time})`)
			local _, _, starter = Phantom.profile(r.path, 31)
			assert(starter * 1.12 > r.time, `{id}: a starter wins`)
		end
		assert(SR.byId.kings1.pace < SR.byId.kings2.pace and SR.byId.kings2.pace < SR.byId.jett3.pace and SR.byId.jett3.pace < SR.byId.steele.pace, "the rivals get quicker")
		-- 5.4 Steele in his Kingsway GT, downtown, and only after dark.
		local f = SR.byId.steele
		local fu, fv = Metro.toCity(f.box.x, f.box.z)
		assert(Metro.district(fu, fv + 190) == "downtown", `the final starts in {Metro.district(fu, fv + 190)}`)
		assert(f.night and f.car == "kingsway" and f.rival == "steele", "the midnight race")
		local srv = Races.new()
		local car = { id = 1, x = f.box.x, z = f.box.z, speed = 0, driving = true }
		local e = srv:race(1, f.id, 0, true, car, false)
		assert(e and e.op == "no" and e.why == "night", "Steele raced in the day")
		e = srv:race(1, f.id, 0, true, car, true)
		assert(e and e.op == "count", "Steele didn't race at night")
		-- Kegan's Chapter 5 prize, carried by the final.
		local P = Story.CHAPTERS[5].prize
		assert(P.coins == 500000 and P.gems == 5000 and P.car == "kingsway" and P.aura == "kingscrown" and P.title == "King of Velora", "Kegan's Chapter 5 prize")
		assert(Story.byId.story5d.prize == P and Story.byId.story5d.story.chapter == 5, "5d carries the prize")
		local RollOdds = require("../src/shared/RollOdds")
		local aura = nil
		for _, a in RollOdds.SECRET_AURAS do
			if a.id == "kingscrown" then
				aura = a
			end
		end
		assert(aura and aura.luck == 1.7 and aura.name == "Crown", "the Crown aura, x1.7")
	end)
end
