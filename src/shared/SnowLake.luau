--!strict
-- What stands on Lake Glassmere's ice round the ice races (shared/IceRaces):
--   the grandstand along the oval's south straight, facing its start line;
--   Race Control beside it: the timing tower, its cabin's desk and screens, the trophies in the
--     window under it;
--   the Spindrift, the prize, on its plinth on the stand's other side (client/SnowLake draws it);
--   the Glacier Rally's desk, where you can be sent up to the start without driving to the hut;
--   snowbanks and tyre walls round the outside of the oval's bends, flags round its inside;
--   the two drift rings: a snow island in the middle of each, cones and a painted line round them;
--   floodlight masts, the grid painted on the start straight, the signposts that send you here.
--
-- Spots are for client/Farmland. Plain arithmetic, so the tests and preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Snow = shared("Snowcrest")
local Races = shared("IceRaces")
local Kit = shared("IslandKit")
local Town = shared("SnowTown")
local Places = shared("SnowPlaces")

local Lake = {}

type Piece = { [string]: any }
type Out = { Piece }
type Frame = { x: number, z: number, yaw: number, y: number }

local HALF_PI = math.pi / 2
local box, post, span, rod = Kit.box, Kit.post, Kit.span, Kit.rod
local hash = Kit.hash
local frameAt, inside, spotIn = Places.frameAt, Places.inside, Places.spotIn

local SNOW, ICICLE = "#f4f7fa", "#cfeaf7"
local TIMBER, TIMBER_DARK, PLANK = "#7a4e2e", "#4d3221", "#a87b4f"
local IRON, STEEL = "#2a3036", "#8f9aa3"
local NAVY, SIGN_TEXT = "#1d3d57", "#ffe9b0"
local RED, BLUE, WHITE = "#c8322b", "#1f6fd1", "#f7f9fb"
local GLASS = "#bfe3f2"

local O = Races.OVAL
local ICE_Y = Snow.LAKE.y

local function icicles(out: Out, x0: number, x1: number, y: number, z: number, step: number, seed: number)
	local n = math.max(1, math.floor((x1 - x0) / step))
	for k = 0, n do
		local h = 0.5 + 1.1 * hash(k + seed, 23)
		box(out, "Icicle", "Wedge", x0 + (x1 - x0) * k / n, y - h / 2, z, 0.3, h, 0.3, ICICLE, "Ice", { lod = "fine", rx = math.pi, t = 0.2 })
	end
end

-- ---- The grandstand ------------------------------------------------------------------------------

-- Its frame: +x along the straight the way the race runs, -z toward the track.
local STAND = frameAt(O.u, O.v - O.r - O.half - 16, 0, -1, ICE_Y)
Lake.STAND = STAND
Lake.ROWS = 6
local W, FLOOR, DEPTH, RISE = 50, 3.2, 3.4, 1.9 -- half its width; the front row's floor; each row
Lake.SEAT = FLOOR + 1.62 -- the front row's bench tops
-- Row i's (0 the front) floor and its bench's middle.
function Lake.row(i: number): (number, number)
	return FLOOR + i * RISE, 1.4 + i * DEPTH + 2.2
end
local BLOCKS = { { -W, -18.6 }, { -15.4, 15.4 }, { 18.6, W } }

