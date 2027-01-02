--!strict
-- Cactus Junction, the Sundown Badlands' town (shared/Desert levels its pad either side of the
-- Sundown Gap road, Desert.JUNCTION): the first thing past the canyon's mouth, under the SUNDOWN
-- BADLANDS arch across the road. A desert crossroads town of false-fronted timber and adobe:
--   Last Chance Gas: a canopy over two pump islands, a walk-in mini mart (shared/Interiors "gasshop"),
--     its pylon sign by the road, an air pump, an ice chest, oil cans and tyres;
--   the Rusty Spur: a timber diner on a boardwalk, a giant spur over its door, walk-in ("diner");
--   Prickly Pete's: the general store next door, walk-in ("general"), barrels and potted cacti out
--     front;
--   the Starlite Motor Inn across the road: a long wing of rooms and a short one round a car park and
--     a pool, its office, its tall star-topped sign;
--   the water tower behind it, telephone poles along the road, saguaros, barrels, a wagon wheel.
--
-- Places are in shared/Desert's frame (u across the road, v along it, the road's middle u = 0).
-- Spots are for client/Farmland ({ x, y, z, yaw, make }); units for client/Interiors. Plain
-- arithmetic, so the tests and preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Desert = shared("Desert")
local Landscape = shared("Landscape")
local Kit = shared("IslandKit")
local Interiors = shared("Interiors")
local ShopSigns = shared("ShopSigns")

local Town = {}

type Piece = { [string]: any }
export type Spot = { x: number, y: number, z: number, yaw: number, make: (() -> { Piece })?, pieces: { Piece }?, city: boolean?, kind: string }

local HALF_PI = math.pi / 2
local SINK = 0.6 -- (client/Farmland sets each spot this far into the ground: FarmProps.SINK)
local J = Desert.JUNCTION
local GROUND = J.y -- the pad's level (and the road's top through town)
local FLOOR = GROUND + 0.6 -- boardwalks, forecourts and shop floors
Town.FLOOR = FLOOR
local DEPTH = Interiors.DEPTH
local box, post, span, rod = Kit.box, Kit.post, Kit.span, Kit.rod

-- ---- The town's frame ---------------------------------------------------------------------------

-- World x, z of (u, v).
local function at(u: number, v: number): (number, number)
	return Desert.toWorld(u, v)
