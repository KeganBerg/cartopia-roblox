--!nocheck
-- Pictures of Bunker 9 (shared/Bunker): Gull Island and its boathouse out in the lake, the three
-- radio masts on their hills, and the bunker's levels and silo under the island:
--
--   VIEW=<name> lune run tools/emulate/bunker.luau
--   node tools/emulate/render.mjs <web repo> build/bunker.json out.png - "$(cat build/bunker-cam.json)"
--
-- VIEW: island, boathouse, deck (the hatch and its dials), mast1..3, ladder, gen, stores, radio,
-- junction, notes, command, keys, silo, silotop. Inside views light the rooms with their own lamps
-- (as with the power on) and no sun. ROOF=0 leaves off the boathouse's roof (VIEW=deck). PHONE=1 leaves out the fine detail. The island's pines are
-- stand-in cones (client/TownTrees draws the real ones), the car a stand-in box the car's size.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")

local Bk = require("../../src/shared/Bunker")
local Landscape = require("../../src/shared/Landscape")

local VIEW = process.env.VIEW or "island"
local PHONE = process.env.PHONE ~= nil

local parts = {}
local lights = {}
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
		q.text = { text = p.text, face = "Front", fg = hex(p.tc or "#ffffff"), bg = hex(p.c or "#999999"), font = if p.font == "PermanentMarker" then "PermanentMarker" else "LuckiestGuy" }
		if p.t == 1 then
			q.transparency = 1
		end
	end
	table.insert(parts, q)
end
-- A piece in a frame (x, y, z, yaw) into the world, turned as Farmland.make does.
local function addPiece(p, fx, fy, fz, yaw)
	if PHONE and p.tier == "fine" then
		return
	end
	local c, s = math.cos(yaw), math.sin(yaw)
	local x = fx + p.u * c + p.v * s
	local z = fz - p.u * s + p.v * c
	if p.s == "Model" then
		-- (A stand-in pine: trunk and cone layers.)
		local sc = p.sc or 1
		local g = fy + p.y
		addWorld({ s = "Cylinder", x = x, y = g + 3 * sc, z = z, w = 6 * sc, h = 1.6 * sc, d = 1.6 * sc, c = "#5a3d26", r = rotZ(math.pi / 2) })
		for i = 0, 2 do
			local w = (11 - i * 3) * sc
			addWorld({ s = "Ball", x = x, y = g + (7 + i * 4.5) * sc, z = z, w = w, h = 6 * sc, d = w, c = "#2e5a35", m = "Grass", r = rotY(0) })
		end
		return
	end
	local r = mul(rotY(yaw + (p.ry or 0)), rotZ(p.rz or 0))
	if p.rx then
		r = mul(r, rotX(p.rx))
	end
	local q = table.clone(p)
	q.x, q.y, q.z, q.r = x, fy + p.y, z, r
	addWorld(q)
	if p.light then
		table.insert(lights, { kind = "PointLight", at = { x, fy + p.y, z }, color = hex(p.light.colour or p.light.color or "#ffe6b0"), range = p.light.range or 16, brightness = (p.light.brightness or 1) * tonumber(process.env.GLOW or "0.3") })
	end
end

local IX, IZ = Bk.ISLAND.x, Bk.ISLAND.z
local function W(u, y, v)
	return { IX + u, y, IZ + v }
end
local Y1, Y2, Y3 = Bk.Y1, Bk.Y2, Bk.Y3
local S = Bk.SILO
local masts = Bk.mastSpots()
local function mastView(k, dist, h)
	local s = masts[k]
	local fx, fz = -math.sin(s.yaw), -math.cos(s.yaw)
	return { { s.x + fx * dist + fz * dist * 0.4, s.y + h, s.z + fz * dist - fx * dist * 0.4 }, { s.x - fx * 4, s.y + 16, s.z - fz * 4 }, 55 }
