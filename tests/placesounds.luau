--!nocheck
-- Tests for shared/PlaceSounds: the city's, the Raceway's, the farms' and the underground places'
-- recordings and where they're heard (client/PlaceSounds).

local PlaceSounds = require("../src/shared/PlaceSounds")
local CityStreets = require("../src/shared/CityStreets")
local Raceway = require("../src/shared/Raceway")
local FarmProps = require("../src/shared/FarmProps")
local Landscape = require("../src/shared/Landscape")

return function(test)
	test("place sounds: every bed and call has a real recording at a playable volume", function()
		for name, bed in PlaceSounds.BEDS do
			assert(#bed.clips >= 1, `{name} has a recording`)
			for _, clip in bed.clips do
				assert(type(clip.id) == "number" and clip.id > 0, `{name} {clip.name} id`)
				local g = PlaceSounds.gain(clip, bed.target)
				assert(g > 0 and g <= 10, `{name} {clip.name} gain {g}`)
			end
			-- Beds sit soft under the town's own bed (-24.5 dBFS): background, never the focus.
			assert(bed.target <= -30 and bed.target >= -42, `{name} target {bed.target}`)
		end
		for name, call in PlaceSounds.CALLS do
			assert(#call.clips >= 1, `{name} has a recording`)
			for _, clip in call.clips do
				assert(type(clip.id) == "number" and clip.id > 0, `{name} {clip.name} id`)
				local g = PlaceSounds.gain(clip, call.target)
				assert(g > 0 and g <= 10, `{name} {clip.name} gain {g}`)
			end
			assert(call.gap.min <= call.gap.max, `{name} gap`)
			assert(call.target <= -32, `{name} stays soft: {call.target}`)
		end
	end)

	test("place sounds: the city is heard in its streets and fades out past them", function()
		for _, d in CityStreets.ALL do
			local mx = (d.xs[1] + d.xs[#d.xs]) / 2
			local mz = (d.zs[1] + d.zs[#d.zs]) / 2
			local x, z = CityStreets.toWorld(d, mx, mz)
			assert(PlaceSounds.cityAt(x, z) == 1, `{d.name} full in the middle`)
			local fx, fz = CityStreets.toWorld(d, d.xs[#d.xs] + PlaceSounds.CITY_FADE + 10, mz)
			assert(PlaceSounds.cityAt(fx, fz) == 0, `{d.name} gone past its fade`)
			local hx, hz = CityStreets.toWorld(d, d.xs[#d.xs] + PlaceSounds.CITY_FADE / 2, mz)
			local h = PlaceSounds.cityAt(hx, hz)
			assert(h > 0 and h < 1, `{d.name} halfway {h}`)
		end
		-- Nowhere near a city: the Hub.
		assert(PlaceSounds.cityAt(0, 0) == 0, "no city at the Hub")
	end)

	test("place sounds: the Raceway's crowd is heard by the lap only", function()
		local x, z = Raceway.toWorld(Raceway.at(0))
		assert(PlaceSounds.raceAt(x, z) == 1, "full on the start line")
		assert(PlaceSounds.raceAt(Raceway.START.x, Raceway.START.z) == 0, "none at the old farmland spot")
		assert(PlaceSounds.raceAt(0, 0) == 0, "none at the Hub")
	end)

	test("place sounds: the city's traffic by day, its hum by night, fewer people at night", function()
		local day, night = PlaceSounds.cityMix(0), PlaceSounds.cityMix(1)
		assert(day.day == 1 and day.night == 0, "day")
		assert(night.day == 0 and night.night == 1, "night")
		assert(night.crowd < day.crowd and night.crowd > 0, "crowd thins at night")
	end)

	test("place sounds: a farmstead's yard is heard near it only", function()
		assert(PlaceSounds.farmAt(0) == 1 and PlaceSounds.farmAt(PlaceSounds.FARM_NONE + 1) == 0, "yard")
	end)

	test("place sounds: underground places shut the outdoors out", function()
		assert(PlaceSounds.outdoor(0) == 1 and PlaceSounds.outdoor(1) == 0, "cover")
	end)

	test("place sounds: farm yard animals are where FarmProps puts them", function()
		local kinds = {}
		for _, f in Landscape.FARMS do
			local voices = FarmProps.voices(f.kind, f.seed)
			local pieces = FarmProps.pieces(f.kind, f.seed, "summer")
			for _, v in voices do
				kinds[v.kind] = true
				-- A piece of that animal stands within a few studs of the voice.
				local near = false
				for _, p in pieces do
					local n = string.lower(p.n or "")
					if (v.kind == "hen" and string.find(n, "hen")) or (v.kind == "pig" and string.find(n, "pig"))
						or (v.kind == "cow" and string.find(n, "cow")) or (v.kind == "sheep" and string.find(n, "sheep"))
						or (v.kind == "sheep" and string.find(n, "wool")) then
						if math.abs(p.u - v.u) < 18 and math.abs(p.v - v.v) < 18 then
							near = true
							break
						end
					end
				end
				assert(near, `{f.kind} farm {f.seed}: a {v.kind} by its voice at ({v.u}, {v.v})`)
			end
		end
		assert(kinds.hen and kinds.pig, "hens and pigs in the yards")
	end)
end
