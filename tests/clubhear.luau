--!nocheck
-- Where the nightclub's song plays (shared/ClubHear), Kegan's rule (2026-12-18): in the town view
-- over a town with a club, and inside the limits of any town with one (yours or another player's),
-- soft, a bit louder by the door, fading out past the town's edge; and the club Sound is only
-- moved back onto the clock when it's well out, never every frame.

local ClubHear = require("../src/shared/ClubHear")

local function near(a, b, what)
	if math.abs(a - b) > 1e-6 then
		error(`{what}: expected {b}, got {a}`, 2)
	end
end

local mine = { x = 0, z = 0, half = 240, tile = 20, clubs = { { x = 100, z = 0 } } }
local plain = { x = 1000, z = 0, half = 240, tile = 20, clubs = {} }
local theirs = { x = 0, z = 1000, half = 240, tile = 20, clubs = { { x = 0, z = 1000 } } }
local towns = { mine, theirs } -- (towns without a club aren't listed)

return function(test)
	test("clubhear: plays anywhere inside a town with a club, louder by the door", function()
		local v, p = ClubHear.level(towns, 100, 0, nil)
		near(v, ClubHear.DOOR, "at the door")
		near(p, 1, "town music gives way")
		v, p = ClubHear.level(towns, -230, -230, nil)
		near(v, ClubHear.INSIDE, "far corner of the town")
		near(p, 1, "far corner presence")
		-- Someone else's town with a club.
		v, p = ClubHear.level(towns, 230, 1230, nil)
		assert(v >= ClubHear.INSIDE and v < ClubHear.DOOR, "their town")
		near(p, 1, "their town presence")
	end)
	test("clubhear: fades out past the edge, silent between towns and in a town without one", function()
		local v1 = ClubHear.level(towns, 0, 240 + ClubHear.EDGE / 2, nil)
		assert(v1 > 0 and v1 < ClubHear.INSIDE, "half way through the fade")
		local v2, p2 = ClubHear.level(towns, 0, 240 + ClubHear.EDGE + 1, nil)
		near(v2, 0, "past the fade")
		near(p2, 0, "town music back")
		local v3 = ClubHear.level(towns, 1000, 0, nil)
		near(v3, 0, "a town with no club")
	end)
	test("clubhear: the town view over a town with a club always plays it", function()
		-- Panned out past the plot's edge, still over your own town.
		local v, p = ClubHear.level(towns, 600, 600, mine)
		near(v, ClubHear.INSIDE, "town view, panned off")
		near(p, 1, "town view presence")
		local v2 = ClubHear.level(towns, 1000, 0, plain)
		near(v2, 0, "town view over a town without one")
	end)
	test("clubhear: the club Sound isn't re-seeked on a tight leash", function()
		assert(not ClubHear.needsSeek(0.3, 10), "small drift is left alone")
		assert(not ClubHear.needsSeek(2, 1), "never twice in a row")
		assert(ClubHear.needsSeek(-2, 5), "well out: back on the clock")
	end)
end
