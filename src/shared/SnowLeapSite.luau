--!strict
-- What's built at Eagle Leap (shared/SnowLeap has the hill): the start's timber gate with the great
-- wooden eagle over it, rails and lamps down the in-run, the planked take-off with its trestles and
-- the eagle's wings either side of the lip, distance lines and boards down the landing hill, the
-- judges' tower, two banks of benches, the week's boards, the car lift, and the signposts
-- at each end of the way up from the Steamvale Road.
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
local Leap = shared("SnowLeap")
local Kit = shared("IslandKit")
local Town = shared("SnowTown")
local Places = shared("SnowPlaces")

local Site = {}

type Piece = { [string]: any }
type Out = { Piece }
type Frame = { x: number, z: number, yaw: number, y: number }

local box, post, span, rod = Kit.box, Kit.post, Kit.span, Kit.rod
local hash = Kit.hash
local spotIn = Places.spotIn

local SNOW, ICICLE = "#f4f7fa", "#cfeaf7"
local TIMBER, TIMBER_DARK, PLANK = "#7a4e2e", "#4d3221", "#a87b4f"
local IRON, STEEL = "#2a3036", "#8f9aa3"
local NAVY, SIGN_TEXT, ROOF = "#1d3d57", "#ffe9b0", "#33566e"
local RED, BLUE, WHITE, GOLD = "#c8322b", "#1f6fd1", "#f7f9fb", "#ffd23f"
local GLASS = "#bfe3f2"

local function ground(x: number, z: number): number
	return Snow.sample(x, z).h
end
-- A frame on the snow s down the hill, o to its side; +z down the hill unless turned.
local function at(s: number, o: number, turn: number?): Frame
	local x, z = Leap.world(s, o)
	return { x = x, z = z, yaw = Leap.YAW + (turn or 0), y = ground(x, z) }
end
Site.at = at

local function icicles(out: Out, x0: number, x1: number, y: number, z: number, step: number, seed: number)
	local n = math.max(1, math.floor((x1 - x0) / step))
	for k = 0, n do
		local h = 0.5 + 1.1 * hash(k + seed, 23)
		box(out, "Icicle", "Wedge", x0 + (x1 - x0) * k / n, y - h / 2, z, 0.3, h, 0.3, ICICLE, "Ice", { lod = "fine", rx = math.pi, t = 0.2 })
	end
end

-- ---- The eagle ----------------------------------------------------------------------------------------

local BROWN, BROWN2, CREAM = "#5b3a24", "#7b5233", "#f3ead8"

-- One wing from its shoulder at (x, y, z), out along e (+1 / -1): arm, three rows of feathers. `lift`
-- is how steeply it's raised; size 1 spans about 15 studs.
local function wing(out: Out, x: number, y: number, z: number, e: number, lift: number, size: number)
	local c, s = math.cos(lift), math.sin(lift)
	local function p(a: number, b: number, d: number): { number }
		-- (a out along the wing, b up across it, d forward)
		return { x + e * (a * c - b * s) * size, y + (a * s + b * c) * size, z + d * size }
	end
	span(out, "WingArm", "Block", p(0, 0, 0), p(8, 0.6, 0), 1.3 * size, 1.5 * size, BROWN, "Wood", { lod = "both" })
	span(out, "WingArm", "Block", p(7.6, 0.6, 0), p(14.4, -0.6, 0), 1 * size, 1.1 * size, BROWN, "Wood", { lod = "both" })
	for k = 0, 9 do
		-- The long flight feathers, fanning out toward the tip.
		local a = 1.2 + k * 1.4
		local fan = 0.1 + k * 0.085
		local long = 5 + 2.6 * math.sin(k / 9 * math.pi * 0.8)
		local f, t = p(a, -0.2, 0.15), p(a + math.sin(fan) * long, -0.2 - math.cos(fan) * long, 0.25)
		span(out, "Feather", "Block", f, t, 0.35 * size, 1.45 * size, if k % 2 == 0 then BROWN else "#6a4530", "Wood", { lod = "both" })
		span(out, "FeatherTip", "Block", t, p(a + math.sin(fan) * (long + 0.8), -0.2 - math.cos(fan) * (long + 0.8), 0.25), 0.33 * size, 1.1 * size, CREAM, "Wood", { lod = "near" })
	end
	for k = 0, 7 do
		local a = 1 + k * 1.6
		local fan = 0.1 + k * 0.08
		span(out, "Covert", "Block", p(a, 0.3, -0.35), p(a + math.sin(fan) * 2.7, 0.3 - math.cos(fan) * 2.7, -0.4), 0.4 * size, 1.6 * size, BROWN2, "Wood", { lod = "near" })
	end
end

