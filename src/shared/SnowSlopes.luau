--!strict
-- What stands on and by Snowcrest Peaks' ski runs (shared/SnowRuns) and at the lifts' tops
-- (shared/SnowLifts):
--   each run's start: a gate with its name, its best-time board, racks of skis and snowboards;
--   down it: slalom gates, kickers, marker poles in its colour, nets on the outside of the tight
--     bends; at the bottom a finish arch;
--   the Magic Carpet up to Bunny Slope's knoll;
--   Halfway Station: the patrol room, a hot chocolate stand;
--   Mount Halvard's summit: the Summit Cafe, its deck with telescopes, the summit's picture frame;
--   the trodden path from the village to the lifts and the signposts on the way.
--
-- Spots are for client/Farmland, units for client/Interiors. Plain arithmetic, so the tests and
-- preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Snow = shared("Snowcrest")
local Runs = shared("SnowRuns")
local Lifts = shared("SnowLifts")
local Kit = shared("IslandKit")
local Town = shared("SnowTown")
local Places = shared("SnowPlaces")

local Slopes = {}

type Piece = { [string]: any }
type Out = { Piece }
type Spot = { x: number, y: number, z: number, yaw: number, make: (() -> { Piece })?, city: boolean?, wide: boolean?, kind: string }
type Frame = { x: number, z: number, yaw: number, y: number }

local HALF_PI = math.pi / 2
local box, post, span, rod = Kit.box, Kit.post, Kit.span, Kit.rod
local hash = Kit.hash
local frameAt, inside, spotIn = Places.frameAt, Places.inside, Places.spotIn

local SNOW, ICICLE = "#f4f7fa", "#cfeaf7"
local TIMBER, TIMBER_DARK, CREAM = "#7a4e2e", "#4d3221", "#f3ead8"
local IRON, STEEL = "#2a3036", "#8f9aa3"
local SIGN, SIGN_TEXT = "#24452f", "#ffe9b0"
local RED, BLUE = "#d4322c", "#1f6fd1"

local function groundUV(u: number, v: number): number
	local x, z = Snow.toWorld(u, v)
	return Snow.sample(x, z).h
end

-- ---- The buildings you walk into ----------------------------------------------------------------

local PADS = Snow.PADS
local HALF = frameAt(336, 10886, 0, 1, PADS.halfway.y + 0.6)
local TOP = frameAt(704, 11146, 0, 1, PADS.summit.y + 0.6)
Slopes.FRAMES = { halfway = HALF, summit = TOP }
Slopes.BUILDINGS = {
	halfway = { at = HALF, seed = 8, shop = Places.shop("halfway", 44, "halfway", "HALFWAY STATION", "PATROL", 0, { "#ece4d6", "#6b4428", "#f6efe2", "#c8322b", "#3f4a45", "#8f211c", "#ffffff" }) },
	summit = { at = TOP, seed = 9, shop = Places.shop("summit", 42, "summitcafe", "SUMMIT CAFE", "CAFE", 0, { "#dfe8ee", "#5d4430", "#f4f8fa", "#1f5f8b", "#3a464e", "#1d3d57", "#ffe9b0" }, { [-1] = "windows", [1] = "windows" }, "slim") },
}
function Slopes.units(): { { [string]: any } }
	local out = {}
	for i, key in { "halfway", "summit" } do
		local b = Slopes.BUILDINGS[key]
		table.insert(out, { x = b.at.x, y = b.at.y, z = b.at.z, yaw = b.at.yaw, w = b.shop.w - 2, lit = true, kind = b.shop.kind, seed = 97100 + i * 43, name = b.shop.name, city = true })
	end
	return out
end

-- ---- Start gates and finishes --------------------------------------------------------------------

-- A run's frame s studs down it, `off` studs to its side: +z the way it goes.
local function runFrame(key: string, s: number, off: number?): Frame
	local u, v, _, du, dv = Runs.at(key, s)
	local o = off or 0
	u, v = u - dv * o, v + du * o
	return frameAt(u, v, du, dv, groundUV(u, v))
end
Slopes.runFrame = runFrame
Slopes.START = 10 -- the start line, studs down the run
Slopes.FINISH = 34 -- ... and the finish line, this far short of its end

