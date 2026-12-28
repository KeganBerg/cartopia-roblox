--!nocheck
-- Blackgull Prison's rules (shared/Prison) and what the server takes (server/Prison): every player's own
-- puzzles can be solved, none is solved already, and a challenge only counts done in order and there.
local P = require("../src/shared/Prison")
local G = require("../src/shared/Blackgull")
local Places = require("../src/shared/PrisonPlaces")
local Rooms = require("../src/shared/PrisonRooms")
local Server = require("../src/server/Prison")

return function(test)
	local ids = { 0, 1, 9999999999 }
	for k = 1, 60 do
		table.insert(ids, 1000 + k * 7919 * 131)
	end

	test("prison: what's done is saved in order, and read back", function()
		local s = P.fromState({ ["gull.gate"] = 1, ["gull.yard"] = 1, ["gull.cell"] = 1 })
		assert(s.gate and s.done == 1 and not s.car and not s.out)
		local t = P.decode(P.encode(s))
		assert(t.gate and t.done == 1 and not t.car and not t.out)
		assert(P.decode(nil).done == 0)
	end)

	test("prison: the toolbox on Mango Key marks the old tunnel on the map until its gate's open", function()
		local Clue = require("../src/shared/PrisonClue")
		local Hints = require("../src/shared/MapHints")
		local Island = require("../src/shared/Island")
		local at = Clue.where()
		-- (On the airfield's apron, in the hangar.)
		local u, v = Island.frameLocal(Island.AIRSTRIP_FRAME, at.x, at.z)
		local A = Island.AIRSTRIP.apron
		assert(math.abs(u - A.u) < 20 and math.abs(v - A.v) < A.d, `{u} {v}`)
		local marks, saved = {}, {}
		local self = Server.new({ sideQuests = {
			mark = function(_, _, key, n)
				marks[key] = n
				saved[key] = n
			end,
			state = { [7] = saved },
			loaded = { [7] = true },
		} })
		self.state = function()
			return P.fromState(saved)
		end
		assert(self:act(7, "tip", "", at.x + 60, at.y + 3, at.z, 1) == nil, "opened from far off")
		assert(self:act(7, "tip", "", at.x + 4, at.y + 3, at.z, 2) == "open")
		assert(marks[P.TIP_KEY] == 1)
		assert(self:act(7, "tip", "", at.x + 4, at.y + 3, at.z, 3) == nil, "twice")
		local function clue()
			local text = P.encode(P.fromState(saved))
			for _, h in Hints.clues({}, function(name)
				return if name == "Blackgull" then text else nil
			end) do
				if h.quest == P.QUEST then
					return h
				end
			end
			return nil
		end
		local h = clue()
		assert(h and h.region == "main" and (h.at.x - h.x) ^ 2 + (h.at.z - h.z) ^ 2 < h.r ^ 2, "no circle")
		saved[P.GATE_KEY] = 1
		assert(clue() == nil, "still there once the gate's open")
		-- Every piece is drawn whole, with a size.
		for _, list in { Clue.stand(), Clue.box(), Clue.lid() } do
			for _, p in list do
				assert(p.w > 0 and p.h > 0 and p.d > 0, p.n)
			end
		end
	end)

	test("prison: the yard's lights leave gaps, and cover hides you", function()
		for k = 1, 2 do
			local u, v = P.lampAt(k, 0)
			for t = 0.05, 60, 0.05 do
				local a, b = P.lampAt(k, t)
				assert(math.sqrt((a - u) ^ 2 + (b - v) ^ 2) < 4, "a lamp jumps")
				u, v = a, b
			end
		end
		for _, c in P.COVER do
			for t = 0, 40, 0.5 do
				assert(P.spotted(c[1], c[2], t) == nil)
			end
		end
	end)

	test("prison: every cell block opens with the levers, and not without them", function()
		for _, id in ids do
			local b = P.block(id)
			assert(b.floor > 1 and b.k >= 4 and b.k <= 8)
			assert(P.cellNo(b.floor, b.side, b.k) == b.cell)
			assert(not P.reaches(P.gates(b, { false, false, false, false }), b.cell), "open already")
			local ways = 0
			for i = 0, 15 do
				ways += if P.reaches(P.gates(b, P.combo(i)), b.cell) then 1 else 0
			end
			assert(ways >= 1 and ways <= 4, ways)
			-- The cards point at one cell only.
			local row = b.things[b.floor * 2 + b.side - 2]
			local fit = 0
			for k = 2, 8 do
				if row[k - 1] == row[b.k - 1] and row[k + 1] == row[b.k + 1] then
					fit += 1
				end
			end
			assert(fit == 1 and #P.cards(id) == 3)
		end
	end)

	test("prison: the knocks spell the word, however fast", function()
		for _, id in ids do
			local w = P.word(id)
			for round = 0, 6 do
				local list, long = P.knocks(w, round)
				local n = {}
				for _, q in list do
					n[q.letter] = n[q.letter] or { 0, 0 }
					n[q.letter][q.part] += 1
				end
				local out = ""
				for i = 1, #w do
					out ..= string.sub(P.GRID[n[i][1]], n[i][2], n[i][2])
				end
				assert(out == w, `{out} for {w}`)
				assert(long < 60, long)
			end
		end
	end)

	test("prison: digging's only safe under the foghorn", function()
		for t = 0, P.HORN.every, 0.1 do
			local on = P.horn(t)
			if on then
				assert(not P.heard(t))
			elseif t > P.HORN.sound + 0.5 then
				assert(P.heard(t), t)
			end
		end
	end)

	test("prison: every sketch can be pressed, and not by leaving the line alone", function()
		for _, id in ids do
			for panel = 1, #P.PANELS do
				assert(P.sameSheet(P.pressed(panel, P.order(id, panel)), P.sketch(id, panel)))
				assert(not P.sameSheet(P.pressed(panel, { 1, 2, 3, 4 }), P.sketch(id, panel)))
			end
		end
	end)

	test("prison: nothing from another building stands in the cell block, and its doors line up", function()
		for _, s in Places.spots() do
			if s.kind == "blockhall" or s.kind == "blockrow" or s.kind == "cellblock" then
				continue
			end
			for _, p in s.make() do
				local u, v = s.x + p.u - G.X, s.z + p.v - G.Z
				assert(not (u > -37 and u < 161 and v > -41 and v < 25 and p.y > G.TOP + 1 and p.y < G.TOP + 56), `{s.kind} {p.n} in the block`)
			end
		end
		for n = 1, 54 do
			local D, C = Rooms.door(n), Rooms.cell(n)
			assert(Rooms.inBlock(D.u, D.y, D.v) and math.abs(D.u - C.u) < 7 and (D.v - C.v) * D.out > 0)
		end
	end)

	test("prison: the officer walks without a jump, and leaves everywhere unwatched a while", function()
		local a, h, b = Rooms.officer(0)
		local lit = {}
		for t = 0.05, Rooms.ROUND_TIME * 1.1, 0.05 do
			local u, y, v = Rooms.officer(t)
			assert(math.abs(u - a) + math.abs(y - h) + math.abs(v - b) < 1, t)
			a, h, b = u, y, v
			for i, c in Rooms.CARDS do
				if Rooms.lit(t, c.u, c.y - G.TOP - Rooms.LIP - 4.3, c.v) then
					lit[i] = (lit[i] or 0) + 0.05
				end
			end
		end
		for i = 1, 3 do
			assert((lit[i] or 0) < Rooms.ROUND_TIME * 0.5, `card {i} is watched {lit[i]} s`)
		end
	end)

	test("prison: the server takes a challenge only in order, and only there", function()
		local saved = {}
		local sq = { loaded = { [7] = true }, state = { [7] = saved }, mark = function(_, _, k, v)
			saved[k] = v
		end }
		local s = Server.new({ sideQuests = sq })
		local gate = Places.GATE
		assert(s:act(8, "gate", "", gate.x, gate.y + 3, gate.z) == nil, "not loaded")
		assert(s:act(7, "gate", "", gate.x + 80, gate.y, gate.z) == nil)
		assert(s:act(7, "gate", "", gate.x, gate.y + 3, gate.z) == "open" and saved["gull.gate"])
		local b = P.block(7)
		local C = Rooms.door(b.cell)
		local cx, cz = G.fromIsland(C.u, C.v)
		local good, bad
		for i = 0, 15 do
			local bits = ""
			for _, on in P.combo(i) do
				bits ..= if on then "1" else "0"
			end
			if P.reaches(P.gates(b, P.combo(i)), b.cell) then
				good = bits
			else
				bad = bits
			end
		end
		assert(s:act(7, "cell", `{b.cell}|{good}`, cx, C.y + 3, cz) == nil, "before the yard")
		local L = Places.LAMP
		local lx, lz = G.fromIsland(L.u, L.v)
		assert(s:act(7, "yard", "", lx + 60, L.y, lz) == nil)
		assert(s:act(7, "yard", "", lx, L.y, lz) == "open")
		assert(s:act(7, "cell", `{b.cell}|{bad}`, cx, C.y + 3, cz) == nil, "through a shut gate")
		assert(s:act(7, "cell", `{b.cell}|{good}`, cx, C.y + 40, cz) == nil)
		assert(s:act(7, "word", P.word(7), cx, C.y + 3, cz) == nil)
		assert(s:act(7, "cell", `{b.cell}|{good}`, cx, C.y + 3, cz) == "open")
		assert(s:act(7, "word", "NOPE", cx, C.y + 3, cz) == "wrong")
		assert(s:act(7, "word", P.word(7), cx, C.y + 3, cz) == "open")
		assert(s:state(7).done == 3)
		-- (The walls: their own test.)
		saved["gull.walls"] = 1
		local W = Places.PLATES
		local px, pz = G.fromIsland(W.u, W.v)
		local function press(panel, order)
			return s:act(7, "plate", `{panel}|{table.concat(order)}`, px, G.TOP + 3, pz)
		end
		assert(press(1, { 1, 2, 3, 4 }) == "wrong")
		assert(press(1, { 1, 1, 3, 4 }) == nil)
		assert(press(1, P.order(7, 1)) == "made" and press(2, P.order(7, 2)) == "made")
		assert(press(3, P.order(7, 3)) == "open" and s:state(7).done == 5)
	end)

	-- A server of its own with `keys` already done by player 7, and what it saves.
	local function server(keys)
		local saved = {}
		for _, k in keys do
			saved[k] = 1
		end
		return Server.new({ sideQuests = { loaded = { [7] = true }, state = { [7] = saved }, mark = function(_, _, k, v)
			saved[k] = v
		end } }), saved
	end
	local function upTo(n)
		local keys = { P.GATE_KEY }
		for i = 1, n do
			table.insert(keys, P.key(P.STAGES[i].id))
		end
		return keys
	end

	test("prison: the climb and the lockdown only count when they were really run", function()
		local Deep = require("../src/shared/PrisonDeep")
		local s, saved = server(upTo(3))
		local w = Deep.at("walls", Deep.WALLS_OUT.u, Deep.WALLS_OUT.y + 3, Deep.WALLS_OUT.v)
		assert(s:act(7, "walls", "", w.x, w.y, w.z, 100) == nil, "never went in")
		s:act(7, "in", "walls", 0, 0, 0, 100)
		assert(s:act(7, "walls", "", w.x, w.y, w.z, 105) == nil, "in five seconds")
		assert(s:act(7, "walls", "", w.x, w.y - 60, w.z, 160) == nil, "from halfway up")
		assert(s:act(7, "walls", "", w.x, w.y, w.z, 160) == "open" and saved["gull.walls"])

		s, saved = server(upTo(5))
		local L = Deep.at("lockdown", Deep.LEVER.u, Deep.LEVER.y + 3, Deep.LEVER.v)
		local C = Deep.corridor(7)
		local e = Deep.at("lockdown", 0, 3, C.finish + 6)
		local dials, text = {}, {}
		for i, v in C.gates do
			-- (On foot at 24 studs a second, the dial a step after they'd get there.)
			dials[i] = P.dial(v / 24 + 0.5)
			text[i] = tostring(dials[i])
		end
		local line = table.concat(text, "|")
		assert(P.dials(line), line)
		assert(s:act(7, "lockdown", "", e.x, e.y, e.z, 20) == nil, "without the lever")
		assert(s:act(7, "lever", "3|2|1|4", L.x, L.y, L.z, 0) == nil, "dials that go down")
		assert(s:act(7, "lever", "1|1.5|2|2.5", L.x, L.y, L.z, 0) == "go")
		assert(s:act(7, "lockdown", "", e.x, e.y, e.z, 3) == "wrong", "gates nobody could reach")
		assert(s:act(7, "lever", line, L.x, L.y, L.z, 0) == "go")
		assert(s:act(7, "lockdown", "", e.x, e.y, e.z, dials[4] - 2) == "wrong", "through a shut gate")
		assert(s:act(7, "lever", line, L.x, L.y, L.z, 0) == "go")
		assert(s:act(7, "lockdown", "", e.x, e.y, e.z, dials[4] + 2) == "open" and saved["gull.lockdown"])
	end)

	test("prison: every player's lockdown can be run on foot, with room to spare", function()
		local Deep = require("../src/shared/PrisonDeep")
		for _, id in ids do
			local C = Deep.corridor(id)
			assert(#C.gates == P.LOCK.gates and C.finish > C.gates[4])
			-- (Weaving is about a third longer than straight; a sprint is over 24 studs a second.)
			assert(C.gates[4] * 1.35 / 24 < P.LOCK.most, `{id}: the last gate's past the dials`)
			for i = 2, 4 do
				assert(C.gates[i] - C.gates[i - 1] >= P.LOCK_CELL * 3, `{id}: gates too near`)
			end
		end
	end)

	test("prison: what's between the camera and the player between the walls fades, not what they stand on", function()
		local Deep = require("../src/shared/PrisonDeep")
		local slab = { X = 9, Y = 1.5, Z = 6 }
		local function v(x, y, z)
			return { X = x, Y = y, Z = z }
		end
		assert(Deep.between(slab, v(0, 8, -4), v(0, -5, 0), 0.6), "a ceiling, seen from over it")
		assert(not Deep.between(slab, v(0, 12, -9), v(0, 5, 0), 0.6), "the ledge they're on")
		assert(not Deep.between(slab, v(0, 8, 14), v(20, 8, 0), 0.6), "off to the side")
	end)

	test("prison: nothing seen stands across the open main door", function()
		local R = require("../src/shared/PrisonRooms")
		local P = require("../src/shared/PrisonPlaces")
		for _, s in P.spots() do
			for _, p in s.make() do
				local u, v = s.x + p.u - G.X, s.z + p.v - G.Z
				if (p.t or 0) < 1 and (p.ry or 0) == 0 and v > 22 and v < 30 and p.y - p.h / 2 < G.TOP + 14 and p.y + p.h / 2 > G.TOP + 2 then
					assert(math.abs(u - R.DOOR_U) >= R.DOOR_W / 2 + p.w / 2 - 0.5, `{p.n} is in the doorway`)
				end
			end
		end
	end)

	test("prison: the car needs all six parts, and the drive every checkpoint at the wheel", function()
		local Deep = require("../src/shared/PrisonDeep")
		local Run = require("../src/shared/PrisonRun")
		local c = Deep.at("garage", Deep.CAR.u, Deep.CAR.y + 3, Deep.CAR.v)
		assert(server(upTo(5)):act(7, "car", "", c.x, c.y, c.z) == nil, "five parts")
		local s, saved = server(upTo(6))
		assert(s:act(7, "drive", "", c.x, c.y, c.z) == nil, "before it's built")
		-- (From behind every stand, and not from the corridor.)
		for _, q in Deep.STANDS do
			local p = Deep.at("garage", q[1] * 1.25, 3, q[2] + 9)
			assert((server(upTo(6))):act(7, "car", "", p.x, p.y, p.z) == "open", "heard from every stand")
		end
		local far = Deep.at("lockdown", 0, 3, 0)
		assert(s:act(7, "car", "", far.x, far.y, far.z) == nil, "not from the corridor")
		assert(s:act(7, "car", "", c.x, c.y, c.z) == "open" and saved["gull.car"])
		assert(s:act(7, "drive", "", c.x, c.y, c.z) == "go")
		local function at(k)
			local u, v = Run.at(Run.CHECKS[k])
			local x, z = G.fromIsland(u, v)
			return x, G.TOP + 2, z
		end
		s:begin(7, 0)
		local x, y, z = at(#Run.CHECKS)
		assert(s:drive(7, x, y, z, true, 30) == nil, "straight to the gate")
		for k = 2, #Run.CHECKS - 1 do
			x, y, z = at(k)
			assert(s:drive(7, x, y, z, true, 10 + k) == "check", `checkpoint {k}`)
		end
		x, y, z = at(#Run.CHECKS)
		assert(s:drive(7, x, y, z, true, 10) == nil, "in ten seconds")
		assert(s:drive(7, x, y, z, true, 60) == "out" and saved["gull.out"] and not s:racing(7))
		s:begin(7, 0)
		assert(s:drive(7, x, y, z, false, 20) == "left" and not s:racing(7), "on foot")
	end)

	test("prison: every piece of the island is drawn: it has a lod (client/Farmland)", function()
		for _, s in Places.spots() do
			for _, p in s.make() do
				assert(p.lod, `{s.kind}: {p.n} has no lod`)
			end
		end
	end)

	test("prison: every jump between the walls works from 3 studs of its ledge, at a walk", function()
		local Deep = require("../src/shared/PrisonDeep")
		local THICK = { beam = 0.7, brick = 1.4, pipe = 0.8 }
		for c, C in Deep.CLIMBS do
			local L = C.ledges
			-- (A walking jump, 16 studs a second and JumpPower 50, by someone 5.1 tall and 2 wide.)
			local function lands(k: number, back: number): boolean
				local a, b = L[k], L[k + 1]
				local way = if b[1] > a[1] then 1 else -1
				local u, y, up = a[1] + way * (a[3] / 2 - back), a[2], 50
				while y > a[2] - 1 do
					local nu, ny = u + way * 16 / 240, y + up / 240
					up -= 196.2 / 240
					for i, l in L do
						local x0, x1, y0, y1 = l[1] - l[3] / 2 - 1, l[1] + l[3] / 2 + 1, l[2] - THICK[l[4]], l[2]
						if nu > x0 and nu < x1 and ny + 5.1 > y0 and ny < y1 then
							if up > 0 and y + 5.1 <= y0 + 0.001 then
								up, ny = 0, y
							elseif i == k + 1 and y > y1 - 1 then
								return true
							elseif i == k then
								return false
							else
								nu = u
							end
						end
					end
					u, y = nu, ny
				end
				return false
			end
			for k = 1, #L - 1 do
				local run, best = 0, 0
				for back = -0.75, L[k][3], 0.25 do
					run = if lands(k, back) then run + 0.25 else 0
					best = math.max(best, run)
				end
				assert(best >= 3, `climb {c}, ledge {k}: only {best} studs to jump from`)
			end
		end
	end)

	test("prison: the Dark Drive's checkpoints are always dark, and every light leaves a way past", function()
		local Run = require("../src/shared/PrisonRun")
		for k, s in Run.CHECKS do
			local u, v = Run.at(s)
			for t = 0, 60, 0.1 do
				assert(not Run.lit(u, v, t), `checkpoint {k} is lit at {t}`)
			end
		end
		for i, B in Run.BEAMS do
			local u, v = Run.at(B.s)
			local dark, best = 0, 0
			for t = 0, B.every * 2, 0.05 do
				dark = if Run.lit(u, v, t) then 0 else dark + 0.05
				best = math.max(best, dark)
			end
			assert(best > 1.4, `light {i}: only {best} s of dark`)
		end
		-- Nothing solid stands in the way.
		for _, s in Places.spots() do
			for _, p in s.make() do
				if s.kind ~= "tideroad" and p.solid and p.y + p.h / 2 > G.TOP + 1.5 and p.y - p.h / 2 < G.TOP + 6 then
					local u, v = G.toIsland(s.x + p.u, s.z + p.v)
					local cy, sy = math.cos(p.ry or 0), math.sin(p.ry or 0)
					for a = -1, 1, 0.5 do
						for b = -1, 1, 0.5 do
							local x, z = p.w / 2 * a, p.d / 2 * b
							local d = Run.near(u + x * cy + z * sy, v - x * sy + z * cy)
							assert(d > 5, `{s.kind} {p.n}: {d} from the way`)
						end
					end
				end
			end
		end
	end)

	test("prison: the quest pays once, by what's done, in order or found already done", function()
		if not G.OPEN then
			return
		end
		local Quests = require("../src/shared/SideQuests")
		local SideQuests = require("../src/server/SideQuests")
		local q = Quests.byId.blackgull
		assert(q.prize.car == "contraband" and q.prize.aura == "searchlight" and q.prize.coins == 700000 and q.prize.gems == 7000 and q.title == P.TITLE)
		local base = Quests.reward(q, 30)
		assert(base.coins == 0 and base.bucks == 0, "the prize is all of it, to the coin")
		local paid = {}
		local sq = SideQuests.new(nil, function(_, quest)
			table.insert(paid, quest.id)
			return true
		end)
		local U = 51
		sq:load(U)
		local function poll()
			for _ = 1, 2 do
				sq:touch(U, G.X, G.Z, G.TOP, SideQuests.flags(sq.progress[U], false, false, false, false, sq.state[U]))
			end
		end
		poll()
		assert(not sq.progress[U].blackgull or sq.progress[U].blackgull == 1, "begun by itself")
		local keys = upTo(#P.STAGES)
		table.insert(keys, P.CAR_KEY)
		for i, k in keys do
			sq:mark(U, k, 1)
			poll()
			assert(sq.progress[U].blackgull == i + 1, `{k}: step {sq.progress[U].blackgull}`)
		end
		assert(#paid == 0, "paid before the gate")
		sq:mark(U, P.OUT_KEY, 1)
		poll()
		poll()
		assert(#paid == 1 and paid[1] == "blackgull" and sq.progress[U].blackgull == Quests.DONE, `paid {#paid} times`)
	end)

	test("prison: a rumour, a findable secret, its Warp spot by the gate, a page in the Explorer's Book", function()
		if not G.OPEN then
			return
		end
		local World = require("../src/shared/Places")
		local Book = require("../src/shared/ExplorerBook")
		local Prefs = require("../src/server/Prefs")
		local rumour, page = false, false
		for _, r in World.RUMOURS do
			rumour = rumour or r.id == "blackgull"
		end
		for _, p in Book.PAGES do
			page = page or p.id == "secret:blackgull"
		end
		assert(rumour and page and World.FINDABLE.blackgull and Prefs.FINDABLE.blackgull, "not in the book")
		assert(World.entered("blackgull", G.X, G.TOP + 3, G.Z), "not found on the island")
		assert(not World.entered("blackgull", Places.GATE.x, Places.GATE.y + 3, Places.GATE.z), "found from outside the gate")
		local Deep = require("../src/shared/PrisonDeep")
		for id in Deep.ROOMS do
			local w = Deep.at(id, 0, 3, 0)
			assert(World.underground(w.x, w.y, w.z), `{id} isn't under the world`)
			assert(World.entered("blackgull", w.x, w.y, w.z), `{id}: not the prison`)
		end
		local s = World.secretSpot("blackgull")
		assert(s and math.abs(s.y - G.sample(s.x, s.z).h) < 1.5, `the Warp spot isn't on the ground: {s and s.y}`)
		-- (Room for a car or a walker: nothing solid within 6 studs.)
		for _, sp in Places.spots() do
			for _, p in sp.make() do
				if p.solid and p.y + p.h / 2 > s.y + 1 and p.y - p.h / 2 < s.y + 6 then
					local dx, dz = s.x - sp.x - p.u, s.z - sp.z - p.v
					local c, q = math.cos(p.ry or 0), math.sin(p.ry or 0)
					local a, b = math.abs(dx * c - dz * q) - p.w / 2, math.abs(dx * q + dz * c) - p.d / 2
					assert(math.max(a, b) > 6, `the Warp spot's by {sp.kind} {p.n}`)
				end
			end
		end
	end)
end
