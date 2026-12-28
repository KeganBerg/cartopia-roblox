--!nocheck
-- Tests for shared/DoorSwing: a car's door swinging open and shut.

local DoorSwing = require("../src/shared/DoorSwing")

local DT = 1 / 60
local function run(s, seconds)
	local most, shut = 0, false
	for _ = 1, math.floor(seconds / DT + 0.5) do
		shut = DoorSwing.step(s, DT) or shut
		most = math.max(most, s.at)
	end
	return most, shut
end

return function(test)
	test("door: swings open past its stop a little and rests there", function()
		local s = DoorSwing.new()
		DoorSwing.open(s)
		local most, shut = run(s, 1)
		assert(most > 1 and most < 1.12, tostring(most))
		assert(s.at == 1 and not shut)
	end)
	test("door: shuts once, right up to the frame", function()
		local s = DoorSwing.new()
		DoorSwing.open(s)
		run(s, 1)
		DoorSwing.shut(s, 0.2)
		local _, early = run(s, 0.2)
		assert(not early and s.at == 1)
		local _, shut = run(s, 0.6)
		assert(shut and s.at == 0)
	end)
	test("door: told to shut as it opens, it finishes opening and still shuts", function()
		local s = DoorSwing.new()
		DoorSwing.open(s)
		run(s, 0.05)
		DoorSwing.shut(s, 1.2)
		DoorSwing.shut(s, 0.3)
		local most, shut = run(s, 1)
		assert(most > 0.7 and shut, `{most}`)
	end)
	test("door: never swings inward or jumps", function()
		local s = DoorSwing.new()
		DoorSwing.open(s)
		local last = s.at
		for i = 1, 90 do
			if i == 30 then
				DoorSwing.shut(s, 0)
			end
			DoorSwing.step(s, DT)
			assert(s.at >= -1e-9, tostring(s.at))
			assert(math.abs(s.at - last) < 0.16, `{i}: {last} to {s.at}`)
			last = s.at
		end
	end)
end
