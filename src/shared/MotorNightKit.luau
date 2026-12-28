--!strict
-- What stands in the Velora Motor Museum only at night (shared/MotorNight): the shut front doors, the
-- rings to hide in, everybody's eyes, the Hall of Lights' shadows, Big Six's ladder, ledge, rings and
-- valves, the fuses, the Ring Gallery's shutters and plates, the sun on its floor. In shared/MotorHalls'
-- shape and block space; client/MotorNight and its stops build and move them, by their tags.

local function shared(name: string): any
	local env = getfenv(1) :: any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local M = shared("MotorMuseum")
local Halls = shared("MotorHalls")
local Night = shared("MotorNight")
local Ring = shared("MotorRing")

local Kit = {}

type Piece = { [string]: any }
type Out = { Piece }
type Extra = { [string]: any }

local HALF_PI = math.pi / 2
local P, F = M.P, M.F
local BRASS, INK, DARK = "#d9a441", "#1a1024", "#2a1b34"
Kit.GREEN, Kit.ORANGE, Kit.GOLD = "#5ce39a", "#ff9a3d", "#ffd97a"

local function add(out: Out, n: string, s: string, a: number, y: number, l: number, w: number, h: number, d: number, c: string, o: Extra?): Piece
	local p: Piece = { n = n, s = s, u = a, y = y, v = l, w = w, h = h, d = d, c = c, m = "SmoothPlastic", tier = "inside" }
	for k, x in (o or {}) :: Extra do
		p[k] = x
	end
	table.insert(out, p)
	return p
end
-- A drum standing at (a, l), its foot at y0.
local function drum(out: Out, n: string, a: number, l: number, r: number, y0: number, y1: number, c: string, o: Extra?): Piece
	local p = add(out, n, "Cylinder", a, (y0 + y1) / 2, l, y1 - y0, r * 2, r * 2, c, o)
	p.rz = HALF_PI
	return p
end
local function words(out: Out, text: string, a: number, y: number, l: number, da: number, dl: number, w: number, h: number, c: string, o: Extra?): Piece
	local p = add(out, "Lettering", "Block", a, y, l, w, h, 0.1, INK, { t = 1, text = text, tc = c, ts = "none" })
	p.ry = Halls.heading(da, dl)
	for k, x in (o or {}) :: Extra do
		p[k] = x
	end
	return p
end
-- A glowing ring lying at (a, l), y its foot.
function Kit.ring(out: Out, a: number, y: number, l: number, r: number, c: string, tag: string?)
	for _, p in Halls.model(out, "plinthrim", a, y, l, { k = r / 11.5, shadow = false, c = c, tag = tag }) do
		p.m, p.refl, p.n = "Neon", nil, "GlowRing"
	end
end

-- ---- All night ------------------------------------------------------------------------------------

-- The front doors shut across the way, CLOSED on them.
function Kit.doors(): Out
	local out: Out = {}
	local half, h, l = Halls.DOOR.w / 2, Halls.DOOR.h, M.L1 - 1
	add(out, "NightDoors", "Block", 0, P + h / 2, l, half * 2, h, 1, "#6b3b2a", { solid = true, m = "Wood" })
	for _, q in { -1, 1 } do
		for i = 0, 2 do
			for _, face in { -1, 1 } do
				add(out, "NightPane", "Block", q * half / 2, P + 4 + i * 6, l + face * 0.52, half - 2.4, 4.6, 0.1, "#4d7fd0", { m = "Neon", t = 0.35 })
			end
		end
		for _, face in { -1, 1 } do
			add(out, "NightDoorPull", "Block", q * 0.9, P + 7, l + face * 0.9, 0.4, 4, 0.5, BRASS, { m = "Metal" })
		end
	end
	for _, face in { -1, 1 } do
		add(out, "ClosedBoard", "Block", half / 2, P + 13, l + face * 0.75, 6.4, 2.6, 0.3, "#8f1f38")
		words(out, "CLOSED", half / 2, P + 13, l + face * 0.97, 0, face, 6, 2, Kit.GOLD)
	end
	return out
end