-- The eagle itself, its breast toward -z, standing at (0, y, 0).
local function eagle(out: Out, y: number, size: number)
	local s = size
	box(out, "EagleBody", "Ball", 0, y + 4.2 * s, 0, 4 * s, 6.6 * s, 3.8 * s, BROWN, "Wood", { lod = "both" })
	box(out, "EagleBreast", "Ball", 0, y + 4.5 * s, -0.7 * s, 3.2 * s, 5.2 * s, 3 * s, BROWN2, "Wood", { lod = "near" })
	for r = 0, 2 do
		for k = -1, 1 do
			box(out, "BreastFeather", "Wedge", k * 0.85 * s, y + (3.2 + r * 1.1) * s, (-2.05 + math.abs(k) * 0.3) * s, 0.7 * s, 0.9 * s, 0.3 * s, if (r + k) % 2 == 0 then "#8d6240" else BROWN, "Wood", { lod = "fine", rx = math.pi })
		end
	end
	box(out, "EagleNeck", "Ball", 0, y + 7.6 * s, -0.3 * s, 2.8 * s, 2.6 * s, 2.8 * s, CREAM, "Wood", { lod = "both" })
	box(out, "EagleHead", "Ball", 0, y + 8.9 * s, -0.7 * s, 2.3 * s, 2.1 * s, 2.7 * s, CREAM, "Wood", { lod = "both" })
	box(out, "EagleBrow", "Block", 0, y + 9.45 * s, -1.5 * s, 2 * s, 0.3 * s, 1 * s, "#e3d6bd", "Wood", { lod = "near", rx = 0.25 })
	box(out, "EagleBeak", "Block", 0, y + 8.8 * s, -2.4 * s, 0.75 * s, 0.75 * s, 1.3 * s, "#f0a92e", "SmoothPlastic", { lod = "both" })
	box(out, "EagleHook", "Wedge", 0, y + 8.3 * s, -2.85 * s, 0.6 * s, 0.7 * s, 0.6 * s, "#f0a92e", "SmoothPlastic", { lod = "near", rx = math.pi })
	for _, e in { -1, 1 } do
		box(out, "EagleEye", "Ball", e * 0.85 * s, y + 9.1 * s, -1.6 * s, 0.4 * s, 0.4 * s, 0.4 * s, "#15181d", "SmoothPlastic", { lod = "near" })
		box(out, "EagleLeg", "Ball", e * 1 * s, y + 1.5 * s, -0.2 * s, 1.5 * s, 2.6 * s, 1.6 * s, BROWN2, "Wood", { lod = "near" })
		for k = -1, 1 do
			rod(out, "EagleTalon", { e * 1 * s, y + 0.5 * s, -0.5 * s }, { (e + k * 0.45) * s, y + 0.15 * s, -1.8 * s }, 0.32 * s, "#f0a92e", "SmoothPlastic", { lod = "near" })
		end
		wing(out, e * 1.4 * s, y + 5.9 * s, 0.4 * s, e, 0.42, s)
	end
	for k = -2, 2 do
		span(out, "TailFeather", "Block", { k * 0.5 * s, y + 2 * s, 1.4 * s }, { k * 1.2 * s, y - 2.4 * s, 2.6 * s }, 0.35 * s, 1.1 * s, if k % 2 == 0 then CREAM else BROWN, "Wood", { lod = "near" })
	end
end

-- ---- The start ---------------------------------------------------------------------------------------

local GATE_H = 17
local function startGate(feet: { number }): { Piece }
	local out: Out = {}
	local X = 20
	for i, e in { -1, 1 } do
		local g = feet[i]
		box(out, "GateFoot", "Block", e * X, g + 0.7, 0, 5, 3.2, 5, "#8d8f94", "Cobblestone", { lod = "both", solid = true })
		box(out, "GateFootSnow", "Block", e * X, g + 2.4, 0, 4.7, 0.35, 4.7, SNOW, "Snow", { lod = "near" })
		for _, q in { { -1.3, -1.3 }, { 1.3, -1.3 }, { -1.3, 1.3 }, { 1.3, 1.3 } } do
			box(out, "GatePost", "Block", e * X + q[1], (GATE_H + 1.2 + g + 2) / 2, q[2], 0.9, GATE_H - 0.8 - g, 0.9, TIMBER, "Wood", { lod = "both", solid = true })
		end
		for k = 0, 2 do
			for _, f in { -1.3, 1.3 } do
				span(out, "GateLace", "Block", { e * X - 1.3, 3.6 + k * 4.4, f }, { e * X + 1.3, 7.6 + k * 4.4, f }, 0.35, 0.35, TIMBER_DARK, "Wood", { lod = "near" })
			end
			box(out, "GateBand", "Block", e * X, 3.4 + k * 4.4, 0, 3.8, 0.5, 3.8, TIMBER_DARK, "Wood", { lod = "near" })
		end
		span(out, "GateKnee", "Block", { e * (X - 1.4), GATE_H - 6, 0 }, { e * (X - 7), GATE_H - 0.4, 0 }, 0.9, 0.9, TIMBER_DARK, "Wood", { lod = "near" })
		-- Banners down the towers, a lantern on each.
		box(out, "GateBanner", "Block", e * X, 9.6, -1.95, 2.6, 8, 0.16, BLUE, "Fabric", { lod = "near" })
		box(out, "GateBannerBar", "Block", e * X, 11.6, -2.05, 2.6, 0.7, 0.1, GOLD, "Fabric", { lod = "near" })
		box(out, "GateBannerBar", "Block", e * X, 7.6, -2.05, 2.6, 0.7, 0.1, GOLD, "Fabric", { lod = "near" })
		box(out, "GateLantern", "Block", e * (X - 2.6), 9, -1.2, 1, 1.4, 1, "#ffe3a3", "SmoothPlastic", { lod = "near", lamp = "#ffd58a" })
		box(out, "GateLanternCap", "Block", e * (X - 2.6), 9.85, -1.2, 1.3, 0.3, 1.3, IRON, "Metal", { lod = "near" })
		box(out, "GateLanternArm", "Block", e * (X - 2.2), 10.1, -1.2, 1.2, 0.2, 0.2, IRON, "Metal", { lod = "fine" })
	end
	-- The bridge between them: a deck with a rail, the name under it, a little snowy roof at each end.
	box(out, "GateBridge", "Block", 0, GATE_H + 1.4, 0, X * 2 + 6, 1.2, 5.4, TIMBER, "WoodPlanks", { lod = "both" })
	box(out, "GateBridgeSnow", "Block", 0, GATE_H + 2.15, 1.4, X * 2 + 5.6, 0.35, 2.4, SNOW, "Snow", { lod = "near" })
	for _, f in { -2.5, 2.5 } do
		box(out, "GateRail", "Block", 0, GATE_H + 4.6, f, X * 2 + 6, 0.35, 0.35, TIMBER_DARK, "Wood", { lod = "near" })
		for k = 0, 11 do
			box(out, "GateRailPost", "Block", -X - 2.6 + k * (X * 2 + 5.2) / 11, GATE_H + 3.2, f, 0.3, 2.6, 0.3, TIMBER_DARK, "Wood", { lod = "fine" })
		end
	end
	box(out, "LeapSign", "Block", 0, GATE_H - 1.6, -2.4, 27, 4.4, 0.7, NAVY, "Wood", { lod = "both", text = "EAGLE LEAP", tc = SIGN_TEXT, font = "LuckiestGuy" })
	box(out, "LeapTip", "Block", 0, GATE_H - 5.1, -2.3, 21, 2.1, 0.5, "#15181d", "Wood", { lod = "near", text = "BOOST OFF THE EDGE!", tc = GOLD, font = "LuckiestGuy" })
	for _, e in { -1, 1 } do
		box(out, "SignHang", "Block", e * 9.6, GATE_H - 3.9, -2.35, 0.24, 0.5, 0.24, IRON, "Metal", { lod = "fine" })
	end
	icicles(out, -X + 3, X - 3, GATE_H + 0.8, 2.5, 1.9, 7)
	-- The eagle over the middle, its wings right across the gate, looking back at the cars.
	box(out, "EagleStand", "Block", 0, GATE_H + 2.7, 0, 6, 1.5, 4.4, "#8d8f94", "Cobblestone", { lod = "both" })
	eagle(out, GATE_H + 3.4, 1.25)
	-- The line across the snow.
	for k = 0, 15 do
		box(out, "LeapLine", "Block", -15 + (k + 0.5) * 30 / 16, 0.08, 0, 30 / 16, 0.16, 1.6, if k % 2 == 0 then RED else WHITE, "SmoothPlastic", { lod = "near" })
	end
	return out
