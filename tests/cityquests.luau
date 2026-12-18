--!nocheck
-- Meridian City's everyday Side Quests (shared/CityQuests, Kegan's approved plan 2026-12-18):
-- everyone stands on a sidewalk or a quay, clear of the street's furniture and the harbour's water,
-- each stop is something to see, and the timed runs (fares, dumplings, crates) play through on the
-- server's rules: in time it moves on, run out it doesn't, and going back to where the run starts
-- gives another go.
local Quests = require("../src/shared/SideQuests")
local Server = require("../src/server/SideQuests")
local CityQuests = require("../src/shared/CityQuests")
local QuestProps = require("../src/shared/QuestProps")
local Metro = require("../src/shared/Metro")
local Harbour = require("../src/shared/Harbour")

local CITY = { "fares", "dumplings", "crates", "biscuit", "busker", "paint", "mascot", "cats" }

-- How far (u, v) in the city's frame is from the nearest street's middle line.
local function fromStreet(u, v)
	local best = math.huge
	for _, l in Metro.U_LINES do
		best = math.min(best, math.abs(u - l))
	end
	for _, l in Metro.V_LINES do
		best = math.min(best, math.abs(v - l))
	end
	return best
end

-- Whether (u, v) is on the harbour's quays or its pier and jetty decks (not the water).
local function onQuay(u, v)
	local hu, hv = Metro.harbourBlock()
	local a, b = u - hu, v - hv
	if not Harbour.inBasin(a, b, 1) then
		return math.abs(a) < 166 and math.abs(b) < 166
	end
	local P, H, J = Harbour.PIER, Harbour.HEAD, Harbour.JETTY
	if math.abs(a - P.u) < P.w / 2 - 1 and b < P.v1 then
		return true
	end
	if math.abs(a - H.u) < H.w / 2 - 1 and math.abs(b - H.v) < H.d / 2 - 1 then
		return true
	end
	return math.abs(a - J.u) < J.w / 2 - 0.5 and b > J.v0 + 1
end

