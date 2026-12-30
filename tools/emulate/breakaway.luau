--!nocheck
-- Pictures of what stands in the world for the Breakaway (shared/BreakawayProps): a farm ditch, the
-- broken bridge over Coyote Gorge, a poster, and its trail:
--
--   VIEW=<name> lune run tools/emulate/breakaway.luau
--   node tools/emulate/render.mjs <web repo> build/breakaway.json out.png - "$(cat build/breakaway-cam.json)"
--
-- VIEW: ditch (its run up), ditchside, bridge, bridgeside, poster, posterback, trail. The ground is tiles
-- at the world's heights (Roblox draws smooth terrain); the car's a stand-in box.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")

local B = require("../../src/shared/Breakaway")
local WorldRoute = require("../../src/shared/WorldRoute")
local Landscape = require("../../src/shared/Landscape")
local QuestProps = require("../../src/shared/QuestProps")

local VIEW = process.env.VIEW or "ditch"
local parts = {}
local function hex(c)
	return string.lower(string.gsub(c, "#", ""))
end
local function mul(a, b)
	local o = {}
	for i = 0, 2 do
		for j = 0, 2 do
			o[i * 3 + j + 1] = a[i * 3 + 1] * b[j + 1] + a[i * 3 + 2] * b[j + 4] + a[i * 3 + 3] * b[j + 7]
		end
	end
	return o
end
local function rotY(t)
	local c, s = math.cos(t), math.sin(t)
	return { c, 0, s, 0, 1, 0, -s, 0, c }
end
local function rotZ(t)
	local c, s = math.cos(t), math.sin(t)
	return { c, -s, 0, s, c, 0, 0, 0, 1 }
end
local function rotX(t)
	local c, s = math.cos(t), math.sin(t)
	return { 1, 0, 0, 0, c, -s, 0, s, c }
end
local function addWorld(p)
	if p.t == 1 and not p.text then
		return
	end
	local r = p.r
	local q = {
		shape = if p.s == "Egg" then "Ball" elseif p.s == "Truss" then "Block" else p.s,
		size = { p.w, p.h, p.d },
		cf = { p.x, p.y, p.z, r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9] },
		color = hex(p.c or "#999999"),
		material = p.m or "SmoothPlastic",
		transparency = p.t or 0,
	}
	if p.text then
		q.text = { text = p.text, face = "Front", fg = hex(p.tc or "#ffffff"), bg = hex(p.c), font = if p.font == "PermanentMarker" then "PermanentMarker" else "LuckiestGuy" }
	end
	table.insert(parts, q)
end


local function markOf(k, what)
	local w = B.way(k)
	for _, m in w.marks do
		if m.what == what then
			return w, m.s
		end
	end
end
-- (along, side, up) of a spot on a way.
local function spot(w, s, side, up)
	local x, y, z, dx, dz = B.at(w, s)
	return { x - dz * side, y + up, z + dx * side }
end
local fw, fs_ = markOf(2, "leap")
local gw, gs = markOf(5, "jump")
local posters = {}
local groups = QuestProps.build(process.env.SEASON or "summer")
for _, g in groups do
	if string.find(g.id, "breakPoster") then
		table.insert(posters, g)
	end
end
local pg = posters[tonumber(process.env.N or "1")]
local function face(g, d)
	return { { g.x - math.sin(g.yaw) * d, g.y + 6.5, g.z - math.cos(g.yaw) * d }, { g.x, g.y + 5.5, g.z } }
end
local VIEWS = {
	ditch = { spot(fw, fs_ - 62, 10, 15), spot(fw, fs_, 0, 1) },
	ditchside = { spot(fw, fs_ - 6, 48, 9), spot(fw, fs_, 0, 1) },
	bridge = { spot(gw, gs - 118, 12, 18), spot(gw, gs, 0, 4) },
	bridgeside = { spot(gw, gs - 10, 92, 16), spot(gw, gs, 0, 0) },
	poster = face(pg, 17),
	posterback = face(pg, -17),
	posterroad = { spot(B.way(1), 610, 0, 11), { pg.x, pg.y + 5, pg.z } },
	trail = { spot(B.way(1), 2960, 5, 12), spot(B.way(1), 3050, 0, 1) },
}
local view = VIEWS[VIEW]
local at = view[2]
local function near(x, z, r)
	return (x - at[1]) ^ 2 + (z - at[3]) ^ 2 < r * r
end
local R = tonumber(process.env.R or "150")
local Landscape = require("../../src/shared/Landscape")
local desert = string.find(VIEW, "bridge") ~= nil
local T = 4
for gx = math.floor((at[1] - R) / T), math.ceil((at[1] + R) / T) do
	for gz = math.floor((at[3] - R) / T), math.ceil((at[3] + R) / T) do
		local x, z = gx * T + T / 2, gz * T + T / 2
		if near(x, z, R) then
			local h = WorldRoute.ground(x, z)
			local road = Landscape.road(x, z) < 14
			addWorld({ s = "Block", x = x, y = h - 4, z = z, w = T, h = 8, d = T, c = if road then "#44474c" elseif desert then "#c9854f" else "#6f9a4a", m = if road then "Asphalt" elseif desert then "Sand" else "Grass", r = rotY(0) })
		end
	end
end
for _, g in groups do
	if g.quest == "breakaway" and near(g.x, g.z, R) then
		local c, s = math.cos(g.yaw), math.sin(g.yaw)
		for _, p in g.pieces do
			-- (As client/Farmland.make turns them.)
			local r = mul(mul(rotY(g.yaw + (p.ry or 0)), rotZ(p.rz or 0)), rotX(p.rx or 0))
			addWorld({ s = p.s, x = g.x + p.u * c + p.v * s, y = g.y + p.y, z = g.z - p.u * s + p.v * c, w = p.w, h = p.h, d = p.d, c = p.c, m = p.m, t = p.t, text = p.text, tc = p.tc, font = p.font, r = r })
		end
	end
end
if VIEW == "trail" then
	local w = B.way(1)
	for i = 327, 370 do
		for _, o in { -3.1, 3.1, 0 } do
			local function at2(s)
				return spot(w, s, o + (if o == 0 then math.sin(s * 0.06) * 0.9 + math.sin(s * 0.13) * 0.35 else 0), if o == 0 then 0.15 else 0.1)
			end
			local a, b = at2(i * 9), at2(i * 9 + 9)
			local l = math.sqrt((b[1] - a[1]) ^ 2 + (b[3] - a[3]) ^ 2)
			addWorld({ s = "Block", x = (a[1] + b[1]) / 2, y = (a[2] + b[2]) / 2, z = (a[3] + b[3]) / 2, w = if o == 0 then 0.3 else 1.6, h = 0.05, d = l + 0.04, c = if o == 0 then "#dfe4ea" else "#1d191c", t = 0.25, r = mul(rotY(math.atan2(b[1] - a[1], b[3] - a[3])), rotX(-math.atan((b[2] - a[2]) / l))) })
		end
	end
end
fs.writeDir("build")
fs.writeFile("build/breakaway.json", serde.encode("json", { parts = parts }))
fs.writeFile("build/breakaway-cam.json", serde.encode("json", { from = view[1], at = view[2], fov = 55, far = 9000 }))
print(`{#parts} parts`)
