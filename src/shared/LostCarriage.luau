--!strict
-- The Line Zero carriage (the Citywide Mystery's second clue, shared/LineZero): a subway car of
-- ribbed stainless steel with a green line down each side, one big round headlamp and LINE ZERO on
-- its roller blind, lost since 1978. It stands on a last scrap of rail in the farmland behind
-- Wildflower Farm, where the hens have moved in: straw nests on the seats, a hen ramp up to the
-- open doors, moss on its roof. Inside are nine numbered seats, each with a reserved card, four
-- suitcases with stickers and name tags, and a hatch in the floor. The names, the stickers and the
-- hatch's lid are each player's own: client/LineZero draws them at the places given here.
--
-- Pieces in shared/FarmProps' form (u along the carriage, its cab at +u; -v the side its doors are
-- open on), y = 0 the ground's highest point under it. Drawn by client/Farmland.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)("./" .. name)
end

local LostCarriage = {}

export type Piece = { [string]: any }

-- Where it stands: level pasture 64 studs behind Wildflower Farm's yard (farm 63: purple barn, a
-- giant horse at the gate), its open doors to the farm. tests/linezero checks the ground.
LostCarriage.SITE = { x = 5670, y = 12.3, z = -81, yaw = 0, farm = 63, r = 36 }

local L, W = 46, 13 -- outside, along u and v
LostCarriage.L, LostCarriage.W = L, W
LostCarriage.FLOOR = 3.8 -- the floor's top
local F = LostCarriage.FLOOR
local H = 9.4 -- floor to the eaves
LostCarriage.H = H
local T = 0.5 -- wall thickness
local DOOR = 6.4 -- the open doorway's width, in the middle of the -v side
local SILL, HEAD = 3.7, 7.2 -- the windows, over the floor

local STEEL, STEEL_DARK, STEEL_PALE = "#a9b1b4", "#7e878b", "#c3cacc"
local LINE, RUST, FRAME = "#2f8f5b", "#8a4b2a", "#33393b"
local GLASS, WOOD, STRAW = "#9fc0c4", "#8d6e4a", "#d9b44a"
local STRAWS = { "#d9b44a", "#c9a441", "#e6c96a" }
local CREAM, SEAT = "#e4dcc2", "#4d7a5c"
local HALF_PI = math.pi / 2