return function(test)
	test("city quests: eight everyday quests in Meridian, givers on the sidewalk, at the usual pay", function()
		for _, id in CITY do
			local q = Quests.byId[id]
			assert(q and not q.secret and q.giver and q.giver.city, `{id} missing`)
			assert(q.pay == nil and q.prize == nil, `{id}: the usual pay only`)
			assert(not string.find(q.giver.say .. q.giver.thanks .. q.finish, "·"), `{id}: a dot`)
			for k, s in q.steps do
				assert(Metro.inside(s.x, s.z), `{id} {k} outside Meridian`)
				assert(not Metro.inArena(s.x, s.z, 20), `{id} {k} in the Raceway's arena`)
				-- (A cat's bough: the band starts over it, so the cat's only reached from up there.)
				local lo = if id == "cats" then s.y + 0.5 else s.y
				assert(s.band and s.band[1] <= lo and s.band[2] > s.y + 5, `{id} {k}: no band over the sewer`)
				assert(not string.find(s.text, "·"), `{id} {k}: a dot`)
			end
		end
		local r = Quests.reward(Quests.byId.fares, 4)
		assert(r.coins == 600 + 200 * 4 and r.bucks == nil, "pay")
	end)

	test("city quests: people and stops on the sidewalk (or the harbour's quays), clear of the street's things", function()
		local props = Metro.props()
		local function clear(tag, x, z, r)
			for _, p in props do
				if p.name ~= "car" and (p.x - x) ^ 2 + (p.z - z) ^ 2 < r * r then
					error(`{tag} stands in a {p.name} at {x}, {z}`)
				end
			end
		end
		local f = CityQuests.fares()
		local d = CityQuests.dumplings()
		local c = CityQuests.crates()
		local people = { { "sal", f.sal }, { "mei", d.mei } }
		for k, fare in f.fares do
			table.insert(people, { `fare {k}`, fare.wait })
			local s = fare.stop
			local off = fromStreet(s.u, s.v)
			assert(off > 14 and off < 24, `fare {k} stop {off} from the street`)
		end
		table.insert(people, { "tess", CityQuests.biscuit().tess })
		table.insert(people, { "zia", CityQuests.paint().zia })
		for _, list in { CityQuests.biscuit().trail, CityQuests.busker().lost, CityQuests.paint().shops, CityQuests.mascot().parts } do
			for k, e in list do
				table.insert(people, { `{e.name} {k}`, e.thing })
			end
		end
		for k, o in d.orders do
			table.insert(people, { `order {k}`, o.who })
			assert(o.stop.district == "chinatown", `order {k} not in Chinatown`)
		end
		for _, p in people do
			local off = fromStreet(p[2].u, p[2].v)
			assert(off > 15 and off < 26, `{p[1]} {off} from the street`)
			clear(p[1], p[2].x, p[2].z, 2.6)
			assert(math.abs(p[2].y - (Metro.Y + 0.4)) < 0.05, `{p[1]} not on the sidewalk`)
		end
		for _, p in { { "leroy", CityQuests.busker().leroy }, { "comet", CityQuests.mascot().comet }, { "wall", CityQuests.paint().wall } } do
			clear(p[1], p[2].x, p[2].z, 3)
		end
		for _, p in { { "hank", c.hank }, { "yard", c.yard }, { "pallet", c.pallet } } do
			assert(onQuay(p[2].u, p[2].v), `{p[1]} not on the quay`)
		end
		for k, b in c.boats do
			assert(onQuay(b.stop.u, b.stop.v), `{b.name}'s stop isn't on a quay or deck`)
		end
	end)

	test("city quests: something at every stop, each fare and order with someone there", function()
		local groups = QuestProps.build("winter")
		for _, id in CITY do
			local q = Quests.byId[id]
			for k, s in q.steps do
				local n = 0
				for _, g in groups do
					if g.quest == id and (g.x - s.x) ^ 2 + (g.z - s.z) ^ 2 < 12 ^ 2 then
						n += 1
					end
				end
				assert(n > 0, `{id} {k}: nothing there`)
			end
		end
	end)

	test("city quests: timed runs move on in time, not once run out, and start again where they start", function()
		local now = 1000
		local sq = Server.new(nil, function()
			return true
		end)
		sq.now = function()
			return now
		end
		sq:load(1)
		local function go(x, z, y)
			sq:retry(1, x, z, y)
			local legs = {}
			for id, step in sq.progress[1] do
				legs[id] = sq:legOn(1, id, step)
			end
			return sq:touch(1, x, z, y, Server.flags(sq.progress[1], false, false, false, false, sq.state[1], nil, legs))
		end
		for _, id in CITY do
			local q = Quests.byId[id]
			local y = q.giver.y + 3
			go(q.giver.x, q.giver.z, y)
			assert(sq.progress[1][id] == 1, `{id} didn't start`)
			for k, s in q.steps do
				if s.timed then
					assert(s.timed >= 15 and s.timed <= 90, `{id} {k}: {s.timed} s`)
					-- Too late: nothing.
					now += s.timed + 1
					go(s.x, s.z, y)
					assert(sq.progress[1][id] == k, `{id} {k} moved on run out`)
					-- Back to where it starts, then in time.
					local rx, _, rz = Quests.restartAt(q, k)
					go(rx, rz, y)
					assert(sq:legOn(1, id, k), `{id} {k}: no new go at the start`)
					assert(string.find(sq:legText(1), `{id}={k}:`), `{id} {k}: leg not shown`)
					now += s.timed - 1
				end
				-- (Not from the sewer under the street.)
				go(s.x, s.z, Metro.Y - 30)
				assert(sq.progress[1][id] == k, `{id} {k} reached from under the street`)
				-- (Not from the ground under a cat's bough either.)
				local sy = if s.band[1] > y then s.band[1] + 1 else y
				if sy ~= y then
					go(s.x, s.z, y)
					assert(sq.progress[1][id] == k, `{id} {k} reached from the ground`)
				end
				go(s.x, s.z, sy)
				assert(sq.progress[1][id] == k + 1, `{id} {k} didn't move on`)
			end
			go(q.giver.x, q.giver.z, y)
			assert(sq.progress[1][id] == Quests.DONE, `{id} not finished`)
		end
	end)
	test("city quests: three cats up three park trees, each with a way up to its bough", function()
		local c = CityQuests.cats()
		local props = Metro.props()
		assert(#c.trees == 3, "three trees")
		local hows = {}
		for k, t in c.trees do
			hows[t.how] = true
			local want = CityQuests.TREES[k]
			local wx, wz = Metro.toWorld(want.u, want.v)
			assert((t.x - wx) ^ 2 + (t.z - wz) ^ 2 < 8 ^ 2, `tree {k} not the park's tree there`)
			assert(math.abs(t.y - Metro.Y) < 1.5, `tree {k} not on the ground`)
			-- Nothing else where the bough, the ladder or the crates go (the tree's own trunk aside).
			local sx, sz = math.sin(t.yaw), math.cos(t.yaw)
			for r = t.out - 1, t.out + 13, 1 do
				local x, z = t.x + sx * r, t.z + sz * r
				for _, q in props do
					if q.name ~= "car" and not (q.x == t.x and q.z == t.z) then
						assert((q.x - x) ^ 2 + (q.z - z) ^ 2 > 2.2 ^ 2, `tree {k}: a {q.name} in the way {r} out`)
					end
				end
			end
			-- Out of reach from the ground (a jump is 6.4 studs at most), the band only up there.
			assert(t.bough.y - t.y >= 9, `tree {k}: bough within a jump`)
		end
		assert(hows.ladder and hows.crates and hows.crew, "a ladder, crates and a crew")
		-- The ladder reaches over the bough; the crates step up no more than a crate at a time.
		assert(CityQuests.LADDER_H % 2 == 0 and CityQuests.LADDER_H > CityQuests.BOUGH_Y, "ladder")
		assert(CityQuests.CRATE_H * 4 == CityQuests.BOUGH_Y and CityQuests.CRATE_H < 3, "crates")
		for _, q in props do
			if q.name ~= "car" then
				assert((q.x - c.reyes.x) ^ 2 + (q.z - c.reyes.z) ^ 2 > 2.6 ^ 2, `Reyes stands in a {q.name}`)
			end
		end
	end)
end
