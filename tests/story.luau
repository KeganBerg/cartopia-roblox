--!nocheck
-- Tests for the story, "Meridian Nights" (shared/Story, shared/StoryRace, server/StoryRace,
-- server/StoryPaint, Maya's garage in shared/Harbour): Chapter 1's four missions chain one after
-- another, every spot is in Meridian on its streets, Jett's race keeps to the roads and is fair (a
-- starter car driven well beats him), the server starts a race only on its step, stopped in the box,
-- and a won race finishes the mission with the chapter's prize; Cruz Orange opens with Chapter 1.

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
	test("story: Chapter 1's four missions, each opening once the one before is done", function()
		local list = Story.quests()
		assert(#list == 4, `{#list} missions`)
		local ids = {}
		for k, q in list do
			assert(not ids[q.id], `{q.id} twice`)
			ids[q.id] = true
			assert(Quests.byId[q.id] == q, `{q.id} not in the Side Quests`)
			assert(q.story and q.story.ch == 1 and q.story.m == k, `{q.id}'s place`)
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
		local last = list[4]
		assert(last.story.chapter == 1 and last.prize == Story.CHAPTERS[1].prize and last.stay, "Jett's race carries the chapter's prize")
		assert(Story.CHAPTERS[1].prize.coins == 25000 and Story.CHAPTERS[1].prize.gems == 250 and Story.CHAPTERS[1].prize.paint == "cruzorange", "Kegan's Chapter 1 prize")
		-- The pay: Kegan's 600 + 200 a level, like any Side Quest.
		local pay = Quests.reward(list[1], 5)
		assert(pay.coins == 600 + 200 * 5 and pay.bucks == nil, `pay {pay.coins}`)
	end)

	test("story: every spot is in Meridian, Maya and Jett on the sidewalk, the timed runs fair", function()
		for _, q in Story.quests() do
			assert(inCity(q.giver.x, q.giver.z), `{q.id}'s giver is out of the city`)
			for k, st in q.steps do
				assert(inCity(st.x, st.z), `{q.id} step {k} is out of the city`)
				if st.timed then
					assert(st.timed >= 30 and st.timed <= 120, `{q.id} step {k}: {st.timed} s`)
					assert(st.needs == `Leg:{q.id}` and st.late and st.restart == "giver", `{q.id} step {k}'s clock`)
				end
			end
		end
		-- Jett stands past the kerb, clear of the road.
		local g = SR.byId.jett1.giver
		local gu, gv = Metro.toCity(g.x, g.z)
		assert(offStreet(gu, gv) > Metro.KERB + 5 and offStreet(gu, gv) < 23, `Jett isn't on the sidewalk ({offStreet(gu, gv)})`)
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
		assert(found, "the car park isn't one of Meridian's")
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
		local x1, _, z1 = SR.at(r, r.time + 5)
		local e = r.path[#r.path]
		assert((x1 - e[1]) ^ 2 + (z1 - e[2]) ^ 2 < 25, "Jett ends at the line")
		assert(SR.inBox(r, r.box.x, r.box.z) and not SR.inBox(r, r.box.x + 60, r.box.z), "the box")
		assert(SR.key(r) == "story.story1d", SR.key(r))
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

	test("story: Chapter 1 played through on the server's rules, the prize paid once", function()
		local paid = {}
		local sq = Server.new(memoryStore(), function(_, quest)
			table.insert(paid, quest.id)
			return true
		end)
		sq:load(1)
		local p = sq.progress[1]
		local legs = {}
		local function at(x, y, z)
			return sq:touch(1, x, z, y + 3, Server.flags(p, false, false, false, false, sq.state[1], { on = false, id = 1 }, legs))
		end
		local list = Story.quests()
		for _, q in list do
			local g = q.giver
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
		assert(#paid == 4 and paid[4] == "story1d", `paid {table.concat(paid, ",")}`)
		assert(Story.chapterDone(1, p) and Story.next(p) == nil, "Chapter 1 done")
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
end
