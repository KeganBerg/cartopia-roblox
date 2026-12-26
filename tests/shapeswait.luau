--!nocheck
-- Tests for the shapes a new server's first players wait for (shared/Models/Builder.enough).

local source = require("../src/shared/ShapesWait")

return function(test)
	local function is(want, ...)
		local got = source.enough(...)
		if got ~= want then
			error(`enough({table.concat({ ... }, ", ")}): expected {want}, got {got}`, 2)
		end
	end
	test("shapeswait: everything in, a few slow files, or too long", function()
		is(true, 100, 100, 1, 0)
		is(false, 95, 100, 4, 1) -- still landing
		is(true, 95, 100, 6, 3) -- the rest is slow
		is(false, 50, 100, 10, 5) -- too much missing
		is(true, 50, 100, 15, 5) -- but not for long
		is(false, 40, 100, 16, 5) -- (a town of boxes is worse than a longer wait)
		is(true, 0, 100, 30, 30) -- and never past the cap
		is(true, 0, 0, 0, 0)
	end)
end