local function grandstand(): { Piece }
	local out: Out = {}
	local n = Lake.ROWS
	local back = 1.4 + n * DEPTH
	local top = FLOOR + (n - 1) * RISE
	-- The rows: a deck each, solid to the ice, planks over it, a kick board along its front.
	for i = 0, n - 1 do
		local y, _ = Lake.row(i)
		local z = 1.4 + (i + 0.5) * DEPTH
		box(out, "StandRow", "Block", 0, y / 2, z, W * 2, y, DEPTH, "#5b4433", "WoodPlanks", { lod = "both", solid = true })
		box(out, "StandDeck", "Block", 0, y + 0.06, z, W * 2, 0.16, DEPTH - 0.1, PLANK, "WoodPlanks", { lod = "near" })
	end
	-- Aisle steps between the blocks, and up onto the front row.
	for _, x in { -17, 17 } do
		for i = 1, n - 1 do
			local y = FLOOR + (i - 1) * RISE
			box(out, "AisleStep", "Block", x, y + RISE / 4 + 0.1, 1.4 + i * DEPTH - 0.6, 2.9, RISE / 2, 1.2, TIMBER, "Wood", { lod = "near", solid = true })
			box(out, "AisleEdge", "Block", x, y + RISE / 2 + 0.13, 1.4 + i * DEPTH - 1.12, 2.9, 0.08, 0.22, "#ffd23f", "SmoothPlastic", { lod = "fine" })
		end
		for k = 1, 3 do
			local h = FLOOR * k / 4
			box(out, "FrontStep", "Block", x, h / 2, 1.4 - (4 - k) * 1.1 + 0.55, 3.4, h, 1.1, TIMBER, "Wood", { lod = "near", solid = true })
		end
		for _, e in { -1, 1 } do
			post(out, "StepPost", x + e * 1.85, 0, -2.2, 3.2, 0.3, IRON, "Metal", { lod = "near" })
			rod(out, "StepRail", { x + e * 1.85, 3.2, -2.2 }, { x + e * 1.85, FLOOR + 2.9, 1.5 }, 0.24, STEEL, "Metal", { lod = "near" })
		end
	end
	-- Benches: cushions in turn blue, white and red, a back rail behind each row, blankets here and there.
	local pads = { BLUE, WHITE, RED }
	for b, block in BLOCKS do
		local x0, x1 = block[1] + 0.8, block[2] - 0.8
		for i = 0, n - 1 do
			local y, z = Lake.row(i)
			box(out, "BenchPlank", "Block", (x0 + x1) / 2, y + 1.3, z, x1 - x0, 0.3, 1.5, TIMBER, "Wood", { lod = "near" })
			local parts = 5
			for k = 0, parts - 1 do
				local w = (x1 - x0) / parts
				box(out, "BenchPad", "Block", x0 + (k + 0.5) * w, y + 1.53, z - 0.05, w - 0.15, 0.2, 1.3, pads[(k + i + b) % 3 + 1], "Fabric", { lod = "both" })
			end
			for _, x in { x0 + 1, (x0 + x1) / 2, x1 - 1 } do
				box(out, "BenchLeg", "Block", x, y + 0.62, z, 0.35, 1.1, 1.1, IRON, "Metal", { lod = "fine" })
			end
			if hash(i * 7 + b, 5) > 0.45 then
				local x = x0 + (x1 - x0) * (0.15 + 0.7 * hash(i, b * 11))
				box(out, "Blanket", "Block", x, y + 1.7, z, 2, 0.24, 1.2, if hash(b, i) > 0.5 then "#8f3b36" else "#3b6b57", "Fabric", { lod = "fine", ry = 0.12 })
			end
		end
	end
	-- The front: a panelled skirt of bright boards with the races' words, a rail over it.
	local words = { { -34.3, "ICE OVAL", "#c65f10" }, { 0, "LAKE GLASSMERE", NAVY }, { 34.3, "ICE DRIFT", "#6d3bb0" } }
	for i, w in words do
		local block = BLOCKS[i]
		local wide = block[2] - block[1]
		box(out, "SkirtBoard", "Block", (block[1] + block[2]) / 2, 1.75, 1.2, wide, 3.1, 0.4, w[3] :: string, "Wood", { lod = "both", solid = true, text = w[2], tc = "#ffffff", font = "LuckiestGuy" })
		box(out, "SkirtCap", "Block", (block[1] + block[2]) / 2, 3.42, 1.1, wide + 0.2, 0.28, 0.9, TIMBER, "Wood", { lod = "near" })
		box(out, "SkirtSnow", "Block", (block[1] + block[2]) / 2, 0.25, 0.7, wide + 0.6, 0.6, 1.4, SNOW, "Snow", { lod = "near" })
		box(out, "RailTop", "Block", (block[1] + block[2]) / 2, FLOOR + 2.9, 1.5, wide, 0.24, 0.3, STEEL, "Metal", { lod = "near" })
		for k = 0, 5 do
			post(out, "RailPost", block[1] + 0.2 + (wide - 0.4) * k / 5, FLOOR, 1.5, 2.9, 0.22, STEEL, "Metal", { lod = "near" })
		end
	end
	-- Ends and back: timber frames filled with boards, cross braced outside.
	for _, e in { -1, 1 } do
		for i = 0, n - 1 do
			local y = Lake.row(i)
			box(out, "EndRail", "Block", e * (W - 0.1), y + 2.9, 1.4 + (i + 0.5) * DEPTH, 0.28, 0.28, DEPTH, STEEL, "Metal", { lod = "near" })
			post(out, "EndPost", e * (W - 0.1), y, 1.4 + (i + 0.5) * DEPTH, 2.9, 0.22, STEEL, "Metal", { lod = "near" })
		end
		span(out, "EndBrace", "Block", { e * (W + 0.15), 0.4, 3 }, { e * (W + 0.15), top - 0.4, back - 0.6 }, 0.3, 0.7, TIMBER_DARK, "Wood", { lod = "near" })
		span(out, "EndBrace", "Block", { e * (W + 0.15), 0.4, back - 1 }, { e * (W + 0.15), top * 0.62, 10 }, 0.3, 0.7, TIMBER_DARK, "Wood", { lod = "near" })
	end
	-- Posts up the back, the roof on them reaching out over the benches, trussed underneath.
	local roofBack, roofFront = 24.6, 27.6
	local front = -0.6
	for k = 0, 6 do
		local x = -W + 0.8 + (W * 2 - 1.6) * k / 6
		box(out, "BackPost", "Block", x, roofBack / 2, back + 0.7, 1.2, roofBack, 1.2, TIMBER, "Wood", { lod = "both", solid = true })
		span(out, "RoofRafter", "Block", { x, roofBack - 0.5, back + 0.7 }, { x, roofFront - 0.6, front }, 0.7, 0.9, TIMBER, "Wood", { lod = "near" })
		span(out, "RoofBrace", "Block", { x, 17.4, back + 0.3 }, { x, roofBack + 0.6, back - 9 }, 0.6, 0.6, TIMBER_DARK, "Wood", { lod = "near" })
		if k < 6 then
			local mid = x + (W * 2 - 1.6) / 12
			box(out, "BackWall", "Block", mid, (top + 3.4 + 17.6) / 2, back + 0.7, (W * 2 - 1.6) / 6 - 1.2, 17.6 - top - 3.4, 0.35, "#8f5d36", "WoodPlanks", { lod = "both", solid = true })
			box(out, "BackWallLow", "Block", mid, (top + 3.4) / 2, back + 0.55, (W * 2 - 1.6) / 6 - 1.2, top + 3.4, 0.5, "#6b4a34", "WoodPlanks", { lod = "both", solid = true })
			-- A pennant for every nation's colours on the back wall.
			local flag = ({ RED, "#ffb020", BLUE, "#3fae5a", "#8e4bd8", "#ff9628" })[k + 1]
			box(out, "WallBanner", "Block", mid, top + 5.4, back + 0.4, 5, 3.4, 0.14, flag, "Fabric", { lod = "near" })
			box(out, "WallBannerBand", "Block", mid, top + 5.4, back + 0.31, 5, 0.9, 0.1, WHITE, "Fabric", { lod = "near" })
		end
	end
	local pitch = math.atan2(roofFront - roofBack, back + 0.7 - front)
	local len = math.sqrt((back + 3) ^ 2 + (roofFront - roofBack) ^ 2)
	local mz, my = (back + front) / 2 + 0.2, (roofBack + roofFront) / 2 + 0.35
	box(out, "StandRoof", "Block", 0, my, mz, W * 2 + 4, 0.5, len, "#33566e", "Metal", { lod = "both", rx = pitch })
	box(out, "StandRoofSnow", "Block", 0, my + 0.6, mz + 0.3, W * 2 + 3.4, 0.8, len - 0.8, SNOW, "Snow", { lod = "both", rx = pitch })
	for _, x in { -36, -12, 12, 36 } do
		box(out, "Purlin", "Block", x, my - 0.45, mz, 0.5, 0.5, len - 2, TIMBER_DARK, "Wood", { lod = "fine", rx = pitch })
	end
	-- Its name along the roof's front edge, lamps under it, icicles and lights.
	box(out, "RoofFascia", "Block", 0, roofFront + 0.1, front - 1.2, W * 2 + 4, 2, 0.5, NAVY, "Wood", { lod = "both" })
	box(out, "StandSign", "Block", 0, roofFront + 3.2, front - 1.1, 58, 4.6, 0.7, NAVY, "Wood", { lod = "both", text = "GLASSMERE ICE RACES", tc = SIGN_TEXT, font = "LuckiestGuy" })
	box(out, "StandSignSnow", "Block", 0, roofFront + 5.7, front - 1.1, 58.4, 0.5, 1.2, SNOW, "Snow", { lod = "both" })
	for _, e in { -1, 1 } do
		box(out, "SignEnd", "Block", e * 29.2, roofFront + 3.2, front - 1.1, 0.6, 5, 1, TIMBER, "Wood", { lod = "near" })
		span(out, "SignStay", "Block", { e * 22, roofFront + 4.6, front - 0.7 }, { e * 22, roofFront - 0.1, front + 6 }, 0.35, 0.35, IRON, "Metal", { lod = "near" })
		-- A tall flag at each end.
		post(out, "FlagPole", e * (W + 1.4), 0, back + 0.7, 38, 0.5, STEEL, "Metal", { lod = "both" })
		box(out, "FlagKnob", "Ball", e * (W + 1.4), 38.3, back + 0.7, 0.9, 0.9, 0.9, "#c9a227", "Metal", { lod = "near" })
		for r = 0, 2 do
			for c = 0, 4 do
				box(out, "ChequerFlag", "Block", e * (W + 1.4) + e * (0.9 + c * 1.5), 36.4 - r * 1.5, back + 0.7 + 0.25 * math.sin(c * 1.3), 1.55, 1.5, 0.14, if (r + c) % 2 == 0 then "#1b1d21" else WHITE, "Fabric", { lod = "both", ry = 0.16 * math.cos(c * 1.3) })
			end
		end
	end
	for _, x in { -40, -24, -8, 8, 24, 40 } do
		box(out, "StandLampHood", "Block", x, roofFront - 1.3, front + 1.5, 2.4, 0.4, 1.2, IRON, "Metal", { lod = "near" })
		box(out, "StandLamp", "Block", x, roofFront - 1.55, front + 1.5, 2, 0.16, 0.9, "#fff1c9", "SmoothPlastic", { lod = "near", lamp = if math.abs(x) == 24 then "#ffe0a3" else nil })
	end
	icicles(out, -W - 1.6, W + 1.6, roofFront - 0.9, front - 1.2, 2.6, 5)
	for k = 0, 3 do
		Kit.bunting(out, { -W + k * 25, roofFront - 1.4, front - 0.8 }, { -W + (k + 1) * 25, roofFront - 1.4, front - 0.8 }, 1.6, 20 + k)
	end
	return out
