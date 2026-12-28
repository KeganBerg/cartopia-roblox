--!nocheck
-- Pictures of the shack in the south-east woods and the skull-lantern track to it from the Country
-- Loop (shared/Catacombs.shackPieces, trailPieces), on the land's own heights:
--
--   VIEW=<name> lune run tools/emulate/shack.luau
--   node tools/emulate/render.mjs <web dir> build/shack.json out.png - "$(cat build/shack-cam.json)"
--
-- VIEW: road, gate, track, yard, door, chest, inside, corner, above. OPEN=1 shows the chest opened, NIGHT=1
-- a dark sky, SUMMER=1 green ground, PHONE=1 leaves out the fine detail. The pines are stand-in
-- cones and the smoke stand-in balls (the game draws the towns' pines and a ParticleEmitter); the
-- bones need build/meshes.json (tools/models/build.mjs).

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")

local Landscape = require("../../src/shared/Landscape")
local Cata = require("../../src/shared/Catacombs")

local env = process.env
local VIEW = env.VIEW or "door"
local OPEN, NIGHT, SUMMER, PHONE = env.OPEN ~= nil, env.NIGHT ~= nil, env.SUMMER ~= nil, env.PHONE ~= nil
local S = Cata.SHACK
local parts, lights = {}, {}
local meshes = serde.decode("json", fs.readFile("build/meshes.json"))

local function hex(c)
	return string.lower((string.gsub(c, "#", "")))
end
local function ground(x, z)
	return Landscape.sample(x, z).h
end
local function box(shape, x, y, z, w, h, d, c, m, r, t)
	r = r or { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
	table.insert(parts, { shape = shape, size = { w, h, d }, cf = { x, y, z, table.unpack(r) }, color = hex(c), material = m or "SmoothPlastic", transparency = t or 0 })
	return parts[#parts]
end

-- The lid tipped back on its hinge, as client/Catacombs does.
local function tipped(p)
	local H = Cata.CHEST_HINGE
	local cy, sy = math.cos(H.yaw), math.sin(H.yaw)
	local co, so = math.cos(H.open), math.sin(H.open)
	local function turn(v)
		local a, l = v[1] * cy - v[3] * sy, v[1] * sy + v[3] * cy
		local y, l2 = v[2] * co - l * so, v[2] * so + l * co
		return { a * cy + l2 * sy, y, -a * sy + l2 * cy }
	end
	local at = turn({ p.x - H.x, p.y - H.y, p.z - H.z })
	local r, q = p.r, table.clone(p)
	local c1, c2, c3 = turn({ r[1], r[4], r[7] }), turn({ r[2], r[5], r[8] }), turn({ r[3], r[6], r[9] })
	q.x, q.y, q.z = H.x + at[1], H.y + at[2], H.z + at[3]
	q.r = { c1[1], c2[1], c3[1], c1[2], c2[2], c3[2], c1[3], c2[3], c3[3] }
	return q
end

local function add(p)
	if (PHONE and p.fine) or (OPEN and p.tag == "chest:shut") then
		return
	end
	if OPEN and p.tag == "chest:lid" then
		p = tipped(p)
	end
	if p.light then
		table.insert(lights, { kind = "PointLight", at = { p.x, p.y, p.z }, color = hex(p.light.colour), range = p.light.range, brightness = p.light.brightness * 0.25 })
	end
	if p.fx == "chimney" then
		for k = 0, 22 do
			local t = k / 22
			local s = 1.4 + 22 * t
			box("Ball", p.x + 40 * t * t, p.y + 150 * t, p.z + 12 * t * t, s, s, s, "#5d5753", nil, nil, 0.45 + 0.45 * t)
		end
	end
	if p.t == 1 then
		return
	end
	if p.mesh then
		for _, sub in { "bone", "dark" } do
			if not meshes[`bones:{p.mesh}:{sub}`] then
				continue -- (a long bone has no dark insides)
			end
			local q = box("Block", p.x, p.y, p.z, p.w, p.h, p.d, if sub == "dark" then "#1c1712" else p.c, p.m, p.r)
			q.mesh = `bones:{p.mesh}:{sub}`
		end
		return
	end
	local q = box(if p.s == "Egg" then "Ball" else p.s, p.x, p.y, p.z, p.w, p.h, p.d, p.c, p.m, p.r, p.t)
	if p.text then
		q.text = { text = p.text, face = p.textFace or "Front", fg = hex(p.tc or "#ffffff"), bg = hex(p.c), font = if p.font == "hand" then "PermanentMarker" else "LuckiestGuy" }
	end
end
for _, list in { Cata.shackPieces(), Cata.trailPieces() } do
	for _, p in list do
		add(p)
	end
end

local function pine(x, z, h)
	local y = ground(x, z)
	box("Cylinder", x, y + h * 0.1, z, h * 0.24, 2, 2, "#5a4030", "Wood", { 0, -1, 0, 1, 0, 0, 0, 0, 1 })
	for k = 0, 4 do
		local w = h * (0.62 - k * 0.11)
		box("Ball", x, y + h * (0.28 + k * 0.155), z, w, h * 0.24, w, if k % 2 == 0 then "#2f6b3a" else "#3a7a45")
	end
end
for _, t in Cata.shackTrees() do
	pine(t[1], t[2], t[3])
end
for _, t in Landscape.trees() do
	if (t[1] - S.x) ^ 2 + (t[2] - S.z) ^ 2 < 800 ^ 2 then
		pine(t[1], t[2], 17.5 * t[5])
	end
end

-- shack frame -> world (the same turn as shared/Catacombs.put).
local function W(a, y, l)
	local c, s = math.cos(S.yaw), math.sin(S.yaw)
	return { S.x + a * c + l * s, S.y + y, S.z - a * s + l * c }
end
local function G(x, y, z)
	return { x, ground(x, z) + y, z }
end
local VIEWS = {
	road = { G(3330, 9, 3904), G(3445, 12, 3916), 60 },
	east = { G(3640, 10, 3888), G(3440, 10, 3912), 60 },
	east2 = { G(3860, 10, 3800), { S.x, 70, S.z }, 60 },
	gate = { G(3428, 9, 3880), G(3456, 10, 3930), 60 },
	track = { G(3556, 9, 4020), G(3640, 8, 4190), 60 },
	yard = { G(3680, 9, 4285), W(0, 8, 0), 60 },
	door = { W(0, 7, -36), W(0, 5, 0), 55 },
	chest = { W(0, 5.6, -1.5), W(0, 2.8, 7), 60 },
	closeup = { W(3, 5, 1), W(0, 2.4, 7), 50 },
	inside = { W(5.5, 7, -7.5), W(-3, 4, 5), 75 },
	corner = { W(-5, 7, 6), W(4, 4, -6), 75 },
	above = { G(3560, 300, 3850), G(3580, 0, 4160), 60 },
}
local view = VIEWS[VIEW]
assert(view, `no view {VIEW}`)

-- The ground, one mesh a colour (into build/meshes.json, where the renderer looks for them).
do
	local T, R = 6, 640
	local mx, mz = (view[1][1] + S.x) / 2, (view[1][3] + S.z) / 2
	local by = {}
	for gx = (mx - R) // T, (mx + R) // T do
		for gz = (mz - R) // T, (mz + R) // T do
			local x, z = gx * T, gz * T
			local m = Landscape.material(x + T / 2, z + T / 2, Landscape.sample(x + T / 2, z + T / 2), 0.2, if SUMMER then "summer" else "winter")
			local c = if m == "Asphalt" then "#4a4d55" elseif m == "Ground" then "#7a5c40" elseif m == "Rock" then "#8a8580" elseif m == "Snow" then "#dfe5ee" else "#5f8a43"
			local g = by[c] or { pos = {}, idx = {}, size = { 1, 1, 1 } }
			by[c] = g
			local n = #g.pos / 3
			for _, q in { { 0, 0 }, { 0, T }, { T, T }, { T, 0 } } do
				table.insert(g.pos, x + q[1] - S.x)
				table.insert(g.pos, ground(x + q[1], z + q[2]) - S.y)
				table.insert(g.pos, z + q[2] - S.z)
			end
			for _, k in { 0, 1, 2, 0, 2, 3 } do
				table.insert(g.idx, n + k)
			end
		end
	end
	for c, g in by do
		meshes[`ground:{c}`] = g
		box("Block", S.x, S.y, S.z, 1, 1, 1, c).mesh = `ground:{c}`
	end
	fs.writeFile("build/meshes.json", serde.encode("json", meshes))
end
-- (Drawn round the shack: the renderer's sun only throws shadows near the middle.)
for _, p in parts do
	p.cf[1] -= S.x
	p.cf[2] -= S.y
	p.cf[3] -= S.z
end
for _, l in lights do
	l.at = { l.at[1] - S.x, l.at[2] - S.y, l.at[3] - S.z }
end
for k = 1, 2 do
	view[k] = { view[k][1] - S.x, view[k][2] - S.y, view[k][3] - S.z }
end

local scene = { parts = parts, lights = lights }
if NIGHT then
	scene.room = { ambient = "39405a" }
	scene.fog = { color = "151a2a" }
end
fs.writeFile("build/shack.json", serde.encode("json", scene))
fs.writeFile("build/shack-cam.json", serde.encode("json", { from = view[1], at = view[2], fov = view[3], far = 4000, near = 0.3 }))
print(`{#parts} parts, {#lights} lights`)
