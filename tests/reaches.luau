--!nocheck
-- Tests for server/Reaches: what's passed on of players' hands going out to things.

local Reaches = require("../src/server/Reaches")
local HERE = { X = 100, Y = 5, Z = -40 }

return function(test)
	test("reaches: one near them is passed on, as long as it lasts", function()
		local p = Reaches.purse(0)
		assert(Reaches.take(p, 0, 103, 5, -40, 0.4, HERE) == 0.4)
		assert(Reaches.take(p, 1, 103, 5, -40, 1e9, HERE) == 8, "not for ever")
	end)
	test("reaches: nothing far off, or that isn't a number", function()
		local nan = 0 / 0
		for _, bad in { { 130, 5, -40, 1 }, { nan, 5, -40, 1 }, { 100, math.huge, -40, 1 }, { 100, 5, -40, nan }, { 100, 5, -40, -1 }, { 100, 5, -40, "1" } } do
			assert(Reaches.take(Reaches.purse(0), 0, bad[1], bad[2], bad[3], bad[4], HERE) == nil)
		end
		assert(Reaches.take(Reaches.purse(0), 0, 100, 5, -40, nil, HERE) == nil)
	end)
	test("reaches: a flood is cut off, and comes back", function()
		local p, n = Reaches.purse(0), 0
		for i = 1, 600 do
			n += if Reaches.take(p, i / 60, 100, 5, -40, 0.4, HERE) then 1 else 0
		end
		assert(n >= 40 and n <= 46, `{n} in ten seconds`)
		assert(Reaches.take(p, 20, 100, 5, -40, 0.4, HERE) == 0.4)
	end)
end
