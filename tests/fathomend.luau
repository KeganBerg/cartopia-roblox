--!nocheck
-- The end of Fathom: the Sleeper's cavern, the Sea Gate, the drive out ahead of the sea and the
-- mouth on Mango Key (shared/FathomSleeper, FathomEscape, FathomExit, server/Fathom).
local Fathom = require("../src/shared/Fathom") :: any
local Sleeper = require("../src/shared/FathomSleeper") :: any
local Escape = require("../src/shared/FathomEscape") :: any
local Exit = require("../src/shared/FathomExit") :: any
local Gate = require("../src/shared/FathomGate") :: any
local Island = require("../src/shared/Island") :: any
local Server = require("../src/server/Fathom") :: any

return function(test)
	local function wellFormed(name, list)
		assert(#list > 0, name)
		for _, p in list do
			for _, k in { "u", "y", "v", "w", "h", "d" } do
				local n = p[k]
				assert(type(n) == "number" and n == n and math.abs(n) < 2000, `{name} {p.n} {k} {n}`)
			end
			assert(p.w > 0 and p.h > 0 and p.d > 0, `{name} {p.n}`)
			assert(string.match(p.c, "^#%x%x%x%x%x%x$"), `{name} {p.n} {p.c}`)
			assert(p.m ~= "Glass", `{name} {p.n}: glass hides whatever's see-through behind it`)
		end
		return #list
	end
	test("fathom's end: every piece is well formed", function()
		for _, k in { "body", "rod", "lure", "cavern", "landing", "switch", "lever", "grille" } do
			wellFormed(`sleeper {k}`, Sleeper[k]())
		end
		for _, up in { true, false } do
			wellFormed("lid", Sleeper.lid(up))
		end
		local most = 0
		for i = 0, Escape.COUNT - 1 do
			most = math.max(most, wellFormed(`bay {i}`, Escape.bay(i, false)), wellFormed(`bay {i} lit`, Escape.bay(i, true)))
		end
		assert(most < 90, most)
		for _, q in Escape.BLOCKS do
			wellFormed(q.kind, Escape.block(q))
		end
		for _, k in { "door", "surge", "wash", "dark", "mouth", "back" } do
			wellFormed(`escape {k}`, Escape[k]())
		end
		wellFormed("frame", Escape.frame(1, false))
		wellFormed("last frame", Escape.frame(2, true))
		wellFormed("exit", Exit.pieces())
		wellFormed("its board", Exit.board())
		wellFormed("its shutter", Exit.shutter())
	end)
	test("sleeper: anyone waiting at a stream of bubbles or at the switch is out of its sight", function()
		local at = { Sleeper.START, Sleeper.SWITCH }
		for _, v in Sleeper.VENTS do
			table.insert(at, v)
		end
		for _, p in at do
			for _, d in { { 0, 0 }, { 4, 0 }, { -4, 0 }, { 0, 4 }, { 0, -4 } } do
				assert(not Sleeper.seen(p.a + d[1], p.b + d[2]), `{p.id or "place"} {p.a},{p.b}`)
			end
			-- (Wherever a car's stopped by the switch, not just square to it.)
			for k = 0, if p == Sleeper.SWITCH then 23 else -1 do
				local an = k * math.pi / 12
				assert(not Sleeper.seen(p.a + math.cos(an) * 10, p.b + math.sin(an) * 10), `by the switch, {k * 15} degrees`)
			end
			assert(not Sleeper.crunching(p.a, p.b) and not Sleeper.lured(p.a, p.b))
			-- (Two whole turns of its looking round, standing still.)
			local n = 0
			for t = 0, Sleeper.EVERY * 2, 0.1 do
				n = Sleeper.noise(n, p.a, p.b, 0, t, 0.1)
				assert(n < 0.01)
			end
		end
	end)
	test("sleeper: behind every boulder there's somewhere to hide, and quiet is quiet", function()
		local eb = Sleeper.AT.b + Sleeper.EYES[1].z
		for i, r in Sleeper.ROCKS do
			local da, db = r[1] - Sleeper.AT.a, r[2] - eb
			local d = math.sqrt(da * da + db * db)
			local a, b = r[1] + da / d * (r[3] + 6), r[2] + db / d * (r[3] + 6)
			assert(not Sleeper.seen(a, b), `boulder {i}`)
			assert(b < Sleeper.B1 - 6 and a > Sleeper.A0 + 6 and a < Sleeper.A1 - 6, `boulder {i} against a wall`)
			assert(not Sleeper.lured(a, b))
		end
		-- (In the open, asleep.)
		local function wakes(speed, a, b, from, secs)
			local n = 0
			for t = from, from + secs, 0.05 do
				n = Sleeper.noise(n, a, b, speed, t, 0.05)
				if n >= 1 then
					return true
				end
			end
			return false
		end
		assert(not wakes(Sleeper.QUIET, 285, -230, 0, 9), "crept past")
		assert(wakes(Fathom.SPEED, 285, -230, 0, 4), "flat out")
		assert(wakes(Sleeper.QUIET, 285, -230, 11.4, 3), "seen")
		local s = Sleeper.SHELLS[1]
		assert(wakes(12, s[1], s[2], 0, 3), "on the shells")
	end)
	test("escape: one smooth climb, and no two stretches of it touch", function()
		local pa, py, pb, pyaw = Escape.at(0)
		for s = 1, Escape.LENGTH do
			local a, y, b, yaw = Escape.at(s)
			assert(math.abs(math.sqrt((a - pa) ^ 2 + (b - pb) ^ 2) - 1) < 0.02, s)
			assert(y >= py and y - py < 0.1 and math.abs(yaw - pyaw) < 0.02, s)
			-- (The way it says it's heading.)
			local va, vb = -math.sin(yaw), -math.cos(yaw)
			assert((a - pa) * va + (b - pb) * vb > 0.98, s)
			pa, py, pb, pyaw = a, y, b, yaw
		end
		for s = 0, Escape.LENGTH, 40 do
			for q = s + 200, Escape.LENGTH, 40 do
				local a, _, b = Escape.at(s)
				local c, _, d = Escape.at(q)
				assert((a - c) ^ 2 + (b - d) ^ 2 > 80 ^ 2, `{s} {q}`)
			end
		end
		for _, s in { 30, 700, 1100, 1900, 2500, 3100 } do
			local a, _, b = Escape.beside(s, 5)
			local fs, fu = Escape.where(a, b, s + 20)
			assert(math.abs(fs - s) < 1.5 and math.abs(fu - 5) < 0.3, `{s}: {fs} {fu}`)
		end
	end)
	test("escape: a car that keeps going gets away, one that stops doesn't", function()
		for n = 1, 3 do
			local s, w = Escape.from(n), Escape.from(n) - Escape.HEAD
			assert(Escape.stretch(s) == n)
			-- (Even one that's a fifth off the pace.)
			local to = Escape.DOORS[n] or Escape.OUT
			while s < to do
				s += Escape.TOP * 0.86 * 0.05
				w = Escape.wave(w, s, 0.05)
				assert(s - w > 12, `stretch {n} at {s}: {s - w}`)
			end
			local t = 0
			while w < s do
				w = Escape.wave(w, s, 0.05)
				t += 0.05
			end
			assert(t > 0.5 and t < 6, t)
		end
		assert(Escape.OUT / Escape.TOP > Escape.LEAST, "nobody could do it in less")
		-- (Flat out it still has to be watched: the needle settles a little under full.)
		local s, w = Escape.START, Escape.START - Escape.HEAD
		while s < Escape.DOORS[1] do
			s += Escape.TOP * 0.05
			w = Escape.wave(w, s, 0.05)
		end
		assert(s - w > 105 and s - w < 140, s - w)
		-- And after a flood door's held it, it's back on their tail before the next.
		w -= Escape.HOLD * Escape.TOP
		for _ = 1, 20 * 20 do
			s += Escape.TOP * 0.05
			w = Escape.wave(w, s, 0.05)
		end
		assert(s - w > 105 and s - w < 160, s - w)
		-- Its wall never stands between the camera and the car.
		assert(Escape.wall(80, 100, 70) == 70 - Escape.CLEAR and Escape.wall(20, 100, 70) == 20 and Escape.wall(80, 100, 130) == 80)
	end)
	test("escape: there's always a way round, with time to take it", function()
		local last
		for i, q in Escape.BLOCKS do
			assert(math.abs(q.side) == 1 and q.s > Escape.START + 100 and q.s < Escape.OUT - 40, i)
			for _, d in Escape.DOORS do
				assert(math.abs(q.s - d) > 40, `block {i} at a door`)
			end
			if last then
				assert(q.s - last.s >= 80, `block {i}`)
			end
			last = q
		end
	end)
	local function quests()
		local sq = { state = { [7] = {} }, loaded = { [7] = true } }
		function sq:mark(uid, key, value)
			if (self.state[uid][key] or -math.huge) >= value then
				return false
			end
			self.state[uid][key] = value
			return true
		end
		return sq
	end
	test("fathom's end: the switch, the Maelstrom, the run, and Mango Key, each in its turn", function()
		local clock = 100
		local sq = quests()
		local s = Server.new({ sideQuests = sq, now = function()
			return clock
		end })
		s.inside[7] = true
		local function act(action, a, b, driving)
			local x, z = Fathom.toWorld(a, b)
			return s:act(7, action, x, z, driving ~= false)
		end
		local W = Sleeper.SWITCH
		local ea, _, eb = Escape.at(Escape.OUT)
		local mx, mz = Exit.toWorld(0, Exit.THROUGH + 2)
		assert(act("gate", W.a, W.b) == "no", "no gears")
		assert(act("maelstrom", 0, 0) == "no" and act("run", Fathom.GATE.a, Fathom.GATE.b) == "no")
		for _, id in Fathom.GEARS do
			sq:mark(7, Fathom.gearKey(id), 1)
		end
		assert(act("gate", W.a - 80, W.b) == "no", "too far off")
		assert(act("gate", W.a, W.b) == "ok" and act("gate", W.a, W.b) == "no", "once")
		assert(s:state(7).open and Fathom.decode(Fathom.encode(s:state(7))).open)
		assert(act("maelstrom", 90, 0) == "no" and act("maelstrom", 6, 6) == "ok")
		assert(act("escaped", ea, eb) == "no", "never set off")
		assert(act("run", Fathom.GATE.a, Fathom.GATE.b) == "ok")
		clock += Escape.LEAST - 5
		assert(act("escaped", ea, eb) == "no", "nobody's that quick")
		clock += 20
		assert(act("escaped", 0, 0) == "no", "from the wrong place")
		assert(act("escaped", ea, eb, false) == "no", "on foot")
		assert(s:act(7, "back", mx, mz, true) == "no")
		assert(act("escaped", ea, eb) == "ok" and s:state(7).won and not s.inside[7])
		-- From then on it's a road, both ways.
		assert(s:act(7, "back", mx, mz, false) == "no", "on foot")
		assert(s:act(7, "back", mx + 90, mz, true) == "no", "too far off")
		assert(s:act(7, "back", mx, mz, true) == "ok" and s.inside[7])
		assert(act("maelstrom", 6, 6) == "no", "theirs already")
		assert(act("across", ea, eb) == "ok" and not s.inside[7])
	end)
	test("fathom's exit: on Mango Key's dry sand, clear of the road", function()
		for _, at in { { 0, 0 }, { 0, Exit.LEN }, { Exit.OUT.u, Exit.OUT.v }, { 14, 10 }, { -14, 10 } } do
			local x, z = Exit.toWorld(at[1], at[2])
			assert(Island.sample(x, z).h > 0.5, `{at[1]},{at[2]}`)
			local u, v = Exit.toExit(x, z)
			assert(math.abs(u - at[1]) < 0.01 and math.abs(v - at[2]) < 0.01)
		end
		assert(Exit.OUTWARD - Exit.HALF - 12 > Island.ROAD_HALF)
		-- (Nothing of the dune hangs in the way through.)
		for _, p in Exit.pieces() do
			if p.n == "ExitDune" or p.n == "ExitFill" then
				assert(math.abs(p.u) - p.w / 2 > Exit.HALF - 0.5 or p.y - p.h / 2 > Exit.HIGH - 0.2 or p.v - p.d / 2 > Exit.THROUGH + 4, `{p.n} {p.u},{p.y},{p.v}`)
			end
		end
	end)
	test("fathom: the secret's three steps, its title and prize, once it's open", function()
		local Quests = require("../src/shared/SideQuests")
		local Places = require("../src/shared/Places")
		local Book = require("../src/shared/ExplorerBook")
		local Prefs = require("../src/server/Prefs")
		local q = Quests.byId[Fathom.QUEST]
		local pages, warps, rumours = 0, 0, 0
		for _, p in Book.PAGES do
			pages += if p.id == "secret:fathom" then 1 else 0
		end
		for _, p in Places.SECRETS do
			warps += if p.id == "fathom" then 1 else 0
		end
		for _, r in Places.RUMOURS do
			rumours += if r.id == "fathom" then 1 else 0
		end
		if not Fathom.OPEN then
			assert(not q and pages + warps + rumours == 0 and not Places.FINDABLE.fathom and not Prefs.FINDABLE.fathom, "nothing of it till then")
			return
		end
		assert(q.secret and q.title == "Sea Warden" and #q.steps == 3)
		assert(pages == 1 and warps == 1 and rumours == 1 and Places.FINDABLE.fathom and Prefs.FINDABLE.fathom)
		assert(Places.entered("fathom", Fathom.X, Fathom.Y + 3, Fathom.Z) and not Places.entered("fathom", 0, 3, 0))
		local pay = Quests.reward(q, 50)
		assert(pay.coins == 0 and pay.bucks == 0, "the approved prize and no more")
		-- (Back at the shutter, facing it.)
		local at = Places.secretSpot("fathom")
		local u, v = Gate.toGate(at.x, at.z)
		local _, lv = Gate.toGate(at.lx, at.lz)
		assert(math.abs(u) < 0.01 and v < -Gate.REACH and v > -24 and lv > v)
		local function step(progress, flags)
			for _, c in Quests.move(progress, 0, 0, 0, flags) do
				if c.id == Fathom.QUEST then
					return c.step, c.event
				end
			end
			return nil
		end
		local flags = {}
		assert(step({}, flags) == nil)
		flags[Fathom.PAID] = true
		assert(step({}, flags) == 2)
		flags[Fathom.SWITCH] = true
		assert(step({ fathom = 2 }, flags) == 3)
		flags[Fathom.WON] = true
		local s, e = step({ fathom = 3 }, flags)
		assert(s == Quests.DONE and e == "finish")
		-- (The car it lends for the drive out is the car it gives.)
		assert(q.prize.car == Fathom.CAR.model)
		local data = require("../src/shared/Game/data")
		local def = data.carDef(q.prize.car)
		assert(def.price == 900000 and data.performance(def, { engine = 0, turbo = 0, tires = 0, weight = 0 }) == Fathom.CAR.pi)
	end)
end