end

-- ---- Race Control ----------------------------------------------------------------------------------

Lake.TOWER = { x = 66, z = 9 } -- in the stand's frame
local TOWER = inside(STAND, Lake.TOWER.x, Lake.TOWER.z, 0)
Lake.TOWER_AT = TOWER

local function cup(out: Out, x: number, y: number, z: number, c: string, s: number)
	box(out, "CupFoot", "Block", x, y + 0.2 * s, z, 0.9 * s, 0.4 * s, 0.9 * s, "#2b1d14", "Wood", { lod = "near" })
	post(out, "CupStem", x, y + 0.4 * s, z, 0.5 * s, 0.24 * s, c, "Metal", { lod = "near" })
	box(out, "CupBowl", "Ball", x, y + 1.3 * s, z, 1 * s, 1.1 * s, 1 * s, c, "Metal", { lod = "near" })
	post(out, "CupLip", x, y + 1.6 * s, z, 0.3 * s, 1.1 * s, c, "Metal", { lod = "near" })
	for _, e in { -1, 1 } do
		box(out, "CupEar", "Block", x + e * 0.66 * s, y + 1.35 * s, z, 0.34 * s, 0.14 * s, 0.14 * s, c, "Metal", { lod = "fine" })
		box(out, "CupEar", "Block", x + e * 0.8 * s, y + 1.15 * s, z, 0.13 * s, 0.5 * s, 0.14 * s, c, "Metal", { lod = "fine" })
	end
end

