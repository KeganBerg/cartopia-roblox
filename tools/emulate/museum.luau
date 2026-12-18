--!nocheck
-- Pictures of the Meridian Museum (shared/Museum) on its block in the old town, with the city
-- round it, and the Midnight Museum's heist wing:
--
--   lune run tools/emulate/museum.luau
--   node tools/emulate/render.mjs <web repo> build/museum.json out.png - "$(cat build/museum-<view>-cam.json)"
--
-- Writes build/museum.json (parts) and build/museum-<view>-cam.json for every view below.
-- AT=<seconds> picks the movers' moment (the server clock). PHONE=1 leaves out the fine detail.
-- OPEN=1 draws the west door and the vault door open; LIT=<n> lights the first n plates.
-- ROOF=0 leaves off the roof, the dome and the wing's ceiling (to look down into the rooms).
-- FIGURES=0 leaves out the 5-stud stand-ins for players at the rooms' starts (for scale).
-- The parts are written straight from the pieces, as client/Museum makes them (the people:
-- QuestProps' figures, the Nightglass: a stand-in box).

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")

local Mu = require("../../src/shared/Museum")
local Metro = require("../../src/shared/Metro")

local AT = tonumber(process.env.AT or "30")
local PHONE = process.env.PHONE ~= nil
local OPEN = process.env.OPEN ~= nil
local LIT = tonumber(process.env.LIT or "0")
local ROOF = process.env.ROOF ~= "0"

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
		color = hex(p.c),
		material = p.m or "SmoothPlastic",
		transparency = p.t or 0,
	}
	if p.text then
		q.text = { text = p.text, face = "Front", fg = hex(p.tc or "#ffffff"), bg = hex(p.c), font = if p.font == "PermanentMarker" then "PermanentMarker" else "LuckiestGuy" }
		if p.t == 1 then
			q.transparency = 1
		end
	end
	table.insert(parts, q)
	if p.both and p.text then
		local back = table.clone(q)
		back.text = table.clone(q.text)
		back.text.face = "Back"
		table.insert(parts, back)
	end
end
-- A block piece (u = a, v = l, y over the street) into the world, turned as Farmland.make does.
local function addPiece(p, da, dl, extraYaw)
	local a, l = p.u + (da or 0), p.v + (dl or 0)
	local x, z = Mu.toWorld(a, l)
	local r = mul(rotY(Mu.YAW + (p.ry or 0) + (extraYaw or 0)), rotZ(p.rz or 0))
	if p.rx then
		r = mul(r, rotX(p.rx))
	end
	local q = table.clone(p)
	q.x, q.y, q.z, q.r = x, Mu.worldY(p.y), z, r
	addWorld(q)
end

-- The city round it: the streets and their furniture, each block's ground, the towers as boxes.
local MX, MZ = Mu.toWorld(0, 0)
local function near(x, z, r)
	return (x - MX) ^ 2 + (z - MZ) ^ 2 < r * r
end
if process.env.NO_CITY == nil then
	for _, q in Metro.fixed("summer") do
		if not q.hidden and near(q.x, q.z, 1100) and (q.rx or 0) == 0 then
			addWorld({ s = "Block", x = q.x, y = q.y, z = q.z, w = q.w, h = q.h, d = q.d, c = q.c, m = q.m, r = rotY(q.ry or 0) })
		end
	end
	for _, sp in Metro.spots("summer") do
		if near(sp.x, sp.z, 700) then
			local yaw = sp.yaw or 0
			local c, s = math.cos(yaw), math.sin(yaw)
			for _, q in sp.pieces do
				if q.s == "Block" and q.w and q.h and q.d then
					local u, v = q.u or 0, q.v or 0
					local x = sp.x + c * u + s * v
					local z = sp.z - s * u + c * v
					addWorld({ s = "Block", x = x, y = sp.y - 0.6 + (q.y or 0), z = z, w = q.w, h = q.h, d = q.d, c = q.c or "#999999", m = q.m, r = rotY(yaw + (q.ry or 0)) })
				end
			end
		end
	end
	for _, t in Metro.towers(false) do
		if near(t[1], t[3], 1100) then
			addWorld({ s = "Block", x = t[1], y = t[2], z = t[3], w = t[4], h = t[5], d = t[6], c = t[8], m = "Concrete", r = rotY(t[7]) })
		end
	end
end

local ROOFS = { Drum = true, Dome = true, Lantern = true, Finial = true, Roof = true, Skylight = true, Oculus = true, WingCeiling = true, Cornice = true, RoofEdge = true, DomeRib = true, Parapet = true }
local lit = {}
for k = 1, LIT do
	lit[Mu.ORDER[k]] = true
