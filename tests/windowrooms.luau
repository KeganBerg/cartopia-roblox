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

	local function front(D)
		return math.min(0.3, D * 0.3)
	end

	test("windowrooms: the block keeps its outside: core and walls fill it but for the rooms", function()
		for k, c in cases do
			local D = WR.depths(c.size, c.panes)
			local use = WR.usable(c.size, c.panes)
			local rects = WR.rooms(c.size, c.panes, use, D)
			for _, kind in { "home", "office", "garage" } do
				local pieces = WR.carve(c.size, c.panes, kind)
				local solid, holes, rooms = 0, 0, 0
				for i, p in c.panes do
					if use[i] then
						local d = D[p.axis .. p.sign]
						local r = rects[i]
						holes += (p.u1 - p.u0) * (p.v1 - p.v0) * front(d) + (r[2] - r[1]) * (r[4] - r[3]) * (d - front(d))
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
		end
	end)

	test("windowrooms: rooms reach past their windows but never into each other", function()
		for k, c in cases do
			local D = WR.depths(c.size, c.panes)
			local use = WR.usable(c.size, c.panes)
			local rects = WR.rooms(c.size, c.panes, use, D)
			local grew = false
			for i, p in c.panes do
				local r = rects[i]
				assert(r[1] <= p.u0 and r[2] >= p.u1 and r[3] <= p.v0 and r[4] >= p.v1, `case {k}: room {i} smaller than its window`)
				grew = grew or r[3] < p.v0 - 0.5
				for j, q in c.panes do
					local o = rects[j]
					if j ~= i and q.axis == p.axis and q.sign == p.sign then
						local apart = r[2] + 0.1 <= o[1] or o[2] + 0.1 <= r[1] or r[4] + 0.1 <= o[3] or o[4] + 0.1 <= r[3]
						assert(apart, `case {k}: rooms {i} and {j} meet`)
					end
				end
			end
			assert(grew, `case {k}: no room reaches below its sill`)
			-- A tight pane's room is just the pane.
			local t = table.clone(c.panes[1])
			t.tight = true
			local one = WR.rooms(c.size, { t }, { true }, WR.depths(c.size, { t }))[1]
			assert(one[1] == t.u0 and one[2] == t.u1 and one[3] == t.v0 and one[4] == t.v1, "tight room grew")
		end
	end)

	test("windowrooms: every room has its linings, a light and things suited to the building", function()
		local KINDS = { "home", "grand", "office", "shop", "food", "clinic", "school", "garage", "lounge", "cabin", "hotel", "lobby", "ruin:saloon", "ruin:bank", "ruin:store", "ruin:church" }
		for _, c in cases do
			local D = WR.depths(c.size, c.panes)
			local use = WR.usable(c.size, c.panes)
			local rects = WR.rooms(c.size, c.panes, use, D)
			local seen = {}
			for _, kind in KINDS do
				for _, low in { false, true } do
					local per, count = {}, 0
					for _, p in WR.carve(c.size, c.panes, kind, low) do
						count += 1
						assert(not (p.lit and string.sub(kind, 1, 5) == "ruin:"), `{kind} {p.n} is lit`)
						if p.pane then
							per[p.pane] = per[p.pane] or {}
							per[p.pane][p.n] = (per[p.pane][p.n] or 0) + 1
							if string.sub(p.n, 1, 4) ~= "Room" then
								seen[kind .. p.n] = true
								-- Inside its room: within the room's rectangle, behind the front wall.
								local pane = c.panes[p.pane]
								local r = rects[p.pane]
								local d = D[pane.axis .. pane.sign]
								local half = if pane.axis == "X" then c.size.X / 2 else c.size.Z / 2
								local w = if pane.axis == "X" then half - pane.sign * p.x else half - pane.sign * p.z
								local tw = if pane.axis == "X" then p.w else p.d
								local u = if pane.axis == "X" then p.z else p.x
								local uw = if pane.axis == "X" then p.d else p.w
								assert(w - tw / 2 >= front(d) - 1e-6 and w + tw / 2 <= d + 1e-6, `{kind} {p.n} outside its room's depth`)
								assert(u - uw / 2 >= r[1] - 1e-6 and u + uw / 2 <= r[2] + 1e-6, `{kind} {p.n} outside its room across`)
								assert(p.y - p.h / 2 >= r[3] - 1e-6 and p.y + p.h / 2 <= r[4] + 1e-6, `{kind} {p.n} outside its room up`)
							end
						end
					end
					for i in c.panes do
						local r = per[i]
						assert(r and r.RoomBack == 1 and r.RoomSide == 2 and r.RoomFloor == 1 and r.RoomCeiling == 1, `{kind} room {i} incomplete`)
						-- (Nothing is lit in an abandoned building.)
						local dark = string.sub(kind, 1, 5) == "ruin:"
						assert((r.RoomLamp or 0) == (if low or dark then 0 else 1), `{kind} room {i} light`)
						local things = 0
						for n, v in r do
							if string.sub(n, 1, 4) ~= "Room" then
								things += v
							end
						end
						assert(things >= 2, `{kind} room {i} has {things} things`)
					end
					assert(count < 60 * #c.panes, `{kind}: {count} pieces for {#c.panes} rooms`)
				end
			end
			-- Offices get desks or boards, garages tyres or tools, homes beds or sofas or shelves...
			local function any(kind, names)
				for _, n in names do
					if seen[kind .. n] then
						return true
					end
				end
				return false
			end
			assert(any("office", { "DeskTop", "Board", "Cabinet", "TableTop", "Printer" }), "office things")
			assert(any("garage", { "Tyre", "Pegboard", "BenchTop", "Toolbox" }), "garage things")
			assert(any("home", { "Sofa", "BedFrame", "Shelf", "TvUnit", "Counter", "TableTop" }), "home things")
		end
		assert(WR.kindOf("pizza@3/2x2x1") == "food" and WR.kindOf("offices@1") == "office" and WR.kindOf("house") == "home", "kinds")
		assert(WR.kindOf(nil) == "home" and WR.kindOf("nothing@1") == "home", "unknown kinds")
	end)

	test("windowrooms: phones get fewer pieces", function()
		for _, c in cases do
			for _, kind in { "home", "office", "shop" } do
				local hi, lo = #WR.carve(c.size, c.panes, kind, false), #WR.carve(c.size, c.panes, kind, true)
				assert(lo < hi * 0.9, `{kind}: low {lo} vs {hi}`)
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

	test("windowrooms: CSG holes: each window's opening, then its room behind it", function()
		local size = { X = 12, Y = 10, Z = 8 }
		local panes = {
			{ axis = "X", sign = 1, u0 = -2, u1 = 1, v0 = -1, v1 = 2, seed = 1 },
			{ axis = "Z", sign = -1, u0 = -3, u1 = -1, v0 = 0, v1 = 3, seed = 2 },
			{ axis = "Z", sign = 1, u0 = 5.5, u1 = 6, v0 = 0, v1 = 2, seed = 3 }, -- in the corner: none
		}
		local holes = WR.holes(size, panes)
		assert(#holes == 4, `holes {#holes}`)
		local D = WR.depths(size, panes)
		local rects = WR.rooms(size, panes, WR.usable(size, panes), D)
		local backs = {}
		for _, p in WR.carve(size, panes) do
			if p.n == "RoomBack" then
				backs[p.pane] = p
			end
		end
		for n = 1, 4, 2 do
			local o, r = holes[n], holes[n + 1]
			assert(o.pane == r.pane, "pairs")
			local p = panes[o.pane]
			local rc = rects[o.pane]
			local b = backs[o.pane]
			if p.axis == "X" then
				assert(math.abs(o.d - (p.u1 - p.u0)) < 1e-6 and math.abs(o.h - (p.v1 - p.v0)) < 1e-6, "X opening")
				assert(o.x + o.w / 2 > size.X / 2, "X opening reaches outside")
				assert(math.abs(r.d - (rc[2] - rc[1])) < 1e-6 and math.abs(r.d - b.d) < 1e-6 and math.abs(r.z - b.z) < 1e-6, "X room")
				assert(math.abs((r.x - r.w / 2) - (b.x - b.w / 2)) < 1e-6, "X room depth")
			else
				assert(math.abs(o.w - (p.u1 - p.u0)) < 1e-6 and math.abs(o.h - (p.v1 - p.v0)) < 1e-6, "Z opening")
				assert(o.z - o.d / 2 < -size.Z / 2, "Z opening reaches outside")
				assert(math.abs(r.w - (rc[2] - rc[1])) < 1e-6 and math.abs(r.w - b.w) < 1e-6 and math.abs(r.x - b.x) < 1e-6, "Z room")
				assert(math.abs((r.z + r.d / 2) - (b.z + b.d / 2)) < 1e-6, "Z room depth")
			end
		end
	end)

	test("windowrooms: a shop's street window shows its own things, inside its room and clear of the rest", function()
		local Shop = require("../src/shared/ShopWindows")
		local size = { X = 20, Y = 13, Z = 14 }
		local function carve(id, street, low)
			return WR.carve(size, { { axis = "Z", sign = 1, u0 = -6, u1 = 6, v0 = -4, v1 = 1.5, seed = 5, street = street } }, WR.kindOf(id), low, id)
		end
		for id in Shop.WARES do
			local wares, room = 0, {}
			local front = math.huge
			for _, p in carve(id, true) do
				if p.n == "Ware" then
					wares += 1
					front = math.min(front, p.z - p.d / 2)
				elseif p.pane and string.sub(p.n, 1, 4) ~= "Room" and string.sub(p.n, 1, 7) ~= "Display" then
					table.insert(room, p)
				end
				if p.pane then
					assert(math.abs(p.x) + p.w / 2 <= 7 and p.z + p.d / 2 <= 7 - 0.29 or string.sub(p.n, 1, 4) == "Room", `{id}: {p.n} through the glass`)
				end
			end
			assert(wares >= 6, `{id}: {wares} pieces`)
			for _, p in room do
				assert(p.z + p.d / 2 <= front + 0.06, `{id}: {p.n} among the things in the window`)
			end
			assert(#carve(id, true, true) < #carve(id, true), `{id}: as many on a phone`)
		end
		for _, p in carve("donut", false) do
			assert(p.n ~= "Ware", "things in an upstairs window")
		end
		-- A door's little pane in front of a wide window doesn't take its room.
		local use = WR.usable(size, { { axis = "Z", sign = 1, u0 = -1, u1 = 1, v0 = -2, v1 = 0, seed = 1 }, { axis = "Z", sign = 1, u0 = -6, u1 = 6, v0 = -4, v1 = 1.5, seed = 2 } })
		assert(use[2] and not use[1])
	end)

	test("windowrooms: someone seen in a room fits it, head in the window and nothing in their way", function()
		local any = 0
		for _, c in cases do
			local pieces = WR.carve(c.size, c.panes)
			for _, s in WR.spots(c.size, c.panes, pieces) do
				any += 1
				local p = c.panes[s.pane]
				assert(p.axis == s.axis and p.sign == s.sign and s.u0 <= s.u1)
				assert(s.u0 > p.u0 - 1 and s.u1 < p.u1 + 1, "outside the room")
				assert(s.floor + 5.5 * s.k <= p.v1 + 0.16, "head over the window")
				assert(s.k >= 0.6 and s.k <= 0.95)
				assert(s.w - 1.2 * s.k > 0.3, "in the front wall")
			end
		end
		assert(any >= 3, `{any}`)
	end)
end
