--!nocheck
-- Tests for the Meridian Museum and its secret, the Midnight Museum (shared/Museum, shared/
-- CityQuests.torn, shared/SideQuests "museum", server/Museum's plates): the museum stands on its own
-- block, the heist wing's rooms join up in order, every start and end has floor under it and
-- nothing solid in it, the gallery's pale boards make a way through, the Spinning Floor's stones
-- are in jumping reach, the plates take the pieces' order, and the chain plays through on the
-- server's rules (the guard and the door only after dark, the vault only once the plates are done).

local Quests = require("../src/shared/SideQuests")
local Museum = require("../src/shared/Museum")
local CityQuests = require("../src/shared/CityQuests")
local Metro = require("../src/shared/Metro")
local Places = require("../src/shared/Places")
local Server = require("../src/server/SideQuests")

local q = Quests.byId.museum
local P = Museum.P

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
	}
end

-- The solid pieces (axis-aligned in the block, ignoring small turns), as boxes.
local solids = {}
for _, p in Museum.pieces() do
	if p.solid then
		local w, d = p.w, p.d
		local h = p.h
		if p.s == "Cylinder" and p.rz then
			-- (An upright cylinder: its length is its height, its width across.)
			h, w, d = p.w, p.h, p.d
		end
		table.insert(solids, { a0 = p.u - w / 2, a1 = p.u + w / 2, y0 = p.y - h / 2, y1 = p.y + h / 2, l0 = p.v - d / 2, l1 = p.v + d / 2, n = p.n, tag = p.tag })
	end
end
local function floorAt(a, l)
	local top = -math.huge
	for _, b in solids do
		if a >= b.a0 and a <= b.a1 and l >= b.l0 and l <= b.l1 and b.y1 <= P + 0.3 then
			top = math.max(top, b.y1)
		end
	end
	return top
end
local function blocked(a, y, l)
	for _, b in solids do
		if a > b.a0 and a < b.a1 and l > b.l0 and l < b.l1 and y > b.y0 and y < b.y1 then
			return b.n
		end
	end
	return nil
end

