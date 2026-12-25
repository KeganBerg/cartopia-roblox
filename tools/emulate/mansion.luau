--!nocheck
-- Pictures of Grimsworth Manor (shared/Mansion): the hill, the gates, the graveyard and crypt, the
-- house's outside, and (later) its rooms:
--
--   VIEW=<name> lune run tools/emulate/mansion.luau
--   FONTS=<dir with Fondamento.ttf> node tools/emulate/render.mjs <web dir> build/mansion.json out.png - "$(cat build/mansion-cam.json)"
--
-- VIEW: hill, front, gates, gap, yard, crypt, cryptin, back, tower, roof. NIGHT=1 lights the lamps
-- and windows under a dark sky, WINTER=1 lays the snow, OPEN=1 shows the gates, crypt and front door
-- open, PHONE=1 leaves out the fine detail.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")

local Mansion = require("../../src/shared/Mansion")
local Landscape = require("../../src/shared/Landscape")
local Rooms = require("../../src/shared/MansionRooms")

local VIEW = process.env.VIEW or "front"
local PHONE = process.env.PHONE ~= nil
local NIGHT = process.env.NIGHT ~= nil
local WINTER = process.env.WINTER ~= nil
local OPEN = process.env.OPEN ~= nil

local parts = {}
local lights = {}
local function hex(c)
	return string.lower(string.gsub(c, "#", ""))
end
local I = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
-- (Tags shown only once a puzzle is solved: OPEN=1 shows them.)
local REVEAL = { bloom = true, ghostsSeated = true, secretOpen = true, lordGhost = true }
local function add(p)
	if p.t == 1 and not p.text then
		return
	end
	if PHONE and p.fine then
		return
	end
	local tag = p.tag
	if tag then
		if tag == "night" or tag == "flicker" then
			if not NIGHT then
				return
			end
		elseif tag == "winter" then
			if not WINTER then
				return
			end
		elseif tag == "gateShut" or tag == "doorShut" or tag == "cryptShut" then
			if OPEN then
				return
			end
		elseif tag == "gateOpen" or tag == "doorOpen" or tag == "cryptOpen" then
			if not OPEN then
				return
			end
		elseif string.sub(tag, 1, 7) == "candle:" or string.sub(tag, 1, 5) == "dial:" or REVEAL[tag] then
			if not OPEN then
				return
			end
		elseif string.sub(tag, -4) == "Shut" then
			if OPEN then
				return
			end
		elseif string.sub(tag, -4) == "Open" then
			if not OPEN then
				return
			end
		end
	end
	local r = p.r or I
	local q = {
		shape = if p.s == "Truss" then "Block" else p.s,
		size = { p.w, p.h, p.d },
		cf = { p.x, p.y, p.z, r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9] },
		color = hex(p.c or "#999999"),
		material = p.m or "SmoothPlastic",
		transparency = p.t or 0,
	}
	if p.text then
		q.text = { text = p.text, face = p.textFace or "Front", fg = hex(p.tc or "#ffffff"), bg = hex(p.c or "#999999"), font = if p.font == "serif" then "Fondamento" else "LuckiestGuy" }
	end
	table.insert(parts, q)
	if p.light and (NIGHT or not (tag == "night")) then
		table.insert(lights, { kind = "PointLight", at = { p.x, p.y, p.z }, color = hex(p.light.colour or "#ffe6b0"), range = p.light.range or 16, brightness = (p.light.brightness or 1) * tonumber(process.env.GLOW or (if NIGHT then "1" else "0.3")) })
	end
end

local C = Mansion.CENTRE
local function W(x, y, z)
	return { C.x + x, C.y + y, C.z + z }
