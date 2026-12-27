--!nocheck
-- Fathom, the town on the sea floor (shared/Fathom, FathomKit, FathomTown, FathomPlaces).
local Fathom = require("../src/shared/Fathom") :: any
local Town = require("../src/shared/FathomTown") :: any
local Places = require("../src/shared/FathomPlaces") :: any

return function(test)
	test("fathom: a tank lasts a minute, half that on boost, and fills in a stream", function()
		local function last(boost)
			local air, t = Fathom.TANK, 0
			while air > 0 do
				air = Fathom.breathe(air, 0.1, false, false, boost)
				t += 0.1
			end
			return t
		end
		assert(math.abs(last(false) - 60) < 0.2)
		assert(math.abs(last(true) - 30) < 0.2)
		assert(Fathom.breathe(5, 0.1, true, false, true) == Fathom.TANK, "a dry place fills it at once")
		local air = 0
		for _ = 1, 21 do
			air = Fathom.breathe(air, 0.1, false, true, true)
		end
		assert(air == Fathom.TANK, "two seconds in a stream")
		assert(Fathom.level(21) == "blue" and Fathom.level(20) == "amber" and Fathom.level(10) == "red")
	end)
	test("fathom: from anywhere on a road there's air within a third of a tank", function()
		for _, r in Fathom.ROADS do
			for k = 0, 20 do
				local a, b = r.a0 + (r.a1 - r.a0) * k / 20, r.b0 + (r.b1 - r.b0) * k / 20
				local best = math.huge
				for _, v in Fathom.VENTS do
					best = math.min(best, math.abs(a - v.a) + math.abs(b - v.b))
				end
				assert(best / Fathom.SPEED < 6.5 or Fathom.dry(a, 3, b), `{r.id} {a},{b}: {best}`)
			end
		end
	end)
	test("fathom: the tunnel and the dome are dry, the town isn't", function()
		assert(Fathom.dry(-1000, 65, 0) and Fathom.dry(-700, 10, 0) and Fathom.dry(-580, 3, 30))
		assert(not Fathom.dry(-500, 3, 0) and not Fathom.dry(0, 3, 0))
	end)
	test("fathom: the way down is smooth and no steeper than a car can hold", function()
		local W, last = Fathom.WAY, nil
		for a = W.from, W.foot + 30, 5 do
			local y = Fathom.wayY(a)
			if last then
				assert(y <= last + 1e-9 and last - y < 5 * 0.42, `at {a}: {last - y}`)
			end
			last = y
		end
		assert(math.abs(last) < 0.01)
	end)
	test("fathom: what's been done goes on the player and comes back", function()
		local s = { ["fathom.seen"] = 1, ["fathom.token"] = 1, ["fathom.gear.trench"] = 1 }
		local got = Fathom.decode(Fathom.encode(Fathom.fromState(s)))
		assert(got.seen and got.token and not got.paid and not got.won and got.gears.trench and not got.gears.glass)
		assert(Fathom.gears(got) == 1)
		assert(Fathom.gears(Fathom.decode(nil)) == 0)
	end)
	test("fathom: the token comes by the third catch, and only once they've seen the machine", function()
		local new, seen = Fathom.decode(""), Fathom.decode("s")
		assert(not Fathom.hooked(new, 9, 0) and not Fathom.hooked(Fathom.decode("st"), 9, 0))
		assert(Fathom.hooked(seen, 0, 0.1) and not Fathom.hooked(seen, 0, 0.9) and Fathom.hooked(seen, 2, 0.99))
	end)
	test("fathom: every piece is well formed, and the town's not too heavy", function()
		local total, near = 0, 0
		for _, s in Town.spots() do
			assert(Fathom.near(s.x, s.z, 40), s.kind)
			local d = math.sqrt(s.a ^ 2 + (s.b + 200) ^ 2)
			for _, p in s.make() do
				for _, k in { "u", "y", "v", "w", "h", "d" } do
					local n = p[k]
					assert(type(n) == "number" and n == n and math.abs(n) < 2000, `{s.kind} {p.n} {k} {n}`)
				end
				assert(p.w > 0 and p.h > 0 and p.d > 0, `{s.kind} {p.n}`)
				assert(string.match(p.c, "^#%x%x%x%x%x%x$"), `{s.kind} {p.n} {p.c}`)
				assert(p.lod == "near" or p.lod == "both" or p.lod == "mid" or p.lod == "fine", `{s.kind} {p.n}`)
				assert(p.m ~= "Glass", `{s.kind} {p.n}: glass hides whatever's see-through behind it`)
				total += 1
				if d < (s.close or 170) and p.lod ~= "mid" and (p.lod ~= "fine" or d < 110) then
					near += 1
				end
			end
		end
		print(`       {#Town.spots()} spots, {total} pieces, {near} round the middle of Lantern Street`)
		assert(near < 16000, near)
	end)
	test("fathom: nothing stands in a road", function()
		for _, s in Town.spots() do
			if s.kind == "reef" or s.kind == "kelp" then
				assert(Fathom.offRoad(s.a, s.b) > 14, `{s.kind} {s.a},{s.b}`)
			end
		end
		assert(#Town.LOTS == 14)
		assert(Places.CABINS == 10)
	end)
	local Gate = require("../src/shared/FathomGate") :: any
	local Server = require("../src/server/Fathom") :: any
	local Life = require("../src/shared/FathomLife") :: any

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
	test("fathom: the toll machine, the token by the third catch, then the way in and out", function()
		local sq = quests()
		local s = Server.new({ sideQuests = sq, random = function()
			return 0.99
		end })
		local mx, mz = Gate.toWorld(Gate.MACHINE.u, Gate.MACHINE.v - 4)
		local ix, iz = Gate.toWorld(0, Gate.THROUGH + 2)
		assert(not s:caught(7, "seaport"), "nothing before they've seen the machine")
		assert(s:act(7, "toll", mx + 60, mz, false) == nil, "too far off")
		assert(s:act(7, "toll", mx, mz, false) == "need")
		assert(s:act(7, "in", ix, iz, true) == "no", "still shut")
		assert(not s:caught(7, "snapper") and not s:caught(7, "seaport"))
		assert(not s:caught(7, "seaport"), "nor the second")
		assert(s:caught(7, "seaport"), "the third at the Seaport")
		assert(not s:caught(7, "seaport"), "one's enough")
		assert(s:act(7, "toll", mx, mz, false) == "paid")
		assert(s:act(7, "toll", mx, mz, false) == "open")
		assert(s:act(7, "in", ix, iz, false) == "car")
		assert(s:act(7, "in", ix, iz, true) == "ok" and s.inside[7])
		local tx, tz = Fathom.toWorld(Fathom.WAY.start, 0)
		local fx, fz = Fathom.toWorld(0, 0)
		assert(s:act(7, "out", fx, fz, true) == "no", "only up the tunnel")
		assert(not s:gone(7, ix, iz, 0) and not s:gone(7, tx, tz, 3), "on the way there")
		assert(s:act(7, "out", tx, tz, true) == "ok" and not s.inside[7])
		assert(s:act(7, "in", ix, iz, true) == "ok", "and down again, no second toll")
		assert(not s:gone(7, 0, 0, 10) and s:gone(7, 0, 0, 15), "warped away")
		assert(Fathom.decode(Fathom.encode(s:state(7))).paid)
	end)
	test("fathom: nothing of it stands in the harbour while it's shut, and the mouth keeps clear of the yard", function()
		assert(Fathom.OPEN or #Gate.spots() == 0)
		local x, z = Gate.toWorld(3, 8)
		local u, v = Gate.toGate(x, z)
		assert(math.abs(u - 3) < 1e-6 and math.abs(v - 8) < 1e-6)
		local Harbour = require("../src/shared/Harbour") :: any
		local yard = {}
		Harbour.build(yard, function() end, false)
		for _, p in Gate.pieces() do
			-- (Everything's square to the yard: across is the block's -v, along its +u.)
			local turned = p.ry and math.abs(math.sin(p.ry)) > 0.7
			local du, dv = (if turned then p.w else p.d) / 2, (if turned then p.d else p.w) / 2
			local pu, pv = Gate.U + p.v, Gate.V - p.u
			for _, q in yard do
				if q.solid and q.y - q.h / 2 < 12 and q.y + q.h / 2 > 1.6 and p.solid then
					local qt = q.ry and math.abs(math.sin(q.ry)) > 0.7
					local qu, qv = (if qt then q.d else q.w) / 2, (if qt then q.w else q.d) / 2
					local yo = math.abs(q.y - Harbour.G - p.y) < (q.h + p.h) / 2 - 0.05
					assert(not (yo and math.abs(q.u - pu) < du + qu - 0.05 and math.abs(q.v - pv) < dv + qv - 0.05), `{p.n} in {q.n} at {q.u},{q.v}`)
				end
			end
		end
	end)
	test("fathom: there's an unseen floor all the way from the tunnel's dark end to the Sea Gate", function()
		local list = Fathom.bounds()
		local function top(a, b)
			local best = -math.huge
			for _, p in list do
				if p.h <= 5 and math.abs(b - p.b) <= p.d / 2 then
					local c = math.cos(p.tilt)
					if math.abs(a - p.a) <= p.w / 2 * c then
						best = math.max(best, p.y + p.h / 2 / c - (a - p.a) * math.tan(p.tilt))
					end
				end
			end
			return best
		end
		for a = Fathom.WAY.from + 1, Fathom.GATE.a, 3 do
			local want = if a < Fathom.WAY.foot then Fathom.wayY(a) else 0
			local y = top(a, 0)
			assert(y <= want + 0.25 and y > want - 1, `at {a}: {y}, the road's at {want}`)
		end
	end)
	test("fathom: whatever swims there keeps to the water: over the roads, under the light, out of the dome", function()
		local D = Fathom.DOME
		local function check(name, p)
			assert(p.y > 5 and p.y < Fathom.ROOF - 40, `{name} at {p.y}`)
			local d = math.sqrt((p.a - D.a) ^ 2 + (p.b - D.b) ^ 2 + p.y ^ 2)
			assert(d > D.r + 1, `{name} in the dome`)
			if p.a > Fathom.WAY.glass and p.a < Fathom.WAY.foot then
				assert(math.sqrt(p.b ^ 2 + (p.y - Fathom.wayY(p.a)) ^ 2) > Fathom.TUBE + 1, `{name} in the way down`)
			end
			if p.a > Fathom.CRACK.a0 and p.a < Fathom.CRACK.a1 then
				assert(math.sqrt(p.b ^ 2 + p.y ^ 2) > Fathom.TUBE, `{name} in the bridge`)
			end
		end
		for t = 0, 200, 2 do
			for k, s in Life.SHOALS do
				check(`shoal {k}`, Life.fishAt(k, 1 + t % s.n, t))
			end
			for k in Life.JELLIES do
				check(`jelly {k}`, (Life.jellyAt(k, t)))
			end
			for k = 1, Life.RAYS do
				check(`ray {k}`, (Life.rayAt(k, t)))
			end
			check("turtle", (Life.turtleAt(t)))
		end
	end)
	test("fathom: Odessa says something for every number of gears", function()
		for n = 0, 4 do
			local s = Fathom.fromState({})
			for i = 1, n do
				s.gears[Fathom.GEARS[i]] = true
			end
			for said = 1, 6 do
				local w = Fathom.odessa(s, said)
				assert(#w > 20 and #w < 190, w)
			end
		end
	end)
	test("fathom: no rock stands in the way down", function()
		for _, sp in Town.spots() do
			if sp.kind == "rim" or sp.kind == "cliff" or sp.kind == "rock" or sp.kind == "reef" then
				for _, p in sp.make() do
					if p.lod ~= "mid" then
						-- (As a ball round it, or its own box when it's square to the road.)
						local turned = math.max(math.abs(p.ry or 0), math.abs(p.rx or 0), math.abs(p.rz or 0)) > 0.12
						local r = if turned then math.sqrt(p.w ^ 2 + p.h ^ 2 + p.d ^ 2) / 2 * 0.8 else 0
						local hw, hh, hd = if turned then r else p.w / 2, if turned then r else p.h / 2, if turned then r else p.d / 2
						local a0, y0, b0 = sp.a + p.u, sp.y - Fathom.Y - 0.6 + p.y, sp.b + p.v
						for a = -1035, -640, 5 do
							local y = Fathom.wayY(a) + 7
							assert(not (math.abs(a - a0) < hw and math.abs(y - y0) < hh + 5 and math.abs(b0) < hd + 9), `{sp.kind} {p.n} at {a0},{y0},{b0}`)
						end
					end
				end
			end
		end
	end)
end
