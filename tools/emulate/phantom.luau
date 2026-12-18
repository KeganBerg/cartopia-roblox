--!nocheck
-- Pictures of the Phantom of the Highway's places (shared/Phantom): the highway's city end with
-- Danny's memorial, the start box and the Phantom waiting (a pale stand-in box the car's size: the
-- real model arrives with a publish), the other memorials, and a route's rings:
--
--   VIEW=<name> lune run tools/emulate/phantom.luau
--   node tools/emulate/render.mjs <web repo> build/phantom.json out.png - "$(cat build/phantom-cam.json)"
--
-- VIEW: start (the box and the waiting Phantom), danny (his memorial close), rosa, ray, lucy (theirs),
-- route1..3 (that route's rings from above at its start). The city round the highway, Highvale's
-- streets as flat strips and the ground as tiles at Landscape heights.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")

local Ph = require("../../src/shared/Phantom")
local Metro = require("../../src/shared/Metro")
local Landscape = require("../../src/shared/Landscape")
local QuestProps = require("../../src/shared/QuestProps")

local VIEW = process.env.VIEW or "start"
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

-- Where the camera looks: { from, at }.
local sp = Ph.spots()
local bx, by, bz = Ph.box()
local wx, wy, wz = Ph.waitAt()
local ax, az = Ph.AHEAD[1], Ph.AHEAD[2]
local al = math.sqrt(ax * ax + az * az)
ax, az = ax / al, az / al
local function memView(s, dist, h)
	local fx, fz = -math.sin(s.yaw), -math.cos(s.yaw)
	return { { s.x + fx * dist + fz * 3, s.y + h, s.z + fz * dist - fx * 3 }, { s.x, s.y + 2.5, s.z } }
end
local VIEWS = {
	start = { { bx - ax * 70 - az * 30, by + 22, bz - az * 70 + ax * 30 }, { bx + ax * 20, by + 2, bz + az * 20 } },
	danny = memView(sp.danny, 12, 4),
	rosa = memView(sp.rosa, 12, 4),
	ray = memView(sp.ray, 12, 4),
	lucy = memView(sp.lucy, 12, 4),
}
for k, r in Ph.ROUTES do
	local i = math.min(#r.path, 300)
	local p = r.path[i]
	VIEWS["route" .. k] = { { p[1] - 260, p[3] + 380, p[2] - 260 }, { p[1], p[3], p[2] } }
end
local view = VIEWS[VIEW]
local at = view[2]
local function near(x, z, r)
	return (x - at[1]) ^ 2 + (z - at[3]) ^ 2 < r * r
end
local R = tonumber(process.env.R or "700")

-- The city and the highway.
for _, q in Metro.fixed("summer") do
	if not q.hidden and near(q.x, q.z, R) then
		local r = rotY(q.ry or 0)
		if q.rx then
			r = mul(r, rotX(q.rx))
		end
		addWorld({ s = q.s or "Block", x = q.x, y = q.y, z = q.z, w = q.w, h = q.h, d = q.d, c = q.c, m = q.m, r = r })
	end
end
for _, t in Metro.towers(false) do
	if near(t[1], t[3], R) then
		addWorld({ s = "Block", x = t[1], y = t[2], z = t[3], w = t[4], h = t[5], d = t[6], c = t[8], m = "Concrete", r = rotY(t[7]) })
	end
end
-- Highvale's streets: flat strips (the emulator can't draw its buildings).
local L = Landscape.CITY_LINES
for _, a in L do
	local lo, hi = math.min(L[1], L[#L]), math.max(L[1], L[#L])
	addWorld({ s = "Block", x = a, y = Landscape.CITY_Y - 0.5, z = (lo + hi) / 2, w = 28, h = 1, d = hi - lo + 28, c = "#3a3d42", r = rotY(0) })
	addWorld({ s = "Block", x = (lo + hi) / 2, y = Landscape.CITY_Y - 0.5, z = a, w = hi - lo + 28, h = 1, d = 28, c = "#3a3d42", r = rotY(0) })
end
-- The ground as tiles at Landscape heights (roads darker).
local T = 16
for gx = math.floor((at[1] - R) / T), math.ceil((at[1] + R) / T) do
	for gz = math.floor((at[3] - R) / T), math.ceil((at[3] + R) / T) do
		local x, z = gx * T + T / 2, gz * T + T / 2
		if near(x, z, R) and not Ph.nearHighway(x, z, 4) then
			local s = Landscape.sample(x, z)
			local road = s.road < Landscape.ROAD_HALF
			addWorld({ s = "Block", x = x, y = s.h - 1, z = z, w = T, h = 2, d = T, c = if road then "#44474c" else "#6f9a4a", m = if road then "Asphalt" else "Grass", r = rotY(0) })
		end
	end
end
-- The memorials (QuestProps' groups, as client/SideQuests places them).
for _, g in QuestProps.build("summer") do
	if g.quest == "phantom" and near(g.x, g.z, R) then
		local c, s = math.cos(g.yaw), math.sin(g.yaw)
		for _, p in g.pieces do
			local x = g.x + p.u * c + p.v * s
			local z = g.z - p.u * s + p.v * c
			local r = mul(rotY(g.yaw + (p.ry or 0)), rotZ(p.rz or 0))
			if p.rx then
				r = mul(r, rotX(p.rx))
			end
			addWorld({ s = p.s, x = x, y = g.y + p.y, z = z, w = p.w, h = p.h, d = p.d, c = p.c, m = p.m, t = p.t, text = p.text, tc = p.tc, font = p.font, r = r })
		end
	end
end
-- The Phantom waiting (a stand-in box the car's size) and the start box's glowing outline.
do
	local yaw = math.atan2(ax, az)
	addWorld({ s = "Block", x = wx, y = wy + 2.6, z = wz, w = 11, h = 4.4, d = 26, c = "#9fe8ff", m = "Neon", t = 0.45, r = rotY(yaw) })
	local half = 15
	for _, s in { { 0, -half, half * 2, 0.8 }, { 0, half, half * 2, 0.8 }, { -half, 0, 0.8, half * 2 }, { half, 0, 0.8, half * 2 } } do
		local x = bx + s[1] * math.cos(yaw) + s[2] * math.sin(yaw)
		local z = bz - s[1] * math.sin(yaw) + s[2] * math.cos(yaw)
		addWorld({ s = "Block", x = x, y = by + 0.1, z = z, w = s[3], h = 0.1, d = s[4], c = "#9fe8ff", m = "Neon", t = 0.35, r = rotY(yaw) })
	end
	-- A stand-in for the player's car in the box.
	addWorld({ s = "Block", x = bx, y = by + 2.6, z = bz, w = 10, h = 4.4, d = 24, c = "#d84a3a", r = rotY(yaw) })
end
-- A route's rings (VIEW=routeK): a thin hoop at each checkpoint.
local k = tonumber(string.match(VIEW, "route(%d)") or "")
if k then
	local r = Ph.ROUTES[k]
	for i = 1, #r.path, 6 do
		local p = r.path[i]
		addWorld({ s = "Block", x = p[1], y = p[3] + 0.3, z = p[2], w = 3, h = 0.4, d = 3, c = "#ffd23f", m = "Neon", r = rotY(0) })
	end
	for _, cp in r.cps do
		local yaw = math.atan2(cp[4], cp[5])
		addWorld({ s = "Block", x = cp[1], y = cp[2] + 11, z = cp[3], w = 42, h = 22, d = 1, c = "#9fe8ff", m = "Neon", t = 0.6, r = rotY(yaw) })
	end
end

fs.writeDir("build")
fs.writeFile("build/phantom.json", serde.encode("json", { parts = parts }))
fs.writeFile("build/phantom-cam.json", serde.encode("json", { from = view[1], at = view[2], fov = 55, far = 9000 }))
print(`{#parts} parts`)
