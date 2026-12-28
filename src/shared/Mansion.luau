--!strict
-- Grimsworth Manor: the haunted mansion on the big hill in the west hills (Kegan, 2026-12-25:
-- "Build it as planned", "Detail pass"). Lord Cornelius Grimsworth, stage magician and car
-- collector, vanished on the night of his last show in 1891 with his favourite car, the Phantasm.
-- His ghost still keeps the house, and tests anyone who comes in.
--
-- The secret, room by room (shared/SideQuests "manor", server/Mansion checks each answer):
--   Gates     Mortimer the groundskeeper, locked out at the chained gates, tells the story and gives
--             a riddle. In through the bent fence bar; the riddle names one grave, whose lever
--             opens the family crypt; light its four candles in the order of the gate pillars'
--             crests for the Front Door Key. The front door only turns at midnight.
--   1 Foyer         set the grandfather clock to the hour the portraits were painted
--   2 Library       pull the poem's five books in order: the shelf swings open
--   3 Dining Hall   seat the six ghost guests as the place cards say
--   4 Greenhouse    four seeds past the snapping plants, planted by the sundial's colours
--   5 Wine Cellar   a dark maze and the cook's ghost; three vintages make the rack's code
--   6 Music Room    play the music box's tune back on the organ (a new tune each try)
--   7 Nursery       rebuild the torn photo (the toys shuffle it when the lights flicker)
--   8 Attic         cross the rotten rafters to the tower
--   9 Seance        answer the Lord's three questions from his diary
--   * The Vanishing Cabinet drops you into the hidden garage under the hill: the Phantasm.
--
-- Everything is built on a player's own client while they're near (client/Mansion), as parts
-- described here in plain arithmetic so the tests and the preview tools share them. A piece is as
-- shared/ThemePark's: { n, s ("Block" | "Wedge" | "Ball" | "Cylinder" (axis along X) | "Truss"),
-- x, y, z, r (9 numbers, CFrame order), w, h, d, c, m, t?, solid?, light?, text?, textFace?, tc?,
-- font? ("serif" | "hand"), refl?, fine? (left out on phones and low graphics), tag?, far?,
-- group? ("out": the grounds and the house's outside; "in": the rooms, built only close by) }.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Landscape = shared("Landscape")

local Mansion = {}

export type Piece = { [string]: any }
type V3 = { number }

Mansion.NAME = "Grimsworth Manor"
local M = Landscape.MANOR
local MX, MY, MZ = M.x, M.y, M.z
Mansion.CENTRE = { x = MX, y = MY, z = MZ }
Mansion.NEAR = 700 -- studs from the middle inside which the grounds and the house's outside are built
Mansion.INNER = 170 -- ... and the rooms inside
Mansion.FAR = 2600 -- the house's outline, seen from the Country Loop and the hills round
Mansion.REACH = 8 -- studs from a thing (a grave, a candle, the clock...) that count as at it
Mansion.FENCE = 100 -- the fence's square, this far each way from the middle

-- Local frame: (x, y, z) from the pad's middle at its ground; the house's front faces +x (east,
-- down the hill toward the drive).
local function W(x: number, y: number, z: number): (number, number, number)
	return MX + x, MY + y, MZ + z
end
Mansion.W = W
function Mansion.toLocal(x: number, y: number, z: number): (number, number, number)
	return x - MX, y - MY, z - MZ
end
function Mansion.near(x: number, z: number, r: number?): boolean
	local dx, dz = x - MX, z - MZ
	local reach = r or Mansion.NEAR
	return dx * dx + dz * dz < reach * reach
end
-- Inside the fence (with margin m).
function Mansion.inside(x: number, z: number, m: number?): boolean
	local f = Mansion.FENCE + (m or 0)
	return math.abs(x - MX) < f and math.abs(z - MZ) < f
end

-- ---------------------------------------------------------------------------------------------
-- Little maths.

local function hash(a: number, b: number, seed: number): number
	local n = math.sin(a * 127.1 + b * 311.7 + seed * 74.7) * 43758.5453
	return n - math.floor(n)
end
Mansion.hash = hash
local function norm(x: number, y: number, z: number): (number, number, number)
	local l = math.sqrt(x * x + y * y + z * z)
	if l < 1e-9 then
		return 0, 1, 0
	end
	return x / l, y / l, z / l
end
local function cross(ax: number, ay: number, az: number, bx: number, by: number, bz: number): (number, number, number)
	return ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
end
local function axes(X: V3, Y: V3, Z: V3): { number }
	return { X[1], Y[1], Z[1], X[2], Y[2], Z[2], X[3], Y[3], Z[3] }
end
local function mul(a: { number }, b: { number }): { number }
	local o = table.create(9, 0)
	for i = 0, 2 do
		for j = 0, 2 do
			o[i * 3 + j + 1] = a[i * 3 + 1] * b[j + 1] + a[i * 3 + 2] * b[3 + j + 1] + a[i * 3 + 3] * b[6 + j + 1]
		end
	end
	return o
end
local function ry(a: number): { number }
	local c, s = math.cos(a), math.sin(a)
	return { c, 0, s, 0, 1, 0, -s, 0, c }
end
local function rx(a: number): { number }
	local c, s = math.cos(a), math.sin(a)
	return { 1, 0, 0, 0, c, -s, 0, s, c }
end
local function rz(a: number): { number }
	local c, s = math.cos(a), math.sin(a)
	return { c, -s, 0, s, c, 0, 0, 0, 1 }
end
local I = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
-- The yaw that turns a part's front (-Z, where its SurfaceGui text faces) to look along (fx, fz).
local function facing(fx: number, fz: number): number
	return math.atan2(-fx, -fz)
end
Mansion.facing = facing
Mansion.ry, Mansion.rz, Mansion.rx, Mansion.mul = ry, rz, rx, mul

-- ---------------------------------------------------------------------------------------------
-- Colours and materials: dark weathered stone, slate roofs, black iron, old oak.

local C = {
	stone = "#5d5764",
	stoneDark = "#45404c",
	stoneLight = "#7a7381",
	trim = "#8f8796",
	trimDark = "#6e6776",
	slate = "#2f2c38",
	slateLight = "#3d3947",
	lead = "#55606a",
	copper = "#5f8a80", -- old verdigris
	iron = "#1f1d24",
	ironLight = "#3a3742",
	oak = "#4a3326",
	oakLight = "#6b4c36",
	oakDark = "#33241b",
	glass = "#2c3446",
	glassLit = "#ffc777",
	glow = "#ffb35c",
	ghost = "#bfe6ff",
	brass = "#b8914a",
	gold = "#d8b056",
	red = "#7a2430",
	velvet = "#5a1e2c",
	cream = "#d9cdb2",
	paper = "#e6dcc2",
	ink = "#2d241c",
	grave = "#77737d",
	graveDark = "#5f5b66",
	moss = "#56663a",
	leaf = "#4e6b36",
	leafDark = "#3b5530",
	bark = "#2c2320",
	gravel = "#8d8892",
	snow = "#e9edf5",
	white = "#e8e3d6",
	black = "#16141a",
	candle = "#efe4c8",
	flame = "#ffb347",
}
Mansion.C = C

-- ---------------------------------------------------------------------------------------------
-- Pieces.

local out: { Piece } = {}
local GROUP = "out"
local function put(p: Piece): Piece
	p.group = p.group or GROUP
	table.insert(out, p)
	return p
end

local function part(n: string, s: string, x: number, y: number, z: number, w: number, h: number, d: number, c: string, m: string, r: { number }?, extra: { [string]: any }?): Piece
	local wx, wy, wz = W(x, y, z)
	local p: Piece = { n = n, s = s, x = wx, y = wy, z = wz, r = r or I, w = w, h = h, d = d, c = c, m = m }
	if extra then
		for k, val in extra do
			p[k] = val
		end
	end
	return put(p)
end
local function block(n: string, x: number, y: number, z: number, w: number, h: number, d: number, c: string, m: string, yaw: number?, extra: { [string]: any }?): Piece
	return part(n, "Block", x, y, z, w, h, d, c, m, if yaw and yaw ~= 0 then ry(yaw) else nil, extra)
end
-- A solid block (walls, floors, steps: things you stand on or can't walk through).
local function wall(n: string, x: number, y: number, z: number, w: number, h: number, d: number, c: string, m: string, extra: { [string]: any }?): Piece
	local e: { [string]: any } = { solid = true }
	if extra then
		for k, val in extra do
			e[k] = val
		end
	end
	return part(n, "Block", x, y, z, w, h, d, c, m, nil, e)
end
-- An invisible wall (keeps you out where the look is see-through: fences, railings).
local function blocker(x: number, y: number, z: number, w: number, h: number, d: number, extra: { [string]: any }?)
	local e: { [string]: any } = { solid = true, t = 1 }
	if extra then
		for k, val in extra do
			e[k] = val
		end
	end
	part("Blocker", "Block", x, y, z, w, h, d, C.iron, "SmoothPlastic", nil, e)
end
local function beam(n: string, a: V3, b: V3, w: number, h: number, c: string, m: string, extra: { [string]: any }?): Piece?
	local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
	local len = math.sqrt(dx * dx + dy * dy + dz * dz)
	if len < 0.05 then
		return nil
	end
	local zx, zy, zz = dx / len, dy / len, dz / len
	local ux, uy, uz = 0, 1, 0
	if math.abs(zy) > 0.97 then
		ux, uy, uz = 1, 0, 0
	end
	local xx, xy, xz = norm(cross(ux, uy, uz, zx, zy, zz))
	local yx, yy, yz = cross(zx, zy, zz, xx, xy, xz)
	return part(n, "Block", (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, (a[3] + b[3]) / 2, w, h, len, c, m, axes({ xx, xy, xz }, { yx, yy, yz }, { zx, zy, zz }), extra)
end
local function bar(n: string, a: V3, b: V3, rad: number, c: string, m: string, extra: { [string]: any }?): Piece?
	local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
	local len = math.sqrt(dx * dx + dy * dy + dz * dz)
	if len < 0.05 then
		return nil
	end
	local xx, xy, xz = dx / len, dy / len, dz / len
	local ux, uy, uz = 0, 1, 0
	if math.abs(xy) > 0.97 then
		ux, uy, uz = 0, 0, 1
	end
	local zx, zy, zz = norm(cross(xx, xy, xz, ux, uy, uz))
	local yx, yy, yz = cross(zx, zy, zz, xx, xy, xz)
	return part(n, "Cylinder", (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, (a[3] + b[3]) / 2, len, rad * 2, rad * 2, c, m, axes({ xx, xy, xz }, { yx, yy, yz }, { zx, zy, zz }), extra)
end
-- A drum standing up (a Cylinder turned so its axis is up), radius rad, h tall.
local function disc(n: string, x: number, y: number, z: number, rad: number, h: number, c: string, m: string, extra: { [string]: any }?): Piece
	return part(n, "Cylinder", x, y, z, h, rad * 2, rad * 2, c, m, rz(math.pi / 2), extra)
end
local function ball(n: string, x: number, y: number, z: number, w: number, h: number, d: number, c: string, m: string, yaw: number?, extra: { [string]: any }?): Piece
	return part(n, "Ball", x, y, z, w, h, d, c, m, if yaw then ry(yaw) else nil, extra)
end
-- A wedge: its high side toward +Z (as turned by yaw), sloping down to -Z.
local function wedge(n: string, x: number, y: number, z: number, w: number, h: number, d: number, c: string, m: string, yaw: number?, extra: { [string]: any }?): Piece
	return part(n, "Wedge", x, y, z, w, h, d, c, m, if yaw then ry(yaw) else nil, extra)
end
-- A sign: a thin board facing (fx, fz), its words on its front.
local function sign(n: string, x: number, y: number, z: number, w: number, h: number, fx: number, fz: number, text: string, c: string, tc: string?, extra: { [string]: any }?): Piece
	local e: { [string]: any } = { text = text, textFace = "Front", tc = tc, font = "serif" }
	if extra then
		for k, val in extra do
			e[k] = val
		end
	end
	return part(n, "Block", x, y, z, w, h, 0.3, c, "Wood", ry(facing(fx, fz)), e)
end
-- A flat triangle (an isosceles one: base middle b, apex a, half the base hw along unit u), as two
-- wedges back to back, th thick, set in from the face (spires, pyramid roofs).
local function facet(n: string, b: V3, a: V3, u: V3, hw: number, th: number, c: string, m: string, extra: { [string]: any }?)
	local vx, vy, vz = a[1] - b[1], a[2] - b[2], a[3] - b[3]
	local h = math.sqrt(vx * vx + vy * vy + vz * vz)
	vx, vy, vz = vx / h, vy / h, vz / h
	local nx, ny, nz = cross(u[1], u[2], u[3], vx, vy, vz)
	for _, sgn in { 1, -1 } do
		-- (A wedge's triangle: right angle at its +Z, -Y corner; +Z here is the facet's middle line.)
		local zx, zy, zz = -u[1] * sgn, -u[2] * sgn, -u[3] * sgn
		local xx, xy, xz = nx * sgn, ny * sgn, nz * sgn
		local cxp = b[1] + u[1] * sgn * hw / 2 + vx * h / 2 - nx * th / 2
		local cyp = b[2] + u[2] * sgn * hw / 2 + vy * h / 2 - ny * th / 2
		local czp = b[3] + u[3] * sgn * hw / 2 + vz * h / 2 - nz * th / 2
		part(n, "Wedge", cxp, cyp, czp, th, h, hw, c, m, axes({ xx, xy, xz }, { vx, vy, vz }, { zx, zy, zz }), extra)
	end
end
-- A pointed roof of `sides` flat faces from a ring of radius rad at y0 up to an apex at y1 (x, z its
-- middle), with lead rolls up its hips.
local function spire(n: string, x: number, z: number, rad: number, y0: number, y1: number, sides: number, c: string, rot: number?, snow: boolean?)
	local a0 = rot or 0
	local apex = { x, y1, z }
	local inr = rad * math.cos(math.pi / sides)
	local hw = rad * math.sin(math.pi / sides)
	for k = 0, sides - 1 do
		local a = a0 + (k + 0.5) / sides * math.pi * 2
		local ca, sa = math.cos(a), math.sin(a)
		local b = { x + ca * inr, y0, z + sa * inr }
		facet(n, b, apex, { -sa, 0, ca }, hw * 1.02, 0.6, c, "Slate")
		local ea = a0 + k / sides * math.pi * 2
		bar("Hip", { x + math.cos(ea) * rad, y0 + 0.1, z + math.sin(ea) * rad }, apex, 0.28, C.lead, "Metal")
		if snow then
			-- A skirt of snow on the lower third, narrowing with the face it lies on (a middle strip
			-- and a wedge each side), just short of the hips.
			-- (The slates are 0.6 thick, laid outside the face's plane.)
			local t, th, o0 = 0.32, 0.25, 0.7
			local rise, back = y1 - y0, inr
			local len = math.sqrt(rise * rise + back * back)
			-- (The face's slope and its outward normal.)
			local vx, vy, vz = -ca * back / len, rise / len, -sa * back / len
			local nx, ny, nz = ca * rise / len, back / len, sa * rise / len
			local h = len * t
			local w0, w1 = hw * 0.94, hw * 0.94 * (1 - t)
			local ux, uz = -sa, ca
			local mx, my, mz = b[1] + vx * h / 2 + nx * o0, b[2] + vy * h / 2 + ny * o0, b[3] + vz * h / 2 + nz * o0
			part("SpireSnow", "Block", mx, my, mz, w1 * 2, h, th, C.snow, "Snow", axes({ -ux, 0, -uz }, { vx, vy, vz }, { nx, ny, nz }), { tag = "winter" })
			for _, sgn in { 1, -1 } do
				local o = sgn * (w0 + w1) / 2
				part("SpireSnow", "Wedge", mx + ux * o, my, mz + uz * o, th, h, w0 - w1, C.snow, "Snow", axes({ -nx * sgn, -ny * sgn, -nz * sgn }, { vx, vy, vz }, { -ux * sgn, 0, -uz * sgn }), { tag = "winter" })
			end
		end
	end
end

-- The family's four crests in relief (gold on a dark shield): "Raven", "Rose", "Key", "Moon", at
-- (x, y, z) on a face looking along (fx, fz), s across.
local function crest(kind: string, x: number, y: number, z: number, fx: number, fz: number, s: number, extra: { [string]: any }?)
	local yaw = facing(fx, fz)
	local r = ry(yaw)
	local ax, az = -fz, fx -- along the face (to the viewer's right is -a... either way, symmetric)
	local function o(a: number, up: number, outn: number): (number, number, number)
		return x + ax * a + fx * outn, y + up, z + az * a + fz * outn
	end
	local gold = C.gold
	local px, py, pz = o(0, 0, 0)
	part("CrestShield", "Block", px, py + s * 0.12, pz, s, s * 0.85, 0.3, C.iron, "Slate", r, extra)
	local wx, wy, wz = o(0, -s * 0.42, 0)
	part("CrestShieldTip", "Wedge", wx + ax * s * 0.25, wy, wz + az * s * 0.25, 0.3, s * 0.35, s * 0.5, C.iron, "Slate", mul(r, ry(math.pi / 2)), extra)
	part("CrestShieldTip", "Wedge", wx - ax * s * 0.25, wy, wz - az * s * 0.25, 0.3, s * 0.35, s * 0.5, C.iron, "Slate", mul(r, ry(-math.pi / 2)), extra)
	local function g(n: string, shape: string, a: number, up: number, w: number, h: number, d: number, rr: { number }?)
		local gx, gy, gz = o(a, up, 0.2)
		part(n, shape, gx, gy, gz, w, h, d, gold, "Metal", if rr then mul(r, rr) else r, extra)
	end
	if kind == "Raven" then
		g("CrestRaven", "Ball", 0, 0, s * 0.34, s * 0.42, 0.25)
		g("CrestRaven", "Ball", s * 0.12, s * 0.27, s * 0.2, s * 0.2, 0.25)
		g("CrestRaven", "Block", s * 0.25, s * 0.27, s * 0.12, s * 0.05, 0.25)
		g("CrestRaven", "Block", -s * 0.15, s * 0.08, s * 0.42, s * 0.1, 0.22, rz(0.6))
		g("CrestRaven", "Block", -s * 0.1, -s * 0.24, s * 0.08, s * 0.2, 0.22, rz(-0.4))
	elseif kind == "Rose" then
		g("CrestRose", "Ball", 0, s * 0.12, s * 0.3, s * 0.3, 0.25)
		for k = 0, 4 do
			local a = k / 5 * math.pi * 2
			g("CrestRose", "Ball", math.cos(a) * s * 0.15, s * 0.12 + math.sin(a) * s * 0.15, s * 0.18, s * 0.18, 0.22)
		end
		g("CrestRose", "Block", 0, -s * 0.18, s * 0.05, s * 0.36, 0.22)
		g("CrestRose", "Ball", s * 0.1, -s * 0.16, s * 0.16, s * 0.08, 0.22, rz(0.5))
	elseif kind == "Key" then
		g("CrestKey", "Cylinder", 0, s * 0.2, 0.22, s * 0.28, s * 0.28, ry(math.pi / 2))
		g("CrestKey", "Block", 0, -s * 0.08, s * 0.06, s * 0.42, 0.22)
		g("CrestKey", "Block", s * 0.07, -s * 0.22, s * 0.12, s * 0.05, 0.22)
		g("CrestKey", "Block", s * 0.06, -s * 0.12, s * 0.1, s * 0.05, 0.22)
	else
		-- The Moon: a crescent (a gold disc with a shield-dark disc over its side).
		g("CrestMoon", "Cylinder", 0, s * 0.1, 0.22, s * 0.46, s * 0.46, ry(math.pi / 2))
		local mx, my, mz = o(s * 0.12, s * 0.16, 0.25)
		part("CrestMoonShade", "Cylinder", mx, my, mz, 0.24, s * 0.4, s * 0.4, C.iron, "Slate", mul(r, ry(math.pi / 2)), extra)
	end
end
Mansion.crestOf = crest

Mansion._helpers = { part = part, block = block, wall = wall, beam = beam, bar = bar, disc = disc, ball = ball, wedge = wedge, sign = sign, facet = facet, spire = spire, crest = crest, blocker = blocker }

-- A flame: a small neon heart in a soft glow (no solid shapes in fire: the Catacombs' rule).
local function flame(x: number, y: number, z: number, s: number, lamp: boolean?, extra: { [string]: any }?)
	local e: { [string]: any } = { t = 0.15, tag = "flame" }
	if extra then
		for k, val in extra do
			e[k] = val
		end
	end
	if lamp then
		e.light = { range = 14, brightness = 0.8, colour = C.flame }
	end
	ball("Flame", x, y + s * 0.35, z, s * 0.38, s * 0.8, s * 0.38, C.flame, "Neon", nil, e)
end
-- A candle on a holder at (x, y, z) (y: its foot).
local function candle(x: number, y: number, z: number, s: number, lit: boolean?, extra: { [string]: any }?)
	disc("Candle", x, y + s * 0.5, z, s * 0.11, s, C.candle, "SmoothPlastic", extra)
	if lit ~= false then
		flame(x, y + s * 1.05, z, s * 0.4, false, extra)
	end
end
Mansion._helpers.flame = flame
Mansion._helpers.candle = candle

-- ---------------------------------------------------------------------------------------------
-- The house's plan (local frame, y up from the pad's ground).

local FL0 = 3 -- the ground floor (the plinth's top)
local ST = 14 -- a storey
local FL1 = FL0 + ST -- 17
local EAVE = FL0 + ST * 2 -- 31: the attic floor, the eaves
local X0, X1, Z0, Z1 = -25, 15, -48, 48 -- the main block's outside
local BAY = { x1 = 25, z0 = -13, z1 = 13 } -- the centre bay out front
local PORCH = { x1 = 34, z0 = -11, z1 = 11 }
local RT = { x = 8, z = 57, r = 10 } -- the round (north) tower
local SQ = { x0 = -4, x1 = 16, z0 = -68, z1 = -48 } -- the square (south) tower
local KITCHEN = { x0 = -50, x1 = -31, z0 = -16, z1 = 12 } -- the kitchen's wing out back
local GLASSHOUSE = { x0 = -56, x1 = -25, z0 = -46, z1 = -22 } -- the greenhouse
local PASSAGE = { x0 = -31, x1 = -25, z0 = -21, z1 = 21 } -- the hidden servants' passage
local TOP = EAVE + 23 -- the main roof's ridge
Mansion.PLAN = { FL0 = FL0, ST = ST, FL1 = FL1, EAVE = EAVE, X0 = X0, X1 = X1, Z0 = Z0, Z1 = Z1, BAY = BAY, PORCH = PORCH, RT = RT, SQ = SQ, KITCHEN = KITCHEN, GLASSHOUSE = GLASSHOUSE, PASSAGE = PASSAGE, TOP = TOP }

local function at(x: number, y: number, z: number): { x: number, y: number, z: number }
	local wx, wy, wz = W(x, y, z)
	return { x = wx, y = wy, z = wz }
end
Mansion.at = at

-- ---------------------------------------------------------------------------------------------
-- Windows: an arched sash in a stone surround, set in a wall facing (fx, fz) at (x, y, z) (its
-- middle, on the wall's outer face). lit: the glass glows warm at night (tag "night").

Mansion.WINDOWS = {} :: { { number } }
local function window(x: number, y: number, z: number, fx: number, fz: number, w: number, h: number, kind: string?)
	if GROUP == "out" then
		table.insert(Mansion.WINDOWS, { x, y, z, fx, fz, w, h })
	end
	local yaw = facing(fx, fz)
	local r = ry(yaw)
	-- (Along the wall: (ax, az); out of it: (fx, fz).)
	local ax, az = -fz, fx
	local function o(a: number, up: number, outn: number): (number, number, number)
		return x + ax * a + fx * outn, y + up, z + az * a + fz * outn
	end
	-- The window sits on the wall's face (the wall is solid behind it): a dark backing (the unlit room
	-- behind), a warm glow over it after dark where a lamp's lit, then the glass, its arch over all.
	local bx, by, bz = o(0, 0, 0.03)
	part("WindowDark", "Block", bx, by, bz, w, h, 0.06, "#14131a", "SmoothPlastic", r)
	local bax, bay, baz = o(0, h / 2, 0.03)
	part("WindowDarkArch", "Cylinder", bax, bay, baz, 0.06, w, w, "#14131a", "SmoothPlastic", mul(r, ry(math.pi / 2)))
	if kind == "lit" or kind == "ghost" then
		local col = if kind == "lit" then C.glassLit else C.ghost
		local lx, ly, lz = o(0, 0, 0.07)
		part(if kind == "lit" then "NightGlow" else "GhostGlow", "Block", lx, ly, lz, w, h, 0.04, col, "Neon", r, { tag = "night", t = if kind == "lit" then 0.1 else 0.35 })
		local lax, lay, laz = o(0, h / 2, 0.07)
		part(if kind == "lit" then "NightGlow" else "GhostGlow", "Cylinder", lax, lay, laz, 0.04, w, w, col, "Neon", mul(r, ry(math.pi / 2)), { tag = "night", t = if kind == "lit" then 0.1 else 0.35 })
	end
	local gx, gy, gz = o(0, 0, 0.12)
	part("Glass", "Block", gx, gy, gz, w, h, 0.05, C.glass, "Glass", r, { t = 0.45, refl = 0.12 })
	-- Sash bars: one up the middle, two across.
	local mx, my, mz = o(0, w / 8, 0.2)
	part("Sash", "Block", mx, my, mz, 0.22, h + w / 4, 0.12, C.oakDark, "Wood", r, { fine = true })
	for _, k in { -0.18, 0.2 } do
		local sx, sy, sz = o(0, h * k, 0.2)
		part("Sash", "Block", sx, sy, sz, w, 0.22, 0.12, C.oakDark, "Wood", r, { fine = true })
	end
	-- The stone surround: jambs, the arch's voussoirs, a keystone, the sill and its corbels.
	for _, sgn in { -1, 1 } do
		local jx, jy, jz = o(sgn * (w / 2 + 0.35), 0, 0.15)
		part("Jamb", "Block", jx, jy, jz, 0.7, h + 0.2, 0.9, C.trim, "Limestone", r)
	end
	local arcN = 7
	for i = 0, arcN - 1 do
		local t = (i + 0.5) / arcN * math.pi
		local rr = w / 2 + 0.35
		local vx, vy, vz = o(math.cos(t) * rr, h / 2 + math.sin(t) * rr, 0.18)
		part("Voussoir", "Block", vx, vy, vz, 0.75, w * 0.5 / arcN * 3.3, 0.96, C.trim, "Limestone", mul(r, rz(t - math.pi / 2)), { fine = true })
	end
	local kx, ky, kz = o(0, h / 2 + w / 2 + 0.73, 0.3)
	part("Keystone", "Block", kx, ky, kz, 0.95, 1.4, 1.1, C.trimDark, "Limestone", r)
	local sx, sy, sz = o(0, -h / 2 - 0.3, 0.45)
	part("Sill", "Block", sx, sy, sz, w + 1.8, 0.55, 1.5, C.trim, "Limestone", r)
	for _, sgn in { -1, 1 } do
		local cx, cy, cz = o(sgn * (w / 2 + 0.3), -h / 2 - 0.9, 0.4)
		part("Corbel", "Block", cx, cy, cz, 0.55, 0.7, 0.9, C.trimDark, "Limestone", r, { fine = true })
	end
end

-- A run of quoins (alternating long and short stones) up a corner from y0 to y1.
local function quoins(x: number, z: number, y0: number, y1: number, fx: number, fz: number, gx: number, gz: number)
	-- (fx, fz) and (gx, gz): the two faces' outward directions.
	local y = y0
	local k = 0
	while y + 1.6 <= y1 do
		local long = k % 2 == 0
		local la = if long then 3 else 1.8
		-- One stone along each face, wrapping the corner.
		block("Quoin", x + fx * 0.25 - gx * (la / 2 - 0.6), y + 0.8, z + fz * 0.25 - gz * (la / 2 - 0.6), if math.abs(gx) > 0.5 then la else 1.2, 1.5, if math.abs(gz) > 0.5 then la else 1.2, C.trim, "Limestone")
		block("Quoin", x + gx * 0.25 - fx * ((if long then 1.8 else 3) / 2 - 0.6), y + 0.8, z + gz * 0.25 - fz * ((if long then 1.8 else 3) / 2 - 0.6), if math.abs(fx) > 0.5 then (if long then 1.8 else 3) else 1.2, 1.5, if math.abs(fz) > 0.5 then (if long then 1.8 else 3) else 1.2, C.trim, "Limestone", nil, { fine = true })
		y += 1.6
		k += 1
	end
end

-- A plane of roof (slate) from eave line a0..a1 at (low) to ridge, as a thin slab, tilted.
-- (ox, oz): the way down the slope (outward), run: how far out it reaches, rise: how high it climbs.
local function roofPlane(n: string, cx: number, cz: number, along: number, run: number, rise: number, yLow: number, ox: number, oz: number, extra: { [string]: any }?)
	local len = math.sqrt(run * run + rise * rise)
	local slope = math.atan2(rise, run)
	-- A slab: X along the ridge, Z down the slope (outward), Y its thickness.
	local yaw = math.atan2(ox, oz) -- turns +Z to (ox, oz)
	local r = mul(ry(yaw), rx(slope))
	local mx, my, mz = cx - ox * run / 2, yLow + rise / 2, cz - oz * run / 2
	part(n, "Block", mx, my, mz, along, 0.8, len, C.slate, "Slate", r, extra)
	-- Rows of slates: a lip every few studs down the slope.
	local rows = math.floor(len / 2.6)
	for i = 1, rows - 1 do
		local t = i / rows
		-- (Up the slope from the eave (cx, yLow) toward the ridge, lifted off the slab along its normal.)
		local px, py, pz = cx - ox * run * t, yLow + rise * t, cz - oz * run * t
		local sn, cs = math.sin(slope), math.cos(slope)
		part("SlateRow", "Block", px + ox * sn * 0.46, py + cs * 0.46, pz + oz * sn * 0.46, along, 0.14, 0.5, C.slateLight, "Slate", r, { fine = true })
	end
	-- Snow lying on it in winter (tag "winter"), thicker toward the bottom.
	part("RoofSnow", "Block", mx + ox * math.sin(slope) * 0.5, my + 0.5 * math.cos(slope), mz + oz * math.sin(slope) * 0.5, along - 0.4, 0.3, len * 0.92, C.snow, "Snow", r, { tag = "winter" })
end

-- A gable roof over the box x0..x1 (ridge along z) or z0..z1 (ridge along x), eaves at y.
local function gableRoof(n: string, x0: number, x1: number, z0: number, z1: number, y: number, rise: number, alongZ: boolean, over: number)
	if alongZ then
		local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
		local half = (x1 - x0) / 2 + over
		local len = z1 - z0 + over * 2
		roofPlane(n, cx + half, cz, len, half, rise, y - over * rise / half, 1, 0)
		roofPlane(n, cx - half, cz, len, half, rise, y - over * rise / half, -1, 0)
		-- Gable ends: two wedges filling the triangle at each end.
		for _, ez in { z0 + 0.5, z1 - 0.5 } do
			local hw = (x1 - x0) / 2
			-- (A wedge's tall side faces its +Z: turned to face the ridge in the middle.)
			wedge("Gable", cx + hw / 2, y + rise / 2, ez, 1, rise, hw, C.stone, "Brick", -math.pi / 2)
			wedge("Gable", cx - hw / 2, y + rise / 2, ez, 1, rise, hw, C.stone, "Brick", math.pi / 2)
		end
		-- The ridge: a lead roll and iron cresting.
		bar("Ridge", { cx, y + rise + 0.3, z0 - over }, { cx, y + rise + 0.3, z1 + over }, 0.45, C.lead, "Metal")
		local n2 = math.floor(len / 2.4)
		for i = 0, n2 do
			local zz = z0 - over + i * len / n2
			bar("Cresting", { cx, y + rise + 0.6, zz }, { cx, y + rise + 1.9, zz }, 0.08, C.iron, "Metal", { fine = true })
			if i % 2 == 0 then
				ball("CrestTip", cx, y + rise + 2.0, zz, 0.3, 0.45, 0.3, C.iron, "Metal", nil, { fine = true })
			end
		end
	else
		local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
		local half = (z1 - z0) / 2 + over
		local len = x1 - x0 + over * 2
		roofPlane(n, cx, cz + half, len, half, rise, y - over * rise / half, 0, 1)
		roofPlane(n, cx, cz - half, len, half, rise, y - over * rise / half, 0, -1)
		for _, ex in { x0 + 0.5, x1 - 0.5 } do
			local hw = (z1 - z0) / 2
			wedge("Gable", ex, y + rise / 2, cz + hw / 2, 1, rise, hw, C.stone, "Brick", math.pi)
			wedge("Gable", ex, y + rise / 2, cz - hw / 2, 1, rise, hw, C.stone, "Brick", 0)
		end
		bar("Ridge", { x0 - over, y + rise + 0.3, cz }, { x1 + over, y + rise + 0.3, cz }, 0.45, C.lead, "Metal")
	end
end

-- A wall of stone (solid) from (x0, z0) to (x1, z1) on the box's outline, y0..y1, with a plinth,
-- storey bands and a cornice handled by the caller.
local function stoneBox(x0: number, x1: number, z0: number, z1: number, y0: number, y1: number, colour: string?)
	local c = colour or C.stone
	local h = y1 - y0
	local my = (y0 + y1) / 2
	wall("Wall", (x0 + x1) / 2, my, z0 + 0.5, x1 - x0, h, 1, c, "Brick")
	wall("Wall", (x0 + x1) / 2, my, z1 - 0.5, x1 - x0, h, 1, c, "Brick")
	wall("Wall", x0 + 0.5, my, (z0 + z1) / 2, 1, h, z1 - z0 - 2, c, "Brick")
	wall("Wall", x1 - 0.5, my, (z0 + z1) / 2, 1, h, z1 - z0 - 2, c, "Brick")
end

-- A band of trim round a box at y (a string course), h tall, standing out `out` studs.
local function band(x0: number, x1: number, z0: number, z1: number, y: number, h: number, outBy: number, colour: string?, gap: { number }?, skipX0: boolean?)
	local c = colour or C.trim
	block("Band", (x0 + x1) / 2, y, z0 - outBy / 2 + 0.25, x1 - x0 + outBy * 2, h, outBy + 0.5, c, "Limestone")
	block("Band", (x0 + x1) / 2, y, z1 + outBy / 2 - 0.25, x1 - x0 + outBy * 2, h, outBy + 0.5, c, "Limestone")
	if not skipX0 then
		block("Band", x0 - outBy / 2 + 0.25, y, (z0 + z1) / 2, outBy + 0.5, h, z1 - z0, c, "Limestone")
	end
	-- (The east side stops either side of the bay: the foyer runs on through it.)
	if gap then
		for _, seg in { { z0, gap[1] }, { gap[2], z1 } } do
			block("Band", x1 + outBy / 2 - 0.25, y, (seg[1] + seg[2]) / 2, outBy + 0.5, h, seg[2] - seg[1], c, "Limestone")
		end
	else
		block("Band", x1 + outBy / 2 - 0.25, y, (z0 + z1) / 2, outBy + 0.5, h, z1 - z0, c, "Limestone")
	end
end

-- ---------------------------------------------------------------------------------------------
-- The house's outside.

local function exterior()
	-- The plinth all round, with steps up to the porch handled below.
	block("Plinth", (X0 + X1) / 2, FL0 / 2 - 0.525, 0, X1 - X0 + 2.4, FL0 + 0.95, Z1 - Z0 + 2.4, C.stoneDark, "Cobblestone", nil, { solid = true })
	block("Plinth", (BAY.x1 + X1) / 2, FL0 / 2 - 0.525, 0, BAY.x1 - X1 + 2.4, FL0 + 0.95, BAY.z1 - BAY.z0 + 2.4, C.stoneDark, "Cobblestone", nil, { solid = true })
	block("PlinthCap", (X0 + X1) / 2, FL0 - 0.15, Z0 - 1.1, X1 - X0 + 2.8, 0.4, 0.6, C.trim, "Limestone")
	block("PlinthCap", (X0 + X1) / 2, FL0 - 0.15, Z1 + 1.1, X1 - X0 + 2.8, 0.4, 0.6, C.trim, "Limestone")
	block("PlinthCap", X1 + 1.1, FL0 - 0.15, (Z0 + BAY.z0) / 2, 0.6, 0.4, BAY.z0 - Z0 + 1.2, C.trim, "Limestone")
	block("PlinthCap", X1 + 1.1, FL0 - 0.15, (Z1 + BAY.z1) / 2, 0.6, 0.4, Z1 - BAY.z1 + 1.2, C.trim, "Limestone")

	-- The main block's walls: two storeys (with door and window openings left by the rooms'
	-- own walls inside: the outer face here is the outside skin, windows set into it).
	-- Front (east) face, either side of the bay.
	local function frontRun(z0: number, z1: number)
		wall("Wall", X1 - 0.5, (FL0 + EAVE) / 2, (z0 + z1) / 2, 1, EAVE - FL0, z1 - z0, C.stone, "Brick")
	end
	frontRun(Z0, BAY.z0)
	frontRun(BAY.z1, Z1)
	wall("Wall", X0 + 0.5, (FL0 + EAVE) / 2, 0, 1, EAVE - FL0, Z1 - Z0, C.stone, "Brick")
	wall("Wall", (X0 + X1) / 2, (FL0 + EAVE) / 2, Z0 + 0.5, X1 - X0 - 2, EAVE - FL0, 1, C.stone, "Brick")
	wall("Wall", (X0 + X1) / 2, (FL0 + EAVE) / 2, Z1 - 0.5, X1 - X0 - 2, EAVE - FL0, 1, C.stone, "Brick")
	-- Storey band, cornice with dentils, quoins.
	band(X0, X1, Z0, Z1, FL1, 0.9, 0.7, nil, { BAY.z0, BAY.z1 })
	band(X0, X1, Z0, Z1, EAVE - 0.6, 1.4, 1.2, nil, { BAY.z0, BAY.z1 })
	band(X0, X1, Z0, Z1, EAVE - 1.6, 0.5, 0.6, C.trimDark, { BAY.z0, BAY.z1 })
	for zz = Z0 + 1.5, Z1 - 1.5, 2.6 do
		if zz < BAY.z0 - 0.5 or zz > BAY.z1 + 0.5 then
			block("Dentil", X1 + 0.45, EAVE - 2.3, zz, 0.9, 0.9, 0.9, C.trim, "Limestone", nil, { fine = true })
		end
	end
	for xx = X0 + 1.5, X1 - 1.5, 2.6 do
		block("Dentil", xx, EAVE - 2.3, Z0 - 0.45, 0.9, 0.9, 0.9, C.trim, "Limestone", nil, { fine = true })
		block("Dentil", xx, EAVE - 2.3, Z1 + 0.45, 0.9, 0.9, 0.9, C.trim, "Limestone", nil, { fine = true })
	end
	quoins(X1, Z0, FL0, EAVE - 2, 1, 0, 0, -1)
	quoins(X1, Z1, FL0, EAVE - 2, 1, 0, 0, 1)
	quoins(X0, Z0, FL0, EAVE - 2, -1, 0, 0, -1)
	quoins(X0, Z1, FL0, EAVE - 2, -1, 0, 0, 1)

	-- Front windows: two storeys, three a side of the bay (lit and dark as the rooms are).
	local lit = { ["0,-38"] = "lit", ["1,-24"] = "lit", ["1,38"] = "ghost", ["0,24"] = "lit" }
	for s = 0, 1 do
		for _, wz in { -40, -31, -22, 22, 31, 40 } do
			local y = FL0 + ST * s + 7
			window(X1, y, wz, 1, 0, 4.2, 7, lit[`{s},{wz}`])
		end
	end
	-- Side windows (north: the library, south: dining room and music room).
	for s = 0, 1 do
		for _, wx in { -16, -5, 6 } do
			window(wx, FL0 + ST * s + 7, Z1, 0, 1, 4, 7, if s == 1 and wx == -5 then "lit" else nil)
			window(wx, FL0 + ST * s + 7, Z0, 0, -1, 4, 7, if s == 0 and wx == 6 then "lit" else nil)
		end
	end
	-- Back windows, upstairs only (the kitchen wing and passage are against the ground floor).
	for _, wz in { -38, -28, 28, 38 } do
		window(X0, FL1 + 7, wz, -1, 0, 4, 7, nil)
	end

	-- The main roof: a steep gable, ridge along z, with hips of slate, dormers and chimneys.
	gableRoof("Roof", X0, X1, Z0, Z1, EAVE, TOP - EAVE, true, 1.6)
	-- Dormers on the front slope, lighting the attic.
	for _, dz in { -34, -22, 22, 34 } do
		local dx = X1 - 6
		local base = EAVE + 4.5
		wall("Dormer", dx, base + 4, dz, 8, 8, 7.5, C.stone, "Brick")
		window(dx + 4, base + 3.6, dz, 1, 0, 3, 4.2, if dz == 22 then "ghost" else nil)
		gableRoof("DormerRoof", dx - 4, dx + 4.6, dz - 3.75, dz + 3.75, base + 8, 3.6, false, 0.6)
		block("DormerCheek", dx, base + 0.42, dz, 8.2, 0.8, 7.9, C.trimDark, "Limestone")
	end
	-- Chimneys: tall stacks with corbelled caps and clay pots.
	for _, c in { { -14, -30 }, { -14, 30 }, { -5, -2 } } do
		local cx, cz = c[1], c[2]
		local y0 = EAVE + 8
		wall("Chimney", cx, (y0 + TOP + 12) / 2, cz, 5, TOP + 12 - y0, 6, C.stoneDark, "Brick")
		block("ChimneyBand", cx, TOP + 6, cz, 5.6, 0.7, 6.6, C.trim, "Limestone")
		block("ChimneyCap", cx, TOP + 12.3, cz, 6.4, 0.9, 7.4, C.trim, "Limestone")
		block("ChimneyCap", cx, TOP + 11.6, cz, 5.8, 0.6, 6.8, C.trimDark, "Limestone", nil, { fine = true })
		for _, oz in { -1.5, 1.5 } do
			disc("ChimneyPot", cx, TOP + 14, cz + oz, 0.9, 2.6, "#7a4a3a", "Brick")
			disc("ChimneyPotLip", cx, TOP + 15.4, cz + oz, 1.05, 0.3, "#6a3e30", "Brick", { fine = true })
		end
	end

	-- The centre bay: three storeys up into its own steep gable, a round window under it.
	local bh = EAVE + 8
	wall("Bay", (X1 + BAY.x1) / 2, (FL0 + bh) / 2, BAY.z0 + 0.5, BAY.x1 - X1, bh - FL0, 1, C.stone, "Brick")
	wall("Bay", (X1 + BAY.x1) / 2, (FL0 + bh) / 2, BAY.z1 - 0.5, BAY.x1 - X1, bh - FL0, 1, C.stone, "Brick")
	-- Its front: solid either side of the door, over the door, and up to the gable.
	wall("Bay", BAY.x1 - 0.5, (FL0 + bh) / 2, -9, 1, bh - FL0, 8, C.stone, "Brick")
	wall("Bay", BAY.x1 - 0.5, (FL0 + bh) / 2, 9, 1, bh - FL0, 8, C.stone, "Brick")
	wall("Bay", BAY.x1 - 0.5, (FL0 + 15 + bh) / 2, 0, 1, bh - FL0 - 15, 10, C.stone, "Brick")
	band(X1, BAY.x1, BAY.z0, BAY.z1, FL1, 0.9, 0.7, nil, nil, true)
	band(X1, BAY.x1, BAY.z0, BAY.z1, EAVE - 0.6, 1.4, 1.2, nil, nil, true)
	quoins(BAY.x1, BAY.z0, FL0, bh, 1, 0, 0, -1)
	quoins(BAY.x1, BAY.z1, FL0, bh, 1, 0, 0, 1)
	for _, wz in { -6.5, 6.5 } do
		window(BAY.x1, FL1 + 7, wz, 1, 0, 3.4, 7.5, if wz < 0 then "lit" else nil)
	end
	window(BAY.x1, EAVE + 3.5, 0, 1, 0, 3, 4.5, "ghost")
	gableRoof("BayRoof", X1 - 2, BAY.x1, BAY.z0, BAY.z1, bh, 15, false, 1.4)
	-- The rose window in the gable: a round of glass with tracery.
	do
		local ry0 = bh + 5.5
		part("RoseRing", "Cylinder", BAY.x1 + 0.1, ry0, 0, 0.4, 8.2, 8.2, C.trim, "Limestone")
		part("RoseDark", "Cylinder", BAY.x1 + 0.32, ry0, 0, 0.04, 7.2, 7.2, "#14131a", "SmoothPlastic")
		part("Rose", "Cylinder", BAY.x1 + 0.36, ry0, 0, 0.04, 7.2, 7.2, C.ghost, "Neon", nil, { tag = "night", t = 0.3 })
		part("RoseGlass", "Cylinder", BAY.x1 + 0.42, ry0, 0, 0.05, 7.2, 7.2, C.glass, "Glass", nil, { t = 0.45 })
		for k = 0, 5 do
			local a = k * math.pi / 6
			part("Tracery", "Block", BAY.x1 + 0.5, ry0, 0, 0.12, 7, 0.28, C.trimDark, "Limestone", rx(a), { fine = k % 3 ~= 0 })
		end
		part("RoseBoss", "Cylinder", BAY.x1 + 0.55, ry0, 0, 0.2, 1.6, 1.6, C.trim, "Limestone")
	end

	-- The front door: tall double doors of oak under a fanlight, iron studs and ring pulls. Shut
	-- (solid) until it's opened at midnight (tag "doorShut"; "doorOpen" swung in).
	do
		local dx = BAY.x1 - 0.4
		for _, sgn in { -1, 1 } do
			block("FrontDoor", dx, FL0 + 6, sgn * 2.5, 0.6, 12, 5, C.oak, "Wood", nil, { solid = true, tag = "doorShut" })
			-- Panels and studs.
			for _, py in { FL0 + 3, FL0 + 8.6 } do
				block("DoorPanel", dx + 0.35, py, sgn * 2.5, 0.2, 3.8, 3.4, C.oakLight, "Wood", nil, { tag = "doorShut", fine = true })
			end
			for k = 0, 3 do
				for j = -1, 1 do
					ball("Stud", dx + 0.4, FL0 + 1.5 + k * 3, sgn * 2.5 + j * 1.5, 0.3, 0.3, 0.3, C.iron, "Metal", nil, { tag = "doorShut", fine = true })
				end
			end
			bar("RingPull", { dx + 0.45, FL0 + 6, sgn * 0.9 - 0.4 }, { dx + 0.45, FL0 + 6, sgn * 0.9 + 0.4 }, 0.08, C.brass, "Metal", { tag = "doorShut" })
			part("RingPull", "Cylinder", dx + 0.45, FL0 + 5.4, sgn * 0.9, 0.12, 1.2, 1.2, C.brass, "Metal", nil, { tag = "doorShut" })
			-- Open: swung in against the hall's walls.
			block("FrontDoor", BAY.x1 - 3, FL0 + 6, sgn * 4.7, 5, 12, 0.6, C.oak, "Wood", nil, { tag = "doorOpen" })
		end
		-- The frame, fanlight and the date over it.
		block("DoorFrame", dx + 0.2, FL0 + 12.6, 0, 0.9, 1.2, 11.4, C.trim, "Limestone")
		for _, sgn in { -1, 1 } do
			block("DoorFrame", dx + 0.2, FL0 + 6, sgn * 5.35, 0.9, 12, 0.9, C.trim, "Limestone")
		end
		part("Fanlight", "Cylinder", dx, FL0 + 13.2, 0, 0.3, 9.4, 9.4, C.glassLit, "Neon", nil, { tag = "night", t = 0.3 })
		part("Fanlight", "Cylinder", dx + 0.1, FL0 + 13.2, 0, 0.3, 9.6, 9.6, C.glass, "Glass", nil, { t = 0.45 })
		block("FanlightCut", dx + 0.1, FL0 + 10.39, 0, 0.6, 5.58, 10, C.stone, "Brick", nil, {})
		for k = 1, 5 do
			local a = k * math.pi / 6
			part("FanBar", "Block", dx + 0.3, FL0 + 13.2 + math.sin(a) * 2.4, math.cos(a) * 2.4, 0.2, 4.6, 0.2, C.iron, "Metal", rx(-(math.pi / 2 - a)), { fine = true })
		end
	end

	-- The porch: four columns, a pediment with the family crest, lanterns, and the steps.
	do
		local px = PORCH.x1
		for _, cz in { -9.5, -6, 6, 9.5 } do
			disc("Column", px - 2, FL0 + 7, cz, 0.85, 13, C.trim, "Limestone")
			block("ColumnBase", px - 2, FL0 + 0.5, cz, 2.2, 1, 2.2, C.trim, "Limestone")
			block("ColumnCap", px - 2, FL0 + 13.6, cz, 2.4, 1.2, 2.4, C.trim, "Limestone")
			-- Fluting.
			for k = 0, 5 do
				local a = k * math.pi / 3
				part("Flute", "Block", px - 2 + math.cos(a) * 0.82, FL0 + 7, cz + math.sin(a) * 0.82, 0.12, 11.6, 0.12, C.trimDark, "Limestone", nil, { fine = true })
			end
		end
		-- The porch's floor (level with the hall) and its steps down to the drive.
		wall("PorchFloor", (BAY.x1 + px) / 2, FL0 - 0.5, 0, px - BAY.x1, 1, PORCH.z1 - PORCH.z0 + 2, C.stoneLight, "Slate")
		for k = 1, 4 do
			wall("Step", px + k * 1.4 - 0.7, FL0 - 0.75 * k + 0.375 - 0.5, 0, 1.4 + 0.2, 0.75 * k + 0.25, 14 + k * 1.2, C.stoneLight, "Slate")
		end
		-- (A hidden ramp under the steps, so cars and walkers glide up: Roblox steps catch feet.)
		part("StepRamp", "Wedge", px + 3, FL0 / 2, 0, 12, FL0, 6, C.stoneLight, "Slate", ry(-math.pi / 2), { solid = true, t = 1 })
		block("Entablature", px - 2, FL0 + 14.8, 0, 3.4, 1.6, PORCH.z1 - PORCH.z0 + 1.6, C.trim, "Limestone")
		block("Entablature", (BAY.x1 + px) / 2 - 0.4, FL0 + 14.8, PORCH.z0 - 0.4, px - BAY.x1, 1.6, 1.4, C.trim, "Limestone")
		block("Entablature", (BAY.x1 + px) / 2 - 0.4, FL0 + 14.8, PORCH.z1 + 0.4, px - BAY.x1, 1.6, 1.4, C.trim, "Limestone")
		block("PorchCeiling", (BAY.x1 + px) / 2, FL0 + 13.9, 0, px - BAY.x1, 0.4, PORCH.z1 - PORCH.z0, C.oakDark, "Wood")
		-- Pediment: a low triangle (two wedges) with a raven crest.
		wedge("Pediment", px - 2, FL0 + 17.2, 5.75, 1.6, 3.2, 11.5, C.trim, "Limestone", math.pi)
		wedge("Pediment", px - 2, FL0 + 17.2, -5.75, 1.6, 3.2, 11.5, C.trim, "Limestone", 0)
		gableRoof("PorchRoof", BAY.x1, px - 1, PORCH.z0 - 0.8, PORCH.z1 + 0.8, FL0 + 15.6, 3.4, false, 0.6)
		-- The crest: a shield with a raven on it.
		block("Crest", px - 1.1, FL0 + 17, 0, 0.3, 2.2, 1.8, C.trimDark, "Limestone")
		wedge("Crest", px - 1.1, FL0 + 15.6, 0, 0.3, 0.6, 1.8, C.trimDark, "Limestone", 0, { fine = true })
		ball("Raven", px - 0.9, FL0 + 17.2, 0, 0.3, 0.9, 0.7, C.black, "SmoothPlastic", nil, { fine = true })
		-- Lanterns either side of the door (lit at night).
		for _, sgn in { -1, 1 } do
			local lz = sgn * 6.8
			block("LanternArm", BAY.x1 + 0.8, FL0 + 10.4, lz, 1.6, 0.25, 0.25, C.iron, "Metal")
			block("LanternTop", BAY.x1 + 1.6, FL0 + 10.8, lz, 1.3, 0.3, 1.3, C.iron, "Metal")
			part("LanternTop", "Wedge", BAY.x1 + 1.6, FL0 + 11.2, lz, 1.3, 0.5, 1.3, C.iron, "Metal", nil, { fine = true })
			block("LanternGlass", BAY.x1 + 1.6, FL0 + 9.7, lz, 1, 1.8, 1, C.glassLit, "Neon", nil, { tag = "night", t = 0.2, light = { range = 18, brightness = 1, colour = C.glow } })
			block("LanternGlassDay", BAY.x1 + 1.6, FL0 + 9.7, lz, 1.02, 1.82, 1.02, C.glass, "Glass", nil, { t = 0.5 })
			for _, o in { { -0.5, -0.5 }, { -0.5, 0.5 }, { 0.5, -0.5 }, { 0.5, 0.5 } } do
				block("LanternFrame", BAY.x1 + 1.6 + o[1], FL0 + 9.7, lz + o[2], 0.12, 1.9, 0.12, C.iron, "Metal", nil, { fine = true })
			end
		end
		-- A brass knocker, a boot scraper and a mat.
		ball("Knocker", BAY.x1, FL0 + 7.5, 0, 0.5, 0.5, 0.5, C.brass, "Metal", nil, { tag = "doorShut" })
		part("Knocker", "Cylinder", BAY.x1 + 0.05, FL0 + 6.8, 0, 0.12, 1.3, 1.3, C.brass, "Metal", nil, { tag = "doorShut" })
		block("DoorMat", BAY.x1 + 2.2, FL0 + 0.05, 0, 3, 0.1, 6, "#5a3d2c", "Fabric")
		block("Scraper", BAY.x1 + 3.6, FL0 + 0.5, 4.5, 0.2, 0.8, 1.4, C.iron, "Metal", nil, { fine = true })
	end

	-- The round tower (north-east corner): four storeys and a tall slate spire with a weathervane.
	do
		local th = FL0 + ST * 3 + 4 -- 49: the top of its wall
		local segs = 16
		for k = 0, segs - 1 do
			local a = (k + 0.5) / segs * math.pi * 2
			local c, s = math.cos(a), math.sin(a)
			local w = 2 * RT.r * math.sin(math.pi / segs) + 0.4
			part("TowerWall", "Block", RT.x + c * (RT.r - 0.5), (FL0 + th) / 2, RT.z + s * (RT.r - 0.5), 1, th - FL0, w, C.stone, "Brick", ry(-a), { solid = true })
		end
		disc("TowerPlinth", RT.x, FL0 / 2 - 0.525, RT.z, RT.r + 1.2, FL0 + 0.95, C.stoneDark, "Cobblestone", { solid = true })
		for s = 1, 3 do
			-- (A ring of stones, not a disc: the rooms inside are at these heights.)
			for k = 0, segs - 1 do
				local a = (k + 0.5) / segs * math.pi * 2
				local w = 2 * (RT.r + 0.6) * math.sin(math.pi / segs) + 0.3
				part("TowerBand", "Block", RT.x + math.cos(a) * (RT.r + 0.1), FL0 + ST * s, RT.z + math.sin(a) * (RT.r + 0.1), 1, 0.8, w, C.trim, "Limestone", ry(-a))
			end
		end
		disc("TowerCornice", RT.x, th - 0.4, RT.z, RT.r + 1.3, 1.4, C.trim, "Limestone")
		disc("TowerCornice", RT.x, th - 1.6, RT.z, RT.r + 0.8, 0.6, C.trimDark, "Limestone")
		-- Corbels round under the cornice.
		for k = 0, 23 do
			local a = k / 24 * math.pi * 2
			block("TowerCorbel", RT.x + math.cos(a) * (RT.r + 0.4), th - 2.6, RT.z + math.sin(a) * (RT.r + 0.4), 0.8, 1, 0.8, C.trim, "Limestone", -a, { fine = true })
		end
		-- Windows round it, facing out (east and north, and west over the attic).
		for s = 0, 2 do
			-- (Three storeys of them: the fourth would stand in the spire, among its lucarnes.)
			for _, a in { 0.2, 1.3, 2.6 } do
				if not (s == 0 and a > 2) then
					local fx, fz = math.cos(a), math.sin(a)
					window(RT.x + fx * RT.r, FL0 + ST * s + 7, RT.z + fz * RT.r, fx, fz, 3, 6, if s == 2 and a < 1 then "ghost" elseif s == 1 and a > 1 and a < 2 then "lit" else nil)
				end
			end
		end
		-- The spire: a tall eight-sided cone of slate with lead hips, a ring of little lucarnes
		-- (pointed dormer vents) round its foot, then a finial and the vane.
		local sh = 34
		spire("Spire", RT.x, RT.z, RT.r + 1.9, th, th + sh, 8, C.slate, 0, true)
		for k = 0, 3 do
			local a = (k + 0.5) / 4 * math.pi * 2 + math.pi / 8
			local ca, sa = math.cos(a), math.sin(a)
			local lr = RT.r - 0.6
			local lx, lz = RT.x + ca * lr, RT.z + sa * lr
			part("Lucarne", "Block", lx, th + 3.2, lz, 2.6, 4, 2.2, C.slate, "Slate", ry(-a + math.pi / 2), nil)
			part("LucarneVent", "Block", lx + ca * 1.12, th + 3, lz + sa * 1.12, 1.6, 2.6, 0.1, C.black, "SmoothPlastic", ry(-a + math.pi / 2))
			for j = 0, 2 do
				part("LucarneSlat", "Block", lx + ca * 1.2, th + 2.1 + j * 0.8, lz + sa * 1.2, 1.6, 0.15, 0.25, C.lead, "Metal", ry(-a + math.pi / 2), { fine = true })
			end
			spire("LucarneRoof", lx, lz, 1.9, th + 5.2, th + 8.4, 4, C.slate, -a + math.pi / 4, false)
		end
		disc("SpireLip", RT.x, th + 0.3, RT.z, RT.r + 2.1, 0.6, C.lead, "Metal")
		bar("Finial", { RT.x, th + sh, RT.z }, { RT.x, th + sh + 6, RT.z }, 0.18, C.iron, "Metal")
		ball("FinialBall", RT.x, th + sh + 1.5, RT.z, 0.9, 0.9, 0.9, C.brass, "Metal")
		-- The weathervane: a raven on an arrow.
		block("VaneArrow", RT.x, th + sh + 5, RT.z, 4, 0.15, 0.15, C.iron, "Metal", 0.6)
		part("VaneTail", "Wedge", RT.x - 1.6, th + sh + 5, RT.z + 1.1, 0.1, 1, 1.2, C.iron, "Metal", ry(0.6 + math.pi / 2))
		ball("VaneRaven", RT.x + 0.4, th + sh + 5.7, RT.z - 0.28, 0.6, 0.8, 1.3, C.black, "SmoothPlastic", 0.6)
		for k = 0, 3 do
			local a = k * math.pi / 2
			block("VaneLetter", RT.x + math.cos(a) * 1.4, th + sh + 3.6, RT.z + math.sin(a) * 1.4, 0.5, 0.5, 0.12, C.iron, "Metal", -a + math.pi / 2, { fine = true })
			bar("VaneArm", { RT.x, th + sh + 3.6, RT.z }, { RT.x + math.cos(a) * 1.25, th + sh + 3.6, RT.z + math.sin(a) * 1.25 }, 0.06, C.iron, "Metal")
		end
	end

	-- The square tower (south-east corner): four storeys, a mansard of slate and a widow's walk
	-- round a little copper observatory dome.
	do
		local th = FL0 + ST * 3 + 4
		local cx, cz = (SQ.x0 + SQ.x1) / 2, (SQ.z0 + SQ.z1) / 2
		local w = SQ.x1 - SQ.x0
		block("TowerPlinth", cx, FL0 / 2 - 0.525, cz, w + 2.4, FL0 + 0.95, w + 2.4, C.stoneDark, "Cobblestone", nil, { solid = true })
		stoneBox(SQ.x0, SQ.x1, SQ.z0, SQ.z1, FL0, th)
		for s = 1, 3 do
			band(SQ.x0, SQ.x1, SQ.z0, SQ.z1, FL0 + ST * s, 0.8, 0.6)
		end
		band(SQ.x0, SQ.x1, SQ.z0, SQ.z1, th - 0.6, 1.4, 1.2)
		quoins(SQ.x1, SQ.z0, FL0, th - 1.4, 1, 0, 0, -1)
		quoins(SQ.x0, SQ.z0, FL0, th - 1.4, -1, 0, 0, -1)
		quoins(SQ.x1, SQ.z1, EAVE, th - 1.4, 1, 0, 0, 1)
		for s = 0, 3 do
			window(SQ.x1, FL0 + ST * s + 7, cz, 1, 0, 4, 7, if s == 1 then "lit" else nil)
			window(cx, FL0 + ST * s + 7, SQ.z0, 0, -1, 4, 7, if s == 3 then "ghost" else nil)
			if s >= 1 then
				window(SQ.x0, FL0 + ST * s + 7, cz, -1, 0, 4, 7, nil)
			end
		end
		-- The mansard: four steep planes of slate, a flat lead top (the widow's walk).
		local mh = 12
		local inset = 3.5
		local mw = w + 1.6
		for _, f in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			roofPlane("Mansard", cx + f[1] * mw / 2, cz + f[2] * mw / 2, mw - inset, inset, mh, th, f[1], f[2])
		end
		-- Mansard dormers (one a side), oval "oeil-de-boeuf" windows.
		for _, f in { { 1, 0 }, { 0, -1 } } do
			local ox, oz = cx + f[1] * (mw / 2 - 1.2), cz + f[2] * (mw / 2 - 1.2)
			part("Oculus", "Cylinder", ox, th + 5, oz, 0.6, 3.4, 3.4, C.trim, "Limestone", ry(-math.atan2(f[2], f[1])))
			part("OculusGlass", "Cylinder", ox + f[1] * 0.2, th + 5, oz + f[2] * 0.2, 0.4, 2.6, 2.6, C.glass, "Glass", ry(-math.atan2(f[2], f[1])), { t = 0.3 })
		end
		local wy = th + mh
		block("WalkDeck", cx, wy, cz, w - 5, 0.6, w - 5, C.lead, "Metal", nil, { solid = true })
		-- The railing round the walk.
		local half = (w - 5) / 2
		for i = 0, 10 do
			local t = -half + i * (w - 5) / 10
			for _, p in { { t, -half }, { t, half }, { -half, t }, { half, t } } do
				bar("Baluster", { cx + p[1], wy + 0.3, cz + p[2] }, { cx + p[1], wy + 2.6, cz + p[2] }, 0.1, C.iron, "Metal", { fine = i % 2 == 1 })
			end
		end
		for _, sgn in { -1, 1 } do
			block("Rail", cx, wy + 2.7, cz + sgn * half, w - 5, 0.2, 0.2, C.iron, "Metal")
			block("Rail", cx + sgn * half, wy + 2.7, cz, 0.2, 0.2, w - 5, C.iron, "Metal")
		end
		-- The little observatory: a drum, a copper dome and a telescope's barrel poking out.
		disc("ObsDrum", cx, wy + 2, cz, 3.6, 3.4, C.stone, "Brick")
		disc("ObsBand", cx, wy + 3.8, cz, 3.9, 0.5, C.trim, "Limestone")
		ball("ObsDome", cx, wy + 4, cz, 7.4, 5, 7.4, C.copper, "Metal")
		block("ObsSlit", cx + 1.6, wy + 5, cz, 2.6, 0.9, 1.4, C.black, "SmoothPlastic", nil, { fine = true })
		bar("Telescope", { cx + 1.4, wy + 5.2, cz }, { cx + 4.4, wy + 6.8, cz - 0.8 }, 0.35, C.brass, "Metal")
		bar("Finial", { cx, wy + 6.4, cz }, { cx, wy + 8.4, cz }, 0.12, C.iron, "Metal")
	end

	-- Out back: the kitchen wing (one storey, gable roof, its own chimney), the hidden passage
	-- behind the hall (no windows: nobody knows it's there), and the greenhouse.
	do
		local K = KITCHEN
		block("Plinth", (K.x0 + K.x1) / 2, FL0 / 2 - 0.525, (K.z0 + K.z1) / 2, K.x1 - K.x0 + 2, FL0 + 0.95, K.z1 - K.z0 + 2, C.stoneDark, "Cobblestone", nil, { solid = true })
		stoneBox(K.x0, K.x1, K.z0, K.z1, FL0, FL1, C.stoneDark)
		band(K.x0, K.x1, K.z0, K.z1, FL1 - 0.5, 1, 0.8)
		gableRoof("KitchenRoof", K.x0, K.x1, K.z0, K.z1, FL1, 9, false, 1.2)
		for _, kz in { -8, 4 } do
			window(K.x0, FL0 + 7, kz, -1, 0, 3.6, 6, if kz > 0 then "lit" else nil)
		end
		window((K.x0 + K.x1) / 2, FL0 + 7, K.z1, 0, 1, 3.6, 6, nil)
		wall("Chimney", K.x0 + 4, FL1 + 9.3, 2, 4, 17.4, 4, C.stoneDark, "Brick")
		block("ChimneyCap", K.x0 + 4, FL1 + 18.3, 2, 5, 0.7, 5, C.trim, "Limestone")
		disc("ChimneyPot", K.x0 + 4, FL1 + 19.6, 2, 0.8, 2, "#7a4a3a", "Brick")
		-- The back door (servants'), a water butt, a coal chute.
		block("BackDoor", K.x0 - 0.3, FL0 + 4, -2, 0.5, 8, 4, C.oakDark, "Wood")
		block("BackDoorFrame", K.x0 - 0.4, FL0 + 8.3, -2, 0.6, 0.6, 5, C.trim, "Limestone")
		disc("WaterButt", K.x0 - 2.2, FL0 + 1.6, 7, 1.6, 4, C.oakLight, "Wood")
		for _, hy in { 0.6, 2.6 } do
			disc("ButtHoop", K.x0 - 2.2, FL0 + hy, 7, 1.68, 0.25, C.iron, "Metal", { fine = true })
		end
		part("CoalChute", "Wedge", K.x0 - 1.4, 1.2, -10, 3, 1.6, 2.6, C.iron, "Metal", ry(math.pi / 2))
		local P = PASSAGE
		stoneBox(P.x0, P.x1, P.z0, P.z1, FL0, FL1 - 2, C.stoneDark)
		gableRoof("PassageRoof", P.x0, P.x1, P.z0, P.z1, FL1 - 2, 3, true, 0.6)
	end
	do
		-- The greenhouse: iron ribs and glass under a barrel roof, steamy green inside.
		local G = GLASSHOUSE
		local gw, gd = G.x1 - G.x0, G.z1 - G.z0
		local cx, cz = (G.x0 + G.x1) / 2, (G.z0 + G.z1) / 2
		local gh = 12
		block("GlassBase", cx, FL0 / 2, cz, gw + 1, FL0, gd + 1, C.stoneDark, "Cobblestone", nil, { solid = true })
		block("GlassBaseCap", cx, FL0 + 0.2, cz, gw + 1.4, 0.4, gd + 1.4, C.trim, "Limestone")
		-- Walls of glass (solid panes, see-through).
		for _, side in { { cx, G.z0 + 0.15, gw, 0.3 }, { cx, G.z1 - 0.15, gw, 0.3 }, { G.x0 + 0.15, cz, 0.3, gd } } do
			block("GlassWall", side[1], FL0 + gh / 2, side[2], side[3], gh, side[4], "#9fd8c0", "Glass", nil, { t = 0.65, solid = true, refl = 0.1 })
		end
		-- Ribs every 3.5 studs, posts and a ridge.
		local ribs = math.floor(gw / 3.5)
		local R = gd / 2
		for i = 0, ribs do
			local x = G.x0 + i * gw / ribs
			for _, z in { G.z0, G.z1 } do
				bar("GlassPost", { x, FL0, z }, { x, FL0 + gh, z }, 0.15, C.ironLight, "Metal")
			end
			-- The barrel's rib: segments round a half circle.
			for k = 0, 7 do
				local a0, a1 = k / 8 * math.pi, (k + 1) / 8 * math.pi
				bar("GlassRib", { x, FL0 + gh + math.sin(a0) * R * 0.6, cz - math.cos(a0) * R }, { x, FL0 + gh + math.sin(a1) * R * 0.6, cz - math.cos(a1) * R }, 0.13, C.ironLight, "Metal", { fine = k % 2 == 1 })
			end
		end
		-- The barrel's glass: eight long panes round it.
		for k = 0, 7 do
			local a0, a1 = k / 8 * math.pi, (k + 1) / 8 * math.pi
			local y0, z0 = FL0 + gh + math.sin(a0) * R * 0.6, cz - math.cos(a0) * R
			local y1, z1 = FL0 + gh + math.sin(a1) * R * 0.6, cz - math.cos(a1) * R
			beam("GlassRoof", { G.x0, (y0 + y1) / 2, (z0 + z1) / 2 }, { G.x1, (y0 + y1) / 2, (z0 + z1) / 2 }, math.sqrt((y1 - y0) ^ 2 + (z1 - z0) ^ 2) + 0.1, 0.2, "#9fd8c0", "Glass", { t = 0.65, refl = 0.1 })
		end
		-- Wait: a beam along x has its width across... set its tilt by hand.
		for i = #out, #out - 7, -1 do
			local p = out[i]
			if p.n == "GlassRoof" then
				local k = 7 - (#out - i)
				local a = (k + 0.5) / 8 * math.pi
				local tilt = math.atan2(math.cos(a) * R * 0.6, math.sin(a) * R)
				p.r = rx(tilt)
				p.w, p.h, p.d = gw, 0.2, (math.pi * R / 8) * 1.05
			end
		end
		bar("GlassRidge", { G.x0, FL0 + gh + R * 0.6 + 0.2, cz }, { G.x1, FL0 + gh + R * 0.6 + 0.2, cz }, 0.25, C.ironLight, "Metal")
		-- A cupola vent on top.
		block("Cupola", cx, FL0 + gh + R * 0.6 + 1.4, cz, 4, 2, 4, "#9fd8c0", "Glass", nil, { t = 0.5 })
		part("CupolaRoof", "Wedge", cx, FL0 + gh + R * 0.6 + 2.9, cz + 1, 4.4, 1, 2.2, C.ironLight, "Metal", nil, { fine = true })
		part("CupolaRoof", "Wedge", cx, FL0 + gh + R * 0.6 + 2.9, cz - 1, 4.4, 1, 2.2, C.ironLight, "Metal", ry(math.pi), { fine = true })
		-- Snow on the barrel in winter.
		block("GlassSnow", cx, FL0 + gh + R * 0.6 + 0.35, cz, gw, 0.3, R * 0.8, C.snow, "Snow", nil, { tag = "winter" })
	end
end

-- ---------------------------------------------------------------------------------------------
-- The grounds: the fence and gates, the gravel sweep, lamps, the graveyard and crypt, dead trees.

local GATE_X = Mansion.FENCE -- the gate, in the fence's east side, on the drive
local GAP = { x = 58, z = Mansion.FENCE } -- the bent bar, in the north fence (by the graveyard)
Mansion.GAP = at(GAP.x, 0, GAP.z)
do
	-- Where the Warp menu's Secrets row puts you: on the drive, just outside the chained gates.
	local x, _, z = W(GATE_X + 16, 0, 0)
	local gx, _, gz = W(GATE_X, 0, 0)
	Mansion.GATE_SPOT = { x = x, y = MY, z = z, lx = gx, lz = gz }
end
-- Mortimer, the groundskeeper: by the gates, outside, with his lantern (shared/SideQuests' giver).
Mansion.MORTIMER = at(GATE_X + 9, 0, -12)

-- The graveyard: rows of headstones north of the sweep, inside the fence; the crypt at its back.
local YARD = { x0 = 36, x1 = 88, z0 = 46, z1 = 96 }
Mansion.YARD = YARD
local CRYPT = { x = 46, z = 90, w = 16, d = 12 } -- its door faces -z (south, toward the house)
Mansion.CRYPT = CRYPT

local function ironBar(x: number, z: number, h: number, spike: boolean)
	bar("FenceBar", { x, 0, z }, { x, h, z }, 0.13, C.iron, "Metal")
	if spike then
		part("FenceSpike", "Wedge", x, h + 0.35, z, 0.3, 0.7, 0.3, C.iron, "Metal", nil, { fine = true })
	end
end
-- A run of iron fence from (x0, z0) to (x1, z1): bars, two rails, a stone pier every so often.
local function fence(x0: number, z0: number, x1: number, z1: number, skip: ((number, number) -> boolean)?)
	local len = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
	local n = math.floor(len / 1.4)
	for i = 0, n do
		local t = i / n
		local x, z = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
		if not (skip and skip(x, z)) then
			if i % 22 == 0 then
				block("FencePier", x, 3.5, z, 2, 7, 2, C.stoneDark, "Brick")
				block("FencePierCap", x, 7.2, z, 2.5, 0.5, 2.5, C.trim, "Limestone")
				ball("FencePierBall", x, 8.1, z, 1.3, 1.3, 1.3, C.trim, "Limestone", nil, { fine = true })
			else
				ironBar(x, z, 6, true)
			end
		end
	end
	local ax, az = (x1 - x0) / len, (z1 - z0) / len
	local function railRun(a: number, b: number)
		for _, y in { 1, 5.4 } do
			beam("FenceRail", { x0 + ax * a, y, z0 + az * a }, { x0 + ax * b, y, z0 + az * b }, 0.22, 0.3, C.iron, "Metal")
		end
		-- (The fence keeps you out: an unseen wall behind the bars.)
		local ma, mb = (a + b) / 2, b - a
		part("Blocker", "Block", x0 + ax * ma, 5, z0 + az * ma, mb, 10, 0.8, C.iron, "SmoothPlastic", ry(math.atan2(-az, ax)), { solid = true, t = 1 })
	end
	-- Rails in runs between the skipped bits.
	local start: number? = nil
	for i = 0, n do
		local t = i / n
		local x, z = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
		local gone = skip and skip(x, z)
		if not gone and start == nil then
			start = t * len
		elseif gone and start ~= nil then
			railRun(start, t * len - 1.4)
			start = nil
		end
	end
	if start ~= nil then
		railRun(start, len)
	end
end

local function grounds()
	local F = Mansion.FENCE
	-- The fence round the pad: gates on the east (on the drive), the bent bar in the north side.
	fence(F, -F, F, -8.5, nil)
	fence(F, 8.5, F, F, nil)
	fence(-F, -F, F, -F, nil)
	fence(-F, F, -F, -F, nil)
	fence(F, F, -F, F, function(x: number, _z: number): boolean
		return math.abs(x - GAP.x) < 1.6
	end)
	-- The bent bar: two bars bowed apart, wide enough to squeeze through, weeds round it.
	for _, sgn in { -1, 1 } do
		local x = GAP.x + sgn * 1.4
		beam("BentBar", { x, 0, GAP.z }, { x + sgn * 0.9, 3, GAP.z + 0.3 }, 0.26, 0.26, C.iron, "Metal")
		beam("BentBar", { x + sgn * 0.9, 3, GAP.z + 0.3 }, { x, 6, GAP.z }, 0.26, 0.26, C.iron, "Metal")
	end
	for k = 0, 6 do
		local a = hash(k, 3, 7) * math.pi * 2
		part("Weed", "Wedge", GAP.x + math.cos(a) * 2, 0.6, GAP.z + 1.4 + math.sin(a) * 1.2, 0.3, 1.4, 1, C.moss, "Grass", ry(a), { fine = true })
	end

	-- The gate piers, the arch with the manor's name, and the gates (chained shut: "gateShut";
	-- swung open once the crypt gives up its key: "gateOpen").
	do
		for _, sgn in { -1, 1 } do
			local z = sgn * 10.5
			wall("GatePier", F, 8, z, 4.4, 16, 4.4, C.stoneDark, "Brick")
			block("GatePierBand", F, 4, z, 4.9, 0.6, 4.9, C.trim, "Limestone")
			block("GatePierCap", F, 16.4, z, 5.6, 0.8, 5.6, C.trim, "Limestone")
			block("GatePierCap", F, 17, z, 4.6, 0.5, 4.6, C.trimDark, "Limestone")
			ball("GateUrn", F, 18.4, z, 2.2, 2.4, 2.2, C.trim, "Limestone")
			disc("GateUrnFoot", F, 17.5, z, 0.7, 0.6, C.trim, "Limestone")
			-- The crests on the piers' road faces, numbered: the crypt's candle order (I and II on the
			-- left pier as you face the gates, III and IV on the right).
			for k = 1, 2 do
				local cy = 13.4 - (k - 1) * 5
				local n = if sgn > 0 then k else k + 2
				crest(Mansion.CRESTS[Mansion.CRYPT_ORDER[n]], F + 2.35, cy, z, 1, 0, 2.6)
				sign("PierNumeral", F + 2.36, cy - 2.25, z, 1.5, 0.75, 1, 0, ({ "I", "II", "III", "IV" })[n], C.trimDark, C.gold, { m = "Limestone" })
			end
		end
		-- The arch: an iron hoop over the gates with the name plate.
		for k = 0, 11 do
			local a0, a1 = k / 12 * math.pi, (k + 1) / 12 * math.pi
			bar("GateArch", { F, 16 + math.sin(a0) * 4.5, -10.5 * math.cos(a0) }, { F, 16 + math.sin(a1) * 4.5, -10.5 * math.cos(a1) }, 0.22, C.iron, "Metal")
		end
		sign("GateSign", F + 0.2, 20.2, 0, 13, 2.2, 1, 0, "GRIMSWORTH MANOR", C.oakDark, C.gold)
		sign("GateSignBack", F - 0.2, 20.2, 0, 13, 2.2, -1, 0, "GRIMSWORTH MANOR", C.oakDark, C.gold)
		block("GateSignRail", F, 21.5, 0, 0.3, 0.25, 13.6, C.iron, "Metal")
		block("GateSignRail", F, 18.9, 0, 0.3, 0.25, 13.6, C.iron, "Metal")
		-- The gates themselves: two leaves of bars with scrolls, a spearhead crown.
		for _, sgn in { -1, 1 } do
			for _, state in { "gateShut", "gateOpen" } do
				local open = state == "gateOpen"
				for i = 0, 6 do
					local o = 0.6 + i * 1.3
					local h = 12 + math.sin(i / 6 * math.pi * 0.5 + (if sgn > 0 then 0 else 0)) * 1.4
					local x, z
					if open then
						-- (Swung in to lie along the drive.)
						x, z = F - o, sgn * 8.6
					else
						x, z = F, sgn * o
					end
					bar("GateBar", { x, 0.5, z }, { x, h, z }, 0.15, C.iron, "Metal", { tag = state })
					part("GateSpike", "Wedge", x, h + 0.4, z, 0.35, 0.8, 0.35, C.iron, "Metal", nil, { tag = state, fine = true })
				end
				for _, y in { 1.2, 5.5, 10 } do
					if open then
						block("GateRail", F - 4.6, y, sgn * 8.6, 9.2, 0.35, 0.3, C.iron, "Metal", nil, { tag = state })
					else
						block("GateRail", F, y, sgn * 4.6, 0.3, 0.35, 9.2, C.iron, "Metal", nil, { tag = state })
					end
				end
				-- Scrollwork between the rails: iron rings, each eight short bends.
				for i = 0, 2 do
					local o = 1.8 + i * 2.8
					local cxr, czr = if open then F - o else F, if open then sgn * 8.6 else sgn * o
					for j = 0, 7 do
						local a0, a1 = j / 8 * math.pi * 2, (j + 1) / 8 * math.pi * 2
						local function pt(a: number): V3
							if open then
								return { cxr + math.cos(a) * 0.95, 7.8 + math.sin(a) * 0.95, czr }
							end
							return { cxr, 7.8 + math.sin(a) * 0.95, czr + math.cos(a) * 0.95 }
						end
						bar("GateScroll", pt(a0), pt(a1), 0.08, C.iron, "Metal", { tag = state, fine = true })
					end
				end
			end
		end
		-- (Shut, the gates keep you out.)
		blocker(F, 6, 0, 0.8, 12, 17, { tag = "gateShut" })
		-- The chain and padlock round the middle bars.
		-- Its links hang from one gate's bars to the other's, every second one turned on its side.
		do
			local N, HALF_W, X = 9, 2.6, F + 0.62
			local function hang(t: number): (number, number) -- along the chain, 0 to 1: y and z
				local z = (t * 2 - 1) * HALF_W
				return 6.05 + 0.75 * (z / HALF_W) ^ 2, z
			end
			for i = 1, N do
				local y0, z0 = hang((i - 1) / N)
				local y1, z1 = hang(i / N)
				local dy, dz = y1 - y0, z1 - z0
				local len = math.sqrt(dy * dy + dz * dz)
				local ay, az = dy / len, dz / len -- along the link
				local my, mz = (y0 + y1) / 2, (z0 + z1) / 2
				local L, W = len / 2 + 0.07, 0.17 -- half its length (it hooks the next) and width
				-- Across the link: flat to the gate, or standing out from it.
				local flat = i % 2 == 1
				local cx, cy, cz = if flat then 0 else 1, if flat then az else 0, if flat then -ay else 0
				local function at(a: number, c: number): V3
					return { X + cx * c, my + ay * a + cy * c, mz + az * a + cz * c }
				end
				for _, side in { -1, 1 } do
					bar("Chain", at(-L, side * W), at(L, side * W), 0.065, "#8d8a92", "Metal", { tag = "gateShut" })
					bar("Chain", at(side * L, -W), at(side * L, W), 0.065, "#8d8a92", "Metal", { tag = "gateShut" })
				end
			end
		end
		block("Padlock", F + 0.6, 5.2, 0, 0.5, 1.4, 1.1, C.brass, "Metal", nil, { tag = "gateShut" })
		part("PadlockShackle", "Cylinder", F + 0.6, 6, 0, 0.18, 0.9, 0.9, "#8d8a92", "Metal", ry(math.pi / 2), { tag = "gateShut", fine = true })
		-- A rusted "KEEP OUT" plate wired to the gate.
		sign("KeepOut", F + 0.5, 3.4, -3.2, 3.2, 1.4, 1, 0, "KEEP OUT", "#7a4a33", C.cream, { tag = "gateShut" })
	end

	-- The gravel sweep: the drive in through the gates to a turning circle before the porch.
	do
		local function gravel(x: number, z: number, w: number, d: number)
			block("Gravel", x, -0.45, z, w, 1, d, C.gravel, "Pebble", nil, { solid = true })
		end
		gravel((F + PORCH.x1 + 14) / 2 + 2, 0, F - PORCH.x1 - 10, 14)
		-- The circle round a dry fountain.
		local cx, r = 56, 20
		for k = 0, 23 do
			local a = k / 24 * math.pi * 2
			block("Gravel", cx + math.cos(a) * (r - 4), -0.44, math.sin(a) * (r - 4), 9, 1, 2 * r * math.sin(math.pi / 24) + 4.2, C.gravel, "Pebble", -a, { solid = true })
		end
		gravel((PORCH.x1 + cx - r) / 2 + 2, 0, cx - r - PORCH.x1 + 8, 16)
		-- Kerb stones round the circle's inside and the fountain.
		for k = 0, 31 do
			local a = k / 32 * math.pi * 2
			block("Kerb", cx + math.cos(a) * (r - 9), 0.15, math.sin(a) * (r - 9), 0.8, 0.7, 2 * (r - 9) * math.sin(math.pi / 32) + 0.1, C.stoneLight, "Limestone", -a, { fine = k % 2 == 1 })
		end
		disc("FountainBasin", cx, 0.8, 0, 6.5, 1.6, C.stoneLight, "Limestone", { solid = true })
		disc("FountainWater", cx, 1.55, 0, 6, 0.2, "#2c3a3a", "Glass", { t = 0.15 })
		disc("FountainIce", cx, 1.7, 0, 5.9, 0.15, "#cfe6ee", "Ice", { tag = "winter" })
		disc("FountainStem", cx, 3.5, 0, 1.1, 4, C.stoneLight, "Limestone")
		disc("FountainBowl", cx, 5.7, 0, 2.8, 0.8, C.stoneLight, "Limestone")
		-- A weeping stone angel on top, wings folded.
		disc("AngelBase", cx, 6.5, 0, 0.9, 0.8, C.stoneLight, "Limestone")
		part("AngelRobe", "Cylinder", cx, 8.6, 0, 3.6, 1.6, 1.4, C.grave, "Limestone", rz(math.pi / 2))
		ball("AngelHead", cx, 10.9, 0, 1, 1.1, 1, C.grave, "Limestone")
		for _, sgn in { -1, 1 } do
			part("AngelWing", "Wedge", cx - 0.6, 9.6, sgn * 0.9, 0.4, 3.4, 1.6, C.grave, "Limestone", ry(sgn * 0.5 + math.pi), { fine = false })
		end
		block("AngelArms", cx + 0.45, 10.4, 0, 0.6, 0.6, 1.4, C.grave, "Limestone", nil, { fine = true })
		-- Moss on the basin.
		for k = 0, 5 do
			local a = hash(k, 1, 2) * math.pi * 2
			ball("Moss", cx + math.cos(a) * 6.3, 1.4, math.sin(a) * 6.3, 1.4, 0.5, 1, C.moss, "Grass", a, { fine = true })
		end
	end

	-- Lamp posts along the sweep (one flickering, one dead: client/Mansion), and an old bench.
	do
		local lamps = { { 82, -9 }, { 82, 9 }, { 66, -24 }, { 66, 24 }, { 42, -9 }, { 42, 9 } }
		for k, l in ipairs(lamps) do
			local lx, lz = l[1], l[2]
			disc("LampFoot", lx, 0.6, lz, 0.8, 1.2, C.iron, "Metal")
			bar("LampPost", { lx, 1, lz }, { lx, 11, lz }, 0.24, C.iron, "Metal")
			for _, y in { 2, 9.5 } do
				disc("LampRing", lx, y, lz, 0.38, 0.35, C.iron, "Metal", { fine = true })
			end
			block("LampHead", lx, 11.9, lz, 1.4, 1.8, 1.4, C.glass, "Glass", nil, { t = 0.5 })
			local dead = k == 4
			if not dead then
				block("LampGlow", lx, 11.9, lz, 1.1, 1.5, 1.1, C.glassLit, "Neon", nil, { tag = if k == 3 then "flicker" else "night", t = 0.15, light = { range = 26, brightness = 1, colour = C.glow } })
			end
			part("LampCap", "Wedge", lx, 13.1, lz + 0.4, 1.8, 0.6, 0.9, C.iron, "Metal")
			part("LampCap", "Wedge", lx, 13.1, lz - 0.4, 1.8, 0.6, 0.9, C.iron, "Metal", ry(math.pi))
			ball("LampFinial", lx, 13.7, lz, 0.4, 0.5, 0.4, C.iron, "Metal", nil, { fine = true })
		end
		-- The bench by the fountain, its slats warped.
		local bx, bz = 70, -30
		for _, sgn in { -1, 1 } do
			block("BenchLeg", bx, 1.25, bz + sgn * 2.6, 1.2, 2.5, 0.3, C.iron, "Metal")
			block("BenchArm", bx - 0.1, 2.6, bz + sgn * 2.8, 1.6, 0.25, 0.3, C.iron, "Metal", nil, { fine = true })
		end
		for k = 0, 3 do
			block("BenchSlat", bx + 0.6 - k * 0.42, 2.05, bz, 0.35, 0.18, 5.8, C.oakLight, "Wood")
		end
		for k = 0, 2 do
			part("BenchBack", "Block", bx - 0.7, 3 + k * 0.6, bz, 0.18, 0.35, 5.8, C.oakLight, "Wood", rz(-0.15))
		end
		for _, sgn in { -1, 1 } do
			bar("BenchBackPost", { bx - 0.8, 2.1, bz + sgn * 2.6 }, { bx - 0.8, 4.4, bz + sgn * 2.6 }, 0.08, C.iron, "Metal")
		end
	end

	-- Dead trees round the grounds: bare black oaks, crooked, a crow or two in them.
	local function deadTree(x: number, z: number, s: number, seed: number)
		local h = 13 * s
		-- (On the ground where it stands: outside the fence the hill falls away under the pad's level.)
		local g = math.min(0, Landscape.sample(M.x + x, M.z + z).h - M.y)
		bar("DeadTrunk", { x, g - 0.5, z }, { x + (hash(seed, 1, 1) - 0.5) * 2 * s, g + h, z + (hash(seed, 2, 1) - 0.5) * 2 * s }, 0.9 * s, C.bark, "Wood")
		-- Roots.
		for k = 0, 3 do
			local a = k * math.pi / 2 + hash(seed, k, 3)
			beam("Root", { x, g + 0.4, z }, { x + math.cos(a) * 2.6 * s, g - 0.2, z + math.sin(a) * 2.6 * s }, 0.7 * s, 0.6 * s, C.bark, "Wood", { fine = true })
		end
		local tx, tz = x + (hash(seed, 1, 1) - 0.5) * 2 * s, z + (hash(seed, 2, 1) - 0.5) * 2 * s
		for k = 0, 5 do
			local a = k * 1.1 + hash(seed, k, 5) * 0.8
			local y0 = h * (0.45 + k * 0.09)
			local fx, fz = x + (tx - x) * (y0 / h), z + (tz - z) * (y0 / h)
			local len = (6.5 - k * 0.6) * s
			local ex, ey, ez = fx + math.cos(a) * len, g + y0 + len * 0.55, fz + math.sin(a) * len
			bar("DeadBranch", { fx, g + y0, fz }, { ex, ey, ez }, (0.42 - k * 0.04) * s, C.bark, "Wood")
			-- Twigs off each branch's end.
			for j = 0, 1 do
				local b = a + (j - 0.5) * 1.2
				bar("DeadTwig", { ex, ey, ez }, { ex + math.cos(b) * 2.4 * s, ey + 1.6 * s, ez + math.sin(b) * 2.4 * s }, 0.14 * s, C.bark, "Wood", { fine = true })
			end
			if k == 2 and seed % 3 == 0 then
				-- A crow on the branch.
				ball("Crow", ex - math.cos(a) * 1, ey + 0.5, ez - math.sin(a) * 1, 0.7, 0.8, 1.2, C.black, "SmoothPlastic", -a, { fine = true })
				ball("CrowHead", ex - math.cos(a) * 0.6, ey + 1.05, ez - math.sin(a) * 0.6, 0.5, 0.5, 0.5, C.black, "SmoothPlastic", nil, { fine = true })
			end
		end
	end
	local trees = { { 86, -60, 1.3 }, { 70, -86, 1.1 }, { 30, -88, 1.4 }, { -40, -80, 1.2 }, { -80, -70, 1.5 }, { -86, -20, 1.2 }, { -84, 40, 1.4 }, { -60, 80, 1.3 }, { -20, 86, 1.1 }, { 92, 30, 1.2 }, { 30, 70, 0.9 }, { 94, 92, 1.0 } }
	for k, t in ipairs(trees) do
		deadTree(t[1], t[2], t[3], k)
	end
	-- Outside the fence too, down the hill by the drive.
	for k, t in ipairs({ { 118, -30, 1.4 }, { 124, 24, 1.2 }, { 112, 60, 1.5 }, { 116, -70, 1.3 } }) do
		deadTree(t[1], t[2], t[3], k + 20)
	end
	-- Hedges gone wild along the house's front, overgrown box balls by the porch.
	for _, hz in { -44, -36, -28, -20, 20, 28, 36, 44 } do
		ball("Hedge", X1 + 3, 1.6, hz, 3.2, 3.2, 7.6, C.leafDark, "Grass", nil, nil)
		ball("HedgeSnow", X1 + 3, 3.1, hz, 2.6, 0.6, 6.8, C.snow, "Snow", nil, { tag = "winter", fine = true })
	end
	for _, sgn in { -1, 1 } do
		block("Planter", PORCH.x1 + 5, 1.2, sgn * 10, 3, 2.4, 3, C.stoneLight, "Limestone")
		ball("BoxBall", PORCH.x1 + 5, 3.4, sgn * 10, 3, 2.8, 3, C.leaf, "Grass")
	end
end

-- ---------------------------------------------------------------------------------------------
-- The graveyard: 26 headstones in rows (their words are the riddle's clues), and the crypt.
--
-- Mortimer's riddle: "The one who never grew old sleeps between the two who quarrelled." Two
-- graves quarrel in their words (the brothers Edmund and Edgar, "never forgave his brother"); the
-- child between them (Little Rose, 7 years) hides the lever. A second pair quarrels too (the
-- sisters Agatha and Prudence) but between them lies an old man: he grew old.

local GRAVES: { { any } } = {
	-- { row, col, name, years, words, kind }  (rows run east-west, row 1 nearest the drive)
	{ 1, 1, "AMOS FELL", "1702 - 1771", "Gone to his rest", "round" },
	{ 1, 2, "AGATHA PRYCE", "1744 - 1808", "She would not share", "cross" },
	{ 1, 3, "OLD TOBIAS GRIMSWORTH", "1709 - 1801", "Ninety-two winters", "obelisk" },
	{ 1, 4, "PRUDENCE PRYCE", "1746 - 1810", "Nor would her sister", "cross" },
	{ 1, 5, "MARY ASH", "1760 - 1799", "Beloved wife", "round" },
	{ 2, 1, "SILAS MOORE", "1771 - 1840", "Faithful gardener", "slab" },
	{ 2, 2, "EDMUND GRIMSWORTH", "1820 - 1879", "Never forgave his brother", "round" },
	{ 2, 3, "LITTLE ROSE", "1851 - 1858", "Asleep among the flowers", "angel" },
	{ 2, 4, "EDGAR GRIMSWORTH", "1822 - 1880", "Never forgave his brother either", "round" },
	{ 2, 5, "HENRY CRANE", "1790 - 1866", "At peace", "slab" },
	{ 3, 1, "ELSPETH WARD", "1801 - 1873", "Cook to the family", "round" },
	{ 3, 2, "BARNABY WARD", "1799 - 1870", "Her husband, the butler", "round" },
	{ 3, 3, "THOMAS GRIMSWORTH", "1788 - 1851", "Founder of the house", "obelisk" },
	{ 3, 4, "CLARA GRIMSWORTH", "1792 - 1863", "His loving wife", "cross" },
	{ 3, 5, "PIP", "1868 - 1882", "A very good dog", "slab" },
	{ 4, 1, "UNKNOWN", "", "Found on the hill", "slab" },
	{ 4, 2, "JOSIAH BLACK", "1812 - 1874", "Coachman", "round" },
	{ 4, 3, "ABIGAIL BLACK", "1815 - 1881", "Sleeping, not gone", "angel" },
	{ 4, 4, "WALTER PIKE", "1830 - 1889", "Lost his wager", "cross" },
	{ 4, 5, "MAUD PIKE", "1833 - 1890", "Found his winnings", "round" },
	{ 5, 1, "REV. ARTHUR LOWE", "1780 - 1855", "He kept the chapel", "obelisk" },
	{ 5, 2, "IVY LOWE", "1785 - 1860", "And the garden", "round" },
	{ 4, 6, "CAPT. HUGO STERN", "1798 - 1862", "Lost at sea, home at last", "cross" },
	{ 3, 6, "NELL STERN", "1800 - 1878", "She waited", "round" },
	{ 2, 6, "THE GREY LADY", "? - ?", "She walks the halls", "angel" },
	{ 1, 6, "HARRIET FELL", "1705 - 1780", "Wife of Amos", "slab" },
}
Mansion.GRAVES = GRAVES
Mansion.LEVER_GRAVE = 8 -- Little Rose (GRAVES[8]): the lever under her stone
Mansion.RIDDLE = "The one who never grew old sleeps between the two who quarrelled."

-- Where a grave's headstone stands (local x, z) and which way its words face.
function Mansion.gravePos(g: { any }): (number, number)
	local row, col = g[1], g[2]
	return YARD.x1 - 6 - (col - 1) * 8.6, YARD.z0 + 4 + (row - 1) * 8.2
end
function Mansion.graveAt(k: number): { x: number, y: number, z: number }
	local x, z = Mansion.gravePos(Mansion.GRAVES[k])
	-- (The words face the drive, -z: you read them standing in front, south of the stone.)
	return at(x, 0, z - 2.2)
end

-- The crypt's four coffins, their crests, and the gate piers' order (top to bottom, the left pier
-- (north, z +) then the right): light the candles by each coffin in that order.
Mansion.CRESTS = { "Raven", "Rose", "Key", "Moon" }
Mansion.CREST_ICON = { Raven = "🐦", Rose = "🌹", Key = "🔑", Moon = "🌙" }
Mansion.CRYPT_ORDER = { 4, 1, 3, 2 } -- Moon, Raven, Key, Rose (as carved on the piers)
-- Each coffin's middle (local), along the crypt's back and sides.
local COFFINS = {
	{ x = CRYPT.x - 5, z = CRYPT.z + 2.5 },
	{ x = CRYPT.x - 1.7, z = CRYPT.z + 2.5 },
	{ x = CRYPT.x + 1.7, z = CRYPT.z + 2.5 },
	{ x = CRYPT.x + 5, z = CRYPT.z + 2.5 },
}
Mansion.COFFINS = COFFINS
function Mansion.candleAt(k: number): { x: number, y: number, z: number }
	local c = COFFINS[k]
	return at(c.x, 0.8, c.z - 3.4)
end
Mansion.CRYPT_DOOR = at(CRYPT.x, 0, CRYPT.z - CRYPT.d / 2 - 1)

local function headstone(k: number)
	local g = Mansion.GRAVES[k]
	local x, z = Mansion.gravePos(g)
	local kind = g[6]
	local tilt = (hash(x, z, 4) - 0.5) * 0.14
	local lean = (hash(z, x, 5) - 0.5) * 0.1
	local r = mul(ry(facing(0, -1)), mul(rz(tilt), rx(lean)))
	local text = if g[4] ~= "" then `{g[3]}\n{g[4]}\n{g[5]}` else `{g[3]}\n{g[5]}`
	local stoneC = if hash(x, z, 9) > 0.5 then C.grave else C.graveDark
	if kind == "round" or kind == "angel" then
		part("Headstone", "Block", x, 2.1, z, 3.4, 4.2, 0.8, stoneC, "Limestone", r, { text = text, textFace = "Front", tc = "#2a2630", font = "serif", solid = true })
		part("HeadstoneTop", "Cylinder", x, 4.2, z, 0.74, 3.4, 3.4, stoneC, "Limestone", mul(r, ry(math.pi / 2)))
		if kind == "angel" then
			-- A little angel kneeling on top.
			ball("StoneAngel", x, 6.2, z, 0.9, 1.6, 0.8, stoneC, "Limestone")
			ball("StoneAngelHead", x, 7.3, z, 0.6, 0.6, 0.6, stoneC, "Limestone")
			for _, sgn in { -1, 1 } do
				part("StoneWing", "Wedge", x + sgn * 0.7, 6.4, z + 0.2, 0.25, 1.4, 0.9, stoneC, "Limestone", ry(math.pi), { fine = true })
			end
		end
	elseif kind == "cross" then
		part("Headstone", "Block", x, 1.6, z, 2.6, 3.2, 0.8, stoneC, "Limestone", r, { text = text, textFace = "Front", tc = "#2a2630", font = "serif", solid = true })
		part("CrossUp", "Block", x, 4.6, z, 0.8, 3, 0.7, stoneC, "Limestone", r)
		part("CrossBar", "Block", x, 5, z, 2.4, 0.7, 0.7, stoneC, "Limestone", r)
	elseif kind == "obelisk" then
		part("Headstone", "Block", x, 2, z, 2.6, 4, 2.6, stoneC, "Limestone", r, { text = text, textFace = "Front", tc = "#2a2630", font = "serif", solid = true })
		part("Obelisk", "Block", x, 6.5, z, 1.6, 5, 1.6, stoneC, "Limestone", r)
		part("ObeliskTip", "Wedge", x, 9.5, z + 0.4, 1.6, 1, 0.8, stoneC, "Limestone", r)
		part("ObeliskTip", "Wedge", x, 9.5, z - 0.4, 1.6, 1, 0.8, stoneC, "Limestone", mul(r, ry(math.pi)))
	else
		part("Headstone", "Block", x, 1.2, z, 3.6, 2.4, 0.9, stoneC, "Limestone", r, { text = text, textFace = "Front", tc = "#2a2630", font = "serif", solid = true })
	end
	-- The plot: a low kerb, the mound and its snow, moss on the stone.
	-- (Each plot kept short, with a clear walk before the next row's stone: Studio check 2026-12-25.)
	local back = if kind == "obelisk" then 1.5 else 0.6
	block("GraveKerb", x, 0.15, z + back + 0.2, 3.8, 0.4, 0.4, C.stoneLight, "Limestone", nil, { fine = true })
	block("GraveMound", x, 0.05, z + back + 2.1, 3.2, 0.5, 3.4, "#4e4438", "Ground")
	block("GraveSnow", x, 0.35, z + back + 2.1, 3, 0.15, 3.2, C.snow, "Snow", nil, { tag = "winter" })
	ball("StoneMoss", x + (hash(x, z, 1) - 0.5) * 2, 0.5, z - 0.4, 1.2, 0.6, 0.4, C.moss, "Grass", nil, { fine = true })
	-- Little Rose's stone: a grave lantern and wilted flowers (and the lever, client/Mansion).
	if k == Mansion.LEVER_GRAVE then
		for i = 0, 2 do
			local fx = x - 1 + i
			bar("Stem", { fx, 0, z - 1.2 }, { fx + 0.2, 1.1, z - 1.4 }, 0.06, C.leafDark, "Grass", { fine = true })
			ball("Flower", fx + 0.2, 1.2, z - 1.4, 0.4, 0.3, 0.4, "#7a3a4a", "SmoothPlastic", nil, { fine = true })
		end
	end
end

local function graveyard()
	local Y = YARD
	-- A low wall round the yard with a lych-gate on its south side, toward the sweep.
	local function lowWall(x0: number, z0: number, x1: number, z1: number)
		local len = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
		local yaw = math.atan2(-(z1 - z0), x1 - x0)
		block("YardWall", (x0 + x1) / 2, 1.2, (z0 + z1) / 2, len, 2.4, 1.2, C.stoneDark, "Cobblestone", yaw, { solid = true })
		block("YardWallCap", (x0 + x1) / 2, 2.55, (z0 + z1) / 2, len + 0.4, 0.4, 1.6, C.trim, "Limestone", yaw)
	end
	lowWall(Y.x0, Y.z0, (Y.x0 + Y.x1) / 2 - 4.4, Y.z0)
	lowWall((Y.x0 + Y.x1) / 2 + 4.4, Y.z0, Y.x1, Y.z0)
	lowWall(Y.x0, Y.z0, Y.x0, Y.z1)
	lowWall(Y.x1, Y.z0, Y.x1, Y.z1)
	-- The lych-gate: a little roofed gateway of oak.
	do
		local gx, gz = (Y.x0 + Y.x1) / 2, Y.z0
		for _, sx in { -3.2, 3.2 } do
			for _, sz in { -1.4, 1.4 } do
				block("LychPost", gx + sx, 4, gz + sz, 0.8, 8, 0.8, C.oakDark, "Wood")
			end
			block("LychBeam", gx + sx, 8.2, gz, 0.8, 0.6, 3.6, C.oakDark, "Wood")
		end
		gableRoof("LychRoof", gx - 4, gx + 4, gz - 2.4, gz + 2.4, 8.4, 3.8, false, 0.6)
		sign("LychSign", gx, 6.5, gz - 1.45, 5.2, 1.1, 0, -1, "REST IN PEACE", C.oakDark, C.cream)
	end
	for k = 1, #Mansion.GRAVES do
		headstone(k)
	end

	-- The crypt: a little temple of dark stone, a pediment, iron door, steps down inside.
	local cx, cz, cw, cd = CRYPT.x, CRYPT.z, CRYPT.w, CRYPT.d
	local front = cz - cd / 2
	stoneBox(cx - cw / 2, cx + cw / 2, cz - cd / 2, cz + cd / 2, 0, 11, C.stoneDark)
	-- (Its front wall is a doorway: replace the solid front with two piers and a lintel.)
	for i = #out, 1, -1 do
		local p = out[i]
		if p.n == "Wall" and math.abs(p.z - (MZ + front + 0.5)) < 0.01 then
			table.remove(out, i)
			break
		end
	end
	for _, sgn in { -1, 1 } do
		wall("CryptPier", cx + sgn * (cw / 4 + 1.5), 5.5, front + 0.5, cw / 2 - 3, 11, 1, C.stoneDark, "Brick")
	end
	wall("CryptLintel", cx, 9.5, front + 0.5, 6, 3, 1, C.stoneDark, "Brick")
	block("CryptRoofSlab", cx, 11.4, cz, cw + 1.4, 0.8, cd + 1.4, C.trim, "Limestone", nil, { solid = true })
	-- Its plinth, corner pilasters with urns, a carved band, and a round window of red glass at the back.
	block("CryptPlinth", cx, 0.4, cz, cw + 1.6, 0.8, cd + 1.6, C.stoneLight, "Limestone", nil, { solid = true })
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local px, pz = cx + sx * (cw / 2 + 0.1), cz + sz * (cd / 2 + 0.1)
			block("CryptPilaster", px, 5.6, pz, 1.6, 10.4, 1.6, C.trim, "Limestone")
			block("CryptPilasterCap", px, 10.9, pz, 2, 0.6, 2, C.trim, "Limestone")
			if sz > 0 then
				disc("CryptUrnFoot", px, 12.4, pz, 0.5, 0.6, C.trim, "Limestone")
				ball("CryptUrn", px, 13.4, pz, 1.4, 1.6, 1.4, C.trim, "Limestone")
				part("CryptUrnFlame", "Wedge", px, 14.6, pz, 0.6, 1, 0.6, C.trim, "Limestone", nil, { fine = true })
			end
		end
	end
	band(cx - cw / 2, cx + cw / 2, cz - cd / 2, cz + cd / 2, 8.6, 0.6, 0.3, C.trim)
	part("CryptRose", "Cylinder", cx, 6.5, cz + cd / 2 + 0.05, 0.4, 3.6, 3.6, C.trim, "Limestone", ry(math.pi / 2))
	part("CryptRoseGlass", "Cylinder", cx, 6.5, cz + cd / 2 + 0.2, 0.3, 2.8, 2.8, "#7a1f2a", "Glass", ry(math.pi / 2), { t = 0.2 })
	for k = 0, 3 do
		part("CryptRoseBar", "Block", cx, 6.5, cz + cd / 2 + 0.3, 2.8, 0.18, 0.1, C.iron, "Metal", rz(k * math.pi / 4), { fine = true })
	end
	gableRoof("CryptRoof", cx - cw / 2 - 0.4, cx + cw / 2 + 0.4, cz - cd / 2 - 0.4, cz + cd / 2 + 0.4, 11.8, 3.6, true, 0.3)
	for _, sgn in { -1, 1 } do
		disc("CryptColumn", cx + sgn * 4.8, 5, front - 1.6, 0.6, 10, C.trim, "Limestone")
		block("CryptColumnCap", cx + sgn * 4.8, 10.3, front - 1.6, 1.6, 0.6, 1.6, C.trim, "Limestone")
	end
	block("CryptPorchRoof", cx, 10.9, front - 1.4, 11.2, 0.6, 3.4, C.trim, "Limestone")
	sign("CryptName", cx, 10.9, front - 3.15, 7.4, 0.55, 0, -1, "GRIMSWORTH", C.trim, "#2a2630")
	-- The iron door: shut until the lever's pulled ("cryptShut"), swung aside after ("cryptOpen").
	for _, sgn in { -1, 1 } do
		block("CryptDoor", cx + sgn * 1.45, 4, front + 0.2, 2.8, 8, 0.3, C.ironLight, "Metal", nil, { tag = "cryptShut", solid = true })
		for k = 0, 3 do
			block("CryptDoorBar", cx + sgn * 1.45, 1.2 + k * 2, front - 0.05, 2.6, 0.2, 0.2, C.iron, "Metal", nil, { tag = "cryptShut", fine = true })
			for j = -1, 1, 2 do
				ball("CryptDoorStud", cx + sgn * 1.45 + j * 0.9, 1.2 + k * 2, front - 0.2, 0.3, 0.3, 0.3, C.ironLight, "Metal", nil, { tag = "cryptShut", fine = true })
			end
		end
		-- A ring pull and a cross of iron straps on each leaf.
		part("CryptRing", "Cylinder", cx + sgn * 0.55, 4, front - 0.2, 0.12, 0.9, 0.9, C.brass, "Metal", ry(math.pi / 2), { tag = "cryptShut" })
		beam("CryptStrap", { cx + sgn * 0.2, 1, front - 0.08 }, { cx + sgn * 2.7, 7, front - 0.08 }, 0.22, 0.1, C.iron, "Metal", { tag = "cryptShut", fine = true })
		block("CryptDoor", cx + sgn * 3.1, 4, front + 1.8, 0.3, 8, 2.8, C.ironLight, "Metal", nil, { tag = "cryptOpen" })
	end
	-- Inside: the four coffins on stone biers along the back, each with its crest and a candle.
	wall("CryptFloor", cx, -0.3, cz, cw - 2, 0.6, cd - 2, C.stoneDark, "Slate")
	for k, c in ipairs(COFFINS) do
		block("Bier", c.x, 0.9, c.z, 2.8, 1.8, 5.2, C.stoneDark, "Limestone", nil, { solid = true })
		block("Coffin", c.x, 2.3, c.z, 2.2, 1, 4.8, C.oakDark, "Wood")
		part("CoffinLid", "Wedge", c.x, 3.05, c.z, 2.2, 0.5, 4.8, C.oak, "Wood", ry(math.pi / 2), { fine = true })
		block("CoffinPlate", c.x, 2.4, c.z - 2.45, 1.4, 0.7, 0.1, C.brass, "Metal", nil, { text = Mansion.CRESTS[k], textFace = "Front", tc = C.ink, font = "serif" })
		-- The crest carved on the bier's front.
		crest(Mansion.CRESTS[k], c.x, 1.05, c.z - 2.6, 0, -1, 1.5)
		-- The candle: unlit until lit (client/Mansion shows the flames as the order goes).
		block("CandleStand", c.x, 0.4, c.z - 3.4, 0.9, 0.8, 0.9, C.stoneLight, "Limestone")
		disc("Candle", c.x, 1.4, c.z - 3.4, 0.22, 1.2, C.candle, "SmoothPlastic")
		ball("Flame", c.x, 2.25, c.z - 3.4, 0.25, 0.5, 0.25, C.flame, "Neon", nil, { tag = `candle:{k}`, t = 0.1, light = { range = 10, brightness = 0.8, colour = C.flame } })
	end
	-- Cobwebs, a skull niche, an urn.
	for _, sgn in { -1, 1 } do
		block("Niche", cx + sgn * (cw / 2 - 1.2), 5, cz, 0.4, 2, 2, C.black, "SmoothPlastic", nil, { fine = true })
		ball("Urn", cx + sgn * (cw / 2 - 1.6), 4.6, cz, 0.9, 1.2, 0.9, C.brass, "Metal", nil, { fine = true })
	end
	block("Cobweb", cx - cw / 2 + 1.2, 9.5, cz + cd / 2 - 1.2, 0.05, 2.4, 2.4, C.white, "SmoothPlastic", math.pi / 4, { t = 0.75, fine = true })
	-- The key's chest on the last coffin (tag "keyBox": gone once taken).
	block("KeyBox", COFFINS[2].x, 3.5, COFFINS[2].z, 1.2, 0.6, 0.8, C.oakLight, "Wood", nil, { tag = "keyBox" })
end

-- ---------------------------------------------------------------------------------------------
-- Building it all.

-- (Made fresh each time and not kept: the whole place's pieces held all game cost every client's
-- memory, 2026-12-18. client/Mansion builds from them and lets them go.)
local function collect(group: string, fn: () -> ()): { Piece }
	out = {}
	GROUP = group
	if group == "out" then
		table.clear(Mansion.WINDOWS)
	end
	fn()
	local list = out
	out = {}
	return list
end

-- Pieces made by fn into the list for group (built once, kept).
Mansion.collect = collect
Mansion._helpers.window = window
Mansion._helpers.gableRoof = gableRoof
Mansion._helpers.roofPlane = roofPlane
Mansion._helpers.band = band

-- The grounds and the house's outside (group "out").
function Mansion.outside(): { Piece }
	return collect("out", function()
		grounds()
		graveyard()
		exterior()
	end)
end

-- Big shapes seen from far off: the house's mass, its roofs, towers and spire.
function Mansion.farPieces(): { Piece }
	return collect("far", function()
		block("FarHouse", (X0 + X1) / 2, (FL0 + EAVE) / 2, 0, X1 - X0, EAVE - FL0, Z1 - Z0, C.stone, "Brick", nil, { far = true })
		block("FarBay", (X1 + BAY.x1) / 2, (FL0 + EAVE + 8) / 2, 0, BAY.x1 - X1, EAVE + 8 - FL0, BAY.z1 - BAY.z0, C.stone, "Brick", nil, { far = true })
		wedge("FarRoof", (X0 + X1) / 2 + (X1 - X0) / 4, EAVE + (TOP - EAVE) / 2, 0, Z1 - Z0 + 3, TOP - EAVE, (X1 - X0) / 2 + 1.6, C.slate, "Slate", -math.pi / 2, { far = true })
		wedge("FarRoof", (X0 + X1) / 2 - (X1 - X0) / 4, EAVE + (TOP - EAVE) / 2, 0, Z1 - Z0 + 3, TOP - EAVE, (X1 - X0) / 2 + 1.6, C.slate, "Slate", math.pi / 2, { far = true })
		disc("FarTower", RT.x, (FL0 + FL0 + ST * 3 + 4) / 2, RT.z, RT.r, ST * 3 + 4, C.stone, "Brick", { far = true })
		for k = 0, 4 do
			disc("FarSpire", RT.x, FL0 + ST * 3 + 4 + k * 7 + 3.5, RT.z, (RT.r + 1.8) * (1 - k / 5) + 0.4, 7, C.slate, "Slate", { far = true })
		end
		local cx, cz = (SQ.x0 + SQ.x1) / 2, (SQ.z0 + SQ.z1) / 2
		block("FarSquare", cx, (FL0 + FL0 + ST * 3 + 4) / 2, cz, SQ.x1 - SQ.x0, ST * 3 + 4, SQ.z1 - SQ.z0, C.stone, "Brick", nil, { far = true })
		block("FarMansard", cx, FL0 + ST * 3 + 10, cz, SQ.x1 - SQ.x0 - 3, 12, SQ.z1 - SQ.z0 - 3, C.slate, "Slate", nil, { far = true })
		for _, wz in { -40, -22, 31 } do
			block("FarWindow", X1 + 0.6, FL1 + 7, wz, 0.4, 7, 4, C.glassLit, "Neon", nil, { far = true, tag = "night" })
		end
		block("FarWindow", RT.x + RT.r + 0.4, FL0 + ST * 2 + 7, RT.z, 0.4, 6, 3, C.ghost, "Neon", nil, { far = true, tag = "night" })
	end)
end

return Mansion
