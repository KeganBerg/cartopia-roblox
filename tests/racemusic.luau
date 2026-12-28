--!nocheck
-- The racing soundtrack's rules (shared/RaceMusic): every kind of race has it, quest drives don't,
-- and the songs don't come round again straight away.

local Rules = require("../src/shared/RaceMusic")
local RaceLock = require("../src/client/RaceLock")
local Assets = require("../src/shared/AudioAssets")

return function(test)
	test("racemusic: races get it, quest drives and lab experiments keep their own sounds", function()
		for _, key in { "trial", "lap", "laps", "licence", "derby", "tracktest", "drag", "kart" } do
			assert(Rules.isRace(key), key)
		end
		for _, key in { "serpent", "blackgull", "vale", "motorchase", "motorsunrise", "cliffLab" } do
			assert(not Rules.isRace(key), key)
		end
	end)
	test("racemusic: on while RaceLock holds a race, off however it's let go", function()
		assert(not RaceLock.any(Rules.isRace), "nothing on")
		RaceLock.set("serpent", function() end)
		assert(not RaceLock.any(Rules.isRace), "a quest drive isn't a race")
		RaceLock.set("trial", function() end)
		assert(RaceLock.any(Rules.isRace), "a race on")
		RaceLock.set("trial", nil)
		assert(not RaceLock.any(Rules.isRace), "over")
		RaceLock.set("serpent", nil)
	end)
	test("racemusic: never one of the last three songs, nor one not uploaded", function()
		local songs = {}
		for k = 1, 6 do
			songs[k] = { key = `s{k}`, id = if k == 6 then 0 else k }
		end
		local pick = Rules.choices(songs, { "s1", "s2", "s3" })
		assert(#pick == 2 and pick[1].key == "s4" and pick[2].key == "s5", "the two left")
		-- Only the last one played is left out when there are just two.
		pick = Rules.choices({ songs[1], songs[2] }, { "s1", "s2", "s1" })
		assert(#pick == 1 and pick[1].key == "s2", "not the same twice running")
		assert(#Rules.choices({ songs[1] }, { "s1" }) == 1, "the only one plays again")
		assert(#Rules.choices({ songs[6] }, {}) == 0, "none uploaded")
	end)
	test("racemusic: six songs, each long enough for a race", function()
		local n = 0
		for key, e in Assets.race do
			n += 1
			assert(e.length > 100, key)
		end
		assert(n >= 6, n)
	end)
end
