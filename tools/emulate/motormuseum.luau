--!nocheck
-- Pictures of the Velora Motor Museum (shared/MotorMuseum, shared/MotorHalls), in its own block space
-- (the doors to +z), one scene file per view, for render.mjs:
--
--   lune run tools/emulate/motormuseum.luau
--   node tools/emulate/render.mjs <web repo> build/motor-<view>.json out.png - "$(cat build/motor-<view>.cam)"
--
-- VIEWS=front,rotunda draws only those. DAY=<n> picks the day (which exhibit stands where). PHONE=1 leaves
-- out the fine detail. FIGURES=0 leaves out the 5-stud stand-ins for players (for scale). The meshes come
-- from build/meshes.json (node tools/models/props/motor/bake.mjs writes them).

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local M = require("../../src/shared/MotorMuseum")
local Halls = require("../../src/shared/MotorHalls")
local DAY = tonumber(process.env.DAY or "20815")

local function hex(c)
	return string.lower((string.gsub(c, "#", "")))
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
local function turned(p)
	local cy, sy = math.cos(p.ry or 0), math.sin(p.ry or 0)
	local cz, sz = math.cos(p.rz or 0), math.sin(p.rz or 0)
	local cx, sx = math.cos(p.rx or 0), math.sin(p.rx or 0)
	return mul(mul({ cy, 0, sy, 0, 1, 0, -sy, 0, cy }, { cz, -sz, 0, sz, cz, 0, 0, 0, 1 }), { 1, 0, 0, 0, cx, -sx, 0, sx, cx })
end

local parts, lights = {}, {}
local function build(pieces)
	for _, p in pieces do
		if process.env.PHONE and p.tier == "fine" then
			continue
		end
		if p.light then
			table.insert(lights, { kind = "PointLight", at = { p.u, p.y, p.v }, color = hex(p.light.colour), range = p.light.range, brightness = p.light.brightness * 0.5 })
		end
		if (p.t or 0) >= 1 and not p.text then
			continue
		end
		local r = turned(p)
		local q = {
			shape = if p.s == "Mesh" then "Block" else p.s,
			mesh = p.mesh,
			size = { p.w, p.h, p.d },
			cf = { p.u, p.y, p.v, table.unpack(r) },
			color = hex(p.c),
			material = if p.m == "SmoothPlastic" and (p.refl or 0) > 0.2 then "Metal" else p.m,
			transparency = p.t or 0,
		}
		if p.text then
			q.text = { text = p.text, face = "Front", fg = hex(p.tc), bg = hex(p.c), font = "LuckiestGuy", clear = true }
		end
		table.insert(parts, q)
	end
end
build(Halls.building())
build(Halls.exhibits(DAY))
if process.env.FIGURES ~= "0" then
	for _, at in { { 6, 140, M.PLAZA }, { -30, 92, M.P }, { 14, 30, M.F }, { -80, -10, M.F }, { 12, -60, M.F }, { 80, 12, M.F }, { -128, 0, M.P }, { 128, -40, M.P } } do
		for _, b in { { 1, 2, 1.6, 0.8, "#2f4f8a" }, { 3, 2, 2, 1, "#d84a3a" }, { 4.6, 1.2, 1.2, 1.2, "#f2c99a" } } do
			build({ { s = "Block", u = at[1], y = at[3] + b[1], v = at[2], w = b[3], h = b[2], d = b[4], c = b[5], m = "SmoothPlastic" } })
		end
	end
end
print(#parts, "parts", #lights, "lights")

-- { from, at, field of view, inside? }, in block space.
local VIEWS = {
	front = { { -70, 12, 230 }, { 0, 26, 100 }, 50 },
	doors = { { -14, 7, 158 }, { 0, 17, 110 }, 65 },
	corner = { { 250, 60, 250 }, { 40, 20, 40 }, 45 },
	above = { { -260, 210, 300 }, { 0, 10, 0 }, 42 },
	west = { { -230, 30, -110 }, { -140, 14, -40 }, 50 },
	back = { { 120, 60, -300 }, { 0, 30, -120 }, 48 },
	lobby = { { 18, 8, 102 }, { -40, 7, 82 }, 70, true },
	clock = { { 0, 8, 66 }, { 0, 20, 106 }, 65, true },
	rotunda = { { 6, 9, 72 }, { 0, 12, 0 }, 78, true },
	plinth17 = { { 10, 8, 40 }, { -4, 6, 4 }, 65, true },
	dome = { { 0, 6, 34 }, { 0, 50, 2 }, 80, true },
	skid = { { -8, 9, -6 }, { -44, 5, -20 }, 65, true },
	lights = { { -54, 10, 20 }, { -100, 12, -20 }, 78, true },
	duchess = { { -84, 8, -40 }, { -65, 6, -20 }, 60, true },
	cars = { { -82, 9, 4 }, { -82, 5, 60 }, 72, true },
	engine = { { 20, 9, -53 }, { -4, 22, -85 }, 85, true },
	engineend = { { 60, 10, -56 }, { 100, 12, -84 }, 75, true },
	crash = { { 54, 10, 22 }, { 92, 9, -26 }, 78, true },
	fuses = { { 90, 9, 0 }, { 114, 11, -16 }, 65, true },
	pip = { { -122, 7, -4 }, { -132, 6, -34 }, 68, true },
	ringeast = { { 131, 9, 60 }, { 131, 10, -60 }, 75, true },
	ringnorth = { { -110, 9, -110 }, { 0, 12, -112 }, 75, true },
	ringinner = { { 134, 9, 98 }, { 116, 5, 76 }, 75, true },
	ringouter = { { 122, 10, 78 }, { 142, 3, 98 }, 80, true },
	bigsix = { { 14, 57, -58 }, { 2, 53, -82 }, 85, true },
	bigsixup = { { 24, 9, -54 }, { 0, 46, -82 }, 80, true },
	plaque = { { -21, 7, -12 }, { -30, 5, -31 }, 60, true },
}
for name, v in VIEWS do
	if not process.env.VIEWS or table.find(string.split(process.env.VIEWS, ","), name) then
		local at = v[2]
		local near = table.clone(lights)
		table.sort(near, function(x, y)
			return (x.at[1] - at[1]) ^ 2 + (x.at[3] - at[3]) ^ 2 < (y.at[1] - at[1]) ^ 2 + (y.at[3] - at[3]) ^ 2
		end)
		fs.writeFile(
			`build/motor-{name}.json`,
			serde.encode("json", {
				parts = parts,
				lights = if v[4] then table.move(near, 1, 6, 1, {}) else {},
				room = if v[4] then { ambient = "e8dccf", strength = 1.9 } else nil,
			})
		)
		fs.writeFile(`build/motor-{name}.cam`, serde.encode("json", { from = v[1], at = at, fov = v[3], near = if v[4] then 0.5 else 4 }))
	end
end
