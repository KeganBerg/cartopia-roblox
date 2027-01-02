-- Top HQs: likes, visits, the week's board and its prizes (server/TopHQs).
local Top = require("../src/server/TopHQs")
local CrewHQ = require("../src/server/CrewHQ")
local Rules = require("../src/shared/CrewHQ")

return function(test)
	local function world()
		local w = { now = 0, week = "2027-01-04", last = "2026-12-28", won = {} }
		w.hq = CrewHQ.new({ clock = function()
			return w.now
		end })
		w.crews = {}
		for i, id in { "a", "b", "c", "d" } do
			w.crews[id] = { id = id, name = `Crew {id}`, tag = id, emblem = "🔥", color = "#ff0000" }
			w.hq:change(id, function(h)
				h.level = if id == "d" then 0 else i
				return true
			end)
		end
		w.top = Top.new({
			clock = function()
				return w.now
			end,
			hq = w.hq,
			weeks = function()
				return w.week, w.last
			end,
			crew = function(id)
				return w.crews[id]
			end,
			won = function(id, place, coins)
				table.insert(w.won, `{id}{place}:{coins}`)
			end,
		})
		return w
	end

	test("top HQs: one like a week each, and a visit counted once", function()
		local w = world()
		local c = w.crews.b
		assert(w.top:guest(1, nil) == nil, "nowhere")
		assert(w.top:guest(1, c) == "0|0|Crew b", "a guest")
		assert(w.top:like(1, "b") == true, "liked")
		local no, why = w.top:like(1, "b")
		assert(no == nil and why == "hq liked", "once")
		assert(w.top:guest(1, c) == "1|1|Crew b", "and it shows")
		w.top:forget(1)
		assert(w.top:guest(1, c) == "1|1|Crew b", "on the next server too")
		assert(select(2, w.top:like(1, "b")) == "hq liked", "still once")
		local b = w.top:view()
		assert(b.rows[1].id == "b" and b.rows[1].likes == 1 and b.rows[1].visits == 1, "top")
		w.week, w.last, w.now = "2027-01-11", "2027-01-04", 9999
		assert(w.top:like(1, "b") == true, "and again next week")
	end)

	test("top HQs: the biggest fill the places nobody's liked into, closed crews never show", function()
		local w = world()
		w.top:sizedUp("a", 1)
		w.top:sizedUp("c", 3)
		w.top:sizedUp("d", 0)
		w.top:like(1, "b")
		w.top:like(1, "a")
		w.top:like(2, "b")
		local ids = {}
		for i, r in w.top:view().rows do
			ids[i] = `{r.id}{r.likes}`
		end
		assert(table.concat(ids, " ") == "b2 a1 c0", table.concat(ids, " "))
		w.crews.b = nil
		w.now = 100
		assert(w.top:view().rows[1].id == "a", "closed")
	end)

	test("top HQs: last week's three are paid once", function()
		local w = world()
		for uid = 1, 3 do
			w.top:like(uid, "a")
		end
		w.top:like(1, "b")
		w.top:settle("a")
		assert(#w.won == 0 and w.hq:get("a").fund == 0, "not while it's running")
		w.week, w.last, w.now = "2027-01-11", "2027-01-04", 9999
		for _ = 1, 2 do
			w.top:settle("a")
			w.top:settle("b")
			w.top:settle("c")
		end
		assert(w.hq:get("a").fund == Rules.TOP[1] and w.hq:get("b").fund == Rules.TOP[2] and w.hq:get("c").fund == 0, "in the fund")
		assert(#w.won == 2 and w.top:view().champ == "a", "and told")
	end)

	test("top HQs: a like the store lost can be tried again", function()
		local w = world()
		local real = w.top.deps
		w.top.deps = setmetatable({ ordered = function()
			return { IncrementAsync = function()
				error("down")
			end }
		end }, { __index = real })
		assert(select(2, w.top:like(1, "a")) == "try again", "down")
		w.top.deps = real
		assert(w.top:like(1, "a") == true, "then it goes in")
	end)
end
