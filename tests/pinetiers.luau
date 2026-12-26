--!strict
-- shared/PineTiers: the snowy pines of Snowcrest Peaks keep green boughs from skirt to tip.

return function(test: (string, () -> ()) -> ())
	local Tiers = (require :: any)("../src/shared/PineTiers")
	-- The towns' pine (Models/Catalog pine@1 with its winter snow): y, h, w, snow.
	local raw = {
		{ 2.75, 5.5, 2.4 }, { 0.08, 1.08, 3.25 }, { 4.8, 5, 13 }, { 5.1, 4.5, 11.8 }, { 11.15, 12.7, 7.8, true },
		{ 8, 4.6, 11 }, { 8.3, 4.14, 10 }, { 10.8, 4.2, 9 }, { 11.1, 3.78, 8.3 }, { 13.4, 3.8, 6.9 }, { 14.81, 5.64, 6.3 }, { 15.8, 3.4, 4.3 },
	}
	local list = {}
	for i, r in raw :: { any } do
		list[i] = { y = r[1], h = r[2], w = r[3], snow = r[4] == true }
	end

	test("pinetiers: a simple pine keeps its snow and is green from its skirt to its tip", function()
		local keep = Tiers.keep(list, true)
		assert(keep[5], "lost its snow")
		assert(keep[1] and not keep[2], "its trunk, without the roots")
		local n, top = 0, 2.4
		for i, p in list do
			if keep[i] and not p.snow and i > 2 then
				assert(p.y - p.h / 2 < top, `a gap under the tier at {p.y}`)
				top = math.max(top, p.y + p.h / 2)
				n += 1
			end
		end
		assert(top > 17, `green only up to {top}`)
		assert(n <= 4, `{n} tiers: too many for a wood`)
		assert(not Tiers.keep(list, false)[1], "a trunk nobody asked for")
	end)

	test("pinetiers: Snowcrest's pines stand near the player as well as far off", function()
		local Woods = (require :: any)("../src/shared/SnowWoods")
		local seen = 0
		for _, s in Woods.spots() do
			for _, p in s.make() do
				assert(p.lod == "both", `a pine only at "{p.lod}"`)
				seen += 1
			end
			if seen > 300 then
				break
			end
		end
		assert(seen > 300, "no pines")
	end)
end