-- Everybody awake: each exhibit's eyes where it stands on `day`, its lids (tagged lid<slot>), the
-- Duchess's, Big Six's and Pip's.
function Kit.eyes(day: number): Out
	local out: Out = {}
	for slot, car in M.arrangement(day) do
		local s = M.SLOTS[slot]
		local turn = Halls.heading(s.da, s.dl) + (if slot % 2 == 0 then 0.95 else -0.95)
		local from = #out
		Halls.model(out, `car{car}`, s.a, F + M.PLINTH_H, s.l, { ry = turn, groups = { "eyes" }, shadow = false, tag = `eyes{slot}` })
		out[from + 2].light = { range = 13, brightness = 0.7, colour = "#ffd98a" }
		Halls.model(out, `car{car}`, s.a, F + M.PLINTH_H, s.l, { ry = turn, groups = { "shut" }, shadow = false, tag = `lid{slot}`, k = 1.004 })
	end
	local D, B, Q = Halls.DUCHESS, Halls.BIG_SIX, Halls.PIP
	Halls.model(out, "pip", Q.a, P + 0.8, Q.l, { groups = { "eyes" }, shadow = false, tag = "eyespip" })
	Halls.model(out, "duchess", D.a, F, D.l, { ry = Halls.heading(-1, 0), groups = { "eyes" }, shadow = false, tag = "eyesduchess" })
	Halls.model(out, "bigsix", B.a, F, B.l, { groups = { "eyes" }, shadow = false, tag = "eyesbigsix" })
	return out
end

-- ---- Closing Time ---------------------------------------------------------------------------------

function Kit.hides(): Out
	local out: Out = {}
	for i, h in Night.HIDES do
		Kit.ring(out, h.a, P + 0.05, h.l, h.r, Kit.GREEN, `hide{i}`)
	end
	return out
end

-- ---- Hall of Lights -------------------------------------------------------------------------------

-- The car's shadow on the screen, in three: nose, cabin, tail, each with a middle it turns about. Out
-- from the screen's middle (x, towards +l) and up from the road's line (y).
Kit.SHADOW = { a = Halls.SCREEN.a + 0.42, l = (Halls.SCREEN.l0 + Halls.SCREEN.l1) / 2, y = 9.5, turn = 6.5 }
Kit.SHADOW_AT = { -14.6, 0, 14.6 }
type Blob = { string | number }
local BLOBS: { { { any } } } = {
	{ { "Block", 0.6, 6, 14, 5 }, { "Ball", -4.6, 6.4, 9.6, 5.8 }, { "Ball", 0, 7.6, 14.6, 5.4 }, { "Disc", 0.8, 3.1, 6.2 } },
	{ { "Block", 0, 6, 15.4, 5 }, { "Ball", 0, 9.4, 20, 13.4 } },
	{ { "Block", -0.6, 6, 14, 5 }, { "Ball", 3.8, 6.6, 11.6, 6.4 }, { "Ball", -1, 8, 14.6, 5.4 }, { "Disc", -0.8, 3.1, 6.2 } },
}
-- Pieces for shadow i in its own frame: x along the screen, y up, its turning middle at the origin
-- (client/MotorLights stands them on the screen), tagged shadow<i>.
function Kit.shadows(): Out
	local out: Out = {}
	for i, list in BLOBS do
		for _, b in list do
			for soft = 0, 1 do
				local grow = soft * 0.9
				local a = -0.04 * soft - 0.012 * i
				local o = { tag = `shadow{i}`, t = if soft == 1 then 0.62 else 0, m = "SmoothPlastic" }
				local c = if soft == 1 then "#6b4a4a" else "#33202c"
				if b[1] == "Disc" then
					add(out, "Shadow", "Cylinder", a, b[3] - Kit.SHADOW.turn, b[2], 0.05, b[4] + grow, b[4] + grow, c, o)
				elseif b[1] == "Ball" then
					add(out, "Shadow", "Egg", a, b[3] - Kit.SHADOW.turn, b[2], 0.05, b[5] + grow, b[4] + grow, c, o)
				else
					add(out, "Shadow", "Block", a, b[3] - Kit.SHADOW.turn, b[2], 0.05, b[5] + grow, b[4] + grow, c, o)
				end
			end
		end
	end
	return out
end
-- The chains between the turntables, in round 2; the glow on the screen behind it all.
function Kit.lights(): Out
	local out: Out = {}
	local S = Halls.SCREEN
	add(out, "ScreenGlow", "Block", S.a + 0.24, (S.y0 + S.y1) / 2, Kit.SHADOW.l, 0.06, S.y1 - S.y0 - 1.4, S.l1 - S.l0 - 1.4, "#f3d9a0", { m = "Neon", t = 0.25 })
	add(out, "RoadLine", "Block", S.a + 0.34, Kit.SHADOW.y - Kit.SHADOW.turn - 0.4, Kit.SHADOW.l, 0.08, 0.5, 50, "#8a6048", { t = 0.35 })
	for i = 1, 2 do
		local s0, s1 = Halls.SCULPTURES[i], Halls.SCULPTURES[i + 1]
		for q = 0, 5 do
			local l = s0.l + 6.4 + (s1.l - s0.l - 12.8) * (q + 0.5) / 6
			add(out, "DriveChain", "Block", s0.a, F + 0.35, l, 1.1, 0.4, 0.62, if q % 2 == 0 then BRASS else "#8a6a2c", { m = "Metal", tag = "chain" })
		end
	end
	for i, s in Halls.SCULPTURES do
		Kit.ring(out, s.a, F + 0.02, s.l, 6.6, Kit.GOLD, `turn{i}`)
	end
	return out
