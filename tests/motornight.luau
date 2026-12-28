--!nocheck
-- Tests for the night at the Velora Motor Museum (shared/MotorNight): every stop can be won, by somebody
-- at a walk and on a phone, whoever they are and whenever they start; four facts always leave one car;
-- nothing says which before its hall is done.

local M = require("../src/shared/MotorMuseum")
local Halls = require("../src/shared/MotorHalls")
local Night = require("../src/shared/MotorNight")

local Ring = require("../src/shared/MotorRing")
local Kit = require("../src/shared/MotorNightKit")
local Server = require("../src/server/MotorNight")

local WALK = 14 -- a careful walk (the game's own is quicker)
local HOP = 5.6 -- studs up a jump safely manages

return function(test)
	test("motor night: four facts leave one car, three leave two, and every fact is a hall's", function()
		assert(#Night.HALLS == 4 and #Night.SAYS == 4)
		for car = 1, #M.EXHIBITS do
			local facts = Night.factsOf(car)
			local function left(known)
				local n = 0
				for other = 1, #M.EXHIBITS do
					n += if Night.fits(other, known) then 1 else 0
				end
				return n
			end
			assert(left(facts) == 1, `{car}: not the only one`)
			for skip = 1, 4 do
				local known = {}
				for i = 1, 4 do
					known[i] = if i == skip then nil else facts[i]
				end
				assert(left(known) == 2, `{car}: without {skip}`)
			end
			assert(left({}) == 16)
		end
	end)

	test("motor night: what's saved comes back, and a fact is only told once its hall is done", function()
		local none = Night.fromState(nil)
		assert(not none.closing and not Night.allDone(none) and none.tries == 0)
		local s = Night.fromState({ ["motor.closing"] = 1, ["motor.engine"] = 1, ["motor.pick"] = 212, ["motor.gold.chase"] = 1 })
		assert(s.closing and s.done[2] and not s.done[1] and s.tries == 2 and s.gold[4])
		assert(s.facts[2] == (M.EXHIBITS[12].cylinders == 8) and s.facts[1] == nil and s.facts[3] == nil and s.facts[4] == nil)
		local text = Night.encode(s)
		local back = Night.decode(text)
		assert(Night.encode(back) == text)
		for i = 1, 4 do
			assert(back.facts[i] == s.facts[i] and back.done[i] == s.done[i] and back.gold[i] == s.gold[i])
		end
		-- (Never the pick itself: it can't be read off what the client is sent.)
		local other = Night.fromState({ ["motor.closing"] = 1, ["motor.engine"] = 1, ["motor.pick"] = 209, ["motor.gold.chase"] = 1 })
		assert(M.EXHIBITS[9].cylinders == 8 and Night.encode(other) == text or M.EXHIBITS[12].cylinders ~= 8)
		assert(Night.pickOf(0) == nil and Night.pickOf(99) == nil)
	end)

	test("motor night: closing time's hiding places are clear, and Marge's walk and torch never jump", function()
		for _, h in Night.HIDES do
			for _, p in Halls.building() do
				if p.solid and p.y + p.h / 2 > M.P + 0.7 and p.y - p.h / 2 < M.P + 5 and p.n ~= "Wall" then
					local w, d = p.w / 2, p.d / 2
					if p.s == "Cylinder" then
						w, d = p.h / 2, p.d / 2
					end
					assert(math.abs(p.u - h.a) > w + 1 or math.abs(p.v - h.l) > d + 1, `{h.name}: in {p.n}`)
				end
			end
		end
		local last = Night.marge(0)
		for t = 0.05, Night.LAP * 2, 0.05 do
			local g = Night.marge(t)
			assert(math.abs(g.a - last.a) < 0.6, `she jumps at {t}`)
			-- (Her look back over her shoulder is quick, and warned of.)
			if g.mood == last.mood then
				assert(g.da * last.da + g.dl * last.dl > 0.95, `her torch jumps at {t}`)
			end
			if g.mood == "look" and last.mood ~= "look" then
				assert(last.mood == "hm")
			end
			last = g
		end
	end)

	test("motor night: closing time can be done from any moment, at a walk, without a guess", function()
		-- (A step at a time from place to place along the wall and round the desk: out of hiding only
		-- when nothing on the way is lit.)
		local ways = {
			{ { 46, 83 }, { 28, 88.5 }, { -20, 88.5 }, { -23, 80 }, { -36, 80 } },
			{ { -36, 80 }, { -50, 80 }, { -58, 79.4 }, { -67, 79.2 } },
		}
		local function clear(way, t)
			for i = 1, #way - 1 do
				local a, b = way[i], way[i + 1]
				local d = math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
				for q = 0, d, 1 do
					local x, y = a[1] + (b[1] - a[1]) * q / d, a[2] + (b[2] - a[2]) * q / d
					if not Night.hideAt(x, y) and Night.seen(t + q / WALK, x, y) then
						return nil
					end
				end
				t += d / WALK
			end
			return t
		end
		local worst, windows = 0, { 0, 0 }
		for t0 = 0, Night.LAP, 1 do
			local t = t0
			for k, way in ways do
				local from = t
				local done = clear(way, t)
				while not done and t - from < 90 do
					t += 0.25
					done = clear(way, t)
				end
				assert(done, `no way to place {k + 1} from {t0}`)
				t = done
			end
			worst = math.max(worst, t - t0)
		end
		for k, way in ways do
			for t = 0, Night.LAP, 0.25 do
				windows[k] += if clear(way, t) then 0.25 else 0
			end
			-- (Time enough each lap to see she's gone by and go; never so much that you can stroll.)
			assert(windows[k] > 5 and windows[k] < Night.LAP * 0.75, `place {k + 1}: {windows[k]} of {Night.LAP}`)
		end
		assert(worst > Night.CLOSING_LEAST and worst < 80, `{worst}`)
	end)

	test("motor night: the shadow pieces always come right, and never start right", function()
		for user = 1, 60 do
			for round = 1, Night.ROUNDS do
				local at = Night.shadowAt(user * 7919, round, { 0, 0, 0 }, 0)
				assert(not Night.shadowRight(at))
				if round ~= 2 then
					for i = 1, 3 do
						assert(at[i] ~= 0)
					end
				end
				-- Left to right, turning each till it's in place, in whichever moment of the light's.
				local moves = if round == 3 then user % 5 else 0
				local turns = { 0, 0, 0 }
				for i = 1, 3 do
					while Night.shadowAt(user * 7919, round, turns, moves)[i] ~= 0 do
						turns[i] += 1
						assert(turns[i] < 8)
					end
				end
				assert(Night.shadowRight(Night.shadowAt(user * 7919, round, turns, moves)))
				local r, t, m = Night.shadowAnswer(`{round}|{turns[1]},{turns[2]},{turns[3]}|{moves}`)
				assert(r == round and t[1] == turns[1] and t[3] == turns[3] and m == moves)
			end
			-- (When the light moves, at most two presses each put them back: seconds, not a scramble.)
			for _, d in Night.shadows(user, 3).drift do
				assert(d == -1 or d == -2)
			end
		end
		assert(Night.shadowAnswer("4|0,0,0|0") == nil and Night.shadowAnswer("1|0,0|0") == nil and Night.shadowAnswer("") == nil)
	end)

	test("motor night: Big Six can be climbed from any moment, hopping only onto green", function()
		local dt = 0.1
		local function okAt(i, t)
			return (Night.piston(i, t)) == "safe"
		end
		local worst = 0
		for t0 = 0, 2 * Night.REV - 0.5, 0.5 do
			-- (Every piston you could be standing on by now, the first being 0, the ladder's landing.)
			local on = { [0] = true }
			local t, there = t0, nil
			while not there and t - t0 < 90 do
				t += dt
				local new = { [0] = true }
				for i in on do
					if i == 0 or (Night.piston(i, t)) ~= "fire" then
						new[i] = true
					end
					local y = if i == 0 then Night.LANDING.y else Night.pistonTop(i, t)
					if i < 6 then
						local n = Night.pistonTop(i + 1, t + 0.6)
						if n - y < HOP and n - y > -9 and okAt(i + 1, t + 0.6) and okAt(i + 1, t + 1.2) then
							new[i + 1] = true
						end
					elseif Night.LEDGE.y - y < HOP then
						there = t
					end
				end
				on = new
			end
			assert(there, `stuck from {t0}`)
			worst = math.max(worst, there - t0)
		end
		assert(worst < 45, `{worst}`)
		-- Each fires once in two turns, at the top of its stroke, an orange ring first.
		for i = 1, 6 do
			local fired, was = 0, nil
			for t = 0, 2 * Night.REV - 0.05, 0.05 do
				local now = Night.piston(i, t + 0.013)
				if now == "fire" and was ~= "fire" and was then
					fired += 1
					assert(was == "warn")
					assert(Night.pistonTop(i, t) > Night.pistonTop(i, t + Night.REV / 2) + 5, `{i} fires low`)
				end
				was = now
			end
			assert(fired <= 1)
		end
	end)

	test("motor night: the valves lead from the ledge to the top of his head", function()
		local V = Night.VALVES
		local L = Night.LEDGE
		local function gap(a0, l0, r0, a1, l1, r1)
			return math.sqrt((a0 - a1) ^ 2 + (l0 - l1) ^ 2) - r0 - r1
		end
		assert(math.abs(V[1].a - L.a) < L.w / 2 + 8 and V[1].y - L.y < HOP)
		for i = 2, #V do
			assert(gap(V[i].a, V[i].l, V[i].r, V[i - 1].a, V[i - 1].l, V[i - 1].r) < 7, `{i} is too far`)
			assert(V[i].y - V[i - 1].y < HOP - 2)
		end
		assert(Night.HEAD_Y - V[#V].y < HOP and Night.HEAD_Y > V[#V].y)
		assert(math.abs(V[#V].a - Night.SPARK.a) < 4)
		-- (Never two next to each other shut for good: there's always a moment both are up.)
		for i = 1, #V - 1 do
			local both = 0
			for t = 0, Night.VALVE.every, 0.05 do
				if Night.valve(i, t) == 0 and Night.valve(i + 1, t + 0.7) == 0 then
					both += 0.05
				end
			end
			assert(both > 1.5, `{i}: {both}`)
		end
	end)

	test("motor night: the Bumps catch whoever runs, and never whoever keeps an eye on them", function()
		local board = Halls.FUSE_BOARD
		local goal = { board.a - 5, board.l }
		-- look: how a player goes. Runs straight for it, or stops to look round (all of them freeze).
		local function trip(n, count, careful)
			local a, l, t = Night.BOX.a, Night.BOX.l, 0
			local list = {}
			for i = 1, count do
				list[i] = { a = Halls.BUMPS[i].a, l = Halls.BUMPS[i].l }
			end
			while t < 90 do
				t += 1 / 20
				local d = math.sqrt((goal[1] - a) ^ 2 + (goal[2] - l) ^ 2)
				if d < 2 then
					return "won", t
				end
				local near = math.huge
				for _, b in list do
					near = math.min(near, math.sqrt((b.a - a) ^ 2 + (b.l - l) ^ 2))
				end
				-- (Careful: watching, walking backwards round them, unless the lights are out.)
				local dark = Night.dark(n, t)
				local watching = careful and not dark
				local ga, gl = goal[1] - a, goal[2] - l
				local ea, el = ga / d, gl / d
				if careful then
					for _, b in list do
						local xa, xl = a - b.a, l - b.l
						local e = math.sqrt(xa * xa + xl * xl)
						if e < 9 then
							local k = (9 - e) / 9 * 2.6
							local side = if xa * gl - xl * ga > 0 then 1 else -1
							ea += xa / e * k - xl / e * k * side
							el += xl / e * k + xa / e * k * side
						end
					end
				end
				local q = math.max(0.01, math.sqrt(ea * ea + el * el))
				a += ea / q * Night.BUMP.carry / 20
				l += el / q * Night.BUMP.carry / 20
				if not watching then
					local new = {}
					for i, b in list do
						new[i] = Night.bumpStep(b, list, a, l, Night.BUMP.speed[n], 1 / 20)
					end
					list = new
				end
				for _, b in list do
					if Night.bumpTouch(b, a, l) then
						return "caught", t
					end
				end
			end
			return "slow", t
		end
		for n, count in Night.TRIPS do
			local run = trip(n, count, false)
			assert(run == "caught", `trip {n}: running straight there {run}`)
			local safe, took = trip(n, count, true)
			assert(safe == "won", `trip {n}: watching them {safe} at {took}`)
		end
		-- They keep off each other, and stay in the lab.
		local list = {}
		for i, b in Halls.BUMPS do
			list[i] = { a = b.a, l = b.l }
		end
		for _ = 1, 400 do
			for i, b in list do
				list[i] = Night.bumpStep(b, list, 60, 16, 11, 1 / 20)
			end
		end
		for i, b in list do
			assert(M.hallAt(b.a, b.l) == "crash")
			for j = i + 1, #list do
				assert((b.a - list[j].a) ^ 2 + (b.l - list[j].l) ^ 2 > 1.5, `{i} and {j} in one place`)
			end
		end
	end)

	-- ---- The server ----------------------------------------------------------------------------------

	local NIGHT = { night = true, soon = 0, day = 20815 }
	local function game(saved, random)
		local sq = { state = { [7] = saved or {} }, loaded = { [7] = true } }
		function sq.mark(self, uid, key, value)
			if (self.state[uid][key] or -math.huge) >= value then
				return false
			end
			self.state[uid][key] = value
			return true
		end
		local s = Server.new({ sideQuests = sq, random = random })
		local t = 100
		local function at(action, arg, a, l, up, sky)
			local x, z = M.toWorld(a, l)
			return s:act(7, action, arg or "", x, M.worldY(M.F) + (up or 3), z, t, sky or NIGHT)
		end
		return s, at, function(dt)
			t += dt
		end, sq.state[7], function()
			return t
		end
	end
	local function lightsAnswer(round, moves)
		local turns = { 0, 0, 0 }
		for i = 1, 3 do
			while Night.shadowAt(7, round, turns, moves)[i] ~= 0 do
				turns[i] += 1
			end
		end
		return `{round}|{turns[1]},{turns[2]},{turns[3]}|{moves}`
	end
	local function play(at, wait, hall)
		local m = Night.MEET[hall]
		assert(at("start", hall, m.a, m.l) == "go", hall)
		if hall == "lights" then
			wait(5)
			assert(at("lights", lightsAnswer(2, 0), -80, -20) == nil, "round 2 first")
			assert(at("lights", lightsAnswer(1, 0), -80, -20) == "next")
			assert(at("lights", "2|0,0,0|0", -80, -20) == "wrong")
			assert(at("lights", lightsAnswer(2, 0), -80, -20) == "next")
			wait(Night.LIGHT_EVERY * 2 + 1)
			assert(at("lights", lightsAnswer(3, 7), -80, -20) == nil, "a light that never moved so")
			return at("lights", lightsAnswer(3, 2), -80, -20)
		elseif hall == "engine" then
			assert(at("engine", "", Night.SPARK.a, Night.SPARK.l, 50) == nil, "too soon")
			wait(30)
			assert(at("engine", "", Night.SPARK.a, Night.SPARK.l, 3) == nil, "from the floor")
			return at("engine", "", Night.SPARK.a, Night.SPARK.l, 50)
		elseif hall == "crash" then
			local got
			for i = 1, 3 do
				assert(at("fuse", "", 110, -14) == nil, "too soon")
				wait(10)
				assert(at("fuse", "", 60, 18) == nil, "from the box")
				got = at("fuse", "", 110, -14)
				assert(i == 3 or got == "next")
			end
			return got
		end
		local got
		for i = 1, #Ring.CATCHES do
			wait(20)
			got = at("catch", "", 131, 0)
			assert(i == #Ring.CATCHES or got == "next")
		end
		return got
	end

	test("motor night server: nothing by day, nothing from outside, and hiding has to be done", function()
		local _, at, wait, saved = game()
		local DAY = { night = false, soon = 300, day = 20815 }
		local last = Night.HIDES[3]
		assert(at("hide", "", 0, 90, 3, DAY) == nil and at("hide", "", 0, 150) == nil)
		assert(at("closing", "", last.a, last.l) == nil, "never hid")
		assert(at("door", "", Night.DOOR.a, Night.DOOR.l) == nil, "the side door before the first night")
		assert(at("hide", "", 40, 84, 3, { night = false, soon = 20, day = 20815 }) == "go")
		assert(at("closing", "", last.a, last.l) == nil, "at once")
		wait(30)
		assert(at("closing", "", 40, 84) == nil, "from the first place")
		assert(at("start", "lights", -78, -30) == nil, "before it's night for them")
		assert(at("closing", "", last.a, last.l) == "open")
		assert(saved["motor.closing"] == 1 and Night.pickOf(saved["motor.pick"]))
		assert(at("hide", "", 40, 84) == nil)
	end)

	test("motor night server: the whole night, in any order, and a wrong car moves the disguise", function()
		for _, order in { { "lights", "engine", "crash", "chase" }, { "chase", "crash", "engine", "lights" } } do
			local n = 0
			local s, at, wait, saved, now = game({ ["motor.closing"] = 1 }, function(most)
				n += 1
				return if n == 1 then 5 else math.min(most, 5)
			end)
			assert(at("start", order[1], Night.MEET[order[1]].a, Night.MEET[order[1]].l) == nil, "not in the night yet")
			assert(at("door", "", Night.DOOR.a, Night.DOOR.l) == "open")
			assert(Night.pickOf(saved["motor.pick"]) == 5)
			for i, hall in order do
				assert(at("pick", "5", 0, 8) == nil, "before the four have talked")
				local st = s:state(7)
				assert(st.facts[Night.INDEX[hall]] == nil)
				assert(play(at, wait, hall) == "open", hall)
				assert(s:state(7).facts[Night.INDEX[hall]] == Night.factsOf(5)[Night.INDEX[hall]])
				assert(at("start", hall, Night.MEET[hall].a, Night.MEET[hall].l) == nil, "twice")
			end
			local function by(car)
				local slot = M.SLOTS[table.find(M.arrangement(20815), car)]
				return slot.a, slot.l
			end
			assert(at("pick", "9", by(5)) == nil, "a car they aren't at")
			assert(at("pick", "9", by(9)) == "wrong")
			local moved, tries = Night.pickOf(saved["motor.pick"])
			assert(moved ~= 5 and tries == 1, "the disguise stayed put")
			assert(at("pick", tostring(moved), by(moved)) == "frozen")
			assert(at("sunrise", "", 0, 26) == nil)
			wait(Night.FREEZE + 1)
			assert(at("pick", tostring(moved), by(moved)) == "open")
			assert(at("sunrise", "", 0, 26) == "go")
			s:begin(7, now())
			-- (The run: every checkpoint in turn, then out over the carpet.)
			local function drive(a, l, wheel)
				local x, z = M.toWorld(a, l)
				return s:drive(7, x, z, wheel ~= false, now())
			end
			assert(drive(0, 96, false) == nil, "still being put at the wheel")
			assert(drive(0, Ring.OUT.l) == nil, "straight out of the doors")
			for i = 2, #Ring.CHECKS do
				wait(8)
				assert(drive(Ring.at(Ring.CHECKS[i])) == "check")
			end
			assert(drive(0, Ring.OUT.l) == "out")
			assert(saved["motor.out"] == 1 and not s:driving(7) and not s.inside[7])
		end
	end)

	test("motor night server: getting out or away ends it, and what's done stays done", function()
		local s, at, wait, saved, now = game({ ["motor.closing"] = 1, ["motor.fake"] = 1, ["motor.pick"] = 5, ["motor.lights"] = 1 })
		assert(at("door", "", 0, 50) == "open")
		assert(at("sunrise", "", 0, 26) == "go")
		s:begin(7, now())
		wait(6)
		local x, z = M.toWorld(0, 96)
		assert(s:drive(7, x, z, false, now()) == "left" and not s:driving(7))
		assert(at("leave", "", 0, 96) == "left")
		assert(at("sunrise", "", 0, 26) == nil and saved["motor.lights"] == 1 and saved["motor.pick"] == 5)
	end)

	test("motor night server: rematches only after the night, each gold paid once, all four once", function()
		local saved = { ["motor.closing"] = 1, ["motor.pick"] = 5, ["motor.fake"] = 1, ["motor.out"] = 1 }
		for _, h in Night.HALLS do
			saved[Night.key(h.id)] = 1
		end
		local s, at, wait = game(saved)
		assert(at("door", "", Night.DOOR.a, Night.DOOR.l) == "open")
		local coins, gems, titles, open = 0, 0, {}, false
		local function paid()
			return s:golds(7, function(c, g)
				if not open then
					return false
				end
				coins += c
				gems += g
				return true
			end, function(title)
				table.insert(titles, title)
			end)
		end
		for i, h in Night.HALLS do
			assert(play(at, wait, h.id) == "gold", h.id)
			-- (Their town not open: kept, and paid the next time.)
			open = false
			assert(paid() == nil)
			open = true
			local got = paid()
			assert(got.coins == 10000 and got.all == (i == 4))
			assert(paid() == nil)
			assert(play(at, wait, h.id) == "again")
		end
		assert(coins == 4 * 10000 + 75000 and gems == 750 and #titles == 1 and titles[1] == "Friend of the Exhibits")
		-- Too slow is only too slow.
		local m = Night.MEET.engine
		assert(at("start", "engine", m.a, m.l) == "go")
		wait(Night.GOLD.engine + 5)
		assert(at("engine", "", Night.SPARK.a, Night.SPARK.l, 50) == "slow")
	end)

	-- The pieces of a list by their tags.
	local function tagsOf(list)
		local tags = {}
		for _, p in list do
			if p.tag then
				tags[p.tag] = tags[p.tag] or {}
				table.insert(tags[p.tag], p)
			end
		end
		return tags
	end

	test("motor night: every piece the stops move or light is there, under the tag they look for", function()
		local function has(what, list, tags)
			local got = tagsOf(list)
			for _, tag in tags do
				assert(got[tag], `{what}: no {tag}`)
			end
			for _, p in list do
				assert(p.w > 0 and p.h > 0 and p.d > 0 and p.tier == "inside", `{what}: {p.n}`)
			end
		end
		has("closing", Kit.hides(), { "hide1", "hide2", "hide3" })
		has("lights", Kit.lights(), { "chain", "turn1", "turn2", "turn3" })
		has("shadows", Kit.shadows(), { "shadow1", "shadow2", "shadow3" })
		local engine = { "spark", "check" }
		for i = 1, 6 do
			table.insert(engine, `pad{i}`)
			table.insert(engine, `ring{i}`)
		end
		for i in Night.VALVES do
			table.insert(engine, `valve{i}`)
			table.insert(engine, `valvering{i}`)
		end
		has("engine", Kit.engine(), engine)
		has("crash", Kit.crash(), { "spare1", "spare2", "spare3", "carried", "boardring" })
		has("shutter", Kit.shutter(2), { "shutter2" })
		has("housing", Kit.housing(), { "lamp" })
		has("plate", Kit.plate(3), { "plate3" })
		local suns = {}
		for i in Ring.SUNS do
			table.insert(suns, `sun{i}`)
		end
		has("suns", Kit.suns(), suns)
		has("doors", Kit.doors(), {})
	end)

	test("motor night: every exhibit has eyes and lids, whatever the day's arrangement", function()
		for day = 0, 3 do
			local tags = tagsOf(Kit.eyes(day))
			for slot in M.arrangement(day) do
				assert(tags[`eyes{slot}`] and tags[`lid{slot}`], `day {day}, plinth {slot}`)
			end
			assert(tags.eyespip and tags.eyesduchess and tags.eyesbigsix)
		end
	end)

	test("motor night: the rings, pads and valves are drawn where the rules say to stand", function()
		local hides = tagsOf(Kit.hides())
		for i, h in Night.HIDES do
			for _, p in hides[`hide{i}`] do
				assert(math.abs(p.u - h.a) <= h.r + 0.5 and math.abs(p.v - h.l) <= h.r + 0.5, h.name)
			end
		end
		local engine = tagsOf(Kit.engine())
		local B = Halls.BIG_SIX
		for i = 1, 6 do
			local pad = engine[`pad{i}`][1]
			assert(pad.solid and math.abs(pad.u - (B.a + B.first + (i - 1) * B.step)) < 1e-6 and pad.v == B.l)
			assert(math.abs(pad.y + pad.w / 2 - M.F) < 1e-6, "its top at nought, for the client to lift")
		end
		for i, v in Night.VALVES do
			local top
			for _, p in engine[`valve{i}`] do
				top = if p.solid and p.t == 1 then p else top
			end
			assert(top and top.u == v.a and top.v == v.l and math.abs(top.y + top.w / 2 - (M.F + v.y)) < 1e-6, `valve {i}`)
		end
	end)

	test("motor night: the shut doors fill the doorway, a shutter the drive", function()
		local door = Kit.doors()[1]
		assert(door.solid and door.w >= Halls.DOOR.w and door.h >= Halls.DOOR.h and door.v < M.L1)
		local leaf = Kit.shutter(1)[1]
		assert(leaf.w == Kit.SHUTTER.w and leaf.y - leaf.h / 2 == 0, "down to the floor")
		for _, p in Kit.housing() do
			if p.n == "ShutterPost" then
				assert(math.abs(p.u) + p.w / 2 <= Kit.SHUTTER.w / 2 + 1e-6)
			end
		end
	end)
end