local function tower(): { Piece }
	local out: Out = {}
	local hw, hd = 8, 6.5
	-- The ground floor: a stone foot, log walls, the trophy window in front, a door on the side.
	box(out, "TowerFoot", "Block", 0, 0.7, 0, hw * 2 + 1.2, 1.6, hd * 2 + 1.2, "#8d8f94", "Cobblestone", { lod = "both", solid = true })
	box(out, "TowerFootSnow", "Block", 0, 1.56, -hd - 0.32, hw * 2 + 1.3, 0.24, 0.7, SNOW, "Snow", { lod = "near" })
	box(out, "TowerWall", "Block", 0, 6.4, hd - 0.4, hw * 2, 9.8, 0.8, TIMBER, "Wood", { lod = "both", solid = true, shadow = true })
	for _, e in { -1, 1 } do
		box(out, "TowerWall", "Block", e * (hw - 0.4), 6.4, 0, 0.8, 9.8, hd * 2, TIMBER, "Wood", { lod = "both", solid = true, shadow = true })
		box(out, "TowerPier", "Block", e * (hw - 1.1), 6.4, -hd + 0.4, 2.2, 9.8, 0.8, TIMBER, "Wood", { lod = "both", solid = true })
		for k = 0, 5 do
			rod(out, "TowerLog", { e * (hw + 0.05), 2.4 + k * 1.6, -hd - 0.25 }, { e * (hw + 0.05), 2.4 + k * 1.6, hd + 0.25 }, 0.7, "#855733", "Wood", { lod = "near" })
		end
	end
	box(out, "TowerSill", "Block", 0, 2.3, -hd + 0.4, hw * 2 - 4.4, 1.6, 0.8, TIMBER, "Wood", { lod = "both", solid = true })
	box(out, "TowerHead", "Block", 0, 10.2, -hd + 0.4, hw * 2 - 4.4, 2.2, 0.8, TIMBER, "Wood", { lod = "both" })
	box(out, "TrophySign", "Block", 0, 10.2, -hd - 0.15, 11, 1.7, 0.35, NAVY, "Wood", { lod = "near", text = "TROPHY ROOM", tc = SIGN_TEXT, font = "LuckiestGuy" })
	box(out, "TrophyGlass", "Block", 0, 6.1, -hd + 0.3, hw * 2 - 4.4, 6, 0.14, GLASS, "Glass", { lod = "both", solid = true, t = 0.82 })
	for _, x in { -5.8, -1.95, 1.95, 5.8 } do
		box(out, "TrophyBar", "Block", x, 6.1, -hd + 0.2, 0.25, 6, 0.3, TIMBER_DARK, "Wood", { lod = "near" })
	end
	box(out, "TrophyFloor", "Block", 0, 1.6, 0, hw * 2 - 1.6, 0.2, hd * 2 - 1.6, "#6b4428", "WoodPlanks", { lod = "near" })
	box(out, "TrophyBack", "Block", 0, 6.2, 0.4, hw * 2 - 1.6, 9.2, 0.3, "#7c1f24", "Fabric", { lod = "near" })
	for k, h in { 3.1, 5.6 } do
		box(out, "TrophyShelf", "Block", 0, h, -1.4 - (2 - k) * 1.1, 11.2, 0.3, 2, "#5a3a22", "Wood", { lod = "near" })
	end
	-- (The three medals' cups in front, old winners' behind.)
	cup(out, 0, 3.25, -2.6, "#ffd23f", 1.35)
	cup(out, -3.6, 3.25, -2.6, "#dfe6ee", 1.1)
	cup(out, 3.6, 3.25, -2.6, "#e0915a", 1.1)
	for k = 0, 4 do
		cup(out, -4.4 + k * 2.2, 5.75, -1.4, if k % 2 == 0 then "#d8b24a" else "#c3ccd6", 0.75)
	end
	box(out, "TrophyGlow", "Block", 0, 9, -3.4, 10, 0.16, 0.5, "#fff1c9", "SmoothPlastic", { lod = "near", lamp = "#ffe2a8" })
	-- A plank door on the end toward the stand.
	box(out, "TowerDoor", "Block", -hw - 0.12, 5.2, 2.6, 0.35, 7.4, 3.8, "#24404f", "WoodPlanks", { lod = "near" })
	box(out, "TowerDoorKnob", "Ball", -hw - 0.42, 5.1, 1.2, 0.35, 0.35, 0.35, "#c9a227", "Metal", { lod = "fine" })
	box(out, "TowerDoorHood", "Block", -hw - 1.1, 9.5, 2.6, 2.4, 0.35, 5, "#33566e", "Metal", { lod = "near", rz = 0.3 })
	-- The big clock and lap board between the floors.
	box(out, "TowerBand", "Block", 0, 14.4, 0, hw * 2 - 1, 6.6, hd * 2 - 1, "#8f5d36", "WoodPlanks", { lod = "both", solid = true, shadow = true })
	box(out, "ClockBoard", "Block", 0, 14.4, -hd + 0.1, hw * 2 - 1.6, 5.4, 0.7, "#15181d", "SmoothPlastic", { lod = "both" })
	box(out, "ClockTitle", "Block", 0, 16.1, -hd - 0.32, 13, 1.7, 0.16, "#15181d", "SmoothPlastic", { lod = "near", text = "RACE CONTROL", tc = "#ffffff", font = "LuckiestGuy" })
	box(out, "ClockText", "Block", 0, 13.6, -hd - 0.32, 13, 2.8, 0.16, "#15181d", "SmoothPlastic", { lod = "near", text = "3 LAPS TO GOLD", tc = "#ffb020", font = "LuckiestGuy" })
	-- The cabin: overhanging, glass all round its front, everything on inside.
	local cw, cd, y0 = hw + 1.6, hd + 1.4, 17.8
	box(out, "CabinFloor", "Block", 0, y0 + 0.3, 0, cw * 2, 0.7, cd * 2, TIMBER_DARK, "Wood", { lod = "both", solid = true })
	for _, e in { -1, 1 } do
		for _, z in { -cd + 0.5, cd - 0.5 } do
			box(out, "CabinPost", "Block", e * (cw - 0.5), y0 + 4.9, z, 0.9, 8.6, 0.9, TIMBER, "Wood", { lod = "both" })
		end
		span(out, "CabinKnee", "Block", { e * (hw - 0.8), y0 - 3.4, -hd + 0.6 }, { e * (cw - 0.6), y0, -cd + 0.6 }, 0.7, 0.7, TIMBER_DARK, "Wood", { lod = "near" })
		box(out, "CabinSide", "Block", e * (cw - 0.3), y0 + 1.9, 0, 0.5, 2.6, cd * 2 - 1.4, "#8f5d36", "WoodPlanks", { lod = "both" })
		box(out, "CabinGlass", "Block", e * (cw - 0.3), y0 + 5.9, 0, 0.14, 5.4, cd * 2 - 1.4, GLASS, "Glass", { lod = "near", t = 0.8 })
		box(out, "CabinMullion", "Block", e * (cw - 0.3), y0 + 5.9, 0, 0.3, 5.4, 0.35, TIMBER_DARK, "Wood", { lod = "near" })
	end
	box(out, "CabinBack", "Block", 0, y0 + 4.9, cd - 0.4, cw * 2 - 1.2, 8.6, 0.5, "#8f5d36", "WoodPlanks", { lod = "both", shadow = true })
	box(out, "CabinFront", "Block", 0, y0 + 1.5, -cd + 0.3, cw * 2 - 1.4, 1.8, 0.5, "#8f5d36", "WoodPlanks", { lod = "both" })
	box(out, "CabinGlass", "Block", 0, y0 + 5.5, -cd + 0.3, cw * 2 - 1.4, 6.2, 0.14, GLASS, "Glass", { lod = "near", t = 0.84 })
	for _, x in { -4.6, 0, 4.6 } do
		box(out, "CabinMullion", "Block", x, y0 + 5.5, -cd + 0.3, 0.3, 6.2, 0.35, TIMBER_DARK, "Wood", { lod = "near" })
	end
	-- Inside it: the long desk with its screens, the microphone, a chair, the timing sheets, a lamp.
	box(out, "Desk", "Block", 0, y0 + 2.7, -cd + 2.4, 15, 0.3, 2.8, "#c69a63", "Wood", { lod = "near" })
	for _, e in { -1, 1 } do
		box(out, "DeskSide", "Block", e * 7.2, y0 + 1.6, -cd + 2.4, 0.3, 2, 2.6, TIMBER, "Wood", { lod = "near" })
	end
	local shows = { "#2f80ed", "#27ae60", "#eb5757" }
	for k = 0, 2 do
		local x = -4.6 + k * 4.6
		box(out, "Screen", "Block", x, y0 + 4.2, -cd + 1.9, 3.2, 2, 0.25, "#15181d", "SmoothPlastic", { lod = "near" })
		box(out, "ScreenFace", "Block", x, y0 + 4.2, -cd + 2.05, 2.9, 1.7, 0.08, "#dff1ff", "SmoothPlastic", { lod = "near" })
		for r = 0, 2 do
			box(out, "ScreenRow", "Block", x - 0.3 * r / 2, y0 + 4.7 - r * 0.5, -cd + 2.11, 2.3 - r * 0.45, 0.24, 0.05, shows[(k + r) % 3 + 1], "SmoothPlastic", { lod = "fine" })
		end
		post(out, "ScreenLeg", x, y0 + 2.85, -cd + 1.9, 0.5, 0.3, IRON, "Metal", { lod = "fine" })
	end
	post(out, "MicFoot", 2.3, y0 + 2.85, -cd + 3, 0.12, 0.8, IRON, "Metal", { lod = "fine" })
	rod(out, "MicNeck", { 2.3, y0 + 2.9, -cd + 3 }, { 2.3, y0 + 4, -cd + 3.5 }, 0.12, STEEL, "Metal", { lod = "near" })
	box(out, "MicHead", "Ball", 2.3, y0 + 4.1, -cd + 3.55, 0.45, 0.45, 0.45, "#15181d", "Metal", { lod = "near" })
	box(out, "TimingSheet", "Block", -2.3, y0 + 2.88, -cd + 2.9, 1.1, 0.05, 1.4, "#ffffff", "SmoothPlastic", { lod = "fine", ry = 0.2 })
	post(out, "DeskMug", 5.9, y0 + 2.85, -cd + 3.1, 0.6, 0.5, RED, "SmoothPlastic", { lod = "fine" })
	post(out, "ChairPost", 0, y0 + 0.65, -cd + 5.2, 1.5, 0.3, IRON, "Metal", { lod = "near" })
	box(out, "ChairSeat", "Block", 0, y0 + 2.2, -cd + 5.2, 1.9, 0.35, 1.8, "#26303a", "Fabric", { lod = "near" })
	box(out, "ChairBack", "Block", 0, y0 + 3.6, -cd + 6, 1.8, 2.3, 0.3, "#26303a", "Fabric", { lod = "near" })
	box(out, "LapMap", "Block", 0, y0 + 5.6, cd - 0.75, 9, 4.4, 0.16, "#e8f3fa", "SmoothPlastic", { lod = "near" })
	for _, q in { { 0, 1.2, 5, 0.3 }, { 0, -1.2, 5, 0.3 }, { -2.7, 0, 0.3, 2 }, { 2.7, 0, 0.3, 2 } } do
		box(out, "LapMapLine", "Block", q[1], y0 + 5.6 + q[2], cd - 0.86, q[3], q[4], 0.08, "#ff9628", "SmoothPlastic", { lod = "fine" })
	end
	post(out, "CabinLampCord", 0, y0 + 8, 0, 1.2, 0.1, IRON, "Metal", { lod = "fine" })
	box(out, "CabinLamp", "Ball", 0, y0 + 7.8, 0, 1.1, 0.8, 1.1, "#fff1c9", "SmoothPlastic", { lod = "near", lamp = "#ffdf9f" })
	-- The roof: snow, icicles, loudspeakers, an aerial with a red lamp.
	local ry = y0 + 9.4
	box(out, "CabinRoof", "Block", 0, ry, 0, cw * 2 + 3, 0.7, cd * 2 + 3, "#33566e", "Metal", { lod = "both" })
	box(out, "CabinRoofSnow", "Block", 0, ry + 0.7, 0, cw * 2 + 2.6, 0.9, cd * 2 + 2.6, SNOW, "Snow", { lod = "both" })
	box(out, "CabinRoofDrift", "Ball", -2, ry + 1.1, 1, 12, 1.8, 9, SNOW, "Snow", { lod = "near" })
	icicles(out, -cw - 1, cw + 1, ry - 0.35, -cd - 1.4, 1.9, 31)
	for _, e in { -1, 1 } do
		box(out, "Speaker", "Block", e * (cw - 1), ry + 1.9, -cd + 0.4, 1.6, 1.5, 1.4, "#3a464e", "Metal", { lod = "near", ry = e * 0.4 })
		box(out, "SpeakerMouth", "Block", e * (cw - 1) + e * -0.28, ry + 1.9, -cd - 0.36, 1.2, 1.1, 0.1, "#15181d", "SmoothPlastic", { lod = "fine", ry = e * 0.4 })
	end
	post(out, "Aerial", cw - 2.5, ry + 1, cd - 1.5, 9, 0.24, STEEL, "Metal", { lod = "near" })
	for k = 0, 2 do
		box(out, "AerialArm", "Block", cw - 2.5, ry + 5 + k * 1.6, cd - 1.5, 2.6 - k * 0.6, 0.14, 0.14, STEEL, "Metal", { lod = "fine" })
	end
	box(out, "AerialTip", "Ball", cw - 2.5, ry + 10.2, cd - 1.5, 0.6, 0.6, 0.6, "#ff4d4d", "SmoothPlastic", { lod = "near" })
	-- The stair up its back.
	for k = 0, 13 do
		box(out, "StairTread", "Block", -hw + 1 + k * 1.15, 1 + k * 1.28, hd + 1.7, 1.3, 0.25, 2.6, PLANK, "WoodPlanks", { lod = "near" })
	end
	for _, z in { hd + 0.5, hd + 2.9 } do
		span(out, "StairString", "Block", { -hw + 0.4, 0.4, z }, { -hw + 16, 17.8, z }, 0.3, 0.7, TIMBER_DARK, "Wood", { lod = "near" })
	end
	rod(out, "StairRail", { -hw + 0.4, 4, hd + 2.9 }, { -hw + 16, 21, hd + 2.9 }, 0.22, STEEL, "Metal", { lod = "near" })
	for k = 0, 4 do
		post(out, "StairRailPost", -hw + 0.8 + k * 3.7, 1 + k * 4.1, hd + 2.9, 3, 0.18, STEEL, "Metal", { lod = "fine" })
	end
	return out
