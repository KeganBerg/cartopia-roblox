-- The Coast to Coast's way, from the roads themselves (for tools/coast/route.luau and its test).
local R = require("../../src/shared/WorldRoute") :: any
local L = require("../../src/shared/Landscape") :: any
local M = require("../../src/shared/Metro") :: any
local S = require("../../src/shared/Snowcrest") :: any

local Way = {}

Way.CORNER = 16

-- Every point of it: from Peak Fuel by the lake in Alpenglow Village, over Whitepine Pass, round the
-- farms, up the highway, round Velora and back, over the plain past the Hub, and down through the
-- Sundown Gap to the end of Hoodoo Road.
function Way.points(): { { number } }
	-- (No player's town streets in the net: one left loaded would be a short cut.)
	R.town(R.plot(702 * 2, 0) or 0, 0, {})
	local sx, sz = S.toWorld(330, 9943)
	local hd = L.DESERT_ROADS.hoodoo
	local e = hd[#hd - 2]
	local function city(i: number, j: number): { number }
		local x, z = M.toWorld(M.U_LINES[i], M.V_LINES[j])
		return { x, z }
	end
	local W = {
		{ sx, sz }, { 5420, -5420 },
		city(10, 1), city(10, 9), city(18, 9), city(18, 1), city(10, 1),
		{ -5400, -3900 }, { -2106, -2106 }, { -2106, -702 }, { -702, -702 }, { 702, -702 }, { 702, 702 }, { 702, 2106 },
		{ 5470, 2106 }, { 5420, 5420 }, { 6816, 6816 }, { e[1], e[2] },
	}
	local all: { { number } } = {}
	for i = 2, #W do
		local w = R.find(W[i - 1][1], W[i - 1][2], { x = W[i][1], z = W[i][2] })
		for k = 2, #w - 1 do
			local p, q = w[k], all[#all]
			if not q or (p[1] - q[1]) ^ 2 + (p[3] - q[3]) ^ 2 > 9 then
				table.insert(all, p)
			end
		end
	end
	-- (Each leg runs to the middle of its crossroads and the next sets off from it, over into its own
	-- lane: those few points become the one where the two lanes cross.)
	local done = 1
	for k = 2, #W - 1 do
		local from: number?, to: number? = nil, nil
		for i = done + 1, #all do
			local p = all[i]
			if (p[1] - W[k][1]) ^ 2 + (p[3] - W[k][2]) ^ 2 < Way.CORNER ^ 2 and (not to or i <= to + 1) then
				from, to = from or i, i
			end
		end
		if from and to and from > 1 and to < #all then
			local a, b, c, d = all[from - 1], all[from], all[to], all[to + 1]
			local ux, uz, vx, vz = b[1] - a[1], b[3] - a[3], d[1] - c[1], d[3] - c[3]
			local cross = ux * vz - uz * vx
			local x, z = (b[1] + c[1]) / 2, (b[3] + c[3]) / 2
			if math.abs(cross) > 0.3 * math.sqrt((ux * ux + uz * uz) * (vx * vx + vz * vz)) then
				local f = ((c[1] - a[1]) * vz - (c[3] - a[3]) * vx) / cross
				x, z = a[1] + ux * f, a[3] + uz * f
			end
			for _ = from, to do
				table.remove(all, from)
			end
			done = from
			table.insert(all, from, { x, (b[2] + c[2]) / 2, z })
		end
	end
	return all
end

-- The same line with the points on its straights left out (Douglas-Peucker, a quarter stud).
function Way.simple(pts: { { number } }): { { number } }
	local keep = {}
	keep[1], keep[#pts] = true, true
	local stack = { { 1, #pts } }
	while #stack > 0 do
		local s = table.remove(stack) :: { number }
		local a, b = pts[s[1]], pts[s[2]]
		local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
		local l2 = math.max(dx * dx + dy * dy + dz * dz, 1e-9)
		local far, at = 0.25, 0
		for i = s[1] + 1, s[2] - 1 do
			local p = pts[i]
			local f = math.clamp(((p[1] - a[1]) * dx + (p[2] - a[2]) * dy + (p[3] - a[3]) * dz) / l2, 0, 1)
			local d = math.sqrt((p[1] - a[1] - dx * f) ^ 2 + (p[2] - a[2] - dy * f) ^ 2 + (p[3] - a[3] - dz * f) ^ 2)
			if d > far then
				far, at = d, i
			end
		end
		if at > 0 then
			keep[at] = true
			table.insert(stack, { s[1], at })
			table.insert(stack, { at, s[2] })
		end
	end
	local out = {}
	for i, p in pts do
		if keep[i] then
			table.insert(out, p)
		end
	end
	return out
end

return Way
