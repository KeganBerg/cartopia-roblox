--!strict
-- Keeps the countryside's far copy (tools/landfar/dump.luau, drawn by tools/models export.test.tsx
-- landfarMesh) out of the Hollow Peak Tunnel (shared/Landscape.TUNNEL).
--
-- The far copy is one height grid, STEP studs apart, sunk SINK under the real ground. Over the
-- tunnel the mountain stands 50 to 200 studs over its road, but at each portal it drops to the
-- road in a few studs, so the grid's facets there ran from the cutting's floor up the mountain
-- straight through the tunnel: a rock-coloured slab across its road and a flat wall a few rings in
-- (Kegan, 2026-12-18: rocks and a wall, "Finish to Highvale"). A height grid can't have a hole
-- through it, so:
--   * the base grid is lowered along the tunnel (a trench under its floor), point by point until
--     no facet passes through the bore, and
--   * the facets that changed are drawn again at their true heights as a lid (every one that
--     keeps clear of the bore), so from afar the mountain stands whole over the tunnel.
-- Up close the real Terrain covers both (the far copy is sunk under it); the trench only shows
-- where a facet of the true mountain had to go (in the cutting at each portal).

local Landscape = require("../../src/shared/Landscape")

local Tunnel = {}

Tunnel.SINK = 6 -- export.test.tsx sinks the whole far copy this far under the real ground
local T = Landscape.TUNNEL
-- How far round the bore a facet counts as in it: a little past its carved sides and roof, and
-- under its road (the real road's top hides anything lower).
local SIDE = T.BORE + 1
local OVER = T.ROOF + 2
local UNDER = 1
-- Where a lowered point goes: this far under the tunnel road's top (in the drawn, sunk copy).
local DROP = 2
-- (Only the grid round the tunnel is looked at.)
local AROUND = 200

-- Whether the drawn facet (a, b, c: { x, y, z } in studs, as drawn: already sunk) passes through
-- the tunnel's bore anywhere.
function Tunnel.crosses(a: { number }, b: { number }, c: { number }): boolean
	-- (Quick: is any corner near the tunnel at all?)
	local near = false
	for _, p in { a, b, c } do
		local s, cc = Landscape.tunnelFrame(p[1], p[3])
		if s > -AROUND and s < T.len + AROUND and math.abs(cc) < AROUND then
			near = true
		end
	end
	if not near then
		return false
	end
	local K = 24
	for u = 0, K do
		for v = 0, K - u do
			local w = K - u - v
			local x = (a[1] * u + b[1] * v + c[1] * w) / K
			local y = (a[2] * u + b[2] * v + c[2] * w) / K
			local z = (a[3] * u + b[3] * v + c[3] * w) / K
			local s, cc = Landscape.tunnelFrame(x, z)
			if s >= -2 and s <= T.len + 2 and math.abs(cc) <= SIDE then
				local top = Landscape.tunnelTop(s)
				if y > top - UNDER and y < top + OVER then
					return true
				end
			end
		end
	end
	return false
end

-- The two facets of the grid square with corners a (i, j), b (i + 1, j), c (i, j + 1), e (i + 1,
-- j + 1), split along the diagonal nearer level, as export.test.tsx splits it (keep in step).
function Tunnel.split(h: { number }, a: number, b: number, c: number, e: number): { { number } }
	if math.abs(h[a] - h[e]) <= math.abs(h[b] - h[c]) then
		return { { a, c, e }, { a, e, b } }
	end
	return { { a, c, b }, { b, c, e } }
end

-- Fits the grid round the tunnel (see the top): heights (1-based, row j * (n + 1) + i + 1 for
-- the point at x0 + i * step, x0 + j * step; -9999 where there's none) are lowered in place, and
-- the lid comes back as facets { k1, k2, k3, h1, h2, h3 } (0-based grid indices, as the export
-- counts them, and their true heights, unsunk).
function Tunnel.fit(heights: { number }, n: number, x0: number, step: number): { { number } }
	local N = n + 1
	local before = table.clone(heights)
	local function point(h: { number }, k: number): { number }
		local q = k - 1
		return { x0 + (q % N) * step, h[k] - Tunnel.SINK, x0 + (q // N) * step }
	end
	-- The squares near the tunnel.
	local squares: { { number } } = {}
	for j = 0, n - 1 do
		for i = 0, n - 1 do
			local s, c = Landscape.tunnelFrame(x0 + (i + 0.5) * step, x0 + (j + 0.5) * step)
			if s > -AROUND and s < T.len + AROUND and math.abs(c) < AROUND then
				local k = { j * N + i + 1, j * N + i + 2, (j + 1) * N + i + 1, (j + 1) * N + i + 2 }
				if heights[k[1]] ~= -9999 and heights[k[2]] ~= -9999 and heights[k[3]] ~= -9999 and heights[k[4]] ~= -9999 then
					table.insert(squares, k)
				end
			end
		end
	end
	-- Lowered until no facet passes through: each corner of one that does goes under the road.
	local lowered: { [number]: boolean } = {}
	for _ = 1, 100 do
		local any = false
		for _, k in squares do
			for _, t in Tunnel.split(heights, k[1], k[2], k[3], k[4]) do
				if Tunnel.crosses(point(heights, t[1]), point(heights, t[2]), point(heights, t[3])) then
					for _, q in t do
						local p = point(heights, q)
						local s = Landscape.tunnelFrame(p[1], p[3])
						local floor = Landscape.tunnelTop(s) + Tunnel.SINK - DROP
						if heights[q] > floor then
							heights[q] = math.floor(floor * 10) / 10
							lowered[q] = true
							any = true
						end
					end
				end
			end
		end
		if not any then
			break
		end
	end
	-- The lid: every facet of the true grid that a lowered point changed, unless it's one that
	-- passed through.
	local lid: { { number } } = {}
	for _, k in squares do
		if not (lowered[k[1]] or lowered[k[2]] or lowered[k[3]] or lowered[k[4]]) then
			continue
		end
		for _, t in Tunnel.split(before, k[1], k[2], k[3], k[4]) do
			if not (lowered[t[1]] or lowered[t[2]] or lowered[t[3]]) then
				continue
			end
			if Tunnel.crosses(point(before, t[1]), point(before, t[2]), point(before, t[3])) then
				continue
			end
			table.insert(lid, { t[1] - 1, t[2] - 1, t[3] - 1, before[t[1]], before[t[2]], before[t[3]] })
		end
	end
	return lid
end

-- The patch of the far land that gets no backing (tools/models build.mjs: its backing, sunk 30
-- studs under the land, would stand in the tunnel): an oblong round the tunnel in its frame.
Tunnel.BARE = {
	x0 = T.x0, z0 = T.z0, ax = T.ax, az = T.az, cx = T.cx, cz = T.cz,
	s0 = -80, s1 = T.len + 80, c = 90,
}

return Tunnel
