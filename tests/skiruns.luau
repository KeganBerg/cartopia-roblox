-- server/SkiRuns: the timed ski runs' clock, gates, medals and prizes (shared/SkiRaces).
return function(test)
	local Server = require("../src/server/SkiRuns")
	local Races = require("../src/shared/SkiRaces")
	local Runs = require("../src/shared/SnowRuns")
	local Snow = require("../src/shared/Snowcrest")

	-- Down a run through every gate at `speed`; miss: gates to go round, `wide` studs outside.
	local function go(id, speed, miss)
		local s = Server.new()
		local e = s:begin(7, id, 100)
		assert(e.op == "count" and e.goAt == 100 + Races.COUNT and s:racing(7))
		local events = {}
		local now = 100
		local x, _, z = Races.start(id)
		local function look(px, pz, t)
			now += t
			local out, done = s:step({ [7] = { x = px, z = pz, gear = "ski" } }, now)
			for _, ev in out[7] or {} do
				table.insert(events, ev)
			end
			return done[1]
		end
		look(x, z, 1)
		look(x, z, Races.COUNT - 0.99)
		local marks = Races.marks(id)
		local cx, cz = x, z
		for i, m in marks do
			local off = if miss and miss[i] then m.half + 6 else 0
			local tx, tz = Snow.toWorld(m.u + m.du * 1.5 - m.dv * off, m.v + m.dv * 1.5 + m.du * off)
			-- (Straight on at it from up the run, so its line is crossed the right way.)
			local bx, bz = Snow.toWorld(m.u - m.du * 9 - m.dv * off, m.v - m.dv * 9 + m.du * off)
			for _, t in { { bx, bz }, { tx, tz } } do
				local d = math.sqrt((t[1] - cx) ^ 2 + (t[2] - cz) ^ 2)
				local n = math.max(1, math.ceil(d / speed / 0.1))
				local fx, fz = cx, cz
				for k = 1, n do
					local px, pz = fx + (t[1] - fx) * k / n, fz + (t[2] - fz) * k / n
					local done = look(px, pz, d / speed / n)
					if done then
						return done, events
					end
				end
				cx, cz = t[1], t[2]
			end
		end
		return nil, events
	end

	test("skiruns: every gate made, the clock stopped at the line", function()
		for _, r in Runs.LIST do
			local done, events = go(r.key, 40)
			assert(done, `{r.key} never finishes`)
			assert(done[4] == 0, `{r.key}: {done[4]} missed`)
			local made = 0
			for _, e in events do
				made += if e.op == "gate" and e.made then 1 else 0
			end
			assert(made == r.gates, `{r.key}: {made} gates of {r.gates}`)
			assert(done[3] > r.gold * 300 and done[3] < r.bronze * 1000, `{r.key} in {done[3]} ms`)
		end
	end)

	test("skiruns: a missed gate costs two seconds", function()
		local clean = go("edelweiss", 40)
		local done, events = go("edelweiss", 40, { [3] = true, [6] = true })
		assert(done and done[4] == 2, `{done and done[4]} missed`)
		assert(done[3] - clean[3] > 3500 and done[3] - clean[3] < 7000, `{done[3] - clean[3]} ms more`)
		local bad = 0
		for _, e in events do
			bad += if e.op == "gate" and not e.made then 1 else 0
		end
		assert(bad == 2)
	end)

	test("skiruns: warps, taking skis off, setting off early and wandering off all end a run", function()
		local x, _, z = Races.start("devil")
		local function why(steps)
			local s = Server.new()
			s:begin(7, "devil", 0)
			for _, st in steps do
				local out = s:step({ [7] = st[2] }, st[1])
				if out[7] then
					for _, e in out[7] do
						if e.op == "cancel" then
							assert(not s:racing(7))
							return e.why
						end
					end
				end
			end
			return nil
		end
		local at = { x = x, z = z, gear = "board" }
		assert(why({ { 1, at }, { 3.1, { x = x + 40, z = z, gear = "board" } } }) == "false")
		assert(why({ { 3.1, at }, { 3.2, { x = x + 300, z = z, gear = "board" } } }) == "warp")
		assert(why({ { 3.1, at }, { 3.2, { x = x, z = z } } }) == "off")
		assert(why({ { 3.1, at }, { 3.2, nil } }) == "off")
		assert(why({ { 3.1, at }, { 60, at } }) == "lost")
		assert(why({ { 3.1, at }, { 30, at } }) == nil)
	end)

	test("skiruns: medals, first Golds and all three pay once", function()
		local st = {}
		local function finish(id, secs)
			local e, marks = Server.result(st, id, secs * 1000, 0)
			for _, m in marks do
				st[m[1]] = math.max(st[m[1]] or -math.huge, m[2])
			end
			return e
		end
		local e = finish("bunny", 30)
		assert(e.medal == "silver" and e.first and not e.pb and not e.firstGold)
		e = finish("bunny", 24)
		assert(e.medal == "gold" and e.pb and e.firstGold and not e.allGold)
		e = finish("bunny", 23)
		assert(e.pb and not e.firstGold)
		assert(finish("devil", 104).firstGold)
		e = finish("edelweiss", 64)
		assert(e.firstGold and e.allGold)
		e = finish("edelweiss", 200)
		assert(not e.medal and e.best == 64000 and not e.allGold and not e.firstGold)
		local d = Races.decode(Server.medals(st))
		assert(d.bunny.rank == 3 and d.bunny.best == 23000 and d.devil.best == 104000)
		assert(Races.decode(nil).bunny.rank == 0)
		assert(Races.FIRST_GOLD == 5000 and Races.ALL_GOLD.coins == 25000)
	end)
end
