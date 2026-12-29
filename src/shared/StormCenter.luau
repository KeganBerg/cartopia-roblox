--!strict
-- The Storm Center (storm chasing, Kegan's approved plan 2026-12-25): Dr. Rae's tornado lab on the
-- Farm Loop's east side (shared/Storms.CENTER says where). An old red barn fitted out as a weather
-- lab (big doors rolled open on the screens, desks, a server rack and probe pods inside), a white
-- radar dome on a steel tower, a weather mast with its wind cups and guy wires, two storm chase
-- vans with light bars and roof gear, the live NEXT TORNADO board facing the road (client/Storms
-- writes the time and rating on its screen), a road sign at the drive, lamps, sandbags, crates,
-- drums and a windsock round the lot.
--
-- Pieces in shared/FarmProps' form, drawn by client/Farmland (near, fine, mid), in a frame at the
-- lot's top (Storms.CENTER: u along the road, v away from it, the road at -v).

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		local folder = env.game:GetService("ReplicatedStorage"):WaitForChild("Shared")
		return require(folder:WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Storms = shared("Storms")
local PropDetail = shared("PropDetail")

local StormCenter = {}

export type Piece = { [string]: any }

local RED = "#2f5d8a" -- storm blue
local RED_DARK = "#244a70"
local TRIM = "#f4f1ea"
local ROOF = "#4b5563"
local ROOF_DARK = "#3a424d"
local STEEL = "#9aa3ab"
local STEEL_DARK = "#6b747c"
local ORANGE = "#ff7a1a"
local INK = "#1f2a33"
local GLASS = "#9fc4d6"
local ASPHALT = "#4a4d52"
local CONCRETE = "#a7a39b"
local SCREEN = "#1d6fa5"

StormCenter.W = Storms.CENTER_W
StormCenter.D = Storms.CENTER_D
StormCenter.TOP = 0.3 -- the lot's top over the frame
-- The lab (a barn): its middle, size, and the big doorway in its front wall (-v).
StormCenter.LAB = { u = -18, v = 18, w = 40, d = 20, h = 14, rise = 6, door = { u0 = -26, u1 = -12, h = 10.5 } }
StormCenter.TOWER = { u = 27, v = 16 } -- the radar tower
StormCenter.MAST = { u = 37, v = -10 } -- the weather mast
StormCenter.BOARD = { u = 26, v = -23, w = 18, h = 9, y = 9 } -- the NEXT TORNADO board (its screen's middle)
-- The weekly CLOSEST PROBE board (shared/Storms.BOARD_TOP rows; client/Storms writes them), by the
-- drive, facing it (-u): u, v its screen's middle, w along v.
StormCenter.PROBE_BOARD = { u = 13, v = -14, w = 14, h = 9, y = 8 }
StormCenter.VANS = { { u = -36, v = -12 }, { u = -24, v = -12 } }
StormCenter.ENTRY = { u = 0, w = 20 } -- the drive in from the road

local function add(out: { Piece }, n: string, s: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, o: { [string]: any }?)
	local p: Piece = { n = n, s = s, u = u, y = y, v = v, w = w, h = h, d = d, c = c, lod = "near" }
	if o then
		for k, x in o do
			p[k] = x
		end
	end
	table.insert(out, p)
	return p
end

-- An upright cylinder (Roblox's cylinders lie along x: stood up with rz).
local function post(out: { Piece }, n: string, u: number, y0: number, y1: number, v: number, dia: number, c: string, o: { [string]: any }?)
	local q: { [string]: any } = { rz = math.pi / 2 }
	if o then
		for k, x in o do
			q[k] = x
		end
	end
	return add(out, n, "Cylinder", u, (y0 + y1) / 2, v, y1 - y0, dia, dia, c, q)
end

-- A wall along u at v from u0 to u1, y0..y1, with holes { u0, u1, y0, y1 } cut out of it.
local function wallU(out: { Piece }, n: string, v: number, u0: number, u1: number, y0: number, y1: number, holes: { { number } }, c: string, o: { [string]: any }?)
	-- Columns between the holes' edges; each column filled where no hole is.
	local cuts = { u0, u1 }
	for _, h in holes do
		table.insert(cuts, h[1])
		table.insert(cuts, h[2])
	end
	table.sort(cuts)
	for k = 1, #cuts - 1 do
		local a, b = cuts[k], cuts[k + 1]
		if b - a > 0.01 then
			local mid = (a + b) / 2
			local spans = { { y0, y1 } }
			for _, h in holes do
				if mid > h[1] and mid < h[2] then
					local next = {}
					for _, sp in spans do
						if h[3] > sp[1] then
							table.insert(next, { sp[1], math.min(sp[2], h[3]) })
						end
						if h[4] < sp[2] then
							table.insert(next, { math.max(sp[1], h[4]), sp[2] })
						end
					end
					spans = next
				end
			end
			for _, sp in spans do
				if sp[2] - sp[1] > 0.01 then
					local q: { [string]: any } = { m = "WoodPlanks", solid = true, shadow = true }
					if o then
						for kk, x in o do
							q[kk] = x
						end
					end
					add(out, n, "Block", mid, (sp[1] + sp[2]) / 2, v, b - a, sp[2] - sp[1], 0.6, c, q)
				end
			end
		end
	end
end

-- The same along v at u (built as wallU in a turned frame: the pieces are swapped round).
local function wallV(out: { Piece }, n: string, u: number, v0: number, v1: number, y0: number, y1: number, holes: { { number } }, c: string)
	local tmp: { Piece } = {}
	wallU(tmp, n, 0, v0, v1, y0, y1, holes, c)
	for _, p in tmp do
		p.v, p.u = p.u, u
		p.w, p.d = p.d, p.w
		table.insert(out, p)
	end
end

-- A window in a wall facing -v (out = -1) or +v (out = 1) at (u, y middle) w x h: glass, a white
-- frame, a sill, a mullion and blinds half down.
local function windowU(out: { Piece }, u: number, y: number, v: number, w: number, h: number, out_: number)
	add(out, "Glass", "Block", u, y, v, w, h, 0.12, GLASS, { m = "Glass", t = 0.35 })
	local f = v + out_ * 0.36
	-- (The frame laps a hair into the opening, so no face of it lies on the wall's edges.)
	add(out, "WinFrame", "Block", u, y + h / 2 + 0.18, f, w + 0.76, 0.4, 0.3, TRIM, { m = "Wood" })
	add(out, "WinFrame", "Block", u, y - h / 2 - 0.18, f, w + 0.76, 0.4, 0.3, TRIM, { m = "Wood" })
	for _, s in { -1, 1 } do
		add(out, "WinFrame", "Block", u + s * (w / 2 + 0.18), y, f, 0.4, h, 0.3, TRIM, { m = "Wood" })
	end
	add(out, "WinFrame", "Block", u, y, f, 0.25, h, 0.2, TRIM, { m = "Wood" })
	add(out, "Sill", "Block", u, y - h / 2 - 0.5, v + out_ * 0.55, w + 1.2, 0.25, 0.7, TRIM, { m = "Wood" })
	-- Blinds inside, half down: slats.
	for k = 0, 3 do
		add(out, "Blind", "Block", u, y + h / 2 - 0.25 - k * 0.45, v - out_ * 0.3, w - 0.2, 0.08, 0.1, "#e8e4da", { m = "SmoothPlastic", lod = "fine" })
	end
end

local function windowV(out: { Piece }, u: number, y: number, v: number, w: number, h: number, out_: number)
	local tmp: { Piece } = {}
	windowU(tmp, 0, y, 0, w, h, out_)
	for _, p in tmp do
		local pu, pv = p.u, p.v
		p.u, p.v = u + pv, v + pu
		p.w, p.d = p.d, p.w
		table.insert(out, p)
	end
end

-- A storm chase van at (u, v), its nose to -v (the road): a white high-roof van with an orange
-- stripe and STORM CENTER on its sides, an orange light bar, roof rails with a radar dome or a
-- weather mast, a bull bar, mirrors, lights, wheels with rims.
local function van(out: { Piece }, u: number, v: number, kind: number)
	local W, L = 7.2, 17
	local from = #out + 1
	local y0 = StormCenter.TOP
	local wheelR = 1.5
	local bodyY0 = y0 + 1.3
	local white = "#f3f4f2"
	-- The body (rear box) and the cab's lower front.
	add(out, "VanBody", "Block", u, bodyY0 + 3.2, v + 1.5, W, 6.4, L - 3, white, { m = "SmoothPlastic", solid = true, shadow = true, lod = "both" })
	add(out, "VanNose", "Block", u, bodyY0 + 1.4, v - L / 2 + 1.5, W, 2.8, 3, white, { m = "SmoothPlastic", solid = true, shadow = true })
	-- The windscreen sloping back from the bonnet to the roof (a wedge: tall at +Z).
	add(out, "VanScreen", "Wedge", u, bodyY0 + 4.6, v - L / 2 + 2.25, W - 0.3, 3.6, 1.5, "#2c3e4a", { m = "Glass", t = 0.1 })
	add(out, "VanScreenFrame", "Wedge", u, bodyY0 + 4.6, v - L / 2 + 2.32, W, 3.6, 1.5, white, { m = "SmoothPlastic", t = 0 , su = 0, sy = -0.05 })
	-- Side windows of the cab, the stripe, the words.
	for _, s in { -1, 1 } do
		add(out, "VanWindow", "Block", u + s * (W / 2 + 0.02), bodyY0 + 4.5, v - L / 2 + 4.3, 0.1, 2, 2.6, "#2c3e4a", { m = "Glass", t = 0.1 })
		add(out, "VanStripe", "Block", u + s * (W / 2 + 0.03), bodyY0 + 2.4, v + 1.5, 0.08, 1.1, L - 3.4, ORANGE, { m = "SmoothPlastic" })
		add(out, "VanStripe", "Block", u + s * (W / 2 + 0.03), bodyY0 + 1.7, v + 1.5, 0.08, 0.2, L - 3.4, INK, { m = "SmoothPlastic" })
		-- (Lettering on a thin panel turned so its front faces out of the van's side.)
		add(out, "VanWords", "Block", u + s * 3.7, bodyY0 + 4.75, v + 3.75, 8.4, 1.4, 0.05, white, {
			m = "SmoothPlastic",
			ry = -s * math.pi / 2,
			text = "STORM CENTER",
			tc = INK,
			ts = "none",
			pad = 0.04,
		})
		add(out, "Mirror", "Block", u + s * (W / 2 + 0.5), bodyY0 + 4.2, v - L / 2 + 3.4, 0.25, 0.9, 0.6, INK, { m = "SmoothPlastic" })
		add(out, "MirrorArm", "Block", u + s * (W / 2 + 0.25), bodyY0 + 3.9, v - L / 2 + 3.4, 0.5, 0.12, 0.12, INK, { m = "Metal" })
		add(out, "Handle", "Block", u + s * (W / 2 + 0.06), bodyY0 + 3.2, v - L / 2 + 5.2, 0.1, 0.2, 0.8, INK, { m = "Metal" })
		-- The sliding door's seam.
		add(out, "Seam", "Block", u + s * (W / 2 + 0.04), bodyY0 + 3.2, v - L / 2 + 6.4, 0.05, 5.6, 0.08, "#c9ccca", { m = "SmoothPlastic" })
		-- Wheels: a tyre, its rim and hub (cylinders lie along u already).
		for _, wv in { v - L / 2 + 3.2, v + L / 2 - 3 } do
			add(out, "Tyre", "Cylinder", u + s * (W / 2 - 0.45), y0 + wheelR, wv, 1.1, wheelR * 2, wheelR * 2, "#1c1c1c", { m = "SmoothPlastic" })
			add(out, "Rim", "Cylinder", u + s * (W / 2 + 0.08), y0 + wheelR, wv, 0.12, wheelR * 1.2, wheelR * 1.2, "#b0b6bb", { m = "Metal" })
			add(out, "Hub", "Cylinder", u + s * (W / 2 + 0.16), y0 + wheelR, wv, 0.1, 0.5, 0.5, "#6b747c", { m = "Metal" })
			add(out, "Arch", "Block", u + s * (W / 2 + 0.05), bodyY0 + 0.45, wv, 0.12, 0.35, wheelR * 2 + 0.8, "#2b2f33", { m = "SmoothPlastic" })
		end
	end
	-- Front: grille, lights, bumper and bull bar, the number plate.
	local f = v - L / 2
	add(out, "Grille", "Block", u, bodyY0 + 1.5, f - 0.05, 3.6, 1.2, 0.1, "#2b2f33", { m = "Metal" })
	for _, s in { -1, 1 } do
		add(out, "Headlight", "Block", u + s * 2.6, bodyY0 + 1.7, f - 0.06, 1.2, 0.7, 0.1, "#fff6d8", { m = "Neon", t = 0.1 })
		add(out, "Indicator", "Block", u + s * 3.3, bodyY0 + 1.1, f - 0.06, 0.4, 0.4, 0.1, "#ffb347", { m = "Neon", t = 0.2 })
		add(out, "BullBar", "Block", u + s * 1.6, bodyY0 + 0.9, f - 0.75, 0.25, 1.8, 0.25, "#2b2f33", { m = "Metal" })
	end
	add(out, "Bumper", "Block", u, bodyY0 + 0.2, f - 0.3, W + 0.2, 0.7, 0.6, "#2b2f33", { m = "SmoothPlastic" })
	add(out, "BullBar", "Block", u, bodyY0 + 1.7, f - 0.75, 3.6, 0.25, 0.25, "#2b2f33", { m = "Metal" })
	add(out, "Plate", "Block", u, bodyY0 + 0.25, f - 0.62, 2.2, 0.5, 0.05, "#f7f3c9", { m = "SmoothPlastic" })
	-- Back: doors' seam, tail lights, a ladder up to the roof.
	local b = v + L / 2
	add(out, "Seam", "Block", u, bodyY0 + 3.2, b + 0.02, 0.08, 6, 0.05, "#c9ccca", { m = "SmoothPlastic" })
	for _, s in { -1, 1 } do
		add(out, "TailLight", "Block", u + s * 3.2, bodyY0 + 1.8, b + 0.03, 0.5, 1.4, 0.08, "#d32f2f", { m = "Neon", t = 0.25 })
	end
	for k = 0, 5 do
		add(out, "Rung", "Block", u + 2, bodyY0 + 0.8 + k * 1, b + 0.25, 1.4, 0.12, 0.12, "#6b747c", { m = "Metal" })
	end
	for _, s in { -1, 1 } do
		add(out, "LadderRail", "Block", u + 2 + s * 0.7, bodyY0 + 3.3, b + 0.25, 0.12, 5.6, 0.12, "#6b747c", { m = "Metal" })
	end
	-- Roof: rails, the light bar over the cab, and its gear.
	local top = bodyY0 + 6.4
	for _, s in { -1, 1 } do
		add(out, "RoofRail", "Block", u + s * (W / 2 - 0.5), top + 0.35, v + 1.5, 0.25, 0.25, L - 4, "#2b2f33", { m = "Metal" })
		for _, rv in { v - 4, v + 1.5, v + 7 } do
			add(out, "RailFoot", "Block", u + s * (W / 2 - 0.5), top + 0.12, rv, 0.3, 0.25, 0.4, "#2b2f33", { m = "Metal" })
		end
	end
	add(out, "LightBar", "Block", u, top + 0.45, v - 4.6, W - 1.2, 0.5, 1, INK, { m = "SmoothPlastic" })
	for k = -2, 2 do
		add(out, "Beacon", "Block", u + k * 1.15, top + 0.75, v - 4.6, 0.9, 0.35, 0.8, ORANGE, { m = "Neon", t = 0.15 })
	end
	if kind == 1 then
		-- A small radar dome on a plinth, and a whip aerial.
		add(out, "Plinth", "Block", u, top + 0.6, v + 4, 2.6, 0.8, 2.6, "#d8dbd9", { m = "SmoothPlastic" })
		add(out, "VanDome", "Ball", u, top + 2.2, v + 4, 2.8, 2.8, 2.8, "#ffffff", { m = "SmoothPlastic" })
		post(out, "Aerial", u - 2.6, top, top + 5, v + 7.5, 0.1, INK, { m = "Metal" })
	else
		-- A folding weather mast with its wind cups, and a spare tyre.
		post(out, "VanMast", u + 1.8, top, top + 6, v + 5, 0.3, STEEL, { m = "Metal" })
		add(out, "CupArm", "Block", u + 1.8, top + 6, v + 5, 2.2, 0.08, 0.08, STEEL, { m = "Metal" })
		add(out, "CupArm", "Block", u + 1.8, top + 6, v + 5, 0.08, 0.08, 2.2, STEEL, { m = "Metal" })
		for _, c in { { 1.1, 0 }, { -1.1, 0 }, { 0, 1.1 }, { 0, -1.1 } } do
			add(out, "Cup", "Ball", u + 1.8 + c[1], top + 6, v + 5 + c[2], 0.5, 0.5, 0.5, TRIM, { m = "SmoothPlastic" })
		end
		add(out, "SpareTyre", "Cylinder", u - 1.4, top + 0.5, v + 4, 0.9, 2.6, 2.6, "#1c1c1c", { m = "SmoothPlastic", rz = math.pi / 2 })
	end
	-- Up close all but the lettering and the roof's gear is the real van (tools/servicecars), whose
	-- roof stands a little higher.
	for i = from, #out do
		local p = out[i]
		if p.n ~= "VanWords" then
			if p.y > top + 0.55 and p.n ~= "Beacon" and p.n ~= "LightBar" then
				p.y += 0.75
			elseif p.n ~= "SpareTyre" then
				p.instead = "svc:stormvan"
			end
		end
	end
	add(out, "StormVan", "Car", u, y0, v, 1, 1, 1, white, { car = "svc:stormvan", sc = 1, ry = math.pi })
end

-- The pieces. ground(u, v): the ground's height there against the frame (0 or less: the lot is at
-- its highest ground), so the footing and the drive reach down to it. season: Catalog.SEASON.
function StormCenter.pieces(season: string?, ground: ((u: number, v: number) -> number)?): { Piece }
	local out: { Piece } = {}
	local winter = season == "winter"
	local W, D, T = StormCenter.W, StormCenter.D, StormCenter.TOP
	local function g(u: number, v: number): number
		return if ground then math.min(0, ground(u, v)) else 0
	end
	local low = 0
	for _, du in { -1, -0.5, 0, 0.5, 1 } do
		for _, dv in { -1, -0.5, 0, 0.5, 1 } do
			low = math.min(low, g(du * W / 2, dv * D / 2))
		end
	end

	-- ---- The lot ----
	local fh = T - low + 2
	add(out, "Lot", "Block", 0, T - fh / 2, 0, W, fh, D, ASPHALT, { m = "Asphalt", solid = true, lod = "both" })
	-- A concrete kerb round it, broken by the drive (a hair in from the lot's edge, so its outer
	-- face never shares the lot's).
	local E = StormCenter.ENTRY
	add(out, "Kerb", "Block", 0, T + 0.15, D / 2 - 0.45, W - 0.1, 0.5, 0.8, CONCRETE, { m = "Concrete" })
	for _, s in { -1, 1 } do
		add(out, "Kerb", "Block", s * (W / 2 - 0.45), T + 0.15, 0, 0.8, 0.5, D - 0.1, CONCRETE, { m = "Concrete" })
	end
	local l0, l1 = -W / 2 + 0.05, E.u - E.w / 2
	add(out, "Kerb", "Block", (l0 + l1) / 2, T + 0.15, -D / 2 + 0.45, l1 - l0, 0.5, 0.8, CONCRETE, { m = "Concrete" })
	local r0, r1 = E.u + E.w / 2, W / 2 - 0.05
	add(out, "Kerb", "Block", (r0 + r1) / 2, T + 0.15, -D / 2 + 0.45, r1 - r0, 0.5, 0.8, CONCRETE, { m = "Concrete" })
	-- The drive down to the road's verge, reaching down to the ground under it.
	local dg = math.min(g(E.u, -D / 2 - 3), g(E.u - E.w / 2, -D / 2 - 6), g(E.u + E.w / 2, -D / 2 - 6)) - 1
	add(out, "Drive", "Block", E.u, (T + dg) / 2, -D / 2 - 3.2, E.w, T - dg, 6.4, ASPHALT, { m = "Asphalt", solid = true })
	-- Parking bays for the vans and visitors: white lines.
	for _, bu in { -41.2, -30, -18 } do
		add(out, "Line", "Block", bu, T + 0.03, -12, 0.35, 0.06, 15, "#e9e9e2", { m = "SmoothPlastic" })
	end
	add(out, "Line", "Block", -29.6, T + 0.03, -4.5, 23.6, 0.06, 0.35, "#e9e9e2", { m = "SmoothPlastic" })
	-- A painted tornado warning symbol on the lot by the board (a triangle of stripes).
	for k = 0, 4 do
		add(out, "Paint", "Block", 14, T + 0.03, -6 + k * 1.6, 7 - k * 1.3, 0.06, 0.8, if k % 2 == 0 then "#f2c230" else INK, { m = "SmoothPlastic" })
	end

	-- ---- The lab: an old red barn turned weather lab ----
	local L = StormCenter.LAB
	local lu0, lu1 = L.u - L.w / 2, L.u + L.w / 2
	local lv0, lv1 = L.v - L.d / 2, L.v + L.d / 2
	local H = L.h
	-- From far off: one red box and its roof.
	add(out, "Lab", "Block", L.u, T + H / 2, L.v, L.w, H, L.d, RED, { m = "WoodPlanks", lod = "mid", shadow = true })
	add(out, "Roof", "Block", L.u, T + H + L.rise / 2, L.v, L.w + 1, L.rise, L.d * 0.7, ROOF, { m = "Metal", lod = "mid" })
	-- The floor and the walls: the front round its big doorway and two windows, the back with
	-- a window each side of the big screen, the ends with one each.
	add(out, "Floor", "Block", L.u, T + 0.1, L.v, L.w - 1, 0.2, L.d - 1, "#8f949a", { m = "Concrete" })
	local dr = L.door
	local wy0, wy1 = T + 4.4, T + 8.6
	wallU(out, "Wall", lv0 + 0.3, lu0, lu1, T, T + H, { { dr.u0, dr.u1, T - 1, T + dr.h }, { -35.5, -30.5, wy0, wy1 }, { -7.5, -2.5, wy0, wy1 } }, RED)
	wallU(out, "Wall", lv1 - 0.3, lu0, lu1, T, T + H, { { -35, -30, wy0, wy1 }, { -6, -1, wy0, wy1 } }, RED)
	wallV(out, "Wall", lu0 + 0.3, lv0 + 0.6, lv1 - 0.6, T, T + H, { { L.v - 2.5, L.v + 2.5, wy0, wy1 } }, RED)
	wallV(out, "Wall", lu1 - 0.3, lv0 + 0.6, lv1 - 0.6, T, T + H, { { L.v - 2.5, L.v + 2.5, wy0, wy1 } }, RED)
	local wy = (wy0 + wy1) / 2
	windowU(out, -33, wy, lv0 + 0.3, 5, wy1 - wy0, -1)
	windowU(out, -5, wy, lv0 + 0.3, 5, wy1 - wy0, -1)
	windowU(out, -32.5, wy, lv1 - 0.3, 5, wy1 - wy0, 1)
	windowU(out, -3.5, wy, lv1 - 0.3, 5, wy1 - wy0, 1)
	windowV(out, lu0 + 0.3, wy, L.v, 5, wy1 - wy0, -1)
	windowV(out, lu1 - 0.3, wy, L.v, 5, wy1 - wy0, 1)
	-- White corner boards, a white band at the eaves, X-braced trim round the doorway (a barn's).
	for _, cu in { lu0, lu1 } do
		for _, cv in { lv0, lv1 } do
			add(out, "Corner", "Block", cu, T + H / 2, cv, 0.9, H, 0.9, TRIM, { m = "Wood" })
		end
	end
	add(out, "Trim", "Block", L.u, T + H - 0.3, lv0 - 0.05, L.w, 0.6, 0.3, TRIM, { m = "Wood" })
	add(out, "Trim", "Block", L.u, T + H - 0.3, lv1 + 0.05, L.w, 0.6, 0.3, TRIM, { m = "Wood" })
	for _, s in { dr.u0, dr.u1 } do
		add(out, "DoorFrame", "Block", s, T + dr.h / 2, lv0 - 0.1, 0.8, dr.h, 0.6, TRIM, { m = "Wood" })
	end
	add(out, "DoorFrame", "Block", (dr.u0 + dr.u1) / 2, T + dr.h + 0.28, lv0 - 0.1, dr.u1 - dr.u0 + 1.6, 0.6, 0.6, TRIM, { m = "Wood" })
	-- The two big sliding doors rolled open along the front, on their track.
	add(out, "DoorTrack", "Block", (dr.u0 + dr.u1) / 2, T + dr.h + 0.95, lv0 - 0.45, dr.u1 - dr.u0 + 16, 0.35, 0.3, STEEL_DARK, { m = "Metal" })
	local half = (dr.u1 - dr.u0) / 2
	for _, s in { -1, 1 } do
		local du = if s < 0 then dr.u0 - half / 2 - 0.6 else dr.u1 + half / 2 + 0.6
		add(out, "Door", "Block", du, T + dr.h / 2 + 0.2, lv0 - 0.75, half, dr.h, 0.4, RED_DARK, { m = "WoodPlanks", solid = true })
		-- Its white Z brace: top, bottom and a diagonal.
		add(out, "Brace", "Block", du, T + dr.h - 0.4, lv0 - 1, half, 0.5, 0.15, TRIM, { m = "Wood" })
		add(out, "Brace", "Block", du, T + 0.9, lv0 - 1, half, 0.5, 0.15, TRIM, { m = "Wood" })
		add(out, "Brace", "Block", du, T + dr.h / 2 + 0.2, lv0 - 1, math.sqrt(half ^ 2 + (dr.h - 1.4) ^ 2) - 0.5, 0.5, 0.15, TRIM, { m = "Wood", rz = s * math.atan2(dr.h - 1.4, half) })
		add(out, "Roller", "Cylinder", du, T + dr.h + 0.6, lv0 - 0.75, 0.3, 0.5, 0.5, STEEL_DARK, { m = "Metal" })
	end
	-- STORM CENTER over the doorway: a board with white letters and a dark outline, held out on two
	-- arms clear of the eaves (flat on the wall, the roof's edge hid the top of its letters).
	add(out, "LabSign", "Block", (dr.u0 + dr.u1) / 2, T + dr.h + 2.85, lv0 - 1.45, 20, 2.6, 0.3, INK, { m = "SmoothPlastic", text = "STORM CENTER", pad = 0.06 })
	add(out, "SignFrame", "Block", (dr.u0 + dr.u1) / 2, T + dr.h + 2.85, lv0 - 1.35, 20.6, 3.2, 0.2, ORANGE, { m = "SmoothPlastic" })
	for _, s in { -1, 1 } do
		add(out, "SignArm", "Block", (dr.u0 + dr.u1) / 2 + s * 8.5, T + dr.h + 1.6, lv0 - 0.64, 0.3, 0.3, 1.3, STEEL_DARK, { m = "Metal" })
	end
	-- The roof: two metal slopes (the ridge along u), standing seams, the ridge cap, the gables.
	local slope = math.atan2(L.rise, L.d / 2)
	local len = math.sqrt((L.d / 2) ^ 2 + L.rise ^ 2) + 1
	for _, s in { -1, 1 } do
		local cv = L.v + s * (L.d / 2 + 1) / 2
		local cy = T + H + L.rise / 2 - 0.1
		add(out, "Roof", "Block", L.u, cy, cv, L.w + 1.6, 0.4, len, if winter then "#f4f7fa" else ROOF, {
			m = if winter then "Snow" else "Metal",
			rx = s * slope,
			solid = true,
			shadow = true,
			lod = "both",
		})
		if not winter then
			for k = 0, 9 do
				add(out, "Seam", "Block", lu0 + 2 + k * 4, cy + 0.25, cv, 0.18, 0.1, len, ROOF_DARK, { m = "Metal", rx = s * slope })
			end
		end
	end
	add(out, "Ridge", "Block", L.u, T + H + L.rise + 0.05, L.v, L.w + 1.8, 0.5, 1.2, ROOF_DARK, { m = "Metal" })
	for _, gu in { lu0 + 0.3, lu1 - 0.3 } do
		add(out, "Gable", "Wedge", gu, T + H + L.rise / 2, L.v - L.d / 4, 0.6, L.rise, L.d / 2, RED, { m = "WoodPlanks", solid = true })
		add(out, "Gable", "Wedge", gu, T + H + L.rise / 2, L.v + L.d / 4, 0.6, L.rise, L.d / 2, RED, { m = "WoodPlanks", solid = true, ry = math.pi })
		-- A round louvred vent in each gable.
		add(out, "Louvre", "Cylinder", gu + (if gu < L.u then -0.32 else 0.32), T + H + 2.2, L.v, 0.15, 2.4, 2.4, TRIM, { m = "Wood" })
	end
	-- On the roof: a satellite dish, two vents, a little cupola with a weather vane.
	local rv = L.v - L.d / 4
	local ry = T + H + L.rise / 2 + 0.3
	add(out, "DishFoot", "Block", -30, ry + 0.5, rv, 1, 1.2, 1, STEEL_DARK, { m = "Metal", rx = -slope })
	add(out, "Dish", "Cylinder", -30, ry + 2, rv - 0.6, 0.35, 4, 4, "#e6e8ea", { m = "SmoothPlastic", rz = -0.5, ry = math.pi / 2 })
	add(out, "DishArm", "Block", -30, ry + 2.3, rv - 1.5, 0.12, 0.12, 2, STEEL_DARK, { m = "Metal" })
	for _, vu in { -12, -4 } do
		post(out, "Vent", vu, ry - 0.2, ry + 1.6, rv + 1, 1.2, STEEL, { m = "Metal" })
		add(out, "VentCap", "Cylinder", vu, ry + 1.8, rv + 1, 0.3, 1.8, 1.8, STEEL_DARK, { m = "Metal", rz = math.pi / 2 })
	end
	local cup = T + H + L.rise
	add(out, "Cupola", "Block", L.u, cup + 1.4, L.v, 3, 2.8, 3, TRIM, { m = "Wood" })
	for _, s in { -1, 1 } do
		add(out, "Louvre", "Block", L.u, cup + 1.5, L.v + s * 1.52, 2.2, 1.8, 0.08, "#5a6570", { m = "Wood" })
		add(out, "CupolaRoof", "Block", L.u, cup + 3.3, L.v + s * 0.95, 3.6, 0.3, 2.3, ROOF_DARK, { m = "Metal", rx = s * 0.6 })
	end
	post(out, "VanePole", L.u, cup + 3.6, cup + 6.2, L.v, 0.15, INK, { m = "Metal" })
	add(out, "Vane", "Block", L.u + 0.4, cup + 5.7, L.v, 2.4, 0.5, 0.08, INK, { m = "Metal" })
	add(out, "Arrow", "Wedge", L.u - 1.1, cup + 5.7, L.v, 0.08, 0.6, 0.7, INK, { m = "Metal", ry = math.pi / 2 })
	-- Lamps over the door and on the corners, lit at night.
	for _, lu in { dr.u0 - 1.6, dr.u1 + 1.6 } do
		add(out, "LampArm", "Block", lu, T + dr.h + 0.9, lv0 - 0.8, 0.2, 0.2, 1.2, INK, { m = "Metal" })
		add(out, "LampShade", "Cylinder", lu, T + dr.h + 0.6, lv0 - 1.4, 0.5, 1.1, 1.1, INK, { m = "Metal", rz = math.pi / 2 })
		add(out, "Lantern", "Ball", lu, T + dr.h + 0.25, lv0 - 1.4, 0.6, 0.6, 0.6, "#ffe0a3", { m = "Neon", t = 0.1, lamp = "#ffcc80" })
	end

	-- Inside: the desks of screens along the back wall, a big radar screen, a server rack, the
	-- probe pods on their rack, a workbench, ceiling lamps.
	local bv = lv1 - 2.2
	for k = 0, 2 do
		local du = -31 + k * 6.5
		add(out, "Desk", "Block", du, T + 2.6, bv, 5.6, 0.25, 2.6, "#d9d4c7", { m = "Wood" })
		for _, s in { -1, 1 } do
			add(out, "DeskLeg", "Block", du + s * 2.5, T + 1.3, bv, 0.25, 2.5, 2.2, STEEL_DARK, { m = "Metal" })
		end
		for _, m in { -1.4, 1.4 } do
			add(out, "Monitor", "Block", du + m, T + 3.9, bv + 0.6, 2.4, 1.6, 0.15, INK, { m = "SmoothPlastic" })
			add(out, "Screen", "Block", du + m, T + 3.9, bv + 0.5, 2.2, 1.4, 0.05, if m < 0 then SCREEN else "#2e8b57", { m = "Neon", t = 0.25 })
			add(out, "MonitorFoot", "Block", du + m, T + 2.95, bv + 0.6, 0.5, 0.5, 0.4, INK, { m = "SmoothPlastic", lod = "fine" })
		end
		add(out, "Keyboard", "Block", du, T + 2.78, bv - 0.5, 2, 0.1, 0.7, "#2b2f33", { m = "SmoothPlastic", lod = "fine" })
		add(out, "Chair", "Block", du, T + 1.7, bv - 2.2, 1.8, 0.3, 1.8, INK, { m = "Fabric", lod = "fine" })
		add(out, "ChairBack", "Block", du, T + 2.9, bv - 3.05, 1.8, 2.2, 0.25, INK, { m = "Fabric", lod = "fine" })
		post(out, "ChairLegs", du, T, T + 1.55, bv - 2.2, 0.3, STEEL_DARK, { m = "Metal", lod = "fine" })
		add(out, "Mug", "Cylinder", du + 2.2, T + 3, bv - 0.6, 0.5, 0.4, 0.4, ORANGE, { m = "SmoothPlastic", rz = math.pi / 2, lod = "fine" })
	end
	-- The big radar screen on the back wall: a dark panel with a green sweep and a red hook echo.
	add(out, "WallScreen", "Block", -18, T + 8.6, lv1 - 0.75, 9, 5, 0.3, INK, { m = "SmoothPlastic" })
	add(out, "RadarFace", "Block", -18, T + 8.6, lv1 - 0.92, 8.4, 4.4, 0.05, "#0c2a1c", { m = "Neon", t = 0.2 })
	add(out, "RadarRing", "Cylinder", -18, T + 8.6, lv1 - 0.96, 0.04, 3.8, 3.8, "#1f8a4c", { m = "Neon", ry = math.pi / 2, t = 0.5 })
	add(out, "RadarRing", "Cylinder", -18, T + 8.6, lv1 - 0.98, 0.04, 2, 2, "#0c2a1c", { m = "Neon", ry = math.pi / 2, t = 0.2 })
	add(out, "Sweep", "Block", -17.05, T + 8.6, lv1 - 1, 1.9, 0.08, 0.04, "#7dffb0", { m = "Neon", rz = 0.5 })
	add(out, "Echo", "Ball", -16.8, T + 8.2, lv1 - 1.02, 0.7, 0.7, 0.1, "#ff4a3a", { m = "Neon" })
	add(out, "Echo", "Ball", -17.3, T + 8.5, lv1 - 1.01, 1, 0.9, 0.1, "#ffb020", { m = "Neon" })
	-- The server rack.
	add(out, "Rack", "Block", -2.5, T + 3.6, bv + 0.3, 2.6, 7, 2.6, "#1c2329", { m = "Metal", solid = true })
	for k = 0, 5 do
		add(out, "RackLight", "Block", -2.5, T + 1.2 + k * 1.05, bv - 1.02, 2, 0.12, 0.05, if k % 2 == 0 then "#3ad17a" else "#38b6ff", { m = "Neon", t = 0.2 })
	end
	-- The probe pods: squat orange discs with a dark dome, on a steel rack by the doorway.
	local pu, pv = -9, lv0 + 3
	for _, py in { T + 0.4, T + 2.6 } do
		add(out, "Shelf", "Block", pu, py, pv, 5.6, 0.2, 2.4, STEEL, { m = "Metal" })
		for k = -1, 1 do
			add(out, "Probe", "Cylinder", pu + k * 1.8, py + 0.55, pv, 0.7, 1.5, 1.5, ORANGE, { m = "SmoothPlastic", rz = math.pi / 2 })
			add(out, "ProbeDome", "Ball", pu + k * 1.8, py + 1, pv, 0.9, 0.5, 0.9, INK, { m = "SmoothPlastic" })
		end
	end
	for _, s in { -1, 1 } do
		add(out, "ShelfPost", "Block", pu + s * 2.75, T + 2, pv, 0.2, 4, 2.2, STEEL_DARK, { m = "Metal" })
	end
	-- A workbench along the -u end with tools on a board.
	add(out, "Worktop", "Block", lu0 + 2, T + 3, L.v + 4, 2.4, 0.3, 6, "#a77b4f", { m = "Wood" })
	for _, s in { -1, 1 } do
		add(out, "BenchLegs", "Block", lu0 + 2, T + 1.45, L.v + 4 + s * 2.7, 2.2, 2.9, 0.3, STEEL_DARK, { m = "Metal" })
	end
	add(out, "ToolBoard", "Block", lu0 + 0.75, T + 5.5, L.v + 4, 0.15, 3, 6, "#c9b38f", { m = "Wood" })
	for k = 0, 3 do
		add(out, "Tool", "Block", lu0 + 0.9, T + 5.6, L.v + 1.9 + k * 1.4, 0.15, 1.6, 0.25, if k % 2 == 0 then "#c62828" else "#37474f", { m = "Metal", lod = "fine" })
	end
	for k = 0, 2 do
		local lu = lu0 + 7 + k * 13
		-- A tie beam across the barn from wall to wall, the lamp hanging from it.
		add(out, "TieBeam", "Block", lu, T + H - 0.25, L.v, 0.6, 0.5, L.d - 1, "#6b4a2f", { m = "Wood" })
		add(out, "CeilingLamp", "Block", lu, T + H - 1.2, L.v, 4, 0.25, 0.8, "#fff4dc", { m = "Neon", t = 0.1, lamp = "#ffe8c2" })
		add(out, "LampCord", "Block", lu, T + H - 0.6, L.v, 0.08, 1.1, 0.08, INK, { m = "Metal" })
	end

	-- ---- The glass-front lab annex on the barn's +u end: a map table and a coffee corner ----
	do
		local a0, a1, b0, b1, ah = lu1, lu1 + 11, 10, 26, 9
		local au, av = (a0 + a1) / 2, (b0 + b1) / 2
		add(out, "Annex", "Block", au, T + ah / 2, av, a1 - a0, ah, b1 - b0, "#dfe3e6", { m = "SmoothPlastic", lod = "mid" })
		add(out, "Floor", "Block", au, T + 0.1, av, a1 - a0 - 0.6, 0.2, b1 - b0 - 0.6, "#c9c4bb", { m = "Concrete" })
		-- Back wall (white panels) and a flat roof with a deep fascia.
		add(out, "Wall", "Block", au, T + ah / 2, b1 - 0.3, a1 - a0, ah, 0.6, "#e9ecee", { m = "SmoothPlastic", solid = true, shadow = true })
		-- (Its -u end tucked into the barn's wall.)
		add(out, "Roof", "Block", au + 0.1, T + ah + 0.3, av, a1 - a0 + 1, 0.6, b1 - b0 + 1.2, ROOF_DARK, { m = "Metal", solid = true, shadow = true, lod = "both" })
		add(out, "Fascia", "Block", au, T + ah + 0.3, b0 - 0.6, a1 - a0 + 1.4, 1, 0.3, ORANGE, { m = "SmoothPlastic" })
		-- Glass front (-v) and side (+u) between slim dark mullions, a glass door in the front.
		add(out, "Glass", "Block", au, T + ah / 2, b0 + 0.2, a1 - a0 - 0.4, ah - 0.4, 0.15, GLASS, { m = "Glass", t = 0.45, solid = true })
		add(out, "Glass", "Block", a1 - 0.2, T + ah / 2, av, 0.15, ah - 0.4, b1 - b0 - 0.4, GLASS, { m = "Glass", t = 0.45, solid = true })
		for k = 0, 3 do
			add(out, "Mullion", "Block", a0 + 0.2 + k * (a1 - a0 - 0.4) / 3, T + ah / 2, b0 + 0.09, 0.3, ah, 0.33, INK, { m = "Metal" })
			add(out, "Mullion", "Block", a1 - 0.09, T + ah / 2, b0 + 0.2 + k * (b1 - b0 - 0.4) / 3, 0.33, ah, 0.3, INK, { m = "Metal" })
		end
		add(out, "Mullion", "Block", au, T + 3.2, b0 + 0.09, a1 - a0, 0.25, 0.33, INK, { m = "Metal" })
		add(out, "DoorGlass", "Block", au + 1.5, T + 3.6, b0 - 0.05, 2.6, 6.8, 0.1, "#b8d6e4", { m = "Glass", t = 0.3 })
		add(out, "Handle", "Block", au + 0.5, T + 3.4, b0 - 0.15, 0.12, 1.4, 0.12, STEEL, { m = "Metal" })
		-- Inside: the map table with the farmland and pins, stools, and the coffee corner.
		add(out, "Table", "Block", au - 1, T + 2.8, av + 1, 5, 0.3, 4, "#7d5a36", { m = "Wood" })
		add(out, "TableLegs", "Block", au - 1, T + 1.35, av + 1, 4, 2.7, 3, "#5d4330", { m = "Wood" })
		add(out, "Map", "Block", au - 1, T + 2.97, av + 1, 4.4, 0.05, 3.4, "#d9e8c4", { m = "SmoothPlastic" })
		for _, c in { { -2, 0.2, "#e8463a" }, { 0.2, 1.8, "#f2d43d" }, { -0.6, 2.2, "#59c96b" } } :: { { any } } do
			add(out, "Pin", "Ball", au - 1 + c[1], T + 3.15, av + c[2], 0.3, 0.3, 0.3, c[3], { m = "SmoothPlastic", lod = "fine" })
		end
		for _, s in { -1, 1 } do
			post(out, "Stool", au - 1 + s * 3.4, T, T + 2, av + 1, 1.2, INK, { m = "Fabric", lod = "fine" })
		end
		add(out, "Counter", "Block", au + 2.5, T + 1.6, b1 - 1.4, 4.5, 3.2, 1.8, "#e9e2d6", { m = "Wood" })
		add(out, "Worktop", "Block", au + 2.5, T + 3.3, b1 - 1.4, 4.8, 0.2, 2, INK, { m = "Marble" })
		add(out, "CoffeeMachine", "Block", au + 1.5, T + 4.1, b1 - 1.6, 1.2, 1.4, 1, "#2b2f33", { m = "Metal", lod = "fine" })
		add(out, "Mug", "Cylinder", au + 3, T + 3.7, b1 - 1.6, 0.6, 0.45, 0.45, ORANGE, { m = "SmoothPlastic", rz = math.pi / 2, lod = "fine" })
		add(out, "Mug", "Cylinder", au + 3.6, T + 3.7, b1 - 1.2, 0.6, 0.45, 0.45, TRIM, { m = "SmoothPlastic", rz = math.pi / 2, lod = "fine" })
		add(out, "CeilingLamp", "Block", au, T + ah - 0.4, av, 3, 0.2, 3, "#fff4dc", { m = "Neon", t = 0.1, lamp = "#ffe8c2" })
	end

	-- ---- The radar tower ----
	local R = StormCenter.TOWER
	local th = 15
	for _, a in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
		add(out, "Leg", "Block", R.u + a[1] * 3.6, T + th / 2, R.v + a[2] * 3.6, 0.6, th, 0.6, STEEL, { m = "Metal", solid = true })
		add(out, "LegFoot", "Block", R.u + a[1] * 3.6, T + 0.4, R.v + a[2] * 3.6, 1.6, 0.8, 1.6, CONCRETE, { m = "Concrete" })
	end
	-- Cross braces on each face, three bays high.
	local bay = th / 3
	local diag = math.sqrt(7.2 ^ 2 + bay ^ 2)
	local ang = math.atan2(bay, 7.2)
	for k = 0, 2 do
		local by = T + bay * (k + 0.5)
		for _, s in { -1, 1 } do
			add(out, "Brace", "Block", R.u, by, R.v + s * 3.6, diag, 0.22, 0.22, STEEL_DARK, { m = "Metal", rz = ang })
			add(out, "Brace", "Block", R.u, by, R.v + s * 3.6, diag, 0.22, 0.22, STEEL_DARK, { m = "Metal", rz = -ang })
			add(out, "Brace", "Block", R.u + s * 3.6, by, R.v, 0.22, 0.22, diag, STEEL_DARK, { m = "Metal", rx = ang })
			add(out, "Brace", "Block", R.u + s * 3.6, by, R.v, 0.22, 0.22, diag, STEEL_DARK, { m = "Metal", rx = -ang })
			add(out, "Beam", "Block", R.u, T + bay * (k + 1), R.v + s * 3.6, 7.2, 0.3, 0.3, STEEL, { m = "Metal" })
			add(out, "Beam", "Block", R.u + s * 3.6, T + bay * (k + 1), R.v, 0.3, 0.3, 7.2, STEEL, { m = "Metal" })
		end
	end
	-- A ladder up the -v face, the platform with its railing, the dome.
	for k = 0, 13 do
		add(out, "Rung", "Block", R.u, T + 1 + k * 1, R.v - 4.1, 1.4, 0.12, 0.12, STEEL_DARK, { m = "Metal" })
	end
	for _, s in { -1, 1 } do
		add(out, "LadderRail", "Block", R.u + s * 0.75, T + th / 2 + 0.8, R.v - 4.1, 0.15, th + 1.6, 0.15, STEEL_DARK, { m = "Metal" })
	end
	add(out, "Platform", "Block", R.u, T + th + 0.3, R.v, 11, 0.6, 11, STEEL_DARK, { m = "DiamondPlate", solid = true })
	for _, s in { -1, 1 } do
		add(out, "Rail", "Block", R.u, T + th + 2.2, R.v + s * 5.4, 11, 0.2, 0.2, ORANGE, { m = "Metal" })
		add(out, "Rail", "Block", R.u + s * 5.4, T + th + 2.2, R.v, 0.2, 0.2, 11, ORANGE, { m = "Metal" })
		for _, q in { -5.4, 0, 5.4 } do
			add(out, "RailPost", "Block", R.u + q, T + th + 1.3, R.v + s * 5.4, 0.2, 1.9, 0.2, ORANGE, { m = "Metal" })
			add(out, "RailPost", "Block", R.u + s * 5.4, T + th + 1.3, R.v + q, 0.2, 1.9, 0.2, ORANGE, { m = "Metal" })
		end
	end
	local dy = T + th + 0.6 + 5.6
	add(out, "Radome", "Ball", R.u, dy, R.v, 12, 12, 12, "#f6f7f8", { m = "SmoothPlastic", solid = true, shadow = true, lod = "both" })
	add(out, "RadomeBand", "Cylinder", R.u, dy - 0.2, R.v, 0.3, 12.1, 12.1, "#d6dadd", { m = "SmoothPlastic", rz = math.pi / 2 })
	add(out, "RadomeBase", "Cylinder", R.u, T + th + 1.2, R.v, 1.2, 8, 8, "#d6dadd", { m = "SmoothPlastic", rz = math.pi / 2 })
	post(out, "BeaconPole", R.u, dy + 5.9, dy + 7.2, R.v, 0.25, INK, { m = "Metal" })
	add(out, "Beacon", "Ball", R.u, dy + 7.4, R.v, 0.7, 0.7, 0.7, "#ff4a3a", { m = "Neon", lamp = "#ff4a3a" })
	-- From far off: the tower's legs as one.
	add(out, "Tower", "Block", R.u, T + th / 2, R.v, 7.2, th, 7.2, STEEL, { m = "Metal", lod = "mid", t = 0.5 })

	-- ---- The weather mast ----
	local M = StormCenter.MAST
	local mh = 60
	add(out, "MastFoot", "Block", M.u, T + 0.5, M.v, 2.4, 1, 2.4, CONCRETE, { m = "Concrete" })
	post(out, "Mast", M.u, T + 1, T + mh, M.v, 0.55, STEEL, { m = "Metal", lod = "both" })
	for k = 1, 8 do
		post(out, "Collar", M.u, T + k * 6.8 - 0.2, T + k * 6.8 + 0.3, M.v, 0.8, STEEL_DARK, { m = "Metal" })
	end
	-- Its instruments: a box with a little solar panel, the wind cups and the vane at the top.
	add(out, "Logger", "Block", M.u, T + 4, M.v - 0.75, 1.4, 1.8, 0.9, "#e6e8ea", { m = "SmoothPlastic" })
	add(out, "Solar", "Block", M.u, T + 9, M.v - 1.2, 2.4, 0.15, 1.6, "#1e3a5f", { m = "Glass", rx = -0.7 })
	add(out, "SolarArm", "Block", M.u, T + 8.8, M.v - 0.55, 0.15, 0.15, 0.8, STEEL_DARK, { m = "Metal" })
	local top = T + mh
	add(out, "CrossArm", "Block", M.u, top - 0.6, M.v, 4, 0.2, 0.2, STEEL_DARK, { m = "Metal" })
	post(out, "Spindle", M.u - 1.8, top - 0.6, top + 0.8, M.v, 0.12, STEEL_DARK, { m = "Metal" })
	for k = 0, 2 do
		local a = k * math.pi * 2 / 3
		local cu, cv = math.cos(a) * 0.8, math.sin(a) * 0.8
		add(out, "CupArm", "Block", M.u - 1.8 + cu / 2, top + 0.8, M.v + cv / 2, 0.8, 0.07, 0.07, STEEL_DARK, { m = "Metal", ry = -a })
		add(out, "Cup", "Ball", M.u - 1.8 + cu, top + 0.8, M.v + cv, 0.45, 0.45, 0.45, TRIM, { m = "SmoothPlastic" })
	end
	post(out, "VaneSpindle", M.u + 1.8, top - 0.6, top + 0.7, M.v, 0.12, STEEL_DARK, { m = "Metal" })
	add(out, "Vane", "Block", M.u + 2.3, top + 0.7, M.v, 1.8, 0.07, 0.5, TRIM, { m = "Metal" })
	add(out, "Arrow", "Wedge", M.u + 1.2, top + 0.7, M.v, 0.07, 0.6, 0.6, TRIM, { m = "Metal", ry = -math.pi / 2 })
	add(out, "Beacon", "Ball", M.u, top + 0.3, M.v, 0.6, 0.6, 0.6, "#ff4a3a", { m = "Neon", lamp = "#ff4a3a" })
	-- Three guy wires down to ground anchors.
	for k = 0, 2 do
		local a = k * math.pi * 2 / 3 + 0.4
		local au, av = M.u + math.cos(a) * 14, M.v + math.sin(a) * 14
		if math.abs(au) > W / 2 - 1 or math.abs(av) > D / 2 - 1 then
			au, av = M.u + math.cos(a) * 8, M.v + math.sin(a) * 8
		end
		add(out, "Anchor", "Block", au, T + 0.25, av, 0.8, 0.5, 0.8, CONCRETE, { m = "Concrete" })
		add(out, "GuyEnd", "Block", M.u, T + mh - 3, M.v, 0.1, 0.1, 0.1, INK, { m = "Metal", t = 1, wire = { u = au, y = T + 0.5, v = av, sag = 0.3 } })
	end
	-- Sandbags round its foot.
	for k = 0, 7 do
		local a = k * math.pi / 4
		add(out, "Sandbag", "Block", M.u + math.cos(a) * 2.2, T + 0.35, M.v + math.sin(a) * 2.2, 1.6, 0.7, 0.9, "#b9a77a", { m = "Fabric", ry = -a + math.pi / 2 })
	end

	-- ---- The NEXT TORNADO board, facing the road ----
	local B = StormCenter.BOARD
	for _, s in { -1, 1 } do
		add(out, "BoardPost", "Block", B.u + s * (B.w / 2 - 1.5), T + (B.y - B.h / 2) / 2 + 0.5, B.v + 0.5, 0.7, B.y - B.h / 2 + 0.6, 0.7, STEEL_DARK, { m = "Metal", solid = true })
		add(out, "PostFoot", "Block", B.u + s * (B.w / 2 - 1.5), T + 0.3, B.v + 0.5, 1.6, 0.6, 1.6, CONCRETE, { m = "Concrete" })
	end
	add(out, "BoardBack", "Block", B.u, T + B.y, B.v + 0.3, B.w + 1, B.h + 1.6, 0.6, INK, { m = "SmoothPlastic", solid = true, lod = "both" })
	add(out, "BoardFrame", "Block", B.u, T + B.y, B.v - 0.05, B.w + 1.2, B.h + 1.8, 0.2, ORANGE, { m = "SmoothPlastic" })
	-- The header: the screen's title, always the same.
	add(out, "BoardHead", "Block", B.u, T + B.y + B.h / 2 - 0.2, B.v - 0.18, B.w, 1.7, 0.08, INK, { m = "SmoothPlastic", text = "NEXT TORNADO", tc = "#ffd27a", pad = 0.08 })
	-- The live screen under it (client/Storms writes on it: a part of its own name).
	add(out, "StormScreen", "Block", B.u, T + B.y - 0.9, B.v - 0.17, B.w, B.h - 1.9, 0.06, "#0e1a24", { m = "SmoothPlastic" })
	-- Little hazard stripes along its foot.
	for k = 0, 8 do
		add(out, "Hazard", "Block", B.u - B.w / 2 + 1 + k * 2, T + B.y - B.h / 2 - 0.55, B.v - 0.2, 1, 0.5, 0.08, if k % 2 == 0 then "#f2c230" else INK, { m = "SmoothPlastic" })
	end

	-- ---- The CLOSEST PROBE board by the drive, facing it ----
	-- (Built facing -v as the NEXT TORNADO board, then turned a quarter round to face -u.)
	do
		local P = StormCenter.PROBE_BOARD
		local tmp: { Piece } = {}
		for _, s in { -1, 1 } do
			add(tmp, "BoardPost", "Block", s * (P.w / 2 - 1.5), T + (P.y - P.h / 2) / 2 + 0.5, 0.5, 0.7, P.y - P.h / 2 + 0.6, 0.7, STEEL_DARK, { m = "Metal", solid = true })
			add(tmp, "PostFoot", "Block", s * (P.w / 2 - 1.5), T + 0.3, 0.5, 1.6, 0.6, 1.6, CONCRETE, { m = "Concrete" })
		end
		add(tmp, "BoardBack", "Block", 0, T + P.y, 0.3, P.w + 1, P.h + 1.6, 0.6, INK, { m = "SmoothPlastic", solid = true, lod = "both" })
		add(tmp, "BoardFrame", "Block", 0, T + P.y, -0.05, P.w + 1.2, P.h + 1.8, 0.2, ORANGE, { m = "SmoothPlastic" })
		add(tmp, "BoardHead", "Block", 0, T + P.y + P.h / 2 - 0.2, -0.18, P.w, 1.7, 0.08, INK, { m = "SmoothPlastic", text = "CLOSEST PROBE", tc = "#ffd27a", pad = 0.08 })
		-- The week's rows (client/Storms writes them on it: a part of its own name).
		add(tmp, "ProbeScreen", "Block", 0, T + P.y - 0.9, -0.17, P.w, P.h - 1.9, 0.06, "#0e1a24", { m = "SmoothPlastic" })
		-- A probe pod painted on the back, yellow and black, so the board reads from the lot too.
		add(tmp, "BackBand", "Block", 0, T + P.y, 0.63, P.w - 2, 1.2, 0.06, "#f2c230", { m = "SmoothPlastic" })
		for k = 0, 6 do
			add(tmp, "Hazard", "Block", -P.w / 2 + 1 + k * 2, T + P.y - P.h / 2 - 0.55, -0.2, 1, 0.5, 0.08, if k % 2 == 0 then "#f2c230" else INK, { m = "SmoothPlastic" })
		end
		-- Turned: the board's across (x) runs along v, its front (-z) faces -u.
		for _, p in tmp do
			local a, n = p.u, p.v
			p.u, p.v = P.u + n, P.v - a
			p.ry = math.pi / 2
			table.insert(out, p)
		end
	end

	-- ---- The road sign at the drive (both sides) ----
	local su, sv = E.u + E.w / 2 + 6, -D / 2 - 2.5
	local sg = g(su, sv)
	for _, s in { -1, 1 } do
		add(out, "SignPost", "Block", su + s * 4.6, (T + sg) / 2 + 2.4, sv, 0.6, 4.8 + T - sg, 0.6, INK, { m = "Metal" })
	end
	add(out, "RoadSign", "Block", su, T + 4.6, sv, 10, 3.6, 0.4, INK, { m = "SmoothPlastic", text = "STORM\nCENTER", both = true, pad = 0.08 })
	add(out, "SignFrame", "Block", su, T + 4.6, sv, 10.6, 4.2, 0.3, ORANGE, { m = "SmoothPlastic" })
	add(out, "SignCap", "Block", su, T + 6.9, sv, 10.8, 0.3, 0.6, INK, { m = "Metal" })

	-- ---- Vans ----
	for i, vn in StormCenter.VANS do
		van(out, vn.u, vn.v, i)
	end

	-- ---- Round the lot ----
	-- Lamp posts at its corners.
	for _, c in { { -W / 2 + 2, -D / 2 + 2 }, { W / 2 - 2, -D / 2 + 2 }, { -W / 2 + 2, D / 2 - 2 }, { W / 2 - 2, D / 2 - 2 } } do
		post(out, "LampPost", c[1], T, T + 13, c[2], 0.5, INK, { m = "Metal" })
		add(out, "LampHead", "Block", c[1], T + 13.2, c[2], 1.8, 0.5, 1, INK, { m = "Metal" })
		add(out, "Lantern", "Block", c[1], T + 12.9, c[2], 1.4, 0.15, 0.7, "#fff1d6", { m = "Neon", t = 0.1, lamp = "#ffe0a3" })
	end
	-- A windsock on a pole: orange and white bands tapering out.
	local wu, wv = 14, 26
	post(out, "SockPole", wu, T, T + 11, wv, 0.3, STEEL, { m = "Metal" })
	for k = 0, 4 do
		local dia = 1.6 - k * 0.22
		add(out, "Sock", "Cylinder", wu + 0.9 + k * 0.9, T + 10.6 - k * 0.15, wv, 0.92, dia, dia, if k % 2 == 0 then ORANGE else TRIM, { m = "Fabric" })
	end
	-- Crates (with their corner posts and braces), drums, sandbags by the lab.
	local crates = {
		{ n = "Crate", s = "Block", u = 16, y = T + 1.5, v = 6, w = 3, h = 3, d = 3, c = "#a77b4f", m = "WoodPlanks", lod = "near" },
		{ n = "Crate", s = "Block", u = 19.4, y = T + 1.25, v = 6.6, w = 2.5, h = 2.5, d = 2.5, c = "#9a6f45", m = "WoodPlanks", lod = "near", ry = 0.3 },
		{ n = "Crate", s = "Block", u = 16.4, y = T + 4, v = 6.2, w = 2, h = 2, d = 2, c = "#b58a5c", m = "WoodPlanks", lod = "near", ry = -0.2 },
	}
	for _, c in crates do
		table.insert(out, c)
		for _, q in PropDetail.crateTrims(c) do
			table.insert(out, q)
		end
	end
	for k, d in { { 17, 10.5 }, { 18.8, 11.5 }, { 17.3, 12.7 } } do
		post(out, "Barrel", d[1], T, T + 3, d[2], 1.8, if k == 2 then ORANGE else "#2f6d8a", { m = "Metal" })
		post(out, "Rim", d[1], T + 0.9, T + 1.1, d[2], 1.9, STEEL_DARK, { m = "Metal" })
		post(out, "Rim", d[1], T + 2.2, T + 2.4, d[2], 1.9, STEEL_DARK, { m = "Metal" })
	end
	-- A picnic table where the chasers eat.
	local tu, tv = 33, 3
	add(out, "Table", "Block", tu, T + 2.6, tv, 6, 0.3, 2.6, "#a77b4f", { m = "WoodPlanks" })
	for _, s in { -1, 1 } do
		add(out, "Bench", "Block", tu, T + 1.5, tv + s * 2.2, 6, 0.25, 1, "#a77b4f", { m = "WoodPlanks" })
		add(out, "TableLeg", "Block", tu + s * 2.4, T + 1.3, tv, 0.3, 2.6, 4.6, "#7d5a36", { m = "Wood" })
	end
	add(out, "Mug", "Cylinder", tu + 1, T + 3, tv + 0.4, 0.5, 0.4, 0.4, TRIM, { m = "SmoothPlastic", rz = math.pi / 2, lod = "fine" })
	add(out, "Map", "Block", tu - 1, T + 2.77, tv - 0.2, 2.2, 0.04, 1.6, "#e9e2c8", { m = "SmoothPlastic", ry = 0.2, lod = "fine" })
	-- A low split-rail fence along the back.
	for k = 0, 8 do
		local fu = -W / 2 + 1 + k * (W - 2) / 8
		add(out, "Post", "Block", fu, T + 1.6, D / 2 - 1.2, 0.5, 3.2, 0.5, "#7d5a36", { m = "Wood" })
	end
	for _, fy in { T + 1.3, T + 2.6 } do
		add(out, "Rail", "Block", 0, fy, D / 2 - 1.2, W - 2, 0.35, 0.25, "#8d6a45", { m = "Wood" })
	end
	return out
end

-- Where Dr. Rae stands (world) and the way she faces (yaw: a figure faces -Z at yaw 0, turned
-- to face the road), on the lot by the lab's doorway.
function StormCenter.rae(): (number, number, number, number)
	local C = Storms.CENTER
	local x, z = Storms.centerPoint(Storms.RAE.u, Storms.RAE.v)
	-- Facing -v (the road): CFrame.lookAt toward -o.
	local yaw = math.atan2(C.ox, C.oz)
	return x, C.y + StormCenter.TOP, z, yaw
end

return StormCenter
