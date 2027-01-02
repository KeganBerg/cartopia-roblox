-- shared/TownDetail: the fine detail worked out for a town building from its own pieces.
return function(test)
	local TownDetail = require("../src/shared/TownDetail")

	local function box(x0, x1, y0, y1, z0, z1, c, m, extra)
		local b = { x0 = x0, x1 = x1, y0 = y0, y1 = y1, z0 = z0, z1 = z1, c = c, m = m, block = true }
		for k, v in extra or {} do
			b[k] = v
		end
		return b
	end
	-- A brick shop 20 wide, 14 tall, with two windows upstairs and an awning.
	local function shop(windows)
		local boxes = { box(-10, 10, 0, 14, -8, 8, "8b4a36", "Brick") }
		for i = 1, windows or 2 do
			local u = -8 + ((i - 1) % 5) * 3.4
			local v = 8 + math.floor((i - 1) / 5) * 4
			table.insert(boxes, box(u, u + 2.4, v, v + 3, 7.95, 8.15, "223344", "Glass", { pane = true }))
		end
		table.insert(boxes, box(-6, 6, 5, 6.5, 8, 11, "e53935", "Fabric", { block = false, slope = { x = 0, y = 5.75, z = 9.5, wide = 12, run = 3.3, thick = 0.2, axis = "z", sign = 1, tilt = 0.45 } }))
		return boxes
	end
	local function count(list, want)
		local n = 0
		for _, p in list do
			if want(p) then
				n += 1
			end
		end
		return n
	end

	test("town detail: a brick shop gets frames, stone corners and a striped awning", function()
		local list = TownDetail.pieces(shop(), 1)
		assert(#list > 40 and #list <= TownDetail.MAX, `{#list}`)
		assert(count(list, function(p) return p.m == "Limestone" end) >= 12)
		assert(count(list, function(p) return p.slope ~= nil and p.c == "f4f6f7" end) >= 3)
		-- (From far off, the bigger pieces only.)
		local far = count(list, function(p) return p.far end)
		assert(far > 0 and far < #list / 2)
	end)

	test("town detail: nothing covers a window but its own thin bars", function()
		for _, n in { 2, 5 } do
			local boxes = shop(n)
			for _, p in TownDetail.pieces(boxes, 1) do
				for _, b in boxes do
					if b.pane and not p.slope then
						local w = math.min(p.x + p.w / 2, b.x1) - math.max(p.x - p.w / 2, b.x0)
						local h = math.min(p.y + p.h / 2, b.y1) - math.max(p.y - p.h / 2, b.y0)
						if w > 0.2 and h > 0.2 and p.z + p.d / 2 > b.z0 then
							error(`{p.m} {p.c} {w} x {h} over a window`)
						end
					end
				end
			end
		end
	end)

	test("town detail: many windows get less on each, all the same", function()
		local function tower(rows)
			local boxes = { box(-10, 10, 0, rows * 4 + 6, -8, 8, "8b4a36", "Brick") }
			for r = 0, rows - 1 do
				for i = 0, 4 do
					table.insert(boxes, box(-8.5 + i * 3.6, -6.3 + i * 3.6, 4 + r * 4, 6.6 + r * 4, 7.95, 8.15, "223344", "Glass", { pane = true }))
				end
			end
			return boxes
		end
		for _, rows in { 8, 20 } do
			local list = TownDetail.pieces(tower(rows), 1)
			local first, last = 0, 0
			for _, p in list do
				if p.z > 8 and p.c == "f2f4f5" then
					if math.abs(p.y - 5.3) < 1.9 then
						first += 1
					elseif math.abs(p.y - (5.3 + (rows - 1) * 4)) < 1.9 then
						last += 1
					end
				end
			end
			assert(first > 0 and first == last, `{first} {last}`)
			assert(#list < TownDetail.MAX)
		end
	end)

	test("town detail: a glass tower gets its window lines, outside the glass, with doors and a rail", function()
		local function g(x0, x1, y0, y1, z0, z1)
			return box(x0, x1, y0, y1, z0, z1, "5ba09e", "SmoothPlastic", { pane = true, grid = { 1.8, 3 }, tint = "7fd1c7" })
		end
		local boxes = {
			box(-7.7, 7.7, 0, 30, -7.7, 7.7, "37474f", "SmoothPlastic"),
			box(-8.2, 8.2, 30, 30.8, -8.2, 8.2, "eceff1", "SmoothPlastic"),
			g(-8, 8, 0, 30, 7.95, 8), g(-8, 8, 0, 30, -8, -7.95), g(-8, -7.95, 0, 30, -8, 8), g(7.95, 8, 0, 30, -8, 8),
			box(-3, 3, 0.2, 5.8, 8, 8.05, "1c2a33", "SmoothPlastic"),
		}
		local list = TownDetail.pieces(boxes, 1)
		local up, floors, rail, handles = 0, 0, 0, 0
		for _, p in list do
			assert(math.max(math.abs(p.x) + p.w / 2, math.abs(p.z) + p.d / 2) > 8 or p.y > 30, "a piece inside the glass")
			if p.z > 8 and math.abs(p.z - 8.135) < 0.01 and p.h > 20 then
				up += 1
			elseif p.z > 8 and p.w > 15 and math.abs(p.h - 0.75) < 0.01 then
				floors += 1
				assert(p.y % 3 > 0.37 and p.y % 3 < 0.38)
			elseif p.y > 31 and p.w > 12 and p.h < 0.2 then
				rail += 1
			elseif p.c == "eef2f4" and p.h > 1.5 then
				handles += 1
			end
		end
		assert(up >= 4 and floors >= 8 and rail >= 4 and handles == 2, `{up} {floors} {rail} {handles}`)
		assert(#list < TownDetail.MAX)
	end)

	test("town detail: a block grown twice over gets the same pieces, twice the size", function()
		local big = {}
		for _, b in shop() do
			local c = table.clone(b)
			for _, k in { "x0", "x1", "y0", "y1", "z0", "z1" } do
				c[k] *= 2
			end
			if b.slope then
				c.slope = table.clone(b.slope)
				for _, k in { "x", "y", "z", "wide", "run", "thick" } do
					c.slope[k] *= 2
				end
			end
			table.insert(big, c)
		end
		local a, b = TownDetail.pieces(shop(), 1), TownDetail.pieces(big, 1, false, 2)
		assert(#a == #b)
		for i, p in a do
			assert(math.abs(p.x * 2 - b[i].x) < 1e-6 and math.abs(p.w * 2 - b[i].w) < 1e-6)
		end
	end)

	test("town detail: one downpipe to a corner, and a garage's open bay isn't a door", function()
		local pipes = {}
		for _, p in TownDetail.pieces({ box(-10, 10, 0, 14, -8, 8, "8b4a36", "Brick") }, 1) do
			if p.s == "Cyl" and p.h > 10 then
				table.insert(pipes, p)
			end
		end
		assert(#pipes > 0)
		for i, a in pipes do
			for j, b in pipes do
				assert(i == j or math.abs(a.x - b.x) + math.abs(a.z - b.z) > 7, "two at a corner")
			end
		end
		local function knobs(shutter)
			return count(TownDetail.pieces({
				box(-10, 10, 0, 14, -8, 8, "263238", "Concrete"), box(-2, 2, 0.3, 7.3, 7.9, 8.1, "111417", "SmoothPlastic"),
				shutter and box(3, 7, 0.3, 7.3, 7.9, 8.1, "9aa5a8", "Metal") or nil,
			}, 1), function(p) return p.c == "d9b45a" end)
		end
		assert(knobs(false) == 1 and knobs(true) == 0, "the bay beside a shutter")
	end)

	test("town detail: winter lays snow and hangs icicles, and changes nothing else", function()
		local boxes = shop()
		table.insert(boxes, box(-10.6, 10.6, 13.4, 14.6, -8.6, 8.6, "2e7d32", "SmoothPlastic"))
		table.insert(boxes, box(-8, -6.4, 12, 18, -6, -4.2, "88534b", "Brick"))
		local plain, cold = TownDetail.pieces(boxes, 1), TownDetail.pieces(boxes, 1, nil, nil, nil, "winter")
		for i, p in plain do
			assert(cold[i].x == p.x and cold[i].y == p.y and cold[i].m == p.m)
		end
		assert(#cold > #plain)
		local snow, ice, smokes = 0, 0, 0
		for i = #plain + 1, #cold do
			assert(cold[i].m == "Snow" or cold[i].m == "Ice" or cold[i].s == "Smoke")
			if cold[i].m == "Snow" then
				snow += 1
			elseif cold[i].m == "Air" then
				smokes += 1
			else
				ice += 1
				assert(cold[i].y + cold[i].h / 2 < 14.6, "an icicle out of the top")
			end
		end
		assert(snow > 4 and ice >= 3 and smokes == 1, `{snow} {ice} {smokes}`)
	end)

	test("town detail: a bare lot gets nothing, and the Neon theme gets dark trim", function()
		assert(#TownDetail.pieces({ box(-10, 10, 0, 1, -8, 8, "b0bec5", "Concrete") }, 1) == 0)
		for _, p in TownDetail.pieces(shop(), 1, true) do
			assert(TownDetail.bright(p.c) < 0.45, p.c)
		end
	end)

	test("town detail: a lamp gets a lantern's frame, its glass still in sight", function()
		local glass = box(-4, -3.2, 6, 7, 8.4, 9.2, "f4e2c2", "SmoothPlastic", { lamp = "block" })
		local boxes = { box(-10, 10, 0, 14, -8, 8, "8b4a36", "Brick"), glass }
		local n = 0
		for _, p in TownDetail.pieces(boxes, 1) do
			if p.c == "2b323b" then
				n += 1
				assert(math.abs(p.x + 3.6) < 1 and math.abs(p.y - 6.5) < 1.2, "off its lamp")
				-- (Bars and plates only: none as wide and tall as the glass.)
				assert(p.h < 0.3 or p.w < 0.2, `{p.w} x {p.h} over the glass`)
			end
		end
		assert(n >= 7, `{n}`)
	end)

	test("town detail: a shop's yard keeps to its lot, off the walls, and has a back door with its bins", function()
		local boxes = shop()
		local lot = box(-13, 13, -1, 0.3, -12, 13, "eadfc8", "Pavement")
		local wall = #boxes
		for _, home in { false, true } do
			for _, season in { "winter", "summer" } do
				local without = TownDetail.pieces(shop(), 3, nil, nil, nil, season)
				local list = TownDetail.pieces(shop(), 3, nil, nil, nil, season, { lot = lot, home = home })
				assert(#list > #without + 20, `{#list} {#without}`)
				assert(count(list, function(p) return p.solid end) >= 1, "nothing behind")
				for _, p in list do
					if p.y < 3.5 and not p.slope then
						assert(p.x - p.w / 2 > lot.x0 - 0.1 and p.x + p.w / 2 < lot.x1 + 0.1 and p.z - p.d / 2 > lot.z0 - 0.1 and p.z + p.d / 2 < lot.z1 + 0.1, `{p.m} {p.c} off the lot`)
					end
					-- (What you can bump into stands outside the walls.)
					if p.solid then
						assert(p.x - p.w / 2 > 10 or p.x + p.w / 2 < -10 or p.z - p.d / 2 > 8 or p.z + p.d / 2 < -8, "in the wall")
					end
				end
			end
		end
		assert(#boxes == wall)
	end)

	test("street detail: every sidewalk prop and lamp post has some, small, close to it, and snow in winter only", function()
		local Street = require("../src/shared/StreetDetail")
		local kinds = { "lamp:cobra", "lamp:lantern", "lamp:globe", "prop:hydrant" }
		for _, k in require("../src/shared/Game/streetFurniture").PROPS do
			table.insert(kinds, "prop:" .. k)
		end
		for _, k in kinds do
			local winter, summer = Street.pieces(k, "winter"), Street.pieces(k, "summer")
			assert(winter and #winter > 0 and #winter <= 45, k)
			assert(count(winter, function(p) return p.m == "Snow" end) > 0, k)
			assert(count(summer, function(p) return p.m == "Snow" end) == 0, k)
			-- (Nothing reaches far off its spot, or under the pavement.)
			for _, p in winter do
				assert(math.abs(p.x) < 3.6 and math.abs(p.z) < 6.2 and p.y > 0 and p.y < 18.5, k)
				assert(p.w > 0 and p.h > 0 and p.d > 0, k)
			end
		end
		assert(Street.pieces("prop:nothing", "winter") == nil)
		assert(Street.pieces("decor:nil", "winter") == nil)
	end)

	test("park detail: real leaves, a flag that ripples, snow in winter only, close to each thing's spot", function()
		local Street = require("../src/shared/StreetDetail")
		local Park = require("../src/shared/ParkDetail")
		local Shapes = require("../src/shared/NatureShapes")
		local data = require("../src/shared/Game/data")
		local n = 0
		for k in Park.BUILD do
			local def = data.buildingDef(string.sub(k, 7))
			assert(def or k == "prop:planter", k)
			-- (Half its tiles, and a little over: a flower leaning out, a rope round a plinth.)
			local reach = if def then math.max(def.w, def.h) * 10 + 0.5 else 2
			for i, season in { "winter", "spring", "summer", "autumn", "winter", "summer" } do
				local level = if i > 4 then 10 else i
				local top = if k == "decor:clocktower" then 60 else 36
				local list = Street.pieces(k, season, level)
				assert(list and #list <= 360, k)
				for _, p in list do
					n += 1
					assert(p.w > 0 and p.h > 0 and p.d > 0 and p.y > -1 and p.y < top, k)
					assert(math.abs(p.x) < reach and math.abs(p.z) < reach, `{k} {p.x} {p.z}`)
					assert(season == "winter" or p.m ~= "Snow", k)
					assert(string.match(p.c, "^%x%x%x%x%x%x$"), k)
					if p.mesh then
						local name, role = string.match(p.mesh, "^nature:(%w+):(%w+)$")
						assert(Shapes[name][role], p.mesh)
					end
				end
			end
			-- (What a list takes off the screen it must put something in the place of from afar too.)
			if Street.hides(k, "winter") then
				assert(count(Street.pieces(k, "winter"), function(p) return p.far end) > 0, k)
			end
		end
		assert(n > 4000)
		assert(Street.hides("decor:tree", "summer") == nil and Street.hides("decor:tree", "winter"))
		-- The flag stays put at the pole, in one piece along its length, and never stands still.
		for t = 0, 4, 0.37 do
			assert(math.abs((Park.ripple(0, t))) < 1e-9)
			local last = 0
			for x = 0.1, 6.6, 0.1 do
				local z = Park.ripple(x, t)
				assert(math.abs(z - last) < 0.06 and math.abs(z) < 0.4)
				last = z
			end
		end
		assert(math.abs(Park.ripple(5, 0) - Park.ripple(5, 0.5)) > 0.05)
	end)

	test("road detail: every kind of tile gets wear that stays on its road, flat, and the same each time", function()
		local Street = require("../src/shared/StreetDetail")
		local Road = require("../src/shared/RoadDetail")
		assert(Street.road("nonsense", "winter") == nil)
		local most = 0
		for bits = 1, 15 do
			local arms = {}
			for i = 1, 4 do
				arms[i] = bit32.band(bits, 2 ^ (i - 1)) ~= 0
			end
			local straight = (not arms[3] and not arms[4]) or (not arms[1] and not arms[2])
			for n = 0, 23 do
				local xing = { false, false, false, false }
				if straight and n % 3 > 0 then
					for i = 1, 4 do
						xing[i] = arms[i] and (n % 3 == 2 or i % 2 == 1)
					end
				end
				local plain = straight and n % 3 == 0
				local tile = { x = n - 5, z = bits * 3 - 20, arms = arms, xing = xing, oneWay = if n % 2 == 0 then -1 else n % 4, drains = { plain and not arms[1], false, plain and not arms[3], false }, manhole = plain and n % 2 == 0, look = math.floor(n / 3) % 4, seed = n }
				local words = Road.write(tile)
				local back = Road.read(words)
				assert(Road.write(back) == words, words)
				for _, season in { "winter", "autumn", "summer" } do
					local list = Street.road(words, season)
					assert(#list > 3 and #list <= 130, `{words} {#list}`)
					most = math.max(most, #list)
					for _, p in list do
						local reach = math.sqrt(p.w * p.w + p.d * p.d) / 2
						assert(math.abs(p.x) <= 10.1 and math.abs(p.z) <= 10.1, words)
						assert(p.w > 0 and p.h > 0 and p.d > 0 and (reach < 10.1 or (p.pic and p.w <= 20 and p.d <= 20)), words)
						-- (Nothing a wheel or a shoe would be seen to go through.)
						assert(p.y + p.h / 2 < 1, `{words} {p.y} {p.h}`)
						assert(p.solid ~= true, words)
						assert(season == "winter" or p.m ~= "Snow", words)
					end
				end
				assert(Street.road(words, "summer") == Street.road(words, "summer"))
			end
		end
		print("road detail: at most", most, "pieces a tile")
	end)

	test("a bunch of balls in one mesh grows a plant for each, whichever side of a tenth it measures", function()
		local Yard = require("../src/shared/TownYard")
		for _, d in { 0.7499, 0.7501 } do
			local arch = { x0 = -1.95, x1 = 1.95, y0 = 8, y1 = 9.55, z0 = 0, z1 = d, c = "2e7d32", m = "SmoothPlastic" }
			local found = Yard.plants({ arch })
			assert(#found >= 3, #found)
			for _, one in found do
				assert((one :: any).from == arch and one.b.x0 > -2.1 and one.b.x1 < 2.1)
			end
		end
	end)
end
