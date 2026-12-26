-- shared/SnowRuns: Snowcrest Peaks' ski runs down Mount Halvard.
return function(test)
	local Snow = require("../src/shared/Snowcrest")
	local Runs = require("../src/shared/SnowRuns")
	local SnowWoods = require("../src/shared/SnowWoods")
	local SnowPlaces = require("../src/shared/SnowPlaces")
	local SnowTown = require("../src/shared/SnowTown")

	test("snowruns: every run is groomed smooth from top to bottom, never uphill, and inside the wall", function()
		for _, r in Runs.LIST do
			local line = Runs.line(r.key)
			local last = nil
			for s = 0, line.len, 4 do
				local u, v, _, du, dv = Runs.at(r.key, s)
				local x, z = Snow.toWorld(u, v)
				local g = Snow.sample(x, z).h
				if last then
					assert(g < last + 0.25, `{r.key} climbs {g - last} at {s}`)
					assert(last - g < 4 * 0.75, `{r.key} drops {last - g} in a step at {s}`)
				end
				last = g
				assert(Snow.reachable(x, z), `{r.key} leaves the resort at {s}`)
				-- Across it: near enough level, no wall or hole to hit on the groomed snow.
				for _, o in { -0.8, -0.4, 0.4, 0.8 } do
					local ox, oz = Snow.toWorld(u - dv * o * r.half, v + du * o * r.half)
					local h = Snow.sample(ox, oz).h
					assert(math.abs(h - g) < 5 + math.abs(o) * r.half * 0.55, `{r.key} at {s}: {h - g} studs off level {o * r.half} studs to its side`)
				end
			end
		end
	end)

	test("snowruns: nothing stands on a run", function()
		for _, list in { SnowWoods.spots(), SnowPlaces.spots(), SnowTown.spots("winter") } do
			for _, sp in list do
				local c, s = math.cos(sp.yaw or 0), math.sin(sp.yaw or 0)
				for _, p in sp.pieces or sp.make() do
					if p.solid or p.s == "Model" then
						local x, z = sp.x + p.u * c + p.v * s, sp.z - p.u * s + p.v * c
						local u, v = Snow.frame(x, z)
						local d, _, key, at = Runs.near(u, v)
						if d and d < 3 and at > 12 and at < Runs.line(key).len - 30 then
							error(`{sp.kind}'s {p.n} is on {key} at {math.round(u)},{math.round(v)}`)
						end
					end
				end
			end
		end
	end)

	test("snowruns: asking where the nearest run is agrees with its line", function()
		for _, r in Runs.LIST do
			local len = Runs.line(r.key).len
			for s = 0, len, 37 do
				local u, v, h = Runs.at(r.key, s)
				local d, gh, key, at, off = Runs.near(u, v)
				assert(d == 0 and off < 0.5, `{r.key} at {s}: {off} off its own line`)
				assert(key == r.key and math.abs(at - s) < 2, `{r.key} at {s} reads as {key} at {at}`)
				assert(math.abs(gh - h) < 1.5, `{r.key} at {s}: {gh} for {h}`)
			end
		end
		assert(Runs.near(-1500, 9400) == nil)
	end)

	test("snowruns: the times get longer down the medals and the runs are the lengths they should be", function()
		for _, r in Runs.LIST do
			assert(r.gold < r.silver and r.silver < r.bronze)
			local pace = Runs.line(r.key).len / r.gold
			assert(pace > 15 and pace < 36, `{r.key}'s gold is a pace of {pace} studs a second`)
		end
	end)

	test("snowruns: the runs and the lifts' tops have their banners and their Explorer's Book pages", function()
		local Places = require("../src/shared/Places")
		local Book = require("../src/shared/ExplorerBook")
		local Snowcrest = require("../src/shared/Snowcrest")
		local SnowRuns = require("../src/shared/SnowRuns")
		local spots = {
			halfway = { Snowcrest.PADS.halfway.u, Snowcrest.PADS.halfway.v },
			mounthalvard = { Snowcrest.PADS.summit.u, Snowcrest.PADS.summit.v },
			bunnyslope = { SnowRuns.at("bunny", 200) },
			edelweissglide = { SnowRuns.at("edelweiss", 700) },
			devilsdrop = { SnowRuns.at("devil", 1500) },
		}
		for id, uv in spots do
			local at = Places.at(Snowcrest.toWorld(uv[1], uv[2]))
			assert(at and at.id == id, `{id}'s banner is {at and at.id or "nothing"}`)
			local found = false
			for _, pg in Book.PAGES do
				found = found or pg.id == "place:" .. id
			end
			assert(found, `{id} has no Explorer's Book page`)
		end
	end)
end
