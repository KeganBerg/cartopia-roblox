--!nocheck
-- Tests for shared/MetroEdge, Meridian City's outskirts past the world's edge: its ground meets the
-- world's and the city's, stays under the highway's deck, and its houses, shops and trees stand
-- clear of each other, the street and the highway, on level ground.

local Landscape = require("../src/shared/Landscape")
local Metro = require("../src/shared/Metro")
local MetroEdge = require("../src/shared/MetroEdge")
local Catalog = require("../src/shared/Models/Catalog")

local function footprint(m)
	local x0, x1, z0, z1, top = math.huge, -math.huge, math.huge, -math.huge, -math.huge
	for _, p in m do
		if type(p) == "table" and type(p[2]) == "number" then
			local r = math.max(p[9], p[11]) / 2
			x0, x1 = math.min(x0, p[2] - r), math.max(x1, p[2] + r)
			z0, z1 = math.min(z0, p[4] - r), math.max(z1, p[4] + r)
			top = math.max(top, p[3] + p[10] / 2)
		end
	end
	return { x0, x1, z0, z1, top }
end

return function(test)
	test("metroedge: footprints match the models", function()
		for kind, k in MetroEdge.KINDS do
			local m = Catalog.MODELS and Catalog.MODELS[`{kind}@1`] or Catalog[`{kind}@1`]
			assert(m, `no model {kind}@1`)
			local f = footprint(m)
			for i = 1, 5 do
				assert(math.abs(f[i] - k[i]) < 0.2, `{kind} footprint {i}: {k[i]} vs the model's {f[i]}`)
			end
		end
	end)

	test("metroedge: ground meets the world's edge, the city and the rim", function()
		for k = 0, 120 do
			-- Along the world's edge, round the corner the highway leaves by.
			local t = (k / 120 - 0.5) * 2 * 2600
			local x, z = -Landscape.REACH - 0.5, -Landscape.REACH + math.abs(t)
			if t > 0 then
				x, z = z, x
			end
			if MetroEdge.inside(x, z) then
				local h = MetroEdge.sample(x, z).h
				assert(math.abs(h - MetroEdge.EDGE_Y) < 0.5, `edge at {x},{z} is {h}`)
			end
		end
		local B = MetroEdge.BOX
		for k = 0, 40 do
			local u = B.u0 + (B.u1 - B.u0) * k / 40
			for _, v in { B.v1 + 2, B.v1 + MetroEdge.OUT - 2 } do
				local x, z = Metro.toWorld(u, v)
				local h = MetroEdge.sample(x, z).h
				if v < B.v1 + 10 then
					assert(math.abs(h - MetroEdge.Y) < 0.6, `beside the city at {u},{v}: {h}`)
				else
					assert(math.abs(h - MetroEdge.RIM_Y) < 1, `rim at {u},{v}: {h}`)
				end
			end
		end
	end)

	test("metroedge: the ground stays under the highway's deck", function()
		local v = Metro.HIGHWAY_FROM
		while v < Metro.V0 - Metro.EDGE do
			for u = -Metro.HIGHWAY_HALF - 6, Metro.HIGHWAY_HALF + 6, 2 do
				local x, z = Metro.toWorld(u, v)
				if MetroEdge.inside(x, z) then
					local h = MetroEdge.sample(x, z).h
					local top = Metro.highwayY(v)
					assert(h < top - 1, `ground {h} at {u},{v} pokes up to the deck ({top})`)
				end
			end
			v += 10
		end
	end)

	test("metroedge: houses and shops stand clear, on level ground", function()
		local lots = MetroEdge.lots()
		assert(#lots > 300, `only {#lots} lots`)
		local function corners(l, grow)
			local au, av = l.fv, -l.fu
			local out = {}
			for _, s in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
				local a, b = s[1] * (l.along + grow), s[2] * (l.deep + grow)
				table.insert(out, { l.u + au * a + l.fu * b, l.v + av * a + l.fv * b })
			end
			return out
		end
		for i, l in lots do
			local lo, hi = math.huge, -math.huge
			for _, c in corners(l, 0) do
				local x, z = Metro.toWorld(c[1], c[2])
				assert(MetroEdge.inside(x, z), `{l.kind} {i} reaches out of the outskirts at {c[1]},{c[2]}`)
				assert(math.max(math.abs(x), math.abs(z)) > Landscape.REACH + 100, `{l.kind} {i} by the world's edge`)
				local s = MetroEdge.sample(x, z)
				assert(s.road > MetroEdge.WALK + 1, `{l.kind} {i} on the street at {c[1]},{c[2]}`)
				assert(math.abs(c[1]) > Metro.HIGHWAY_HALF + 60 or c[2] > Metro.V0, `{l.kind} {i} by the highway`)
				lo, hi = math.min(lo, s.h), math.max(hi, s.h)
			end
			assert(hi - lo < 1.5, `{l.kind} {i} on a slope ({lo}..{hi})`)
			assert(math.abs(l.y - lo) < 1.5, `{l.kind} {i} stands at {l.y}, ground {lo}`)
		end
		-- No two overlap (their footprints, as circles round their middles' long halves, checked
		-- only when near: then as boxes along the same street).
		for i = 1, #lots do
			local a = lots[i]
			for j = i + 1, #lots do
				local b = lots[j]
				local dist = math.sqrt((a.u - b.u) ^ 2 + (a.v - b.v) ^ 2)
				local ra = math.sqrt(a.along ^ 2 + a.deep ^ 2)
				local rb = math.sqrt(b.along ^ 2 + b.deep ^ 2)
				if dist < ra + rb then
					-- Separating axes: each one's along and front directions.
					local apart = false
					for _, ax in { { a.fu, a.fv }, { a.fv, -a.fu }, { b.fu, b.fv }, { b.fv, -b.fu } } do
						local pa = { math.huge, -math.huge }
						local pb = { math.huge, -math.huge }
						for _, c in corners(a, 1) do
							local d = c[1] * ax[1] + c[2] * ax[2]
							pa[1], pa[2] = math.min(pa[1], d), math.max(pa[2], d)
						end
						for _, c in corners(b, 1) do
							local d = c[1] * ax[1] + c[2] * ax[2]
							pb[1], pb[2] = math.min(pb[1], d), math.max(pb[2], d)
						end
						if pa[2] < pb[1] or pb[2] < pa[1] then
							apart = true
							break
						end
					end
					assert(apart, `{a.kind} {i} and {b.kind} {j} overlap`)
				end
			end
		end
	end)

	test("metroedge: trees off the street, the lots and the highway", function()
		local trees = MetroEdge.trees("summer")
		assert(#trees > 500, `only {#trees} trees`)
		local lots = MetroEdge.lots()
		for i, t in trees do
			local x, z, scale = t[1], t[2], t[5]
			assert(MetroEdge.inside(x, z), `tree {i} outside the outskirts`)
			local s = MetroEdge.sample(x, z)
			local crown = Landscape.CROWN * scale
			assert(s.road > MetroEdge.WALK + crown, `tree {i} over the street`)
			local u, v = Metro.toCity(x, z)
			assert(math.abs(u) > Metro.HIGHWAY_HALF + crown + 20 or v > Metro.V0, `tree {i} over the highway`)
			for _, l in lots do
				local d = math.sqrt((u - l.u) ^ 2 + (v - l.v) ^ 2)
				assert(d > math.max(l.along, l.deep) + 4, `tree {i} in {l.kind}'s lot`)
			end
		end
	end)
end