end

-- ---- The in-run ----------------------------------------------------------------------------------------

-- A side rail `len` along the slope, rising (falling) `rise` over it.
local function rail(len: number, rise: number, lamp: boolean, k: number): { Piece }
	local out: Out = {}
	local a, b = { 0, -rise / 2, -len / 2 }, { 0, rise / 2, len / 2 }
	local function up(p: { number }, h: number, x: number?): { number }
		return { x or 0, p[2] + h, p[3] }
	end
	span(out, "RunBoard", "Block", up(a, 1.4), up(b, 1.4), 0.5, 2.2, if k % 2 == 0 then BLUE else WHITE, "Wood", { lod = "both", solid = true })
	span(out, "RunCap", "Block", up(a, 2.65), up(b, 2.65), 0.9, 0.3, TIMBER, "Wood", { lod = "near" })
	span(out, "RunSnow", "Block", up(a, 0.25, 0.5), up(b, 0.25, 0.5), 1.4, 0.8, SNOW, "Snow", { lod = "near" })
	for i = 0, 2 do
		local t = i / 2 - 0.5
		box(out, "RunPost", "Block", 0.45, t * rise + 1.2, t * len * 0.96, 0.6, 3.4, 0.6, TIMBER_DARK, "Wood", { lod = "near" })
	end
	if lamp then
		post(out, "RunLampPost", 1.4, 0, 0, 9, 0.35, IRON, "Metal", { lod = "both" })
		box(out, "RunLampArm", "Block", 0.6, 8.9, 0, 2, 0.22, 0.22, IRON, "Metal", { lod = "near" })
		box(out, "RunLampHood", "Block", -0.3, 8.7, 0, 1.3, 0.35, 1.3, IRON, "Metal", { lod = "near" })
		box(out, "RunLamp", "Block", -0.3, 8.4, 0, 0.9, 0.35, 0.9, "#fff1c9", "SmoothPlastic", { lod = "near" })
		box(out, "RunLampSnow", "Ball", -0.3, 9, 0, 1.3, 0.5, 1.3, SNOW, "Snow", { lod = "fine" })
	end
	return out
end

-- ---- The take-off -----------------------------------------------------------------------------------------

