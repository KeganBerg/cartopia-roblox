--!nocheck
-- Tests for the way round a car (shared/RoundCar): the Night Parade's little cars never touch it, and
-- drive round it smoothly.

local RoundCar = require("../src/shared/RoundCar")

local CARS = { { 3, 5 }, { 5.4, 11 }, { 6.4, 13.6 }, { 7, 20 }, { 9, 9 } } -- half widths and lengths
local TOY = 1.4 -- a little car's half width at its biggest

return function(test)
	test("round car: stays clear of the car all the way round, at an even speed", function()
		for _, c in CARS do
			local w, l = c[1], c[2]
			local x, z = w + RoundCar.GAP, l + RoundCar.GAP
			local steps = 720
			local lx, lz, fx, fz
			local shortest, longest = math.huge, 0
			for i = 0, steps do
				local px, pz = RoundCar.at(x, z, i / steps)
				local out = math.sqrt(math.max(0, math.abs(px) - w) ^ 2 + math.max(0, math.abs(pz) - l) ^ 2)
				assert(out > TOY, `{w} x {l}: {out} from the car at {i / steps}`)
				assert(math.abs(px) <= x + 1e-6 and math.abs(pz) <= z + 1e-6, "never past its own edge")
				if lx then
					local step = math.sqrt((px - lx) ^ 2 + (pz - lz) ^ 2)
					shortest, longest = math.min(shortest, step), math.max(longest, step)
				end
				lx, lz, fx, fz = px, pz, fx or px, fz or pz
			end
			assert(longest < shortest * 1.15, `{w} x {l}: steps from {shortest} to {longest}`)
			assert(math.abs(lx - fx) < 1e-6 and math.abs(lz - fz) < 1e-6, "ends where it began")
		end
	end)

	test("round car: goes round the same way as the ring it comes from", function()
		local ax, az = RoundCar.at(8, 16, 0)
		local bx, bz = RoundCar.at(8, 16, 0.25)
		assert(math.abs(ax - 8) < 1e-6 and math.abs(az) < 1e-6)
		assert(math.abs(bx) < 1e-6 and math.abs(bz - 16) < 1e-6)
	end)
end
