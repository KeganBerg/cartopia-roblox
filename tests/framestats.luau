--!nocheck
-- Frame-rate samples (shared/FrameSample): what the server takes from a client, and the slow-frame
-- percentile the client sends.
local S = require("../src/shared/FrameSample")

return function(test)
	local places = { world = true, town = true, meridian = true }
	test("framestats: a good sample passes through, rounded", function()
		local fps, slow, device, place, graphics = S.check({ fps = 41.6, slow = 33.2, device = "phone", place = "meridian", graphics = "auto" }, places)
		assert(fps == 42 and slow == 33 and device == "phone" and place == "meridian" and graphics == "auto")
	end)
	test("framestats: junk is refused or cleaned", function()
		assert(S.check(nil, places) == nil)
		assert(S.check({ fps = "60", slow = 10 }, places) == nil)
		assert(S.check({ fps = 0 / 0, slow = 10 }, places) == nil)
		local fps, slow, device, place, graphics = S.check({ fps = 9999, slow = -5, device = "toaster", place = "<script>", graphics = 99 }, places)
		assert(fps == 240 and slow == 0 and device == "pc" and place == "world" and graphics == "auto")
		local _, _, _, _, g = S.check({ fps = 30, slow = 40, graphics = "3" }, places)
		assert(g == "3")
	end)
	test("framestats: slow frame is the 95th percentile, in ms", function()
		local times = {}
		for i = 1, 100 do
			times[i] = if i <= 95 then 1 / 60 else 0.1
		end
		assert(math.abs(S.slow(times) - 1000 / 60) < 1e-6)
		times[95] = 0.1
		assert(math.abs(S.slow(times) - 100) < 1e-6)
		assert(S.slow({}) == 0)
	end)
end