local function takeoff(): { Piece }
	local out: Out = {}
	local y0 = Leap.bed(Leap.LIP)
	local half = Leap.HALF
	-- Its deck: slabs along the curve the cars roll up (shared/SnowLeap.floor), planked, striped.
	local n = 6
	for k = 0, n - 1 do
		local s0, s1 = Leap.LIP - Leap.RAMP + k * Leap.RAMP / n, Leap.LIP - Leap.RAMP + (k + 1) * Leap.RAMP / n
		local a = { 0, Leap.floor(s0 + 0.01) - y0 - 0.4, s0 - Leap.LIP }
		local b = { 0, Leap.floor(s1) - y0 - 0.4, s1 - Leap.LIP + 0.1 }
		span(out, "LeapDeck", "Block", a, b, half * 2, 0.8, if k % 2 == 0 then PLANK else "#9a6e45", "WoodPlanks", { lod = "both", solid = true })
		for _, e in { -1, 1 } do
			-- Blue edges, and arrows of light up the middle.
			span(out, "DeckEdge", "Block", { e * (half - 0.7), a[2] + 0.44, a[3] }, { e * (half - 0.7), b[2] + 0.44, b[3] }, 1.2, 0.14, BLUE, "SmoothPlastic", { lod = "near" })
			local mz, my = (a[3] + b[3]) / 2, (a[2] + b[2]) / 2 + 0.44
			local lean = (b[2] - a[2]) / (b[3] - a[3])
			span(out, "DeckArrow", "Block", { e * 0.1, my + 0.02 + lean * 1.4, mz + 1.4 }, { e * 4.4, my + 0.02 - lean * 1.4, mz - 1.4 }, 1, 0.16, GOLD, "SmoothPlastic", { lod = "near" })
			-- The side: a boarded cheek down to the snow, trestles against it.
			box(out, "DeckCheek", "Block", e * (half + 0.1), (a[2] + b[2]) / 2 / 2 - 0.4, mz, 0.5, math.max((a[2] + b[2]) / 2 + 0.6, 0.6), Leap.RAMP / n, "#8f5d36", "WoodPlanks", { lod = "both", solid = true })
			if k >= 2 then
				span(out, "Trestle", "Block", { e * (half + 0.3), my - 0.8, mz }, { e * (half + 3.2), -1.6, mz }, 0.7, 0.7, TIMBER_DARK, "Wood", { lod = "near" })
			end
		end
	end
	-- The lip: black and yellow, its front boarded with a frill of icicles.
	local top = Leap.RISE
	for k = 0, 9 do
		box(out, "LipStripe", "Block", -half + (k + 0.5) * half / 5, top + 0.02, -0.5, half / 5, 0.24, 1.3, if k % 2 == 0 then "#1b1d21" else GOLD, "SmoothPlastic", { lod = "near", rx = -0.38 })
	end
	box(out, "LipFront", "Block", 0, top / 2 - 1.2, -0.05, half * 2 + 0.9, top + 1.6, 0.5, "#6b4a34", "WoodPlanks", { lod = "both", solid = true })
	box(out, "LipSign", "Block", 0, top / 2 - 0.2, 0.35, 22, 4, 0.4, NAVY, "Wood", { lod = "both", text = "EAGLE LEAP", tc = SIGN_TEXT, font = "LuckiestGuy", ry = math.pi })
	icicles(out, -half + 0.5, half - 0.5, top - 0.6, 0.2, 1.5, 17)
	-- The wings, spread either side of it on stout posts: the whole take-off is the eagle.
	for _, e in { -1, 1 } do
		box(out, "WingPost", "Block", e * (half + 4.4), 4.2, -3, 2, 13, 2, TIMBER, "Wood", { lod = "both", solid = true })
		box(out, "WingFoot", "Block", e * (half + 4.4), -0.4, -3, 4, 3, 4, "#8d8f94", "Cobblestone", { lod = "both", solid = true })
		box(out, "WingFootSnow", "Block", e * (half + 4.4), 1.25, -3, 3.8, 0.35, 3.8, SNOW, "Snow", { lod = "near" })
		wing(out, e * (half + 5), 9.6, -3.2, e, 0.5, 1.2)
		box(out, "WingLantern", "Block", e * (half + 4.4), 11.4, -3, 1.2, 1.5, 1.2, "#ffe3a3", "SmoothPlastic", { lod = "near", lamp = "#ffd58a" })
		box(out, "WingLanternCap", "Block", e * (half + 4.4), 12.3, -3, 1.7, 0.35, 1.7, IRON, "Metal", { lod = "near" })
	end
	return out
end

-- ---- The landing hill ----------------------------------------------------------------------------------------

-- The line across the snow at so many metres, with its boards at the ends.
Site.MARKS = { 40, 60, 80, 100, 120, 140, 160 }
local function mark(m: number, half: number, ys: (number) -> number): { Piece }
	local out: Out = {}
	local c = if m == 120 then RED elseif m == 100 then GOLD else BLUE
	local n = math.floor(half * 2 / 3.4)
	for k = 0, n - 1 do
		local x = -half + (k + 0.5) * half * 2 / n
		box(out, "MetreLine", "Block", x, ys(x) + 0.07, 0, half * 2 / n * 0.8, 0.16, if m >= 100 then 1.4 else 0.9, c, "SmoothPlastic", { lod = "near", rx = 0.28 })
	end
	for _, e in { -1, 1 } do
		local x = e * (half + 3.5)
		local g = ys(x)
		for _, d in { -1.7, 1.7 } do
			post(out, "MarkPost", x + d, g - 0.4, 0.3, 6.4, 0.4, TIMBER_DARK, "Wood", { lod = "near" })
		end
		-- (Faced up the hill, at the cars.)
		box(out, "MarkBoard", "Block", x, g + 5, 0, 6, 3.2, 0.4, c, "Wood", { lod = "both", text = `{m} M`, tc = "#ffffff", font = "LuckiestGuy" })
		box(out, "MarkSnow", "Block", x, g + 6.75, 0.05, 6.1, 0.3, 0.7, SNOW, "Snow", { lod = "near" })
	end
	return out
end

-- ---- The judges' tower -----------------------------------------------------------------------------------------

