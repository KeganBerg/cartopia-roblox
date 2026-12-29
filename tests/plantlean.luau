-- shared/PlantLean: plants lean off whoever comes through them and stand up again.
return function(test)
	local Lean = require("../src/shared/PlantLean")
	local Nature = require("../src/shared/Nature")
	local walker = { x = 0, y = 0, z = 0, fx = 0, fz = 1 }
	local car = { x = 0, y = 0, z = 0, fx = 0, fz = 1, long = 9, wide = 4 }

	test("plants: they lean away from a walker, more the nearer, and not out of reach", function()
		local a = Lean.push(1, 0, 0, walker)
		local b = Lean.push(1.9, 0, 0, walker)
		assert(a > b and b > 0, `{a} {b}`)
		assert(Lean.push(-1, 0, 0, walker) < 0)
		assert(Lean.push(3, 0, 0, walker) == 0)
		assert(Lean.push(1, 0, 0, { x = 0, y = 6, z = 0, fx = 0, fz = 1 }) == 0, "jumped over")
		-- (A shrub 5 studs across, its middle out of arm's reach: its leaves aren't.)
		assert(Lean.push(3, 0, 0, walker, 2) > 0.7 * Lean.WALK, "a shrub stands still beside someone")
	end)

	test("plants: they lie down under a car, out to its sides, whichever way it faces", function()
		for i = 0, 11 do
			local a = i / 12 * math.pi * 2
			car.fx, car.fz = math.sin(a), math.cos(a)
			for _, side in { -3, 3 } do
				local rx, rz = -car.fz * side, car.fx * side
				local x, z = Lean.push(rx, 0, rz, car)
				assert(x * rx + z * rz > 0, "leans in under the car")
				assert(math.abs(math.sqrt(x * x + z * z) - Lean.DRIVE) < 1e-6)
			end
			local x, z = Lean.push(-car.fz * 6, 0, car.fx * 6, car)
			assert(x == 0 and z == 0, "leans beside the car")
		end
	end)

	test("plants: let go, they spring back up and come to rest, at any frame rate", function()
		for _, fps in { 15, 30, 60, 144 } do
			local at, speed, least = 1.2, 0, 0
			for _ = 1, fps * 2 do
				at, speed = Lean.spring(at, speed, 0, false, 1 / fps)
				least = math.min(least, at)
				assert(math.abs(at) <= 1.2)
			end
			assert(math.abs(at) < 0.003 and least < -0.05 and least > -0.6, `{fps}: {at} {least}`)
			at, speed = 0, 0
			for _ = 1, math.ceil(fps * 0.35) do
				at, speed = Lean.spring(at, speed, 1, true, 1 / fps)
			end
			assert(at > 0.8 and at < 1.05, `{fps}: pushed to {at}`)
		end
	end)

	test("plants: the breeze only ever tips them a little", function()
		for t = 0, 200 do
			local x, z = Lean.breeze(t * 7, t * 3, t * 0.37, 3.2, t / 200)
			assert(math.sqrt(x * x + z * z) < 0.3)
		end
	end)

	test("plants: all of a plant's pieces share its foot; rocks and drifts have none", function()
		local out = {}
		Nature.shrub(out, "Bush", 3, 4, 5, 5, 9, true, "near")
		assert(#out == 4)
		for _, p in out do
			assert(p.sway == out[1].sway and p.sway.x == 3 and p.sway.y == 4 and p.sway.z == 5)
		end
		local still = {}
		Nature.rock(still, 3, 4, 5, 6, 9, { n = "Rock", stone = "#888888" })
		Nature.drift(still, "Drift", 3, 4, 5, 8, 1, 0, 9)
		for _, p in still do
			assert(p.sway == nil)
		end
	end)
end
