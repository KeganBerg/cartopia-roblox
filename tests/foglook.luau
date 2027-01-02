-- shared/FogLook: the light ground fog's amount through the day and the weather, and its patches.
return function(test)
	local FogLook = require("../src/shared/FogLook")
	local CALM = { wind = 0, rain = 0, snow = 0 }

	test("foglook: thickest at sunrise and sunset, thin at noon", function()
		for day = 1, 40 do
			for t = 0, 600, 37 do
				local noon = FogLook.amount(0, 0, CALM, 0, day, t)
				local night = FogLook.amount(1, 0, CALM, 0, day, t)
				local dusk = FogLook.amount(0.3, 1, CALM, 0, day, t)
				assert(noon > 0 and noon < 0.35, `noon {noon}`)
				assert(noon < night and night < dusk and dusk <= 1, `{noon} {night} {dusk}`)
				if FogLook.foggy(day) then
					assert(dusk > 0.55, `a foggy evening {dusk}`)
				else
					assert(dusk < 0.25, `a clear evening {dusk}`)
				end
			end
		end
	end)

	test("foglook: one day in four is foggy, not always the same one, never long without", function()
		local now = 1798858800000 // (20 * 60000) -- (the real clock's day numbers, January 2027)
		local n, gap, most, at = 0, 0, 0, {}
		for day = now, now + 3999 do
			if FogLook.foggy(day) then
				n, gap, at[day % 4] = n + 1, 0, true
			else
				gap += 1
				most = math.max(most, gap)
			end
		end
		assert(math.abs(n - 1000) <= 1, `{n}`)
		assert(most <= 6, `{most} clear in a row`)
		assert(at[0] and at[1] and at[2] and at[3])
	end)

	test("foglook: wind blows it away, and a fog spell always shows", function()
		local foggy = if FogLook.foggy(0) then 0 elseif FogLook.foggy(1) then 1 elseif FogLook.foggy(2) then 2 else 3
		local calm = FogLook.amount(0, 1, CALM, 0, foggy, 0)
		assert(FogLook.amount(0, 1, { wind = 1, rain = 0, snow = 0 }, 0, foggy, 0) < calm * 0.3)
		assert(FogLook.amount(0, 0, CALM, 0.9, 3, 0) >= 0.9)
	end)

	test("foglook: it lies in patches, more of them the more fog there is", function()
		local function share(k)
			local n = 0
			for x = 0, 6000, 60 do
				for z = 0, 6000, 60 do
					n += if FogLook.lies(x, z, 100, k) then 1 else 0
				end
			end
			return n / 101 ^ 2
		end
		local thin, thick = share(0.25), share(1)
		assert(thin > 0.1 and thin < 0.5, `thin {thin}`)
		assert(thick > 0.6 and thick < 0.97, `thick {thick}`)
	end)

	test("foglook: fog glows towards the light, evenly and never past 1", function()
		assert(FogLook.scatter(1) == 1 and FogLook.scatter(-1) == 0)
		local was = -1
		for c = -1, 1, 0.05 do
			local v = FogLook.scatter(c)
			assert(v >= was and v <= 1, `{c} {v}`)
			was = v
		end
		assert(FogLook.scatter(0) < 0.15, "plain from the side")
	end)

	test("foglook: thickness is soft, and agrees with where fog lies", function()
		for x = 0, 6000, 40 do
			local a, b = FogLook.thickness(x, 900, 50, 0.8), FogLook.thickness(x + 4, 900, 50, 0.8)
			assert(a >= 0 and a <= 1 and math.abs(a - b) < 0.12, `{x}: {a} {b}`)
			assert((a > 0.5) == FogLook.lies(x, 900, 50, 0.8) or math.abs(a - 0.5) < 0.01, `{x}`)
		end
	end)

	test("foglook: the lit fog under a lamp comes and goes without a step", function()
		assert(FogLook.lampLit(0) == 0 and FogLook.lampLit(0.6) == 1 and FogLook.lampLit(0.3) == 0.5)
		assert(FogLook.coneSeen(5, 0, 160) == 0, "none in your face")
		assert(FogLook.coneSeen(80, 0, 160) == 1)
		assert(FogLook.coneSeen(170, 0, 160) == 0)
		assert(FogLook.coneSeen(20, 90, 160) == 0, "none from overhead")
	end)

	test("foglook: a car stirs it more the faster it goes, never at a crawl", function()
		assert(FogLook.stir(0) == 0 and FogLook.stir(15) == 0 and FogLook.stir(-10) == 0)
		assert(FogLook.stir(40) > 0 and FogLook.stir(60) > FogLook.stir(40))
		assert(FogLook.stir(85) == 1 and FogLook.stir(400) == 1)
	end)
end
