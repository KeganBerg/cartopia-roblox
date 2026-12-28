--!strict
-- The guide line's way as the maps draw it (client/Popups/CityMap): only the points that show at the
-- map's size, and which of its pieces are still ahead. The pieces are made once for a way; as you
-- drive only the first one moves (it used to be every piece made again twice a second, and the game
-- stuttered all the way there: Studio, 2026-12-28).
-- Plain Luau, so the tests can check it (tests/routeline).

local RouteLine = {}

-- Which of `pts` ({ x, y }) to keep, first and last always, so the line through them is never further
-- than `slack` from any point left out. In order.
function RouteLine.thin(pts: { { number } }, slack: number): { number }
	local n = #pts
	if n <= 2 then
		local all = {}
		for k = 1, n do
			table.insert(all, k)
		end
		return all
	end
	local keep: { [number]: boolean } = { [1] = true, [n] = true }
	local stack = { { 1, n } }
	while #stack > 0 do
		local span = table.remove(stack) :: { number }
		local i, j = span[1], span[2]
		local a, b = pts[i], pts[j]
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local len2 = dx * dx + dy * dy
		local far, at = slack * slack, 0
		for k = i + 1, j - 1 do
			local p = pts[k]
			local f = if len2 > 0 then math.clamp(((p[1] - a[1]) * dx + (p[2] - a[2]) * dy) / len2, 0, 1) else 0
			local d = (p[1] - a[1] - dx * f) ^ 2 + (p[2] - a[2] - dy * f) ^ 2
			if d > far then
				far, at = d, k
			end
		end
		if at > 0 then
			keep[at] = true
			table.insert(stack, { i, at })
			table.insert(stack, { at, j })
		end
	end
	local out = {}
	for k = 1, n do
		if keep[k] then
			table.insert(out, k)
		end
	end
	return out
end

-- The piece you're on (piece j runs from kept[j] to kept[j + 1]) when you're on the way's `leg`.
function RouteLine.piece(kept: { number }, leg: number): number
	local lo, hi = 1, math.max(1, #kept - 1)
	while lo < hi do
		local mid = (lo + hi) // 2
		if kept[mid + 1] > leg then
			hi = mid
		else
			lo = mid + 1
		end
	end
	return lo
end

-- Whether a piece from a to b touches a map w by h (with `edge` to spare).
function RouteLine.on(a: { number }, b: { number }, w: number, h: number, edge: number): boolean
	return math.max(a[1], b[1]) >= -edge and math.min(a[1], b[1]) <= w + edge and math.max(a[2], b[2]) >= -edge and math.min(a[2], b[2]) <= h + edge
end

return RouteLine
