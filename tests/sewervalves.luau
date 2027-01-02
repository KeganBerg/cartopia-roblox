--!nocheck
-- Tests for the sewer valves' server (server/SewerValves): a wheel only turns for a player standing
-- at it, on its step of the sewer quest, and not twice in half a second.

local Sewer = require("../src/shared/Sewer")
local Metro = require("../src/shared/Metro")
local Quests = require("../src/shared/SideQuests")
local Server = require("../src/server/SideQuests")
local Valves = require("../src/server/SewerValves")

local function at(k, y)
	local v = Sewer.valves()[k]
	return { X = v.x, Y = y or Sewer.FLOOR + 3, Z = v.z }
end

-- A player (1) on valve k's step of the quest.
local function player(k)
	local sq = Server.new(nil, function()
		return true
	end)
	sq:load(1)
	sq.progress[1] = { sewer = Valves.STEPS[k] }
	return sq
end

local function turned(sq, k)
	return ((sq.state[1] or {})[Sewer.valveKey(k)] or 0) > 0
end

return function(test)
	test("sewer valves: each has its own step, and turning it there lets the step count", function()
		local q = Quests.byId.sewer
		for k = 1, 3 do
			assert(Valves.STEPS[k] and q.steps[Valves.STEPS[k]].needs == Sewer.valveKey(k), `valve {k}'s step`)
			local sq = player(k)
			assert(Valves.turn(sq, {}, 1, k, at(k), 0), `valve {k} didn't turn`)
			assert(turned(sq, k), `valve {k} wasn't marked`)
			local st = q.steps[Valves.STEPS[k]]
			sq:touch(1, st.x, st.z, Sewer.FLOOR + 3, Server.flags(sq.progress[1], false, false, false, false, sq.state[1]))
			assert(sq.progress[1].sewer == Valves.STEPS[k] + 1, `valve {k} turned but its step didn't count`)
		end
	end)

	test("sewer valves: not from afar, from the street, out of turn, or with nobody there", function()
		local function no(k, sent, pos, why)
			local sq = player(k)
			assert(not Valves.turn(sq, {}, 1, sent, pos, 0), why)
			for v = 1, 3 do
				assert(not turned(sq, v), `{why}: marked valve {v}`)
			end
		end
		local far = at(1)
		far.X += Sewer.VALVE_NEAR * 3
		no(1, 1, far, "from afar")
		no(1, 1, at(1, Metro.Y + 3), "from the street above")
		no(1, 1, at(2), "from another valve")
		no(1, 2, at(2), "valve II before valve I")
		no(2, 1, at(1), "valve I again")
		no(1, 1, nil, "with no character")
		for _, junk in { "1", 0, 4, 1.5, 0 / 0, {}, true } do
			no(1, junk, at(1), `sent {tostring(junk)}`)
		end
		no(1, nil, at(1), "sent nothing")
		-- (A player whose quests haven't loaded.)
		assert(not Valves.turn(Server.new(nil, function() return true end), {}, 9, 1, at(1), 0), "before loading")
	end)

	test("sewer valves: a second try within half a second is ignored, for that player only", function()
		local sq, last = player(1), {}
		local far = at(1)
		far.X += Sewer.VALVE_NEAR * 3
		assert(not Valves.turn(sq, last, 1, 1, far, 10), "from afar")
		assert(not Valves.turn(sq, last, 1, 1, at(1), 10.3) and not turned(sq, 1), "too soon")
		sq:load(2)
		sq.progress[2] = { sewer = Valves.STEPS[1] }
		assert(Valves.turn(sq, last, 2, 1, at(1), 10.3), "another player was held up")
		assert(Valves.turn(sq, last, 1, 1, at(1), 10.6) and turned(sq, 1), "after the wait")
	end)
end
