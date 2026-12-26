-- Snowcrest Peaks' everyday quests (shared/SnowQuests, server/SnowQuests): their people and things
-- stand clear on the ground, the cocoas can be hot by the chairlift, and Snowcat 4 clears every drift.
return function(test)
	local Snow = require("../src/shared/Snowcrest")
	local SQ = require("../src/shared/SnowQuests")
	local Lifts = require("../src/shared/SnowLifts")
	local Quests = require("../src/shared/SideQuests")
	local QuestProps = require("../src/shared/QuestProps")
	local QServer = require("../src/server/SideQuests")
	local Server = require("../src/server/SnowQuests")
	local ROAD = require("../src/shared/Landscape").ROAD_HALF
	local Grid = require("./snowgrid")
	local IDS = { "lostskier", "cocoarun", "ploughpass" }

	-- Nothing in the way of someone (or a thing) standing at s, `pad` round them.
	local function clear(who, s, pad, high)
		for _, b in Grid.around(s.x, s.z) do
			assert(not (b.hi > s.y + 0.7 and b.lo < s.y + (high or 5.5) and Grid.inside(b, s.x, s.z, pad)), `{who} stands in {b.n}`)
		end
	end
	-- Something to stand on at s: the snow, or a floor or paving at its height.
	local function footing(who, s)
		local best = math.abs(Snow.sample(s.x, s.z).h - s.y)
		for _, b in Grid.around(s.x, s.z) do
			if Grid.inside(b, s.x, s.z, 0) then
				best = math.min(best, math.abs(b.hi - s.y))
			end
		end
		assert(best < 0.75, `{who} is {best} off the ground`)
	end
	local function dist(a, b)
		return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
	end

	test("snow quests: Lost Skier, Cocoa Run and Plough the Pass, on the usual pay, their people drawn and standing clear", function()
		local groups = QuestProps.build("winter")
		for _, id in IDS do
			local q = Quests.byId[id]
			assert(q and not q.secret and not q.pay and not q.prize, `{id}: an everyday quest on the usual pay`)
			local g = q.giver
			assert(#g.say < 160 and g.thanks and not string.find(g.say .. g.thanks .. q.finish, "·"), `{id}: the giver's words`)
			assert(QServer.watched(g.x, g.z), `{id}: the server doesn't watch the giver`)
			clear(`{id}'s giver`, g, 1)
			footing(`{id}'s giver`, g)
			local drawn = false
			for _, gr in groups do
				drawn = drawn or (gr.id == `giver:{id}` and gr.folk ~= nil)
			end
			assert(drawn, `{id}: the giver isn't drawn`)
			for k, st in q.steps do
				assert(QServer.watched(st.x, st.z), `{id} {k}: the server doesn't watch it`)
				footing(`{id} {k}`, st)
				assert(#st.text > 20 and #st.text < 170 and not string.find(st.text, "·"), `{id} {k}: its words ({#st.text})`)
				clear(`{id} {k}`, st, if id == "ploughpass" then 5 else 1.2)
			end
		end
		clear("the skier back at the hut", SQ.skier().home, 0.8)
		clear("Snowcat 4", SQ.plough().cat, 7)
	end)

	test("snow quests: the snowcat's blade clears the drift it runs into, not one beside it", function()
		for i, d in SQ.drifts() do
			local one = 2 ^ (i - 1)
			for _, a in { 0, 1.1, 2.6, 4.2 } do
				local fx, fz = math.cos(a), math.sin(a)
				-- Back from the drift along the way it's facing, and off to one side.
				local function at(back, side)
					return d.x - fx * back - fz * side, d.z - fz * back + fx * side
				end
				local x, z = at(15, 11)
				assert(SQ.clear(0, x, z, fx, fz) == one and SQ.clear(0, x, z) == 0, `drift {i}: brushed by the blade's end`)
				x, z = at(24, 0)
				assert(SQ.clear(0, x, z, fx, fz) == 0, `drift {i}: cleared before the blade is there`)
				x, z = at(10, 20)
				assert(SQ.clear(0, x, z, fx, fz) == 0, `drift {i}: cleared from beside it`)
			end
		end
	end)

	test("snow quests: the skier's trail leads down off the roads and the flare never goes out", function()
		local S = SQ.skier()
		local trail = { S.giver, S.pole, S.glove, S.skier }
		for k = 2, 4 do
			local d = dist(trail[k - 1], trail[k])
			assert(d > 80 and d < 520, `clue {k - 1} is {d} on from the last`)
			assert(Snow.sample(trail[k].x, trail[k].z).road > ROAD + 4, `clue {k - 1} is on a road`)
		end
		for t = 0, 20, 0.05 do
			local k = SQ.flare(t)
			assert(k >= 0.55 and k <= 1.01, `the flare burns {k}`)
		end
	end)

	test("snow quests: the cocoas get there hot by the chairlift, with a wait for a chair and time to spare", function()
		local c = SQ.cocoa()
		local s, w = Lifts.stand("chair", "bottom")
		local x, z = Lifts.toWorld("chair", s, w)
		s, w = Lifts.stand("chair", "top", true)
		local x2, z2 = Lifts.toWorld("chair", s, w)
		local walk = (dist(c.giver, { x = x, z = z }) + dist({ x = x2, z = z2 }, c.patrol)) * 1.4 / 16
		local ride = Lifts.ride("chair", "bottom")
		assert(walk + ride + 25 < SQ.COCOA_TIME - 20, `{walk} walking and {ride} riding`)
		assert(Quests.byId.cocoarun.steps[1].timed == SQ.COCOA_TIME)
		assert(SQ.steam(SQ.COCOA_TIME) == 1 and SQ.steam(0) == 0 and SQ.steam(90) < SQ.steam(120))
	end)

	test("snow quests: 12 drifts, a side each in turn, all on the road and in the clear", function()
		local list = SQ.drifts()
		assert(#list == 12 and SQ.ALL == 4095)
		for i, d in list do
			assert(Snow.sample(d.x, d.z).road < ROAD, `drift {i} isn't on the road`)
			assert(d.side == (if i % 2 == 1 then 1 else -1), `drift {i}'s side`)
			footing(`drift {i}`, d)
			-- (Its ends reach the verge: only what stands on its own lane matters.)
			clear(`drift {i}`, d, 4, 4)
			for j, o in list do
				assert(i == j or dist(d, o) > 60, `drifts {i} and {j} are together`)
			end
		end
	end)

	test("snow quests: Snowcat 4 is lent on the quest, near it, and clears the pass once", function()
		local P = SQ.plough()
		assert(Server.canClimb(1, P.cat.x + 5, P.cat.z) == true)
		assert(select(2, Server.canClimb(nil, P.cat.x, P.cat.z)) == "quest" and select(2, Server.canClimb(Quests.DONE, P.cat.x, P.cat.z)) == "quest")
		assert(select(2, Server.canClimb(1, P.cat.x + 60, P.cat.z)) == "far")
		-- (Left up the road: from there, not the depot.)
		local at = Server.parse("7000.0,80.00,-7000.0,1.500")
		assert(at and at[4] == 1.5 and Server.parse("junk") == nil and Server.parse(nil) == nil)
		assert(Server.canClimb(2, 7004, -7000, at) == true and select(2, Server.canClimb(2, P.cat.x, P.cat.z, at)) == "far")

		local sq = QServer.new(nil, function()
			return true
		end)
		sq:load(5)
		local list = SQ.drifts()
		assert(Server.plough(sq, 5, list[1].x, list[1].z) == nil, "ploughed before the quest")
		sq.progress[5].ploughpass = 2
		-- Down the middle of the road: every one's in the blade's way or a small steer off it.
		assert(Server.plough(sq, 5, list[1].x + 20, list[1].z) == nil, "cleared from 20 studs off")
		for i, d in list do
			assert(sq.state[5][SQ.DONE_KEY] == nil, "done early")
			local m = Server.plough(sq, 5, d.x, d.z)
			assert(m and SQ.count(m) == i, `drift {i}`)
			assert(Server.plough(sq, 5, d.x, d.z) == nil, `drift {i} twice`)
		end
		assert(Server.mask(sq, 5) == SQ.ALL and sq.state[5][SQ.DONE_KEY] == 1)
	end)

	test("snow quests: Snowcat 4 is a real snowcat, standing on the ground, its driver inside the cab", function()
		local lo, hi, long = math.huge, -math.huge, 0
		local words = 0
		local pieces = SQ.catPieces()
		for _, p in pieces do
			lo = math.min(lo, p.y - math.min(p.w, p.h, p.d) / 2)
			hi = math.max(hi, p.y)
			long = math.max(long, math.abs(p.v))
			words += if p.text then 1 else 0
		end
		assert(#pieces >= 60 and #pieces <= 130, `{#pieces} pieces`)
		assert(lo > -0.6 and lo < 0.8 and hi < 20 and long > 8 and long < 20, `{lo} to {hi}, {long} long`)
		assert(words >= 1, "its number's gone")
		assert(SQ.CAT_CABIN.hip[2] < hi and SQ.CAT_CABIN.wheel[3] > SQ.CAT_CABIN.hip[3])
	end)
end