end
Town.at = at
-- The yaw of a frame whose +z points along (du, dv) in the desert's frame.
local function yawOf(du: number, dv: number): number
	-- (+u is the world's (1, -1) diagonal, +v its (1, 1).)
	local R2 = math.sqrt(0.5)
	local dx, dz = (du + dv) * R2, (dv - du) * R2
	return math.atan2(dx, dz)
end
Town.yawOf = yawOf

-- ---- Little desert things ---------------------------------------------------------------------

-- A saguaro: a ribbed green column with arms bending up (seed picks how many and where).
function Town.saguaro(out: { Piece }, u: number, y: number, v: number, seed: number, scale: number?)
	local k = scale or 1
	local h = (14 + 6 * Kit.hash(seed, 1)) * k
	local d = 2.2 * k
	local green, dark = "#4f7d3a", "#3e6a2e"
	post(out, "Saguaro", u, y - 0.5, v, h, d, green, "Grass", { lod = "both", solid = true })
	box(out, "SaguaroTop", "Ball", u, y - 0.5 + h, v, d, d, d, green, "Grass", { lod = "both" })
	-- Ribs: thin darker strips down it.
	for r = 0, 3 do
		local a = r * math.pi / 2 + 0.4
		box(out, "SaguaroRib", "Block", u + math.cos(a) * d * 0.47, y - 0.5 + h * 0.5, v + math.sin(a) * d * 0.47, 0.18 * k, h * 0.92, 0.18 * k, dark, "Grass", { lod = "fine", ry = -a })
	end
	local arms = 1 + math.floor(Kit.hash(seed, 2) * 3)
	for i = 1, arms do
		local a = Kit.hash(seed, 10 + i) * math.pi * 2
		local ay = y + h * (0.35 + 0.3 * Kit.hash(seed, 20 + i))
		local reach = (2.6 + 1.4 * Kit.hash(seed, 30 + i)) * k
		local up = (3.5 + 3 * Kit.hash(seed, 40 + i)) * k
		local ca, sa = math.cos(a), math.sin(a)
		local ad = d * 0.72
		-- Out from the trunk, a knee, then up.
		rod(out, "SaguaroArm", { u, ay, v }, { u + ca * reach, ay + 0.6 * k, v + sa * reach }, ad, green, "Grass", { lod = "near" })
		box(out, "SaguaroKnee", "Ball", u + ca * reach, ay + 0.6 * k, v + sa * reach, ad, ad, ad, green, "Grass", { lod = "near" })
		post(out, "SaguaroArmUp", u + ca * reach, ay + 0.6 * k, v + sa * reach, up, ad, green, "Grass", { lod = "near" })
		box(out, "SaguaroArmTop", "Ball", u + ca * reach, ay + 0.6 * k + up, v + sa * reach, ad, ad, ad, green, "Grass", { lod = "near" })
		if Kit.hash(seed, 50 + i) > 0.6 then
			-- A flower on top in spring colours.
			box(out, "SaguaroBloom", "Ball", u + ca * reach, ay + 0.6 * k + up + ad * 0.45, v + sa * reach, 0.7 * k, 0.7 * k, 0.7 * k, "#f6f0dc", "SmoothPlastic", { lod = "fine" })
		end
	end
end

-- A barrel cactus: a squat ribbed ball with a crown of yellow flowers.
function Town.barrelCactus(out: { Piece }, u: number, y: number, v: number, seed: number)
	local s = 1.6 + Kit.hash(seed, 3) * 0.9
	box(out, "BarrelCactus", "Ball", u, y + s * 0.38, v, s, s * 0.9, s, "#5e8a3c", "Grass", { lod = "near" })
	for r = 0, 3 do
		box(out, "CactusRib", "Block", u, y + s * 0.38, v, 0.12, s * 0.86, s * 1.02, "#46702d", "Grass", { lod = "fine", ry = r * math.pi / 4 })
	end
	for f = 0, 2 do
		local a = f * 2.1 + seed
		box(out, "CactusFlower", "Ball", u + math.cos(a) * s * 0.18, y + s * 0.82, v + math.sin(a) * s * 0.18, 0.4, 0.4, 0.4, "#f2c233", "SmoothPlastic", { lod = "fine" })
	end
end

-- A clump of prickly pear: flat oval pads stacked on each other.
function Town.pricklyPear(out: { Piece }, u: number, y: number, v: number, seed: number)
	local pads = { { 0, 1.2, 0, 0 }, { 0.55, 2.4, 0, 0.3 }, { -0.6, 2.3, 0, -0.3 }, { 0.15, 3.5, 0, 0.1 }, { 1.0, 3.4, 0, 0.45 } }
	local ry = Kit.hash(seed, 4) * math.pi
	local c, s = math.cos(ry), math.sin(ry)
	for i, p in pads do
		local pu, pv = u + p[1] * c, v - p[1] * s
		box(out, "PearPad", "Cylinder", pu, y + p[2] - 0.25, pv, 0.5, 2.3, 2.3, "#6f9a45", "Grass", { lod = if i <= 3 then "near" else "fine", ry = ry + HALF_PI, rx = p[4] })
		if i >= 4 then
			box(out, "PearFruit", "Ball", pu, y + p[2] + 0.75, pv, 0.45, 0.45, 0.45, "#c2185b", "SmoothPlastic", { lod = "fine" })
		end
	end
end

-- A tumbleweed caught against something: a loose ball of dry twigs.
function Town.tumbleweed(out: { Piece }, u: number, y: number, v: number, seed: number)
	local r = 1.4 + Kit.hash(seed, 5) * 0.6
	box(out, "Tumbleweed", "Ball", u, y + r, v, r * 2, r * 2, r * 2, "#b99a62", "Fabric", { lod = "near", t = 0.35 })
	for k = 0, 4 do
		local a = k * 1.26 + seed
		span(out, "TumbleTwig", "Block", { u + math.cos(a) * r, y + r * 0.4, v + math.sin(a) * r }, { u - math.cos(a) * r * 0.8, y + r * 1.7, v - math.sin(a) * r * 0.8 }, 0.12, 0.12, "#8f7442", "Wood", { lod = "fine" })
	end
end

-- A cattle skull, horns out, facing the angle `face`.
function Town.skull(out: { Piece }, u: number, y: number, v: number, face: number, k: number?)
	local s = k or 1
	local fu, fv = math.sin(face), math.cos(face)
	local su, sv = fv, -fu
	box(out, "SkullHead", "Block", u, y + 1.1 * s, v, 1.6 * s, 1.8 * s, 1.3 * s, "#f1ead8", "SmoothPlastic", { lod = "near", ry = face })
	box(out, "SkullSnout", "Block", u + fu * 0.1 * s, y + 0.2 * s, v + fv * 0.1 * s, 1.1 * s, 1.2 * s, 1 * s, "#efe6d0", "SmoothPlastic", { lod = "near", ry = face })
	for _, e in { -1, 1 } do
		box(out, "SkullEye", "Block", u + su * e * 0.42 * s + fu * 0.66 * s, y + 1.25 * s, v + sv * e * 0.42 * s + fv * 0.66 * s, 0.45 * s, 0.5 * s, 0.05, "#2b2118", "SmoothPlastic", { lod = "fine", ry = face })
		span(out, "SkullHorn", "Block", { u + su * e * 0.7 * s, y + 1.7 * s, v + sv * e * 0.7 * s }, { u + su * e * 2.4 * s, y + 2.1 * s, v + sv * e * 2.4 * s }, 0.4 * s, 0.4 * s, "#e3d8bd", "SmoothPlastic", { lod = "near" })
		span(out, "SkullHornTip", "Block", { u + su * e * 2.4 * s, y + 2.1 * s, v + sv * e * 2.4 * s }, { u + su * e * 2.9 * s, y + 2.9 * s, v + sv * e * 2.9 * s }, 0.25 * s, 0.25 * s, "#cdbf9f", "SmoothPlastic", { lod = "fine" })
	end
end

-- An old wagon wheel leaning against a wall (its face along the angle `face`).
function Town.wagonWheel(out: { Piece }, u: number, y: number, v: number, face: number)
	local r = 2.4
	local fu, fv = math.sin(face), math.cos(face)
	local su, sv = fv, -fu -- across the wheel's face
	local cu, cy, cv = u + fu * 0.4, y + r, v + fv * 0.4
	-- The rim: twelve felloes round, an iron tyre over them.
	for k = 0, 11 do
		local a0, a1 = k * math.pi / 6, (k + 1) * math.pi / 6
		local p0 = { cu + su * math.cos(a0) * r, cy + math.sin(a0) * r, cv + sv * math.cos(a0) * r }
		local p1 = { cu + su * math.cos(a1) * r, cy + math.sin(a1) * r, cv + sv * math.cos(a1) * r }
		span(out, "WheelRim", "Block", p0, p1, 0.4, 0.45, "#5b4632", "Wood", { lod = if k % 2 == 0 then "near" else "fine" })
	end
	box(out, "WheelHub", "Cylinder", cu, cy, cv, 0.9, 0.9, 0.9, "#4a3828", "Wood", { lod = "near", ry = face + HALF_PI })
	for k = 0, 5 do
		local a = k * math.pi / 6
		local p0 = { cu + su * math.cos(a) * r, cy + math.sin(a) * r, cv + sv * math.cos(a) * r }
		local p1 = { cu - su * math.cos(a) * r, cy - math.sin(a) * r, cv - sv * math.cos(a) * r }
		span(out, "WheelSpoke", "Block", p0, p1, 0.25, 0.25, "#6b5238", "Wood", { lod = "fine" })
	end
end

-- A telephone pole at (u, y, v): a creosoted post with a crossarm (along the angle `along`) and
-- glass insulators, wired on to the next pole at (nu, nv) if given (shared/Wires: one beam).
function Town.pole(out: { Piece }, u: number, y: number, v: number, along: number, next: { number }?)
	local H = 24
	local au, av = math.sin(along), math.cos(along)
	local su, sv = av, -au -- the crossarm's direction (across the road)
	post(out, "TelePole", u, y - 1, v, H + 1, 1.1, "#5a4532", "Wood", { lod = "both", solid = true })
	box(out, "TeleArm", "Block", u, y + H - 1.6, v, 7, 0.6, 0.6, "#5a4532", "Wood", { lod = "near", ry = along })
	for _, e in { -1, 1 } do
		span(out, "TeleBrace", "Block", { u, y + H - 4, v }, { u + su * e * 2.3, y + H - 1.9, v + sv * e * 2.3 }, 0.25, 0.25, "#4a3828", "Wood", { lod = "fine" })
	end
	for _, e in { -3, -1.2, 1.2, 3 } do
		local iu, iv = u + su * e, v + sv * e
		post(out, "Insulator", iu, y + H - 1.3, iv, 0.7, 0.4, "#5fa8a0", "Glass", { lod = "fine", t = 0.15 })
		if next then
			local p = box(out, "TeleWire", "Block", iu, y + H - 0.6, iv, 0.05, 0.05, 0.05, "#1e1e1e", "SmoothPlastic", { lod = "near", t = 1 })
			p.wire = { u = next[1] + su * e, y = y + H - 0.6, v = next[2] + sv * e, sag = 1.8 }
		end
	end
end

-- An old street lantern on a post (lit after dark), its arm toward the angle `face`.
function Town.lantern(out: { Piece }, u: number, y: number, v: number, face: number)
	local fu, fv = math.sin(face), math.cos(face)
	post(out, "LanternPost", u, y, v, 11, 0.6, "#3a2f28", "Wood", { lod = "both", solid = true })
	span(out, "LanternArm", "Block", { u, y + 10.4, v }, { u + fu * 2.2, y + 10.4, v + fv * 2.2 }, 0.3, 0.3, "#2b2b2b", "Metal", { lod = "near" })
	span(out, "LanternStay", "Block", { u, y + 8.9, v }, { u + fu * 1.8, y + 10.3, v + fv * 1.8 }, 0.18, 0.18, "#2b2b2b", "Metal", { lod = "fine" })
	box(out, "LanternCap", "Wedge", u + fu * 2.2, y + 9.9, v + fv * 2.2, 1.3, 0.5, 1.3, "#2b2b2b", "Metal", { lod = "near" })
	box(out, "LanternGlass", "Block", u + fu * 2.2, y + 9, v + fv * 2.2, 0.95, 1.3, 0.95, "#ffe3a3", "SmoothPlastic", { lod = "near", lamp = "#ffc46b" })
	box(out, "LanternBase", "Block", u + fu * 2.2, y + 8.25, v + fv * 2.2, 1.15, 0.25, 1.15, "#2b2b2b", "Metal", { lod = "fine" })
end

-- A hitching rail along the angle `along`, len long.
function Town.hitchRail(out: { Piece }, u: number, y: number, v: number, along: number, len: number)
	local au, av = math.sin(along), math.cos(along)
	for _, e in { -len / 2, len / 2 } do
		post(out, "HitchPost", u + au * e, y - 0.5, v + av * e, 4, 0.6, "#6b5238", "Wood", { lod = "near", solid = true })
	end
	box(out, "HitchRail", "Cylinder", u, y + 3.1, v, len + 0.4, 0.45, 0.45, "#7a5e40", "Wood", { lod = "near", ry = along + HALF_PI })
end

-- ---- Last Chance Gas -------------------------------------------------------------------------

-- Its frame: the mini mart's glass middle (u, v), facing the road (+z in = away from it).
Town.GAS = { u = -92, v = 9433, w = 44, canopyU = -50, canopyHalfV = 28, canopyHalfU = 18 }
-- The forecourt: from the road's verge to the mini mart, along the road this far.
local GAS_V0, GAS_V1 = 9384, 9482
local GAS_RED, GAS_CREAM, GAS_SUN, GAS_DARK = "#c8372d", "#fff3c4", "#ffc23a", "#2b2f33"

-- Last Chance Gas's sign: a setting sun, its lower half cut by three stripes, on a disc, in a
-- plane facing -z (s = -1) or +z (s = 1) at (a, y, b), r across. `bg` is the colour behind it.
local function sunsetLogo(out: { Piece }, a: number, y: number, b: number, r: number, s: number, bg: string)
	box(out, "LogoRing", "Cylinder", a, y, b, 0.2, r * 2.3, r * 2.3, GAS_CREAM, "SmoothPlastic", { lod = "near", ry = HALF_PI })
	box(out, "LogoBack", "Cylinder", a, y, b + s * 0.06, 0.2, r * 2.05, r * 2.05, bg, "SmoothPlastic", { lod = "near", ry = HALF_PI })
	box(out, "LogoSun", "Cylinder", a, y + r * 0.12, b + s * 0.12, 0.2, r * 1.5, r * 1.5, GAS_SUN, "Neon", { lod = "near", ry = HALF_PI, glow = true })
	for k, h in { 0.12, 0.42, 0.68 } do
		local cut = 0.12 + 0.07 * k
		box(out, "LogoStripe", "Block", a, y - r * h, b + s * 0.2, r * 1.7, r * cut, 0.1, bg, "SmoothPlastic", { lod = "fine" })
	end
end

-- A pump at (a, b) on an island whose top is y0: a white cabinet with a red skirt, the grey head
-- with its screen, card reader, keypad and grade buttons both sides, a lit red top with the name
-- and the pump's number on it, a nozzle holstered on each face and its hose looping to the ground.
local function gasPump(out: { Piece }, a: number, y0: number, b: number, num: number)
	box(out, "PumpPlinth", "Block", a, y0 + 0.25, b, 4.2, 0.5, 2.8, "#8e8a84", "Concrete", { lod = "near" })
	box(out, "Pump", "Block", a, y0 + 2.2, b, 3.6, 3.4, 2.2, "#f4f4f4", "Metal", { lod = "both", solid = true })
	box(out, "PumpSkirt", "Block", a, y0 + 0.85, b, 3.7, 0.7, 2.3, GAS_RED, "Metal", { lod = "near" })
	box(out, "PumpHead", "Block", a, y0 + 5.5, b, 3.5, 3.2, 2, "#e3e6e9", "Metal", { lod = "both", solid = true })
	box(out, "PumpTop", "Block", a, y0 + 7.65, b, 3.9, 1.1, 2.5, GAS_RED, "SmoothPlastic", { lod = "both" })
	box(out, "PumpTopLight", "Block", a, y0 + 7.0, b, 3.8, 0.2, 2.45, GAS_CREAM, "Neon", { lod = "fine" })
	box(out, "PumpTopCap", "Block", a, y0 + 8.25, b, 4, 0.12, 2.6, "#f4f4f4", "Metal", { lod = "fine" })
	-- Its number, standing on its top, read from both lanes.
	box(out, "PumpNumber", "Block", a, y0 + 9.0, b, 1.3, 1.3, 0.3, GAS_SUN, "SmoothPlastic", { lod = "near", text = tostring(num), tc = "#4a2d1a", font = "LuckiestGuy", noFrame = true })
	box(out, "PumpNumber", "Block", a, y0 + 9.0, b, 1.3, 1.3, 0.3, GAS_SUN, "SmoothPlastic", { lod = "near", text = tostring(num), tc = "#4a2d1a", font = "LuckiestGuy", noFrame = true, ry = math.pi })
	for _, s in { -1, 1 } do
		local f = b + s * 1.0
		local ry = if s < 0 then nil else math.pi
		box(out, "PumpName", "Block", a, y0 + 7.65, b + s * 1.27, 3.4, 0.7, 0.06, GAS_RED, "SmoothPlastic", { lod = "fine", text = "LAST CHANCE", tc = GAS_CREAM, font = "LuckiestGuy", noFrame = true, ry = ry })
		box(out, "PumpBezel", "Block", a, y0 + 6.0, f + s * 0.04, 2.6, 1.6, 0.08, "#1b1d1f", "SmoothPlastic", { lod = "near" })
		box(out, "PumpScreen", "Block", a, y0 + 6.0, f + s * 0.09, 2.2, 1.15, 0.04, "#1f4d39", "Neon", { lod = "near", text = "FILL UP", tc = "#b6ffc8", font = "LuckiestGuy", noFrame = true, glow = true, ry = ry })
		box(out, "CardReader", "Block", a - 0.9, y0 + 4.5, f + s * 0.12, 0.9, 1, 0.24, GAS_DARK, "Metal", { lod = "fine" })
		box(out, "CardSlot", "Block", a - 0.9, y0 + 4.75, f + s * 0.25, 0.6, 0.08, 0.04, "#7cff9c", "Neon", { lod = "fine" })
		box(out, "Keypad", "Block", a + 0.45, y0 + 4.5, f + s * 0.06, 1, 1, 0.12, "#c9ced3", "DiamondPlate", { lod = "fine" })
		for k, c in { "#fdd835", "#43a047", "#e53935" } do
			box(out, "GradeButton", "Block", a - 1.2 + k * 0.6, y0 + 3.2, f + s * 0.12, 0.5, 0.5, 0.14, c, "SmoothPlastic", { lod = "fine" })
		end
		box(out, "PumpBand", "Block", a, y0 + 2.4, f + s * 0.12, 3.62, 0.35, 0.04, GAS_RED, "SmoothPlastic", { lod = "fine" })
		box(out, "PumpGrade", "Block", a, y0 + 1.75, f + s * 0.12, 2.6, 0.7, 0.04, "#ffffff", "SmoothPlastic", { lod = "fine", text = "UNLEADED", tc = GAS_RED, font = "LuckiestGuy", noFrame = true, ry = ry })
		-- The holster on its corner, the nozzle in it, its hose down to a loop and back to the base.
		local ha = a + 1.45
		box(out, "Holster", "Block", ha, y0 + 4.4, f + s * 0.25, 0.55, 1.3, 0.4, "#1b1d1f", "Metal", { lod = "fine" })
		box(out, "NozzleGrip", "Block", ha, y0 + 4.7, f + s * 0.55, 0.38, 1.1, 0.42, "#1b1d1f", "Rubber", { lod = "near" })
		rod(out, "NozzleSpout", { ha, y0 + 5.15, f + s * 0.7 }, { ha, y0 + 4.55, f + s * 1.25 }, 0.18, "#b8bdc2", "Metal", { lod = "fine" })
		rod(out, "PumpHose", { ha, y0 + 4.15, f + s * 0.6 }, { ha + 0.35, y0 + 1.1, f + s * 1.15 }, 0.24, "#1b1d1f", "Rubber", { lod = "fine" })
		rod(out, "PumpHose", { ha + 0.35, y0 + 1.1, f + s * 1.15 }, { ha + 0.3, y0 + 3.4, f + s * 0.12 }, 0.24, "#1b1d1f", "Rubber", { lod = "fine" })
	end
end

local function gasPieces(): { Piece }
	local out: { Piece } = {}
	local G = Town.GAS
	-- In the mini mart's frame: a across (along the road), b in from its glass (away from the road,
	-- -u), y up from its floor (the forecourt's top is FY).
	local W = G.w
	local FY = -0.4
	local function put(n: string, s: string, a: number, y: number, b: number, w: number, h: number, d: number, c: string, m: string?, extra: { [string]: any }?): Piece
		return box(out, n, s, a, y, b, w, h, d, c, m, extra)
	end
	local H = 16.4
	local wall, trim, red = "#e9dcc4", "#ffffff", GAS_RED
	local stone = "#c9a27a"
	local D2 = DEPTH / 2
	local g0, g1 = 3.5, W / 2 - 1.4
	-- The mini mart: adobe-plastered walls, its glass front on a sandstone base, a red fascia with
	-- the sign and the sunset, a parapet cap, lamps over the sign.
	for _, sx in { -1, 1 } do
		put("MartWall", "Block", sx * (W / 2 + 0.5), H / 2 + 1, DEPTH / 2 + 0.3, 1, H + 2, DEPTH + 1.4, wall, "Plaster", { lod = "both", solid = true })
		put("WallBase", "Block", sx * (W / 2 + 0.55), 1.1, DEPTH / 2 + 0.3, 1.2, 2.2, DEPTH + 1.5, stone, "Sandstone", { lod = "near" })
		put("Pilaster", "Block", sx * (W / 2 - 0.7), H / 2, -0.3, 1.4, H, 1, red, "Plaster", { lod = "both", solid = true })
		put("PilasterBase", "Block", sx * (W / 2 - 0.7), 1.1, -0.35, 1.6, 2.2, 1.2, stone, "Sandstone", { lod = "near" })
		put("Riser", "Block", sx * (g0 + g1) / 2, 1.1, -0.2, g1 - g0, 2.2, 0.6, stone, "Sandstone", { lod = "near", solid = true })
		put("RiserCap", "Block", sx * (g0 + g1) / 2, 2.3, -0.3, g1 - g0, 0.25, 0.9, "#e0c9a6", "Sandstone", { lod = "fine" })
		put("ShopGlass", "Block", sx * (g0 + g1) / 2, 7.3, -0.1, g1 - g0, 9.8, 0.3, "#cfeef7", "Glass", { lod = "both", t = 0.82, solid = true })
		for k = 1, 2 do
			put("Mullion", "Block", sx * (g0 + k * (g1 - g0) / 3), 7.3, -0.25, 0.35, 9.8, 0.4, "#4a4f55", "Metal", { lod = "near" })
		end
		put("GlassHead", "Block", sx * (g0 + g1) / 2, 12.35, -0.3, g1 - g0, 0.5, 0.6, "#4a4f55", "Metal", { lod = "near" })
		put("DoorPost", "Block", sx * 3.2, 6, -0.3, 0.5, 12, 0.8, "#4a4f55", "Metal", { lod = "near" })
		-- The sliding glass doors, open, each slid back over the window beside it, a pull bar on each.
		put("DoorLeaf", "Block", sx * 4.9, 6, -0.45, 2.9, 11.4, 0.16, "#cfeef7", "Glass", { lod = "near", t = 0.8 })
		put("DoorLeafEdge", "Block", sx * 3.55, 6, -0.45, 0.2, 11.4, 0.22, "#4a4f55", "Metal", { lod = "fine" })
		put("PullBar", "Block", sx * 3.9, 5, -0.68, 0.2, 2.4, 0.2, "#b8bdc2", "Metal", { lod = "fine" })
		-- The striped awning over each window: canvas strips on a slope, their scalloped valance.
		local n = math.floor((g1 - g0) / 2)
		local sw = (g1 - g0) / n
		for k = 0, n - 1 do
			local a = sx * (g0 + (k + 0.5) * sw)
			local c = if k % 2 == 0 then red else GAS_CREAM
			span(out, "Awning", "Block", { a, 12.9, -0.6 }, { a, 11.1, -5.1 }, sw + 0.02, 0.2, c, "Fabric", { lod = if k % 2 == 0 then "both" else "near" })
			put("AwningValance", "Block", a, 10.6, -5.15, sw, 1, 0.12, c, "Fabric", { lod = "fine" })
		end
		for _, e in { g0, g1 } do
			rod(out, "AwningArm", { sx * e, 9.2, -0.4 }, { sx * e, 11.1, -5 }, 0.2, "#4a4f55", "Metal", { lod = "fine" })
		end
		-- Posters in the windows, under the awning.
		put("WindowPoster", "Block", sx * (g1 - 3), 6.6, -0.32, 3.4, 4, 0.06, if sx < 0 then "#fdd835" else "#4fc3f7", "SmoothPlastic", { lod = "fine", text = if sx < 0 then "ICE" else "COLD POP", tc = red, font = "LuckiestGuy" })
	end
	put("MartBack", "Block", 0, H / 2 + 1, DEPTH + 0.5, W + 2, H + 2, 1, wall, "Plaster", { lod = "both", solid = true })
	put("Transom", "Block", 0, 11.2, -0.1, 6, 2, 0.3, "#cfeef7", "Glass", { lod = "near", t = 0.6 })
	put("DoorHead", "Block", 0, 12.35, -0.3, 6.9, 0.5, 0.6, "#4a4f55", "Metal", { lod = "near" })
	put("Fascia", "Block", 0, 14.6, -0.3, W + 2.4, 3.6, 1, red, "Plaster", { lod = "both", solid = true })
	put("FasciaBand", "Block", 0, 12.9, -0.85, W + 2.2, 0.4, 0.2, trim, "SmoothPlastic", { lod = "near" })
	put("FasciaBand", "Block", 0, 16.3, -0.85, W + 2.2, 0.3, 0.2, GAS_SUN, "SmoothPlastic", { lod = "near" })
	put("Parapet", "Block", 0, H + 1.6, -0.2, W + 2.4, 1.2, 1.2, wall, "Plaster", { lod = "both" })
	put("ParapetCap", "Block", 0, H + 2.3, -0.2, W + 2.8, 0.3, 1.6, "#e0c9a6", "Sandstone", { lod = "near" })
	put("Roof", "Block", 0, H + 0.6, DEPTH / 2, W + 1.6, 0.8, DEPTH + 1, "#8f8577", "Concrete", { lod = "both", solid = true })
	ShopSigns.onto(out, ShopSigns.town("rust", { name = "MINI MART", icon = "gasshop", w = 20, h = 2.8, bg = "#fff6e0", tc = red }), 3, 14.6, -0.8)
	sunsetLogo(out, -12, 14.6, -0.85, 1.25, -1, red)
	for _, a in { -12, -3, 9 } do
		rod(out, "LampArm", { a, 17.2, -0.8 }, { a, 17.9, -2.4 }, 0.2, "#2b2f33", "Metal", { lod = "fine" })
		box(out, "LampShade", "Cylinder", a, 17.6, -2.6, 0.7, 1.4, 1.4, red, "Metal", { lod = "fine", rz = HALF_PI })
		box(out, "LampBulb", "Ball", a, 17.2, -2.6, 0.6, 0.6, 0.6, "#fff1cc", "Neon", { lod = "fine" })
	end
	-- On the roof: an air conditioner and a vent.
	put("AirCon", "Block", -W / 4, H + 2.2, DEPTH * 0.6, 4, 2.4, 3, "#bdbdbd", "Metal", { lod = "near" })
	put("AirConGrille", "Block", -W / 4, H + 2.2, DEPTH * 0.6 - 1.55, 3.4, 1.8, 0.1, "#757575", "DiamondPlate", { lod = "fine" })
	post(out, "RoofVent", W / 4, H + 1, DEPTH * 0.7, 1.6, 1, "#9e9e9e", "Metal", { lod = "fine" })
	-- A step down from the door to the forecourt (its top 0.4 over the forecourt), a mat at the door.
	put("MartStoop", "Block", 0, -0.2, -2, W + 2, 0.4, 4, "#ddd6c7", "Concrete", { lod = "near", solid = true })
	put("StoopEdge", "Block", 0, 0.02, -3.85, W + 2, 0.04, 0.3, "#fdd835", "Concrete", { lod = "fine" })
	put("DoorMat", "Block", 0, 0.03, -1.4, 5, 0.06, 2.4, "#3b3f45", "Fabric", { lod = "fine" })
	-- The side the road comes from: a painted advert across the wall.
	put("WallAd", "Block", -(W / 2 + 1.1), 10, D2, 0.2, 5.6, 20, red, "SmoothPlastic", { lod = "near" })
	put("WallAdWords", "Block", -(W / 2 + 1.25), 10.4, D2, 18.4, 3.2, 0.1, red, "SmoothPlastic", { lod = "near", ry = HALF_PI, text = "COLD POP AND ICE", tc = GAS_CREAM, font = "LuckiestGuy", noFrame = true })
	put("WallAdStripe", "Block", -(W / 2 + 1.2), 7.7, D2, 0.1, 0.5, 20, GAS_CREAM, "SmoothPlastic", { lod = "fine" })
	-- Round the back: a steel door with its lamp, a dumpster, gas cylinders in a cage, vent pipes.
	put("BackDoor", "Block", W / 4, 3.8, DEPTH + 1.05, 3.6, 7.6, 0.2, "#7d858c", "Metal", { lod = "near" })
	put("BackLamp", "Block", W / 4, 8.6, DEPTH + 1.3, 1, 0.8, 0.6, "#ffe9b0", "SmoothPlastic", { lod = "fine", lamp = "#ffd27a" })
	put("Dumpster", "Block", -W / 4, 2, DEPTH + 4, 7, 4.6, 4, "#2e6b3a", "Metal", { lod = "near", solid = true })
	put("DumpsterLid", "Block", -W / 4, 4.5, DEPTH + 4.2, 7.2, 0.4, 4.2, "#24552e", "Metal", { lod = "fine", rx = -0.06 })
	for _, e in { -1, 1 } do
		put("DumpsterWheel", "Cylinder", -W / 4 + e * 2.8, -0.1, DEPTH + 4, 0.5, 1, 1, "#222222", "Rubber", { lod = "fine" })
	end
	put("CylinderCage", "Block", W / 2 - 3, 2.6, DEPTH + 3, 4, 5.2, 2.4, "#9aa3aa", "DiamondPlate", { lod = "near", t = 0.55, solid = true })
	for k = 0, 2 do
		post(out, "GasBottle", W / 2 - 4.3 + k * 1.3, -0.4, DEPTH + 3, 4, 1.1, "#e8eef2", "Metal", { lod = "fine" })
	end
	for k = 0, 1 do
		rod(out, "VentPipe", { W / 2 + 1.1, 0, DEPTH - 4 - k * 1.4 }, { W / 2 + 1.1, H + 4 + k, DEPTH - 4 - k * 1.4 }, 0.5, "#8d8d86", "Metal", { lod = "fine" })
		box(out, "VentCap", "Cylinder", W / 2 + 1.1, H + 4.2 + k, DEPTH - 4 - k * 1.4, 0.4, 0.9, 0.9, "#6d6d68", "Metal", { lod = "fine", rz = HALF_PI })
	end
	-- A payphone on the wall by the door, a bench, a newspaper box.
	put("PhoneBox", "Block", -14, 5.4, -0.55, 1.6, 2.4, 0.5, "#1e5fa8", "Metal", { lod = "near" })
	put("PhoneHood", "Block", -14, 7.2, -0.9, 2.6, 0.4, 1.4, "#1e5fa8", "Metal", { lod = "fine" })
	put("PhoneSet", "Block", -14, 5.6, -0.86, 0.5, 1.4, 0.2, "#1a1a1a", "SmoothPlastic", { lod = "fine" })
	for k = 0, 2 do
		put("BenchSlat", "Block", -10, 1.7, -2.2 - k * 0.55, 6, 0.2, 0.45, "#8b6a45", "Wood", { lod = if k == 1 then "near" else "fine" })
	end
	put("BenchBack", "Block", -10, 2.9, -1.45, 6, 1.2, 0.2, "#8b6a45", "Wood", { lod = "fine" })
	for _, e in { -2.6, 2.6 } do
		put("BenchUpright", "Block", -10 + e, 2.5, -1.45, 0.3, 2, 0.3, "#2b2f33", "Metal", { lod = "fine" })
	end
	for _, e in { -2.6, 2.6 } do
		put("BenchLeg", "Block", -10 + e, 0.8, -2.2, 0.3, 1.6, 1.8, "#2b2f33", "Metal", { lod = "fine" })
	end
	put("NewsBox", "Block", 8.5, 1.9, -2.6, 2, 3.8, 1.8, "#1e5fa8", "Metal", { lod = "near", solid = true })
	put("NewsWindow", "Block", 8.5, 2.6, -3.52, 1.5, 1.2, 0.06, "#e9eef2", "Glass", { lod = "fine", text = "DESERT NEWS", tc = "#1b1d1f", font = "LuckiestGuy", noFrame = true })
	-- Out front: the ice merchandiser, a rack of oil cans, a stack of tyres, an air pump, a planter.
	local fy = 0
	put("IceChest", "Block", -W / 2 + 3.4, fy + 2.3, -2.2, 5.2, 4.6, 2.8, "#f4f6f8", "Metal", { lod = "near", solid = true })
	put("IceSplit", "Block", -W / 2 + 3.4, fy + 2.3, -3.62, 0.08, 4.2, 0.04, "#aab2b9", "Metal", { lod = "fine" })
	for _, e in { -0.5, 0.5 } do
		put("IceHandle", "Block", -W / 2 + 3.4 + e, fy + 2.4, -3.68, 0.15, 1.2, 0.1, "#8a939b", "Metal", { lod = "fine" })
	end
	put("IceLabel", "Block", -W / 2 + 3.4, fy + 3.8, -3.65, 4.4, 1.2, 0.06, "#29b6f6", "SmoothPlastic", { lod = "near", text = "ICE", tc = "#ffffff", font = "LuckiestGuy" })
	put("IceLid", "Block", -W / 2 + 3.4, fy + 4.75, -2.2, 5.4, 0.3, 3, "#d7dde2", "Metal", { lod = "fine" })
	put("CanRack", "Block", W / 2 - 3.6, fy + 2.4, -1.6, 4, 4.8, 1.4, "#3a3a3a", "Metal", { lod = "near", solid = true })
	for row = 0, 2 do
		for k = 0, 3 do
			put("OilCan", "Block", W / 2 - 5 + k * 0.95, fy + 0.9 + row * 1.55, -2.3, 0.7, 1.1, 0.4, ({ "#fdd835", "#1e88e5", red })[row + 1], "SmoothPlastic", { lod = "fine" })
		end
	end
	for k = 0, 3 do
		put("Tyre", "Cylinder", W / 2 + 3, fy - 0.05 + k * 1.15, 2, 1.1, 3.4, 3.4, "#262626", "Rubber", { lod = if k == 0 then "near" else "fine", rz = HALF_PI, solid = k == 0 })
	end
	put("AirPump", "Block", -W / 2 - 3, fy + 2, -3, 1.6, 4.8, 1.2, "#2e7d32", "Metal", { lod = "near", solid = true })
	put("AirPumpTop", "Block", -W / 2 - 3, fy + 4.7, -3, 1.9, 0.6, 1.5, "#ffffff", "Metal", { lod = "fine" })
	put("AirLabel", "Block", -W / 2 - 3, fy + 3.2, -3.65, 1.2, 1.2, 0.06, "#ffffff", "SmoothPlastic", { lod = "fine", text = "AIR", tc = "#2e7d32", font = "LuckiestGuy", noFrame = true })
	rod(out, "AirHose", { -W / 2 - 3, fy + 2, -3.7 }, { -W / 2 - 2.2, fy + 0.4, -4.6 }, 0.25, "#1e1e1e", "Rubber", { lod = "fine" })
	put("Planter", "Block", W / 2 + 3, FY + 1.2, -2.6, 3.4, 2.4, 3.4, stone, "Sandstone", { lod = "near", solid = true })
	put("PlanterSoil", "Block", W / 2 + 3, FY + 2.42, -2.6, 2.8, 0.1, 2.8, "#8a5a3a", "Sand", { lod = "fine" })
	Town.barrelCactus(out, W / 2 + 3, FY + 2.4, -2.6, 4)
	-- Painted on the forecourt: two parking bays each side of the door, their wheel stops, the
	-- concrete's joints, a drain, the buried tanks' fill caps.
	for _, sx in { -1, 1 } do
		for k = 0, 2 do
			put("BayLine", "Block", sx * (6 + k * 10), FY + 0.02, -12, 0.35, 0.04, 14, "#f4f1ea", "SmoothPlastic", { lod = "near" })
		end
		for k = 0, 1 do
			put("WheelStop", "Block", sx * (11 + k * 10), FY + 0.3, -6.4, 6, 0.6, 0.9, "#fdd835", "Concrete", { lod = "near" })
		end
	end
	for _, b in { -20, -38, -56 } do
		put("Joint", "Block", 0, FY + 0.01, b, 96, 0.03, 0.25, "#a9a294", "SmoothPlastic", { lod = "fine" })
	end
	for _, a in { -32, -16, 16, 32 } do
		put("Joint", "Block", a, FY + 0.01, -46.5, 0.25, 0.03, 53, "#a9a294", "SmoothPlastic", { lod = "fine" })
	end
	put("Drain", "Block", 0, FY + 0.02, -21.5, 4, 0.05, 1.4, "#3a3f45", "DiamondPlate", { lod = "fine" })
	for k = 0, 3 do
		local a, b = 38 + (k % 2) * 3, -10 - math.floor(k / 2) * 3
		put("TankRim", "Cylinder", a, FY + 0.03, b, 0.06, 2, 2, ({ "#fdd835", "#43a047", "#e53935", "#1e88e5" })[k + 1], "SmoothPlastic", { lod = "fine", rz = HALF_PI })
		put("TankCap", "Cylinder", a, FY + 0.06, b, 0.08, 1.5, 1.5, "#8a939b", "DiamondPlate", { lod = "fine", rz = HALF_PI })
	end
	-- Kerbs down the forecourt's two sides.
	for _, sx in { -1, 1 } do
		put("ForecourtKerb", "Block", sx * 49.4, FY + 0.3, -36, 0.8, 0.6, 72, "#e2dccf", "Concrete", { lod = "near" })
	end
	return out
end

-- The pump islands and the canopy over them, in a frame at the canopy's middle (a along the road,
-- b across it away from the road).
local function canopyPieces(): { Piece }
	local out: { Piece } = {}
	local G = Town.GAS
	local HV, HU = G.canopyHalfV, G.canopyHalfU
	local top = 17
	local red, white = GAS_RED, "#ffffff"
	-- Four steel columns on plinths: red-clad at the foot, a yellow guard round each plinth.
	for _, a in { -HV + 5, HV - 5 } do
		for _, b in { -HU + 4, HU - 4 } do
			box(out, "CanopyPlinth", "Block", a, 0.6, b, 2.6, 1.2, 2.6, "#d9d4c8", "Concrete", { lod = "near", solid = true })
			box(out, "PlinthBand", "Block", a, 0.9, b, 2.7, 0.4, 2.7, "#fdd835", "SmoothPlastic", { lod = "fine" })
			box(out, "CanopyColumn", "Block", a, top / 2, b, 1.6, top, 1.6, "#f2f2f2", "Metal", { lod = "both", solid = true })
			box(out, "ColumnClad", "Block", a, 2.8, b, 1.8, 3.2, 1.8, red, "Metal", { lod = "near" })
			box(out, "ColumnBand", "Block", a, 4.5, b, 1.85, 0.25, 1.85, white, "Metal", { lod = "fine" })
		end
	end
	-- The deck, its fascia all round: a white cap, the red band, a yellow line under it.
	box(out, "CanopyDeck", "Block", 0, top + 0.8, 0, HV * 2, 1.6, HU * 2, "#efefef", "Metal", { lod = "both", solid = true })
	for _, e in { -1, 1 } do
		box(out, "CanopyFascia", "Block", 0, top + 1.8, e * (HU + 0.35), HV * 2 + 1.4, 3.6, 0.7, red, "SmoothPlastic", { lod = "both" })
		box(out, "FasciaCap", "Block", 0, top + 3.75, e * (HU + 0.35), HV * 2 + 1.6, 0.3, 0.9, white, "SmoothPlastic", { lod = "near" })
		box(out, "CanopyStripe", "Block", 0, top + 0.15, e * (HU + 0.79), HV * 2 + 1.5, 0.3, 0.12, GAS_SUN, "SmoothPlastic", { lod = "near" })
		box(out, "CanopyFascia", "Block", e * (HV + 0.35), top + 1.8, 0, 0.7, 3.6, HU * 2, red, "SmoothPlastic", { lod = "both" })
		box(out, "FasciaCap", "Block", e * (HV + 0.35), top + 3.75, 0, 0.9, 0.3, HU * 2 + 0.2, white, "SmoothPlastic", { lod = "near" })
		box(out, "CanopyStripe", "Block", e * (HV + 0.79), top + 0.15, 0, 0.12, 0.3, HU * 2 + 0.1, GAS_SUN, "SmoothPlastic", { lod = "near" })
	end
	-- Its name and the sunset on the road side, and on the far side (seen from the mini mart).
	for _, s in { -1, 1 } do
		box(out, "CanopySign", "Block", 0, top + 1.8, s * (HU + 0.8), 30, 2.8, 0.2, red, "SmoothPlastic", { lod = "near", text = "LAST CHANCE GAS", tc = GAS_CREAM, font = "LuckiestGuy", glow = true, noFrame = true, ry = if s > 0 then math.pi else nil })
		for _, a in { -HV + 4, HV - 4 } do
			sunsetLogo(out, a, top + 1.8, s * (HU + 0.75), 1.3, s, red)
		end
	end
	-- Under it: soffit panels' ribs, and a downlight over every lane, a few of them real lights.
	for k = 1, math.floor(HU * 2 / 3) - 1 do
		box(out, "SoffitRib", "Block", 0, top - 0.05, -HU + k * 3, HV * 2 - 0.2, 0.1, 0.25, "#d4d7da", "Metal", { lod = "fine" })
	end
	for i, a in { -HV + 9, -HV / 3 + 1, HV / 3 - 1, HV - 9 } do
		for j, b in { -HU + 6, -4, 4, HU - 6 } do
			box(out, "DownlightRim", "Block", a, top - 0.1, b, 2.6, 0.12, 2.6, "#8a939b", "Metal", { lod = "near" })
			box(out, "Downlight", "Block", a, top - 0.18, b, 2, 0.06, 2, "#fffaf0", "Neon", { lod = "near", glow = true, lamp = if (i + j) % 3 == 0 then "#fff1cc" else nil })
		end
	end
	-- Two pump islands along the road, two pumps on each: round-ended, the kerb striped, a guard
	-- hoop at each end, a bin and a towel post between the pumps.
	local num = 0
	for _, b in { -HU / 2 + 1, HU / 2 - 1 } do
		box(out, "PumpIsland", "Block", 0, 0.5, b, 26, 1, 4.4, "#d9d4c8", "Concrete", { lod = "both", solid = true })
		for _, e in { -1, 1 } do
			box(out, "IslandEnd", "Cylinder", e * 13, 0.5, b, 1, 4.4, 4.4, "#d9d4c8", "Concrete", { lod = "near", rz = HALF_PI, solid = true })
			box(out, "IslandEndBand", "Cylinder", e * 13, 0.4, b, 0.8, 4.6, 4.6, "#fdd835", "Concrete", { lod = "fine", rz = HALF_PI })
		end
		box(out, "IslandKerb", "Block", 0, 0.4, b, 26.2, 0.8, 4.6, "#fdd835", "Concrete", { lod = "near" })
		for _, s in { -1, 1 } do
			for k = 0, 5 do
				box(out, "KerbStripe", "Block", -11 + k * 4.4, 0.4, b + s * 2.31, 1.6, 0.8, 0.05, "#1b1d1f", "SmoothPlastic", { lod = "fine" })
			end
		end
		for _, e in { -1, 1 } do
			for _, s in { -1, 1 } do
				post(out, "GuardPost", e * 15.2, 0, b + s * 1.3, 3.6, 0.5, "#fdd835", "Metal", { lod = "near", solid = true })
			end
			rod(out, "GuardTop", { e * 15.2, 3.6, b - 1.3 }, { e * 15.2, 3.6, b + 1.3 }, 0.5, "#fdd835", "Metal", { lod = "near" })
		end
		for _, a in { -6, 6 } do
			num += 1
			gasPump(out, a, 1, b, num)
		end
		box(out, "IslandBin", "Cylinder", -0.9, 2.3, b, 2.6, 1.5, 1.5, "#2e6b3a", "Metal", { lod = "near", rz = HALF_PI })
		box(out, "BinLid", "Cylinder", -0.9, 3.7, b, 0.3, 1.7, 1.7, "#24552e", "Metal", { lod = "fine", rz = HALF_PI })
		post(out, "TowelPost", 1.1, 1, b, 3.4, 0.25, "#8a939b", "Metal", { lod = "fine" })
		box(out, "TowelBox", "Block", 1.1, 4.6, b, 1.1, 1.3, 0.9, "#eceff1", "SmoothPlastic", { lod = "fine" })
		box(out, "TowelBoxLid", "Block", 1.1, 5.3, b, 1.15, 0.15, 0.95, "#1e88e5", "SmoothPlastic", { lod = "fine" })
		box(out, "TowelSlot", "Block", 1.1, 4.1, b, 0.8, 0.12, 0.95, "#37474f", "SmoothPlastic", { lod = "fine" })
		box(out, "PaperTowel", "Block", 1.1, 3.75, b - 0.3, 0.7, 0.6, 0.04, "#ffffff", "Fabric", { lod = "fine", rx = 0.2 })
		-- The squeegee in its bucket of washer fluid: a pail with a rim, bail and blue water, the
		-- tool standing in it (a sponge head, a rubber blade on a metal bar, a long handle).
		box(out, "WashBucket", "Cylinder", 1.1, 1.75, b + 1.2, 1.5, 1.3, 1.3, "#2b6fb3", "SmoothPlastic", { lod = "near", rz = HALF_PI })
		box(out, "WashBucketRim", "Cylinder", 1.1, 2.55, b + 1.2, 0.12, 1.42, 1.42, "#1f4f80", "SmoothPlastic", { lod = "fine", rz = HALF_PI })
		box(out, "WashFluid", "Cylinder", 1.1, 2.45, b + 1.2, 0.06, 1.1, 1.1, "#4fc3f7", "Glass", { lod = "fine", rz = HALF_PI, t = 0.2 })
		rod(out, "WashBail", { 0.45, 2.55, b + 1.2 }, { 1.1, 3.2, b + 1.2 }, 0.07, "#9aa3ab", "Metal", { lod = "fine" })
		rod(out, "WashBail", { 1.1, 3.2, b + 1.2 }, { 1.75, 2.55, b + 1.2 }, 0.07, "#9aa3ab", "Metal", { lod = "fine" })
		rod(out, "SqueegeeStick", { 1.2, 2.6, b + 1.25 }, { 1.55, 5.6, b + 1.6 }, 0.16, "#2b2f33", "Metal", { lod = "fine" })
		box(out, "SqueegeeBar", "Block", 1.58, 5.9, b + 1.63, 1.4, 0.18, 0.18, "#9aa3ab", "Metal", { lod = "fine", rx = -0.11 })
		box(out, "SqueegeeSponge", "Block", 1.58, 6.18, b + 1.66, 1.3, 0.38, 0.34, "#ffd54f", "Fabric", { lod = "fine", rx = -0.11 })
		box(out, "SqueegeeBlade", "Block", 1.58, 5.72, b + 1.61, 1.36, 0.16, 0.08, "#1b1b1b", "Rubber", { lod = "fine", rx = -0.11 })
		-- Oil stains on the lanes beside the pumps.
		for _, a in { -6, 6 } do
			for _, s in { -1, 1 } do
				box(out, "OilStain", "Cylinder", a - 1.5, 0.02, b + s * 5, 0.04, 2.4 + (a + s + 8) % 3 * 0.5, 2.4 + (a + s + 8) % 3 * 0.5, "#6e665c", "SmoothPlastic", { lod = "fine", rz = HALF_PI, t = 0.55 })
			end
		end
	end
	return out
