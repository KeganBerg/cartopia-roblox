--!nocheck
-- The park bench set down lower (shared/LowBench): the bench and not its bin, its seat still off the
-- ground, and what a player bumps into (shared/PropHits) as tall as what they see.
local LowBench = require("../src/shared/LowBench")
local PropHits = require("../src/shared/PropHits")
local Catalog = require("../src/shared/Models/Catalog")

return function(test)
	local parts = Catalog.MODELS[LowBench.NAME]
	test("low bench: the bench goes down, its bin stays", function()
		local down, stay = 0, 0
		for _, p in parts do
			if LowBench.moves(p[2]) then
				down += 1
			else
				stay += 1
				assert(p[2] > 6, "only the bin stays")
			end
		end
		assert(down == 5 and stay == 6, `{down} go down, {stay} stay`)
	end)
	test("low bench: its hit box is as tall as it stands", function()
		local top, seat = 0, 0
		for _, p in parts do
			if LowBench.moves(p[2]) then
				top = math.max(top, p[3] + p[10] / 2 - LowBench.LOW)
			end
		end
		for _, h in PropHits.shapes(LowBench.NAME, 1) do
			if not h.round then
				seat = h.at[2] + h.size[2] / 2
			end
		end
		assert(top > 4, "still a bench")
		assert(math.abs(top - seat) < 0.1, `stands {top}, hit {seat}`)
	end)
end
