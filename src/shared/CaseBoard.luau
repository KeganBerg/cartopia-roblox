--!strict
-- Detective Nora Quill's case board in Velora Square (the Citywide Mystery, shared/LineZero): a
-- cork board in an oak frame on two green iron posts, a shingled canopy with three gooseneck lamps
-- over it, its name over the cork, a paper bag of newspapers and Nora's evidence boxes at its foot,
-- and a HAVE YOU SEEN LINE ZERO? poster pasted on its back. What's pinned on the cork (photos,
-- string, the countdown) is each player's own: client/LineZero draws it on the board's face.
--
-- Pieces in shared/FarmProps' form for shared/Metro's square block, set down by the path up from
-- the subway steps and turned to face whoever comes up them.

local CaseBoard = {}

export type Piece = { [string]: any }

-- Where it stands in the square block's frame, and which way it faces (its front along
-- (-sin TURN, -cos TURN)): the top of the subway steps.
CaseBoard.U, CaseBoard.V = -18, -118
CaseBoard.TURN = -0.63
CaseBoard.CLEAR = 20 -- no trees within this of it
CaseBoard.NORA = { a = 10.2, b = -2.4 } -- Nora beside it (a across, b back from the cork)
-- The cork's face: its size, its middle over the lawn, and how far in front of (0, 0) it is.
CaseBoard.FACE = { w = 11.2, h = 6.6, y = 5.7, b = -0.31 }

local GREEN, OAK, OAK_DARK, CORK = "#1f5e3b", "#7a5230", "#5b3b22", "#c0905c"
local BRASS, GRANITE = "#c9a227", "#9e9a93"
local HALF_PI = math.pi / 2

-- (a across, b back from its middle) in the block's frame.
function CaseBoard.at(a: number, b: number): (number, number)
	local c, s = math.cos(CaseBoard.TURN), math.sin(CaseBoard.TURN)
	return CaseBoard.U + a * c + b * s, CaseBoard.V - a * s + b * c
end

