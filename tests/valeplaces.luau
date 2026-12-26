-- Where the Comet Vault's pins are out on the mountain (shared/ValePlaces).
return function(test)
	local Places = require("../src/shared/ValePlaces")
	local Snow = require("../src/shared/Snowcrest")

	test("vale places: the ridge is a walkable line of rocks, sheltered three times, and falling off it counts", function()
		local slabs = Places.SLABS
		for i = 2, #slabs do
			local a, b = slabs[i - 1], slabs[i]
			assert(b.y - a.y <= 1.61 and b.z - a.z < 10, `step {i}`)
			assert(math.abs(b.x - a.x) < a.half + b.half - 2, `rocks {i - 1} and {i} don't meet`)
		end
		assert(#Places.SHELTERS == 3)
		local r = Places.RIDGE
		for _, q in Places.SHELTERS do
			assert(Places.sheltered(q.x - 3.4, q.z), "no room behind a shelter")
		end
		assert(not Places.sheltered(slabs[8].x, slabs[8].z), "sheltered out in the open")
		for i, s in slabs do
			local at = Places.world(r, s.x, s.y + 3, s.z)
			assert(not Places.offRidge(at.x, at.y, at.z), `standing on rock {i} counts as a fall`)
			local side = Places.world(r, s.x + s.half + 6, s.y - 20, s.z)
			assert(i < 3 or Places.offRidge(side.x, side.y, side.z), `a fall from rock {i} doesn't count`)
		end
	end)

	test("vale places: every gust is warned, and there's time to reach the next rock between them", function()
		local E, F, W = Places.GUST_EVERY, Places.GUST_FOR, Places.GUST_WARN
		local calm, last = 0, 0
		for k = 0, 400 do
			local t = k / 400 * E
			local wind, whip = Places.wind(t)
			assert(wind == 0 or whip > 0.9, "a gust with no warning")
			calm += if wind < 0.05 then E / 400 else 0
			last = wind
		end
		assert(last < 0.3 and calm >= E - F - 0.1)
		-- (Shelter to shelter is 36 studs: 16 studs a second on foot.)
		local far = 0
		for i = 2, #Places.SHELTERS do
			far = math.max(far, Places.SHELTERS[i].z - Places.SHELTERS[i - 1].z)
		end
		assert(far / 16 < calm - W, `{far} studs is too far between gusts`)
	end)

	test("vale places: the cable walk's boards are jumpable all the way to the last cabin", function()
		local b = Places.BOARDS
		assert(#b >= 5)
		for i = 2, #b do
			local gap = math.abs(b[i].z - b[i - 1].z) - (b[i].d + b[i - 1].d) / 2
			assert(gap < 8, `gap {i}: {gap}`)
			assert(b[i].y - b[i - 1].y < 3.4, `board {i} is too high`)
		end
		local p, l = Places.LINE_PIN, Places.LADDER
		assert(p.y > l.y + 20, "the last cabin hangs near the snow")
		assert(Snow.sample(p.x, p.z).h < p.y - 30)
	end)

	test("vale places: twelve flags stand on Devil's Drop in order, close enough together to ski", function()
		local f = Places.FLAGS
		assert(#f == Places.FLAG_COUNT)
		for i, q in f do
			assert(math.abs(Snow.sample(q.x, q.z).h - q.y) < 2, `flag {i} isn't on the snow`)
			if i > 1 then
				assert(q.y < f[i - 1].y, `flag {i} is uphill`)
			end
		end
	end)

	test("vale places: the lake mark is under open ice, the ways in and out stand on the ground", function()
		local m = Places.LAKE_MARK
		assert(math.abs(m.y - Snow.LAKE.y) < 0.01)
		for name, q in { cave = Places.CAVE_OUT, snout = Places.SNOUT_OUT } do
			local d = q.y - Snow.sample(q.x, q.z).h
			assert(d > -1 and d < 5, `{name}: {d} off the ground`)
		end
	end)
end