-- The nine seats: where along the carriage, and which wall (-1 the door side). In number order.
LostCarriage.SEATS = {
	{ u = -14.6, side = 1 },
	{ u = -7.3, side = 1 },
	{ u = 0, side = 1 },
	{ u = 7.3, side = 1 },
	{ u = 14.6, side = 1 },
	{ u = 14.6, side = -1 },
	{ u = 7.3, side = -1 },
	{ u = -7.3, side = -1 },
	{ u = -14.6, side = -1 },
}
-- Each seat's reserved card (its middle, on the wall over its window).
LostCarriage.CARD = { w = 3.4, h = 1.05, y = F + HEAD + 0.95 }
function LostCarriage.cardAt(i: number): (number, number, number, number)
	local s = LostCarriage.SEATS[i]
	-- (Right of its number plate, as you face it: along +u on the -v wall... each wall's own way.)
	return s.u + s.side * -0.85, LostCarriage.CARD.y, s.side * (W / 2 - T - 0.12), if s.side > 0 then 0 else math.pi
end

-- The four suitcases (in shared/LineZero.CASES' order: red, blue, green, yellow): where each
-- stands (its foot), turned; its tag hangs on the side it faces.
LostCarriage.CASES = {
	{ u = -11, y = F, v = 2.55, turn = 0.12 },
	{ u = 11.1, y = F, v = 2.5, turn = -0.15 },
	{ u = 3.7, y = F, v = 2.7, turn = 0.06 },
	{ u = -18.6, y = F, v = 1.6, turn = 1.35 },
}
LostCarriage.CASE = { w = 2.7, h = 1.9, d = 0.9 }

LostCarriage.HATCH = { u = 17.6, v = 0, w = 3.4, d = 3.4 }

local function hash(a: number, b: number): number
	local h = math.sin(a * 91.3 + b * 47.9) * 24634.6345
	return h - math.floor(h)
end

-- season: Catalog.SEASON (snow in winter). ground(u, v): the land's height there against y = 0 (0
-- or under), so what stands on it does.
function LostCarriage.pieces(season: string?, ground: ((u: number, v: number) -> number)?): { Piece }
	local out: { Piece } = {}
	local winter = season == "winter"
	local FarmProps = shared("FarmProps")
	local function add(n: string, s: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, o: { [string]: any }?)
		local p: Piece = { n = n, s = s, u = u, y = y, v = v, w = w, h = h, d = d, c = c, lod = "near" }
		if o then
			for k, x in o do
				p[k] = x
			end
		end
		table.insert(out, p)
	end
	local function g(u: number, v: number): number
		return if ground then math.min(0, ground(u, v)) else 0
	end
	local steel = { m = "Metal" }

	-- From far off: its body and roof, on a dark underframe.
	add("Carriage", "Block", 0, F + H / 2, 0, L, H, W, STEEL, { m = "Metal", lod = "mid", solid = true })
	add("CarriageLine", "Block", 0, F + 2.6, 0, L + 0.1, 0.9, W + 0.1, LINE, { lod = "mid" })
	add("CarriageRoof", "Block", 0, F + H + 0.8, 0, L, 1.6, W - 3, if winter then "#eef2f5" else STEEL_DARK, { lod = "mid" })
	add("CarriageUnder", "Block", 0, F / 2 - 0.2, 0, L - 3, F - 0.6, W - 3, "#2c2f31", { lod = "mid" })

	-- ---- Under it: two rusty rails on sleepers sunk in the grass, two bogies, the frame ---------
	for k = -7, 7 do
		local u = k * 3.4
		-- (Its top always a little under the rail foot's: level with it, the two flickered.)
		add("Sleeper", "Block", u, math.min(g(u, 0), -0.06) + 0.12, 0, 1.1, 0.5, 11.4, "#5b4a3a", { m = "Wood", ry = (hash(k, 3) - 0.5) * 0.06 })
	end
	for _, s in { -1, 1 } do
		add("OldRail", "Block", 0, 0.5, s * 3.9, L + 4, 0.34, 0.5, RUST, { m = "CorrodedMetal" })
		add("OldRailFoot", "Block", 0, 0.28, s * 3.9, L + 4, 0.14, 0.95, "#6f3d23", { m = "CorrodedMetal", lod = "fine" })
	end
	for _, e in { -1, 1 } do
		local bu = e * 14.5
		add("BogieFrame", "Block", bu, 2.1, 0, 8.6, 0.7, 7, "#3a3f42", { m = "Metal" })
		for _, s in { -1, 1 } do
			add("BogieSide", "Block", bu, 1.95, s * 4.75, 9, 0.75, 0.4, "#4a5054", { m = "Metal" })
			for _, w in { -2.9, 2.9 } do
				add("CarWheel", "Cylinder", bu + w, 1.72, s * 3.95, 0.7, 2.2, 2.2, "#5f5148", { ry = HALF_PI, m = "CorrodedMetal" })
				add("CarFlange", "Cylinder", bu + w, 1.72, s * 3.6, 0.2, 2.6, 2.6, "#4c4039", { ry = HALF_PI, m = "CorrodedMetal", lod = "fine" })
				add("AxleBox", "Block", bu + w, 1.75, s * 5, 1.1, 1, 0.4, "#33383a", { m = "Metal", lod = "fine" })
				add("AxleCap", "Cylinder", bu + w, 1.75, s * 5.24, 0.12, 0.6, 0.6, RUST, { ry = HALF_PI, m = "CorrodedMetal", lod = "fine" })
			end
			for _, w in { -0.8, 0, 0.8 } do
				add("Spring", "Cylinder", bu + w, 2.55, s * 4.75, 0.9, 0.5, 0.5, "#6b7276", { rz = HALF_PI, m = "Metal", lod = "fine" })
			end
		end
	end
	add("Solebar", "Block", 0, F - 0.55, 0, L - 0.6, 0.6, W - 0.8, FRAME, { m = "Metal", solid = true })
	for _, b in { { -5, 2.4, 5.4, 1.5 }, { 3.5, 2.2, 4.4, 1.7 }, { 8.4, 2.35, 2, 1.3 } } do
		-- Boxes slung under the floor: batteries, the compressor, its air tank.
		add("UnderBox", "Block", b[1], b[2], 3.9, b[3], b[4], 2.4, "#50575b", { m = "Metal" })
		add("UnderBoxDoor", "Block", b[1], b[2], 5.14, b[3] - 0.5, b[4] - 0.4, 0.08, "#5e666a", { m = "Metal", lod = "fine" })
	end
	add("AirTank", "Cylinder", -1.5, 2.35, -3.8, 5.6, 1.4, 1.4, "#50575b", { m = "Metal" })

	-- ---- The body ---------------------------------------------------------------------------------
	add("CarFloor", "Block", 0, F - 0.12, 0, L - 0.4, 0.24, W - 0.4, "#6f5a43", { m = "WoodPlanks", solid = true })
	-- A length of side wall: u0 to u1, y0 to y1 over the floor, steel outside and cream inside.
	local function wall(side: number, u0: number, u1: number, y0: number, y1: number, lod: string?)
		if u1 - u0 < 0.05 then
			return
		end
		local mu, my = (u0 + u1) / 2, F + (y0 + y1) / 2
		add("CarSide", "Block", mu, my, side * (W / 2 - 0.17), u1 - u0, y1 - y0, 0.34, STEEL, { m = "Metal", solid = true, shadow = true, lod = lod })
		add("CarLining", "Block", mu, my, side * (W / 2 - 0.42), u1 - u0, y1 - y0, 0.16, CREAM, {})
	end
	local half = L / 2
	for _, side in { 1, -1 } do
		-- The windows, one over each seat (and on the far wall one opposite the doors).
		local holes: { { number } } = {}
		for _, s in LostCarriage.SEATS do
			if s.side == side then
				table.insert(holes, { s.u - 2.5, s.u + 2.5 })
			end
		end
		table.sort(holes, function(a, b)
			return a[1] < b[1]
		end)
		-- Below the sills and over the heads (the doorway goes right through both).
		for _, r in (if side > 0 then { { -half, half } } else { { -half, -DOOR / 2 }, { DOOR / 2, half } }) do
			wall(side, r[1], r[2], -0.35, SILL)
			wall(side, r[1], r[2], HEAD, H)
			-- Its ribs, pressed into the steel under the windows and over them; the green line.
			local mu, len = (r[1] + r[2]) / 2, r[2] - r[1]
			for k = 0, 3 do
				add("CarRib", "Cylinder", mu, F + 0.05 + k * 0.52, side * (W / 2 - 0.02), len, 0.26, 0.26, if k % 2 == 0 then STEEL_PALE else STEEL, steel)
			end
			add("CarLine", "Block", mu, F + 2.65, side * (W / 2 + 0.03), len, 0.75, 0.08, LINE, { m = "SmoothPlastic" })
			for _, y in { 2.16, 3.14 } do
				add("CarRib", "Cylinder", mu, F + y, side * (W / 2 - 0.02), len, 0.16, 0.16, STEEL_PALE, { m = "Metal", lod = "fine" })
			end
			for k = 0, 1 do
				add("CarRib", "Cylinder", mu, F + 8.5 + k * 0.5, side * (W / 2 - 0.02), len, 0.24, 0.24, STEEL_PALE, steel)
			end
		end
		-- Between the windows.
		local u = -half
		for _, h in holes do
			local to = h[1]
			if side < 0 and u < 0 and h[1] > 0 then
				wall(side, u, -DOOR / 2, SILL, HEAD)
				wall(side, DOOR / 2, to, SILL, HEAD)
			else
				wall(side, u, to, SILL, HEAD)
			end
			u = h[2]
		end
		wall(side, u, half, SILL, HEAD)
		for k, h in holes do
			local mu = (h[1] + h[2]) / 2
			-- (Two panes are out, a third cracked across.)
			local broken = (side > 0 and k == 2) or (side < 0 and k == 4)
			if not broken then
				add("CarGlass", "Block", mu, F + (SILL + HEAD) / 2, side * (W / 2 - 0.28), 5, HEAD - SILL, 0.1, GLASS, { m = "Glass", t = 0.55, solid = true })
			else
				add("CarShard", "Wedge", mu - 1.6, F + SILL + 0.6, side * (W / 2 - 0.28), 0.1, 1.2, 1.7, GLASS, { m = "Glass", t = 0.45, ry = HALF_PI, lod = "fine" })
				add("CarNetting", "Block", mu, F + (SILL + HEAD) / 2, side * (W / 2 - 0.2), 5, HEAD - SILL, 0.05, "#c9ced1", { m = "Metal", t = 0.7, solid = true })
			end
			for _, y in { SILL, HEAD } do
				add("CarWinFrame", "Block", mu, F + y, side * (W / 2 - 0.05), 5.4, 0.24, 0.5, FRAME, steel)
			end
			for _, s in { -1, 1 } do
				add("CarWinFrame", "Block", mu + s * 2.55, F + (SILL + HEAD) / 2, side * (W / 2 - 0.05), 0.24, HEAD - SILL + 0.24, 0.5, FRAME, steel)
			end
			add("CarWinBar", "Block", mu, F + HEAD - 1, side * (W / 2 - 0.12), 5, 0.12, 0.3, FRAME, { m = "Metal", lod = "fine" })
		end
	end
	-- Rust: streaks under the windows, patches low down.
	for k = 1, 11 do
		local side = if k % 2 == 0 then 1 else -1
		local ru = -half + 2 + hash(k, 11) * (L - 4)
		if side > 0 or math.abs(ru) > DOOR / 2 + 1.2 then
			local rh = 0.7 + hash(k, 12) * 1.3
			add("CarRust", "Block", ru, F + SILL - 0.1 - rh / 2, side * (W / 2 + 0.075), 0.35 + hash(k, 13) * 0.5, rh, 0.03, RUST, { m = "CorrodedMetal", t = 0.25, lod = "fine" })
		end
	end

	-- LINE ZERO on the far side, over the green line's end; its number on both.
	add("CarName", "Block", 0, F + 7.86, W / 2 + 0.12, 9.6, 0.9, 0.06, "#16342a", { ry = math.pi, text = "LINE ZERO", font = "Oswald", tc = "#f3e6c8", ts = "none", pad = 0.08 })
	add("CarNumber", "Block", 19.8, F + 5.3, -(W / 2 + 0.04), 2.2, 1.1, 0.06, STEEL_PALE, { text = "0013", font = "Oswald", tc = "#1f4a35", ts = "none", pad = 0.08 })
	add("CarNumber", "Block", 19.8, F + 5.3, W / 2 + 0.04, 2.2, 1.1, 0.06, STEEL_PALE, { ry = math.pi, text = "0013", font = "Oswald", tc = "#1f4a35", ts = "none", pad = 0.08 })

	-- The doorway: its frame, a step plate, the sliding doors stuck open either side.
	for _, s in { -1, 1 } do
		add("CarDoorPost", "Block", s * (DOOR / 2 + 0.1), F + H / 2 - 0.2, -(W / 2 - 0.2), 0.34, H, 0.7, FRAME, { m = "Metal", solid = true })
		add("CarDoor", "Block", s * (DOOR / 2 + 1.15), F + 4.05, -(W / 2 - 0.62), 1.9, 8.1, 0.2, STEEL_PALE, { m = "Metal", solid = true })
		add("CarDoorGlass", "Block", s * (DOOR / 2 + 1.15), F + 5.5, -(W / 2 - 0.74), 1.2, 2.6, 0.06, GLASS, { m = "Glass", t = 0.4, lod = "fine" })
		add("CarDoorHandle", "Block", s * (DOOR / 2 + 0.45), F + 3.6, -(W / 2 - 0.78), 0.14, 1, 0.12, "#c9a227", { m = "Metal", lod = "fine" })
	end
	add("CarDoorHead", "Block", 0, F + 8.75, -(W / 2 - 0.2), DOOR, 1.3, 0.7, STEEL, { m = "Metal", solid = true })
	add("CarStep", "Block", 0, F - 0.07, -(W / 2 + 0.2), DOOR, 0.2, 0.9, "#c9a227", { m = "DiamondPlate", solid = true })
	-- The hen ramp up to it: planks with battens, on two trestles.
	local foot = g(0, -W / 2 - 10.6)
	local rise, run = F - 0.05 - foot, 10
	local tilt = math.atan2(rise, run)
	local rampL = math.sqrt(rise * rise + run * run)
	local rv, ry = -(W / 2 + 0.6 + run / 2), foot + rise / 2 - 0.14
	for k = -1, 1 do
		add("HenRamp", "Block", k * 1.72, ry, rv, 1.66, 0.3, rampL, if k == 0 then "#9a7a52" else WOOD, { rx = -tilt, m = "WoodPlanks", solid = true })
	end
	for k = 0, 6 do
		local s = (k + 0.7) / 7.4
		add("HenBatten", "Block", 0, foot + rise * s + 0.05, -(W / 2 + 0.6 + run * (1 - s)), 5.1, 0.12, 0.26, "#6b5236", { rx = -tilt, m = "Wood", lod = "fine" })
	end
	for _, s in { -1, 1 } do
		add("RampLeg", "Block", s * 2.2, foot + rise * 0.36, -(W / 2 + 0.6 + run * 0.28), 0.34, rise * 0.72, 0.34, "#6b5236", { m = "Wood" })
	end

	-- The ends. The cab (+u): a curved windscreen pillar pair, the roller blind over it, the one big
	-- headlamp under it, a coupler. The back: a door with a window, two red lamps.
	for _, e in { -1, 1 } do
		local eu = e * (half - 0.17)
		add("CarEnd", "Block", eu, F + 1.6, 0, 0.34, 3.9, W - 0.7, STEEL, { m = "Metal", solid = true, shadow = true })
		add("CarEnd", "Block", eu, F + 8.45, 0, 0.34, 1.9, W - 0.7, STEEL, { m = "Metal", solid = true })
		for _, s in { -1, 1 } do
			add("CarEnd", "Block", eu, F + 5.5, s * (W / 2 - 1.35), 0.34, 4, 2, STEEL, { m = "Metal", solid = true })
			add("CarCorner", "Cylinder", e * (half - 0.3), F + H / 2 - 0.25, s * (W / 2 - 0.3), H + 0.4, 0.8, 0.8, STEEL_PALE, { rz = HALF_PI, m = "Metal" })
		end
		add("CarEndPillar", "Block", eu, F + 5.5, 0, 0.4, 4, 0.5, FRAME, { m = "Metal", solid = true })
		add("CarEndGlass", "Block", eu, F + 5.5, 0, 0.1, 4, 8.4, GLASS, { m = "Glass", t = 0.5, solid = true })
		for k = 0, 3 do
			add("CarEndRib", "Cylinder", e * (half + 0.01), F + 0.05 + k * 0.52, 0, W - 1, 0.24, 0.24, if k % 2 == 0 then STEEL_PALE else STEEL, { ry = HALF_PI, m = "Metal" })
		end
		add("CarEndLine", "Block", e * (half + 0.04), F + 2.65, 0, 0.08, 0.75, W - 1, LINE, {})
		add("Coupler", "Block", e * (half + 0.9), F - 1.1, 0, 2.4, 0.7, 0.9, "#4a4f52", { m = "CorrodedMetal" })
		add("CouplerHead", "Block", e * (half + 2.1), F - 1.1, 0.15, 0.7, 1.3, 1.5, "#3c4144", { m = "CorrodedMetal" })
		-- Old brick-red buffers stop it rolling: a chock of sleepers under each end.
		add("Chock", "Block", e * (half - 3.4), g(e * (half - 3.4), 0) + 0.75, -3.9, 1.2, 1.1, 1.5, "#5b4a3a", { m = "Wood" })
	end
	add("Headlamp", "Cylinder", half + 0.26, F + 2.2, 0, 0.6, 2.5, 2.5, "#c9a227", { m = "Metal" })
	add("HeadlampGlass", "Cylinder", half + 0.55, F + 2.2, 0, 0.12, 2, 2, "#fff3d0", { m = "Glass" })
	add("RollerBlindBox", "Block", half + 0.12, F + 8.35, 0, 0.3, 1.5, 7, FRAME, { m = "Metal" })
	add("RollerBlind", "Block", half + 0.3, F + 8.35, 0, 6.4, 1.1, 0.06, "#121513", { ry = -HALF_PI, text = "LINE ZERO", font = "Oswald", tc = "#ffe08a", ts = "none", glow = true, pad = 0.1 })
	for _, s in { -1, 1 } do
		add("TailLamp", "Cylinder", -half - 0.12, F + 2.65, s * 4.6, 0.3, 1, 1, "#7c1d18", { m = "Glass" })
		add("Wiper", "Block", half + 0.08, F + 4.6, s * 2.2, 0.08, 2.2, 0.1, "#1c1f20", { rx = s * 0.35, lod = "fine" })
	end

	-- ---- The roof: five long slabs bent round into a curve, ribs over it, vents, moss or snow -----
	local R = 8.6
	local cy = F + H + 2.05 - R
	for k = -3, 3 do
		local a = k * 0.245
		add("CarRoof", "Block", 0, cy + math.cos(a) * R, math.sin(a) * R, L + 0.5, 0.3, 2.2, if k % 2 == 0 then "#8f989b" else "#99a2a5", { rx = a, m = "Metal", solid = math.abs(k) <= 1, shadow = true })
		if winter and math.abs(k) <= 2 then
			add("CarRoofSnow", "Block", 0, cy + math.cos(a) * (R + 0.27), math.sin(a) * (R + 0.27), L + 0.2, 0.3, 2.24, "#f2f5f8", { rx = a, m = "Snow" })
		end
	end
	for _, s in { -1, 1 } do
		add("CarGutter", "Block", 0, F + H + 0.02, s * (W / 2 - 0.05), L + 0.5, 0.3, 0.5, FRAME, steel)
	end
	for _, e in { -1, 1 } do
		-- The end's curved top, filled in steps under the roof.
		for k, w in { 11.6, 9.4, 6 } do
			add("CarEndTop", "Block", e * (half - 0.17), F + H + 0.02 + k * 0.52 - 0.3, 0, 0.34, 0.56, w, STEEL, { m = "Metal" })
		end
	end
	for k = -2, 2 do
		add("RoofVent", "Block", k * 8.4, F + H + 2.4, 0, 2.6, 0.7, 1.7, STEEL_DARK, { m = "Metal" })
		add("RoofVentCap", "Block", k * 8.4, F + H + 2.85, 0, 3, 0.22, 2.1, if winter then "#f2f5f8" else STEEL, { m = if winter then "Snow" else "Metal" })
	end
	if not winter then
		for k = 1, 9 do
			local a = (hash(k, 21) - 0.5) * 1.1
			add("RoofMoss", "Block", -half + 3 + hash(k, 22) * (L - 6), cy + math.cos(a) * (R + 0.17), math.sin(a) * (R + 0.17), 1.4 + hash(k, 23) * 2.4, 0.12, 0.9 + hash(k, 24) * 1, "#5f7d3a", { rx = a, m = "Grass", lod = "fine" })
		end
	end

	-- ---- Inside ------------------------------------------------------------------------------------
	local ceil = F + H + 0.35
	add("CarCeiling", "Block", 0, ceil, 0, L - 0.8, 0.2, W - 1.4, CREAM, {})
	for _, u in { -15, -5, 5, 15 } do
		add("CeilingLamp", "Cylinder", u, ceil - 0.2, 0, 0.3, 1.8, 1.8, "#fff1cf", { rz = HALF_PI, m = "Glass", lamp = "#ffe2a6" })
		add("CeilingLampRim", "Cylinder", u, ceil - 0.1, 0, 0.2, 2.1, 2.1, "#c9a227", { rz = HALF_PI, m = "Metal", lod = "fine" })
	end
	-- (Two old lanterns the farmer hung for the hens light it by day too.)
	for _, u in { -11, 11 } do
		add("HenLanternHook", "Block", u, ceil - 0.6, 0.9, 0.08, 1, 0.08, "#2b2b2b", { m = "Metal", lod = "fine" })
		add("HenLantern", "Cylinder", u, ceil - 1.55, 0.9, 1, 0.75, 0.75, "#ffe7ad", { rz = HALF_PI, m = "Glass", t = 0.15, light = { range = 26, brightness = 1.1, colour = "#ffd9a0" } })
		for _, y in { -1.05, -2.08 } do
			add("HenLanternCap", "Cylinder", u, ceil + y, 0.9, 0.16, 0.9, 0.9, "#5a3a22", { rz = HALF_PI, m = "Metal" })
		end
	end
	-- Poles and grab rails, straps on them.
	for _, u in { -11, -3.9, 3.9, 11 } do
		for _, s in { -1, 1 } do
			add("CarPole", "Cylinder", u, F + H / 2, s * 3.1, H + 0.3, 0.22, 0.22, "#d3d8da", { rz = HALF_PI, m = "Metal" })
		end
	end
	for _, s in { -1, 1 } do
		add("GrabRail", "Cylinder", 0, F + 8.2, s * 3.1, 31, 0.16, 0.16, "#d3d8da", { m = "Metal", lod = "fine" })
		-- (Only by the doors: further along they hung in front of the seats' cards.)
		for _, u in { -3.3, 3.3 } do
			add("Strap", "Block", u, F + 7.7, s * 3.1, 0.14, 0.9, 0.1, "#5b3b22", { m = "Leather", lod = "fine" })
			add("StrapRing", "Cylinder", u, F + 7.05, s * 3.1, 0.12, 0.62, 0.62, CREAM, { ry = HALF_PI, lod = "fine" })
		end
	end
	-- The nine seats: a cushion, a back, a wooden end each side, their number plate.
	for i, s in LostCarriage.SEATS do
		local v = s.side * (W / 2 - T - 1.25)
		add("SeatBase", "Block", s.u, F + 0.75, v, 5, 1.5, 2.1, "#5b4634", { m = "Wood", solid = true })
		add("SeatCushion", "Block", s.u, F + 1.72, v, 4.8, 0.5, 2.2, SEAT, { m = "Fabric", solid = true })
		add("SeatBack", "Block", s.u, F + 2.75, s.side * (W / 2 - T - 0.3), 4.8, 1.7, 0.5, SEAT, { m = "Fabric" })
		add("SeatPiping", "Block", s.u, F + 1.98, v - s.side * 1.08, 4.8, 0.1, 0.1, CREAM, { lod = "fine" })
		for _, e in { -1, 1 } do
			add("SeatEnd", "Block", s.u + e * 2.5, F + 1.7, v, 0.22, 2.6, 2.3, "#7a5230", { m = "Wood" })
		end
		-- (Its number, left of the reserved card as you face it.)
		add("SeatNumber", "Block", s.u + s.side * 1.75, LostCarriage.CARD.y, s.side * (W / 2 - T - 0.08), 1.3, 1.05, 0.1, "#1f5e3b", { ry = if s.side > 0 then 0 else math.pi, text = tostring(i), font = "Oswald", tc = "#fff4da", ts = "none", pad = 0.06 })
	end
	-- Straw nests on three of them, eggs in two; hens at home.
	for k, n in { { 3, 0.7, true }, { 6, -0.9, true }, { 8, 0.8, false } } do
		local s = LostCarriage.SEATS[n[1] :: number]
		local u, v = s.u + (n[2] :: number), s.side * (W / 2 - T - 1.3)
		local y = F + 1.97
		add("Nest", "Cylinder", u, y + 0.12, v, 0.24, 1.7, 1.7, "#b8923a", { rz = HALF_PI, m = "Grass" })
		-- (Its rim: straws laid round and round, some sticking out.)
		for j = 0, 21 do
			local a = j / 22 * math.pi * 2 + hash(j, 40 + k) * 0.2
			local r = 0.78 + hash(j, 50 + k) * 0.2
			add("NestStraw", "Block", u + math.cos(a) * r, y + 0.14 + (j % 3) * 0.12, v + math.sin(a) * r, 0.09, 0.09, 0.9 + hash(j, 60 + k) * 0.5, STRAWS[j % 3 + 1], { ry = -a + (hash(j, 70 + k) - 0.5) * 0.7, rx = (hash(j, 80 + k) - 0.5) * 0.4, m = "Fabric", lod = "fine" })
		end
		if n[3] then
			for e = 1, 3 do
				local a = e * 2.1 + k
				add("Egg", "Egg", u + math.cos(a) * 0.3, y + 0.42, v + math.sin(a) * 0.3, 0.4, 0.5, 0.4, if e == 2 then "#e8c9a0" else "#fbf3e4", { lod = "fine" })
			end
		else
			FarmProps.put(out, FarmProps.henPieces("#a1683a", true), u, y + 0.1, v, math.pi)
		end
	end
	for k, h in { { -4.6, 0.6, 1.9 }, { 7.6, -0.8, -2.2 }, { 14.2, -2.1, 0.7 } } do
		FarmProps.put(out, FarmProps.henPieces(if k == 2 then "#a1683a" else "#fafafa", true), h[1], F, h[2], h[3])
	end
	-- Loose straw, a bale, a feed sack and a tin trough.
	for k = 1, 7 do
		local u, v = -18 + (k - 1) * 5.1 + hash(k, 31) * 2, (hash(k, 32) - 0.5) * 4
		for j = 1, 9 do
			local a, r = hash(j, 90 + k) * math.pi * 2, hash(j, 100 + k) * 1.1
			add("LooseStraw", "Block", u + math.cos(a) * r * 1.4, F + 0.03 + (j % 3) * 0.03, v + math.sin(a) * r, 0.07, 0.05, 0.7 + hash(j, 110 + k) * 0.8, STRAWS[j % 3 + 1], { ry = hash(j, 120 + k) * math.pi, m = "Fabric", lod = "fine" })
		end
	end
	add("StrawBale", "Block", -20.4, F + 0.95, -4.1, 3, 1.9, 2.2, STRAW, { m = "Grass", ry = 0.08, solid = true })
	add("BaleTwine", "Block", -21.1, F + 0.95, -4.1, 0.1, 1.96, 2.28, "#8a6a3a", { ry = 0.08, lod = "fine" })
	add("BaleTwine", "Block", -19.7, F + 0.95, -4.1, 0.1, 1.96, 2.28, "#8a6a3a", { ry = 0.08, lod = "fine" })
	add("FeedSack", "Egg", -20.6, F + 0.95, 4, 1.9, 2.3, 1.5, "#cdb68a", { m = "Fabric" })
	add("FeedTrough", "Block", -1.2, F + 0.3, -1.2, 3.2, 0.6, 0.9, "#8f989b", { m = "Metal", ry = 0.2 })
	add("FeedGrain", "Block", -1.2, F + 0.58, -1.2, 2.9, 0.08, 0.66, "#d8b25a", { m = "Sand", ry = 0.2, lod = "fine" })

	-- The suitcases themselves (their stickers and tags are the player's own).
	local C = LostCarriage.CASE
	for i, c in LostCarriage.CASES do
		local colour = shared("LineZero").CASES[i].colour
		local ca, sa = math.cos(c.turn), math.sin(c.turn)
		local function on(n: string, s: string, a: number, y: number, b: number, w: number, h: number, d: number, hex: string, o: { [string]: any }?)
			local q = o or {}
			q.ry = c.turn + (q.ry or 0)
			add(n, s, c.u + a * ca + b * sa, c.y + y, c.v - a * sa + b * ca, w, h, d, hex, q)
		end
		on("Suitcase", "Block", 0, C.h / 2 + 0.08, 0, C.w, C.h, C.d, colour, { m = "Leather", solid = true })
		on("SuitcaseBand", "Block", 0, C.h / 2 + 0.08, 0, C.w + 0.05, 0.1, C.d + 0.05, "#3b2a1a", { m = "Leather", lod = "fine" })
		for _, s in { -1, 1 } do
			on("SuitcaseStrap", "Block", s * 0.95, C.h / 2 + 0.08, 0, 0.2, C.h + 0.05, C.d + 0.07, "#6b4428", { m = "Leather" })
			on("SuitcaseCorner", "Block", s * (C.w / 2 - 0.12), C.h - 0.04, 0, 0.3, 0.3, C.d + 0.09, "#c9a227", { m = "Metal", lod = "fine" })
			on("SuitcaseCorner", "Block", s * (C.w / 2 - 0.12), 0.2, 0, 0.3, 0.3, C.d + 0.09, "#c9a227", { m = "Metal", lod = "fine" })
			on("SuitcaseGrip", "Block", s * 0.4, C.h + 0.22, 0, 0.12, 0.3, 0.16, "#3b2a1a", { m = "Leather", lod = "fine" })
		end
		on("SuitcaseGrip", "Block", 0, C.h + 0.38, 0, 0.92, 0.12, 0.18, "#3b2a1a", { m = "Leather", lod = "fine" })
	end

	-- The hatch's frame in the floor by the cab, and the cab's bulkhead behind it.
	local X = LostCarriage.HATCH
	for _, s in { -1, 1 } do
		add("HatchFrame", "Block", X.u, F + 0.06, X.v + s * (X.d / 2 + 0.16), X.w + 0.64, 0.14, 0.32, "#c9a227", { m = "Metal" })
		add("HatchFrame", "Block", X.u + s * (X.w / 2 + 0.16), F + 0.06, X.v, 0.32, 0.14, X.d, "#c9a227", { m = "Metal" })
	end
	add("HatchWell", "Block", X.u, F + 0.02, X.v, X.w, 0.06, X.d, "#1a1510", { m = "Wood" })
	add("CabWall", "Block", 20.4, F + H / 2, 0, 0.3, H, W - 1.3, CREAM, { solid = true })
	add("CabDoor", "Block", 20.2, F + 3.6, 0, 0.14, 7, 2.9, "#7a5230", { m = "Wood" })
	add("CabDoorGlass", "Block", 20.1, F + 5.4, 0, 0.08, 2.2, 1.9, GLASS, { m = "Glass", t = 0.2, lod = "fine" })
	add("CabDoorSign", "Block", 20.1, F + 8, 0, 3.4, 0.8, 0.08, "#16342a", { ry = HALF_PI, text = "DRIVER", font = "Oswald", tc = "#f3e6c8", ts = "none", pad = 0.1 })
	add("CabDoorKnob", "Ball", 20, F + 3.4, 1.05, 0.34, 0.34, 0.34, "#c9a227", { m = "Metal", lod = "fine" })

	-- ---- Round it: long grass against the wheels, a fence post and a sign for the hens -------------
	for k = 1, 16 do
		local side = if k % 2 == 0 then 1 else -1
		local u = -half + hash(k, 41) * L
		if side < 0 and math.abs(u) < 4.4 then
			continue
		end
		local v = side * (W / 2 - 0.6 + hash(k, 42) * 1.6)
		for b = -1, 1 do
			local h = 1 + hash(k, 43 + b) * 1.2
			add("TallGrass", "Wedge", u + b * 0.3, g(u, v) + h / 2, v, 0.12, h, 0.5, if winter then "#b9a878" else "#6f9440", { ry = hash(k, 50 + b) * 6, m = "Grass", lod = "fine" })
		end
	end
	local pu, pv = 6.4, -W / 2 - 5.4
	local py = g(pu, pv)
	add("EggSignPost", "Block", pu, py + 1.7, pv, 0.34, 3.4, 0.34, WOOD, { m = "Wood" })
	add("EggSign", "Block", pu, py + 3.1, pv - 0.24, 3.6, 1.5, 0.16, "#f3ead8", { ry = 0, m = "Wood", text = "HENS\nAT HOME", font = "LuckiestGuy", tc = "#8c3b1c", ts = "none", pad = 0.12 })
	return out
end

return LostCarriage