end

-- ---- Engine Hall ----------------------------------------------------------------------------------

function Kit.engine(): Out
	local out: Out = {}
	local B = Halls.BIG_SIX
	local YELLOW = "#f2c230"
	local function deck(L: any, name: string, open: number)
		add(out, name, "Block", L.a, F + L.y - 0.3, L.l, L.w, 0.6, L.d, YELLOW, { solid = true, m = "Metal" })
		for i = 0, 4 do
			add(out, "DeckSlat", "Block", L.a, F + L.y + 0.02, L.l - L.d / 2 + (i + 0.5) * L.d / 5, L.w - 0.6, 0.06, 0.5, "#c99a1c", { m = "Metal" })
		end
		-- (Legs down to the floor, a rail on the side away from him.)
		for _, q in { -1, 1 } do
			for _, e in { -1, 1 } do
				drum(out, "DeckLeg", L.a + q * (L.w / 2 - 0.5), L.l + e * (L.d / 2 - 0.5), 0.35, F, F + L.y - 0.6, "#2d2a33", { m = "Metal" })
			end
		end
		for i = 0, 2 do
			drum(out, "DeckPost", L.a + open * (L.w / 2 - 0.25), L.l + (i - 1) * (L.d / 2 - 0.3), 0.2, F + L.y, F + L.y + 3.4, YELLOW, { m = "Metal" })
		end
		for _, y in { 1.8, 3.4 } do
			add(out, "DeckRail", "Block", L.a + open * (L.w / 2 - 0.25), F + L.y + y, L.l, 0.3, 0.3, L.d, YELLOW, { m = "Metal" })
		end
	end
	deck(Night.LANDING, "Landing", -1)
	deck(Night.LEDGE, "Ledge", 1)
	Kit.ring(out, Night.LEDGE.a, F + Night.LEDGE.y + 0.05, Night.LEDGE.l, 3, "#ff9a5c", "check")
	-- Each piston's top to stand on, and its ring.
	for i = 1, 6 do
		local a = B.a + B.first + (i - 1) * B.step
		drum(out, "PistonPad", a, B.l, B.r - 0.05, F - 2, F, INK, { solid = true, t = 1, tag = `pad{i}` })
		Kit.ring(out, a, F + 0.03, B.l, B.r + 0.15, Kit.GREEN, `ring{i}`)
	end
	for i, v in Night.VALVES do
		for _, p in Halls.model(out, "valve", v.a, F + v.y, v.l, { k = 0.88, shadow = false, tag = `valve{i}` }) do
			p.n = "ValveTop"
		end
		drum(out, "ValvePad", v.a, v.l, v.r, F + v.y - 0.8, F + v.y, INK, { solid = true, t = 1, tag = `valve{i}` })
		Kit.ring(out, v.a, F + v.y + 0.03, v.l, v.r + 0.15, Kit.GREEN, `valvering{i}`)
	end
	-- The spark to light, on the first plug.
	local S = Night.SPARK
	add(out, "Spark", "Ball", S.a, F + S.y + 3.2, S.l, 1.6, 1.6, 1.6, "#5a4a70", { m = "Neon", tag = "spark" })
	return out
