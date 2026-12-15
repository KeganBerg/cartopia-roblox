--!strict
-- Where building bubbles go so none draws over another (client/Jobs.spread): pure screen maths,
-- so tests/bubbles.luau runs it in plain Luau.

local BubbleSpread = {}

local GAP = 4
-- The furthest a bubble moves to find room (pixels): up, and to either side.
local LIFT_MAX = 90
local SIDE_MAX = 60

export type Rect = { x: number, top: number, bottom: number, w: number, order: number }

-- Pure: screen rects (order = placing order, lowest first) -> each one's nudge in pixels
-- { dx, dy } (dy <= 0, up the screen), or false where there's no room. (tests/bubbles.luau.)
function BubbleSpread.place(rects: { Rect }): { { number } | false }
	local idx = {}
	for i = 1, #rects do
		idx[i] = i
	end
	table.sort(idx, function(a, c)
		return rects[a].order < rects[c].order
	end)
	local placed: { { x: number, w: number, top: number, bottom: number } } = {}
	local out: { { number } | false } = {}
	for _, i in idx do
		local r = rects[i]
		-- Only those it could reach matter.
		local near = {}
		for _, o in placed do
			if math.abs(o.x - r.x) < (o.w + r.w) / 2 + GAP + SIDE_MAX and o.top < r.bottom + GAP and o.bottom > r.top - LIFT_MAX - GAP then
				table.insert(near, o)
			end
		end
		local function free(dx: number, dy: number): boolean
			for _, o in near do
				if math.abs(r.x + dx - o.x) < (r.w + o.w) / 2 + GAP - 0.01 and r.top + dy < o.bottom + GAP - 0.01 and r.bottom + dy > o.top - GAP + 0.01 then
					return false
				end
			end
			return true
		end
		local best: { number }? = nil
		if free(0, 0) then
			best = { 0, 0 }
		else
			-- Every spot that sits flush against one already placed: beside it, or above it.
			local xs, ys = { 0 }, { 0 }
			for _, o in near do
				table.insert(xs, o.x + (o.w + r.w) / 2 + GAP - r.x)
				table.insert(xs, o.x - (o.w + r.w) / 2 - GAP - r.x)
				table.insert(ys, o.top - GAP - r.bottom)
			end
			local cost = math.huge
			for _, dx in xs do
				if math.abs(dx) <= SIDE_MAX then
					for _, dy in ys do
						local c = dx * dx + dy * dy
						if dy <= 0 and -dy <= LIFT_MAX and c < cost and free(dx, dy) then
							best, cost = { dx, dy }, c
						end
					end
				end
			end
		end
		if best then
			out[i] = best
			table.insert(placed, { x = r.x + best[1], w = r.w, top = r.top + best[2], bottom = r.bottom + best[2] })
		else
			out[i] = false
		end
	end
	return out
end

return BubbleSpread
