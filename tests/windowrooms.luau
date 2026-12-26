-- shared/WindowRooms: rooms cut in behind town building windows.
return function(test)
	local WR = require("../src/shared/WindowRooms")

	local function vol(p)
		return p.w * p.h * p.d
	end

	local cases = {
		-- house@1's body with front windows and a side window
		{ size = { X = 13, Y = 9, Z = 12 }, panes = {
			{ axis = "Z", sign = 1, u0 = -5.4, u1 = -2.6, v0 = -1.8, v1 = 0.8, seed = 1 },
			{ axis = "Z", sign = 1, u0 = 2.6, u1 = 5.4, v0 = -1.8, v1 = 0.8, seed = 2 },
			{ axis = "X", sign = 1, u0 = -1.7, u1 = 2.7, v0 = -2.6, v1 = 1.4, seed = 3 },
		} },
		-- a shop with a row of windows on two floors, and windows on the back
		{ size = { X = 20, Y = 16, Z = 14 }, panes = {
			{ axis = "Z", sign = -1, u0 = -8, u1 = -4, v0 = -5, v1 = -1, seed = 4 },
			{ axis = "Z", sign = -1, u0 = -2, u1 = 2, v0 = -5, v1 = -1, seed = 5 },
			{ axis = "Z", sign = -1, u0 = 4, u1 = 8, v0 = -5, v1 = -1, seed = 6 },
			{ axis = "Z", sign = -1, u0 = -8, u1 = -4, v0 = 2, v1 = 6, seed = 7 },
			{ axis = "Z", sign = -1, u0 = 4, u1 = 8, v0 = 2, v1 = 6, seed = 8 },
			{ axis = "Z", sign = 1, u0 = -3, u1 = 3, v0 = 1, v1 = 5, seed = 9 },
			{ axis = "X", sign = -1, u0 = -3, u1 = 3, v0 = 1, v1 = 5, seed = 10 },
		} },
	}

	test("windowrooms: the walls round the holes fill each face exactly", function()
		local rects = WR.around(-5, 5, -4, 4, { { -3, -1, -2, 1 }, { 1, 3, -2, 1 }, { -1, 1, 2, 3 } })
		local area = 0
		for _, r in rects do
			area += (r[2] - r[1]) * (r[4] - r[3])
			assert(r[2] > r[1] and r[4] > r[3], "empty rectangle")
		end
		assert(math.abs(area - (80 - 6 - 6 - 2)) < 1e-6, `area {area}`)
	end)

	test("windowrooms: the block keeps its outside: core and walls fill it but for the rooms", function()
		for k, c in cases do
			local D = WR.depths(c.size, c.panes)
			local use = WR.usable(c.size, c.panes)
			local pieces = WR.carve(c.size, c.panes)
			local solid, holes, rooms = 0, 0, 0
			for i, p in c.panes do
				if use[i] then
					holes += (p.u1 - p.u0) * (p.v1 - p.v0) * D[p.axis .. p.sign]
					rooms += 1
				end
			end
			assert(rooms == #c.panes, `case {k}: only {rooms} of {#c.panes} panes got rooms`)
			local hx, hy, hz = c.size.X / 2, c.size.Y / 2, c.size.Z / 2
			for _, p in pieces do
				assert(p.w > 0 and p.h > 0 and p.d > 0, `{p.n} has no size`)
				assert(math.abs(p.x) + p.w / 2 <= hx + 1e-6 and math.abs(p.y) + p.h / 2 <= hy + 1e-6 and math.abs(p.z) + p.d / 2 <= hz + 1e-6, `case {k}: {p.n} sticks out of the block`)
				if p.n == "Core" or p.n == "Wall" then
					solid += vol(p)
				else
					assert(p.pane, `{p.n} belongs to no window`)
				end
			end
			local want = c.size.X * c.size.Y * c.size.Z - holes
			assert(math.abs(solid - want) < 1e-4, `case {k}: solid {solid} vs {want} (overlap or gap)`)
		end
	end)

	test("windowrooms: every room has its back wall, sides, floor, ceiling and one thing in it", function()
		for _, c in cases do
			local per = {}
			for _, p in WR.carve(c.size, c.panes) do
				if p.pane then
					per[p.pane] = per[p.pane] or {}
					per[p.pane][p.n] = (per[p.pane][p.n] or 0) + 1
				end
			end
			for i in c.panes do
				local r = per[i]
				assert(r and r.RoomBack == 1 and r.RoomSide == 2 and r.RoomFloor == 1 and r.RoomCeiling == 1, `room {i} incomplete`)
				local things = 0
				for n, v in r do
					if string.sub(n, 1, 4) ~= "Room" then
						things += v
					end
				end
				assert(things == 1, `room {i} has {things} things`)
			end
		end
	end)

	test("windowrooms: panes too near a corner, too thin a block or overlapping get none", function()
		local size = { X = 10, Y = 8, Z = 10 }
		local use = WR.usable(size, {
			{ axis = "Z", sign = 1, u0 = 3.5, u1 = 4.9, v0 = 0, v1 = 2, seed = 1 }, -- in the corner skin
			{ axis = "X", sign = 1, u0 = -1, u1 = 1, v0 = 0, v1 = 2, seed = 2 },
			{ axis = "X", sign = 1, u0 = 0, u1 = 2, v0 = 1, v1 = 3, seed = 3 }, -- overlaps the last
		})
		assert(use[1] == false and use[2] == true and use[3] == false, "picks")
		assert(#WR.carve({ X = 2, Y = 8, Z = 10 }, { { axis = "X", sign = 1, u0 = -1, u1 = 1, v0 = 0, v1 = 2, seed = 1 } }) == 0, "too thin")
	end)

	test("windowrooms: CSG holes match each room's opening and stay inside the block", function()
		local size = { X = 12, Y = 10, Z = 8 }
		local panes = {
			{ axis = "X", sign = 1, u0 = -2, u1 = 1, v0 = -1, v1 = 2, seed = 1 },
			{ axis = "Z", sign = -1, u0 = -3, u1 = -1, v0 = 0, v1 = 3, seed = 2 },
			{ axis = "Z", sign = 1, u0 = 5.5, u1 = 6, v0 = 0, v1 = 2, seed = 3 }, -- in the corner: none
		}
		local holes = WR.holes(size, panes)
		assert(#holes == 2, `holes {#holes}`)
		local backs = {}
		for _, p in WR.carve(size, panes) do
			if p.n == "RoomBack" then
				backs[p.pane :: number] = p
			end
		end
		for _, h in holes do
			local b = backs[h.pane :: number]
			assert(b, "a hole without a room")
			-- Same opening as the room's back wall, reaching from outside the face to its back.
			if panes[h.pane :: number].axis == "X" then
				assert(math.abs(h.y - b.y) < 1e-6 and math.abs(h.z - b.z) < 1e-6 and math.abs(h.h - b.h) < 1e-6 and math.abs(h.d - b.d) < 1e-6, "X opening")
				assert(h.x + h.w / 2 > size.X / 2 and h.x - h.w / 2 <= b.x + b.w / 2 + 1e-6, "X depth")
			else
				assert(math.abs(h.y - b.y) < 1e-6 and math.abs(h.x - b.x) < 1e-6 and math.abs(h.h - b.h) < 1e-6 and math.abs(h.w - b.w) < 1e-6, "Z opening")
				assert(h.z - h.d / 2 < -size.Z / 2 and h.z + h.d / 2 >= b.z - b.d / 2 - 1e-6, "Z depth")
			end
		end
	end)
end
