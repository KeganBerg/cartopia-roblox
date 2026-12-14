-- shared/Landscape.fallen: when client/LandCatch stands a player back on the ground.
return function(test)
	local Landscape = require("../src/shared/Landscape")
	test("land catch: standing on the ground anywhere out in the land is never a fall", function()
		for k = 0, 199 do
			local a = k / 200 * 2 * math.pi
			local dx, dz = math.cos(a), math.sin(a)
			local m = math.max(math.abs(dx), math.abs(dz))
			for _, r in { Landscape.INNER + 10, 4000, Landscape.COUNTRY + 50, 5500, Landscape.REACH - 10 } do
				local x, z = dx / m * r, dz / m * r
				local h = Landscape.sample(x, z).h
				assert(not Landscape.fallen(x, h, z), `standing at {x},{z} counts as fallen`)
				if not Landscape.underBridge(x, z) then
					assert(Landscape.fallen(x, h - 20, z), `20 under the ground at {x},{z} isn't caught`)
				end
			end
		end
	end)
	test("land catch: on the world's base under the land by the ring road is a fall", function()
		-- (server/World's base, top -6, reaches 60 studs past the ring road's kerb under the land.)
		for k = 0, 99 do
			local a = k / 100 * 2 * math.pi
			local dx, dz = math.cos(a), math.sin(a)
			local m = math.max(math.abs(dx), math.abs(dz))
			for _, r in { Landscape.INNER + 2, Landscape.INNER + 30, Landscape.INNER + 60 } do
				local x, z = dx / m * r, dz / m * r
				assert(Landscape.fallen(x, -6, z), `on the base under the land at {x},{z} isn't caught`)
				local h = Landscape.sample(x, z).h
				assert(not Landscape.fallen(x, h - 1, z), `just on the verge at {x},{z} counts as fallen`)
			end
		end
	end)
	test("land catch: far-off venues and the plots' ground are left alone", function()
		assert(not Landscape.fallen(-30000, -50, 0), "drag strip")
		assert(not Landscape.fallen(-60000, -5, 0), "kart world")
		assert(not Landscape.fallen(0, 0, 0), "hub")
		assert(Landscape.fallen(100, -60, 100), "under the hub")
	end)
end
