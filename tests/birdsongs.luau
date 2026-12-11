--!nocheck
-- Tests for shared/BirdSongs: the town's real recorded birds (client/Sounds/Birds).

local BirdSongs = require("../src/shared/BirdSongs")

return function(test)
	test("birds: every season has its own recordings, all at a playable volume", function()
		for _, season in { "spring", "summer", "fall", "winter" } do
			local day = BirdSongs.DAY[season]
			assert(day and #day.clips >= 2, `{season} needs at least two bird beds to take turns`)
			for _, clip in day.clips do
				assert(type(clip.id) == "number" and clip.id > 0, `{season} {clip.name} id`)
				local g = BirdSongs.gain(clip, day.target)
				assert(g > 0 and g <= 10, `{season} {clip.name} gain {g}`)
			end
		end
		for _, clip in BirdSongs.OWLS.clips do
			assert(BirdSongs.gain(clip, BirdSongs.OWLS.target) <= 1, `owls stay gentle: {clip.name}`)
		end
	end)

	test("birds: winter is the quietest season", function()
		for _, season in { "spring", "summer", "fall" } do
			assert(BirdSongs.DAY.winter.target < BirdSongs.DAY[season].target, season)
		end
	end)

	test("birds: sing by day in calm weather, quiet at night and in the rain", function()
		assert(BirdSongs.dayShare(0, 1) == 1, "full by day")
		assert(BirdSongs.dayShare(1, 1) == 0, "none at night")
		assert(BirdSongs.dayShare(0, 0) == 0, "none in a downpour")
		assert(BirdSongs.dayShare(0.5, 1) < 0.5, "thin out at dusk")
		assert(BirdSongs.owlShare(0, 1) == 0, "no owls by day")
		assert(BirdSongs.owlShare(1, 1) == 1, "owls at night")
		assert(BirdSongs.owlShare(1, 0) == 0, "owls keep out of the rain")
	end)

	test("birds: never the same bed twice running", function()
		for last = 1, 3 do
			for i = 0, 9 do
				local n = BirdSongs.pick(3, last, i / 10)
				assert(n ~= last and n >= 1 and n <= 3, `pick {n} after {last}`)
			end
		end
		assert(BirdSongs.pick(1, 1, 0.5) == 1, "only one bed")
	end)
end
