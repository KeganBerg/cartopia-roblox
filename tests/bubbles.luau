--!nocheck
-- Tests for shared/BubbleSpread: building bubbles in a town never draw over each other.

local BubbleSpread = require("../src/shared/BubbleSpread")

local function rect(x, y, w, h, order)
	return { x = x, top = y, bottom = y + h, w = w, order = order }
end

-- Every pair of placed rects, moved by their nudges, keeps clear of each other.
local function clear(rects, moves)
	for i, a in rects do
		for j, b in rects do
			if i < j and moves[i] and moves[j] then
				local ax, ay = a.x + moves[i][1], a.top + moves[i][2]
				local bx, by = b.x + moves[j][1], b.top + moves[j][2]
				local overX = math.abs(ax - bx) < (a.w + b.w) / 2
				local overY = ay < by + (b.bottom - b.top) and by < ay + (a.bottom - a.top)
				assert(not (overX and overY), `bubbles {i} and {j} overlap`)
			end
		end
	end
end

return function(test)
	test("bubbles: ones apart stay where they are", function()
		local rects = { rect(100, 100, 80, 38, 1), rect(300, 100, 80, 38, 2) }
		local moves = BubbleSpread.place(rects)
		assert(moves[1][1] == 0 and moves[1][2] == 0 and moves[2][1] == 0 and moves[2][2] == 0)
	end)
	test("bubbles: a row of towers' bubbles spread out, the nearest kept on its roof", function()
		-- The showcase row: four bubbles stepping up and right, 25 px apart.
		local rects = {}
		for i = 1, 4 do
			table.insert(rects, rect(455 + (i - 1) * 25, 260 - (i - 1) * 35, 80, 38, i))
		end
		local moves = BubbleSpread.place(rects)
		assert(moves[1][1] == 0 and moves[1][2] == 0, "the nearest doesn't move")
		for i = 1, 4 do
			assert(moves[i], `bubble {i} found room`)
			assert(moves[i][2] <= 0, "never pushed down into its building")
			assert(math.abs(moves[i][1]) <= 60 and -moves[i][2] <= 90, "stays near its building")
		end
		clear(rects, moves)
	end)
	test("bubbles: a crowd hides what has no room and keeps ready coins first", function()
		local rects = {}
		-- 30 bubbles on one spot: the first placed is a ready coin (order 0).
		for i = 1, 30 do
			table.insert(rects, rect(400, 300, 80, 38, if i == 30 then 0 else i))
		end
		local moves = BubbleSpread.place(rects)
		assert(moves[30] and moves[30][1] == 0 and moves[30][2] == 0, "the ready coin keeps its spot")
		local shown, hidden = 0, 0
		for i = 1, 30 do
			if moves[i] then
				shown += 1
			else
				hidden += 1
			end
		end
		assert(shown > 1 and hidden > 0, `{shown} shown, {hidden} hidden`)
		clear(rects, moves)
	end)
	test("bubbles: a big random town never overlaps", function()
		local seed = 7
		local function rand(n)
			seed = (seed * 1103515245 + 12345) % 2147483648
			return seed % n
		end
		for _ = 1, 20 do
			local rects = {}
			for i = 1, 60 do
				table.insert(rects, rect(rand(1200), rand(700), 48 + rand(100), if rand(3) == 0 then 56 else 38, rand(1000)))
			end
			clear(rects, BubbleSpread.place(rects))
		end
	end)
end