end

-- ---- The prize on its plinth --------------------------------------------------------------------------

-- Where the Spindrift stands (client/SnowLake puts the real car there): in the stand's frame.
Lake.PLINTH = { x = -68, z = 7, top = 1.9, r = 11 }
Lake.PRIZE_AT = inside(STAND, Lake.PLINTH.x, Lake.PLINTH.z, 0)

local function plinth(): { Piece }
	local out: Out = {}
	local P = Lake.PLINTH
	post(out, "PlinthFoot", 0, 0, 0, 1, P.r * 2 + 2, "#8d8f94", "Cobblestone", { lod = "both", solid = true })
	post(out, "PlinthRing", 0, 1, 0, 0.5, P.r * 2 + 0.6, "#c9a227", "Metal", { lod = "both", solid = true })
	post(out, "PlinthTop", 0, 1.4, 0, 0.5, P.r * 2, "#e8f3fa", "SmoothPlastic", { lod = "both", solid = true })
	-- Behind it, a timber frame with what it takes to win it.
	for _, e in { -1, 1 } do
		box(out, "PrizePost", "Block", e * 13.4, 9.5, 8.6, 1.3, 19, 1.3, TIMBER, "Wood", { lod = "both", solid = true })
		box(out, "PrizePostSnow", "Ball", e * 13.4, 0.3, 8.6, 4, 1.6, 4, SNOW, "Snow", { lod = "near" })
		span(out, "PrizeKnee", "Block", { e * 13, 14.6, 8.6 }, { e * 9.6, 18.2, 8.6 }, 0.7, 0.7, TIMBER_DARK, "Wood", { lod = "near" })
		-- Spot lamps on the ice, pointing at the car.
		box(out, "SpotStand", "Block", e * 11.5, 0.6, -10.5, 1, 1.2, 1, IRON, "Metal", { lod = "near" })
		box(out, "SpotHead", "Block", e * 11.3, 1.6, -10.2, 1.5, 1.2, 1.2, IRON, "Metal", { lod = "near", ry = e * -0.8, rx = -0.4 })
		box(out, "SpotLamp", "Block", e * 10.9, 1.8, -9.6, 1.1, 0.8, 0.1, "#fff1c9", "SmoothPlastic", { lod = "near", ry = e * -0.8, rx = -0.4 })
	end
	box(out, "PrizeBeam", "Block", 0, 18.6, 8.6, 29, 1.3, 1.3, TIMBER, "Wood", { lod = "both" })
	box(out, "PrizeName", "Block", 0, 15.6, 8.5, 22, 4, 0.6, NAVY, "Wood", { lod = "both", text = "WIN SPINDRIFT", tc = SIGN_TEXT, font = "LuckiestGuy", both = true })
	box(out, "PrizeHow", "Block", 0, 12, 8.5, 20, 2.4, 0.5, "#15181d", "Wood", { lod = "both", text = "GOLD ON ALL 4 ICE RACES", tc = "#ffd23f", font = "LuckiestGuy", both = true })
	for _, e in { -1, 1 } do
		box(out, "PrizeHang", "Block", e * 8.4, 13.4, 8.5, 0.24, 0.7, 0.24, IRON, "Metal", { lod = "near" })
		box(out, "PrizeHang", "Block", e * 8.4, 17.8, 8.5, 0.24, 0.7, 0.24, IRON, "Metal", { lod = "near" })
	end
	for _, f in { -1, 1 } do
		box(out, "PrizeRoof", "Block", 0, 20, 8.6 + f * 1.3, 32, 0.4, 3.2, "#33566e", "Metal", { lod = "both", rx = f * 0.5 })
		box(out, "PrizeRoofSnow", "Block", 0, 20.45, 8.6 + f * 1.25, 31.6, 0.6, 3, SNOW, "Snow", { lod = "both", rx = f * 0.5 })
	end
	icicles(out, -15, 15, 19.1, 5.8, 1.9, 47)
	return out
