-- shared/SnowSkiers: the people on Snowcrest Peaks' runs and lifts.
return function(test)
	local Snow = require("../src/shared/Snowcrest")
	local Skiers = require("../src/shared/SnowSkiers")
	local Lifts = require("../src/shared/SnowLifts")
	local Slopes = require("../src/shared/SnowSlopes")
	local Runs = require("../src/shared/SnowRuns")

	-- Everything standing up by the runs, turned to stand on its own axes, in squares of 32 studs.
	local grid = {}
	local function key(x, z)
		return math.floor(x / 32) * 100000 + math.floor(z / 32)
	end
	for _, name in { "SnowTown", "SnowPlaces", "SnowLifts", "SnowSlopes", "SnowWoods" } do
		for _, sp in require("../src/shared/" .. name).spots("winter") do
			local c, s = math.cos(sp.yaw or 0), math.sin(sp.yaw or 0)
			for _, p in sp.pieces or sp.make() do
				-- (The lift path's edges are ankle-high ridges of soft snow: skis go through them.)
				if not (p.w and p.h) or p.n == "PathBank" then
					continue
				end
				local x, z = sp.x + p.u * c + p.v * s, sp.z - p.u * s + p.v * c
				local up = p.rz and math.abs(math.abs(p.rz) - math.pi / 2) < 0.05
				local w, h, d = if up then p.h else p.w, if up then p.w else p.h, p.d
				if p.tree then
					w, d = 3, 3 -- (its trunk; the boughs are over your head)
				end
				local y = sp.y - 0.6 + p.y
				local a = (sp.yaw or 0) + (p.ry or 0)
				local tilt = math.abs(p.rx or 0) + (if up then 0 else math.abs(p.rz or 0))
				if tilt > 0.05 then
					-- (A leaning one: only its middle, or a long thin one would fill half the hill.)
					local m = math.min(w, d)
					w, d = m, m
				end
				local o = { n = p.n, kind = sp.kind, x = x, z = z, c = math.cos(a), s = math.sin(a), hw = w / 2, hd = d / 2, bottom = y - h / 2, top = y + h / 2, round = p.s == "Ball" or up }
				local r = math.sqrt(w * w + d * d) / 2 + 2
				for gx = math.floor((x - r) / 32), math.floor((x + r) / 32) do
					for gz = math.floor((z - r) / 32), math.floor((z + r) / 32) do
						local k = gx * 100000 + gz
						grid[k] = grid[k] or {}
						table.insert(grid[k], o)
					end
				end
			end
		end
	end
	local function gap(p, x, z)
		local dx, dz = x - p.x, z - p.z
		if p.round then
			return math.sqrt(dx * dx + dz * dz) - math.max(p.hw, p.hd)
		end
		local a, b = math.abs(dx * p.c - dz * p.s) - p.hw, math.abs(dx * p.s + dz * p.c) - p.hd
		return math.sqrt(math.max(a, 0) ^ 2 + math.max(b, 0) ^ 2) + math.min(math.max(a, b), 0)
	end

	test("snowskiers: they keep to the snow and ski through nothing", function()
		local bad = {}
		for _, o in Skiers.LIST do
			local T = Skiers.round(o.hill)
			local last = ""
			for t = 0, T, 0.12 do
				local s = Skiers.at(o, t, true)
				if s.mode ~= "ski" and s.mode ~= "walk" and s.mode ~= "wait" then
					continue
				end
				local f = Snow.sample(s.x, s.z).h + Runs.kicker(Snow.frame(s.x, s.z))
				local hit = nil
				for _, p in grid[key(s.x, s.z)] or {} do
					local d = gap(p, s.x, s.z)
					if p.top <= s.y + 0.7 and p.top > f and d <= 0 then
						f = p.top
					end
					if p.top > s.y + 0.9 and p.bottom < s.y + 5.2 and d < 0.8 then
						hit = `{p.kind}'s {p.n}`
					end
				end
				-- (Off the end of the Magic Carpet is a step down.)
				local C = Slopes.CARPET
				local ex, ez = C.frame.x + math.sin(C.frame.yaw) * C.len, C.frame.z + math.cos(C.frame.yaw) * C.len
				local step = if o.hill == "bunny" and (s.x - ex) ^ 2 + (s.z - ez) ^ 2 < 16 then 1.3 else 0.5
				if math.abs(f - s.y) > step then
					hit = hit or string.format("the ground %.2f under", s.y - f)
				end
				if hit and hit ~= last then
					local u, v = Snow.frame(s.x, s.z)
					table.insert(bad, `{o.hill} {o.id} at {math.round(u)},{math.round(v)}: {hit}`)
				end
				last = hit or ""
			end
		end
		assert(#bad == 0, `{#bad}: {table.concat(bad, "; ", 1, math.min(#bad, 80))}`)
	end)

	-- (Studio, 2026-12-26: Devil's Drop's skiers walked over the summit's bare rock.)
	test("snowskiers: off the runs they walk on easy ground", function()
		for _, o in Skiers.LIST do
			local px, pz, ph = nil, nil, 0
			for t = 0, Skiers.round(o.hill), 0.25 do
				local s = Skiers.at(o, t, true)
				if s.mode ~= "walk" then
					px = nil
					continue
				end
				local h = Snow.sample(s.x, s.z).h
				if px then
					local d = math.sqrt((s.x - px) ^ 2 + (s.z - pz) ^ 2)
					local u, v = Snow.frame(s.x, s.z)
					assert(d < 0.3 or math.abs(h - ph) / d < 0.7, string.format("%s %d climbs a cliff at %d, %d: %.1f in %.1f", o.hill, o.id, u, v, h - ph, d))
				end
				px, pz, ph = s.x, s.z, h
			end
		end
	end)
	test("snowskiers: they move smoothly the whole way round", function()
		for _, o in Skiers.LIST do
			local T = Skiers.round(o.hill)
			local dt = 1 / 10
			local p = Skiers.at(o, 1000)
			for t = 1000 + dt, 1000 + T, dt do
				local s = Skiers.at(o, t)
				local d = math.sqrt((s.x - p.x) ^ 2 + (s.z - p.z) ^ 2 + (s.y - p.y) ^ 2) / dt
				assert(d < 62, string.format("%s %d jumps %.1f studs/s (%s to %s, %.1f s in)", o.hill, o.id, d, p.mode, s.mode, t - 1000))
				if s.mode == p.mode and s.mode ~= "lift" then
					local turn = math.abs((s.yaw - p.yaw + math.pi) % (2 * math.pi) - math.pi)
					assert(turn < 0.6, string.format("%s %d turns %.2f in a tenth of a second (%s, %.1f s in)", o.hill, o.id, turn, s.mode, t - 1000))
				end
				p = s
			end
		end
	end)

	test("snowskiers: on a lift they're sat in its chair, one to a seat", function()
		local rode = 0
		for t = 0, 200, 1.7 do
			local taken = {}
			for _, o in Skiers.LIST do
				local s = Skiers.at(o, t)
				if s.mode ~= "lift" then
					continue
				end
				local lift = if o.hill == "devil" then "gondola" else "chair"
				local k = `{lift} {s.car} {o.seat}`
				assert(not taken[k], `two in {k}`)
				taken[k] = true
				assert(Skiers.sits(lift, s.car, o.seat, t))
				if s.hop == 1 then
					rode += 1
					local x, y, z = Lifts.car(lift, s.car, t)
					assert(math.sqrt((s.x - x) ^ 2 + (s.z - z) ^ 2) < 4 and s.y < y, `off their chair at {t}`)
				else
					local e = if s.y < 200 then "bottom" else "top"
					local x, _, z = Lifts.car(lift, s.car, t)
					local a, b = Lifts.stand(lift, e, e == "top")
					local wx, wz = Lifts.toWorld(lift, a, b)
					assert(math.sqrt((x - wx) ^ 2 + (z - wz) ^ 2) < 14, `the chair's not there yet: {math.sqrt((x - wx) ^ 2 + (z - wz) ^ 2)}`)
				end
			end
		end
		assert(rode > 100)
	end)

	test("snowskiers: nobody shares a place on the runs", function()
		for t = 0, 400, 0.5 do
			local at = {}
			for _, o in Skiers.LIST do
				local s = Skiers.at(o, t)
				if s.mode == "ski" then
					for _, q in at do
						assert(math.sqrt((q[1] - s.x) ^ 2 + (q[2] - s.z) ^ 2) > 2, `{o.id} and {q[3]} in one place at {t}`)
					end
					table.insert(at, { s.x, s.z, o.id })
				end
			end
		end
		assert(Slopes.CARPET.len > 50)
	end)
end
