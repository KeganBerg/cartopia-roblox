--!nocheck
-- Pictures of the Skyframe (shared/Skyframe) on its block by the Seaport, with the city round it:
--
--   lune run tools/emulate/skyframe.luau [view]
--   node tools/emulate/render.mjs <web repo> build/skyframe.json out.png - "$(cat build/skyframe-<view>-cam.json)"
--
-- Writes build/skyframe.json (parts) and build/skyframe-<view>-cam.json for every view below.
-- AT=<seconds> picks the movers' moment (the server clock). PHONE=1 leaves out the fine detail
-- (what phones and low graphics draw). FAR=1 draws the silhouette instead of the site. FIGURES=0
-- leaves out the 5-stud stand-ins for players at the checkpoints (for scale).
-- The parts are written straight from the pieces, as client/Skyframe makes them.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")

local Sky = require("../../src/shared/Skyframe")
local Metro = require("../../src/shared/Metro")

local AT = tonumber(process.env.AT or "30")
local PHONE = process.env.PHONE ~= nil
local FAR = process.env.FAR ~= nil

local parts = {}
local function hex(c)
	return string.lower(string.gsub(c, "#", ""))
end
local function add(p)
	if p.t == 1 then
		return
	end
	local r = p.r or { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
	local q = {
		shape = if p.s == "Egg" then "Ball" elseif p.s == "Truss" then "Block" else p.s,
		size = { p.w, p.h, p.d },
		cf = { p.x, p.y, p.z, r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9] },
		color = hex(p.c),
		material = p.m or "SmoothPlastic",
		transparency = p.t or 0,
	}
	if p.text then
		q.text = { text = p.text, face = p.textFace or "Front", fg = hex(p.tc or "#ffffff"), bg = hex(p.c), font = if p.font == "hand" then "PermanentMarker" else "LuckiestGuy" }
	end
	table.insert(parts, q)
end

-- The city round it: the streets and their furniture, each block's ground, the towers as boxes.
local MX, MZ = Sky.toWorld(0, 0)
local function near(x, z, r)
	return (x - MX) ^ 2 + (z - MZ) ^ 2 < r * r
end
local function ypr(yaw)
	local c, s = math.cos(yaw or 0), math.sin(yaw or 0)
	return { c, 0, s, 0, 1, 0, -s, 0, c }
end
if process.env.NO_CITY == nil then
	for _, q in Metro.fixed("summer") do
		if not q.hidden and near(q.x, q.z, 1100) and (q.rx or 0) == 0 then
			add({ s = "Block", x = q.x, y = q.y, z = q.z, w = q.w, h = q.h, d = q.d, c = q.c, m = q.m, r = ypr(q.ry) })
		end
	end
	for _, sp in Metro.spots("summer") do
		if near(sp.x, sp.z, 700) then
			local yaw = sp.yaw or 0
			local c, s = math.cos(yaw), math.sin(yaw)
			for _, q in sp.pieces do
				if q.s == "Block" and q.w and q.h and q.d then
					local u, v = q.u or 0, q.v or 0
					-- (CFrame.Angles(0, yaw, 0) * (u, 0, v).)
					local x = sp.x + c * u + s * v
					local z = sp.z - s * u + c * v
					add({ s = "Block", x = x, y = sp.y - 0.6 + (q.y or 0), z = z, w = q.w, h = q.h, d = q.d, c = q.c or "#999999", m = q.m, r = ypr(yaw + (q.ry or 0)) })
				end
			end
		end
	end
	for _, t in Metro.towers(false) do
		if near(t[1], t[3], 1100) then
			add({ s = "Block", x = t[1], y = t[2], z = t[3], w = t[4], h = t[5], d = t[6], c = t[8], m = "Concrete", r = ypr(t[7]) })
		end
	end
end

if FAR then
	for _, p in Sky.farPieces() do
		add(p)
	end
