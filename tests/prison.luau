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
		local s = P.fromState({ ["gull.gate"] = 1, ["gull.yard"] = 1, ["gull.cell"] = 1, ["gull.stash3"] = 1, ["gull.stash15"] = 1 })
		assert(s.gate and s.done == 1 and s.found == 2 and not s.out)
		local t = P.decode(P.encode(s))
		assert(t.gate and t.done == 1 and t.found == 2 and t.stashes[3] and t.stashes[15] and not t.car)
		assert(P.decode(nil).done == 0)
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
end
