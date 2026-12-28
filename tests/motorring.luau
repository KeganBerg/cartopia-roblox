--!nocheck
-- Tests for the Ring Gallery as a road (shared/MotorRing): the way round is one smooth loop with nothing
-- in it, Pip can't be caught by driving after him or by dropping shutters at random, but always by
-- closing one ahead of him and one behind, and the Sunrise Run has a way through the shade.

local M = require("../src/shared/MotorMuseum")
local Halls = require("../src/shared/MotorHalls")
local Ring = require("../src/shared/MotorRing")

local GOES = 45 -- studs a second the fire engine manages round there

return function(test)
	test("motor ring: one smooth loop inside the gallery, and near() finds the way back to it", function()
		local pa, pl, pda, pdl = Ring.at(0)
		assert(pa == 0 and pda == 1)
		for s = 0.5, Ring.LEN + 0.5, 0.5 do
			local a, l, da, dl = Ring.at(s)
			assert(math.abs(math.sqrt((a - pa) ^ 2 + (l - pl) ^ 2) - 0.5) < 0.01, `a jump at {s}`)
			assert(da * pda + dl * pdl > 0.999, `a corner at {s}`)
			assert(M.hallAt(a, l) == "ring", `out of the gallery at {s}`)
			for _, off in { -Ring.HALF, 0, Ring.HALF } do
				local x, y = Ring.at(s, off)
				local s1, o1 = Ring.near(x, y)
				assert(math.abs(Ring.gap(s, s1)) < 0.1 and math.abs(o1 - off) < 0.1, `near({s}, {off}): {s1}, {o1}`)
			end
			pa, pl, pda, pdl = a, l, da, dl
		end
	end)

	test("motor ring: nothing stands on the drive but Pip's own stand", function()
		local solid = {}
		for _, p in Halls.building() do
			local tall = if p.s == "Cylinder" then p.w else p.h
			if p.solid and p.n ~= "Floor" and p.tag ~= "pipstand" and p.y - tall / 2 < M.P + 6 and p.y + tall / 2 > M.P + 0.5 then
				local w, d = p.w / 2, p.d / 2
				if p.s == "Cylinder" then
					w, d = p.h / 2, p.d / 2
				end
				table.insert(solid, { n = p.n, a = p.u, l = p.v, w = w, d = d, c = math.cos(p.ry or 0), s = math.sin(p.ry or 0) })
			end
		end
		for s = 0, Ring.LEN, 2 do
			-- (The front gallery has its desk, sofa and pumps along the inner side.)
			local _, front = Ring.at(s)
			for _, off in { if front > 80 then -1.5 else -6, 0, 6 } do
				local a, l = Ring.at(s, off)
				for _, b in solid do
					local x, z = a - b.a, l - b.l
					assert(math.abs(x * b.c - z * b.s) > b.w + 3 or math.abs(x * b.s + z * b.c) > b.d + 3, `{b.n} at {s // 1}, {off}`)
				end
			end
		end
	end)

	test("motor ring: where the sun sends the car to the outer side, no bench is in its way", function()
		for i, p in Ring.SUNS do
			if p.from < 0 and p.to < 15 or p.from == -15 then
				for s = p.s - p.half - 14, p.s + p.half + 14, 2 do
					local a, l = Ring.at(s, 7)
					for _, b in M.BENCHES do
						local deep, wide = if b.da == 0 then b.l - l else b.a - a, if b.da == 0 then b.a - a else b.l - l
						assert(math.abs(deep) > 1.4 + 4.5 or math.abs(wide) > 4.5 + 2, `sun {i}: a bench at {b.a}, {b.l}`)
					end
				end
			end
		end
	end)

	test("motor ring: every shutter has a plate each side, and a car can go round them all", function()
		assert(#Ring.SHUTTERS == 4 and #Ring.PLATES == 8)
		for _, p in Ring.PLATES do
			local a, l = Ring.at(p.s, p.off)
			assert(M.hallAt(a, l) == "ring")
			assert(Ring.plateAt(p.s, p.off) == p)
			assert(Ring.plateAt(p.s, -p.off * 1.3) == nil, "no way round it")
		end
		local shut = {}
		assert(Ring.press(shut, 1, 0) and not Ring.press(shut, 1, 1) and Ring.press(shut, 2, 2))
		assert(Ring.down(shut, 1, 0.5) == 0 and Ring.down(shut, 1, 3) == 1)
		Ring.press(shut, 3, 4)
		assert(shut[1] == nil and shut[2] and shut[3], "three at once")
		Ring.tire(shut, 10, 13)
		assert(shut[2] == nil and shut[3])
	end)

	-- Somebody driving the fire engine: brain(state) says which way, and which plates to cross.
	local function chase(catch, brain, limit)
		local C = Ring.CATCHES[catch]
		local e = { s = 0, dir = 1, v = 0, turned = -5 }
		local pip = Ring.pip(Ring.LEN * 0.4)
		local shut = {}
		local t, dt = 0, 1 / 30
		while t < limit do
			t += dt
			Ring.tire(shut, C.hold, t)
			local plates, dir = brain(e, pip, shut, t)
			if dir ~= e.dir and t - e.turned > 4 then
				e.dir, e.v, e.turned = dir, 0, t -- (a stop and a turn round)
			end
			local wall = Ring.shutAhead(shut, e.s, e.dir, t)
			e.v = math.min(GOES, e.v + 24 * dt)
			if wall < 14 then
				e.v = 0
			end
			local off = 0
			for _, p in Ring.PLATES do
				if math.abs(Ring.gap(e.s, p.s)) < 25 then
					off = if plates[p.shutter] then p.off else -p.off * 1.3
				end
			end
			e.s = (e.s + e.dir * e.v * dt) % Ring.LEN
			local on = Ring.plateAt(e.s, off)
			if on then
				Ring.press(shut, on.shutter, t)
			end
			Ring.step(pip, shut, e.s, off, C.speed, t, dt)
			assert(pip.s == pip.s and math.abs(pip.off) < 9)
			if Ring.boxed(shut, pip.s, t) then
				return t
			end
			assert(math.abs(Ring.gap(e.s, pip.s)) > 3 or t < pip.slip + 1 or math.abs(off - pip.off) > 3, `he was run down at {t}`)
		end
		return nil
	end

	test("motor ring: driving after Pip never catches him, plates or no plates", function()
		for catch = 1, 3 do
			assert(not chase(catch, function() return {}, 1 end, 90), "caught with nothing shut")
			assert(not chase(catch, function() return { true, true, true, true }, 1 end, 90), "caught by crossing every plate")
		end
	end)

	test("motor ring: a shutter ahead of him and one behind him always does it", function()
		for catch = 1, 3 do
			-- Drop one, go on round to the last stretch before it, and drop that when he's in there.
			local first
			local took = chase(catch, function(e, pip, shut, t)
				if first and not shut[first] then
					first = nil
				end
				if not first then
					for k in shut do
						first = k
					end
				end
				if not first then
					return { true, true, true, true }, 1
				end
				-- (The last stretch, going on round: from the shutter before `first` to it.)
				local before = (first - 2) % 4 + 1
				local a, b = Ring.SHUTTERS[before], Ring.SHUTTERS[first]
				local inside = Ring.ahead(a, pip.s) < Ring.ahead(a, b)
				return { [before] = inside }, 1
			end, 150)
			assert(took, `catch {catch}: never`)
			assert(took > 6 and took < 120, `catch {catch}: {took}`)
		end
	end)

	test("motor ring: the Sunrise Run has a way through, stopping in the shade for the clouds", function()
		for i, s in Ring.CHECKS do
			for t = 0, 30, 0.5 do
				assert(not Ring.sunny(s, 0, t), `checkpoint {i} is in the sun`)
			end
		end
		local function drive(t0, careful)
			local s, t, dt, sunnyFor, stones = Ring.CHECKS[1], t0, 1 / 20, 0, 0
			local v, off = 0, 0
			while s < Ring.LEN - 2 do
				t += dt
				if t - t0 > 200 then
					return nil, stones
				end
				local want, to = 42, off
				if careful then
					for i, p in Ring.SUNS do
						local d = Ring.gap(s, p.s)
						if d > -p.half - 2 and d < 34 then
							if p.off <= 0 then
								to = if p.from > -10 then p.from - 4 else p.to + 4
							elseif d > p.half + 1 and Ring.sunAt(i, t + math.max(0, d - p.half) / 30 + 0.3) > 0.3 then
								want = math.max(0, (d - p.half - 4) * 1.6)
							end
						end
					end
				end
				v += math.clamp(want - v, -60 * dt, 26 * dt)
				off += math.clamp(to - off, -14 * dt, 14 * dt)
				s += v * dt
				if Ring.sunny(s, off, t) then
					sunnyFor += dt
				else
					sunnyFor = 0
				end
				if sunnyFor > Ring.STONE then
					stones, sunnyFor = stones + 1, 0
				end
			end
			return t - t0, stones
		end
		for t0 = 0, 12, 1.5 do
			local took, stones = drive(t0, true)
			assert(took and stones == 0, `from {t0}: {took}, {stones} stones`)
			assert(took > Ring.SUNRISE_LEAST and took < 75, `from {t0}: {took}`)
		end
	end)
end
