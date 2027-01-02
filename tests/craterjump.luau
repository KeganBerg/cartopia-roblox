--!nocheck
-- Mount Ember's crater jump (shared/CraterJump, shared/IslandJump) and the melting car (shared/CarMelt).
return function(test)
	local Jump = require("../src/shared/CraterJump")
	local Track = require("../src/shared/IslandJump")
	local Island = require("../src/shared/Island")
	local Melt = require("../src/shared/CarMelt")
	local Shape = require("../src/shared/CarShape")
	local V = Island.VOLCANO

	test("crater jump: the track keeps clear of the ground, and a car fits round it", function()
		for name, line in { up = Jump.UP, down = Jump.DOWN } do
			for k, p in line do
				for o = -Jump.HALF, Jump.HALF, 3 do
					local x, z = p.x + p.tz * o, p.z - p.tx * o
					local road = Island.ember(x, z, 13)
					local under = #road > 0 and math.abs(road[1].y - p.y) < 6
					local park = name == "up" and p.s < 3
					if not under and not park then
						local h = Island.drawnHeight(x, z)
						assert(h < p.y + 0.02, `{name} {k}: ground {h} over the boards at {p.y}`)
					end
				end
				if k > 1 then
					local q = line[k - 1]
					assert(math.abs(p.y - q.y) / (p.s - q.s) < 0.62, `{name} {k}: too steep`)
				end
			end
		end
		assert(Jump.HALF * 2 > 11.2 + 4)
		assert(math.abs(Jump.UP[1].y - Island.EMBER_PARK.y) < 0.01)
	end)

	test("crater jump: fast lands on the far track over everything, slow drops in the lake", function()
		for speed = 4, 200, 4 do
			local f = Jump.flight(speed)
			local ok = Jump.clears(speed)
			for i = 4, 39 do
				local x, y, z = Jump.flightAt(f, f.time * i / 40)
				local h = Island.drawnHeight(x, z)
				assert(y > h + (if ok then 2.5 else 0.5), `{speed}: {y} over ground {h} at {i}`)
			end
			local x, y, z = Jump.flightAt(f, f.time)
			if ok then
				local p = Jump.DOWN[Jump.TOUCH]
				assert(math.abs(x - p.x) + math.abs(z - p.z) + math.abs(y - p.y) < 3, `{speed} misses the track`)
			else
				assert(math.sqrt((x - V.x) ^ 2 + (z - V.z) ^ 2) < 38, `{speed} misses the lake`)
				assert(math.abs(y - f.lake) < 0.5)
			end
		end
	end)

	test("crater jump: every piece is a real size, and nothing of it hangs over the road", function()
		local n = 0
		for _, s in Track.spots() do
			for _, p in s.pieces or s.make() do
				n += 1
				for _, k in { "u", "y", "v", "w", "h", "d" } do
					assert(p[k] == p[k] and math.abs(p[k]) < 1000, p.n .. " " .. k)
				end
				if s.kind == "jumpdown" and p.n ~= "JumpDeck" then
					local road = Island.ember(s.x + p.u, s.z + p.v, 9)
					assert(#road == 0 or math.abs(road[1].y - p.y) > 6, p.n .. " stands on the road")
				end
			end
		end
		assert(n > 300 and n < 1400, n)
	end)

	test("melting: heavier and faster hit harder, and every car in the game goes right under", function()
		local w = Melt.weight(10, 5, 16.8)
		local slow, fast = Melt.hit(w, 10, 16.8, 20, 40), Melt.hit(w, 10, 16.8, 80, 46)
		assert(fast.crush > slow.crush * 1.5 and fast.big > slow.big)
		assert(Melt.hit(w * 2, 10, 16.8, 20, 40).crush > slow.crush * 1.5)
		for id, s in Shape do
			local h = Melt.hit(Melt.weight(s[1], s[2], s[3]), s[1], s[3], 90, 50)
			local top = -math.huge
			local sag = Melt.sag(Melt.TIME, s[1], s[2], s[3])
			local _, y = Melt.at(h, Melt.TIME)
			for _, x in { -0.4, 0, 0.4 } do
				for _, z in { -0.4, -0.1, 0.1, 0.4 } do
					for _, u in { 0.2, 0.6, 1 } do
						local a, b, c = Melt.move(Melt.hold(x * s[1], u * s[2], z * s[3], s[1], s[2], s[3]), sag, h.crush, s[1], s[2], s[3])
						assert(a == a and b == b and c == c, id)
						top = math.max(top, b + y)
					end
				end
			end
			assert(top < 0.4, `{id} still stands {top} out of the lava`)
		end
	end)

	test("melting: before the hit it's the car as it was, and it heats from paint to soot to glowing", function()
		local sag = Melt.sag(0, 10, 5, 16)
		for _, q in { { 3, 4, 6 }, { -4.9, 0.3, -7.9 }, { 0, 5, 0 } } do
			local x, y, z = Melt.move(Melt.hold(q[1], q[2], q[3], 10, 5, 16), sag, 0, 10, 5, 16)
			assert(math.abs(x - q[1]) + math.abs(y - q[2]) + math.abs(z - q[3]) < 0.05)
		end
		local r, g, b = Melt.colour(Melt.heat(0, 0.5, 0), 0.1, 0.3, 0.9)
		assert(r == 0.1 and g == 0.3 and b == 0.9)
		local sr, sg, sb = Melt.colour(0.3, 0.1, 0.3, 0.9)
		assert(math.max(sr, sg, sb) < 0.15, "soot")
		local hr, hg, hb = Melt.colour(4, 0.1, 0.3, 0.9)
		assert(hr > 0.9 and hg > 0.3 and hg < hr and hb < hg, "glowing")
	end)
end