end

-- The pylon by the road: a tall red sign on two posts on a sandstone base, the sunset on top,
-- the name lit, what's sold on boards under it, the old joke on a board hung below.
local function pylonPieces(): { Piece }
	local out: { Piece } = {}
	-- (Its posts stand outside the boards, never across their words: Studio 2026-12-26.)
	for _, a in { -7.3, 7.3 } do
		box(out, "PylonPost", "Block", a, 12.8, 0, 1, 25.6, 1, "#8a8f94", "Metal", { lod = "both", solid = true })
	end
	box(out, "PylonFoot", "Block", 0, 1.3, 0, 17, 2.6, 3.2, "#c9a27a", "Sandstone", { lod = "near", solid = true })
	box(out, "PylonFootCap", "Block", 0, 2.75, 0, 17.6, 0.3, 3.6, "#e0c9a6", "Sandstone", { lod = "fine" })
	box(out, "PylonBoard", "Block", 0, 22, 0, 13.6, 7, 1.2, GAS_RED, "SmoothPlastic", { lod = "both" })
	for _, s in { -1, 1 } do
		local ry = if s > 0 then math.pi else nil
		box(out, "PylonSign", "Block", 0, 23.2, s * 0.7, 11.6, 3.2, 0.2, GAS_RED, "SmoothPlastic", { lod = "near", text = "LAST CHANCE", tc = GAS_CREAM, font = "LuckiestGuy", glow = true, noFrame = true, ry = ry })
		box(out, "PylonGas", "Block", 0, 20.1, s * 0.7, 6, 1.8, 0.2, GAS_SUN, "SmoothPlastic", { lod = "near", text = "GAS", tc = "#2b1a12", font = "LuckiestGuy", glow = true, noFrame = true, ry = ry })
		sunsetLogo(out, 0, 28.6, s * 0.2, 2.2, s, GAS_RED)
		for k, w in { "UNLEADED", "DIESEL", "ICE AND SNACKS" } do
			box(out, "PylonLine", "Block", 0, 17.1 - (k - 1) * 1.9, s * 0.45, 12.6, 1.75, 0.2, GAS_CREAM, "SmoothPlastic", { lod = "near", text = w, tc = "#2b1a12", font = "LuckiestGuy", noFrame = true, ry = ry })
		end
	end
	box(out, "PylonLines", "Block", 0, 15.2, 0, 13.6, 6, 0.7, "#2b2f33", "Metal", { lod = "both" })
	box(out, "PylonRim", "Block", 0, 25.75, 0, 15.3, 0.5, 1.6, GAS_CREAM, "SmoothPlastic", { lod = "near" })
	box(out, "PylonRim", "Block", 0, 18.25, 0, 15.3, 0.5, 1.6, GAS_CREAM, "SmoothPlastic", { lod = "near" })
	post(out, "LogoMast", 0, 25.9, 0, 0.8, 0.8, "#8a8f94", "Metal", { lod = "fine" })
	-- The board hung under it on two chains: the joke every desert gas station tells.
	for _, a in { -4.2, 4.2 } do
		box(out, "NoteChain", "Block", a, 11.2, 0, 0.15, 1.6, 0.15, "#4a4f55", "Metal", { lod = "fine" })
	end
	box(out, "PylonNoteFrame", "Block", 0, 9, 0, 11.4, 3, 0.4, "#5a4632", "Wood", { lod = "near" })
	for _, s in { -1, 1 } do
		box(out, "PylonNote", "Block", 0, 9, s * 0.25, 10.6, 2.3, 0.1, "#fff6e0", "Wood", { lod = "near", text = "NEXT GAS: NOWHERE", tc = "#4a2d1a", font = "LuckiestGuy", noFrame = true, ry = if s > 0 then math.pi else nil })
	end
	box(out, "NoteBar", "Block", 0, 12, 0, 14.6, 0.3, 0.3, "#4a4f55", "Metal", { lod = "fine" })
	-- Cacti round its foot.
	Town.barrelCactus(out, -10, 0, 1.6, 11)
	Town.pricklyPear(out, 10, 0, -1.6, 12)
	Town.barrelCactus(out, 10.4, 0, 2.2, 13)
	return out