end

-- ---- The Glacier Rally's desk -------------------------------------------------------------------------

Lake.DESK = { x = 98, z = 5 }
local DESK = inside(STAND, Lake.DESK.x, Lake.DESK.z, 0)

local function desk(): { Piece }
	local out: Out = {}
	box(out, "DeskFloor", "Block", 0, 0.3, 0, 20, 0.6, 9, PLANK, "WoodPlanks", { lod = "both", solid = true })
	box(out, "DeskCounter", "Block", 0, 2.4, -1.4, 13, 3.6, 2.4, "#8f211c", "WoodPlanks", { lod = "both", solid = true })
	box(out, "DeskTop", "Block", 0, 4.35, -1.4, 13.8, 0.35, 3.2, PLANK, "Wood", { lod = "near" })
	for k = 0, 4 do
		box(out, "DeskPanel", "Block", -5 + k * 2.5, 2.4, -2.66, 2.1, 2.6, 0.12, "#f3ead8", "Wood", { lod = "near" })
	end
	for _, e in { -1, 1 } do
		for _, z in { -3.4, 3.6 } do
			post(out, "DeskPost", e * 9.2, 0.6, z, 11.6, 0.8, TIMBER, "Wood", { lod = "both", solid = true })
		end
	end
	-- The mountain with the track down it, painted on the back board.
	box(out, "MapBoard", "Block", 0, 6.6, 3.5, 17.4, 9.6, 0.4, "#9fd3ea", "Wood", { lod = "both", solid = true })
	for i, m in { { 1.2, 5.4, 11, "#ffffff" }, { -5, 3.6, 6.4, "#dfeaf2" }, { 6.2, 3, 5, "#dfeaf2" } } :: { { any } } do
		for _, e in { -1, 1 } do
			box(out, "MapHill", "Wedge", m[1] + e * m[3] / 4, 3.4 + m[2] / 2, 3.26 - (if i == 1 then 0.04 else 0), 0.1, m[2], m[3] / 2, m[4], "SmoothPlastic", { lod = "near", ry = e * -HALF_PI })
		end
	end
	box(out, "MapLake", "Block", 0, 2.9, 3.18, 16.6, 1.4, 0.12, "#7fc4e4", "SmoothPlastic", { lod = "near" })
	local way = { { 1.2, 8.4 }, { 2.4, 7.5 }, { 0.2, 6.8 }, { 3, 6 }, { 0.4, 5.2 }, { 1.8, 4 } }
	for k = 1, #way - 1 do
		span(out, "MapTrack", "Block", { way[k][1], way[k][2], 3.1 }, { way[k + 1][1], way[k + 1][2], 3.1 }, 0.1, 0.45, "#ec4040", "SmoothPlastic", { lod = "near" })
	end
	box(out, "MapStart", "Ball", 1.2, 8.5, 3.05, 0.9, 0.9, 0.3, "#3fae5a", "SmoothPlastic", { lod = "near" })
	box(out, "MapEnd", "Ball", 1.8, 3.9, 3.05, 0.9, 0.9, 0.3, "#1b1d21", "SmoothPlastic", { lod = "near" })
	-- On the counter: a bell, helmets for the co-drivers, a stack of road books.
	post(out, "BellFoot", 3.4, 4.53, -1.6, 0.16, 1, "#8f211c", "Wood", { lod = "fine" })
	box(out, "Bell", "Ball", 3.4, 4.9, -1.6, 0.9, 0.7, 0.9, "#c9a227", "Metal", { lod = "near" })
	for k, c in { "#ec4040", "#f7f9fb", "#1f6fd1" } do
		local x = -5.4 + (k - 1) * 1.8
		box(out, "Helmet", "Ball", x, 5.3, -1.3, 1.5, 1.5, 1.6, c, "SmoothPlastic", { lod = "near" })
		box(out, "Visor", "Block", x, 5.35, -2, 1.1, 0.55, 0.35, "#15181d", "SmoothPlastic", { lod = "fine" })
	end
	for k = 0, 3 do
		box(out, "RoadBook", "Block", 4.9, 4.64 + k * 0.2, -1.5, 1.5, 0.18, 1.1, ({ "#ec4040", "#ffd23f", "#ec4040", "#f7f9fb" })[k + 1], "SmoothPlastic", { lod = "fine", ry = k * 0.18 })
	end
	-- The roof with its name.
	for _, f in { -1, 1 } do
		box(out, "DeskRoof", "Block", 0, 13.2, f * 2.7, 23, 0.45, 6.4, "#33566e", "Metal", { lod = "both", rx = f * 0.42 })
		box(out, "DeskRoofSnow", "Block", 0, 13.75, f * 2.65, 22.6, 0.7, 6.1, SNOW, "Snow", { lod = "both", rx = f * 0.42 })
	end
	box(out, "DeskSign", "Block", 0, 14.4, -6.1, 20, 3.2, 0.5, "#b3261e", "Wood", { lod = "both", text = "GLACIER RALLY", tc = "#ffffff", font = "LuckiestGuy" })
	box(out, "DeskHow", "Block", 0, 10.6, -6.1, 15, 1.9, 0.4, "#15181d", "Wood", { lod = "both", text = "RACE FROM THE TOP", tc = SIGN_TEXT, font = "LuckiestGuy" })
	for _, e in { -1, 1 } do
		box(out, "DeskSignPost", "Block", e * 7.2, 12.3, -5.6, 0.4, 4.6, 0.4, TIMBER_DARK, "Wood", { lod = "near" })
	end
	box(out, "DeskLantern", "Block", 0, 10.9, 0.4, 0.9, 1.3, 0.9, "#ffe3a3", "SmoothPlastic", { lod = "near", lamp = "#ffd58a" })
	icicles(out, -11, 11, 11.7, -5.7, 1.8, 61)
	return out
end

-- ---- Round the track -----------------------------------------------------------------------------------

