--!nocheck
-- Tests for the Velora Motor Museum by day (shared/MotorMuseum, shared/MotorHalls): it has its block to
-- itself, its sixteen exhibits are all different and move about every day, every door and the drive round
-- it are clear, visitors and seats are where somebody could stand and sit, and you can get there.

local M = require("../src/shared/MotorMuseum")
local Halls = require("../src/shared/MotorHalls")
local Shapes = require("../src/shared/MotorShapes")
local Metro = require("../src/shared/Metro")
local Places = require("../src/shared/Places")
local Quests = require("../src/shared/SideQuests")

local DAY = 20815

-- The solid pieces as boxes in the block (a turned one by the box round it).
local function boxes(pieces)
	local out = {}
	for _, p in pieces do
		if p.solid then
			local w, h, d = p.w, p.h, p.d
			if p.s == "Cylinder" and p.rz then
				h, w = p.w, p.h
			end
			local c, s = math.abs(math.cos(p.ry or 0)), math.abs(math.sin(p.ry or 0))
			table.insert(out, { n = p.n, round = p.s == "Cylinder" and w / 2 or nil, a = p.u, y = p.y, l = p.v, w = (w * c + d * s) / 2, h = h / 2, d = (w * s + d * c) / 2 })
		end
	end
	return out
end
-- What a body r across, from `low` to `high`, touches at (a, l).
local function touching(list, a, l, r, low, high)
	for _, b in list do
		if low < b.y + b.h and high > b.y - b.h then
			if b.round then
				if (a - b.a) ^ 2 + (l - b.l) ^ 2 < (b.round + r) ^ 2 then
					return b.n
				end
			elseif math.abs(a - b.a) < b.w + r and math.abs(l - b.l) < b.d + r then
				return b.n
			end
		end
	end
	return nil
end
local function floorAt(list, a, l)
	local top = -math.huge
	for _, b in list do
		local on = if b.round then (a - b.a) ^ 2 + (l - b.l) ^ 2 <= b.round ^ 2 else math.abs(a - b.a) <= b.w and math.abs(l - b.l) <= b.d
		if on and b.y + b.h < 4 then
			top = math.max(top, b.y + b.h)
		end
	end
	return top
end

