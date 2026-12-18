--!nocheck
-- Writes, as JSON for tools/check/signtext.mjs: shared/SignText's font metrics and shifts, and
-- every lettered piece client/Farmland draws (Meridian, Downtown Highvale, the outskirts, shop
-- floors, tower floors, farmsteads, the rim camps and their road posts) with the padding Farmland
-- gives it (SignText.inset).
--
--   luau tools/check/signtext.luau [season]

local SignText = require("../../src/shared/SignText")
local Metro = require("../../src/shared/Metro")
local Downtown = require("../../src/shared/Downtown")
local Landscape = require("../../src/shared/Landscape")
local MetroEdge = require("../../src/shared/MetroEdge")
local Interiors = require("../../src/shared/Interiors")
local Floors = require("../../src/shared/Floors")
local FarmProps = require("../../src/shared/FarmProps")

local season = ({ ... } :: any)[1] or "winter"

local function str(v: string): string
	return '"' .. v:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n") .. '"'
end

local out = {}
for name, m in SignText.METRICS do
	if type(m) == "table" then
		table.insert(out, string.format('%s:{"upm":%d,"asc":%d,"desc":%d,"gap":%d,"capTop":%d,"capFoot":%d,"upper":%.3f,"lower":%.3f,"space":%.3f,"shift":%.6f}', str(name), m.upm, m.asc, m.desc, m.gap, m.capTop, m.capFoot, m.upper, m.lower, m.space, SignText.shift(name)))
	else
		table.insert(out, string.format('%s:{"plain":true,"shift":%.6f}', str(name), SignText.shift(name)))
	end
end

-- Every lettered piece, once per (kind, text, font, size): where it's from, as Farmland pads it.
local pieces, seen = {}, {}
local function walk(v: any, where: string, depth: number)
	if type(v) ~= "table" or depth > 8 then
		return
	end
	if type(v.text) == "string" and v.text ~= "" and type(v.w) == "number" and type(v.h) == "number" then
		local font = v.font or "LuckiestGuy"
		local outline = if v.ts == "none" then 0 else SignText.outline(v.h * 20, if v.ts then 2 else 6)
		local key = `{v.n}|{v.text}|{font}|{v.w}|{v.h}|{v.pad}|{outline}`
		if not seen[key] then
			seen[key] = true
			local px, py = SignText.inset(v.w * 20, v.h * 20, v.pad, outline)
			table.insert(pieces, string.format('{"where":%s,"n":%s,"text":%s,"font":%s,"w":%.4f,"h":%.4f,"outline":%d,"px":%d,"py":%d,"ticker":%s,"rich":%s}', str(where), str(tostring(v.n)), str(v.text), str(font), v.w * 20, v.h * 20, outline, px, py, tostring(v.ticker == true), tostring(v.rich == true)))
		end
		return
	end
	for _, x in v do
		walk(x, where, depth + 1)
	end
end

walk(Metro.spots(season), "Meridian", 0)
walk(Metro.fixed(season), "Meridian", 0)
walk(Downtown.spots(Landscape, season), "Highvale", 0)
walk(MetroEdge.fixed(season), "outskirts", 0)
for _, kind in Interiors.ALL do
	for _, w in { 22, 34, 48 } do
		walk((Interiors.unit(kind, w, 7)), `{kind} shop`, 0)
	end
end
local lobbies = Metro.lobbies()
for i = 1, #lobbies, 4 do
	local plan = Floors.plan(lobbies[i], i)
	for k = 1, #plan do
		walk((Floors.room(plan[k])), `{plan[k].kind} floor`, 0)
	end
end
for _, k in { "farm", "orchard", "windmill", "dairy", "vineyard", "ranch" } do
	walk(FarmProps.pieces(k, 3, season), `{k} farmstead`, 0)
end
for _, c in Landscape.CAMPS do
	walk(FarmProps.camp(c.kind, c.name, c.seed, season), `camp {c.name}`, 0)
	walk(FarmProps.campPost(c.name, season), `camp post {c.name}`, 0)
end

-- The Old Meridian Road's lettering (server/Landscape builds it: no outline, padded the same way),
-- each as its lettered face.
local OldRoad = require("../../src/shared/OldRoad")
for _, p in OldRoad.pieces(season) do
	if p.text then
		local w, h = OldRoad.face(p)
		walk({ n = p.n, text = p.text, w = w, h = h, ts = "none" }, "Old Meridian Road", 0)
	end
end

print(`\{"metrics":\{{table.concat(out, ",")}},"pieces":[{table.concat(pieces, ",")}]}`)