end
-- The ladder up to the landing: its foot, and how tall (client/MotorEngine's truss).
Kit.LADDER = { a = Night.LANDING.a, l = Night.LANDING.l + Night.LANDING.d / 2 + 1, y = F, h = Night.LANDING.y + 0.4 }

-- ---- Crash Lab ------------------------------------------------------------------------------------

-- One fuse, standing, its middle at (a, y, l).
function Kit.fuse(out: Out, a: number, y: number, l: number, tag: string)
	add(out, "FuseGlass", "Cylinder", a, y, l, 2.2, 1.1, 1.1, "#7fe0ff", { m = "Neon", rz = HALF_PI, tag = tag })
	for _, q in { -1, 1 } do
		add(out, "FuseEnd", "Cylinder", a, y + q * 1.25, l, 0.5, 1.35, 1.35, BRASS, { m = "Metal", rz = HALF_PI, tag = tag })
	end
end
function Kit.crash(): Out
	local out: Out = {}
	local b = Night.BOX
	add(out, "FuseCrate", "Block", b.a, F + 1.2, b.l, 7.4, 2.4, 3.6, "#33485a", { solid = true, m = "Metal" })
	for _, q in { -1, 1 } do
		add(out, "FuseCrateEdge", "Block", b.a, F + 2.3, b.l + q * 1.8, 7.8, 0.5, 0.3, "#f2c230")
		add(out, "FuseCrateEdge", "Block", b.a + q * 3.75, F + 2.3, b.l, 0.3, 0.5, 3.9, "#f2c230")
	end
	words(out, "FUSES", b.a, F + 1.15, b.l - 1.86, 0, -1, 5, 1.4, "#ffffff")
	for i = 1, 3 do
		Kit.fuse(out, b.a + (i - 2) * 2.2, F + 3.2, b.l, `spare{i}`)
	end
	-- (The carried one: client/MotorCrash holds it by them.)
	Kit.fuse(out, 0, -40, 0, "carried")
	Kit.ring(out, Halls.FUSE_BOARD.a - 4, F + 0.02, Halls.FUSE_BOARD.l, 3.4, Kit.GREEN, "boardring")
	return out
end

-- ---- The Ring Gallery -----------------------------------------------------------------------------

-- A shutter's leaf across the drive, as if at the origin: shut, its foot at y = 0, facing along +v.
Kit.SHUTTER = { w = 27.6, h = 22 }
function Kit.shutter(k: number): Out
	local out: Out = {}
	local S = Kit.SHUTTER
	add(out, "ShutterLeaf", "Block", 0, S.h / 2, 0, S.w, S.h, 0.7, "#4b5566", { m = "Metal", tag = `shutter{k}` })
	for i = 0, 10 do
		add(out, "ShutterSlat", "Block", 0, 2.4 + i * 1.85, 0, S.w, 0.35, 1, "#6d788a", { m = "Metal", tag = `shutter{k}` })
	end
	add(out, "ShutterFoot", "Block", 0, 0.6, 0, S.w, 1.2, 1.3, "#f2c230", { tag = `shutter{k}` })
	return out
end
-- Its posts and the box it rolls into, standing there all the time.
function Kit.housing(): Out
	local out: Out = {}
	local S = Kit.SHUTTER
	add(out, "ShutterBox", "Block", 0, S.h + 2, 0, S.w, 4, 4, "#22303f", { m = "Metal" })
	for _, q in { -1, 1 } do
		add(out, "ShutterPost", "Block", q * (S.w / 2 - 0.5), S.h / 2, 0, 1, S.h, 1.8, "#22303f", { m = "Metal" })
		for _, e in { -1, 1 } do
			add(out, "ShutterLamp", "Ball", q * (S.w / 2 - 2.4), S.h + 2, e * 2.05, 1.3, 1.3, 1.3, Kit.GREEN, { m = "Neon", tag = "lamp" })
		end
	end
	return out
end
-- A plate in the floor, at the origin, its arrows along -v.
function Kit.plate(n: number): Out
	local out: Out = {}
	local L = Ring.PLATE
	add(out, "PlateEdge", "Block", 0, 0.05, 0, L.w + 0.7, 0.1, L.d + 0.7, INK)
	add(out, "Plate", "Block", 0, 0.09, 0, L.w, 0.1, L.d, Kit.GOLD, { m = "Neon", tag = `plate{n}` })
	for _, z in { -1.5, 1.5 } do
		for _, q in { -1, 1 } do
			local p = add(out, "PlateArrow", "Block", q * 1.05, 0.16, z, 0.8, 0.06, 3.2, INK)
			p.ry = q * 0.8
		end
	end
	return out
end

-- The sun on the floor: each of shared/MotorRing's patches, in slices along the drive so it bends with
-- it, tagged sun<i>.
function Kit.suns(): Out
	local out: Out = {}
	for i, p in Ring.SUNS do
		local from, to = math.max(p.from, -13.4), math.min(p.to, 13)
		local n = 4
		for q = 1, n do
			local s = p.s - p.half + (q - 0.5) * p.half * 2 / n
			local a, l, da, dl = Ring.at(s, (from + to) / 2)
			local x = add(out, "SunPatch", "Block", a, P + 0.1, l, to - from, 0.05, p.half * 2 / n + 0.04, "#ffe2a0", { m = "Neon", t = 0.35, tag = `sun{i}` })
			x.ry = Halls.heading(da, dl)
		end
	end
	return out
end

-- The spot the real car's shown on (plinth 17), for client/MotorNight.
Kit.PLINTH = { a = M.PLINTH17.a, l = M.PLINTH17.l, y = F + M.PLINTH17.h }
Kit.DARK = DARK

return Kit
