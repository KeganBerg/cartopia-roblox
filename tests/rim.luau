--!nocheck
-- The rim: the natural wall of mountains round the world's edge (shared/Landscape.rim) and the
-- cliffs round Velora's suburbs (shared/MetroEdge), with hidden walls at their feet.
local Landscape = require("../src/shared/Landscape")
local MetroEdge = require("../src/shared/MetroEdge")
local Metro = require("../src/shared/Metro")
local GoldenKeys = require("../src/shared/GoldenKeys")
local SideQuests = require("../src/shared/SideQuests")
local Places = require("../src/shared/Places")
local Signposts = require("../src/shared/Signposts")
local FarmProps = require("../src/shared/FarmProps")

return function(test)
	local R = Landscape.REACH
	-- Points round the world's edge, from inside: { x, z, nx, nz } (outward), every 40 studs.
	local function round(): { { number } }
		local out = {}
		for side = 0, 3 do
			local ang = side * math.pi / 2
			local nx, nz = math.cos(ang), math.sin(ang)
			local tx, tz = -nz, nx
			for t = -R + 20, R - 20, 40 do
				table.insert(out, { nx * R + tx * t, nz * R + tz * t, nx, nz })
			end
		end
		return out
	end

	test("rim: a sheer cliff right round the world, too high to climb, except by the highway", function()
		local walls = Landscape.rimWall()
		assert(#walls > 300, `{#walls} wall pieces`)
		local open = 0
		for _, p in round() do
			local x, z, nx, nz = p[1], p[2], p[3], p[4]
			-- (The square's corners lie behind the rim's rounded corners: the next test's wall.)
			if math.min(math.abs(x), math.abs(z)) > R - 900 then
				continue
			end
			-- Walk in from the edge: the land must rise at least 120 over the first 600 studs in,
			-- and somewhere rise 60 within 30 studs (a cliff, not a slope), unless it's the corner
			-- by the highway out to Velora City, where the city's outskirts carry the cliffs.
			local cornerS = Landscape.cornerAlong(x, z)
			local hi, sheer, base = -math.huge, 0, Landscape.sample(x - nx * 640, z - nz * 640).h
			for d = 2, 640, 4 do
				local h = Landscape.sample(x - nx * d, z - nz * d).h
				hi = math.max(hi, h)
				local h2 = Landscape.sample(x - nx * (d + 30), z - nz * (d + 30)).h
				sheer = math.max(sheer, h - h2)
			end
			if cornerS < 480 then
				open += 1
				continue
			end
			-- (Narrower and lower behind Highvale, where the outskirts' cliffs rise past the edge.)
			assert(hi - base > (if cornerS > 2100 then 100 else 60), `no mountain behind {x},{z}: {hi} over {base}`)
			if cornerS > 2100 then
				assert(sheer > 60, `no cliff behind {x},{z} ({sheer})`)
			end
		end
		assert(open < 30, `{open} open spots along the edge`)
	end)

	test("rim: the hidden wall stands at the cliff's foot, in one unbroken chain", function()
		local walls = Landscape.rimWall()
		local gaps = 0
		for k = 1, #walls do
			local a, b = walls[k], walls[k % #walls + 1]
			if (a[3] - b[1]) ^ 2 + (a[4] - b[2]) ^ 2 > 1 then
				gaps += 1
			end
			-- Its middle: the ground just in front is the scree (low), just behind it the face rises.
			local mx, mz = (a[1] + a[3]) / 2, (a[2] + a[4]) / 2
			-- (Outward: across the piece, away from the world's middle.)
			local dx, dz = a[3] - a[1], a[4] - a[2]
			local len = math.sqrt(dx * dx + dz * dz)
			local ox, oz = dz / len, -dx / len
			if ox * mx + oz * mz < 0 then
				ox, oz = -ox, -oz
			end
			-- (Where it crosses the Sundown Gap's canyon it stops at the canyon's floor: the canyon's own
			-- walls carry on from its ends, along its sides; the canyon's walls stand in for the cliff.)
			local nearRoad, _, kind = Landscape.road(mx, mz)
			if kind == Landscape.SUNDOWN and nearRoad < Landscape.SUNDOWN_CANYON + 130 then
				continue
			end
			-- (Likewise across Whitepine Pass's gorge by the +x/-z corner.)
			if kind == Landscape.WHITEPINE and nearRoad < Landscape.WHITEPINE_GORGE + 130 then
				continue
			end
			local before = Landscape.sample(mx - ox * 6, mz - oz * 6).h
			local after = Landscape.sample(mx + ox * 30, mz + oz * 30).h
			assert(after - before > 40, `wall at {mx},{mz} isn't at a cliff ({before} -> {after})`)
		end
		-- Three gaps: where it stops by the -x/-z corner (Highvale, the highway, the outskirts' cliffs),
		-- across the Sundown Gap's canyon floor by the +x/+z corner, and across Whitepine Pass's gorge
		-- floor by the +x/-z corner.
		assert(gaps == 3, `{gaps} gaps in the rim's wall`)
	end)

	test("rim: Velora's suburbs end at a cliff right past their hidden wall", function()
		local B = MetroEdge.BOX
		for k = 0, 400 do
			local a = k / 400 * 2 * math.pi
			-- Round the city's ground at WALL (the corners rounded like MetroEdge.fixed's).
			local cu = math.clamp(math.cos(a) * 1e5, B.u0, B.u1)
			local cv = math.clamp(math.sin(a) * 1e5, B.v0, B.v1)
			local u, v = cu + math.cos(a) * MetroEdge.WALL, cv + math.sin(a) * MetroEdge.WALL
			if v < B.v0 and math.abs(u) < MetroEdge.ROADSIDE_U + 40 then
				continue
			end
			local x, z = Metro.toWorld(u, v)
			if not MetroEdge.inside(x, z) then
				continue
			end
			local h0 = MetroEdge.sample(x, z).h
			local x2, z2 = Metro.toWorld(u + math.cos(a) * 50, v + math.sin(a) * 50)
			local h1 = MetroEdge.sample(x2, z2).h
			assert(h1 - h0 > 60, `no cliff past the suburbs' wall at {u},{v}: {h0} -> {h1}`)
		end
	end)

	test("rim: everything players are sent to stands in front of the cliffs", function()
		local Desert = require("../src/shared/Desert")
		local Snowcrest = require("../src/shared/Snowcrest")
		local LostValley = require("../src/shared/LostValley")
		local Blackgull = require("../src/shared/Blackgull")
		local function clear(what: string, x: number, z: number)
			-- (Out past the world's edge in the Sundown Badlands: on the desert's own drivable ground.)
			if math.max(math.abs(x), math.abs(z)) > Landscape.REACH and Desert.near(x, z, 0) then
				assert(Desert.reachable(x, z), `{what} at {x},{z} is on the desert's high ground`)
				return
			end
			-- (Or in Snowcrest Peaks: on its own drivable ground.)
			if math.max(math.abs(x), math.abs(z)) > Landscape.REACH and Snowcrest.near(x, z, 0) then
				assert(Snowcrest.reachable(x, z), `{what} at {x},{z} is on Snowcrest's mountains`)
				return
			end
			-- (Or in the Lost Valley behind the cliffs: inside its own wall.)
			if LostValley.near(x, z, 0) then
				assert(LostValley.reachable(x, z), `{what} at {x},{z} is in the Lost Valley's cliffs`)
				return
			end
			-- (Or out at Blackgull Prison, on its landing, road or island.)
			if Blackgull.OPEN and Blackgull.near(x, z, 0) then
				assert(Blackgull.reachable(x, z), `{what} at {x},{z} is in Blackgull's cliffs`)
				return
			end
			assert(not Landscape.inRock(x, z, 4), `{what} at {x},{z} is in the rim's rock`)
		end
		for _, k in GoldenKeys.LIST do
			local x, _, z = GoldenKeys.at(k)
			clear("golden key", x, z)
		end
		for _, q in SideQuests.LIST do
			for i = 1, #q.steps do
				local x, _, z = SideQuests.target(q, i)
				-- (Velora City stands on its own ground, out past the rim: tests/cityquests.)
				-- (Station 13 is far under the land, and only the subway goes there: tests/stationthirteen.)
				-- (Halloran's Lab is inside the rock on purpose, past its own door: tests/clifflab.)
				if x and q.id ~= "station13" and not Metro.inside(x, z) and not (q.id == "clifflab" and i > 1) then
					clear(`side quest {q.id} step {i}`, x, z)
				end
			end
		end
		for _, p in Places.LIST do
			local s = Places.spot(p.id)
			-- (Velora City stands on its own ground: the motor museum is at its front.)
			if s and not Metro.inside(s.x, s.z) then
				clear(`place {p.id}`, s.x, s.z)
			end
		end
		for _, s in Signposts.all() do
			clear("signpost", s.x, s.z)
		end
		for _, f in Landscape.FARMS do
			assert(Landscape.rim(f.x, f.z) < 2, `farm {f.seed} under the rim`)
		end
	end)
	test("rim: four camps at the cliffs' foot, level, clear of roads and farms, each a place", function()
		assert(#Landscape.CAMPS == 4, `{#Landscape.CAMPS} camps`)
		local kinds = {}
		for _, c in Landscape.CAMPS do
			kinds[c.kind] = true
			local W, D, B = Landscape.CAMP_W, Landscape.CAMP_D, Landscape.CAMP_BACK
			local function at(u: number, v: number): (number, number)
				return c.x + c.ax * u + c.ox * v, c.z + c.az * u + c.oz * v
			end
			-- Level across the pad.
			for u = -W / 2, W / 2, 10 do
				for v = -D / 2, B - 2, 10 do
					local x, z = at(u, v)
					-- (Up to the cliff's foot, which wanders in and out a little along it.)
					if not Landscape.inRock(x, z, 2) then
						local h = Landscape.sample(x, z).h
						assert(math.abs(h - c.y) < 0.3, `{c.kind} pad at {u},{v} is {h}, not {c.y}`)
					end
				end
			end
			-- The cliff right behind it.
			local bx, bz = at(0, B + 40)
			assert(Landscape.sample(bx, bz).h - c.y > 60, `no cliff behind {c.kind}`)
			-- Clear of roads and farms, in front of the hidden wall.
			local s = Landscape.sample(c.x, c.z)
			assert(s.road > D, `{c.kind} by a road ({s.road})`)
			assert((s.yard or math.huge) > D, `{c.kind} by a farm`)
			assert(not Landscape.inRock(c.x, c.z, B - 15), `{c.kind} in the rock`)
			-- Its pieces stand on its pad (the mine's mouth reaches into the cliff), in a sane count.
			local pieces = FarmProps.camp(c.kind, c.name, c.seed, "winter")
			local near = 0
			for _, p in pieces do
				if p.lod ~= "mid" then
					near += 1
				end
				assert(math.abs(p.u) < W / 2 + 2, `{c.kind} {p.n} off its pad at u {p.u}`)
				-- (The quarry's benches are cut back into the cliff: Landscape.quarryCut.)
				local cut = p.n == "MouthRock" or p.n == "BenchStone" or string.find(p.n, "^Mine") ~= nil or p.n == "Rail" or p.n == "Sleeper"
				assert(p.v > -D / 2 and p.v < B + (if cut then 40 else 10), `{c.kind} {p.n} off its pad at v {p.v}`)
				-- Nothing stands in the rock, but the mine's mouth and the quarry's cut set into it.
				local x, z = at(p.u, p.v)
				if not cut and not string.find(p.n, "^Mine") and p.n ~= "Lintel" and p.n ~= "Board" then -- (MineDark, MinePost, MineSign)
					local r = math.max(p.w, p.d) / 2
					assert(not Landscape.inRock(x, z, -r), `{c.kind} {p.n} in the cliff at {p.u},{p.v}`)
				end
			end
			assert(near < 420, `{c.kind}: {near} pieces`)
			assert(Places.at(c.x, c.z) ~= nil, `{c.kind} isn't a place`)
		end
		assert(kinds.ranger and kinds.lookout and kinds.stargazer and kinds.quarry, "missing a camp")
	end)
end
