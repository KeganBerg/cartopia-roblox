--!strict
-- The Meridian Diamond Exchange: the Financial District's jeweller tower (Kegan's approved heist
-- plan, 2026-12-24: the third heist, a crew of 2-4, its laser hall and the vault's two keys).
--
-- By day it's a walk-in landmark: a granite forecourt with a giant cut diamond on a plinth, a glass
-- tower over a two-storey jewellery showroom (display cases full of stones, the Star of Meridian
-- under its dome, crystal chandeliers, the sales counter). Behind the showroom, shut off from it:
-- the service room by the loading dock, the laser hall, and the vault room with its diamond cage
-- and the two key switches either side of it, too far apart for one person to turn both.
--
-- Block space: a across the block, l along it, y over the street's top (shared/Metro.Y); the
-- block's middle at a = l = 0. The Exchange faces +l: Park Street (the city's +v), across from the
-- Meridian Reserve (shared/Reserve), whose boulevard stands the block's front 12 further back
-- (shared/Metro.inset). Behind it (-l) is Central Street.
--
-- Plain arithmetic, like shared/Reserve (whose piece helpers it uses): shared/Metro (the block it
-- takes), shared/Heists (the heist's spots, the lasers), the tests and the preview tools use it;
-- client/Exchange builds it from Exchange.pieces() (tag "rollup" the dock's door, "gate" the vault
-- cage's gate, "siren" the alarm lamps).

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Reserve = shared("Reserve")

local Exchange = {}

export type Piece = { [string]: any }

Exchange.NAME = "The Diamond Exchange"
Exchange.I, Exchange.J = 11, 6
Exchange.KEY = "380,6" -- shared/Metro.LANDMARKS' key ("<u line>,<j>")
Exchange.BU, Exchange.BV = 570, 11510 -- the block's middle (city u, v)
Exchange.CITY_YAW = -3 * math.pi / 4 -- shared/Metro.YAW
Exchange.YAW = Exchange.CITY_YAW -- the block frame's turn (its +l is the city's +v)
Exchange.STREET_Y = 21 -- shared/Metro.Y
Exchange.PLAZA = 0.4 -- the forecourt's top over the street (the sidewalks' height)
Exchange.P = 4 -- the podium's top: every floor inside
Exchange.LOT = 163 -- the block's edge (inside the sidewalks: shared/Metro.LOTS)
Exchange.FRONT = 151 -- ...and on Park Street's side, the boulevard's 12 further back
-- The podium (the showroom and the back rooms), outside wall lines.
Exchange.A0, Exchange.A1 = -62, 62
Exchange.L0, Exchange.L1 = -52, 72
Exchange.H = 24 -- the podium's storey (the showroom's double height)
Exchange.TOWER = { a0 = -42, a1 = 42, l0 = -32, l1 = 52, top = 210 } -- the glass tower over it
Exchange.NEAR = 760 -- the whole Exchange within this (everything but the fine detail)
Exchange.FINE = 190 -- the fine detail within this

local HALF_PI = math.pi / 2
local P = Exchange.P
local A0, A1, L0, L1 = Exchange.A0, Exchange.A1, Exchange.L0, Exchange.L1
local H = Exchange.H
local PLAZA = Exchange.PLAZA

local COS, SIN = math.cos(Exchange.CITY_YAW), math.sin(Exchange.CITY_YAW)
-- Block (a, l) to the world (x, z), and back; a height over the street to the world's.
function Exchange.toWorld(a: number, l: number): (number, number)
	local u, v = Exchange.BU + a, Exchange.BV + l
	return u * COS + v * SIN, -u * SIN + v * COS
end
function Exchange.toBlock(x: number, z: number): (number, number)
	local u, v = x * COS - z * SIN, x * SIN + z * COS
	return u - Exchange.BU, v - Exchange.BV
end
function Exchange.worldY(y: number): number
	return Exchange.STREET_Y + y
end
-- On the Exchange's block (its whole lot).
function Exchange.onBlock(x: number, z: number, margin: number?): boolean
	local a, l = Exchange.toBlock(x, z)
	local m = margin or 0
	return math.abs(a) <= Exchange.LOT + m and l >= -Exchange.LOT - m and l <= Exchange.FRONT + m
end

-- ---------------------------------------------------------------------------------------------
-- The rooms (block a, l, inside the walls) and the heist's spots.

