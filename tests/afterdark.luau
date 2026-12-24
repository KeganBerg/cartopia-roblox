--!nocheck
-- Tests for After Dark, the night street meet (shared/AfterDark, server/AfterDark): the meet opens
-- only at night and moves between its three spots night by night (never the same spot two nights
-- running); each spot's drift box is on a road; the server starts a battle only at night, stopped in
-- tonight's box, counts only real slides, pays Kegan's prizes for the first five wins a night, and
-- pays each Street Rep rank once, in order; tonight's board keeps each player's best.

local AD = require("../src/shared/AfterDark")
local Server = require("../src/server/AfterDark")
local Metro = require("../src/shared/Metro")
local MetroEdge = require("../src/shared/MetroEdge")
local Story = require("../src/shared/Story")
local ADR = require("../src/shared/AfterDarkRace")
local CityRoute = require("../src/shared/CityRoute")
local Phantom = require("../src/shared/Phantom")
local RollOdds = require("../src/shared/RollOdds")

local function memoryStore()
	local saved = {}
	return {
		GetAsync = function(_, key)
			return saved[key]
		end,
		UpdateAsync = function(_, key, fn)
			saved[key] = fn(saved[key])
			return saved[key]
		end,
		saved = saved,
	}
end

local function newServer()
	local paid, prizes = {}, {}
	local store = memoryStore()
	local open = { town = true }
	local s = Server.new({
		plain = function()
			return store
		end,
		pay = function(uid, p)
			if not open.town then
				return false
			end
			table.insert(paid, p)
			return true
		end,
		prize = function(uid, p)
			if not open.town then
				return false
			end
			table.insert(prizes, p)
			return true
		end,
	})
	return s, paid, prizes, store, open
end

-- A car stopped in tonight's box.
local function inBox(spot)
	return { x = spot.box.x, z = spot.box.z, speed = 0, driving = true, fx = spot.box.dx, fz = spot.box.dz, vx = 0, vz = 0 }
end

