--!nocheck
-- Build-your-own tracks (shared/TrackKit): pieces, saving, the lap walk and its line.
local TrackKit = require("../src/shared/TrackKit")

return function(test)
	test("trackkit: sample oval is a whole lap", function()
		local p = TrackKit.sample()
		local w = TrackKit.walk(p)
		assert(w.closed and w.problem == nil, `walk: {w.problem}`)
		assert(#w.steps == #p, "every piece driven once")
		local line = TrackKit.line(p, w)
		-- 2 x (4 + 3) straights of 80 + 4 quarter circles of radius 40.
		local want = 14 * 80 + 4 * (math.pi / 2 * 40)
		assert(math.abs(line.length - want) < 2, `length {line.length} vs {want}`)
		-- Continuous: neighbouring points close together.
		for i = 1, #line.points do
			local a, b = line.points[i], line.points[i % #line.points + 1]
			assert(math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) <= TrackKit.STEP + 0.5, `gap at {i}`)
		end
	end)

	test("trackkit: encode and decode round trip", function()
		local p = TrackKit.sample()
		local s = TrackKit.encode(p)
		assert(#s == #p * 4)
		local back = TrackKit.decode(s)
		assert(back and #back == #p)
		for i, q in back do
			assert(q.k == p[i].k and q.x == p[i].x and q.z == p[i].z and q.r == p[i].r)
		end
		assert(TrackKit.decode("zz") == nil and TrackKit.decode("Q000") == nil and TrackKit.decode(5) == nil)
		assert(TrackKit.decode(string.rep("s000", TrackKit.MAX_PIECES + 1)) == nil)
	end)

	test("trackkit: valid catches overlaps, two starts, outside the grid", function()
		local p = TrackKit.sample()
		assert(TrackKit.valid(p))
		local q = table.clone(p)
		table.insert(q, { k = "straight", x = 7, z = 5, r = 0 })
		assert(not TrackKit.valid(q))
		q = table.clone(p)
		table.insert(q, { k = "start", x = 0, z = 0, r = 0 })
		assert(not TrackKit.valid(q))
		q = table.clone(p)
		table.insert(q, { k = "wide", x = 15, z = 15, r = 0 })
		assert(not TrackKit.valid(q))
	end)

	test("trackkit: open end and loose pieces found", function()
		local p = TrackKit.sample()
		table.remove(p, 3)
		local w = TrackKit.walk(p)
		assert(not w.closed and w.problem == "open" and w.open)
		p = TrackKit.sample()
		table.insert(p, { k = "straight", x = 0, z = 0, r = 0 })
		w = TrackKit.walk(p)
		assert(w.closed and w.problem == "loose" and w.loose[#p])
		-- Scenery isn't loose.
		p = TrackKit.sample()
		table.insert(p, { k = "trees", x = 0, z = 0, r = 0 })
		assert(TrackKit.raceable(p))
	end)

	test("trackkit: one-way pieces must be driven their way", function()
		-- The oval round the other way is still a lap...
		local p = TrackKit.sample()
		p[1].r = 3
		assert(TrackKit.raceable(p))
		-- ...but not with a jump in it pointing the first way round.
		p = TrackKit.sample()
		for i = #p, 1, -1 do
			if p[i].z == 5 and (p[i].x == 7 or p[i].x == 8) then
				table.remove(p, i)
			end
		end
		table.insert(p, { k = "jump", x = 7, z = 5, r = 1 })
		assert(TrackKit.raceable(p), "jump the right way")
		p[1].r = 3
		local w = TrackKit.walk(p)
		assert(not w.closed and w.problem == "wrongway", `{w.problem}`)
	end)

	test("trackkit: every piece kind fits a straight run in every turn", function()
		-- Each road kind placed in a lap made of straights and curves must close the loop with
		-- the run before it and after it in each of its turns where its ends line up.
		for _, k in TrackKit.KINDS do
			for _, pass in k.passes do
				-- The path's ends meet the square edges its enter/exit name.
				local T = TrackKit.TILE
				local first, last = pass.path[1], pass.path[#pass.path]
				local ax, az = TrackKit.segAt(first, 0)
				local bx, bz = TrackKit.segAt(last, 1)
				local ex = pass.enter[1] * T - TrackKit.DIR[pass.enter[3]][1] * T / 2
				local ez = pass.enter[2] * T - TrackKit.DIR[pass.enter[3]][2] * T / 2
				local ox = pass.exit[1] * T + TrackKit.DIR[pass.exit[3]][1] * T / 2
				local oz = pass.exit[2] * T + TrackKit.DIR[pass.exit[3]][2] * T / 2
				assert(math.abs(ax - ex) < 0.01 and math.abs(az - ez) < 0.01, `{k.id} enters at {ax},{az} not {ex},{ez}`)
				assert(math.abs(bx - ox) < 0.01 and math.abs(bz - oz) < 0.01, `{k.id} leaves at {bx},{bz} not {ox},{oz}`)
				-- Headings match at both ends.
				local _, _, dx0, dz0 = TrackKit.segAt(first, 0)
				local _, _, dx1, dz1 = TrackKit.segAt(last, 1)
				assert(math.abs(dx0 - TrackKit.DIR[pass.enter[3]][1]) < 0.01 and math.abs(dz0 - TrackKit.DIR[pass.enter[3]][2]) < 0.01, `{k.id} enter heading`)
				assert(math.abs(dx1 - TrackKit.DIR[pass.exit[3]][1]) < 0.01 and math.abs(dz1 - TrackKit.DIR[pass.exit[3]][2]) < 0.01, `{k.id} exit heading`)
				-- The path stays on its own squares.
				for _, seg in pass.path do
					for f = 0, 1, 0.05 do
						local x, z = TrackKit.segAt(seg, f)
						local cx, cz = math.floor(x / T + 0.5), math.floor(z / T + 0.5)
						local ok = false
						for _, c in k.cells do
							if c[1] == cx and c[2] == cz then
								ok = true
							end
						end
						assert(ok or math.abs(x / T + 0.5 - math.floor(x / T + 0.5)) < 0.02 or math.abs(z / T + 0.5 - math.floor(z / T + 0.5)) < 0.02, `{k.id} path leaves its squares at {x},{z}`)
					end
				end
			end
		end
	end)

	test("trackkit: ramps up and down, cross becomes a bridge", function()
		-- A figure of eight: the oval's bottom straight runs through a cross the right side's
		-- detour comes back over, one level up.
		local p = TrackKit.sample()
		-- Replace the right side straights: ramp up, straight, then a ramp back down.
		for i = #p, 1, -1 do
			if p[i].x == 10 and p[i].k == "straight" then
				table.remove(p, i)
			end
		end
		table.insert(p, { k = "ramp", x = 10, z = 6, r = 0 })
		table.insert(p, { k = "straight", x = 10, z = 7, r = 0 })
		table.insert(p, { k = "ramp", x = 10, z = 8, r = 2 })
		local w = TrackKit.walk(p)
		assert(w.closed and w.problem == nil, `walk {w.problem}`)
		local line = TrackKit.line(p, w)
		local top = 0
		for _, pt in line.points do
			top = math.max(top, pt.y)
		end
		assert(math.abs(top - TrackKit.LEVEL) < 0.01, `top {top}`)
		-- A ramp that never comes down doesn't meet the start.
		p[#p].r = 0
		w = TrackKit.walk(p)
		assert(not w.closed and w.problem == "height", `{w.problem}`)
	end)

	test("trackkit: nearest and checkpoints", function()
		local p = TrackKit.sample()
		local w = TrackKit.walk(p)
		local line = TrackKit.line(p, w)
		local x, y, z = TrackKit.at(line, 100)
		local d, s = TrackKit.nearest(line, x, y, z)
		assert(d < 0.5 and s and math.abs(s - 100) < 2, `nearest {d} {s}`)
		local cps = TrackKit.checkpoints(line, 2)
		assert(#cps >= 8 and #cps % 2 == 0)
		local grid = TrackKit.grid(line)
		assert(#grid == 6)
		for _, g in grid do
			local dd = TrackKit.nearest(line, g.x, g.y, g.z)
			assert(dd < TrackKit.HALF - 4, "grid slot on the asphalt")
		end
	end)

	test("trackkit: stages apart and found again", function()
		for i = 1, TrackKit.STAGES do
			local x, _, z = TrackKit.stage(i)
			local size = TrackKit.GRID * TrackKit.TILE
			assert(TrackKit.stageAt(x + size / 2, z + size / 2) == i)
			assert(TrackKit.onStages(x + 5, z + 5))
		end
		assert(TrackKit.stageAt(0, 0) == nil and not TrackKit.onStages(0, 0))
	end)
	test("trackkit: a jump throws a car onto the far ramp from wherever it leaves the lip", function()
		local J, g = TrackKit.JUMP, 196.2
		local land = J.crest + 10
		for _, case in { { 55, J.lip }, { 55, 60 }, { 95, J.lip }, { 55, 50 } } do
			local speed, from = case[1], case[2]
			local up = TrackKit.jumpThrow(speed, g, from)
			local t = (land - from) / speed
			local y = TrackKit.jumpHeight(from) + up * t - 0.5 * g * t * t
			assert(math.abs(y - TrackKit.jumpHeight(land)) < 0.01, `lands on the ramp from {from} at {speed}: {y}`)
		end
	end)
	test("trackkit: a car's pose rides the jump and the loop smoothly", function()
		local p = TrackKit.sample()
		-- The straights at x = 10, z = 6..7 become a jump; x = 5, z = 6..7 a loop.
		local keep = {}
		for _, q in p do
			if not ((q.x == 10 or q.x == 5) and (q.z == 6 or q.z == 7)) then
				table.insert(keep, q)
			end
		end
		local function try(jr: number, lr: number)
			local list = table.clone(keep)
			table.insert(list, { k = "jump", x = 10, z = 6, r = jr })
			table.insert(list, { k = "loop", x = 5, z = 6, r = lr })
			local w = TrackKit.walk(list)
			return w.closed and list, w
		end
		local list, w
		for _, jr in { 0, 2 } do
			for _, lr in { 0, 2 } do
				if not list then
					list, w = try(jr, lr)
				end
			end
		end
		assert(list, "a closed track with a jump and a loop")
		local line = TrackKit.line(list, w)
		local last = nil
		local high, upside = 0, false
		for s = 0, line.length, 1 do
			local feet, fwd, up = TrackKit.pose(line, s, 3)
			high = math.max(high, feet[2])
			if up[2] < -0.9 then
				upside = true
			end
			assert(math.abs(fwd[1] ^ 2 + fwd[2] ^ 2 + fwd[3] ^ 2 - 1) < 1e-3, "unit heading")
			if last then
				local d = math.sqrt((feet[1] - last[1]) ^ 2 + (feet[2] - last[2]) ^ 2 + (feet[3] - last[3]) ^ 2)
				assert(d < 5, `smooth at {s}: {d}`)
			end
			last = feet
		end
		assert(upside and high > TrackKit.LOOP_R * 1.8, `round the loop {high}`)
	end)
end
