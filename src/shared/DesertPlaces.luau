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
				-- (Nor on the rally's track: it weaves between them, shared/Desert.RALLY.)
				if math.sqrt(du * du + dv * dv) > Places.DIAL.r + 26 and offRoad(u, v, 14) and Desert.track(u, v) > Desert.TRACK_HALF + 9 then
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
	local plaque = box(out, "DialPlaque", "Block", 13, 3.6, R + 6, 9, 3.6, 0.4, "#6b4b2a", "Metal", { lod = "near", text = "WHEN THE SUN GOES DOWN\nTHE SANDS REMEMBER", tc = "#f3d27a", font = "LuckiestGuy", rx = -0.25 })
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
	for _, sx in { -1, 1 } do
		box(out, "LookoutNamePost", "Block", sx * 5, U + 2.1, S / 2 - 0.7, 0.4, 4.4, 0.4, "#3b2416", "Wood", { lod = "near" })
	end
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
		box(out, "DinoTooth", "Block", -12.6 + k * 0.5, 0.55, 0.95, 0.15, 0.4, 0.1, "#fff8e6", "SmoothPlastic", { lod = "fine" })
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
	for _, e in { -1, 1 } do
		box(out, "Sieve", "Block", GW / 2 + 5, 2.8, -3 + e * 1.08, 3.2, 0.4, 0.25, "#7a5d43", "Wood", { lod = "near", rz = 0.12 })
		box(out, "SieveEnd", "Block", GW / 2 + 5 + e * 1.47 * math.cos(0.12), 2.8 + e * 1.47 * math.sin(0.12), -3, 0.25, 0.4, 1.9, "#7a5d43", "Wood", { lod = "near", rz = 0.12 })
	end
	box(out, "SieveMesh", "Block", GW / 2 + 5, 2.75, -3, 2.7, 0.05, 1.95, "#8a8a8a", "Metal", { lod = "fine", rz = 0.12 })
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
		post(out, "DigSignPost", s * 5, -0.8, GD / 2 + 7 - 0.45, 7.6, 0.6, "#6b5238", "Wood", { lod = "near", solid = true })
	end
	local sign = box(out, "DigSign", "Block", 0, 5.4, GD / 2 + 7, 10.8, 2.8, 0.4, "#f3e3c2", "Wood", { lod = "near", text = "BONE RIDGE DIG SITE", tc = "#3b2416", font = "LuckiestGuy", frameEnds = false })
	sign.ry = math.pi -- (read from the road, +z)
	-- (And its back, read from in the dig on the way out.)
	box(out, "DigSignBack", "Block", 0, 5.4, GD / 2 + 6.75, 10.8, 2.8, 0.1, "#f3e3c2", "Wood", { lod = "near", text = "HAPPY DIGGING!", tc = "#3b2416", font = "LuckiestGuy", frameEnds = false })
	return out
end

-- ---- Gulch City -------------------------------------------------------------------------------

-- The ghost town along the Gulch Road: false-fronted buildings both sides, grey with age, boards
-- missing, windows dark or boarded, a sign hanging by one chain; the church up on its rise behind.
Places.GULCH = { u = Desert.PADS.gulch.u, v = Desert.PADS.gulch.v }
local GREY = { "#8d7b68", "#7a6a5a", "#9c8a74", "#6e5f50", "#85705a" }
local DARK = "#1d1814"
Places.GULCH_HOUSES = {
	{ name = "LAST DROP SALOON", w = 26, h = 2, kind = "saloon", side = 1, at = -70 },
	{ name = "GULCH CITY BANK", w = 20, h = 1, kind = "bank", side = 1, at = -36 },
	{ name = "ASSAY OFFICE", w = 16, h = 1, kind = "assay", side = 1, at = -8 },
	{ name = "GRAND HOTEL", w = 28, h = 2, kind = "hotel", side = 1, at = 32 },
	{ name = "SHERIFF", w = 18, h = 1, kind = "sheriff", side = -1, at = -62 },
	{ name = "MERCANTILE", w = 24, h = 1, kind = "store", side = -1, at = -28 },
	{ name = "BARBER", w = 14, h = 1, kind = "barber", side = -1, at = 6 },
	{ name = "LIVERY", w = 26, h = 1, kind = "livery", side = -1, at = 44 },
}
local HOUSE_D = 22
local FRONT_OFF = Landscape.SHOULDER + 9 -- the buildings' fronts, off the road's middle (the boardwalk in between)

-- A ghost-town building, its front's middle at 0, 0, 0 (+z back into it, -z out to the road).
local function ghostHouse(out: { Piece }, h: { [string]: any }, seed: number)
	local W, D = h.w, HOUSE_D
	local storeys = h.h
	local H = 11 * storeys + 1
	local FT = H + 6 -- the false front's top
	local wall = GREY[seed % #GREY + 1]
	local trim = GREY[(seed + 2) % #GREY + 1]
	local brick = h.kind == "bank"
	local wm = if brick then "Brick" else "WoodPlanks"
	local wc = if brick then "#8d6450" else wall
	-- The walls: the front either side of the door, thick enough for client/WindowRooms to cut a dusty
	-- room in behind each window (FB deep), the sides from there on, the back.
	local FB = 6.6
	local door = if h.kind == "livery" then 10 else 4.4
	local dh = if h.kind == "livery" then 10 else 8
	box(out, "GhostFrontL", "Block", -(W / 2 + door / 2) / 2, H / 2, (FB - 0.4) / 2, W / 2 - door / 2, H, FB + 0.4, wc, wm, { lod = "both", solid = true })
	box(out, "GhostFrontR", "Block", (W / 2 + door / 2) / 2, H / 2, (FB - 0.4) / 2, W / 2 - door / 2, H, FB + 0.4, wc, wm, { lod = "both", solid = true })
	box(out, "GhostOverDoor", "Block", 0, (dh + H) / 2, 0, door, H - dh, 0.8, wc, wm, { lod = "both", solid = true })
	box(out, "GhostFalseFront", "Block", 0, (H + FT) / 2, 0, W, FT - H, 0.8, wc, wm, { lod = "both", solid = true })
	box(out, "GhostCornice", "Block", 0, FT + 0.3, -0.3, W + 1, 0.6, 1.4, trim, "Wood", { lod = "near" })
	for _, sx in { -1, 1 } do
		box(out, "GhostSide", "Block", sx * (W / 2 - 0.4), H / 2, (FB + D) / 2, 0.8, H, D - FB, wc, wm, { lod = "both", solid = true })
	end
	box(out, "GhostBack", "Block", 0, H / 2, D - 0.4, W - 1.6, H, 0.8, wc, wm, { lod = "both", solid = true })
	-- The dark doorway (the room inside is bare and dark), its frame.
	box(out, "GhostDoorway", "Block", 0, dh / 2, 0.5, door, dh, 0.2, DARK, "SmoothPlastic", { lod = "near" })
	for _, sx in { -1, 1 } do
		box(out, "GhostDoorPost", "Block", sx * (door / 2 + 0.2), dh / 2, -0.5, 0.5, dh, 0.4, trim, "Wood", { lod = "near" })
	end
	box(out, "GhostDoorHead", "Block", 0, dh + 0.32, -0.5, door + 1, 0.5, 0.4, trim, "Wood", { lod = "near" })
	-- The windows: dark panes, frames, some boarded over with crossed planks, the bank's barred.
	for st = 0, storeys - 1 do
		local wy = 5.6 + st * 11
		for _, sx in { -1, 1 } do
			local wx = sx * (door / 2 + (W / 2 - door / 2) / 2)
			if h.kind ~= "livery" or st > 0 then
				box(out, "GhostWindow", "Block", wx, wy, -0.42, 3.4, 4, 0.06, "#8a8472", "Glass", { lod = "near", t = 0.62, room = "ruin:" .. (if st > 0 then "hotel" else h.kind) })
				box(out, "GhostSill", "Block", wx, wy - 2.2, -0.6, 4.2, 0.35, 0.5, trim, "Wood", { lod = "fine" })
				box(out, "GhostLintel", "Block", wx, wy + 2.2, -0.6, 4.2, 0.35, 0.5, trim, "Wood", { lod = "fine" })
				if brick then
					for b = -1, 1 do
						box(out, "BankBar", "Block", wx + b * 1.1, wy, -0.55, 0.2, 4, 0.2, "#2f2b28", "Metal", { lod = "fine" })
					end
				elseif hash(seed, st * 2 + sx + 5, 803) > 0.45 then
					span(out, "BoardUp", "Block", { wx - 1.9, wy - 1.8, -0.62 }, { wx + 1.9, wy + 1.8, -0.62 }, 0.7, 0.15, "#a08c72", "Wood", { lod = "near" })
					span(out, "BoardUp", "Block", { wx - 1.9, wy + 1.8, -0.72 }, { wx + 1.9, wy - 1.8, -0.72 }, 0.7, 0.15, "#958168", "Wood", { lod = "near" })
				end
			end
		end
	end
	-- Board-and-batten: battens down the front between the openings, the false front, the sides
	-- and the back, corner boards, a sill beam along the foot, and a stovepipe on some roofs.
	local BC = trim
	local function clearOfOpenings(x: number): boolean
		if math.abs(x) < door / 2 + 0.7 then
			return false
		end
		local wx = door / 2 + (W / 2 - door / 2) / 2
		return math.abs(math.abs(x) - wx) > 2.5
	end
	local nb = math.floor((W - 2) / 2.4)
	for k = 0, nb do
		local x = -W / 2 + 1 + k * (W - 2) / nb
		if not brick then
		if clearOfOpenings(x) then
			box(out, "GhostBatten", "Block", x, H / 2, -0.5, 0.3, H - 0.6, 0.2, BC, "Wood", { lod = "fine" })
		end
		box(out, "GhostBatten", "Block", x, (H + FT) / 2 - 0.3, -0.5, 0.3, FT - H - 1.2, 0.2, BC, "Wood", { lod = "fine" })
		-- (The back's battens drawn from further off: the backs face the open desert and the road
		-- behind, and were bare boxes from there, Studio 2026-12-26.)
		if math.abs(x - W / 4) > 2.4 and math.abs(x + W / 4) > 2.2 then
			box(out, "GhostBatten", "Block", x, H / 2, D + 0.1, 0.3, H - 0.6, 0.2, BC, "Wood", { lod = "near" })
		end
		end
	end
	local ns = math.floor(D / 2.6)
	for _, sx in { -1, 1 } do
		box(out, "GhostCornerBoard", "Block", sx * (W / 2 + 0.05), FT / 2, -0.45, 0.6, FT, 0.3, BC, "Wood", { lod = "near" })
		box(out, "GhostCornerBoard", "Block", sx * (W / 2 + 0.05), H / 2, D - 0.15, 0.3, H, 0.6, BC, "Wood", { lod = "near" })
		for k = 1, ns - 1 do
			local z = k * D / ns
			if not brick and math.abs(z - D / 2) > 2.6 then
				box(out, "GhostBatten", "Block", sx * (W / 2 + 0.1), H / 2, z, 0.2, H - 0.6, 0.3, BC, "Wood", { lod = "fine" })
			end
		end
		-- A side window each storey, boarded over.
		for st = 0, storeys - 1 do
			local wy = 5.6 + st * 11
			box(out, "GhostWindow", "Block", sx * (W / 2 + 0.03), wy, D / 2, 0.06, 3.6, 3, DARK, "Glass", { lod = "near" })
			box(out, "GhostSill", "Block", sx * (W / 2 + 0.2), wy - 2, D / 2, 0.4, 0.35, 3.8, BC, "Wood", { lod = "fine" })
			for b = -1, 1 do
				box(out, "BoardUp", "Block", sx * (W / 2 + 0.16), wy + b * 1.15, D / 2, 0.15, 0.7, 3.6, "#a08c72", "Wood", { lod = "near", rx = 0.06 * b * (if hash(seed, st + b, 805) > 0.5 then 1 else -1) })
			end
		end
		box(out, "GhostSillBeam", "Block", sx * (W / 2 + 0.15), 0.35, D / 2, 0.5, 0.7, D, "#4f4338", "Wood", { lod = "near" })
	end
	box(out, "GhostSillBeam", "Block", 0, 0.35, D + 0.25, W, 0.7, 0.5, "#4f4338", "Wood", { lod = "near" })
	-- The back door, nailed shut, its frame; a boarded window up each storey on the other side.
	box(out, "GhostBackDoor", "Block", W / 4, 4, D + 0.3, 3.6, 7.4, 0.2, "#6a5644", "WoodPlanks", { lod = "near" })
	box(out, "GhostBackDoorHead", "Block", W / 4, 7.9, D + 0.35, 4.4, 0.4, 0.3, BC, "Wood", { lod = "near" })
	for _, e in { -1, 1 } do
		box(out, "GhostBackDoorJamb", "Block", W / 4 + e * 2, 4.3, D + 0.35, 0.4, 7.2, 0.3, BC, "Wood", { lod = "near" })
	end
	span(out, "BoardUp", "Block", { W / 4 - 1.7, 1.2, D + 0.48 }, { W / 4 + 1.7, 6.8, D + 0.48 }, 0.6, 0.15, "#a08c72", "Wood", { lod = "near" })
	for st = 0, storeys - 1 do
		local wy = 5.6 + st * 11
		local wx = -W / 4
		box(out, "GhostWindow", "Block", wx, wy, D + 0.03, 3, 3.6, 0.06, DARK, "Glass", { lod = "near" })
		box(out, "GhostSill", "Block", wx, wy - 2, D + 0.2, 3.8, 0.35, 0.4, BC, "Wood", { lod = "near" })
		box(out, "GhostWinHead", "Block", wx, wy + 2, D + 0.2, 3.8, 0.35, 0.4, BC, "Wood", { lod = "near" })
		for b = -1, 1 do
			box(out, "BoardUp", "Block", wx, wy + b * 1.15, D + 0.16, 3.6, 0.7, 0.15, "#a08c72", "Wood", { lod = "near", rz = 0.06 * b * (if hash(seed, st + b, 806) > 0.5 then 1 else -1) })
		end
	end
	-- Out back: a lean-to over the door on some, a woodpile or a water barrel on the rest.
	if hash(seed, 5, 804) > 0.45 then
		box(out, "LeanToRoof", "Block", W / 4, 8.6, D + 1.7, 5.6, 0.3, 3.4, "#5f5246", "WoodPlanks", { lod = "near", rx = 0.22 })
		for _, e in { -1, 1 } do
			box(out, "LeanToPost", "Block", W / 4 + e * 2.5, 4.1, D + 3.1, 0.4, 8.2, 0.4, BC, "Wood", { lod = "near" })
		end
	else
		for k = 0, 5 do
			local row = if k < 3 then 0 else 1
			local lx = -W / 4 + (k % 3 - 1) * 0.95 + row * 0.47
			box(out, "WoodpileLog", "Cylinder", lx, 0.45 + row * 0.82, D + 1.5, 3, 0.9, 0.9, "#6b5440", "Wood", { lod = "near", ry = HALF_PI })
		end
	end
	if hash(seed, 4, 804) > 0.4 then
		post(out, "GhostStovepipe", -W / 4, H + 0.6, D * 0.7, 4.2, 0.7, "#3d3a37", "Metal", { lod = "near" })
		box(out, "GhostPipeCap", "Cylinder", -W / 4, H + 5, D * 0.7, 0.3, 1.3, 1.3, "#3d3a37", "Metal", { lod = "fine", rz = HALF_PI })
	end
	-- The roof behind the false front (a hole torn in one side on some), its back edge.
	local holed = hash(seed, 1, 804) > 0.5
	if holed then
		box(out, "GhostRoof", "Block", -W / 4 - 0.2, H + 0.6, D / 2, W / 2 + 0.4, 0.4, D, "#5f5246", "WoodPlanks", { lod = "both", rx = -0.06 })
		box(out, "GhostRoof", "Block", W / 4 + 0.2, H + 0.6, D * 0.75, W / 2 + 0.4, 0.4, D / 2, "#5f5246", "WoodPlanks", { lod = "both", rx = -0.06 })
		for k = 0, 2 do
			box(out, "RoofRafter", "Block", W / 4 - 3 + k * 3, H + 0.2, D * 0.3, 0.4, 0.5, D * 0.55, "#4f4338", "Wood", { lod = "near" })
		end
	else
		box(out, "GhostRoof", "Block", 0, H + 0.6, D / 2, W + 0.8, 0.4, D, "#5f5246", "WoodPlanks", { lod = "both", rx = -0.06 })
	end
	-- Its name board on the false front: faded, one or two hanging askew.
	local askew = hash(seed, 2, 804) > 0.6
	local sw = math.min(W - 2, 3 + #h.name * 0.95)
	local sign = box(out, "GhostSign", "Block", 0, H + 3.2, -0.65, sw, 3, 0.3, "#d8c9a8", "Wood", { lod = "near", text = h.name, tc = "#4a3626", font = "LuckiestGuy" })
	if askew then
		sign.rz = 0.09
	end
	-- The porch: a boardwalk deck (a plank missing), a roof on posts, one post gone and its corner sagging.
	local PD = 6
	box(out, "GhostWalk", "Block", -W / 4 - 1, 0.6, -PD / 2 - 0.4, W / 2 - 2, 0.5, PD, "#7d6a55", "WoodPlanks", { lod = "both", solid = true })
	box(out, "GhostWalk", "Block", W / 4, 0.6, -PD / 2 - 0.4, W / 2, 0.5, PD, "#7d6a55", "WoodPlanks", { lod = "both", solid = true })
	box(out, "GhostWalkJoist", "Block", -1.5, 0.2, -PD / 2 - 0.4, 1.2, 0.4, PD, "#4f4338", "Wood", { lod = "fine" })
	local sag = hash(seed, 3, 804) > 0.55
	for _, sx in { -1, 1 } do
		if not (sag and sx > 0) then
			post(out, "GhostPorchPost", sx * (W / 2 - 0.6), 0.8, -PD + 0.2, 9.4, 0.6, trim, "Wood", { lod = "near" })
		end
	end
	local roof = box(out, "GhostPorchRoof", "Block", 0, 10.4, -PD / 2 - 0.5, W + 0.6, 0.4, PD, "#6a5c4e", "CorrugatedPlate", { lod = "both", rx = 0.08 })
	if sag then
		roof.rz = 0.07
	end
	-- A hitching rail at the walk's edge, a dry water trough by some.
	local hx = if seed % 2 == 0 then -W / 4 else W / 4
	for _, dx in { -2.2, 2.2 } do
		post(out, "HitchPost", hx + dx, 0, -PD - 2, 3.4, 0.4, "#5a4632", "Wood", { lod = "near" })
	end
	box(out, "HitchRail", "Cylinder", hx, 3.1, -PD - 2, 5.2, 0.3, 0.3, "#6b543d", "Wood", { lod = "near" })
	if hash(seed, 5, 804) > 0.45 then
		box(out, "TroughBody", "Block", -hx, 0.6, -PD - 2, 4.4, 1.2, 1.6, "#6b543d", "WoodPlanks", { lod = "near" })
		for _, sz in { -1, 1 } do
			box(out, "TroughSide", "Block", -hx, 1.5, -PD - 2 + sz * 0.675, 4.4, 0.6, 0.25, "#6b543d", "WoodPlanks", { lod = "near" })
			box(out, "TroughEnd", "Block", -hx + sz * 2.075, 1.5, -PD - 2, 0.25, 0.6, 1.1, "#5a4632", "WoodPlanks", { lod = "near" })
		end
		box(out, "TroughDust", "Block", -hx, 1.25, -PD - 2, 3.8, 0.1, 1.0, "#c9b48a", "Sand", { lod = "fine" })
	end
	-- The kind's own touches.
	if h.kind == "saloon" then
		for _, sx in { -1, 1 } do
			local d = box(out, "BatwingDoor", "Block", sx * 1.05, 4.6, -0.8, 2, 3.2, 0.2, "#7a5a3a", "Wood", { lod = "near" })
			d.ry = sx * (0.2 + 0.3 * hash(seed, 7, 804))
		end
		box(out, "SaloonBalcony", "Block", 0, 11.6, -PD / 2, W - 2, 0.4, PD - 1, "#6e5d4c", "WoodPlanks", { lod = "near" })
		for k = 0, 6 do
			post(out, "BalconyBaluster", -W / 2 + 2 + k * (W - 4) / 6, 11.8, -PD + 1, 2.6, 0.3, trim, "Wood", { lod = "fine" })
		end
		box(out, "BalconyRail", "Block", 0, 14.4, -PD + 1, W - 3, 0.3, 0.3, trim, "Wood", { lod = "near" })
	elseif h.kind == "bank" then
		-- Weathered: bricks fallen out in patches (the wood lath behind showing), a crack up from
		-- the door, the paint of an old ad faded on its side, a stain under the cornice.
		for k = 1, 5 do
			local px = (hash(seed, k, 806) - 0.5) * (W - 4)
			local py = 1.5 + hash(seed, k, 807) * (H - 3)
			-- (Not across a window, its room shows there: down under the sill instead.)
			if math.abs(math.abs(px) - (door / 2 + (W / 2 - door / 2) / 2)) < 3.7 and math.abs(py - 5.6) < 3.4 then
				py = 1.5
			end
			if math.abs(px) > door / 2 + 1 or py > dh + 1 then
				box(out, "BankLath", "Block", px, py, -0.36, 1.6 + hash(seed, k, 808) * 1.4, 0.9 + hash(seed, k, 809), 0.1, "#3e2e22", "WoodPlanks", { lod = "near" })
			end
		end
		span(out, "BankCrack", "Block", { door / 2 + 0.6, dh + 0.6, -0.44 }, { door / 2 + 2.2, H - 1.5, -0.44 }, 0.2, 0.05, "#3e2a20", "SmoothPlastic", { lod = "fine" })
		box(out, "BankStain", "Block", 0, H - 1, -0.43, W - 1, 1.6, 0.05, "#6e4a3a", "Brick", { lod = "fine" })
		box(out, "BankFadedAd", "Block", 0, H + 3.2 - 3.4, -0.5, W - 3, 1.2, 0.06, "#7a5240", "SmoothPlastic", { lod = "near", text = "GOLD BOUGHT HERE", tc = "#c9b08c", font = "LuckiestGuy", noFrame = true })
		-- The old vault door, open a crack inside the doorway (Dusty Mae's shard waits in its safe:
		-- desert step 5).
		box(out, "VaultDoor", "Cylinder", 0, 3.6, 4, 0.8, 6, 6, "#5d5a56", "Metal", { lod = "near", ry = HALF_PI + 0.5 })
		box(out, "VaultWheel", "Cylinder", -0.4, 3.6, 3.4, 0.3, 2.2, 2.2, "#b08d3c", "Metal", { lod = "fine", ry = HALF_PI + 0.5 })
	elseif h.kind == "sheriff" then
		box(out, "StarBadge", "Block", 0, H + 0.7, -0.5, 1.8, 1.8, 0.2, "#c9a34a", "Metal", { lod = "near", rz = math.pi / 4 })
		box(out, "StarBadge", "Block", 0, H + 0.7, -0.52, 1.8, 1.8, 0.2, "#c9a34a", "Metal", { lod = "near" })
		box(out, "WantedPoster", "Block", W / 2 - 3, 5.4, -0.45, 2, 2.6, 0.06, "#e8dcc0", "SmoothPlastic", { lod = "fine", text = "WANTED", tc = "#3b2416", font = "LuckiestGuy", noFrame = true })
	elseif h.kind == "barber" then
		post(out, "BarberPole", W / 2 - 1.6, 1, -1.2, 5, 0.8, "#f4f0e8", "SmoothPlastic", { lod = "near" })
		for k = 0, 3 do
			box(out, "BarberStripe", "Block", W / 2 - 1.6, 1.8 + k * 1.1, -1.2, 0.85, 0.3, 0.85, "#b8322a", "SmoothPlastic", { lod = "fine", ry = k * 0.6 })
		end
	elseif h.kind == "livery" then
		box(out, "HayLoftDoor", "Block", 0, H - 2.4, -0.45, 4, 3.4, 0.1, DARK, "SmoothPlastic", { lod = "near" })
		box(out, "HayBeam", "Block", 0, H + 0.6, -2, 0.6, 0.6, 4, "#5a4632", "Wood", { lod = "near" })
		for k = 0, 2 do
			box(out, "HayBale", "Block", -W / 2 + 3 + k * 2.6, 1.6 + (if k == 1 then 1.6 else 0), -3.8, 2.4, 1.6, 1.6, "#c9a85c", "Grass", { lod = "near" })
		end
	elseif h.kind == "store" then
		Kit.barrel(out, W / 2 - 2.6, 0.85, -3.4, "#6b543d")
		box(out, "BrokenCrate", "Block", -W / 2 + 3, 1.85, -3.6, 2.2, 2, 2.2, "#8b7356", "WoodPlanks", { lod = "near", rz = 0.3 })
	elseif h.kind == "hotel" then
		box(out, "HotelBalcony", "Block", 0, 11.6, -PD / 2, W - 2, 0.4, PD - 1, "#6e5d4c", "WoodPlanks", { lod = "near" })
		box(out, "BalconyRail", "Block", 0, 14.4, -PD + 1, W - 3, 0.3, 0.3, trim, "Wood", { lod = "near" })
		for k = 0, 7 do
			post(out, "BalconyBaluster", -W / 2 + 2 + k * (W - 4) / 7, 11.8, -PD + 1, 2.6, 0.3, trim, "Wood", { lod = "fine" })
		end
	end
end

-- The church on its rise behind the town: white-washed boards gone grey, a steeple and bell, a
-- cross, a picket fence with gaps, three old graves.
local function churchPieces(): { Piece }
	local out: { Piece } = {}
	local W, D, H = 16, 28, 12
	local wall, trim = "#cfc6b4", "#8d7b68"
	box(out, "ChurchFront", "Block", -5, H / 2, 0, 6, H, 0.8, wall, "WoodPlanks", { lod = "both", solid = true })
	box(out, "ChurchFront", "Block", 5, H / 2, 0, 6, H, 0.8, wall, "WoodPlanks", { lod = "both", solid = true })
	box(out, "ChurchOverDoor", "Block", 0, (8 + H) / 2, 0, 4, H - 8, 0.8, wall, "WoodPlanks", { lod = "both", solid = true })
	box(out, "ChurchDoorway", "Block", 0, 4, 0.4, 4, 8, 0.2, DARK, "SmoothPlastic", { lod = "near" })
	for _, sx in { -1, 1 } do
		for k = 0, 2 do
			box(out, "ChurchWindow", "Block", sx * (W / 2 + 0.02), 6.5, 6 + k * 8, 0.06, 5, 2.4, "#7d9094", "Glass", { lod = "near", t = 0.62, room = "ruin:church" })
			-- (A pointed head over the pane. A round one was a whole ball, its lower half hanging
			-- down over the glass, where the room shows now.)
			for _, half in { -1, 1 } do
				box(out, "ChurchWindowArch", "Wedge", sx * (W / 2 + 0.02), 9.7, 6 + k * 8 + half * 0.6, 0.06, 1.4, 1.2, "#4b5552", "Glass", { lod = "near", ry = if half > 0 then math.pi else 0 })
			end
		end
		box(out, "ChurchRoof", "Block", sx * W / 4, H + 2.4, D / 2, W / 2 + 2.4, 0.5, D + 1.6, "#5c4a3c", "WoodPlanks", { lod = "both", rz = -sx * 0.55 })
	end
	-- (One block behind the front: client/WindowRooms cuts the dusty rooms in behind its windows.)
	box(out, "ChurchNave", "Block", 0, H / 2, (0.4 + D) / 2, W, H, D - 0.4, wall, "WoodPlanks", { lod = "both", solid = true })
	-- The gable over the door, the steeple on it, the bell, the cross.
	for k = 0, 3 do
		box(out, "ChurchGable", "Block", 0, H + 0.6 + k * 1.2, 0, W - 2 - k * 3.6, 1.2, 0.8, wall, "WoodPlanks", { lod = "both" })
	end
	box(out, "SteepleBase", "Block", 0, H + 8, 2.6, 5, 6, 5, wall, "WoodPlanks", { lod = "both", solid = true })
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			post(out, "BelfryPost", a * 2.1, H + 11, 2.6 + b * 2.1, 4.4, 0.6, trim, "Wood", { lod = "near" })
		end
	end
	box(out, "BelfryRoof", "Block", 0, H + 15.6, 2.6, 5.8, 0.5, 5.8, "#5c4a3c", "WoodPlanks", { lod = "both" })
	post(out, "Bell", 0, H + 11.8, 2.6, 2, 1.8, "#8a6a2a", "Metal", { lod = "near" })
	box(out, "BellHanger", "Block", 0, H + 14.6, 2.6, 0.3, 1.7, 0.3, "#3a3a3a", "Metal", { lod = "fine" })
	for k = 0, 2 do
		box(out, "Spire", "Block", 0, H + 16.6 + k * 1.6, 2.6, 4.2 - k * 1.3, 1.6, 4.2 - k * 1.3, "#5c4a3c", "WoodPlanks", { lod = "both" })
	end
	box(out, "Cross", "Block", 0, H + 22.4, 2.6, 0.4, 3.6, 0.4, "#3b2f26", "Wood", { lod = "near" })
	box(out, "Cross", "Block", 0, H + 23.2, 2.6, 2, 0.4, 0.4, "#3b2f26", "Wood", { lod = "near" })
	-- Steps up to the door, a fence round the yard with gaps, three graves.
	for k = 0, 1 do
		box(out, "ChurchStep", "Block", 0, 0.3 + k * 0.4, -1.4 - (1 - k) * 1.2, 6, 0.8 + k * 0.8 - k * 0.4, 1.2, trim, "WoodPlanks", { lod = "near", solid = true })
	end
	for k = 0, 9 do
		if k % 4 ~= 2 then
			post(out, "Picket", -W / 2 - 6 + k * 1.2, -0.4, -8, 3.4, 0.35, "#b8ad98", "Wood", { lod = "fine" })
		end
	end
	box(out, "PicketRail", "Block", -W / 2, 2, -8, 12, 0.3, 0.2, "#b8ad98", "Wood", { lod = "near" })
	for k = 0, 2 do
		local gx = W / 2 + 4 + k * 3.4
		box(out, "Gravestone", "Block", gx, 1.3, 6, 1.8, 2.6, 0.5, "#9e968a", "Slate", { lod = "near", rz = (k - 1) * 0.08 })
		box(out, "GraveMound", "Block", gx, 0.1, 8.4, 1.8, 0.5, 4, "#b98a5a", "Sand", { lod = "fine" })
	end
	box(out, "GraveCross", "Block", W / 2 + 14.2, 1.6, 6, 0.4, 3.2, 0.4, "#6b5238", "Wood", { lod = "near" })
	box(out, "GraveCross", "Block", W / 2 + 14.2, 2.4, 6, 1.6, 0.4, 0.4, "#6b5238", "Wood", { lod = "near" })
	-- A second row of older graves, wooden crosses leaning, and the graveyard's fence round them.
	for k = 0, 3 do
		local gx = W / 2 + 4 + k * 3.4
		local lean = ((k * 7) % 5 - 2) * 0.07
		box(out, "GraveCross", "Block", gx, 1.3, 14, 0.35, 2.6, 0.35, "#7a6248", "Wood", { lod = "near", rz = lean })
		box(out, "GraveCross", "Block", gx, 1.9, 14, 1.4, 0.35, 0.35, "#7a6248", "Wood", { lod = "near", rz = lean })
		box(out, "GraveMound", "Block", gx, 0.1, 16.2, 1.6, 0.45, 3.4, "#b98a5a", "Sand", { lod = "fine" })
	end
	for k = 0, 11 do
		if k % 5 ~= 3 then
			post(out, "Picket", W / 2 + 2.2 + k * 1.3, -0.4, 3.2, 3, 0.3, "#b8ad98", "Wood", { lod = "fine" })
		end
	end
	box(out, "PicketRail", "Block", W / 2 + 9.4, 1.8, 3.2, 14.4, 0.25, 0.2, "#b8ad98", "Wood", { lod = "near" })
	-- A dead tree by the graves: a twisted trunk and bare branches.
	local tx, tz = W / 2 + 19, 10
	post(out, "DeadTrunk", tx, -0.4, tz, 8, 0.9, "#5b4a3a", "Wood", { lod = "near" })
	span(out, "DeadBranch", "Block", { tx, 6, tz }, { tx + 3.2, 9.2, tz + 0.8 }, 0.4, 0.4, "#5b4a3a", "Wood", { lod = "near" })
	span(out, "DeadBranch", "Block", { tx, 5, tz }, { tx - 2.6, 7.8, tz - 1 }, 0.35, 0.35, "#5b4a3a", "Wood", { lod = "near" })
	span(out, "DeadBranch", "Block", { tx, 7.4, tz }, { tx + 0.6, 10.6, tz - 1.8 }, 0.3, 0.3, "#5b4a3a", "Wood", { lod = "fine" })
	-- Board-and-batten down its sides, clear of the windows, and corner boards.
	for _, sx in { -1, 1 } do
		for k = 0, 10 do
			local bz = 1.4 + k * 2.6
			if math.abs((bz - 6) % 8 - 4) < 2.2 then
				box(out, "ChurchBatten", "Block", sx * (W / 2 + 0.08), H / 2, bz, 0.16, H - 0.4, 0.3, trim, "Wood", { lod = "fine" })
			end
		end
		box(out, "ChurchCorner", "Block", sx * (W / 2 + 0.05), H / 2, -0.45, 0.6, H, 0.3, trim, "Wood", { lod = "near" })
		for _, bx in { 3.4, 5.8 } do
			box(out, "ChurchBatten", "Block", sx * bx, H / 2, -0.48, 0.3, H - 0.4, 0.16, trim, "Wood", { lod = "fine" })
		end
		box(out, "ChurchCorner", "Block", sx * (W / 2 - 0.6), H / 2, D + 0.05, 0.6, H, 0.3, trim, "Wood", { lod = "near" })
	end
	-- The back: battens either side of a tall arched window, its gable boarded.
	for k = -2, 2 do
		if k ~= 0 then
			box(out, "ChurchBatten", "Block", k * 2.6, H / 2, D + 0.08, 0.3, H - 0.4, 0.16, trim, "Wood", { lod = "fine" })
		end
	end
	box(out, "ChurchWindow", "Block", 0, 6.5, D + 0.02, 2.4, 5, 0.06, "#7d9094", "Glass", { lod = "near", t = 0.62, room = "ruin:church" })
	for _, half in { -1, 1 } do
		box(out, "ChurchWindowArch", "Wedge", half * 0.6, 9.7, D + 0.02, 0.06, 1.4, 1.2, "#4b5552", "Glass", { lod = "near", ry = if half > 0 then -math.pi / 2 else math.pi / 2 })
	end
	for k = 0, 3 do
		box(out, "ChurchGable", "Block", 0, H + 0.6 + k * 1.2, D - 0.4, W - 2 - k * 3.6, 1.2, 0.8, wall, "WoodPlanks", { lod = "both" })
	end
	return out
end

-- Gulch City's spots along the road: each house's frame, +z back from the road, on the town's pad.
-- Where the k-th house of Gulch City stands: its front's middle, and its yaw (its +z back into it).
local function gulchMiddle(): number
	local gx, gz = at(Places.GULCH.u, Places.GULCH.v)
	local best, bi = math.huge, 1
	for i, p in Landscape.DESERT_ROADS.gulch do
		local d = (p[1] - gx) ^ 2 + (p[2] - gz) ^ 2
		if d < best then
			best, bi = d, i
		end
	end
	return bi
end
-- The gold ball on the tip of the sun dial's blade, in the world (its beam starts there).
function Places.dialTip(): { x: number, y: number, z: number }
	local D = Places.DIAL
	local road = Landscape.DESERT_ROADS.hoodoo
	local eu, ev = Desert.frame(road[#road][1], road[#road][2])
	local s = spotAt("dial", D.u, D.v, eu - D.u, ev - D.v, nil, dialPieces)
	return { x = s.x - math.sin(s.yaw) * 9, y = s.y + 22.8, z = s.z - math.cos(s.yaw) * 9 }
end
function Places.house(k: number): { x: number, y: number, z: number, yaw: number }
	local road = Landscape.DESERT_ROADS.gulch
	local h = Places.GULCH_HOUSES[k]
	local i = math.clamp(gulchMiddle() + math.floor(h.at / 10 + 0.5), 2, #road - 1)
	local a, b = road[i - 1], road[i + 1]
	local dx, dz = b[1] - a[1], b[2] - a[2]
	local l = math.sqrt(dx * dx + dz * dz)
	dx, dz = dx / l, dz / l
	-- (Off to the side h.side: +1 the road's left going out (+u), -1 its right.)
	local nx, nz = -dz * h.side, dx * h.side
	return { x = road[i][1] + nx * FRONT_OFF, y = Desert.PAD_Y, z = road[i][2] + nz * FRONT_OFF, yaw = math.atan2(nx, nz) }
end

local function gulchSpots(out: { Spot })
	local road = Landscape.DESERT_ROADS.gulch
	local bi = gulchMiddle()
	for k, h in Places.GULCH_HOUSES do
		local f = Places.house(k)
		table.insert(out, { x = f.x, y = f.y + SINK, z = f.z, yaw = f.yaw, kind = "gulch", make = function()
			local list: { Piece } = {}
			ghostHouse(list, h, k * 7 + 3)
			return list
		end })
	end
	-- The church up behind, facing down toward the road.
	local C = Desert.PADS.church
	local cx, cz = at(C.u, C.v)
	local p = road[bi]
	table.insert(out, { x = cx, y = Desert.PAD_Y + C.lift + SINK, z = cz, yaw = math.atan2(cx - p[1], cz - p[2]), kind = "church", make = churchPieces })
	-- Tumbleweeds and a broken wagon wheel or two in the street's edges.
	local Town = shared("DesertTown")
	for k = 0, 5 do
		local i = math.clamp(bi - 9 + k * 4, 1, #road)
		local s = if k % 2 == 0 then 1 else -1
		local pp = road[i]
		local a2, b2 = road[math.max(1, i - 1)], road[math.min(#road, i + 1)]
		local dx, dz = b2[1] - a2[1], b2[2] - a2[2]
		local l = math.sqrt(dx * dx + dz * dz)
		local x, z = pp[1] - dz / l * s * (Landscape.SHOULDER + 3), pp[2] + dx / l * s * (Landscape.SHOULDER + 3)
		table.insert(out, { x = x, y = Desert.PAD_Y + SINK, z = z, yaw = k, kind = "gulchjunk", make = function()
			local list: { Piece } = {}
			Town.tumbleweed(list, 0, 0, 0, k + 40)
			if k % 3 == 1 then
				Town.wagonWheel(list, 2.5, 0, 0, 0.4)
			end
			return list
		end })
	end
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
	-- Gulch City along the Gulch Road, its church behind.
	gulchSpots(out)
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