-- One stretch of the bends' outside wall, w long: tyres painted red and white, the snow the plough
-- threw up behind them.
local function wall(w: number, seed: number): { Piece }
	local out: Out = {}
	local n = math.floor(w / 3.2 + 0.5)
	for k = 0, n - 1 do
		local x = -w / 2 + (k + 0.5) * w / n
		local c = if (k + seed) % 2 == 0 then RED else WHITE
		for r = 0, 1 do
			post(out, "TyreWall", x, r * 1.15, -0.4 + 0.12 * hash(k, seed + r), 1.1, 3.1, c, "Rubber", { lod = "near" })
		end
		post(out, "TyreHole", x, 2.27, -0.4, 0.06, 1.5, "#1b1d21", "SmoothPlastic", { lod = "fine" })
	end
	box(out, "WallCore", "Block", 0, 1.3, 0.4, w + 0.3, 2.6, 1.6, "#d9e6ee", "Snow", { lod = "both", solid = true })
	for k = 0, 2 do
		local h = 3.6 + 1.6 * hash(seed, k * 3)
		box(out, "SnowBank", "Ball", (k - 1) * w / 3, 0.6, 3.6 + hash(k, seed), w / 2.1, h * 2, 6.4, SNOW, "Snow", { lod = "both" })
	end
	return out
end

-- A ring's snow island: a round bank with a flag on it and a snowman in a crash helmet.
local function island(i: number): { Piece }
	local out: Out = {}
	local r = Races.RING.inner - 1.5
	post(out, "IslandKerb", 0, 0, 0, 0.9, r * 2, if i == 1 then "#6d3bb0" else "#c65f10", "SmoothPlastic", { lod = "both", solid = true })
	for k = 0, 15 do
		local a = k / 16 * math.pi * 2
		if k % 2 == 0 then
			box(out, "KerbBlock", "Block", math.sin(a) * (r - 0.1), 0.5, math.cos(a) * (r - 0.1), r * 0.39, 1, 0.5, WHITE, "SmoothPlastic", { lod = "near", ry = a })
		end
	end
	box(out, "IslandSnow", "Ball", 0, 0.7, 0, r * 1.86, 6.4, r * 1.86, SNOW, "Snow", { lod = "both", solid = true })
	box(out, "IslandDrift", "Ball", 4, 0.9, 3, r, 4.4, r * 0.8, "#eaf2f7", "Snow", { lod = "near" })
	-- The snowman.
	local sx, sz = -1.6, -2
	box(out, "Snowman", "Ball", sx, 5, sz, 3.6, 3.4, 3.6, WHITE, "Snow", { lod = "both" })
	box(out, "Snowman", "Ball", sx, 7.6, sz, 2.7, 2.6, 2.7, WHITE, "Snow", { lod = "both" })
	box(out, "Snowman", "Ball", sx, 9.6, sz, 2, 2, 2, WHITE, "Snow", { lod = "both" })
	box(out, "SnowmanHelmet", "Ball", sx, 10, sz + 0.15, 2.3, 1.9, 2.3, if i == 1 then "#8e4bd8" else "#ff9628", "SmoothPlastic", { lod = "near" })
	box(out, "SnowmanVisor", "Block", sx, 9.75, sz - 1, 1.5, 0.35, 0.4, "#15181d", "SmoothPlastic", { lod = "near" })
	box(out, "SnowmanNose", "Wedge", sx, 9.3, sz - 1.35, 0.3, 0.3, 0.9, "#ff8a3c", "SmoothPlastic", { lod = "near" })
	post(out, "SnowmanScarf", sx, 8.6, sz, 0.45, 2.1, RED, "Fabric", { lod = "near" })
	box(out, "SnowmanScarfEnd", "Block", sx + 0.6, 7.8, sz - 1.3, 0.55, 1.6, 0.2, RED, "Fabric", { lod = "near", rz = 0.15 })
	for k = 0, 2 do
		box(out, "SnowmanButton", "Ball", sx, 6.9 + k * 0.6, sz - 1.3 + 0.08 * k, 0.3, 0.3, 0.3, "#15181d", "SmoothPlastic", { lod = "fine" })
	end
	for _, e in { -1, 1 } do
		rod(out, "SnowmanArm", { sx + e * 1.1, 7.8, sz }, { sx + e * 2.9, 9, sz - 0.4 }, 0.2, TIMBER_DARK, "Wood", { lod = "near" })
	end
	-- The flag.
	post(out, "RingPole", 3.4, 2.6, 2.4, 13, 0.4, STEEL, "Metal", { lod = "both" })
	for k = 0, 3 do
		-- (Each strip runs from where the last one ends, so the wave has no gaps.)
		local z0, z1 = 0.22 * math.sin(k * 1.4), 0.22 * math.sin((k + 1) * 1.4)
		box(out, "RingFlag", "Block", 4.3 + k * 1.4, 14, 2.4 + (z0 + z1) / 2, math.sqrt(1.4 ^ 2 + (z1 - z0) ^ 2) + 0.06, 3 - k * 0.15, 0.14, if i == 1 then "#8e4bd8" else "#ff9628", "Fabric", { lod = "both", ry = -math.atan2(z1 - z0, 1.4) })
	end
	box(out, "RingKnob", "Ball", 3.4, 15.8, 2.4, 0.7, 0.7, 0.7, "#c9a227", "Metal", { lod = "near" })
	return out
end

-- A quarter of a ring's edge: the line painted under the ice's shine, cones on it.
local function edge(i: number, q: number): { Piece }
	local out: Out = {}
	local r = Races.RING.outer
	local c = if i == 1 then "#8e4bd8" else "#ff9628"
	local n = 10
	for k = 0, n - 1 do
		local a = (q + (k + 0.5) / n) * HALF_PI
		box(out, "RingLine", "Block", math.sin(a) * r, 0.05, math.cos(a) * r, r * HALF_PI / n * 0.72, 0.1, 0.9, c, "SmoothPlastic", { lod = "near", ry = a })
	end
	for k = 0, 3 do
		local a = (q + k / 4) * HALF_PI
		local x, z = math.sin(a) * (r + 1.6), math.cos(a) * (r + 1.6)
		box(out, "ConeFoot", "Block", x, 0.14, z, 1.7, 0.24, 1.7, "#1b1d21", "Rubber", { lod = "near", ry = a })
		post(out, "Cone", x, 0.25, z, 0.9, 1.2, "#ff6a1f", "SmoothPlastic", { lod = "near" })
		post(out, "ConeBand", x, 1.15, z, 0.6, 0.92, WHITE, "SmoothPlastic", { lod = "near" })
		post(out, "ConeTop", x, 1.75, z, 0.7, 0.6, "#ff6a1f", "SmoothPlastic", { lod = "near" })
	end
	return out
end

