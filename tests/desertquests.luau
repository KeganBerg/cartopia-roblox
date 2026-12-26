-- The Sundown Badlands' everyday quests and gold nuggets (shared/DesertQuests, shared/DesertNuggets,
-- server/DesertQuests, server/DesertNuggets): every spot can be stood on, the runs can be made in
-- time, the prizes are Kegan's.
return function(test)
	local Desert = require("../src/shared/Desert")
	local DQ = require("../src/shared/DesertQuests")
	local Quests = require("../src/shared/SideQuests")
	local QServer = require("../src/server/SideQuests")
	local QuestProps = require("../src/shared/QuestProps")
	local ROAD = require("../src/shared/Landscape").ROAD_HALF

	-- Every piece drawn in the desert that's underfoot or in the way, in cells (as tools/check/assetfit).
	local CELL = 16
	local grid = {}
	local function key(i, j)
		return i * 100000 + j
	end
	for _, name in { "DesertTown", "DesertSites", "DesertPlaces", "DesertHQ", "DesertSpeed", "DesertRally", "DesertQuests", "DesertCover" } do
		for _, sp in require(`../src/shared/{name}`).spots("summer") do
			local c, sn = math.cos(sp.yaw or 0), math.sin(sp.yaw or 0)
			for _, p in sp.pieces or sp.make() do
				if p.lod ~= "mid" and (p.t or 0) <= 0.9 and math.abs(p.rx or 0) <= 0.6 and (p.s == "Cylinder" or math.abs(p.rz or 0) <= 0.6) then
					local w, h, d = p.w or 1, p.h or 1, p.d or 1
					local circle = nil
					if p.s == "Cylinder" and math.abs(math.abs(p.rz or 0) - math.pi / 2) < 0.15 then
						h, circle = w, d / 2
					elseif p.s == "Ball" then
						circle = math.max(w, d) / 2
					end
					local x, z = sp.x + p.u * c + p.v * sn, sp.z - p.u * sn + p.v * c
					local y = sp.y - 0.6 + p.y
					local yaw = (sp.yaw or 0) + (p.ry or 0)
					local b = { x = x, z = z, lo = y - h / 2, hi = y + h / 2, c = math.cos(yaw), s = math.sin(yaw), hw = w / 2, hd = d / 2, circle = circle, n = p.n, solid = p.solid }
					local r = (circle or math.sqrt(w * w + d * d) / 2) + 2
					for i = math.floor((x - r) / CELL), math.floor((x + r) / CELL) do
						for j = math.floor((z - r) / CELL), math.floor((z + r) / CELL) do
							grid[key(i, j)] = grid[key(i, j)] or {}
							table.insert(grid[key(i, j)], b)
						end
					end
				end
			end
		end
	end
	local function around(x, z)
		return grid[key(math.floor(x / CELL), math.floor(z / CELL))] or {}
	end
	local function inside(b, x, z, pad)
		if b.circle then
			return (x - b.x) ^ 2 + (z - b.z) ^ 2 <= (b.circle + pad) ^ 2
		end
		local dx, dz = x - b.x, z - b.z
		return math.abs(dx * b.c - dz * b.s) <= b.hw + pad and math.abs(dx * b.s + dz * b.c) <= b.hd + pad
	end
	-- Nothing in the way of someone (or a thing) standing at s, `pad` round them.
	local function clear(who, s, pad, high)
		for _, b in around(s.x, s.z) do
			assert(not (b.hi > s.y + 0.6 and b.lo < s.y + (high or 5.5) and inside(b, s.x, s.z, pad)), `{who} stands in {b.n}`)
		end
	end

	test("desert quests: Fossil Dig, Water for the Spur and Lost in the Canyon, on the usual pay, their people drawn and standing clear", function()
		local groups = QuestProps.build("summer")
		for _, id in { "fossils", "water", "losthiker" } do
			local q = Quests.byId[id]
			assert(q and not q.secret and not q.pay and not q.prize, `{id}: an everyday quest on the usual pay`)
			local g = q.giver
			assert(#g.say < 160 and g.thanks and not string.find(g.say .. g.thanks .. q.finish, "·"), `{id}: the giver's words`)
			assert(Desert.inBox == nil or Desert.inBox(g.x, g.z), `{id}: the giver's out of the desert`)
			assert(QServer.watched(g.x, g.z), `{id}: the server doesn't watch the giver`)
			clear(`{id}'s giver`, g, 1)
			local drawn = false
			for _, gr in groups do
				drawn = drawn or (gr.id == `giver:{id}` and gr.folk ~= nil)
			end
			assert(drawn, `{id}: the giver isn't drawn`)
			for k, st in q.steps do
				assert(QServer.watched(st.x, st.z), `{id} {k}: the server doesn't watch it`)
				assert(math.abs(Desert.sample(st.x, st.z).h - st.y) < 0.7, `{id} {k}: not on the ground`)
				assert(#st.text > 20 and #st.text < 170 and not string.find(st.text, "·"), `{id} {k}: its words ({#st.text})`)
				clear(`{id} {k}`, st, 2)
			end
		end
		for _, gr in groups do
			if (gr.quest == "fossils" or gr.quest == "water" or gr.quest == "losthiker") and not gr.folk then
				assert(#gr.pieces >= 6 and #gr.pieces <= 60, `{gr.id}: {#gr.pieces} pieces`)
			end
		end
		local h = DQ.hiker()
		clear("the hiker at the motel", h.home, 0.8)
	end)

	test("desert quests: the bones lie off the roads and the finder beeps quicker toward them", function()
		local f = DQ.fossils()
		assert(#f.bones == 4 and #Quests.byId.fossils.steps == 4)
		for k, b in f.bones do
			assert(Desert.sample(b.x, b.z).road > ROAD + 4, `bone {k} is by a road's middle`)
			-- (Level enough to walk up to and dig.)
			for _, d in { { 5, 0 }, { -5, 0 }, { 0, 5 }, { 0, -5 } } do
				assert(math.abs(Desert.sample(b.x + d[1], b.z + d[2]).h - b.y) < 2.5, `bone {k} is on a slope`)
			end
			local st = Quests.byId.fossils.steps[k]
			assert(st.quiet and st.finder and st.needs == DQ.dugKey(k), `bone {k}: found by the finder only`)
			assert(string.match(DQ.dugKey(k), "^[%w_]+%.[%w_]+$"), "not a side-quest state key")
			assert(#DQ.BONES[k].short <= 36, `bone {k}: its place on the finder`)
		end
		assert(DQ.signal(400) == 0 and DQ.beepEvery(0) == nil and DQ.signal(0) == 1)
		local last = math.huge
		for d = 330, 0, -30 do
			local every = DQ.beepEvery(DQ.signal(d))
			assert(every < last and every >= 0.2 and every <= 1.8, `at {d}: {every} s`)
			last = every
		end
	end)

	test("desert quests: a bone's dug up only by it, on foot, in turn, and moves the quest on", function()
		local Server = require("../src/server/DesertQuests")
		local paid = 0
		local sq = QServer.new(nil, function()
			paid += 1
			return true
		end)
		local bones = DQ.fossils().bones
		local g = Quests.byId.fossils.giver
		assert(not Server.dig({ sideQuests = sq }, 7, 1, bones[1].x, bones[1].y, bones[1].z), "dug before the quests loaded")
		sq:load(7)
		local function at(s)
			sq:touch(7, s.x, s.z, s.y + 3, QServer.flags(sq.progress[7], false, nil, nil, nil, sq.state[7]))
		end
		assert(not Server.dig({ sideQuests = sq }, 7, 1, bones[1].x, bones[1].y, bones[1].z), "dug before Dr. Flint asked")
		at(g)
		assert(sq.progress[7].fossils == 1, "Dr. Flint didn't start it")
		for k, b in bones do
			at(b)
			assert(sq.progress[7].fossils == k, `bone {k}: moved on without digging`)
			assert(not Server.dig({ sideQuests = sq }, 7, k, b.x + 40, b.y, b.z), "dug from 40 studs away")
			assert(not Server.dig({ sideQuests = sq }, 7, k % 4 + 1, b.x, b.y, b.z), "dug another bone")
			assert(not Server.dig({ sideQuests = sq }, 7, "x", b.x, b.y, b.z) and not Server.dig({ sideQuests = sq }, 7, 0.5, b.x, b.y, b.z))
			assert(Server.dig({ sideQuests = sq }, 7, k, b.x + 6, b.y + 3, b.z), `bone {k}: not dug up`)
			at(b)
			assert(sq.progress[7].fossils == k + 1, `bone {k}: didn't move on`)
		end
		at(g)
		assert(sq.progress[7].fossils == Quests.DONE and paid == 1, "Dr. Flint didn't finish it")
	end)

	test("desert quests: the well's by the road in Gulch City, the run back can be driven in time", function()
		local w = DQ.water()
		local q = Quests.byId.water
		local wx, wz = Desert.toWorld(DQ.WELL.u, DQ.WELL.v)
		assert(math.sqrt((wx - w.well.x) ^ 2 + (wz - w.well.z) ^ 2) < 16, "the stop isn't at the well")
		-- (You stop beside the road, not out in it.)
		local road = Desert.sample(w.well.x, w.well.z).road
		assert(road > ROAD and road < ROAD + 26, `the stop's {road} off the road`)
		assert(q.steps[2].timed == w.time and q.steps[2].late and q.stay)
		-- (The average speed it takes: brisk, for a starter car too.)
		local speed = w.length / w.time
		assert(speed > 18 and speed < 30, `the run needs {speed} studs a second`)
		local gx, gz = q.giver.x - q.steps[2].x, q.giver.z - q.steps[2].z
		assert(math.sqrt(gx * gx + gz * gz) < 20, "the drop isn't by the Rusty Spur's cook")
		-- The windmill: its fan turns, it can be climbed, it's lettered.
		local seen = { fan = false, ladder = false, sign = false, name = false }
		for _, p in DQ.spots()[1].make() do
			seen.fan = seen.fan or (p.n == "MillBlade" and p.spin ~= nil)
			seen.ladder = seen.ladder or (p.s == "Truss" and p.solid == true)
			seen.sign = seen.sign or p.text == "WINDMILL WELL"
			seen.name = seen.name or p.text == "GULCH CITY"
		end
		assert(seen.fan and seen.ladder and seen.sign and seen.name, "the windmill's fan, ladder or lettering")
	end)

	test("desert quests: the hiker waits down in Rattlesnake Canyon after dark and is driven to the motel", function()
		local h = DQ.hiker()
		assert(h.hiker.y < Desert.FLOOR_Y - 25, "not down in the canyon")
		for _, d in { { 8, 0 }, { -8, 0 }, { 0, 8 }, { 0, -8 } } do
			assert(math.abs(Desert.sample(h.hiker.x + d[1], h.hiker.z + d[2]).h - h.hiker.y) < 4, "on the canyon's wall")
		end
		assert(h.hiker.y + DQ.SIGNAL_UP > Desert.FLOOR_Y + 60, "the beam doesn't clear the rim")
		local lit, dark = 0, 0
		for t = 0, 4.2, 0.05 do
			local k = DQ.flash(t)
			assert(k >= 0 and k <= 1)
			if k > 0.8 then
				lit += 1
			elseif k == 0 then
				dark += 1
			end
		end
		assert(lit > 5 and dark > 20, "it doesn't flash")
		local p = {}
		local function at(st, flags)
			for _, ch in Quests.move(p, st.x, st.z, st.y, flags) do
				p[ch.id] = ch.step
			end
		end
		local q = Quests.byId.losthiker
		at(q.giver, {})
		at(q.steps[1], {})
		assert(p.losthiker == 1, "found by day")
		at(q.steps[1], { Night = true })
		at(q.steps[2], { Night = true })
		assert(p.losthiker == 2, "brought back on foot")
		at(q.steps[2], { Driving = true })
		assert(p.losthiker == Quests.DONE, "not finished at the motel")
	end)

	test("desert nuggets: 25 on surfaces you can stand on, hints, the counter, the prize once", function()
		local Nuggets = require("../src/shared/DesertNuggets")
		local Server = require("../src/server/DesertNuggets")
		assert(Nuggets.TOTAL == 25, `{Nuggets.TOTAL} nuggets`)
		-- Kegan's prize (2026-12-25).
		local P = Nuggets.PRIZE
		assert(P.coins == 75000 and P.gems == 750 and P.title == "Prospector" and P.skin == "desertcopper", "the prize changed")
		local def = require("../src/shared/Game/data").skinDef(P.skin)
		assert(def and def.unlock and def.unlock.event == "nuggets" and def.name == P.skinName, "the Desert Copper paint isn't in the game's paints")
		for _, k in { Nuggets.key("pool"), Nuggets.PRIZE_KEY, Nuggets.PAINT_KEY } do
			assert(string.match(k, "^[%w_]+%.[%w_]+$"), `{k}: not a side-quest state key`)
		end
		local seen, perArea = {}, {}
		for _, n in Nuggets.LIST do
			assert(not seen[n.id], `{n.id}: twice`)
			seen[n.id] = true
			assert(table.find(Nuggets.AREAS, n.area) and Nuggets.ICONS[n.area], `{n.id}: no area {n.area}`)
			perArea[n.area] = (perArea[n.area] or 0) + 1
			assert(n.kind == "lump" or n.kind == "quartz", `{n.id}: kind {n.kind}`)
			assert(QServer.watched(n.x, n.z), `{n.id}: outside the side quests' watched land`)
			assert(not string.find(n.hint, "·") and #n.hint <= 44 and #n.hint >= 12, `{n.id}: hint "{n.hint}"`)
			-- Resting on something: the highest surface under it sits 1.2-2 under its middle.
			local top, who = Desert.sample(n.x, n.z).h, "ground"
			assert(top < n.y, `{n.id}: under the ground`)
			for _, b in around(n.x, n.z) do
				if inside(b, n.x, n.z, 0) and b.hi <= n.y and b.hi > top then
					top, who = b.hi, b.n
				end
			end
			local gap = n.y - top
			assert(gap >= 1.2 and gap <= 2.3, `{n.id}: {gap} over {who}`)
			for _, b in around(n.x, n.z) do
				assert(not (b.hi > n.y - 0.9 and b.lo < n.y + 1.2 and inside(b, n.x, n.z, 0.8)), `{n.id}: inside {b.n}`)
			end
			for _, o in Nuggets.LIST do
				if o ~= n then
					assert(math.sqrt((o.x - n.x) ^ 2 + (o.z - n.z) ^ 2) > 18 or math.abs(o.y - n.y) > 25, `{n.id}: right by {o.id}`)
				end
			end
		end
		for _, a in Nuggets.AREAS do
			assert(perArea[a] == 5, `{a}: {perArea[a]} nuggets`)
		end
		-- The server: a player walks to every one; the prize is paid once.
		local sq = QServer.new(nil, function()
			return true
		end)
		local paid, titles, skins = 0, 0, 0
		local server = Server.new({
			sideQuests = sq,
			pay = function(_uid, coins, gems)
				assert(coins == 75000 and gems == 750)
				paid += 1
				return true
			end,
			giveTitle = function(_uid, t)
				assert(t == "Prospector")
				titles += 1
				return true
			end,
			grantSkin = function(_uid, skin)
				assert(skin == "desertcopper")
				skins += 1
				return true
			end,
		})
		local first = Nuggets.LIST[1]
		assert(#server:touch(7, first.x, first.y, first.z) == 0, "counted before the side quests loaded")
		sq:load(7)
		local prizes = 0
		for i, n in Nuggets.LIST do
			local ev = server:touch(7, n.x, n.y + 1.4, n.z)
			assert(ev[1] and ev[1].op == "got" and ev[1].id == n.id and ev[1].n == i, `{n.id}: not found`)
			for _, e in ev do
				if e.op == "prize" then
					prizes += 1
				end
			end
			assert(#server:touch(7, n.x, n.y, n.z) == 0, `{n.id}: found twice`)
		end
		assert(prizes == 1 and paid == 1 and titles == 1 and skins == 1, `{prizes} cards, {paid} paid, {titles} titles, {skins} paints`)
	end)
end
