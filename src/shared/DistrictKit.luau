--!strict
-- Each part of town's own street furniture (shared/Metro's districts, Downtown Highvale): its
-- litter bins, its benches and, in Old Town, the Financial District and Highvale, a street clock
-- on a post. Built from pieces in shared/FarmProps' shape so client/Farmland draws them by
-- distance (fine trims only up close), the bodies solid so players and cars stop at them.
--
--   downtown   brushed-steel twin bins (litter and recycling) and timber benches on concrete
--   financial  black granite bins with brass tops, granite benches, a gilded clock
--   old        round cast-iron bins with gold bands, iron-ended park benches, a cast-iron clock
--   market     oak barrels with iron hoops, sturdy plank benches on crossed trestles
--   chinatown  red lacquer bins under a little pagoda cap, red benches with gold caps
--   highvale   Old Town's kit, in Highvale's blue
--   mixed      (none: the game's own bin model and the plain bench)
--
-- Every function: (u, v) the thing's foot on the furniture line, y the sidewalk's top there, turn
-- the way to the street (0: the street is to -v; shared/Metro's toStreet, as StreetKit.lamp).
-- A bench's seat faces the street, its back to the shops. A clock's two faces look to the street
-- and to the shops; client/StreetClocks draws them and turns their hands with the time of day.

local DistrictKit = {}

type Piece = { [string]: any }

local HALF_PI = math.pi / 2

export type Kit = { bin: string, bench: string, clock: string?, paint: string, trim: string }

DistrictKit.KITS = {
	downtown = { bin = "steel", bench = "slab", paint = "#8f9aa3", trim = "#2f3438" },
	financial = { bin = "granite", bench = "stone", clock = "gilded", paint = "#1f2125", trim = "#c9a45c" },
	old = { bin = "iron", bench = "park", clock = "iron", paint = "#1c1f22", trim = "#b8923a" },
	market = { bin = "barrel", bench = "trestle", paint = "#8a5a33", trim = "#2b2b2b" },
	chinatown = { bin = "lacquer", bench = "lacquer", paint = "#9e1b16", trim = "#d4a53a" },
	highvale = { bin = "iron", bench = "park", clock = "iron", paint = "#1e4d7a", trim = "#c9a24a" },
} :: { [string]: Kit }

-- What each thing reaches from its foot: along the kerb either way, back toward the shops, out
-- toward the street (for shared/Metro to keep them clear of each other).
DistrictKit.BIN_REACH = 1.2
DistrictKit.BENCH_HALF = 3.6

local function placer(out: { Piece }, u: number, v: number, turn: number)
	local au, av = math.cos(turn), -math.sin(turn)
	local tu, tv = -math.sin(turn), -math.cos(turn)
	-- a: along the kerb; t: out toward the street.
	return function(p: Piece, a: number, t: number)
		p.u, p.v = u + au * a + tu * t, v + av * a + tv * t
		p.ry = turn + (p.ry or 0)
		-- (Only a thing's body from further off; its trims, feet and lids close up.)
		p.lod = p.lod or "fine"
		table.insert(out, p)
	end
end

local SNOW = "#eef2f5"

-- A litter bin in its part of town's style.
function DistrictKit.bin(out: { Piece }, kit: Kit, u: number, v: number, y: number, turn: number, winter: boolean)
	local put = placer(out, u, v, turn)
	local style, paint, trim = kit.bin, kit.paint, kit.trim
	if style == "steel" then
		-- Two rounded steel pods on one dark plinth: litter (grey band) and recycling (green band).
		put({ n = "BinPlinth", s = "Block", y = y + 0.15, w = 3.4, h = 0.3, d = 1.6, c = trim, m = "Concrete", solid = true }, 0, 0)
		for i, a in { -0.8, 0.8 } do
			put({ n = "BinBody", s = "Block", y = y + 1.75, w = 1.45, h = 2.9, d = 1.35, c = paint, m = "Metal", solid = true, lod = "near" }, a, 0)
			put({ n = "BinLid", s = "Cylinder", y = y + 3.2, w = 1.45, h = 1.35, d = 1.35, c = "#3a4045", m = "Metal" }, a, 0)
			put({ n = "BinSlot", s = "Block", y = y + 2.75, w = 0.9, h = 0.45, d = 0.06, c = "#0e1012", m = "SmoothPlastic" }, a, 0.69)
			put({ n = "BinBand", s = "Block", y = y + 1.9, w = 1.47, h = 0.35, d = 1.37, c = if i == 1 then "#5f6a72" else "#2e9e5b", m = "SmoothPlastic" }, a, 0)
			put({ n = "BinKick", s = "Block", y = y + 0.55, w = 1.47, h = 0.18, d = 1.37, c = "#3a4045", m = "Metal" }, a, 0)
		end
		if winter then
			for _, a in { -0.8, 0.8 } do
				put({ n = "BinSnow", s = "Cylinder", y = y + 3.42, w = 1.3, h = 0.6, d = 1.1, ry = 0, rz = 0, c = SNOW, m = "Snow" }, a, 0)
			end
		end
	elseif style == "granite" then
		-- A square black granite column, a brass top with a domed lid, the slot on the street face.
		put({ n = "BinPlinth", s = "Block", y = y + 0.2, w = 2.1, h = 0.4, d = 2.1, c = "#121316", m = "Granite", solid = true }, 0, 0)
		put({ n = "BinBody", s = "Block", y = y + 1.85, w = 1.8, h = 2.9, d = 1.8, c = paint, m = "Granite", solid = true, lod = "near" }, 0, 0)
		put({ n = "BinCap", s = "Block", y = y + 3.45, w = 2.0, h = 0.3, d = 2.0, c = trim, m = "Metal" }, 0, 0)
		put({ n = "BinLid", s = "Ball", y = y + 3.65, w = 1.5, h = 0.6, d = 1.5, c = trim, m = "Metal" }, 0, 0)
		put({ n = "BinSlot", s = "Block", y = y + 2.9, w = 1.1, h = 0.35, d = 0.06, c = "#0b0b0c", m = "SmoothPlastic" }, 0, 0.92)
		put({ n = "BinTrim", s = "Block", y = y + 2.5, w = 1.84, h = 0.12, d = 1.84, c = trim, m = "Metal" }, 0, 0)
		if winter then
			put({ n = "BinSnow", s = "Ball", y = y + 3.85, w = 1.6, h = 0.5, d = 1.6, c = SNOW, m = "Snow" }, 0, 0)
		end
	elseif style == "iron" then
		-- A round cast-iron bin: a flared foot, two gold bands, a domed lid with a finial, a crest.
		put({ n = "BinFoot", s = "Cylinder", y = y + 0.2, w = 0.4, h = 2.0, d = 2.0, rz = HALF_PI, c = paint, m = "Metal", solid = true }, 0, 0)
		put({ n = "BinBody", s = "Cylinder", y = y + 1.85, w = 2.9, h = 1.7, d = 1.7, rz = HALF_PI, c = paint, m = "Metal", solid = true, lod = "near" }, 0, 0)
		for _, h in { 0.75, 2.85 } do
			put({ n = "BinBand", s = "Cylinder", y = y + h, w = 0.22, h = 1.78, d = 1.78, rz = HALF_PI, c = trim, m = "Metal" }, 0, 0)
		end
		put({ n = "BinRim", s = "Cylinder", y = y + 3.35, w = 0.2, h = 1.95, d = 1.95, rz = HALF_PI, c = paint, m = "Metal" }, 0, 0)
		put({ n = "BinLid", s = "Ball", y = y + 3.5, w = 1.7, h = 0.8, d = 1.7, c = paint, m = "Metal" }, 0, 0)
		put({ n = "BinFinial", s = "Ball", y = y + 4.0, w = 0.35, h = 0.35, d = 0.35, c = trim, m = "Metal" }, 0, 0)
		put({ n = "BinCrest", s = "Block", y = y + 1.85, w = 0.6, h = 0.75, d = 0.08, c = trim, m = "Metal" }, 0, 0.86)
		if winter then
			put({ n = "BinSnow", s = "Ball", y = y + 3.75, w = 1.5, h = 0.45, d = 1.5, c = SNOW, m = "Snow" }, 0, 0)
		end
	elseif style == "barrel" then
		-- An oak barrel, wider at its middle, three iron hoops and a plank lid.
		put({ n = "BinBody", s = "Cylinder", y = y + 0.8, w = 1.6, h = 1.8, d = 1.8, rz = HALF_PI, c = paint, m = "WoodPlanks", solid = true, lod = "near" }, 0, 0)
		put({ n = "BinBody", s = "Cylinder", y = y + 2.0, w = 1.0, h = 2.0, d = 2.0, rz = HALF_PI, c = paint, m = "WoodPlanks", solid = true, lod = "near" }, 0, 0)
		put({ n = "BinBody", s = "Cylinder", y = y + 3.0, w = 1.0, h = 1.8, d = 1.8, rz = HALF_PI, c = paint, m = "WoodPlanks", solid = true, lod = "near" }, 0, 0)
		for _, h in { 0.35, 2.0, 3.3 } do
			put({ n = "BinHoop", s = "Cylinder", y = y + h, w = 0.2, h = (if h == 2.0 then 2.06 else 1.86), d = (if h == 2.0 then 2.06 else 1.86), rz = HALF_PI, c = trim, m = "Metal" }, 0, 0)
		end
		put({ n = "BinLid", s = "Cylinder", y = y + 3.55, w = 0.12, h = 1.6, d = 1.6, rz = HALF_PI, c = "#5d3b20", m = "WoodPlanks" }, 0, 0)
		put({ n = "BinHandle", s = "Block", y = y + 3.7, w = 0.8, h = 0.16, d = 0.2, c = trim, m = "Metal" }, 0, 0)
		if winter then
			put({ n = "BinSnow", s = "Cylinder", y = y + 3.68, w = 0.16, h = 1.5, d = 1.5, rz = HALF_PI, c = SNOW, m = "Snow" }, 0, 0)
		end
	elseif style == "lacquer" then
		-- A red lacquer drum on a stone foot, gold bands, a little two-tier pagoda cap.
		put({ n = "BinFoot", s = "Block", y = y + 0.2, w = 2.0, h = 0.4, d = 2.0, c = "#8e8a82", m = "Concrete", solid = true }, 0, 0)
		put({ n = "BinBody", s = "Cylinder", y = y + 1.85, w = 2.9, h = 1.7, d = 1.7, rz = HALF_PI, c = paint, m = "SmoothPlastic", solid = true, lod = "near" }, 0, 0)
		for _, h in { 0.75, 2.95 } do
			put({ n = "BinBand", s = "Cylinder", y = y + h, w = 0.2, h = 1.76, d = 1.76, rz = HALF_PI, c = trim, m = "Metal" }, 0, 0)
		end
		put({ n = "BinRoof", s = "Block", y = y + 3.45, w = 2.3, h = 0.25, d = 2.3, ry = math.pi / 4, c = "#2a2a2a", m = "Slate" }, 0, 0)
		put({ n = "BinRoof", s = "Block", y = y + 3.75, w = 1.5, h = 0.35, d = 1.5, ry = math.pi / 4, c = "#2a2a2a", m = "Slate" }, 0, 0)
		put({ n = "BinFinial", s = "Ball", y = y + 4.1, w = 0.4, h = 0.4, d = 0.4, c = trim, m = "Metal" }, 0, 0)
		put({ n = "BinCrest", s = "Block", y = y + 1.85, w = 0.7, h = 0.7, d = 0.08, ry = math.pi / 4, c = trim, m = "Metal" }, 0, 0.86)
		if winter then
			put({ n = "BinSnow", s = "Block", y = y + 3.98, w = 1.3, h = 0.16, d = 1.3, ry = math.pi / 4, c = SNOW, m = "Snow" }, 0, 0)
		end
	end
end

-- A bench in its part of town's style: 6.4 long along the kerb, the seat's top 1.75 up.
function DistrictKit.bench(out: { Piece }, kit: Kit, u: number, v: number, y: number, turn: number, winter: boolean)
	local put = placer(out, u, v, turn)
	local style, paint, trim = kit.bench, kit.paint, kit.trim
	local L = 6.4
	if style == "slab" then
		-- Timber slats on two concrete blocks, no back.
		for _, a in { -2.4, 2.4 } do
			put({ n = "BenchBlock", s = "Block", y = y + 0.75, w = 1.1, h = 1.5, d = 1.8, c = "#b9b5ad", m = "Concrete", solid = true }, a, 0)
		end
		put({ n = "BenchSeat", s = "Block", y = y + 1.6, w = L, h = 0.2, d = 1.8, c = "#9a6b45", m = "WoodPlanks", solid = true, lod = "near" }, 0, 0)
		for i = 0, 3 do
			put({ n = "BenchSlat", s = "Block", y = y + 1.73, w = L, h = 0.06, d = 0.36, c = "#b07d52", m = "WoodPlanks" }, 0, -0.66 + i * 0.44)
		end
		put({ n = "BenchStrap", s = "Block", y = y + 1.62, w = 0.15, h = 0.26, d = 1.86, c = trim, m = "Metal" }, 0, 0)
	elseif style == "stone" then
		-- A polished granite bench on two plinths, brass caps at its ends.
		for _, a in { -2.3, 2.3 } do
			put({ n = "BenchBlock", s = "Block", y = y + 0.7, w = 1.2, h = 1.4, d = 1.5, c = "#2a2c30", m = "Granite", solid = true }, a, 0)
		end
		put({ n = "BenchSeat", s = "Block", y = y + 1.6, w = L, h = 0.4, d = 1.9, c = "#3a3d42", m = "Granite", solid = true, lod = "near" }, 0, 0)
		for _, a in { -L / 2 - 0.05, L / 2 + 0.05 } do
			put({ n = "BenchCap", s = "Block", y = y + 1.6, w = 0.1, h = 0.44, d = 1.94, c = trim, m = "Metal" }, a, 0)
		end
	elseif style == "park" then
		-- Wooden slats on cast-iron scroll ends with arm rests, a slatted back.
		for i = 0, 2 do
			put({ n = "BenchSeat", s = "Block", y = y + 1.65, w = L, h = 0.18, d = 0.5, c = "#7a5236", m = "WoodPlanks", solid = i == 1, lod = if i == 1 then "near" else nil }, 0, -0.6 + i * 0.6)
		end
		for i = 0, 2 do
			put({ n = "BenchBack", s = "Block", y = y + 2.3 + i * 0.55, w = L, h = 0.35, d = 0.14, rx = -0.15, c = "#7a5236", m = "WoodPlanks", lod = if i == 1 then "near" else nil }, 0, -1.0 - i * 0.07)
		end
		for _, a in { -L / 2 + 0.3, L / 2 - 0.3 } do
			put({ n = "BenchEnd", s = "Block", y = y + 0.82, w = 0.25, h = 1.64, d = 1.5, c = paint, m = "Metal", solid = true }, a, -0.1)
			put({ n = "BenchEndBack", s = "Block", y = y + 2.55, w = 0.25, h = 1.9, d = 0.22, rx = -0.15, c = paint, m = "Metal" }, a, -1.05)
			put({ n = "BenchArm", s = "Block", y = y + 2.55, w = 0.28, h = 0.2, d = 1.6, c = paint, m = "Metal" }, a, -0.2)
			put({ n = "BenchArmScroll", s = "Ball", y = y + 2.55, w = 0.5, h = 0.5, d = 0.5, c = trim, m = "Metal" }, a, 0.62)
			put({ n = "BenchFoot", s = "Block", y = y + 0.12, w = 0.4, h = 0.24, d = 1.8, c = paint, m = "Metal" }, a, -0.1)
		end
	elseif style == "trestle" then
		-- Two thick planks on crossed trestle legs, sturdy enough for the market's porters.
		put({ n = "BenchSeat", s = "Block", y = y + 1.6, w = L, h = 0.3, d = 1.5, c = "#8a5a33", m = "WoodPlanks", solid = true, lod = "near" }, 0, 0)
		put({ n = "BenchSeam", s = "Block", y = y + 1.76, w = L, h = 0.02, d = 0.08, c = "#4a2f1a", m = "WoodPlanks" }, 0, 0)
		for _, a in { -2.4, 2.4 } do
			for _, sd in { -1, 1 } do
				put({ n = "BenchLeg", s = "Block", y = y + 0.72, w = 0.3, h = 1.7, d = 0.3, rx = sd * 0.5, c = "#6b4426", m = "WoodPlanks", solid = sd == 1 }, a, 0)
			end
			put({ n = "BenchBrace", s = "Block", y = y + 0.4, w = 0.22, h = 0.22, d = 1.4, c = "#6b4426", m = "WoodPlanks" }, a, 0)
		end
		put({ n = "BenchRail", s = "Block", y = y + 0.4, w = 4.8, h = 0.2, d = 0.2, c = "#6b4426", m = "WoodPlanks" }, 0, 0)
	elseif style == "lacquer" then
		-- Red lacquer slats and back on dark legs, gold caps on the ends and a gold rail.
		put({ n = "BenchSeat", s = "Block", y = y + 1.6, w = L, h = 0.3, d = 1.6, c = paint, m = "SmoothPlastic", solid = true, lod = "near" }, 0, 0)
		for i = 0, 1 do
			put({ n = "BenchBack", s = "Block", y = y + 2.35 + i * 0.7, w = L, h = 0.4, d = 0.16, c = paint, m = "SmoothPlastic", lod = nil }, 0, -0.75)
		end
		put({ n = "BenchRail", s = "Block", y = y + 3.4, w = L + 0.3, h = 0.16, d = 0.24, c = trim, m = "Metal" }, 0, -0.75)
		for _, a in { -L / 2 + 0.3, L / 2 - 0.3 } do
			put({ n = "BenchLeg", s = "Block", y = y + 0.73, w = 0.35, h = 1.46, d = 1.4, c = "#2a1a14", m = "Wood", solid = true }, a, 0)
			put({ n = "BenchPost", s = "Block", y = y + 2.5, w = 0.3, h = 2.1, d = 0.3, c = "#2a1a14", m = "Wood" }, a, -0.75)
			put({ n = "BenchCap", s = "Ball", y = y + 3.62, w = 0.4, h = 0.4, d = 0.4, c = trim, m = "Metal" }, a, -0.75)
		end
	end
	if winter then
		put({ n = "BenchSnow", s = "Block", y = y + 1.86, w = L - 0.6, h = 0.12, d = 0.9, c = SNOW, m = "Snow" }, 0, 0.15)
	end
end

-- A street clock: a fluted post on a plinth, a two-faced drum clock on top. The faces are
-- marked clock = true (client/StreetClocks paints them and turns the hands).
DistrictKit.CLOCK_TOP = 13.4
function DistrictKit.clock(out: { Piece }, kit: Kit, u: number, v: number, y: number, turn: number, winter: boolean)
	local put = placer(out, u, v, turn)
	local style = kit.clock
	if not style then
		return
	end
	local paint = if style == "gilded" then "#1f2125" else kit.paint
	local trim = kit.trim
	local metal = "Metal"
	put({ n = "ClockPlinth", s = "Block", y = y + 0.6, w = 2.2, h = 1.2, d = 2.2, c = paint, m = metal, solid = true, lod = "near" }, 0, 0)
	put({ n = "ClockPlinthCap", s = "Block", y = y + 1.3, w = 1.8, h = 0.2, d = 1.8, c = trim, m = "Metal" }, 0, 0)
	put({ n = "ClockPost", s = "Cylinder", y = y + 6.2, w = 9.6, h = 0.8, d = 0.8, rz = HALF_PI, c = paint, m = metal, solid = true, lod = "near" }, 0, 0)
	for _, h in { 2.0, 6.0, 10.6 } do
		put({ n = "ClockRing", s = "Cylinder", y = y + h, w = 0.3, h = 1.1, d = 1.1, rz = HALF_PI, c = trim, m = "Metal" }, 0, 0)
	end
	-- The head: a collar, the drum (its axis out to the street), a bezel and a face on each side.
	local H = y + 12.6
	put({ n = "ClockCollar", s = "Cylinder", y = y + 11.1, w = 0.6, h = 1.3, d = 1.3, rz = HALF_PI, c = paint, m = metal }, 0, 0)
	put({ n = "ClockDrum", s = "Cylinder", y = H, w = 0.9, h = 3.0, d = 3.0, ry = HALF_PI, c = paint, m = metal, lod = "near" }, 0, 0)
	-- The faces: an unseen card just proud of the drum's sides, carrying the round dial, its gold
	-- rim and hands on both sides (client/StreetClocks).
	put({ n = "ClockFace", s = "Block", y = H, w = 2.7, h = 2.7, d = 0.96, c = paint, m = "SmoothPlastic", clock = trim, t = 1, lod = "near" }, 0, 0)
	-- Finial: a ball and spike above the drum.
	put({ n = "ClockFinial", s = "Ball", y = H + 1.75, w = 0.6, h = 0.6, d = 0.6, c = trim, m = "Metal" }, 0, 0)
	put({ n = "ClockSpike", s = "Cylinder", y = H + 2.3, w = 0.6, h = 0.16, d = 0.16, rz = HALF_PI, c = trim, m = "Metal" }, 0, 0)
	if winter then
		put({ n = "ClockSnow", s = "Block", y = y + 1.45, w = 1.6, h = 0.12, d = 1.6, c = SNOW, m = "Snow" }, 0, 0)
	end
end

return DistrictKit