Exchange.SHOWROOM = { a0 = -61, a1 = 61, l0 = -10, l1 = 71 }
Exchange.SERVICE = { a0 = 30, a1 = 61, l0 = -51, l1 = -12 } -- by the loading dock
Exchange.LASERS = { a0 = -13, a1 = 28, l0 = -51, l1 = -12 } -- the laser hall
Exchange.VAULT = { a0 = -61, a1 = -15, l0 = -51, l1 = -12 } -- the vault room
Exchange.CAGE = { a0 = -61, a1 = -15, l0 = -51, l1 = -31, gate0 = -46, gate1 = -30 } -- its diamond cage
Exchange.DOORS = { l0 = -34, l1 = -26, top = 10 } -- the doorways between the back rooms (in a = 29, a = -14)
Exchange.ROLLUP = { a0 = 36, a1 = 52, h = 13 } -- the dock's roll-up door in the back wall (l = L0)
Exchange.DOCK = { a0 = 33, a1 = 61, l0 = -66, l1 = -53 } -- the raised dock outside it
Exchange.VAN = { a = 46, l = -80 } -- the getaway van's middle, in the back lane
Exchange.KEYS = { { a = -24, l = -13 }, { a = -52, l = -13 } } -- the key switches (on the wall's face)

-- Which back room (a, l) is in: "service", "lasers", "vault", "cage" or "showroom"; nil outside.
function Exchange.room(a: number, l: number): string?
	if l > -51 and l < -12 then
		local C = Exchange.CAGE
		if a > C.a0 and a < C.a1 and l < C.l1 then
			return "cage"
		elseif a > -61 and a < -15 then
			return "vault"
		elseif a > -13 and a < 28 then
			return "lasers"
		elseif a > 30 and a < 61 then
			return "service"
		end
		return nil
	end
	if l > -10 and l < 71 and a > -61 and a < 61 then
		return "showroom"
	end
	return nil
end

-- ---------------------------------------------------------------------------------------------
-- The building.

local GRANITE = "#2f3135" -- the podium's black granite
local GRANITE_L = "#4a4d52"
local STONE = "#d9d4ca"
local MARBLE = "#f4f1ec"
local MARBLE_V = "#d9d2c6"
local GOLD = "#d4af37"
local GOLD_D = "#a88a2c"
local STEEL = "#8e989f"
local STEEL_D = "#5b646b"
local STEEL_L = "#c7ced3"
local GLASS = "#2c4a66"
local VELVET = "#5a1424"
local WOOD = "#3b2418"
local CONCRETE = "#a7a49e"
local DIAMOND = "#d8f4ff"

local add = Reserve.add
local wallA, wallL = Reserve.wallA, Reserve.wallL

-- A cut stone: a table, crown and pavilion (a small cylinder over a ball, slightly squashed), lit.
local function gem(out: { Piece }, a: number, y: number, l: number, r: number, c: string, tier: string?)
	add(out, "Gem", "Ball", a, y, l, r * 2, r * 1.3, r * 2, c, { m = "Glass", t = 0.15, tier = tier or "fine", glow = true })
	add(out, "GemTable", "Cylinder", a, y + r * 0.62, l, r * 0.12, r * 1.2, r * 1.2, "#ffffff", { m = "Glass", t = 0.1, rz = HALF_PI, tier = "fine" })
end

-- A jeweller's display case: a dark wood plinth with a brass kick strip, a velvet bed, three to
-- five stones and their little stands, a glass box over them on a brass frame, a price card.
local function showcase(out: { Piece }, a: number, l: number, seed: number)
	add(out, "CasePlinth", "Block", a, P + 1.7, l, 5, 3.2, 3.4, WOOD, { m = "Wood", solid = true })
	add(out, "CaseKick", "Block", a, P + 0.35, l, 5.1, 0.5, 3.5, GOLD_D, { m = "Metal" })
	add(out, "CaseVelvet", "Block", a, P + 3.38, l, 4.6, 0.16, 3, VELVET, { m = "Fabric" })
	add(out, "CaseGlass", "Block", a, P + 4.85, l, 4.8, 2.7, 3.2, "#dff3ff", { m = "Glass", t = 0.7 })
	for _, ea in { -1, 1 } do
		for _, el in { -1, 1 } do
			add(out, "CaseFrame", "Block", a + ea * 2.43, P + 4.85, l + el * 1.63, 0.1, 2.72, 0.1, GOLD, { m = "Metal" })
		end
	end
	add(out, "CaseLid", "Block", a, P + 6.24, l, 4.9, 0.08, 3.3, GOLD, { m = "Metal" })
	local colours = { DIAMOND, "#ff8fb1", "#8fd0ff", "#b5ffcf", "#ffe08a" }
	local n = 3 + seed % 3
	for k = 1, n do
		local x = a - 1.6 + (k - 1) * (3.2 / math.max(1, n - 1))
		add(out, "GemStand", "Cylinder", x, P + 3.7, l, 0.5, 0.5, 0.5, "#e9e2d3", { m = "SmoothPlastic", rz = HALF_PI, tier = "fine" })
		gem(out, x, P + 4.2, l, 0.32, colours[(seed + k) % #colours + 1])
	end
	add(out, "PriceCard", "Block", a, P + 3.6, l + 1.32, 1, 0.5, 0.05, "#f7f0dc", { m = "SmoothPlastic", rx = -0.5, tier = "fine" })
end

-- A crystal chandelier: its rod, a gold hoop, crystal drops round it and a lit middle.
local function chandelier(out: { Piece }, a: number, l: number, top: number)
	add(out, "ChandRod", "Cylinder", a, top - 1.5, l, 3, 0.3, 0.3, GOLD, { m = "Metal", rz = HALF_PI })
	add(out, "ChandHub", "Ball", a, top - 3.4, l, 1.4, 1.4, 1.4, GOLD, { m = "Metal", light = { colour = "#fff2d0", range = 26, brightness = 1.2 } })
	add(out, "ChandStem", "Cylinder", a, top - 4.8, l, 1.8, 0.24, 0.24, GOLD, { m = "Metal", rz = HALF_PI })
	for _, r in { 3.2, 2 } do
		local y = top - (if r > 3 then 4.2 else 5.4)
		for k = 0, 11 do
			local ang = k / 12 * math.pi * 2
			add(out, "ChandArm", "Block", a + math.cos(ang) * r / 2, y + 0.5, l + math.sin(ang) * r / 2, r, 0.12, 0.12, GOLD, { m = "Metal", ry = -ang, tier = if r > 3 then "near" else "fine" })
			add(out, "ChandDrop", "Ball", a + math.cos(ang) * r, y, l + math.sin(ang) * r, 0.45, 0.8, 0.45, "#eaf8ff", { m = "Glass", t = 0.2, glow = true, tier = if r > 3 then "near" else "fine" })
		end
	end
end

-- Outside: the forecourt, the steps, the giant diamond, flags, planters, lamps, the back lane and
-- its loading dock.
local function outside(out: { Piece })
	add(out, "Forecourt", "Block", 0, -0.3, -6, 326, 1.4, 314, "#cfc9bd", { m = "Pavement", solid = true, tier = "far" })
	-- A black granite band across the front, the steps up to the doors.
	add(out, "PlazaBand", "Block", 0, PLAZA + 0.03, 112, 300, 0.06, 6, GRANITE_L, { m = "Granite" })
	for k = 1, 3 do
		local top = PLAZA + (P - PLAZA) * k / 3
		add(out, "Step", "Block", 0, (PLAZA + top) / 2, L1 + 2.1 + (3 - k) * 2.2, 36 - k * 2, top - PLAZA, 2.2, STONE, { m = "Granite", solid = true })
	end
	-- (The doorway's threshold, under the front wall's gap.)
	add(out, "Threshold", "Block", 0, (PLAZA + P) / 2, L1 + 0.5, 18, P - PLAZA, 1, STONE, { m = "Granite", solid = true })
	for _, e in { -1, 1 } do
		add(out, "StepPost", "Cylinder", e * 11, P + 0.9, L1 + 2.1, 1.8, 0.5, 0.5, GOLD, { m = "Metal", rz = HALF_PI })
		add(out, "StepPostTop", "Ball", e * 11, P + 2, L1 + 2.1, 0.7, 0.7, 0.7, GOLD, { m = "Metal", tier = "fine" })
	end
	-- The giant cut diamond on its plinth: the Exchange's sign, lit at night.
	add(out, "DiamondPlinth", "Block", 0, PLAZA + 1.5, 112, 14, 3, 14, GRANITE, { m = "Granite", solid = true })
	add(out, "DiamondPlinthTop", "Block", 0, PLAZA + 3.1, 112, 12, 0.2, 12, GOLD_D, { m = "Metal" })
	add(out, "DiamondPlaque", "Block", 0, PLAZA + 1.5, 119.03, 9, 1.2, 0.06, GOLD, { m = "Metal", text = "THE DIAMOND EXCHANGE", tc = "#1b1b1b", ts = "none", font = "Garamond", pad = 0.08, tier = "fine", ry = math.pi })
	add(out, "Diamond", "Block", 0, PLAZA + 10.2, 112, 8.5, 8.5, 8.5, DIAMOND, { m = "Glass", t = 0.25, rx = 0.6155, rz = math.pi / 4, glow = true, light = { colour = "#bfe9ff", range = 30, brightness = 1.4 } })
	add(out, "DiamondCore", "Ball", 0, PLAZA + 10.2, 112, 3.2, 3.2, 3.2, "#ffffff", { m = "Neon", t = 0.3 })
	-- Flags, planters, lamps and benches.
	for _, at in { { -40, 138 }, { 40, 138 } } do
		Reserve.flag(out, at[1], at[2], { "#14253f", DIAMOND, "#14253f" })
	end
	for _, at in { { -96, 124 }, { 96, 124 }, { -96, 70 }, { 96, 70 }, { -96, 16 }, { 96, 16 } } do
		Reserve.planter(out, at[1], at[2], PLAZA)
	end
	for _, e in { -1, 1 } do
		Reserve.bench(out, e * 30, 98, PLAZA, -1)
		Reserve.lamp(out, e * 120, 140, PLAZA)
		Reserve.lamp(out, e * 120, 60, PLAZA)
		Reserve.lamp(out, e * 80, -100, PLAZA)
	end
	-- The back lane: its asphalt, lines, the raised loading dock with its bumpers and steps.
	add(out, "Lane", "Block", 0, PLAZA + 0.03, -95, 300, 0.06, 40, "#3a3b3d", { m = "Asphalt" })
	for k = -7, 7 do
		add(out, "LaneLine", "Block", k * 18, PLAZA + 0.07, -95, 8, 0.02, 0.5, "#f2f2f2", { m = "SmoothPlastic", tier = "fine" })
	end
	local D = Exchange.DOCK
	add(out, "Dock", "Block", (D.a0 + D.a1) / 2, (PLAZA + P) / 2, (D.l0 + D.l1) / 2, D.a1 - D.a0, P - PLAZA, D.l1 - D.l0, CONCRETE, { m = "Concrete", solid = true })
	add(out, "DockEdge", "Block", (D.a0 + D.a1) / 2, P + 0.02, D.l0 + 0.4, D.a1 - D.a0, 0.04, 0.8, "#f2c200", { m = "SmoothPlastic" })
	for _, a in { 38, 44, 50, 56 } do
		add(out, "DockBumper", "Block", a, P - 1.4, D.l0 - 0.35, 1.6, 2, 0.7, "#1b1b1b", { m = "Rubber" })
	end
	for k = 1, 3 do
		local top = PLAZA + (P - PLAZA) * k / 3
		add(out, "DockStep", "Block", D.a0 - (4 - k) * 1.4 + 0.7, (PLAZA + top) / 2, D.l0 + 4, 1.4, top - PLAZA, 5, CONCRETE, { m = "Concrete", solid = true })
	end
	-- Bollards along the lane's kerb by the dock.
	for _, a in { 30, 64 } do
		add(out, "Bollard", "Cylinder", a, PLAZA + 1.6, -68, 3.2, 1, 1, "#f2c200", { m = "Metal", rz = HALF_PI })
		add(out, "BollardBand", "Cylinder", a, PLAZA + 2.4, -68, 0.4, 1.04, 1.04, "#1b1b1b", { m = "SmoothPlastic", rz = HALF_PI, tier = "fine" })
	end
end

-- The podium's shell: its floor, black granite walls with gold bands, shop windows, the entrance
-- and its canopy and name, the roof; the inside walls between the rooms.
local function shell(out: { Piece })
	add(out, "Podium", "Block", 0, (PLAZA + P) / 2, (L0 + L1) / 2, A1 - A0, P - PLAZA, L1 - L0, GRANITE, { m = "Granite", solid = true, tier = "far" })
	-- Outside walls (the entrance in the front, the roll-up door at the back).
	local R = Exchange.ROLLUP
	wallA(out, L1, A0 - 1, A1 + 1, P, P + H, GRANITE, { { -9, 9, P + 16 } }, { m = "Granite", solid = true, tier = "far" })
	wallA(out, L0, A0 - 1, A1 + 1, P, P + H, GRANITE, { { R.a0, R.a1, P + R.h } }, { m = "Granite", solid = true, tier = "far" })
	wallL(out, A0, L0 + 1, L1 - 1, P, P + H, GRANITE, nil, { m = "Granite", solid = true, tier = "far" })
	wallL(out, A1, L0 + 1, L1 - 1, P, P + H, GRANITE, nil, { m = "Granite", solid = true, tier = "far" })
	add(out, "Roof", "Block", 0, P + H + 0.75, (L0 + L1) / 2, A1 - A0 + 4, 1.5, L1 - L0 + 4, GRANITE_L, { m = "Granite", solid = true, tier = "far" })
	-- Gold bands round it: at the doors' head and under the roof.
	for _, y in { P + 17, P + H - 1 } do
		add(out, "GoldBand", "Block", 0, y, L1 + 1.1, A1 - A0 + 2.4, 0.5, 0.2, GOLD, { m = "Metal" })
		add(out, "GoldBand", "Block", 0, y, L0 - 1.1, A1 - A0 + 2.4, 0.5, 0.2, GOLD, { m = "Metal" })
		add(out, "GoldBand", "Block", A0 - 1.1, y, (L0 + L1) / 2, 0.2, 0.5, L1 - L0 + 2.4, GOLD, { m = "Metal" })
		add(out, "GoldBand", "Block", A1 + 1.1, y, (L0 + L1) / 2, 0.2, 0.5, L1 - L0 + 2.4, GOLD, { m = "Metal" })
	end
	-- The shop windows either side of the doors: tall glass in gold frames, lit from inside.
	for _, e in { -1, 1 } do
		for k = 0, 2 do
			local a = e * (18 + k * 14)
			add(out, "ShopWindow", "Block", a, P + 8.5, L1 + 1.06, 10, 12, 0.1, "#9fd6ff", { m = "Glass", t = 0.35, glow = true })
			add(out, "WindowFrame", "Block", a, P + 14.6, L1 + 1.12, 10.6, 0.4, 0.2, GOLD, { m = "Metal" })
			add(out, "WindowFrame", "Block", a, P + 2.4, L1 + 1.12, 10.6, 0.4, 0.2, GOLD, { m = "Metal" })
			for _, s in { -1, 1 } do
				add(out, "WindowFrame", "Block", a + s * 5.1, P + 8.5, L1 + 1.12, 0.4, 12.6, 0.2, GOLD, { m = "Metal" })
			end
			-- (A diamond in each window, on a stand.)
			add(out, "WindowStand", "Cylinder", a, P + 4.5, L1 + 1.6, 4, 0.5, 0.5, GOLD, { m = "Metal", rz = HALF_PI, tier = "fine" })
			gem(out, a, P + 7, L1 + 1.6, 0.9, DIAMOND)
		end
	end
	-- The other three walls: granite pilasters with gold caps, more shop windows down the showroom's
	-- length, brass wall lamps along the blank back rooms.
	local function pilaster(a: number, l: number, along: boolean)
		add(out, "Pilaster", "Block", a, P + 8.55, l, if along then 2.4 else 0.7, 15.3, if along then 0.7 else 2.4, GRANITE_L, { m = "Granite" })
		add(out, "PilasterCap", "Block", a, P + 16.35, l, if along then 2.8 else 0.9, 0.3, if along then 0.9 else 2.8, GOLD, { m = "Metal" })
		add(out, "PilasterFoot", "Block", a, P + 0.5, l, if along then 2.9 else 1, 1, if along then 1 else 2.9, GRANITE, { m = "Granite" })
	end
	local function sconce(a: number, l: number, da: number, dl: number)
		add(out, "SconcePlate", "Block", a + da * 0.1, P + 9, l + dl * 0.1, if da == 0 then 0.9 else 0.2, 3.4, if da == 0 then 0.2 else 0.9, GOLD, { m = "Metal" })
		add(out, "SconceGlow", "Cylinder", a + da * 0.6, P + 9.2, l + dl * 0.6, 2.4, 0.7, 0.7, "#fff1c9", { m = "Neon", rz = HALF_PI, lamp = "#ffd27a" })
		for _, y in { 7.85, 10.55 } do
			add(out, "SconceCap", "Cylinder", a + da * 0.6, P + y, l + dl * 0.6, 0.3, 0.9, 0.9, GOLD, { m = "Metal", rz = HALF_PI, tier = "fine" })
		end
	end
	for _, e in { -1, 1 } do
		local wall = if e < 0 then A0 else A1
		for _, l in { -49, -30, -9, 9, 27, 45, 63 } do
			pilaster(wall + e * 1.36, l, false)
		end
		for _, l in { -39.5, -19.5 } do
			sconce(wall + e * 1.05, l, e, 0)
		end
		for _, l in { 0, 18, 36, 54 } do
			add(out, "ShopWindow", "Block", wall + e * 1.06, P + 8.5, l, 0.1, 12, 10, "#9fd6ff", { m = "Glass", t = 0.35, glow = true })
			add(out, "WindowFrame", "Block", wall + e * 1.12, P + 14.6, l, 0.2, 0.4, 10.6, GOLD, { m = "Metal" })
			add(out, "WindowFrame", "Block", wall + e * 1.12, P + 2.4, l, 0.2, 0.4, 10.6, GOLD, { m = "Metal" })
			for _, s in { -1, 1 } do
				add(out, "WindowFrame", "Block", wall + e * 1.12, P + 8.5, l + s * 5.1, 0.2, 12.6, 0.4, GOLD, { m = "Metal" })
			end
			add(out, "WindowStand", "Cylinder", wall + e * 1.6, P + 4.5, l, 4, 0.5, 0.5, GOLD, { m = "Metal", rz = HALF_PI, tier = "fine" })
			gem(out, wall + e * 1.6, P + 7, l, 0.9, DIAMOND)
		end
	end
	for _, a in { -58, -38, -18, 2, 22 } do
		pilaster(a, L0 - 1.36, true)
	end
	for _, a in { -48, -28, -8, 12 } do
		sconce(a, L0 - 1.05, 0, -1)
	end
	-- The entrance: a gold frame, glass doors standing open, the canopy over them with the name.
	for _, e in { -1, 1 } do
		add(out, "DoorFrame", "Block", e * 9.3, P + 8, L1 + 1.3, 0.6, 16, 0.6, GOLD, { m = "Metal" })
		add(out, "GlassDoor", "Block", e * 7.7, P + 7.6, L1 - 2.4, 0.2, 15, 3.4, "#bfe6ff", { m = "Glass", t = 0.55 })
		add(out, "DoorPull", "Block", e * 7.55, P + 7.6, L1 - 3.5, 0.12, 5, 0.2, GOLD, { m = "Metal", tier = "fine" })
	end
	add(out, "DoorHead", "Block", 0, P + 16.3, L1 + 1.3, 19.2, 0.6, 0.6, GOLD, { m = "Metal" })
	add(out, "Canopy", "Block", 0, P + 18.5, L1 + 5, 34, 0.8, 9, GRANITE_L, { m = "Granite", solid = true })
	add(out, "CanopyEdge", "Block", 0, P + 18.5, L1 + 9.55, 34, 0.9, 0.1, GOLD, { m = "Metal" })
	add(out, "CanopyName", "Block", 0, P + 20.6, L1 + 1.3, 40, 3.2, 0.2, GRANITE, { m = "Granite", text = "DIAMOND EXCHANGE", tc = GOLD, ts = "#3a2e12", font = "Garamond", pad = 0.06, glow = true, ry = math.pi })
	for _, e in { -1, 1 } do
		add(out, "CanopyRod", "Block", e * 15, P + 20.95, L1 + 5.25, 0.3, 0.3, 9.9, GOLD, { m = "Metal", rx = 0.449 })
		add(out, "CanopyLight", "Block", e * 8, P + 18.05, L1 + 6, 2, 0.1, 2, "#fff4d6", { m = "Neon", tier = "fine" })
	end
	-- The inside walls: the showroom shut off from the back rooms; the back rooms' doorways.
	local DR = Exchange.DOORS
	wallA(out, -11, A0 + 1, A1 - 1, P, P + H, MARBLE_V, nil, { m = "Marble", solid = true })
	wallL(out, 29, L0 + 1, -12, P, P + H, "#3a3d42", { { DR.l0, DR.l1, P + DR.top } }, { m = "Concrete", solid = true })
	wallL(out, -14, L0 + 1, -12, P, P + H, "#3a3d42", { { DR.l0, DR.l1, P + DR.top } }, { m = "Concrete", solid = true })
	-- The floors: marble in the showroom, concrete in the service room, black rubber in the laser
	-- hall, steel plate in the vault room.
	add(out, "Floor", "Block", 0, P + 0.05, (-10 + 71) / 2, 122, 0.1, 81, MARBLE, { m = "Marble" })
	add(out, "Floor", "Block", 45.5, P + 0.05, -31.5, 31, 0.1, 39, CONCRETE, { m = "Concrete" })
	add(out, "Floor", "Block", 7.5, P + 0.05, -31.5, 41, 0.1, 39, "#18191c", { m = "Rubber" })
	add(out, "Floor", "Block", -38, P + 0.05, -31.5, 46, 0.1, 39, STEEL_D, { m = "DiamondPlate" })
	-- The back rooms' ceiling (the showroom's goes up to the roof).
	add(out, "Ceiling", "Block", 0, P + 16.3, -31.5, 122, 0.6, 39, "#2a2c30", { m = "Concrete", solid = true })
end

-- The glass tower over the podium: its curtain wall, gold fins, the floors' bands, the crown and
-- the lit diamond on its top.
local function tower(out: { Piece })
	local T = Exchange.TOWER
	local y0 = P + H + 1.5
	local h = T.top - y0
	local ma, ml = (T.a0 + T.a1) / 2, (T.l0 + T.l1) / 2
	local wa, wl = T.a1 - T.a0, T.l1 - T.l0
	add(out, "TowerGlass", "Block", ma, y0 + h / 2, ml, wa, h, wl, GLASS, { m = "Glass", solid = true, tier = "far" })
	-- Fins up every face, 8 apart.
	for a = T.a0 + 4, T.a1 - 4, 8 do
		for _, l in { T.l0 - 0.6, T.l1 + 0.6 } do
			add(out, "TowerFin", "Block", a, y0 + h / 2, l, 0.8, h, 1.2, GOLD_D, { m = "Metal", tier = "far" })
		end
	end
	for l = T.l0 + 4, T.l1 - 4, 8 do
		for _, a in { T.a0 - 0.6, T.a1 + 0.6 } do
			add(out, "TowerFin", "Block", a, y0 + h / 2, l, 1.2, h, 0.8, GOLD_D, { m = "Metal", tier = "far" })
		end
	end
	-- A band at every other floor (14 studs).
	for y = y0 + 14, T.top - 8, 14 do
		add(out, "TowerBand", "Block", ma, y, T.l0 - 0.3, wa, 0.6, 0.6, "#1b2a3a", { m = "Metal" })
		add(out, "TowerBand", "Block", ma, y, T.l1 + 0.3, wa, 0.6, 0.6, "#1b2a3a", { m = "Metal" })
		add(out, "TowerBand", "Block", T.a0 - 0.3, y, ml, 0.6, 0.6, wl, "#1b2a3a", { m = "Metal" })
		add(out, "TowerBand", "Block", T.a1 + 0.3, y, ml, 0.6, 0.6, wl, "#1b2a3a", { m = "Metal" })
	end
	-- The crown: a step in, its gold cap, and the diamond.
	add(out, "Crown", "Block", ma, T.top + 7, ml, wa - 20, 14, wl - 20, GLASS, { m = "Glass", solid = true, tier = "far" })
	add(out, "CrownCap", "Block", ma, T.top + 14.5, ml, wa - 18, 1, wl - 18, GOLD, { m = "Metal", tier = "far" })
	add(out, "CrownName", "Block", ma, T.top + 7, T.l1 - 9.9, 52, 5, 0.2, GLASS, { m = "Glass", text = "DIAMOND EXCHANGE", tc = "#e9f8ff", ts = "none", font = "Garamond", pad = 0.06, glow = true, ry = math.pi })
	add(out, "TopDiamond", "Block", ma, T.top + 26, ml, 12, 12, 12, DIAMOND, { m = "Glass", t = 0.2, rx = 0.6155, rz = math.pi / 4, glow = true, tier = "far", light = { colour = "#bfe9ff", range = 40, brightness = 1.6 } })
	add(out, "TopMast", "Cylinder", ma, T.top + 18, ml, 6, 0.8, 0.8, GOLD, { m = "Metal", rz = HALF_PI })
end

-- The showroom: cases of stones in rows, the Star of Meridian under its dome behind ropes, the
-- sales counter, marble columns, chandeliers, a carpet runner, palms, the logo on the back wall.
local function showroom(out: { Piece })
	local seed = 1
	for _, l in { 4, 22, 54 } do
		for _, a in { -44, -30, 30, 44 } do
			showcase(out, a, l, seed)
			seed += 1
		end
	end
	-- The Star of Meridian: a stepped plinth, the dome, the great stone on its gold claw.
	add(out, "StarPlinth", "Cylinder", 0, P + 0.6, 36, 1.2, 12, 12, GRANITE, { m = "Granite", rz = HALF_PI, solid = true })
	add(out, "StarPlinth", "Cylinder", 0, P + 2.1, 36, 1.8, 8, 8, MARBLE, { m = "Marble", rz = HALF_PI, solid = true })
	add(out, "StarRim", "Cylinder", 0, P + 3.1, 36, 0.2, 8.2, 8.2, GOLD, { m = "Metal", rz = HALF_PI })
	add(out, "StarDome", "Ball", 0, P + 5.4, 36, 6.6, 6.6, 6.6, "#e8f6ff", { m = "Glass", t = 0.75 })
	add(out, "StarClaw", "Cylinder", 0, P + 3.8, 36, 1.2, 0.8, 0.8, GOLD, { m = "Metal", rz = HALF_PI })
	add(out, "StarStone", "Block", 0, P + 5.6, 36, 2.6, 2.6, 2.6, "#cdeeff", { m = "Glass", t = 0.1, rx = 0.6155, rz = math.pi / 4, glow = true, light = { colour = "#d8f2ff", range = 14, brightness = 1 } })
	add(out, "StarCard", "Block", 0, P + 1.6, 40.04, 3, 1, 0.06, GOLD, { m = "Metal", text = "STAR OF MERIDIAN", tc = "#1b1b1b", ts = "none", font = "Garamond", pad = 0.1, tier = "fine", ry = math.pi })
	-- Ropes round it on gold posts.
	for k = 0, 7 do
		local ang = k / 8 * math.pi * 2
		local a, l = math.cos(ang) * 8, 36 + math.sin(ang) * 8
		add(out, "RopePost", "Cylinder", a, P + 1.7, l, 3.2, 0.36, 0.36, GOLD, { m = "Metal", rz = HALF_PI })
		add(out, "RopePostTop", "Ball", a, P + 3.4, l, 0.6, 0.6, 0.6, GOLD, { m = "Metal", tier = "fine" })
		local ang2 = (k + 0.5) / 8 * math.pi * 2
		add(out, "Rope", "Cylinder", math.cos(ang2) * 7.6, P + 2.8, 36 + math.sin(ang2) * 7.6, 6, 0.25, 0.25, VELVET, { m = "Fabric", ry = -(ang2 + HALF_PI) })
	end
	-- A red carpet from the doors to the Star.
	add(out, "Carpet", "Block", 0, P + 0.12, 57, 8, 0.04, 26, VELVET, { m = "Fabric" })
	add(out, "CarpetEdge", "Block", -4.1, P + 0.13, 57, 0.2, 0.04, 26, GOLD, { m = "Fabric", tier = "fine" })
	add(out, "CarpetEdge", "Block", 4.1, P + 0.13, 57, 0.2, 0.04, 26, GOLD, { m = "Fabric", tier = "fine" })
	-- The sales counter along the left wall: dark wood, a glass top over trays, stools, a till.
	add(out, "Counter", "Block", -55, P + 1.9, 30, 3.6, 3.6, 30, WOOD, { m = "Wood", solid = true })
	add(out, "CounterTop", "Block", -55, P + 3.8, 30, 4, 0.2, 30.4, "#dff3ff", { m = "Glass", t = 0.4 })
	add(out, "CounterKick", "Block", -53.15, P + 0.35, 30, 0.1, 0.5, 30, GOLD_D, { m = "Metal" })
	for k = -2, 2 do
		add(out, "CounterTray", "Block", -55, P + 3.75, 30 + k * 5.5, 2.6, 0.06, 3.6, VELVET, { m = "Fabric", tier = "fine" })
		gem(out, -55, P + 3.95, 30 + k * 5.5, 0.22, DIAMOND)
		add(out, "Stool", "Cylinder", -51, P + 1.5, 30 + k * 5.5, 3, 0.4, 0.4, GOLD, { m = "Metal", rz = HALF_PI })
		add(out, "StoolSeat", "Cylinder", -51, P + 3.1, 30 + k * 5.5, 0.4, 1.8, 1.8, VELVET, { m = "Fabric", rz = HALF_PI })
		add(out, "StoolFoot", "Cylinder", -51, P + 0.15, 30 + k * 5.5, 0.1, 1.6, 1.6, GOLD, { m = "Metal", rz = HALF_PI, tier = "fine" })
	end
	add(out, "Till", "Block", -55, P + 4.5, 16.5, 1.6, 1.2, 1.4, "#1b1d21", { m = "SmoothPlastic" })
	add(out, "TillScreen", "Block", -54.18, P + 4.7, 16.5, 0.06, 0.8, 1.1, "#4fc3f7", { m = "Neon", tier = "fine" })
	-- Marble columns with gold capitals.
	for _, at in { { -20, 12 }, { 20, 12 }, { -20, 46 }, { 20, 46 } } do
		add(out, "ColumnBase", "Block", at[1], P + 0.6, at[2], 3.6, 1.2, 3.6, GRANITE, { m = "Granite", solid = true })
		add(out, "Column", "Cylinder", at[1], P + 12, at[2], 21.6, 2.6, 2.6, MARBLE, { m = "Marble", rz = HALF_PI, solid = true })
		add(out, "ColumnCap", "Block", at[1], P + H - 1.2, at[2], 3.6, 2.4, 3.6, GOLD, { m = "Metal" })
	end
	-- Chandeliers down the middle.
	for _, l in { 14, 36, 58 } do
		chandelier(out, 0, l, P + H)
	end
	-- Palms in brass pots in the corners.
	for _, at in { { -57, 66 }, { 57, 66 }, { 57, -6 }, { -57, -6 } } do
		add(out, "Pot", "Cylinder", at[1], P + 1.4, at[2], 2.8, 3, 3, GOLD_D, { m = "Metal", rz = HALF_PI, solid = true })
		add(out, "PotSoil", "Cylinder", at[1], P + 2.84, at[2], 0.1, 2.7, 2.7, "#3e2c1e", { m = "Ground", rz = HALF_PI, tier = "fine" })
		add(out, "PalmTrunk", "Cylinder", at[1], P + 5.6, at[2], 5.6, 0.5, 0.5, "#6b4f2e", { m = "Wood", rz = HALF_PI })
		for k = 0, 5 do
			local ang = k / 6 * math.pi * 2
			add(out, "PalmLeaf", "Block", at[1] + math.cos(ang) * 1.6, P + 8.2, at[2] + math.sin(ang) * 1.6, 3.6, 0.1, 1, "#2f6b3a", { m = "Grass", ry = -ang, rz = -0.35 })
		end
	end
	-- The logo on the back wall: a gold diamond and the name under it.
	add(out, "Logo", "Block", 0, P + 13, -9.9, 4.4, 4.4, 0.2, GOLD, { m = "Metal", rz = math.pi / 4 })
	add(out, "LogoInner", "Block", 0, P + 13, -9.75, 2.6, 2.6, 0.1, DIAMOND, { m = "Glass", rz = math.pi / 4, glow = true })
	add(out, "LogoName", "Block", 0, P + 8.6, -9.88, 26, 2.2, 0.1, "#1c1e24", { m = "Marble", text = "DIAMOND EXCHANGE", tc = GOLD, ts = "none", font = "Garamond", pad = 0.08, ry = math.pi })
	-- The ceiling: cream plaster, a grid of gold ribs, a downlight over every case.
	add(out, "ShowCeiling", "Block", 0, P + H - 0.3, 30.5, 122, 0.6, 81, "#f3efe6", { m = "SmoothPlastic" })
	for a = -40, 40, 20 do
		add(out, "CeilingRib", "Block", a, P + H - 0.8, 30.5, 0.6, 0.4, 81, GOLD, { m = "Metal" })
	end
	for l = 0, 60, 20 do
		add(out, "CeilingRib", "Block", 0, P + H - 0.75, l, 122, 0.3, 0.6, GOLD, { m = "Metal" })
	end
	for _, l in { 4, 22, 54 } do
		for _, a in { -44, -30, 30, 44 } do
			add(out, "Downlight", "Cylinder", a, P + H - 0.65, l, 0.1, 1.4, 1.4, "#fff6dd", { m = "Neon", rz = HALF_PI, tier = "fine" })
		end
	end
	-- Marble on the walls inside, over the dado.
	add(out, "WallMarble", "Block", -60.95, P + 13.5, 30.5, 0.1, 18.6, 81, MARBLE, { m = "Marble" })
	add(out, "WallMarble", "Block", 60.95, P + 13.5, 30.5, 0.1, 18.6, 81, MARBLE, { m = "Marble" })
	add(out, "WallMarble", "Block", -36, P + 13.5, 70.95, 50, 18.6, 0.1, MARBLE, { m = "Marble" })
	add(out, "WallMarble", "Block", 36, P + 13.5, 70.95, 50, 18.6, 0.1, MARBLE, { m = "Marble" })
	-- Deep blue panels in gold frames between marble pilasters, a lamp on each (bare walls before).
	do
		local look = { panel = "#2f4f6e", frame = GOLD, pilaster = MARBLE_V, cap = GOLD, sconce = P + 13.5, m = "Fabric" }
		local rows = { { P + 5.6, P + 20.4 } }
		local y0, y1 = P + 3.7, P + 22.6
		for _, side in { -1, 1 } do
			local s0, s1 = if side < 0 then -60 else 15, if side < 0 then -15 else 60
			Reserve.panels(out, { axis = "l", at = side * 60.9, dir = -side, s0 = -9, s1 = 70, y0 = y0, y1 = y1, bays = 5, rows = rows }, look)
			Reserve.panels(out, { axis = "a", at = -10, dir = 1, s0 = s0, s1 = s1, y0 = y0, y1 = y1, bays = 3, rows = rows }, look)
			Reserve.panels(out, { axis = "a", at = 70.9, dir = -1, s0 = s0, s1 = s1, y0 = y0, y1 = y1, bays = 3, rows = rows }, look)
		end
	end
	-- Gold trim along the walls at the dado.
	add(out, "Dado", "Block", 0, P + 3.5, -9.9, 120, 0.3, 0.2, GOLD, { m = "Metal" })
	add(out, "Dado", "Block", -60.9, P + 3.5, 30.5, 0.2, 0.3, 79, GOLD, { m = "Metal" })
	add(out, "Dado", "Block", 60.9, P + 3.5, 30.5, 0.2, 0.3, 79, GOLD, { m = "Metal" })
end

-- The back rooms: the service room (lockers, crates, a desk and its screen, a trolley), the laser
-- hall (its emitters, the rails of the sweeping beam, hazard edges, the warning sign) and the
-- vault room (the key switches either side, the diamond cage and its gate, shelves of stone trays,
-- the sorting table, the deposit drawers).
-- The back rooms' walls lined (the bare granite showed inside): painted panels with a dado rail in
-- the service room, gunmetal panels in the laser hall, brushed steel with a gold band in the vault
-- room; ceiling vents in each, pipes and a fuse box over the service room's back wall.
local function linings(out: { Piece })
	local DR = Exchange.DOORS
	local door = { DR.l0, DR.l1, P + DR.top }
	local y0, y1 = P + 0.1, P + 16
	local R = Exchange.ROLLUP
	local service = { c = "#8c9299", low = "#4f565e", dado = P + 4, kick = "#2a2d33", trim = "#5d646b", m = "Metal", w = 5 }
	local hall = { c = "#3d444e", kick = "#16181c", trim = "#5a626c", m = "Metal", w = 4 }
	local vault = { c = "#7f878f", low = "#5f676f", dado = P + 3.4, kick = "#3a3f46", trim = GOLD_D, m = "Metal", w = 4.6 }
	local L = Reserve.lining
	-- service room (a 30..61)
	L(out, { axis = "a", at = -51, dir = 1, s0 = 30, s1 = 61, y0 = y0, y1 = y1, gaps = { { R.a0 - 0.6, R.a1 + 0.6, P + R.h } } }, service)
	L(out, { axis = "a", at = -12, dir = -1, s0 = 30, s1 = 61, y0 = y0, y1 = y1 }, service)
	L(out, { axis = "l", at = 30, dir = 1, s0 = -51 + 0.2, s1 = -12 - 0.2, y0 = y0, y1 = y1, gaps = { door } }, service)
	L(out, { axis = "l", at = 61, dir = -1, s0 = -51 + 0.2, s1 = -12 - 0.2, y0 = y0, y1 = y1 }, service)
	-- laser hall (a -13..28)
	L(out, { axis = "a", at = -51, dir = 1, s0 = -13, s1 = 28, y0 = y0, y1 = y1 }, hall)
	L(out, { axis = "a", at = -12, dir = -1, s0 = -13, s1 = 28, y0 = y0, y1 = y1 }, hall)
	L(out, { axis = "l", at = -13, dir = 1, s0 = -51 + 0.2, s1 = -12 - 0.2, y0 = y0, y1 = y1, gaps = { door } }, hall)
	L(out, { axis = "l", at = 28, dir = -1, s0 = -51 + 0.2, s1 = -12 - 0.2, y0 = y0, y1 = y1, gaps = { door } }, hall)
	-- vault room (a -61..-15): round the deposit drawers on its side wall
	L(out, { axis = "a", at = -51, dir = 1, s0 = -61, s1 = -15, y0 = y0, y1 = y1 }, vault)
	L(out, { axis = "a", at = -12, dir = -1, s0 = -61, s1 = -15, y0 = y0, y1 = y1 }, vault)
	L(out, { axis = "l", at = -61, dir = 1, s0 = -51 + 0.2, s1 = -12 - 0.2, y0 = y0, y1 = y1, gaps = { { -49.5, -33.5, P + 11.7 } } }, vault)
	L(out, { axis = "l", at = -15, dir = -1, s0 = -51 + 0.2, s1 = -12 - 0.2, y0 = y0, y1 = y1, gaps = { door } }, vault)
	-- Ceiling vents: a frame and slats.
	for _, v in { { 38, -22 }, { 54, -42 }, { 12, -20 }, { -2, -44 }, { -26, -18 }, { -50, -36 } } do
		add(out, "VentFrame", "Block", v[1], P + 15.93, v[2], 3.2, 0.14, 3.2, "#c9ced3", { m = "Metal" })
		for k = -2, 2 do
			add(out, "VentSlat", "Block", v[1], P + 15.8, v[2] + k * 0.55, 2.8, 0.12, 0.2, "#3a3f46", { m = "Metal", tier = "fine" })
		end
	end
	-- Pipes along the service room's back wall, on brackets, and the fuse box they feed.
	for k, y in { P + 14.6, P + 13.85 } do
		add(out, "Pipe", "Cylinder", 45.5, y, -50.3, 30.6, 0.5, 0.5, if k == 1 then "#b5472e" else "#6f7880", { m = "Metal", ry = 0 })
	end
	for a = 31.5, 60, 5.6 do
		add(out, "PipeBracket", "Block", a, P + 14.2, -50.55, 0.3, 1.5, 0.5, STEEL_D, { m = "Metal", tier = "fine" })
	end
	add(out, "FuseBox", "Block", 57.5, P + 6.5, -50.5, 3, 4, 0.6, "#c2c7cc", { m = "Metal", solid = true })
	add(out, "FuseDoor", "Block", 57.5, P + 6.5, -50.17, 2.6, 3.6, 0.06, "#aeb4ba", { m = "Metal" })
	add(out, "FuseHandle", "Block", 58.5, P + 6.5, -50.1, 0.15, 0.8, 0.12, "#1b1d21", { m = "Metal", tier = "fine" })
	add(out, "FuseHazard", "Block", 57.5, P + 7.7, -50.12, 1, 0.7, 0.04, "#f2c200", { m = "SmoothPlastic", tier = "fine" })
	add(out, "FuseConduit", "Block", 57.5, P + 11.2, -50.45, 0.4, 5.4, 0.4, STEEL_D, { m = "Metal" })
end

local function back(out: { Piece })
	-- The service room.
	for k = 0, 5 do
		local l = -48 + k * 2.2
		add(out, "Locker", "Block", 59.9, P + 3.8, l, 2, 7.6, 2.1, "#4a6a8a", { m = "Metal", solid = true })
		add(out, "LockerVent", "Block", 58.88, P + 6.4, l, 0.05, 0.8, 1.3, "#2f4558", { m = "Metal", tier = "fine" })
		add(out, "LockerHandle", "Block", 58.85, P + 3.8, l + 0.7, 0.1, 0.9, 0.15, STEEL_L, { m = "Metal", tier = "fine" })
	end
	Reserve.crate(out, 34, P, -48, 3)
	Reserve.crate(out, 34, P + 3, -48, 2.4, "#b58955")
	Reserve.crate(out, 37.6, P, -48.2, 2.6)
	add(out, "Desk", "Block", 52, P + 2.9, -15.2, 7, 0.3, 3, WOOD, { m = "Wood", solid = true })
	add(out, "DeskPanel", "Block", 52, P + 1.45, -13.9, 6.6, 2.6, 0.2, WOOD, { m = "Wood" })
	add(out, "DeskDrawers", "Block", 54.4, P + 1.4, -15.2, 1.8, 2.8, 2.6, WOOD, { m = "Wood", solid = true })
	add(out, "Monitor", "Block", 52, P + 4.2, -14.3, 2.6, 1.6, 0.2, "#16181c", { m = "SmoothPlastic" })
	add(out, "MonitorScreen", "Block", 52, P + 4.2, -14.42, 2.3, 1.3, 0.05, "#3a8fd0", { m = "Neon", tier = "fine" })
	add(out, "MonitorStand", "Block", 52, P + 3.3, -14.3, 0.3, 0.5, 0.3, "#16181c", { m = "SmoothPlastic" })
	add(out, "Keyboard", "Block", 52, P + 3.1, -15.6, 2, 0.1, 0.7, "#2a2d33", { m = "SmoothPlastic", tier = "fine" })
	add(out, "Chair", "Block", 52, P + 2.1, -17.8, 2, 0.4, 2, "#262a30", { m = "Fabric", solid = true })
	add(out, "ChairBack", "Block", 52, P + 3.4, -18.75, 2, 2.2, 0.3, "#262a30", { m = "Fabric" })
	add(out, "ChairColumn", "Cylinder", 52, P + 1.02, -17.8, 1.76, 0.3, 0.3, STEEL_D, { m = "Metal", rz = HALF_PI })
	add(out, "Trolley", "Block", 40, P + 1.1, -20, 4, 0.3, 2.8, STEEL_D, { m = "Metal", solid = true })
	for _, ea in { -1, 1 } do
		for _, el in { -1, 1 } do
			add(out, "TrolleyWheel", "Cylinder", 40 + ea * 1.6, P + 0.45, -20 + el * 1.1, 0.35, 0.8, 0.8, "#1b1b1b", { m = "Rubber" })
		end
	end
	add(out, "TrolleyBar", "Block", 42.1, P + 2.4, -20, 0.25, 2.6, 2.6, STEEL, { m = "Metal" })
	add(out, "Extinguisher", "Cylinder", 30.62, P + 3, -14, 2, 0.8, 0.8, "#c62828", { m = "Metal", rz = HALF_PI })
	add(out, "ExtinguisherHook", "Block", 30.35, P + 4.2, -14, 0.3, 0.6, 0.4, STEEL_D, { m = "Metal", tier = "fine" })
	add(out, "ServiceLight", "Block", 45.5, P + 15.9, -31.5, 12, 0.2, 1, "#f4f7ff", { m = "Neon", light = { colour = "#eef3ff", range = 30, brightness = 0.9 } })
	-- The hazard stripes inside the roll-up door.
	local R = Exchange.ROLLUP
	for k = 0, 7 do
		add(out, "Hazard", "Block", R.a0 + 1 + k * 2, P + 0.12, L0 + 2.2, 1, 0.04, 1.4, if k % 2 == 0 then "#f2c200" else "#1b1b1b", { m = "SmoothPlastic", tier = "fine" })
	end

	-- The laser hall: an emitter on each wall for every fixed beam, the sweeping beam's rails, a
	-- yellow edge round the floor, dim blue lights, the warning sign at the way in.
	local LH = Exchange.LASERS
	local Lasers = Exchange.lasers()
	for _, z in Lasers do
		for _, l in { LH.l0 + 0.3, LH.l1 - 0.3 } do
			if z.kind == "sweep" then
				add(out, "LaserRail", "Block", (z.a0 + z.a1) / 2, P + z.h, l, z.a1 - z.a0 + 1.6, 0.5, 0.5, STEEL_D, { m = "Metal" })
			else
				add(out, "LaserEmitter", "Block", z.a, P + z.h, l, 1, 1, 0.6, "#1b1d21", { m = "Metal" })
				add(out, "LaserLens", "Cylinder", z.a, P + z.h, l + (if l < -30 then 0.33 else -0.33), 0.06, 0.6, 0.6, "#ff2a2a", { m = "Neon", ry = HALF_PI, tier = "fine" })
			end
		end
	end
	for _, l in { LH.l0 + 0.6, LH.l1 - 0.6 } do
		add(out, "HazardEdge", "Block", (LH.a0 + LH.a1) / 2, P + 0.11, l, LH.a1 - LH.a0, 0.02, 0.6, "#f2c200", { m = "SmoothPlastic" })
	end
	for _, a in { 5, 20 } do
		add(out, "HallLight", "Block", a, P + 15.9, -31.5, 1, 0.2, 14, "#5fa8ff", { m = "Neon", light = { colour = "#5f8fff", range = 22, brightness = 0.5 } })
	end
	add(out, "LaserSign", "Block", 30.27, P + 9, -38, 4.6, 2.4, 0.1, "#f2c200", { m = "SmoothPlastic", text = "DANGER LASERS", tc = "#1b1b1b", ts = "none", font = "LuckiestGuy", pad = 0.1, ry = -HALF_PI })

	-- The vault room: the two key switches on the wall (KEY A, KEY B), the cage of bars with its
	-- gate, shelves of stone trays behind, the sorting table, the deposit drawers, a lamp.
	for k, K in Exchange.KEYS do
		local a, l = K.a, K.l - 0.7
		add(out, "KeyPillar", "Block", a, P + 2.6, l, 2.4, 5.2, 1.4, STEEL_D, { m = "Metal", solid = true })
		add(out, "KeyPanel", "Block", a, P + 4.2, l - 0.73, 1.8, 1.8, 0.06, "#1b1d21", { m = "Metal" })
		add(out, "KeySlot", "Cylinder", a, P + 4.2, l - 0.8, 0.12, 0.7, 0.7, GOLD, { m = "Metal", ry = HALF_PI })
		add(out, "KeyHead", "Block", a, P + 4.2, l - 1.05, 0.2, 0.9, 0.4, GOLD, { m = "Metal", tier = "fine" })
		add(out, "KeyLamp", "Ball", a, P + 5.5, l - 0.72, 0.4, 0.4, 0.4, "#ff3b30", { m = "Neon", tag = "keylamp" .. k })
		add(out, "KeyLabel", "Block", a, P + 3, l - 0.73, 1.8, 0.5, 0.05, "#f2c200", { m = "SmoothPlastic", text = if k == 1 then "KEY A" else "KEY B", tc = "#1b1b1b", ts = "none", font = "LuckiestGuy", pad = 0.1 })
	end
	local C = Exchange.CAGE
	for a = C.a0 + 1, C.a1 - 0.5, 1.5 do
		if a < C.gate0 - 0.3 or a > C.gate1 + 0.3 then
			add(out, "CageBar", "Cylinder", a, P + 8, C.l1, 16, 0.3, 0.3, STEEL, { m = "Metal", rz = HALF_PI })
		end
	end
	for _, y in { P + 0.3, P + 15.7 } do
		add(out, "CageRail", "Block", (C.a0 + C.a1) / 2, y, C.l1, C.a1 - C.a0, 0.6, 0.6, STEEL_D, { m = "Metal", solid = true })
	end
	for _, a in { C.gate0 - 0.4, C.gate1 + 0.4 } do
		add(out, "GatePost", "Block", a, P + 8, C.l1, 0.8, 15, 0.8, STEEL_D, { m = "Metal", solid = true })
	end
	-- The gate (tag gate: client/ExchangeHeist lifts it once both keys are turned).
	local gw = C.gate1 - C.gate0
	for a = C.gate0 + 0.6, C.gate1 - 0.5, 1.2 do
		add(out, "VaultGate", "Cylinder", a, P + 7.5, C.l1 + 0.6, 13.6, 0.3, 0.3, STEEL_L, { m = "Metal", rz = HALF_PI, tag = "gate" })
	end
	for _, y in { P + 1, P + 7.5, P + 14 } do
		add(out, "VaultGate", "Block", (C.gate0 + C.gate1) / 2, y, C.l1 + 0.6, gw, 0.5, 0.5, STEEL, { m = "Metal", tag = "gate", solid = true })
	end
	add(out, "VaultGate", "Block", (C.gate0 + C.gate1) / 2, P + 4.2, C.l1 + 0.9, 2, 2, 0.2, GOLD, { m = "Metal", tag = "gate" })
	-- (Its lock: a steel rim, a turning handle and a keyhole on the plate, toward the room.)
	add(out, "VaultGate", "Cylinder", (C.gate0 + C.gate1) / 2, P + 4.4, C.l1 + 1.05, 0.12, 1.2, 1.2, STEEL_L, { m = "Metal", tag = "gate", ry = HALF_PI })
	add(out, "VaultGate", "Block", (C.gate0 + C.gate1) / 2, P + 4.4, C.l1 + 1.15, 0.9, 0.18, 0.12, STEEL, { m = "Metal", tag = "gate" })
	add(out, "VaultGate", "Block", (C.gate0 + C.gate1) / 2, P + 3.55, C.l1 + 1.03, 0.14, 0.34, 0.06, "#1b1b1b", { m = "Metal", tag = "gate" })
	-- Shelves along the back with trays of stones.
	for k = 0, 3 do
		local a = -56 + k * 11
		for s = 0, 2 do
			local y = P + 2 + s * 3.2
			add(out, "Shelf", "Block", a, y, -49.6, 9, 0.25, 2.4, STEEL_D, { m = "Metal", solid = s == 0 })
			add(out, "Tray", "Block", a, y + 0.2, -49.6, 7.6, 0.15, 1.8, VELVET, { m = "Fabric" })
			for g = -2, 2 do
				gem(out, a + g * 1.4, y + 0.45, -49.6, 0.22, if (g + s + k) % 3 == 0 then "#ff8fb1" else DIAMOND)
			end
		end
		for _, e in { -4.4, 4.4 } do
			add(out, "ShelfPost", "Block", a + e, P + 5, -49.6, 0.25, 10, 2.4, STEEL_D, { m = "Metal" })
		end
	end
	-- The sorting table: a lamp, scales, a loupe and a pile of stones on a cloth.
	add(out, "SortTable", "Block", -22, P + 3, -44, 5, 0.3, 3, STEEL_L, { m = "Metal", solid = true })
	for _, ea in { -2.2, 2.2 } do
		for _, el in { -1.2, 1.2 } do
			add(out, "SortLeg", "Block", -22 + ea, P + 1.42, -44 + el, 0.25, 2.85, 0.25, STEEL_D, { m = "Metal" })
		end
	end
	add(out, "SortCloth", "Block", -22, P + 3.17, -44, 3, 0.04, 1.8, "#1b1b1b", { m = "Fabric" })
	for g = 0, 5 do
		gem(out, -22.8 + (g % 3) * 0.8, P + 3.32, -44.3 + math.floor(g / 3) * 0.6, 0.18, DIAMOND)
	end
	add(out, "Scale", "Block", -23.8, P + 3.35, -43.4, 1, 0.1, 1, GOLD, { m = "Metal", tier = "fine" })
	add(out, "Loupe", "Cylinder", -20.6, P + 3.25, -43.6, 0.2, 0.6, 0.6, "#1b1b1b", { m = "Metal", rz = HALF_PI, tier = "fine" })
	add(out, "SortLamp", "Block", -20.4, P + 4.6, -44.8, 0.8, 0.4, 1.4, "#2a2d33", { m = "Metal", light = { colour = "#fff4dc", range = 10, brightness = 0.8 } })
	add(out, "SortLampArm", "Block", -20.4, P + 3.9, -45.2, 0.15, 1.4, 0.15, "#2a2d33", { m = "Metal", tier = "fine" })
	-- Deposit drawers on the side wall.
	for row = 0, 4 do
		for col = 0, 5 do
			add(out, "Drawer", "Block", -60.85, P + 1.6 + row * 2.2, -48 + col * 2.6, 0.3, 2, 2.4, STEEL_L, { m = "Metal" })
			add(out, "DrawerKnob", "Cylinder", -60.62, P + 1.6 + row * 2.2, -48 + col * 2.6, 0.16, 0.36, 0.36, GOLD, { m = "Metal", ry = 0, tier = "fine" })
		end
	end
	add(out, "VaultLight", "Block", -38, P + 15.9, -24, 14, 0.2, 1, "#f4f7ff", { m = "Neon", light = { colour = "#eef3ff", range = 30, brightness = 0.9 } })
	add(out, "VaultLight", "Block", -38, P + 15.9, -42, 14, 0.2, 1, "#f4f7ff", { m = "Neon" })
	-- The alarm lamps (tag siren: they flash once the alarm's gone).
	for _, at in { { 45, -31.5 }, { 7, -31.5 }, { -38, -31.5 } } do
		add(out, "SirenBase", "Cylinder", at[1] + 6, P + 15.8, at[2] + 3, 0.4, 1.6, 1.6, "#2b2b2b", { m = "Metal", rz = HALF_PI })
		add(out, "Siren", "Cylinder", at[1] + 6, P + 15, at[2] + 3, 1.2, 1, 1, "#7a1712", { m = "Glass", rz = HALF_PI, tag = "siren" })
	end
	-- The alarm panel by the roll-up door, outside (server/HeistProps adds its prompt).
	add(out, "AlarmPanel", "Block", 56, P + 5, L0 - 1.25, 2.4, 3.2, 0.5, "#e8eaec", { m = "Metal" })
	add(out, "AlarmKeypad", "Block", 56, P + 5.4, L0 - 1.52, 1.6, 1.6, 0.05, "#1b1d21", { m = "SmoothPlastic" })
	add(out, "AlarmLed", "Ball", 56.8, P + 6.3, L0 - 1.52, 0.2, 0.2, 0.2, "#ff3b30", { m = "Neon", tier = "fine" })
	add(out, "AlarmConduit", "Block", 56, P + 10.3, L0 - 1.1, 0.3, 7.4, 0.3, STEEL_D, { m = "Metal" })
	-- The roll-up door (tag rollup: up once the panel's hacked), its housing and guides.
	local w = R.a1 - R.a0
	local mid = (R.a0 + R.a1) / 2
	for k = 0, R.h - 1 do
		add(out, "Rollup", "Block", mid, P + 0.5 + k, L0 - 0.4, w - 0.2, 0.96, 0.4, if k % 2 == 0 then "#9aa3a8" else "#8e979c", { m = "Metal", solid = true, tag = "rollup" })
	end
	add(out, "RollupHousing", "Block", mid, P + R.h + 1, L0 - 1.8, w + 1, 2, 1.6, STEEL_D, { m = "Metal" })
	for _, e in { -1, 1 } do
		add(out, "RollupGuide", "Block", mid + e * (w / 2 + 0.3), P + R.h / 2, L0 - 1.3, 0.6, R.h, 0.6, STEEL_D, { m = "Metal" })
	end
	linings(out)
end

-- The laser hall's beams (shared/Heists reads them; client/ExchangeHeist draws them). Each spans
-- the hall from wall to wall along l at height h over the floor, at a (or sweeping a0..a1):
--   low    always on, near the floor: jump over it;
--   blink  on `on` seconds, off `off` (from `phase`): go through while it's off;
--   sweep  sliding back and forth across a0..a1 every `period` seconds: slip past it.
function Exchange.lasers(): { { [string]: any } }
	return {
		{ kind = "low", a = 22, h = 1.3 },
		{ kind = "blink", a = 16, h = 3.2, on = 2.2, off = 1.6, phase = 0 },
		{ kind = "sweep", a0 = 4, a1 = 12, h = 2.4, period = 5.5 },
		{ kind = "low", a = 0, h = 1.3 },
		{ kind = "blink", a = -4, h = 4, on = 1.8, off = 1.5, phase = 1.1 },
		{ kind = "low", a = -8, h = 1.3 },
	}
end

local cache: { Piece }? = nil
function Exchange.pieces(): { Piece }
	if cache then
		return cache
	end
	local out: { Piece } = {}
	outside(out)
	shell(out)
	tower(out)
	showroom(out)
	back(out)
	cache = out
	return out
end

return Exchange
