--!nocheck
-- Tests for shared/Roadworks: some of Meridian's parking bays are closed for street works, never
-- with a car in them, never offered to a player's car (Metro.emptyBay), and each has its barriers,
-- its digger and two workers in hi-vis.

local Metro = require("../src/shared/Metro")
local Roadworks = require("../src/shared/Roadworks")

return function(test)
	test("roadworks: a few bays are closed, empty of cars, and the city never parks anyone there", function()
		local closed = 0
		for _, b in Metro.blocks() do
			local n = 0
			for _, bay in Metro.bays(b) do
				if bay.works then
					n += 1
					for _, car in bay.cars do
						assert(not car, "a car parked in roadworks")
					end
					-- The nearest empty space to the middle of the works is never in it.
					local side = bay.side
					local r = Metro.BAY_CAR
					local mid = (bay.a + bay.b) / 2
					local u = b.u + (if side <= 2 then mid elseif side == 3 then -r else r)
					local v = b.v + (if side >= 3 then mid elseif side == 1 then -r else r)
					local eu, ev = Metro.emptyBay(u, v)
					if eu then
						assert((eu - u) ^ 2 + (ev - v) ^ 2 > (Metro.BAY_SPACE * 1.2) ^ 2, "a player's car sent into roadworks")
					end
				end
			end
			assert(n <= 1, `a block with {n} roadworks`)
			closed += n
		end
		assert(closed >= 10, `only {closed} roadworks in Meridian`)
	end)

	test("roadworks: barriers, a digger, a sign and two workers, all inside the bay", function()
		for _, winter in { false, true } do
			local out = {}
			Roadworks.bay(out, 0, 0, 0, 56, 0, winter, 3)
			local names, workers = {}, 0
			for _, p in out do
				names[p.n] = true
				if p.who then
					workers += 1
					assert(p.dress == "work", "a worker not in hi-vis")
				else
					-- (turn 0: the bay runs along u, the road is out at -v.)
					assert(math.abs(p.u) <= 28 and math.abs(p.v) <= Roadworks.DEPTH / 2 + 0.05, `{p.n} outside the bay at {p.u}, {p.v}`)
				end
			end
			assert(workers == 2, `{workers} workers`)
			for _, n in { "Barrier", "BarrierLamp", "DiggerCab", "DiggerBucket", "TrenchPit", "SignText", "ConeBody" } do
				assert(names[n], `no {n}`)
			end
		end
	end)
end