end
local B = Bk.BOAT
local VIEWS = {
	island = { W(-150, 60, 150), W(-10, 2, 0), 45 },
	boathouse = { W(-52, 10, 26), W(-18, 5, 0), 55 },
	deck = { W(-11 + 4, B.y + 26, 14), W(-11, B.y + 1, 3.5), 55 },
	panel = { W(-11 - 4, B.y + 5, -6), W(-11, B.y + 2.6, 5.6), 50 },
	mast1 = mastView(1, 70, 30),
	mast2 = mastView(2, 70, 30),
	mast3 = mastView(3, 70, 30),
	hut1 = { nil, nil, 55 },
	ladder = { W(-8, Y1 + 7, 24), W(0, Y1 + 3, -1), 60 },
	gen = { W(-8, Y1 + 7, 44), W(0, Y1 + 3, 62), 60 },
	stores = { W(-6, Y1 + 7, 22), W(-20, Y1 + 2, 28), 60 },
	radio = { W(-10, Y2 + 7, 82), W(-24, Y2 + 3, 70), 65 },
	maps = { W(-10, Y2 + 7, 42), W(-24, Y2 + 3, 54), 65 },
	mess = { W(12, Y2 + 7, 68), W(-2, Y2 + 3, 80), 65 },
	junction = { W(-36, Y2 + 5, 62), W(-44.6, Y2 + 4.5, 62), 50 },
	command = { W(15, Y3 + 8, 66), W(15, Y3 + 3, 48), 60 },
	keys = { W(15, Y3 + 7, 60), W(15, Y3 + 3, 50), 60 },
	screen = { W(15, Y3 + 7, 54), W(15, Y3 + 4, 74), 70 },
	corridor = { W(-14, Y3 + 6, 64), W(-2.5, Y3 + 4, 65.4), 60 },
	silo = { W(S.u - 9, S.top - 4, S.v - 9), W(S.u, S.floor + 3, S.v), 70 },
	landing = { W(S.u - 12, Y3 + 6, S.v), W(S.u + 3, S.floor + 2, S.v), 70 },
	siloside = { W(S.u - 10, S.floor + 22, S.v - 4), W(S.u + 6, S.floor + 10, S.v + 4), 75 },
	pad = { W(S.u - 9, S.floor + 5, S.v + 7), W(S.u, S.floor + 2, S.v), 70 },
	silotop = { W(S.u + 11, S.floor + 4, S.v + 2), W(S.u, S.top, S.v), 75 },
}
do
	-- (The hut's front, close: its board and letter.)
	local s = masts[1]
	local c, sn = math.cos(s.yaw), math.sin(s.yaw)
	local function at(u, y, v)
		return { s.x + u * c + v * sn, s.y + y, s.z - u * sn + v * c }
	end
	VIEWS.hut1 = { at(4, 6, -4 + 22), at(0, 3.5, -4), 55 }
end
local view = VIEWS[VIEW]
assert(view, `no view {VIEW}`)
local inside = view[2][2] < -40

if not inside then
	-- The ground as tiles at Landscape heights, the lake's water as one sheet.
	local at = view[2]
	local R = if string.sub(VIEW, 1, 4) == "mast" or string.sub(VIEW, 1, 3) == "hut" then 260 else 320
	local T = if R > 300 then 8 else 6
	for gx = math.floor((at[1] - R) / T), math.ceil((at[1] + R) / T) do
		for gz = math.floor((at[3] - R) / T), math.ceil((at[3] + R) / T) do
			local x, z = gx * T + T / 2, gz * T + T / 2
			if (x - at[1]) ^ 2 + (z - at[3]) ^ 2 < R * R then
				local s = Landscape.sample(x, z)
				local wet = s.h < Landscape.WATER + 0.6
				addWorld({ s = "Block", x = x, y = s.h - 1, z = z, w = T, h = 2, d = T, c = if wet then "#c9b68a" elseif s.h < Landscape.WATER + 1.2 then "#cdb98c" else "#6f9a4a", m = if wet then "Sand" else "Grass", r = rotY(0) })
			end
		end
	end
	if Landscape.sample(at[1], at[3]).h < Landscape.WATER + 30 then
		addWorld({ s = "Block", x = at[1], y = Landscape.WATER - 0.5, z = at[3], w = R * 2, h = 1, d = R * 2, c = "#3f7fa0", m = "Glass", t = 0.25, r = rotY(0) })
	end
	for _, p in Bk.islandPieces() do
		if process.env.ROOF == "0" and (p.n == "Roof" or p.n == "Ridge" or p.n == "Gable" or p.n == "Batten") then
			continue
		end
		addPiece(p, IX, 0, IZ, 0)
	end
	for k, s in masts do
		local d = (s.x - at[1]) ^ 2 + (s.z - at[3]) ^ 2
		if d < 600 * 600 then
			local c, sn = math.cos(s.yaw), math.sin(s.yaw)
			local list = Bk.mastPieces(k, function(u, v)
				local x = s.x + u * c + v * sn
				local z = s.z - u * sn + v * c
				return Landscape.sample(x, z).h - s.y
			end)
			for _, p in list do
				addPiece(p, s.x, s.y, s.z, s.yaw)
			end
		end
	end
else
	for _, p in Bk.pieces() do
		-- (The power on and the wiring done: the doors open as they'd be once there.)
		local tag = p.tag
		if tag == "door:stair" or tag == "door:cmd" or tag == "door:silo" then
			if VIEW == "silotop" or VIEW == "silo" or VIEW == "command" or VIEW == "keys" then
				continue
			end
		end
		addPiece(p, IX, 0, IZ, 0)
	end
	-- The Iron Curtain on its pad: a stand-in box the car's size (the real model arrives with a publish).
	local c = Bk.CAR_AT
	addWorld({ s = "Block", x = IX + c.u, y = c.y + 2.6, z = IZ + c.v, w = 8, h = 4.2, d = 18, c = "#2e3430", r = rotY(math.pi / 2) })
end

-- A 5-stud stand-in for a player, for scale, by the view's focus on the floor.
do
	local at = view[2]
	local y = if inside then (if VIEW == "silo" then S.floor elseif at[2] < Y2 - 6 then Y3 elseif at[2] < Y1 - 6 then Y2 else Y1) else nil
	if y then
		local x, z = at[1] + 3, at[3] + 3
		addWorld({ s = "Block", x = x, y = y + 1, z = z, w = 1.6, h = 2, d = 0.8, c = "#2f4f8a", r = rotY(0) })
		addWorld({ s = "Block", x = x, y = y + 3, z = z, w = 2, h = 2, d = 1, c = "#d84a3a", r = rotY(0) })
		addWorld({ s = "Block", x = x, y = y + 4.6, z = z, w = 1.2, h = 1.2, d = 1.2, c = "#f2c99a", r = rotY(0) })
	end
end

local scene = { parts = parts, lights = lights }
if inside then
	scene.room = { ambient = "6a6a60" }
	scene.fog = { color = "0b0d0c" }
end
fs.writeDir("build")
fs.writeFile("build/bunker.json", serde.encode("json", scene))
fs.writeFile("build/bunker-cam.json", serde.encode("json", { from = view[1], at = view[2], fov = view[3], far = 9000 }))
print(`{#parts} parts, {#lights} lights`)
