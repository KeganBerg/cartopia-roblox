--!strict
-- The Rooftop Run and the Sky Climb: a secret parkour course over downtown Velora (shared/Metro),
-- on foot only (Kegan, 2026-12-18: "secrets and exploration are the focus").
--
--   Rooftop Run  A rusty fire escape round the side of an old podium block's shops (its drop ladder
--                hangs out of reach: climb the dumpster) leads onto the roofs. From there you climb
--                the next tower's face by its billboards, cross the street on a tower crane's jib to
--                the city's tallest tower, and climb its setbacks (a builders' scaffold, window
--                cleaners' cradles, the giant screen's frame) and its spire to the crow's nest at
--                the very top: the end of the run (shared/SideQuests "rooftop").
--   Sky Climb    From the crow's nest it keeps going up, about 3,000 studs over the city, on giant
--                floating things from the game's own models (cars, buses, the towns' buildings,
--                the fair, the blimp and planes, the rocket), zone by zone (Rush Hour, Cloud Town,
--                Funfair Drift, Storm Front, Edge of Space) to the Summit (shared/SideQuests
--                "skyclimb", Kegan's prize).
--
-- Falls fade back to your last checkpoint (client/SkyRun); the checkpoints are the two quests'
-- steps, so the server keeps them (server/SideQuests). Every jump is fair at a walk, so it plays on
-- phones (tests/skyrun: a full scripted run over the solid pieces, jump by jump).
--
-- Plain arithmetic, so the tests and preview tools can use it. Pieces are in world space:
--   { n, s, x, y, z, w, h, d, ry, rx?, rz?, c, m, solid?, t?, fine?, light?, text?, ... }
-- client/SkyRun makes each a part at CFrame.new(x, y, z) * CFrame.Angles(0, ry, 0) *
-- CFrame.Angles(rx, 0, rz). Shapes: "Block", "Wedge", "Cylinder" (along x), "Ball", "Egg" (a
-- sphere mesh stretched to the size), "Truss" (an invisible TrussPart: what an avatar climbs).
-- Models are the game's own (shared/Models/Catalog), placed by client/SkyRun:
--   { name, x, y, z, yaw, scale, paint?, stand (its landing box's index in SkyRun.stands()) }

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local function catalog(): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Models"):WaitForChild("Catalog")) :: any
	end
	return (require :: any)("./Models/Catalog")
end
local Metro = shared("Metro")

local SkyRun = {}

SkyRun.NAME = "ROOFTOP RUN"
SkyRun.SKY_NAME = "SKY CLIMB"

-- ---- An avatar's jump --------------------------------------------------------------------------
-- (server/Drive: WalkSpeed 16, JumpPower 50; Roblox's gravity 196.2.)
SkyRun.WALK = 16
SkyRun.JUMP_V = 50
SkyRun.GRAVITY = 196.2
SkyRun.APEX = SkyRun.JUMP_V * SkyRun.JUMP_V / (2 * SkyRun.GRAVITY) -- ~6.37 studs
SkyRun.STEP_UP = 1.2 -- what you walk up without jumping

-- How far (across) a jump carries at a walk before you're back down to `rise` over where you left.
function SkyRun.carry(rise: number): number
	local v, g = SkyRun.JUMP_V, SkyRun.GRAVITY
	local disc = v * v - 2 * g * rise
	if disc < 0 then
		return 0
	end
	return SkyRun.WALK * (v + math.sqrt(disc)) / g
end
-- How high the jump is (over where you left) once it's `x` studs across.
function SkyRun.arc(x: number): number
	local t = x / SkyRun.WALK
	return SkyRun.JUMP_V * t - SkyRun.GRAVITY * t * t / 2
end
-- The most a gap (edge to edge, across) may be for a jump `rise` up, with room to spare: what the
-- course is laid to. tests/skyrun checks every jump against it.
SkyRun.MAX_RISE = 4.2
function SkyRun.maxGap(rise: number): number
	if rise > SkyRun.MAX_RISE then
		return -1
	end
	return SkyRun.carry(math.max(rise, 0)) - 2.6
end

-- ---- Pieces and stands -------------------------------------------------------------------------

export type Piece = { [string]: any }
-- A stand: a solid top you land on, a box turned ry about y: its top's middle (x, top, z), w across
-- its own x and d across its own z. via: how you get onto it from the one before:
-- "hop" (a jump), "walk" (level, touching), "climb" (up the ladder `ladder`), "start".
export type Stand = { n: string?, x: number, z: number, top: number, w: number, d: number, ry: number, via: string, ladder: number?, tag: string?, down: boolean? }

local YAW = Metro.YAW
local HALF_PI = math.pi / 2

-- World direction of city direction (du, dv) and the yaw that turns a part's own x onto it.
local function dirWorld(du: number, dv: number): (number, number)
	return du * math.cos(YAW) + dv * math.sin(YAW), -du * math.sin(YAW) + dv * math.cos(YAW)
end
local function yawOf(wx: number, wz: number): number
	return math.atan2(-wz, wx)
end
SkyRun.yawOf = yawOf
local function cityYaw(du: number, dv: number): number
	return yawOf(dirWorld(du, dv))
end

local function hash(a: number, b: number, c: number?): number
	local h = math.sin(a * 127.1 + b * 311.7 + (c or 0) * 74.7) * 43758.5453
	return h - math.floor(h)
end
SkyRun.hash = hash

local function shade(hex: string, k: number): string
	local r, g, b = tonumber(string.sub(hex, 2, 3), 16) :: number, tonumber(string.sub(hex, 4, 5), 16) :: number, tonumber(string.sub(hex, 6, 7), 16) :: number
	local function c(v: number): string
		return string.format("%02x", math.clamp(math.floor(v * k + 0.5), 0, 255))
	end
	return "#" .. c(r) .. c(g) .. c(b)
end
SkyRun.shade = shade

-- The course as it's laid: its pieces, stands, models, ladders and checkpoints.
type Course = {
	pieces: { Piece },
	stands: { Stand },
	models: { { [string]: any } },
	ladders: { { [string]: any } },
	checks: { { [string]: any } },
}

local C: Course = { pieces = {}, stands = {}, models = {}, ladders = {}, checks = {} }

-- While prepare() lays the course a slice at a time: its thread, and when the slice ends.
local laying: thread? = nil
local sliceEnd = math.huge

local function put(p: Piece): Piece
	if os.clock() > sliceEnd and coroutine.running() == laying then
		coroutine.yield()
	end
	p.ry = p.ry or 0
	p.m = p.m or "SmoothPlastic"
	table.insert(C.pieces, p)
	return p
end

-- A solid stand (a block), drawn: its top at `top`. Returns its index in the stands.
local function stand(n: string, x: number, z: number, top: number, w: number, d: number, h: number, ry: number, c: string, m: string?, via: string?, extra: { [string]: any }?): number
	local p = put({ n = n, s = "Block", x = x, y = top - h / 2, z = z, w = w, h = h, d = d, ry = ry, c = c, m = m, solid = true })
	if extra then
		for k, v in extra do
			p[k] = v
		end
	end
	table.insert(C.stands, { n = n, x = x, z = z, top = top, w = w, d = d, ry = ry, via = via or "hop" })
	return #C.stands
end

-- A point `a` along and `o` across from (x, z), with yaw ry (a part's own x along `a`).
local function along(x: number, z: number, ry: number, a: number, o: number): (number, number)
	local ax, az = math.cos(ry), -math.sin(ry)
	local ox, oz = math.sin(ry), math.cos(ry)
	return x + ax * a + ox * o, z + az * a + oz * o
end
SkyRun.along = along

-- ---- Ladders ------------------------------------------------------------------------------------
-- A ladder drawn like the towns' (two rails and rungs: shared/Models/Ladders) with an invisible
-- truss in it (what an avatar climbs), from y0 to y1 at (x, z), its rungs across ry, climbed from the
-- side `face` (+1: from +z in its frame). Its top is level with what you step off onto.
local function ladder(x: number, z: number, y0: number, y1: number, ry: number, c: string?, cage: boolean?): number
	local h = y1 - y0
	local col = c or "#c9ced3"
	put({ n = "Truss", s = "Truss", x = x, y = y0 + h / 2, z = z, w = 2, h = h, d = 2, ry = ry, c = col, solid = true, t = 1 })
	for _, s in { -1, 1 } do
		local rx, rz = along(x, z, ry, s * 1.15, 0)
		-- (Stopping just under the top, inside what you step off onto: a rail's end flush with that
		-- floor flickers.)
		put({ n = "LadderRail", s = "Block", x = rx, y = y0 + (h - 0.05) / 2, z = rz, w = 0.3, h = h - 0.05, d = 0.5, ry = ry, c = col, m = "Metal" })
	end
	local k = 0
	local y = y0 + 0.8
	while y < y1 - 0.2 do
		put({ n = "Rung", s = "Cylinder", x = x, y = y, z = z, w = 2.3, h = 0.22, d = 0.22, ry = ry, c = col, m = "Metal", fine = k % 2 == 1 })
		y += 1.1
		k += 1
	end
	if cage then
		-- A safety cage: hoops every 6 studs from 8 up and three bars.
		local hy = y0 + 8
		while hy < y1 - 1 do
			for _, s in { -1, 1 } do
				local bx, bz = along(x, z, ry, s * 1.6, 1.2)
				put({ n = "Cage", s = "Block", x = bx, y = hy, z = bz, w = 0.2, h = 0.2, d = 2.6, ry = ry, c = col, m = "Metal", fine = true })
			end
			local fx, fz = along(x, z, ry, 0, 2.4)
			put({ n = "Cage", s = "Block", x = fx, y = hy, z = fz, w = 3.4, h = 0.2, d = 0.2, ry = ry, c = col, m = "Metal", fine = true })
			hy += 6
		end
		if y1 - y0 > 10 then
			for _, o in { { -1.6, 1.2 }, { 1.6, 1.2 }, { 0, 2.4 } } do
				local bx, bz = along(x, z, ry, o[1], o[2])
				put({ n = "CageBar", s = "Block", x = bx, y = (y0 + 8 + y1) / 2, z = bz, w = 0.15, h = y1 - y0 - 8, d = 0.15, ry = ry, c = col, m = "Metal", fine = true })
			end
		end
	end
	table.insert(C.ladders, { x = x, z = z, y0 = y0, y1 = y1, ry = ry })
	return #C.ladders
end

-- Which side of ladder li you climb it from: the side away from (ax, az) (the wall or post it's
-- on). Remembered so build() can open a hatch for you in anything over that side (climbOut).
local function climbFrom(li: number, ax: number, az: number)
	local L = C.ladders[li]
	local zx, zz = math.sin(L.ry), math.cos(L.ry)
	L.side = if (L.x - ax) * zx + (L.z - az) * zz >= 0 then 1 else -1
end

-- Where you hang on a ladder: across it (a, its own x) and out from its middle on its climb side
-- (o): the truss is 2 wide, you're on its face. (tests/skyrun checks this column is open.)
SkyRun.CLIMBER = { a = 1.3, o0 = 0.95, o1 = 3.1 }

-- Climbing up into a floor is a dead end (your head meets its underside, Kegan 2026-12-18: "this is
-- impossible to climb"). So wherever a solid level slab lies over a ladder's climber, cut a hatch
-- through it there: the slab becomes up to four slabs round the hole (in its own frame). The truss
-- itself stays under the floor's edge, so you climb up through the hatch and step off forward.
local function climbOut()
	local K = SkyRun.CLIMBER
	for _, L in C.ladders do
		local side = L.side
		if not side then
			continue
		end
		local lc, ls = math.cos(L.ry), math.sin(L.ry)
		-- The climber's column's corners (world x, z).
		local cs = {}
		for _, k in { { -1, K.o0 }, { 1, K.o0 }, { 1, K.o1 }, { -1, K.o1 } } do
			local a, o = k[1] * (K.a + 0.1), side * (k[2] + (if k[2] == K.o0 then -0.05 else 0.1))
			table.insert(cs, { L.x + lc * a + ls * o, L.z - ls * a + lc * o })
		end
		local n = #C.pieces
		for pi = 1, n do
			local p = C.pieces[pi]
			if p.solid and p.s == "Block" and not p.rx and not p.rz then
				local bot, top = p.y - p.h / 2, p.y + p.h / 2
				if top > L.y0 + 1 and bot < L.y1 - 0.05 and top <= L.y1 + 0.05 then
					-- The column in the slab's frame (a box round its corners).
					local pc, ps = math.cos(p.ry), math.sin(p.ry)
					local a0, a1, o0, o1 = math.huge, -math.huge, math.huge, -math.huge
					for _, c in cs do
						local dx, dz = c[1] - p.x, c[2] - p.z
						local a, o = dx * pc - dz * ps, dx * ps + dz * pc
						a0, a1, o0, o1 = math.min(a0, a), math.max(a1, a), math.min(o0, o), math.max(o1, o)
					end
					local W, D = p.w / 2, p.d / 2
					if a1 > -W and a0 < W and o1 > -D and o0 < D then
						a0, a1, o0, o1 = math.max(a0, -W), math.min(a1, W), math.max(o0, -D), math.min(o1, D)
						-- Up to four slabs: the strips before and after the hole along o (full
						-- width), then either side of it along a.
						local parts = {}
						if o0 > -D + 0.05 then
							table.insert(parts, { -W, W, -D, o0 })
						end
						if o1 < D - 0.05 then
							table.insert(parts, { -W, W, o1, D })
						end
						if a0 > -W + 0.05 then
							table.insert(parts, { -W, a0, o0, o1 })
						end
						if a1 < W - 0.05 then
							table.insert(parts, { a1, W, o0, o1 })
						end
						local px, pz = p.x, p.z
						local whole = table.clone(p)
						for k, r in parts do
							local ca, co = (r[1] + r[2]) / 2, (r[3] + r[4]) / 2
							local q = if k == 1 then p else table.clone(whole)
							q.x, q.z = px + pc * ca + ps * co, pz - ps * ca + pc * co
							q.w, q.d = r[2] - r[1], r[4] - r[3]
							if k > 1 then
								q.n = p.n .. "Part"
								table.insert(C.pieces, q)
							end
						end
						if #parts == 0 then
							p.solid = false
							p.t = 1
						end
					end
				end
			end
		end
	end
end

-- ---- Detailed rooftop things (solid stands, dressed) ---------------------------------------------

-- An air-con unit: a grey box with a fan grille on top, louvres down its sides.
local function aircon(x: number, z: number, top: number, w: number, d: number, ry: number, via: string?): number
	local i = stand("AirCon", x, z, top, w, d, 4, ry, "#b7bcc2", "Metal", via)
	put({ n = "AirConFan", s = "Cylinder", x = x, y = top + 0.06, z = z, w = 0.1, h = math.min(w, d) * 0.7, d = math.min(w, d) * 0.7, ry = ry, rz = HALF_PI, c = "#3a3f44", m = "Metal" })
	for _, s in { -1, 1 } do
		local lx, lz = along(x, z, ry, 0, s * (d / 2 + 0.05))
		put({ n = "Louvre", s = "Block", x = lx, y = top - 2.2, z = lz, w = w * 0.8, h = 2.4, d = 0.1, ry = ry, c = "#8d949b", m = "Metal", fine = true })
	end
	return i
end

-- A rooftop water tank on legs (the old wooden kind): you land on its lid.
local function waterTank(x: number, z: number, top: number, r: number, via: string?): number
	local legs = 7
	local body = 9
	local i = #C.stands + 1
	put({ n = "TankBody", s = "Cylinder", x = x, y = top - body / 2, z = z, w = body, h = r * 2, d = r * 2, rz = HALF_PI, c = "#8d6e63", m = "WoodPlanks", solid = true })
	table.insert(C.stands, { x = x, z = z, top = top, w = r * 1.4, d = r * 1.4, ry = 0, via = via or "hop" })
	for _, k in { 0.25, 0.5, 0.75 } do
		put({ n = "TankHoop", s = "Cylinder", x = x, y = top - body * k, z = z, w = 0.35, h = r * 2 + 0.25, d = r * 2 + 0.25, rz = HALF_PI, c = "#37474f", m = "Metal", fine = true })
	end
	put({ n = "TankLid", s = "Cylinder", x = x, y = top + 0.15, z = z, w = 0.3, h = r * 2 + 0.4, d = r * 2 + 0.4, rz = HALF_PI, c = "#6d4c41", m = "WoodPlanks" })
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		put({ n = "TankLeg", s = "Block", x = x + c[1] * r * 0.6, y = top - body - legs / 2, z = z + c[2] * r * 0.6, w = 0.8, h = legs, d = 0.8, c = "#37474f", m = "Metal" })
	end
	return i
end

-- A checkpoint pad: a glowing ring and a flag on a stand (client/SkyRun lights it once reached).
local function checkpoint(si: number, label: string, zone: string)
	local s = C.stands[si]
	s.tag = "check"
	put({ n = "CheckRing", s = "Cylinder", x = s.x, y = s.top + 0.08, z = s.z, w = 0.16, h = 7, d = 7, rz = HALF_PI, c = "#ffd54f", m = "Neon", tag = `check:{#C.checks + 1}` })
	put({ n = "CheckDisc", s = "Cylinder", x = s.x, y = s.top + 0.1, z = s.z, w = 0.16, h = 6, d = 6, rz = HALF_PI, c = "#37474f", m = "Metal" })
	-- (The pole at a back corner, kept on the stand: on a narrow catwalk the corner was inside the
	-- billboard behind it, flag and all. The flag flies from the pole in toward the middle.)
	local pa, po = -math.min(2.6, s.w / 2 - 0.4), math.min(2.6, s.d / 2 - 0.4)
	local fx, fz = along(s.x, s.z, s.ry, pa, po)
	put({ n = "CheckPole", s = "Cylinder", x = fx, y = s.top + 3.5, z = fz, w = 7, h = 0.3, d = 0.3, rz = HALF_PI, c = "#eceff1", m = "Metal" })
	put({ n = "CheckPoleCap", s = "Ball", x = fx, y = s.top + 7.1, z = fz, w = 0.55, h = 0.55, d = 0.55, c = "#ffd54f", m = "Metal", fine = true })
	local gx, gz = along(s.x, s.z, s.ry, pa + 1.45, po)
	put({ n = "CheckFlag", s = "Block", x = gx, y = s.top + 6.1, z = gz, w = 2.6, h = 1.6, d = 0.08, ry = s.ry, c = "#ffb300", m = "Fabric", tag = `flag:{#C.checks + 1}` })
	table.insert(C.checks, { stand = si, x = s.x, y = s.top, z = s.z, ry = s.ry, label = label, zone = zone })
end

-- ---- The city's towers ---------------------------------------------------------------------------

-- A tower's mass, from shared/Metro (by its lot's seed): { u, v, w, d, y0, top } in city space.
type Mass = { u: number, v: number, w: number, d: number, y0: number, top: number }
local function massesOf(seed: number): { Mass }
	local out = {}
	for _, r in Metro.towers() do
		-- (Its own tiers, not the bays hung out of them.)
		if r[9] == seed and not r[11] then
			local u, v = Metro.toCity(r[1], r[3])
			table.insert(out, { u = u, v = v, w = r[4], d = r[6], y0 = r[2] - r[5] / 2, top = r[2] + r[5] / 2 })
		end
	end
	table.sort(out, function(a, b)
		return a.top < b.top
	end)
	return out
end

-- The city's tallest building (its spire is the highest thing in Velora) and the one across the
-- street with the billboards.
SkyRun.TALL_SEED = 5961
SkyRun.NEXT_SEED = 5431
SkyRun.CORNICE_UP = 8.4
-- The gantry over the big tower's real roof: over its lift's hut (12.5), the hut's air-con (14) and
-- its lamp posts (13.4), and out of client/Lifts' hidden band (up to 14) with its underside.
SkyRun.GANTRY_UP = 15.4 -- a roof deck's top over the roof (over client/Horizon's cornice cap)

-- ---- The Rooftop Run ----------------------------------------------------------------------------

-- A climb up a tower's face: from stand `from` (near the wall, low) to `y1` (a stand's top), in
-- the face's frame: (fu, fv) on the wall (city), `al` the face's along direction (city unit), `out`
-- its outward normal (city unit), between a0 and a1 along it. kind picks the dressing.
type Face = { fu: number, fv: number, au: number, av: number, ou: number, ov: number, a0: number, a1: number }
local function facePoint(f: Face, a: number, o: number): (number, number)
	return Metro.toWorld(f.fu + f.au * a + f.ou * o, f.fv + f.av * a + f.ov * o)
end
local function faceYaw(f: Face): number
	return cityYaw(f.au, f.av)
end
-- Which of a face-turned part's faces looks out from the wall ("Front" is its -z).
local function faceFront(f: Face): string
	local ry = faceYaw(f)
	local ox, oz = dirWorld(f.ou, f.ov)
	return if math.sin(ry) * ox + math.cos(ry) * oz < 0 then "Front" else "Back"
end

local AD_WORDS = {
	{ "VELORA COLA", "#d32f2f", "#ffffff" },
	{ "DRIVE BIG", "#1565c0", "#ffeb3b" },
	{ "SKY HIGH INSURANCE", "#00897b", "#ffffff" },
	{ "TURBO TACOS", "#ef6c00", "#fff3e0" },
	{ "ZIPPY CAR WASH", "#6a1b9a", "#ffffff" },
	{ "GEMS GEMS GEMS", "#ad1457", "#fce4ec" },
	{ "OCTANE ENERGY", "#212121", "#76ff03" },
	{ "VISIT HIGHVALE", "#2e7d32", "#ffffff" },
}

-- A climb up a face goes in two bands out from the wall (clear of the cornice caps, 3 out): an
-- inner one and an outer one, the climb sweeping along one, then turning out (or in) to sweep back
-- along the other, so nothing is ever just over the band you're on.
local BANDS = { { o0 = 3.6, o1 = 7.8 }, { o0 = 10.2, o1 = 14.4 } }
local HOP_A, HOP_O = 4.6, 4.2 -- a hop stand's size along and out

-- A rest on the climb (a stand `wide` along, in band b at along a): a billboard's catwalk, a
-- scaffold bay, a window cleaners' cradle or the screen's gantry, by theme, dressed.
local function rest(f: Face, a: number, b: number, top: number, wide: number, theme: string, k: number): number
	local ry = faceYaw(f)
	local band = BANDS[b]
	local om = (band.o0 + band.o1) / 2
	local x, z = facePoint(f, a, om)
	local front = faceFront(f)
	if theme == "billboard" or theme == "screen" then
		local i = stand("Catwalk", x, z, top, wide, HOP_O, 0.6, ry, "#546e7a", "DiamondPlate")
		local sw = wide - 8
		local sx, sz = facePoint(f, a, band.o0 - 0.6)
		if theme == "billboard" then
			local words = AD_WORDS[(k - 1) % #AD_WORDS + 1]
			put({ n = "Billboard", s = "Block", x = sx, y = top + 6.2, z = sz, w = sw, h = 10, d = 0.6, ry = ry, c = words[2], m = "SmoothPlastic", text = words[1], tc = words[3], textFace = front, sign = true })
		else
			-- A panel of the giant screen: lit, its picture a colour wash.
			local hue = ({ "#7c4dff", "#18ffff", "#ff4081", "#ffd740" })[(k - 1) % 4 + 1]
			put({ n = "ScreenPanel", s = "Block", x = sx, y = top + 6.2, z = sz, w = sw, h = 10, d = 0.6, ry = ry, c = hue, m = "Neon", t = 0.15 })
		end
		for _, yy in { top + 1.0, top + 11.4 } do
			put({ n = "SignFrame", s = "Block", x = sx, y = yy, z = sz, w = sw + 0.6, h = 0.6, d = 0.9, ry = ry, c = "#37474f", m = "Metal" })
		end
		-- Lamps on arms over the sign, a rail along the catwalk's front.
		for j = -1, 1 do
			local lx, lz = facePoint(f, a + j * sw * 0.33, band.o0 + 0.6)
			put({ n = "SignLamp", s = "Block", x = lx, y = top + 12.2, z = lz, w = 1.2, h = 0.5, d = 0.9, ry = ry, c = "#fff59d", m = "Neon", fine = true })
		end
		local rx, rz = facePoint(f, a, band.o1 - 0.1)
		put({ n = "CatwalkRail", s = "Block", x = rx, y = top + 2.4, z = rz, w = wide - 6, h = 0.2, d = 0.2, ry = ry, c = "#ffca28", m = "Metal" })
		for j = 0, 3 do
			local px, pz = facePoint(f, a - (wide - 6) / 2 + j * (wide - 6) / 3, band.o1 - 0.1)
			put({ n = "CatwalkPost", s = "Block", x = px, y = top + 1.2, z = pz, w = 0.2, h = 2.4, d = 0.2, ry = ry, c = "#ffca28", m = "Metal", fine = true })
		end
		-- Struts back to the wall under it.
		for _, j in { -0.35, 0.35 } do
			local bx, bz = facePoint(f, a + j * wide, (band.o1 + 0.2) / 2)
			put({ n = "Strut", s = "Block", x = bx, y = top - 1.2, z = bz, w = 0.5, h = 0.5, d = band.o1 - 0.2, ry = ry, c = "#37474f", m = "Metal", fine = true })
		end
		return i
	elseif theme == "scaffold" then
		local i = stand("ScaffoldBoard", x, z, top, wide, HOP_O, 0.5, ry, "#a1887f", "WoodPlanks")
		for _, sa in { -1, 1 } do
			for _, o in { band.o0 + 0.2, band.o1 - 0.2 } do
				local px, pz = facePoint(f, a + sa * (wide / 2 - 0.3), o)
				-- (Its top just under the board's, not flush with it.)
				put({ n = "ScaffoldPole", s = "Cylinder", x = px, y = top - 3.05, z = pz, w = 6, h = 0.35, d = 0.35, rz = HALF_PI, c = "#b0bec5", m = "Metal" })
			end
		end
		local tx, tz = facePoint(f, a, band.o1 - 0.1)
		put({ n = "ToeBoard", s = "Block", x = tx, y = top + 0.35, z = tz, w = wide - 6, h = 0.5, d = 0.12, ry = ry, c = "#ff8f00", m = "SmoothPlastic", fine = true })
		put({ n = "GuardRail", s = "Block", x = tx, y = top + 3.2, z = tz, w = wide - 6, h = 0.22, d = 0.22, ry = ry, c = "#b0bec5", m = "Metal" })
		-- Bags of cement and a toolbox on it (to the wall side).
		local cx, cz = facePoint(f, a - wide * 0.2, band.o0 + 0.8)
		put({ n = "CementBag", s = "Block", x = cx, y = top + 0.4, z = cz, w = 1.8, h = 0.8, d = 1.2, ry = ry + 0.2, c = "#d7ccc8", m = "Fabric", fine = true })
		local bx, bz = facePoint(f, a + wide * 0.25, band.o0 + 0.7)
		put({ n = "Toolbox", s = "Block", x = bx, y = top + 0.5, z = bz, w = 1.6, h = 1, d = 0.8, ry = ry, c = "#d32f2f", m = "Metal", fine = true })
		return i
	end
	-- (cradle) A window cleaners' cradle on its hoist cables.
	local i = stand("Cradle", x, z, top, wide, HOP_O, 0.5, ry, "#90a4ae", "DiamondPlate")
	for _, sa in { -1, 1 } do
		local ex, ez = facePoint(f, a + sa * (wide / 2 - 0.2), om)
		put({ n = "CradleEnd", s = "Block", x = ex, y = top + 1.6, z = ez, w = 0.3, h = 3.2, d = HOP_O, ry = ry, c = "#29b6f6", m = "Metal" })
		put({ n = "Hoist", s = "Block", x = ex, y = top + 3.6, z = ez, w = 0.9, h = 0.9, d = 1.4, ry = ry, c = "#0277bd", m = "Metal", fine = true })
		put({ n = "Cable", s = "Block", x = ex, y = top + 7.2, z = ez, w = 0.12, h = 6.4, d = 0.12, ry = ry, c = "#263238", m = "Metal", fine = true })
	end
	local fx, fz = facePoint(f, a, band.o1 - 0.1)
	put({ n = "CradleRail", s = "Block", x = fx, y = top + 2.8, z = fz, w = wide - 6, h = 0.25, d = 0.25, ry = ry, c = "#29b6f6", m = "Metal" })
	local bx, bz = facePoint(f, a - wide * 0.3, band.o0 + 0.8)
	put({ n = "Bucket", s = "Cylinder", x = bx, y = top + 0.6, z = bz, w = 1.2, h = 1.2, d = 1.2, rz = HALF_PI, c = "#ffeb3b", m = "SmoothPlastic", fine = true })
	put({ n = "Squeegee", s = "Block", x = bx + 0.0, y = top + 1.3, z = bz, w = 1.4, h = 0.15, d = 0.3, ry = ry + 0.4, c = "#212121", m = "Rubber", fine = true })
	return i
end

-- Words for the neon sign boxes and the blade signs down the billboard tower's face.
local NEON_WORDS = { "OPEN", "BAR", "24/7", "ARCADE", "NOODLES", "KARAOKE", "TATTOO", "HOT DOGS", "PIZZA", "DISCO" }
local BLADE_WORDS = { "HOTEL", "BAR", "JAZZ", "DINER", "CAFE", "PIZZA", "CINEMA", "CLUB" }
local NEON_HUES = { "#ff4081", "#40c4ff", "#ffd740", "#69f0ae", "#e040fb", "#ff6e40" }
local AWNINGS = { { "#d32f2f", "#fafafa" }, { "#2e7d32", "#fff8e1" }, { "#1565c0", "#fafafa" }, { "#ef6c00", "#fff3e0" }, { "#6a1b9a", "#f3e5f5" } }

-- What a hop stand can be on each theme's face (Kegan, 2026-12-21: the climb was the same sign
-- box over and over, "bland"; it wants different, detailed things to jump on and off). Each is the
-- same size along and out (HOP_A by HOP_O, so every jump is as before), its top where the hop is;
-- only how far it hangs down differs, never more than the neon box's 2.6.
local HOP_KINDS = {
	billboard = { "neon", "blade", "aircon", "awning", "landing", "neon", "clock" },
	cradle = { "planter", "aircon", "vent", "awning", "windowbox", "dish" },
	scaffold = { "putlog", "bricks", "planks", "cement", "sitebox" },
	screen = { "flood", "speaker", "flightcase", "vent", "flood", "camera" },
}
SkyRun.HOP_KINDS = HOP_KINDS
-- The turns (about up) each kind may sit at: wall signs straight out or along the climb, loose
-- loads and hung kit a little skewed. Kinds not listed stay square to the wall.
local HOP_TURNS: { [string]: { number } } = {
	neon = { 0, 0, HALF_PI },
	blade = { 0, HALF_PI },
	clock = { 0, HALF_PI },
	bricks = { 0, 0.3, -0.35, HALF_PI },
	planks = { 0.25, -0.3, HALF_PI },
	cement = { 0, -0.3, 0.35, HALF_PI },
	sitebox = { 0.3, -0.25, HALF_PI },
	flightcase = { 0, 0.3, -0.3, HALF_PI },
	speaker = { 0, 0.25, -0.25 },
	dish = { 0.35, -0.35 },
	camera = { 0, 0.3, -0.3 },
	aircon = { 0, 0.2, -0.2 },
}
SkyRun.HOP_TURNS = HOP_TURNS
local lastHop: string? = nil

-- A hop stand on the climb: a little thing off the wall, at along a in band b, its look picked
-- from the face theme's kinds (never the same twice running).
local function hopStand(f: Face, a: number, b: number, top: number, theme: string, k: number, square: boolean?): number
	local ry = faceYaw(f)
	local band = BANDS[b]
	local o = (band.o0 + band.o1) / 2
	local oIn, oOut = band.o0, band.o1
	local x, z = facePoint(f, a, o)
	local front = faceFront(f)
	-- (+1 when a face-turned part's own z points out from the wall.)
	local outSign = if front == "Front" then -1 else 1
	local A, O = HOP_A, HOP_O
	local kinds = HOP_KINDS[theme] or HOP_KINDS.billboard
	local pick = 1 + math.floor(hash(k, math.floor(f.fu), b * 7 + 77) * #kinds)
	local kind = kinds[math.min(pick, #kinds)]
	if kind == lastHop then
		kind = kinds[pick % #kinds + 1]
	end
	lastHop = kind
	-- Turned (Kegan, 2026-12-21: "different orientations as well, but still possible jumps"):
	-- signs and clocks sometimes face along the climb, loose loads sit skewed. The mount stays
	-- square to the wall; the gaps along stay fair (tests/skyrun).
	local turns = HOP_TURNS[kind]
	local turn = if turns and not square then turns[1 + math.floor(hash(k, math.floor(f.fv), b * 5 + 31) * #turns) % #turns] else 0
	local tc, ts = math.cos(turn), math.sin(turn)
	local RY = ry + turn
	-- A point at (da along, o2 out) of the prop, turned with it about its middle.
	local function at(da: number, o2: number): (number, number)
		local v = o2 - o
		return facePoint(f, a + da * tc + outSign * v * ts, o - outSign * da * ts + v * tc)
	end
	-- A piece at along da (from a) and out o2 (from the wall), y; w along, d out.
	local function bit(n: string, s: string, da: number, o2: number, y: number, w: number, h: number, d: number, c: string, m: string?, extra: { [string]: any }?): Piece
		local px, pz = at(da, o2)
		local q = put({ n = n, s = s, x = px, y = y, z = pz, w = w, h = h, d = d, ry = RY, c = c, m = m })
		if extra then
			for key, v in extra do
				q[key] = v
			end
		end
		return q
	end
	-- A piece of its mount: square to the wall whichever way the prop is turned.
	local function wallBit(n: string, da: number, o2: number, y: number, w: number, h: number, d: number, c: string, extra: { [string]: any }?)
		local px, pz = facePoint(f, a + da, o2)
		local q = put({ n = n, s = "Block", x = px, y = y, z = pz, w = w, h = h, d = d, ry = ry, c = c, m = "Metal" })
		if extra then
			for key, v in extra do
				q[key] = v
			end
		end
	end
	-- A round thing facing out from the wall (a cylinder's axis out), its middle at o2.
	local function disc(n: string, da: number, o2: number, y: number, len: number, dia: number, c: string, m: string?, fine: boolean?)
		local px, pz = at(da, o2)
		put({ n = n, s = "Cylinder", x = px, y = y, z = pz, w = len, h = dia, d = dia, ry = RY + HALF_PI, c = c, m = m, fine = fine })
	end
	-- Its arm back to the wall, under it (t: how far the stand hangs down).
	local function arm(t: number, c: string?)
		local bx, bz = facePoint(f, a, (band.o0 + 0.2) / 2)
		put({ n = "Arm", s = "Block", x = bx, y = top - t + 0.3, z = bz, w = 0.5, h = 0.5, d = band.o0 - 0.2, ry = ry, c = c or "#37474f", m = "Metal", fine = b == 1 })
	end
	-- How it's held up: on the inner band two steel braces slanting up from the wall to under its
	-- outer edge (and a bolted wall plate each); out on the outer band (over the inner band's
	-- things) a straight arm, as before.
	local function mount(t: number, c: string?)
		if b ~= 1 then
			-- (Always the one steel grey: arms can meet over the inner band's.)
			arm(t)
			return
		end
		local col = c or "#37474f"
		local y1 = top - t - 0.15
		local o0, o1 = 0.15, oOut - 0.7
		local dy, dout = 2.4, o1 - o0
		local len = math.sqrt(dy * dy + dout * dout)
		local rx = -outSign * math.atan2(dy, dout)
		for _, s in { -1, 1 } do
			local da = s * (A / 2 - 0.6)
			wallBit("Brace", da, (o0 + o1) / 2, y1 - dy / 2, 0.3, 0.3, len, col, { rx = rx, fine = true })
			-- (A short top rail from the wall plate under its back edge.)
			wallBit("BraceRail", da, (0.1 + oIn + 0.4) / 2, y1 + 0.02, 0.3, 0.3, oIn + 0.3, col, { fine = true })
			wallBit("WallPlate", da, 0.1, y1 - 1.2, 0.8, 3, 0.2, shade(col, 0.85), { fine = true })
		end
	end

	if kind == "putlog" or kind == "bricks" or kind == "planks" or kind == "cement" or kind == "sitebox" then
		-- (scaffold) Putlog boards, or a load craned up onto a putlog: a pallet of bricks, a
		-- strapped stack of planks, cement bags, a builder's site box. Its tube runs back to the wall.
		local h = ({ putlog = 0.5, bricks = 1.6, planks = 1.2, cement = 1.4, sitebox = 2.0 })[kind]
		local pallet = kind == "bricks" or kind == "cement"
		local under = top - h - (if pallet then 0.5 else 0)
		local px, pz = facePoint(f, a, (band.o1 + 0.2) / 2)
		put({ n = "PutlogTube", s = "Cylinder", x = px, y = under - 0.15, z = pz, w = 0.3, h = 0.3, d = band.o1, ry = ry, c = "#b0bec5", m = "Metal" })
		for _, s in { -1, 1 } do
			-- Clamps where the tube meets the boards' ends.
			wallBit("Clamp", s * 0.3, oOut - 0.4, under - 0.15, 0.5, 0.5, 0.5, "#78909c", { fine = true })
		end
		if kind == "putlog" then
			local i = stand("Putlog", x, z, top, A, O, 0.5, RY, "#a1887f", "WoodPlanks")
			for _, s in { -1, 1 } do
				-- Its boards' ends banded in steel.
				bit("BoardBand", "Block", s * (A / 2 - 0.25), o, top - 0.25, 0.2, 0.56, O + 0.06, "#78909c", "Metal", { fine = true })
			end
			return i
		end
		if pallet then
			bit("Pallet", "Block", 0, o, top - h - 0.25, A + 0.2, 0.5, O + 0.2, "#a1887f", "WoodPlanks")
			for _, s in { -1, 0, 1 } do
				bit("PalletFoot", "Block", s * (A / 2 - 0.3), oOut + 0.11, top - h - 0.25, 0.7, 0.3, 0.04, "#6d4c41", "Wood", { fine = true })
			end
		end
		if kind == "bricks" then
			local i = stand("Bricks", x, z, top, A, O, h, RY, "#b5523b", "Brick")
			for _, s in { -1, 1 } do
				bit("Strap", "Block", s * A * 0.25, o, top - h / 2 + 0.02, 0.16, h + 0.08, O + 0.06, "#1e88e5", "Plastic", { fine = true })
			end
			return i
		elseif kind == "planks" then
			local i = stand("Planks", x, z, top, A, O, h, RY, "#d7a86e", "WoodPlanks")
			for j = 1, 3 do
				bit("PlankSeam", "Block", 0, oOut + 0.02, top - j * h / 4, A - 0.1, 0.06, 0.06, "#8d6e63", "Wood", { fine = true })
			end
			for _, s in { -1, 1 } do
				bit("Strap", "Block", s * A * 0.3, o, top - h / 2 + 0.02, 0.16, h + 0.08, O + 0.06, "#263238", "Metal", { fine = true })
			end
			return i
		elseif kind == "cement" then
			local i = stand("CementBags", x, z, top, A, O, h, RY, "#e0d6cc", "Fabric", nil, { text = "CEMENT", tc = "#5d4037", textFace = front })
			return i
		end
		-- A yellow steel site box, its lid's lip, handles and a padlock.
		local i = stand("SiteBox", x, z, top, A, O, h, RY, "#fbc02d", "Metal", nil, { text = "SITE", tc = "#212121", textFace = front })
		bit("Lid", "Block", 0, o, top - 0.3, A + 0.12, 0.36, O + 0.12, "#f9a825", "Metal")
		bit("Padlock", "Block", 0, oOut + 0.15, top - 0.75, 0.5, 0.6, 0.2, "#9e9e9e", "Metal", { fine = true })
		for _, s in { -1, 1 } do
			bit("Handle", "Block", s * (A / 2 + 0.15), o, top - 1.1, 0.2, 0.3, 1.6, "#424242", "Metal", { fine = true })
			bit("Foot", "Block", s * (A / 2 - 0.3), o, top - h - 0.1, 0.5, 0.2, O - 0.2, "#424242", "Metal", { fine = true })
		end
		return i
	elseif kind == "planter" or kind == "windowbox" then
		-- (cradle) A concrete planter with a clipped shrub, or a timber window box spilling
		-- flowers, on its arm.
		local wood = kind == "windowbox"
		local h = if wood then 1.6 else 2
		local i = stand(if wood then "WindowBox" else "Planter", x, z, top, A, O, h, ry, if wood then "#795548" else "#78909c", if wood then "WoodPlanks" else "Concrete")
		-- Its lip, just under the top all round.
		bit("PlanterLip", "Block", 0, o, top - 0.2, A + 0.2, 0.3, O + 0.2, if wood then "#5d4037" else "#90a4ae", if wood then "Wood" else "Concrete")
		if wood then
			for j = -1, 1 do
				bit("BoxSlat", "Block", j * A / 3, oOut + 0.03, top - 0.9, 0.1, 1.1, 0.06, "#4e342e", "Wood", { fine = true })
			end
			local blooms = { "#ff4081", "#ffd740", "#ffffff", "#e040fb", "#ff6e40" }
			for j = 1, 5 do
				local bx = -A / 2 + 0.5 + (j - 1) * (A - 1) / 4
				bit("Leaves", "Egg", bx, oIn + 0.6, top + 0.15, 1, 0.5, 0.8, "#43a047", "Grass", { fine = true })
				bit("Bloom", "Ball", bx, oIn + 0.7, top + 0.35, 0.45, 0.45, 0.45, blooms[(j + k) % #blooms + 1], "SmoothPlastic", { fine = true })
				-- Trailing ivy down its front.
				if j % 2 == 0 then
					bit("Ivy", "Block", bx, oOut + 0.08, top - 1.4, 0.5, 1.6, 0.1, "#2e7d32", "Grass", { fine = true })
				end
			end
		else
			bit("Shrub", "Egg", 0, oIn + 1.1, top + 0.25, 3.2, 0.9, 1.6, "#558b2f", "Grass", { fine = true })
			for j = -1, 1, 2 do
				bit("Bloom", "Ball", j * 1.1, oIn + 1.3, top + 0.55, 0.4, 0.4, 0.4, if j < 0 then "#ff80ab" else "#fff176", "SmoothPlastic", { fine = true })
			end
		end
		mount(h)
		return i
	elseif kind == "aircon" then
		-- A wall air-con unit: louvred front, a fan grille on top, a drip pipe and its badge.
		local h = 2.4
		local i = stand("WallAC", x, z, top, A, O, h, RY, "#cfd8dc", "Metal")
		for j = 1, 5 do
			bit("Louvre", "Block", 0, oOut + 0.05, top - 0.35 - j * 0.32, A - 0.9, 0.1, 0.12, "#90a4ae", "Metal", { fine = true })
		end
		local fx, fz = at(0.6, o)
		put({ n = "FanGrille", s = "Cylinder", x = fx, y = top + 0.04, z = fz, w = 0.08, h = 2.6, d = 2.6, ry = RY, rz = HALF_PI, c = "#455a64", m = "Metal" })
		put({ n = "FanHub", s = "Cylinder", x = fx, y = top + 0.1, z = fz, w = 0.06, h = 0.6, d = 0.6, ry = RY, rz = HALF_PI, c = "#263238", m = "Metal", fine = true })
		bit("Badge", "Block", -A / 2 + 0.7, oOut + 0.06, top - 0.25, 0.8, 0.25, 0.08, "#1565c0", "SmoothPlastic", { fine = true })
		bit("DripPipe", "Block", A / 2 - 0.4, oOut - 0.4, top - h - 1.2, 0.15, 2.4, 0.15, "#eceff1", "Plastic", { fine = true })
		mount(h, "#546e7a")
		return i
	elseif kind == "awning" then
		-- A striped shop awning: stripes across it, a scalloped valance hanging off its front edge.
		local cols = AWNINGS[(k + b) % #AWNINGS + 1]
		local i = stand("Awning", x, z, top, A, O, 0.4, RY, cols[2], "Fabric")
		local n = 5
		for j = 0, n - 1, 2 do
			bit("AwningStripe", "Block", -A / 2 + (j + 0.5) * A / n, o, top - 0.2, A / n + 0.06, 0.46, O + 0.06, cols[1], "Fabric")
		end
		for j = 0, n - 1 do
			bit("Valance", "Block", -A / 2 + (j + 0.5) * A / n, oOut + 0.04, top - 0.7, A / n - 0.04, 0.6, 0.06, if j % 2 == 0 then cols[1] else cols[2], "Fabric", { fine = true })
			bit("Scallop", "Egg", -A / 2 + (j + 0.5) * A / n, oOut + 0.04, top - 1.0, A / n - 0.1, 0.36, 0.06, if j % 2 == 0 then cols[1] else cols[2], "Fabric", { fine = true })
		end
		mount(0.4, "#212121")
		return i
	elseif kind == "landing" then
		-- A fire escape's landing: a steel grate, a kick plate, its drop ladder hanging under it.
		local i = stand("FireLanding", x, z, top, A, O, 0.3, RY, "#3e2723", "DiamondPlate")
		bit("KickPlate", "Block", 0, oOut + 0.06, top - 0.45, A, 0.5, 0.1, "#4e342e", "Metal")
		for _, s in { -1, 1 } do
			bit("Stringer", "Block", s * (A / 2 - 0.15), o, top - 0.5, 0.3, 0.4, O - 0.1, "#4e342e", "Metal", { fine = true })
			bit("DropRail", "Block", s * 0.9, oOut - 0.5, top - 3.3, 0.18, 5.4, 0.18, "#4e342e", "Metal", { fine = true })
		end
		for j = 1, 4 do
			bit("DropRung", "Block", 0, oOut - 0.5, top - 0.9 - j * 1.1, 1.8, 0.15, 0.15, "#4e342e", "Metal", { fine = true })
		end
		-- A potted plant someone keeps out there.
		local px, pz = at(-A / 2 + 0.7, oIn + 0.6)
		put({ n = "Pot", s = "Cylinder", x = px, y = top + 0.35, z = pz, w = 0.7, h = 0.8, d = 0.8, ry = RY, rz = HALF_PI, c = "#bf5f3a", m = "Slate", fine = true })
		put({ n = "Fern", s = "Egg", x = px, y = top + 0.9, z = pz, w = 1.1, h = 0.8, d = 1.1, ry = RY, c = "#689f38", m = "Grass", fine = true })
		mount(0.3, "#3e2723")
		return i
	elseif kind == "blade" then
		-- A blade sign standing out from the wall, its word down both sides in lit capitals, a
		-- steel cap on top (what you land on) and neon down its outer edge.
		local word = BLADE_WORDS[(k + b) % #BLADE_WORDS + 1]
		local hue = NEON_HUES[(k * 3 + b) % #NEON_HUES + 1]
		local i = stand("SignCap", x, z, top, A, O, 0.7, RY, "#212121", "Metal")
		local ph = 2.6 - 0.7
		local stacked = table.concat(string.split(word, ""), "\n")
		local tall = ph + 3.2
		for _, s in { -1, 1 } do
			bit("BladeSign", "Block", s * 0.16, o + 0.2, top - 0.7 - tall / 2, 0.32, tall, O - 0.4, "#1a1a2e", "SmoothPlastic", { text = stacked, tc = hue, textFace = if s < 0 then "Left" else "Right", sign = true })
		end
		bit("BladeNeon", "Block", 0, oOut - 0.05, top - 0.7 - tall / 2, 0.5, tall, 0.12, hue, "Neon")
		bit("BladeNeonFoot", "Block", 0, o + 0.2, top - 0.7 - tall - 0.06, 0.5, 0.12, O - 0.4, hue, "Neon", { fine = true })
		for _, s in { -1, 1 } do
			-- Bulbs along the cap's ends.
			-- (Turned along the climb, one end faces the wall over its arm: no bulbs there.)
			if turn ~= 0 and s * outSign > 0 then
				continue
			end
			for j = -1, 1 do
				bit("CapBulb", "Ball", s * (A / 2 + 0.12), o + j * 1.2, top - 0.35, 0.3, 0.3, 0.3, "#fff59d", "Neon", { fine = true })
			end
		end
		arm(0.7)
		return i
	elseif kind == "clock" then
		-- A bracket clock: a box with a round face out from the wall, its hands at ten to two.
		local i = stand("ClockBox", x, z, top, A, O, 2.6, RY, "#1b5e20", "Metal")
		bit("ClockTrim", "Block", 0, o, top - 0.2, A + 0.12, 0.3, O + 0.12, "#c9a227", "Metal")
		disc("ClockRim", 0, oOut + 0.06, top - 1.35, 0.12, 2.1, "#c9a227", "Metal")
		disc("ClockFace", 0, oOut + 0.14, top - 1.35, 0.06, 1.8, "#fffde7", "SmoothPlastic")
		for _, hnd in { { 1.05, 0.75 }, { -0.95, 0.55 } } do
			-- (A hand turned rz in the face's plane: its own y then points along -sin rz, up cos rz.)
			local ang, len = hnd[1], hnd[2]
			local hx, hz = at(-math.sin(ang) * len / 2, oOut + 0.2)
			put({ n = "ClockHand", s = "Block", x = hx, y = top - 1.35 + math.cos(ang) * len / 2, z = hz, w = 0.1, h = len, d = 0.04, ry = RY, rz = ang, c = "#212121", m = "Metal", fine = true })
		end
		mount(2.6, "#c9a227")
		return i
	elseif kind == "vent" then
		-- An exhaust hood: a slatted grille out front, a round duct back into the wall.
		local i = stand("VentHood", x, z, top, A, O, 2, RY, "#9e9e9e", "Metal")
		for j = -2, 2 do
			bit("VentSlat", "Block", j * 0.8, oOut + 0.05, top - 1.05, 0.14, 1.4, 0.1, "#616161", "Metal", { fine = true })
		end
		bit("VentFrame", "Block", 0, oOut + 0.03, top - 0.22, A - 0.2, 0.2, 0.08, "#757575", "Metal", { fine = true })
		local dx, dz = facePoint(f, a, oIn / 2)
		put({ n = "Duct", s = "Cylinder", x = dx, y = top - 1.1, z = dz, w = oIn + 0.1, h = 1.5, d = 1.5, ry = ry + HALF_PI, c = "#b0bec5", m = "Metal" })
		local cx, cz = facePoint(f, a, oIn * 0.35)
		put({ n = "DuctCollar", s = "Cylinder", x = cx, y = top - 1.1, z = cz, w = 0.3, h = 1.7, d = 1.7, ry = ry + HALF_PI, c = "#78909c", m = "Metal", fine = true })
		return i
	elseif kind == "dish" then
		-- A satellite dish's mount: a box of kit, the dish below it looking out over the city.
		local i = stand("DishBox", x, z, top, A, O, 1.4, RY, "#eceff1", "Metal")
		bit("DishArm", "Block", 0, oOut - 0.6, top - 2.2, 0.3, 1.6, 0.3, "#90a4ae", "Metal", { fine = true })
		disc("Dish", 0, oOut - 0.1, top - 2.9, 0.25, 2.2, "#fafafa", "SmoothPlastic")
		disc("DishFeed", 0, oOut + 0.6, top - 2.9, 1.2, 0.18, "#616161", "Metal", true)
		bit("DishLed", "Block", A / 2 - 0.5, oOut + 0.05, top - 0.5, 0.25, 0.25, 0.08, "#76ff03", "Neon", { fine = true })
		mount(1.4, "#90a4ae")
		return i
	elseif kind == "flood" then
		local i = stand("Floodlight", x, z, top, A, O, 2.2, RY, "#263238", "Metal")
		bit("FloodGlass", "Block", 0, oOut + 0.06, top - 1.1, 3.6, 1.6, 0.1, "#e1f5fe", "Neon", { fine = true })
		bit("FloodBezel", "Block", 0, oOut + 0.03, top - 1.1, 4.0, 1.9, 0.06, "#37474f", "Metal", { fine = true })
		for _, s in { -1, 1 } do
			bit("Yoke", "Block", s * (A / 2 + 0.12), o, top - 1.4, 0.2, 1.6, 1.2, "#455a64", "Metal", { fine = true })
		end
		for j = -2, 2 do
			bit("Fin", "Block", j * 0.8, oIn - 0.12, top - 1.1, 0.12, 1.8, 0.24, "#37474f", "Metal", { fine = true })
		end
		arm(2.2)
		return i
	elseif kind == "speaker" then
		-- A stage speaker cabinet hung for the screen's shows: two cones, steel corners, handles.
		local i = stand("Speaker", x, z, top, A, O, 2.6, RY, "#1b1b1b", "Fabric")
		for _, s in { -1, 1 } do
			disc("Cone", s * 1.05, oOut + 0.05, top - 1.3, 0.1, 1.7, "#424242", "Rubber")
			disc("DustCap", s * 1.05, oOut + 0.1, top - 1.3, 0.1, 0.55, "#616161", "Metal", true)
			for _, yy in { top - 0.3, top - 2.3 } do
				bit("Corner", "Block", s * (A / 2 - 0.2), oOut - 0.2, yy, 0.5, 0.5, 0.5, "#9e9e9e", "Metal", { fine = true })
			end
			bit("Handle", "Block", s * (A / 2 + 0.1), o, top - 1.3, 0.15, 0.3, 1.4, "#9e9e9e", "Metal", { fine = true })
		end
		arm(2.6)
		return i
	elseif kind == "flightcase" then
		-- A road crew's flight case: aluminium edges, latches, stencilled.
		local cases = { "STAGE 2", "LIGHTS", "SCREEN", "CABLES" }
		local i = stand("FlightCase", x, z, top, A, O, 1.8, RY, "#37474f", "Metal", nil, { text = cases[(k + b) % #cases + 1], tc = "#eceff1", textFace = front })
		for _, s in { -1, 1 } do
			bit("CaseEdge", "Block", s * (A / 2 - 0.05), oOut - 0.05, top - 0.9, 0.16, 1.84, 0.16, "#cfd8dc", "Metal", { fine = true })
			bit("Latch", "Block", s * 1.2, oOut + 0.06, top - 0.25, 0.4, 0.3, 0.1, "#bdbdbd", "Metal", { fine = true })
			bit("CaseWheel", "Ball", s * (A / 2 - 0.5), oOut - 0.6, top - 1.95, 0.5, 0.5, 0.5, "#212121", "Rubber", { fine = true })
		end
		bit("CaseRim", "Block", 0, o, top - 0.5, A + 0.08, 0.12, O + 0.08, "#cfd8dc", "Metal")
		arm(1.8)
		return i
	elseif kind == "camera" then
		-- A camera platform for the screen's live shots: a steel deck, the camera on its head
		-- hanging under the front, pointing out over the city.
		local i = stand("CameraDeck", x, z, top, A, O, 0.6, RY, "#455a64", "DiamondPlate")
		bit("CamHead", "Block", 0, oOut - 0.8, top - 1.2, 0.6, 0.6, 0.6, "#212121", "Metal", { fine = true })
		bit("CamBody", "Block", 0, oOut - 0.2, top - 1.9, 1.2, 1.0, 2.0, "#263238", "Metal")
		disc("Lens", 0, oOut + 0.95, top - 1.9, 0.5, 0.8, "#111111", "Glass")
		bit("TallyLight", "Block", 0, oOut - 0.2, top - 1.3, 0.25, 0.2, 0.25, "#ff1744", "Neon", { fine = true })
		mount(0.6)
		return i
	end
	-- (billboard, "neon") A neon sign box: a lit word on its face, a steel frame round it.
	local hue = NEON_HUES[(k - 1) % #NEON_HUES + 1]
	local body = ({ "#263238", "#311b92", "#4a148c", "#004d40" })[(k + b) % 4 + 1]
	local i = stand("NeonBox", x, z, top, A, O, 2.6, RY, body, "Metal")
	bit("NeonFace", "Block", 0, oOut + 0.06, top - 1.3, 4, 1.8, 0.1, hue, "Neon", { text = NEON_WORDS[(k + b * 3) % #NEON_WORDS + 1], tc = "#ffffff", textFace = front, sign = true })
	bit("NeonFrame", "Block", 0, oOut + 0.04, top - 0.25, A, 0.2, 0.1, "#b0bec5", "Metal", { fine = true })
	bit("NeonFrame", "Block", 0, oOut + 0.04, top - 2.35, A, 0.2, 0.1, "#b0bec5", "Metal", { fine = true })
	arm(2.6)
	return i
end

-- A steel girder stuck out of the wall on the slant: its top flat (what you land on), 1.6 wide,
-- turned GIRDER_YAW off the wall so its far end leans along the climb (dir), an I-beam's web and
-- bottom flange under it, a bolted plate at the wall. GIRDER_HALF: how far it reaches along.
local GIRDER_LEN, GIRDER_W, GIRDER_YAW = 7.6, 1.6, 0.42
local GIRDER_HALF = (GIRDER_LEN * math.cos(GIRDER_YAW) + GIRDER_W * math.sin(GIRDER_YAW)) / 2
local function girder(f: Face, a: number, b: number, top: number, dir: number, theme: string, k: number): number
	local band = BANDS[b]
	local o = (band.o0 + band.o1) / 2
	local x, z = facePoint(f, a, o)
	local front = faceFront(f)
	local outSign = if front == "Front" then -1 else 1
	-- (Turned so walking along it you go along the climb and a little out or in.)
	local turn = (if hash(k, b, 41) < 0.5 then 1 else -1) * GIRDER_YAW * outSign
	local ry = faceYaw(f) + turn
	local col = ({ scaffold = "#b0bec5", cradle = "#90a4ae", screen = "#455a64" })[theme] or "#c62828"
	local i = stand("Girder", x, z, top, GIRDER_LEN, GIRDER_W, 0.3, ry, col, "Metal")
	put({ n = "GirderWeb", s = "Block", x = x, y = top - 0.9, z = z, w = GIRDER_LEN - 0.1, h = 1.2, d = 0.3, ry = ry, c = shade(col, 0.8), m = "Metal" })
	put({ n = "GirderFlange", s = "Block", x = x, y = top - 1.65, z = z, w = GIRDER_LEN - 0.1, h = 0.3, d = GIRDER_W - 0.1, ry = ry, c = col, m = "Metal" })
	-- Rivets along its top edge (fine; out on the outer band: the outer band's arms cross the inner).
	for j = (if b == 2 then -2 else 1), (if b == 2 then 2 else 0) do
		local rx, rz = along(x, z, ry, j * 1.4, GIRDER_W / 2 - 0.25)
		put({ n = "Rivet", s = "Ball", x = rx, y = top + 0.02, z = rz, w = 0.22, h = 0.12, d = 0.22, c = shade(col, 0.7), m = "Metal", fine = true })
	end
	-- Its arm back to the wall, under it.
	local bx, bz = facePoint(f, a, (band.o0 + 0.2) / 2)
	put({ n = "Arm", s = "Block", x = bx, y = top - 1.65, z = bz, w = 0.5, h = 0.5, d = band.o0 - 0.2, ry = faceYaw(f), c = "#37474f", m = "Metal", fine = b == 1 })
	return i
end

-- A pole top to land on: a little steel cap on a short post down to a bracket off the wall.
local POLE_HALF = 1.2
local function poleHop(f: Face, a: number, b: number, top: number, theme: string, k: number): number
	local band = BANDS[b]
	local o = (band.o0 + band.o1) / 2
	local x, z = facePoint(f, a, o)
	local ry = faceYaw(f)
	local cap = ({ billboard = { "#ffca28", "#37474f" }, cradle = { "#29b6f6", "#455a64" }, scaffold = { "#ff7043", "#b0bec5" }, screen = { "#e040fb", "#263238" } })[theme] or { "#ffca28", "#37474f" }
	local i = stand("PoleCap", x, z, top, 2.4, 2.4, 0.5, ry, cap[1], "Metal")
	put({ n = "PolePost", s = "Cylinder", x = x, y = top - 2.5, z = z, w = 4, h = 0.9, d = 0.9, rz = HALF_PI, c = cap[2], m = "Metal" })
	put({ n = "PoleCollar", s = "Cylinder", x = x, y = top - 0.65, z = z, w = 0.3, h = 1.3, d = 1.3, rz = HALF_PI, c = cap[2], m = "Metal", fine = true })
	local bx, bz = facePoint(f, a, (band.o0 + 0.2 + o) / 2 - 0.1)
	put({ n = "Arm", s = "Block", x = bx, y = top - 4.2, z = bz, w = 0.5, h = 0.5, d = o - 0.2, ry = ry, c = "#37474f", m = "Metal", fine = b == 1 })
	return i
end

-- The climb up a face from stand `from` (on the roof below, at along fa) to the roof deck at y1:
-- hops sweeping along a band, rests every ~24 up (some up a ladder), turning to the other band at
-- the face's ends, and a caged ladder up over the cornice at the top. Checkpoints on rests every
-- ~100 up, named from `names` in order.
local function faceClimb(f: Face, from: number, fa: number, y1: number, theme: string, seed: number, names: { string }?, zone: string)
	lastHop = nil
	local s0 = C.stands[from]
	local y = s0.top
	local a = fa
	local hl = HOP_A / 2 -- the current stand's half length along
	local b = 1
	local dir = if fa < (f.a0 + f.a1) / 2 then 1 else -1
	local lo, hi = f.a0 + 5, f.a1 - 5
	local lastRest, lastCheck = y, y
	local k = 0
	local justRested = false
	local oddLast = false -- (the last hop was a girder or a pole top: no rest's ladder off it)
	-- Is there room for a stand at along a2, band b2, its top at y2? Nothing already built near over
	-- or under it (a varied hop must not end up just over or under the climb's earlier stands).
	local function room(a2: number, b2: number, y2: number, half: number): boolean
		local band = BANDS[b2]
		local x2, z2 = facePoint(f, a2, (band.o0 + band.o1) / 2)
		local r = half + 4
		for j = #C.stands - 1, math.max(1, #C.stands - 80), -1 do
			local s2 = C.stands[j]
			if math.abs(s2.top - y2) < 8.5 then
				local dx, dz = s2.x - x2, s2.z - z2
				local rr = r + math.max(s2.w, s2.d) / 2
				if dx * dx + dz * dz < rr * rr and j ~= #C.stands then
					return false
				end
			end
		end
		return true
	end
	local named = 0
	-- (The first hop is off the starting stand: its half length along the face, roughly.)
	hl = math.max(s0.w, s0.d) / 2
	while y < y1 - 26 do
		k += 1
		local gap = 3 + hash(seed, k, 1) * 1.2
		local rise = 2.3 + hash(seed, k, 2) * 0.9
		local wide = 16 + math.floor(hash(seed, k, 3) * 6)
		-- A rest, if due and there's room for it and a hop after.
		local restAt = a + dir * (hl + gap + wide / 2)
		local roomRest = restAt + dir * (wide / 2 + gap + HOP_A) <= hi and restAt + dir * (wide / 2 + gap + HOP_A) >= lo
		if y - lastRest > 22 and roomRest and not justRested and not oddLast then
			local ladderUp = hash(seed, k, 4) < 0.4
			local ri: number
			if ladderUp then
				local climb = 10 + math.floor(hash(seed, k, 5) * 7)
				climb = math.min(climb, y1 - 26 - y)
				local ta = a + dir * (hl + 1)
				local tx, tz = facePoint(f, ta, (BANDS[b].o0 + BANDS[b].o1) / 2)
				local li = ladder(tx, tz, y, y + climb, faceYaw(f) + HALF_PI)
				y += climb
				local ra = a + dir * (hl + 2.2 + wide / 2)
				ri = rest(f, ra, b, y, wide, theme, k)
				C.stands[ri].via = "climb"
				C.stands[ri].ladder = li
				a = ra
			else
				y += rise
				ri = rest(f, restAt, b, y, wide, theme, k)
				a = restAt
			end
			hl = wide / 2
			lastRest = y
			justRested = true
			if y - lastCheck > 95 then
				named += 1
				checkpoint(ri, (names and names[named]) or "Checkpoint", zone)
				lastCheck = y
			end
			continue
		end
		local na = a + dir * (hl + gap + HOP_A / 2)
		if na + dir * HOP_A / 2 > hi or na - HOP_A / 2 < lo or (dir < 0 and na - HOP_A / 2 < lo) then
			-- Turn: out (or in) to the other band at the end of this stand, and back along.
			local nb = if b == 1 then 2 else 1
			local ta = a + dir * (hl - HOP_A / 2)
			y += 2.4
			-- (Square to the wall: a ladder at the end of the band may stand off its corner.)
			hopStand(f, ta, nb, y, theme, k, true)
			b = nb
			a = ta
			hl = HOP_A / 2
			dir = -dir
			justRested = false
			continue
		end
		-- Not one even staircase (Kegan, 2026-12-21: "different variations in jumps, like a player
		-- lands on a diagonal pole"): some hops are onto a girder sticking out of the wall on the
		-- slant (you land and run along it), some onto a small pole top, some a long flat leap or a
		-- drop, the rest the props.
		local roll = hash(seed, k, 9)
		if roll < 0.18 then
			-- A diagonal girder: its far end swung along the climb.
			local g = 2.4 + hash(seed, k, 10) * 0.8
			local r2 = 0.8 + hash(seed, k, 11) * 1.2
			local ga = a + dir * (hl + g + GIRDER_HALF)
			if ga + GIRDER_HALF <= hi and ga - GIRDER_HALF >= lo and room(ga, b, y + r2, GIRDER_HALF) then
				y += r2
				girder(f, ga, b, y, dir, theme, k)
				a = ga
				hl = GIRDER_HALF
				justRested = false
				oddLast = true
				continue
			end
		elseif roll < 0.33 then
			-- A pole top: small, a longer hop, a smaller rise.
			local g = 3.4 + hash(seed, k, 12) * 0.9
			local r2 = 1 + hash(seed, k, 13) * 1
			local pa = a + dir * (hl + g + POLE_HALF)
			if pa + POLE_HALF <= hi and pa - POLE_HALF >= lo and room(pa, b, y + r2, POLE_HALF) then
				y += r2
				poleHop(f, pa, b, y, theme, k)
				a = pa
				hl = POLE_HALF
				justRested = false
				oddLast = true
				continue
			end
		elseif roll < 0.43 then
			-- A drop: down a little and a long way across.
			gap = 4 + hash(seed, k, 14) * 0.9
			rise = -(0.8 + hash(seed, k, 15) * 1)
			na = a + dir * (hl + gap + HOP_A / 2)
			if na + HOP_A / 2 > hi or na - HOP_A / 2 < lo or not room(na, b, y + rise, HOP_A / 2) then
				na = a + dir * (hl + 3 + HOP_A / 2)
				rise = 2.4
			end
		elseif roll < 0.53 then
			-- A long flat leap.
			gap = 4.6 + hash(seed, k, 16) * 0.5
			rise = 0.2
			na = a + dir * (hl + gap + HOP_A / 2)
			if na + HOP_A / 2 > hi or na - HOP_A / 2 < lo or not room(na, b, y + rise, HOP_A / 2) then
				na = a + dir * (hl + 3 + HOP_A / 2)
				rise = 2.4
			end
		end
		y += rise
		hopStand(f, na, b, y, theme, k)
		a = na
		hl = HOP_A / 2
		justRested = false
		oddLast = false
	end
	-- Up over the cornice: into the inner band (turning if needed), a hatch step, a caged ladder.
	if b == 2 then
		-- (Ending out on the outer band: a short ladder between the bands, from this stand up to one
		-- on the inner band, well over the inner band's stands below.)
		-- (Off to the side of the hop that brought you out here, not in its way: a ladder right over
		-- that jump got grabbed mid-air, Studio 2026-12-21.)
		-- (After a girder or pole top you came along the band, not out to it: no hop to dodge.)
		if not oddLast then
			a += dir * 2.5
		end
		local tx, tz = facePoint(f, a, (BANDS[1].o1 + BANDS[2].o0) / 2)
		local li = ladder(tx, tz, y, y + 12, faceYaw(f))
		y += 12
		local ri = hopStand(f, a, 1, y, theme, k + 1)
		C.stands[ri].via = "climb"
		C.stands[ri].ladder = li
		hl = HOP_A / 2
	end
	local na = a + dir * (hl + 3.2 + 1.5)
	if na > hi + 3 or na < lo - 3 then
		dir = -dir
		na = a + dir * (hl + 3.2 + 1.5)
	end
	y += 2
	local hx, hz = facePoint(f, na, 6.2)
	stand("HatchStep", hx, hz, y, 3, 2.2, 0.5, faceYaw(f), "#546e7a", "DiamondPlate")
	local tx, tz = facePoint(f, na, 4)
	local ox, oz = dirWorld(f.ou, f.ov)
	local li = ladder(tx, tz, y, y1, math.atan2(ox, oz), "#ffca28", true)
	return li
end

-- A roof deck over a tower mass's roof (what you walk on up there: over client/Horizon's cornice
-- cap, which isn't solid): planks over the roof, a low parapet round it. Returns its stand.
local function roofDeck(m: Mass, hole: Mass?, via: string): number
	local top = m.top + SkyRun.CORNICE_UP
	local x, z = Metro.toWorld(m.u, m.v)
	local ry = YAW
	local w, d = m.w + 6, m.d + 6
	-- The gap between the tower's real roof and the deck, filled solid (2026-12-18, Kegan: "spawn
	-- with no obstructed view"). Horizon's cornice round it isn't solid, so a player stepping in off
	-- a ladder or a fall landed on the real roof under the deck and saw nothing but its grey
	-- underside. Kept inside the cornice (tower + 6; + 3 so no air-con's side shares a face with it),
	-- so from outside nothing changes.
	local fill = top - 1.2 - m.top
	if fill > 0.5 then
		put({ n = "DeckFill", s = "Block", x = x, y = m.top + fill / 2, z = z, w = m.w + 3, h = fill, d = m.d + 3, ry = ry, c = "#8d8f91", m = "Concrete", solid = true })
	end
	-- (Holes: where the next mass up stands, the deck is four strips round it.)
	if hole then
		local u0, u1, v0, v1 = m.u - w / 2, m.u + w / 2, m.v - d / 2, m.v + d / 2
		local hu0, hu1, hv0, hv1 = hole.u - hole.w / 2 - 0.2, hole.u + hole.w / 2 + 0.2, hole.v - hole.d / 2 - 0.2, hole.v + hole.d / 2 + 0.2
		local first: number? = nil
		local strips = {
			{ u0, hu0, v0, v1 },
			{ hu1, u1, v0, v1 },
			{ hu0, hu1, v0, hv0 },
			{ hu0, hu1, hv1, v1 },
		}
		for _, s in strips do
			if s[2] - s[1] > 1 and s[4] - s[3] > 1 then
				local sx, sz = Metro.toWorld((s[1] + s[2]) / 2, (s[3] + s[4]) / 2)
				local i = stand("RoofDeck", sx, sz, top, s[2] - s[1], s[4] - s[3], 1.2, ry, "#8d8f91", "Concrete", via)
				first = first or i
			end
		end
		return first :: number
	end
	return stand("RoofDeck", x, z, top, w, d, 1.2, ry, "#8d8f91", "Concrete", via)
end

-- Rooftop dressing round a deck (fine detail): vents, skylights, a pigeon coop, gravel. Not stands.
local function roofDress(m: Mass, seed: number, keep: { { number } })
	local top = m.top + SkyRun.CORNICE_UP
	for k = 1, 6 do
		local du = (hash(seed, k, 1) - 0.5) * (m.w - 14)
		local dv = (hash(seed, k, 2) - 0.5) * (m.d - 14)
		local clear = true
		for _, p in keep do
			if math.abs(m.u + du - p[1]) < p[3] and math.abs(m.v + dv - p[2]) < p[3] then
				clear = false
			end
		end
		if clear then
			local x, z = Metro.toWorld(m.u + du, m.v + dv)
			local r = hash(seed, k, 3)
			if r < 0.4 then
				put({ n = "Vent", s = "Cylinder", x = x, y = top + 1.5, z = z, w = 3, h = 1.4, d = 1.4, rz = HALF_PI, c = "#9e9e9e", m = "Metal", fine = true })
				put({ n = "VentCap", s = "Cylinder", x = x, y = top + 3.1, z = z, w = 0.4, h = 2.4, d = 2.4, rz = HALF_PI, c = "#757575", m = "Metal", fine = true })
			elseif r < 0.7 then
				put({ n = "Skylight", s = "Block", x = x, y = top + 0.62, z = z, w = 8, h = 1.16, d = 5, ry = YAW, c = "#b3e5fc", m = "Glass", t = 0.35, fine = true })
				put({ n = "SkylightFrame", s = "Block", x = x, y = top + 0.3, z = z, w = 8.6, h = 0.6, d = 5.6, ry = YAW, c = "#546e7a", m = "Metal", fine = true })
			else
				put({ n = "Dish", s = "Cylinder", x = x, y = top + 2.6, z = z, w = 0.4, h = 4, d = 4, ry = YAW + 0.7, rz = 0.5, c = "#eceff1", m = "SmoothPlastic", fine = true })
				put({ n = "DishPost", s = "Block", x = x, y = top + 1.2, z = z, w = 0.4, h = 2.4, d = 0.4, c = "#9e9e9e", m = "Metal", fine = true })
			end
		end
	end
end

-- ---- The Rooftop Run's route ---------------------------------------------------------------------
-- The places along it (filled in by build()): the fire escape's foot, the crow's nest at the top.
SkyRun.FIRE_ESCAPE = { x = 0, y = 0, z = 0 }
SkyRun.WARP = { x = 0, y = 0, z = 0, lx = 0, lz = 0 }
SkyRun.CROWS_NEST = { x = 0, y = 0, z = 0 }
SkyRun.SUMMIT = { x = 0, y = 0, z = 0 }

-- The big tower's real roof (shared/Floors' roof floor of its lift: what client/Lifts builds), as
-- { f = the floor, pieces = Floors.room's pieces in its frame }, or nil if it has none.
local REAL_ROOF: any = nil
local function realRoof(m: Mass): any
	if REAL_ROOF ~= nil then
		return REAL_ROOF or nil
	end
	REAL_ROOF = false
	local Floors = shared("Floors")
	local x, z = Metro.toWorld(m.u, m.v)
	for _, t in Metro.lobbies() do
		local sg = t.segs[#t.segs]
		if math.abs(sg[3] - x) < 1 and math.abs(sg[4] - z) < 1 then
			local fl = Floors.plan(t, t.unit.seed)
			local f = fl[#fl]
			if f and f.kind == "roof" then
				REAL_ROOF = { f = f, pieces = Floors.room(f) }
			end
		end
	end
	return REAL_ROOF or nil
end
SkyRun.realRoof = function(): any
	return REAL_ROOF or nil
end

-- The maintenance gantry over the big tower's roof: from the climb's ladder (li) at the roof's +v
-- face straight in, then across to a square collar round the spire, all at gTop (over the
-- lift's hut, its lamp posts and the terrace's lights), steel posts down to the roof where the
-- roof is clear. Returns the collar's stand.
local function gantry(m: Mass, li: number, gTop: number): number
	local roof = realRoof(m)
	-- (The ladder's u, from its world spot.)
	local L = C.ladders[li]
	local lU = Metro.toCity(L.x, L.z)
	local face = m.v + m.d / 2
	local COL = 8 -- the collar's half size
	local W = 3.2 -- the walkway's width
	local steel, deck = "#37474f", "#546e7a"
	local runs = {}
	-- (Straight in while it meets the collar at all: a dog-leg only a stud long hid inside the first.)
	if math.abs(lU - m.u) <= COL - 0.6 then
		table.insert(runs, { lU, (face + 3 + m.v + COL) / 2, W, face + 3 - (m.v + COL) + 0.4 })
	else
		local s = if lU > m.u then 1 else -1
		table.insert(runs, { lU, (face + 3 + m.v - W / 2) / 2, W, face + 3 - (m.v - W / 2) })
		local u0, u1 = m.u + s * (COL - 0.2), lU + s * W / 2
		table.insert(runs, { (u0 + u1) / 2, m.v, math.abs(u1 - u0), W })
	end
	local first: number? = nil
	for _, r in runs do
		local x, z = Metro.toWorld(r[1], r[2])
		local i = stand("Gantry", x, z, gTop, r[3], r[4], 0.4, YAW, deck, "DiamondPlate", "walk")
		first = first or i
		-- Toe boards and handrails down both long sides.
		local long = r[3] > r[4]
		for _, e in { -1, 1 } do
			local ex, ez = Metro.toWorld(r[1] + (if long then 0 else e * (r[3] / 2 - 0.1)), r[2] + (if long then e * (r[4] / 2 - 0.1) else 0))
			local len = if long then r[3] else r[4]
			put({ n = "GantryRail", s = "Block", x = ex, y = gTop + 3.2, z = ez, w = if long then len else 0.2, h = 0.2, d = if long then 0.2 else len, ry = YAW, c = "#ffca28", m = "Metal" })
			put({ n = "GantryRail", s = "Block", x = ex, y = gTop + 1.7, z = ez, w = if long then len else 0.12, h = 0.12, d = if long then 0.12 else len, ry = YAW, c = "#ffca28", m = "Metal", fine = true })
			put({ n = "ToeBoard", s = "Block", x = ex, y = gTop + 0.25, z = ez, w = if long then len else 0.1, h = 0.5, d = if long then 0.1 else len, ry = YAW, c = steel, m = "Metal", fine = true })
		end
	end
	local cx, cz = Metro.toWorld(m.u, m.v)
	stand("Collar", cx, cz, gTop, COL * 2, COL * 2, 0.6, YAW, deck, "DiamondPlate", "walk")
	-- Posts down to the roof every ~9, where nothing of the roof is near.
	local function clearAt(u: number, v: number): boolean
		if not roof then
			return true
		end
		for _, p in roof.pieces do
			local r = math.sqrt(p.w * p.w + p.d * p.d) / 2 + 1
			if (p.u - (u - m.u)) ^ 2 + (p.v - (v - m.v)) ^ 2 < r * r then
				return false
			end
		end
		return true
	end
	for _, r in runs do
		local long = r[3] > r[4]
		local len = if long then r[3] else r[4]
		local n = math.max(1, math.floor(len / 9))
		for i = 0, n do
			local t = -len / 2 + 1 + (len - 2) * i / n
			for _, e in { -1, 1 } do
				local u = r[1] + (if long then t else e * (r[3] / 2 - 0.4))
				local v = r[2] + (if long then e * (r[4] / 2 - 0.4) else t)
				local inside = math.abs(u - m.u) < m.w / 2 - 1.5 and math.abs(v - m.v) < m.d / 2 - 1.5
				if inside and clearAt(u, v) then
					local px, pz = Metro.toWorld(u, v)
					put({ n = "GantryPost", s = "Block", x = px, y = (m.top + gTop - 0.4) / 2, z = pz, w = 0.5, h = gTop - 0.4 - m.top, d = 0.5, ry = YAW, c = steel, m = "Metal" })
				end
			end
		end
	end
	return first :: number
end

local function buildRooftop()
	local T = massesOf(SkyRun.TALL_SEED) -- base, tier 2, 3, 4, spire
	local N = massesOf(SkyRun.NEXT_SEED)
	assert(#T >= 5 and #N >= 5, "SkyRun: the towers moved")
	-- (N: podium, then the two towers' masses by height: find the podium and the shorter tower.)
	local podium = N[1]
	for _, m in N do
		if m.y0 < podium.y0 + 0.01 and m.w > podium.w then
			podium = m
		end
	end
	-- The shorter tower on the podium (nearer the big one: larger u); its top tier comes later.
	local na: Mass? = nil
	for _, m in N do
		if m.w > 20 and m ~= podium and m.u > podium.u then
			if not na or m.top < (na :: Mass).top then
				na = m
			end
		end
	end
	local nLow = na :: Mass
	local base, t2, t3, t4, spire = T[1], T[2], T[3], T[4], T[5]
	for _, m in T do
		if m.w < 12 then
			spire = m
		end
	end

	-- 1. The fire escape: on the podium's face toward the big tower (+u), at its +v end, clear of
	--    the shops (their units stop ~30 short of the corner).
	local pf: Face = { fu = podium.u + podium.w / 2, fv = podium.v, au = 0, av = 1, ou = 1, ov = 0, a0 = -podium.d / 2, a1 = podium.d / 2 }
	local ea = podium.d / 2 - 15 -- (along the face from its middle: the fire escape's middle)
	local ry = faceYaw(pf)
	local street = Metro.Y + 0.4
	local roofTop = podium.top + SkyRun.CORNICE_UP
	local rust = "#6d4c41"
	-- The fire escape stands off the wall on brackets, clear of the cornice cap (3 out): landings
	-- 6.2 deep at each end (along ea -13..-7 and +7..+13), stairs between them in two bands (the
	-- inner one up from the right, the outer one back up from the left), the top landing level with
	-- the roof deck. Its drop ladder hangs over the dumpster.
	local IN0, IN1, OUT0, OUT1 = 3.3, 6.3, 6.5, 9.5
	local LM, RM = ea - 10, ea + 10 -- the landings' middles (along)
	local levels = { street + 15 }
	local n = math.max(1, math.floor((roofTop - levels[1]) / 13 + 0.5))
	for k = 1, n do
		table.insert(levels, levels[1] + (roofTop - levels[1]) * k / n)
	end
	-- A dumpster on the sidewalk, under the right landing: the way up.
	do
		-- (Out under the landing's front edge, so the drop ladder climbs up in front of the landing
		-- with nothing over you: Studio 2026-12-21, its old hatch caught your head.)
		local DO = 12
		local dx, dz = facePoint(pf, RM, DO)
		-- (Its box on casters, a stud off the ground, its wheels showing under it.)
		stand("Dumpster", dx, dz, street + 4.6, 8, 5, 3.6, ry, "#2e7d32", "Metal", "start")
		local lx, lz = facePoint(pf, RM, DO)
		put({ n = "DumpsterLid", s = "Block", x = lx, y = street + 4.47, z = lz, w = 8.3, h = 0.3, d = 5.3, ry = ry, c = "#1b5e20", m = "Metal" })
		for _, s2 in { -1, 1 } do
			for _, o in { DO - 2, DO + 2 } do
				local wx, wz = facePoint(pf, RM + s2 * 3.4, o)
				put({ n = "DumpsterWheel", s = "Cylinder", x = wx, y = street + 0.5, z = wz, w = 0.5, h = 1, d = 1, ry = ry, c = "#212121", m = "Rubber", fine = true })
			end
		end
		local tx, tz = facePoint(pf, RM, DO + 2.55)
		put({ n = "DumpsterTag", s = "Block", x = tx, y = street + 2.6, z = tz, w = 4, h = 1.2, d = 0.05, ry = ry, c = "#fdd835", m = "SmoothPlastic", text = "NO ROOF ACCESS", tc = "#212121", textFace = faceFront(pf), fine = true })
		SkyRun.FIRE_ESCAPE = { x = dx, y = street, z = dz }
		-- (Where the Warp menu puts you once found: in the alley, facing the dumpster.)
		local wx, wz = facePoint(pf, RM, DO + 8.6)
		SkyRun.WARP = { x = wx, y = street, z = wz, lx = dx, lz = dz }
		for k = 1, 3 do
			local bx, bz = facePoint(pf, RM - 5.5 - k * 1.7, 5 + hash(k, 3) * 3)
			put({ n = "BinBag", s = "Egg", x = bx, y = street + 0.9, z = bz, w = 2, h = 1.8, d = 2, c = "#263238", m = "Plastic", fine = true })
		end
	end
	-- The drop ladder: from 1.2 over the dumpster's lid up to the first landing's edge.
	do
		local lx, lz = facePoint(pf, RM - 2, OUT1 + 1)
		local li = ladder(lx, lz, street + 4.6 + 1.2, levels[1], ry, rust)
		-- (Climbed from the street side, up through a hatch in the landing.)
		local wx, wz = facePoint(pf, RM - 2, 0)
		climbFrom(li, wx, wz)
		local x, z = facePoint(pf, RM, (IN0 + OUT1) / 2)
		local i = stand("FireLanding", x, z, levels[1], 6, OUT1 - IN0, 0.4, ry, rust, "DiamondPlate", "climb")
		C.stands[i].ladder = li
	end
	local function landingDress(a: number, y: number, gap: number?)
		-- Its rail round the outside and the brackets back to the wall. (gap: along, where the drop
		-- ladder comes up through the landing's hatch: the rail stops either side of it.)
		if gap then
			local g0, g1 = gap - 1.6, gap + 1.6
			for _, r in { { a - 3, g0 }, { g1, a + 3 } } do
				if r[2] - r[1] > 0.3 then
					local rx, rz = facePoint(pf, (r[1] + r[2]) / 2, OUT1 - 0.1)
					put({ n = "FireRail", s = "Block", x = rx, y = y + 3, z = rz, w = r[2] - r[1], h = 0.2, d = 0.2, ry = ry, c = rust, m = "Metal" })
				end
			end
			for _, ga in { g0, g1 } do
				local px, pz = facePoint(pf, ga, OUT1 - 0.1)
				put({ n = "FirePost", s = "Block", x = px, y = y + 1.5, z = pz, w = 0.2, h = 3, d = 0.2, ry = ry, c = rust, m = "Metal", fine = true })
			end
		else
			local rx, rz = facePoint(pf, a, OUT1 - 0.1)
			put({ n = "FireRail", s = "Block", x = rx, y = y + 3, z = rz, w = 6, h = 0.2, d = 0.2, ry = ry, c = rust, m = "Metal" })
		end
		for _, s2 in { -1, 1 } do
			local bx, bz = facePoint(pf, a + s2 * 2.8, (IN0 + 0.0) / 2 + 1)
			put({ n = "FireBracket", s = "Block", x = bx, y = y - 0.9, z = bz, w = 0.4, h = 0.4, d = IN0 + 0.4, ry = ry, c = rust, m = "Metal", fine = true })
			local px, pz = facePoint(pf, a + s2 * 2.9, OUT1 - 0.1)
			put({ n = "FirePost", s = "Block", x = px, y = y + 1.5, z = pz, w = 0.2, h = 3, d = 0.2, ry = ry, c = rust, m = "Metal", fine = true })
		end
	end
	landingDress(RM, levels[1], RM - 2)
	for k = 2, #levels do
		local y0, y1 = levels[k - 1], levels[k]
		-- Stairs: from the landing just reached (right on even k-1... alternating) to the other end.
		local fromA = if k % 2 == 0 then RM else LM
		local toA = if k % 2 == 0 then LM else RM
		local s2 = if toA > fromA then 1 else -1
		local o0, o1 = if k % 2 == 0 then IN0 else OUT0, if k % 2 == 0 then IN1 else OUT1
		local runFrom, runTo = fromA + s2 * 3, toA - s2 * 3
		local len = math.abs(runTo - runFrom)
		local steps = math.max(2, math.ceil((y1 - y0) / 0.85))
		local run = len / (steps - 1)
		local rise = (y1 - y0) / steps
		for j = 1, steps - 1 do
			local sa = runFrom + s2 * (j - 0.5) * run
			local x, z = facePoint(pf, sa, (o0 + o1) / 2)
			stand("FireStep", x, z, y0 + j * rise, run + 0.02, o1 - o0, 0.25, ry, rust, "DiamondPlate", "walk")
		end
		local x, z = facePoint(pf, toA, (IN0 + OUT1) / 2)
		stand("FireLanding", x, z, y1, 6, OUT1 - IN0, 0.4, ry, rust, "DiamondPlate", "walk")
		landingDress(toA, y1)
		-- The stair's stringer rail.
		local rx, rz = facePoint(pf, (runFrom + runTo) / 2, if o0 == IN0 then IN1 + 0.05 else OUT1 + 0.05)
		put({ n = "StairRail", s = "Block", x = rx, y = (y0 + y1) / 2 + 3, z = rz, w = len + 1, h = 0.2, d = 0.2, ry = ry, c = rust, m = "Metal", rz = -s2 * math.atan2(y1 - y0, len) })
	end
	-- The top landing is level with the roof deck (the deck reaches 3 out over the cornice): walk on.
	local ta = if #levels % 2 == 0 then LM else RM
	roofDeck(podium, nil, "walk")
	-- Lore: a notice taped by the hatch.
	do
		local x, z = facePoint(pf, ta - 4, -6)
		put({ n = "RoofNote", s = "Block", x = x, y = roofTop + 3.2, z = z, w = 2.4, h = 3, d = 0.1, ry = ry + math.pi, c = "#fff8e1", m = "SmoothPlastic", text = "UP IS THE ONLY WAY. - R.", tc = "#3e2723", font = "hand", textFace = "Front", fine = true })
		local px, pz = facePoint(pf, ta - 4, -5.74)
		put({ n = "NotePost", s = "Block", x = px, y = roofTop + 2, z = pz, w = 0.4, h = 4, d = 0.4, ry = ry, c = "#5d4037", m = "Wood", fine = true })
	end

	-- 2. Across the podium's roof to the shorter tower's face (toward the big one): a few vents
	--    and air-con units as steps, then the billboard climb up its +u face.
	local nf: Face = { fu = nLow.u + nLow.w / 2, fv = nLow.v, au = 0, av = 1, ou = 1, ov = 0, a0 = -nLow.d / 2, a1 = nLow.d / 2 }
	do
		local x, z = facePoint(nf, nLow.d / 2 - 6, 6)
		local i = aircon(x, z, roofTop + 2.6, 6, 5, faceYaw(nf))
		checkpoint(i, "The podium roof", "rooftop")
	end
	faceClimb(nf, #C.stands, nLow.d / 2 - 6, nLow.top + SkyRun.CORNICE_UP, "billboard", 11, { "The billboards", "The neon signs", "High billboards", "Top billboards", "Billboard heights" }, "rooftop")
	-- Its roof: round the top tier.
	local nTier: Mass? = nil
	for _, m in N do
		if m.y0 > nLow.top - 1 and m.y0 < nLow.top + 1 and math.abs(m.u - nLow.u) < 1 then
			nTier = m
		end
	end
	local tier = nTier :: Mass
	roofDeck(nLow, tier, "climb")
	roofDress(nLow, 21, { { tier.u, tier.v, tier.w / 2 + 8 } })
	-- 3. Up its top tier's face (+u) on cradles.
	local tf: Face = { fu = tier.u + tier.w / 2, fv = tier.v, au = 0, av = -1, ou = 1, ov = 0, a0 = -tier.d / 2, a1 = tier.d / 2 }
	do
		local x, z = facePoint(tf, -tier.d / 2 + 8, 7)
		local i = aircon(x, z, nLow.top + SkyRun.CORNICE_UP + 2.6, 5, 5, faceYaw(tf), "walk")
		checkpoint(i, "Over the billboards", "rooftop")
	end
	faceClimb(tf, #C.stands, -tier.d / 2 + 8, tier.top + SkyRun.CORNICE_UP, "cradle", 12, { "The tier cradles" }, "rooftop")
	roofDeck(tier, nil, "climb")
	roofDress(tier, 22, { { tier.u + tier.w / 2 - 6, tier.v + tier.d / 2 - 6, 14 } })

	-- 4. The crane: on the big tower's first roof, its jib out over the street to this roof. Up a
	--    water tank and a ladder to the jib's tip; walk the jib; down the mast's ladder.
	local tTop = tier.top + SkyRun.CORNICE_UP
	local baseTop = base.top + SkyRun.CORNICE_UP
	local mastU = t2.u + t2.w / 2 - 22
	local mastV = t2.v + t2.d / 2 + 20 -- (out past the scaffold's bands under the jib)
	local jibY = math.max(tTop, baseTop) + 34
	local tipU = tier.u + tier.w / 2 - 10
	do
		-- A water tank on the tier's roof under the jib's tip, a ladder up it, its lid by the jib.
		-- (The tank a stud back from the jib's end, so its ladder up to the jib stands at that end:
		-- climbed straight on it carries you onto the walkway, nothing over you. Studio, 2026-12-21:
		-- beside the jib your head met it.)
		local tankU = tipU - 7
		local wx, wz = Metro.toWorld(tankU, mastV)
		waterTank(wx, wz, jibY - 16, 5, "hop")
		-- (From the deck: up a ladder on the tank's side.)
		local lx, lz = Metro.toWorld(tankU + 5.9, mastV)
		local li = ladder(lx, lz, tTop, jibY - 16, cityYaw(0, 1))
		C.stands[#C.stands].via = "climb"
		C.stands[#C.stands].ladder = li
		-- Then a ladder from the lid up to the jib's walkway, at the tip.
		local jx, jz = Metro.toWorld(tipU - 8, mastV)
		local li2 = ladder(jx, jz, jibY - 16, jibY, cityYaw(0, 1))
		local tx0, tz0 = Metro.toWorld(tipU, mastV)
		climbFrom(li2, tx0, tz0)
		-- The jib: a lattice girder with a walkway on top (the stand), its tip over the tank.
		local len = mastU - (tipU - 6)
		local cx, cz = Metro.toWorld((mastU + tipU - 6) / 2, mastV)
		local ji = stand("JibWalk", cx, cz, jibY, len + 2, 2.8, 0.4, cityYaw(1, 0), "#ffc107", "DiamondPlate", "climb")
		C.stands[ji].ladder = li2
		put({ n = "Jib", s = "Block", x = cx, y = jibY - 3, z = cz, w = len, h = 5.2, d = 3.6, ry = cityYaw(1, 0), c = "#ffb300", m = "Metal", t = 0.6 })
		local k = 0
		local u = tipU - 6
		while u < mastU do
			for _, s in { -1, 1 } do
				local bx, bz = Metro.toWorld(u + 2, mastV + s * 1.7)
				put({ n = "JibBrace", s = "Block", x = bx, y = jibY - 3, z = bz, w = 0.35, h = 5.6, d = 0.35, ry = cityYaw(1, 0), rz = 0.7 * (if k % 2 == 0 then 1 else -1), c = "#ff8f00", m = "Metal", fine = true })
			end
			u += 4
			k += 1
		end
		-- Handrails along both sides of the walkway.
		for _, s in { -1, 1 } do
			local rx, rz = Metro.toWorld((mastU + tipU - 6) / 2, mastV + s * 1.35)
			put({ n = "JibRail", s = "Block", x = rx, y = jibY + 2.4, z = rz, w = len, h = 0.18, d = 0.18, ry = cityYaw(1, 0), c = "#ffeb3b", m = "Metal" })
		end
		-- The mast: a lattice tower from the big tower's roof deck to the jib, its ladder inside.
		local mx, mz = Metro.toWorld(mastU, mastV)
		put({ n = "Mast", s = "Block", x = mx, y = (baseTop + jibY) / 2 - 2, z = mz, w = 6, h = jibY - baseTop - 4, d = 6, ry = YAW, c = "#ffb300", m = "Metal", t = 0.55 })
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			local px, pz = Metro.toWorld(mastU + c[1] * 2.8, mastV + c[2] * 2.8)
			put({ n = "MastLeg", s = "Block", x = px, y = (baseTop + jibY) / 2 - 2, z = pz, w = 0.6, h = jibY - baseTop - 4, d = 0.6, ry = YAW, c = "#ff8f00", m = "Metal" })
		end
		-- The cab over the mast, the counter-jib and its concrete blocks behind.
		put({ n = "Cab", s = "Block", x = mx, y = jibY + 3.5, z = mz, w = 6, h = 6, d = 6, ry = YAW, c = "#ffca28", m = "Metal" })
		local gx, gz = Metro.toWorld(mastU - 3.05, mastV)
		put({ n = "CabGlass", s = "Block", x = gx, y = jibY + 4.2, z = gz, w = 0.1, h = 3, d = 5, ry = YAW, c = "#80deea", m = "Glass", t = 0.3 })
		local apex = jibY + 18
		put({ n = "Apex", s = "Block", x = mx, y = (jibY + 6.5 + apex) / 2, z = mz, w = 2, h = apex - jibY - 6.5, d = 2, ry = YAW, c = "#ff8f00", m = "Metal" })
		local ux, uz = Metro.toWorld(mastU + 18, mastV)
		put({ n = "CounterJib", s = "Block", x = ux, y = jibY - 1, z = uz, w = 30, h = 2.4, d = 3, ry = YAW, c = "#ffb300", m = "Metal" })
		local wx2, wz2 = Metro.toWorld(mastU + 29, mastV)
		put({ n = "Counterweight", s = "Block", x = wx2, y = jibY - 5, z = wz2, w = 7, h = 7, d = 5, ry = YAW, c = "#9e9e9e", m = "Concrete" })
		-- Tie bars from the apex out to the jib and the counter-jib.
		for _, e in { { tipU + 20, jibY + 2 }, { mastU + 30, jibY + 1 } } do
			local du = e[1] - mastU
			local dy = e[2] - apex
			local l = math.sqrt(du * du + dy * dy)
			local bx, bz = Metro.toWorld(mastU + du / 2, mastV)
			put({ n = "Tie", s = "Block", x = bx, y = apex + dy / 2, z = bz, w = l, h = 0.25, d = 0.25, ry = cityYaw(1, 0), rz = math.atan2(-dy, du) * -1, c = "#455a64", m = "Metal", fine = true })
		end
		-- The hook hanging off the jib's middle.
		local hx, hz = Metro.toWorld((mastU + tipU) / 2 - 10, mastV)
		put({ n = "HookCable", s = "Block", x = hx, y = jibY - 15, z = hz, w = 0.2, h = 20, d = 0.2, c = "#263238", m = "Metal", fine = true })
		put({ n = "Hook", s = "Block", x = hx, y = jibY - 26, z = hz, w = 2, h = 2.6, d = 1.2, c = "#ffeb3b", m = "Metal" })
		-- Down: the mast's ladder (its side toward +v), from the jib to a landing on the roof.
		local dx, dz = Metro.toWorld(mastU, mastV + 4.2)
		local mox, moz = dirWorld(0, 1)
		local di = ladder(dx, dz, baseTop, jibY, math.atan2(mox, moz), "#ffca28", true)
		-- (The walk off the jib onto the ladder at its top: a little landing by the mast.)
		local lx2, lz2 = Metro.toWorld(mastU, mastV + 2.6)
		stand("MastLanding", lx2, lz2, jibY, 4, 3.6, 0.4, YAW, "#ffc107", "DiamondPlate", "walk")
		local deck = roofDeck(base, t2, "climb")
		C.stands[deck].ladder = di
		C.stands[deck].down = true
		local cx2, cz2 = Metro.toWorld(mastU - 10, mastV + 8)
		aircon(cx2, cz2, baseTop + 2.4, 6, 5, YAW, "hop")
	end
	-- 5. The big tower's second tier: a builders' scaffold up its +v face.
	-- (Its +u end, under the crane's mast, is left to the crane.)
	local f2: Face = { fu = t2.u, fv = t2.v + t2.d / 2, au = -1, av = 0, ou = 0, ov = 1, a0 = -t2.w / 2 + 34, a1 = t2.w / 2 }
	do
		local x, z = facePoint(f2, t2.w / 2 - 30, 9)
		local i = aircon(x, z, baseTop + 2.4, 6, 5, faceYaw(f2), "hop")
		checkpoint(i, "Across the crane", "rooftop")
	end
	roofDress(base, 23, { { mastU, mastV, 26 }, { t2.u, t2.v, t2.w / 2 + 12 } })
	faceClimb(f2, #C.stands, t2.w / 2 - 30, t2.top + SkyRun.CORNICE_UP, "scaffold", 13, { "The scaffold", "High scaffold", "Top of the scaffold", "Scaffold heights" }, "rooftop")
	roofDeck(t2, t3, "climb")
	-- 6. Tier three: the window cleaners' cradles up its +u face.
	local f3: Face = { fu = t3.u + t3.w / 2, fv = t3.v, au = 0, av = 1, ou = 1, ov = 0, a0 = -t3.d / 2, a1 = t3.d / 2 }
	do
		local x, z = facePoint(f3, -t3.d / 2 + 10, 8)
		local i = aircon(x, z, t2.top + SkyRun.CORNICE_UP + 2.4, 6, 5, faceYaw(f3), "hop")
		checkpoint(i, "The cradles", "rooftop")
	end
	faceClimb(f3, #C.stands, -t3.d / 2 + 10, t3.top + SkyRun.CORNICE_UP, "cradle", 14, { "The window cradles", "High cradles" }, "rooftop")
	roofDeck(t3, t4, "climb")
	-- 7. Tier four: the giant screen's frame up its +v face.
	local f4: Face = { fu = t4.u, fv = t4.v + t4.d / 2, au = 1, av = 0, ou = 0, ov = 1, a0 = -t4.w / 2, a1 = t4.w / 2 }
	do
		local x, z = facePoint(f4, -t4.w / 2 + 8, 8)
		local i = aircon(x, z, t3.top + SkyRun.CORNICE_UP + 2.4, 6, 5, faceYaw(f4), "hop")
		checkpoint(i, "The big screen", "rooftop")
	end
	-- Its roof is a real one (shared/Rooftops: the lift's hut, a terrace, the plant, a glass guard
	-- round the edge with an unseen wall over it), so the climb doesn't land on it: it goes up past
	-- the guard to a maintenance gantry high over the terrace, in to a collar round the spire over
	-- the lift's hut.
	local gTop = t4.top + SkyRun.GANTRY_UP
	local topLadder = faceClimb(f4, #C.stands, -t4.w / 2 + 8, gTop, "screen", 15, { "The screen gantry", "High gantry" }, "rooftop")
	gantry(t4, topLadder, gTop)
	-- 8. The spire: a spiral of maintenance platforms round it, ladders between, to the crow's nest.
	local sx, sz = Metro.toWorld(spire.u, spire.v)
	local sTop = spire.top
	local y = gTop
	local ang = 0.6
	local k = 5 -- (its first: a ladder up from the collar)
	-- A platform out past a spire step at ang (r 10.8 to 16.6, level with it), on an arm.
	-- (9 across: you step out onto it to one side of the ladder, at FOOT_T across, and come round
	-- to face it from the outside; walking straight out from the step you'd meet it from the wrong
	-- side, under the ring.)
	local FOOT_T = 2.5
	local function spirePoint(at: number, r: number, t: number): (number, number)
		return sx + math.cos(at) * r - math.sin(at) * t, sz + math.sin(at) * r + math.cos(at) * t
	end
	local function spireFoot(at: number, top: number)
		local fx, fz = sx + math.cos(at) * 13.7, sz + math.sin(at) * 13.7
		stand("SpireFoot", fx, fz, top, 5.8, 9, 0.6, yawOf(math.cos(at), math.sin(at)), "#78909c", "DiamondPlate", "walk")
		local bx, bz = sx + math.cos(at) * 10, sz + math.sin(at) * 10
		put({ n = "SpireArm", s = "Block", x = bx, y = top - 0.9, z = bz, w = 12, h = 0.5, d = 0.5, ry = yawOf(math.cos(at), math.sin(at)), c = "#455a64", m = "Metal" })
		-- (A rail round its outer end.)
		local rx, rz = sx + math.cos(at) * 16.5, sz + math.sin(at) * 16.5
		put({ n = "FootRail", s = "Block", x = rx, y = top + 2.4, z = rz, w = 0.2, h = 0.2, d = 9, ry = yawOf(math.cos(at), math.sin(at)), c = "#ffca28", m = "Metal", fine = true })
	end
	while y < sTop - 16 do
		k += 1
		local r = 8.5
		ang += 1.15
		local up = 3 + hash(16, k) * 0.8
		if k % 6 == 0 then
			-- A ladder straight up the spire's side to the next ring.
			local cl = math.min(18, sTop - 12 - y)
			if cl > 6 then
				-- (From the last step: the ladder by it, the ring right over it.)
				ang -= 1.15
				-- (From the last step out onto a little platform past it, the ladder at its inner end
				-- climbed facing the spire, the ring right over the ladder's far side: up it straight
				-- on and you step onto the ring. Studio, 2026-12-21: the old hatch through the ring
				-- was too tight for an avatar.)
				spireFoot(ang, y)
				local lx, lz = spirePoint(ang, 11.8, FOOT_T)
				local li = ladder(lx, lz, y, y + cl, yawOf(-math.sin(ang), math.cos(ang)))
				local cx0, cz0 = spirePoint(ang, 0, FOOT_T)
				climbFrom(li, cx0, cz0)
				y += cl
				local px, pz = spirePoint(ang, 8.2, FOOT_T)
				local i = stand("SpireRing", px, pz, y, 5, 5, 0.6, yawOf(math.cos(ang), math.sin(ang)), "#90a4ae", "DiamondPlate", "climb")
				C.stands[i].ladder = li
				continue
			end
		end
		y += up
		local px, pz = sx + math.cos(ang) * r, sz + math.sin(ang) * r
		stand("SpireStep", px, pz, y, 4.6, 4.2, 0.6, yawOf(math.cos(ang), math.sin(ang)), "#78909c", "DiamondPlate")
		local bx, bz = sx + math.cos(ang) * 5.2, sz + math.sin(ang) * 5.2
		put({ n = "SpireArm", s = "Block", x = bx, y = y - 0.8, z = bz, w = 3.6, h = 0.6, d = 0.6, ry = yawOf(math.cos(ang), math.sin(ang)), c = "#455a64", m = "Metal" })
		if k == 14 then
			checkpoint(#C.stands, "The spire", "rooftop")
		end
	end
	-- The crow's nest: a ring platform round the spire's top, railed, a beacon on top.
	local nestY = sTop + 1
	-- Its last step up: round to the middle of one of the nest's sides (it's square), out onto a
	-- platform past the step, and up a ladder there in front of the nest's edge, straight on onto
	-- it (Studio, 2026-12-21: the old ladder stood off the side of its ledge, under the nest).
	local axis = -YAW -- (a side's normal, as an angle like ang)
	local want = ang + 1.15
	local side = axis + math.floor((want - axis) / HALF_PI + 0.5) * HALF_PI
	local dA = side - ang
	local steps = math.max(1, math.ceil(dA / 1.15))
	for j = 1, steps do
		-- (Level: the nest's floor is close over these, no room to jump up under it.)
		local at = ang + dA * j / steps
		local px, pz = sx + math.cos(at) * 8.5, sz + math.sin(at) * 8.5
		stand("SpireStep", px, pz, y, 4.6, 4.2, 0.6, yawOf(math.cos(at), math.sin(at)), "#78909c", "DiamondPlate")
		local bx, bz = sx + math.cos(at) * 5.2, sz + math.sin(at) * 5.2
		put({ n = "SpireArm", s = "Block", x = bx, y = y - 0.8, z = bz, w = 3.6, h = 0.6, d = 0.6, ry = yawOf(math.cos(at), math.sin(at)), c = "#455a64", m = "Metal" })
	end
	ang = side
	spireFoot(ang, y)
	local nlx, nlz = spirePoint(ang, 12, FOOT_T)
	local li = ladder(nlx, nlz, y, nestY, yawOf(-math.sin(ang), math.cos(ang)))
	local ncx, ncz = spirePoint(ang, 0, FOOT_T)
	climbFrom(li, ncx, ncz)
	local nest = stand("CrowsNest", sx, sz, nestY, 22, 22, 1, YAW, "#546e7a", "DiamondPlate", "climb")
	C.stands[nest].ladder = li
	C.stands[nest].tag = "nest"
	local uxw, uzw = math.cos(YAW), -math.sin(YAW) -- (city u and v, in the world)
	local vxw, vzw = math.sin(YAW), math.cos(YAW)
	for _, s in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local rx, rz = Metro.toWorld(spire.u + s[1] * 10.8, spire.v + s[2] * 10.8)
		-- (A rail runs along v on a +-u side, along u on a +-v side; open where the ladder comes up.)
		local ax, az = if s[1] ~= 0 then vxw else uxw, if s[1] ~= 0 then vzw else uzw
		local t = (nlx - rx) * ax + (nlz - rz) * az
		local off = ((nlx - rx) * (if s[1] ~= 0 then uxw else vxw) + (nlz - rz) * (if s[1] ~= 0 then uzw else vzw))
		local spans = { { -11, 11 } }
		if math.abs(off) < 2.5 then
			spans = { { -11, t - 1.8 }, { t + 1.8, 11 } }
		end
		for _, sp in spans do
			if sp[2] - sp[1] > 0.3 then
				local m = (sp[1] + sp[2]) / 2
				local len = sp[2] - sp[1]
				put({ n = "NestRail", s = "Block", x = rx + ax * m, y = nestY + 2.2, z = rz + az * m, w = if s[1] ~= 0 then 0.25 else len, h = 0.25, d = if s[1] ~= 0 then len else 0.25, ry = YAW, c = "#ffca28", m = "Metal" })
			end
		end
	end
	-- (Rail posts at the corners and halfway along each side.)
	for _, c in { { -1, -1 }, { 0, -1 }, { 1, -1 }, { 1, 0 }, { 1, 1 }, { 0, 1 }, { -1, 1 }, { -1, 0 } } do
		local px, pz = Metro.toWorld(spire.u + c[1] * 10.8, spire.v + c[2] * 10.8)
		put({ n = "NestPost", s = "Block", x = px, y = nestY + 1.15, z = pz, w = 0.3, h = 2.3, d = 0.3, ry = YAW, c = "#ffca28", m = "Metal" })
	end
	-- The beacon, on a mast at the nest's back corner (clear of the checkpoint in the middle).
	local mx, mz = Metro.toWorld(spire.u - 9.6, spire.v - 9.6)
	put({ n = "Beacon", s = "Ball", x = mx, y = nestY + 9, z = mz, w = 2.2, h = 2.2, d = 2.2, c = "#ff1744", m = "Neon", light = { range = 18, brightness = 1.4, colour = "#ff1744" } })
	put({ n = "BeaconMast", s = "Cylinder", x = mx, y = nestY + 4, z = mz, w = 8, h = 0.8, d = 0.8, rz = HALF_PI, c = "#37474f", m = "Metal" })
	SkyRun.CROWS_NEST = { x = sx, y = nestY, z = sz }
	checkpoint(nest, "The crow's nest", "rooftop")
end

-- ---- The Sky Climb ------------------------------------------------------------------------------
-- Giant floating things from the game's own models (shared/Models/Catalog), zone by zone. Each model
-- stands you on an invisible box over its roof (client/SkyRun: its "Hit"), worked out here from its
-- parts: the top of its big parts (signs and chimneys left out), over their footprint, a little in.

-- A model's landing box at scale 1 (in its own frame): { x, z (its middle), w, d, top }, and its
-- whole box { x0, x1, y0, y1, z0, z1 }.
local PROFILES: { [string]: any } = {}
local function profile(name: string): any
	if PROFILES[name] then
		return PROFILES[name]
	end
	local parts = catalog().MODELS[name]
	assert(parts, `SkyRun: no model {name}`)
	local boxes = {}
	local X0, X1, Y0, Y1, Z0, Z1 = math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge
	for _, p in parts do
		local x, y, z, qx, qy, qz, qw, sx, sy, sz = p[2], p[3], p[4], p[5], p[6], p[7], p[8], p[9], p[10], p[11]
		local r00, r01, r02 = 1 - 2 * (qy * qy + qz * qz), 2 * (qx * qy - qz * qw), 2 * (qx * qz + qy * qw)
		local r10, r11, r12 = 2 * (qx * qy + qz * qw), 1 - 2 * (qx * qx + qz * qz), 2 * (qy * qz - qx * qw)
		local r20, r21, r22 = 2 * (qx * qz - qy * qw), 2 * (qy * qz + qx * qw), 1 - 2 * (qx * qx + qy * qy)
		local hx = (math.abs(r00) * sx + math.abs(r01) * sy + math.abs(r02) * sz) / 2
		local hy = (math.abs(r10) * sx + math.abs(r11) * sy + math.abs(r12) * sz) / 2
		local hz = (math.abs(r20) * sx + math.abs(r21) * sy + math.abs(r22) * sz) / 2
		table.insert(boxes, { x - hx, x + hx, y - hy, y + hy, z - hz, z + hz })
		X0, X1 = math.min(X0, x - hx), math.max(X1, x + hx)
		Y0, Y1 = math.min(Y0, y - hy), math.max(Y1, y + hy)
		Z0, Z1 = math.min(Z0, z - hz), math.max(Z1, z + hz)
	end
	local area = (X1 - X0) * (Z1 - Z0)
	local roof = -math.huge
	for _, b in boxes do
		if (b[2] - b[1]) * (b[6] - b[5]) >= area * 0.12 then
			roof = math.max(roof, b[4])
		end
	end
	local u0, u1, w0, w1 = math.huge, -math.huge, math.huge, -math.huge
	for _, b in boxes do
		if (b[2] - b[1]) * (b[6] - b[5]) >= area * 0.12 and b[4] >= roof - 0.8 then
			u0, u1, w0, w1 = math.min(u0, b[1]), math.max(u1, b[2]), math.min(w0, b[5]), math.max(w1, b[6])
		end
	end
	local pr = {
		top = roof,
		x = (u0 + u1) / 2,
		z = (w0 + w1) / 2,
		w = (u1 - u0) * 0.8,
		d = (w1 - w0) * 0.8,
		box = { X0, X1, Y0, Y1, Z0, Z1 },
		boxes = boxes,
	}
	-- (Something standing up off the roof over where you'd land, like a sign or a giant cone: the
	-- landing box is cut back to the bigger side clear of it; too little left, no good to land on.)
	local lx0, lx1, lz0, lz1 = pr.x - pr.w / 2, pr.x + pr.w / 2, pr.z - pr.d / 2, pr.z + pr.d / 2
	for _, b in boxes do
		if b[3] >= roof - 0.3 and b[4] > roof + 0.3 and b[1] < lx1 and b[2] > lx0 and b[5] < lz1 and b[6] > lz0 then
			-- (The four ways to keep clear of it, by what's left; the biggest one wins.)
			local best, cut = -1, nil
			for _, c in { { lx0, b[1] - 0.6, lz0, lz1 }, { b[2] + 0.6, lx1, lz0, lz1 }, { lx0, lx1, lz0, b[5] - 0.6 }, { lx0, lx1, b[6] + 0.6, lz1 } } do
				local a = math.max(0, c[2] - c[1]) * math.max(0, c[4] - c[3])
				if a > best then
					best, cut = a, c
				end
			end
			lx0, lx1, lz0, lz1 = cut[1], cut[2], cut[3], cut[4]
		end
	end
	pr.x, pr.z, pr.w, pr.d = (lx0 + lx1) / 2, (lz0 + lz1) / 2, math.max(0, lx1 - lx0), math.max(0, lz1 - lz0)
	pr.blocked = pr.w < 3.5 or pr.d < 3.5
	PROFILES[name] = pr
	return pr
end
SkyRun.profile = profile

-- Cars land you on their roof: the middle of the body, not over the hood.
local CAR_ROOF = { w = 0.66, d = 0.36 }

-- The zones, bottom to top: their models (name, scale; "car:" picks a car painted from its own
-- colours) and the sky's look there (client/SkyRun).
type Zone = { id: string, name: string, top: number, pool: { { any } }, cloud: string, sky: string, deco: string }
SkyRun.ZONES = {
	{
		id = "rush",
		name = "RUSH HOUR",
		top = 2450,
		pool = {
			{ "car:civic", 2.6 }, { "car:charger", 2.4 }, { "car:courier", 2.2 }, { "car:hauler", 2 }, { "car:schoolbus", 2 },
			{ "car:cruiser", 2.4 }, { "car:fireline", 2.2 }, { "car:camper", 2.4 }, { "car:pip", 2.8 }, { "car:keibox", 2.8 },
			{ "busstop@1", 1.4 }, { "hotdog@1", 1.6 }, { "car:tusker", 2.2 }, { "gas@1", 0.9 }, { "tires@1", 1 },
			{ "trailer@1", 1 }, { "tacos@1", 1.4 }, { "wraps@1", 1.4 }, { "muffler@1", 0.9 }, { "parts@1", 0.9 },
		},
		cloud = "#eef3f8",
		sky = "#9fd3ff",
		deco = "cones",
	},
	{
		id = "town",
		name = "CLOUD TOWN",
		top = 3050,
		pool = {
			{ "pizza@1", 0.9 }, { "donut@1", 0.9 }, { "burger@1", 0.9 }, { "icecream@1", 0.9 }, { "coffee@1", 0.9 },
			{ "laundry@1", 0.9 }, { "lube@1", 0.9 }, { "arcade@1", 0.9 }, { "fountain@1", 1.2 }, { "gazebo@1", 1 },
			{ "bench@1", 1.6 }, { "hedge@1", 1.4 }, { "court@1", 0.9 }, { "bungalow@1", 0.9 }, { "cottage@1", 0.9 },
			{ "townhouse@1", 0.9 }, { "diner@1", 0.9 }, { "postoffice@1", 0.9 }, { "vet@1", 0.9 }, { "picnic@1", 1.6 },
			{ "koi@1", 1.2 }, { "tennis@1", 0.9 },
		},
		cloud = "#ffffff",
		sky = "#8ecbff",
		deco = "clouds",
	},
	{
		id = "fair",
		name = "FUNFAIR DRIFT",
		top = 3650,
		pool = {
			{ "fly:balloon:1", 1.3 }, { "fly:balloon:2", 1.3 }, { "fly:balloon:3", 1.3 }, { "fly:balloon:4", 1.3 },
			{ "minigolf@1", 0.8 }, { "playground@1", 0.8 }, { "hotdog@1", 1.6 }, { "icecream@1", 0.9 }, { "car:bug", 2.8 }, { "car:buggy", 2.6 },
			{ "funfair@1", 0.8 }, { "bowling@1", 0.9 }, { "skatepark@1", 0.8 }, { "pool@1", 0.8 }, { "pumpkins@1", 1.4 }, { "jacklamp@1", 1.4 },
		},
		cloud = "#fff3fb",
		sky = "#b5c8ff",
		deco = "lights",
	},
	{
		id = "storm",
		name = "STORM FRONT",
		top = 4250,
		pool = {
			{ "fly:blimp", 1.3 }, { "fly:heli", 1.4 }, { "fly:plane:1", 1.5 }, { "fly:plane:2", 1.5 }, { "fly:plane:3", 1.5 },
			{ "billboard@1", 1.2 }, { "car:tusker", 2.2 }, { "car:crusher", 2.2 }, { "helipad@1", 0.9 }, { "haunted@1", 0.8 },
			{ "junkyard@1", 0.8 }, { "graves@1", 1.2 }, { "firehouse@1", 0.8 }, { "deadtree@1", 1.3 },
		},
		cloud = "#7d8591",
		sky = "#55606e",
		deco = "storm",
	},
	{
		id = "space",
		name = "EDGE OF SPACE",
		top = 4850,
		pool = {
			{ "car:orbita", 2.6 }, { "car:singularity", 2.6 }, { "car:voidmonarch", 2.4 }, { "car:hover", 2.6 }, { "car:prism", 2.6 },
			{ "car:paradox", 2.6 }, { "car:nightwing", 2.6 }, { "car:jetsetter", 2.6 }, { "fly:rocket", 1.5 },
			{ "dynolab@1", 0.8 }, { "racefab@1", 0.8 }, { "helipad@1", 0.9 },
		},
		cloud = "#1b2340",
		sky = "#0b1030",
		deco = "stars",
	},
} :: { Zone }
SkyRun.SUMMIT_Y = 4980

local function modelName(n: string): string
	if string.sub(n, 1, 4) == "car:" then
		return string.sub(n, 5)
	end
	return n
end
local function isCar(n: string): boolean
	return string.sub(n, 1, 4) == "car:"
end

-- A model's landing box at a scale and yaw, its middle at (x, z), top at `top`: where its origin
-- goes, and its stand.
local function placeModel(n: string, scale: number, x: number, z: number, top: number, ry: number, paint: string?, zone: string, grow: any?): number
	local name = modelName(n)
	local pr = profile(name)
	local w, d, ox, oz = pr.w, pr.d, pr.x, pr.z
	local roof = pr.top
	if isCar(n) then
		local b = pr.box
		w, d = (b[2] - b[1]) * CAR_ROOF.w, (b[6] - b[5]) * CAR_ROOF.d
		ox, oz = (b[1] + b[2]) / 2, (b[5] + b[6]) / 2
		roof = b[4]
	end
	-- (The model's origin, so its landing box's middle lands on (x, z).)
	local ax, az = along(0, 0, ry, ox * scale, oz * scale)
	local mx, mz = x - ax, z - az
	local my = top - roof * scale
	-- Its landing box (invisible: the model is what's seen), grown out over the roof's edge
	-- toward the way in (`grow`, from approach()).
	local hx, hz, hw, hd = x, z, w * scale, d * scale
	if grow and grow.by > 0 then
		hx, hz = x - grow.ax * grow.by / 2, z - grow.az * grow.by / 2
		if grow.onX then
			hw += grow.by
		else
			hd += grow.by
		end
	end
	local p = put({ n = "Hit", s = "Block", x = hx, y = top - 1, z = hz, w = hw, h = 2, d = hd, ry = ry, c = "#ffffff", solid = true, t = 1 })
	table.insert(C.stands, { x = hx, z = hz, top = top, w = hw, d = hd, ry = ry, via = "hop" })
	local si = #C.stands
	p.stand = si
	table.insert(C.models, { name = name, x = mx, y = my, z = mz, yaw = ry, scale = scale, paint = paint, stand = si, zone = zone, car = isCar(n) })
	return si
end

-- A model's whole box in the world (axis-aligned, conservative), for keeping things apart.
local function modelAABB(m: { [string]: any }): { number }
	local b = profile(m.name).box
	local s = m.scale
	local c, sn = math.cos(m.yaw), math.sin(m.yaw)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, px in { b[1], b[2] } do
		for _, pz in { b[5], b[6] } do
			-- (Its own x along (cos, -sin), z along (sin, cos).)
			local wx = m.x + (px * c + pz * sn) * s
			local wz = m.z + (-px * sn + pz * c) * s
			x0, x1, z0, z1 = math.min(x0, wx), math.max(x1, wx), math.min(z0, wz), math.max(z1, wz)
		end
	end
	return { x0, x1, m.y + b[3] * s, m.y + b[4] * s, z0, z1 }
end
SkyRun.modelAABB = modelAABB

-- A cartoon cumulus (not solid) `size` across, its flat underside at about y: a wide flat base and
-- round domes heaped along it, the biggest in the middle, the base a shade greyer than the tops
-- the way a real cloud's underside is. Phones and low graphics get the base and the big dome.
-- (It used to be four loose stretched balls: from below they read as a scatter of blobs.)
local function cloud(x: number, y: number, z: number, size: number, colour: string, seed: number)
	local ry = hash(seed, 7) * math.pi
	local baseH = size * 0.2
	put({ n = "Cloud", s = "Egg", x = x, y = y + baseH / 2, z = z, w = size, h = baseH, d = size * 0.62, ry = ry, c = shade(colour, 0.95), m = "SmoothPlastic", t = 0.06, cloud = true })
	-- The domes along its length: (where along, how big) for the middle one and those either side.
	local domes = { { 0, 0.42 }, { -0.27, 0.3 }, { 0.27, 0.32 }, { -0.42, 0.2 }, { 0.43, 0.19 } }
	for k, dm in domes do
		local r = size * dm[2] * (0.9 + 0.2 * hash(seed, k, 8)) / 2
		local o = (hash(seed, k, 9) - 0.5) * size * 0.14
		local dx, dz = along(x, z, ry, dm[1] * size, o)
		local cy = y + baseH * 0.55 + r * 0.45
		put({ n = "CloudPuff", s = "Egg", x = dx, y = cy, z = dz, w = r * 2, h = r * 1.8, d = r * 2, ry = ry, c = colour, m = "SmoothPlastic", t = 0.06, cloud = true, fine = k > 1 })
	end
end

-- A cloud island under a building: a puffy solid slab (the building stands on it) with puffs.
local function cloudPad(x: number, z: number, top: number, w: number, d: number, ry: number, colour: string, seed: number)
	put({ n = "CloudPad", s = "Egg", x = x, y = top - 3, z = z, w = w * 1.25, h = 7, d = d * 1.25, ry = ry, c = colour, m = "SmoothPlastic" })
	-- (Puffs heaped under it, their tops kept below the pad's so none come up through the building.)
	cloud(x, top - 8 - math.max(w, d) * 1.1 * 0.45, z, math.max(w, d) * 1.1, colour, seed)
end

-- Traffic cones on a stand's top (Rush Hour dressing).
local function cones(si: number, seed: number)
	local s = C.stands[si]
	for k = 1, 2 do
		local a, o = (hash(seed, k) - 0.5) * s.w * 0.7, (hash(seed, k, 2) - 0.5) * s.d * 0.7
		local x, z = along(s.x, s.z, s.ry, a, o)
		put({ n = "Cone", s = "Block", x = x, y = s.top + 0.1, z = z, w = 1.6, h = 0.2, d = 1.6, c = "#212121", m = "Rubber", fine = true })
		put({ n = "ConeBody", s = "Cylinder", x = x, y = s.top + 1.3, z = z, w = 2.2, h = 0.9, d = 0.9, rz = HALF_PI, c = "#ff6d00", m = "SmoothPlastic", fine = true })
		put({ n = "ConeStripe", s = "Cylinder", x = x, y = s.top + 1.5, z = z, w = 0.4, h = 0.95, d = 0.95, rz = HALF_PI, c = "#ffffff", m = "SmoothPlastic", fine = true })
	end
end

-- Hop stones between models: themed small things (a road slab, a cloud puff, a crate, a girder).
local function stepStone(zone: string, x: number, z: number, top: number, ry: number, seed: number): number
	if zone == "rush" then
		-- A slab of road with its lane line (a broken overpass piece).
		local i = stand("RoadSlab", x, z, top, 8, 6, 2.2, ry, "#3c3f43", "Asphalt")
		put({ n = "LaneLine", s = "Block", x = x, y = top + 0.03, z = z, w = 5, h = 0.05, d = 0.4, ry = ry, c = "#fdd835", m = "SmoothPlastic", fine = true })
		local kx, kz = along(x, z, ry, 0, 3.3)
		put({ n = "Kerb", s = "Block", x = kx, y = top - 0.6, z = kz, w = 8, h = 1.6, d = 0.6, ry = ry, c = "#9e9e9e", m = "Concrete", fine = true })
		return i
	elseif zone == "town" then
		local i = stand("CloudStep", x, z, top, 6.5, 6.5, 3, ry, "#ffffff", "SmoothPlastic")
		put({ n = "Puff", s = "Egg", x = x, y = top - 1.4, z = z, w = 8.5, h = 3.4, d = 8, ry = ry, c = "#ffffff", m = "SmoothPlastic", fine = false })
		return i
	elseif zone == "fair" then
		-- A gift crate with ribbon (the game's prize crates).
		local col = ({ "#ec407a", "#7e57c2", "#26c6da", "#ffca28" })[math.floor(hash(seed, 1) * 4) + 1]
		local i = stand("Crate", x, z, top, 6, 6, 6, ry, col, "SmoothPlastic")
		put({ n = "Ribbon", s = "Block", x = x, y = top - 3, z = z, w = 6.08, h = 6.08, d = 1, ry = ry, c = "#ffffff", m = "SmoothPlastic" })
		put({ n = "Ribbon", s = "Block", x = x, y = top - 3, z = z, w = 1, h = 6.08, d = 6.08, ry = ry, c = "#ffffff", m = "SmoothPlastic" })
		put({ n = "Bow", s = "Egg", x = x, y = top + 0.5, z = z, w = 2.4, h = 1.2, d = 1.2, ry = ry + 0.6, c = "#ffffff", m = "SmoothPlastic", fine = true })
		return i
	elseif zone == "storm" then
		-- A storm-dark cloud chunk with a bolt of light under it.
		local i = stand("StormStep", x, z, top, 6.5, 6.5, 3, ry, "#6b7280", "SmoothPlastic")
		put({ n = "StormPuff", s = "Egg", x = x, y = top - 1.6, z = z, w = 9, h = 3.6, d = 8.4, ry = ry, c = "#596170", m = "SmoothPlastic" })
		if hash(seed, 2) < 0.3 then
			put({ n = "Bolt", s = "Block", x = x, y = top - 9, z = z, w = 0.5, h = 10, d = 0.5, rz = 0.25, c = "#fff59d", m = "Neon", fine = true, flicker = true })
		end
		return i
	end
	-- (space) A drifting meteor chunk with glowing veins.
	local i = stand("Meteor", x, z, top, 6, 6, 4.5, ry, "#3e3a4a", "Slate")
	put({ n = "MeteorRock", s = "Egg", x = x, y = top - 2.6, z = z, w = 8, h = 5, d = 7.4, ry = ry + 0.4, c = "#2c2838", m = "Slate" })
	-- (Glowing crystals growing out of its sides: veins inside the rock never showed.)
	for k = 1, 3 do
		local a = ry + 0.4 + k * math.pi * 2 / 3 + (hash(seed, k, 3) - 0.5) * 0.6
		local cx, cz = along(x, z, a, 3.7, 0)
		put({ n = "Vein", s = "Block", x = cx, y = top - 2.4 + (hash(seed, k, 4) - 0.5), z = cz, w = 0.6, h = 1.9, d = 0.6, ry = a, rz = -0.6, c = "#b388ff", m = "Neon", fine = true })
	end
	return i
end

-- The harder bits between models (Kegan 2026-12-18: "not enough random objects that provide enough
-- challenge"): a narrow beam to walk (narrower the higher the zone) and a run of pole tops to hop.
-- Each zone dresses them its own way. Every one is still a solid level box (tests/skyrun plays them).
SkyRun.BEAM_W = { rush = 2.2, town = 1.9, fair = 1.7, storm = 1.5, space = 1.4 }
local function beam(zone: string, x: number, z: number, top: number, len: number, wide: number, ry: number, seed: number): number
	if zone == "rush" then
		-- A steel I-beam off a building site, its web and lower flange under the walk.
		local i = stand("Girder", x, z, top, len, wide, 0.4, ry, "#d84315", "Metal")
		put({ n = "GirderWeb", s = "Block", x = x, y = top - 1.2, z = z, w = len, h = 1.6, d = 0.35, ry = ry, c = "#bf360c", m = "Metal" })
		put({ n = "GirderFlange", s = "Block", x = x, y = top - 2.2, z = z, w = len, h = 0.4, d = wide, ry = ry, c = "#d84315", m = "Metal" })
		for _, e in { -1, 1 } do
			local bx, bz = along(x, z, ry, e * (len / 2 - 0.6), 0)
			put({ n = "GirderBolts", s = "Block", x = bx, y = top - 1.2, z = bz, w = 0.6, h = 1.2, d = 0.6, ry = ry, c = "#3e2723", m = "Metal", fine = true })
		end
		return i
	elseif zone == "town" then
		-- A washing line's plank between two chimney pots: socks and shirts hung under it.
		local i = stand("Plank", x, z, top, len, wide, 0.5, ry, "#a1887f", "WoodPlanks")
		for _, e in { -1, 1 } do
			local px, pz = along(x, z, ry, e * (len / 2 + 0.7), 0)
			put({ n = "ChimneyPot", s = "Cylinder", x = px, y = top - 2.5, z = pz, w = 4, h = 1.6, d = 1.6, rz = HALF_PI, c = "#b85c38", m = "Brick" })
		end
		local cols = { "#ef5350", "#42a5f5", "#ffee58", "#66bb6a", "#ffffff" }
		for k = 1, math.floor(len / 3) do
			local cx, cz = along(x, z, ry, -len / 2 + k * 3 - 1.2, 0)
			put({ n = "Washing", s = "Block", x = cx, y = top - 1.5, z = cz, w = 1.4, h = 2, d = 0.1, ry = ry, c = cols[(k + seed) % #cols + 1], m = "Fabric", fine = true })
		end
		return i
	elseif zone == "fair" then
		-- A candy-striped tightrope pole, red and white bands.
		-- (You stand on an unseen flat top over the round pole.)
		local i = stand("CandyPole", x, z, top, len, wide, 0.2, ry, "#ffffff", "SmoothPlastic", nil, { t = 1 })
		local n = math.max(2, math.floor(len / 2))
		for k = 0, n - 1 do
			local cx, cz = along(x, z, ry, -len / 2 + (k + 0.5) * len / n, 0)
			put({ n = "CandyBand", s = "Cylinder", x = cx, y = top - wide / 2, z = cz, w = len / n, h = wide, d = wide, ry = ry, c = if k % 2 == 0 then "#e53935" else "#ffffff", m = "SmoothPlastic" })
		end
		for _, e in { -1, 1 } do
			local cx, cz = along(x, z, ry, e * (len / 2 + 0.3), 0)
			put({ n = "CandyKnob", s = "Ball", x = cx, y = top - wide / 2, z = cz, w = wide + 0.3, h = wide + 0.3, d = wide + 0.3, c = "#ffca28", m = "SmoothPlastic", fine = true })
		end
		return i
	elseif zone == "storm" then
		-- A lightning rod's long copper pipe, its glass insulators under it.
		local i = stand("RodPipe", x, z, top, len, wide, 0.2, ry, "#b87333", "Metal", nil, { t = 1 })
		put({ n = "Pipe", s = "Cylinder", x = x, y = top - wide / 2, z = z, w = len, h = wide, d = wide, ry = ry, c = "#a0622d", m = "Metal" })
		for _, e in { -0.3, 0.3 } do
			local cx, cz = along(x, z, ry, e * len, 0)
			put({ n = "Insulator", s = "Cylinder", x = cx, y = top - wide - 0.5, z = cz, w = 1, h = 1, d = 1, rz = HALF_PI, c = "#80deea", m = "Glass", t = 0.3, fine = true })
		end
		return i
	end
	-- (space) A light bridge: a dark rail, its edges glowing.
	local i = stand("LightRail", x, z, top, len, wide, 0.4, ry, "#1a1f3a", "Metal")
	for _, e in { -1, 1 } do
		local cx, cz = along(x, z, ry, 0, e * (wide / 2 + 0.08))
		put({ n = "RailGlow", s = "Block", x = cx, y = top - 0.2, z = cz, w = len, h = 0.12, d = 0.16, ry = ry, c = "#7c4dff", m = "Neon", fine = true })
	end
	return i
end

-- One pole top to land on: a small cap (its look by zone) on a thin column hanging under it.
local function poleTop(zone: string, x: number, z: number, top: number, ry: number, seed: number): number
	local look = ({
		rush = { "#ffb300", "#424242", "Metal" }, -- traffic bollards
		town = { "#ffffff", "#8d6e63", "SmoothPlastic" }, -- bird tables
		fair = { "#ab47bc", "#fff176", "SmoothPlastic" }, -- carousel poles
		storm = { "#90a4ae", "#455a64", "Metal" }, -- lightning conductors
		space = { "#3e3a4a", "#b388ff", "Slate" }, -- crystal spikes
	})[zone] or { "#90a4ae", "#455a64", "Metal" }
	local i = stand("PoleTop", x, z, top, 2.6, 2.6, 0.6, ry, look[1], look[3])
	put({ n = "PoleColumn", s = "Cylinder", x = x, y = top - 6.6, z = z, w = 12, h = 0.9, d = 0.9, rz = HALF_PI, c = look[2], m = if zone == "space" then "Neon" else "Metal" })
	if zone == "fair" then
		put({ n = "PoleBall", s = "Ball", x = x, y = top - 12.6, z = z, w = 1.6, h = 1.6, d = 1.6, c = "#ffca28", m = "SmoothPlastic", fine = true })
	elseif zone == "space" then
		put({ n = "PoleCrystal", s = "Block", x = x, y = top - 13, z = z, w = 1, h = 2.4, d = 1, ry = ry + seed, c = "#b388ff", m = "Neon", fine = true })
	end
	return i
end

-- A tall model climbed by a ladder up its side (a flagpole, the clock tower, a lamp post): from the
-- last stand, a ladder up to a little platform at its top.
local function climbPost(zone: string, x: number, z: number, base: number, height: number, ry: number, seed: number): number
	-- The post itself (a steel girder column, themed), a ladder up its face, a platform on top.
	local col = ({ rush = "#ffb300", town = "#eceff1", fair = "#ff80ab", storm = "#90a4ae", space = "#7c4dff" })[zone] or "#90a4ae"
	local mid = base + height / 2
	put({ n = "Post", s = "Block", x = x, y = mid - 2, z = z, w = 3, h = height - 4, d = 3, ry = ry, c = col, m = "Metal", solid = true })
	-- (`ry` turns its x back toward where you come from: the ladder on that face.)
	local lx, lz = along(x, z, ry, 2.5, 0)
	local li = ladder(lx, lz, base, base + height, ry + HALF_PI)
	climbFrom(li, x, z)
	-- (Its edge stops short of the ladder's face, so you climb up past it and step on.)
	local px, pz = along(x, z, ry, -1.2, 0)
	local i = stand("PostTop", px, pz, base + height, 7, 7.4, 0.8, ry, shade(col, 0.8), "DiamondPlate", "climb")
	C.stands[i].ladder = li
	if zone == "rush" then
		-- A traffic light head on the post.
		local hx, hz = along(x, z, ry, 0, -2.6)
		put({ n = "SignalHead", s = "Block", x = hx, y = base + height - 7, z = hz, w = 2.6, h = 7, d = 2, ry = ry, c = "#212121", m = "Metal" })
		for k, c in { "#ff1744", "#ffd600", "#00e676" } do
			local gx, gz = along(x, z, ry, 0, -3.65)
			put({ n = "SignalLamp", s = "Cylinder", x = gx, y = base + height - 4.8 - (k - 1) * 2.1, z = gz, w = 0.15, h = 1.6, d = 1.6, ry = ry + HALF_PI, c = c, m = "Neon", fine = true })
		end
	end
	return i
end

-- How far out from a box's middle a line along (hx, hz) leaves it (a box w by d turned ry).
local function exitR(w: number, d: number, ry: number, hx: number, hz: number): number
	local ca = math.abs(hx * math.cos(ry) - hz * math.sin(ry))
	local co = math.abs(hx * math.sin(ry) + hz * math.cos(ry))
	return math.min(if ca > 1e-6 then w / 2 / ca else math.huge, if co > 1e-6 then d / 2 / co else math.huge)
end

-- How to get onto a model turned ry, coming along (hx, hz): straight onto its landing box over the
-- bit of body in front of it (its lip), or, when that's too far, up a step first: an invisible
-- box over the next-highest flat stretch of its body (a car's hood, a stall's counter), then up
-- onto its roof. Its body's heights come from its parts' boxes, sampled across the landing box's
-- width. nil if neither works from this side. r1, r2: the climb's dice for the rise and the gap.
local function approach(n: string, scale: number, ry: number, hx: number, hz: number, r1: number, r2: number): any
	local pr = profile(modelName(n))
	local B = pr.box
	local lx, lz, lw, ld, roof = pr.x, pr.z, pr.w, pr.d, pr.top
	if isCar(n) then
		lx, lz = (B[1] + B[2]) / 2, (B[5] + B[6]) / 2
		lw, ld = (B[2] - B[1]) * CAR_ROOF.w, (B[6] - B[5]) * CAR_ROOF.d
		roof = B[4]
	end
	-- (Along which of its own axes we come, and which way.)
	local ca = hx * math.cos(ry) - hz * math.sin(ry)
	local co = hx * math.sin(ry) + hz * math.cos(ry)
	local onX = math.abs(ca) >= math.abs(co)
	local sg = if onX then (if ca >= 0 then 1 else -1) else (if co >= 0 then 1 else -1)
	local lc, lsz, latc, latsz = lx, lw, lz, ld
	local bodyNear = if sg > 0 then B[1] else B[2]
	if not onX then
		lc, lsz, latc, latsz = lz, ld, lx, lw
		bodyNear = if sg > 0 then B[5] else B[6]
	end
	local edge = lc - sg * lsz / 2 -- the landing box's near edge
	local lipL = math.max(0, sg * (edge - bodyNear))
	-- (Nothing of it that's solid up over its roof, like a sign, over the way in: client/SkyRun
	-- makes those solid, and they'd be in the jump's way.)
	for _, b in pr.boxes do
		if b[3] >= roof - 0.3 and (b[2] - b[1]) * (b[6] - b[5]) * scale * scale > 1 then
			local a0, a1, l0, l1 = b[1], b[2], b[5], b[6]
			if not onX then
				a0, a1, l0, l1 = b[5], b[6], b[1], b[2]
			end
			local n0, n1 = math.min(bodyNear, edge + sg * 1.5), math.max(bodyNear, edge + sg * 1.5)
			if a1 > n0 - 0.5 and a0 < n1 + 0.5 and l0 < latc + latsz / 2 + 1 and l1 > latc - latsz / 2 - 1 then
				return nil
			end
		end
	end
	local w, d = lw * scale, ld * scale
	-- A step: the body's height over each slice in front of the landing box, out from it.
	local function heightAt(t: number): number
		local a = edge - sg * t
		local hgt = -math.huge
		for _, b in pr.boxes do
			local a0, a1, l0, l1 = b[1], b[2], b[5], b[6]
			if not onX then
				a0, a1, l0, l1 = b[5], b[6], b[1], b[2]
			end
			if a >= a0 and a <= a1 and l0 < latc + latsz / 2 and l1 > latc - latsz / 2 then
				hgt = math.max(hgt, b[4])
			end
		end
		return hgt
	end
	local DT = 0.25
	local t = 0
	-- (Past any of the roof that reaches out over the edge.)
	while t < lipL and heightAt(t) >= roof - 0.3 do
		t += DT
	end
	local t0 = t
	-- (That much of the roof is landed on too: the landing box grows out over it.)
	local axx, axz = if onX then math.cos(ry) else math.sin(ry), if onX then -math.sin(ry) else math.cos(ry)
	axx, axz = axx * sg, axz * sg
	local ext = t0 * scale
	local grow = { ax = axx, az = axz, by = ext, onX = onX }
	-- Straight on.
	local rise = (if isCar(n) then 0.6 + r1 * 1.4 else 1.4 + r1 * 1.8)
	local lip = lipL * scale
	local gapMax = SkyRun.maxGap(rise) - 0.4
	local gap = math.min(2.2 + r2 * 1.2, gapMax - (lip - ext))
	if gap >= 1.2 and SkyRun.arc(gap) >= rise + 0.6 then
		return { gap = gap, lip = lip, rise = rise, w = w, d = d, grow = grow }
	end
	local hi, lo = -math.huge, math.huge
	while t < lipL do
		local hgt = heightAt(t)
		if hgt == -math.huge or math.max(hi, hgt) - math.min(lo, hgt) > 1 / scale then
			break
		end
		hi, lo = math.max(hi, hgt), math.min(lo, hgt)
		t += DT
	end
	local t1 = t
	local drop = (roof - hi) * scale
	if (t1 - t0) * scale < 2.4 or drop < 0.5 or drop > SkyRun.MAX_RISE - 0.5 then
		return nil
	end
	local lip2 = (lipL - t1) * scale
	local rise1 = 0.6 + r1 * 1.2
	local gapMax1 = SkyRun.maxGap(rise1) - 0.4
	local gap1 = math.min(2.2 + r2 * 1.2, gapMax1 - lip2)
	if gap1 < 1.2 or SkyRun.arc(gap1) < rise1 + 0.6 then
		return nil
	end
	-- (The step's middle from the landing box's middle, back along the way we came, in the world.)
	local along_ = (t1 - t0) * scale - 0.2
	return {
		gap = gap1,
		lip = lip,
		rise = rise1 + drop,
		w = w,
		d = d,
		grow = grow,
		step = {
			ax = axx,
			az = axz,
			off = lsz * scale / 2 + (t0 + t1) / 2 * scale,
			drop = drop,
			w = if onX then along_ else latsz * scale,
			d = if onX then latsz * scale else along_,
		},
	}
end

-- ---- Room round each step --------------------------------------------------------------------------
-- Every stand needs head room, every ladder its climber's whole width clear all the way up, and every
-- jump its way clear. The course follows the sizes of the game's models, so any car redrawn a hair
-- wider lays another one: these hold whatever they are (2026-12-29: tucked wheels put a stone over a
-- ladder, and tests/skyrun, which plays by the same rules, stopped the publish).

-- What's solid: { x, z, half width, half depth, cos, sin, bottom, top, round, a post }.
type Solid = { any }
local function solidBox(x: number, z: number, w: number, d: number, ry: number, bot: number, top: number, round: boolean, post: boolean): Solid
	return { x, z, w / 2, d / 2, math.cos(ry), math.sin(ry), bot, top, round, post }
end

local function headRoom(s: any, list: { Solid }): boolean
	for _, q in list do
		if not q[10] and q[7] < s.top + 6.1 and q[8] > s.top + 1.45 then
			local dx, dz = s.x - q[1], s.z - q[2]
			if math.abs(dx * q[5] - dz * q[6]) < q[3] + 0.2 and math.abs(dx * q[6] + dz * q[5]) < q[4] + 0.2 then
				return false
			end
		end
	end
	return true
end

local function climbable(L: any, list: { Solid }): boolean
	local c, n, side = math.cos(L.ry), math.sin(L.ry), L.side or 1
	for _, q in list do
		if q[8] > L.y0 + 0.6 and q[7] < L.y1 - 0.05 and math.abs(q[1] - L.x) < q[3] + q[4] + 5 and math.abs(q[2] - L.z) < q[3] + q[4] + 5 then
			for a = -2, 2 do
				for _, o in { 0.9, 2.25, 3.6 } do
					local dx = L.x + c * a + n * side * o - q[1]
					local dz = L.z - n * a + c * side * o - q[2]
					local hit = if q[9] then dx * dx + dz * dz < q[3] * q[3] else math.abs(dx * q[5] - dz * q[6]) <= q[3] and math.abs(dx * q[6] + dz * q[5]) <= q[4]
					if hit then
						return false
					end
				end
			end
		end
	end
	return true
end

-- Two stands' nearest points: how far apart, and the pairs of points that near ({ x0, z0, x1, z1 }:
-- stands side by side have more than one).
local function nearest(a: any, b: any): (number, { { number } })
	local all = {}
	local best = math.huge
	local function from(p: any, q: any, flip: boolean)
		local c, n = math.cos(q.ry), math.sin(q.ry)
		for _, k in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			local px, pz = along(p.x, p.z, p.ry, k[1] * p.w / 2, k[2] * p.d / 2)
			local dx, dz = px - q.x, pz - q.z
			local qx, qz = along(q.x, q.z, q.ry, math.clamp(dx * c - dz * n, -q.w / 2, q.w / 2), math.clamp(dx * n + dz * c, -q.d / 2, q.d / 2))
			local d = math.sqrt((px - qx) ^ 2 + (pz - qz) ^ 2)
			best = math.min(best, d)
			table.insert(all, if flip then { qx, qz, px, pz, d } else { px, pz, qx, qz, d })
		end
	end
	from(a, b, false)
	from(b, a, true)
	local out = {}
	for _, e in all do
		if e[5] <= best + 0.01 then
			table.insert(out, e)
		end
	end
	return best, out
end

-- The jump from one stand to the next: near enough, and nothing in its way (from a stud back from the
-- near edge to a bit in from the far one).
local function jumpClear(a: any, b: any, list: { Solid }): boolean
	local rise = b.top - a.top
	if b.via ~= "hop" then
		return true
	end
	local gap, ways = nearest(a, b)
	if math.abs(rise) <= SkyRun.STEP_UP and gap < 0.6 then
		return true
	end
	if rise >= 0 and gap > SkyRun.carry(rise) - 2 then
		return false
	end
	local total = gap + 2.2
	for _, e in ways do
		local x0, z0 = e[1], e[2]
		local ux, uz = if gap > 0 then (e[3] - x0) / gap else 0, if gap > 0 then (e[4] - z0) / gap else 0
		for k = 1, 9 do
			local t = k / 10
			local x, z = x0 + ux * (total * t - 1), z0 + uz * (total * t - 1)
			local y = math.max(a.top + math.max(SkyRun.arc(total * t), math.min(rise, 0)), math.min(a.top, b.top))
			for _, q in list do
				if y + 4.8 > q[7] and y + 0.15 < q[8] then
					local dx, dz = x - q[1], z - q[2]
					if math.abs(dx * q[5] - dz * q[6]) < q[3] + 0.9 and math.abs(dx * q[6] + dz * q[5]) < q[4] + 0.9 then
						-- (Not the two stands themselves.)
						local own = false
						for _, s in { a, b } do
							own = own or (math.abs(q[1] - s.x) < 1e-6 and math.abs(q[2] - s.z) < 1e-6 and math.abs(q[8] - s.top) < 1e-6)
						end
						if not own then
							return false
						end
					end
				end
			end
		end
	end
	return true
end

-- Is there room round the step just laid (the pieces, stands, ladders and models after these counts)?
-- The new ones among what's there, and what's there among the new ones.
local LOOK_BACK = { pieces = 700, stands = 90, ladders = 12, models = 30 }
local function roomy(pieces0: number, stands0: number, ladders0: number, models0: number): boolean
	local old: { Solid }, new: { Solid } = {}, {}
	for i = math.max(1, pieces0 - LOOK_BACK.pieces), #C.pieces do
		local p = C.pieces[i]
		if p.solid and p.s ~= "Truss" then
			local upright = p.s == "Cylinder" and p.rz ~= nil -- (its w is its height)
			local w, h = if upright then p.h else p.w, if upright then p.w else p.h
			table.insert(if i > pieces0 then new else old, solidBox(p.x, p.z, w, p.d, p.ry or 0, p.y - h / 2, p.y + h / 2, upright, p.n == "Post"))
		end
	end
	for i = math.max(1, models0 - LOOK_BACK.models), #C.models do
		-- (What stands up over a model's landing box, like a sign: client/SkyRun makes it solid.)
		local m = C.models[i]
		local top, k = C.stands[m.stand].top, m.scale
		for _, b in profile(m.name).boxes do
			if b[3] * k + m.y >= top - 0.3 and (b[2] - b[1]) * (b[6] - b[5]) * k * k > 1 then
				local x, z = along(m.x, m.z, m.yaw, (b[1] + b[2]) / 2 * k, (b[5] + b[6]) / 2 * k)
				table.insert(if i > models0 then new else old, solidBox(x, z, (b[2] - b[1]) * k, (b[6] - b[5]) * k, m.yaw, m.y + b[3] * k, m.y + b[4] * k, false, false))
			end
		end
	end
	for i = math.max(2, stands0 - LOOK_BACK.stands), #C.stands do
		local s, was = C.stands[i], C.stands[i - 1]
		if not headRoom(s, new) or not jumpClear(was, s, new) or (i > stands0 and not (headRoom(s, old) and jumpClear(was, s, old))) then
			return false
		end
	end
	for i = math.max(1, ladders0 - LOOK_BACK.ladders), #C.ladders do
		if not climbable(C.ladders[i], new) or (i > ladders0 and not climbable(C.ladders[i], old)) then
			return false
		end
	end
	return true
end

local function buildSky()
	local nest = SkyRun.CROWS_NEST
	-- The climb winds round an axis over the big tower, out to AXIS_R from it.
	local ax, az = nest.x, nest.z
	local AXIS_R = 210
	local seed = 101
	local prev = C.stands[#C.stands]
	local heading = 0.4
	local zoneIx = 1
	-- (Models with nowhere clear to land are left out of the pools.)
	for _, zn in SkyRun.ZONES do
		for i = #zn.pool, 1, -1 do
			local n = zn.pool[i][1]
			if not isCar(n) and profile(modelName(n)).blocked then
				table.remove(zn.pool, i)
			end
		end
	end
	local count = 0
	local sinceLadder = 0
	local sinceCheck = 0
	local placed: { { number } } = {} -- whole boxes of what's out here, to keep things apart
	local fixed: { { number } } = {}
	local history: { any } = {}
	local backs = 0
	local skipPush = false
	local stuck = 0 -- (rounds in a row with nothing placed: look past more of what's just below)
	-- (What's placed, by 40-stud bands of height, for clear(): checked against what's near in height
	-- only. A step undone leaves stale entries behind; they're told by placed[i] no longer being them.)
	local BAND = 40
	local bands: { [number]: { { any } } } = {}
	local indexed = 0
	local function bandIn(i: number)
		local q = placed[i]
		for k = math.floor((q[3] - 3) / BAND), math.floor((q[4] + 7.5) / BAND) do
			local l = bands[k]
			if not l then
				l = {}
				bands[k] = l
			end
			table.insert(l, { i, q } :: { any })
		end
	end
	local function clear(b: { number }, ignore: number): boolean
		ignore += stuck
		local function hits(q: { number }, i: number?): boolean
			if b[1] < q[2] + 1.5 and b[2] > q[1] - 1.5 and b[5] < q[6] + 1.5 and b[6] > q[5] - 1.5 and b[3] < q[4] + 7.5 and b[4] > q[3] - 3 then
				if not i or i <= #placed - ignore then
					-- (Room over each thing for a jump: 9 studs.)
					return true
				end
				-- (The few before the last, just behind: never right over their heads.)
				if i < #placed and b[1] < q[2] + 0.5 and b[2] > q[1] - 0.5 and b[5] < q[6] + 0.5 and b[6] > q[5] - 0.5 and b[3] < q[4] + 6.5 and b[4] > q[4] then
					return true
				end
			end
			return false
		end
		for _, q in fixed do
			if hits(q, nil) then
				return false
			end
		end
		indexed = math.min(indexed, #placed)
		while indexed < #placed do
			indexed += 1
			bandIn(indexed)
		end
		for k = math.floor(b[3] / BAND), math.floor(b[4] / BAND) do
			for _, e in (bands[k] or {}) :: { { any } } do
				local i, q = e[1], e[2]
				if placed[i] == q and hits(q, i) then
					return false
				end
			end
		end
		return true
	end
	table.insert(placed, { prev.x - prev.w / 2, prev.x + prev.w / 2, prev.top - 4, prev.top, prev.z - prev.d / 2, prev.z + prev.d / 2 })
	-- (The spire's top and its beacon: keep clear.)
	table.insert(fixed, { ax - 12, ax + 12, nest.y - 30, nest.y + 12, az - 12, az + 12 })
	local zoneStart = true
	-- The beam just walked, if the last step was one: points along it, so the next model can't be
	-- set down with the beam run into its walls (clear() lets the last few come close).
	local lastBeam: { { number } }? = nil
	while prev.top < SkyRun.SUMMIT_Y - 20 do
		local zone = SkyRun.ZONES[zoneIx]
		if prev.top > zone.top and zoneIx < #SkyRun.ZONES then
			zoneIx += 1
			zone = SkyRun.ZONES[zoneIx]
			zoneStart = true
		end
		count += 1
		-- (Where we were before this step: to come back to if it leads nowhere.)
		if stuck == 0 and not skipPush then
			table.insert(history, { pieces = #C.pieces, stands = #C.stands, models = #C.models, ladders = #C.ladders, checks = #C.checks, placed = #placed, prev = prev, heading = heading, sinceLadder = sinceLadder, sinceCheck = sinceCheck, zoneIx = zoneIx, zoneStart = zoneStart })
		end
		skipPush = false
		sinceLadder += 1
		sinceCheck += 1
		-- Where to: drift the heading, pulled back toward the axis when far out.
		local dx, dz = prev.x - ax, prev.z - az
		local far = math.sqrt(dx * dx + dz * dz)
		local turn = (hash(seed, count, 1) - 0.5) * 1.6
		if far > AXIS_R * 0.6 then
			local back = math.atan2(-dz, -dx)
			local diff = (back - heading + math.pi) % (2 * math.pi) - math.pi
			turn += diff * math.clamp((far - AXIS_R * 0.6) / (AXIS_R * 0.4), 0, 1) * 0.8
		end
		local tries = 0
		local done = false
		while not done and tries < 14 do
			tries += 1
			local h = heading + turn + (tries - 1) * (if tries % 2 == 0 then 0.45 else -0.45) * math.ceil((tries - 1) / 2)
			local hx, hz = math.cos(h), math.sin(h)
			-- The last stand's reach along h (its box's support).
			local pa = exitR(prev.w, prev.d, prev.ry, hx, hz)
			local r = hash(seed, count, 3 + tries)
			local kind = "model"
			if zoneStart then
				kind = "check"
			elseif sinceLadder > 9 and r < 0.5 then
				kind = "post"
			elseif r < 0.18 then
				kind = "stone"
			elseif r < 0.32 then
				kind = "beam"
			elseif r < 0.4 then
				kind = "poles"
			end
			local before = #C.pieces
			local beforeS = #C.stands
			local beforeM = #C.models
			local beforeL = #C.ladders
			local beforeP = #placed
			local beforeC = #C.checks
			local wasStart, wasLadder, wasCheck = zoneStart, sinceLadder, sinceCheck
			local ok = false
			local si = 0
			local from: any = nil -- (where the next step leaves from, if not this one's whole box)
			local beamPts: { { number } }? = nil
			if kind == "model" then
				local pick = zone.pool[math.floor(hash(seed, count, 20 + tries) * #zone.pool) + 1]
				local n, scale = pick[1], pick[2]
				-- Which side we come at it from: the first of its four that works (straight onto its
				-- roof, or up a step on its body first, like a car's hood).
				local k0 = math.floor(hash(seed, count, 41) * 4)
				local plan, ry = nil, 0
				for kk = 0, 3 do
					ry = yawOf(hx, hz) + ((k0 + kk) % 4) * HALF_PI + (hash(seed, count, 40) - 0.5) * 0.3
					plan = approach(n, scale, ry, hx, hz, hash(seed, count, 50), hash(seed, count, 51))
					if plan then
						break
					end
				end
				if plan then
					local dist = pa + plan.gap + plan.lip + exitR(plan.w, plan.d, ry, hx, hz)
					local x, z = prev.x + hx * dist, prev.z + hz * dist
					local top = prev.top + plan.rise
					-- Keep it within reach of the axis.
					local ex, ez = x - ax, z - az
					if ex * ex + ez * ez < AXIS_R * AXIS_R then
						local paint = nil
						if isCar(n) then
							paint = ({ "#e53935", "#1e88e5", "#fdd835", "#43a047", "#fb8c00", "#8e24aa", "#eceff1", "#212121" })[math.floor(hash(seed, count, 60) * 8) + 1]
						end
						if plan.step then
							-- (The step: an invisible box over that part of its body, just before its roof.)
							local st = plan.step
							local cx, cz = x - st.ax * st.off, z - st.az * st.off
							put({ n = "Hit", s = "Block", x = cx, y = top - st.drop - 1, z = cz, w = st.w, h = 2, d = st.d, ry = ry, c = "#ffffff", solid = true, t = 1 })
							table.insert(C.stands, { x = cx, z = cz, top = top - st.drop, w = st.w, d = st.d, ry = ry, via = "hop" })
						end
						si = placeModel(n, scale, x, z, top, ry, paint, zone.id, plan.grow)
						local m = C.models[#C.models]
						local bb = modelAABB(m)
						local pierced = false
						for _, q in lastBeam or {} do
							if q[1] > bb[1] + 0.3 and q[1] < bb[2] - 0.3 and q[2] > bb[3] + 0.3 and q[2] < bb[4] - 0.3 and q[3] > bb[5] + 0.3 and q[3] < bb[6] - 0.3 then
								pierced = true
							end
						end
						if not pierced and clear(bb, 3) then
							ok = true
							table.insert(placed, bb)
							local b = profile(modelName(n)).box
							if zone.deco == "clouds" and not isCar(n) then
								local px, pz = along(m.x, m.z, ry, (b[1] + b[2]) / 2 * scale, (b[5] + b[6]) / 2 * scale)
								cloudPad(px, pz, m.y + 0.6, (b[2] - b[1]) * scale, (b[6] - b[5]) * scale, ry, zone.cloud, count)
							end
							if zone.deco == "cones" and isCar(n) and hash(seed, count, 70) < 0.4 then
								cones(si, count)
							end
						end
					end
				end
			elseif kind == "stone" or kind == "check" then
				local w = if kind == "check" then 14 else 7
				local rise = if kind == "check" then 1.5 else 1.8 + hash(seed, count, 52) * 1.6
				local gap = 2.6 + hash(seed, count, 53) * 1.6
				gap = math.min(gap, SkyRun.maxGap(rise) - 0.8)
				local sry = if kind == "check" then yawOf(hx, hz) else yawOf(hx, hz) + (hash(seed, count, 54) - 0.5) * 0.6
				local dist = pa + gap + exitR(w, w, sry, hx, hz)
				local x, z = prev.x + hx * dist, prev.z + hz * dist
				local ex, ez = x - ax, z - az
				if ex * ex + ez * ez < AXIS_R * AXIS_R then
					local top = prev.top + rise
					if kind == "check" then
						si = stand("SkyIsle", x, z, top, w, w, 3, yawOf(hx, hz), zone.cloud, "SmoothPlastic")
						if zone.id == "space" then
							-- (Up here the isle is a big meteor rock, crystals in its sides.)
							put({ n = "IsleRock", s = "Egg", x = x, y = top - 3.2, z = z, w = w * 1.3, h = 7, d = w * 1.25, ry = yawOf(hx, hz) + 0.5, c = "#2c2838", m = "Slate" })
							for k = 1, 4 do
								local a = yawOf(hx, hz) + k * math.pi / 2 + 0.4
								local cx, cz = along(x, z, a, w * 0.62, 0)
								put({ n = "IsleCrystal", s = "Block", x = cx, y = top - 3, z = cz, w = 0.9, h = 3.2, d = 0.9, ry = a, rz = -0.55, c = "#b388ff", m = "Neon", fine = true })
							end
						else
							put({ n = "IslePuff", s = "Egg", x = x, y = top - 2.4, z = z, w = w * 1.3, h = 5, d = w * 1.25, c = zone.cloud, m = "SmoothPlastic" })
						end
					else
						si = stepStone(zone.id, x, z, top, sry, count)
					end
					local b = { x - w * 0.8, x + w * 0.8, top - 6, top, z - w * 0.8, z + w * 0.8 }
					if clear(b, 3) then
						ok = true
						table.insert(placed, b)
						if kind == "check" then
							local nth = 1
							for _, c in C.checks do
								if c.zone == zone.id then
									nth += 1
								end
							end
							checkpoint(si, if nth == 1 then zone.name else `{zone.name} {nth}`, zone.id)
							zoneStart = false
							sinceCheck = 0
							-- (The zone's name board over the isle.)
							local bx, bz = along(x, z, yawOf(hx, hz), 0, 0)
							put({ n = "ZoneSign", s = "Block", x = bx, y = top + 9, z = bz, w = 12, h = 3, d = 0.3, ry = yawOf(hx, hz) + HALF_PI, c = "#263238", m = "SmoothPlastic", text = zone.name, tc = "#ffffff", textFace = "Front", sign = true })
							put({ n = "ZoneSign", s = "Block", x = bx, y = top + 9, z = bz, w = 12, h = 3, d = 0.3, ry = yawOf(hx, hz) - HALF_PI, c = "#263238", m = "SmoothPlastic", text = zone.name, tc = "#ffffff", textFace = "Front", sign = true })
							put({ n = "ZoneSignPole", s = "Block", x = bx, y = top + 3.8, z = bz, w = 0.5, h = 7.6, d = 0.5, c = "#37474f", m = "Metal" })
						end
					end
				end
			elseif kind == "beam" then
				-- A narrow beam out along the heading, a short jump up onto its end.
				local wide = SkyRun.BEAM_W[zone.id] or 1.6
				local len = 12 + hash(seed, count, 56) * 10
				local rise = 0.4 + hash(seed, count, 57) * 1.4
				local gap = math.min(2.2 + hash(seed, count, 58) * 1.4, SkyRun.maxGap(rise) - 0.8)
				local bry = yawOf(hx, hz)
				local dist = pa + gap + len / 2
				local x, z = prev.x + hx * dist, prev.z + hz * dist
				local ex, ez = x - ax, z - az
				if ex * ex + ez * ez < AXIS_R * AXIS_R then
					local top = prev.top + rise
					si = beam(zone.id, x, z, top, len, wide, bry, count)
					-- (The next jump leaves from its far end: off a long thin beam's side it would
					-- run along it.)
					local fx, fz = prev.x + hx * (dist + len / 2 - wide / 2), prev.z + hz * (dist + len / 2 - wide / 2)
					from = { x = fx, z = fz, top = top, w = wide, d = wide, ry = bry }
					local pts = {}
					for k = 0, math.floor(len) do
						local a = -len / 2 + k
						for _, dy in { -0.1, -2.2 } do
							table.insert(pts, { x + hx * a, top + dy, z + hz * a })
						end
					end
					beamPts = pts
					local r2 = len / 2 + 1
					local b = { x - r2, x + r2, top - 3, top, z - r2, z + r2 }
					if clear(b, 3) then
						ok = true
						table.insert(placed, b)
					end
				end
			elseif kind == "poles" then
				-- Three or four pole tops in a row, each a fair jump on, weaving a little.
				local n = 3 + math.floor(hash(seed, count, 59) * 2)
				local px, pz, pt = prev.x, prev.z, prev.top
				local pr = pa
				local h0 = math.atan2(hz, hx)
				local boxes = {}
				for k = 1, n do
					local hk = h0 + (hash(seed, count, 60 + k) - 0.5) * 0.7
					local kx, kz = math.cos(hk), math.sin(hk)
					if k == 1 then
						-- (Its edge the way this one goes: off a long blimp's side that's a lot nearer.)
						pr = math.min(pa, exitR(prev.w, prev.d, prev.ry, kx, kz))
					end
					local rise = 0.3 + hash(seed, count, 70 + k) * 1.5
					local gap = math.min(2.4 + hash(seed, count, 80 + k) * 1.6, SkyRun.maxGap(rise) - 0.9)
					local dist = pr + gap + 1.3
					px, pz, pt = px + kx * dist, pz + kz * dist, pt + rise
					si = poleTop(zone.id, px, pz, pt, yawOf(kx, kz), count + k)
					pr = 1.3
					table.insert(boxes, { px - 2, px + 2, pt - 3, pt, pz - 2, pz + 2 })
				end
				local ex, ez = px - ax, pz - az
				local fits = ex * ex + ez * ez < AXIS_R * AXIS_R
				for _, b in boxes do
					if fits and not clear(b, 3) then
						fits = false
					end
				end
				if fits then
					ok = true
					for _, b in boxes do
						table.insert(placed, b)
					end
				end
			else
				-- A post climbed by a ladder: its ladder's foot right by the last stand's edge.
				local height = 22 + hash(seed, count, 55) * 14
				local ry = yawOf(hx, hz) + math.pi
				-- (Facing back at us: the ladder on its near face.)
				local dist = pa + 0.6 + 2.5 + 2
				local x, z = prev.x + hx * dist, prev.z + hz * dist
				local ex, ez = x - ax, z - az
				if ex * ex + ez * ez < AXIS_R * AXIS_R then
					-- (A short stand at the ladder's foot, level with the last one.)
					local fx, fz = prev.x + hx * (pa + 0.6), prev.z + hz * (pa + 0.6)
					stand("PostFoot", fx, fz, prev.top + 0.07, 2.4, 3.4, 0.5, yawOf(hx, hz), "#546e7a", "DiamondPlate", "walk")
					si = climbPost(zone.id, x, z, prev.top, height, ry, count)
					local b = { x - 5, x + 5, prev.top, prev.top + height, z - 5, z + 5 }
					if clear(b, 3) then
						ok = true
						table.insert(placed, b)
						sinceLadder = 0
					end
				end
			end
			if ok and not roomy(before, beforeS, beforeL, beforeM) then
				ok = false
				-- (Off the list of what's placed, too, and what it had counted.)
				zoneStart, sinceLadder, sinceCheck = wasStart, wasLadder, wasCheck
				for i = #placed, beforeP + 1, -1 do
					placed[i] = nil
				end
				for i = #C.checks, beforeC + 1, -1 do
					C.checks[i] = nil
				end
			end
			if ok then
				heading = math.atan2(C.stands[si].z - prev.z, C.stands[si].x - prev.x)
				prev = from or C.stands[si]
				lastBeam = beamPts
				done = true
				-- Every ~250 up, a checkpoint isle next.
				if sinceCheck > 40 or (prev.top - (C.checks[#C.checks] and C.checks[#C.checks].y or 0)) > 260 then
					zoneStart = true
				end
			else
				-- Undo what was put down for this try.
				for i = #C.pieces, before + 1, -1 do
					C.pieces[i] = nil
				end
				for i = #C.stands, beforeS + 1, -1 do
					C.stands[i] = nil
				end
				for i = #C.models, beforeM + 1, -1 do
					C.models[i] = nil
				end
				for i = #C.ladders, beforeL + 1, -1 do
					C.ladders[i] = nil
				end
			end
		end
		if not done then
			-- (Boxed in: turn round and try again next time; still boxed in, step back one and go
			-- another way from there.)
			heading += math.pi * 0.7
			stuck += 1
			if stuck >= 3 and #history > 1 then
				table.remove(history) -- (where we're boxed in)
				local h = history[#history] :: any -- (the step before: from there again)
				skipPush = true
				for _, t in ({ { C.pieces, h.pieces }, { C.stands, h.stands }, { C.models, h.models }, { C.ladders, h.ladders }, { C.checks, h.checks }, { placed, h.placed } } :: { any }) do
					for i = #t[1], t[2] + 1, -1 do
						t[1][i] = nil
					end
				end
				prev, heading, sinceLadder, sinceCheck, zoneIx, zoneStart = h.prev, h.heading + math.pi * 0.5, h.sinceLadder, h.sinceCheck, h.zoneIx, h.zoneStart
				stuck = 0
				backs += 1
				assert(backs < 400, "SkyRun: the climb keeps boxing itself in")
			end
		else
			stuck = 0
		end
		-- Clouds drifting by (decor).
		if count % 3 == 0 and zone.id ~= "space" then
			local a = hash(seed, count, 90) * math.pi * 2
			local rr = 40 + hash(seed, count, 91) * 120
			cloud(prev.x + math.cos(a) * rr, prev.top - 20 + hash(seed, count, 92) * 40, prev.z + math.sin(a) * rr, 30 + hash(seed, count, 93) * 30, zone.cloud, count)
		end
		assert(count < 2000, "SkyRun: the climb didn't reach the summit")
	end
	-- The Summit: a golden plaza, the trophy and the prize podium, a way home.
	-- (Out past the last stand's nearest corner, and turned, if need be, so its rim isn't over a stand
	-- or in a jump's way on the way up to it.)
	local function plazaAt(h: number): (number, number)
		local hx, hz = math.cos(h), math.sin(h)
		local c, n = math.cos(prev.ry), math.sin(prev.ry)
		local pa = math.abs(hx * c - hz * n) * prev.w / 2 + math.abs(hx * n + hz * c) * prev.d / 2 + 2.6 + 18
		return prev.x + hx * pa, prev.z + hz * pa
	end
	-- (Which way it goes, and what it'd be in the way of there: 0 is clear.)
	local function plazaWay(): (number, number)
		local h, least = heading, math.huge
		for k = 0, 48 do
			local try = heading + math.ceil(k / 2) * (if k % 2 == 0 then 0.13 else -0.13)
			local x, z = plazaAt(try)
			local rim = { solidBox(x, z, 54, 54, 0, prev.top - 3.6, prev.top + 1.4, true, false) }
			local bad = 0
			for i = math.max(2, #C.stands - 60), #C.stands do
				if not (headRoom(C.stands[i], rim) and jumpClear(C.stands[i - 1], C.stands[i], rim)) then
					bad += 1
				end
			end
			if not jumpClear(prev, { x = x, z = z, top = prev.top + 1.5, w = 36, d = 36, ry = yawOf(math.cos(try), math.sin(try)), via = "hop" }, rim) then
				bad += 1
			end
			if bad < least then
				h, least = try, bad
			end
			if bad == 0 then
				break
			end
		end
		return h, least
	end
	local h, inWay = plazaWay()
	if inWay > 0 then
		-- (The last stand's too small to have the plaza next to it, like a pole top: a meteor isle
		-- between them, out whichever way leaves both clear.)
		local prev0, heading0 = prev, heading
		local pieces0, stands0 = #C.pieces, #C.stands
		for k = 0, 48 do
			local try = heading0 + math.ceil(k / 2) * (if k % 2 == 0 then 0.13 else -0.13)
			local ux, uz = math.cos(try), math.sin(try)
			local dist = exitR(prev0.w, prev0.d, prev0.ry, ux, uz) + 2.8 + 7
			local x, z, top = prev0.x + ux * dist, prev0.z + uz * dist, prev0.top + 1.5
			local si = stand("SkyIsle", x, z, top, 14, 14, 3, yawOf(ux, uz), "#1b2340", "SmoothPlastic")
			put({ n = "IsleRock", s = "Egg", x = x, y = top - 3.2, z = z, w = 18.2, h = 7, d = 17.5, ry = yawOf(ux, uz) + 0.5, c = "#2c2838", m = "Slate" })
			if roomy(pieces0, stands0, #C.ladders, #C.models) then
				prev, heading = C.stands[si], try
				h, inWay = plazaWay()
				if inWay == 0 then
					break
				end
			end
			for i = #C.pieces, pieces0 + 1, -1 do
				C.pieces[i] = nil
			end
			for i = #C.stands, stands0 + 1, -1 do
				C.stands[i] = nil
			end
			prev, heading = prev0, heading0
		end
		if inWay > 0 then
			h = plazaWay()
		end
	end
	local hx, hz = math.cos(h), math.sin(h)
	local cx, cz = plazaAt(h)
	local top = prev.top + 1.5
	local si = stand("Summit", cx, cz, top, 36, 36, 4, yawOf(hx, hz), "#ffd54f", "Marble")
	-- (A marble rim round the plaza, a touch lower than it: solid, so a step off it is still floor.)
	put({ n = "SummitRim", s = "Cylinder", x = cx, y = top - 2.6, z = cz, w = 5, h = 54, d = 54, rz = HALF_PI, c = "#fff8e1", m = "SmoothPlastic", solid = true })
	put({ n = "SummitCloud", s = "Egg", x = cx, y = top - 7, z = cz, w = 70, h = 12, d = 64, c = "#ffffff", m = "SmoothPlastic", t = 0.05 })
	-- (Puffs heaped round its rim, their tops under the plaza's edge.)
	for k = 0, 6 do
		local a = k * math.pi * 2 / 7 + 0.3
		local r = 8 + hash(k, 11) * 3
		put({ n = "SummitPuff", s = "Egg", x = cx + math.cos(a) * 31, y = top - 2.2 - r * 0.9, z = cz + math.sin(a) * 28, w = r * 2.2, h = r * 1.8, d = r * 2, ry = -a, c = "#ffffff", m = "SmoothPlastic", t = 0.05, fine = k % 2 == 1 })
	end
	-- (Eight pillars round it, the way in from the last jump between two of them.)
	local back = math.atan2(-hz, -hx)
	for k = 0, 7 do
		local a = back + math.pi / 8 + k * math.pi / 4
		local px, pz = cx + math.cos(a) * 16, cz + math.sin(a) * 16
		put({ n = "SummitPillar", s = "Cylinder", x = px, y = top + 5, z = pz, w = 10, h = 1.6, d = 1.6, rz = HALF_PI, c = "#fff8e1", m = "Marble", solid = true })
		put({ n = "SummitFlame", s = "Ball", x = px, y = top + 10.6, z = pz, w = 1.6, h = 1.6, d = 1.6, c = "#ffca28", m = "Neon", fine = true })
	end
	-- (The trophy stands back from the middle, where you land.)
	local tx, tz = along(cx, cz, yawOf(hx, hz), 0, 9)
	put({ n = "TrophyBase", s = "Block", x = tx, y = top + 2, z = tz, w = 6, h = 4, d = 6, ry = yawOf(hx, hz), c = "#5d4037", m = "Wood", solid = true })
	-- (A proper cup: foot, stem, a round bowl flaring to its lip, a handle each side, a plaque.)
	local ty = yawOf(hx, hz)
	put({ n = "TrophyFoot", s = "Cylinder", x = tx, y = top + 4.3, z = tz, w = 0.6, h = 3.6, d = 3.6, rz = HALF_PI, c = "#ffd54f", m = "Metal" })
	put({ n = "TrophyStem", s = "Cylinder", x = tx, y = top + 5.4, z = tz, w = 1.8, h = 1.3, d = 1.3, rz = HALF_PI, c = "#ffd54f", m = "Metal" })
	put({ n = "TrophyBowl", s = "Egg", x = tx, y = top + 8.8, z = tz, w = 5.6, h = 6, d = 5.6, c = "#ffd54f", m = "Metal" })
	put({ n = "TrophyCup", s = "Cylinder", x = tx, y = top + 10.2, z = tz, w = 2.8, h = 5.6, d = 5.6, rz = HALF_PI, c = "#ffd54f", m = "Metal" })
	put({ n = "TrophyLip", s = "Cylinder", x = tx, y = top + 11.7, z = tz, w = 0.4, h = 6.2, d = 6.2, rz = HALF_PI, c = "#ffe082", m = "Metal" })
	for _, e in { -1, 1 } do
		for _, q in { { 3.5, 10.9, 1.8, 0.45 }, { 4.25, 9.6, 0.45, 3 }, { 3.4, 8.2, 2, 0.45 } } do
			local qx, qz = along(tx, tz, ty, e * q[1], 0)
			put({ n = "TrophyHandle", s = "Block", x = qx, y = top + q[2], z = qz, w = q[3], h = q[4], d = 0.6, ry = ty, c = "#ffca28", m = "Metal" })
		end
	end
	do
		local qx, qz = along(tx, tz, ty, 0, -3.05)
		put({ n = "TrophyPlaque", s = "Block", x = qx, y = top + 2.2, z = qz, w = 4.6, h = 1.6, d = 0.12, ry = ty, c = "#ffd54f", m = "Metal", text = "SKY RUN SUMMIT", tc = "#3e2723", textFace = "Front" })
	end
	put({ n = "TrophyStar", s = "Ball", x = tx, y = top + 13.2, z = tz, w = 2.4, h = 2.4, d = 2.4, c = "#fff59d", m = "Neon", light = { range = 24, brightness = 1.2, colour = "#ffe082" } })
	-- (The sign, hung between the two pillars you come in through, over your head: its words both
	-- ways, two thin boards back to back. Pillars stood in front of it on its own post.)
	for _, side in { -1, 1 } do
		local wx, wz = along(cx, cz, yawOf(hx, hz), 0, -14.78 + side * 0.21)
		put({ n = "SummitSign", s = "Block", x = wx, y = top + 8.4, z = wz, w = 11, h = 2.6, d = 0.4, ry = yawOf(hx, hz) + (if side > 0 then math.pi else 0), c = "#263238", m = "SmoothPlastic", text = "ABOVE THE CLOUDS", tc = "#ffd54f", textFace = "Front", sign = true })
	end
	C.stands[si].via = "hop"
	C.stands[si].tag = "summit"
	SkyRun.SUMMIT = { x = cx, y = top, z = cz }
	checkpoint(si, "The Summit", "summit")
	-- (Its last jump: over the gap from the last thing.)
end

local built = false
local function lay(till: number)
	if not laying then
		laying = coroutine.create(function()
			buildRooftop()
			SkyRun.SKY_FROM = #C.stands
			buildSky()
			climbOut()
			built = true
		end)
	end
	sliceEnd = till
	local ok, err = coroutine.resume(laying :: thread)
	sliceEnd = math.huge
	if not ok then
		error(err)
	end
end
-- (All of it, or what prepare() has left. The course's own code asks for it too, as it's laid.)
local function build()
	if not built and not (laying and coroutine.running() == laying) then
		lay(math.huge)
	end
end

-- Lays the course for `budget` seconds or so, and says whether all of it's laid: called once a
-- frame as a client starts (client/SkyRun), so ~0.4 s of work never stalls one. Anything that
-- needs the course sooner just asks for it, and the rest is laid there and then.
function SkyRun.prepare(budget: number): boolean
	if not built then
		lay(os.clock() + budget)
	end
	return built
end

function SkyRun.pieces(): { Piece }
	build()
	return C.pieces
end
function SkyRun.stands(): { Stand }
	build()
	return C.stands
end
function SkyRun.models(): { { [string]: any } }
	build()
	return C.models
end
function SkyRun.ladders(): { { [string]: any } }
	build()
	return C.ladders
end
function SkyRun.checks(): { { [string]: any } }
	build()
	return C.checks
end

-- Whether (x, y, z) is on or round the course: the big tower's block and the sky over it (from the
-- street up). margin widens it.
function SkyRun.inside(x: number, y: number, z: number, margin: number?): boolean
	build()
	local m = margin or 0
	local u, v = Metro.toCity(x, z)
	if u > -320 - m and u < 340 + m and v > 11360 - m and v < 11660 + m and y < 1900 then
		return true
	end
	local n = SkyRun.CROWS_NEST
	local dx, dz = x - n.x, z - n.z
	return y >= 1700 and y < SkyRun.SUMMIT.y + 200 and dx * dx + dz * dz < (260 + m) * (260 + m)
end

-- The stand a player at (x, y (feet), z) is standing on or just over, or nil: by a grid of the
-- stands (cheap enough for the server's once-a-second checks, server/Prefs and SideQuests).
local STAND_GRID: { [string]: { number } }? = nil
local GRID = 24
function SkyRun.onRun(x: number, y: number, z: number): number?
	build()
	if not STAND_GRID then
		local g: { [string]: { number } } = {}
		for i, s in C.stands do
			local r = math.sqrt(s.w * s.w + s.d * s.d) / 2
			for cx = math.floor((s.x - r) / GRID), math.floor((s.x + r) / GRID) do
				for cz = math.floor((s.z - r) / GRID), math.floor((s.z + r) / GRID) do
					local k = `{cx},{cz}`
					g[k] = g[k] or {}
					table.insert(g[k], i)
				end
			end
		end
		STAND_GRID = g
	end
	local list = (STAND_GRID :: any)[`{math.floor(x / GRID)},{math.floor(z / GRID)}`]
	if not list then
		return nil
	end
	-- (The highest stand that fits: standing on a checkpoint by a lower stand's edge is the
	-- checkpoint, never the stand a step below it, or the checkpoint might never light and a fall
	-- would go back to the one before.)
	local best: number? = nil
	for _, i in list do
		local s = C.stands[i]
		if y > s.top - 1 and y < s.top + 8 and (not best or s.top > C.stands[best].top) then
			local dx, dz = x - s.x, z - s.z
			local c, n = math.cos(s.ry), math.sin(s.ry)
			local a, o = dx * c - dz * n, dx * n + dz * c
			if math.abs(a) <= s.w / 2 + 1.5 and math.abs(o) <= s.d / 2 + 1.5 then
				best = i
			end
		end
	end
	return best
end

-- A fall from a checkpoint that lands this far under it (root height), on anything that isn't a
-- stand of the course (onRun: every place the run steps on is a stand), puts you back on the
-- checkpoint (client/SkyRun).
SkyRun.LANDED_OFF = 10

-- Whether (x, z) is near enough the course to build it (client/SkyRun) or check it (server).
function SkyRun.near(x: number, z: number, r: number?): boolean
	build()
	local n = SkyRun.CROWS_NEST
	local dx, dz = x - n.x, z - n.z
	local reach = (r or 0) + 700
	return dx * dx + dz * dz < reach * reach
end

-- The checkpoints, as the quests' steps (shared/SideQuests): the rooftop ones up to the crow's nest,
-- the sky ones from there to the summit. Each { x, y (its top), z, label }.
function SkyRun.rooftopChecks(): { { [string]: any } }
	local out = {}
	for _, c in SkyRun.checks() do
		if c.zone == "rooftop" then
			table.insert(out, c)
		end
	end
	return out
end
function SkyRun.skyChecks(): { { [string]: any } }
	local out = {}
	for _, c in SkyRun.checks() do
		if c.zone ~= "rooftop" then
			table.insert(out, c)
		end
	end
	return out
end

return SkyRun
