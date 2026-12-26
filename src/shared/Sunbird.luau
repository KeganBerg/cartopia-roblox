--!strict
-- The Sunbird: the car ferry between Meridian's Seaport and Mango Key (shared/Harbour moors one at
-- the Seaport's ferry terminal; client/Island draws Port Sol's and sails it in the crossing). A
-- white hull with a teal stripe and a red waterline, SUNBIRD on its bows and stern, an open car deck
-- aft with cars parked on it and a fold-down side ramp, two passenger decks forward (rows of
-- windows, railings, lifeboats on davits), the bridge on top, a teal funnel with a yellow sun, a
-- radar mast and flags.
--
-- Pieces in shared/FarmProps' shape in the ship's own frame: x across (+x starboard), z along it
-- (+z the bow), y up from the waterline. Plain arithmetic, so the tests and preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Kit = shared("IslandKit")

local Sunbird = {}

type Piece = { [string]: any }

local HALF_PI = math.pi / 2

Sunbird.NAME = "SUNBIRD"
Sunbird.LEN = 100 -- stern to bow
Sunbird.BEAM = 22
Sunbird.DECK = 3 -- the car deck's top over the waterline
Sunbird.FREEBOARD = 6.5 -- the hull's top (the bulwarks round the car deck)
Sunbird.RAMP_Z = -22 -- where the side ramp opens (along the ship)
Sunbird.RAMP_W = 9

local WHITE = "#f4f6f7"
local TEAL = "#159a9c"
local RED = "#9b2d20"
local NAVY = "#1d3346"
local GLASS = "#26465c"
local DECKC = "#7d8b91"

