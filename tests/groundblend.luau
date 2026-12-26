--!nocheck
-- Ground blending ("texture splatting", 2026-12-25): shared/GroundBlend.desert over the desert's
-- materials and shared/Landscape.material's worn edges in the countryside. Roads stay road, the
-- dunes and the salt pan stay as drawn, the cliffs are red rock with only broad drifts of sand.
local Landscape = require("../src/shared/Landscape")
local Desert = require("../src/shared/Desert")
local GroundBlend = require("../src/shared/GroundBlend")

return function(test)
	local function at(x: number, z: number): (string, any, number)
		local s = Desert.sample(x, z)
		local dx = Desert.sample(x + 4, z).h - Desert.sample(x - 4, z).h
		local dz = Desert.sample(x, z + 4).h - Desert.sample(x, z - 4).h
		local slope = math.sqrt(dx * dx + dz * dz) / 8
		return GroundBlend.desert(x, z, s, slope, "winter"), s, slope
	end

	test("groundblend: the desert's roads stay asphalt", function()
		local n = 0
		for u = -6, 6, 3 do
			for v = 9300, 9900, 50 do
				local x, z = Desert.toWorld(u, v)
				local s = Desert.sample(x, z)
				if s.road < Landscape.ROAD_HALF - 1 and s.h >= Desert.FLOOR_Y - 4 then
					n += 1
					assert(at(x, z) == "Asphalt", `not asphalt on the road at u {u} v {v}`)
				end
			end
		end
		assert(n > 20, `only {n} road samples`)
	end)

	test("groundblend: the Dune Sea stays sand and the salt pan stays salt", function()
		for u = -800, 800, 160 do
			local x, z = Desert.toWorld(u, Desert.DUNES_V + 400)
			local m = at(x, z)
			local fu, fv = Desert.frame(x, z)
			if Desert.dune(x, z, fu, fv) > 1 then
				assert(m == "Sand", `dune at u {u} is {m}`)
			end
		end
		local S = Desert.SALT
		local x, z = Desert.toWorld(S.u, S.v)
		assert(at(x, z) == "Salt", "the salt pan's middle isn't salt")
	end)

	test("groundblend: the cliffs over the Sundown Gap are red rock, sand only in broad drifts", function()
		local rock, sand = 0, 0
		for u = -400, 400, 16 do
			for v = 8700, 9100, 16 do
				local x, z = Desert.toWorld(u, v)
				local m, s, slope = at(x, z)
				if s.h > Desert.FLOOR_Y + 40 then
					if m == "Sand" then
						sand += 1
					elseif m == "Sandstone" or m == "Limestone" then
						rock += 1
					end
				end
			end
		end
		assert(rock > 50, `only {rock} rock samples up on the cliffs`)
		assert(sand < rock * 0.4, `{sand} sand vs {rock} rock up on the cliffs`)
	end)

	test("groundblend: worn earth along the countryside's road verges, never on the road", function()
		-- (Across the Farm Loop's east side, every 40 studs along it.)
		local worn, verge = 0, 0
		for z = -4000, 4000, 40 do
			for x = Landscape.FARM_LOOP - 40, Landscape.FARM_LOOP + 40, 2 do
				local s = Landscape.sample(x, z)
				local m = Landscape.material(x, z, s, 0, "summer")
				if s.road < Landscape.ROAD_HALF - 1 then
					assert(m ~= "Mud" and m ~= "Ground", `worn earth on the road at {x}, {z}`)
				elseif s.road > Landscape.SHOULDER and s.road < Landscape.SHOULDER + 4 then
					verge += 1
					if m == "Mud" or m == "Ground" or m == "Sand" then
						worn += 1
					end
				end
			end
		end
		assert(verge > 100, `only {verge} verge samples`)
		assert(worn > verge * 0.1 and worn < verge * 0.95, `{worn} of {verge} verge samples worn`)
	end)

	test("groundblend: in winter the field strips and furrows don't rule lines across the snow", function()
		local grass, strip, mud, plough = 0, 0, 0, 0
		for x = 5000, 6000, 6 do
			for z = -2000, -1000, 6 do
				local kind = Landscape.fieldKind(x, z)
				local s = Landscape.sample(x, z)
				if s.road < Landscape.SHOULDER + Landscape.WORN + 4 or (s.yard and s.yard < 12) then
					continue
				end
				local m = Landscape.material(x, z, s, 0, "winter")
				if kind == "margin" then
					strip += 1
					if m == "Grass" then grass += 1 end
				elseif kind == "plough" then
					plough += 1
					if m == "Mud" then mud += 1 end
				end
			end
		end
		assert(strip > 100, `only {strip} strip samples`)
		assert(grass == 0, `{grass} of {strip} winter strip samples still bare grass`)
		assert(plough > 100, `only {plough} ploughed samples`)
		assert(mud == 0, `{mud} of {plough} winter ploughed samples are bare mud`)
	end)

	test("groundblend: a farmyard in winter is part snowed over, its drive by the road clear", function()
		local snow, bare = 0, 0
		for _, f in Landscape.FARMS do
			for du = -60, 60, 10 do
				for dv = -50, 50, 10 do
					local x, z = f.x + du, f.z + dv
					local s = Landscape.sample(x, z)
					if s.yard and s.yard < 3 and s.road > Landscape.SHOULDER + 14 then
						local m = Landscape.material(x, z, s, 0, "winter")
						if m == "Snow" then snow += 1 else bare += 1 end
						assert(Landscape.material(x, z, s, 0, "summer") ~= "Snow", "snow in a summer yard")
					end
				end
			end
		end
		local share = snow / (snow + bare)
		assert(share > 0.35 and share < 0.85, `{share} of the yards under snow`)
	end)

	test("groundblend: the rim's cliff faces are banded rock, snow-capped only in winter", function()
		local seen = { winter = {}, summer = {} } :: any
		local n = 0
		for y = 10, 140, 4 do
			for z = -1700, -1100, 12 do
				n += 1
				for season, count in seen do
					local m = Landscape.cliffRock(5910, y, z, season)
					count[m] = (count[m] or 0) + 1
				end
			end
		end
		assert(seen.summer.Slate > n * 0.15 and seen.summer.Rock > n * 0.3, "summer: not banded")
		assert(seen.winter.Snow > n * 0.1 and seen.winter.Snow < n * 0.6, `{seen.winter.Snow} of {n} snowy`)
		assert(not seen.summer.Snow, "snow on the cliffs in summer")
	end)

	test("groundblend: red cliffs are sandstone with pale bands that run on along the face", function()
		local pale, n, breaks = 0, 0, 0
		for y = 20, 200, 4 do
			local last = nil
			for x = 6400, 7200, 4 do
				local m = Landscape.redCliff(x, y, 8600)
				n += 1
				if m == "Limestone" then pale += 1 else assert(m == "Sandstone", m) end
				if last and last ~= m then breaks += 1 end
				last = m
			end
		end
		assert(pale > n * 0.1 and pale < n * 0.4, `{pale} of {n} pale`)
		-- (Short streaks and single voxels read as yellow dots: a change of stone is rare along a course.)
		assert(breaks < n * 0.03, `{breaks} breaks in {n}: the bands are in bits`)
	end)

	test("groundblend: in winter snow lies up to a country road's asphalt, no brick verge", function()
		local seen = 0
		for x = 5400, 5600, 3 do
			for z = 1700, 1900, 3 do
				local s = Landscape.sample(x, z)
				if s.road > Landscape.ROAD_HALF and s.road < Landscape.SHOULDER + Landscape.WORN and not (s.yard and s.yard < 12) then
					seen += 1
					local m = Landscape.material(x, z, s, 0, "winter")
					assert(m == "Snow", `{m} beside the road at {x}, {z}`)
				end
			end
		end
		assert(seen > 100, `only {seen} samples`)
	end)
end