function CaseBoard.pieces(out: { Piece }, ground: number, winter: boolean)
	local function add(n: string, s: string, a: number, y: number, b: number, w: number, h: number, d: number, c: string, o: { [string]: any }?)
		local u, v = CaseBoard.at(a, b)
		local p: Piece = { n = n, s = s, u = u, y = ground + y, v = v, w = w, h = h, d = d, c = c, lod = "near", ry = CaseBoard.TURN }
		if o then
			for k, x in o do
				p[k] = if k == "ry" then CaseBoard.TURN + x else x
			end
		end
		table.insert(out, p)
	end
	local F = CaseBoard.FACE
	local top = F.y + F.h / 2

	-- A granite plinth, a paver apron in front to stand on.
	add("CaseApron", "Block", 0, 0.06, -3.4, 15, 0.12, 6, if winter then "#b4b8bb" else "#cfc8bd", { m = "Pavement" })
	add("CasePlinth", "Block", 0, 0.3, 0, 14.4, 0.6, 2.4, GRANITE, { m = "Granite", solid = true })
	-- Two iron posts: a stepped foot, a collar, a brass ball on top.
	for _, s in { -1, 1 } do
		local a = s * 6.35
		add("CasePostFoot", "Cylinder", a, 0.85, 0, 0.5, 1.3, 1.3, GREEN, { rz = HALF_PI, m = "Metal" })
		add("CasePost", "Cylinder", a, 5.4, 0, 9.8, 0.62, 0.62, GREEN, { rz = HALF_PI, m = "Metal", solid = true, shadow = true, lod = "both" })
		add("CasePostRing", "Cylinder", a, 1.7, 0, 0.22, 0.9, 0.9, GREEN, { rz = HALF_PI, m = "Metal", lod = "fine" })
		add("CasePostRing", "Cylinder", a, 9.6, 0, 0.22, 0.9, 0.9, GREEN, { rz = HALF_PI, m = "Metal", lod = "fine" })
	end
	-- The board: an oak back, the cork, an oak frame round it with brass corners.
	add("CaseBack", "Block", 0, F.y, 0.02, F.w + 0.9, F.h + 0.9, 0.4, OAK_DARK, { m = "WoodPlanks", solid = true, shadow = true, lod = "both" })
	add("CaseCork", "Block", 0, F.y, -0.24, F.w, F.h, 0.12, CORK, { m = "Fabric", lod = "both" })
	for _, s in { -1, 1 } do
		add("CaseFrame", "Block", 0, F.y + s * (F.h / 2 + 0.25), -0.3, F.w + 1, 0.5, 0.34, OAK, { m = "Wood" })
		add("CaseFrame", "Block", s * (F.w / 2 + 0.25), F.y, -0.3, 0.5, F.h, 0.34, OAK, { m = "Wood" })
		for _, t in { -1, 1 } do
			add("CaseCorner", "Block", s * (F.w / 2 + 0.25), F.y + t * (F.h / 2 + 0.25), -0.48, 0.56, 0.56, 0.05, BRASS, { m = "Metal", lod = "fine" })
			add("CaseScrew", "Cylinder", s * (F.w / 2 + 0.25), F.y + t * (F.h / 2 + 0.25), -0.52, 0.06, 0.16, 0.16, "#7d6416", { ry = HALF_PI, m = "Metal", lod = "fine" })
		end
	end
	-- Its name, on an enamel plate over the cork.
	add("CaseSignRim", "Block", 0, top + 1.32, -0.28, 8.3, 1.5, 0.3, BRASS, { m = "Metal" })
	add("CaseSign", "Block", 0, top + 1.32, -0.42, 8, 1.2, 0.14, "#16294a", { text = "CASE BOARD", font = "LuckiestGuy", tc = "#ffe6a3", ts = "none", pad = 0.14 })
	for _, s in { -1, 1 } do
		add("CaseSignArm", "Block", s * 3.2, top + 0.6, -0.1, 0.24, 0.5, 0.24, GREEN, { m = "Metal", lod = "fine" })
	end
	-- The canopy: a beam between the posts, two shingled slopes, a ridge cap, bargeboards.
	local roof = top + 2.55
	add("CaseBeam", "Block", 0, roof - 0.35, 0, 13.6, 0.4, 0.5, OAK_DARK, { m = "Wood" })
	for _, s in { -1, 1 } do
		local tilt = s * 0.42
		-- (rx: positive lifts the -v end, so the front slope, b < 0, tilts down toward the front.)
		add("CaseRoof", "Block", 0, roof + 0.42, s * 0.95, 15, 0.3, 2.3, "#2f5d46", { rx = tilt, m = "Slate", shadow = true, lod = "both" })
		add("CaseEave", "Block", 0, roof - 0.12, s * 1.98, 15.1, 0.3, 0.16, OAK, { m = "Wood", lod = "fine" })
		if winter then
			add("CaseSnow", "Block", 0, roof + 0.68, s * 0.93, 14.8, 0.28, 2.2, "#f2f5f8", { rx = tilt, m = "Snow" })
		end
		for _, e in { -1, 1 } do
			add("CaseBarge", "Block", e * 7.52, roof + 0.4, s * 0.95, 0.16, 0.42, 2.36, OAK, { rx = tilt, m = "Wood", lod = "fine" })
		end
	end
	add("CaseRidge", "Block", 0, roof + (if winter then 1.12 else 0.92), 0, 15.1, 0.26, 0.5, if winter then "#f2f5f8" else "#244a37", { m = if winter then "Snow" else "Slate" })
	-- Three gooseneck lamps reaching out over the cork, warm after dark.
	for _, a in { -4, 0, 4 } do
		local ly = roof - 0.5
		add("CaseLampArm", "Block", a, ly, -1.0, 0.12, 0.12, 1.9, "#1b1b1b", { m = "Metal", lod = "fine" })
		add("CaseLampShade", "Cylinder", a, ly - 0.16, -2.0, 0.34, 0.95, 0.95, GREEN, { rz = HALF_PI, m = "Metal" })
		add("CaseLampGlass", "Cylinder", a, ly - 0.36, -2.0, 0.1, 0.72, 0.72, "#fff1cf", { rz = HALF_PI, m = "Glass", lamp = "#ffdf9e", light = { range = 12, brightness = 0.9, colour = "#ffe2b0" } })
	end

	-- At its foot: Nora's evidence boxes (one with its lid off, files in it), a tied stack of
	-- old newspapers.
	local function box(a: number, y: number, b: number, turn: number, words: string)
		add("EvidenceBox", "Block", a, y + 0.75, b, 2, 1.5, 1.5, "#c49a6c", { ry = turn, m = "Cardboard", solid = true })
		add("EvidenceLid", "Block", a, y + 1.56, b, 2.12, 0.34, 1.62, "#d8b184", { ry = turn, m = "Cardboard" })
		local ca, sa = math.cos(turn), math.sin(turn)
		-- (Its label on the front.)
		add("EvidenceLabel", "Block", a - sa * 0.77, y + 0.7, b - ca * 0.77, 1.5, 0.62, 0.03, "#f6f1e4", { ry = turn, text = words, font = "Oswald", tc = "#8c1c1c", ts = "none", pad = 0.1, lod = "fine" })
	end
	box(-8.6, 0, -0.9, 0.12, "LINE ZERO")
	box(-8.5, 1.72, -0.96, -0.1, "1978")
	for k = 0, 5 do
		add("Newspapers", "Block", 5.05 + (k % 2) * 0.05, 0.68 + k * 0.17, -1.62 + (k % 3) * 0.04, 1.5, 0.16, 1.1, if k % 2 == 0 then "#e6e0d2" else "#d8d1c0", { ry = 0.16 + (k % 3 - 1) * 0.05, lod = if k == 0 then "near" else "fine" })
	end
	add("NewsTwine", "Block", 5.07, 1.1, -1.6, 1.56, 1.06, 0.07, "#9a7b4f", { ry = 0.16, m = "Fabric", lod = "fine" })
	add("NewsTwine", "Block", 5.07, 1.1, -1.6, 0.07, 1.06, 1.16, "#9a7b4f", { ry = 0.16, m = "Fabric", lod = "fine" })

	-- The back, seen from the fountain: a poster pasted on the planks.
	add("CasePoster", "Block", 0, F.y, 0.25, 5.2, 6, 0.05, "#efe3c4", {})
	add("CasePosterBand", "Block", 0, F.y + 2.1, 0.29, 5.2, 1.4, 0.05, "#8c1c1c", { ry = math.pi, text = "MISSING", font = "LuckiestGuy", tc = "#fff4da", ts = "none", pad = 0.14 })
	add("CasePosterTrain", "Block", 0, F.y + 0.7, 0.29, 4.4, 1, 0.05, "#efe3c4", { ry = math.pi, text = "LINE ZERO", font = "Oswald", tc = "#1b1b1b", ts = "none", pad = 0.04 })
	add("CasePosterWords", "Block", 0, F.y - 0.8, 0.29, 4.6, 1.5, 0.05, "#efe3c4", { ry = math.pi, text = "Last train, midnight, 1978.\nSeen it?", font = "Merriweather", tc = "#3b2a1a", ts = "none", pad = 0.06 })
	add("CasePosterAsk", "Block", 0, F.y - 2.2, 0.29, 4.6, 0.8, 0.05, "#efe3c4", { ry = math.pi, text = "Ask for Detective Quill", font = "Oswald", tc = "#8c1c1c", ts = "none", pad = 0.06 })
end

return CaseBoard
