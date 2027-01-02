--!nocheck
-- The pieces shared/Facades builds over one tile of windows (4 across by day, 16 across for the lit
-- ones at night, both from x = 0; 8 floors up by day, 16 at night), for each
-- style, as JSON for tools/citytex/build.mjs to draw the far window pictures from.
--   luau tools/citytex/pieces.luau
local Facades = require("../../src/shared/Facades")

local W, H = Facades.TILE_U * Facades.CELL, Facades.GLOW_V * Facades.CELL
-- A face whose lit windows aren't slid (Facades.glowShift), so the night picture is the plain tile.
local seed = 1
while true do
	local u, v = Facades.glowShift(seed)
	if u == 0 and v == 0 then
		break
	end
	seed += 1
end

local function row(p: any, shift: number): string
	local function q(v: any): string
		return if v == nil then "null" elseif type(v) == "string" then `"{v}"` else string.format("%.4f", v)
	end
	return `[{q(p.n)},{q(p.x + shift)},{q(p.y)},{q(p.z)},{q(p.w)},{q(p.h)},{q(p.d)},{q(p.c)},{q(p.t)},{q(p.k)},{q(p.lit)},{q(p.s)},{q(p.m)}]`
end

local styles, shine = {}, {}
for _, style in Facades.STYLES do
	-- (The middle of a face nine tiles wide, from its 17th window: no corner in it, a whole tile of
	-- lit windows, and its neighbours' pieces reach in.)
	local f = Facades.face(W * 9, H, "#ffffff", seed, style)
	local rows = {}
	for ci = 3, 8 do
		for cj = 0, 3 do
			for _, list in { Facades.chunk(f, ci, cj), Facades.furnish(f, ci, cj) } do
				for _, p in list do
					table.insert(rows, row(p, W / 2))
				end
			end
		end
	end
	table.insert(shine, `"{style.name}":{style.shine}`)
	table.insert(styles, `"{style.name}":[{table.concat(rows, ",\n")}]`)
end
print(`\{"cell":{Facades.CELL},"across":{Facades.TILE_U},"glowAcross":{Facades.GLOW_U},"h":{Facades.TILE_V * Facades.CELL},"glowH":{H},"shine":\{{table.concat(shine, ",")}},"styles":\{{table.concat(styles, ",\n")}}}`)
