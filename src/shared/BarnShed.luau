--!strict
-- The barn finds' hidden old sheds in the countryside's woods (shared/BarnSheds says where;
-- shared/BarnFinds which one holds this week's car): a forgotten timber garage gone grey, its
-- corrugated roof rusted through in places, ivy up the walls and brambles round its feet, a boarded
-- window, a KEEP OUT sign. Inside, dust and clutter: a workbench with a vice and tools on a peg
-- board, shelves of old oil and paint cans, stacked tyres, oil drums, a bare bulb, old number
-- plates and a faded calendar on the walls, cobwebs in the corners, and an oil stain on the
-- floor where a car has stood for years. Its two doors hang open on their hinges (client/BarnFinds
-- shuts the week's shed and swings them open when a player pulls them).
--
-- Pieces in shared/FarmProps' form, drawn by client/Farmland like a farm (near, mid, fine), in a
-- frame at the shed's floor level (BarnSheds y), turned yaw about up, its doors at -v.

local BarnShed = {}

BarnShed.W = 22 -- across (u)
BarnShed.D = 20 -- deep (v): the doors at -v
BarnShed.H = 10 -- the walls' height to the eaves
BarnShed.RISE = 4 -- the roof's rise to the ridge (along v)
BarnShed.OPEN_W = 12 -- the doorway
BarnShed.OPEN_H = 8.6
BarnShed.DOOR_OPEN = math.rad(104) -- how far the doors stand open (about their hinges)
BarnShed.FLOOR = 0.6 -- the floor over the frame (shared/BarnFinds.SHED_FLOOR)

local T = 0.6 -- wall thickness
local PLANK = "#7d6d5b"
local PLANK_DARK = "#5e5143"
local PLANK_PALE = "#958571"
local RUST = "#8a4b2a"
local ROOF = "#7a6f66"
local IVY = "#3d6b2f"
local IVY_DARK = "#2c5223"

export type Piece = { [string]: any }

local function hash(a: number, b: number): number
	local h = math.sin(a * 91.3 + b * 47.9) * 24634.6345
	return h - math.floor(h)
end

local function add(out: { Piece }, n: string, s: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, o: { [string]: any }?)
	local p: Piece = { n = n, s = s, u = u, y = y, v = v, w = w, h = h, d = d, c = c, lod = "near" }
	if o then
		for k, x in o do
			p[k] = x
		end
	end
	table.insert(out, p)
end

-- A door hanging open about its hinge (hu, hv): a door's own pieces given closed, at (u, v) along
-- the doorway, turned out by `open` (left door: -1, right: +1 sign).
local function swing(p: Piece, hu: number, hv: number, angle: number)
	local du, dv = p.u - hu, p.v - hv
	local c, s = math.cos(angle), math.sin(angle)
	-- (CFrame.Angles(0, a, 0) takes (u, v) to (u c + v s, -u s + v c).)
	p.u = hu + du * c + dv * s
	p.v = hv - du * s + dv * c
	p.ry = (p.ry or 0) + angle
end

-- The shed's pieces. seed: which shed (its clutter's little differences); drop: how far its ground
-- falls away under the floor at the lowest corner (the stone footing reaches down past it);
-- season: Catalog.SEASON (snow on the roof in winter); ground(u, v): the ground's height there
-- against the floor's frame (0 or less: the frame stands at the highest ground), so the things
-- round the outside stand on it.
function BarnShed.pieces(seed: number, drop: number, season: string?, ground: ((u: number, v: number) -> number)?): { Piece }
	local out: { Piece } = {}
	local W, D, H = BarnShed.W, BarnShed.D, BarnShed.H
	local F = BarnShed.FLOOR
	local winter = season == "winter"
	local front = -D / 2
	local x0, x1, z0, z1 = -W / 2 + T, W / 2 - T, front + T, D / 2 - T

	-- From far off: one weathered box and its roof.
	table.insert(out, { n = "Shed", s = "Block", u = 0, y = F + H / 2, v = 0, w = W, h = H, d = D, c = PLANK, m = "WoodPlanks", lod = "mid", solid = true, shadow = true })
	-- The stone footing, down past the lowest ground, and the floor (cracked concrete).
	local fh = F + drop + 1.5
	table.insert(out, { n = "Footing", s = "Block", u = 0, y = F - fh / 2, v = 0, w = W + 0.8, h = fh, d = D + 0.8, c = "#8f8a84", m = "Cobblestone", lod = "both", solid = true })
	add(out, "Floor", "Block", 0, F + 0.04, 0, W - 2 * T, 0.08, D - 2 * T, "#9c968c", { m = "Concrete" })
	add(out, "Stain", "Cylinder", 0, F + 0.1, -1, 0.05, 8, 8, "#2b2622", { rz = math.pi / 2, m = "Concrete", t = 0.25 })
	add(out, "Stain", "Cylinder", 1.6, F + 0.11, -2.5, 0.05, 3, 3.6, "#2b2622", { rz = math.pi / 2, m = "Concrete", t = 0.35 })
	local function g(u: number, v: number): number
		return if ground then math.min(0, ground(u, v)) else 0
	end
	-- (The apron reaches down to the lowest ground under it.)
	local ag = math.min(g(-7, front - 6), g(7, front - 6), g(0, front - 3)) - 0.6
	add(out, "Apron", "Block", 0, (F + ag) / 2, front - 3, BarnShed.OPEN_W + 2, F - ag, 6, "#8d8a82", { m = "Concrete" })

	-- The walls: planks with dark gaps, battens over the joints, a sill board along the foot.
	-- Back and sides whole (a window in each side), the front round the doorway.
	local function wall(n: string, u: number, v: number, w: number, d: number, y0: number, y1: number)
		add(out, n, "Block", u, F + (y0 + y1) / 2, v, w, y1 - y0, d, PLANK, { m = "WoodPlanks", solid = true, shadow = true })
	end
	wall("Wall", 0, D / 2 - T / 2, W, T, 0, H)
	-- Side walls round their windows (3.2 x 2.6 at v = 2, sill at 4.6).
	for _, side in { -1, 1 } do
		local u = side * (W / 2 - T / 2)
		wall("Wall", u, (front + 0.3 + 2 - 1.6) / 2, T, (2 - 1.6) - front - 0.3, 0, H)
		wall("Wall", u, (2 + 1.6 + D / 2) / 2, T, D / 2 - (2 + 1.6), 0, H)
		wall("Wall", u, 2, T, 3.2, 0, 4.6)
		wall("Wall", u, 2, T, 3.2, 7.2, H)
	end
	local ow, oh = BarnShed.OPEN_W, BarnShed.OPEN_H
	wall("Wall", -(W / 2 + ow / 2) / 2, front + T / 2, W / 2 - ow / 2, T, 0, H)
	wall("Wall", (W / 2 + ow / 2) / 2, front + T / 2, W / 2 - ow / 2, T, 0, H)
	wall("Wall", 0, front + T / 2, ow, T, oh, H)
	-- Battens (vertical strips) outside, some boards paler or darker where they've been patched.
	for _, side in { -1, 1 } do
		for k = 0, 5 do
			local v = front + 1.5 + k * 3.4
			if math.abs(v - 2) > 1.9 then
				add(out, "Batten", "Block", side * (W / 2 + 0.12), F + H / 2, v, 0.2, H - 0.2, 0.4, PLANK_DARK, { m = "Wood" })
			end
		end
	end
	for k = 0, 6 do
		local u = -W / 2 + 1.5 + k * 3.17
		add(out, "Batten", "Block", u, F + H / 2, D / 2 + 0.12, 0.4, H - 0.2, 0.2, PLANK_DARK, { m = "Wood" })
		if math.abs(u) > ow / 2 + 0.4 then
			add(out, "Batten", "Block", u, F + H / 2, front - 0.12, 0.4, H - 0.2, 0.2, PLANK_DARK, { m = "Wood" })
		end
	end
	for k = 0, 2 do
		local u = -W / 2 + 3 + hash(seed, k) * (W - 6)
		add(out, "Patch", "Block", u, F + 1.5 + hash(seed, k + 9) * 5, D / 2 + 0.14, 1.2, 2.6, 0.12, if k % 2 == 0 then PLANK_PALE else PLANK_DARK, { m = "WoodPlanks" })
	end
	for _, side in { -1, 1 } do
		add(out, "Sill", "Block", side * (W / 2 + 0.15), F + 0.4, 0, 0.3, 0.8, D + 0.3, PLANK_DARK, { m = "Wood" })
	end
	add(out, "Sill", "Block", 0, F + 0.4, D / 2 + 0.15, W + 0.3, 0.8, 0.3, PLANK_DARK, { m = "Wood" })
	-- Corner posts and the doorway's frame.
	for _, cu in { -W / 2, W / 2 } do
		for _, cv in { front, D / 2 } do
			add(out, "Corner", "Block", cu, F + H / 2, cv, 0.8, H, 0.8, PLANK_DARK, { m = "Wood" })
		end
	end
	for _, side in { -1, 1 } do
		add(out, "DoorFrame", "Block", side * (ow / 2 + 0.3), F + oh / 2, front - 0.1, 0.6, oh, 0.8, PLANK_DARK, { m = "Wood" })
	end
	add(out, "DoorFrame", "Block", 0, F + oh + 0.3, front - 0.1, ow + 1.2, 0.6, 0.8, PLANK_DARK, { m = "Wood" })

	-- The windows: dusty glass behind a cross of boards (one pane broken out), a sill.
	for _, side in { -1, 1 } do
		local u = side * (W / 2 - T / 2)
		add(out, "Glass", "Block", u, F + 5.9, 2, 0.12, 2.6, 3.2, "#9fb3b8", { m = "Glass", t = 0.45 })
		add(out, "WinFrame", "Block", u + side * 0.2, F + 5.9, 2, 0.15, 2.8, 0.25, PLANK_DARK, { m = "Wood" })
		add(out, "WinFrame", "Block", u + side * 0.2, F + 5.9, 2, 0.15, 0.25, 3.4, PLANK_DARK, { m = "Wood" })
		add(out, "WinSill", "Block", u + side * 0.45, F + 4.5, 2, 0.6, 0.25, 3.8, PLANK_DARK, { m = "Wood" })
		if side < 0 then
			for _, a in { 0.55, -0.55 } do
				add(out, "Board", "Block", u - 0.4, F + 5.9, 2, 0.2, 0.7, 4.4, PLANK_PALE, { m = "WoodPlanks", rx = a })
			end
		end
	end

	-- The roof: two rusting corrugated slopes (the ridge runs front to back), its ribs, the gables
	-- under it, rust streaks, a hole or two.
	local half = W / 2
	local rise = BarnShed.RISE
	local slope = math.atan2(rise, half)
	local len = math.sqrt(half * half + rise * rise) + 1.1
	for _, side in { -1, 1 } do
		local cu = side * (half + 1.1) / 2
		local cy = F + H + rise / 2 - 0.05
		add(out, "Roof", "Block", cu, cy, 0, len, 0.35, D + 1.6, if winter then "#f4f7fa" else ROOF, { m = if winter then "Snow" else "CorrodedMetal", rz = -side * slope, solid = true, shadow = true, lod = "both" })
		if not winter then
			for k = 0, 7 do
				add(out, "Rib", "Block", cu, cy + 0.2, -D / 2 + 1.3 + k * 2.5, len, 0.12, 0.25, "#6a5f57", { m = "CorrodedMetal", rz = -side * slope })
			end
			for k = 0, 2 do
				local v = -D / 2 + 3 + hash(seed, 20 + k + side) * (D - 6)
				add(out, "RustStreak", "Block", cu, cy + 0.19, v, len * 0.8, 0.06, 1 + hash(seed, 30 + k) * 1.4, RUST, { m = "CorrodedMetal", rz = -side * slope, t = 0.15 })
			end
		end
	end
	add(out, "Ridge", "Block", 0, F + H + rise + 0.1, 0, 1.2, 0.4, D + 1.8, "#5f5650", { m = "CorrodedMetal" })
	-- (WedgePart: tall at its +Z, sloping down to its -Z; turned so the tall side meets the ridge.)
	for _, gv in { front + T / 2, D / 2 - T / 2 } do
		for _, side in { -1, 1 } do
			table.insert(out, { n = "Gable", s = "Wedge", u = side * half / 2, y = F + H + rise / 2, v = gv, w = T, h = rise, d = half, ry = side * -math.pi / 2, c = PLANK, m = "WoodPlanks", lod = "near", solid = true })
		end
	end
	add(out, "Fascia", "Block", 0, F + H - 0.2, front - 0.45, W + 0.6, 0.5, 0.3, PLANK_DARK, { m = "Wood" })
	if winter then
		-- Icicles along the eaves.
		for k = 0, 8 do
			local v = -D / 2 + 1 + k * 2.3
			for _, side in { -1, 1 } do
				add(out, "Icicle", "Block", side * (half + 1), F + H - 0.6 - hash(seed, k) * 0.5, v, 0.25, 1 + hash(seed, k + side) * 0.8, 0.25, "#dff4ff", { m = "Ice", t = 0.2 })
			end
		end
	end

	-- The doors: two plank doors with a Z brace, hung on strap hinges at the doorway's sides. Given
	-- closed, then swung open about the hinges ("ShedDoorL*" / "ShedDoorR*": client/BarnFinds finds
	-- them by name and the hinge here to shut and open the week's shed).
	local dw = ow / 2 - 0.1
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "ShedDoorL" else "ShedDoorR"
		local hu, hv = side * ow / 2, front - 0.55
		local cu = side * (ow / 2 - dw / 2)
		local door: { Piece } = {}
		add(door, tag, "Block", cu, F + oh / 2 - 0.1, hv, dw, oh - 0.4, 0.35, PLANK_PALE, { m = "WoodPlanks" })
		for _, y in { 0.9, oh / 2, oh - 1.1 } do
			add(door, tag .. "Rail", "Block", cu, F + y, hv - 0.25, dw - 0.3, 0.6, 0.2, PLANK_DARK, { m = "Wood" })
		end
		local diag = math.sqrt((dw - 0.6) ^ 2 + (oh - 2) ^ 2)
		add(door, tag .. "Brace", "Block", cu, F + oh / 2, hv - 0.25, 0.5, diag, 0.18, PLANK_DARK, { m = "Wood", rz = side * math.atan2(dw - 0.6, oh - 2) })
		for _, y in { 1.4, oh - 1.4 } do
			add(door, tag .. "Hinge", "Block", hu - side * 1.4, F + y, hv - 0.32, 2.8, 0.3, 0.06, "#4a3f39", { m = "CorrodedMetal" })
		end
		if side > 0 then
			-- A tin sign hung a little crooked: a rusty rim behind it and a bolt at each top corner.
			add(door, tag .. "SignRim", "Block", cu, F + oh * 0.62, hv - 0.36, 3.7, 1.7, 0.06, "#6b4a2f", { m = "CorrodedMetal", rz = 0.05 })
			add(door, tag .. "Sign", "Block", cu, F + oh * 0.62, hv - 0.4, 3.4, 1.4, 0.08, "#c9b26b", { m = "CorrodedMetal", rz = 0.05, text = "KEEP OUT", tc = "#7a1f14", ts = "none" })
			for _, bx in { -1.45, 1.45 } do
				add(door, tag .. "SignBolt", "Block", cu + bx, F + oh * 0.62 + 0.5 + bx * 0.05, hv - 0.46, 0.16, 0.16, 0.06, "#3b332d", { m = "Metal" })
			end
		else
			add(door, tag .. "Latch", "Block", hu - side * (dw - 0.4), F + oh / 2, hv - 0.4, 0.9, 0.25, 0.2, "#4a3f39", { m = "CorrodedMetal" })
		end
		for _, p in door do
			swing(p, hu, hv, -side * BarnShed.DOOR_OPEN)
			table.insert(out, p)
		end
	end

	-- Ivy up the walls, brambles and weeds round the foot, a rain barrel, a firewood stack, an old
	-- tyre in the weeds.
	for k = 0, 5 do
		local side = if k % 2 == 0 then -1 else 1
		local v = -D / 2 + 2 + hash(seed, 40 + k) * (D - 4)
		local h = 3 + hash(seed, 50 + k) * 5
		add(out, "Ivy", "Block", side * (W / 2 + 0.3), F + h / 2, v, 0.25, h, 1.4 + hash(seed, 60 + k) * 1.6, if k % 3 == 0 then IVY_DARK else IVY, { m = "Grass" })
		add(out, "Ivy", "Ball", side * (W / 2 + 0.4), F + h, v, 0.8, 1.6, 1.8, IVY, { m = "Grass" })
	end
	for k = 0, 3 do
		local u = -W / 2 + 2 + k * 5.6
		add(out, "Ivy", "Block", u, F + 2 + hash(seed, 70 + k) * 2, D / 2 + 0.3, 1.6, 4 + hash(seed, 72 + k) * 4, 0.25, IVY_DARK, { m = "Grass" })
	end
	local bramble = if winter then "#dfe6ea" else "#4b6b35"
	for k = 0, 9 do
		local a = k / 10 * math.pi * 2 + hash(seed, 80 + k) * 0.4
		local ru, rv = math.cos(a) * (W / 2 + 1.6), math.sin(a) * (D / 2 + 1.6)
		-- (Not across the doorway and its apron.)
		if rv < -D / 2 and math.abs(ru) < ow / 2 + 3 then
			continue
		end
		local s = 1.6 + hash(seed, 90 + k) * 1.6
		add(out, "Bramble", "Ball", ru, g(ru, rv) + s * 0.35, rv, s * 1.4, s, s * 1.2, bramble, { m = if winter then "Snow" else "Grass" })
	end
	local bg = g(-W / 2 - 1.4, D / 2 - 2) - 0.2
	add(out, "Barrel", "Cylinder", -W / 2 - 1.4, bg + 1.6, D / 2 - 2, 3.2, 2.4, 2.4, "#5d4a3a", { rz = math.pi / 2, m = "WoodPlanks", solid = true })
	for _, y in { 0.6, 2.6 } do
		add(out, "Hoop", "Cylinder", -W / 2 - 1.4, bg + y, D / 2 - 2, 0.2, 2.5, 2.5, "#3f3a36", { rz = math.pi / 2, m = "CorrodedMetal" })
	end
	for r = 0, 2 do
		for k = 0, 4 - r do
			add(out, "Log", "Cylinder", W / 2 + 1.2, g(W / 2 + 1.2, -2) - 0.1 + 0.5 + r * 0.9, -4 + k * 1.1 + r * 0.55, 3.4, 1, 1, if (k + r) % 2 == 0 then "#6d4c41" else "#7b5a48", { m = "Wood", rz = 0 })
		end
	end
	add(out, "OldTyre", "Cylinder", W / 2 + 3, g(W / 2 + 3, front + 3) + 0.35, front + 3, 0.9, 3, 3, "#1e1e1e", { m = "Rubber", rz = math.pi / 2 })

	-- ---- Inside (fine: built only close up) ------------------------------------------------------
	local function f(n: string, s: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, o: { [string]: any }?)
		local q: { [string]: any } = { lod = "fine" }
		for k, x in o or {} do
			q[k] = x
		end
		add(out, n, s, u, F + y, v, w, h, d, c, q)
	end
	-- The workbench along the back wall, its vice, a peg board of tools above, a lamp.
	f("Bench", "Block", -4, 2.9, z1 - 1.3, 9, 0.35, 2.4, "#6d4c41", { m = "Wood", solid = true })
	for _, lu in { -8, 0 } do
		for _, lv in { z1 - 0.4, z1 - 2.2 } do
			f("BenchLeg", "Block", lu, 1.35, lv, 0.4, 2.7, 0.4, "#5d4037", { m = "Wood" })
		end
	end
	f("BenchShelf", "Block", -4, 0.8, z1 - 1.3, 8.4, 0.2, 2.2, "#5d4037", { m = "Wood" })
	f("Vice", "Block", -1, 3.4, z1 - 2.1, 0.8, 0.7, 1, "#3e5a6b", { m = "Metal" })
	f("PegBoard", "Block", -4, 5.4, z1 - 0.05, 8, 3.2, 0.12, "#a1887f", { m = "WoodPlanks" })
	local tools = { { 1.8, "#8e9aa3" }, { 1.2, "#b23a2e" }, { 2.2, "#8e9aa3" }, { 1, "#2f5f9e" }, { 1.6, "#5d4037" }, { 2, "#8e9aa3" } }
	for k, t in tools do
		f("Tool", "Block", -7.4 + k * 1.1, 5.6, z1 - 0.2, 0.18, t[1], 0.15, t[2], { m = "Metal" })
	end
	f("Wrench", "Block", -4, 4.4, z1 - 0.2, 3, 0.25, 0.12, "#9aa6ae", { m = "Metal", rz = 0.3 })
	f("Toolbox", "Block", -6.6, 3.4, z1 - 1.4, 2.2, 0.9, 1.1, "#c62828", { m = "Metal" })
	f("Rag", "Block", -2.4, 3.12, z1 - 1, 1.2, 0.1, 0.8, "#b6a88e", { m = "Fabric" })
	-- Shelves on the left wall: old oil and paint cans, a jerrycan, jars.
	for k = 0, 2 do
		f("Shelf", "Block", x0 + 0.8, 2 + k * 2.1, z1 - 6, 1.6, 0.2, 7, "#6d4c41", { m = "Wood", solid = true })
		for j = 0, 4 do
			local col = ({ "#c62828", "#2f5f9e", "#e2b53b", "#3d6b2f", "#8e9aa3" })[1 + (j + k + seed) % 5]
			local tall = 0.8 + hash(seed, j + k * 7) * 0.5
			f("Can", "Cylinder", x0 + 0.8, 2.1 + k * 2.1 + tall / 2, z1 - 9 + j * 1.4, tall, 0.8, 0.8, col, { rz = math.pi / 2, m = "Metal" })
		end
	end
	for _, sv in { z1 - 9.6, z1 - 2.4 } do
		f("ShelfPost", "Block", x0 + 0.8, 3.2, sv, 0.25, 6.4, 0.25, "#5d4037", { m = "Wood" })
	end
	f("Jerrycan", "Block", x0 + 1, 0.85, z1 - 11.5, 0.9, 1.7, 1.3, "#2e7d32", { m = "Metal" })
	-- Tyres stacked in the right back corner, two oil drums by them, a broom.
	for k = 0, 3 do
		f("Tyre", "Cylinder", x1 - 2, 0.45 + k * 0.85, z1 - 2, 0.8, 3.1, 3.1, "#1d1d1d", { rz = math.pi / 2, m = "Rubber" })
	end
	for k = 0, 1 do
		f("Drum", "Cylinder", x1 - 1.6, 1.7, z1 - 5.2 - k * 2.6, 3.4, 2.4, 2.4, if k == 0 then "#1f4f7a" else "#7a2f1f", { rz = math.pi / 2, m = "CorrodedMetal", solid = true })
		f("DrumRim", "Cylinder", x1 - 1.6, 3.45, z1 - 5.2 - k * 2.6, 0.1, 2.5, 2.5, "#3f3a36", { rz = math.pi / 2, m = "Metal" })
	end
	f("Broom", "Block", x1 - 0.6, 2.6, z0 + 3, 0.16, 5, 0.16, "#a1887f", { m = "Wood", rz = 0.15 })
	f("BroomHead", "Block", x1 - 0.95, 0.35, z0 + 3, 1.2, 0.5, 0.4, "#c9b26b", { m = "Fabric", rz = 0.15 })
	-- Old number plates and a faded calendar on the walls, a hubcap, a coil of hose.
	local plates = { { "#f2e6b8", "#1d3557" }, { "#ffffff", "#b23a2e" }, { "#1d3557", "#ffffff" } }
	for k, pl in plates do
		f("Plate", "Block", x1 - 0.05, 6.2, z0 + 2.5 + k * 2.4, 0.08, 0.9, 2, pl[1], { m = "Metal" })
		f("PlateEdge", "Block", x1 - 0.1, 6.2, z0 + 2.5 + k * 2.4, 0.04, 0.7, 1.7, pl[2], { m = "Metal", t = 0.4 })
	end
	f("Calendar", "Block", x1 - 0.05, 4.8, z1 - 9, 1.7, 2.4, 0.08, "#efe3c6", { text = "1974", tc = "#8e2a21", ts = "none", ry = math.pi / 2 })
	f("Hubcap", "Cylinder", x0 + 0.08, 6.6, z0 + 3, 0.1, 1.6, 1.6, "#c8ced2", { m = "Metal" })
	f("Hose", "Cylinder", x0 + 0.3, 4, z0 + 6, 0.5, 1.8, 1.8, "#2e7d32", { m = "Rubber" })
	-- The bare bulb on its flex, cobwebs in the top corners, dust in the air.
	f("Flex", "Block", 0, H - 1, 0, 0.08, 2, 0.08, "#1a1a1a")
	f("Bulb", "Ball", 0, H - 2.15, 0, 0.6, 0.6, 0.6, "#fff1c2", { m = "Neon", lamp = "#ffd27a" })
	for _, cu in { x0 + 0.6, x1 - 0.6 } do
		for _, cv in { z0 + 0.6, z1 - 0.6 } do
			f("Cobweb", "Block", cu, H - 0.8, cv, 1.6, 1.6, 0.04, "#e8e8e8", { m = "Fabric", t = 0.7, ry = math.pi / 4 })
		end
	end
	-- Rafters and a cross tie under the roof.
	for k = 0, 3 do
		local v = -D / 2 + 2.5 + k * 5
		f("Tie", "Block", 0, H - 0.3, v, W - 2 * T, 0.4, 0.4, PLANK_DARK, { m = "Wood" })
	end
	return out
end

return BarnShed
