--!nocheck
-- The cliff camps' everyday Side Quests (shared/CampQuests, Kegan's approved plan 2026-12-18):
-- Lost Hikers, Birdwatch, Silas's Errands and the Night Sky Survey. Everyone stands on their camp's
-- pad clear of its things, every spot out in the land is clear ground, and each quest plays through
-- on the server's rules (the eagle only from the tower's catwalk, the comets one a night, Silas's
-- errands only once his shack's chest is open).
local Quests = require("../src/shared/SideQuests")
local Server = require("../src/server/SideQuests")
local CampQuests = require("../src/shared/CampQuests")
local QuestProps = require("../src/shared/QuestProps")
local Landscape = require("../src/shared/Landscape")

local CAMP = { "hikers", "birds", "errands", "survey" }

return function(test)
	test("camp quests: four everyday quests with givers, at the usual pay", function()
		for _, id in CAMP do
			local q = Quests.byId[id]
			assert(q and not q.secret and q.giver, `{id} missing`)
			assert(q.pay == nil and q.prize == nil, `{id}: the usual pay only`)
			assert(not string.find(q.giver.say .. q.giver.thanks .. q.finish, "·"), `{id}: a dot`)
			for k, s in q.steps do
				assert(not string.find(s.text, "·"), `{id} {k}: a dot`)
				local m = math.max(math.abs(s.x), math.abs(s.z))
				assert(m < Landscape.REACH - 40, `{id} {k} outside the world`)
				assert(not Landscape.inRock(s.x, s.z, 4), `{id} {k} in the rim's rock`)
			end
		end
	end)

	test("camp quests: the camps' people on their pads, clear of the camps' things", function()
		local h, b, sv = CampQuests.hikers(), CampQuests.birds(), CampQuests.survey()
		local people = {
			{ "Dale", h.camp, h.dale },
			{ "Wren", b.camp, b.wren },
			{ "Orla", sv.camp, sv.orla },
		}
		for k, st in h.home do
			table.insert(people, { `hiker {k} home`, h.camp, st })
		end
		for _, p in people do
			local c, st = p[2], p[3]
			assert(Landscape.camp(st.x, st.z) == 0, `{p[1]} off the pad`)
			assert(math.abs(st.y - c.y) < 0.5, `{p[1]} not at the pad's level`)
			assert(CampQuests.campClear(c, st.u, st.v, 2.5), `{p[1]} stands in the camp's things`)
			assert(not Landscape.inRock(st.x, st.z, 6), `{p[1]} in the rock`)
		end
		-- Each giver is the quest's giver, and apart from the others.
		assert(Quests.byId.hikers.giver.x == h.dale.x and Quests.byId.birds.giver.x == b.wren.x and Quests.byId.survey.giver.x == sv.orla.x, "givers")
		for i = 1, #people do
			for j = i + 1, #people do
				local a, c = people[i][3], people[j][3]
				assert((a.x - c.x) ^ 2 + (a.z - c.z) ^ 2 > 4 ^ 2, `{people[i][1]} and {people[j][1]} on top of each other`)
			end
		end
	end)

	test("camp quests: the hikers and shore birds out on clear ground, the eagle by the cliff", function()
		local h, b = CampQuests.hikers(), CampQuests.birds()
		for k, st in h.lost do
			assert(CampQuests.wildClear(st.x, st.z, 9), `hiker {k} isn't on clear ground`)
			assert(math.abs(Landscape.sample(st.x, st.z).h - st.y) < 0.5, `hiker {k} not on the ground`)
			-- (Out in the land: a drive from the station, not on its pad.)
			local d = math.sqrt((st.x - h.camp.x) ^ 2 + (st.z - h.camp.z) ^ 2)
			assert(d > 150 and d < 600, `hiker {k} {d} from the station`)
		end
		for k, st in b.shore do
			assert(CampQuests.wildClear(st.x, st.z, 6), `bird {k} isn't on clear ground`)
			-- By the water: the lake within 40 of the spot, the way the bird faces.
			local wx, wz = st.x + math.sin(st.yaw) * 40, st.z + math.cos(st.yaw) * 40
			assert(Landscape.lakeQ(wx, wz) < 1, `bird {k} isn't by the water`)
			assert(Quests.nearInland(st.x, st.z), `bird {k}: the server doesn't look there`)
		end
		local sn = b.snag
		local su, sv = CampQuests.toCamp(b.camp, sn.x, sn.z)
		assert(CampQuests.campClear(b.camp, su, sv, 3), "the eagle's snag stands in the camp's things")
		assert(not Landscape.inRock(sn.x, sn.z, 2), "the eagle's snag is in the rock")
		-- The catwalk is the lookout's deck, at its back.
		local cu, cv = CampQuests.toCamp(b.camp, b.catwalk.x, b.catwalk.z)
		assert(math.abs(cu) < 1 and cv > CampQuests.TOWER_V + 5.5 and cv < CampQuests.TOWER_V + 8, "the catwalk's spot")
	end)

	test("camp quests: something at every stop, the comets only at night", function()
		local groups = QuestProps.build("winter")
		for _, id in CAMP do
			local q = Quests.byId[id]
			for k, s in q.steps do
				local n = 0
				for _, g in groups do
					if g.quest == id and (g.x - s.x) ^ 2 + (g.z - s.z) ^ 2 < 14 ^ 2 then
						n += 1
					end
				end
				assert(n > 0, `{id} {k}: nothing there`)
			end
		end
		local comets = 0
		for _, g in groups do
			if string.sub(g.id, 1, 6) == "comet:" then
				comets += 1
				assert(g.night and g.lo == g.hi, `{g.id}: night only, its own night`)
			end
			-- (Silas's giver is client/Catacombs' own.)
			assert(g.id ~= "giver:errands", "Silas drawn twice")
		end
		assert(comets == 3, "three comets")
	end)

	test("camp quests: each plays through (the eagle from the catwalk, comets one a night, Silas after his chest)", function()
		local sq = Server.new(nil, function()
			return true
		end)
		sq:load(1)
		local night = { on = true, id = 10, mid = false }
		local function go(x, z, y)
			sq.nightNow = night.id
			return sq:touch(1, x, z, y, Server.flags(sq.progress[1], false, false, false, false, sq.state[1], night, {}))
		end
		-- Silas's errands aren't his to give till his shack's chest is open.
		local e = Quests.byId.errands
		go(e.giver.x, e.giver.z, e.giver.y + 3)
		assert((sq.progress[1].errands or 0) == 0, "errands offered before the chest")
		assert(sq.progress[1].cata1 == 1, "Silas's secret starts first")
		sq.progress[1].cata1 = 2
		go(e.giver.x, e.giver.z, e.giver.y + 3)
		assert(sq.progress[1].errands == 1, "errands not offered after the chest")
		for _, id in CAMP do
			local q = Quests.byId[id]
			if id ~= "errands" then
				go(q.giver.x, q.giver.z, q.giver.y + 3)
				assert(sq.progress[1][id] == 1, `{id} didn't start`)
			end
			for k, s in q.steps do
				local y = s.y + 3
				if s.band then
					-- (Not from the ground under the catwalk.)
					go(s.x, s.z, s.y - 30)
					assert(sq.progress[1][id] == k, `{id} {k} reached from under it`)
					y = s.band[1] + 1
				end
				if s.needs == "NewNight:survey" then
					-- By day, nothing; the same night again, nothing; a new night, yes.
					night = { on = false, id = night.id, mid = false }
					go(s.x, s.z, y)
					assert(sq.progress[1][id] == k, `{id} {k} reached by day`)
					night = { on = true, id = night.id + (if k > 1 then 0 else 1), mid = false }
					if k > 1 then
						go(s.x, s.z, y)
						assert(sq.progress[1][id] == k, `{id} {k} twice in a night`)
						night = { on = true, id = night.id + 1, mid = false }
					end
				end
				go(s.x, s.z, y)
				assert(sq.progress[1][id] == k + 1, `{id} {k} didn't move on`)
			end
			go(q.giver.x, q.giver.z, q.giver.y + 3)
			assert(sq.progress[1][id] == Quests.DONE, `{id} not finished`)
		end
	end)
end