-- Where a judge sits, in the tower's frame.
Site.STOOL = { x = -0.6, y = 15.65, apart = 6 }
-- On legs beside the landing hill, its glass front (-x) toward it. Three desks, a score card each.
local function judges(feet: { number }): { Piece }
	local out: Out = {}
	local hx, hz, y0 = 5, 10, 13
	for i, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local g = feet[i]
		box(out, "JudgeLeg", "Block", q[1] * (hx - 0.7), (y0 + g) / 2, q[2] * (hz - 0.7), 1.3, y0 - g, 1.3, TIMBER, "Wood", { lod = "both", solid = true })
		box(out, "JudgeFoot", "Block", q[1] * (hx - 0.7), g + 0.4, q[2] * (hz - 0.7), 2.8, 1.8, 2.8, "#8d8f94", "Cobblestone", { lod = "near", solid = true })
	end
	for _, e in { -1, 1 } do
		span(out, "JudgeBrace", "Block", { e * (hx - 0.7), 1, -hz + 0.7 }, { e * (hx - 0.7), y0 - 0.6, hz - 0.7 }, 0.45, 0.6, TIMBER_DARK, "Wood", { lod = "near" })
		span(out, "JudgeBrace", "Block", { e * (hx - 0.7), 1, hz - 0.7 }, { e * (hx - 0.7), y0 - 0.6, -hz + 0.7 }, 0.45, 0.6, TIMBER_DARK, "Wood", { lod = "near" })
	end
	box(out, "JudgeFloor", "Block", 0, y0 + 0.3, 0, hx * 2 + 1.6, 0.8, hz * 2 + 1.6, TIMBER_DARK, "Wood", { lod = "both", solid = true })
	box(out, "JudgeBack", "Block", hx - 0.3, y0 + 5, 0, 0.6, 8.8, hz * 2, "#8f5d36", "WoodPlanks", { lod = "both", shadow = true })
	for _, e in { -1, 1 } do
		box(out, "JudgeEnd", "Block", 0, y0 + 5, e * (hz - 0.3), hx * 2 - 1.2, 8.8, 0.6, "#8f5d36", "WoodPlanks", { lod = "both", shadow = true })
		box(out, "JudgePost", "Block", -hx + 0.3, y0 + 5, e * (hz - 0.33), 0.8, 8.8, 0.8, TIMBER, "Wood", { lod = "near" })
	end
	box(out, "JudgeFront", "Block", -hx + 0.3, y0 + 1.9, 0, 0.5, 2.6, hz * 2 - 1.6, BLUE, "Wood", { lod = "both" })
	box(out, "JudgeWords", "Block", -hx - 0.02, y0 + 1.9, 0, 12, 2.1, 0.2, BLUE, "Wood", { lod = "near", text = "JUDGES", tc = "#ffffff", font = "LuckiestGuy", ry = math.pi / 2 })
	box(out, "JudgeGlass", "Block", -hx + 0.3, y0 + 6.2, 0, 0.14, 6, hz * 2 - 1.6, GLASS, "Glass", { lod = "near", t = 0.84 })
	for _, z in { -3.2, 3.2 } do
		box(out, "JudgeMullion", "Block", -hx + 0.3, y0 + 6.2, z, 0.35, 6, 0.35, TIMBER_DARK, "Wood", { lod = "near" })
	end
	-- Inside: a long desk, three chairs, a big score card at each place, binoculars, a lamp.
	box(out, "JudgeDesk", "Block", -hx + 2.2, y0 + 3.3, 0, 2.2, 0.3, hz * 2 - 2.4, "#c69a63", "Wood", { lod = "near" })
	local cards = { { "9.5", RED }, { "10", GOLD }, { "9.0", "#3fae5a" } }
	for i = 1, 3 do
		local z = (i - 2) * 6
		box(out, "DeskLeg", "Block", -hx + 2.4, y0 + 1.95, z + 2.6, 1.6, 2.5, 0.3, TIMBER, "Wood", { lod = "fine" })
		box(out, "ScoreCard", "Block", -hx + 1.55, y0 + 4.7, z, 3, 2.3, 0.16, cards[i][2], "SmoothPlastic", { lod = "near", text = cards[i][1], tc = "#ffffff", font = "LuckiestGuy", ry = math.pi / 2 })
		post(out, "JudgeStool", -hx + 4.4, y0 + 0.7, z, 1.6, 0.3, IRON, "Metal", { lod = "near" })
		post(out, "JudgeSeat", -hx + 4.4, y0 + 2.3, z, 0.35, 1.8, "#8f211c", "Fabric", { lod = "near" })
		post(out, "JudgeMug", -hx + 2.6, y0 + 3.45, z - 1.9, 0.6, 0.5, cards[i][2], "SmoothPlastic", { lod = "fine" })
	end
	post(out, "BinoStand", -hx + 2.4, y0 + 3.45, 3, 0.9, 0.2, IRON, "Metal", { lod = "near" })
	for _, d in { -0.3, 0.3 } do
		rod(out, "Binoculars", { -hx + 2.9, y0 + 4.5, 3 + d }, { -hx + 1.7, y0 + 4.4, 3 + d }, 0.45, "#1f2a24", "Metal", { lod = "near" })
	end
	box(out, "JudgeLamp", "Ball", 0, y0 + 8.4, 0, 1.2, 0.8, 1.2, "#fff1c9", "SmoothPlastic", { lod = "near", lamp = "#ffdf9f" })
	post(out, "JudgeLampCord", 0, y0 + 8.7, 0, 0.8, 0.1, IRON, "Metal", { lod = "fine" })
	-- The door at the back, at the head of the ladder.
	box(out, "JudgeDoor", "Block", hx + 0.05, y0 + 4, 0, 0.2, 6.6, 3.4, BLUE, "WoodPlanks", { lod = "near" })
	box(out, "JudgeDoorTop", "Block", hx + 0.1, y0 + 7.5, 0, 0.35, 0.5, 4.2, TIMBER_DARK, "Wood", { lod = "near" })
	for _, d in { -1.9, 1.9 } do
		box(out, "JudgeDoorSide", "Block", hx + 0.1, y0 + 4, d, 0.35, 6.6, 0.4, TIMBER_DARK, "Wood", { lod = "near" })
	end
	box(out, "JudgeKnob", "Ball", hx + 0.3, y0 + 3.8, 1.2, 0.35, 0.35, 0.35, GOLD, "Metal", { lod = "fine" })
	-- The roof, a flag, the ladder up its back.
	for _, f in { -1, 1 } do
		box(out, "JudgeRoof", "Block", f * 3.4, y0 + 10.9, 0, 7.8, 0.5, hz * 2 + 3, ROOF, "Metal", { lod = "both", rz = f * -0.42 })
		box(out, "JudgeRoofSnow", "Block", f * 3.35, y0 + 11.5, 0, 7.5, 0.8, hz * 2 + 2.6, SNOW, "Snow", { lod = "both", rz = f * -0.42 })
		box(out, "JudgeGable", "Wedge", f * 2.4, y0 + 10.4, -hz + 0.3, 0.5, 2.2, 4.8, "#8f5d36", "WoodPlanks", { lod = "near", ry = f * -math.pi / 2 })
		box(out, "JudgeGable", "Wedge", f * 2.4, y0 + 10.4, hz - 0.3, 0.5, 2.2, 4.8, "#8f5d36", "WoodPlanks", { lod = "near", ry = f * -math.pi / 2 })
	end
	post(out, "JudgePole", 0, y0 + 12.4, hz - 2, 8, 0.3, STEEL, "Metal", { lod = "near" })
	for k = 0, 3 do
		box(out, "JudgeFlag", "Block", 0.2 * math.sin(k * 1.4), y0 + 18.8, hz - 1.4 + k * 1.2, 0.14, 2.4, 1.25, if k % 2 == 0 then BLUE else GOLD, "Fabric", { lod = "near" })
	end
	for _, d in { -0.8, 0.8 } do
		span(out, "JudgeLadder", "Block", { hx + 2.6, -0.4, d }, { hx + 0.6, y0 + 1, d }, 0.25, 0.4, TIMBER, "Wood", { lod = "near" })
	end
	for k = 0, 8 do
		local t = (k + 0.6) / 9.4
		box(out, "JudgeRung", "Block", hx + 2.6 - 2 * t, -0.4 + (y0 + 1.4) * t, 0, 0.24, 0.24, 1.7, PLANK, "Wood", { lod = "fine" })
	end
	return out
