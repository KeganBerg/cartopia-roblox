--!nocheck
-- Tests for Velora's suburbs up close: the streets' parts (shared/SuburbStreets) run whole round the
-- city, and every home's yard (shared/SuburbYards) keeps to its own ground, clear of its house, its
-- tree, the paths and driveways, the street's lamps and hydrants, and the ways through.

local Metro = require("../src/shared/Metro")
local MetroEdge = require("../src/shared/MetroEdge")
local Streets = require("../src/shared/SuburbStreets")
local Yards = require("../src/shared/SuburbYards")
local Route55 = require("../src/shared/Route55")

local SEASONS = { "winter", "spring", "summer", "fall" }
local SINK = 0.6

-- A piece's reach in its spot's ground plan: { u0, u1, v0, v1 } (turned pieces: the box round them).
local function plan(p)
	local w, d = p.w, p.d
	local lean = math.abs(math.sin(p.rz or 0))
	w = w * math.abs(math.cos(p.rz or 0)) + p.h * lean
	d = d * math.abs(math.cos(p.rx or 0)) + p.h * math.abs(math.sin(p.rx or 0)) * (1 - lean)
	local c, s = math.abs(math.cos(p.ry or 0)), math.abs(math.sin(p.ry or 0))
	local hu, hv = (w * c + d * s) / 2, (w * s + d * c) / 2
	return p.u - hu, p.u + hu, p.v - hv, p.v + hv
end

-- The homes with their yards' pieces.
local function yards(season)
	local out = {}
	local spots = Yards.spots(MetroEdge, season)
	local i = 0
	for _, l in MetroEdge.lots() do
		if not l.shop then
			i += 1
			assert(spots[i].x == l.x and spots[i].z == l.z, "a spot to a home, in order")
			table.insert(out, { l = l, pieces = spots[i].make() })
		end
	end
	return out, spots
end

