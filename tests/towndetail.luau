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

	test("town detail: a bare lot gets nothing, and the Neon theme gets dark trim", function()
		assert(#TownDetail.pieces({ box(-10, 10, 0, 1, -8, 8, "b0bec5", "Concrete") }, 1) == 0)
		for _, p in TownDetail.pieces(shop(), 1, true) do
			assert(TownDetail.bright(p.c) < 0.45, p.c)
		end
	end)
end
