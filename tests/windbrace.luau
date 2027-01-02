--!nocheck
-- Tests for shared/WindBrace: how much a player on foot braces against a tornado's wind, and which arm shields them.

local WindBrace = require("../src/shared/WindBrace")

local function run(s, seconds, wind, yaw, speed, free)
	local most, last = 0, s.on
	for _ = 1, seconds * 60 do
		WindBrace.step(s, 1 / 60, wind, { X = -math.sin(yaw), Y = 0, Z = -math.cos(yaw) }, speed or 0, free ~= false)
		most = math.max(most, math.abs(s.on - last))
		last = s.on
	end
	return most
end

return function(test)
	test("wind brace: nothing with no wind, more the nearer, and it comes and goes gently", function()
		local s = WindBrace.new()
		run(s, 1, 0, 0)
		assert(s.on == 0 and WindBrace.arm(s) == 0)
		assert(run(s, 3, 0.1, 0) < 0.03)
		local far = s.on
		assert(run(s, 3, 1, 0) < 0.05)
		assert(far > 0.2 and far < 0.4 and s.on > 0.95 and s.on < 1.05 and WindBrace.arm(s) > 0.95, `{far} {s.on}`)
		run(s, 4, 0, 0)
		assert(s.on == 0 and WindBrace.arm(s) == 0)
	end)
	test("wind brace: the arm's on the side it's from, and down with their back to it or their hands full", function()
		local s = WindBrace.new()
		run(s, 3, 1, 1.2)
		assert(s.side == -1 and WindBrace.arm(s) > 0.9)
		run(s, 3, 1, -1.2)
		assert(s.side == 1 and WindBrace.arm(s) > 0.9)
		run(s, 3, 1, math.pi)
		assert(WindBrace.arm(s) == 0 and s.on > 0.9)
		run(s, 3, 1, 0, 0, false)
		assert(WindBrace.arm(s) == 0)
	end)
	test("wind brace: the same at 30 frames a second as at 120", function()
		local a, b = WindBrace.new(), WindBrace.new()
		for _ = 1, 15 do
			WindBrace.step(a, 1 / 30, 1, { X = 0, Y = 0, Z = -1 }, 0, true)
		end
		for _ = 1, 60 do
			WindBrace.step(b, 1 / 120, 1, { X = 0, Y = 0, Z = -1 }, 0, true)
		end
		assert(math.abs(a.on - b.on) < 0.08, `{a.on} {b.on}`)
	end)
end