end
for _, p in Mu.pieces() do
	if PHONE and p.tier == "fine" then
		continue
	end
	if not ROOF and (ROOFS[p.n] or string.sub(p.n, 1, 4) == "Dome" or string.sub(p.n, 1, 4) == "Roof") then
		continue
	end
	local tag = p.tag
	if tag and string.sub(tag, 1, 11) == "laser:sweep" then
		local k = tonumber(string.sub(tag, 12))
		addPiece(p, Mu.sweepA(k, AT) - p.u, 0)
	elseif tag and string.sub(tag, 1, 4) == "arm:" then
		local k = tonumber(string.sub(tag, 5))
		local arm = Mu.ARMS[k]
		local st = Mu.STONES[arm.stone]
		local th = Mu.armAngle(k, AT)
		local q = table.clone(p)
		q.u, q.v = st.a + math.cos(th) * arm.len / 2, st.l + math.sin(th) * arm.len / 2
		q.ry = -th
		addPiece(q)
	elseif tag == "door:west" and OPEN then
		addPiece(p, 0, Mu.DOOR_W)
	elseif tag == "vaultdoor" and OPEN then
		addPiece(p, 0, 13.5)
	elseif tag and string.sub(tag, 1, 6) == "plate:" and p.n == "PlateLamp" then
		local q = table.clone(p)
		q.t = if lit[tonumber(string.sub(tag, 7))] then 0.15 else 0.85
		addPiece(q)
	elseif tag == "zzz" then
		local q = table.clone(p)
		addPiece(q, 0, 0)
	else
		addPiece(p)
	end
end
-- The Nightglass on its stand: a stand-in box the car's size (the real model arrives with a publish).
do
	local sd = Mu.STAND
	addPiece({ n = "CarStandIn", s = "Block", u = sd.a, y = Mu.P + 2.2, v = sd.l, w = 7, h = 2, d = 15, c = "#141a33", m = "Glass", ry = 0.6 })
end

-- Stand-ins for players (5 studs: legs, body, head) at the rooms' starts, for scale.
if process.env.FIGURES ~= "0" then
	for _, r in Mu.ROOMS do
		local a, l = r.start[1], r.start[2]
		addPiece({ n = "Legs", s = "Block", u = a, y = Mu.P + 1, v = l, w = 1.6, h = 2, d = 0.8, c = "#2f4f8a" })
		addPiece({ n = "Body", s = "Block", u = a, y = Mu.P + 3, v = l, w = 2, h = 2, d = 1, c = "#d84a3a" })
		addPiece({ n = "Head", s = "Block", u = a, y = Mu.P + 4.6, v = l, w = 1.2, h = 1.2, d = 1.2, c = "#f2c99a" })
	end
end

fs.writeDir("build")
fs.writeFile("build/museum.json", serde.encode("json", { parts = parts }))
print(`{#parts} parts`)

-- Views, in block space (a, l) with y over the street: { from, at, fov }.
local function W(a, y, l)
	local x, z = Mu.toWorld(a, l)
	return { x, Mu.worldY(y), z }
end
local P = Mu.P
local VIEWS = {
	aerial = { W(-330, 260, 380), W(0, 20, -20), 40 },
	front = { W(-70, 8, 178), W(0, 24, 50), 55 },
	steps = { W(-40, 7, 128), W(-10, 14, 70), 55 },
	portico = { W(0, 9, 98), W(0, 16, 50), 60 },
	grand = { W(0, P + 9, 24), W(0, P + 8, -42), 60 },
	frame = { W(-10, P + 6, -16), W(0, P + 8, -42), 55 },
	gallery = { W(56, P + 8, 26), W(80, P + 6, -10), 60 },
	west = { W(-150, 14, -92), W(-100, 8, -120), 50 },
	wing = { W(-20, 160, 60), W(0, 0, -86), 45 },
	laser = { W(-86, P + 8, -130.5 + 9), W(-84, P + 3, -60), 60 },
	guard = { W(-66, P + 14, -46), W(-30, P, -66), 60 },
	drop = { W(-6, P + 16, -46), W(24, P - 6, -60), 60 },
	plates = { W(74, P + 16, -46), W(74, P, -100), 60 },
	vault = { W(46, P + 10, -118), W(-10, P + 3, -104), 60 },
	far = { W(-1200, 200, 900), W(0, 40, 0), 30 },
}
for name, v in VIEWS do
	fs.writeFile(`build/museum-{name}-cam.json`, serde.encode("json", { from = v[1], at = v[2], fov = v[3], far = 9000 }))
end