return function(test)
	local all = table.clone(Halls.building())
	for _, p in Halls.exhibits(DAY) do
		table.insert(all, p)
	end
	local solids = boxes(all)

	test("motor museum: a block of its own, with nothing else built on it", function()
		assert(Metro.LANDMARKS[M.KEY] == "motormuseum")
		assert(M.KEY == `{Metro.U_LINES[M.I]},{M.J}`, "its key is its block's")
		assert(#(Metro.blockAt(M.I, M.J).lots or {}) == 0, "no lots")
		for _, t in Metro.towers(false) do
			assert(not M.onBlock(t[1], t[3]), "a tower on it")
		end
		for _, p in all do
			assert(math.abs(p.u) <= M.LOT and math.abs(p.v) <= M.LOT, `{p.n} off the block`)
			assert(p.tier == "far" or p.tier == "near" or p.tier == "inside" or p.tier == "fine", `{p.n}'s tier`)
		end
		assert(#all < 2600, `{#all} pieces`)
	end)

	test("motor museum: the block's frame goes there and back", function()
		local x, z = M.toWorld(31, -47)
		local a, l = M.toBlock(x, z)
		assert(math.abs(a - 31) < 1e-6 and math.abs(l + 47) < 1e-6)
		assert(M.inside(x, z) and M.onBlock(x, z))
		x, z = M.toWorld(0, 120)
		assert(not M.inside(x, z) and M.inside(x, z, 20), "just outside the doors")
		assert(M.worldY(1) == M.STREET_Y + 1)
	end)

	test("motor museum: sixteen exhibits, one for every mix of the four clues", function()
		local seen = {}
		for i, e in M.EXHIBITS do
			local key = `{e.roof}{e.cylinders}{e.year < 1950}{e.white}`
			assert(not seen[key], `{e.name} is another {seen[key]}`)
			seen[key] = e.name
			assert(Shapes[`car{i}`], `{e.name}'s model`)
			assert((e.seat ~= nil) == not e.roof, `{e.name}: you sit in the open ones`)
		end
		assert(#M.EXHIBITS == 16 and #M.SLOTS == 16)
	end)

	test("motor museum: a new arrangement every day, everyone in it once", function()
		local first = table.concat(M.arrangement(DAY), ",")
		local changed = 0
		for day = DAY, DAY + 20 do
			local list, seen = M.arrangement(day), {}
			for _, car in list do
				assert(not seen[car] and M.EXHIBITS[car], "each exhibit once")
				seen[car] = true
			end
			changed += if table.concat(list, ",") ~= first then 1 else 0
		end
		assert(changed == 20, "and never the same as that first day's")
		assert(first == table.concat(M.arrangement(DAY), ","), "the same for everyone that day")
		assert(M.today(DAY * 86400 + 5) == DAY)
	end)

	test("motor museum: the doors and the drive round it are clear for a car", function()
		local function clear(a, l, r)
			local hit = touching(solids, a, l, r, M.P + 0.6, M.P + 7)
			assert(not hit, `{hit} in the way at {a}, {l}`)
			local floor = floorAt(solids, a, l)
			assert(floor >= M.PLAZA and floor <= M.F + 0.01, `no floor at {a}, {l}: {floor}`)
		end
		for l = 126, 84, -3 do
			clear(0, l, 5)
		end
		-- (Round the ring in the inside lane: past Pip's stand, the desk, the benches and the pumps.)
		for a = -120, 120, 4 do
			clear(a, -111, 4.5)
			clear(a, 97, 4.5)
		end
		for l = -90, 70, 4 do
			clear(131, l, 4.5)
			clear(if math.abs(l - Halls.PIP.l) < 26 then -120.5 else -131, l, if math.abs(l - Halls.PIP.l) < 26 then 3.4 else 4.5)
		end
	end)

	test("motor museum: you can walk into every hall", function()
		for _, w in Halls.WAYS do
			local mid = (w.from + w.to) / 2
			for off = -7, 7 do
				local a, l = if w.along == "a" then mid else w.at + off, if w.along == "a" then w.at + off else mid
				local hit = touching(solids, a, l, 1.5, M.F + 0.5, M.F + 6)
				assert(not hit, `{w.name}: {hit} in the doorway`)
			end
		end
		assert(M.hallAt(0, 8) == "rotunda" and M.hallAt(-80, 0) == "lights" and M.hallAt(80, 0) == "crash")
		assert(M.hallAt(0, -70) == "engine" and M.hallAt(130, 0) == "ring" and M.hallAt(0, 95) == "ring" and M.hallAt(0, 130) == nil)
	end)

	test("motor museum: visitors stand on the floor with nothing in them, benches to sit on", function()
		local n, sat = 0, 0
		for _, room in M.visitors() do
			for _, s in room.spots do
				local a, l = room.a + s.a, room.l + s.b
				if s.seat then
					sat += 1
					local hit = touching(solids, a, l, 0.3, s.seat - 0.3, s.seat - 0.1)
					assert(hit == "BenchSeat", `a seat on {hit}`)
				else
					n += 1
					local hit = touching(solids, a, l, 0.8, s.y + 0.4, s.y + 5)
					assert(not hit, `a visitor in {hit} at {a}, {l}`)
					assert(math.abs(floorAt(solids, a, l) - s.y) < 0.02, `a visitor off the floor at {a}, {l}`)
				end
			end
		end
		assert(n >= 32 and sat == 10)
		local hit = touching(solids, M.MARGE.a, M.MARGE.l, 0.8, M.P + M.MARGE.y + 0.1, M.P + 5)
		assert(not hit, `Marge in {hit}`)
	end)

	test("motor museum: a seat in each open car, over what's solid of it", function()
		local seats = 0
		for _, p in Halls.exhibits(DAY) do
			if p.sit then
				seats += 1
				assert(p.sit[2] > 4 and p.sit[2] < 7 and p.sit[1] == -1.45)
			end
		end
		assert(seats == 8)
	end)

	test("motor museum: Big Six's rods reach from his crank to his pistons all the way round", function()
		local B = Halls.BIG_SIX
		for i = 1, 6 do
			for k = 0, 11 do
				local py, pz, top = Halls.stroke(i, k * math.pi / 6)
				assert(math.abs(math.sqrt((top - py) ^ 2 + pz ^ 2) - B.rod) < 1e-6)
				assert(top > B.crank + B.throw, "the piston stays over the crank")
			end
		end
	end)

	test("motor museum: on the Warp menu, its forecourt and street spots outside it", function()
		assert(Places.inside("motormuseum", M.toWorld(0, 0)))
		local at = Places.spot("motormuseum")
		local a, l = M.toBlock(at.x, at.z)
		assert(math.abs(a - 70) < 1e-6 and l > M.LOT + 10, "in the street")
		local f = M.front()
		assert(f.y == M.worldY(M.PLAZA) and not M.inside(f.x, f.z))
		assert(math.abs(math.sin(f.yaw) - (M.toWorld(0, 0) - f.x) / 150) < 0.01, "facing the doors")
		assert(Quests.LOOKS[M.CAST.marge.look], "Marge's look")
		for _, line in M.SAY do
			assert(#line <= 84, `too long: {line}`)
		end
	end)
end
