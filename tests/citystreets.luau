-- shared/CityStreets: the street grids the city traffic (client/WorldLife) and people
-- (client/CityLife) share in Meridian City and Downtown Highvale, and their traffic lights.
return function(test)
	local CityStreets = require("../src/shared/CityStreets")
	local Metro = require("../src/shared/Metro")
	local Landscape = require("../src/shared/Landscape")
	local Downtown = require("../src/shared/Downtown")

	test("citystreets: the lights never let both ways go, and every crossing cycles through all three", function()
		local seen = { x = {}, z = {} }
		for k = 0, CityStreets.CYCLE * 20 - 1 do
			local t = k / 20
			local x, z = CityStreets.light("x", t), CityStreets.light("z", t)
			assert(x == "red" or z == "red", `both ways not red at {t}`)
			seen.x[x], seen.z[z] = true, true
			-- Time left before it changes: it really changes then, not before.
			for _, axis in { "x", "z" } do
				local left = CityStreets.left(axis :: any, t)
				assert(left > 0 and left <= CityStreets.CYCLE, `{axis} left {left} at {t}`)
				local now = CityStreets.light(axis :: any, t)
				if left > 0.06 then
					assert(CityStreets.light(axis :: any, (t + left - 0.05) % CityStreets.CYCLE) == now, `{axis} changed early at {t}`)
				end
			end
		end
		for _, axis in { "x", "z" } do
			assert(seen[axis].green and seen[axis].yellow and seen[axis].red, `{axis} misses a colour`)
		end
	end)

	test("citystreets: people only step out as the traffic going their way gets the green, with time to cross", function()
		for _, axis in { "x", "z" } do
			for k = 0, CityStreets.CYCLE * 20 - 1 do
				local t = k / 20
				local since = CityStreets.walking(axis :: any, t)
				if since and since < CityStreets.WALK_START then
					assert(CityStreets.light(axis :: any, t) == "green", "starts on green")
					-- A stroll (4.6 studs a second) over the street from kerb to kerb (WAIT each side of
					-- the middle) before the cross traffic's light turns green.
					local over = t + 2 * (CityStreets.KERB + 2) / 4.6
					for q = t, over, 0.05 do
						local other = if axis == "x" then "z" else "x"
						assert(CityStreets.light(other :: any, q % CityStreets.CYCLE) == "red", `{axis} walkers meet {other} traffic at {q}`)
					end
				end
			end
		end
	end)

	test("citystreets: both cities' grids, lights inside them only, parks", function()
		local M, H = CityStreets.MERIDIAN, CityStreets.HIGHVALE
		assert(#M.xs == #Metro.U_LINES and #M.zs == #Metro.V_LINES, "Meridian's streets")
		assert(#H.xs == #Landscape.CITY_LINES, "Highvale's streets")
		for _, d in { M, H } do
			for k = 2, #d.xs do
				assert(d.xs[k] > d.xs[k - 1], "ascending")
			end
			local lit = 0
			for i = 1, #d.xs do
				for j = 1, #d.zs do
					if CityStreets.lit(d, i, j) then
						lit += 1
						assert(CityStreets.litAt(d, d.xs[i], d.zs[j]), "litAt agrees")
					end
				end
			end
			assert(lit == (#d.xs - 2) * (#d.zs - 2), `{d.name}: {lit} crossings with lights`)
			-- Round trip through the world.
			local x, z = CityStreets.toWorld(d, d.xs[2] + 7, d.zs[3] - 11)
			local lx, lz = CityStreets.toLocal(d, x, z)
			assert(math.abs(lx - d.xs[2] - 7) < 1e-6 and math.abs(lz - d.zs[3] + 11) < 1e-6, "toLocal undoes toWorld")
			assert(CityStreets.at(x, z) == d, `{d.name} found at its own street`)
		end
		local mx, mz = Metro.toWorld(Metro.U_LINES[3], Metro.V_LINES[2])
		local lx, lz = CityStreets.toLocal(M, mx, mz)
		assert(math.abs(lx - Metro.U_LINES[3]) < 1e-6 and math.abs(lz - Metro.V_LINES[2]) < 1e-6, "Meridian's frame is Metro's")
		local parks = 0
		for _ in M.parks do
			parks += 1
		end
		assert(parks == #Metro.parks() and parks > 0, "Meridian's parks")
		assert(not CityStreets.walkable(H, #H.xs - 1, #H.zs - 1), "Highvale Square is walked round only on its far sides")
	end)

	test("citystreets: the lights' lamps sit on both cities' light boxes", function()
		-- Meridian: a crossing spot's Signal pieces are at the poles' corners at the lamps' heights.
		local function check(pieces: { any }, lens: number, frameY: number, label: string)
			local found = 0
			for _, p in pieces do
				if p.n == "Signal" then
					found += 1
					-- (Along Meridian's race boulevard the poles stand further out across it: CityStreets.pole.)
					local wide = math.abs(math.abs(p.v) - CityStreets.POLE - Metro.RACE.extra) < 1e-6
					assert(math.abs(math.abs(p.u) - CityStreets.POLE) < 1e-6 and (math.abs(math.abs(p.v) - CityStreets.POLE) < 1e-6 or wide), `{label}: lamp off the pole`)
					local y = frameY + p.y
					local ok = false
					for _, h in CityStreets.LAMPS :: any do
						if math.abs(lens + h - y) < 1e-6 then
							ok = true
						end
					end
					assert(ok, `{label}: lamp at {y}`)
					assert(p.m ~= "Neon", `{label}: lenses are unlit (client/CityLife lights them)`)
				elseif p.n == "LightBox" then
					assert(math.abs(p.w / 2 - CityStreets.BOX) < 1e-6, `{label}: box size`)
				end
			end
			return found
		end
		local n = 0
		for _, s in Metro.spots("summer") do
			if s.tall == 0 then
				n += check(s.pieces, CityStreets.MERIDIAN.lens, s.y - 0.6, "meridian")
			end
		end
		assert(n > 0, "Meridian has lights")
		n = 0
		for _, s in Downtown.spots(Landscape, "summer") do
			n += check(s.pieces, CityStreets.HIGHVALE.lens, s.y - 0.6, "highvale")
		end
		assert(n > 0, "Highvale has lights")
	end)

	test("citystreets: a car left in a city parks at the kerb, clear of the city's own parked cars", function()
		-- Meridian's parked cars and Highvale's (shared/Metro.props, shared/Downtown.props).
		local parked: { [string]: { { number } } } = { meridian = {}, highvale = {} }
		for _, p in Metro.props() do
			if p.name == "car" then
				local x, z = CityStreets.toLocal(CityStreets.MERIDIAN, p.x, p.z)
				table.insert(parked.meridian, { x, z })
			end
		end
		for _, p in Downtown.props(Landscape) do
			if p.name == "car" then
				table.insert(parked.highvale, { p.x, p.z })
			end
		end
		assert(#parked.meridian > 100 and #parked.highvale > 10, "the cities park cars")
		for _, d in CityStreets.ALL do
			local tried = 0
			for i = 1, #d.xs - 1 do
				for j = 1, #d.zs - 1 do
					local cx, cz, hx, hz = CityStreets.block(d, i, j)
					for _, off in { { 0.3, 0.97 }, { -0.7, -0.96 }, { 0.98, 0.1 }, { -0.95, -0.55 } } do
						local x, z, along, dir = CityStreets.parking(d, cx + off[1] * hx, cz + off[2] * hz)
						tried += 1
						assert(dir == 1 or dir == -1, "faces along the street")
						-- 11 from the nearer street's middle, on the right of the way it faces.
						local sx, sz = math.huge, math.huge
						for _, l in d.xs do
							sx = math.min(sx, math.abs(x - l))
						end
						for _, l in d.zs do
							sz = math.min(sz, math.abs(z - l))
						end
						local fromMiddle = if along == "z" then sx else sz
						-- (In Meridian, in an empty sidewalk bay where its block has one: shared/Metro.bays.)
						local bay = d == CityStreets.MERIDIAN and math.abs(fromMiddle - (Metro.STEP / 2 - Metro.BAY_CAR)) < 1e-6
						-- (Further out along Meridian's race boulevard, as wide again as its kerbs stand back.)
						local wide = d == CityStreets.MERIDIAN and math.abs(fromMiddle - 11 - Metro.RACE.extra) < 1e-6
						assert(bay or wide or math.abs(fromMiddle - 11) < 1e-6, `{d.name}: parked {fromMiddle} from the middle`)
						for _, q in parked[d.name] do
							local gap = if along == "z" then math.abs(q[2] - z) else math.abs(q[1] - x)
							local across = if along == "z" then math.abs(q[1] - x) else math.abs(q[2] - z)
							assert(not (across < 4 and gap < 13), `{d.name}: parked on top of the city's car at {q[1]},{q[2]}`)
						end
					end
				end
			end
			assert(tried > 0, "tried")
		end
	end)
end