end

-- ---- Benches, boards, the lift ------------------------------------------------------------------------------------

-- A bank of four benches on the slope beside the hill, looking at it (-z). Its lowest deck stands clear
-- of the snow at every row's uphill end.
Site.BENCH = { rows = 4, half = 6.5, rise = 1.7, depth = 3.2 }
function Site.bench(k: number): (Frame, number)
	local q = Site.BANKS[k]
	local f = at(q.s, q.o, -math.pi / 2)
	local B = Site.BENCH
	local floor = -math.huge
	for i = 0, B.rows - 1 do
		for _, x in { -B.half, B.half } do
			for _, z in { i * B.depth, (i + 1) * B.depth } do
				local wx, wz = Places.toWorld(f, x, z)
				floor = math.max(floor, ground(wx, wz) - f.y - i * B.rise)
			end
		end
	end
	return f, floor + 0.5
end
local function benches(ys: (number, number) -> number, seed: number, floor: number): { Piece }
	local out: Out = {}
	local B = Site.BENCH
	local pads = { BLUE, WHITE, GOLD }
	for i = 0, B.rows - 1 do
		local y, z = floor + i * B.rise, 1.6 + i * B.depth
		local low = math.min(ys(-B.half, z), ys(B.half, z), 0) - 1
		box(out, "BenchRow", "Block", 0, (y + low) / 2, z, B.half * 2, y - low, B.depth, "#5b4433", "WoodPlanks", { lod = "both", solid = true })
		box(out, "BenchDeck", "Block", 0, y + 0.06, z, B.half * 2 - 0.1, 0.16, B.depth - 0.15, PLANK, "WoodPlanks", { lod = "near" })
		box(out, "BenchPlank", "Block", 0, y + 1.3, z + 0.5, B.half * 2 - 2, 0.3, 1.4, TIMBER, "Wood", { lod = "near" })
		for k = 0, 3 do
			local w = (B.half * 2 - 2) / 4
			box(out, "BenchPad", "Block", -B.half + 1 + (k + 0.5) * w, y + 1.53, z + 0.45, w - 0.15, 0.2, 1.25, pads[(k + i + seed) % 3 + 1], "Fabric", { lod = "both" })
		end
		for _, x in { -B.half + 1.6, B.half - 1.6 } do
			box(out, "BenchLeg", "Block", x, y + 0.62, z + 0.5, 0.35, 1.1, 1, IRON, "Metal", { lod = "fine" })
		end
	end
	-- Steps up to the lowest row, from the snow at the downhill end.
	box(out, "BenchStep", "Block", 0, (floor + ys(0, -0.8)) / 2 - 0.5, -0.9, 3.4, math.max(floor - ys(0, -0.8), 0.6), 1.8, "#8d8f94", "Cobblestone", { lod = "near", solid = true })
	local back = 1.6 + (B.rows - 0.5) * B.depth
	local top = floor + (B.rows - 1) * B.rise
	box(out, "BenchBack", "Block", 0, top + 1.9, back + 0.2, B.half * 2, 3.8, 0.4, NAVY, "Wood", { lod = "both", solid = true })
	box(out, "BenchBackSnow", "Block", 0, top + 3.95, back + 0.2, B.half * 2 + 0.2, 0.35, 0.9, SNOW, "Snow", { lod = "near" })
	for _, e in { -1, 1 } do
		for i = 0, B.rows - 1 do
			local y, z = floor + i * B.rise, 1.6 + i * B.depth
			post(out, "BenchRailPost", e * (B.half - 0.15), y, z, 2.8, 0.22, STEEL, "Metal", { lod = "near" })
		end
		rod(out, "BenchRail", { e * (B.half - 0.15), floor + 2.8, 1.6 }, { e * (B.half - 0.15), top + 2.8, 1.6 + (B.rows - 1) * B.depth }, 0.24, STEEL, "Metal", { lod = "near" })
		post(out, "BenchFlagPole", e * (B.half + 0.8), -1, back, top + 12, 0.35, STEEL, "Metal", { lod = "both" })
		for k = 0, 2 do
			box(out, "BenchFlag", "Block", e * (B.half + 1.5 + k * 1.3), top + 9.6, back + 0.2 * math.sin(k * 1.5), 1.35, 2.2, 0.14, if (k + seed) % 2 == 0 then RED else WHITE, "Fabric", { lod = "both" })
		end
	end
	return out
end

