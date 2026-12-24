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
		-- Only the Corner Bank Job is offered so far (built in parts).
		assert(c.ready and not r.ready and not d.ready, "part 1: the corner bank only")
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
end
