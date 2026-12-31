--!nocheck
local W = require("../src/shared/WetLook")

return function(test)
	test("wet roads: dry ones throw nothing, rain and slush both do", function()
		local dry = W.road({ wet = 0, cover = 0, rain = 0, snow = 0 })
		assert(dry.wet == 0 and dry.drops == 0)
		local rain = W.road({ wet = 1, cover = 0, rain = 1, snow = 0 })
		assert(rain.wet == 1 and rain.slush == 0 and rain.drops == 1 and rain.snow == 0)
		local slush = W.road({ wet = 0, cover = 1, rain = 0, snow = 1 })
		assert(slush.wet > 0.7 and slush.slush == 1 and slush.drops > 0.2 and slush.drops < rain.drops and slush.snow == 1)
		assert(W.road({}).wet == 0, "a weather with nothing in it is dry")
	end)

	test("wet roads: more spray the faster you go, none at a crawl", function()
		assert(W.spray(0) == 0 and W.spray(20) == 0)
		assert(W.spray(60) > 0.2 and W.spray(-60) == W.spray(60))
		assert(W.spray(100) > W.spray(60) and W.spray(400) == 1)
	end)

	test("puddles: the same ones every time, in their own square, some of the squares", function()
		local n = 0
		for i = -30, 29 do
			for j = -30, 29 do
				local p = W.puddle(i, j)
				if p then
					n += 1
					local q = W.puddle(i, j)
					assert(q.x == p.x and q.long == p.long)
					assert(p.x > i * W.CELL and p.x < (i + 1) * W.CELL and p.z > j * W.CELL and p.z < (j + 1) * W.CELL)
					assert(W.inside(p, p.x, p.z) and not W.inside(p, p.x + p.long, p.z))
					assert(W.filled(p, 0) == 0 and W.filled(p, 1) == 1)
				end
			end
		end
		assert(math.abs(n / 3600 - W.SHARE) < 0.05, `{n} of 3600`)
	end)

	test("puddles: a long one is longest along its own turn", function()
		local p = { x = 0, z = 0, long = 20, wide = 4, turn = math.pi / 2, kind = 1, from = 0 }
		-- (CFrame.Angles(0, 90 degrees, 0) points its x along -z.)
		assert(W.inside(p, 0, -6) and W.inside(p, 0, 6) and not W.inside(p, 6, 0))
	end)

	test("rain on glass: strips run up the windshield and down the rear window, off the glass", function()
		local pane = { 3, 2.5, 3, 2, 5, 0, 0.1, 0.1, 2, 3, 1.8, 1.7, 5, -0.1, 0.1, 0.1, -0.1 }
		local front = W.lanes(pane, "front", 1, 0.05)
		assert(#front == 3)
		for _, l in front do
			assert(l.to[2] > l.from[2] and l.w0 > l.w1, "up, narrower at the roof")
			-- The curve's middle stands off the straight line by about the bow.
			local my = (l.from[2] + 3 * l.c0[2] + 3 * l.c1[2] + l.to[2]) / 8
			assert(math.abs(my - (l.from[2] + l.to[2]) / 2 - 0.1) < 1e-6)
		end
		assert(front[1].from[1] == -front[3].from[1] and front[1].across[3] == -front[3].across[3])
		assert(front[2].from[3] > 2 and front[2].from[2] > 3, "ahead of the glass and over it")
		local back = { 3, 2.5, 3, -4, 5, -2, 0, 0, 2, 3, -4, 1.7, 5, -2, 0, 0, 0 }
		for _, l in W.lanes(back, "back", 0.8, 0.05) do
			assert(l.to[2] < l.from[2] and l.w1 > l.w0)
			assert(l.from[3] < -2 * 0.8, "behind the glass")
			assert(math.abs(l.w1 - 3 * 2 / 3 * 0.8) < 1e-9)
		end
	end)
end