-- The week's board (its face toward -z; client/SnowLeap writes on it), timber, a roof of snow.
local function board(lows: { number }): { Piece }
	local out: Out = {}
	local B = Leap.BOARD
	local y = B.up
	for _, e in { -1, 1 } do
		-- (Each foot on its own bit of the slope.)
		local low = if e < 0 then lows[1] else lows[2]
		box(out, "BoardPost", "Block", e * (B.w / 2 + 0.9), (y + B.h / 2 + 3 + low) / 2, 0.9, 1.5, y + B.h / 2 + 3 - low, 1.5, TIMBER, "Wood", { lod = "both", solid = true })
		box(out, "BoardFoot", "Block", e * (B.w / 2 + 0.9), low + 1.2, 0.8, 3.4, 2.4, 3.4, "#8d8f94", "Cobblestone", { lod = "near", solid = true })
		span(out, "BoardStay", "Block", { e * (B.w / 2 + 0.9), y - 2, 1.4 }, { e * (B.w / 2 + 0.9), low + 0.6, 7 }, 0.7, 0.7, TIMBER_DARK, "Wood", { lod = "near" })
	end
	box(out, "LeapBoard", "Block", 0, y, 0.5, B.w + 0.4, B.h + 0.4, 0.9, "#12202f", "SmoothPlastic", { lod = "both", noFrame = true })
	for _, sy in { -1, 1 } do
		box(out, "BoardTrim", "Block", 0, y + sy * (B.h / 2 + 0.5), 0.4, B.w + 1, 0.8, 1.3, TIMBER, "Wood", { lod = "both" })
	end
	box(out, "BoardHead", "Block", 0, y + B.h / 2 + 2.6, 0.1, 25, 3, 0.6, NAVY, "Wood", { lod = "both", text = "LONGEST JUMPS THIS WEEK", tc = SIGN_TEXT, font = "LuckiestGuy", both = true })
	Town.boardBack(out, y, 0.95, B.w - 1.4, B.h, "EAGLE LEAP", NAVY)
	for _, f in { -1, 1 } do
		box(out, "BoardRoof", "Block", 0, y + B.h / 2 + 5, 0.7 + f * 1.4, B.w + 6, 0.4, 3.4, ROOF, "Metal", { lod = "both", rx = f * 0.5 })
		box(out, "BoardRoofSnow", "Block", 0, y + B.h / 2 + 5.5, 0.7 + f * 1.35, B.w + 5.6, 0.7, 3.2, SNOW, "Snow", { lod = "both", rx = f * 0.5 })
	end
	icicles(out, -B.w / 2 - 2, B.w / 2 + 2, y + B.h / 2 + 4, -2.3, 2.1, 71)
	for _, x in { -9, 9 } do
		span(out, "BoardLampArm", "Block", { x, y - B.h / 2 - 0.6, 0 }, { x, y - B.h / 2 - 1.4, -3 }, 0.24, 0.24, IRON, "Metal", { lod = "fine" })
		box(out, "BoardLamp", "Block", x, y - B.h / 2 - 1.4, -3.2, 2, 0.6, 0.8, "#fff1c9", "SmoothPlastic", { lod = "near", rx = 0.6 })
	end
	return out
end

