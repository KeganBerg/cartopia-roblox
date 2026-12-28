--!nocheck
-- The streets a race runs down (shared/RaceCourse), kept clear of traffic while it's on.
local RaceCourse = require("../src/shared/RaceCourse")
local CityStreets = require("../src/shared/CityStreets")
local SR = require("../src/shared/StoryRace")

local NET = { name = "grid", width = 28, xs = { 0, 300, 600, 900 }, zs = { 0, 300, 600, 900 } }

return function(test)
	test("racecourse: the stretches raced down, out to the crossings at their ends", function()
		-- From mid-block on z = 300, along x to 600, then up z to 750.
		local c = RaceCourse.build(NET, { { 150, 305 }, { 600, 305 }, { 594, 750 } })
		assert(RaceCourse.on(c, "x", 300, 100) and RaceCourse.on(c, "x", 300, 590), "the first street, the start's whole block")
		assert(not RaceCourse.on(c, "x", 300, 700), "not past the corner")
		assert(RaceCourse.on(c, "z", 600, 700) and RaceCourse.on(c, "z", 600, 890) and not RaceCourse.on(c, "z", 600, 200), "the second")
		assert(not RaceCourse.on(c, "z", 300, 310), "not a street it only crosses")
	end)

	test("racecourse: green the way the racer comes, red across", function()
		local c = RaceCourse.build(NET, { { 150, 305 }, { 600, 305 }, { 594, 750 } }).crossings
		assert(c["300,300"].x and not c["300,300"].z, "straight over")
		assert(c["600,300"].x and not c["600,300"].z, "at the corner: green the way it comes in")
		assert(c["600,600"].z and not c["600,600"].x, "and on up the next street")
		assert(not c["0,300"].x and not c["0,300"].z, "behind the start: red to everyone")
		assert(c["900,300"] == nil, "off the course: its own lights")
	end)

	test("racecourse: a line off the roads, or on a bridge over them, holds nothing", function()
		assert(RaceCourse.build(NET, { { 100, 150 }, { 250, 150 } }) == nil, "through a block")
		assert(RaceCourse.build(NET, { { 0, 300, true }, { 900, 300, true } }) == nil, "over them")
	end)

	test("racecourse: every story race in the city holds the crossings all round it", function()
		local d = CityStreets.MERIDIAN
		local net = { name = d.name, width = d.kerb * 2, xs = d.xs, zs = d.zs }
		for _, r in SR.LIST do
			if r.where then
				continue
			end
			local line = { { r.box.x, r.box.z } }
			for _, cp in r.cps do
				table.insert(line, { cp[1], cp[3] })
			end
			for k, p in line do
				local x, z = CityStreets.toLocal(d, p[1], p[2])
				line[k] = { x, z }
			end
			local c = RaceCourse.build(net, line)
			assert(c, `{r.id}: no course`)
			-- Everywhere the rival drives is on it.
			for k = 1, #r.path, 5 do
				local x, z = CityStreets.toLocal(d, r.path[k][1], r.path[k][2])
				local on = false
				for key, list in c.roads do
					local along, road = string.sub(key, 1, 1), tonumber(string.sub(key, 2))
					local s, off = if along == "x" then x else z, if along == "x" then z - road else x - road
					if math.abs(off) < d.kerb + 2 and RaceCourse.on(c, along, road, s, d.kerb) then
						on = true
					end
				end
				assert(on or z < d.zs[1], `{r.id}: off the held streets at {math.floor(x)}, {math.floor(z)}`)
			end
		end
	end)

	test("racecourse: the lights hold for the race, then carry on", function()
		local d = CityStreets.MERIDIAN
		local x, z = d.xs[4], d.zs[4]
		CityStreets.course = { [d.name] = { [`{x},{z}`] = { x = true, z = false } } }
		for t = 0, 30 do
			local a, b = CityStreets.show(d, x, z, t)
			assert(a == "green" and b == "red")
		end
		CityStreets.course = {}
		local seen = {}
		for t = 0, 30 do
			seen[(CityStreets.show(d, x, z, t))] = true
		end
		assert(seen.green and seen.red, "back to the cycle")
	end)
end
