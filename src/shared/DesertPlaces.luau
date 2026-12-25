--!strict
-- The Sundown Badlands' landmarks out on the open desert (desert step 2b; shared/Desert has the
-- ground, shared/DesertSites the bridge, railway and mine): Hoodoo Valley and its great sun dial at
-- the Hoodoo Road's end, the lookout on top of Eagle Mesa, the Bone Ridge dig site at the Salt
-- Road's end, and Gulch City, the ghost town on the Gulch Road.
--
-- Spots as client/Farmland draws them (FarmProps' shape: pieces in a frame at x, y, z turned yaw,
-- +z along the yaw, each piece's y its middle; y includes SINK).

local function shared(name: string): any
	local env = getfenv(1) :: any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Desert = shared("Desert")
local Landscape = shared("Landscape")
local Kit = shared("IslandKit")

local Places = {}

type Piece = { [string]: any }
type Spot = { [string]: any }

local HALF_PI = math.pi / 2
local SINK = 0.6
local box, post, span = Kit.box, Kit.post, Kit.span
local hash = Kit.hash

local function at(u: number, v: number): (number, number)
	return Desert.toWorld(u, v)
end
local function ground(x: number, z: number): number
	return Desert.sample(x, z).h
end
-- yaw for a frame whose +z runs along (du, dv) in the desert's frame.
local function yawOf(du: number, dv: number): number
	local R2 = math.sqrt(0.5)
	return math.atan2((du + dv) * R2, (dv - du) * R2)
end
Places.yawOf = yawOf

-- Whether nothing of the desert's roads is within m of (u, v).
local function offRoad(u: number, v: number, m: number): boolean
	local x, z = at(u, v)
	return Landscape.road(x, z) > Landscape.SHOULDER + m
end

local function spotAt(kind: string, u: number, v: number, du: number, dv: number, y: number?, make: () -> { Piece }, extra: { [string]: any }?): Spot
	local x, z = at(u, v)
	local s: Spot = { x = x, y = (y or ground(x, z)) + SINK, z = z, yaw = yawOf(du, dv), kind = kind, make = make }
	if extra then
		for k, val in extra do
			s[k] = val
		end
	end
	return s
end

local ROCK = { "#b25d3a", "#c97a4f", "#a14f30", "#d39a6b", "#9a4a2e" }

-- ---- Hoodoo Valley ----------------------------------------------------------------------------

Places.HOODOO = { u = 140, v = 11400, ru = 300, rv = 170 }
Places.DIAL = { u = Desert.PADS.dial.u, v = Desert.PADS.dial.v, r = 26 }

-- A hoodoo: a spire of red rock in eroded bands, pinched at its necks, a dark cap rock balanced on
-- top, scree round its foot. (At 0, 0, 0, standing up.)
function Places.hoodoo(out: { Piece }, seed: number, scale: number?)
	local k = scale or 1
	local H = (16 + 26 * hash(seed, 1, 801)) * k
	local D = (5 + 5 * hash(seed, 2, 801)) * k
	local n = 4 + math.floor(hash(seed, 3, 801) * 3)
	local y = 0
	local dia = D
	for i = 0, n - 1 do
		local h = H / n * (0.8 + 0.4 * hash(seed, 10 + i, 801))
		local neck = if i % 2 == 1 then 0.7 else 1
		local d = dia * neck * (1 - 0.32 * i / n)
		local c = ROCK[(seed + i) % #ROCK + 1]
		post(out, "HoodooBand", 0, y - (if i == 0 then 1.5 else 0), 0, h + (if i == 0 then 1.5 else 0), d, c, "Sandstone", { lod = "both", solid = true })
		-- (A rounded bulge in the band's middle, so it reads as worn rock, not a pipe.)
		if neck == 1 then
			box(out, "HoodooBulge", "Ball", 0, y + h / 2, 0, d * 1.12, d * 1.12, d * 1.12, c, "Sandstone", { lod = "near" })
		end
		y += h
	end
	-- The cap rock: a wider, darker slab, a little askew.
	local cd = dia * (1.1 + 0.4 * hash(seed, 4, 801)) * 0.8
	box(out, "HoodooCap", "Cylinder", 0, y + 0.9 * k, 0, 1.8 * k, cd, cd, "#6f3f2a", "Slate", { lod = "both", rz = HALF_PI, rx = 0.08 * (hash(seed, 5, 801) - 0.5) })
	-- Scree: a few rocks fallen round its foot.
	for i = 0, 2 do
		local a = hash(seed, 20 + i, 801) * math.pi * 2
		local r = D * 0.7 + 2
		local s = (1.6 + 1.8 * hash(seed, 30 + i, 801)) * k
		box(out, "HoodooScree", "Ball", math.cos(a) * r, s * 0.25, math.sin(a) * r, s, s, s, ROCK[(seed + i + 2) % #ROCK + 1], "Sandstone", { lod = "near" })
	end
end

-- The places the hoodoos stand, round the valley (off the road and the dial's plaza).
function Places.hoodooSpots(): { { number } }
	local H = Places.HOODOO
	local list = {}
	local i = 0
	for gu = -H.ru, H.ru, 34 do
		for gv = -H.rv, H.rv, 34 do
			i += 1
			local u = H.u + gu + 22 * (hash(i, 1, 802) - 0.5)
			local v = H.v + gv + 22 * (hash(i, 2, 802) - 0.5)
			local e = ((u - H.u) / H.ru) ^ 2 + ((v - H.v) / H.rv) ^ 2
			-- (Thicker toward the valley's middle, thinning out at its edges.)
			if e < 1 and hash(i, 3, 802) > 0.25 + 0.55 * e then
				local du, dv = u - Places.DIAL.u, v - Places.DIAL.v
				if math.sqrt(du * du + dv * dv) > Places.DIAL.r + 26 and offRoad(u, v, 14) then
					table.insert(list, { u, v, i })
				end
			end
		end
	end
	return list
end

-- The great sun dial: a round stone plaza, twelve hour stones, a tall gnomon, a low ring wall with
-- four ways in, braziers, a plaque. (At its middle, +z toward the road it's reached from.)
local STONE, STONE_DARK, GOLD = "#d8b48a", "#a87e58", "#c9a34a"
local function dialPieces(): { Piece }
	local out: { Piece } = {}
	local R = Places.DIAL.r
	-- The plaza: a round paved floor, its rim of darker kerb stones, a sun inlaid in its middle.
	box(out, "DialFloor", "Cylinder", 0, 0.1, 0, 1.2, R * 2, R * 2, STONE, "Sandstone", { lod = "both", rz = HALF_PI, solid = true })
	box(out, "DialRing", "Cylinder", 0, 0.12, 0, 1.2, R * 1.3, R * 1.3, STONE_DARK, "Sandstone", { lod = "near", rz = HALF_PI })
	box(out, "DialInner", "Cylinder", 0, 0.14, 0, 1.2, R * 1.2, R * 1.2, STONE, "Sandstone", { lod = "near", rz = HALF_PI })
	box(out, "DialSun", "Cylinder", 0, 0.16, 0, 1.2, 6, 6, GOLD, "Metal", { lod = "near", rz = HALF_PI })
	for k = 0, 11 do
		local a = k * math.pi / 6
		-- The sun's rays, inlaid; and the hour stones round the plaza, their numbers on them.
		local ray = box(out, "DialRay", "Block", math.sin(a) * 4.6, 0.16, math.cos(a) * 4.6, 0.5, 1.2, 3, GOLD, "Metal", { lod = "fine" })
		ray.ry = a
		local sx, sz = math.sin(a) * (R - 3), math.cos(a) * (R - 3)
		local stone = box(out, "HourStone", "Block", sx, 2.2, sz, 2.4, 3.6, 1.4, STONE_DARK, "Sandstone", { lod = "both", solid = true, text = ({ "XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI" })[k + 1], tc = "#3b2416", font = "LuckiestGuy", noFrame = true })
		-- (Its words face the middle: its front, local -z, turned in.)
		stone.ry = a
		box(out, "HourCap", "Block", sx, 4.15, sz, 2.8, 0.3, 1.8, STONE, "Sandstone", { lod = "fine", ry = a })
	end
	-- The gnomon: a tall stone blade rising to the north-west (toward -u), its sloped edge capped in
	-- bronze, standing on a stepped base.
	box(out, "GnomonBase", "Block", 0, 0.9, 0, 7, 1.2, 7, STONE_DARK, "Sandstone", { lod = "both", solid = true })
	box(out, "GnomonStep", "Block", 0, 1.8, 0, 5, 0.8, 5, STONE, "Sandstone", { lod = "near", solid = true })
	local tipY, back = 22, 9
	span(out, "Gnomon", "Block", { 0, 2.2, 2.2 }, { 0, tipY, -back }, 1.6, 4, STONE_DARK, "Sandstone", { lod = "both", solid = true })
	span(out, "GnomonEdge", "Block", { 0, 4.3, 2.6 }, { 0, tipY + 1.9, -back + 0.6 }, 0.9, 0.5, GOLD, "Metal", { lod = "near" })
	box(out, "GnomonPillar", "Block", 0, (2.2 + tipY) / 2, -back, 2.2, tipY - 2.2, 2.2, STONE_DARK, "Sandstone", { lod = "both", solid = true })
	box(out, "GnomonFinial", "Ball", 0, tipY + 0.8, -back, 2.6, 2.6, 2.6, GOLD, "Metal", { lod = "near" })
	-- The ring wall: four quarters, gaps to come in by, braziers on the gaps' posts.
	for q = 0, 3 do
		local a0 = q * HALF_PI + 0.28
		local a1 = (q + 1) * HALF_PI - 0.28
		local steps = 5
		for s = 0, steps - 1 do
			local b0 = a0 + (a1 - a0) * s / steps
			local b1 = a0 + (a1 - a0) * (s + 1) / steps
			span(out, "DialWall", "Block", { math.sin(b0) * (R + 1), 1.4, math.cos(b0) * (R + 1) }, { math.sin(b1) * (R + 1), 1.4, math.cos(b1) * (R + 1) }, 1.6, 2.8, STONE_DARK, "Sandstone", { lod = "both", solid = true })
			span(out, "DialWallCap", "Block", { math.sin(b0) * (R + 1), 2.95, math.cos(b0) * (R + 1) }, { math.sin(b1) * (R + 1), 2.95, math.cos(b1) * (R + 1) }, 2, 0.3, STONE, "Sandstone", { lod = "near" })
		end
		for _, a in { a0 - 0.06, a1 + 0.06 } do
			local px, pz = math.sin(a) * (R + 1), math.cos(a) * (R + 1)
			box(out, "DialGatePost", "Block", px, 2.2, pz, 2.4, 4.4, 2.4, STONE_DARK, "Sandstone", { lod = "both", solid = true })
			post(out, "BrazierStem", px, 4.4, pz, 0.9, 0.8, "#4a3a2e", "Metal", { lod = "near" })
			box(out, "Brazier", "Cylinder", px, 5.6, pz, 1, 2.4, 2.4, "#3b2f26", "Metal", { lod = "near", rz = HALF_PI })
			box(out, "BrazierCoals", "Cylinder", px, 6.05, pz, 0.2, 1.9, 1.9, "#2b2220", "Slate", { lod = "fine", rz = HALF_PI })
		end
	end
	-- A flagstone path out to the road's end (+z).
	for k = 0, 6 do
		local z = R + 2 + k * 3.2
		box(out, "DialPath", "Block", 0, 0.1, z, 7 - (k % 2) * 0.6, 1, 2.9, if k % 2 == 0 then STONE else STONE_DARK, "Sandstone", { lod = "near", solid = true })
	end
	-- The plaque by the way in from the road (+z): its riddle, the first hint of what's below.
	box(out, "DialPlinth", "Block", 13, 1.3, R + 6, 3, 2.6, 1.6, STONE_DARK, "Sandstone", { lod = "near", solid = true })
	local plaque = box(out, "DialPlaque", "Block", 13, 3.6, R + 6, 9, 3.6, 0.4, "#6b4b2a", "Metal", { lod = "near", text = "WHEN THE SUN GOES DOWN THE SANDS REMEMBER", tc = "#f3d27a", font = "LuckiestGuy", rx = -0.25 })
	plaque.ry = math.pi -- (read walking in from the road: its front toward +z)
	return out
end

-- ---- Eagle Mesa's lookout ---------------------------------------------------------------------

local WOOD, WOOD_DARK = "#7a5d43", "#55402e"
local function lookoutPieces(): { Piece }
	local out: { Piece } = {}
	-- A timber platform on stilts on the mesa's flat top, a rail round it, a shade roof, a brass
	-- telescope on its stand, a flag, its name board facing out toward Cactus Junction (+z).
	local S, U = 18, 7 -- its size, its deck's height
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			post(out, "LookoutLeg", a * (S / 2 - 1), -1.5, b * (S / 2 - 1), U + 1.5, 1.4, WOOD_DARK, "Wood", { lod = "both", solid = true })
			post(out, "LookoutPost", a * (S / 2 - 1), U, b * (S / 2 - 1), 9, 0.9, WOOD, "Wood", { lod = "both" })
			span(out, "LookoutBrace", "Block", { a * (S / 2 - 1), 0.5, b * (S / 2 - 1) }, { a * (S / 2 - 1), U - 0.6, -b * (S / 2 - 1) * 0.1 }, 0.5, 0.6, WOOD_DARK, "Wood", { lod = "near" })
		end
	end
	box(out, "LookoutDeck", "Block", 0, U + 0.3, 0, S, 0.6, S, WOOD, "WoodPlanks", { lod = "both", solid = true })
	box(out, "LookoutJoist", "Block", 0, U - 0.4, 0, S - 1, 0.8, 1, WOOD_DARK, "Wood", { lod = "near" })
	for _, a in { -1, 1 } do
		box(out, "LookoutRail", "Block", a * (S / 2 - 1), U + 3.6, 0, 0.4, 0.4, S - 1, WOOD, "Wood", { lod = "near" })
		box(out, "LookoutRail", "Block", 0, U + 3.6, a * (S / 2 - 1), S - 1, 0.4, 0.4, WOOD, "Wood", { lod = "near" })
		box(out, "LookoutMidRail", "Block", a * (S / 2 - 1), U + 2, 0, 0.3, 0.3, S - 1, WOOD_DARK, "Wood", { lod = "fine" })
		box(out, "LookoutMidRail", "Block", 0, U + 2, a * (S / 2 - 1), S - 1, 0.3, 0.3, WOOD_DARK, "Wood", { lod = "fine" })
	end
	-- The roof: a shallow pitched shade on the corner posts.
	for _, a in { -1, 1 } do
		box(out, "LookoutRoof", "Block", a * S / 4, U + 9.6, 0, S / 2 + 1.4, 0.4, S + 2, "#8a3b2a", "CorrugatedPlate", { lod = "both", rz = -a * 0.22 })
	end
	box(out, "LookoutRidge", "Block", 0, U + 10.6, 0, 0.8, 0.5, S + 2.2, WOOD_DARK, "Wood", { lod = "near" })
	-- The telescope on its tripod, pointing out over the desert.
	for k = 0, 2 do
		local a = k * math.pi * 2 / 3
		span(out, "ScopeLeg", "Block", { 4 + math.cos(a) * 1.3, U + 0.6, 4 + math.sin(a) * 1.3 }, { 4, U + 4, 4 }, 0.25, 0.25, "#3a3a3a", "Metal", { lod = "near" })
	end
	span(out, "Telescope", "Block", { 4, U + 4.3, 2.8 }, { 4, U + 5.2, 6.4 }, 0.9, 0.9, "#b08d3c", "Metal", { lod = "near" })
	span(out, "TelescopeEye", "Block", { 4, U + 4.1, 2.2 }, { 4, U + 4.3, 2.9 }, 0.5, 0.5, "#2b2523", "Metal", { lod = "fine" })
	-- The flag.
	post(out, "FlagPole", -S / 2 + 1, U + 9, -S / 2 + 1, 10, 0.4, "#d8d2c4", "Metal", { lod = "both" })
	box(out, "Flag", "Block", -S / 2 + 3.6, U + 17.2, -S / 2 + 1, 4.8, 3, 0.1, "#e0a43a", "Fabric", { lod = "near" })
	box(out, "FlagStar", "Block", -S / 2 + 3.6, U + 17.2, -S / 2 + 0.94, 1.4, 1.4, 0.02, "#fff3d6", "SmoothPlastic", { lod = "fine", rz = math.pi / 4 })
	-- The name board on the front rail.
	local name = box(out, "LookoutName", "Block", 0, U + 5.4, S / 2 - 0.7, 12, 2.4, 0.4, "#3b2416", "Wood", { lod = "near", text = "EAGLE MESA", tc = "#f3d27a", font = "LuckiestGuy", frameEnds = false })
	name.ry = math.pi -- (read from out front, +z)
	return out
end

-- ---- Bone Ridge dig site ----------------------------------------------------------------------

Places.DIG = { u = Desert.PADS.dig.u, v = Desert.PADS.dig.v }
local CANVAS, CANVAS_DARK = "#d9c8a3", "#b8a47c"
local BONE, BONE_DARK = "#e8dcc2", "#c9b994"
local function digPieces(): { Piece }
	local out: { Piece } = {}
	-- The dig: a string grid on stakes over a big skeleton half out of the ground, a sieve, buckets,
	-- a wheelbarrow, two tents, a finds table, a generator and lamp, its sign. (+z toward the road.)
	local GW, GD = 24, 16
	for gx = -GW / 2, GW / 2, 4 do
		for _, gz in { -GD / 2, GD / 2 } do
			post(out, "DigStake", gx, -0.6, gz, 1.8, 0.25, "#8b6a45", "Wood", { lod = "fine" })
		end
		box(out, "DigString", "Block", gx, 0.95, 0, 0.06, 0.06, GD, "#e05a3a", "SmoothPlastic", { lod = "fine" })
	end
	for gz = -GD / 2, GD / 2, 4 do
		box(out, "DigString", "Block", 0, 0.95, gz, GW, 0.06, 0.06, "#e05a3a", "SmoothPlastic", { lod = "fine" })
	end
	-- The dug floor: a low earth bank round the grid, the floor inside a little darker.
	box(out, "DigFloor", "Block", 0, -0.35, 0, GW, 0.5, GD, "#c48d5c", "Sand", { lod = "both" })
	for _, s in { -1, 1 } do
		box(out, "DigBank", "Block", s * (GW / 2 + 1), -0.1, 0, 2, 0.9, GD + 4, "#b97f50", "Sand", { lod = "near" })
		box(out, "DigBank", "Block", 0, -0.1, s * (GD / 2 + 1), GW, 0.9, 2, "#b97f50", "Sand", { lod = "near" })
	end
	-- The skeleton: a long-necked giant, its spine down the grid, ribs arched over, a skull, legs.
	local spine = {}
	for k = 0, 13 do
		local x = -9 + k * 1.4
		local y = 0.4 + 0.5 * math.sin(k / 13 * math.pi)
		table.insert(spine, { x, y })
		box(out, "Vertebra", "Ball", x, y, 0.5 * math.sin(k / 3), 1.3 - math.abs(k - 7) * 0.05, 1.1, 1.1, if k % 2 == 0 then BONE else BONE_DARK, "SmoothPlastic", { lod = if k % 2 == 0 then "near" else "fine" })
	end
	for k = 4, 10 do
		local x = -9 + k * 1.4
		for _, s in { -1, 1 } do
			span(out, "Rib", "Block", { x, 0.9, s * 0.4 }, { x + 0.3, 2.4, s * 2.2 }, 0.35, 0.35, BONE, "SmoothPlastic", { lod = "near" })
			span(out, "Rib", "Block", { x + 0.3, 2.4, s * 2.2 }, { x + 0.6, 0.2, s * 3.6 }, 0.32, 0.32, BONE_DARK, "SmoothPlastic", { lod = "near" })
		end
	end
	-- The skull: jaw, cranium, eye holes, teeth.
	box(out, "DinoSkull", "Block", -11.4, 0.9, 0, 3.2, 1.6, 1.8, BONE, "SmoothPlastic", { lod = "near" })
	box(out, "DinoJaw", "Block", -11.8, 0.25, 0, 3, 0.5, 1.5, BONE_DARK, "SmoothPlastic", { lod = "near" })
	for _, s in { -1, 1 } do
		box(out, "DinoEye", "Ball", -10.6, 1.2, s * 0.85, 0.7, 0.7, 0.2, "#3b2a1e", "SmoothPlastic", { lod = "fine" })
	end
	for k = 0, 4 do
		box(out, "DinoTooth", "Block", -12.6 + k * 0.5, 0.55, 0.75, 0.15, 0.4, 0.1, "#fff8e6", "SmoothPlastic", { lod = "fine" })
	end
	-- Legs: thigh bones and feet poking out of the floor.
	for _, lg in { { -2, 1 }, { -2, -1 }, { 6, 1 }, { 6, -1 } } do
		span(out, "LegBone", "Block", { lg[1], 0.6, lg[2] * 1.2 }, { lg[1] + 1.5, 0.2, lg[2] * 4.4 }, 0.6, 0.6, BONE, "SmoothPlastic", { lod = "near" })
		box(out, "LegKnuckle", "Ball", lg[1] + 1.5, 0.25, lg[2] * 4.5, 0.9, 0.9, 0.9, BONE_DARK, "SmoothPlastic", { lod = "fine" })
	end
	-- Tools on the floor: brushes and trowels, a bucket, a kneeling pad.
	for k = 0, 2 do
		box(out, "DigBrush", "Block", 3 + k * 1.2, 0.0, 5, 0.25, 0.2, 1.4, "#9b6b3a", "Wood", { lod = "fine", ry = k * 0.4 })
	end
	post(out, "DigBucket", -4, -0.1, 5.5, 1.3, 1.2, "#e0a43a", "SmoothPlastic", { lod = "near" })
	box(out, "KneelPad", "Block", 0, -0.05, 4.8, 1.6, 0.2, 1, "#3a6d8a", "Fabric", { lod = "fine" })
	-- The sieve on its legs and a wheelbarrow beside the grid.
	box(out, "Sieve", "Block", GW / 2 + 5, 2.8, -3, 3.2, 0.4, 2.4, "#7a5d43", "Wood", { lod = "near", rz = 0.12 })
	box(out, "SieveMesh", "Block", GW / 2 + 5, 2.95, -3, 2.8, 0.05, 2, "#8a8a8a", "Metal", { lod = "fine", rz = 0.12 })
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			span(out, "SieveLeg", "Block", { GW / 2 + 5 + a * 1.4, 2.6 + a * 0.18, -3 + b * 1 }, { GW / 2 + 5 + a * 1.6, -0.6, -3 + b * 1.2 }, 0.25, 0.25, "#5a4030", "Wood", { lod = "near" })
		end
	end
	box(out, "BarrowTub", "Block", GW / 2 + 5, 1.6, 3, 2.4, 1.2, 3.4, "#4f7f4a", "Metal", { lod = "near" })
	box(out, "BarrowDirt", "Block", GW / 2 + 5, 2.15, 3.3, 2, 0.3, 2.4, "#b47d4c", "Sand", { lod = "fine" })
	box(out, "BarrowWheel", "Cylinder", GW / 2 + 5, 0.9, 5.2, 0.5, 1.8, 1.8, "#2b2523", "Rubber", { lod = "near" })
	for _, s in { -1, 1 } do
		span(out, "BarrowHandle", "Block", { GW / 2 + 5 + s * 1, 1.4, 1.6 }, { GW / 2 + 5 + s * 1.1, 1.6, -0.6 }, 0.25, 0.25, "#7a5d43", "Wood", { lod = "near" })
		span(out, "BarrowLeg", "Block", { GW / 2 + 5 + s * 0.9, 1.1, 1.9 }, { GW / 2 + 5 + s * 0.9, -0.6, 1.7 }, 0.25, 0.25, "#3a3a3a", "Metal", { lod = "fine" })
	end
	-- Two canvas tents behind (-z), their flaps open, guy ropes.
	for _, tx in { -10, 6 } do
		local tz = -GD / 2 - 9
		for _, s in { -1, 1 } do
			box(out, "TentSide", "Block", tx + s * 2.2, 2.2, tz, 0.2, 5.6, 8, CANVAS, "Fabric", { lod = "both", rz = s * 0.68 })
		end
		box(out, "TentRidge", "Block", tx, 4.4, tz, 0.4, 0.4, 8.4, "#6b5238", "Wood", { lod = "near" })
		box(out, "TentBack", "Block", tx, 2, tz - 3.95, 5.6, 4, 0.15, CANVAS_DARK, "Fabric", { lod = "near" })
		box(out, "TentFloor", "Block", tx, 0.05, tz, 5, 0.1, 7.8, "#6b5a40", "Fabric", { lod = "fine" })
		for _, s in { -1, 1 } do
			post(out, "TentPole", tx, -0.6, tz + s * 4, 5, 0.3, "#6b5238", "Wood", { lod = "near" })
			span(out, "GuyRope", "Block", { tx, 4.4, tz + s * 4.1 }, { tx, -0.2, tz + s * 6.8 }, 0.08, 0.08, "#c9b994", "Fabric", { lod = "fine" })
		end
	end
	-- The finds table under a sunshade: trays of bones, a lamp, a notebook.
	local fx, fz = -GW / 2 - 6, -2
	box(out, "FindsTable", "Block", fx, 2.8, fz, 3, 0.25, 6, "#a07a52", "WoodPlanks", { lod = "near", solid = true })
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			post(out, "TableLeg", fx + a * 1.2, -0.6, fz + b * 2.6, 3.3, 0.3, "#6b5238", "Wood", { lod = "near" })
		end
	end
	for k = 0, 2 do
		box(out, "FindsTray", "Block", fx, 3.05, fz - 1.8 + k * 1.8, 2.2, 0.25, 1.4, "#5a4632", "Wood", { lod = "fine" })
		box(out, "FindBone", "Block", fx, 3.25, fz - 1.8 + k * 1.8, 1.4, 0.2, 0.3, BONE, "SmoothPlastic", { lod = "fine", ry = 0.3 * k })
	end
	box(out, "Notebook", "Block", fx + 0.6, 3.0, fz + 2.2, 1, 0.12, 0.8, "#2f5d7a", "SmoothPlastic", { lod = "fine" })
	post(out, "ShadePole", fx - 1.8, -0.6, fz, 8.4, 0.3, "#d8d2c4", "Metal", { lod = "near" })
	box(out, "Shade", "Block", fx, 7.9, fz, 6, 0.15, 8, "#e0a43a", "Fabric", { lod = "near", rz = 0.08 })
	-- The generator and a work lamp on a pole.
	box(out, "Generator", "Block", 9, 0.9, -GD / 2 - 3, 2.6, 1.8, 1.8, "#c8372d", "Metal", { lod = "near", solid = true })
	box(out, "GeneratorTop", "Block", 9, 1.95, -GD / 2 - 3, 2.2, 0.3, 1.4, "#3a3a3a", "Metal", { lod = "fine" })
	post(out, "WorkLampPole", GW / 2 + 1, -0.6, -GD / 2 - 1, 9, 0.35, "#5a5a5a", "Metal", { lod = "near" })
	box(out, "WorkLamp", "Block", GW / 2 + 0.2, 8.2, -GD / 2 - 0.2, 1.6, 1.2, 1, "#2b2b2b", "Metal", { lod = "near", rx = 0.5 })
	box(out, "WorkLampGlass", "Block", GW / 2 + 0.2, 8.0, -GD / 2 + 0.31, 1.3, 0.9, 0.05, "#fff3c8", "Neon", { lod = "fine", rx = 0.5 })
	-- The sign at the way in from the road.
	for _, s in { -1, 1 } do
		post(out, "DigSignPost", s * 5, -0.8, GD / 2 + 7, 7.6, 0.6, "#6b5238", "Wood", { lod = "near", solid = true })
	end
	local sign = box(out, "DigSign", "Block", 0, 5.4, GD / 2 + 7, 10.8, 2.8, 0.4, "#f3e3c2", "Wood", { lod = "near", text = "BONE RIDGE DIG SITE", tc = "#3b2416", font = "LuckiestGuy", frameEnds = false })
	sign.ry = math.pi -- (read from the road, +z)
	return out
end

-- ---- The spots --------------------------------------------------------------------------------

function Places.spots(): { Spot }
	local out: { Spot } = {}
	-- Hoodoo Valley's spires, and the sun dial in its middle (its way in toward the road's end).
	for _, h in Places.hoodooSpots() do
		local seed = h[3]
		table.insert(out, spotAt("hoodoo", h[1], h[2], math.cos(seed), math.sin(seed), nil, function()
			local list: { Piece } = {}
			Places.hoodoo(list, seed)
			return list
		end))
	end
	local D = Places.DIAL
	local road = Landscape.DESERT_ROADS.hoodoo
	local ex, ez = road[#road][1], road[#road][2]
	local eu, ev = Desert.frame(ex, ez)
	table.insert(out, spotAt("dial", D.u, D.v, eu - D.u, ev - D.v, nil, dialPieces))
	-- Eagle Mesa's lookout, on its top, facing Cactus Junction.
	for _, m in Desert.MESAS do
		if m.name == "eagle" then
			local J = Desert.JUNCTION
			table.insert(out, spotAt("lookout", m.u - 40, m.v, J.u - m.u, J.v - m.v, nil, lookoutPieces))
		end
	end
	-- Bone Ridge's dig, facing the Salt Road's end.
	do
		local G = Places.DIG
		local salt = Landscape.DESERT_ROADS.salt
		local su, sv = Desert.frame(salt[#salt][1], salt[#salt][2])
		table.insert(out, spotAt("dig", G.u, G.v, su - G.u, sv - G.v, nil, digPieces))
	end
	return Kit.dressSpots(out)
end

return Places