-- The car lift's pad: a planked platform under a timber frame, its cable wheel turning the way up.
local function lift(): { Piece }
	local out: Out = {}
	box(out, "LiftDeck", "Block", 0, 0.1, 0, 20, 0.8, 26, PLANK, "WoodPlanks", { lod = "both", solid = true })
	for _, e in { -1, 1 } do
		box(out, "LiftStripe", "Block", e * 8.6, 0.56, 0, 1, 0.12, 24, GOLD, "SmoothPlastic", { lod = "near" })
		for k = 0, 1 do
			box(out, "LiftArrow", "Block", e * 2.1, 0.56, 3 - k * 7, 5.2, 0.12, 1.2, "#ffffff", "SmoothPlastic", { lod = "near", ry = e * -0.65 })
		end
		box(out, "LiftPost", "Block", e * 11.2, 8, 11, 1.4, 17, 1.4, TIMBER, "Wood", { lod = "both", solid = true })
		box(out, "LiftPostFoot", "Block", e * 11.2, 0.6, 11, 3, 2, 3, "#8d8f94", "Cobblestone", { lod = "near", solid = true })
		span(out, "LiftKnee", "Block", { e * 10.8, 12.4, 11 }, { e * 8, 15.6, 11 }, 0.8, 0.8, TIMBER_DARK, "Wood", { lod = "near" })
	end
	box(out, "LiftBeam", "Block", 0, 16.2, 11, 25, 1.3, 1.5, TIMBER, "Wood", { lod = "both" })
	box(out, "LiftBeamSnow", "Block", 0, 17.05, 11, 25, 0.4, 1.7, SNOW, "Snow", { lod = "near" })
	-- (Read from the pad's downhill side and from the run-out: both ways.)
	box(out, "LiftSign", "Block", 0, 13.2, 10.9, 14, 3, 0.6, BLUE, "Wood", { lod = "both", text = "CAR LIFT", tc = "#ffffff", font = "LuckiestGuy", both = true })
	box(out, "LiftTip", "Block", 0, 10.7, 10.9, 12, 1.7, 0.4, "#15181d", "Wood", { lod = "near", text = "BACK TO THE TOP", tc = SIGN_TEXT, font = "LuckiestGuy", both = true })
	for _, x in { -6, 6 } do
		box(out, "LiftHang", "Block", x, 15.1, 10.9, 0.24, 0.9, 0.24, IRON, "Metal", { lod = "fine" })
	end
	-- The bull wheel on its pedestal behind.
	box(out, "WheelBase", "Block", 0, 1.6, 17, 5, 3.4, 4, "#8d8f94", "Cobblestone", { lod = "both", solid = true })
	post(out, "WheelAxle", 0, 3.2, 17, 2, 1, IRON, "Metal", { lod = "near" })
	post(out, "WheelRim", 0, 4.6, 17, 0.7, 7.4, "#d9a12b", "Metal", { lod = "both" })
	post(out, "WheelHub", 0, 4.5, 17, 1, 2.2, IRON, "Metal", { lod = "near" })
	for k = 0, 3 do
		box(out, "WheelSpoke", "Block", 0, 5.34, 17, 7, 0.16, 0.5, "#8c6512", "Metal", { lod = "fine", ry = k * math.pi / 4 })
	end
	box(out, "LiftLantern", "Block", 8.6, 14.4, 11, 1, 1.4, 1, "#ffe3a3", "SmoothPlastic", { lod = "near", lamp = "#ffd58a" })
	return out
end

-- The board by the Steamvale Road, where the blue flags start: its face toward -z, a small eagle on top.
local function roadside(feet: { number }): { Piece }
	local out: Out = {}
	for i, e in { -1, 1 } do
		local g = feet[i]
		box(out, "RoadsidePost", "Block", e * 7.6, (10.6 + g - 1) / 2, 0.3, 1.1, 11.6 - g, 1.1, TIMBER, "Wood", { lod = "both", solid = true })
		box(out, "RoadsideFoot", "Block", e * 7.6, g + 0.1, 0.3, 2.6, 1.8, 2.6, "#8d8f94", "Cobblestone", { lod = "near", solid = true })
		box(out, "RoadsideCap", "Block", e * 7.6, 10.75, 0.3, 1.5, 0.35, 1.5, SNOW, "Snow", { lod = "near" })
	end
	box(out, "RoadsideBeam", "Block", 0, 9.9, 0.3, 14.1, 0.8, 0.8, TIMBER_DARK, "Wood", { lod = "both" })
	box(out, "RoadsideSign", "Block", 0, 7.4, 0.1, 13.6, 3.6, 0.6, NAVY, "Wood", { lod = "both", text = "EAGLE LEAP", tc = SIGN_TEXT, font = "LuckiestGuy" })
	box(out, "RoadsideTip", "Block", 0, 4.3, 0.1, 13.6, 2, 0.5, BLUE, "Wood", { lod = "near", text = "FOLLOW THE BLUE FLAGS", tc = "#ffffff", font = "LuckiestGuy" })
	icicles(out, -6, 6, 9.6, 0.2, 1.5, 41)
	box(out, "RoadsidePerch", "Block", 0, 10.5, 0.3, 2.2, 0.5, 1.6, TIMBER_DARK, "Wood", { lod = "near" })
	eagle(out, 10.7, 0.42)
	return out
end

-- ---- Where it all goes ----------------------------------------------------------------------------------------------

Site.JUDGES = { s = 372, o = 58 }
Site.BANKS = { { s = 428, o = -56 }, { s = 444, o = -56 }, { s = 460, o = -56 } }

function Site.spots(): { { [string]: any } }
	local out: { { [string]: any } } = {}
	local function add(f: Frame, kind: string, make: () -> { Piece }, city: boolean?)
		table.insert(out, spotIn(f, kind, make, city))
	end
	-- The snow under a place (lx, lz) of a frame, against its own level.
	local function under(f: Frame, lx: number, lz: number): number
		local x, z = Places.toWorld(f, lx, lz)
		return ground(x, z) - f.y
	end
	local g = at(0, 0)
	add(g, "leapgate", function()
		return startGate({ under(g, -20, 0), under(g, 20, 0) })
	end, true)
	-- The rails, a lamp on every third.
	local step = 16
	for k = 0, 10 do
		local s = 20 + (k + 0.5) * step
		for _, e in { -1, 1 } do
			local f = at(s, e * (Leap.HALF + 1.6))
			f.y = Leap.bed(s)
			local rise = Leap.bed(s + step / 2) - Leap.bed(s - step / 2)
			-- (Turned about on the far side, so its posts stand outside.)
			if e < 0 then
				f.yaw += math.pi
			end
			add(f, "leaprail", function()
				return rail(step, rise * e, k % 3 == 1, k)
			end)
		end
	end
	local lip = at(Leap.LIP, 0)
	lip.y = Leap.bed(Leap.LIP)
	add(lip, "leaptakeoff", takeoff, true)
	for _, m in Site.MARKS do
		local s = Leap.LIP + m / Leap.METRES
		local f = at(s, 0)
		add(f, "leapmark", function()
			return mark(m, Leap.half(s) - 1, function(x: number): number
				return under(f, x, 0)
			end)
		end)
	end
	local J = at(Site.JUDGES.s, Site.JUDGES.o)
	add(J, "leapjudges", function()
		return judges({ under(J, -4.3, -9.3), under(J, 4.3, -9.3), under(J, -4.3, 9.3), under(J, 4.3, 9.3) })
	end, true)
	for i = 1, #Site.BANKS do
		-- (+z away from the hill.)
		local f, floor = Site.bench(i)
		add(f, "leapbenches", function()
			return benches(function(x: number, z: number): number
				return under(f, x, z)
			end, i, floor)
		end)
	end
	for i = 1, #Leap.BOARDS do
		local x, y, z, yaw = Leap.board(i, ground)
		local f = { x = x, y = y - Leap.BOARD.up, z = z, yaw = yaw }
		add(f, "leapboard", function()
			return board({ under(f, -16, 1) - 0.6, under(f, 16, 1) - 0.6 })
		end)
	end
	add(at(Leap.LIFT_PAD.s, Leap.LIFT_PAD.o, math.pi), "leaplift", lift, true)
	-- A board where the way up leaves the Steamvale Road (its flags: shared/SnowPlaces), a signpost at
	-- its top.
	local function sign(u: number, v: number, arms: { { any } })
		local x, z = Snow.toWorld(u, v)
		local list = {}
		for _, a in arms do
			local tx, tz = Snow.toWorld(a[2], a[3])
			table.insert(list, { a[1], math.atan2(tx - x, tz - z) })
		end
		add({ x = x, y = ground(x, z), z = z, yaw = 0 }, "fingerpost", function()
			return Town.fingerpost(list)
		end)
	end
	local fu, fv = Snow.frame(Leap.world(Leap.LIFT_PAD.s, Leap.LIFT_PAD.o))
	local way = Snow.TRAILS.leap
	do
		local x, z = Snow.toWorld(-1086, 9798)
		-- (Toward the cars coming from the village.)
		local f = { x = x, y = ground(x, z), z = z, yaw = Snow.yawOf(-1, 0.55) }
		add(f, "leaproadside", function()
			return roadside({ under(f, -7.6, 0.3), under(f, 7.6, 0.3) })
		end)
	end
	sign(-1106, 10170, { { "CAR LIFT", fu, fv }, { "STEAMVALE ROAD", way[4][1], way[4][2] } })
	return Kit.dressSpots(out)
end

return Site