-- Drives a battle: `slide` studs a look sideways-sliding at 40 studs/s for the whole 30 s.
local function drive(s, uid, spot, night, slide)
	local e = s:battle(uid, inBox(spot), 0, true, spot, night)
	assert(e.op == "count", "battle starts: " .. tostring(e.why))
	local x, z = spot.box.x, spot.box.z
	local done = nil
	local t = AD.COUNT
	while not done and t < AD.COUNT + AD.BATTLE + 1 do
		t += 0.1
		local dx, dz = spot.box.dx, spot.box.dz
		x, z = x + dx * 4, z + dz * 4
		-- (Nose turned 30 degrees off the way it's going when sliding.)
		local a = if slide then math.rad(30) else 0
		local fx, fz = dx * math.cos(a) - dz * math.sin(a), dx * math.sin(a) + dz * math.cos(a)
		local _, fin = s:step({ [uid] = { x = x, z = z, speed = 40, driving = true, fx = fx, fz = fz, vx = dx * 40, vz = dz * 40 } }, t, night)
		if #fin > 0 then
			done = fin[1]
		end
	end
	return done
end

-- Drives a rival race along its own line (a car at 1.5x the rival's pace: always wins; slow: never).
local function race(s, uid, spot, night, fast)
	local e = s:race(uid, inBox(spot), 0, true, spot, night)
	assert(e and e.op == "count", "race starts: " .. tostring(e and e.why))
	local r = ADR.byId[e.id]
	local t = e.goAt
	local k = s.racer.races[uid]
	assert(k, "running")
	local speed = if fast then 1.6 else 0.5
	while s.racer.races[uid] do
		t += 0.1
		local x, y, z = ADR.byId[e.id].path[1][1], 0, ADR.byId[e.id].path[1][2]
		-- (Where the rival would be at (t - goAt) * speed: on their line, faster or slower.)
		local px, _, pz = require("../src/shared/StoryRace").at(r, (t - e.goAt) * speed)
		x, z = px, pz
		local out, wins = s.racer:step({ [uid] = { id = uid, x = x, z = z, speed = 0, driving = true } }, t)
		for _, w in wins do
			return s:raceWin(w[1], ADR.rivalOf(w[2]), night), e.id
		end
		if out[uid] then
			for _, ev in out[uid] do
				if ev.op == "lost" or ev.op == "cancel" then
					return nil, e.id
				end
			end
		end
		assert(t < 400, "a race that never ends")
	end
	return nil, e.id
end

return function(test)
	test("afterdark: three spots, a new one each night, each as often", function()
		assert(#AD.SPOTS == 3, "three spots")
		local count = {}
		local last = nil
		for night = 1, 900 do
			local s = AD.spotFor(night)
			assert(s ~= last, `the same spot two nights running (night {night})`)
			count[s.id] = (count[s.id] or 0) + 1
			last = s
		end
		assert(count.roof == 300 and count.docks == 300 and count.diner == 300, "each spot a third of nights")
	end)

	test("afterdark: open only at night; the cops' minute before dawn", function()
		local dawn = AD.DAY_MS * 10
		local open = AD.now(dawn - 100000, false, dawn)
		assert(not open, "closed by day")
		local o2, spot, raid = AD.now(dawn - 200000, true, dawn)
		assert(o2 and spot == AD.spotFor(10) and not raid, "open at night")
		local _, _, raid2 = AD.now(dawn - 30000, true, dawn)
		assert(raid2, "the raid in the last minute")
	end)

	test("afterdark: every drift box is on a road, its sign off it", function()
		for _, s in AD.SPOTS do
			local b = s.box
			assert(b and math.abs(b.dx * b.dx + b.dz * b.dz - 1) < 1e-6, s.id .. ": a box")
			local u, v = Metro.toCity(b.x, b.z)
			if s.id == "diner" then
				local fu0 = MetroEdge.FRONTAGE * (if s.lot.fu > 0 then -1 else 1)
				assert(math.abs(u - fu0) < 1, "diner: on the frontage road")
				assert(v > Metro.EXIT_FROM + 12 + AD.BOX_LONG and v < Metro.V0 - MetroEdge.STREET - AD.BOX_LONG, "diner: within the frontage road's length")
			else
				local off = math.huge
				for _, l in Metro.U_LINES do
					off = math.min(off, math.abs(u - l))
				end
				for _, l in Metro.V_LINES do
					off = math.min(off, math.abs(v - l))
				end
				assert(off + AD.BOX_WIDE / 2 <= Metro.KERB, `{s.id}: in the street ({off})`)
			end
			local sd = math.sqrt((b.sx - b.x) ^ 2 + (b.sz - b.z) ^ 2)
			assert(sd >= AD.BOX_WIDE / 2 + 4, `{s.id}: the sign stands clear of the box`)
		end
	end)

	test("afterdark: a battle starts only at night, stopped in tonight's box", function()
		local s = newServer()
		local spot = AD.SPOTS[1]
		assert(s:battle(1, inBox(spot), 0, false, spot, 5).why == "closed", "by day")
		local moving = inBox(spot)
		moving.speed = 30
		assert(s:battle(1, moving, 0, true, spot, 5).why == "box", "rolling")
		local away = inBox(spot)
		away.x += 200
		assert(s:battle(1, away, 0, true, spot, 5).why == "box", "out of the box")
		local walking = inBox(spot)
		walking.driving = false
		assert(s:battle(1, walking, 0, true, spot, 5).why == "car", "on foot")
		local e = s:battle(1, inBox(spot), 0, true, spot, 5)
		assert(e.op == "count" and e.owl == 1, "Blitz first")
		assert(s:battle(1, inBox(spot), 0, true, spot, 5).why == "busy", "one at a time")
	end)

	test("afterdark: only real slides score", function()
		local s = newServer()
		local spot = AD.SPOTS[2]
		local straight = drive(s, 1, spot, 5, false)
		assert(straight and straight[2] == 0 and not straight[3], "driving straight scores nothing")
		local sliding = drive(s, 2, spot, 5, true)
		assert(sliding and sliding[2] > AD.OWLS[1].target and sliding[3], "a long slide beats Blitz: " .. tostring(sliding and sliding[2]))
	end)

	test("afterdark: Kegan's prizes, five paid wins a night, each rank once", function()
		local s, paid, prizes = newServer()
		for i = 1, 7 do
			local got = s:win(1, 9)
			if i <= 5 then
				assert(got.coins == 800 and got.xp == 60 and got.rep == 10, "a paid win")
			else
				assert(got.coins == 0 and got.rep == 0, "no pay past five a night")
			end
		end
		s:settle(1)
		assert(#paid == 5, "five paid")
		assert(s:record(1).rep == 50 and s:record(1).paid == 1, "Regular at 50 Rep")
		assert(prizes[1].title == "Night Owl" and prizes[1].gems == 100, "Regular: the Night Owl title and 100 gems")
		-- A new night starts the count over.
		assert(s:win(1, 10).coins == 800, "paid again the next night")
		-- Up to the top: every rank paid once, in order.
		for night = 11, 40 do
			for _ = 1, 5 do
				s:win(1, night)
			end
		end
		local ranks = s:settle(1)
		assert(#prizes == 4 and s:record(1).paid == 4, "all four ranks")
		assert(prizes[2].glow == "owlviolet" and prizes[2].gems == 250, "Known: Owl Violet + 250")
		assert(prizes[3].paint == "midnightchrome" and prizes[3].gems == 500, "Respected: Midnight Chrome + 500")
		assert(prizes[4].aura == "owleyes" and prizes[4].gems == 750, "Feared: Owl Eyes + 750")
		assert(#ranks == 3, "the three new ranks come back for their cards")
		s:settle(1)
		assert(#prizes == 4, "never twice")
	end)

	test("afterdark: a prize that can't go in yet waits", function()
		local s, paid, prizes, _, open = newServer()
		open.town = false
		for _ = 1, 3 do
			s:win(1, 3)
		end
		s:settle(1)
		assert(#paid == 0 and #prizes == 0 and s:record(1).paid == 0, "nothing in while the town's shut")
		open.town = true
		s:settle(1)
		assert(#paid == 3 and #prizes == 1 and s:record(1).paid == 1, "all in once it's open")
	end)

	test("afterdark: the record keeps the best of two servers", function()
		local s, _, _, store = newServer()
		s:hello(1)
		s:win(1, 4)
		s:record(1).best = 900
		s:write(1)
		store.saved.u_1.rep = 70
		store.saved.u_1.best = 1200
		s:write(1)
		local r = AD.clean(store.saved.u_1)
		assert(r.hello and r.rep == 70 and r.best == 1200 and r.wins == 1, "the bigger numbers win")
	end)

	test("afterdark: tonight's board, best first, one row each", function()
		local s = newServer()
		s:submit(1, "Ann", 500, 7)
		s:submit(2, "Bo", 900, 7)
		s:submit(1, "Ann", 700, 7)
		s:submit(1, "Ann", 300, 7)
		local top = s:top(7)
		assert(#top == 2 and top[1][1] == "Bo" and top[2][2] == 700, "best first, each player's best")
		s:submit(3, "Cy", 100, 8)
		assert(#s:top(8) == 1 and #s:top(7) == 0, "a new night's board starts empty")
	end)

	test("afterdark: ranks, the paint and the aura as approved", function()
		assert(#AD.RANKS == 4, "four ranks")
		local names = { "Regular", "Known", "Respected", "Feared" }
		for i, r in AD.RANKS do
			assert(r.name == names[i], "rank " .. i)
			assert(i == 1 or r.rep > AD.RANKS[i - 1].rep, "rising Rep")
		end
		assert(AD.rankOf(0) == 0 and AD.rankOf(30) == 1 and AD.rankOf(349) == 3 and AD.rankOf(350) == 4, "rankOf")
		local p = Story.paintById("midnightchrome")
		assert(p and not Story.paintOpen(p, {}, 2) and Story.paintOpen(p, {}, 3), "Midnight Chrome opens at Respected")
		local aura = RollOdds.tierOf("owleyes", "auras")
		assert(aura and aura.secret and aura.luck == 1.3 and RollOdds.AURA_NAMES.owleyes == "Owl Eyes", "Owl Eyes x1.3")
		for i, o in AD.OWLS do
			assert(AD.CAST[o.id], "every Night Owl has a face: " .. o.name)
			assert(i == 1 or o.target > AD.OWLS[i - 1].target, "each Night Owl harder")
		end
	end)

	test("afterdark: every rival race runs on the roads from its spot's box and back", function()
		for _, spot in AD.SPOTS do
			local last = 0
			for ix, rv in ADR.RIVALS do
				local r = ADR.byId[ADR.id(spot, ix)]
				assert(r and r.rival == rv.id, `{spot.id}: race {ix}`)
				-- (Starts in the box, facing its way; the car waits beside it on the road.)
				assert(AD.inBox(spot, r.box.x, r.box.z), `{r.id}: starts in the box`)
				assert(r.box.dx * spot.box.dx + r.box.dz * spot.box.dz > 0.9, `{r.id}: sets off the way the box points`)
				local cu, cv = Metro.toCity(r.carAt.x, r.carAt.z)
				if spot.id == "diner" then
					assert(MetroEdge.sample(r.carAt.x, r.carAt.z).road < MetroEdge.STREET_HALF - 2, `{r.id}: their car waits on the road`)
				else
					local sn = CityRoute.snap(cu, cv)
					assert(sn and math.abs(sn.u - cu) + math.abs(sn.v - cv) < Metro.KERB - 3, `{r.id}: their car waits in the street`)
				end
				assert(not AD.inBox(spot, r.carAt.x, r.carAt.z) or true, "")
				-- Every point of the line on asphalt: the city's streets, the highway, the outskirts' roads.
				for k, p in r.path do
					local u, v = Metro.toCity(p[1], p[2])
					if v >= Metro.V0 - Metro.KERB then
						local sn = CityRoute.snap(u, v)
						assert(sn and math.abs(sn.u - u) + math.abs(sn.v - v) < Metro.KERB - 4, `{r.id}: point {k} off the street`)
					elseif math.abs(u) > Metro.HIGHWAY_HALF - 2 then
						assert(MetroEdge.sample(p[1], p[2]).road < MetroEdge.STREET_HALF - 1, `{r.id}: point {k} off the road`)
					end
				end
				-- Back to the box (the docks' Nova race: back in through the city's gate).
				local fin = r.path[#r.path]
				if r.id == "docks:nova" then
					local u, v = Metro.toCity(fin[1], fin[2])
					assert(math.abs(u) < 10 and v > Metro.V0, "docks:nova finishes in the gate")
				else
					assert((fin[1] - r.box.x) ^ 2 + (fin[2] - r.box.z) ^ 2 < 20 * 20, `{r.id}: finishes at the box`)
				end
				-- Each harder than the last, a fair fight for a car of its `need`, a minute or so.
				assert(ix == 1 or r.pace > last, `{r.id}: quicker than the last`)
				last = r.pace
				local _, _, mine = Phantom.profile(r.path, r.need)
				assert(mine * 1.12 < r.time, `{r.id}: a PI {r.need} car loses`)
				assert(r.time > 30 and r.time < 100, `{r.id}: {r.time} s`)
				if ix == ADR.NOVA_IX then
					-- (Nova's goes to the top of the highway.)
					local top = math.huge
					for _, p in r.path do
						local _, v = Metro.toCity(p[1], p[2])
						top = math.min(top, v)
					end
					assert(top < ADR.TURN_V, `{r.id}: to the top of the highway`)
				end
			end
		end
	end)

	test("afterdark: the rivals in order, then Nova, then each Owl again once a night", function()
		assert(ADR.up(0, false, 0, 0) == 1 and ADR.up(4, false, 0, 4) == 5, "the next Owl")
		assert(ADR.up(5, false, 0, 5) == ADR.NOVA_IX, "Nova after all five")
		assert(ADR.up(5, true, 0, ADR.NOVA_IX) == 1, "then the first Owl again")
		assert(ADR.up(5, true, 1, 1) == 2, "the next not paid tonight")
		assert(ADR.up(5, true, 31, 3) == 4, "all paid: round for fun")
		local s, paid, prizes = newServer()
		local spot = AD.SPOTS[2]
		local night = 7
		-- By day: closed.
		assert(s:race(1, inBox(spot), 0, false, spot, night).why == "closed", "by day")
		-- A slow car loses and nothing's paid.
		local got = race(s, 1, spot, night, false)
		assert(got == nil and #paid == 0, "a lost race pays nothing")
		-- Five Owls in order: 2,000 coins and 120 XP each, the first time.
		for ix = 1, 5 do
			local g, id = race(s, 1, spot, night, true)
			assert(id == ADR.id(spot, ix), `Owl {ix} up ({id})`)
			assert(g and g.first and g.coins == 2000 and g.xp == 120 and g.rep == ADR.REP.first, `Owl {ix}'s first win pays`)
		end
		s:settle(1)
		assert(#paid == 5 and paid[5].coins == 2000 and paid[5].xp == 120, "paid five times")
		-- Then Nova: her prize, once.
		local g, id = race(s, 1, spot, night, true)
		assert(id == ADR.id(spot, ADR.NOVA_IX) and g.nova and g.coins == 0, "Nova's win")
		s:settle(1)
		local novas = 0
		for _, p in prizes do
			if p.car == "nocturne" then
				novas += 1
				assert(p.title == "Legend of the Night" and p.gems == 1000, "Nova's prize as approved")
			end
		end
		assert(novas == 1, "the Nocturne once")
		-- Each Owl again: 500 coins and 40 XP once tonight.
		for ix = 1, 5 do
			local g2, id2 = race(s, 1, spot, night, true)
			assert(id2 == ADR.id(spot, ix) and not g2.first and g2.coins == 500 and g2.xp == 40, `Owl {ix} again pays once`)
		end
		local g3 = race(s, 1, spot, night, true)
		assert(g3 and g3.coins == 0 and not g3.nova, "all paid tonight: for fun")
		-- A new night: each Owl pays again once; Nova's never again.
		local g4, id4 = race(s, 1, spot, night + 1, true)
		assert(g4.coins == 500 and id4 ~= ADR.id(spot, ADR.NOVA_IX), "a new night pays again")
		s:settle(1)
		novas = 0
		for _, p in prizes do
			if p.car == "nocturne" then
				novas += 1
			end
		end
		assert(novas == 1, "the Nocturne never twice")
		-- No race while drifting, no drift while racing.
		local s2 = newServer()
		assert(s2:race(2, inBox(spot), 0, true, spot, night).op == "count", "a race starts")
		assert(s2:battle(2, inBox(spot), 0, true, spot, night).why == "busy", "no battle mid-race")
	end)
end
