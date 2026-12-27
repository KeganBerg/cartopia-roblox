--!nocheck
-- The Lost Valley (shared/LostValley): the way in from the Vine Gate to the ledge, the track down to
-- the camp, its invisible walls, its river, what stands in it (shared/ValleyPlaces, ValleyTemple,
-- ValleyJungle) and its place at the world's corner. Run whether or not it's open yet.
local Landscape = require("../src/shared/Landscape")
local Valley = require("../src/shared/LostValley")
local Places = require("../src/shared/ValleyPlaces")
local Temple = require("../src/shared/ValleyTemple")
local Jungle = require("../src/shared/ValleyJungle")

return function(test)
	local T = Valley.TUNNEL

	test("lostvalley: the tunnel drives gently from the farms' ground to the ledge, with room over a car", function()
		local x0, z0 = Valley.at(T, 0)
		local foot = Valley.sample(x0, z0).h
		assert(math.abs(foot - Valley.bore(x0, z0)) < 4, `a step at the gate ({foot})`)
		local last
		for s = 0, T.len, 4 do
			local x, z, tx, tz = Valley.at(T, s)
			local floor, roof = Valley.bore(x, z)
			assert(floor and roof - floor > 20, `only {roof and roof - floor} high at {s}`)
			if last then
				assert(math.abs(floor - last) / 4 < 0.2, `too steep at {s}`)
			end
			last = floor
			for _, a in { -11, 11 } do
				local f, r = Valley.bore(x - tz * a, z + tx * a)
				assert(f and r - f > 12, `narrow at {s}`)
				assert(math.abs(f - floor) < 1.5, `tilted at {s}`)
			end
		end
		local ex, ez = Valley.at(T, T.len)
		assert(math.abs(Valley.sample(ex, ez).h - Valley.LEDGE_Y) < 0.5, "comes out level on the ledge")
	end)

	test("lostvalley: no daylight shows through the tunnel, and real rock lies over it", function()
		local a = Valley.TUNNEL_IN + 14
		local ax, az = Valley.at(T, a)
		local bx, bz = Valley.at(T, T.len - 60)
		local inRock = false
		for k = 0, 40 do
			if not Valley.bore(ax + (bx - ax) * k / 40, az + (bz - az) * k / 40) then
				inRock = true
			end
		end
		assert(inRock, "a straight line of sight right through")
		local thin = 0
		for s = a + 12, T.len - 90, 8 do
			local x, z = Valley.at(T, s)
			local _, roof = Valley.bore(x, z)
			if Valley.sample(x, z).h < roof + Valley.TUNNEL_SKIN then
				thin += 1
			end
		end
		assert(thin == 0, `open to the sky at {thin} places`)
	end)

	test("lostvalley: the track down to the camp and on to the glade is smooth to drive", function()
		for name, l in { track = Valley.TRACK, glade = Valley.GLADE_TRACK } do
			local last
			for s = 0, l.len, 6 do
				local x, z = Valley.at(l, s)
				local h = Valley.sample(x, z).h
				if last then
					assert(math.abs(h - last) / 6 < 0.42, `{name} too steep at {s} ({math.abs(h - last) / 6})`)
				end
				last = h
				assert(Valley.reachable(x, z), `{name} out of bounds at {s}`)
			end
		end
	end)

	test("lostvalley: its invisible wall runs all the way round, open only at the tunnel", function()
		local length, gaps = 0, 0
		local walls = Valley.walls()
		for i, w in walls do
			length += math.sqrt((w[3] - w[1]) ^ 2 + (w[4] - w[2]) ^ 2)
			local n = walls[i % #walls + 1]
			local gap = math.sqrt((n[1] - w[3]) ^ 2 + (n[2] - w[4]) ^ 2)
			if gap > 2 then
				gaps += 1
				assert(gap < 70, `a gap of {gap}`)
				assert(Valley.nearTunnel((w[3] + n[1]) / 2, (w[4] + n[2]) / 2, 30), `open away from the tunnel at {w[3]}, {w[4]}`)
			end
		end
		assert(gaps == 1 and length > 4000, `{gaps} gaps, {length} long`)
	end)

	test("lostvalley: the river lies in its gorge from the falls to the hole, below everything walked on", function()
		for s = 0, Valley.RIVER.len - 20, 10 do
			local x, z = Valley.at(Valley.RIVER, s)
			local h = Valley.sample(x, z).h
			assert(Valley.water(x, z, h) == Valley.RIVER_Y, `dry at {s} (ground {h})`)
		end
		for _, p in { Valley.CAMP, Valley.GLADE, Valley.LEDGE, Valley.RUINS } do
			local h = Valley.sample(p.x, p.z).h
			assert(h > Valley.RIVER_Y + 10 and Valley.water(p.x, p.z, h) == nil, "a dry place under water")
		end
	end)

	test("lostvalley: standing anywhere in it isn't a fall, and falling through it is caught", function()
		for s = 0, T.len, 30 do
			local x, z = Valley.at(T, s)
			local floor = Valley.bore(x, z)
			assert(not Valley.fallen(x, floor, z), `caught standing in the tunnel at {s}`)
			local down, g = Valley.fallen(x, floor - 20, z)
			assert(down and math.abs(g - floor) < 6, `not caught under the tunnel at {s}`)
		end
		local C = Valley.CAMP
		assert(not Valley.fallen(C.x, Valley.FLOOR_Y, C.z))
		assert(Valley.fallen(C.x, Valley.FLOOR_Y - 20, C.z))
	end)

	test("lostvalley: it keeps clear of the other secrets' ground, and meets the world's at its rim", function()
		-- (The secret lab's corner: x -4150..-3050, z 5850..6300.)
		assert(not Valley.near(-4150, 5850) and not Valley.near(-4150, 6300))
		local R = Landscape.REACH
		local worst = 0
		for k = 0, 200 do
			local x, z = -R + 4000 * k / 200, R - 1
			if not Valley.near(x, z) then
				worst = math.max(worst, 0)
			elseif not Valley.near(x, z, -40) then
				worst = math.max(worst, math.abs(Valley.sample(x, z).h - Landscape.sample(x, z).h))
			end
		end
		assert(worst < 12, `a step of {worst} where it meets the rim`)
	end)

	test("lostvalley: every piece in it is whole, and its far shapes stay light", function()
		local near, mid = 0, 0
		for _, m in { Places, Temple, Jungle } do
			for _, s in m.spots() do
				for _, p in s.make() do
					assert(p.u == p.u and p.v == p.v and p.y == p.y, `{s.kind}: {p.n} is nowhere`)
					if p.s ~= "Model" and not p.who then
						assert((p.w or 1) > 0 and (p.h or 1) > 0 and (p.d or 1) > 0, `{s.kind}: {p.n} has no size`)
						assert(string.match(p.c, "^#%x%x%x%x%x%x$"), `{s.kind}: {p.n} colour {p.c}`)
					end
					if p.lod == "mid" or p.lod == "both" then
						mid += 1
					end
					near += 1
				end
			end
		end
		assert(near < 80000 and mid < 5000, `{near} pieces, {mid} far off`)
	end)

	test("lostvalley: the vine curtain covers the whole mouth, and parts both ways", function()
		local G = Places.GATE
		local left, right = 0, 0
		local us = {}
		for _, s in Places.curtain() do
			table.insert(us, s.u)
			if s.side < 0 then
				left += 1
			else
				right += 1
			end
			assert(#s.pieces > 4, "a bare strand")
		end
		assert(left >= 14 and right >= 14, `{left} left, {right} right`)
		table.sort(us)
		assert(us[1] < -G.half + 2 and us[#us] > G.half - 2)
		for i = 2, #us do
			assert(us[i] - us[i - 1] < 2.2, "a hole in the curtain")
		end
	end)

	test("lostvalley: no trunk stands on the track, a path, the camp or the glade", function()
		for _, p in Jungle.plants() do
			if p.solid ~= false and (p.kind == "tree" or p.kind == "palm" or p.kind == "kapok") then
				assert(Valley.sample(p.x, p.z).path > 1, `a {p.kind} on a path at {p.x}, {p.z}`)
			end
		end
	end)
end
