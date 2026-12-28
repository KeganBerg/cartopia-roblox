--!nocheck
-- How the crates open (shared/CrateMotion): nothing sinks through the floor, nothing jumps between
-- frames, and everything comes to rest.
return function(test)
	local M = require("../src/shared/CrateMotion")

	-- The biggest step between two frames at 60 a second, over `len` seconds.
	local function biggest(len, f)
		local most, last = 0, f(0)
		for i = 1, math.floor(len * 60) do
			local v = f(i / 60)
			most = math.max(most, math.abs(v - last))
			last = v
		end
		return most
	end

	test("crates: a side swings down smoothly, never past open, and stays there", function()
		assert(M.side(-1) == 0 and M.side(0) == 0, "shut until it lets go")
		for i = 0, 120 do
			local a = M.side(i / 60)
			assert(a >= 0 and a <= M.OPEN + 1e-6, "past open")
		end
		assert(M.side(2) == M.OPEN, "lies open")
		assert(biggest(2, M.side) < 0.16, "jumps")
	end)

	test("crates: the chest's lid never jumps and ends tipped up behind", function()
		assert(biggest(2, M.chestLid) < 0.21, "jumps " .. biggest(2, M.chestLid))
		assert(math.abs(M.chestLid(2) - M.LID_REST) < 1e-6, "at rest")
	end)

	test("crates: a blown-off lid lands flat where it's sent, over the floor all the way", function()
		for _, vy in { 5.5, 8 } do
			local function at(t)
				return M.thrown(t, 1.79, vy, 2.1, -2.2)
			end
			for i = 0, 240 do
				local d = at(i / 60)
				assert(d.y >= -1e-6, "through the floor")
				assert(d.tip >= 0 and d.tip < 0.2, "tips over")
			end
			for _, k in { "x", "y", "z" } do
				assert(biggest(4, function(t)
					return at(t)[k]
				end) < 0.2, "jumps in " .. k)
			end
			local rest = at(6)
			assert(math.abs(rest.x - 2.1) < 0.01 and math.abs(rest.z + 2.2) < 0.01 and rest.y == 0 and rest.tip == 0, "at rest in its place")
			assert(math.abs(rest.turn - 2 * math.pi) < 1e-6, "right way up")
		end
	end)

	test("crates: the prize grows out of the crate, lands and stands still", function()
		for _, p in { { 0.9, 1.3 }, { 0.5, 0.5 } } do
			local len, apex = p[1], p[2]
			local top = 0
			for i = 0, 240 do
				local L = M.leap(i / 60, len, apex)
				top = math.max(top, L.y)
				assert(L.y >= 0 and L.size <= 1 + 1e-9, "under the turntable or too big")
			end
			assert(math.abs(top - apex) < 0.02, "as high as asked")
			local up, down = M.leap(len - 1e-4, len, apex), M.leap(len + 1e-4, len, apex)
			assert(math.abs(up.y - down.y) < 0.01 and math.abs(up.pitch - down.pitch) < 0.01, "no jolt as it touches")
			local rest = M.leap(len + 3, len, apex)
			assert(rest.y == 0 and rest.size == 1 and rest.turned == 1 and math.abs(rest.pitch) < 1e-4, "still")
		end
	end)

	test("crates: words fade in and glide to a stop, never backwards and never in a jump", function()
		local last = M.arrive(-1, 0.55)
		assert(last.alpha == 0 and last.glide == 1, "out of sight before it starts")
		for i = 0, 40 do
			local e = M.arrive(i / 60, 0.55)
			assert(e.alpha >= last.alpha and e.glide <= last.glide, "backwards")
			assert(e.alpha - last.alpha < 0.08 and last.glide - e.glide < 0.12, "jumps")
			last = e
		end
		assert(last.alpha == 1 and last.glide == 0, "exactly in its place")
	end)

	test("crates: the glow only climbs as far as the prize's own tier", function()
		local hops = { 0.35, 0.68, 0.95 }
		for tier = 1, 4 do
			assert(M.tease(0, hops, tier) == 1, "starts common")
			assert(M.tease(1, hops, tier) == tier, "ends at its tier")
			assert(M.tease(0.7, hops, tier) == math.min(3, tier), "steps up")
		end
		assert(M.tease(0, {}, 3) == 3, "a quick one shows it at once")
	end)

	test("crates: it knocks now and then, rattles harder as it fills, and the camera settles", function()
		assert(M.knock(0.5).hop == 0 and M.knock(1.52).hop > 0.06, "still, then a knock")
		assert(M.knock(1.5).rz * M.knock(1.5 + M.KNOCK_EVERY).rz < 0, "to either side in turn")
		local soft, hard = 0, 0
		for i = 0, 60 do
			soft = math.max(soft, math.abs(M.rattle(i / 60, 0).rz))
			hard = math.max(hard, math.abs(M.rattle(i / 60, 1).rz))
		end
		assert(hard > soft * 5 and hard < 0.06, "harder")
		assert(M.jar(0, 1) == 0 and M.jar(1, 1) == 0 and M.jar(0.04, 0.1) > 0, "a knock that dies away")
	end)
end