else
	for _, p in Sky.pieces() do
		if not (PHONE and p.tier == "fine") then
			add(p)
		end
	end
	-- The movers at AT (the hoist parked at Floor 12 unless KEY=1).
	for _, m in Sky.MOVERS do
		local a, y, l = Sky.moverAt(m, AT)
		if m.key and process.env.KEY == nil then
			a, y, l = m.a0, m.y0, m.l0
		end
		local x0, _, z0 = Sky.at(m.a0, m.y0, m.l0)
		local x1, _, z1 = Sky.at(a, y, l)
		for _, p in Sky.moverPieces(m) do
			local q = table.clone(p)
			q.x, q.y, q.z = p.x + x1 - x0, p.y + y - m.y0, p.z + z1 - z0
			add(q)
		end
	end
end

-- Stand-ins for players (5 studs: legs, body, head) at the checkpoints, for scale.
if process.env.FIGURES ~= "0" and not FAR then
	for _, c in Sky.CHECKS do
		local feet = c.y - 3.2
		local r = ypr(c.yaw)
		add({ s = "Block", x = c.x, y = feet + 1, z = c.z, w = 1.6, h = 2, d = 0.8, c = "#2f4f8a", m = "SmoothPlastic", r = r })
		add({ s = "Block", x = c.x, y = feet + 3, z = c.z, w = 2, h = 2, d = 1, c = "#d84a3a", m = "SmoothPlastic", r = r })
		add({ s = "Block", x = c.x, y = feet + 4.6, z = c.z, w = 1.2, h = 1.2, d = 1.2, c = "#f2c99a", m = "SmoothPlastic", r = r })
	end
end

fs.writeDir("build")
fs.writeFile("build/skyframe.json", serde.encode("json", { parts = parts }))
print(`{#parts} parts`)

-- Views, in site space (a, l) with the world's y: { from, at, fov }.
local function W(a, y, l)
	local x, z = Sky.toWorld(a, l)
	return { x, y, z }
end
local F = Sky.floorY
local VIEWS = {
	aerial = { W(-420, 520, 380), W(0, 220, 0), 40 },
	street = { W(-215, 27, 90), W(-163, 60, 40), 55 },
	panel = { W(-185, 26, 70), W(-163, 25, 57), 50 },
	yard = { W(-150, 40, 120), W(-40, 40, -40), 55 },
	office = { W(-48, 38, -45), W(-66, 26, -70), 55 },
	scaffold = { W(-30, 70, -110), W(-20, 55, -55), 50 },
	floor4 = { W(-46, F(4) + 9, -46), W(20, F(4), 0), 60 },
	floor8 = { W(46, F(8) + 9, -46), W(-10, F(8), -30), 60 },
	hoist = { W(30, F(12) + 30, 110), W(0, F(18), 50), 45 },
	steel = { W(-120, F(30) + 40, 120), W(0, F(30), 0), 50 },
	load = { W(-60, F(27) + 14, 40), W(-30, F(27), 0), 55 },
	planks = { W(60, F(36) + 12, 60), W(48, F(36), 36), 55 },
	top = { W(40, F(40) + 30, 90), W(-10, F(40), 40), 50 },
	crane = { W(140, Sky.SLEW_Y + 30, 60), W(68, Sky.SLEW_Y, 0), 45 },
	cab = { W(74, Sky.SLEW_Y + 7, 22), W(63, Sky.SLEW_Y + 3, 11), 60 },
	inside = { W(49, Sky.SLEW_Y + 6, 11), W(64.5, Sky.SLEW_Y + 1.5, 12), 40 },
	jib = { W(40, Sky.SLEW_Y + 60, -90), W(-60, Sky.SLEW_Y, 0), 45 },
	far = { W(-1600, 300, 900), W(0, 300, 0), 30 },
}
for name, v in VIEWS do
	fs.writeFile(`build/skyframe-{name}-cam.json`, serde.encode("json", { from = v[1], at = v[2], fov = v[3], far = 9000 }))
end