local function startGate(r: any, feet: { number }): { Piece }
	local out: Out = {}
	local half, H = 15, 14
	for i, e in { -1, 1 } do
		local g = feet[i]
		box(out, "GateFoot", "Block", e * half, g + 0.4, 0, 3.4, 2.6, 3.4, "#8d8f94", "Cobblestone", { lod = "both", solid = true })
		box(out, "GateFootSnow", "Block", e * half, g + 1.85, 0, 3.1, 0.35, 3.1, SNOW, "Snow", { lod = "near" })
		box(out, "GatePost", "Block", e * half, (g + H + 5) / 2 + 0.6, 0, 1.7, H + 5 - g - 1.2, 1.7, TIMBER, "Wood", { lod = "both", solid = true })
		box(out, "GateBand", "Block", e * half, 5.5, 0, 1.85, 2.4, 1.85, r.color, "SmoothPlastic", { lod = "near" })
		span(out, "GateKnee", "Block", { e * (half - 0.6), H - 4, 0 }, { e * (half - 4.6), H - 0.4, 0 }, 0.8, 0.8, TIMBER_DARK, "Wood", { lod = "near" })
		-- A lantern on each post's inner face.
		box(out, "GateLantern", "Block", e * (half - 1.4), 8.4, 0, 0.9, 1.3, 0.9, "#ffe3a3", "SmoothPlastic", { lod = "near", lamp = "#ffd58a" })
		box(out, "GateLanternCap", "Block", e * (half - 1.4), 9.2, 0, 1.2, 0.3, 1.2, IRON, "Metal", { lod = "near" })
		box(out, "GateLanternArm", "Block", e * (half - 1.1), 9.45, 0, 1, 0.2, 0.2, IRON, "Metal", { lod = "fine" })
	end
	box(out, "GateBeam", "Block", 0, H, 0, half * 2 + 4, 1.5, 1.5, TIMBER, "Wood", { lod = "both" })
	box(out, "GateBeam", "Block", 0, H + 4.6, 0, half * 2 + 4, 1.1, 1.3, TIMBER, "Wood", { lod = "both" })
	-- The name between the beams, both ways; the kind of run on a tab under it.
	box(out, "GateSign", "Block", 0, H + 2.4, 0, half * 2 - 3, 3.2, 0.7, r.color, "Wood", { lod = "both", text = r.name, tc = "#ffffff", font = "LuckiestGuy", both = true })
	box(out, "GateTab", "Block", 0, H - 1.9, 0, 11, 2, 0.4, "#1d2b36", "Wood", { lod = "near", text = r.level, tc = SIGN_TEXT, font = "LuckiestGuy", both = true })
	-- A little snowy roof along the top, icicles.
	for _, f in { -1, 1 } do
		box(out, "GateRoof", "Block", 0, H + 5.9, f * 1.2, half * 2 + 6, 0.35, 3, "#3f4a45", "WoodPlanks", { lod = "both", rx = f * 0.5 })
		box(out, "GateRoofSnow", "Block", 0, H + 6.35, f * 1.15, half * 2 + 5.6, 0.6, 2.8, SNOW, "Snow", { lod = "both", rx = f * 0.5 })
	end
	box(out, "GateRidge", "Cylinder", 0, H + 6.95, 0, half * 2 + 5.6, 0.9, 0.9, SNOW, "Snow", { lod = "near" })
	for k = 0, 11 do
		local ih = 0.6 + 0.9 * hash(k, #r.name)
		box(out, "Icicle", "Wedge", -half - 1 + k * (half * 2 + 2) / 11, H + 5.2 - ih / 2, -2.45, 0.3, ih, 0.3, ICICLE, "Ice", { lod = "fine", rx = math.pi, t = 0.2 })
	end
	return out
end

-- The start line across the snow, and the two paddle posts you push off from.
local function startLine(half: number, y: (number, number) -> number): { Piece }
	local out: Out = {}
	local n = 12
	for k = 0, n - 1 do
		local x = -half + (k + 0.5) * 2 * half / n
		box(out, "StartLine", "Block", x, y(x, 0) + 0.06, 0, 2 * half / n, 0.16, 1.2, if k % 2 == 0 then "#c8322b" else "#ffffff", "SmoothPlastic", { lod = "near" })
	end
	return out
end

-- The finish: a fat round arch, blown up, in the run's colour with chequered bands.
-- (y: the ground under (x, z) in its frame.)
local function finishArch(r: any, half: number, y: (number, number) -> number): { Piece }
	local out: Out = {}
	local n, H, fat = 14, 13, 2.8
	local W = half + 4
	local prev: { number }? = nil
	for k = 0, n do
		local t = math.pi * k / n
		-- (A squashed half ring: straight-ish legs, a wide top.)
		local c, s = math.cos(t), math.sin(t)
		local q = { -W * (if c < 0 then -1 else 1) * math.abs(c) ^ 0.55, H * s ^ 0.6 - 0.6, 0 }
		-- (Each leg down to the snow where it stands.)
		q[2] += y(q[1], 0) * (1 - s ^ 0.6)
		if prev then
			local band = k % 2 == 0
			rod(out, "FinishTube", prev, q, fat, if band then r.color else "#ffffff", "SmoothPlastic", { lod = "both", solid = k <= 3 or k > n - 3 })
			box(out, "FinishJoint", "Ball", q[1], q[2], 0, fat * 0.985, fat * 0.985, fat * 0.985, r.color, "SmoothPlastic", { lod = "near" })
		end
		prev = q
	end
	box(out, "FinishBanner", "Block", 0, H - 3.4, 0, 21, 3.4, 0.5, "#16191d", "Fabric", { lod = "both", text = "FINISH", tc = "#ffffff", font = "LuckiestGuy", both = true })
	for _, e in { -1, 1 } do
		-- (Straw bales in front of its feet.)
		for k = 0, 1 do
			box(out, "FinishBale", "Block", e * (W + 0.2), y(e * W, -3.4) + 0.7 + k * 1.5, -3.4 + k * 0.3, 4, 1.5, 2, if k == 0 then "#d9b45f" else "#cfa850", "Grass", { lod = "near", solid = true, ry = k * 0.12 })
			box(out, "BaleString", "Block", e * (W + 0.2), y(e * W, -3.4) + 0.7 + k * 1.5, -3.4 + k * 0.3, 0.12, 1.54, 2.04, "#8a4b2a", "Fabric", { lod = "fine", ry = k * 0.12 })
		end
	end
	-- Two rows of squares over the line.
	local cols = 18
	for row = 0, 1 do
		for k = 0, cols - 1 do
			local w = 2 * half / cols
			local x, z = -half + (k + 0.5) * w, -0.8 + row * 1.6
			box(out, "FinishLine", "Block", x, y(x, z) + 0.05, z, w, 0.16, 1.6, if (k + row) % 2 == 0 then "#16191d" else "#ffffff", "SmoothPlastic", { lod = "near" })
		end
	end
	return out
end

-- The best-time board: its dark face (client/SkiRuns writes the names and times on it) in a timber
-- frame under a small snowy roof, the run's name on top. The face to -z.
Slopes.BOARD = { w = 13, h = 9.5, up = 7.4 }
local function timeBoard(r: any): { Piece }
	local out: Out = {}
	local B = Slopes.BOARD
	local y = B.up
	for _, e in { -1, 1 } do
		box(out, "BoardLeg", "Block", e * (B.w / 2 + 0.3), (y + B.h / 2 + 3.2) / 2 - 0.6, 0.3, 0.9, y + B.h / 2 + 4.4, 0.9, TIMBER, "Wood", { lod = "both", solid = true })
		box(out, "BoardFootSnow", "Ball", e * (B.w / 2 + 0.3), -0.4, 0.3, 3, 2.2, 3, SNOW, "Snow", { lod = "near" })
		box(out, "BoardFrame", "Block", 0, y + e * (B.h / 2 + 0.3), 0.2, B.w, 0.6, 0.8, TIMBER_DARK, "Wood", { lod = "near" })
	end
	box(out, "BoardPanel", "Block", 0, y, 0.2, B.w, B.h, 0.4, "#13283d", "SmoothPlastic", { lod = "both", solid = true, noFrame = true })
	box(out, "BoardHead", "Block", 0, y + B.h / 2 + 1.8, 0.2, B.w, 2.3, 0.4, r.color, "Wood", { lod = "both", text = "BEST TIMES", tc = "#ffffff", font = "LuckiestGuy", both = true, noFrame = true })
	Town.boardBack(out, y, 0.4, B.w, B.h, string.upper(r.name), r.color)
	for _, f in { -1, 1 } do
		box(out, "BoardRoof", "Block", 0, y + B.h / 2 + 3.9, 0.3 + f * 1.1, B.w + 3, 0.3, 2.7, "#3f4a45", "WoodPlanks", { lod = "near", rx = f * 0.5 })
		box(out, "BoardRoofSnow", "Block", 0, y + B.h / 2 + 4.3, 0.3 + f * 1.05, B.w + 2.7, 0.5, 2.6, SNOW, "Snow", { lod = "both", rx = f * 0.5 })
	end
	box(out, "BoardRidge", "Cylinder", 0, y + B.h / 2 + 4.85, 0.3, B.w + 2.7, 0.8, 0.8, SNOW, "Snow", { lod = "near" })
	return out
end

-- ---- Skis to borrow ------------------------------------------------------------------------------

-- A timber rack, skis on its left half and snowboards on its right (client/Skiing's two prompts
-- stand over them); FREE SKIS over the top. Front to -z.
Slopes.RACK = { w = 13, ski = -3.3, board = 3.3 }
local GEAR = { "#e53935", "#1e88e5", "#fdd835", "#43a047", "#8e24aa", "#ff7043", "#00acc1" }
local function rack(seed: number): { Piece }
	local out: Out = {}
	local W = Slopes.RACK.w
	for _, e in { -1, 0, 1 } do
		box(out, "RackPost", "Block", e * W / 2, 3.6, 0.4, 0.6, 8.4, 0.6, TIMBER, "Wood", { lod = "both", solid = true })
		if e ~= 0 then
			span(out, "RackBrace", "Block", { e * W / 2, 0.1, 2.6 }, { e * W / 2, 4.2, 0.6 }, 0.45, 0.45, TIMBER_DARK, "Wood", { lod = "near" })
		end
	end
	for _, y in { 1.1, 5.2 } do
		box(out, "RackRail", "Block", 0, y, 0.2, W, 0.4, 0.5, TIMBER_DARK, "Wood", { lod = "near" })
	end
	for k = 0, 4 do
		-- (Each pair leaning back on the rail, tips up, bindings on.)
		local x = -W / 2 + 1 + k * 1.15
		local c = GEAR[(seed + k * 3) % #GEAR + 1]
		for _, e in { -0.2, 0.2 } do
			box(out, "RackSki", "Block", x + e, 3.5, -0.25, 0.34, 7, 0.14, c, "SmoothPlastic", { lod = "near", rx = 0.09 })
			box(out, "RackSkiTip", "Block", x + e, 7.1, 0.0, 0.34, 0.7, 0.14, c, "SmoothPlastic", { lod = "fine", rx = -0.35 })
			box(out, "RackSkiBinding", "Block", x + e, 3, -0.42, 0.36, 1, 0.24, IRON, "SmoothPlastic", { lod = "fine", rx = 0.09 })
		end
		box(out, "RackSkiStripe", "Block", x, 5, -0.24, 0.76, 0.5, 0.05, "#ffffff", "SmoothPlastic", { lod = "fine", rx = 0.09 })
	end
	for k = 0, 2 do
		local x = 1.6 + k * 1.75
		local c = GEAR[(seed + k * 2 + 1) % #GEAR + 1]
		box(out, "RackBoard", "Block", x, 3.4, -0.28, 1.4, 4.8, 0.16, c, "SmoothPlastic", { lod = "near", rx = 0.09 })
		for _, e in { -1, 1 } do
			local tip = box(out, "RackBoardTip", "Cylinder", x, 3.4 + e * 2.4, -0.28 + e * 0.216, 0.16, 1.4, 1.4, c, "SmoothPlastic", { lod = "near" })
			tip.ry, tip.rz = HALF_PI, 0
			box(out, "RackBinding", "Block", x, 3.4 + e * 0.9, -0.5 + e * 0.08, 1.1, 0.7, 0.4, IRON, "SmoothPlastic", { lod = "fine", rx = 0.09 })
		end
		box(out, "RackBoardStripe", "Block", x, 3.4, -0.38, 0.3, 4.6, 0.03, "#ffffff", "SmoothPlastic", { lod = "fine", rx = 0.09 })
	end
	box(out, "RackSign", "Block", 0, 8.7, 0.3, W - 1, 1.9, 0.35, SIGN, "Wood", { lod = "near", text = "FREE SKIS AND BOARDS", tc = SIGN_TEXT, font = "LuckiestGuy", both = true })
	box(out, "RackSignSnow", "Block", 0, 9.8, 0.3, W - 0.6, 0.35, 0.8, SNOW, "Snow", { lod = "near" })
	return out
end

-- Where the racks stand: { name, frame }.
local function racks(): { { any } }
	local out: { { any } } = {}
	local chair = frameAt(-1, 10192, Lifts.shape("chair").du, Lifts.shape("chair").dv, Snow.VILLAGE.y + 0.6)
	table.insert(out, { "chair", chair })
	table.insert(out, { "gondola", frameAt(62, 10190, 0, 1, Snow.VILLAGE.y + 0.6) })
	table.insert(out, { "carpet", frameAt(400, 10062, 0.3, 0.95, 0) })
	for _, r in Runs.LIST do
		-- (By the start, on its left, facing whoever comes up to the gate.)
		table.insert(out, { r.key, runFrame(r.key, 2, if r.key == "bunny" then 24 elseif r.key == "devil" then 23 else -25) })
	end
	for _, o in out do
		local f = o[2] :: Frame
		local u, v = Snow.frame(f.x, f.z)
		f.y = groundUV(u, v)
	end
	return out
end
Slopes.racks = racks()

-- ---- Down the runs ----------------------------------------------------------------------------------

-- A slalom gate: two bendy poles each side with a flag stretched between each pair. feet: the
-- ground under each side.
local function gate(c: string, num: number, feet: { number }): { Piece }
	local out: Out = {}
	local G = Runs.GATE_HALF
	for i, e in { -1, 1 } do
		local g = feet[i]
		for k = 0, 1 do
			post(out, "GatePole", e * (G + k * 3), g - 1, 0, 7.4, 0.34, c, "SmoothPlastic", { lod = "both" })
			box(out, "GatePoleFoot", "Ball", e * (G + k * 3), g + 0.05, 0, 1.1, 0.5, 1.1, SNOW, "Snow", { lod = "fine" })
			box(out, "GatePoleCap", "Ball", e * (G + k * 3), g + 6.45, 0, 0.42, 0.42, 0.42, "#ffffff", "SmoothPlastic", { lod = "fine" })
		end
		box(out, "GateFlag", "Block", e * (G + 1.5), g + 4.4, 0, 2.7, 2.4, 0.12, c, "Fabric", { lod = "both", text = tostring(num), tc = "#ffffff", font = "LuckiestGuy", both = true })
		box(out, "GateFlagHem", "Block", e * (G + 1.5), g + 3.1, 0, 2.7, 0.22, 0.14, "#ffffff", "Fabric", { lod = "fine" })
	end
	return out
end

-- A kicker: packed snow curving up out of the run, blue lines along its edges and lip. y: the
-- ground's height under (x, z) in its frame.
local function kicker(y: (number, number) -> number): { Piece }
	local out: Out = {}
	local K = Runs.KICK
	local n = 7
	local prev: { number }? = nil
	for k = 0, n do
		local t = k / n
		local z = t * K.len
		local q = { 0, y(0, z) + Runs.kickRise(t), z }
		if prev then
			-- (Its top just at the line: each slab half its thickness under it.)
			local a, b = { 0, prev[2] - 0.75, prev[3] - 0.15 }, { 0, q[2] - 0.75, q[3] + 0.05 }
			span(out, "Kicker", "Block", a, b, K.half * 2, 1.5, "#eaf1f6", "Snow", { lod = "both", solid = true })
			local low = math.min(y(0, z), y(0, z - K.len / n))
			box(out, "KickerFill", "Block", 0, (low - 2 + math.min(prev[2], q[2]) - 0.9) / 2, (prev[3] + z) / 2, K.half * 2 - 0.3, math.max(0.3, math.min(prev[2], q[2]) - 0.9 - low + 2), K.len / n + 0.02, "#dfe8ef", "Snow", { lod = "both", solid = true })
			for _, e in { -1, 1 } do
				span(out, "KickerEdge", "Block", { e * (K.half - 0.5), a[2] + 0.78, a[3] }, { e * (K.half - 0.5), b[2] + 0.78, b[3] }, 0.4, 0.1, BLUE, "SmoothPlastic", { lod = "near" })
			end
		end
		prev = q
	end
	local lip = prev :: { number }
	box(out, "KickerLip", "Block", 0, lip[2] + 0.02, lip[3] - 0.35, K.half * 2 - 0.6, 0.12, 0.6, BLUE, "SmoothPlastic", { lod = "near", rx = -math.atan2(Runs.KICK.h * 1.7, K.len) })
	-- A flag each side of the lip, and two arrows painted up the ramp.
	for _, e in { -1, 1 } do
		local x = e * (K.half + 1)
		post(out, "KickerPole", x, y(x, K.len) - 1, K.len - 0.5, 9.4, 0.26, "#f4f4f0", "SmoothPlastic", { lod = "near" })
		box(out, "KickerFlag", "Block", x + e * 1.15, y(x, K.len) + 7.2, K.len - 0.5, 2.2, 1.5, 0.1, "#ffb300", "Fabric", { lod = "near" })
		for k = 0, 1 do
			local t0 = 0.22 + k * 0.3
			local z = t0 * K.len
			local slope = math.atan2(Runs.kickRise(t0 + 0.05) - Runs.kickRise(t0) + y(0, z + 0.05 * K.len) - y(0, z), 0.05 * K.len)
			box(out, "KickerArrow", "Block", e * 1.25, y(0, z) + Runs.kickRise(t0) + 0.04, z, 3.6, 0.1, 0.8, BLUE, "SmoothPlastic", { lod = "near", ry = e * 0.75, rx = -slope * 0.7 })
		end
	end
	return out
end

-- A marker pole beside a run: a disc in its colour with the run's number down from the top.
local function marker(c: string, num: number): { Piece }
	local out: Out = {}
	post(out, "MarkerPole", 0, -1.2, 0, 8.4, 0.34, "#f1ece0", "Wood", { lod = "both" })
	post(out, "MarkerTop", 0, 7.2, 0, 1, 0.42, "#ff7a1a", "SmoothPlastic", { lod = "near" })
	local disc = box(out, "MarkerDisc", "Cylinder", 0, 5.6, -0.22, 0.14, 2.3, 2.3, c, "SmoothPlastic", { lod = "both" })
	disc.ry = HALF_PI
	box(out, "MarkerNumber", "Block", 0, 5.6, -0.32, 1.4, 1.4, 0.06, c, "SmoothPlastic", { lod = "fine", text = tostring(num), tc = "#ffffff", font = "LuckiestGuy", noFrame = true })
	box(out, "MarkerSnow", "Ball", 0, 0, 0, 1.8, 0.8, 1.8, SNOW, "Snow", { lod = "near" })
	return out
end

-- Orange netting along the outside of a bend: posts and three strips of mesh between two points
-- (frame +x along it), `rise` how much higher its far end stands.
local function net(len: number, rise: number): { Piece }
	local out: Out = {}
	for _, e in { -1, 1 } do
		post(out, "NetPole", e * len / 2, e * rise / 2 - 1, 0, 6.2, 0.36, "#1d2b36", "SmoothPlastic", { lod = "near", solid = true })
		box(out, "NetPoleCap", "Ball", e * len / 2, e * rise / 2 + 5.3, 0, 0.5, 0.5, 0.5, "#ffffff", "SmoothPlastic", { lod = "fine" })
	end
	local ang = math.atan2(rise, len)
	local L = math.sqrt(len * len + rise * rise)
	box(out, "NetMesh", "Block", 0, 2.5, 0, L - 0.5, 4, 0.1, "#ff7a1a", "Fabric", { lod = "both", rz = ang, t = 0.35 })
	for k = -2, 2, 2 do
		-- (Along the mesh's own edges and middle, however it leans.)
		box(out, "NetCord", "Block", -math.sin(ang) * k, 2.5 + math.cos(ang) * k, 0, L - 0.6, 0.2, 0.18, "#d95f0c", "Fabric", { lod = "near", rz = ang })
	end
	return out
end

-- A snow gun on its sledge, its barrel up the slope.
local function snowGun(): { Piece }
	local out: Out = {}
	for _, e in { -1, 1 } do
		box(out, "GunRunner", "Block", e * 1.6, 0.3, 0, 0.5, 0.5, 6.4, IRON, "Metal", { lod = "near" })
		span(out, "GunLeg", "Block", { e * 1.6, 0.5, -1.6 }, { e * 0.5, 4, 0 }, 0.4, 0.4, "#e0a12c", "Metal", { lod = "near" })
		span(out, "GunLeg", "Block", { e * 1.6, 0.5, 1.8 }, { e * 0.5, 4, 0 }, 0.4, 0.4, "#e0a12c", "Metal", { lod = "near" })
	end
	post(out, "GunPost", 0, 3.4, 0, 1.6, 0.9, IRON, "Metal", { lod = "near" })
	local a, b = { 0, 5.2, -2 }, { 0, 7.2, 2.4 }
	rod(out, "GunBarrel", a, b, 3.6, "#e0a12c", "SmoothPlastic", { lod = "both", solid = true })
	rod(out, "GunRing", { 0, 7.05, 2.1 }, { 0, 7.4, 2.85 }, 3.9, "#f4f8fa", "Metal", { lod = "near" })
	rod(out, "GunMouth", { 0, 7.36, 2.75 }, { 0, 7.44, 2.92 }, 3.3, IRON, "Metal", { lod = "near" })
	rod(out, "GunGrille", { 0, 5.1, -2.2 }, { 0, 5.17, -2.05 }, 3.2, IRON, "Metal", { lod = "near" })
	rod(out, "GunHub", { 0, 7.4, 2.85 }, { 0, 7.6, 3.3 }, 1, "#e0a12c", "Metal", { lod = "fine" })
	rod(out, "GunHose", { 1.6, 0.35, -3 }, { 3.6, 0.2, -7 }, 0.5, "#1f5f8b", "Fabric", { lod = "near" })
	box(out, "GunSnow", "Ball", 0, 0, 0, 5.4, 0.8, 7.4, SNOW, "Snow", { lod = "near" })
	return out
end

-- ---- The Magic Carpet ----------------------------------------------------------------------------

-- A long moving belt on a timber trestle, low rails and hoops down it. Frame: its foot, +z up it.
local C = Runs.CARPET
local CARPET_LEN = math.sqrt((C.u1 - C.u0) ^ 2 + (C.v1 - C.v0) ^ 2)
local CARPET_FRAME: Frame = frameAt(C.u0, C.v0, (C.u1 - C.u0) / CARPET_LEN, (C.v1 - C.v0) / CARPET_LEN, groundUV(C.u0, C.v0))
local CARPET_RISE = groundUV(C.u1, C.v1) + 0.3 - CARPET_FRAME.y
Slopes.CARPET = { frame = CARPET_FRAME, len = CARPET_LEN, rise = CARPET_RISE }
-- (It climbs this far, clear of the knoll's shoulder, then runs level to its end.)
local CARPET_BEND = CARPET_LEN - 13
Slopes.CARPET_BEND = CARPET_BEND
-- The belt's top z studs along it (its frame's y).
function Slopes.carpetY(z: number): number
	return 0.5 + (CARPET_RISE + 0.4) * math.clamp(z / CARPET_BEND, 0, 1)
end
local function carpet(): { Piece }
	local out: Out = {}
	local h = C.half
	local y = Slopes.carpetY
	local function line(n: string, x: number, dy: number, w: number, hh: number, c: string, m: string, extra: any)
		span(out, n, "Block", { x, y(0) + dy, 0 }, { x, y(CARPET_BEND) + dy, CARPET_BEND }, w, hh, c, m, table.clone(extra))
		span(out, n, "Block", { x, y(CARPET_LEN) + dy, CARPET_BEND }, { x, y(CARPET_LEN) + dy, CARPET_LEN }, w, hh, c, m, table.clone(extra))
	end
	line("CarpetBed", 0, -0.7, 2 * h + 2.4, 0.8, "#8f9aa3", "Metal", { lod = "both", solid = true })
	line("CarpetBelt", 0, -0.2, 2 * h, 0.4, "#24292e", "SmoothPlastic", { lod = "both", solid = true, carpet = true })
	for _, e in { -1, 1 } do
		line("CarpetKerb", e * (h + 0.55), -0.05, 0.9, 0.7, "#c8322b", "SmoothPlastic", { lod = "both", solid = true })
		line("CarpetRail", e * (h + 1), 2.9, 0.24, 0.24, "#f2c14e", "Metal", { lod = "near" })
	end
	local n = math.floor(CARPET_LEN / 9)
	for k = 0, n do
		local z = 1 + k * (CARPET_LEN - 2) / n
		for _, e in { -1, 1 } do
			post(out, "CarpetPost", e * (h + 1), y(z) - 0.6, z, 3.6, 0.3, "#f2c14e", "Metal", { lod = "near" })
		end
		-- (Its trestle, down into the snow under the belt.)
		if k > 0 and k < n and k % 2 == 1 then
			for _, e in { -1, 1 } do
				box(out, "CarpetLeg", "Block", e * (h + 0.6), y(z) - 6, z, 0.9, 10, 0.9, TIMBER, "Wood", { lod = "both" })
			end
			box(out, "CarpetTie", "Block", 0, y(z) - 1.6, z, 2 * h + 3, 0.7, 0.7, TIMBER_DARK, "Wood", { lod = "near" })
		end
	end
	-- The drums at its ends, the sign over its foot.
	for _, z in { -0.3, CARPET_LEN + 0.3 } do
		box(out, "CarpetDrum", "Cylinder", 0, y(z) - 0.62, z, 2 * h, 1.1, 1.1, STEEL, "Metal", { lod = "near" })
	end
	for _, e in { -1, 1 } do
		box(out, "CarpetSignPost", "Block", e * (h + 4.7), 5.4, -1, 0.8, 12, 0.8, TIMBER, "Wood", { lod = "both", solid = true })
	end
	box(out, "CarpetSign", "Block", 0, 10.2, -1, 2 * h + 8, 2.6, 0.5, "#2e9e4f", "Wood", { lod = "both", text = "MAGIC CARPET", tc = "#ffffff", font = "LuckiestGuy", both = true })
	box(out, "CarpetSignSub", "Block", 0, 7.9, -1, 2 * h + 6, 1.7, 0.4, "#1d2b36", "Wood", { lod = "near", text = "UP TO BUNNY SLOPE", tc = SIGN_TEXT, font = "LuckiestGuy", both = true })
	box(out, "CarpetSignSnow", "Block", 0, 11.7, -1, 2 * h + 8.4, 0.5, 1.1, SNOW, "Snow", { lod = "near" })
	-- (A snow ramp up onto the belt.)
	box(out, "CarpetStep", "Block", 0, -0.12, -2.6, 2 * h + 2, 0.8, 4.6, SNOW, "Snow", { lod = "near", solid = true, rx = -0.1 })
	return out
end

-- ---- Halfway Station and the summit --------------------------------------------------------------

-- The hot chocolate stand: a little sledge-kitchen, striped awning, a copper urn, mugs in a row.
local function cocoaStand(): { Piece }
	local out: Out = {}
	box(out, "StandBase", "Block", 0, 1.9, 0, 11, 3.8, 5, "#8f211c", "WoodPlanks", { lod = "both", solid = true })
	box(out, "StandTop", "Block", 0, 3.95, -0.3, 11.8, 0.35, 6, "#a87b4f", "Wood", { lod = "near" })
	for k = 0, 4 do
		box(out, "StandPanel", "Block", -4.4 + k * 2.2, 1.9, -2.56, 1.8, 2.8, 0.12, CREAM, "Wood", { lod = "near" })
	end
	for _, e in { -1, 1 } do
		for _, z in { -2.2, 2.2 } do
			post(out, "StandPost", e * 5.2, 4, z, 6, 0.4, TIMBER, "Wood", { lod = "near", solid = true })
		end
	end
	for k = 0, 7 do
		box(out, "StandAwning", "Block", -5.6 + k * 1.6, 10.2, -0.6, 1.6, 0.3, 8.4, if k % 2 == 0 then "#c8322b" else "#fbf5ea", "Fabric", { lod = "both", rx = -0.16 })
		box(out, "StandFringe", "Block", -5.6 + k * 1.6, 9.1, -4.72, 1.6, 0.9, 0.12, if k % 2 == 0 then "#c8322b" else "#fbf5ea", "Fabric", { lod = "near" })
	end
	box(out, "StandSnow", "Block", 0, 10.75, 0, 12.6, 0.5, 6.6, SNOW, "Snow", { lod = "both", rx = -0.16 })
	box(out, "StandSign", "Block", 0, 12.4, -2.8, 12, 2.3, 0.35, SIGN, "Wood", { lod = "both", text = "HOT CHOCOLATE", tc = SIGN_TEXT, font = "LuckiestGuy", both = true })
	for _, e in { -1, 1 } do
		box(out, "StandSignPost", "Block", e * 4.6, 11.3, -2.55, 0.35, 2.4, 0.35, TIMBER_DARK, "Wood", { lod = "near" })
	end
	-- On it: the copper urn with its tap, mugs, a jar of marshmallows, a plate of gingerbread.
	post(out, "Urn", -3.4, 4.1, 0.6, 2.4, 1.7, "#b06a3b", "Metal", { lod = "near" })
	post(out, "UrnLid", -3.4, 6.5, 0.6, 0.3, 1.9, "#c98046", "Metal", { lod = "near" })
	box(out, "UrnKnob", "Ball", -3.4, 7, 0.6, 0.45, 0.45, 0.45, IRON, "Metal", { lod = "fine" })
	rod(out, "UrnTap", { -3.4, 4.9, -0.2 }, { -3.4, 4.8, -0.8 }, 0.24, "#e0c060", "Metal", { lod = "fine" })
	for k = 0, 4 do
		local x = -1.6 + k * 0.85
		post(out, "Mug", x, 4.13, -1.6, 0.62, 0.55, if k % 2 == 0 then "#c8322b" else "#fbf5ea", "SmoothPlastic", { lod = "near" })
		post(out, "MugCocoa", x, 4.72, -1.6, 0.06, 0.44, "#5d3a22", "SmoothPlastic", { lod = "fine" })
		box(out, "Marshmallow", "Block", x, 4.82, -1.6, 0.16, 0.12, 0.16, "#ffffff", "SmoothPlastic", { lod = "fine" })
	end
	post(out, "MallowJar", 2.9, 4.13, 0.3, 1.4, 1, "#dff1f8", "Glass", { lod = "near", t = 0.45 })
	post(out, "MallowJarFill", 2.9, 4.2, 0.3, 1, 0.8, "#fff8fb", "SmoothPlastic", { lod = "near" })
	post(out, "MallowLid", 2.9, 5.53, 0.3, 0.2, 1.05, "#c8322b", "Metal", { lod = "near" })
	post(out, "GingerPlate", 4.4, 4.13, -0.9, 0.1, 1.5, "#ffffff", "SmoothPlastic", { lod = "near" })
	for k = 0, 2 do
		box(out, "Gingerbread", "Block", 4.1 + k * 0.32, 4.4, -0.9, 0.12, 0.75, 0.55, "#a9682f", "SmoothPlastic", { lod = "fine", rz = 0.35 })
	end
	Kit.lights(out, { -5.2, 9.2, -4.4 }, { 5.2, 9.2, -4.4 }, 0.5, 3)
	return out
end

-- A picnic table with snow on its ends, two mugs left on it.
local function picnic(seed: number): { Piece }
	local out: Out = {}
	for k = 0, 2 do
		box(out, "TablePlank", "Block", 0, 3, -1 + k, 7, 0.25, 0.94, if k % 2 == 0 then "#a87b4f" else "#9b7047", "WoodPlanks", { lod = "near", solid = true })
	end
	for _, e in { -1, 1 } do
		box(out, "TableBench", "Block", 0, 1.8, e * 2.8, 7, 0.25, 1.2, "#a87b4f", "WoodPlanks", { lod = "near", solid = true })
		box(out, "TableBeam", "Block", e * 2.5, 1.5, 0, 0.4, 0.4, 6.4, TIMBER_DARK, "Wood", { lod = "near" })
		for _, f in { -1, 1 } do
			span(out, "TableLeg", "Block", { e * 2.5, -0.2, f * 2.3 }, { e * 2.5, 2.9, f * 0.7 }, 0.4, 0.4, TIMBER_DARK, "Wood", { lod = "near" })
		end
		box(out, "TableSnow", "Block", e * 2.9, 3.2, 0, 1.1, 0.2, 2.6, SNOW, "Snow", { lod = "fine" })
	end
	for k = 0, 1 do
		local x = -0.8 + k * 1.5 + hash(seed, k) * 0.4
		post(out, "Mug", x, 3.13, 0.5 - k, 0.6, 0.52, if k == 0 then "#c8322b" else "#1f5f8b", "SmoothPlastic", { lod = "fine" })
	end
	return out
end

-- The cafe's deck: planks on a stone foot, a rail with a gap by the gondola's door, two telescopes,
-- tables, heaters, lights overhead.
local DECK = { w = 50, z0 = -26, z1 = -3 }
Slopes.DECK = DECK
Slopes.SCOPES = { { -14, -23.4 }, { 4, -23.4 } }
local function telescope(out: Out, x: number, z: number)
	post(out, "ScopeFoot", x, 0.1, z, 0.35, 2, IRON, "Metal", { lod = "near" })
	post(out, "ScopePost", x, 0.4, z, 3.6, 0.55, "#1f5f8b", "Metal", { lod = "near", solid = true })
	box(out, "ScopeYoke", "Block", x, 4.2, z, 1.1, 0.7, 0.8, IRON, "Metal", { lod = "near" })
	rod(out, "ScopeTube", { x, 4.9, z + 1.1 }, { x, 4.5, z - 1.5 }, 0.9, "#1f5f8b", "Metal", { lod = "near" })
	rod(out, "ScopeFront", { x, 4.52, z - 1.35 }, { x, 4.4, z - 2.1 }, 1.15, "#c9a227", "Metal", { lod = "near" })
	rod(out, "ScopeEye", { x, 4.88, z + 1.05 }, { x, 4.97, z + 1.6 }, 0.55, IRON, "Metal", { lod = "near" })
	box(out, "ScopeStep", "Block", x, 0.5, z + 2.4, 2, 0.6, 1.4, "#8f9aa3", "DiamondPlate", { lod = "near", solid = true })
end
local function summitDeck(): { Piece }
	local out: Out = {}
	local W, D = DECK.w, DECK.z1 - DECK.z0
	local zc = (DECK.z0 + DECK.z1) / 2
	box(out, "DeckFoot", "Block", 0, -2.4, zc, W - 1, 4.2, D - 1, "#8d8f94", "Cobblestone", { lod = "both", solid = true })
	for k = 0, 8 do
		box(out, "Deck", "Block", 0, -0.2, DECK.z0 + (k + 0.5) * D / 9, W, 0.7, D / 9 - 0.06, if k % 2 == 0 then "#9b7047" else "#8a6242", "WoodPlanks", { lod = "both", solid = true })
	end
	local function rail(x0: number, z0: number, x1: number, z1: number)
		local n = math.max(1, math.floor(math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2) / 5 + 0.5))
		for k = 0, n do
			box(out, "RailPost", "Block", x0 + (x1 - x0) * k / n, 1.95, z0 + (z1 - z0) * k / n, 0.5, 3.7, 0.5, TIMBER, "Wood", { lod = "near", solid = true })
		end
		-- (Glass between the posts, so the view's kept.)
		span(out, "RailGlass", "Block", { x0, 1.9, z0 }, { x1, 1.9, z1 }, 0.14, 2.7, "#bfe0ee", "Glass", { lod = "near", t = 0.6, solid = true })
		span(out, "RailTop", "Block", { x0, 3.75, z0 }, { x1, 3.75, z1 }, 0.7, 0.3, "#a87b4f", "Wood", { lod = "near" })
		span(out, "RailSnow", "Block", { x0, 4, z0 }, { x1, 4, z1 }, 0.55, 0.2, SNOW, "Snow", { lod = "fine" })
	end
	-- (Seen from the deck looking out: +x is the gondola's side, open for the way on; -x the run's,
	-- open at its back for the skiers.)
	local e = W / 2 - 0.4
	rail(-e, DECK.z0 + 0.4, e, DECK.z0 + 0.4)
	rail(-e, DECK.z0 + 0.4, -e, DECK.z0 + 10)
	rail(e, DECK.z0 + 0.4, e, DECK.z0 + 9)
	for _, s in Slopes.SCOPES do
		telescope(out, s[1], s[2])
	end
	-- Steps down each side where the rail stops.
	for _, s in { -1, 1 } do
		box(out, "DeckStep", "Block", s * (W / 2 + 0.8), -0.45, DECK.z1 - 6, 1.8, 0.5, 11, "#8a6242", "WoodPlanks", { lod = "near", solid = true })
	end
	-- Heaters: a steel stem, a glowing ring under a round hat.
	for _, x in { -20, 12 } do
		post(out, "HeaterFoot", x, 0.15, -9, 0.6, 2, STEEL, "Metal", { lod = "near" })
		post(out, "HeaterStem", x, 0.5, -9, 6.6, 0.35, STEEL, "Metal", { lod = "near", solid = true })
		post(out, "HeaterRing", x, 7, -9, 0.9, 1.1, "#ff8f3a", "SmoothPlastic", { lod = "near", lamp = "#ff9f50" })
		post(out, "HeaterHat", x, 7.95, -9, 0.25, 3.4, "#c4ccd2", "Metal", { lod = "near" })
		post(out, "HeaterHatTop", x, 8.2, -9, 0.3, 1.6, "#aab4bb", "Metal", { lod = "fine" })
	end
	-- Lights on four poles.
	local P = { { -e, DECK.z0 + 0.4 }, { e, DECK.z0 + 0.4 }, { e, -4.6 }, { -e, -4.6 } }
	for i, p in P do
		post(out, "LightPost", p[1], 0, p[2], 11, 0.5, TIMBER, "Wood", { lod = "both", solid = true })
		if i % 2 == 1 or i == 2 then
			local q = P[i % 4 + 1]
			Kit.lights(out, { p[1], 10.7, p[2] }, { q[1], 10.7, q[2] }, 1.6, i)
		end
	end
	return out
end

-- The summit's picture frame: a great empty frame you stand in, the whole valley behind you.
local function pictureFrame(): { Piece }
	local out: Out = {}
	local W, H = 13, 10
	for _, e in { -1, 1 } do
		box(out, "FrameSide", "Block", e * (W / 2 + 0.6), H / 2 + 0.8, 0, 1.2, H + 2.4, 1.2, "#c9a227", "Wood", { lod = "both", solid = true })
		box(out, "FrameSideInner", "Block", e * (W / 2 + 0.05), H / 2 + 0.8, 0, 0.25, H, 1.4, "#8d6e14", "Wood", { lod = "near" })
		box(out, "FrameFoot", "Block", e * (W / 2 + 0.6), 0, 0, 2.4, 1.6, 3.6, "#8d8f94", "Cobblestone", { lod = "near", solid = true })
		for _, y in { 0.4, H + 1.4 } do
			box(out, "FrameCorner", "Block", e * (W / 2 + 0.6), y, 0, 2, 2, 1.5, "#dfba3e", "Wood", { lod = "near", rz = math.pi / 4 })
		end
	end
	box(out, "FrameBottom", "Block", 0, 0.4, 0, W + 2.4, 1.1, 1.2, "#c9a227", "Wood", { lod = "both", solid = true })
	box(out, "FrameTop", "Block", 0, H + 1.4, 0, W + 2.4, 1.2, 1.2, "#c9a227", "Wood", { lod = "both" })
	box(out, "FrameSign", "Block", 0, H + 3.2, 0, W, 2.2, 0.5, "#1d3d57", "Wood", { lod = "both", text = "MOUNT HALVARD", tc = SIGN_TEXT, font = "LuckiestGuy", both = true })
	box(out, "FrameSnow", "Block", 0, H + 4.5, 0, W + 0.4, 0.4, 0.9, SNOW, "Snow", { lod = "near" })
	return out
end

-- The summit's flag on a cairn of stones.
local function cairn(): { Piece }
	local out: Out = {}
	local y = 0
	for k = 0, 4 do
		local w = 5 - k * 0.85
		box(out, "CairnStone", "Block", (hash(k, 3) - 0.5) * 0.5, y + 0.6, (hash(k, 4) - 0.5) * 0.5, w, 1.3, w * 0.9, if k % 2 == 0 then "#8d8f94" else "#76787d", "Slate", { lod = "both", solid = true, ry = hash(k, 5) * 3 })
		y += 1.2
	end
	box(out, "CairnSnow", "Ball", 0, y + 0.1, 0, 1.8, 0.7, 1.8, SNOW, "Snow", { lod = "near" })
	post(out, "FlagPole", 0, y, 0, 13, 0.35, "#e8edf0", "Metal", { lod = "both" })
	box(out, "FlagBall", "Ball", 0, y + 13.1, 0, 0.7, 0.7, 0.7, "#c9a227", "Metal", { lod = "near" })
	for k = 0, 3 do
		box(out, "FlagCloth", "Block", 0.9 + k * 1.5, y + 11, (k % 2) * 0.16 - 0.08, 1.56, 3.4, 0.12, "#1f5f8b", "Fabric", { lod = "both", ry = if k % 2 == 0 then 0.12 else -0.12 })
		box(out, "FlagStripe", "Block", 0.9 + k * 1.5, y + 11, (k % 2) * 0.16 - 0.08, 1.58, 0.9, 0.16, "#ffffff", "Fabric", { lod = "near", ry = if k % 2 == 0 then 0.12 else -0.12 })
	end
	return out
end

-- ---- All of it -----------------------------------------------------------------------------------

-- A trodden path of packed snow: { u, v } points on the village's pad.
local PATHS = {
	{ { -26, 10101 }, { -26, 10160 }, { -34, 10178 } },
	{ { -26, 10166 }, { 40, 10176 }, { 96, 10186 } },
}
local function pathSpots(out: { Spot })
	for _, pts in PATHS do
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local du, dv = b[1] - a[1], b[2] - a[2]
			local len = math.sqrt(du * du + dv * dv)
			local f = frameAt(a[1], a[2], du / len, dv / len, Snow.VILLAGE.y)
			table.insert(out, spotIn(f, "liftpath", function()
				local pieces: Out = {}
				box(pieces, "PathSnow", "Block", 0, 0.02 + i * 0.006, len / 2, 11, 0.24, len + 5, "#cfd8df", "Snow", { lod = "both" })
				for _, e in { -1, 1 } do
					box(pieces, "PathBank", "Cylinder", e * 5.9, 0.05, len / 2, len + 3, 1.3, 1.3, SNOW, "Snow", { lod = "near", ry = HALF_PI })
				end
				for k = 0, math.floor(len / 3.2) do
					box(pieces, "PathTread", "Block", (hash(k, i) - 0.5) * 6, 0.17 + i * 0.006, k * 3.2, 1.1, 0.06, 0.5, "#bcc8d1", "Snow", { lod = "fine", ry = (hash(k, i + 7) - 0.5) * 0.5 })
				end
				return pieces
			end))
		end
	end
end

function Slopes.boardFrame(key: string): Frame
	-- (Across the start's snow from the rack, turned to whoever stands at the gate.)
	local side = if key == "bunny" then -23 elseif key == "devil" then -37 else 30
	local f = runFrame(key, if key == "devil" then 30 else 8, side)
	-- Its face (-z) looks back at the gate's near side.
	local g = runFrame(key, -2, 0)
	return { x = f.x, z = f.z, y = f.y, yaw = math.atan2(f.x - g.x, f.z - g.z) }
end

function Slopes.spots(): { Spot }
	local out: { Spot } = {}
	local function add(f: Frame, kind: string, make: () -> { Piece }, city: boolean?)
		table.insert(out, spotIn(f, kind, make, city))
	end
	for key, b in Slopes.BUILDINGS do
		add(b.at, key .. "building", function()
			local pieces: Out = {}
			Town.chalet(pieces, b.shop, b.seed)
			return pieces
		end, true)
	end
	add(TOP, "summitdeck", summitDeck, true)
	for k, p in { { -8, -10 }, { 2, -14 } } do
		add(inside(TOP, p[1], p[2], 0.2 * k, 0.15), "picnic", function()
			return picnic(k)
		end)
	end
	add(frameAt(738, 11126, 0.25, -0.97, PADS.summit.y), "pictureframe", pictureFrame)
	add(frameAt(734, 11176, 0, 1, PADS.summit.y), "cairn", cairn)
	add(frameAt(373, 10910, 0, 1, PADS.halfway.y), "cocoastand", cocoaStand)
	for k, p in { { 326, 10872 }, { 350, 10868 } } do
		add(frameAt(p[1], p[2], 0.2 * k, 1, PADS.halfway.y), "picnic", function()
			return picnic(k + 4)
		end)
	end
	add(CARPET_FRAME, "carpet", carpet, true)
	pathSpots(out)
	for i, o in Slopes.racks do
		add(o[2], "skirack", function()
			return rack(i * 2)
		end)
	end
	for n, r in Runs.LIST do
		local line = Runs.line(r.key)
		local function under(f: Frame, x: number, z: number): number
			local wx, wz = Places.toWorld(f, x, z)
			return Snow.sample(wx, wz).h - f.y
		end
		local f = runFrame(r.key, Slopes.START - 5)
		add(f, "startgate", function()
			return startGate(r, { under(f, -15, 0), under(f, 15, 0) })
		end)
		local fl = runFrame(r.key, Slopes.START)
		add(fl, "startline", function()
			return startLine(13, function(x: number, z: number): number
				return under(fl, x, z)
			end)
		end)
		local ff = runFrame(r.key, line.len - Slopes.FINISH)
		add(ff, "finish", function()
			return finishArch(r, r.half - 4, function(x: number, z: number): number
				return under(ff, x, z)
			end)
		end)
		add(Slopes.boardFrame(r.key), "skiboard", function()
			return timeBoard(r)
		end)
		for i, g in Runs.gates(r.key) do
			local gf = frameAt(g.u, g.v, g.du, g.dv, groundUV(g.u, g.v))
			add(gf, "slalomgate", function()
				return gate(if i % 2 == 0 then BLUE else RED, i, { under(gf, -Runs.GATE_HALF - 1.5, 0), under(gf, Runs.GATE_HALF + 1.5, 0) })
			end)
		end
		for _, j in r.jumps or {} do
			local kf = runFrame(r.key, j * line.len)
			add(kf, "kicker", function()
				return kicker(function(x: number, z: number): number
					return under(kf, x, z)
				end)
			end)
		end
		-- The markers down both sides, clear of the start and the finish and of any other run.
		local step = 72
		for k = 1, math.floor((line.len - 60) / step) do
			for _, e in { -1, 1 } do
				local mf = runFrame(r.key, k * step, e * (r.half + 2.5))
				local mu, mv = Snow.frame(mf.x, mf.z)
				local d = Runs.near(mu, mv)
				if d and d > 1.5 then
					add(mf, "marker", function()
						return marker(r.color, n)
					end)
				end
			end
		end
		-- Nets round the outside of the tight bends (not Bunny Slope's: it's gentle).
		if r.key ~= "bunny" then
			local s = 60
			while s < line.len - 80 do
				local _, _, _, au, av = Runs.at(r.key, s - 14)
				local _, _, _, bu, bv = Runs.at(r.key, s + 14)
				local turn = au * bv - av * bu -- (positive: bending toward +off)
				if math.abs(turn) > 0.2 then
					local side = if turn > 0 then -1 else 1
					local a = runFrame(r.key, s - 7, side * (r.half + 6))
					local b = runFrame(r.key, s + 7, side * (r.half + 6))
					local mu, mv = Snow.frame((a.x + b.x) / 2, (a.z + b.z) / 2)
					local d = Runs.near(mu, mv)
					if d and d > 4 then
						local dx, dz = b.x - a.x, b.z - a.z
						local len = math.sqrt(dx * dx + dz * dz)
						add({ x = (a.x + b.x) / 2, z = (a.z + b.z) / 2, y = (a.y + b.y) / 2, yaw = math.atan2(-dz, dx) }, "skinet", function()
							return net(len, b.y - a.y)
						end)
					end
				end
				s += 14
			end
		end
	end
	for _, g in { { "edelweiss", 0.42, 1 }, { "edelweiss", 0.8, -1 }, { "devil", 0.78, 1 }, { "devil", 0.93, -1 } } :: { { any } } do
		local len = Runs.line(g[1]).len
		local half = Runs.BY_KEY[g[1]].half
		add(runFrame(g[1], g[2] * len, g[3] * (half + 9)), "snowgun", snowGun)
	end
	-- The signposts: on the plaza's edge, by the finishes, at Halfway.
	local function signpost(u: number, v: number, arms: { { any } })
		local x, z = Snow.toWorld(u, v)
		local list = {}
		for _, a in arms do
			local tx, tz = Snow.toWorld(a[2], a[3])
			table.insert(list, { a[1], math.atan2(tx - x, tz - z) })
		end
		add({ x = x, y = groundUV(u, v), z = z, yaw = 0 }, "fingerpost", function()
			return Town.fingerpost(list)
		end)
	end
	signpost(-17, 10163, { { "HALFWAY CHAIR", -40, 10215 }, { "HALVARD GONDOLA", 100, 10200 }, { "PLAZA", -26, 10090 } })
	signpost(222, 10150, { { "SKI LIFTS", 100, 10190 }, { "MAGIC CARPET", 420, 10049 }, { "ALPENGLOW VILLAGE", 40, 10080 } })
	signpost(356.3, 10872.6, { { "EDELWEISS GLIDE", 330, 10845 }, { "CHAIR TO VILLAGE", 392, 10868 }, { "HOT CHOCOLATE", 373, 10910 } })
	signpost(676, 11127, { { "DEVIL'S DROP", 748, 11151 }, { "GONDOLA TO VILLAGE", 640, 11150 }, { "SUMMIT CAFE", 700, 11150 } })
	return Kit.dressSpots(out)
end

return Slopes
