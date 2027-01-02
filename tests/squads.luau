-- Squads (server/Squads): asking, answering, leading and calling everyone along.
local Squads = require("../src/server/Squads")

return function(test)
	local function world()
		local w = { now = 100, views = {}, busy = {} }
		w.s = Squads.new({
			clock = function()
				return w.now
			end,
			name = function(id)
				return `D{id}`
			end,
			show = function(id, v)
				w.views[id] = v
			end,
			busy = function(id)
				return w.busy[id] == true
			end,
		})
		function w.join(by, id)
			assert(w.s:invite(by, id))
			assert(w.s:answer(id, by, true))
		end
		return w
	end
	test("squads: invite, yes and no", function()
		local w = world()
		assert(w.s:invite(1, 2) and w.views[2].asks[1].name == "D1" and w.views[1].sent[1] == 2, "asked")
		assert(w.s:answer(2, 1, false) and w.views[2] == nil and w.views[1] == nil, "no")
		assert(select(2, w.s:invite(1, 2)) == "squad no", "not at once")
		w.now += Squads.AGAIN + 1
		w.join(1, 2)
		assert(#w.views[1].list == 2 and w.views[2].list[1].id == 1 and w.s:together(1, 2), "a squad")
		assert(select(2, w.s:invite(3, 2)) == "squad taken" and select(2, w.s:invite(1, 2)) == "squad already" and select(2, w.s:invite(1, 1)) == "squad already", "taken")
		w.join(2, 3)
		assert(#w.s:list(1) == 3, "anyone in it can ask")
		assert(select(2, w.s:answer(9, 1, true)) == "squad gone", "never asked")
	end)
	test("squads: full, run out", function()
		local w = world()
		for i = 2, Squads.MAX do
			w.join(1, i)
		end
		assert(select(2, w.s:invite(1, 50)) == "squad full", "full")
		w.s:invite(60, 61)
		w.now += Squads.ASK + 1
		w.s:step()
		assert(w.views[61] == nil and w.views[60] == nil, "run out")
	end)
	test("squads: leaving, the next one leads, the last one's free", function()
		local w = world()
		w.join(1, 2)
		w.join(1, 3)
		assert(select(2, w.s:kick(2, 3)) == "squad lead", "only the leader")
		w.s:invite(1, 9)
		w.s:forget(1)
		assert(w.views[2].list[1].id == 2 and #w.views[3].list == 2 and w.views[9] == nil, "D2 leads")
		assert(w.s:kick(2, 3) and w.views[2] == nil and w.views[3] == nil and w.s.of[2] == nil, "over")
		assert(#w.s:list(2) == 1, "alone")
	end)
	test("squads: a call reaches whoever's free", function()
		local w = world()
		w.join(1, 2)
		w.join(1, 3)
		w.join(1, 4)
		w.busy[3] = true
		assert(select(2, w.s:call(2, "race")) == "squad lead" and select(2, w.s:call(8, "race")) == "squad none", "who")
		local got = w.s:call(1, "depths", function(id)
			return id ~= 4
		end)
		assert(#got == 1 and got[1] == 2 and w.views[2].call.kind == "depths" and w.views[3].call == nil and w.views[4].call == nil and w.views[1].call == nil, "called")
		assert(select(2, w.s:call(1, "race")) == "too soon", "not twice")
		w.now += Squads.CALL + 1
		w.s:step()
		assert(w.views[2].call == nil and w.s:call(1, "me"), "gone, and again")
	end)
end