return function(test)
	test("museum: its own landmark block in the old town, the building inside the lots", function()
		assert(Metro.LANDMARKS[Museum.KEY] == "museum", "not a landmark block")
		local U, V = Metro.U_LINES, Metro.V_LINES
		assert((U[Museum.I] + U[Museum.I + 1]) / 2 == Museum.BU and (V[Museum.J] + V[Museum.J + 1]) / 2 == Museum.BV, "the block's middle")
		assert(Museum.KEY == `{U[Museum.I]},{Museum.J}`, "the key")
		assert(math.max(-Museum.A0, Museum.A1) < Museum.LOT and math.max(-Museum.L0, Museum.L1) < Museum.LOT, "walls out of the lots")
		local n = 0
		for _, p in Museum.pieces() do
			n += 1
			assert(math.abs(p.u) <= Museum.LOT + 0.01 and math.abs(p.v) <= Museum.LOT + 0.01, `{p.n} off the block`)
		end
		-- (1,240 since paintings, bust faces and the hall ropes show on phones too: 2026-12-21.)
		-- (1,285 since the back wall and the front wings have their pilasters and windows: 2026-12-26.)
		-- (1,950 since the halls have their wall panels, sculptures, exhibits and real pictures: 2026-12-26.)
		assert(n < 1950, `{n} pieces`)
		-- (World and block frames agree.)
		local x, z = Museum.toWorld(12, -34)
		local a, l = Museum.toBlock(x, z)
		assert(math.abs(a - 12) < 1e-6 and math.abs(l + 34) < 1e-6, "toBlock")
		local u, v = Metro.toCity(x, z)
		assert(math.abs(u - (Museum.BU + 12)) < 1e-6 and math.abs(v - (Museum.BV - 34)) < 1e-6, "the city's frame")
	end)

	test("museum: thirteen steps, the guard and the door after dark, the vault after the plates", function()
		assert(#q.steps == 13 and q.secret, `{#q.steps} steps`)
		assert(q.steps[7].needs == "Night" and q.steps[8].needs == "Night", "the night's steps")
		assert(q.steps[12].needs == Museum.PLATES_KEY, "the plates")
		assert(string.match(Museum.PLATES_KEY, "^[%w_]+%.[%w_]+$"), "state key won't save")
		for k, s in q.steps do
			if k ~= 7 and k ~= 8 and k ~= 12 then
				assert(s.needs == nil, `step {k} needs {s.needs}`)
			end
		end
		-- The heist rooms' ends, inside the wing; the rest in the city.
		for k = 9, 13 do
			local s = q.steps[k]
			assert(Museum.inWing(s.x, s.y, s.z), `step {k} isn't in the wing`)
		end
		for k = 1, 8 do
			assert(not Museum.inWing(q.steps[k].x, q.steps[k].y, q.steps[k].z), `step {k} is in the wing`)
		end
		assert(q.title == "Master Thief", "title")
	end)

	test("museum: the five torn pieces round the city, each a symbol and its number in the plates' order", function()
		local t = CityQuests.torn()
		assert(#t == 5, "five pieces")
		local seen = {}
		for k, p in ipairs(t) do
			assert(Metro.inside(p.stop.x, p.stop.z), `piece {k} isn't in Meridian`)
			assert(not Museum.onBlock(p.stop.x, p.stop.z), `piece {k} is at the museum`)
			assert(Museum.ORDER[p.number] and Museum.SYMBOLS[Museum.ORDER[p.number]] == p.symbol, `piece {k}'s number`)
			assert(not seen[p.number], "a number twice")
			seen[p.number] = true
			local s = q.steps[k + 1]
			assert(s.x == p.stop.x and s.z == p.stop.z, `step {k + 1} isn't at piece {k}`)
			assert(string.find(q.steps[k + 1].text, string.upper(p.symbol), 1, true) and string.find(q.steps[k + 1].text, tostring(p.number), 1, true), `step {k + 1} doesn't show the piece's back`)
			for j = 1, k - 1 do
				local o = t[j]
				assert((p.stop.x - o.stop.x) ^ 2 + (p.stop.z - o.stop.z) ^ 2 > 600 ^ 2, `pieces {j} and {k} are close`)
			end
		end
		-- (The plates' step says the order in full.)
		local names = {}
		for _, i in Museum.ORDER do
			table.insert(names, Museum.SYMBOLS[i])
		end
		assert(string.find(q.steps[11].text, table.concat(names, ", "), 1, true), "the plates' hint")
		-- Each piece's shop isn't another city quest's stop.
		local others = {}
		for _, o in Quests.LIST do
			if o.id ~= "museum" then
				for _, s in o.steps do
					table.insert(others, s)
				end
			end
		end
		for k, p in ipairs(t) do
			for _, s in others do
				assert((p.stop.x - s.x) ^ 2 + (p.stop.z - s.z) ^ 2 > 12 ^ 2, `piece {k} is on another quest's stop`)
			end
		end
	end)

	test("museum: the riddle's door is the west lion's, the others never open", function()
		local d = Museum.DOORS.west
		assert(d.a == Museum.A0, "west door on the west wall")
		local sp = Museum.spots()
		local a, l = Museum.toBlock(sp.door.x, sp.door.z)
		assert(a < Museum.A0 and math.abs(l - d.l) < 1, "the door's spot isn't outside it")
		assert(string.find(q.steps[7].text, "lion", 1, true), "the riddle")
		-- (Its spot's clear of the walls, on the plaza.)
		assert(not blocked(a, P + 2, l) and math.abs(floorAt(a, l) - P) < 0.31, "the door's spot isn't clear on the podium")
		-- The guard's spot, at the steps' foot, on the plaza.
		local ga, gl = Museum.toBlock(sp.guard.x, sp.guard.z)
		assert(gl > 100 and not blocked(ga, Museum.PLAZA + 2, gl), "Old Mo's spot")
		-- The frame's spot, in the Grand Hall.
		local fa, fl = Museum.toBlock(sp.frame.x, sp.frame.z)
		assert(Museum.inside(sp.frame.x, sp.frame.z) and fl > Museum.WING and not blocked(fa, P + 2, fl), "the frame's spot")
	end)

	test("museum: every room's start and end on the floor and clear, in order through the doorways", function()
		for k, r in Museum.ROOMS do
			for _, pt in { r.start, r.finish } do
				assert(pt[1] > r.a0 and pt[1] < r.a1 and pt[2] > r.l0 and pt[2] < r.l1, `room {k}: a point outside it`)
				assert(math.abs(floorAt(pt[1], pt[2]) - P) < 0.31, `room {k}: no floor at {pt[1]},{pt[2]} ({floorAt(pt[1], pt[2])})`)
				-- (The vault's end is the turning stand itself: step up onto it.)
				local foot = if k == 5 and pt == r.finish then P + 1.8 else P + 0.5
				for y = foot, P + 5, 1.5 do
					local b = blocked(pt[1], y, pt[2])
					assert(not b, `room {k}: {b} at {pt[1]},{pt[2]}`)
				end
			end
			-- (The rooms don't overlap.)
			for j = 1, k - 1 do
				local o = Museum.ROOMS[j]
				assert(r.a1 <= o.a0 or r.a0 >= o.a1 or r.l1 <= o.l0 or r.l0 >= o.l1, `rooms {j} and {k} overlap`)
			end
		end
		-- Each doorway between rooms: open (no solid in it), with floor on both sides.
		for k, w in Museum.WAYS do
			local mid = (w.from + w.to) / 2
			for _, side in { -2.5, 2.5 } do
				local a = w.at + side
				if not w.vault then
					assert(math.abs(floorAt(a, mid) - P) < 0.31, `way {k}: no floor`)
				end
			end
			local b = blocked(w.at, P + 3, mid)
			if w.vault then
				assert(b == "VaultDoor", "the vault's door isn't shut")
			else
				assert(not b, `way {k}: {b} in it`)
			end
		end
		-- The way in: the west door from outside to the Laser Hall's start.
		local d = Museum.DOORS.west
		assert(blocked(d.a + d.side * 0.4, P + 3, d.l) == "SideDoor", "the west door isn't there")
		assert(math.abs(floorAt(d.a + 3, d.l) - P) < 0.31, "no floor inside the door")
	end)

	test("museum: the gallery's pale boards make a way through, the creaky ones don't", function()
		local r = Museum.ROOMS[2]
		local si, sj = Museum.boardAt(r.start[1], r.start[2])
		local fi, fj = Museum.boardAt(r.finish[1], r.finish[2])
		assert(si and fi, "start or end off the boards")
		assert(not Museum.CREAKY[sj][si] and not Museum.CREAKY[fj][fi], "start or end on a creaky board")
		-- The doorways' boards: in at column 1, out at column 6.
		assert(si == 1 and fi == 6, "start and end columns")
		local seen, queue = { [`{si},{sj}`] = true }, { { si, sj } }
		while #queue > 0 do
			local c = table.remove(queue, 1)
			for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				local i, j = c[1] + d[1], c[2] + d[2]
				if i >= 1 and i <= 6 and j >= 1 and j <= 4 and not Museum.CREAKY[j][i] and not seen[`{i},{j}`] then
					seen[`{i},{j}`] = true
					table.insert(queue, { i, j })
				end
			end
		end
		assert(seen[`{fi},{fj}`], "no pale way through")
		-- (Not straight across: the way has to wind.)
		assert(Museum.CREAKY[1][2] and Museum.CREAKY[1][6], "a straight way along the north wall")
		-- The guard's chair sits by the south wall, off the boards' way.
		local gi, gj = Museum.boardAt(Museum.GUARD.a, Museum.GUARD.l + 1)
		assert(gi == nil or gj == 4, "the guard is on the way through")
	end)

	test("museum: the Spinning Floor's stones are each in a jump of the last, over the drop", function()
		local r = Museum.ROOMS[3]
		local walk, jump = 16, 0.65 -- (studs a second; seconds in the air on a real jump)
		local reach = walk * jump - 1.5
		local prev = { a = r.a0 + 6, l = -52, r = 0 } -- (the near ledge's edge)
		local list = table.clone(Museum.STONES)
		table.insert(list, { a = r.a1 - 6, l = -52, r = 0 })
		for k, s in list do
			local gap = math.sqrt((s.a - prev.a) ^ 2 + (s.l - prev.l) ^ 2) - s.r - prev.r
			assert(gap < reach, `stone {k}: a gap of {gap}`)
			assert(gap > 0.4, `stone {k}: no gap`)
			prev = s
		end
		for k, s in Museum.STONES do
			assert(math.abs(floorAt(s.a, s.l) - P) < 0.31, `stone {k}'s top`)
			assert(s.a - s.r > r.a0 and s.a + s.r < r.a1 and s.l - s.r > r.l0 and s.l + s.r < r.l1, `stone {k} off the floor`)
		end
		-- No floor between them: the drop.
		assert(floorAt(7, -56) < P - 4, "floor in the drop")
		-- The arms turn inside their stones.
		for k, arm in Museum.ARMS do
			assert(arm.len < Museum.STONES[arm.stone].r, `arm {k} reaches off its stone`)
		end
	end)

	test("museum: the plates take the pieces' order, a wrong one puts them out", function()
		local seen = {}
		for _, i in Museum.ORDER do
			assert(Museum.PLATES[i] and not seen[i], "the order isn't the five plates")
			seen[i] = true
		end
		assert(#Museum.ORDER == #Museum.PLATES and #Museum.PLATES == 5, "five plates")
		local n = 0
		for k = 1, 5 do
			assert(Museum.decide(n, Museum.ORDER[k]) == "lit", `plate {k} in order`)
			n += 1
			assert(Museum.decide(n, Museum.ORDER[k]) == nil, "a lit one again")
		end
		assert(Museum.decide(0, Museum.ORDER[2]) == "wrong", "out of order")
		assert(Museum.decide(2, Museum.ORDER[5]) == "wrong", "skipping")
		-- Each plate in the plates hall, apart, off its way in and the vault's door.
		local r = Museum.ROOMS[4]
		for k, p in Museum.PLATES do
			assert(p.a - Museum.PLATE_R > r.a0 and p.a + Museum.PLATE_R < r.a1 and p.l - Museum.PLATE_R > r.l0 and p.l + Museum.PLATE_R < r.l1, `plate {k} off the hall`)
			assert(Museum.plateAt(p.a, p.l) == k, `plate {k}`)
			assert((p.a - r.start[1]) ^ 2 + (p.l - r.start[2]) ^ 2 > 8 ^ 2 and (p.a - r.finish[1]) ^ 2 + (p.l - r.finish[2]) ^ 2 > 6 ^ 2, `plate {k} on the way`)
			for j = 1, k - 1 do
				local o = Museum.PLATES[j]
				assert((p.a - o.a) ^ 2 + (p.l - o.l) ^ 2 > (Museum.PLATE_R * 2 + 3) ^ 2, `plates {j} and {k} touch`)
			end
		end
	end)

	test("museum: the Laser Hall's beams cross it, the sweeping ones stay in it", function()
		local r = Museum.ROOMS[1]
		for k = 1, #Museum.SWEEPS do
			for t = 0, 20, 0.37 do
				local a = Museum.sweepA(k, t)
				assert(a > r.a0 and a < r.a1, `sweep {k} out of the hall`)
			end
		end
		for _, b in Museum.LOW_BEAMS do
			assert(b.y < 2.5, "a low beam too high to jump")
			assert(b.l > r.l0 + 4 and b.l < r.l1 - 4, "a beam at the hall's end")
		end
	end)

	test("museum: the Warp menu's way back, found once in the wing", function()
		local spot = Places.secretSpot("museum")
		assert(spot and Museum.onBlock(spot.x, spot.z) and not Museum.inside(spot.x, spot.z), "no warp spot on the plaza")
		local s = q.steps[9]
		assert(Places.entered("museum", s.x, s.y + 2, s.z), "not found in the Laser Hall")
		local g = Museum.spots().frame
		assert(not Places.entered("museum", g.x, g.y + 2, g.z), "found in the public halls")
		local found = false
		for _, r in Places.RUMOURS do
			found = found or r.id == "museum"
		end
		assert(found, "no rumour")
	end)

	test("museum: played through on the server's rules", function()
		local store = memoryStore()
		local sq = Server.new(store, function()
			return true
		end)
		sq:load(1)
		local p = sq.progress[1]
		local night = { on = false, id = 99, mid = false }
		local function go(k)
			local s = q.steps[k]
			return sq:touch(1, s.x, s.z, s.y + 3, Server.flags(sq.progress[1], false, false, false, false, sq.state[1], night))
		end
		for k = 1, 6 do
			go(k)
		end
		assert(p.museum == 7, `the pieces: on {p.museum}`)
		-- By day, no Old Mo.
		go(7)
		assert(p.museum == 7, "Old Mo by day")
		night.on, night.id = true, 100
		go(7)
		go(8)
		go(9)
		go(10)
		go(11)
		assert(p.museum == 12, `the rooms: on {p.museum}`)
		-- The plates' end: only once they're pressed.
		go(12)
		assert(p.museum == 12, "past the plates without them")
		assert(sq:mark(1, Museum.PLATES_KEY, 1), "the plates' mark")
		go(12)
		go(13)
		assert(p.museum == Quests.DONE, `finished on {p.museum}`)
	end)
end
