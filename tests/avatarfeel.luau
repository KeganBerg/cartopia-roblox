--!nocheck
-- Tests for shared/AvatarFeel: the weight in a player's own moves (client/AvatarMotion). What it does to
-- the body is checked by tools/emulate/avatarmotion.luau, which has CFrames.

local Feel = require("../src/shared/AvatarFeel")

local Idle = require("../src/shared/AvatarIdle")
local Arm = require("../src/shared/ArmReach")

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

	test("avatar idle: waits a moment, moves from leg to leg, and shivers only in the cold", function()
		for _, cold in { false, true } do
			for seed = 1, 20 do
				local s = Idle.new(seed * 131)
				local left, right, looked, hugs = false, false, false, 0
				for f = 1, 60 * 60 do
					local was = s.hugTill
					Idle.step(s, 1 / 60, true, cold)
					assert(f > 55 or s.on == 0, "not the moment they stop")
					assert(math.abs(s.lean) <= 1.05 and math.abs(s.yaw) < 0.8)
					left, right, looked = left or s.lean < -0.5, right or s.lean > 0.5, looked or math.abs(s.yaw) > 0.25
					hugs += if s.hugTill ~= was then 1 else 0
				end
				assert(left and right and looked, "both legs, and a look about")
				assert(if cold then hugs >= 4 and hugs <= 9 else hugs == 0, `{hugs} shivers`)
				for _ = 1, 12 do
					Idle.step(s, 1 / 60, false, cold)
				end
				assert(s.on == 0 and s.lean == 0, "gone as they set off")
			end
		end
	end)

	-- (How the arm bends to get there has CFrames in it: tools/emulate/reach.luau.)
	test("arm reach: for what's near and in front, with the nearer hand, out and back smoothly", function()
		local function len(x, y, z)
			return { X = x, Y = y, Z = z, Magnitude = math.sqrt(x * x + y * y + z * z) }
		end
		local arm = { upper = len(0, -0.8, 0), fore = len(0, -0.9, 0) }
		assert(math.abs(Arm.long(arm) - 1.7) < 1e-9)
		assert(Arm.hand(len(0, 0, -1.5), arm) == 1 and Arm.hand(len(1, 0, -1), arm) == 1, "the right hand")
		assert(Arm.hand(len(-1.2, 0, -1), arm) == -1, "the left, for something on the left")
		assert(Arm.hand(len(0, 0, 2), arm) == nil and Arm.hand(len(0, 0, -6), arm) == nil, "not behind, nor far off")
		local last = 0
		for t = 0, Arm.IN + 0.01, 0.01 do
			local w = Arm.weight(t)
			assert(w >= last and w - last < 0.1)
			last = w
		end
		assert(Arm.weight(-1) == 0 and Arm.weight(Arm.IN) == 1 and Arm.weight(5, 0) == 1 and Arm.weight(5, Arm.OUT) == 0)
	end)
end