-- A little flag on the oval's inside edge.
local function flag(k: number): { Piece }
	local out: Out = {}
	box(out, "FlagFoot", "Ball", 0, 0.1, 0, 1.8, 0.9, 1.8, SNOW, "Snow", { lod = "near" })
	post(out, "FlagStick", 0, 0, 0, 5, 0.22, "#ffffff", "SmoothPlastic", { lod = "near" })
	box(out, "FlagCloth", "Block", 0.95, 4.3, 0, 1.8, 1.2, 0.1, if k % 2 == 0 then RED else BLUE, "Fabric", { lod = "near" })
	return out
end

-- A floodlight mast, its lamps toward -z.
local function mast(): { Piece }
	local out: Out = {}
	box(out, "MastFoot", "Block", 0, 0.8, 0, 3.2, 1.8, 3.2, "#8d8f94", "Concrete", { lod = "both", solid = true })
	box(out, "MastSnow", "Ball", 0, 0.4, 0, 6, 1.8, 6, SNOW, "Snow", { lod = "near" })
	post(out, "Mast", 0, 1.6, 0, 33, 1, STEEL, "Metal", { lod = "both", solid = true })
	for k = 0, 11 do
		box(out, "MastRung", "Block", 0, 4 + k * 2.4, 0.62, 1.1, 0.14, 0.14, IRON, "Metal", { lod = "fine" })
	end
	box(out, "MastArm", "Block", 0, 34, -0.3, 9.6, 0.5, 0.5, STEEL, "Metal", { lod = "both" })
	box(out, "MastArm", "Block", 0, 31.6, -0.3, 9.6, 0.5, 0.5, STEEL, "Metal", { lod = "both" })
	for r = 0, 1 do
		for k = 0, 3 do
			local x, y = -3.6 + k * 2.4, 34 - r * 2.4
			box(out, "FloodBox", "Block", x, y, -1, 2, 1.7, 0.9, IRON, "Metal", { lod = "near", rx = -0.45 })
			box(out, "FloodFace", "Block", x, y - 0.22, -1.44, 1.7, 1.4, 0.1, "#fff6dc", "SmoothPlastic", { lod = "both", rx = -0.45 })
		end
	end
	box(out, "MastTopSnow", "Block", 0, 34.45, -0.3, 9.4, 0.35, 0.7, SNOW, "Snow", { lod = "near" })
	return out
end

-- The start straight's paint: the grid's boxes behind the gate's chequered line.
local function grid(): { Piece }
	local out: Out = {}
	for _, b in { { -5, 12 }, { 5, 12 }, { -10, 0 }, { 10, 0 }, { -5, -16 }, { 0, -16 } } do
		-- (Painted for the drivers' places, all behind the line.)
		local x, z = b[1], b[2] - 26
		if b[1] ~= 0 then
			box(out, "GridBox", "Block", x, 0.05, z + 7, 5, 0.1, 0.5, "#ffffff", "SmoothPlastic", { lod = "near" })
			for _, e in { -1, 1 } do
				box(out, "GridBox", "Block", x + e * 2.5, 0.05, z + 5, 0.4, 0.1, 4.4, "#ffffff", "SmoothPlastic", { lod = "near" })
			end
		end
	end
	return out
end

-- ---- Where it all goes ----------------------------------------------------------------------------------

-- The bends' walls leave a way through on each end: the rally comes out onto the ice there, and cars
-- drive in and out of the middle.
Lake.GAP = 0.3 -- radians either side of each bend's middle
local WALL_OUT = O.r + O.half + 7

function Lake.spots(): { { [string]: any } }
	local out: { { [string]: any } } = {}
	local function add(f: Frame, kind: string, make: () -> { Piece }, city: boolean?)
		table.insert(out, spotIn(f, kind, make, city))
	end
	add(STAND, "icestand", grandstand, true)
	add(TOWER, "icetower", tower, true)
	add(Lake.PRIZE_AT, "iceprize", plinth, true)
	add(DESK, "icedesk", desk, true)
	-- The walls.
	for _, e in { -1, 1 } do
		local n = 20
		for k = 0, n - 1 do
			local a = (k + 0.5) / n * math.pi - HALF_PI -- (0 the bend's middle, out along the lake)
			if math.abs(a) > Lake.GAP then
				local du, dv = e * math.cos(a), math.sin(a)
				local w = WALL_OUT * math.pi / n + 0.4
				add(frameAt(O.u + e * O.straight + du * WALL_OUT, O.v + dv * WALL_OUT, du, dv, ICE_Y), "icewall", function()
					return wall(w, k)
				end)
			end
		end
	end
	-- The flags along the inside.
	local inner = O.r - O.half - 2.5
	for e = -1, 1, 2 do
		for k = -3, 3 do
			local u, v = O.u + k * 44, O.v + e * inner
			-- (Not in the start gate's leg or its board's way.)
			if not (e == -1 and math.abs(k) < 1) then
				add(frameAt(u, v, 0, 1, ICE_Y), "iceflag", function()
					return flag(k)
				end)
			end
		end
		for k = -3, 3 do
			if k ~= 0 then
				local a = k / 4 * HALF_PI
				add(frameAt(O.u + e * (O.straight + math.cos(a) * inner), O.v + math.sin(a) * inner, 0, 1, ICE_Y), "iceflag", function()
					return flag(k)
				end)
			end
		end
	end
	for i, g in Races.RINGS do
		local f = frameAt(g.u, g.v, 0, 1, ICE_Y)
		add(f, "iceisland", function()
			return island(i)
		end)
		for q = 0, 3 do
			add(f, "icering", function()
				return edge(i, q)
			end)
		end
	end
	add(frameAt(O.u, O.v - O.r, 1, 0, ICE_Y), "icegrid", grid)
	for _, m in Lake.MASTS do
		local du, dv = m[1] - O.u, m[2] - O.v
		add(frameAt(m[1], m[2], du, dv, ICE_Y), "icemast", mast)
	end
	for _, s in Lake.SIGNPOSTS do
		local u, v = s[1] :: number, s[2] :: number
		local x, z = Snow.toWorld(u, v)
		local arms = {}
		for _, a in s[3] :: any do
			local tx, tz = Snow.toWorld(a[2], a[3])
			table.insert(arms, { a[1], math.atan2(tx - x, tz - z) })
		end
		add({ x = x, y = Snow.sample(x, z).h, z = z, yaw = 0 }, "fingerpost", function()
			return Town.fingerpost(arms)
		end)
	end
	return Kit.dressSpots(out)
end

Lake.MASTS = { { 880, 9509 }, { 1122, 9509 }, { 830, 9850 }, { 1170, 9850 } } :: { { number } }
Lake.SIGNPOSTS = {
	{ 604, 9880, { { "ICE RACES", 700, 9868 }, { "GLASSMERE HUT", 866, 9972 }, { "ALPENGLOW VILLAGE", 520, 9930 } } },
	{ 724, 9850, { { "ICE OVAL", 1000, 9550 }, { "ICE DRIFT", 1000, 9672 }, { "GLACIER RALLY", 1098, 9514 } } },
} :: { { any } }

return Lake