return function(test)
	test("suburbs: the street, its kerbs and sidewalks run whole round the city", function()
		local parts = Streets.fixed(MetroEdge, "winter")
		assert(#parts < 1000, `{#parts} always-on parts`)
		-- The top over a point: { height, name }.
		local function top(u, v)
			local x, z = Metro.toWorld(u, v)
			local best, name = -math.huge, nil
			for _, p in parts do
				local dx, dz = x - p.x, z - p.z
				if math.abs(dx) + math.abs(dz) < p.w + p.d then
					local c, s = math.cos(p.ry), math.sin(p.ry)
					-- (A kerb leans across its length: from its top's middle, not its own.)
					local lean = p.rz or 0
					local a, b = dx * c - dz * s + math.sin(lean) * p.h / 2, dx * s + dz * c
					if math.abs(a) <= p.w / 2 + 0.01 and math.abs(b) <= p.d / 2 + 0.01 then
						-- (A gate street's tilt: about its own middle, a hair at most.)
						local y = p.y + math.cos(lean) * p.h / 2 - b * math.sin(p.rx or 0) + a * math.tan(lean)
						if y > best then
							best, name = y, p.n
						end
					end
				end
			end
			return best, name
		end
		local B, S, HALF = MetroEdge.BOX, MetroEdge.STREET, MetroEdge.STREET_HALF
		local n = 0
		for _, sd in Streets.sides(MetroEdge) do
			local alongU, line, o, from, to = sd[1], sd[2], sd[3], sd[4], sd[5]
			for t = from + 1, to - 1, 37 do
				if not (alongU and o < 0 and math.abs(t) < MetroEdge.SOLID_U + 12) then
					for _, off in { -HALF + 1, 0, HALF - 1 } do
						local y, name = top(if alongU then t else line + off, if alongU then line + off else t)
						assert(name == "SuburbStreet" and math.abs(y - MetroEdge.Y) < 0.06, `street at {t} off {off}: {name} {y}`)
					end
					local y, name = top(if alongU then t else line + o * (HALF + 3), if alongU then line + o * (HALF + 3) else t)
					assert(name == "SuburbWalk" and math.abs(y - MetroEdge.Y - Streets.CURB) < 0.06, `sidewalk at {t}: {name} {y}`)
					n += 1
				end
			end
			-- And every gate's street, from the city down to it, with nothing raised in its way.
			for _, g in Streets.gatesOn(MetroEdge, sd) do
				for d = 2, S - HALF - 1, 12 do
					local at = line - o * S + o * d
					local want = Metro.Y + (MetroEdge.Y - Metro.Y) * d / (S - HALF)
					for _, off in { -HALF + 1, 0, HALF - 1 } do
						local y, name = top(if alongU then g + off else at, if alongU then at else g + off)
						assert(name == "SuburbStreet" and math.abs(y - want) < 0.12, `gate {g} at {d}: {name} {y}, not {want}`)
					end
				end
			end
		end
		for _, c in { { B.u1, B.v0, -math.pi / 2 }, { B.u1, B.v1, 0 }, { B.u0, B.v1, math.pi / 2 }, { B.u0, B.v0, math.pi } } do
			for k = 0, 40 do
				local a = c[3] + (k + 0.5) / 41 * math.pi / 2
				for _, off in { -HALF + 0.5, 0, HALF - 0.5 } do
					local y, name = top(c[1] + (S + off) * math.cos(a), c[2] + (S + off) * math.sin(a))
					assert(name == "SuburbStreet" and math.abs(y - MetroEdge.Y) < 0.06, `corner: {name} {y}`)
				end
			end
		end
		assert(n > 200)
		-- The kerbs slope from the road up to the sidewalk, on both sides, all the way to the roadside's
		-- junctions with the frontage roads and the highway.
		local V = B.v0 - S
		for _, t in { -2000, -190, -130, 130, 190, 1000 } do
			for _, o in { -1, 1 } do
				local ground = MetroEdge.sample(Metro.toWorld(t, V + o * (HALF + 0.6))).h
				local low, name = top(t, V + o * (HALF + 0.1))
				local high = top(t, V + o * (HALF + Streets.KERB - 0.1))
				assert(name == "SuburbKerb", `no kerb at {t}: {name}`)
				assert(low - ground < 0.25 and high - ground > 0.3 and high - low > 0.1, `kerb at {t} side {o}: {low - ground} to {high - ground}`)
			end
		end
		for _, o in { -1, 1 } do
			assert(select(2, top(o * 54, V + HALF + 3)) == nil, "a sidewalk across a frontage road's mouth")
		end
	end)

	test("suburbs: the Terrain stays under the streets' parts and level with the yards", function()
		for _, l in MetroEdge.lots() do
			local wx, wz = Metro.toWorld(l.u + l.fu * (l.deep + 10), l.v + l.fv * (l.deep + 10))
			if not l.shop then
				assert(MetroEdge.bed(l.x, l.z, MetroEdge.sample(l.x, l.z).road) == 0, "a yard pressed down")
				local road = MetroEdge.sample(wx, wz).road
				assert(road < MetroEdge.WALK, `the sidewalk is in front of {l.name}: {road}`)
			end
		end
		local x, z = Metro.toWorld(1000, MetroEdge.BOX.v0 - MetroEdge.STREET)
		assert(MetroEdge.bed(x, z, 0) == MetroEdge.BED, "none under the street")
	end)

	test("suburbs: every home design says where its paths and driveways are", function()
		for _, list in MetroEdge.DESIGNS do
			for _, d in list do
				local f = Yards.FRONTS[d[1]]
				assert(f, `no front for {d[1]}`)
				assert(#f.walks + #f.drives > 0, `{d[1]}: no way in`)
				assert(f.edge <= d[2][4] + 0.8, `{d[1]}: its plot's front past its footprint`)
				local all = {}
				for _, w in f.walks do
					table.insert(all, w)
				end
				for _, w in f.drives do
					table.insert(all, w)
				end
				for i, a in all do
					assert(a[1] - a[2] / 2 > d[2][1] - 0.6 and a[1] + a[2] / 2 < d[2][2] + 0.6, `{d[1]}: a path off its plot`)
					for j = i + 1, #all do
						local b = all[j]
						assert(math.abs(a[1] - b[1]) >= (a[2] + b[2]) / 2 - 0.05, `{d[1]}: paths on each other`)
					end
				end
			end
		end
	end)

	test("suburbs: yards keep to their own ground, clear of the house and its tree", function()
		local kinds = {}
		for _, season in SEASONS do
			local list = yards(season)
			local total = 0
			for _, y in list do
				local l = y.l
				local walk = l.deep + 5
				local tree = MetroEdge.treeSide(l)
				local names = {}
				total += #y.pieces
				assert(#y.pieces < 330, `{l.name}: {#y.pieces} pieces`)
				for _, p in y.pieces do
					assert(p.w > 0.04 and p.h > 0.04 and p.d > 0.04, `{p.n} too thin: {p.w} {p.h} {p.d}`)
					local u0, u1, v0, v1 = plan(p)
					local far = if p.n == "Driveway" or p.n == "FrontPath" then 0.6 else 0.3
					assert(v1 <= walk + far, `{l.name}: {p.n} over the sidewalk ({v1} past {walk})`)
					assert(v0 >= l.back - 0.6, `{l.name}: {p.n} behind its back fence`)
					assert(u0 >= -l.lo - 1.1 and u1 <= l.hi + 1.1, `{l.name}: {p.n} over its side ({u0}..{u1} in {-l.lo}..{l.hi})`)
					-- (Not through its house's walls.)
					local c = l.core
					local cu0, cu1, cv0, cv1 = c[1] - c[3] / 2, c[1] + c[3] / 2, c[2] - c[4] / 2, c[2] + c[4] / 2
					assert(u1 < cu0 + 0.05 or u0 > cu1 - 0.05 or v1 < cv0 + 0.05 or v0 > cv1 - 0.05, `{l.name}: {p.n} through the house`)
					if tree ~= 0 and p.n ~= "FenceBoards" and not string.find(p.n, "^Fence") and not string.find(p.n, "^Picket") and p.n ~= "YardHedge" then
						local tu, tv = tree * (l.hi - 5.5), l.back + 5.5
						assert(u1 < tu - 1.5 or u0 > tu + 1.5 or v1 < tv - 1.5 or v0 > tv + 1.5, `{l.name}: {p.n} in the tree`)
					end
					assert(p.y + p.h * math.abs(math.cos(p.rz or 0)) * math.abs(math.cos(p.rx or 0)) / 2 + (p.w / 2) * math.abs(math.sin(p.rz or 0)) > SINK, `{l.name}: {p.n} buried`)
					names[p.n] = true
				end
				for _, n in { "ShedWalls", "SwingBeam", "PatioSlab", "TrampolineRim", "WoodStack", "KennelWalls", "BedSoil", "PoolWall", "LinePost", "HoopPole", "MailPost" } do
					if names[n] then
						kinds[n] = (kinds[n] or 0) + 1
					end
				end
			end
			assert(total / #list < 130, `{total / #list} pieces a yard`)
		end
		for _, n in { "ShedWalls", "SwingBeam", "PatioSlab", "TrampolineRim", "WoodStack", "KennelWalls", "BedSoil", "PoolWall", "LinePost", "HoopPole", "MailPost" } do
			assert((kinds[n] or 0) > 60, `{n} in only {kinds[n] or 0} yards`)
		end
	end)

	test("suburbs: nothing stands on the driveways, paths or the ways through", function()
		local small = {}
		for _, q in MetroEdge.props() do
			if q.name == "prop:lamp" or q.name == "prop:hydrant" or q.name == "tree@1" or q.name == "pine@1" then
				local u, v = Metro.toCity(q.x, q.z)
				table.insert(small, { u, v, q.name })
			end
		end
		for _, y in yards("winter") do
			local l = y.l
			for _, p in y.pieces do
				if p.n == "Driveway" or p.n == "FrontPath" then
					local u0, u1, v0 = plan(p)
					for _, q in small do
						local du, dv = q[1] - l.u, q[2] - l.v
						if math.abs(du) + math.abs(dv) < 90 then
							local a, b = du * l.fv - dv * l.fu, du * l.fu + dv * l.fv
							assert(a < u0 - 0.5 or a > u1 + 0.5 or b < v0 or b > l.deep + 10.5, `{q[3]} on {l.name}'s {p.n}`)
						end
					end
					for _, o in y.pieces do
						if o.solid and o ~= p and o.n ~= "Driveway" and o.n ~= "FrontPath" then
							local a0, a1, b0, b1 = plan(o)
							local _, _, _, v1 = plan(p)
							assert(a1 < u0 + 0.05 or a0 > u1 - 0.05 or b1 < v0 or b0 > v1, `{l.name}: {o.n} across its {p.n}`)
						end
					end
				end
			end
		end
	end)

	test("suburbs: the greens by the gates stay off the streets and the yards", function()
		local greens = Yards.greens(MetroEdge)
		assert(#greens > 50, `{#greens} greens`)
		for _, g in greens do
			assert(g.a1 > g.a0 + 12 and #g.trees >= 1)
			for _, t in g.trees do
				local x, z = Metro.toWorld(t[1], t[2])
				assert(MetroEdge.sample(x, z).road > MetroEdge.WALK + 4, "a green's tree in the street")
				for _, l in MetroEdge.lots() do
					local du, dv = t[1] - l.u, t[2] - l.v
					local a, b = du * l.fv - dv * l.fu, du * l.fu + dv * l.fv
					if not l.shop and b > l.back and b < l.deep then
						assert(a < -l.lo - 1.5 or a > l.hi + 1.5, `a green's tree in {l.name}'s yard`)
					end
				end
			end
		end
	end)

	test("suburbs: a fence all round the end, open only for the roadside stop and the old road", function()
		local ends = Yards.ends(MetroEdge)
		local gaps = 0
		for i, e in ends do
			local n = ends[i % #ends + 1]
			local gap = math.sqrt((n[1] - e[3]) ^ 2 + (n[2] - e[4]) ^ 2)
			if gap > 0.1 then
				gaps += 1
				local mu, mv = (n[1] + e[3]) / 2, (n[2] + e[4]) / 2
				assert(Route55.inside(mu, mv, 40) or math.abs(mu) < 1, `a {gap}-stud hole in the end fence at {mu}, {mv}`)
			end
			-- (Inside the hidden wall, and past the last yard.)
			local x, z = Metro.toWorld(e[1], e[2])
			assert(MetroEdge.sample(x, z).road > MetroEdge.WALK + 20)
		end
		assert(gaps <= 2, `{gaps} holes`)
		assert(Yards.END < MetroEdge.WALL - 5)
	end)
end