end

-- ---- Timber shops on the boardwalk -------------------------------------------------------------

export type Shop = { u: number, v: number, w: number, kind: string, name: string, wall: string, trim: string, roof: string, sign: string, tc: string, extra: string? }

-- Both on the far side of the road from the motel (u < 0), facing it.
Town.SHOPS = {
	{ u = -50, v = 9546, w = 40, kind = "diner", name = "THE RUSTY SPUR", wall = "#a8643c", trim = "#f3e3c2", roof = "#6b4a2c", sign = "#3b2416", tc = "#ffcf6e", extra = "spur" },
	{ u = -50, v = 9626, w = 34, kind = "general", name = "PRICKLY PETE'S", wall = "#d9b98c", trim = "#5b3a22", roof = "#7c5a3a", sign = "#2f5d34", tc = "#fff3d6", extra = "pete" },
}

local function shopFrame(shop: Shop): (number, number, number)
	local x, z = at(shop.u, shop.v)
	-- (Its inside runs away from the road.)
	return x, z, yawOf(if shop.u < 0 then -1 else 1, 0)
end
Town.shopFrame = shopFrame

local H1 = 16.4 -- the shop floor's storey (the room is 15.6 high)
local FALSE_TOP = 27 -- the false front's top

-- One false-fronted timber shop, in its own frame (a across, b in from its glass, y up from the
-- boardwalk). The room inside (W - 2 wide) is shared/Interiors'.
-- A weathered shop's sides and back (W wide, D deep, walls H tall, outer faces at +-(W/2 + 0.8) and
-- D + 0.8), so they're as finished as its front: battens over the boards, a stone sill, shuttered
-- windows, the back door with its step, lamp and awning, a drainpipe, a meter, and out back a bin,
-- crates and a propane tank.
local function shopBack(out: { Piece }, W: number, D: number, H: number, trim: string, seed: number)
	local X, Z = W / 2 + 0.8, D + 0.8
	local STONE = "#8f8377"
	local GLASS = "#4f6d7a"
	-- One wall's window: (a, b) its middle on the wall's face, along the wall or not.
	local function window(a: number, b: number, side: number, y: number)
		-- side: -1/1 for the side walls (facing +-x), 0 for the back (facing +z)
		local function pc(n: string, along: number, py: number, off: number, w: number, h: number, t: number, c: string, m: string, lod: string)
			if side == 0 then
				box(out, n, "Block", a + along, py, b + off, w, h, t, c, m, { lod = lod })
			else
				box(out, n, "Block", a + side * off, py, b + along, t, h, w, c, m, { lod = lod })
			end
		end
		pc("SideGlass", 0, y, 0.04, 3.2, 4, 0.12, GLASS, "Glass", "near")
		pc("SideMullion", 0, y, 0.12, 0.2, 4, 0.12, trim, "Wood", "fine")
		pc("SideMullion", 0, y, 0.125, 3.2, 0.2, 0.1, trim, "Wood", "fine")
		pc("SideHead", 0, y + 2.25, 0.18, 4.2, 0.5, 0.4, trim, "Wood", "near")
		pc("SideSill", 0, y - 2.2, 0.25, 4.2, 0.4, 0.55, trim, "Wood", "near")
		for _, e in { -1, 1 } do
			pc("Shutter", e * 2.55, y, 0.12, 1.5, 4.3, 0.24, "#4f6b5a", "WoodPlanks", "near")
			for q = -1, 1 do
				pc("ShutterSlat", e * 2.55, y + q * 1.3, 0.28, 1.2, 0.18, 0.1, "#3e5648", "Wood", "fine")
			end
		end
	end
	for _, e in { -1, 1 } do
		box(out, "WallSill", "Block", e * (X + 0.1), 0.6, D / 2 + 0.2, 0.4, 1.2, D + 1.2, STONE, "Slate", { lod = "near" })
		for k = 1, 4 do
			local b = -0.4 + (D + 1.2) * k / 5
			-- (Clear of the windows, at 1/3 and 2/3 of the way along.)
			box(out, "Batten", "Block", e * (X + 0.08), (H + 1.2) / 2, b, 0.2, H - 1.2, 0.35, trim, "Wood", { lod = if k % 2 == 0 then "near" else "fine" })
		end
		window(e * X, (D + 1.2) * 0.5 - 0.4, e, 6.4)
		box(out, "SideFrieze", "Block", e * (X + 0.12), H - 0.4, D / 2 + 0.2, 0.3, 0.7, D + 1.2, trim, "Wood", { lod = "near" })
	end
	box(out, "WallSill", "Block", 0, 0.6, Z + 0.1, W + 1.6, 1.2, 0.4, STONE, "Slate", { lod = "near" })
	box(out, "BackFrieze", "Block", 0, H - 0.4, Z + 0.12, W + 1.6, 0.7, 0.3, trim, "Wood", { lod = "near" })
	local da = -W * 0.18 -- the back door's middle
	for k = 1, 7 do
		local a = -W / 2 - 0.8 + (W + 1.6) * k / 8
		if math.abs(a - da) > 2.6 and math.abs(a - W * 0.25) > 3.6 then
			box(out, "Batten", "Block", a, (H + 1.2) / 2, Z + 0.08, 0.35, H - 1.2, 0.2, trim, "Wood", { lod = if k % 2 == 0 then "near" else "fine" })
		end
	end
	window(W * 0.25, Z, 0, 6.4)
	box(out, "BackDoor", "Block", da, 4.6, Z + 0.22, 3.4, 7.2, 0.2, "#4f6b5a", "WoodPlanks", { lod = "near" })
	box(out, "BackDoorPane", "Block", da, 6.6, Z + 0.34, 1.8, 1.8, 0.08, GLASS, "Glass", { lod = "fine" })
	box(out, "BackDoorKnob", "Ball", da + 1.3, 4.4, Z + 0.42, 0.32, 0.32, 0.32, "#c9a227", "Metal", { lod = "fine" })
	for _, e in { -1, 1 } do
		box(out, "BackDoorJamb", "Block", da + e * 1.95, 4.7, Z + 0.2, 0.5, 7.6, 0.4, trim, "Wood", { lod = "near" })
		span(out, "BackAwningBrace", "Block", { da + e * 2.3, 8.2, Z + 0.2 }, { da + e * 2.3, 9.5, Z + 2.6 }, 0.25, 0.25, trim, "Wood", { lod = "fine" })
	end
	box(out, "BackDoorHead", "Block", da, 8.75, Z + 0.2, 4.6, 0.5, 0.45, trim, "Wood", { lod = "near" })
	box(out, "BackAwning", "Block", da, 9.9, Z + 1.5, 5.8, 0.25, 3.2, "#7c5a3a", "CorrugatedPlate", { lod = "near", rx = 0.16 })
	box(out, "BackStep", "Block", da, 0.35, Z + 1.7, 4.6, 0.9, 2.8, "#b9b0a2", "Concrete", { lod = "near", solid = true })
	-- A caged lamp by the door, the meter with its conduit, a drainpipe down each back corner.
	box(out, "BackLampPlate", "Block", da + 3, 7.4, Z + 0.1, 0.7, 0.9, 0.2, "#3a3d40", "Metal", { lod = "fine" })
	box(out, "BackLamp", "Ball", da + 3, 7.3, Z + 0.5, 0.7, 0.7, 0.7, "#ffd9a0", "Neon", { lod = "near", lamp = "#ffd9a0" })
	local ma = -W / 2 + 1.6
	box(out, "Meter", "Block", ma, 5, Z + 0.3, 1.3, 1.9, 0.6, "#8d959b", "Metal", { lod = "near" })
	box(out, "MeterDial", "Cylinder", ma, 5.3, Z + 0.65, 0.12, 0.9, 0.9, "#eef2f3", "Glass", { lod = "fine", ry = HALF_PI })
	post(out, "Conduit", ma, 5.9, Z + 0.3, H - 7, 0.22, "#8d959b", "Metal", { lod = "fine" })
	for _, e in { -1, 1 } do
		post(out, "Drainpipe", e * (W / 2 + 0.2), 0.2, Z + 0.45, H - 0.6, 0.42, "#6f7478", "Metal", { lod = "near" })
	end
	-- Out back: a propane tank on its cradle, a bin, crates.
	local ta = W * 0.25
	box(out, "PropaneTank", "Cylinder", ta, 1.95, Z + 3.4, 5.6, 2.3, 2.3, "#e6e9ea", "Metal", { lod = "near", solid = true })
	for _, e in { -1, 1 } do
		box(out, "PropaneEnd", "Ball", ta + e * 2.8, 1.95, Z + 3.4, 1.4, 2.28, 2.28, "#d9dddf", "Metal", { lod = "near" })
		box(out, "PropaneCradle", "Block", ta + e * 1.8, 0.35, Z + 3.4, 0.5, 1.6, 2, "#8a8f93", "Concrete", { lod = "near" })
	end
	post(out, "PropaneCap", ta, 3.05, Z + 3.4, 0.5, 0.8, "#c8372d", "Metal", { lod = "fine" })
	post(out, "BackBin", -W / 2 + 4.2, -0.4, Z + 2, 3.6, 2.3, "#6f7a72", "CorrugatedPlate", { lod = "near", solid = true })
	post(out, "BackBinLid", -W / 2 + 4.2, 3.2, Z + 2, 0.3, 2.6, "#7f8b83", "Metal", { lod = "near" })
	Kit.crates(out, W / 2 - 2.6, 0, Z + 2, 2, seed + 7)
end

