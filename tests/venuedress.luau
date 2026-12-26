--!nocheck
-- Race venue dressing spots (shared/VenueDress, drawn by client/VenueDress): the crowd stands where
-- the web game's fans do, on both sides, half of it on a phone; the beach's umbrellas and palms and
-- the desert's saguaros come from the web game's own random numbers (RaceVenues.tsx), so they match
-- its spots over the venue's whole dressed length (len + DRESS), not just to the finish line.
local VD = require("../src/shared/VenueDress")

return function(test)
	local function near(a: number, b: number): boolean
		return math.abs(a - b) < 1e-6
	end

	test("venuedress: the web game's random numbers", function()
		local r = VD.rand(5)
		-- (rand(5) in RaceVenues.tsx: s = s * 16807 % 2147483647, then (s - 1) / 2147483646.)
		assert(near(r(), (5 * 16807 - 1) / 2147483646), "first number")
	end)

	test("venuedress: 90 fans on both sides, about half on a phone, all off the street", function()
		local fans = VD.fans(1000)
		assert(#fans == 90, `{#fans} fans`)
		assert(#VD.fans(1000, 2) == 46, "phone crowd") -- (23 of the 45 pairs)
		local left, right = 0, 0
		for _, f in fans do
			assert(math.abs(f.x) > 16, `a fan on the street at x {f.x}`)
			if f.x < 0 then
				right += 1
			else
				left += 1
			end
		end
		assert(left > 30 and right > 30, `{left} / {right} a side`)
	end)

	test("venuedress: Sunset Boardwalk's spots match the web's over its dressed length", function()
		-- (Worked out with the web game's own Beach for len 100 + DRESS 150.)
		local b = VD.beach(1000)
		assert(#b.umbrellas == 79, `{#b.umbrellas} umbrellas`)
		assert(#b.palms == 69, `{#b.palms} palms`)
		assert(math.abs(b.umbrellas[#b.umbrellas].z - 2883.5928) < 1e-3, "last umbrella")
		assert(math.abs(b.palms[10].z - 293.0508) < 1e-3, "tenth palm")
		for _, u in b.umbrellas do
			assert(u.x < -VD.EDGE and u.x > VD.SHORE, `an umbrella off the sand at x {u.x}`)
		end
	end)

	test("venuedress: Dusty Mesa's saguaros match the web's", function()
		local s = VD.desert(1000).saguaros
		assert(#s == 122, `{#s} saguaros`)
		assert(math.abs(s[1].x + 51.6198) < 1e-3 and near(s[1].z, -140), "first saguaro")
		assert(math.abs(s[#s].z - 2924.6942) < 1e-3 and math.abs(s[#s].h - 23.8310) < 1e-3, "last saguaro")
		for _, c in s do
			assert(math.abs(c.x) > VD.EDGE, `a saguaro on the shoulder at x {c.x}`)
		end
	end)

	test("venuedress: knots of fans down the middle, off the street, clear of both crowds", function()
		for _, len in { 1000, 2000, 4000 } do
			local mid = VD.midFans(len)
			assert(#mid >= 20 and #mid <= 60, `{#mid} middle fans at {len}`)
			assert(#VD.midFans(len, 2) < #mid, "fewer on a phone")
			local left, right = 0, 0
			for _, f in VD.midFans(len, 2) do
				if f.x > 0 then
					left += 1
				else
					right += 1
				end
			end
			assert(left > 0 and right > 0, "both sides keep fans on a phone")
			for _, f in mid do
				local side = if f.x > 0 then 1 else -1
				local sign = VD.signZ(f.z, side)
				local pole, lamp = (sign - 120) % 220, (sign - (if side > 0 then 30 else -60)) % 180
				assert(math.min(pole, lamp) >= 30, `a sign hidden by a post {math.min(pole, lamp)} before it at {sign}`)
				assert(math.abs(f.x) > 16 and math.abs(f.x) < VD.EDGE, `a middle fan at x {f.x}`)
				assert(f.z > 200 and f.z < len - 100, `a middle fan at z {f.z}`)
			end
		end
	end)
end