end
local P = Mansion.PLAN
local Y = Mansion.YARD
local CR = Mansion.CRYPT
local VIEWS = {
	hill = { W(420, 160, 260), W(0, 10, 0), 45 },
	front = { W(140, 30, 70), W(10, 22, 0), 50 },
	porch = { W(62, 10, 14), W(P.BAY.x1, 9, 0), 55 },
	gates = { W(140, 14, 10), W(100, 10, 0), 50 },
	gap = { W(70, 8, 120), W(58, 4, 100), 55 },
	yard = { W(62, 14, 26), W(62, 3, 66), 60 },
	graves = { W(70, 6, 50), W(66, 2.5, 62), 50 },
	crypt = { W(CR.x + 6, 9, CR.z - 30), W(CR.x, 6, CR.z), 55 },
	cryptside = { W(CR.x + 30, 16, CR.z - 18), W(CR.x, 7, CR.z), 50 },
	roofclose = { W(70, 70, 40), W(0, 48, 0), 45 },
	cryptin = { W(CR.x, 6, CR.z - 7), W(CR.x, 2, CR.z + 3), 75 },
	back = { W(-150, 50, -110), W(-30, 15, -10), 50 },
	tower = { W(70, 60, 120), W(P.RT.x, 55, P.RT.z), 50 },
	roof = { W(60, 90, -120), W(-5, 50, -20), 50 },
	far = { W(900, 120, 300), W(0, 30, 0), 30 },
	-- Inside (the fourth number is the floor the stand-in stands on; "deep" views draw the cellar).
	foyer = { W(14, 11, 4), W(-20, 8, -2), 75, P.FL0 },
	foyereast = { W(-12, 12, -6), W(24, 8, 2), 75, P.FL0 },
	foyerup = { W(-4, 11, -10), W(-20, 20, 6), 70, P.FL0 },
	library = { W(13, 12, 14), W(-16, 6, 40), 75, P.FL0 },
	librarywest = { W(4, 8, 30), W(-24, 8, 26), 70, P.FL0 },
	dining = { W(12, 8, -16), W(-16, 4, -36), 70, P.FL0 },
	passage = { W(-28, 6, 18), W(-28, 5, -18), 70, P.FL0 },
	greenhouse = { W(-27, 9, -24), W(-50, 4, -40), 70, P.FL0 },
	snap = { W(-38, 8.5, -33), W(-42, 9, -38), 60, P.FL0 },
	kitchen = { W(-33, 8, 9), W(-46, 4, -10), 70, P.FL0 },
	music = { W(12, 23, -16), W(-16, 19, -40), 70, P.FL1 },
	nursery = { W(1, 25, -50.5), W(10, 20, -64), 75, P.FL1 },
	attic = { W(-1, 43, 45), W(-6, 38, 10), 70, Rooms.ATTIC.y0 },
	seance = { W(P.RT.x - 7, P.EAVE + 7, P.RT.z - 6), W(P.RT.x + 4, P.EAVE + 3, P.RT.z + 4), 75, P.EAVE },
	cellar = { W(-38, Rooms.DEEP + 9, -30), W(-10, Rooms.DEEP + 2, 0), 70, Rooms.DEEP, true },
	cellartop = { W(-8, Rooms.DEEP + 60, -60), W(-8, Rooms.DEEP, 0), 55, Rooms.DEEP, true },
	garage = { W(40, Rooms.DEEP + 10, -40), W(70, Rooms.DEEP + 3, -20), 70, Rooms.DEEP, true },
}
local view = VIEWS[VIEW]
assert(view, `no view {VIEW}`)

local INSIDE = view[4] ~= nil
local DEEPV = view[5] == true
-- The ground as tiles at Landscape heights (the drive's slate darker).
if not DEEPV then
	local at = view[2]
	local R = if VIEW == "far" or VIEW == "hill" then 700 else 320
	local T = if R > 400 then 8 else 4
	for gx = math.floor((at[1] - R) / T), math.ceil((at[1] + R) / T) do
		for gz = math.floor((at[3] - R) / T), math.ceil((at[3] + R) / T) do
			local x, z = gx * T + T / 2, gz * T + T / 2
			if (x - at[1]) ^ 2 + (z - at[3]) ^ 2 < R * R then
				local s = Landscape.sample(x, z)
				local mat = Landscape.material(x, z, s, 0.2)
				local col = if WINTER then "#e7ecf4" elseif mat == "Slate" then "#6b6670" elseif mat == "Rock" then "#7c7670" else "#5f7a43"
				table.insert(parts, { shape = "Block", size = { T, 2, T }, cf = { x, s.h - 1, z, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, color = hex(col), material = if mat == "Slate" then "Slate" else "Grass", transparency = 0 })
			end
		end
	end
end
if not DEEPV then
	for _, p in Mansion.outside() do
		add(p)
	end
end
if INSIDE then
	for _, p in (if DEEPV then Rooms.deepPieces() else Rooms.pieces()) do
		add(p)
	end
end
if VIEW == "far" then
	parts = {}
	for _, p in Mansion.farPieces() do
		add(p)
	end
end
-- A 5-stud stand-in player for scale.
do
	local at = view[2]
	local x, z = at[1] + 3, at[3] + 3
	local y = if INSIDE then C.y + view[4] else Landscape.sample(x, z).h
	for _, b in { { 1, 1.6, 2, 0.8, "2f4f8a" }, { 3, 2, 2, 1, "d84a3a" }, { 4.6, 1.2, 1.2, 1.2, "f2c99a" } } do
		table.insert(parts, { shape = "Block", size = { b[2], b[3], b[4] }, cf = { x, y + b[1], z, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, color = b[5], material = "SmoothPlastic", transparency = 0 })
	end
end

local scene = { parts = parts, lights = lights }
if INSIDE then
	scene.room = { ambient = process.env.AMB or (if DEEPV then "4a4248" else "6a5e52") }
	scene.fog = { color = "0e0c12", start = 200, ["end"] = 900 }
elseif NIGHT then
	scene.room = { ambient = "39405a" }
	scene.fog = { color = "151a2a" }
end
fs.writeDir("build")
fs.writeFile("build/mansion.json", serde.encode("json", scene))
fs.writeFile("build/mansion-cam.json", serde.encode("json", { from = view[1], at = view[2], fov = view[3], far = 9000, near = 0.5 }))
print(`{#parts} parts, {#lights} lights`)
