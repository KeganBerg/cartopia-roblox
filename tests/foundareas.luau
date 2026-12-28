--!nocheck
-- The map's "how much have you found here" counts (shared/FoundAreas).
return function(test)
	local Areas = require("../src/shared/FoundAreas")
	local Book = require("../src/shared/ExplorerBook")
	local Regions = require("../src/shared/MapRegions")
	local COUNTED = { places = true, secrets = true, quests = true, keys = true, story = true }

	test("foundareas: every page found somewhere in the world counts in one area", function()
		local n = 0
		for _, p in Book.PAGES do
			if COUNTED[p.chapter] and not p.bonus then
				n += 1
				assert(Areas.of(p), `{p.id} has no area: see shared/FoundAreas.of`)
			else
				assert(Areas.of(p) == nil, `{p.id} isn't at one place`)
			end
		end
		local total = 0
		for _, c in Areas.counts({}) do
			assert(c.got == 0 and c.total > 0, "an area with nothing to find")
			total += c.total
		end
		assert(total == n, `{total} of {n}`)
	end)

	test("foundareas: pages land in the area a player would say", function()
		local want = {
			["place:motorrow"] = "hub", ["key:fountain"] = "hub", ["key:mega"] = "hub", ["place:highvale"] = "highvale", ["quest:courier"] = "highvale",
			["place:meridian"] = "velora", ["place:chinatown"] = "velora", ["place:seaport"] = "velora", ["place:suburbs"] = "velora", ["secret:cata4"] = "velora",
			["place:camp_quarry"] = "country", ["secret:icecave"] = "country", ["secret:midnight"] = "country", ["key:westhill"] = "country",
			["place:dunesea"] = "desert", ["secret:sandglass"] = "desert", ["place:halfway"] = "snow", ["secret:cometvault"] = "snow",
			["place:coralreef"] = "island", ["secret:temple"] = "island", ["quest:turtles"] = "island",
		}
		for id, a in want do
			assert(Areas.of(Book.get(id)) == a, `{id} is in {Areas.of(Book.get(id))}, not {a}`)
		end
	end)

	test("foundareas: finding pages counts them, and a map adds up its areas", function()
		local c = Areas.counts({ ["place:motorrow"] = 1, ["place:meridian"] = 1, ["quest:courier"] = 1, ["place:dunesea"] = 1 })
		assert(c.hub.got == 1 and c.velora.got == 1 and c.highvale.got == 1 and c.desert.got == 1 and c.snow.got == 0)
		local main = Areas.onMap(c, "main")
		assert(main.got == 3 and main.total == c.hub.total + c.velora.total + c.highvale.total + c.country.total)
		local all = {}
		for _, p in Book.PAGES do
			all[p.id] = 1
		end
		for id, n in Areas.counts(all) do
			assert(n.got == n.total, id)
		end
		for _, a in Areas.LIST do
			assert(Regions.byId[a.region], a.id)
		end
	end)
end
