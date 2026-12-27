--!nocheck
-- Tests for the cliff lab's rules (shared/CliffLab) and what the server lets through (server/CliffLab).

local Lab = require("../src/shared/CliffLab")
local Hall = require("../src/shared/CliffHall")
local Rooms = require("../src/shared/LabRooms")
local Landscape = require("../src/shared/Landscape")
local Server = require("../src/server/CliffLab")
local Quests = require("../src/shared/SideQuests")

local NOW_MS = 1.8e12
local function lab(state)
	local sq = { loaded = { [7] = true }, state = { [7] = state or {} } }
	function sq:mark(uid, key, value)
		local st = self.state[uid]
		if (st[key] or -math.huge) >= value then
			return false
		end
		assert(string.match(key, "^[%w_]+%.[%w_]+$"), key)
		st[key] = value
		return true
	end
	return Server.new({ sideQuests = sq, nowMs = function() return NOW_MS end }), sq
end
local function spot(id, c)
	return Rooms.at(id, c.u, c.y + 3, c.v)
end

return function(test)
	test("cliff lab: every player's five clocks are on the five minutes, 25 apart or more, and spread over the chambers", function()
		local seen, faces = {}, 0
		for uid = 1, 400 do
			local t = Lab.times(uid * 977)
			local order = Lab.wheelOrder(uid * 977)
			assert(#order == 5)
			local was = -100
			for _, id in order do
				assert(t[id] % 5 == 0 and t[id] >= 5 and t[id] <= 355, `{t[id]}`)
				assert(t[id] - was >= 25, "too close together to tell")
				was = t[id]
			end
			local key = table.concat(order, " ")
			if not seen[key] then
				seen[key] = true
				faces += 1
			end
		end
		assert(faces > 90, `{faces} orders of 120`)
		assert(table.concat(Lab.wheelOrder(5), " ") == table.concat(Lab.wheelOrder(5), " "))
	end)

	test("cliff lab: the signal changes every night and has both kinds of flash", function()
		for n = 1, 300 do
			local p = Lab.pattern(n)
			assert(#p == Lab.FLASHES and string.find(p, "S") and string.find(p, "L"))
			assert(p ~= Lab.pattern(n + 1), "same two nights running")
		end
	end)

	test("cliff lab: the truck keeps to the road and the track, signals, and drives in", function()
		local p = "SLSSL"
		local LOOP = Landscape.ROADS[Landscape.FARM_ROAD]
		local flashes, was, wasOn = 0, nil, false
		for t = 0, Lab.EVERY, 0.1 do
			local way, d, on, open = Lab.truck(t, p, false)
			if on and not wasOn then
				flashes += 1
			end
			wasOn = on
			if way then
				local x, y, z = Lab.along(way, d)
				if was then
					assert((x - was[1]) ^ 2 + (z - was[3]) ^ 2 < 8 * 8 and math.abs(y - was[2]) < 2, `jumped at {t}`)
				end
				was = { x, y, z }
				if d > Lab.STOP + 14 and d < Lab.STOP + 60 then
					assert(open > 0.95, "through a shut rock")
				end
				if math.abs(x - Landscape.LAB.x) < 60 and z > Landscape.LAB.z0 + 30 and z < Landscape.LAB.face then
					local off, top = Landscape.labTrack(x, z)
					assert(off < 3 and math.abs(y - top) < 0.6, `off the track at {z}`)
				elseif t < Lab.AT_TURN then
					local best = math.huge
					for i, q in LOOP do
						local r = LOOP[i % #LOOP + 1]
						local ex, ez = r[1] - q[1], r[2] - q[2]
						local k = math.clamp(((x - q[1]) * ex + (z - q[2]) * ez) / math.max(ex * ex + ez * ez, 1), 0, 1)
						best = math.min(best, math.sqrt((q[1] + ex * k - x) ^ 2 + (q[2] + ez * k - z) ^ 2))
					end
					assert(best < 12, `off the road at {x} {z}: {best}`)
				end
			else
				assert(t > Lab.AT_STOP or t == 0)
			end
		end
		assert(flashes == 5 and Lab.truck(Lab.EVERY - 1, p, false) == nil, "gone before the next run")
		assert(Lab.truck(Lab.AT_TURN + 3, p, true) == Lab.PAST, "spooked, it drives on")
	end)

	test("cliff lab: what's done goes to the player's attribute and back", function()
		local s = Lab.fromState({ ["lab.door"] = 1, ["lab.core_flip"] = 1, ["lab.best_flip"] = -29500, ["lab.gold_flip"] = 1 })
		local b = Lab.decode(Lab.encode(s))
		assert(b.door and not b.wheel and b.cores.flip and b.gold.flip and b.best.flip == 29500 and Lab.count(b) == 1 and not b.cores.phase)
		assert(Lab.count(Lab.decode(nil)) == 0 and not Lab.decode("junk").door)
	end)

	test("cliff lab: the rock opens to tonight's signal, at the spot, in a car", function()
		local s, sq = lab()
		local P = Lab.SPOT
		local right = Lab.pattern(Quests.nightId(NOW_MS))
		assert(s:act(7, "enter", "flip", P.x, P.y + 3, P.z, 0, true) == nil, "nothing before the door")
		assert(s:act(7, "signal", right, P.x, P.y + 3, P.z, 0, false) == "far")
		assert(s:act(7, "signal", right, P.x + 80, P.y + 3, P.z, 0, true) == "far")
		assert(s:act(7, "signal", if right == "SSSSL" then "LSSSS" else "SSSSL", P.x, P.y + 3, P.z, 0, true) == "wrong")
		assert(s:act(7, "signal", right, P.x, P.y + 3, P.z, 0, true) == "open" and sq.state[7]["lab.door"] == 1)
	end)

	test("cliff lab: a core needs its checkpoints, its place and a time somebody could drive", function()
		local s, sq = lab({ ["lab.door"] = 1 })
		local gx, gy, gz = Lab.gateOut("magnet")
		assert(s:act(7, "enter", "magnet", gx, gy + 3, gz, 0, true) == "in")
		local x, y, z = spot("magnet", Rooms.STARTS.magnet)
		assert(s:act(7, "go", "magnet", x, y, z, 10, true) == "go")
		local cx, cy, cz = spot("magnet", Rooms.CORES.magnet)
		assert(s:act(7, "core", "25000", cx, cy, cz, 35, true) == "far", "no checkpoints")
		for _, c in Rooms.CHECKS.magnet do
			s:watch(7, spot("magnet", { u = c.u + 10, y = c.y, v = c.v }))
		end
		assert(s:act(7, "core", "3000", cx, cy, cz, 13, true) == "far", "too quick")
		local r, more = s:act(7, "core", "25100", cx, cy, cz, 35.2, true)
		assert(r == "core" and more.ms == 25100 and more.first and more.gold and more.newGold)
		assert(sq.state[7]["lab.best_magnet"] == -25100)
		assert(s:act(7, "core", "25100", cx, cy, cz, 35.2, true) == nil, "once")
		-- A clock of their own that doesn't agree isn't believed.
		s:act(7, "enter", "feather", gx, gy + 3, gz, 100, true)
		x, y, z = spot("feather", Rooms.STARTS.feather)
		s:act(7, "go", "feather", x, y, z, 100, true)
		cx, cy, cz = spot("feather", Rooms.CORES.feather)
		r, more = s:act(7, "core", "5100", cx, cy, cz, 112, true)
		assert(r == "core" and more.ms == 12000 and not more.gold)
	end)

	test("cliff lab: gold pays once each, all five pay the big one, and an unpaid one waits", function()
		local st = { ["lab.door"] = 1 }
		for _, id in Lab.ORDER do
			st[Lab.bestKey(id)] = -Lab.GOLD[id] * 1000
		end
		local s, sq = lab(st)
		assert(s:golds(7, function() return false end, function() end) == nil and not sq.state[7]["lab.allgold"])
		local coins, gems, title = 0, 0, nil
		local function pay(c, g)
			coins += c
			gems += g
			return true
		end
		local got = s:golds(7, pay, function(t) title = t end)
		assert(got.all and coins == 5 * 10000 + 75000 and gems == 750 and title == "Gravity Breaker")
		assert(s:golds(7, pay, function() end) == nil and coins == 125000)
	end)

	test("cliff lab: the wheel takes the cores earliest clock first; a wrong order waits a minute", function()
		local st = { ["lab.door"] = 1 }
		for _, id in Lab.ORDER do
			st[Lab.coreKey(id)] = 1
		end
		local s, sq = lab(st)
		local D = Lab.DESK
		local order = Lab.wheelOrder(7)
		for i = 5, 1, -1 do
			assert(s:act(7, "set", order[i], D.x, D.y, D.z, 0, false) == (if i == 1 then "wrong" else "set"))
		end
		assert(s:act(7, "set", order[1], D.x, D.y, D.z, 30, false) == "wait")
		for i = 1, 5 do
			assert(s:act(7, "set", order[i], D.x, D.y, D.z, 61, false) == (if i == 5 then "open" else "set"))
		end
		assert(sq.state[7]["lab.wheel"] == 1)
	end)

	test("cliff lab: the last run counts only when it's driven, in time, to the sixth car, and out", function()
		local s, sq = lab({ ["lab.door"] = 1, ["lab.wheel"] = 1 })
		local D, U = Lab.DESK, Lab.UPSIDE
		assert(s:act(7, "run", "", D.x, D.y, D.z, 0, false) == "car")
		assert(s:act(7, "run", "", D.x, D.y, D.z, 0, true) == "go")
		assert(s:act(7, "up", "", U.x, U.y, U.z, 5, true) == "far", "straight to the end")
		for v = 0, 1040, 100 do
			s:watch(7, Rooms.at("run", 0, 40, v))
		end
		assert(s:over(7, 60) == nil)
		assert(s:act(7, "up", "", U.x, U.y, U.z, 60, true) == "up" and sq.state[7]["lab.up"] == 1)
		assert(s:act(7, "take", "", Lab.DOWN.x, Lab.DOWN.y + 3, Lab.DOWN.z, 61, false) == "take")
		assert(not s:drivenOut(7, Lab.DOWN.x, Lab.DOWN.y, Lab.DOWN.z, true))
		assert(not s:drivenOut(7, Lab.OUTSIDE.x, Lab.OUTSIDE.y + 3, Lab.OUTSIDE.z, false), "on foot")
		assert(s:drivenOut(7, Lab.OUTSIDE.x, Lab.OUTSIDE.y + 3, Lab.OUTSIDE.z, true) and sq.state[7]["lab.out"] == 1)
		local late = lab({ ["lab.door"] = 1, ["lab.wheel"] = 1 })
		late:act(7, "run", "", D.x, D.y, D.z, 0, true)
		assert(late:over(7, 100) == "late" and late:over(7, 101) == nil)
	end)

	test("cliff lab: the hall is inside its own bounds, its gates lead in, and nothing solid blocks the ways through", function()
		for _, id in Lab.ORDER do
			local x, y, z = Lab.gateOut(id)
			assert(Lab.where(x, y + 3, z) == "hall" and Lab.gateAt(x, y + 3, z) == nil)
			assert(Lab.gateAt(x - 20, y + 3, z) == id)
		end
		assert(Lab.where(Lab.SPOT.x, Lab.SPOT.y + 3, Lab.SPOT.z) == nil)
		local solid = {}
		for _, p in Hall.all() do
			if p.solid then
				table.insert(solid, p)
			end
		end
		-- (A car-sized box moved along each way: down the tunnel, up the hall, and to each gate.)
		local function clear(u, v, name)
			for _, p in solid do
				local long = math.sqrt(p.w ^ 2 + p.h ^ 2 + p.d ^ 2) / 2
				local hu = if (p.rz or 0) == 0 and (p.ry or 0) == 0 and (p.rx or 0) == 0 then p.w / 2 else math.min(long, p.w / 2 + 3)
				local hv = if (p.rx or 0) == 0 and (p.ry or 0) == 0 then p.d / 2 else math.min(long, p.d / 2 + 3)
				if math.abs(p.u - u) < hu + 4 and math.abs(p.v - v) < hv + 4 and p.y + p.h / 2 > 1.2 and p.y - p.h / 2 < 6 then
					error(`{name}: {p.n} in the way at {u} {v}`)
				end
			end
		end
		for v = 4, 240, 6 do
			clear(0, v, "the way in")
		end
		for i, v in Hall.GATE_V do
			for u = -20, -62, -6 do
				clear(u, v, Hall.GATES[i].id)
			end
		end
	end)

	test("the rock's put back just as the server made it", function()
		local R = Lab.ROCK
		local mats, full, sum = {}, {}, 0
		for x = 1, R.nx do
			mats[x], full[x] = {}, {}
			for y = 1, R.ny do
				mats[x][y], full[x][y] = {}, {}
				for z = 1, R.nz do
					mats[x][y][z], full[x][y][z] = 1280 + (x + y) % 5 * 16, (x * y * z) % 11 / 10
					sum += full[x][y][z]
				end
			end
		end
		local m, f, s = Lab.unpackRock(Lab.packRock(mats, full))
		assert(math.abs(s - sum) < 0.5, `{s}, not {sum}`)
		for x = 1, R.nx do
			for y = 1, R.ny do
				for z = 1, R.nz do
					assert(m[x][y][z] == mats[x][y][z] and math.abs(f[x][y][z] - full[x][y][z]) < 0.003)
				end
			end
		end
		assert(Lab.unpackRock(nil) == nil and Lab.unpackRock("1:2,3") == nil, "half a rock taken")
		assert(R.x % 4 == 0 and R.y % 4 == 0 and R.z % 4 == 0, "off the voxel grid")
	end)
end