local function shopHouse(out: { Piece }, shop: Shop, seed: number)
	local W, D = shop.w, DEPTH
	local wall, trim, roof = shop.wall, shop.trim, shop.roof
	local function put(n: string, s: string, a: number, y: number, b: number, w: number, h: number, d: number, c: string, m: string?, extra: { [string]: any }?): Piece
		return box(out, n, s, a, y, b, w, h, d, c, m, extra)
	end
	-- Side and back walls of weathered boards, the full height, a gabled roof behind the false front.
	for _, sx in { -1, 1 } do
		put("ShopWall", "Block", sx * (W / 2 + 0.4), (H1 + 4) / 2, D / 2 + 0.2, 0.8, H1 + 4, D + 1.2, wall, "WoodPlanks", { lod = "both", solid = true })
		put("CornerBoard", "Block", sx * (W / 2 + 0.85), (H1 + 4) / 2, D + 0.6, 0.3, H1 + 4, 0.9, trim, "Wood", { lod = "near" })
	end
	put("ShopBack", "Block", 0, (H1 + 4) / 2, D + 0.4, W + 1.6, H1 + 4, 0.8, wall, "WoodPlanks", { lod = "both", solid = true })
	local rise = 6
	for _, sx in { -1, 1 } do
		local run = W / 2 + 1
		local len = math.sqrt(run * run + rise * rise)
		local ang = math.atan2(rise, run)
		put("Roof", "Block", sx * run / 2, H1 + 4 + rise / 2 + 0.3, D / 2 + 0.5, len + 0.4, 0.5, D + 2.2, roof, "CorrugatedPlate", { lod = "both", rz = -sx * ang, solid = true })
	end
	-- The back gable: boards stepping in under the roof's slope.
	for k = 0, 3 do
		local gw = (W + 1.6) * (1 - (k + 0.5) / 4)
		put("Gable", "Block", 0, H1 + 4 + (k + 0.5) * rise / 4, D + 0.4, gw, rise / 4, 0.8, wall, "WoodPlanks", { lod = if k < 2 then "both" else "near" })
	end
	put("RidgeCap", "Block", 0, H1 + 4 + rise + 0.45, D / 2 + 0.5, 0.9, 0.4, D + 2.4, "#4a4a4a", "Metal", { lod = "near" })
	shopBack(out, W, D, H1 + 4, trim, seed)
	-- The front: pilasters, a riser under each window, the glass with mullions, the doorway.
	for _, sx in { -1, 1 } do
		put("Pilaster", "Block", sx * (W / 2 - 0.7), H1 / 2, -0.3, 1.4, H1, 1, trim, "Wood", { lod = "both", solid = true })
		local g0, g1 = 3.5, W / 2 - 1.4
		local gw = g1 - g0
		local ga = sx * (g0 + g1) / 2
		put("Riser", "Block", ga, 1.1, -0.2, gw, 2.2, 0.6, trim, "Wood", { lod = "near", solid = true })
		put("ShopGlass", "Block", ga, 7.2, -0.1, gw, 10, 0.3, "#a9d7e6", "Glass", { lod = "both", t = 0.55, solid = true })
		for k = 1, 2 do
			put("Mullion", "Block", sx * (g0 + gw * k / 3), 7.2, -0.25, 0.3, 10, 0.4, trim, "Wood", { lod = "near" })
		end
		put("GlassHead", "Block", ga, 12.35, -0.3, gw, 0.5, 0.6, trim, "Wood", { lod = "near" })
		put("DoorPost", "Block", sx * 3.2, 6, -0.3, 0.5, 12, 0.8, trim, "Wood", { lod = "near" })
	end
	put("Transom", "Block", 0, 11.2, -0.1, 6, 2, 0.3, "#a9d7e6", "Glass", { lod = "near", t = 0.5 })
	put("DoorHead", "Block", 0, 12.35, -0.3, 6.9, 0.5, 0.6, trim, "Wood", { lod = "near" })
	-- The false front: boards up past the roof, stepped at the top, a cornice, the shop's name.
	-- (In two halves, each with its attic window: client/WindowRooms cuts one hole a board.)
	for _, sx in { -1, 1 } do
		put("FalseFront", "Block", sx * (W + 1.8) / 4, (12.6 + FALSE_TOP) / 2, -0.3, (W + 1.8) / 2, FALSE_TOP - 12.6, 0.9, wall, "WoodPlanks", { lod = "both", solid = true })
	end
	put("FalseStep", "Block", 0, FALSE_TOP + 1.6, -0.3, W * 0.5, 3.2, 0.9, wall, "WoodPlanks", { lod = "both" })
	put("Cornice", "Block", 0, FALSE_TOP + 0.2, -0.62, W + 2.4, 0.6, 1.4, trim, "Wood", { lod = "near" })
	put("Cornice", "Block", 0, FALSE_TOP + 3.4, -0.62, W * 0.5 + 0.6, 0.5, 1.4, trim, "Wood", { lod = "near" })
	for _, sx in { -1, 1 } do
		put("FrontTrim", "Block", sx * (W / 2 + 0.75), (14 + FALSE_TOP) / 2, -0.8, 0.5, FALSE_TOP - 14, 0.3, trim, "Wood", { lod = "near" })
		put("CorniceBracket", "Block", sx * (W / 2 + 0.5), FALSE_TOP - 0.7, -0.9, 0.5, 1.2, 0.8, trim, "Wood", { lod = "fine" })
	end
	ShopSigns.onto(out, ShopSigns.town("rust", { name = shop.name, icon = shop.kind, w = W - 10, h = 4.2, bg = shop.sign, tc = shop.tc }), 0, 22.3, -0.75)
	-- Two upper windows in the false front, a corner of the attic behind each (over the shop's ceiling).
	for _, sx in { -1, 1 } do
		local a = sx * (W / 2 - 4.6)
		put("Attic", "Block", a, 18, 2.2, 6, 4.6, 4, wall, "WoodPlanks", { lod = "near" })
		put("UpperGlass", "Block", a, 17.65, -0.8, 3.6, 3.6, 0.1, "#4f6d7a", "Glass", { lod = "near", t = 0.1, room = "home" })
		put("WinFrame", "Block", a, 17.65, -0.78, 4.2, 4.2, 0.08, trim, "Wood", { lod = "near" })
		put("WinBar", "Block", a, 17.65, -0.88, 0.2, 3.6, 0.06, trim, "Wood", { lod = "fine" })
	end
	-- The porch roof over the boardwalk, on posts, its edge trimmed.
	local PD = 8 -- the boardwalk's depth in front of the glass
	put("PorchRoof", "Block", 0, 13.4, -PD / 2 - 0.4, W + 2, 0.5, PD + 0.8, roof, "CorrugatedPlate", { lod = "both", rx = 0.06, solid = true })
	put("PorchFascia", "Block", 0, 13, -PD - 0.6, W + 2, 0.8, 0.3, trim, "Wood", { lod = "near" })
	local posts = math.max(3, math.floor(W / 10) + 1)
	for k = 0, posts - 1 do
		local a = -W / 2 + 0.4 + k * (W - 0.8) / (posts - 1)
		put("PorchPost", "Block", a, 6.5, -PD + 0.2, 0.7, 13, 0.7, trim, "Wood", { lod = "both", solid = true })
		put("PostCap", "Block", a, 12.7, -PD + 0.2, 1, 0.4, 1, trim, "Wood", { lod = "fine" })
		for _, e in { -1, 1 } do
			local tip = a + e * 1.8
			if tip > -W / 2 and tip < W / 2 then
				Kit.span(out, "PorchBrace", "Block", { a, 10.6, -PD + 0.2 }, { tip, 12.6, -PD + 0.2 }, 0.25, 0.25, trim, "Wood", { lod = "fine" })
			end
		end
	end
	-- Each shop's own touch.
	local x = shop.extra
	if x == "spur" then
		-- The giant spur over the door: a rowel (a star wheel) on its shank, rusty iron.
		-- (Under the shop's name board, over the porch roof: it once hid the name's middle, Studio.)
		local sy = 16.9
		local iron = "#8a4b2a"
		put("SpurShank", "Block", 0, sy - 2.6, -1.4, 7, 0.8, 0.5, iron, "Metal", { lod = "near" })
		for _, e in { -1, 1 } do
			put("SpurArm", "Block", e * 2.4, sy - 2.6, -0.65, 0.4, 0.4, 1.3, iron, "Metal", { lod = "near" }) -- holds it to the wall
		end
		put("SpurHeel", "Block", -3.8, sy - 1.6, -1.4, 0.8, 2.6, 0.5, iron, "Metal", { lod = "near", rz = 0.4 })
		put("SpurHeel", "Block", 3.8, sy - 1.6, -1.4, 0.8, 2.6, 0.5, iron, "Metal", { lod = "near", rz = -0.4 })
		put("SpurHub", "Cylinder", 0, sy, -1.7, 0.6, 1.6, 1.6, "#5a3018", "Metal", { lod = "near", ry = HALF_PI })
		for k = 0, 7 do
			local a = k * math.pi / 4
			put("SpurPoint", "Block", math.cos(a) * 1.5, sy + math.sin(a) * 1.5, -1.65, 0.6, 2.2, 0.35, iron, "Metal", { lod = "near", rz = a - HALF_PI })
		end
		-- A row of rocking chairs on the boardwalk, a menu board by the door.
		for _, a in { -W / 2 + 4, -W / 2 + 9, W / 2 - 9, W / 2 - 4 } do
			put("RockerSeat", "Block", a, 1.9, -4, 2.2, 0.3, 2, "#6b4a2c", "WoodPlanks", { lod = "near", solid = true })
			put("RockerBack", "Block", a, 3.6, -3.1, 2.2, 3.2, 0.3, "#6b4a2c", "WoodPlanks", { lod = "near", rx = -0.12 })
			for _, e in { -1, 1 } do
				put("Rocker", "Block", a + e * 1, 0.5, -4, 0.25, 0.5, 2.8, "#4a3220", "Wood", { lod = "fine" })
				put("RockerLeg", "Block", a + e * 1, 1.2, -4, 0.25, 1.4, 0.25, "#4a3220", "Wood", { lod = "fine" })
			end
		end
		put("MenuEasel", "Block", 5.6, 2.6, -3.4, 3, 4, 0.3, "#2b2b2b", "Slate", { lod = "near", rx = -0.12, text = "PIE OF THE DAY", tc = "#f6f0dc", font = "LuckiestGuy" })
		Town.skull(out, -W / 2 + 1.5, 19.8, -1.2, math.pi, 1.1)
		Town.wagonWheel(out, W / 2 - 1.8, 0, -0.9, math.pi)
	elseif x == "pete" then
		-- Barrels and crates on the boardwalk, potted cacti, a bench, a broom by the door.
		Kit.barrel(out, -W / 2 + 2.4, 0, -2.2, "#7a5a3a")
		Kit.barrel(out, -W / 2 + 5.2, 0, -2.6, "#6b4f33")
		box(out, "BarrelLid", "Cylinder", -W / 2 + 5.2, 3.3, -2.6, 0.2, 2.5, 2.5, "#5a4029", "WoodPlanks", { lod = "fine", rz = HALF_PI })
		Kit.crates(out, W / 2 - 6, 0, -2.6, 3, seed)
		for k = 0, 2 do
			local a = -6 + k * 3
			post(out, "CactusPot", W / 2 - 12 + k * 2.4, 0, -6.6, 1.4, 1.6, "#c0703f", "Concrete", { lod = "near" })
			Town.barrelCactus(out, W / 2 - 12 + k * 2.4, 1.4, -6.6, seed + k)
			local _ = a
		end
		Kit.bench(out, -6, 0, -5.4, math.pi)
		Kit.span(out, "Broom", "Block", { 4.4, 0.2, -0.9 }, { 4.9, 5.6, -0.7 }, 0.18, 0.18, "#8d6e4f", "Wood", { lod = "fine" })
		box(out, "BroomHead", "Block", 4.4, 0.6, -1, 1.1, 1.1, 0.4, "#c9a46a", "Fabric", { lod = "fine" })
		ShopSigns.carve(out, box(out, "OpenSign", "Block", -1.3, 9.4, -0.42, 2.6, 1.3, 0.15, "#f6f0dc", "Wood", { lod = "fine", text = "OPEN", tc = "#2f5d34", font = "LuckiestGuy" }), shop.u + shop.v)
	end
end
Town.shopHouse = shopHouse

-- client/Interiors' units: the mini mart and the two shops.
function Town.units(): { { [string]: any } }
	local out = {}
	for i, shop in Town.SHOPS do
		local x, z, yaw = shopFrame(shop)
		table.insert(out, { x = x, y = FLOOR, z = z, yaw = yaw, w = shop.w - 2, kind = shop.kind, seed = 94000 + i * 37, name = shop.name, city = true })
	end
	local G = Town.GAS
	local gx, gz = at(G.u, G.v)
	table.insert(out, { x = gx, y = FLOOR, z = gz, yaw = yawOf(-1, 0), w = G.w - 2, kind = "gasshop", seed = 94200, name = "MINI MART", city = true })
	return out
end

-- The boardwalk in front of the two shops: planks on joists, steps down at each end, a hitching rail.
local function boardwalkPieces(): { Piece }
	local out: { Piece } = {}
	local s0, s1 = Town.SHOPS[1], Town.SHOPS[#Town.SHOPS]
	local v0, v1 = s0.v - s0.w / 2 - 2, s1.v + s1.w / 2 + 2
	local len = v1 - v0
	-- (A frame at its middle: a along the road (+v), b out toward the road (+u).)
	local PD = 8
	local n = math.floor(len / 1.2)
	for k = 0, n - 1 do
		local a = -len / 2 + (k + 0.5) * len / n
		box(out, "Boardwalk", "Block", a, -0.2, PD / 2, len / n - 0.08, 0.4, PD, if k % 3 == 0 then "#8b6a48" else "#94724f", "WoodPlanks", { lod = if k % 2 == 0 then "both" else "near", solid = true })
	end
	box(out, "BoardwalkBed", "Block", 0, -0.75, PD / 2, len, 0.7, PD, "#6b5038", "Wood", { lod = "both", solid = true })
	box(out, "BoardwalkEdge", "Block", 0, -0.5, PD + 0.2, len, 1, 0.4, "#5b4330", "Wood", { lod = "near" })
	for _, e in { -1, 1 } do
		for st = 1, 2 do
			box(out, "BoardwalkStep", "Block", e * (len / 2 + st * 1.1 - 0.5), -0.6 - (st - 1) * 0.25 + 0.1, PD / 2, 1.2, 0.3, PD, "#8b6a48", "WoodPlanks", { lod = "near", solid = true })
		end
	end
	-- Hitching rails along its edge, between the porch posts.
	for _, a in { -len / 2 + 10, -len / 2 + 30, len / 2 - 30, len / 2 - 10 } do
		Town.hitchRail(out, a, -0.4, PD + 2.4, 0, 7)
	end
	-- A water trough, a tumbleweed, a lantern at each end.
	box(out, "Trough", "Block", 0, -0.35, PD + 2.6, 6, 0.5, 2, "#6b4f33", "WoodPlanks", { lod = "near", solid = true })
	for _, e in { -1, 1 } do
		box(out, "TroughSide", "Block", 0, 0.6, PD + 2.6 + e * 0.85, 6, 1.5, 0.3, "#6b4f33", "WoodPlanks", { lod = "near", solid = true })
		box(out, "TroughEnd", "Block", e * 2.85, 0.6, PD + 2.6, 0.3, 1.5, 1.4, "#5b4330", "WoodPlanks", { lod = "near" })
	end
	box(out, "TroughWater", "Block", 0, 0.7, PD + 2.6, 5.4, 0.2, 1.4, "#4f8fa8", "Glass", { lod = "fine", t = 0.25 })
	Town.tumbleweed(out, len / 2 + 3, -0.6, PD + 1, 7)
	for _, e in { -1, 1 } do
		Town.lantern(out, e * (len / 2 + 0.8), -0.6, PD + 1.4, 0)
	end
	return out
end

-- The diner's roadside sign: EAT in neon on a tall board, an arrow pointing in.
local function eatSignPieces(): { Piece }
	local out: { Piece } = {}
	post(out, "EatPole", 0, -0.5, 0, 22, 1, "#3b2416", "Wood", { lod = "both", solid = true })
	box(out, "EatBoard", "Block", 0, 18, 0, 9, 5, 1, "#3b2416", "WoodPlanks", { lod = "both" })
	for _, e in { -1, 1 } do
		box(out, "EatWord", "Block", 0, 18.2, e * 0.6, 8, 3.8, 0.15, "#3b2416", "Wood", { lod = "near", text = "EAT", tc = "#ff6f61", font = "LuckiestGuy", glow = true, noFrame = true, ry = if e > 0 then math.pi else 0 })
	end
	-- A neon arrow under it pointing in at the diner (local -x: away from the road).
	box(out, "EatArrow", "Block", 0.6, 13.2, 0, 6, 1.2, 0.5, "#ffcf6e", "Neon", { lod = "near" })
	box(out, "EatArrowHead", "Block", -2.6, 13.2, 0, 2.2, 2.2, 0.5, "#ffcf6e", "Neon", { lod = "near", rz = math.pi / 4 })
	box(out, "EatArrowBack", "Block", 0, 13.2, 0, 8.4, 2.4, 0.3, "#3b2416", "Wood", { lod = "near" })
	for k = 0, 5 do
		box(out, "EatBulb", "Ball", -4 + k * 1.6, 20.9, 0, 0.45, 0.45, 0.45, "#fff3c4", "SmoothPlastic", { lod = "fine", lamp = "#ffd27a" })
	end
	return out
end

-- Picnic tables in the gap between the diner and the store, under a shade of corrugated iron.
local function picnicPieces(): { Piece }
	local out: { Piece } = {}
	local wood = "#8b6a48"
	for _, a in { -7, 7 } do
		box(out, "PicnicTop", "Block", a, 3, 0, 6, 0.3, 2.6, wood, "WoodPlanks", { lod = "near", solid = true })
		for _, e in { -1, 1 } do
			box(out, "PicnicSeat", "Block", a, 1.7, e * 2.2, 6, 0.25, 0.9, wood, "WoodPlanks", { lod = "near", solid = true })
			span(out, "PicnicLeg", "Block", { a + e * 2.2, 0, -2.4 }, { a + e * 2.2, 2.9, 0 }, 0.3, 0.3, "#5b4330", "Wood", { lod = "fine" })
			span(out, "PicnicLeg", "Block", { a + e * 2.2, 0, 2.4 }, { a + e * 2.2, 2.9, 0 }, 0.3, 0.3, "#5b4330", "Wood", { lod = "fine" })
		end
		for _, e in { -1, 1 } do
			box(out, "PicnicBearer", "Block", a + e * 2.2, 1.5, 0, 0.3, 0.3, 5.4, "#5b4330", "Wood", { lod = "fine" })
		end
		box(out, "Ketchup", "Cylinder", a - 0.6, 3.6, 0, 0.9, 0.4, 0.4, "#c62828", "SmoothPlastic", { lod = "fine", rz = HALF_PI })
		box(out, "Mustard", "Cylinder", a + 0.6, 3.6, 0, 0.9, 0.4, 0.4, "#fbc02d", "SmoothPlastic", { lod = "fine", rz = HALF_PI })
	end
	for _, a in { -13, 13 } do
		for _, b in { -4.5, 4.5 } do
			post(out, "ShadePost", a, -0.5, b, 10.5, 0.6, "#6b5238", "Wood", { lod = "near", solid = true })
		end
	end
	box(out, "ShadeRoof", "Block", 0, 10.2, 0, 28, 0.35, 11, "#9a8f80", "CorrugatedPlate", { lod = "both", rx = 0.05 })
	box(out, "ShadeBeam", "Block", 0, 9.8, -4.5, 27, 0.5, 0.5, "#6b5238", "Wood", { lod = "near" })
	box(out, "ShadeBeam", "Block", 0, 9.8, 4.5, 27, 0.5, 0.5, "#6b5238", "Wood", { lod = "near" })
	Kit.barrel(out, 15.5, 0, 3, "#7a5a3a")
	return out
end

-- ---- The Starlite Motor Inn -------------------------------------------------------------------

Town.MOTEL = { u0 = 70, u1 = 96, v0 = 9384, v1 = 9504, wingU1 = 150, wingV = 9504 }

-- A row of rooms facing -z (b toward the car park is negative), len long, in a frame at the row's
-- front middle: doors, windows with curtains, air conditioners, a walkway roof on posts.
local function roomRow(out: { Piece }, len: number, first: number, office: boolean)
	local D = 24
	local H = 12
	local wall, trim, door = "#f2dcc0", "#2f7f86", "#2f7f86"
	box(out, "MotelBack", "Block", 0, H / 2, D, len, H, 1, wall, "Plaster", { lod = "both", solid = true })
	for _, e in { -1, 1 } do
		box(out, "MotelEnd", "Block", e * (len / 2 - 0.5), H / 2, D / 2, 1, H, D, wall, "Plaster", { lod = "both", solid = true })
	end
	-- The ends and the back: a brick foot, a teal band under the eaves, the rooms' little frosted
	-- bathroom windows with a vent and a pipe by each, drainpipes; a painted wall sign on each end.
	local ZB = D + 0.5
	box(out, "MotelFoot", "Block", 0, 0.35, ZB + 0.1, len + 0.6, 2.1, 0.4, "#a8643c", "Brick", { lod = "near" })
	box(out, "MotelBand", "Block", 0, H - 1, ZB + 0.08, len + 0.4, 0.6, 0.2, trim, "SmoothPlastic", { lod = "near" })
	for _, e in { -1, 1 } do
		local X = e * len / 2
		box(out, "MotelFoot", "Block", X + e * 0.1, 0.7, D / 2 + 0.1, 0.4, 1.4, D + 0.4, "#a8643c", "Brick", { lod = "near" })
		box(out, "MotelBand", "Block", X + e * 0.08, H - 1, D / 2 + 0.1, 0.2, 0.6, D + 0.4, trim, "SmoothPlastic", { lod = "near" })
		box(out, "MotelWallSign", "Block", X + e * 0.12, 6.6, D / 2, 14, 4.6, 0.24, trim, "WoodPlanks", { lod = "near", ry = -e * HALF_PI, text = "STARLITE", tc = "#fff3c4", font = "LuckiestGuy" })
		for _, z in { 2.6, D - 2.6 } do
			box(out, "MotelEndLamp", "Block", X + e * 0.2, 7.6, z, 0.4, 1.4, 0.7, "#fff0c8", "Neon", { lod = "near", lamp = "#ffe2a8" })
			box(out, "MotelEndLampCap", "Block", X + e * 0.25, 8.45, z, 0.6, 0.3, 1, "#2b3a3c", "Metal", { lod = "fine" })
		end
		post(out, "MotelDrain", X - e * 0.8, 0.2, ZB + 0.4, H - 0.6, 0.4, "#d9cdb8", "Metal", { lod = "near" })
	end
	do
		local rooms = math.floor(len / 15)
		for k = 0, rooms - 1 do
			local a = -len / 2 + (k + 0.5) * len / rooms
			box(out, "BathGlass", "Block", a, 7.4, ZB + 0.04, 2.6, 1.8, 0.12, "#cfe3e6", "Glass", { lod = "near" })
			box(out, "BathSill", "Block", a, 6.3, ZB + 0.2, 3.4, 0.35, 0.5, trim, "SmoothPlastic", { lod = "near" })
			box(out, "BathHead", "Block", a, 8.45, ZB + 0.12, 3.4, 0.3, 0.3, trim, "SmoothPlastic", { lod = "fine" })
			box(out, "BathBar", "Block", a, 7.4, ZB + 0.12, 0.18, 1.8, 0.12, trim, "SmoothPlastic", { lod = "fine" })
			box(out, "BathVent", "Block", a + 3.4, 8, ZB + 0.12, 1.1, 1.1, 0.26, "#b8bdbf", "DiamondPlate", { lod = "fine" })
			if k % 3 ~= 0 then
				post(out, "BathPipe", a - 3.6, 1.4, ZB + 0.25, H - 2.8, 0.3, "#d9cdb8", "Metal", { lod = "fine" })
			end
			if k % 3 == 0 then
				-- A back door with its step, lamp and number, for the laundry cart.
				box(out, "BackDoor", "Block", a - 4.6, 4.4, ZB + 0.15, 3.4, 6.4, 0.4, door, "WoodPlanks", { lod = "near" })
				box(out, "BackDoorHead", "Block", a - 4.6, 7.75, ZB + 0.16, 4, 0.35, 0.34, "#fff3c4", "SmoothPlastic", { lod = "near" })
				box(out, "BackDoorStep", "Block", a - 4.6, 0.15, ZB + 1, 4.2, 1.9, 2, "#b9b0a2", "Concrete", { lod = "near", solid = true })
				box(out, "BackDoorKnob", "Ball", a - 3.4, 4.2, ZB + 0.3, 0.32, 0.32, 0.32, "#e0c060", "Metal", { lod = "fine" })
				box(out, "BackLamp", "Block", a - 4.6, 9, ZB + 0.35, 0.8, 0.9, 0.6, "#fff0c8", "Neon", { lod = "near", lamp = "#ffe2a8" })
				box(out, "BackLampCap", "Block", a - 4.6, 9.6, ZB + 0.45, 1.2, 0.3, 0.9, "#2b3a3c", "Metal", { lod = "fine" })
			end
			if k % 2 == 1 then
				-- The room's cooler on its pad, its pipe into the wall.
				box(out, "CoolerPad", "Block", a + 2.6, -0.2, ZB + 2, 3.6, 1, 2.8, "#b9b0a2", "Concrete", { lod = "near" })
				box(out, "Cooler", "Block", a + 2.6, 1.7, ZB + 2, 2.8, 2.8, 2.2, "#d5d9da", "Metal", { lod = "near", solid = true })
				box(out, "CoolerGrille", "Block", a + 2.6, 1.8, ZB + 3.12, 2.3, 2, 0.08, "#83898c", "DiamondPlate", { lod = "fine" })
				box(out, "CoolerPipe", "Block", a + 2.6, 2.2, ZB + 0.6, 0.25, 0.25, 0.8, "#8a5a3a", "Metal", { lod = "fine" })
			end
		end
	end
	-- The back's painted stripe, so the long wall reads from the desert side too, and the washing
	-- out on its line behind the middle rooms.
	box(out, "MotelStripe", "Block", 0, 2.1, ZB + 0.05, len + 0.4, 1.2, 0.14, "#e8b04a", "Plaster", { lod = "both" })
	do
		local z = ZB + 9
		for _, e in { -1, 1 } do
			post(out, "LinePost", e * 9, -1, z, 8, 0.4, "#7d654b", "Wood", { lod = "near", solid = true })
			box(out, "LineArm", "Block", e * 9, 6.8, z, 0.3, 0.3, 2.4, "#7d654b", "Wood", { lod = "fine" })
		end
		box(out, "WashLine", "Block", 0, 6.9, z, 18, 0.08, 0.08, "#efe9dc", "Fabric", { lod = "near" })
		for q, c in { "#ffffff", "#6aa9a0", "#ffffff", "#e8b04a", "#ffffff" } do
			local w = if q % 2 == 1 then 3 else 2
			local hgt = if q % 2 == 1 then 4 else 2.6
			box(out, "Washing", "Block", -7 + (q - 1) * 3.4, 6.9 - hgt / 2, z, w, hgt, 0.1, c, "Fabric", { lod = "near" })
		end
		box(out, "LaundryBasket", "Block", 3.4, 0.08, z + 1.6, 2, 1.4, 1.4, "#c9a468", "WoodPlanks", { lod = "near" })
		box(out, "BasketLinen", "Block", 3.4, 0.83, z + 1.6, 1.7, 0.4, 1.1, "#ffffff", "Fabric", { lod = "fine" })
	end
	box(out, "MotelRoof", "Block", 0, H + 0.4, D / 2 - 3, len + 1.6, 0.8, D + 8, "#c96f3b", "Slate", { lod = "both", solid = true })
	box(out, "MotelEave", "Block", 0, H - 0.2, -7.2, len + 1.6, 0.6, 0.3, trim, "SmoothPlastic", { lod = "near" })
	-- The walkway: a concrete strip in front, roof posts at its edge.
	box(out, "Walkway", "Block", 0, -0.25, -3.5, len, 0.5, 7, "#d9d2c3", "Concrete", { lod = "both", solid = true })
	local ROOM = 15
	local n = math.floor(len / ROOM)
	for k = 0, n do
		local a = -len / 2 + k * len / n
		box(out, "WalkPost", "Block", math.clamp(a, -len / 2 + 0.4, len / 2 - 0.4), H / 2 - 0.2, -6.8, 0.6, H - 0.4, 0.6, trim, "Metal", { lod = "near", solid = true })
	end
	for k = 0, n - 1 do
		local a = -len / 2 + (k + 0.5) * len / n
		local isOffice = office and k == 0
		-- The front wall either side of the door and window.
		-- (Thick enough for client/WindowRooms to cut a furnished room in behind the window.)
		box(out, "MotelFront", "Block", a, H / 2, 3.75, len / n - 0.02, H, 7.5, wall, "Plaster", { lod = "both", solid = true })
		box(out, "RoomDoor", "Block", a - 3.6, 3.6, -0.06, 3.4, 7.2, 0.2, if isOffice then "#f6c445" else door, "Wood", { lod = "near" })
		box(out, "DoorKnob", "Ball", a - 2.3, 3.6, -0.22, 0.3, 0.3, 0.3, "#c9a227", "Metal", { lod = "fine" })
		box(out, "RoomGlass", "Block", a + 2.6, 5.4, -0.04, 5.4, 4.2, 0.12, "#4f6d7a", "Glass", { lod = "near", t = 0.15, room = if isOffice then "office" else "hotel" })
		box(out, "RoomFrame", "Block", a + 2.6, 5.4, -0.02, 6, 4.8, 0.08, trim, "SmoothPlastic", { lod = "fine" })
		if isOffice then
			box(out, "SodaMachine", "Block", a + 6.3, 3.4, -1.5, 3, 6.8, 2.4, "#c62828", "SmoothPlastic", { lod = "near", solid = true })
			box(out, "SodaFront", "Block", a + 6.3, 4.6, -2.72, 2.2, 3.4, 0.06, "#ffebee", "SmoothPlastic", { lod = "fine", glow = true, text = "POP", tc = "#c62828", font = "LuckiestGuy", noFrame = true })
			box(out, "SodaSlot", "Block", a + 6.3, 1.4, -2.72, 1.8, 0.6, 0.06, "#1a1a1a", "SmoothPlastic", { lod = "fine" })
			box(out, "IceMachine", "Block", a + 9.6, 3, -1.5, 3, 6, 2.4, "#eceff1", "Metal", { lod = "near", solid = true })
			box(out, "IceWord", "Block", a + 9.6, 4.6, -2.72, 2.2, 1.2, 0.06, "#29b6f6", "SmoothPlastic", { lod = "fine", text = "ICE", tc = "#ffffff", font = "LuckiestGuy", noFrame = true })
			box(out, "OfficeSign", "Block", a, 9.6, -0.2, 7, 1.6, 0.2, "#2f7f86", "SmoothPlastic", { lod = "near", text = "OFFICE", tc = "#fff3c4", font = "LuckiestGuy", glow = true })
		else
			box(out, "RoomNumber", "Block", a - 3.6, 8, -0.2, 1.6, 1, 0.1, "#fff3c4", "SmoothPlastic", { lod = "fine", text = tostring(first + k), tc = "#2f7f86", font = "LuckiestGuy", noFrame = true })
			box(out, "AirUnit", "Block", a + 2.6, 2, -0.7, 3.2, 2.2, 1.4, "#e0e0e0", "Metal", { lod = "near" })
			box(out, "AirUnitGrille", "Block", a + 2.6, 2, -1.42, 2.6, 1.6, 0.06, "#9e9e9e", "DiamondPlate", { lod = "fine" })
			-- A plastic chair by every other door.
			if k % 2 == 0 then
				box(out, "MotelChair", "Block", a + 6.2, 1.2, -2.6, 1.8, 0.3, 1.8, "#f4f1ea", "SmoothPlastic", { lod = "fine" })
				box(out, "MotelChairBack", "Block", a + 6.2, 2.4, -1.8, 1.8, 2, 0.25, "#f4f1ea", "SmoothPlastic", { lod = "fine" })
				for _, c in { { -0.75, -0.75 }, { 0.75, -0.75 }, { -0.75, 0.75 }, { 0.75, 0.75 } } do
					box(out, "MotelChairLeg", "Block", a + 6.2 + c[1], 0.55, -2.6 + c[2], 0.15, 1.1, 0.15, "#e0dcd2", "SmoothPlastic", { lod = "fine" })
				end
			end
		end
	end
end

local function motelPieces(): { Piece }
	local out: { Piece } = {}
	local M = Town.MOTEL
	-- (A frame at the long wing's front middle, facing the road: a along the road (+v), b in (+u).)
	local len = M.v1 - M.v0
	-- Rooms 1-8, the first the office.
	local sub: { Piece } = {}
	roomRow(sub, len, 0, true)
	for _, p in sub do
		-- (Turned so the row runs along a: its own +x is our -a... built facing -b already.)
		table.insert(out, p)
	end
	return out
end

local function wingPieces(): { Piece }
	local out: { Piece } = {}
	local M = Town.MOTEL
	roomRow(out, M.wingU1 - M.u0 - 30, 8, false)
	return out
end

-- The pool in the motel's court: a sunken blue basin with a coping, ladder, loungers, umbrella,
-- a low fence and its gate.
local function poolPieces(): { Piece }
	local out: { Piece } = {}
	local PW, PL = 14, 26
	-- The deck round it (four strips, the basin open between them), the basin's tiled walls and
	-- floor below, the water a little under the coping.
	for _, e in { -1, 1 } do
		box(out, "PoolDeck", "Block", e * (PW / 2 + 2.5), -0.25, 0, 5, 0.5, PL + 10, "#e6dccb", "Concrete", { lod = "both", solid = true })
		box(out, "PoolDeck", "Block", 0, -0.25, e * (PL / 2 + 2.5), PW, 0.5, 5, "#e6dccb", "Concrete", { lod = "both", solid = true })
		box(out, "PoolTile", "Block", e * (PW / 2 + 0.15), -2, 0, 0.3, 4, PL, "#5fb8d8", "SmoothPlastic", { lod = "near", solid = true })
		box(out, "PoolTile", "Block", 0, -2, e * (PL / 2 + 0.15), PW, 4, 0.3, "#5fb8d8", "SmoothPlastic", { lod = "near", solid = true })
	end
	box(out, "PoolFloor", "Block", 0, -4.1, 0, PW, 0.3, PL, "#8fdcf2", "SmoothPlastic", { lod = "near", solid = true })
	box(out, "PoolWater", "Block", 0, -1.2, 0, PW, 1.6, PL, "#4fc3e8", "Glass", { lod = "both", t = 0.1 })
	for _, e in { -1, 1 } do
		box(out, "Coping", "Block", e * (PW / 2 + 0.3), 0.08, 0, 0.9, 0.22, PL + 1.5, "#f4f1ea", "Concrete", { lod = "near" })
		box(out, "Coping", "Block", 0, 0.08, e * (PL / 2 + 0.3), PW - 0.1, 0.22, 0.9, "#f4f1ea", "Concrete", { lod = "near" })
	end
	for _, e in { -0.6, 0.6 } do
		Kit.span(out, "PoolLadder", "Block", { PW / 2 - 0.3, 3, PL / 2 - 3 + e }, { PW / 2 - 0.9, -0.3, PL / 2 - 3 + e }, 0.18, 0.18, "#c0c4c8", "Metal", { lod = "fine" })
	end
	for k = 0, 2 do
		box(out, "LadderRung", "Block", PW / 2 - 0.5 - k * 0.15, 0.6 + k * 0.8, PL / 2 - 3, 0.12, 0.12, 1.2, "#c0c4c8", "Metal", { lod = "fine" })
	end
	Kit.umbrella(out, -PW / 2 - 3.2, 0, -PL / 4, HALF_PI, 2)
	Kit.umbrella(out, -PW / 2 - 3.2, 0, PL / 4, HALF_PI, 4)
	-- A low white fence round the deck, open at a gate.
	local fw, fl = PW + 10, PL + 10
	for _, e in { -1, 1 } do
		box(out, "PoolFenceRail", "Block", e * fw / 2, 2.2, 0, 0.2, 0.2, fl, "#f4f1ea", "Metal", { lod = "near" })
		box(out, "PoolFenceRail", "Block", e * fw / 2, 0.9, 0, 0.15, 0.15, fl, "#f4f1ea", "Metal", { lod = "fine" })
	end
	box(out, "PoolFenceRail", "Block", 0, 2.2, fl / 2, fw, 0.2, 0.2, "#f4f1ea", "Metal", { lod = "near" })
	for _, side in { -1, 1 } do
		box(out, "PoolFenceRail", "Block", side * (fw / 4 + 1.5), 2.2, -fl / 2, fw / 2 - 3, 0.2, 0.2, "#f4f1ea", "Metal", { lod = "near" })
	end
	for k = 0, 8 do
		local b = -fl / 2 + k * fl / 8
		for _, e in { -1, 1 } do
			post(out, "PoolFencePost", e * fw / 2, 0, b, 2.4, 0.25, "#f4f1ea", "Metal", { lod = "fine" })
		end
	end
	box(out, "PoolSign", "Block", fw / 2 - 3, 3.6, -fl / 2 - 0.2, 5, 1.6, 0.2, "#2f7f86", "SmoothPlastic", { lod = "near", text = "POOL", tc = "#fff3c4", font = "LuckiestGuy" })
	post(out, "PoolSignPost", fw / 2 - 3, 0, -fl / 2 - 0.4, 2.8, 0.25, "#9e9e9e", "Metal", { lod = "fine" })
	return out
end

-- The motel's sign: a tall teal pylon, a starburst on top, its name lit, VACANCY in neon.
local function motelSignPieces(): { Piece }
	local out: { Piece } = {}
	for _, a in { -5.5, 5.5 } do
		post(out, "SignPole", a, -0.5, 0, 19.5, 1.2, "#2f7f86", "Metal", { lod = "both", solid = true })
		box(out, "SignFoot", "Block", a, 0.5, 0, 2.6, 1, 2.6, "#d9d4c8", "Concrete", { lod = "near", solid = true })
	end
	box(out, "MotelBoard", "Block", 0, 22, 0, 16, 6, 1.2, "#2f7f86", "SmoothPlastic", { lod = "both" })
	box(out, "MotelBoardRim", "Block", 0, 22, 0, 16.6, 6.6, 0.8, "#fff3c4", "SmoothPlastic", { lod = "near" })
	for _, e in { -1, 1 } do
		box(out, "MotelName", "Block", 0, 23, e * 0.7, 14.6, 2.6, 0.2, "#2f7f86", "SmoothPlastic", { lod = "near", text = "STARLITE", tc = "#fff3c4", font = "LuckiestGuy", glow = true, noFrame = true, ry = if e > 0 then math.pi else 0 })
		box(out, "MotelName", "Block", 0, 20.5, e * 0.7, 12, 1.6, 0.2, "#2f7f86", "SmoothPlastic", { lod = "near", text = "MOTOR INN", tc = "#ffcf6e", font = "LuckiestGuy", glow = true, noFrame = true, ry = if e > 0 then math.pi else 0 })
		box(out, "Vacancy", "Block", 0, 15.6, e * 0.5, 9, 2, 0.2, "#1d2a2c", "SmoothPlastic", { lod = "near", text = "VACANCY", tc = "#ff5a7a", font = "LuckiestGuy", glow = true, noFrame = true, ry = if e > 0 then math.pi else 0 })
	end
	box(out, "VacancyBox", "Block", 0, 15.6, 0, 9.6, 2.6, 0.8, "#1d2a2c", "Metal", { lod = "near" })
	-- The star on top: a ball with eight points, lit.
	local sy = 28.6
	box(out, "StarCore", "Ball", 0, sy, 0, 2.6, 2.6, 2.6, "#ffd54f", "Neon", { lod = "both", lamp = "#ffd54f" })
	for k = 0, 7 do
		local a = k * math.pi / 4
		local len = if k % 2 == 0 then 3.4 else 2.2
		box(out, "StarPoint", "Block", math.cos(a) * (1 + len / 2), sy + math.sin(a) * (1 + len / 2), 0, len, 0.6, 0.6, "#ffd54f", "Neon", { lod = "near", rz = a, lamp = "#ffd54f" })
	end
	return out
end

-- ---- The water tower --------------------------------------------------------------------------

Town.TOWER = { u = 168, v = 9446 }

local function towerPieces(): { Piece }
	local out: { Piece } = {}
	local LEG, R = 30, 9
	local steel, tank = "#8d8d86", "#c9c3b4"
	for _, s in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		local du, dv = s[1] * 7, s[2] * 7
		post(out, "TowerFoot", du * 1.1, -0.5, dv * 1.1, 1.6, 2.2, "#d9d4c8", "Concrete", { lod = "near", solid = true })
		Kit.span(out, "TowerLeg", "Block", { du * 1.1, 0.5, dv * 1.1 }, { du * 0.78, LEG, dv * 0.78 }, 1, 1, steel, "Metal", { lod = "both", solid = true })
	end
	-- Cross bracing between the legs, two tiers.
	for _, y in { 9, 20 } do
		local f = 1.1 - (0.32 * y / LEG)
		for k = 0, 3 do
			local a0, a1 = k * HALF_PI + math.pi / 4, (k + 1) * HALF_PI + math.pi / 4
			local r = 7 * math.sqrt(2) * f
			Kit.span(out, "TowerBrace", "Block", { math.cos(a0) * r, y - 4, math.sin(a0) * r }, { math.cos(a1) * r, y + 4, math.sin(a1) * r }, 0.35, 0.35, steel, "Metal", { lod = "near" })
			Kit.span(out, "TowerBrace", "Block", { math.cos(a0) * r, y + 4, math.sin(a0) * r }, { math.cos(a1) * r, y - 4, math.sin(a1) * r }, 0.35, 0.35, steel, "Metal", { lod = "fine" })
			box(out, "TowerRing", "Block", (math.cos(a0) + math.cos(a1)) * r / 2, y, (math.sin(a0) + math.sin(a1)) * r / 2, r * math.sqrt(2) * 0.98, 0.5, 0.5, steel, "Metal", { lod = "near", ry = HALF_PI - (a0 + a1) / 2 })
		end
	end
	-- The tank: a drum with banded staves, a cone roof and a finial, a balcony round its foot.
	box(out, "Tank", "Cylinder", 0, LEG + 7, 0, 14, R * 2, R * 2, tank, "Metal", { lod = "both", rz = HALF_PI, solid = true })
	for _, y in { LEG + 1.5, LEG + 7, LEG + 12.5 } do
		box(out, "TankBand", "Cylinder", 0, y, 0, 0.5, R * 2 + 0.3, R * 2 + 0.3, "#7a756a", "Metal", { lod = "near", rz = HALF_PI })
	end
	box(out, "TankWord", "Block", 0, LEG + 7, -R - 0.75, 11, 3, 0.3, "#7a3b1f", "Metal", { lod = "near", text = "CACTUS JUNCTION", tc = "#fff3d6", font = "LuckiestGuy" })
	box(out, "TankWord", "Block", 0, LEG + 7, R + 0.75, 11, 3, 0.3, "#7a3b1f", "Metal", { lod = "near", text = "CACTUS JUNCTION", tc = "#fff3d6", font = "LuckiestGuy", ry = math.pi })
	for _, e in { -1, 1 } do
		for _, k in { -4, 4 } do
			box(out, "PlateBracket", "Block", k, LEG + 7, e * 8.7, 0.5, 2, 1.6, "#5a5a5a", "Metal", { lod = "fine" })
		end
	end
	box(out, "TankRoof", "Cylinder", 0, LEG + 14.6, 0, 1.2, R * 2 + 1, R * 2 + 1, "#8a5a3c", "Metal", { lod = "both", rz = HALF_PI })
	box(out, "TankCone", "Cylinder", 0, LEG + 16, 0, 1.6, R * 1.4, R * 1.4, "#8a5a3c", "Metal", { lod = "near", rz = HALF_PI })
	box(out, "TankCone", "Cylinder", 0, LEG + 17.2, 0, 1.2, R * 0.8, R * 0.8, "#8a5a3c", "Metal", { lod = "near", rz = HALF_PI })
	post(out, "Finial", 0, LEG + 17.6, 0, 2.4, 0.4, "#5a5a5a", "Metal", { lod = "fine" })
	box(out, "FinialBall", "Ball", 0, LEG + 20.2, 0, 0.9, 0.9, 0.9, "#c9a227", "Metal", { lod = "fine" })
	box(out, "Balcony", "Cylinder", 0, LEG - 0.1, 0, 0.4, R * 2 + 3, R * 2 + 3, "#7a756a", "DiamondPlate", { lod = "near", rz = HALF_PI, solid = true })
	for k = 0, 15 do
		local a = k * math.pi / 8
		post(out, "BalconyPost", math.cos(a) * (R + 1.3), LEG + 0.4, math.sin(a) * (R + 1.3), 3, 0.2, steel, "Metal", { lod = "fine" })
	end
	box(out, "BalconyRail", "Cylinder", 0, LEG + 3.4, 0, 0.2, R * 2 + 2.8, R * 2 + 2.8, steel, "Metal", { lod = "fine", rz = HALF_PI, t = 0 })
	-- A ladder up one leg.
	local lu, lv = 7.4, 0
	for _, e in { -0.7, 0.7 } do
		Kit.span(out, "LadderRail", "Block", { lu, 0, lv + e }, { lu * 0.86, LEG, lv + e }, 0.2, 0.2, steel, "Metal", { lod = "near" })
	end
	for k = 1, 28 do
		local y = k * (LEG / 29)
		box(out, "LadderRung", "Block", lu - (lu * 0.14) * y / LEG, y, lv, 0.15, 0.15, 1.4, steel, "Metal", { lod = "fine" })
	end
	return out
end

-- ---- The arch over the road, and the town's welcome sign --------------------------------------

Town.ARCH_V = 9318 -- where the arch stands across the road
local ARCH_HALF = 30 -- its piers' middles each side of the road's middle (clear of the verge)

local function archPieces(): { Piece }
	local out: { Piece } = {}
	-- (A frame at the road's middle: a across the road (+u), b along it.)
	local top = 28
	local stone, dark, wood = "#b0683f", "#8a4e2e", "#6b4a2c"
	for _, e in { -1, 1 } do
		local a = e * ARCH_HALF
		-- A pier of stacked sandstone blocks, each course a little offset, a cap on top.
		for k = 0, 8 do
			local w = 7 - (k % 2) * 0.6
			box(out, "ArchStone", "Block", a, k * 3 + 1.5, 0, w, 3, w, if k % 2 == 0 then stone else dark, "Sandstone", { lod = if k % 2 == 0 then "both" else "near", solid = true, ry = (k % 3) * 0.04 })
		end
		box(out, "ArchCap", "Block", a, 27.6, 0, 8, 1.2, 8, dark, "Sandstone", { lod = "both" })
		box(out, "ArchBoulder", "Ball", a + e * 4, 1.5, 3, 4.2, 3.4, 3.6, stone, "Sandstone", { lod = "near" })
		box(out, "ArchBoulder", "Ball", a + e * 3.5, 1.2, -3.4, 3.2, 2.6, 3, dark, "Sandstone", { lod = "near" })
		Town.saguaro(out, a + e * 9, 0, 2, 71 + e, 0.9)
		-- A lantern on each pier's road side.
		box(out, "ArchLamp", "Block", a - e * 3.8, 20, -1.6, 1, 1.4, 1, "#ffe3a3", "SmoothPlastic", { lod = "near", lamp = "#ffc46b" })
		box(out, "ArchLampCap", "Block", a - e * 3.8, 21, -1.6, 1.3, 0.4, 1.3, "#2b2b2b", "Metal", { lod = "fine" })
		box(out, "ArchLampArm", "Block", a - e * 3.6, 20.2, -0.8, 0.25, 0.25, 1.8, "#2b2b2b", "Metal", { lod = "fine" })
	end
	-- Two timber beams between the piers, the name board hung under the top one on chains.
	local span2 = ARCH_HALF * 2
	box(out, "ArchBeam", "Block", 0, 29.2, 0, span2 + 6, 2.2, 2.2, wood, "WoodPlanks", { lod = "both", solid = true })
	box(out, "ArchBeam", "Block", 0, top - 9.5, 0, span2 - 7, 1.2, 1.4, wood, "WoodPlanks", { lod = "near" })
	box(out, "ArchBoard", "Block", 0, top - 4, 0, span2 - 14, 6.4, 0.8, "#3b2416", "WoodPlanks", { lod = "both" })
	box(out, "ArchSign", "Block", 0, top - 4, -0.5, span2 - 16, 5.2, 0.2, "#3b2416", "Wood", { lod = "near", text = "SUNDOWN BADLANDS", tc = "#ffcf6e", font = "LuckiestGuy", glow = true, noFrame = true })
	box(out, "ArchSign", "Block", 0, top - 4, 0.5, span2 - 16, 5.2, 0.2, "#3b2416", "Wood", { lod = "near", text = "BACK TO THE FARMS", tc = "#ffcf6e", font = "LuckiestGuy", glow = true, noFrame = true, ry = math.pi })
	for _, e in { -1, 1 } do
		box(out, "ArchBoardTrim", "Block", e * ((span2 - 14) / 2 + 0.2), top - 4, 0, 0.5, 7, 1, "#c9a46a", "Wood", { lod = "near" })
		box(out, "ArchChain", "Block", e * ((span2 - 14) / 2 - 3), top - 0.2, 0, 0.2, 1.6, 0.2, "#3a3a3a", "Metal", { lod = "fine" })
	end
	box(out, "ArchBoardTrim", "Block", 0, top - 0.6, 0, span2 - 14, 0.5, 1, "#c9a46a", "Wood", { lod = "near" })
	box(out, "ArchBoardTrim", "Block", 0, top - 7.4, 0, span2 - 14, 0.5, 1, "#c9a46a", "Wood", { lod = "near" })
	-- A longhorn skull over the middle.
	Town.skull(out, 0, 30, -0.6, math.pi, 1.6)
	return out
end

-- The welcome board: CACTUS JUNCTION on two posts, a smaller board under it, a cactus beside.
local function welcomePieces(): { Piece }
	local out: { Piece } = {}
	for _, a in { -6.5, 6.5 } do
		post(out, "WelcomePost", a, -0.5, 0, 11, 0.9, "#5a4532", "Wood", { lod = "both", solid = true })
	end
	box(out, "WelcomeBoard", "Block", 0, 8, 0, 15, 4.6, 0.6, "#e8d2a6", "WoodPlanks", { lod = "both" })
	box(out, "WelcomeSign", "Block", 0, 8, -0.4, 14, 3.6, 0.2, "#e8d2a6", "Wood", { lod = "near", text = "CACTUS JUNCTION", tc = "#7a3b1f", font = "LuckiestGuy" })
	box(out, "WelcomeNote", "Block", 0, 4.2, -0.3, 12.4, 2, 0.4, "#7a3b1f", "Wood", { lod = "near", text = "POP. 12 AND A GECKO", tc = "#fff3d6", font = "LuckiestGuy" })
	Town.barrelCactus(out, 8.6, 0, -1, 5)
	Town.pricklyPear(out, -9.4, 0, -0.6, 6)
	return out
end

-- ---- Along the road: telephone poles, lanterns, cacti ------------------------------------------

local POLE_U = 21 -- the poles stand this far off the road's middle (the motel's side)
local POLE_STEP = 64
local POLE_V0, POLE_V1 = Desert.V_TOP + 140, Landscape.SUNDOWN_END - 20

local function poleSpot(v: number): Spot
	local x, z = at(POLE_U, v)
	local nx, nz = at(POLE_U, v + POLE_STEP)
	local last = v + POLE_STEP > POLE_V1
	return {
		x = x,
		y = Desert.sample(x, z).h + SINK,
		z = z,
		yaw = 0,
		kind = "pole",
		make = function()
			local out: { Piece } = {}
			Town.pole(out, 0, 0, 0, yawOf(0, 1), if last then nil else { nx - x, nz - z })
			return out
		end,
	}
end

-- Cacti and rocks over the pad round the buildings, kept off the road, the forecourts and every
-- building's footprint (Town.clear).
local KEEP: { { number } } = {
	-- u0, u1, v0, v1 (with a margin round each)
	{ -150, -16, GAS_V0 - 6, GAS_V1 + 6 }, -- the gas station's forecourt and mini mart
	{ -95, -16, 9516, 9666 }, -- the shops, their boardwalk and car park
	{ 16, 186, 9370, 9560 }, -- the motel, its court, pool and wing
	{ 140, 196, 9420, 9472 }, -- the water tower
	{ -48, 48, Town.ARCH_V - 14, Town.ARCH_V + 14 }, -- the arch
	{ 24, 54, Town.ARCH_V + 22, Town.ARCH_V + 46 }, -- the welcome board
}
Town.KEEP = KEEP
function Town.clear(u: number, v: number, margin: number?): boolean
	local m = margin or 0
	if math.abs(u) < Landscape.SHOULDER + 8 + m then
		return false
	end
	-- (Nor on the desert's roads out of town.)
	local x, z = at(u, v)
	local d, _, kind = Landscape.road(x, z)
	if kind == Landscape.DESERT and d < Landscape.SHOULDER + 8 + m then
		return false
	end
	-- (Nor on the rally's track, shared/Desert.RALLY.)
	if Desert.track(u, v) < Desert.TRACK_HALF + 6 + m then
		return false
	end
	for _, k in KEEP do
		if u > k[1] - m and u < k[2] + m and v > k[3] - m and v < k[4] + m then
			return false
		end
	end
	return true
end

local SCATTER = 80 -- its cells
local function scatterCells(each: (number, number, number) -> ())
	local i = 0
	for u0 = -J.hu - 60, J.hu + 60 - 1, SCATTER do
		for v0 = J.v - J.hv - 60, J.v + J.hv + 60 - 1, SCATTER do
			i += 1
			each(i, u0, v0)
		end
	end
end
-- Where each cactus or boulder may stand (shared/DesertCover's grass and sage keep off them).
function Town.scatterPoints(): { { number } }
	local list = {}
	scatterCells(function(i, u0, v0)
		for k = 0, 3 do
			table.insert(list, { u0 + Kit.hash(i, k * 3) * SCATTER, v0 + Kit.hash(i, k * 3 + 1) * SCATTER })
		end
	end)
	return list
end

local function scatterSpot(i: number, u0: number, v0: number, size: number): Spot
	local cx, cz = at(u0 + size / 2, v0 + size / 2)
	return {
		x = cx,
		y = GROUND + SINK,
		z = cz,
		yaw = 0,
		kind = "cacti",
		make = function()
			local out: { Piece } = {}
			for k = 0, 3 do
				local du, dv = Kit.hash(i, k * 3) * size, Kit.hash(i, k * 3 + 1) * size
				local u, v = u0 + du, v0 + dv
				if not Town.clear(u, v, 6) then
					continue
				end
				local x, z = at(u, v)
				local g = Desert.sample(x, z).h
				local lu, lv = x - cx, z - cz
				local pick = Kit.hash(i, k * 3 + 2)
				if pick < 0.35 then
					Town.saguaro(out, lu, g - GROUND, lv, i * 31 + k, 0.8 + 0.4 * Kit.hash(i, k + 50))
				elseif pick < 0.6 then
					Town.barrelCactus(out, lu, g - GROUND, lv, i * 31 + k)
				elseif pick < 0.8 then
					Town.pricklyPear(out, lu, g - GROUND, lv, i * 31 + k)
				else
					-- A sandstone boulder or two, half sunk.
					local s = 2.5 + 3 * Kit.hash(i, k + 60)
					box(out, "Boulder", "Ball", lu, g - GROUND + s * 0.25, lv, s * 1.3, s, s * 1.1, if k % 2 == 0 then "#b0683f" else "#c98a5a", "Sandstone", { lod = "near", solid = s > 3.5, ry = Kit.hash(i, k + 70) * 3 })
				end
			end
			return out
		end,
	}
end

-- ---- Spots ------------------------------------------------------------------------------------

-- The lowest ground under these (u, v) points (a sign's posts, an arch's piers): stood there, no
-- foot floats where the pad eases down to the desert floor.
local function groundUnder(pts: { { number } }): number
	local low = math.huge
	for _, p in pts do
		local x, z = at(p[1], p[2])
		low = math.min(low, Desert.sample(x, z).h)
	end
	return low
end

-- The Sundown Gap road's paint (Studio 2026-12-25: bare Terrain asphalt read as unfinished, its
-- voxel edges ragged): a dashed yellow middle line and a solid white line along each edge, from the
-- Farm Loop's corner to the road's end in town. One spot every PAINT_RUN of the road's points
-- (shared/Landscape.SUNDOWN_ROAD, 10 studs apart), each line a piece per point (bent with the road,
-- pitched with its rise), laid on the asphalt: its top PAINT_UP over it, its foot in the ground.
local PAINT_RUN = 12
local PAINT_UP = 0.25
local PAINT_EDGE = Landscape.ROAD_HALF - 1.4 -- the white lines' middles, off the road's middle
Town.PAINT_EDGE = PAINT_EDGE
-- (How near (x, z) comes to any of these roads' middles.)
local function nearestOf(roads: { { { number } } }, x: number, z: number): number
	local best = math.huge
	for _, r in roads do
		for i = 1, #r - 1 do
			local a, b = r[i], r[i + 1]
			if math.abs(a[1] - x) < 60 and math.abs(a[2] - z) < 60 then
				local dx, dz = b[1] - a[1], b[2] - a[2]
				local len2 = dx * dx + dz * dz
				local t = if len2 > 0 then math.clamp(((x - a[1]) * dx + (z - a[2]) * dz) / len2, 0, 1) else 0
				local px, pz = a[1] + dx * t - x, a[2] + dz * t - z
				best = math.min(best, math.sqrt(px * px + pz * pz))
			end
		end
	end
	return best
end

-- One road's paint, its points first..last; where another road (others) joins or crosses it, its
-- edge lines stop short so the other road's mouth stays open, and its middle line too.
-- Where the railway crosses the desert's roads (shared/DesertSites' level crossings), found once.
local crossings: { { number } }? = nil
function Town.railCrossings(): { { number } }
	if not crossings then
		local list = {}
		for _, p in shared("DesertSites").RAIL do
			if Landscape.road(p[1], p[2]) < Landscape.SHOULDER + 2 then
				table.insert(list, { p[1], p[2] })
			end
		end
		crossings = list
	end
	return crossings :: { { number } }
end

local function paintRoad(out: { Spot }, pts: { { number } }, first: number, last: number, others: { { { number } } })
	local i0 = first
	while i0 < last do
		local i1 = math.min(i0 + PAINT_RUN, last)
		local a, b = pts[i0], pts[i1]
		local ox, oz = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
		local oy = math.min(a[3], b[3])
		local yaw = math.atan2(b[1] - a[1], b[2] - a[2])
		local cy, sy = math.cos(yaw), math.sin(yaw)
		local from, to = i0, i1
		table.insert(out, { x = ox, y = oy + SINK, z = oz, yaw = yaw, kind = "roadpaint", make = function()
			local list: { Piece } = {}
			for k = from, to - 1 do
				local p, q = pts[k], pts[k + 1]
				local dx, dz, dy = q[1] - p[1], q[2] - p[2], q[3] - p[3]
				local len = math.sqrt(dx * dx + dz * dz)
				local nx, nz = dz / len, -dx / len -- across the road
				local ry = math.atan2(dx, dz) - yaw
				local rx = -math.atan2(dy, len)
				local function line(n: string, off: number, w: number, c: string, clear: number)
					local gx, gz = (p[1] + q[1]) / 2 + nx * off, (p[2] + q[2]) / 2 + nz * off
					if #others > 0 and nearestOf(others, gx, gz) < clear then
						return
					end
					-- (None on Gulch City's old dirt street.)
					if math.max(math.abs(gx), math.abs(gz)) > Landscape.REACH and Desert.dirtStreet(gx, gz) then
						return
					end
					-- (None over the railway's level crossings: its planks are there.)
					for _, c in Town.railCrossings() do
						if (gx - c[1]) ^ 2 + (gz - c[2]) ^ 2 < 64 then
							return
						end
					end
					local wx, wz = gx - ox, gz - oz
					local lu, lv = wx * cy - wz * sy, wx * sy + wz * cy
					-- (On the ground as written, which by the world's edge eases a little off the
					-- road's own top.)
					local g = if math.max(math.abs(gx), math.abs(gz)) > Landscape.REACH then Desert.sample(gx, gz).h else Landscape.sample(gx, gz).h
					-- (Over the Coyote gorge the road is the bridge's deck: on it, not down there.)
					local top = (p[3] + q[3]) / 2
					if g < top - 1 then
						g = top + 0.2
					end
					local y = g + PAINT_UP - 0.2 - oy
					-- (A touch longer than its stretch, so the joins close where the road bends.)
					box(list, n, "Block", lu, y, lv, w, 0.4, len + 0.3, c, "SmoothPlastic", { lod = "near", ry = ry, rx = rx, proud = PAINT_UP, low = 0.05 }) -- (low: as RoadPaint.LOW)
				end
				line("RoadEdgeLine", PAINT_EDGE, 0.7, "#f2eee4", Landscape.ROAD_HALF + 3)
				line("RoadEdgeLine", -PAINT_EDGE, 0.7, "#f2eee4", Landscape.ROAD_HALF + 3)
				if k % 2 == 0 then
					line("RoadCentreLine", 0, 0.6, "#f2c230", Landscape.ROAD_HALF)
				end
			end
			return list
		end })
		i0 = i1
	end
end

local function roadPaintSpots(out: { Spot })
	local pts = Landscape.SUNDOWN_ROAD
	-- (Clear of the Farm Loop's own asphalt at the start; to the road's last stretch in town.)
	local first, last = 9, #pts - 2
	while last > first do
		local _, v = Desert.frame(pts[last][1], pts[last][2])
		if v <= Landscape.SUNDOWN_END - 20 then
			break
		end
		last -= 1
	end
	paintRoad(out, pts, first, last, {})
	-- The desert's own roads (Landscape.DESERT_ROADS), each clear of the others where they meet.
	local names = {}
	for name in Landscape.DESERT_ROADS do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		local others = {}
		for _, o in names do
			if o ~= name then
				table.insert(others, Landscape.DESERT_ROADS[o])
			end
		end
		local road = Landscape.DESERT_ROADS[name]
		paintRoad(out, road, 1, #road, others)
	end
end

-- The spot for a building whose frame's middle front is (u, v), its +z running along (du, dv).
local function spot(kind: string, u: number, v: number, du: number, dv: number, y: number, make: () -> { Piece }, city: boolean?): Spot
	local x, z = at(u, v)
	return { x = x, y = y + SINK, z = z, yaw = yawOf(du, dv), kind = kind, city = city, make = make }
end

-- A flat slab over u0..u1, v0..v1 (the forecourt, the car parks), top at FLOOR, in pieces.
local function slabSpot(kind: string, u0: number, u1: number, v0: number, v1: number, c: string, m: string): Spot
	local cu, cv = (u0 + u1) / 2, (v0 + v1) / 2
	return spot(kind, cu, cv, 0, 1, GROUND, function()
		local out: { Piece } = {}
		local nu = math.ceil((u1 - u0) / 40)
		local nv = math.ceil((v1 - v0) / 40)
		-- (yawOf(0, 1) points +z along +v, so +x is +u.)
		for i = 0, nu - 1 do
			for j = 0, nv - 1 do
				local w, l = (u1 - u0) / nu, (v1 - v0) / nv
				local uu = u0 + (i + 0.5) * w - cu
				local vv = v0 + (j + 0.5) * l - cv
				box(out, kind, "Block", uu, -0.3, vv, w + 0.02, 1, l + 0.02, c, m, { lod = "both", solid = true })
			end
		end
		return out
	end)
end

function Town.spots(_season: string?): { Spot }
	local out: { Spot } = {}
	local G = Town.GAS
	-- Last Chance Gas: its forecourt, the mini mart, the canopy and pumps, the pylon.
	table.insert(out, slabSpot("Forecourt", G.u + 0.5, -Landscape.SHOULDER - 1, GAS_V0, GAS_V1, "#cfc8ba", "Concrete"))
	table.insert(out, spot("gas", G.u, G.v, -1, 0, FLOOR, gasPieces, true))
	table.insert(out, spot("canopy", G.canopyU, G.v, -1, 0, GROUND + 0.2, canopyPieces, true))
	table.insert(out, spot("pylon", -Landscape.SHOULDER - 12, GAS_V0 + 8, 0, 1, groundUnder({ { -Landscape.SHOULDER - 20, GAS_V0 + 8 }, { -Landscape.SHOULDER - 4, GAS_V0 + 8 } }), pylonPieces))
	-- The Rusty Spur and Prickly Pete's on their boardwalk, their car park in front.
	for i, shop in Town.SHOPS do
		local x, z, yaw = shopFrame(shop)
		table.insert(out, { x = x, y = FLOOR + SINK, z = z, yaw = yaw, kind = "shop", city = true, make = function()
			local pieces: { Piece } = {}
			shopHouse(pieces, shop, i)
			return pieces
		end })
	end
	do
		local s0, s1 = Town.SHOPS[1], Town.SHOPS[#Town.SHOPS]
		local mv = ((s0.v - s0.w / 2 - 2) + (s1.v + s1.w / 2 + 2)) / 2
		-- (Its frame: +z toward the road, +x along -v... yawOf(1, 0) points +z along +u.)
		table.insert(out, spot("boardwalk", s0.u, mv, 1, 0, FLOOR, function()
			return boardwalkPieces()
		end, true))
	end
	table.insert(out, spot("eatsign", -Landscape.SHOULDER - 6, Town.SHOPS[1].v + 27, 0, 1, groundUnder({ { -Landscape.SHOULDER - 6, Town.SHOPS[1].v + 27 } }), eatSignPieces))
	table.insert(out, spot("picnic", -64, (Town.SHOPS[1].v + Town.SHOPS[2].v) / 2 + 2, 1, 0, groundUnder({ { -77, 9588 }, { -51, 9588 }, { -64, 9584 }, { -64, 9592 } }), picnicPieces))
	-- The Starlite Motor Inn: the long wing facing the road, the short wing, the pool, the sign.
	local M = Town.MOTEL
	table.insert(out, slabSpot("MotelLot", 26, M.u0 - 7.5, M.v0, M.v1 - 4, "#c7bfae", "Concrete"))
	table.insert(out, spot("motel", M.u0, (M.v0 + M.v1) / 2, 1, 0, FLOOR, motelPieces, true))
	table.insert(out, spot("wing", (M.u0 + M.wingU1) / 2 + 15, M.wingV + 30, 0, 1, FLOOR, wingPieces, true))
	table.insert(out, spot("pool", 48, M.v1 + 18, 1, 0, FLOOR, poolPieces))
	table.insert(out, spot("motelsign", 30, M.v0 - 6, 0, 1, groundUnder({ { 30, M.v0 - 6 } }), motelSignPieces))
	-- The water tower behind it.
	table.insert(out, spot("tower", Town.TOWER.u, Town.TOWER.v, -1, 0, groundUnder({ { Town.TOWER.u - 8, Town.TOWER.v - 8 }, { Town.TOWER.u + 8, Town.TOWER.v + 8 }, { Town.TOWER.u - 8, Town.TOWER.v + 8 }, { Town.TOWER.u + 8, Town.TOWER.v - 8 } }), towerPieces))
	-- The arch over the road at the town's edge, the welcome board after it.
	table.insert(out, spot("arch", 0, Town.ARCH_V, 0, 1, groundUnder({ { -ARCH_HALF, Town.ARCH_V }, { ARCH_HALF, Town.ARCH_V } }), archPieces))
	table.insert(out, spot("welcome", 38, Town.ARCH_V + 34, 0, 1, groundUnder({ { 31, Town.ARCH_V + 34 }, { 45, Town.ARCH_V + 34 } }), welcomePieces))
	-- Telephone poles down the road.
	local v = POLE_V0
	while v <= POLE_V1 do
		table.insert(out, poleSpot(v))
		v += POLE_STEP
	end
	-- The road's paint, the Farm Loop to town.
	roadPaintSpots(out)
	-- Lanterns along the forecourt and the motel's lot.
	for _, lv in { GAS_V0 + 30, GAS_V1 - 10, 9500, 9592, 9662 } do
		local x, z = at(-Landscape.SHOULDER - 3, lv)
		table.insert(out, { x = x, y = GROUND + SINK, z = z, yaw = yawOf(-1, 0), kind = "lantern", make = function()
			local list: { Piece } = {}
			Town.lantern(list, 0, 0, 0, math.pi)
			return list
		end })
	end
	-- Cacti and boulders round town.
	scatterCells(function(i, u0, v0)
		table.insert(out, scatterSpot(i, u0, v0, SCATTER))
	end)
	return Kit.dressSpots(out)
end

return Town
