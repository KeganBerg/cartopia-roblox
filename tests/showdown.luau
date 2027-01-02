-- Crew showdowns and squad races (shared/Showdown, server/Showdown), on the Grand Prix's own race.
local Rules = require("../src/shared/Showdown")
local Showdown = require("../src/server/Showdown")
local HubRace = require("../src/server/HubRace")

return function(test)
	local function world()
		local w = { now = 1000, crew = {}, views = {}, paid = {}, over = nil, cars = {}, taken = nil, blocked = {} }
		local A, B = { id = "A", name = "Alphas", tag = "AAA" }, { id = "B", name = "Betas", tag = "BBB" }
		w.A, w.B = A, B
		for uid = 1, 3 do
			w.crew[uid] = A
		end
		for uid = 11, 12 do
			w.crew[uid] = B
		end
		-- A straight road: the grid at z 0, lines every 300 studs to 1200.
		local points = {}
		for i = 1, 4 do
			points[i] = { x = 0, z = i * 300, dx = 0, dz = 1 }
		end
		w.race = HubRace.new({ id = "t", name = "T", color = "#fff", points = points, length = 1200, radius = 40, run = 170, fastest = 400 }, 1, function(_, z)
			return z < 20
		end)
		w.s = Showdown.new({
			clock = function()
				return w.now
			end,
			race = w.race,
			here = function(id)
				local out = {}
				for uid, c in w.crew do
					if c.id == id then
						table.insert(out, uid)
					end
				end
				return out
			end,
			crewOf = function(uid)
				return w.crew[uid]
			end,
			name = function(uid)
				return `D{uid}`
			end,
			grid = function(uid)
				if w.blocked[uid] then
					return false, "finish race"
				end
				w.cars[uid] = { z = 0, v = 0 }
				return true
			end,
			taken = function()
				return w.taken
			end,
			show = function(uid, v)
				w.views[uid] = v
			end,
			pay = function(uid, won)
				w.paid[uid] = if won then "won" else "lost"
				return if won then Rules.PAY.won else Rules.PAY.lost
			end,
			over = function(won, lost, score)
				w.over = `{won.id}>{lost.id} {score.a}:{score.b}`
			end,
		})
		w.sent = {}
		function w.run(secs)
			for _ = 1, secs * 10 do
				w.now += 0.1
				for uid, c in w.cars do
					if w.s.cur and w.s.cur.phase == "race" then
						c.z += c.v * 0.1
					end
				end
				for uid, events in w.s:step(function(uid)
					local c = w.cars[uid]
					if not c then
						return nil
					end
					return 0, c.z, c.v, true
				end) do
					w.sent[uid] = w.sent[uid] or {}
					for _, e in events do
						table.insert(w.sent[uid], e.op .. (if e.why then ":" .. e.why else ""))
					end
				end
			end
		end
		return w
	end

	test("showdown: points, counting as many as the smaller side brought", function()
		local s = Rules.score({ "a", "b", "a", "a" }, { a = 3, b = 1 })
		assert(s.a == 10 and s.b == 8, "one each")
		s = Rules.score({ "a", "b", "b", "a" }, { a = 2, b = 2 })
		assert(s.a == 15 and s.b == 14 and Rules.winner({ "a", "b", "b", "a" }, { a = 2, b = 2 }) == "a", "two each")
		assert(Rules.winner({}, { a = 1, b = 1 }) == nil, "nobody home")
		assert(Rules.PAY.won == 5000 and Rules.PAY.lost == 1000 and Rules.PAY.daily == 3, "Kegan's numbers")
	end)

	test("showdown: asked, accepted, raced and paid", function()
		local w = world()
		assert(w.s:ask(1, w.B) == true, "asked")
		assert(w.views[11].asked and w.views[11].phase == "ask" and w.views[2].us.tag == "AAA", "both crews see it")
		assert(select(2, w.s:ask(11, w.A)) == "showdown on", "one at a time")
		assert(select(2, w.s:answer(2, true)) == "showdown gone", "their own crew can't say yes")
		assert(w.s:answer(12, true) == true, "yes")
		assert(w.views[12].on and w.views[1].on and not w.views[2].on, "the two are on the grid")
		assert(w.s:join(2) == true and w.s:join(2) == true, "GO")
		w.blocked[11] = true
		assert(select(2, w.s:join(11)) == "finish race" and not w.views[11].on, "busy")
		w.run(1)
		assert(w.s:running(1) and w.sent[1][1] == "count", "counting down")
		w.cars[1].v, w.cars[2].v, w.cars[12].v = 60, 40, 50
		w.run(Rules.GRID)
		assert(w.views[3].phase == "race" and w.s.cur.sizes.a == 2 and w.s.cur.sizes.b == 1, "off")
		w.run(23)
		assert(w.views[11].them.pts == 10 and w.views[11].us.pts == 0, "the first home scores")
		w.run(12)
		assert(w.over == "A>B 10:8", tostring(w.over))
		assert(w.paid[1] == "won" and w.paid[2] == "won" and w.paid[12] == "lost" and w.paid[3] == nil, "paid")
		assert(w.views[1].won and w.views[1].coins == 5000 and w.views[12].won == false and w.views[3].won, "told")
		w.run(Rules.SHOWN + 1)
		assert(w.s.cur == nil and w.views[1] == nil and w.views[3] == nil, "put away")
	end)

	test("showdown: said no, run out, and nobody there", function()
		local w = world()
		w.s:ask(1, w.B)
		assert(w.s:answer(11, false) and w.s.cur == nil and w.views[1] == nil, "no")
		assert(select(2, w.s:ask(1, w.B)) == "showdown no", "not again at once")
		w.now += Rules.AGAIN + 1
		assert(w.s:ask(1, w.B), "later")
		w.run(Rules.ASK + 1)
		assert(w.s.cur == nil, "no answer")
		w.s:ask(1, w.B)
		w.s:answer(11, true)
		w.s:leave(11)
		w.crew[11] = nil
		w.run(Rules.GRID + 1)
		assert(w.s.cur == nil and w.over == nil and w.sent[1][#w.sent[1]] == "cancel:alone", "one crew alone: off")
		w.taken = "showdown gp"
		assert(select(2, w.s:ask(1, w.B)) == "showdown gp", "the Grand Prix has the track")
		w.taken = nil
		assert(select(2, w.s:ask(1, nil)) == "showdown gone" and select(2, w.s:ask(99, w.B)) == "no crew", "who?")
	end)

	test("squad race: the squad on the grid, no sides, no pay", function()
		local w = world()
		assert(w.s:squad(1, { 1, 11, 50 }) == true, "opened")
		assert(w.views[50].kind == "squad" and not w.views[50].on and w.views[2] == nil, "the squad's asked")
		assert(w.s:join(50) and select(2, w.s:join(2)) == "showdown gone", "only them")
		w.run(1)
		w.cars[1].v, w.cars[50].v = 60, 50
		w.run(Rules.GRID + 30)
		assert(w.s.cur == nil and next(w.paid) == nil and w.over == nil, "done, no pay")
		assert(table.find(w.sent[1], "done") and table.find(w.sent[50], "done"), "both placed")
	end)
end
