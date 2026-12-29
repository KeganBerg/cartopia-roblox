--!nocheck
-- Tests for shared/MetroEdge, Velora City's outskirts past the world's edge: its ground meets the
-- world's and the city's, stays under the highway's deck, and its houses, shops and trees stand
-- clear of each other, the street and the highway, on level ground.

local Landscape = require("../src/shared/Landscape")
local Metro = require("../src/shared/Metro")
local MetroEdge = require("../src/shared/MetroEdge")
local SuburbYards = require("../src/shared/SuburbYards")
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
				-- (Its top: the roof sign stands a little higher where the street couldn't read it all.)
				assert(math.abs(f[i] - k[i]) < (if i == 5 then 0.25 else 0.2), `{kind} footprint {i}: {k[i]} vs the model's {f[i]}`)
			end
		end
	end)

	test("metroedge: every home design's footprint and walls match its model", function()
		local served = {}
		for _, name in MetroEdge.served() do
			served[name] = true
		end
		for kind, list in MetroEdge.DESIGNS do
			assert(MetroEdge.KINDS[kind], `{kind}: no KINDS entry`)
			local levels = require(`../src/server/Levels/{kind}`)
			for _, d in list do
				local name = d[1]
				assert(string.match(name, `^{kind}@%d+$`), `{name} isn't a {kind}`)
				local m = Catalog.MODELS[name] or levels[name]
				assert(m, `no model {name}`)
				assert(string.find(name, "@1$") ~= nil or served[name], `{name} not served to the client`)
				local f = footprint(m)
				for i = 1, 5 do
					assert(math.abs(f[i] - d[2][i]) < 0.2, `{name} footprint {i}: {d[2][i]} vs the model's {f[i]}`)
				end
				-- Its walls inside its footprint.
				local c = d[3]
				assert(c[1] - c[3] / 2 >= f[1] - 0.2 and c[1] + c[3] / 2 <= f[2] + 0.2, `{name} walls wider than it`)
				assert(c[2] - c[4] / 2 >= f[3] - 0.2 and c[2] + c[4] / 2 <= f[4] + 0.2, `{name} walls deeper than it`)
				assert(c[5] > 0 and c[5] <= f[5], `{name} walls' top`)
			end
		end
	end)

	test("metroedge: one mailbox per home: the lot's own only where the design has none", function()
		-- A mailbox in a model: a box (not a lamp's glow) on a thin post standing on the ground.
		local function hasMailbox(m): boolean
			for _, p in m do
				if type(p) == "table" and type(p[2]) == "number" and math.max(p[9], p[11]) < 0.6 and p[10] > 2.5 and p[10] < 4.6 and p[3] - p[10] / 2 < 1.5 then
					local top = p[3] + p[10] / 2
					for _, q in m do
						local look = type(q) == "table" and Catalog.LOOKS[q[12]]
						if look and look.material ~= "Neon" and math.abs(q[2] - p[2]) < 0.7 and math.abs(q[4] - p[4]) < 0.9 then
							local w, h, d = q[9], q[10], q[11]
							if math.abs(q[3] - h / 2 - top) < 0.6 and math.max(w, d) > 0.6 and math.max(w, d) < 2.2 and math.min(w, d) > 0.4 and h > 0.4 and h < 1.3 then
								return true
							end
						end
					end
				end
			end
			return false
		end
		for kind, list in MetroEdge.DESIGNS do
			local levels = require(`../src/server/Levels/{kind}`)
			for _, d in list do
				local m = Catalog.MODELS[d[1]] or levels[d[1]]
				assert(hasMailbox(m) == (d[4] == true), `{d[1]}: own mailbox {hasMailbox(m)}, marked {d[4] == true}`)
			end
		end
		-- And the lots' mailboxes (shared/SuburbYards) go only to homes without one.
		local mails = 0
		for _, s in SuburbYards.spots(MetroEdge, "winter") do
			for _, p in s.make() do
				if p.n == "MailPost" then
					mails += 1
				end
			end
		end
		local want = 0
		for _, l in MetroEdge.lots() do
			if not l.shop and not l.mail then
				want += 1
			end
		end
		assert(mails == want, `{mails} lot mailboxes for {want} homes without their own`)
	end)

	test("metroedge: homes vary: designs and paint", function()
		local names, painted, homes = {}, 0, 0
		local last = nil
		for _, l in MetroEdge.lots() do
			if not l.shop then
				homes += 1
				names[l.name] = (names[l.name] or 0) + 1
				local paint = MetroEdge.paintOf(l.kind, l.seed, l.name)
				if paint then
					painted += 1
					for from, to in paint do
						assert(string.match(from, "^#%x%x%x%x%x%x$") and string.match(to, "^#%x%x%x%x%x%x$"), `paint {from} -> {to}`)
					end
				end
				-- (Never one design twice in a row: next door, the same side of the street.)
				if last and last.name == l.name and last.fu == l.fu and last.fv == l.fv then
					local d = math.sqrt((last.u - l.u) ^ 2 + (last.v - l.v) ^ 2)
					assert(d > last.along + l.along + 40, `{l.name} twice next door at {l.u},{l.v}`)
				end
				last = l
			end
		end
		local kinds = 0
		for _, n in names do
			kinds += 1
			assert(n < homes * 0.12, "one design takes over")
		end
		assert(kinds >= 25, `only {kinds} designs in use`)
		assert(painted > homes * 0.2, `only {painted} of {homes} painted`)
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
				-- (The world's edge level, or where shared/Landscape's rim stands there, its height.)
				assert(math.abs(h - Landscape.edgeY(x, z)) < 0.5, `edge at {x},{z} is {h}`)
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

	test("metroedge: the ground stays under the highway's deck, and meets its open sides", function()
		local v = Metro.HIGHWAY_FROM
		while v < Metro.V0 - Metro.EDGE do
			-- (Past EXIT_FROM its sides are open: the ground beside it comes up to its edge, from a
			-- little before, outside the suburbs' wall.)
			local reach = if v < Metro.EXIT_FROM - 30 then Metro.HIGHWAY_HALF + 6 else Metro.HIGHWAY_HALF - 0.5
			for u = -reach, reach, 0.5 do
				local x, z = Metro.toWorld(u, v)
				if MetroEdge.inside(x, z) then
					local h = MetroEdge.sample(x, z).h
					local top = Metro.highwayY(v)
					assert(h < top - 1, `ground {h} at {u},{v} pokes up to the deck ({top})`)
				end
			end
			if v > Metro.EXIT_FROM then
				for _, u in { -Metro.HIGHWAY_HALF - 1, Metro.HIGHWAY_HALF + 1, -Metro.HIGHWAY_HALF - 6, Metro.HIGHWAY_HALF + 6 } do
					local h = MetroEdge.sample(Metro.toWorld(u, v)).h
					local top = Metro.highwayY(v)
					assert(h < top and h > top - 0.6, `slip road at {u},{v}: ground {h}, deck {top}`)
				end
			end
			v += 10
		end
	end)

	test("metroedge: drivable: gates, slip roads and the suburb street join up, gently", function()
		local B = MetroEdge.BOX
		local S = MetroEdge.STREET
		-- Every gate's street runs from the city's ground to the suburb street, on asphalt.
		for _, g in MetroEdge.GATES do
			for out = 1, S, 4 do
				local u, v
				if g.alongU then
					u, v = g.at, if g.out < 0 then B.v0 - out else B.v1 + out
				else
					u, v = if g.out < 0 then B.u0 - out else B.u1 + out, g.at
				end
				local x, z = Metro.toWorld(u, v)
				local s = MetroEdge.sample(x, z)
				assert(s.road < 1, `gate street at {u},{v}: {s.road} off its middle`)
				assert(math.abs(s.h - MetroEdge.Y) < 0.2, `gate street at {u},{v} at {s.h}`)
				assert(MetroEdge.reachable(x, z), `gate street at {u},{v} not reachable`)
			end
		end
		-- The suburb street round the city: asphalt all round, level, inside the wall; in front it
		-- runs on into the highway's sides.
		for k = 0, 400 do
			local t = k / 400
			local u = B.u0 + (B.u1 - B.u0) * t
			for _, v in { B.v0 - S, B.v1 + S } do
				if math.abs(u) > Metro.HIGHWAY_HALF + 0.5 then
					local x, z = Metro.toWorld(u, v)
					local s = MetroEdge.sample(x, z)
					assert(s.road < 11, `suburb street at {u},{v}: {s.road}`)
					assert(MetroEdge.reachable(x, z), `suburb street at {u},{v} not reachable`)
					-- (Level, but for the slope up off the highway's sides.)
					if math.abs(u) > 130 then
						assert(math.abs(s.h - MetroEdge.Y) < 0.2, `suburb street at {u},{v} at {s.h}`)
					end
				end
			end
		end
		-- Its slope anywhere it's driven, and the gentle climb off the highway: under 1 in 8.
		for u = Metro.HIGHWAY_HALF + 0.5, 215, 2 do
			for v = Metro.EXIT_FROM + 2, B.v0 - 2, 6 do
				local x, z = Metro.toWorld(u, v)
				if MetroEdge.reachable(x, z) then
					local a = MetroEdge.sample(Metro.toWorld(u, v)).h
					local b = MetroEdge.sample(Metro.toWorld(u + 2, v)).h
					local c = MetroEdge.sample(Metro.toWorld(u, v + 2)).h
					assert(math.abs(b - a) / 2 < 0.125 and math.abs(c - a) / 2 < 0.125, `steep at {u},{v}`)
				end
			end
		end
		-- No lamp stands in a street (gate streets included).
		for _, q in MetroEdge.props() do
			if q.name == "prop:lamp" then
				local s = MetroEdge.sample(q.x, q.z)
				assert(s.road > MetroEdge.STREET_HALF + 0.5, `lamp in the street at {q.x},{q.z}`)
			end
		end
		-- The roadside stop is part of it, the city and the hills aren't.
		assert(MetroEdge.roadside(Metro.toWorld(-100, 9100)) and MetroEdge.reachable(Metro.toWorld(-100, 9100)), "roadside stop")
		assert(not MetroEdge.reachable(Metro.toWorld(0, 9100)), "the highway's deck is the highway")
		assert(not MetroEdge.reachable(Metro.toWorld(0, 10000)), "the city")
		assert(not MetroEdge.reachable(Metro.toWorld(B.u0 - MetroEdge.WALL - 10, 10000)), "the hills")
		assert(not MetroEdge.reachable(Metro.toWorld(-100, Metro.EXIT_FROM - 20)), "before the exits")
	end)

	test("metroedge: every city street runs out to the suburbs, with nothing solid in the way", function()
		-- (Kegan, 2026-12-15: an invisible wall stopped him driving out toward the suburbs; most of
		-- the city's streets used to end in its wall.) Every street end but the corners' and the
		-- highway's is a gate.
		local want = 0
		for _, u in Metro.U_LINES do
			if u > Metro.U0 + 1 and u < Metro.U1 - 1 then
				want += if math.abs(u) > 1 then 2 else 1
			end
		end
		for _, v in Metro.V_LINES do
			if v > Metro.V0 + 1 and v < Metro.V1 - 1 then
				want += 2
			end
		end
		assert(#MetroEdge.GATES == want, `{#MetroEdge.GATES} gates, want {want}`)
		-- Solid pieces: the walls, hedges and other fixed parts, and the houses' and shops' boxes.
		local solids = {}
		for _, list in { Metro.fixed("winter"), MetroEdge.fixed("winter") } do
			for _, p in list do
				if p.solid and p.w and p.d then
					table.insert(solids, { x = p.x, z = p.z, y = p.y, w = p.w, h = p.h, d = p.d, ry = p.ry or 0, n = p.n })
				end
			end
		end
		for _, p in MetroEdge.props() do
			local b = p.box
			if b then
				local c, s = math.cos(p.yaw), math.sin(p.yaw)
				table.insert(solids, { x = p.x + b[1] * c + b[2] * s, z = p.z - b[1] * s + b[2] * c, y = p.y + b[5] / 2, w = b[3], h = b[5], d = b[4], ry = p.yaw, n = p.name })
			end
		end
		local function hit(x, y, z)
			for _, p in solids do
				local c, s = math.cos(p.ry), math.sin(p.ry)
				local dx, dz = x - p.x, z - p.z
				if math.abs(dx * c - dz * s) < p.w / 2 and math.abs(dx * s + dz * c) < p.d / 2 and math.abs(y - p.y) < p.h / 2 then
					return p.n
				end
			end
			return nil
		end
		local B = MetroEdge.BOX
		-- From the city's outer street, out along the gate's street to the suburb street, a car's
		-- width across.
		for _, g in MetroEdge.GATES do
			for out = -60, MetroEdge.STREET, 2 do
				for _, off in { -4, 0, 4 } do
					local u, v
					if g.alongU then
						u, v = g.at + off, if g.out < 0 then B.v0 - out else B.v1 + out
					else
						u, v = if g.out < 0 then B.u0 - out else B.u1 + out, g.at + off
					end
					local x, z = Metro.toWorld(u, v)
					local y = (if out < 0 then Metro.Y else MetroEdge.sample(x, z).h) + 3
					local n = hit(x, y, z)
					assert(n == nil, `gate street at {u},{v} blocked by {n}`)
				end
			end
		end
	end)

	test("metroedge: walls and signs are pieces Roblox can make, and the wall rings the suburbs", function()
		local fixed = MetroEdge.fixed("summer")
		local walls = 0
		for _, p in fixed do
			assert(p.w <= 2048 and p.h <= 2048 and p.d <= 2048, `{p.n} too big`)
			if p.n == "Edge" then
				walls += 1
				assert(p.hidden and p.solid, "the wall is hidden and solid")
				-- Its middle stays out past the houses' back yards (or round the roadside stop).
				local u, v = Metro.toCity(p.x, p.z)
				local d = MetroEdge.boxDist(u, v)
				assert(d > MetroEdge.WALL - 3 or (math.abs(u) <= MetroEdge.ROADSIDE_U + 1 and v < MetroEdge.BOX.v0), `wall piece at {u},{v}`)
				-- And comes down well under the ground by the highway (no gap under it).
				assert(p.y - p.h / 2 < -20, "the wall reaches down")
			end
		end
		assert(walls > 50, `only {walls} wall pieces`)
		-- Every house's and shop's corners and the yard trees stand inside the wall.
		for i, l in MetroEdge.lots() do
			for _, s in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
				local au, av = l.fv, -l.fu
				local a, b = s[1] * l.along, s[2] * l.deep
				local u, v = l.u + au * a + l.fu * b, l.v + av * a + l.fv * b
				assert(MetroEdge.reachable(Metro.toWorld(u, v)), `{l.kind} {i} reaches past the wall at {u},{v}`)
			end
		end
	end)

	test("metroedge: corner parks: real models inside the corners, clear of the street and the houses", function()
		local parks = MetroEdge.parks()
		assert(#parks == 4, "four parks")
		local Catalog = require("../src/shared/Models/Catalog")
		local lots = MetroEdge.lots()
		local S = MetroEdge.STREET
		for _, park in parks do
			local big = 0
			for _, it in park.items do
				local m = Catalog.MODELS and Catalog.MODELS[it.name] or Catalog[it.name]
				assert(m, `no model {it.name}`)
				local f = footprint(m)
				-- Its footprint's corners, turned as placed (yaw about y: model x, z into world).
				local c, s = math.cos(it.yaw), math.sin(it.yaw)
				for _, corner in { { f[1], f[3] }, { f[2], f[3] }, { f[2], f[4] }, { f[1], f[4] } } do
					if it.name ~= "tree@1" then
						local x = it.x + corner[1] * c + corner[2] * s
						local z = it.z - corner[1] * s + corner[2] * c
						local here = MetroEdge.sample(x, z)
						assert(here.road > MetroEdge.WALK + 1, `{park.name} {it.name} on the street`)
						local u, v = Metro.toCity(x, z)
						assert(MetroEdge.boxDist(u, v) > 0, `{park.name} {it.name} in the city`)
						assert(math.abs(here.h - it.y - (MetroEdge.ROOTED[it.name] or 0)) < 0.3, `{park.name} {it.name} on a slope`)
					end
				end
				for _, l in lots do
					local d = math.sqrt((it.u - l.u) ^ 2 + (it.v - l.v) ^ 2)
					assert(d > math.max(l.along, l.deep) + 8, `{park.name} {it.name} in {l.kind}'s lot`)
				end
				if it.name ~= "tree@1" and it.name ~= "bench@1" then
					big += 1
				end
			end
			assert(big >= 3, `{park.name}: only {big} models`)
			-- Inside the street's corner, which is round: no further from the city's corner than its inner sidewalk.
			local d = MetroEdge.boxDist(park.u, park.v)
			assert(d < S - MetroEdge.WALK, `{park.name} out past the street`)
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
	test("metroedge: solid ground beside the highway past the exits fits the ground, with no gaps", function()
		-- (Parts, not Terrain, there: shared/MetroEdge.ground. Their tops on MetroEdge.sample's
		-- heights wherever a car can drive, every spot covered, and the Terrain left out under them.)
		local pieces = MetroEdge.ground("winter")
		assert(#pieces < 1500, `{#pieces} ground pieces`)
		-- A piece's top surface height at (x, z), or nil off it (block turned Ry * Rx * Rz).
		local function topAt(p, x, z)
			local cy, sy = math.cos(p.ry), math.sin(p.ry)
			local cx, sx = math.cos(p.rx or 0), math.sin(p.rx or 0)
			local cz, sz = math.cos(p.rz or 0), math.sin(p.rz or 0)
			local function rot(a, b, c)
				a, b = a * cz - b * sz, a * sz + b * cz
				b, c = b * cx - c * sx, b * sx + c * cx
				a, c = a * cy + c * sy, -a * sy + c * cy
				return a, b, c
			end
			local X1, X2, X3 = rot(1, 0, 0)
			local Y1, Y2, Y3 = rot(0, 1, 0)
			local Z1, Z2, Z3 = rot(0, 0, 1)
			local tx, ty, tz = p.x + Y1 * p.h / 2, p.y + Y2 * p.h / 2, p.z + Y3 * p.h / 2
			local det = X1 * Z3 - Z1 * X3
			local a = ((x - tx) * Z3 - Z1 * (z - tz)) / det
			local c = (X1 * (z - tz) - (x - tx) * X3) / det
			if math.abs(a) <= p.w / 2 and math.abs(c) <= p.d / 2 then
				return ty + X2 * a + Z2 * c
			end
			return nil
		end
		local seed = 7
		local function rnd()
			seed = (seed * 1103515245 + 12345) % 2147483648
			return seed / 2147483648
		end
		local V1 = Metro.V0 - Metro.EDGE
		for _ = 1, 1500 do
			local side = if rnd() < 0.5 then -1 else 1
			local u = side * (Metro.HIGHWAY_HALF + 0.2 + rnd() * (MetroEdge.SOLID_U - Metro.HIGHWAY_HALF - 0.4))
			local v = MetroEdge.SOLID_FROM + 0.2 + rnd() * (V1 - MetroEdge.SOLID_FROM - 0.4)
			local x, z = Metro.toWorld(u, v)
			assert(MetroEdge.solid(x, z), `{u},{v} not solid`)
			local best
			for _, p in pieces do
				if p.n == "HighwayGround" and (p.x - x) ^ 2 + (p.z - z) ^ 2 < 75 ^ 2 then
					local y = topAt(p, x, z)
					if y and (not best or y > best) then
						best = y
					end
				end
			end
			assert(best, `no solid ground at {u},{v}`)
			local h = MetroEdge.sample(x, z).h
			assert(math.abs(best - h) < 0.08, `solid ground at {u},{v}: {best} vs {h}`)
		end
		assert(not MetroEdge.solid(Metro.toWorld(0, MetroEdge.SOLID_FROM - 5)), "before the exits")
		assert(not MetroEdge.solid(Metro.toWorld(MetroEdge.SOLID_U + 5, 9100)), "the cliffs")
		assert(not MetroEdge.solid(Metro.toWorld(0, V1 + 5)), "the city")
	end)

	test("metroedge: the highway's sign boards hang inside their gantry's legs, evenly", function()
		local legs, boards = {}, {}
		for _, p in Metro.fixed("winter") do
			local u, v = Metro.toCity(p.x, p.z)
			if p.n == "GantryLeg" then
				table.insert(legs, { u = u, v = v, w = p.w })
			elseif p.n == "ExitSign" or p.n == "CitySign" then
				table.insert(boards, { u = u, v = v, w = p.w, n = p.n })
			end
		end
		assert(#boards == 3 and #legs == 4, `{#boards} boards, {#legs} legs`)
		for _, name in { "ExitSign", "CitySign" } do
			local edges, v = {}, nil
			for _, b in boards do
				if b.n == name then
					v = b.v
					table.insert(edges, { b.u - b.w / 2, b.u + b.w / 2 })
				end
			end
			for _, l in legs do
				if math.abs(l.v - v) < 0.1 then
					table.insert(edges, { l.u - l.w / 2, l.u + l.w / 2 })
				end
			end
			table.sort(edges, function(a, b)
				return a[1] < b[1]
			end)
			assert(#edges >= 3, `{name}: its legs aren't in line with it`)
			local gap = edges[2][1] - edges[1][2]
			assert(gap > 0.5, `{name}: {gap} from the leg`)
			for i = 2, #edges do
				assert(math.abs(edges[i][1] - edges[i - 1][2] - gap) < 0.01, `{name}: uneven gaps`)
			end
		end
	end)
end
