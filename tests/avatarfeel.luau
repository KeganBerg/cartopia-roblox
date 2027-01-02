--!nocheck
-- Tests for shared/AvatarFeel: the weight in a player's own moves (client/AvatarMotion). What it does to
-- the body is checked by tools/emulate/avatarmotion.luau, which has CFrames.

local Feel = require("../src/shared/AvatarFeel")

local function vec(x, y, z)
	return { X = x, Y = y, Z = z }
end

-- `t` seconds at `fps`; `way` gives the velocity at a time.
local function run(s, t, way, fps, on, each)
	for f = 1, math.floor(t * fps + 0.5) do
		Feel.step(s, way(f / fps), 1 / fps, on ~= false)
		if each then
			each(s)
		end
	end
	return s
end

local function turning(a, speed)
	return vec(-math.sin(a) * speed, 0, -math.cos(a) * speed)
end

return function(test)
	test("avatar feel: standing and a straight walk add nothing to speak of", function()
		local s = run(Feel.new(), 2, function() return vec(0, 0, 0) end, 60)
		assert(Feel.still(s), "standing")
		run(s, 3, function() return vec(0, 0, -16) end, 60)
		assert(Feel.still(s), "walking straight on")
	end)

	test("avatar feel: leans into the turn, the right way, and never far", function()
		for _, way in { 1, -1 } do
			local s = run(Feel.new(), 2, function(t) return turning(way * 2 * t, 26) end, 60)
			assert(s.roll * way > 0.1 and math.abs(s.roll) < 0.3, `roll {s.roll}`)
		end
		local s = run(Feel.new(), 2, function(t) return turning(9 * t, 26) end, 60, true, function(x)
			assert(math.abs(x.roll) < 0.3, "spinning on the spot")
		end)
		assert(s)
	end)

	test("avatar feel: a landing dips and is over, and a kerb is nothing", function()
		for _, fps in { 30, 60, 144 } do
			local function drop(v)
				local low = 0
				local s = run(Feel.new(), 1.5, function(t) return vec(0, if t < 0.2 then -v else 0, 0) end, fps, true, function(x)
					low = math.max(low, x.dip)
				end)
				assert(Feel.still(s), "over")
				return low
			end
			assert(drop(15) == 0, "a kerb")
			local jump, far = drop(50), drop(100)
			assert(jump > 0.15 and jump < 0.6, `{fps} fps: a jump dips {jump}`)
			assert(far > jump and far <= 0.8, "further is harder")
		end
	end)

	test("avatar feel: carried off (a car, a throw) it lets go", function()
		local s = run(Feel.new(), 1, function(t) return turning(2 * t, 26) end, 60)
		run(s, 1.5, function(t) return turning(2 * t, 90) end, 60)
		assert(Feel.still(s))
	end)
end
