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
end