-- ramp: "down" (lying out to `drop` below the car deck at its far end, moored), "up" (closed
-- against the side, at sea). cars: how many on the car deck (0..8).
function Sunbird.pieces(ramp: string?, cars: number?, drop: number?): { Piece }
	local out: { Piece } = {}
	local L, Bm = Sunbird.LEN, Sunbird.BEAM
	local D, F = Sunbird.DECK, Sunbird.FREEBOARD
	local function put(n: string, s: string, x: number, y: number, z: number, w: number, h: number, d: number, c: string, m: string?, extra: { [string]: any }?): Piece
		return Kit.box(out, n, s, x, y, z, w, h, d, c, m, extra)
	end
	local bowLen = Bm / 2 -- the pointed bow (a square turned 45 degrees)
	local bodyLen = L - bowLen
	local bz = -L / 2 + bodyLen / 2 -- the body's middle along z
	local low = -3.5
	-- ---- The hull: its body, the pointed bow, the waterline band, the stripe, the bulwark caps.
	-- (The car deck aft sits on the lower hull's top: only the bulwarks rise round it. Forward of
	-- it the hull is whole up to the freeboard.)
	local c0, c1 = -L / 2 + 2, 2 -- the car deck, along z
	put("Hull", "Block", 0, (low + D) / 2, bz, Bm, D - low, bodyLen, WHITE, "SmoothPlastic", { lod = "both", solid = true })
	local fore0, fore1 = c1, -L / 2 + bodyLen
	put("HullFore", "Block", 0, (D + F) / 2, (fore0 + fore1) / 2, Bm, F - D, fore1 - fore0, WHITE, "SmoothPlastic", { lod = "both", solid = true })
	local side = Bm / math.sqrt(2)
	put("Bow", "Block", 0, (low + F) / 2, -L / 2 + bodyLen, side, F - low, side, WHITE, "SmoothPlastic", { lod = "both", ry = math.pi / 4, solid = true })
	put("Waterline", "Block", 0, 0.1, bz, Bm + 0.1, 1, bodyLen + 0.1, RED, "SmoothPlastic", { lod = "both" })
	put("BowWaterline", "Block", 0, 0.1, -L / 2 + bodyLen, side + 0.07, 1, side + 0.07, RED, "SmoothPlastic", { lod = "both", ry = math.pi / 4 })
	for _, sx in { -1, 1 } do
		put("Stripe", "Block", sx * (Bm / 2 + 0.03), F - 2.2, bz, 0.12, 0.9, bodyLen + 0.12, TEAL, "SmoothPlastic", { lod = "both" })
	end
	put("BowStripe", "Block", 0, F - 2.2, -L / 2 + bodyLen, side + 0.09, 0.9, side + 0.09, TEAL, "SmoothPlastic", { lod = "both", ry = math.pi / 4 })
	-- The bow's raised forecastle deck, and its anchors' hawse pipes and a stem flag.
	put("Foredeck", "Block", 0, F + 0.05, -L / 2 + bodyLen - 1, Bm - 1, 0.1, 8, DECKC, "SmoothPlastic", { lod = "near" })
	put("ForedeckTip", "Block", 0, F + 0.05, -L / 2 + bodyLen, side - 0.9, 0.1, side - 0.9, DECKC, "SmoothPlastic", { lod = "near", ry = math.pi / 4 })
	for _, sx in { -1, 1 } do
		put("Hawse", "Cylinder", sx * 3.2, F - 3.6, L / 2 - 6.2, 0.4, 1.2, 1.2, "#2b2f33", "Metal", { lod = "fine", ry = sx * 0.78 + HALF_PI })
		-- The name on each bow.
		put("BowName", "Block", sx * (Bm / 2 + 0.08), F - 0.88, L / 2 - 24, 18, 1.6, 0.1, "#000000", "SmoothPlastic", { lod = "near", t = 1, text = Sunbird.NAME, tc = NAVY, ts = "none", font = "LuckiestGuy", ry = sx * -HALF_PI })
	end
	put("SternName", "Block", 0, F - 3.6, -L / 2 - 0.08, 12, 1.6, 0.1, "#000000", "SmoothPlastic", { lod = "near", t = 1, text = Sunbird.NAME .. "\nMANGO KEY", tc = NAVY, ts = "none", font = "LuckiestGuy", ry = math.pi })
	-- ---- The car deck aft: open to the sky between the bulwarks (the hull's top), its deck, lane
	-- lines, and cars parked in two lanes.
	put("CarDeck", "Block", 0, D, (c0 + c1) / 2, Bm - 2, 0.2, c1 - c0, DECKC, "DiamondPlate", { lod = "near" })
	for _, sx in { -1, 1 } do
		put("Bulwark", "Block", sx * (Bm / 2 - 0.5), (D + F) / 2 + 0.3, (c0 - 2 + c1) / 2, 1, F - D + 0.6, c1 - c0 + 2, WHITE, "SmoothPlastic", { lod = "both", solid = true })
		put("BulwarkCap", "Block", sx * (Bm / 2 - 0.4), F + 0.75, bz, 1.2, 0.3, bodyLen, TEAL, "SmoothPlastic", { lod = "near" })
		put("LaneLine", "Block", sx * 4.2, D + 0.12, (c0 + c1) / 2, 0.3, 0.05, c1 - c0 - 2, "#f2c230", "SmoothPlastic", { lod = "fine" })
	end
	put("SternGate", "Block", 0, D + 2.2, -L / 2 + 0.6, Bm - 2, 4, 0.5, "#cfd6dc", "Metal", { lod = "near" })
	local carCols = { "#e53935", "#1e88e5", "#fdd835", "#43a047", "#f4f1ea", "#8e24aa", "#fb8c00", "#263238" }
	local n = math.clamp(cars or 6, 0, 8)
	for k = 0, n - 1 do
		local lane = if k % 2 == 0 then -1 else 1
		local row = math.floor(k / 2)
		local cx, cz = lane * 4.3 + (if lane > 0 then 0.6 else 0), c0 + 7 + row * 11
		if lane > 0 and math.abs(cz - Sunbird.RAMP_Z) < 7 then
			cz += 4 -- (the ramp's way kept clear)
		end
		local col = carCols[k % #carCols + 1]
		put("CarBody", "Block", cx, D + 1.3, cz, 5.4, 1.8, 9.4, col, "SmoothPlastic", { lod = "near" })
		put("CarCabin", "Block", cx, D + 2.9, cz - 0.6, 4.6, 1.5, 4.8, col, "SmoothPlastic", { lod = "near" })
		put("CarGlass", "Block", cx, D + 2.9, cz - 0.6, 4.7, 1.1, 4.5, "#2a3f4f", "Glass", { lod = "fine" })
		for _, w in { { -2.5, -3 }, { 2.5, -3 }, { -2.5, 3.1 }, { 2.5, 3.1 } } do
			put("CarWheel", "Cylinder", cx + w[1], D + 0.85, cz + w[2], 0.8, 1.7, 1.7, "#1d1f24", "Rubber", { lod = "fine" })
		end
	end
	-- The side ramp (starboard): a ribbed steel ramp on its hinge at the car deck's edge.
	local rz = Sunbird.RAMP_Z
	local RW = Sunbird.RAMP_W
	local open = ramp ~= "up"
	if open then
		local reach = 8
		local fall = drop or 0
		local a = { Bm / 2 - 0.2, D + 0.1, rz }
		local b = { Bm / 2 - 0.2 + math.sqrt(math.max(1, reach * reach - fall * fall)), D + 0.1 - fall, rz }
		Kit.span(out, "Ramp", "Block", a, b, RW, 0.5, "#9aa5ab", "DiamondPlate", { lod = "both" })
		for k = 0, 3 do
			local t = (k + 0.5) / 4
			Kit.span(out, "RampRib", "Block", { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t + 0.3, rz - RW / 2 + 0.3 }, { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t + 0.3, rz + RW / 2 - 0.3 }, 0.25, 0.15, "#7d878d", "Metal", { lod = "fine" })
		end
		-- (The opening in the bulwark it folds out of.)
		put("RampOpening", "Block", Bm / 2 + 0.02, (D + F) / 2, rz, 0.1, F - D, RW, "#3a4247", "Metal", { lod = "near" })
	else
		put("Ramp", "Block", Bm / 2 + 0.3, (D + F) / 2 + 0.6, rz, 0.5, F - D + 1, RW, "#9aa5ab", "DiamondPlate", { lod = "both" })
	end
	-- ---- The superstructure forward: deck A (lounges), deck B (cabins), the bridge on top.
	local s0, s1 = 2, L / 2 - 16 -- along z
	local function storey(pre: string, y0: number, h: number, inset: number, z0: number, z1: number, wins: boolean, lod: string, room: string)
		local w = Bm - inset * 2
		put(pre, "Block", 0, y0 + h / 2, (z0 + z1) / 2, w, h, z1 - z0, WHITE, "SmoothPlastic", { lod = lod, solid = true })
		if wins then
			for _, sx in { -1, 1 } do
				-- Windows of about 9 studs with a pier between, each its own room behind (one long pane
				-- was one long, bare room), a mullion every 3 studs or so.
				local len = z1 - z0 - 3
				local n = math.max(1, math.floor(len / 9 + 0.5))
				local each = len / n
				for i = 0, n - 1 do
					local a = z0 + 1.5 + i * each
					put(pre .. "Windows", "Block", sx * (w / 2 + 0.03), y0 + h * 0.55, a + each / 2, 0.1, h * 0.38, each - 0.8, GLASS, "Glass", { lod = "near", room = room })
					for k = 1, 2 do
						put("Mullion", "Block", sx * (w / 2 + 0.06), y0 + h * 0.55, a + 0.4 + k * (each - 0.8) / 3, 0.1, h * 0.38, 0.25, WHITE, "SmoothPlastic", { lod = "fine" })
					end
				end
			end
			put(pre .. "FrontWindows", "Block", 0, y0 + h * 0.55, z1 + 0.03, w - 6, h * 0.38, 0.1, GLASS, "Glass", { lod = "near", room = room })
			put(pre .. "BackWindows", "Block", 0, y0 + h * 0.55, z0 - 0.03, w - 6, h * 0.38, 0.1, GLASS, "Glass", { lod = "near", room = room })
		end
		-- The deck over it: a lip all round, a railing (posts and two rails).
		put(pre .. "Roof", "Block", 0, y0 + h + 0.1, (z0 + z1) / 2, w + 0.6, 0.3, z1 - z0 + 0.6, "#dfe5e8", "SmoothPlastic", { lod = "near" })
	end
	local A0, AH = F, 6.5
	local B0, BH = A0 + AH + 0.3, 5.5
	local C0, CH = B0 + BH + 0.3, 5
	storey("DeckA", A0, AH, 0.8, s0, s1, true, "both", "lounge")
	storey("DeckB", B0, BH, 3.2, s0 + 6, s1 - 2, true, "both", "cabin")
	-- The bridge: narrower, wide windows all round its front, its wings out to the sides.
	local bz0, bz1 = s1 - 14, s1 - 3
	-- (Far off a plain block; close up you see the wheel and screens through the glass.)
	put("Bridge", "Block", 0, C0 + CH / 2, (bz0 + bz1) / 2, Bm - 9, CH, bz1 - bz0, WHITE, "SmoothPlastic", { lod = "mid" })
	for _, p in Kit.wheelhouse({ z = (bz0 + bz1) / 2, w = Bm - 9, d = bz1 - bz0, y0 = C0, sill = C0 + CH * 0.36, head = C0 + CH * 0.84, top = C0 + CH, c = WHITE, bars = 4 }) do
		p.n = "Bridge" .. p.n
		table.insert(out, p)
	end
	for _, sx in { -1, 1 } do
		put("BridgeWing", "Block", sx * (Bm / 2 - 1.2), C0 + 0.2, bz1 - 2.5, 4.6, 0.4, 4.5, "#dfe5e8", "SmoothPlastic", { lod = "near" })
		put("WingRail", "Block", sx * (Bm / 2 + 0.9), C0 + 1.5, bz1 - 2.5, 0.2, 0.2, 4.5, WHITE, "Metal", { lod = "fine" })
		for _, e in { -2.1, 2.1 } do
			put("WingRailPost", "Block", sx * (Bm / 2 + 0.9), C0 + 0.95, bz1 - 2.5 + e, 0.2, 1.3, 0.2, WHITE, "Metal", { lod = "fine" })
		end
	end
	put("BridgeRoof", "Block", 0, C0 + CH + 0.15, (bz0 + bz1) / 2, Bm - 8, 0.3, bz1 - bz0 + 1.6, TEAL, "SmoothPlastic", { lod = "near" })
	put("BridgeVisor", "Block", 0, C0 + CH - 0.3, bz1 + 0.6, Bm - 9, 0.25, 1.2, TEAL, "SmoothPlastic", { lod = "fine" })
	-- Railings round deck A's roof (the promenade deck) and deck B's.
	local function railing(y: number, x0: number, z0: number, z1: number)
		for _, sx in { -1, 1 } do
			put("Rail", "Block", sx * x0, y + 3, (z0 + z1) / 2, 0.2, 0.2, z1 - z0, WHITE, "Metal", { lod = "near" })
			put("Rail", "Block", sx * x0, y + 1.6, (z0 + z1) / 2, 0.15, 0.15, z1 - z0, WHITE, "Metal", { lod = "fine" })
			local m = math.floor((z1 - z0) / 3)
			for k = 0, m do
				put("RailPost", "Block", sx * x0, y + 1.5, z0 + k * (z1 - z0) / m, 0.18, 3, 0.18, WHITE, "Metal", { lod = "fine" })
			end
		end
		put("Rail", "Block", 0, y + 3, z1, x0 * 2, 0.2, 0.2, WHITE, "Metal", { lod = "near" })
		put("Rail", "Block", 0, y + 3, z0, x0 * 2, 0.2, 0.2, WHITE, "Metal", { lod = "near" })
	end
	railing(A0 + AH + 0.25, Bm / 2 - 1.1, s0 + 0.3, s1 - 0.3)
	railing(F + 0.9, Bm / 2 - 0.4, c0 + 0.4, c1)
	-- Benches on the promenade deck behind deck B, life rings on its railing.
	for _, sx in { -1, 1 } do
		put("DeckBench", "Block", sx * 4, A0 + AH + 1.2, s0 + 3, 4.5, 0.3, 1.4, "#a77b4f", "WoodPlanks", { lod = "fine" })
		put("DeckBenchLegs", "Block", sx * 4, A0 + AH + 0.65, s0 + 3, 3.8, 0.8, 1, "#2b2f33", "Metal", { lod = "fine" })
		-- (Hung on the outside of the promenade railing, clear of the lounge's windows.)
		for k = 0, 2 do
			local z = s0 + 3.5 + k * 13
			for q = 0, 7 do
				local a = (q + 0.5) / 8 * math.pi * 2
				local seg = put("LifeRing", "Block", sx * (Bm / 2 - 0.85), A0 + AH + 2.3 + math.sin(a) * 0.7, z + math.cos(a) * 0.7, 0.26, 0.66, 0.42, if q % 2 == 0 then "#e53935" else "#f4f4f2", "SmoothPlastic", { lod = "fine" })
				seg.rx = -a
			end
		end
	end
	-- Lifeboats on davits each side of deck B: orange hulls with white canopies.
	for _, sx in { -1, 1 } do
		for k = 0, 1 do
			local z = s0 + 10 + k * 13
			-- (Hung clear of deck B's wall and just over the promenade railing.)
			local x = sx * (Bm / 2 - 1.65)
			local y = A0 + AH + 4.3
			put("Lifeboat", "Block", x, y, z, 2.9, 1.6, 8, "#ff7a1a", "SmoothPlastic", { lod = "near" })
			put("LifeboatTop", "Block", x, y + 1.2, z, 2.6, 1, 6.6, "#f4f4f2", "SmoothPlastic", { lod = "near" })
			put("LifeboatBow", "Block", x, y, z + 4, 2.1, 1.6, 2.1, "#ff7a1a", "SmoothPlastic", { lod = "fine", ry = math.pi / 4 })
			for _, e in { -3, 3 } do
				Kit.span(out, "Davit", "Block", { sx * (Bm / 2 - 3.3), A0 + AH + 0.3, z + e }, { x, y + 2.6, z + e }, 0.4, 0.4, "#cfd6dc", "Metal", { lod = "fine" })
			end
		end
	end
	-- The funnel aft of the bridge on deck B's roof: teal, a black top, the yellow sun on each side.
	local fz = s0 + 12
	local fy0 = B0 + BH + 0.3
	put("Funnel", "Block", 0, fy0 + 4.5, fz, 4.6, 9, 7, TEAL, "SmoothPlastic", { lod = "both", rx = -0.12 })
	put("FunnelTop", "Block", 0, fy0 + 9.3, fz - 0.55, 4.7, 1.1, 7.1, "#1d1f22", "SmoothPlastic", { lod = "near", rx = -0.12 })
	for _, sx in { -1, 1 } do
		put("FunnelSun", "Cylinder", sx * 2.36, fy0 + 5.2, fz - 0.3, 0.12, 3.2, 3.2, "#ffc93c", "SmoothPlastic", { lod = "near" })
		for r = 0, 7 do
			local a = r / 8 * math.pi * 2
			put("SunRay", "Block", sx * 2.38, fy0 + 5.2 + math.sin(a) * 2.2, fz - 0.3 + math.cos(a) * 2.2, 0.1, 0.5, 0.9, "#ffc93c", "SmoothPlastic", { lod = "fine", rx = -a })
		end
	end
	local smoke = put("FunnelMouth", "Block", 0, fy0 + 9.9, fz - 0.8, 3.6, 0.2, 5.6, "#1d1f22", "SmoothPlastic", { lod = "near" })
	smoke.smoke = true
	-- The radar mast over the bridge, its radar bar and flags; the stern and bow flag poles.
	local my = C0 + CH + 0.3
	local mz = (bz0 + bz1) / 2 - 1
	Kit.post(out, "Mast", 0, my, mz, 9, 0.6, WHITE, "Metal", { lod = "near" })
	put("MastYard", "Block", 0, my + 6, mz, 7, 0.3, 0.3, WHITE, "Metal", { lod = "near" })
	put("Radar", "Block", 0, my + 9.4, mz, 5, 0.4, 0.8, "#2b2f33", "Metal", { lod = "near" })
	Kit.post(out, "RadarPost", 0, my + 9, mz, 0.4, 0.4, "#2b2f33", "Metal", { lod = "fine" })
	for k, c in { "#e53935", "#fdd835", "#1e88e5" } do
		put("SignalFlag", "Block", -3 + k * 1.5, my + 5, mz + 0.1, 1.2, 0.9, 0.05, c, "Fabric", { lod = "fine" })
	end
	Kit.post(out, "SternPole", 0, F, -L / 2 + 1, 6, 0.25, WHITE, "Metal", { lod = "fine" })
	put("SternFlag", "Block", 0, F + 5.2, -L / 2 + 0.1, 0.08, 1.6, 2.6, TEAL, "Fabric", { lod = "fine" })
	put("SternFlagSun", "Cylinder", 0.05, F + 5.2, -L / 2 + 0.1, 0.06, 0.9, 0.9, "#ffc93c", "SmoothPlastic", { lod = "fine" })
	Kit.post(out, "BowPole", 0, F, L / 2 - 2, 5, 0.25, WHITE, "Metal", { lod = "fine" })
	put("BowFlag", "Block", 0, F + 4.3, L / 2 - 2.9, 0.08, 1.3, 1.8, "#ffc93c", "Fabric", { lod = "fine" })
	-- Navigation lights: red to port, green to starboard on the bridge wings (lit after dark).
	put("PortLight", "Block", -(Bm / 2 + 0.1), C0 + 0.8, bz1 - 2.5, 0.4, 0.5, 0.6, "#ff3b30", "Neon", { lod = "fine", lamp = "#ff3b30" })
	put("StarboardLight", "Block", Bm / 2 + 0.1, C0 + 0.8, bz1 - 2.5, 0.4, 0.5, 0.6, "#34c759", "Neon", { lod = "fine", lamp = "#34c759" })
	return out
end

return Sunbird
