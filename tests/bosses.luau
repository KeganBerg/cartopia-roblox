--!nocheck
-- Tests for the weekly boss roster (shared/Bosses): a new boss each Monday, the same all week,
-- and every boss's car, venue, sky and distance real.

local Bosses = require("../src/shared/Bosses")
local data = require("../src/shared/Game/data")
local venues = require("../src/shared/Game/scene_venues")
local distance = require("../src/shared/Game/distance")

return function(test)
	test("bosses: a new boss each Monday, the same all week", function()
		assert(Bosses.forWeek("2026-12-07") == Bosses.forWeek("2026-12-07"), "same week")
		local seen = {}
		local monday = { "2026-12-07", "2026-12-14", "2026-12-21", "2026-12-28", "2027-01-04", "2027-01-11" }
		for i, w in monday do
			local b = Bosses.forWeek(w)
			assert(not seen[b.id], `{w}: {b.id} again`)
			seen[b.id] = true
			if i > 1 then
				assert(b ~= Bosses.forWeek(monday[i - 1]), "changes weekly")
			end
		end
	end)

	test("bosses: every boss races a real car with a skill at a real venue", function()
		for _, b in Bosses.LIST do
			local car = data.carDef(b.car)
			assert(car and car.id == b.car and car.skill, `{b.id}: car {b.car}`)
			assert(venues.venue(b.venue).id == b.venue, `{b.id}: venue {b.venue}`)
			assert(distance.DIST[b.dist], `{b.id}: dist {b.dist}`)
			assert(#b.intro >= 1 and b.taunt ~= "" and b.beaten ~= "", `{b.id}: lines`)
		end
	end)

	test("bosses: two wins take the series, two losses lose it", function()
		assert(Bosses.after(0, 0) == "on" and Bosses.after(1, 1) == "on")
		assert(Bosses.after(2, 0) == "won" and Bosses.after(2, 1) == "won")
		assert(Bosses.after(0, 2) == "lost" and Bosses.after(1, 2) == "lost")
	end)
end
