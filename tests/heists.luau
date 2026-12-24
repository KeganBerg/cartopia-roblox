--!nocheck
-- Team heists (shared/Heists, server/Heists, the heist chase in server/Chase, shared/Reserve):
-- Kegan's approved pay (2026-12-24, "Build it as shown"), the corner bank and its spots, every
-- heist driven end to end through the server with a fake clock (solo, a crew of two and of four,
-- busted, the alarm going off early, a crew member dropping out and being paid when they're back),
-- the anti-cheat, the records, and the Reserve and The Hideout's layout.
return function(test)
	local Heists = require("../src/shared/Heists")
	local Server = require("../src/server/Heists")
	local ChaseServer = require("../src/server/Chase")
	local Reserve = require("../src/shared/Reserve")
	local Places = require("../src/shared/Places")
	local Exchange = require("../src/shared/Exchange")

	test("heists: Kegan's pay table at levels 1, 10 and 30 (every escaper gets it all)", function()
		local c, r, d = Heists.BY_ID.corner, Heists.BY_ID.reserve, Heists.BY_ID.diamond
		-- One unit: 175 at level 1, 400 at 10, 900 at 30 (the police chase's).
		assert(Heists.unit(1) == 175 and Heists.unit(10) == 400 and Heists.unit(30) == 900, "units")
		-- Corner Bank Job: 6 bags of half a unit, 80 XP, no gems, 2 stars, a crew of 1-4.
		assert(c.bags == 6 and c.bagUnits == 0.5 and c.xp == 80 and c.gems == 0 and c.stars == 2 and c.crewMin == 1 and c.crewMax == 4, "corner")
		assert(Heists.take(c, 1).coins == 525 and Heists.take(c, 10).coins == 1200 and Heists.take(c, 30).coins == 2700, "corner takes")
		-- Meridian Reserve: 10 bags of a unit, 160 XP, 5 gems, 3 stars.
		assert(r.bags == 10 and r.bagUnits == 1 and r.xp == 160 and r.gems == 5 and r.stars == 3, "reserve")
		assert(Heists.take(r, 10).coins == 4000, "reserve take at 10")
		-- Diamond Exchange: 14 bags of 1.5 units, 280 XP, 15 gems, 4 stars, 2-4 crew, after 3 Reserve heists.
		assert(d.bags == 14 and d.bagUnits == 1.5 and d.xp == 280 and d.gems == 15 and d.stars == 4 and d.crewMin == 2 and d.needs.reserve == 3, "diamond")
		assert(Heists.take(d, 10).coins == 8400, "diamond take at 10")
		-- Part of the take for part of the bags; nothing in the van, nothing at all.
		assert(Heists.pay(c, 3, 10).coins == 600 and Heists.pay(c, 3, 10).xp == 80, "half the bags")
		local none = Heists.pay(c, 0, 10)
		assert(none.coins == 0 and none.xp == 0 and none.gems == 0, "no bags, no pay")
		assert(Heists.pay(c, 99, 10).coins == 1200, "never more than every bag")
		-- All three are offered (built in parts: the Exchange is part 3).
		assert(c.ready and r.ready and d.ready, "the corner bank, the Reserve and the Exchange")
	end)

	test("heists: the corner bank changes every hour, the same on every server, always a real bank", function()
		local banks = Heists.banks()
		assert(#banks >= 20, `only {#banks} banks`)
		local seen = {}
		for h = 0, 47 do
			local b = Heists.cornerBank(1.8e9 + h * 3600)
			assert(b and b.w >= 26 and b.cx and b.cz, "a bank with a kerb spot")
			assert(Heists.cornerBank(1.8e9 + h * 3600 + 1800).key == b.key, "the same for the whole hour")
			seen[b.key] = true
		end
		local n = 0
		for _ in seen do
			n += 1
		end
		assert(n >= 12, `only {n} different banks in two days`)
		assert(Heists.nextBank(3600 * 5 + 600) == 3000, "the next change")
	end)

	test("heists: the jobs' spots fit inside every corner bank, clear of its counter, vault swing and boxes", function()
		for _, b in Heists.banks() do
			local w = b.w
			local s = Heists.spots(w, 6)
			local D = Heists.DEPTH
			local len = math.min(w - 8, 30)
			-- The vault (Interiors' bank: a = -W/2 + 7 on the back wall) and its door swinging toward
			-- the room on the -a side, short of the side wall.
			assert(s.vault.a - s.vault.r > -w / 2, "vault inside")
			local swingEdge = s.hinge - 0.17 * (s.vault.r * 2)
			assert(swingEdge > -w / 2 + 0.5, `{b.name}: the vault door hits the wall`)
			-- The panel between the vault and the safe deposit boxes (a = W/2 - 6, 8 wide).
			assert(s.panel.a - 1.2 > s.vault.a + s.vault.r + 0.4, `{b.name}: panel on the vault`)
			assert(s.panel.a + 1.2 < w / 2 - 10, `{b.name}: panel on the boxes`)
			-- The bags behind the counter (its back at D - 7.8), on the floor, inside the walls, clear
			-- of the door's swing.
			for _, g in s.bags do
				assert(g.b - 1.2 > D - 9 + 1.2, `{b.name}: a bag in the counter`)
				assert(g.b + 1.2 < D - 1.4, `{b.name}: a bag in the vault door`)
				assert(g.a - 1.2 > s.hinge, `{b.name}: a bag in the door's swing`)
				assert(g.a + 1.2 < w / 2, `{b.name}: a bag in the wall`)
			end
			-- The way round the counter's end to the vault: room to walk.
			assert(-w / 2 + 3 < -len / 2, `{b.name}: no way round the counter`)
		end
	end)

	-- A server with a fake clock, everyone's positions by hand.
	local function newServer()
		local t, now = 1000, 1.8e9
		local paid = {}
		local deps = {
			pay = function(uid, p)
				table.insert(paid, { uid = uid, p = p })
				return true
			end,
			xpGain = function(_lv, xp)
				return xp
			end,
			clock = function()
				return t
			end,
			now = function()
				return now
			end,
		}
		local self = Server.new(deps)
		local function tick(secs, pos)
			local all = {}
			local n = math.max(1, math.floor(secs / 0.2))
			for _ = 1, n do
				t += secs / n
				for _, e in Server.step(self, secs / n, pos or {}) do
					table.insert(all, e)
				end
			end
			return all
		end
		local function advance(s)
			now += s
		end
		return self, paid, tick, advance
	end
	local function at(p, driving)
		return { x = p.x, y = p.y, z = p.z, driving = driving == true }
	end
	local function has(events, what, uid)
		for _, e in events do
			if e.what == what and (uid == nil or e.uid == uid) then
				return e
			end
		end
		return nil
	end
	-- The heist from the panel to the last bag in the van, by `crew` (the first does the jobs).
	local function crack(self, tick, c, who)
		local p = at(c.panel)
		assert(Server.hackOpen(self, who, p), "the panel's prompt")
		assert(not Server.hack(self, who, p), "the wires can't be matched at once")
		tick(Heists.HACK_MIN + 0.5)
		assert(Server.hack(self, who, p), "wires matched")
		local dp = at(c.drillAt)
		assert(Server.drillStart(self, who, dp), "the drill set up")
		local pos = { [who] = dp }
		local jammed, opened = false, false
		for _ = 1, 400 do
			local ev = tick(0.2, pos)
			if has(ev, "jam") then
				jammed = true
			end
			-- (Let it jam the first time, then cool it as soon as it's red.)
			if c.heat >= 1 or (jammed and c.heat >= Heists.HOT) then
				assert(Server.cool(self, who, dp), "cool")
			end
			if has(ev, "open") then
				opened = true
				break
			end
		end
		assert(opened and c.vault == "open", "the vault opened")
		return jammed
	end
	local function haul(self, c, who, n)
		for k = 1, n do
			local idx = nil
			for i, b in c.bags do
				if b.at == "vault" then
					idx = i
					break
				end
			end
			assert(Server.grab(self, who, idx, at(c.bagAt[idx])), `grab bag {k}`)
			assert(not Server.grab(self, who, idx, at(c.bagAt[idx])), "one bag at a time")
			assert(Server.load(self, who, at(c.van)) == idx, `load bag {k}`)
		end
	end

	test("heists: solo, end to end: plan, roll out, hack, drill (jam and cool), six bags, drive off, escape, paid it all", function()
		local self, paid, tick = newServer()
		local c = Server.plan(self, 1, "corner", "Kegan")
		assert(c and c.phase == "lobby", "planned")
		assert(Server.plan(self, 1, "corner") == nil, "one crew at a time")
		-- The lobby waits, then rolls out on its own.
		assert(#tick(Heists.LOBBY - 1) == 0 and c.phase == "lobby", "waiting")
		local ev = tick(1.2)
		assert(has(ev, "roll") and c.phase == "inside", "rolled out")
		assert(Heists.cooldown(Server.record(self, 1), "corner", 1.8e9) == Heists.COOLDOWN, "the cooldown starts")
		-- The drill can't start before the panel's hacked; working from across the room doesn't count.
		assert(not Server.drillStart(self, 1, at(c.drillAt)), "drill before the panel")
		assert(not Server.hackOpen(self, 1, { x = c.panel.x + 40, y = c.panel.y, z = c.panel.z, driving = false }), "too far from the panel")
		local jammed = crack(self, tick, c, 1)
		assert(jammed, "the drill jammed at least once (heat)")
		-- Bags: grab, carry, load. Not from too far, not without the vault open.
		assert(not Server.grab(self, 1, 1, { x = c.bagAt[1].x + 30, y = c.bagAt[1].y, z = c.bagAt[1].z, driving = false }), "too far from the bag")
		assert(Server.grab(self, 1, 1, at(c.bagAt[1])), "grab")
		assert(Server.load(self, 1, at(c.panel)) == nil, "can't load from inside the bank")
		assert(Server.load(self, 1, at(c.van)) == 1, "loaded")
		haul(self, c, 1, 5)
		assert(c.loaded == 6, "six in the van")
		assert(not c.alarm, "quiet so far")
		-- Drive off: the alarm, and wanted at once at the wheel.
		local away = { x = c.door.x + Heists.ROLL_OFF + 20, y = c.door.y, z = c.door.z, driving = true }
		ev = tick(0.4, { [1] = away })
		assert(has(ev, "alarm") and has(ev, "wanted", 1), "alarm and wanted")
		assert(has(ev, "wanted", 1).k == 2, "two stars")
		local got = Server.escaped(self, 1, 10)
		assert(got and got.coins == 1200 and got.xp == 80 and got.gems == 0 and got.bags == 6, "paid the whole take at level 10")
		assert(#paid == 1 and paid[1].p.coins == 1200, "paid once")
		assert(c.phase == "done" and Server.crewOf(self, 1) == nil, "over")
		local rec = Server.record(self, 1)
		assert(rec.heists == 1 and rec.escaped == 1 and rec.planned == 1 and rec.best == 1200 and rec.done.corner == 1, "record")
		assert(Server.escaped(self, 1, 10) == nil, "not twice")
		-- Fifteen minutes before the next one.
		local _, why = Server.plan(self, 1, "corner")
		assert(why == "wait", "cooldown")
	end)

	test("heists: a crew of four all get the whole take; a fifth can't join; one busted gets nothing", function()
		local self, paid, tick = newServer()
		local c = Server.plan(self, 1, "corner", "A")
		for uid = 2, 4 do
			assert(Server.join(self, uid, c.id, `P{uid}`), `join {uid}`)
		end
		local ok, why = Server.join(self, 5, c.id, "E")
		assert(not ok and why == "full", "full at four")
		assert(Server.view(self, 2).crew == 4 and not Server.view(self, 2).leader and Server.view(self, 1).leader, "the crew card")
		-- The planner rolls out early.
		assert(Server.roll(self, c.id), "rolled")
		-- Any crew member can do any job: 2 hacks, 3 drills.
		local p2 = at(c.panel)
		Server.hackOpen(self, 2, p2)
		tick(Heists.HACK_MIN + 0.5)
		assert(Server.hack(self, 2, p2), "2 hacked")
		local dp = at(c.drillAt)
		assert(Server.drillStart(self, 3, dp), "3 drills")
		for _ = 1, 400 do
			local ev = tick(0.2, { [3] = dp })
			if c.heat >= Heists.HOT then
				assert(Server.cool(self, 3, dp), "cool")
			end
			if has(ev, "open") then
				break
			end
		end
		assert(c.vault == "open", "open")
		haul(self, c, 1, 2)
		haul(self, c, 4, 2)
		assert(c.loaded == 4, "four bags")
		-- The alarm clock runs out: those at the wheel are wanted at once, those on foot after the grace.
		local pos = { [1] = at(c.van, true), [2] = at(c.door), [3] = at(c.door), [4] = at(c.van, true) }
		local ev = tick(Heists.ALARM + 1, pos)
		assert(has(ev, "alarm"), "alarm")
		assert(c.wanted[1] and c.wanted[4], "the drivers are wanted")
		tick(Heists.FOOT_GRACE + 1, pos)
		assert(c.wanted[2] and c.wanted[3], "and the police get to those on foot")
		-- 1, 2, 4 get away; 3 is busted.
		for _, uid in { 1, 2, 4 } do
			local got = Server.escaped(self, uid, 10)
			assert(got and got.coins == 800 and got.crew == 4, `{uid} gets the whole take of four bags`)
		end
		assert(Server.busted(self, 3), "busted")
		assert(#paid == 3, "three paid")
		assert(c.phase == "done", "over")
		assert(Server.record(self, 3).busted == 1 and Server.record(self, 3).escaped == 0, "busted counted")
		assert(Server.record(self, 2).planned == 0 and Server.record(self, 1).planned == 1, "only the planner planned it")
	end)

	test("heists: a crew member who drops out is owed the take once the crew gets away, paid when back", function()
		local self, paid, tick, advance = newServer()
		local c = Server.plan(self, 1, "corner", "A")
		Server.join(self, 2, c.id, "B")
		Server.roll(self, c.id)
		crack(self, tick, c, 1)
		haul(self, c, 1, 1)
		-- 2 grabs a bag and drops out with it: the bag goes back to the pile.
		assert(Server.grab(self, 2, 2, at(c.bagAt[2])), "2 grabs")
		local ev = Server.forget(self, 2)
		assert(has(ev, "dropped", 2) and c.bags[2].at == "vault" and c.out[2] == "left", "the bag's back, 2 is gone")
		haul(self, c, 1, 2)
		ev = tick(Heists.ALARM + 1, { [1] = at(c.van, true) })
		assert(c.wanted[1], "wanted")
		local got = Server.escaped(self, 1, 10)
		assert(got and got.bags == 3, "1 escapes with three bags")
		-- 2 is back an hour later: paid their take at their own level.
		advance(3600)
		local rec = Server.record(self, 2)
		assert(next(rec.owed) ~= nil, "owed")
		local list = Server.settle(self, 2, 30)
		assert(#list == 1 and list[1].coins == 3 * 0.5 * 900 and list[1].xp == 80, "paid at level 30")
		assert(#Server.settle(self, 2, 30) == 0, "only once")
		assert(#paid == 2, "two pays in all")
	end)

	test("heists: the lobby breaks up if everyone leaves; the planner's place passes on", function()
		local self, _, tick = newServer()
		local c = Server.plan(self, 1, "corner", "A")
		Server.join(self, 2, c.id, "B")
		Server.leave(self, 1)
		assert(c.leader == 2 and #c.members == 1, "2 plans now")
		local ev = Server.leave(self, 2)
		assert(has(ev, "disband") and self.crews[c.id] == nil, "gone")
		assert(#tick(Heists.LOBBY + 2) == 0, "nothing rolls out")
		-- Two crews can't hit the same corner bank at once.
		local a = Server.plan(self, 3, "corner", "C")
		Server.roll(self, a.id)
		local b, why = Server.plan(self, 4, "corner", "D")
		assert(b == nil and why == "busy", "busy")
	end)

	test("heists: no bags in the van, a getaway pays nothing; a heist that drags on ends", function()
		local self, paid, tick = newServer()
		local c = Server.plan(self, 1, "corner", "A")
		Server.roll(self, c.id)
		tick(Heists.ALARM + Heists.FOOT_GRACE + 2, { [1] = at(c.door) })
		assert(c.wanted[1], "wanted on foot")
		local got = Server.escaped(self, 1, 10)
		assert(got and got.coins == 0 and got.xp == 0 and #paid == 0, "nothing paid")
		assert(Server.record(self, 1).escaped == 0, "not counted as a heist got away with")
		-- Another, never finished: over after END_AFTER.
		local self2, _, tick2 = newServer()
		local c2 = Server.plan(self2, 1, "corner", "A")
		Server.roll(self2, c2.id)
		local ev = tick2(Heists.END_AFTER + 5, { [1] = at(c2.door) })
		assert(has(ev, "lost", 1) and c2.phase == "done", "lost")
	end)

	test("heists: a bag isn't loaded by driving off with it", function()
		local self, _, tick = newServer()
		local c = Server.plan(self, 1, "corner", "A")
		Server.roll(self, c.id)
		crack(self, tick, c, 1)
		assert(Server.grab(self, 1, 1, at(c.bagAt[1])), "grab")
		local ev = tick(0.4, { [1] = at(c.bagAt[1], true) })
		assert(has(ev, "dropped", 1) and c.bags[1].at == "vault" and c.loaded == 0, "dropped at the wheel")
	end)

	test("heists: records clean up bad saves, merge two servers, and owed pay once paid stays paid", function()
		local r = Heists.clean({ heists = -2, escaped = "x", best = 1e20, done = { corner = 3, nope = 9 }, last = { corner = 5 }, owed = { a = { heist = "corner", bags = 99, at = 1 }, b = { heist = "nope", bags = 1 } } })
		assert(r.heists == 0 and r.escaped == 0 and r.best == 1e12 and r.done.corner == 3 and r.done.nope == nil, "cleaned")
		assert(r.owed.a.bags == 6 and r.owed.b == nil, "owed cleaned")
		local paidRec = Heists.payOwed(r, 100)
		local merged = Heists.merge(r, paidRec)
		assert(merged.owed.a == nil and merged.paidOwed.a == 100, "paid stays paid")
		local m2 = Heists.merge(Heists.clean({ escaped = 4, planned = 1 }), Heists.clean({ escaped = 2, planned = 3 }))
		assert(m2.escaped == 4 and m2.planned == 3, "the bigger of each")
		assert(Heists.unlocked(Heists.fresh(), Heists.BY_ID.corner) and not Heists.unlocked(Heists.fresh(), Heists.BY_ID.diamond), "unlocks")
	end)

	test("heists: the wires' sockets are a shuffle, never in order, the same for a seed", function()
		for seed = 1, 200 do
			local s = Heists.sockets(seed)
			local seen = {}
			for _, v in s do
				seen[v] = true
			end
			assert(seen[1] and seen[2] and seen[3] and seen[4], "a shuffle")
			assert(not (s[1] == 1 and s[2] == 2 and s[3] == 3 and s[4] == 4), "not in order")
			assert(table.concat(Heists.sockets(seed)) == table.concat(s), "steady")
		end
	end)

	test("heists: the police chase is forced on by the alarm and its end goes to the heist, not the bounty", function()
		local clock = 0
		local paid = {}
		local s = ChaseServer.new({
			data = {
				carDef = function()
					return nil
				end,
				xpGain = function(_l, x)
					return x
				end,
			},
			pay = function(uid, p)
				table.insert(paid, p)
				return true
			end,
			week = function()
				return "w"
			end,
			clock = function()
				return clock
			end,
		})
		local ended = {}
		s.heist = function(uid, how)
			table.insert(ended, { uid, how })
		end
		ChaseServer.force(s, 7, 3)
		assert(s.live[7].stars == 3 and s.live[7].heist, "three stars at once")
		assert(not ChaseServer.start(s, 7, 0, 0), "a crime doesn't restart it")
		ChaseServer.stop(s, 7)
		assert(s.live[7], "a stop doesn't end it")
		assert(ChaseServer.escape(s, 7, 10) == nil and s.live[7], "too soon to lose them")
		clock = 20
		assert(ChaseServer.escape(s, 7, 10) == nil, "no bounty")
		assert(#paid == 0 and #ended == 1 and ended[1][2] == "escape" and s.live[7] == nil, "the heist hears of it")
		ChaseServer.force(s, 8, 2)
		ChaseServer.busted(s, 8)
		assert(ended[2][1] == 8 and ended[2][2] == "busted", "busted")
		ChaseServer.force(s, 9, 2)
		ChaseServer.unforce(s, 9)
		assert(s.live[9] == nil and #ended == 2, "let go quietly")
	end)

	test("heists: the Reserve and The Hideout sit on their block, the table in the garage, the way in open", function()
		local pieces = Reserve.pieces()
		assert(#pieces > 1200, `only {#pieces} pieces`)
		for _, p in pieces do
			assert(math.abs(p.u) <= Reserve.LOT + 1 and p.v >= -Reserve.LOT - 1 and p.v <= Reserve.FRONT + 12, `{p.n} off the block at {p.u}, {p.v}`)
		end
		local G = Reserve.GARAGE
		local T = Reserve.TABLE
		assert(T.a > G.a0 and T.a < G.a1 and T.l > G.l0 and T.l < G.l1, "the table's in the garage")
		-- Nothing solid in the roll-up door's gap from the yard to the table.
		local GD = Reserve.GARAGE_DOOR
		for _, p in pieces do
			if p.solid and not p.rx and not p.rz and not p.ry then
				local inA = math.abs(p.u - (GD.a0 + GD.a1) / 2) < (GD.a1 - GD.a0) / 2 - 4 + p.w / 2
				local inL = p.v + p.d / 2 > G.l0 - 1.5 and p.v - p.d / 2 < G.l0 + 1.5
				local low = p.y - p.h / 2 < Reserve.G + 6 and p.y + p.h / 2 > Reserve.G + 1
				assert(not (inA and inL and low), `{p.n} blocks the garage door`)
			end
		end
		-- The planning table's world spot is The Hideout's place; its Warp spot is on the street.
		local x, z = Reserve.toWorld(T.a, T.l)
		assert(Places.inside("hideout", x, z, 0), "the table's in The Hideout's place")
		assert(not Places.inside("hideout", Reserve.toWorld(0, 0)), "the bank's hall isn't")
		local found = false
		for _, pl in Places.LIST do
			if pl.id == "hideout" then
				found = pl.warp == true and math.abs(pl.x - x) < 1 and math.abs(pl.z - z) < 1
			end
		end
		assert(found, "a Warp row at the table")
		local spot = Places.spot("hideout")
		assert(spot and math.abs(spot.y - 21) < 2, "on the street")
		local _, l = Reserve.toBlock(spot.x, spot.z)
		assert(l < -Reserve.LOT, "past the block's edge, in the street")
	end)

	---------------------------------------------------------------------------------------------
	-- Part 2: the Meridian Reserve (its guards, cameras, the camera loop and the big vault).

	test("heists: the Reserve's job spots are in the right rooms, clear of its furniture", function()
		local s = Heists.reserveSpots(10)
		local P = Reserve.P
		-- The alarm panel outside the back wall by the dock; the van further out in the yard.
		assert(s.panel.b < Reserve.L0 and s.panel.a > Reserve.DOCK.a0 and s.panel.a < Reserve.DOCK.a1, "panel by the dock")
		assert(Heists.room(s.panel.a, s.panel.b) == nil, "nobody watches the panel")
		-- The crew starts on the dock, beside the van.
		assert(s.door.b > Reserve.DOCK.l0 and s.door.b < Reserve.DOCK.l1 and s.door.y == P, "start on the dock")
		-- The drill in the offices, in front of the vault door's face; the vault door on its wall.
		assert(Heists.room(s.drill.a, s.drill.b) == "offices", "drill in the offices")
		assert(s.drill.b > s.face and s.drill.b - s.face < 6, "drill at the door's face")
		assert(math.abs(s.drill.a - s.vault.a) < s.vault.r, "drill in front of the door")
		-- The monitors in the security room; the bags in the vault, on its floor, inside its walls,
		-- clear of the door (it swings out into the offices) and of each other.
		assert(Heists.room(s.monitors.a, s.monitors.b) == "security", "monitors in the security room")
		assert(#s.bags == 10, "ten bags")
		local V = Reserve.VAULT
		for i, g in s.bags do
			assert(Heists.room(g.a, g.b) == "vault", `bag {i} in the vault`)
			assert(g.a - 1.2 > V.a0 and g.a + 1.2 < V.a1 and g.b - 1.2 > V.l0 and g.b + 1.2 < V.l1, `bag {i} in a wall`)
			assert(g.b < Reserve.VAULT_DOOR.l - 3, `bag {i} in the doorway`)
			for j = i + 1, #s.bags do
				local h = s.bags[j]
				assert(math.abs(g.a - h.a) > 2.2 or math.abs(g.b - h.b) > 2.2, `bags {i} and {j} overlap`)
			end
		end
		assert(s.floor == P, "the bank's floor")
	end)

	test("heists: the Reserve's guards walk their rounds, pause and turn; the cameras sweep", function()
		local bay, off = Heists.GUARDS[1], Heists.GUARDS[2]
		-- At the start: the first corner, facing along the first leg.
		local a, l, f = Heists.guardAt(bay, 0)
		assert(a == 18 and l == -38 and math.abs(f) < 1e-6, "bay guard starts at its first corner, facing +a")
		-- Walking at its speed: 13 studs at 5 a second takes 2.6 s, then the pause.
		a, l = Heists.guardAt(bay, 1.3)
		assert(math.abs(a - 24.5) < 1e-6 and l == -38, "half way along the first leg")
		a, l, f = Heists.guardAt(bay, 2.6 + 0.5)
		assert(a == 31 and l == -38 and math.abs(f) < 1e-6, "paused at the corner, still looking on")
		a, l, f = Heists.guardAt(bay, 2.6 + 2)
		assert(a == 31 and math.abs(f - math.pi / 2) < 1e-6, "then turned to the next leg")
		-- Round and round: one lap later, the same spot.
		local lap = (13 + 29.4 + 13 + 29.4) / 5 + 4 * 2.5
		local a1, l1 = Heists.guardAt(bay, 7.3)
		local a2, l2 = Heists.guardAt(bay, 7.3 + lap)
		assert(math.abs(a1 - a2) < 1e-6 and math.abs(l1 - l2) < 1e-6, "a lap")
		-- The offices guard back and forth.
		a, l, f = Heists.guardAt(off, 22 / 5 + 3 + 22 / 5 / 2)
		assert(math.abs(a - 25) < 1e-6 and math.abs(math.abs(f) - math.pi) < 1e-6, "on the way back")
		-- Every guard's route inside its room, never through the bay's furniture or the desks.
		-- (Footprints a0, a1, l0, l1 from shared/Reserve: racks, pallet jack, mail cart, desks, chairs.)
		local FURNITURE = {
			{ 13, 16, -41, -31 }, { 13, 16, -27, -17 }, { 20.7, 23.3, -16.5, -11 }, { 34.2, 39, -31.8, -28.2 },
			{ 18.5, 25.5, 8.3, 11.7 }, { 30.5, 37.5, 8.3, 11.7 }, { 20.8, 23.2, 6.2, 8.6 }, { 32.8, 35.2, 6.2, 8.6 },
		}
		for gi, g in Heists.GUARDS do
			local want = Heists.room(g.route[1][1], g.route[1][2])
			for t = 0, 120, 0.25 do
				local ga, gl = Heists.guardAt(g, t)
				assert(Heists.room(ga, gl) == want, `guard {gi} leaves its room at {t}`)
				for _, fu in FURNITURE do
					local da = math.max(fu[1] - ga, 0, ga - fu[2])
					local dl = math.max(fu[3] - gl, 0, gl - fu[4])
					assert(math.sqrt(da * da + dl * dl) > 1.9, `guard {gi} walks through furniture at {t}`)
				end
			end
		end
		-- The cameras: inside their rooms, sweeping aim +- sweep and back over their period.
		for ci, c in Heists.CAMERAS do
			assert(Heists.room(c.a, c.l) ~= nil, `camera {ci} in a room`)
			local lo, hi = math.huge, -math.huge
			for t = 0, c.period, 0.05 do
				local f2 = Heists.cameraAt(c, t)
				lo, hi = math.min(lo, f2), math.max(hi, f2)
			end
			assert(math.abs(lo - (c.aim - c.sweep)) < 0.01 and math.abs(hi - (c.aim + c.sweep)) < 0.01, `camera {ci} sweep`)
			assert(math.abs(Heists.cameraAt(c, 1.3) - Heists.cameraAt(c, 1.3 + c.period)) < 1e-6, `camera {ci} period`)
		end
	end)

	test("heists: what the Reserve's guards and cameras can see (range, cone, walls) and where's safe", function()
		-- Straight ahead in range: seen; behind, too far, outside the cone or in another room: not.
		assert(Heists.sees(20, -30, 0, 18, math.rad(38), 30, -30), "ahead")
		assert(not Heists.sees(20, -30, 0, 18, math.rad(38), 10, -30), "behind")
		assert(not Heists.sees(20, -30, 0, 18, math.rad(38), 39.5, -30) or (39.5 - 20) <= 18, "range")
		assert(not Heists.sees(20, -30, 0, 10, math.rad(38), 30.5, -30), "too far")
		assert(not Heists.sees(20, -30, 0, 18, math.rad(38), 25, -22), "outside the cone")
		assert(not Heists.sees(20, -30, math.pi, 18, math.rad(38), 5, -30), "through the bay's wall into the vault")
		-- Over two minutes: the panel, the van, the monitors, the bags and the drill spot are never in a
		-- guard's sight; the drill spot is in the offices camera's sweep (that's what LOOP is for).
		local s = Heists.reserveSpots(10)
		local camSees, guardSees = false, false
		for t = 0, 120, 0.1 do
			for _, p in { s.panel, s.monitors, Reserve.VAN, s.bags[1], s.bags[10] } do
				local pa, pl = p.a, p.b or p.l
				assert(Heists.watched(t, pa, pl, false) == nil, `seen at a safe spot ({pa}, {pl}) at {t}`)
			end
			local by = Heists.watched(t, s.drill.a, s.drill.b, false)
			assert(by ~= "guard", `a guard sees the drill at {t}`)
			camSees = camSees or by == "camera"
			assert(Heists.watched(t, s.drill.a, s.drill.b, true) == nil, "looped cameras see nothing")
			guardSees = guardSees or Heists.watched(t, 25, -38, true) == "guard"
		end
		assert(camSees, "the offices camera sweeps over the drill")
		assert(guardSees, "the bay guard sees his own aisle")
		-- Crossing the bay from the roll-up door to the offices at a walk: some moments make it
		-- unseen, some don't (timing it is the game).
		local made, caught = false, false
		for t0 = 0, 60, 0.5 do
			local seen, t, l = 0, t0, -43
			local spotted = false
			while l < 0 do
				if Heists.watched(t, 16, l, false) then
					seen += 0.1
				else
					seen = math.max(0, seen - 0.2)
				end
				if seen >= Heists.SEEN_TIME then
					spotted = true
					break
				end
				l += 1.2
				t += 0.1
			end
			made = made or not spotted
			caught = caught or spotted
		end
		assert(made and caught, `crossing the bay: made it {made}, caught {caught}`)
	end)

	-- The Reserve heist up to the vault open: hack at the panel by the dock, LOOP at the monitors,
	-- drill (cooling when it's red). Everyone stands at the van unless doing a job.
	local function crackReserve(self, tick, c, hacker, lookout, driller)
		local p = at(c.panel)
		assert(Server.hackOpen(self, hacker, p), "the panel's prompt")
		tick(Heists.HACK_MIN + 0.5, { [hacker] = p })
		assert(Server.hack(self, hacker, p), "wires matched")
		assert(c.hacked, "the dock's roll-up door is up")
		local m = at(c.monitors)
		assert(Server.loop(self, lookout, m), "cameras looped")
		local dp = at(c.drillAt)
		assert(Server.drillStart(self, driller, dp), "the drill set up")
		local pos = { [lookout] = m }
		pos[driller] = dp -- (solo: the driller's at the drill)
		for _ = 1, 400 do
			local ev = tick(0.2, pos)
			assert(not has(ev, "spotted"), "nobody's seen")
			if c.heat >= Heists.HOT then
				assert(Server.cool(self, driller, dp), "cool")
			end
			if has(ev, "open") then
				break
			end
		end
		assert(c.vault == "open", "the vault opened")
	end

	test("heists: the Reserve, solo, end to end: hack, loop, drill, ten bags, drive off, three stars, paid it all", function()
		local self, paid, tick = newServer()
		local c = Server.plan(self, 1, "reserve", "Kegan")
		assert(c and c.bank.site == "reserve" and c.monitors, "planned at the Reserve")
		assert(#c.bags == 10 and #c.bagAt == 10, "ten bags")
		-- The bags on the bank's floor (its podium), not the street.
		assert(math.abs(c.bagAt[1].y - (Reserve.STREET_Y + Reserve.P + 0.9)) < 1e-6, "bags on the bank's floor")
		assert(Server.roll(self, c.id), "rolled out")
		-- The card: the Reserve, its loop clock and nobody seen.
		local v = Server.view(self, 1)
		assert(v.site == "reserve" and v.loopUntil == 0 and v.seen == 0 and v.seenBy == nil, "the crew card")
		-- No LOOP from outside the security room; nor the drill before the panel.
		assert(not Server.loop(self, 1, at(c.panel)), "loop from the dock")
		assert(not Server.drillStart(self, 1, at(c.drillAt)), "drill before the panel")
		crackReserve(self, tick, c, 1, 1, 1)
		haul(self, c, 1, 10)
		assert(c.loaded == 10 and not c.alarm, "ten in the van, quiet")
		local away = { x = c.door.x + Heists.ROLL_OFF + 20, y = c.door.y, z = c.door.z, driving = true }
		local ev = tick(0.4, { [1] = away })
		assert(has(ev, "alarm") and has(ev, "wanted", 1) and has(ev, "wanted", 1).k == 3, "three stars")
		-- Losing the police while still by the bank isn't getting away (hiding in it, say).
		assert(Server.escaped(self, 1, 10, at(c.door)) == nil and c.wanted[1], "not got away by the bank")
		local got = Server.escaped(self, 1, 10, away)
		assert(got and got.coins == 4000 and got.xp == 160 and got.gems == 5 and got.bags == 10, "Kegan's take at level 10")
		assert(#paid == 1 and Server.record(self, 1).done.reserve == 1, "paid once, counted")
	end)

	test("heists: the Reserve, a crew of four (hacker, lookout, driller, runner): all paid; one busted", function()
		local self, paid, tick = newServer()
		local c = Server.plan(self, 1, "reserve", "A")
		for uid = 2, 4 do
			assert(Server.join(self, uid, c.id, `P{uid}`), `join {uid}`)
		end
		assert(not Server.join(self, 5, c.id, "E"), "full at four")
		assert(Server.roll(self, c.id), "rolled")
		crackReserve(self, tick, c, 2, 3, 4)
		haul(self, c, 1, 5)
		haul(self, c, 2, 5)
		assert(c.loaded == 10, "ten bags")
		local pos = { [1] = at(c.van, true), [2] = at(c.van, true), [3] = at(c.van, true), [4] = at(c.van, true) }
		local ev = tick(Heists.ALARM + 1, pos)
		assert(has(ev, "alarm") and c.wanted[1] and c.wanted[4], "alarm, wanted")
		for _, uid in { 1, 2, 3 } do
			local got = Server.escaped(self, uid, 10)
			assert(got and got.coins == 4000 and got.crew == 4, `{uid} gets the whole take`)
		end
		assert(Server.busted(self, 4), "busted")
		assert(#paid == 3 and c.phase == "done", "three paid, over")
	end)

	test("heists: seen at the Reserve trips the alarm early (by a camera, by a guard); LOOP blinds the cameras", function()
		-- Drilling without a loop: the offices camera sweeps over and the alarm goes.
		local self, _, tick = newServer()
		local c = Server.plan(self, 1, "reserve", "A")
		Server.roll(self, c.id)
		local p = at(c.panel)
		Server.hackOpen(self, 1, p)
		tick(Heists.HACK_MIN + 0.5, { [1] = p })
		assert(Server.hack(self, 1, p), "hacked")
		local dp = at(c.drillAt)
		local ev = tick(20, { [1] = dp })
		local e = has(ev, "spotted", 1)
		assert(e and c.seenBy == "camera", "spotted by the camera")
		assert(has(ev, "alarm") and c.alarm, "the alarm's gone early")
		assert(Server.view(self, 1).seenBy == "camera", "the card says what saw")
		-- No looping once the alarm's gone.
		assert(not Server.loop(self, 1, at(c.monitors)), "too late to loop")

		-- Standing in the bay guard's aisle: the guard comes round and sees.
		self, _, tick = newServer()
		c = Server.plan(self, 1, "reserve", "A")
		Server.roll(self, c.id)
		local x, z = Reserve.toWorld(25, -38)
		local aisle = { x = x, y = Reserve.STREET_Y + Reserve.P + 3, z = z, driving = false }
		assert(Server.loop(self, 1, at(c.monitors)), "cameras looped (so only the guard can see)")
		ev = tick(30, { [1] = aisle })
		assert(has(ev, "spotted", 1) and c.seenBy == "guard", "spotted by the guard")

		-- Up on the roof (12 studs over the bank's floor): nobody sees through it.
		self, _, tick = newServer()
		c = Server.plan(self, 1, "reserve", "A")
		Server.roll(self, c.id)
		ev = tick(30, { [1] = { x = x, y = Reserve.STREET_Y + 40, z = z, driving = false } })
		assert(not has(ev, "spotted") and not c.alarm, "not from the roof")

		-- A glimpse isn't enough: seen for less than SEEN_TIME, then gone, isn't spotted.
		self, _, tick = newServer()
		c = Server.plan(self, 1, "reserve", "A")
		Server.roll(self, c.id)
		local van = at(c.van)
		ev = tick(Heists.SEEN_TIME * 0.6, { [1] = aisle })
		ev = tick(5, { [1] = van })
		local seenNow = c.seen[1] or 0
		assert(not c.alarm and seenNow < Heists.SEEN_TIME, "a glimpse")

		-- Looped: the camera sees nothing at the drill for LOOP_TIME, then it does again.
		self, _, tick = newServer()
		c = Server.plan(self, 1, "reserve", "A")
		Server.roll(self, c.id)
		assert(not Server.loop(self, 1, { x = c.monitors.x, y = c.monitors.y, z = c.monitors.z, driving = true }), "not from a car")
		assert(Server.loop(self, 1, at(c.monitors)), "looped")
		assert(Server.view(self, 1).loopUntil > 0, "the loop's clock on the card")
		ev = tick(Heists.LOOP_TIME - 2, { [1] = dp })
		assert(not has(ev, "spotted") and not c.alarm, "looped: unseen")
		ev = tick(20, { [1] = dp })
		assert(has(ev, "spotted") and c.seenBy == "camera", "the loop ran out")
	end)

	test("heists: the corner bank has no guards or cameras (seen never trips it)", function()
		local self, _, tick = newServer()
		local c = Server.plan(self, 1, "corner", "A")
		Server.roll(self, c.id)
		assert(c.monitors == nil and Server.view(self, 1).seen == nil, "no loop, no eyes")
		assert(not Server.loop(self, 1, at(c.panel)), "nothing to loop")
		local ev = tick(30, { [1] = at(c.drillAt) })
		assert(not has(ev, "spotted") and not c.alarm, "quiet")
	end)
	---------------------------------------------------------------------------------------------
	-- The Diamond Exchange (part 3): the laser hall and the two keys.

	test("heists: the Exchange's spots are in their rooms, its bags in the cage, its keys either side", function()
		local s = Heists.exchangeSpots(14)
		assert(#s.bags == 14, "fourteen bags")
		for k, b in s.bags do
			assert(Exchange.room(b.a, b.b) == "cage", `bag {k} in the cage ({b.a}, {b.b})`)
			for j = k + 1, #s.bags do
				local o = s.bags[j]
				assert(math.abs(o.a - b.a) >= 2.5 or math.abs(o.b - b.b) >= 2.5, `bags {k} and {j} apart`)
			end
		end
		local D = Exchange.DOCK
		assert(s.panel.b < Exchange.L0 and s.panel.a > D.a0 and s.panel.a < D.a1, "the panel on the dock, by the roll-up door")
		assert(#s.keys == 2 and Exchange.room(s.keys[1].a, s.keys[1].b) == "vault" and Exchange.room(s.keys[2].a, s.keys[2].b) == "vault", "both keys in the vault room")
		-- Too far apart for one player to turn both.
		assert(math.abs(s.keys[1].a - s.keys[2].a) > 2 * Heists.NEAR, "the keys far apart (no one stands in reach of both)")
		assert(Exchange.room(s.door.a, s.door.b) == nil and s.door.b < Exchange.L0, "the crew arrives at the dock, outside")
		-- The site: the tower on its own block, the van behind it in the back lane.
		local site = Heists.site("diamond", 1.8e9)
		assert(site.site == "exchange" and site.name == "Diamond Exchange", "its own building")
		local va, vb = Heists.toBank(site, site.cx, site.cz)
		assert(math.abs(va - Exchange.VAN.a) < 1e-6 and math.abs(vb - Exchange.VAN.l) < 1e-6, "the van in the back lane")
		local wx, wz = Exchange.toWorld(12, -30)
		local a, b = Heists.toBank(site, wx, wz)
		assert(math.abs(a - 12) < 1e-6 and math.abs(b + 30) < 1e-6, "world and block agree")
		-- On the map: Metro's landmark at its block.
		assert(Exchange.KEY == "380,6", "the block across Park Street from the Reserve")
	end)

	test("heists: the Exchange's lasers: low ones jumped, blinking ones timed, the sweep moves", function()
		local lasers = Exchange.lasers()
		assert(#lasers >= 5, "a hall full of beams")
		local kinds = {}
		for _, z in lasers do
			kinds[z.kind] = (kinds[z.kind] or 0) + 1
			assert(z.h > 0.5 and z.h < 6, "within a body's reach")
			local a = z.a or z.a0
			assert(Exchange.room(a, -30) == "lasers", "in the hall")
		end
		assert(kinds.low and kinds.blink and kinds.sweep, "low, blinking and sweeping beams")
		-- A low beam: walking through it trips it, jumping over doesn't.
		local low = lasers[1]
		assert(low.kind == "low", "the first is low")
		assert(Heists.laserHit(0, low.a + 1, -30, 3, low.a - 1, -30, 3), "walked into a low beam")
		assert(not Heists.laserHit(0, low.a + 1, -30, 8, low.a - 1, -30, 8), "jumped over it")
		-- A blinking one: on, then off.
		local blink
		for _, z in lasers do
			if z.kind == "blink" then
				blink = z
				break
			end
		end
		local on, off = false, false
		for t = 0, 8, 0.1 do
			if Heists.laserAt(blink, t) then
				on = true
			else
				off = true
				assert(not Heists.laserHit(t, blink.a + 1, -30, 3, blink.a - 1, -30, 3), "through it while it's off")
			end
		end
		assert(on and off, "it blinks")
		-- The sweep slides between its ends.
		local sweep
		for _, z in lasers do
			if z.kind == "sweep" then
				sweep = z
			end
		end
		local lo, hi = math.huge, -math.huge
		for t = 0, sweep.period, 0.05 do
			local a = Heists.laserAt(sweep, t)
			lo, hi = math.min(lo, a), math.max(hi, a)
		end
		assert(math.abs(lo - sweep.a0) < 0.1 and math.abs(hi - sweep.a1) < 0.1, "it sweeps end to end")
		-- Nowhere near the hall, never.
		assert(not Heists.laserHit(0, 40, -30, 3, 35, -30, 3), "the service room has none")
		assert(not Heists.laserHit(0, -30, -20, 3, -40, -20, 3), "nor the vault room")
	end)

	-- Through the laser hall from the service-room door to the vault-room door at a run, jumping the
	-- low and sweeping beams and waiting out the blinking ones. Returns the positions it went
	-- through ({t, a, l, rh}), starting at time t0 of the heist.
	local RUN = 16
	local function dodge(t0)
		local lasers = Exchange.lasers()
		local l = (Exchange.DOORS.l0 + Exchange.DOORS.l1) / 2
		local path = {}
		local t, a = t0, 29.5
		local function near(x)
			for _, z in lasers do
				local za = Heists.laserAt(z, t)
				if za and math.abs(za - x) < 2.5 then
					return z
				end
			end
			return nil
		end
		while a > -14.5 do
			local z = near(a - 1)
			local rh = 3
			if z and z.kind == "blink" then
				-- (Wait for it to go off.)
				while Heists.laserAt(z, t) do
					table.insert(path, { t = t, a = a, l = l, rh = 3 })
					t += 0.1
				end
			end
			-- A jump over anything low or sweeping close by.
			for _, o in lasers do
				local oa = o.a or o.a0
				local ob = o.a or o.a1
				if o.kind ~= "blink" and a > math.min(oa, ob) - 2.5 and a < math.max(oa, ob) + 2.5 then
					rh = 9
				end
			end
			table.insert(path, { t = t, a = a, l = l, rh = rh })
			a -= RUN * 0.1
			t += 0.1
		end
		table.insert(path, { t = t, a = a, l = l, rh = 3 })
		return path
	end

	-- The Exchange from the panel to the cage open, by `hacker` and two key turners.
	local function crackExchange(self, tick, c, hacker, k1, k2)
		local p = at(c.panel)
		assert(Server.hackOpen(self, hacker, p), "the panel's prompt")
		tick(Heists.HACK_MIN + 0.5, { [hacker] = p })
		assert(Server.hack(self, hacker, p), "wires matched")
		-- Both key turners through the hall, dodging the beams (the server watching).
		local floor = c.bank.y + Exchange.P
		for _, who in { k1, k2 } do
			local t0 = self.deps.clock() - c.startedAt
			local path = dodge(t0)
			for _, q in path do
				local x, z = Exchange.toWorld(q.a, q.l)
				local ev = tick(0.1, { [who] = { x = x, y = floor + q.rh, z = z, driving = false } })
				assert(not has(ev, "spotted"), `{who} hit a laser at a = {q.a} (t {q.t})`)
			end
		end
		assert(not c.alarm, "through the lasers unseen")
		-- One key alone does nothing; both together open the cage.
		local K1, K2 = at(c.keys[1]), at(c.keys[2])
		assert(Server.key(self, k1, 1, K1) == "turned", "key A turned")
		assert(Server.view(self, k1).keys[1] == true, "the card shows key A turned")
		assert(Server.key(self, k2, 2, K2) == "open", "key B together: the cage opens")
		assert(c.vault == "open", "open")
	end

	test("heists: the Exchange needs a friend: two keys, turned together, by two of the crew", function()
		local self, _, tick = newServer()
		-- Locked until three Reserve escapes; the table says how many so far.
		assert(Server.plan(self, 1, "diamond", "A") == nil, "locked at first")
		local d = Heists.BY_ID.diamond
		local rec = Server.record(self, 1)
		local need = Heists.need(rec, d)
		assert(need and need.id == "reserve" and need.have == 0 and need.of == 3, "needs three Reserve escapes")
		for _ = 1, 3 do
			self.records[1] = Heists.escape(self.records[1], "reserve", 4000, true)
			self.records[2] = Heists.escape(Server.record(self, 2), "reserve", 4000, false)
		end
		assert(Heists.need(Server.record(self, 1), d) == nil and Heists.unlocked(Server.record(self, 1), d), "open after three")
		local c = Server.plan(self, 1, "diamond", "A")
		assert(c and c.bank.site == "exchange" and c.keys and #c.keys == 2 and c.monitors == nil, "planned at the Exchange")
		-- Alone it won't roll out (it needs two).
		assert(not Server.roll(self, c.id), "not with one")
		assert(Server.join(self, 2, c.id, "B"), "a friend joins")
		assert(Server.roll(self, c.id), "rolled out with two")
		-- No drill here.
		assert(not Server.drillStart(self, 1, at(c.drillAt)), "no drill")
		-- Keys need the panel hacked first.
		assert(Server.key(self, 1, 1, at(c.keys[1])) == nil, "not before the panel")
		local p = at(c.panel)
		Server.hackOpen(self, 1, p)
		tick(Heists.HACK_MIN + 0.5, { [1] = p })
		assert(Server.hack(self, 1, p), "hacked")
		local K1, K2 = at(c.keys[1]), at(c.keys[2])
		-- From across the room, no.
		assert(Server.key(self, 1, 1, K2) == nil, "key A from key B")
		-- One player can't do both: turning A then B, B just turns.
		assert(Server.key(self, 1, 1, K1) == "turned", "A")
		assert(Server.key(self, 1, 2, K2) == "turned" and c.vault == "closed", "the same player at B: still shut")
		-- Too slow: the first turn's gone stale.
		tick(Heists.KEY_WINDOW + 0.5)
		assert(Server.view(self, 1).keys[1] == false, "the key's light goes out")
		assert(Server.key(self, 2, 1, K1) == "turned" and c.vault == "closed", "B's key went stale")
		-- Together: open.
		tick(0.4)
		assert(Server.key(self, 1, 2, K2) == "open" and c.vault == "open", "together, the cage opens")
		assert(Server.key(self, 1, 2, K2) == nil, "once")
	end)

	local function unlockDiamond(self, uids)
		for _, uid in uids do
			local r = Server.record(self, uid)
			for _ = 1, 3 do
				r = Heists.escape(r, "reserve", 4000, false)
			end
			self.records[uid] = r
		end
	end

	test("heists: the Exchange, a crew of two, end to end: hack, the lasers, the keys, fourteen bags, four stars, paid it all", function()
		local self, paid, tick = newServer()
		unlockDiamond(self, { 1, 2 })
		local c = Server.plan(self, 1, "diamond", "Kegan")
		Server.join(self, 2, c.id, "B")
		assert(Server.roll(self, c.id), "rolled out")
		assert(#c.bags == 14, "fourteen bags")
		assert(math.abs(c.bagAt[1].y - (Exchange.STREET_Y + Exchange.P + 0.9)) < 1e-6, "bags on the Exchange's floor")
		crackExchange(self, tick, c, 1, 1, 2)
		haul(self, c, 1, 7)
		haul(self, c, 2, 7)
		assert(c.loaded == 14 and not c.alarm, "fourteen in the van, quiet")
		local away = { x = c.door.x + Heists.ROLL_OFF + 140, y = c.door.y, z = c.door.z, driving = true }
		local ev = tick(0.4, { [1] = away, [2] = away })
		assert(has(ev, "alarm") and has(ev, "wanted", 1) and has(ev, "wanted", 1).k == 4, "four stars")
		for _, uid in { 1, 2 } do
			local got = Server.escaped(self, uid, 10, away)
			assert(got and got.coins == 8400 and got.xp == 280 and got.gems == 15 and got.bags == 14 and got.crew == 2, `{uid}: Kegan's take at level 10`)
		end
		assert(#paid == 2 and Server.record(self, 1).done.diamond == 1, "both paid once, counted")
	end)

	test("heists: the Exchange, a crew of four: a laser trips the alarm; two get away, one busted, one dropped out", function()
		local self, paid, tick = newServer()
		unlockDiamond(self, { 1, 2, 3, 4 })
		local c = Server.plan(self, 1, "diamond", "A")
		for uid = 2, 4 do
			assert(Server.join(self, uid, c.id, `P{uid}`), `join {uid}`)
		end
		assert(Server.roll(self, c.id), "rolled")
		local p = at(c.panel)
		Server.hackOpen(self, 3, p)
		tick(Heists.HACK_MIN + 0.5, { [3] = p })
		assert(Server.hack(self, 3, p), "hacked")
		-- Walking straight through the hall without a jump: a low beam trips the alarm at once.
		local floor = c.bank.y + Exchange.P
		local spotted = nil
		for a = 29.5, -14.5, -1.6 do
			local x, z = Exchange.toWorld(a, -30)
			local ev = tick(0.1, { [4] = { x = x, y = floor + 3, z = z, driving = false } })
			spotted = spotted or has(ev, "spotted", 4)
		end
		assert(spotted and c.seenBy == "laser" and c.alarm, "the laser set the alarm off")
		assert(Server.view(self, 1).seenBy == "laser", "the card says a laser")
		-- The keys still work with the alarm going (the police on the way).
		assert(Server.key(self, 1, 1, at(c.keys[1])) == "turned", "A")
		assert(Server.key(self, 2, 2, at(c.keys[2])) == "open", "B: open")
		haul(self, c, 1, 4)
		haul(self, c, 2, 4)
		-- 4 drops out with nothing carried.
		Server.leave(self, 4)
		local pos = { [1] = at(c.van, true), [2] = at(c.van, true), [3] = at(c.van, true) }
		tick(Heists.ALARM + 1, pos)
		assert(c.wanted[1] and c.wanted[3], "wanted")
		for _, uid in { 1, 2 } do
			local got = Server.escaped(self, uid, 10)
			assert(got and got.coins == 8 * 1.5 * 400 and got.bags == 8, `{uid}: eight bags' worth`)
		end
		assert(Server.busted(self, 3), "busted")
		assert(c.phase == "done" and #paid == 2, "over, two paid")
	end)

	---------------------------------------------------------------------------------------------
	-- Part 4: the titles, the Gold Bag badge, the Bullion and this week's BIGGEST SCORE board.

	test("heists: titles SAFECRACKER (first getaway), MASTERMIND (10 planned), DIAMOND HANDS (first Exchange); badge at 25; Bullion at 20", function()
		local r = Heists.fresh()
		assert(Heists.titleOf(r) == nil and not Heists.badge(r) and not Heists.carDue(r), "nothing yet")
		local r1 = Heists.escape(r, "corner", 1200, false)
		assert(Heists.newTitle(r, r1) == "Safecracker" and Heists.titleOf(r1) == "Safecracker", "the first getaway")
		-- MASTERMIND: ten escaped heists they planned (not ones others planned).
		local m = r1
		for _ = 1, 20 do
			m = Heists.escape(m, "corner", 1200, false)
		end
		assert(not Heists.hasTitle(m, "mastermind"), "not without planning")
		local before = m
		for _ = 1, 9 do
			m = Heists.escape(m, "reserve", 4000, true)
		end
		assert(not Heists.hasTitle(m, "mastermind"), "nine planned")
		local m10 = Heists.escape(m, "reserve", 4000, true)
		assert(Heists.newTitle(m, m10) == "Mastermind" and Heists.titleOf(m10) == "Mastermind", "the tenth planned")
		local _ = before
		local dh = Heists.escape(m10, "diamond", 8400, false)
		assert(Heists.newTitle(m10, dh) == "Diamond Hands" and Heists.titleOf(dh) == "Diamond Hands", "the first Exchange")
		assert(Heists.newTitle(dh, Heists.escape(dh, "diamond", 8400, false)) == nil, "only once")
		-- The badge and the car count getaways.
		local n = Heists.fresh()
		for k = 1, 25 do
			n = Heists.escape(n, "corner", 1200, false)
			assert(Heists.carDue(n) == (k >= 20), `car at {k}`)
			assert(Heists.badge(n) == (k >= 25), `badge at {k}`)
		end
		n.car = true
		assert(not Heists.carDue(n), "the car once")
		-- Saved and read back.
		local back = Heists.clean(n)
		assert(back.car == true and back.escaped == 25, "kept")
		assert(Heists.clean({}).car == false, "a new record has no car")
		assert(Heists.commas(1234567) == "1,234,567" and Heists.commas(400) == "400", "commas")
	end)

	test("heists: the twentieth getaway pays the Bullion (once, only if the game has the car), titles and the badge on the prize card", function()
		local self, paid, tick = newServer()
		local hasCar = true
		self.deps.carDef = function(id)
			return hasCar and id == "bullion"
		end
		local r = Server.record(self, 1)
		for _ = 1, 19 do
			r = Heists.escape(r, "corner", 1200, false)
		end
		self.records[1] = r
		local function run()
			local c = Server.plan(self, 1, "corner", "Kegan")
			Server.roll(self, c.id)
			crack(self, tick, c, 1)
			haul(self, c, 1, 6)
			local away = { x = c.door.x + Heists.ROLL_OFF + 160, y = c.door.y, z = c.door.z, driving = true }
			tick(0.4, { [1] = away })
			local got = Server.escaped(self, 1, 10, away)
			-- (Lie low past the cooldown before the next.)
			self.records[1].last = {}
			return got
		end
		local got = run()
		assert(got and got.car == "bullion", "the Bullion on the twentieth")
		assert(paid[#paid].p.car == "bullion", "given with the pay")
		assert(Server.record(self, 1).car == true, "marked given")
		got = run()
		assert(got and got.car == nil, "not twice")
		-- Without the car in the game it waits (and isn't marked given).
		self, paid, tick = newServer()
		self.deps.carDef = function()
			return false
		end
		r = Server.record(self, 1)
		for _ = 1, 19 do
			r = Heists.escape(r, "corner", 1200, false)
		end
		self.records[1] = r
		got = run()
		assert(got and got.car == nil and not Server.record(self, 1).car, "held back until the model's in")
		-- The first getaway: SAFECRACKER on the card. The 25th: the Gold Bag.
		self, paid, tick = newServer()
		got = run()
		assert(got.title == "Safecracker", "the title on the card")
		r = Server.record(self, 1)
		for _ = 1, 23 do
			r = Heists.escape(r, "corner", 1200, false)
		end
		self.records[1] = r
		got = run()
		assert(got.badge == true, "the Gold Bag on the 25th")
		-- And the badge shows on the crew card's seats.
		local c = Server.plan(self, 1, "corner", "Kegan")
		Server.join(self, 2, c.id, "Sam")
		local v = Server.view(self, 1)
		assert(v.gold[1] == true and v.gold[2] == false, "the badge by the name")
	end)

	test("heists: this week's BIGGEST SCORE board: a crew's take once, under the planner, biggest first, a new week starts empty", function()
		local self, _, tick = newServer()
		local week = "2026-W52"
		self.deps.week = function()
			return week
		end
		local c = Server.plan(self, 1, "corner", "Kegan")
		Server.join(self, 2, c.id, "Sam")
		Server.roll(self, c.id)
		crack(self, tick, c, 1)
		haul(self, c, 1, 3)
		haul(self, c, 2, 3)
		local away = { x = c.door.x + Heists.ROLL_OFF + 160, y = c.door.y, z = c.door.z, driving = true }
		tick(0.4, { [1] = away, [2] = away })
		Server.escaped(self, 1, 10, away)
		Server.escaped(self, 2, 10, away)
		local rows = Server.top(self)
		assert(#rows == 1 and rows[1].name == "Kegan" and rows[1].coins == 1200 and rows[1].crew == 2, "one row for the crew, under its planner")
		-- A bigger take by someone else goes above; a smaller one by the same planner doesn't replace.
		Server.score(self, 3, "Jo", 4, 33600)
		Server.score(self, 1, "Kegan", 1, 600)
		self.cache = nil
		rows = Server.top(self)
		assert(rows[1].name == "Jo" and rows[1].coins == 33600 and rows[1].crew == 4 and rows[2].coins == 1200, "biggest first, best kept")
		for k = 10, 20 do
			Server.score(self, k, `P{k}`, 1, 100 * k)
		end
		self.cache = nil
		assert(#Server.top(self) == Server.TOP, "the top eight")
		week = "2027-W01"
		self.cache = nil
		assert(#Server.top(self) == 0, "a new week")
	end)
end
