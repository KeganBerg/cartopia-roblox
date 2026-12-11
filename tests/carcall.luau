--!nocheck
-- Tests for shared/CarCall: calling your own car to you on foot (server/GetIn "spawn").

local CarCall = require("../src/shared/CarCall")

return function(test)
	test("carcall: a cooldown between calls, ready the first time", function()
		assert(CarCall.wait(nil, 100) == 0)
		assert(CarCall.wait(100, 100) == CarCall.COOLDOWN)
		assert(CarCall.wait(100, 104) == CarCall.COOLDOWN - 4)
		assert(CarCall.wait(100, 100 + CarCall.COOLDOWN + 1) == 0)
		assert(CarCall.COOLDOWN >= 10 and CarCall.COOLDOWN <= 15)
	end)
	test("carcall: picks the first real spot with room, nearest road first", function()
		local ok = function(s)
			return type(s) == "table" and s.d <= CarCall.RANGE
		end
		local clear = function(s)
			return not s.blocked
		end
		local road = { d = 20 }
		local side = { d = 8 }
		assert(CarCall.pick({ road, side }, ok, clear) == road)
		assert(CarCall.pick({ { d = 20, blocked = true }, side }, ok, clear) == side)
		assert(CarCall.pick({ { d = 500 }, side }, ok, clear) == side, "too far is skipped")
		assert(CarCall.pick({ "junk", side }, ok, clear) == side, "junk is skipped")
		assert(CarCall.pick({ { d = 5, blocked = true } }, ok, clear) == nil, "no room anywhere")
		assert(CarCall.pick("junk", ok, clear) == nil)
	end)
	test("carcall: only the first few spots are tried", function()
		local spots = {}
		for i = 1, CarCall.MAX_SPOTS do
			spots[i] = { d = 1, blocked = true }
		end
		spots[CarCall.MAX_SPOTS + 1] = { d = 1 }
		local tries = 0
		local got = CarCall.pick(spots, function()
			return true
		end, function(s)
			tries += 1
			return not s.blocked
		end)
		assert(got == nil and tries == CarCall.MAX_SPOTS, tostring(tries))
	end)
	test("carcall: says why, no dots", function()
		assert(CarCall.why("no room") == "Move to an open road")
		assert(CarCall.why("wait", 6.2) == "Wait 7s")
		for _, r in { "no room", "wait", "not your car", "other" } do
			assert(not string.find(CarCall.why(r, 3), "·", 1, true))
		end
	end)
end
