--!strict
-- Hollow Pines Funland: the abandoned theme park, a secret in a hidden valley behind the southern
-- forest's hills (Kegan, 2026-12-18: "secrets and exploration are the focus"). It opened in 1962
-- and shut for good on the last day of August 1987, the day the Big Wheel stopped with riders at
-- the top. Its rusted Ferris wheel peeks over the pines; an overgrown dirt track leaves the
-- Country Loop for its chained gate (shared/Landscape.PARK).
--
-- The secret, stage by stage (shared/SideQuests "funland", server/ThemePark):
--   1. Find the park and get in: the gate is chained, but the fence has fallen in by the west
--      ticket booth.
--   2. Find the three Golden Tickets:
--        - at the summit of the Thunder Pine coaster's lift hill: its lower half has collapsed, so
--          climb the broken pilings, then the old maintenance catwalk (with gaps) to the top;
--        - in the heart of Laughing Jack's Funhouse's mirror maze;
--        - on top of the carousel's canopy (up the crates and the band organ's wagon).
--   3. Feed them to Madame Zara, the fortune-telling machine on the midway: the power comes back
--      on (the lights, the carousel turning, the Big Wheel's service gate unlocked).
--   4. Climb the Big Wheel (three ladders, a girder and a gangway, two checkpoints) to the top
--      gondola, where the last riders left something behind: the chest (Kegan's prize).
-- Falls from the coaster or the wheel fade to black and put you back on your last checkpoint.
--
-- Everything is built on a player's own client while they're near (client/ThemePark), as parts
-- described here in plain arithmetic so the tests and the preview tools use it too. A piece is as
-- shared/IceCave's: { n, s ("Block" | "Wedge" | "Ball" | "Cylinder" (axis along X) | "Truss"), x,
-- y, z, r (9 numbers, row by row as CFrame.new(x, y, z, r...)), w, h, d, c, m, t?, solid?, light?,
-- text?, textFace?, tc?, font?, refl? (reflectance), fine? (left out on phones and low graphics),
-- tag? ("ticket:<id>" until taken, "on" / "off" with the power, "spin": the carousel's turning
-- part, "gate": the wheel's locked service gate), far? (also drawn from far away) }.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Landscape = shared("Landscape")
local PropDetail = shared("PropDetail")

local ThemePark = {}

export type Piece = { [string]: any }
type V3 = { number }

local PARK = Landscape.PARK
local CX, CZ, PY = PARK.x, PARK.z, PARK.y
ThemePark.CENTRE = { x = CX, y = PY, z = CZ }
ThemePark.R = PARK.r
ThemePark.FENCE_R = 168 -- the fence's ring
ThemePark.NEAR = 620 -- studs from the middle inside which the park is built (client/ThemePark)
ThemePark.FAR = 1900 -- and the Big Wheel's and coaster's outlines, seen over the hills
ThemePark.REACH = 9 -- studs from a ticket, the machine or the chest that count as at it

-- World from the park's frame: u along +x, v along +z (the gate is at -v, north, toward the
-- road), y up from the park's ground.
local function W(u: number, y: number, v: number): (number, number, number)
	return CX + u, PY + y, CZ + v
end
ThemePark.W = W

-- Whether (x, z) is inside the park's fence (with margin m), and near it.
function ThemePark.inside(x: number, z: number, m: number?): boolean
	local dx, dz = x - CX, z - CZ
	local r = ThemePark.FENCE_R + (m or 0)
	return dx * dx + dz * dz < r * r
end
function ThemePark.near(x: number, z: number, r: number?): boolean
	local dx, dz = x - CX, z - CZ
	local reach = r or ThemePark.NEAR
	return dx * dx + dz * dz < reach * reach
end

-- ---------------------------------------------------------------------------------------------
-- Little maths.

local function hash(a: number, b: number, seed: number): number
	local n = math.sin(a * 127.1 + b * 311.7 + seed * 74.7) * 43758.5453
	return n - math.floor(n)
end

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
-- A rotation from its three axes (the part's X, Y, Z in the world), as CFrame's 9 numbers.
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
-- CFrame.Angles(0, a, 0) and the other two.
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
ThemePark.facing = facing

-- ---------------------------------------------------------------------------------------------
-- Colours and materials (sun-faded, rusted, weathered).

local C = {
	rust = "#8a4a2b",
	rustDark = "#5e3322",
	rustLight = "#a8643c",
	steel = "#6f6a64",
	wood = "#7d6d5a",
	woodDark = "#55493c",
	woodGrey = "#8f877b",
	asphalt = "#4b4a48",
	asphaltLight = "#5c5a56",
	red = "#a8413a",
	cream = "#d9cdb2",
	yellow = "#cfa94a",
	teal = "#4f8f8a",
	purple = "#6c4a7d",
	pink = "#c47a8c",
	blue = "#4f6f99",
	green = "#4f7a3c",
	leaf = "#5d8a3a",
	leafDark = "#3f6a2c",
	moss = "#6b7a3e",
	bulb = "#d6d0bc",
	bulbOn = "#ffd98a",
	gold = "#ffcf3f",
	black = "#1d1b1a",
	white = "#e8e3d6",
}
ThemePark.C = C

-- ---------------------------------------------------------------------------------------------
-- Pieces.

local out: { Piece } = {}
local function put(p: Piece): Piece
	table.insert(out, p)
	return p
end

-- A part at (u, y, v) in the park's frame, sized w x h x d along its own X, Y, Z, turned by r.
-- While set, every piece made belongs to that Big Wheel gondola (p.ride = its number), or with
-- TURN set, to the wheel itself (p.turn = "wheel"): client/ThemePark moves them once it turns.
local RIDE: number? = nil
local TURN: string? = nil
local function part(n: string, s: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, m: string, r: { number }?, extra: { [string]: any }?): Piece
	local x, wy, z = W(u, y, v)
	local p: Piece = { n = n, s = s, x = x, y = wy, z = z, r = r or I, w = w, h = h, d = d, c = c, m = m, ride = RIDE, turn = TURN }
	if extra then
		for k, val in extra do
			p[k] = val
		end
	end
	return put(p)
end
local function block(n: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, m: string, yaw: number?, extra: { [string]: any }?): Piece
	return part(n, "Block", u, y, v, w, h, d, c, m, if yaw and yaw ~= 0 then ry(yaw) else nil, extra)
end
-- A beam (Block) from a to b (park frame), w across and h up (as near as the beam lets).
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
-- A round bar (Cylinder) from a to b, radius rad.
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
-- A flat disc or drum standing up (a Cylinder turned so its axis is up), radius rad, h tall.
local function disc(n: string, u: number, y: number, v: number, rad: number, h: number, c: string, m: string, extra: { [string]: any }?): Piece
	return part(n, "Cylinder", u, y, v, h, rad * 2, rad * 2, c, m, rz(math.pi / 2), extra)
end
local function ball(n: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, m: string, yaw: number?, extra: { [string]: any }?): Piece
	return part(n, "Ball", u, y, v, w, h, d, c, m, if yaw then ry(yaw) else nil, extra)
end
-- A sign: a thin board facing (fx, fz), its words on its front.
local function sign(n: string, u: number, y: number, v: number, w: number, h: number, fx: number, fz: number, text: string, c: string, tc: string?, extra: { [string]: any }?, tilt: number?): Piece
	local r = ry(facing(fx, fz))
	if tilt then
		r = mul(r, rz(tilt))
	end
	local e: { [string]: any } = { text = text, textFace = "Front", tc = tc }
	if extra then
		for k, val in extra do
			e[k] = val
		end
	end
	return part(n, "Block", u, y, v, w, h, 0.3, c, "Wood", r, e)
end
-- A handwritten note pinned to something (the park's lore), facing (fx, fz).
local function note(u: number, y: number, v: number, fx: number, fz: number, text: string, w: number?, h: number?)
	local ww, hh = w or 2.6, h or 3.2
	local r = mul(ry(facing(fx, fz)), rz((hash(u, v, 1) - 0.5) * 0.12))
	part("Note", "Block", u, y, v, ww, hh, 0.06, "#e8dcbc", "SmoothPlastic", r, { text = text, textFace = "Front", tc = "#3a2c22", font = "hand" })
	-- (A pin.)
	local px, py, pz = u - fx * 0.06, y + hh / 2 - 0.3, v - fz * 0.06
	ball("Pin", px, py, pz, 0.25, 0.25, 0.25, C.red, "SmoothPlastic", nil, { fine = true })
end

-- Grass and weeds pushing up, a bush, a young tree: the park is going back to the woods.
local function weeds(u: number, v: number, k: number, y: number?)
	local base = y or 0
	for i = 1, k do
		local a = hash(u, v, i) * math.pi * 2
		local rr = hash(v, u, i) * 1.6
		local hh = 0.9 + hash(u + i, v, 3) * 1.4
		part("Weed", "Wedge", u + math.cos(a) * rr, base + hh / 2, v + math.sin(a) * rr, 0.25, hh, 0.9, if i % 2 == 0 then C.leaf else C.moss, "Grass", ry(a), { fine = true })
	end
end
local function bush(u: number, v: number, s: number, y: number?)
	local base = y or 0
	ball("Bush", u, base + s * 0.4, v, s * 1.6, s, s * 1.4, C.leafDark, "Grass", hash(u, v, 5) * 3, { fine = s < 2.5 })
	ball("Bush", u + s * 0.5, base + s * 0.55, v - s * 0.3, s * 1.1, s * 0.9, s, C.leaf, "Grass", hash(u, v, 6) * 3, { fine = true })
end
local function youngTree(u: number, v: number, s: number, pine: boolean)
	bar("Trunk", { u, 0, v }, { u, s * 3.2, v }, s * 0.18, "#5a4636", "Wood")
	if pine then
		for k = 0, 2 do
			local rad = s * (1.4 - k * 0.35)
			local y = s * (1.6 + k * 1.05)
			part("Pine", "Cylinder", u, y, v, s * 1.3, rad * 2, rad * 2, if k == 1 then C.leafDark else "#3c5f33", "Grass", rz(math.pi / 2), { fine = k == 2 })
			ball("Pine", u, y + s * 0.65, v, rad * 1.5, s * 0.9, rad * 1.5, "#3c5f33", "Grass", nil, { fine = true })
		end
	else
		ball("Crown", u, s * 3.6, v, s * 2.8, s * 2.2, s * 2.6, C.leaf, "Grass", hash(u, v, 2) * 3)
		ball("Crown", u + s * 0.7, s * 3.2, v - s * 0.5, s * 1.8, s * 1.5, s * 1.8, C.leafDark, "Grass", hash(u, v, 3) * 3, { fine = true })
	end
end
-- A vine hanging down something from (u, top, v) for len studs.
local function vine(u: number, top: number, v: number, len: number)
	local n = math.max(2, math.floor(len / 2.2))
	for i = 0, n - 1 do
		local y = top - i * len / n - len / n / 2
		local wob = math.sin(i * 1.7 + u) * 0.2
		ball("Vine", u + wob, y, v + wob, 0.6, len / n * 1.2, 0.6, if i % 2 == 0 then C.leaf else C.leafDark, "Grass", nil, { fine = true })
	end
end

-- A light bulb, lit only while the park's power is on (dead and grey until then).
local function bulb(u: number, y: number, v: number, size: number?, colour: string?, lamp: boolean?)
	local s = size or 0.5
	ball("Bulb", u, y, v, s, s, s, C.bulb, "Glass", nil, { tag = "off", t = 0.15 })
	local e: { [string]: any } = { tag = "on" }
	if lamp then
		e.light = { range = 14, brightness = 0.9, colour = colour or C.bulbOn }
	end
	ball("BulbLit", u, y, v, s, s, s, colour or C.bulbOn, "Neon", nil, e)
end

-- ---------------------------------------------------------------------------------------------
-- Where things are (park frame: u, v; y up from the ground).

local GATE_V = -ThemePark.FENCE_R -- the gate, in the fence's north side
do -- where the Warp menu's Secrets row puts you: on the track, just outside the chained gate
	local x, _, z = W(0, 0, GATE_V - 14)
	local gx, _, gz = W(0, 0, GATE_V)
	ThemePark.GATE_SPOT = { x = x, y = Landscape.sample(x, z).h, z = z, lx = gx, lz = gz }
end
local PLAZA = { u = 0, v = -25, r = 44 } -- the carousel's plaza
local CAROUSEL = { u = 0, v = -25 }
local FUNHOUSE = { u0 = 70, u1 = 126, v0 = -40, v1 = 24 } -- its walls' outsides
local WHEEL = { u = 0, v = 118, hub = 60, r = 46 } -- the Big Wheel's hub and rim
local ZARA = { u = -24, v = -86 } -- Madame Zara's booth, on the midway, facing it (+u)
ThemePark.PLAZA, ThemePark.FUNHOUSE, ThemePark.WHEEL = PLAZA, FUNHOUSE, WHEEL

local function at(u: number, y: number, v: number): { x: number, y: number, z: number }
	local x, wy, z = W(u, y, v)
	return { x = x, y = wy, z = z }
end


-- ---------------------------------------------------------------------------------------------
-- The ground: cracked asphalt paths, the plaza, puddles and weeds.

local function slab(u: number, v: number, w: number, d: number, yaw: number)
	-- A cracked slab of old asphalt: top a little over the ground, a little uneven.
	local tilt = (hash(u, v, 9) - 0.5) * 0.02
	local col = if hash(u, v, 4) > 0.5 then C.asphalt else C.asphaltLight
	part("Path", "Block", u, 0.35 - 1 + (hash(u, v, 8) - 0.5) * 0.08, v, w, 2, d, col, "Asphalt", mul(ry(yaw), rx(tilt)), { solid = true })
end
-- The coaster station's deck (coaster(): LIFT_U + 3.8 .. LIFT_U + 14 across, v 44 .. 76), where the
-- path to it ends: nothing grows up through its planks.
local function onStationDeck(u: number, v: number): boolean
	return u > -80 + 3.8 - 1.5 and u < -80 + 14 + 1.5 and v > 44 - 1.5 and v < 76 + 1.5
end
local function path(a: { number }, b: { number }, width: number)
	local du, dv = b[1] - a[1], b[2] - a[2]
	local len = math.sqrt(du * du + dv * dv)
	local yaw = math.atan2(du, dv) -- (the slab's Z along the path)
	local n = math.max(1, math.floor(len / 9))
	for i = 0, n - 1 do
		local k0, k1 = i / n, (i + 1) / n
		local cu, cv = a[1] + du * (k0 + k1) / 2, a[2] + dv * (k0 + k1) / 2
		slab(cu, cv, width, len / n - 0.25, yaw)
		-- Weeds in the cracks between slabs, now and then.
		if hash(cu, cv, 21) > 0.45 then
			local side = (hash(cu, cv, 22) - 0.5) * width * 0.8
			local eu, ev = a[1] + du * k1 + math.cos(yaw) * side, a[2] + dv * k1 - math.sin(yaw) * side
			if not onStationDeck(eu, ev) then
				weeds(eu, ev, 3, 0.3)
			end
		end
	end
	-- Grass growing over its edges.
	for i = 0, n do
		local k = i / n
		for _, side in { -1, 1 } do
			if hash(i, side, a[1] + a[2]) > 0.55 then
				local eu = a[1] + du * k + math.cos(yaw) * side * (width / 2 + 0.3)
				local ev = a[2] + dv * k - math.sin(yaw) * side * (width / 2 + 0.3)
				if not onStationDeck(eu, ev) then
					bush(eu, ev, 1.3 + hash(eu, ev, 1), 0)
				end
			end
		end
	end
end

local function ground()
	-- The midway: from the gate to the plaza.
	path({ 0, GATE_V + 6 }, { 0, PLAZA.v - PLAZA.r + 2 }, 18)
	-- The plaza round the carousel: a ring of slabs.
	local n = 22
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		for _, ring in { { 25, 10 }, { 37, 14 } } do
			local rr, w = ring[1], ring[2]
			local u, v = PLAZA.u + math.cos(a) * rr, PLAZA.v + math.sin(a) * rr
			slab(u, v, 2 * math.pi * rr / n + 0.3, w, -a + math.pi / 2)
		end
	end
	-- Spokes: west to the coaster's station, east to the funhouse, south to the wheel.
	path({ -PLAZA.r + 2, PLAZA.v + 8 }, { -64, 52 }, 12)
	path({ PLAZA.r - 2, PLAZA.v + 10 }, { FUNHOUSE.u0 - 2, -2 }, 14)
	path({ 0, PLAZA.v + PLAZA.r - 2 }, { 0, WHEEL.v - 30 }, 14)
	-- Little paths to the teacups and the bumper cars.
	path({ 28, PLAZA.v - 34 }, { 58, -92 }, 10)
	path({ 24, PLAZA.v + 34 }, { 58, 66 }, 10)
	-- Puddles in the low spots.
	for i, p in { { -4, -120, 5 }, { 6, -96, 3.5 }, { -12, 4, 4 }, { 30, -20, 3 }, { -3, 70, 6 }, { 52, -6, 3 } } do
		part("Puddle", "Cylinder", p[1], 0.38, p[2], 0.05, p[3] * 2, p[3] * 1.4, "#2f3a40", "Glass", mul(ry(i), rz(math.pi / 2)), { t = 0.25, refl = 0.25 })
	end
	-- The park going back to the woods: young trees, bushes, tall grass where nothing was built.
	local spots = {
		{ -40, -120, 2.2, true }, { 40, -140, 1.8, false }, { -132, -40, 2.4, true }, { -60, -40, 1.6, false },
		{ 140, 60, 2.6, true }, { 92, 70, 1.8, false }, { -50, 100, 2.2, true }, { 60, 130, 2.0, false },
		{ -140, 100, 2.0, true }, { 140, -70, 2.2, true }, { -30, 145, 1.6, true }, { 110, -100, 1.9, false },
		{ 26, -146, 1.5, true }, { -150, 20, 2.3, false }, { 150, 10, 1.8, true },
	}
	for _, t in spots do
		youngTree(t[1], t[2], t[3], t[4])
	end
	for i = 1, 60 do
		local a = hash(i, 3, 7) * math.pi * 2
		local rr = 30 + hash(i, 4, 7) * 128
		local u, v = math.cos(a) * rr, math.sin(a) * rr
		-- (Not on the midway's slabs, nor inside the rides: ThemePark.busy.)
		if math.abs(u) > 12 and not ThemePark.busy(u, v) then
			bush(u, v, 1.4 + hash(i, 5, 7) * 1.6, 0)
		end
	end
end

-- Where the big things stand, so the scattered bushes keep off them.
function ThemePark.busy(u: number, v: number): boolean
	local function within(cu: number, cv: number, r: number): boolean
		return (u - cu) ^ 2 + (v - cv) ^ 2 < r * r
	end
	if within(PLAZA.u, PLAZA.v, PLAZA.r + 2) or within(WHEEL.u, WHEEL.v, 54) or within(60, -92, 22) or within(60, 70, 26) then
		return true
	end
	if u > FUNHOUSE.u0 - 6 and u < FUNHOUSE.u1 + 4 and v > FUNHOUSE.v0 - 24 and v < FUNHOUSE.v1 + 4 then
		return true
	end
	-- (The coaster's ground, roughly.)
	if u < -60 and u > -140 and v > -110 and v < 100 then
		return true
	end
	if math.abs(u - ZARA.u) < 14 and math.abs(v - ZARA.v) < 10 then
		return true
	end
	-- The stalls along the midway.
	if math.abs(u) < 40 and v < -60 and v > -160 then
		return true
	end
	return false
end

-- ---------------------------------------------------------------------------------------------
-- The fence, the gate and the ticket booths.

local function fence()
	local R = ThemePark.FENCE_R
	local section = 10
	local count = math.floor(2 * math.pi * R / section)
	local gateHalf = 17 / R -- (the gate's span, in angle, each side of north)
	local north = -math.pi / 2
	-- The gap in by the west ticket booth: two panels fallen flat, a third leaning.
	local function angleOff(a: number): number
		local d = (a - north + math.pi) % (2 * math.pi) - math.pi
		return d
	end
	for i = 0, count - 1 do
		local a0 = i / count * 2 * math.pi
		local a1 = (i + 1) / count * 2 * math.pi
		local am = (a0 + a1) / 2
		local d = angleOff(am)
		if math.abs(d) < gateHalf then
			continue
		end
		local u0, v0 = math.cos(a0) * R, math.sin(a0) * R
		local u1, v1 = math.cos(a1) * R, math.sin(a1) * R
		local um, vm = (u0 + u1) / 2, (v0 + v1) / 2
		-- Posts at each end.
		bar("FencePost", { u0, -0.5, v0 }, { u0, 8.2, v0 }, 0.4, C.woodDark, "Wood", { solid = true })
		local yaw = math.atan2(-math.cos(am), -math.sin(am)) -- (its X along the ring)
		local tang = { -math.sin(am), math.cos(am) }
		local gap = d < -gateHalf and d > -gateHalf - 3.2 * section / R -- the three sections west of the gate
		local k = hash(i, 1, 11)
		if gap then
			local which = math.floor((-gateHalf - d) / (section / R))
			if which == 1 then
				-- Leaning in, hanging off one post.
				part("Fence", "Block", um + math.cos(am) * -1.6, 3.2, vm + math.sin(am) * -1.6, section, 6.5, 0.35, C.woodGrey, "WoodPlanks", mul(ry(yaw), rx(-0.5)), { solid = true })
			else
				-- Flat in the grass, inside.
				part("Fence", "Block", um - math.cos(am) * 3.6, 0.45, vm - math.sin(am) * 3.6, section, 0.35, 6.5, C.woodGrey, "WoodPlanks", mul(ry(yaw), rz((hash(i, 2, 1) - 0.5) * 0.08)), { solid = true })
				weeds(um - math.cos(am) * 3.6, vm - math.sin(am) * 3.6, 4, 0.6)
			end
		elseif k < 0.07 then
			-- Fallen outward (the woods' side).
			part("Fence", "Block", um + math.cos(am) * 3.6, 0.4, vm + math.sin(am) * 3.6, section, 0.35, 6.5, C.woodGrey, "WoodPlanks", ry(yaw), { solid = true, fine = true })
			-- (A hole is still a hole: a few boards stay up in it.)
			for b = -1, 1, 2 do
				local bu, bv = um + tang[1] * b * 3.2, vm + tang[2] * b * 3.2
				block("Board", bu, 2.4, bv, 1, 4.8, 0.3, C.woodGrey, "WoodPlanks", yaw, { solid = true })
			end
		else
			local lean = if k < 0.2 then (hash(i, 3, 1) - 0.5) * 0.35 else (hash(i, 3, 1) - 0.5) * 0.06
			part("Fence", "Block", um, 3.6, vm, section, 6.8, 0.35, if hash(i, 4, 1) > 0.5 then C.woodGrey else C.wood, "WoodPlanks", mul(ry(yaw), rx(lean)), { solid = true })
			-- Its two rails behind.
			for _, y in { 1.6, 5.8 } do
				part("Rail", "Block", um - math.cos(am) * 0.3, y, vm - math.sin(am) * 0.3, section, 0.5, 0.3, C.woodDark, "Wood", ry(yaw), { fine = true })
			end
			-- A ragged top: a few boards stand proud of the rest, one snapped short.
			if math.abs(lean) < 0.05 then
				for b = 0, 2 do
					local t = (hash(i, b, 21) - 0.5) * (section - 1.4)
					local tall = 0.5 + hash(i, b, 22) * 0.9
					block("Picket", um + tang[1] * t + math.cos(am) * 0.05, 7 + tall / 2, vm + tang[2] * t + math.sin(am) * 0.05, 1.1, tall, 0.3, C.woodGrey, "WoodPlanks", yaw, { fine = true })
				end
				-- Old posters pasted on the woods' side, peeling.
				if hash(i, 6, 1) > 0.82 then
					local posters = { "COME ONE\nCOME ALL", "RIDE THE\nTHUNDER PINE", "LAUGHING\nJACK'S", "THE BIG\nWHEEL", "OPEN\nTIL DARK" }
					local text = posters[1 + math.floor(hash(i, 7, 1) * #posters)]
					part("Poster", "Block", um + math.cos(am) * 0.2, 3.8, vm + math.sin(am) * 0.2, 3, 4, 0.05, if hash(i, 8, 1) > 0.5 then C.cream else C.yellow, "SmoothPlastic", mul(ry(yaw), rz((hash(i, 9, 1) - 0.5) * 0.12)), { text = text, textFace = "Front", tc = C.red, fine = true })
				end
			end
		end
		if hash(i, 5, 1) > 0.6 then
			weeds(um - math.cos(am) * 1, vm - math.sin(am) * 1, 3)
		end
	end
end

local function letters(text: string, u: number, y: number, v: number, w: number, h: number, missing: { [number]: boolean }, hanging: { [number]: boolean })
	-- Big letters on the gate's sign, each its own tile, some gone, one hanging by a corner.
	local n = #text
	local step = w / n
	for i = 1, n do
		local ch = string.sub(text, i, i)
		if ch ~= " " and not missing[i] then
			local lu = u + w / 2 - step * (i - 0.5) -- seen from the road (-v), +u is on the left
			if hanging[i] then
				local r = mul(ry(facing(0, -1)), rz(0.75))
				part("Letter", "Block", lu + 0.6, y - 1.4, v - 0.45, step * 0.9, h, 0.25, C.cream, "SmoothPlastic", r, { text = ch, textFace = "Front", tc = C.red })
			else
				part("Letter", "Block", lu, y + (hash(i, 7, 2) - 0.5) * 0.3, v - 0.45, step * 0.9, h, 0.25, C.cream, "SmoothPlastic", mul(ry(facing(0, -1)), rz((hash(i, 6, 2) - 0.5) * 0.08)), { text = ch, textFace = "Front", tc = C.red })
			end
		end
	end
end

local function booth(u: number, v: number, flip: number)
	-- A ticket booth: striped walls, a window with broken glass, a little pointed roof.
	local w, d, h = 7, 7, 8
	for i = 0, 5 do
		local col = if i % 2 == 0 then C.red else C.cream
		local x = u - w / 2 + (i + 0.5) * w / 6
		block("Booth", x, h / 2, v + d / 2 - 0.25, w / 6, h, 0.5, col, "WoodPlanks", 0, { solid = true })
		-- (The front has the window's opening: under it and over it, and whole at the ends.)
		if i == 0 or i == 5 then
			block("Booth", x, h / 2, v - d / 2 + 0.25, w / 6, h, 0.5, col, "WoodPlanks", 0, { solid = true })
		else
			block("Booth", x, 1.95, v - d / 2 + 0.25, w / 6, 3.9, 0.5, col, "WoodPlanks", 0, { solid = true })
			block("Booth", x, (6.9 + h) / 2, v - d / 2 + 0.25, w / 6, h - 6.9, 0.5, col, "WoodPlanks", 0, { solid = true })
		end
	end
	block("Booth", u - w / 2 + 0.25, h / 2, v, 0.5, h, d - 1, C.cream, "WoodPlanks", 0, { solid = true })
	block("Booth", u + w / 2 - 0.25, h / 2, v, 0.5, h, d - 1, C.cream, "WoodPlanks", 0, { solid = true })
	-- The window over the counter, on the side facing the road (-v), its glass cracked.
	block("Counter", u, 3.6, v - d / 2 - 0.5, w - 1, 0.4, 1.4, C.woodDark, "Wood", 0, { solid = true })
	-- (The glass in the opening, set into the wall's middle; the end boards hold its edges.)
	block("Window", u, 5.4, v - d / 2 + 0.25, w - 1.6, 3, 0.2, "#9fb3b8", "Glass", 0, { t = 0.55 })
	block("Crack", u - 1, 5.8, v - d / 2 + 0.12, 2.2, 0.12, 0.05, "#e8eef0", "SmoothPlastic", 0.7)
	sign("Sign", u, h + 0.9, v - d / 2 - 0.3, w, 1.6, 0, -1, "TICKETS", C.yellow, C.red)
	-- A roof of four sloping halves.
	-- (A wedge's tall side is its +Z side: each half's turned so it's toward the ridge.)
	part("Roof", "Wedge", u, h + 1.5, v - d / 4 - 0.15, w + 1.2, 3, d / 2 + 0.3, C.red, "WoodPlanks", nil, { solid = true })
	part("Roof", "Wedge", u, h + 1.5, v + d / 4 + 0.15, w + 1.2, 3, d / 2 + 0.3, C.red, "WoodPlanks", ry(math.pi), { solid = true })
	ball("Finial", u, h + 3.2, v, 0.9, 0.9, 0.9, C.yellow, "Metal")
	-- Inside: an old till, a roll of tickets on the floor.
	block("Till", u, 4.1, v - 2.5, 1.6, 0.9, 1.2, C.steel, "Metal", 0, { fine = true })
	part("TicketRoll", "Cylinder", u + 1.2, 0.45, v + 1, 0.7, 0.9, 0.9, C.red, "SmoothPlastic", ry(0.4), { fine = true })
	vine(u + flip * (w / 2 + 0.15), h, v - 1, 5)
	weeds(u + flip * 4.4, v - 2, 4)
end

local function gate()
	local v = GATE_V
	-- The arch: two striped pillars and the sign between them, marquee bulbs round it.
	for _, side in { -1, 1 } do
		local u = side * 16
		for k = 0, 8 do
			bar("Pillar", { u, k * 3, v }, { u, k * 3 + 3, v }, 1.6, if k % 2 == 0 then C.red else C.cream, "SmoothPlastic", { solid = true })
		end
		ball("Pillar", u, 27.6, v, 4, 4, 4, C.yellow, "Metal", nil, { solid = true })
		bar("Spike", { u, 29, v }, { u, 31.5, v }, 0.3, C.yellow, "Metal")
		-- Bulbs up its front.
		for k = 1, 7 do
			bulb(u, k * 3.2, v - 1.7, 0.45)
		end
		vine(u + side * 1.5, 22, v - 0.5, 12)
	end
	-- The sign board and its frame (one letter gone, one hanging).
	block("ArchBoard", 0, 22, v, 30, 6, 0.8, C.purple, "WoodPlanks", 0, { solid = true })
	block("ArchTrim", 0, 25.2, v, 31, 0.6, 1, C.yellow, "Metal")
	block("ArchTrim", 0, 18.8, v, 31, 0.6, 1, C.yellow, "Metal")
	-- A row of scallops along the top.
	for k = 0, 9 do
		ball("Scallop", -13.5 + k * 3, 25.6, v, 3, 1.6, 0.8, if k % 2 == 0 then C.red else C.cream, "SmoothPlastic")
	end
	letters("HOLLOW PINES", 0, 23.4, v, 27, 2.6, { [5] = true }, { [9] = true })
	letters("FUNLAND", 0, 20.3, v, 18, 2.4, {}, { [4] = true })
	for k = 0, 11 do
		bulb(-14.5 + k * 2.65, 25.2, v - 0.75, 0.4)
		bulb(-14.5 + k * 2.65, 18.8, v - 0.75, 0.4)
	end
	-- The gates: iron bars, chained and padlocked shut.
	for _, side in { -1, 1 } do
		local u0 = side * 0.2
		local u1 = side * 14.4
		bar("GateRail", { u0, 1.2, v }, { u1, 1.2, v }, 0.2, C.rustDark, "CorrodedMetal")
		bar("GateRail", { u0, 9.5, v }, { u1, 9.5, v }, 0.2, C.rustDark, "CorrodedMetal")
		block("GateBlock", side * 7.3, 5.6, v, 14.2, 11.2, 0.6, C.rust, "CorrodedMetal", 0, { solid = true, t = 1 })
		for k = 0, 13 do
			local u = u0 + side * (k + 0.5)
			local top = 10.6 + math.sin(k / 13 * math.pi) * 1.6 * (if side > 0 then 1 else 1)
			bar("GateBar", { u, 0.2, v }, { u, top, v }, 0.14, C.rust, "CorrodedMetal")
			ball("GateTip", u, top + 0.2, v, 0.45, 0.6, 0.45, C.rustDark, "CorrodedMetal", nil, { fine = true })
		end
	end
	-- The chain and padlock in the middle.
	for k = 0, 5 do
		local y = 6.2 - k * 0.35
		part("Chain", "Cylinder", (k - 2.5) * 0.55, y, v - 0.5, 0.15, 0.6, 0.6, C.steel, "Metal", mul(ry(if k % 2 == 0 then 0 else math.pi / 2), rz(math.pi / 2)))
	end
	block("Padlock", 0, 4.6, v - 0.6, 1, 1.2, 0.5, "#8a7a55", "Metal", 0)
	sign("Closed", 0, 4.2, v - 0.8, 4.2, 1.6, 0, -1, "CLOSED", "#cfc4a8", "#7d1f1a", nil, 0.12)
	-- The booths either side, just inside the fence.
	booth(-26, v + 9, -1)
	booth(26, v + 9, 1)
	-- Turnstiles behind the gate.
	for k = -1, 1 do
		local u = k * 4
		bar("Turnstile", { u, 0, v + 6 }, { u, 3, v + 6 }, 0.35, C.steel, "Metal", { solid = true })
		for a = 0, 2 do
			local ang = a * math.pi * 2 / 3 + k
			bar("Arm", { u, 2.6, v + 6 }, { u + math.cos(ang) * 1.8, 2.6, v + 6 + math.sin(ang) * 1.8 }, 0.12, C.steel, "Metal", { fine = true })
		end
	end
	-- Notes on the west booth, for whoever came in by the gap.
	note(-26 + 3.6, 5.2, v + 9 + 1.5, 1, 0, "LAST DAY\nAug 31 1987\nThe wheel\nstopped.\nThey never\nreopened.")
	-- An old map board inside the gate.
	block("MapPost", -11, 3, v + 14, 0.5, 6, 0.5, C.woodDark, "Wood", 0, { solid = true })
	block("MapPost", -5, 3, v + 14, 0.5, 6, 0.5, C.woodDark, "Wood", 0, { solid = true })
	sign("ParkMap", -8, 5.2, v + 13.7, 6.6, 4, 0, -1, "THUNDER PINE  <\nFUNHOUSE  >\nBIG WHEEL  ^", "#d9cdb2", "#4a3a2a")
end

-- ---------------------------------------------------------------------------------------------
-- The roadside sign at the track's start (the old way in, faded and leaning).

local function roadSign()
	local t = PARK.track
	-- (In world terms: a few studs off the loop's shoulder, beside the track.)
	local x, z = t[1] + 16, t[2] + Landscape.SHOULDER + 14
	local u, v = x - CX, z - CZ
	local gy = Landscape.sample(x, z).h - PY
	for _, du in { -5, 5 } do
		block("SignLeg", u + du, gy + 4, v, 0.7, 9, 0.7, C.woodDark, "Wood", 0.05, { solid = true })
	end
	local r = mul(ry(facing(0, -1)), rz(-0.09))
	part("Billboard", "Block", u, gy + 8.6, v, 14, 6, 0.4, "#b9ad92", "WoodPlanks", r, { solid = true, text = "HOLLOW PINES\nFUNLAND\nTHIS WAY >", textFace = "Front", tc = "#8a3d33" })
	part("Billboard", "Block", u + 4.6, gy + 11.4, v - 0.25, 3.6, 0.9, 0.1, "#cdbf9f", "SmoothPlastic", r, { text = "CLOSED", textFace = "Front", tc = "#5a1d18" })
	weeds(u - 4, v + 1, 4, gy)
	weeds(u + 3, v + 1.5, 4, gy)
	bush(u + 7, v + 2, 2, gy)
end

-- ---------------------------------------------------------------------------------------------
-- Game stalls and the food stand along the midway.

local function stall(u: number, v: number, face: number, kind: string, idx: number)
	-- A stall facing the midway (face = +1: its front looks +u; -1: -u).
	local w, d, h = 10, 7, 7.5
	local cols = ({ { C.red, C.cream }, { C.blue, C.cream }, { C.teal, C.yellow }, { C.purple, C.yellow } })[idx % 4 + 1]
	local back = u - face * d / 2
	block("StallBack", back, h / 2, v, 0.5, h, w, C.woodGrey, "WoodPlanks", 0, { solid = true })
	for _, s in { -1, 1 } do
		block("StallSide", u, h / 2, v + s * w / 2, d, h, 0.5, C.woodGrey, "WoodPlanks", 0, { solid = true })
		bar("Post", { u + face * d / 2, 0, v + s * (w / 2 - 0.3) }, { u + face * d / 2, h, v + s * (w / 2 - 0.3) }, 0.3, cols[1], "Wood", { solid = true })
	end
	block("Counter", u + face * (d / 2 - 0.6), 1.7, v, 1.2, 3.4, w - 1, cols[2], "WoodPlanks", 0, { solid = true })
	-- A striped awning, torn: one stripe gone, one hanging.
	for i = 0, 5 do
		local sv = v - w / 2 + (i + 0.5) * w / 6
		local hang = (idx + i) % 7 == 3
		if (idx + i) % 9 == 5 then
			continue
		end
		local r = mul(ry(0), rz(face * (if hang then 1.2 else 0.32)))
		part("Awning", "Block", u + face * (d / 2 + 0.9), h + 0.2 - (if hang then 1.5 else 0), sv, 4, 0.2, w / 6, if i % 2 == 0 then cols[1] else cols[2], "Fabric", r)
	end
	block("Roof", u, h + 0.25, v, d, 0.5, w + 0.6, C.woodDark, "WoodPlanks", 0, { solid = true })
	local title = ({ ring = "RING TOSS", ducks = "LUCKY DUCKS", darts = "POP-A-BALLOON", corn = "CORN DOGS" })[kind] or kind
	-- (Stood on the roof's front edge.)
	sign("StallSign", u + face * (d / 2 - 0.25), h + 1.5, v, w - 1, 2, face, 0, title, cols[2], cols[1], nil, (hash(u, v, 1) - 0.5) * 0.1)
	-- What's left inside.
	local inner = u - face * 1
	if kind == "ring" then
		for row = 0, 2 do
			for k = 0, 3 do
				part("Bottle", "Cylinder", inner - face * row * 1.2, 4 + row * 0.8 + 0.6, v - 2.4 + k * 1.6, 1.2, 0.6, 0.6, if (row + k) % 3 == 0 then "#4a7a5a" else "#7a5a3a", "Glass", rz(math.pi / 2), { fine = row > 0 })
			end
			block("Shelf", inner - face * row * 1.2, 4 + row * 0.8, v, 1.2, 0.2, w - 2, C.woodDark, "Wood")
		end
		-- (The shelves' two sides, down to the ground.)
		for _, s in { -1, 1 } do
			block("ShelfSide", inner - face * 1.2, 2.85, v + s * (w / 2 - 0.95), 3.4, 5.7, 0.2, C.wood, "Wood")
		end
		for k = 0, 2 do
			part("Ring", "Cylinder", u + face * 2 - k * 0.3, 0.1, v + k * 1.4 - 1, 0.2, 1, 1, C.red, "SmoothPlastic", rz(math.pi / 2), { fine = true })
		end
	elseif kind == "ducks" then
		block("Trough", inner, 3.2, v, 2.2, 0.8, w - 2, "#3a5a6a", "Metal")
		for _, s in { -1, 1 } do
			block("TroughTrestle", inner, 1.42, v + s * (w / 2 - 2.2), 1.8, 2.84, 0.5, C.woodDark, "Wood")
		end
		for k = 0, 5 do
			local tipped = k == 2 or k == 4
			ball("Duck", inner + (hash(k, 1, 3) - 0.5) * 0.6, if tipped then 3.3 else 3.9, v - 3.5 + k * 1.4, 0.9, 0.8, 1.1, C.yellow, "SmoothPlastic", k)
			if not tipped then
				-- (Head and bill on phones too: without them, plain yellow eggs; Studio walk 2026-12-21.)
				ball("DuckHead", inner, 4.5, v - 3.2 + k * 1.4, 0.55, 0.55, 0.55, C.yellow, "SmoothPlastic")
				ball("DuckBill", inner, 4.42, v - 2.86 + k * 1.4, 0.3, 0.16, 0.32, "#f08a24", "SmoothPlastic")
			end
		end
	elseif kind == "darts" then
		block("Board", back + face * 0.3, 4.4, v, 0.2, 4.2, w - 2, C.cream, "Wood")
		for k = 0, 8 do
			local bu, by = v - 3.2 + (k % 3) * 3.2, 3.4 + math.floor(k / 3) * 1.4
			if k % 3 ~= 1 or k == 4 then
				-- A balloon gone soft and wrinkled.
				ball("Balloon", back + face * 0.6, by, bu, 0.5, 0.9, 0.8, ({ C.red, C.blue, C.yellow, C.pink })[k % 4 + 1], "SmoothPlastic", nil, { fine = true })
			end
		end
	elseif kind == "corn" then
		block("Fryer", inner, 3.9, v - 2, 2, 1.4, 3, C.steel, "Metal")
		block("FryerStand", inner, 1.6, v - 2, 1.6, 3.2, 2.4, C.steel, "DiamondPlate", 0)
		block("Menu", back + face * 0.3, 5.3, v + 1.8, 0.2, 2.6, 3.4, "#e5d9b9", "SmoothPlastic", 0, { text = "CORN DOG 25c\nSODA 10c\nCANDY FLOSS 15c", textFace = if face > 0 then "Right" else "Left", tc = "#6a2c22", font = "hand" })
	end
	-- A big faded prize teddy, sagging in the corner (most stalls).
	if kind ~= "corn" then
		local tu, tv = inner - face * 0.8, v + w / 2 - 1.6
		ball("Teddy", tu, 5.6, tv, 1.6, 1.8, 1.4, "#9a7b5e", "Fabric")
		if kind ~= "ring" then
			-- (Sat on a stack of crates.)
			block("TeddyCrate", tu, 1.25, tv, 1.7, 2.5, 1.7, C.wood, "WoodPlanks", 0.1)
			block("TeddyCrate", tu, 3.65, tv, 1.5, 2.3, 1.5, C.woodGrey, "WoodPlanks", -0.15)
		end
		ball("TeddyHead", tu, 7, tv, 1.2, 1.1, 1.1, "#9a7b5e", "Fabric", nil, { fine = true })
	end
	weeds(u + face * (d / 2 + 1), v + 3, 3)
end

local function midway()
	local kinds = { "ring", "ducks", "darts", "corn" }
	local k = 0
	for _, side in { -1, 1 } do
		for i, v in { -146, -130, -114, -66 } do
			local u = side * 20
			-- (Madame Zara stands where the west side's third stall would.)
			if side < 0 and v == -114 then
				continue
			end
			stall(u, v, -side, kinds[(k % 4) + 1], k)
			k += 1
			if i == 1 then
				note(u - side * 0.2, 5.2, v - 5.3, 0, -1, "OUT OF\nORDER")
			end
		end
	end
	-- Lamp posts down the midway, string lights between them (bulbs dead until the power's back).
	local lamps = {}
	for i, v in { -156, -138, -120, -102, -84 } do
		for _, side in { -1, 1 } do
			local u = side * 11
			local bent = i == 3 and side > 0
			local top = { u, 13, v }
			if bent then
				-- One bent over, its head near the ground.
				bar("Lamp", { u, 0, v }, { u, 6, v }, 0.35, "#3a3d3a", "Metal", { solid = true })
				bar("Lamp", { u, 6, v }, { u + 5, 3.4, v + 1 }, 0.33, "#3a3d3a", "Metal")
				ball("LampHead", u + 5.4, 3.1, v + 1.1, 1.4, 1.1, 1.4, "#3a3d3a", "Metal")
			else
				bar("Lamp", { u, 0, v }, { u, 13, v }, 0.35, "#3a3d3a", "Metal", { solid = true })
				disc("LampBase", u, 0.5, v, 0.8, 1, "#3a3d3a", "Metal")
				ball("LampHead", u, 13.6, v, 1.6, 1.4, 1.6, "#3a3d3a", "Metal")
				bulb(u, 13, v, 1, C.bulbOn, true)
				table.insert(lamps, top)
			end
		end
	end
	-- Strings of bulbs zig-zagging across the midway.
	for i = 1, #lamps - 2, 2 do
		local a, b = lamps[i], lamps[i + 3] or lamps[i + 1]
		local n = 9
		for k = 0, n do
			local s = k / n
			local u = a[1] + (b[1] - a[1]) * s
			local v = a[3] + (b[3] - a[3]) * s
			local y = 12.6 - math.sin(s * math.pi) * 2.6
			if k > 0 then
				local ps = (k - 1) / n
				local pu, pv = a[1] + (b[1] - a[1]) * ps, a[3] + (b[3] - a[3]) * ps
				local py = 12.6 - math.sin(ps * math.pi) * 2.6
				beam("Wire", { pu, py + 0.3, pv }, { u, y + 0.3, v }, 0.08, 0.08, "#1f1f1f", "SmoothPlastic")
			end
			if k > 0 and k < n and hash(i, k, 13) > 0.18 then
				bulb(u, y, v, 0.45, ({ C.bulbOn, "#ff8a7a", "#8ad1ff", "#9dff8a" })[k % 4 + 1])
			end
		end
	end
	-- Benches and bins.
	for _, b in { { -9, -92, 1 }, { 9, -110, -1 }, { -9, -140, 1 } } do
		local u, v, f = b[1], b[2], b[3]
		block("Bench", u, 1.6, v, 1.6, 0.3, 5, C.woodGrey, "WoodPlanks", 0, { solid = true })
		block("Bench", u - f * 0.8, 2.6, v, 0.2, 1.6, 5, C.woodGrey, "WoodPlanks", 0)
		for _, dv in { -2, 2 } do
			block("BenchLeg", u, 0.8, v + dv, 1.4, 1.6, 0.3, "#3a3d3a", "Metal", 0)
		end
	end
	for _, b in { { 9, -148 }, { -9, -122 }, { 9, -82 } } do
		disc("Bin", b[1], 1.6, b[2], 1, 3.2, "#4a5a4a", "DiamondPlate", { solid = true })
		ball("Litter", b[1] + 1.4, 0.5, b[2] + 0.6, 1, 0.5, 0.8, "#cfc8b0", "SmoothPlastic", nil, { fine = true })
	end
	-- Popcorn boxes and a lost balloon string on the path.
	-- (Red-and-cream striped cartons, some knocked over, old kernels spilt round them.)
	for i = 1, 8 do
		local u, v = (hash(i, 1, 33) - 0.5) * 14, -150 + hash(i, 2, 33) * 90
		local over = i % 3 == 0
		local r = if over then mul(ry(i), rz(math.pi / 2)) else ry(i)
		local cy = if over then 0.65 else 0.75 -- (the path's top is at 0.3)
		local function at3(dx: number, dy: number, dz: number): (number, number, number)
			return u + r[1] * dx + r[2] * dy + r[3] * dz, cy + r[4] * dx + r[5] * dy + r[6] * dz, v + r[7] * dx + r[8] * dy + r[9] * dz
		end
		part("Popcorn", "Block", u, cy, v, 0.7, 0.9, 0.7, C.cream, "SmoothPlastic", r, { fine = true })
		-- (Two red stripes on every side, the carton's top rim folded out.)
		for _, sx in { -0.18, 0.18 } do
			local x, y, z = at3(sx, 0, 0)
			part("PopcornStripe", "Block", x, y, z, 0.14, 0.88, 0.76, C.red, "SmoothPlastic", r, { fine = true })
			x, y, z = at3(0, 0, sx)
			part("PopcornStripe", "Block", x, y, z, 0.76, 0.88, 0.14, C.red, "SmoothPlastic", r, { fine = true })
		end
		local x, y, z = at3(0, 0.47, 0)
		part("PopcornRim", "Block", x, y, z, 0.78, 0.06, 0.78, C.cream, "SmoothPlastic", r, { fine = true })
		-- Kernels: heaped in an upright carton, spilt out of a fallen one.
		for k = 1, 4 do
			local kx, ky, kz
			if over then
				kx, ky, kz = at3((hash(i, k, 41) - 0.5) * 0.5, 0.7 + k * 0.25, (hash(i, k, 42) - 0.5) * 0.5)
				ky = 0.42
			else
				kx, ky, kz = at3((hash(i, k, 41) - 0.5) * 0.4, 0.55, (hash(i, k, 42) - 0.5) * 0.4)
			end
			ball("Kernel", kx, ky, kz, 0.24, 0.2, 0.24, if k % 2 == 0 then "#f3e4b0" else "#fff4d6", "SmoothPlastic", nil, { fine = true })
		end
	end
end

-- Madame Zara: the fortune-telling machine. Feed her the three Golden Tickets and the power
-- comes back on (server/ThemePark).
local function zara()
	local u, v = ZARA.u, ZARA.v
	local f = 1 -- facing +u, the midway
	-- The cabinet: a wooden box with a glass front, a crystal ball, her bust in a turban.
	block("ZaraBase", u, 2.2, v, 4, 4.4, 6, "#4a2f4f", "WoodPlanks", 0, { solid = true })
	block("ZaraGlassFrame", u, 8, v, 4, 7.2, 6, "#3a2440", "Wood", 0, { solid = true, t = 1 })
	for _, s in { -1, 1 } do
		block("ZaraPost", u + f * 1.8, 8, v + s * 2.8, 0.5, 7.2, 0.5, C.yellow, "Metal", 0)
		block("ZaraPost", u - f * 1.8, 8, v + s * 2.8, 0.5, 7.2, 0.5, C.yellow, "Metal", 0)
	end
	block("ZaraBack", u - f * 1.9, 8, v, 0.2, 7.2, 5.6, "#2a1a30", "Fabric", 0)
	block("ZaraGlass", u + f * 1.9, 8, v, 0.12, 7, 5.6, "#9fb0c0", "Glass", 0, { t = 0.7 })
	block("ZaraTop", u, 12, v, 4.6, 0.8, 6.6, "#4a2f4f", "WoodPlanks", 0, { solid = true })
	part("ZaraCrown", "Wedge", u, 13.3, v - 1.65, 4.6, 1.8, 3.3, C.yellow, "Metal")
	part("ZaraCrown", "Wedge", u, 13.3, v + 1.65, 4.6, 1.8, 3.3, C.yellow, "Metal", ry(math.pi))
	sign("ZaraSign", u + f * 2.4, 12.2, v, 5.4, 1.3, f, 0, "MADAME ZARA", "#2a1a30", C.gold)
	-- Her bust: a gold-fringed shawl on her shoulders, arms reaching round the crystal ball, a
	-- painted face (brows, nose, red lips), hoop earrings, a striped turban with a jewel and plume.
	local skin = "#d9b48f"
	-- (Her table: a draped stand from the cabinet's floor to under her and the ball.)
	block("ZaraTable", u - 0.1, 5.15, v, 3, 1.6, 4.4, "#4a1f3a", "Fabric", 0)
	ball("ZaraBody", u - 0.4, 7, v, 2.4, 2.6, 3, "#6a2f7a", "Fabric")
	ball("ZaraShawl", u - 0.45, 7.95, v, 2.3, 1.1, 3.4, "#b8893a", "Fabric")
	for k = -3, 3 do
		ball("ZaraFringe", u + 0.55, 7.55, v + k * 0.42, 0.22, 0.4, 0.22, C.gold, "Fabric", nil, { fine = true })
	end
	bar("ZaraNeck", { u - 0.35, 8.1, v }, { u - 0.35, 8.7, v }, 0.38, skin, "SmoothPlastic")
	for k = -2, 2 do
		ball("ZaraBead", u + 0.62, 7.95 - math.abs(k) * -0.08 - 0.25, v + k * 0.3, 0.2, 0.2, 0.2, if k % 2 == 0 then C.gold else "#3ad1a8", "Metal", nil, { fine = true })
	end
	ball("ZaraHead", u - 0.3, 9.2, v, 1.7, 1.9, 1.7, skin, "SmoothPlastic")
	ball("ZaraNose", u + 0.55, 9.05, v, 0.3, 0.42, 0.26, "#cfa680", "SmoothPlastic")
	block("ZaraLips", u + 0.48, 8.62, v, 0.14, 0.13, 0.42, "#9a2a3a", "SmoothPlastic", 0)
	ball("ZaraTurban", u - 0.4, 10.3, v, 2.1, 1.4, 2.1, "#7a2a3a", "Fabric")
	ball("ZaraWrap", u - 0.4, 10.05, v, 2.2, 0.5, 2.2, C.gold, "Fabric")
	ball("ZaraTopKnot", u - 0.45, 11.05, v, 0.8, 0.6, 0.8, "#7a2a3a", "Fabric")
	part("ZaraPlume", "Wedge", u + 0.15, 11.4, v, 0.12, 1.4, 0.6, "#d8b8ff", "Fabric", ry(-math.pi / 2), { fine = true })
	ball("ZaraJewel", u + 0.6, 10.2, v, 0.45, 0.45, 0.45, "#3ad1a8", "Neon", nil, { tag = "on" })
	ball("ZaraJewel", u + 0.6, 10.2, v, 0.45, 0.45, 0.45, "#2c5a50", "Glass", nil, { tag = "off" })
	for _, s in { -1, 1 } do
		ball("ZaraEyeWhite", u + 0.43, 9.4, v + s * 0.38, 0.22, 0.3, 0.38, "#f2ece0", "SmoothPlastic")
		ball("ZaraEye", u + 0.5, 9.4, v + s * 0.38, 0.2, 0.22, 0.22, C.black, "SmoothPlastic")
		part("ZaraBrow", "Block", u + 0.46, 9.72, v + s * 0.38, 0.1, 0.08, 0.4, "#2a1a20", "SmoothPlastic", rx(s * 0.25))
		bar("ZaraEarring", { u - 0.3, 8.5, v + s * 0.86 }, { u - 0.3, 8.5, v + s * 0.92 }, 0.22, C.gold, "Metal")
		-- Her arms: shoulder to elbow, elbow to the hands cupping the ball.
		bar("ZaraArm", { u - 0.5, 7.8, v + s * 1.4 }, { u + 0.15, 6.5, v + s * 1.55 }, 0.34, "#6a2f7a", "Fabric")
		bar("ZaraArm", { u + 0.15, 6.5, v + s * 1.55 }, { u + 0.6, 6.45, v + s * 1.05 }, 0.3, "#6a2f7a", "Fabric")
		ball("ZaraHand", u + 0.7, 6.4, v + s * 1, 0.8, 0.5, 0.8, skin, "SmoothPlastic")
		ball("ZaraBangle", u + 0.42, 6.45, v + s * 1.18, 0.42, 0.42, 0.42, C.gold, "Metal", nil, { fine = true })
	end
	-- The crystal ball: dark until the power's back, then glowing.
	ball("CrystalBall", u + 0.8, 6.6, v, 1.6, 1.6, 1.6, "#4a5a7a", "Glass", nil, { tag = "off", t = 0.2 })
	ball("CrystalBall", u + 0.8, 6.6, v, 1.6, 1.6, 1.6, "#9fd8ff", "Neon", nil, { tag = "on", light = { range = 12, brightness = 1, colour = "#8ac8ff" } })
	-- Its ticket slot and card slot, on the front.
	block("Slot", u + f * 2.05, 3.6, v - 1.2, 0.1, 0.25, 1.6, C.gold, "Metal", 0)
	sign("SlotSign", u + f * 2.06, 2.7, v - 1.2, 2.2, 1, f, 0, "3 GOLDEN\nTICKETS", "#2a1a30", C.gold)
	block("CardSlot", u + f * 2.05, 2, v + 1.4, 0.1, 0.3, 1.2, C.black, "Metal", 0)
	sign("Fortune", u + f * 2.1, 3.2, v + 1.4, 2.4, 1.4, f, 0, "YOUR FATE\nAWAITS", "#2a1a30", "#d8b8ff")
	-- Bulbs round her canopy.
	for k = 0, 6 do
		bulb(u + f * 2.4, 11.4, v - 3 + k, 0.4)
	end
	note(u + f * 2.11, 9.6, v + 3.4, f, 0, "She only\nwakes for\nGOLDEN\ntickets.\nThere were\nthree left.", 2.2, 3.2)
	weeds(u + 2.6, v + 3.6, 3)
	vine(u - 2.3, 12, v - 2.8, 9)
	-- A canopy over her booth.
	block("ZaraCanopy", u + 1, 14.3, v, 7, 0.3, 8.4, "#6a2f7a", "Fabric", 0, { solid = true })
	for _, s in { -1, 1 } do
		bar("ZaraPole", { u + 4.2, 0, v + s * 4 }, { u + 4.2, 14.3, v + s * 4 }, 0.25, C.yellow, "Metal", { solid = true })
	end
end
ThemePark.ZARA_AT = at(ZARA.u + 4.2, 0, ZARA.v)

-- ---------------------------------------------------------------------------------------------
-- The Thunder Pine: a wooden coaster in the park's west half. Its lift hill runs straight north
-- (-v) up the line u = LIFT_U; the lower half of the lift has collapsed (no track, no catwalk, only
-- broken pilings to climb), the maintenance catwalk beside the rest is missing a plank here and
-- there, and a train stands stuck at the top of the lift, its lead car tipped over the drop: the
-- first Golden Ticket is on the summit platform beside it.

local LIFT_U = -80
local LIFT_V0, LIFT_Y0, LIFT_SLOPE = 40, 5, 0.5 -- the lift's foot (v, track top) and its rise a stud
local LIFT_TOP_V = -72 -- where the lift tops out (track top 61)
local function liftY(v: number): number
	return LIFT_Y0 + (LIFT_V0 - v) * LIFT_SLOPE
end
ThemePark.liftY = liftY
local WALK_U = LIFT_U + 6 -- the catwalk's middle (on the lift's east side, toward the plaza)
local WALK_W = 3.6
local WALK_DROP = 0.6 -- the catwalk's deck lies this far under the track's top
-- The catwalk's intact stretches (v from, v to; going up the lift): a collapsed gap between the
-- first two (climb the pilings), then two missing planks to jump.
local WALK = { { 43, 26 }, { -14, -38 }, { -42, -56 }, { -59, LIFT_TOP_V } }
ThemePark.WALK = WALK
-- The summit platform beside the crest.
local SUMMIT = { u0 = WALK_U - WALK_W / 2, u1 = WALK_U + 4.6, v0 = LIFT_TOP_V - 14, v1 = LIFT_TOP_V, top = liftY(LIFT_TOP_V) - WALK_DROP }
ThemePark.SUMMIT = SUMMIT
-- The broken pilings across the collapsed stretch: (u, v, top), 3 x 3 studs.
local PILINGS = {
	{ -74, 21.5, 14.6 },
	{ -77.2, 16.6, 17.2 },
	{ -73.6, 11.8, 19.7 },
	{ -77.2, 7, 22.2 },
	{ -73.6, 2.2, 24.7 },
	{ -77.2, -2.6, 27.2 },
	{ -74, -8.6, 29.6 },
}
ThemePark.PILINGS = PILINGS
local PILE = 3

-- The circuit's middle line, through these (u, v, track top), closed: the station, the lift, a
-- turn west at the top, the first drop south, a camel hill, and round back east to the station.
local CIRCUIT = {
	{ -80, 72, 4.5 }, { -80, 56, 4.5 }, { -80, 40, 5 },
	{ -80, 20, 15 }, { -80, 0, 25 }, { -80, -20, 35 }, { -80, -40, 45 }, { -80, -60, 55 }, { -80, -72, 61 },
	{ -82, -84, 62.5 }, { -92, -96, 62 }, { -106, -100, 61 }, { -118, -92, 59 }, { -122, -78, 55 },
	{ -122, -60, 40 }, { -122, -40, 20 }, { -122, -20, 7 }, { -123, 0, 5 },
	{ -124, 20, 18 }, { -124, 32, 24 }, { -123, 46, 16 }, { -121, 62, 7 },
	{ -114, 80, 8 }, { -100, 90, 9 }, { -86, 86, 7 }, { -80, 80, 5 },
}
local function catmull(p0: V3, p1: V3, p2: V3, p3: V3, t: number): V3
	local t2, t3 = t * t, t * t * t
	local o = {}
	for i = 1, 3 do
		o[i] = 0.5 * ((2 * p1[i]) + (-p0[i] + p2[i]) * t + (2 * p0[i] - 5 * p1[i] + 4 * p2[i] - p3[i]) * t2 + (-p0[i] + 3 * p1[i] - 3 * p2[i] + p3[i]) * t3)
	end
	return o
end
-- The circuit sampled densely, with each sample's distance along it (u, track top, v order: the
-- park frame's).
local TRACK: { { number } } = {}
do
	local n = #CIRCUIT
	local total = 0
	local prev: V3? = nil
	for i = 1, n do
		local p0, p1, p2, p3 = CIRCUIT[(i - 2) % n + 1], CIRCUIT[i], CIRCUIT[i % n + 1], CIRCUIT[(i + 1) % n + 1]
		-- (The lift is a straight line: keep it on the line, whatever the spline does.)
		local straight = p1[1] == LIFT_U and p2[1] == LIFT_U and p1[2] <= LIFT_V0 and p2[2] >= LIFT_TOP_V and p1[2] > p2[2]
		for k = 0, 39 do
			local t = k / 40
			local q = catmull(p0, p1, p2, p3, t)
			if straight then
				local v = p1[2] + (p2[2] - p1[2]) * t
				q = { LIFT_U, v, liftY(v) }
			end
			local pt = { q[1], q[3], q[2] } -- u, y, v
			if prev then
				total += math.sqrt((pt[1] - prev[1]) ^ 2 + (pt[2] - prev[2]) ^ 2 + (pt[3] - prev[3]) ^ 2)
			end
			table.insert(TRACK, { pt[1], pt[2], pt[3], total })
			prev = pt
		end
	end
end
local TRACK_LEN = TRACK[#TRACK][4]
-- The point at distance s along the circuit, and its direction there.
local function along(s: number): (V3, V3)
	s = s % TRACK_LEN
	local lo, hi = 1, #TRACK
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if TRACK[mid][4] <= s then
			lo = mid
		else
			hi = mid
		end
	end
	local a, b = TRACK[lo], TRACK[hi]
	local k = if b[4] > a[4] then (s - a[4]) / (b[4] - a[4]) else 0
	local p = { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k }
	local dx, dy, dz = norm(b[1] - a[1], b[2] - a[2], b[3] - a[3])
	return p, { dx, dy, dz }
end
-- The across-the-track vector (level) for a direction.
local function across(d: V3): V3
	local x, y, z = norm(cross(0, 1, 0, d[1], d[2], d[3]))
	return { x, y, z }
end
-- Where along the circuit the track is gone: the lift's collapsed stretch, and a broken gap on
-- the drop and on the camel hill (for show).
local function liftS(v: number): number
	-- (Distance along from the circuit's start to the lift at v.)
	local best, bestS = math.huge, 0
	for _, t in TRACK do
		if math.abs(t[1] - LIFT_U) < 0.5 and math.abs(t[3] - v) < best then
			best, bestS = math.abs(t[3] - v), t[4]
		end
	end
	return bestS
end
local GONE: { { number } } = {}
do
	table.insert(GONE, { liftS(26), liftS(-14) })
	-- (On the drop, between v -48 and -40 on its way down; on the camel hill's top.)
	local function sAt(u: number, v: number): number
		local best, bestS = math.huge, 0
		for _, t in TRACK do
			local d = (t[1] - u) ^ 2 + (t[3] - v) ^ 2
			if d < best then
				best, bestS = d, t[4]
			end
		end
		return bestS
	end
	local a = sAt(-122, -46)
	table.insert(GONE, { a, a + 7 })
	local b = sAt(-124, 30)
	table.insert(GONE, { b, b + 5 })
end
local function gone(s: number): boolean
	for _, g in GONE do
		if s > g[1] and s < g[2] then
			return true
		end
	end
	return false
end

local function coaster()
	local WOOD, WOODC = "WoodPlanks", C.woodGrey
	-- Ties every 3 studs, rails between them, all along the track that's still there.
	local step = 3
	local n = math.floor(TRACK_LEN / step)
	-- (A tie only where a rail runs over it: a lone tie left between two broken stretches would
	-- hang in the air.)
	local railFrom: { V3? } = { nil, nil }
	local fromTie: number? = nil
	local ties: { { any } } = {}
	local rails: { { any } } = {}
	local railed: { [number]: boolean } = {}
	for i = 0, n do
		local s = i * step
		local p, d = along(s)
		local X = across(d)
		local Yx, Yy, Yz = cross(d[1], d[2], d[3], X[1], X[2], X[3])
		local rot = axes(X, { Yx, Yy, Yz }, d)
		if gone(s) then
			railFrom = { nil, nil }
			fromTie = nil
			continue
		end
		table.insert(ties, { i, p[1] - Yx * 0.25, p[2] - Yy * 0.25, p[3] - Yz * 0.25, rot })
		local drew = false
		for side = 1, 2 do
			local sg = if side == 1 then -1 else 1
			local rp = { p[1] + X[1] * sg * 2.3 + Yx * 0.25, p[2] + X[2] * sg * 2.3 + Yy * 0.25, p[3] + X[3] * sg * 2.3 + Yz * 0.25 }
			local from = railFrom[side]
			-- (Every second tie, and the last one standing before a break: the broken rails hang
			-- from there.)
			if from and (i % 2 == 0 or gone(s + step)) then
				table.insert(rails, { from, rp })
				railFrom[side] = rp
				drew = true
			elseif not from then
				railFrom[side] = rp
			end
		end
		if drew then
			-- (This rail runs over every tie from the last one it started at.)
			for k = fromTie :: number, i do
				railed[k] = true
			end
		end
		if drew or fromTie == nil then
			fromTie = i
		end
	end
	for _, t in ties do
		if railed[t[1]] then
			part("Tie", "Block", t[2], t[3], t[4], 7, 0.5, 1, if t[1] % 5 == 0 then C.woodDark else WOODC, "Wood", t[5], { solid = true })
		end
	end
	for _, r in rails do
		beam("Rail", r[1], r[2], 0.45, 0.5, C.rust, "CorrodedMetal", { solid = true })
	end
	-- The trestle: a bent every 8 studs along, two posts from the ground up to the track, ledgers
	-- across every 7 studs up, X bracing between bents.
	local prevPosts: { V3 }? = nil
	local bentStep = 8
	local m = math.floor(TRACK_LEN / bentStep)
	for i = 0, m - 1 do
		local s = i * bentStep + 2
		local p, d = along(s)
		local X = across(d)
		if gone(s) or p[2] < 3 then
			prevPosts = nil
			continue
		end
		local top = p[2] - 0.5
		local posts: { V3 } = {}
		for _, sg in { -1, 1 } do
			local pu, pv = p[1] + X[1] * sg * 3, p[3] + X[3] * sg * 3
			bar("Post", { pu, -0.5, pv }, { pu, top, pv }, 0.5, WOODC, "Wood", { solid = true })
			table.insert(posts, { pu, top, pv })
		end
		-- (Footings: a concrete block under each.)
		for _, q in posts do
			block("Footing", q[1], 0.3, q[3], 1.8, 1, 1.8, "#8a8780", "Concrete", 0, { fine = true })
		end
		local levels = math.floor(top / 7)
		for k = 1, levels do
			local y = k * 7
			beam("Ledger", { posts[1][1], y, posts[1][3] }, { posts[2][1], y, posts[2][3] }, 0.4, 0.6, C.woodDark, "Wood")
			-- An X across the bent.
			if k < levels or top - y > 3 then
				local y2 = math.min(y + 7, top)
				beam("Brace", { posts[1][1], y, posts[1][3] }, { posts[2][1], y2, posts[2][3] }, 0.3, 0.4, WOODC, "Wood", { fine = true })
			end
		end
		if prevPosts then
			for j = 1, 2 do
				local a, b = prevPosts[j], posts[j]
				local h = math.min(a[2], b[2])
				local y = 1
				while y + 7 <= h do
					beam("Brace", { a[1], y, a[3] }, { b[1], y + 7, b[3] }, 0.3, 0.4, WOODC, "Wood", { fine = (y // 7) % 2 == 1 })
					y += 7
				end
			end
		end
		prevPosts = posts
		-- Vines up some of the posts.
		if hash(i, 2, 41) > 0.72 then
			vine(posts[1][1] + 0.6, math.min(top, 18), posts[1][3], math.min(top, 18) - 0.5)
		end
	end

	-- The catwalk up the lift's east side: planks on outriggers, a handrail on its outer edge
	-- (broken in places).
	for wi, r in WALK do
		local vA, vB = r[1], r[2]
		local len = vA - vB
		local segs = math.max(1, math.floor(len / 3 + 0.5))
		for k = 0, segs - 1 do
			local a = vA - k * len / segs
			local b = vA - (k + 1) * len / segs
			local ya, yb = liftY(a) - WALK_DROP - 0.25, liftY(b) - WALK_DROP - 0.25
			beam("Catwalk", { WALK_U, ya, a - 0.05 }, { WALK_U, yb, b + 0.05 }, WALK_W, 0.5, if k % 3 == 1 then C.woodDark else C.wood, "WoodPlanks", { solid = true })
		end
		-- Outriggers and handrail posts every 4 studs.
		local v = vA
		local prevTop: V3? = nil
		while v >= vB - 0.01 do
			local deck = liftY(v) - WALK_DROP - 0.5
			beam("Outrigger", { LIFT_U + 3, deck - 0.4, v }, { WALK_U + WALK_W / 2, deck - 0.4, v }, 0.5, 0.6, C.woodDark, "Wood")
			beam("Strut", { LIFT_U + 3, deck - 3.4, v }, { WALK_U + WALK_W / 2 - 0.3, deck - 0.7, v }, 0.35, 0.4, C.woodDark, "Wood", { fine = true })
			local pu = WALK_U + WALK_W / 2 - 0.2
			local ptop = { pu, deck + 3.6, v }
			bar("RailPost", { pu, deck + 0.3, v }, ptop, 0.15, C.rust, "CorrodedMetal")
			if prevTop and hash(wi, v, 51) > 0.15 then
				bar("HandRail", prevTop, ptop, 0.14, C.rust, "CorrodedMetal")
				bar("HandRail", { prevTop[1], prevTop[2] - 1.8, prevTop[3] }, { ptop[1], ptop[2] - 1.8, ptop[3] }, 0.1, C.rust, "CorrodedMetal", { fine = true })
			elseif prevTop then
				-- A broken rail, hanging down.
				bar("HandRail", ptop, { ptop[1] + 0.8, ptop[2] - 3, ptop[3] + 1.2 }, 0.14, C.rust, "CorrodedMetal")
			end
			prevTop = ptop
			v -= 4
		end
		-- The planks at a gap's edges, splintered.
		if wi > 1 then
			local y = liftY(vA) - WALK_DROP
			part("Splinter", "Wedge", WALK_U - 0.8, y + 0.05, vA + 0.6, 1, 0.5, 1.2, C.wood, "Wood", ry(math.pi), { fine = true })
		end
		if wi < #WALK then
			local y = liftY(vB) - WALK_DROP
			part("Splinter", "Wedge", WALK_U + 0.7, y + 0.05, vB - 0.6, 1.1, 0.5, 1.2, C.wood, "Wood", nil, { fine = true })
		end
	end
	-- The summit platform: planks, a railing round it, a toolbox, and the ticket.
	do
		local sm = SUMMIT
		local w, dd = sm.u1 - sm.u0, sm.v1 - sm.v0
		block("Summit", (sm.u0 + sm.u1) / 2, sm.top - 0.3, (sm.v0 + sm.v1) / 2, w, 0.6, dd, C.wood, "WoodPlanks", 0, { solid = true })
		beam("Outrigger", { LIFT_U + 3, sm.top - 0.9, sm.v0 + 1 }, { sm.u1, sm.top - 0.9, sm.v0 + 1 }, 0.5, 0.6, C.woodDark, "Wood")
		beam("Outrigger", { LIFT_U + 3, sm.top - 0.9, sm.v1 - 1 }, { sm.u1, sm.top - 0.9, sm.v1 - 1 }, 0.5, 0.6, C.woodDark, "Wood")
		bar("SummitLeg", { sm.u1 - 0.4, -0.5, (sm.v0 + sm.v1) / 2 }, { sm.u1 - 0.4, sm.top - 0.6, (sm.v0 + sm.v1) / 2 }, 0.45, C.woodGrey, "Wood", { solid = true })
		for _, edge in { { sm.u1 - 0.2, sm.v0, sm.u1 - 0.2, sm.v1 }, { sm.u0, sm.v0 + 0.2, sm.u1, sm.v0 + 0.2 } } do
			bar("SummitRail", { edge[1], sm.top + 3.4, edge[2] }, { edge[3], sm.top + 3.4, edge[4] }, 0.14, C.rust, "CorrodedMetal")
			bar("SummitRail", { edge[1], sm.top + 1.7, edge[2] }, { edge[3], sm.top + 1.7, edge[4] }, 0.1, C.rust, "CorrodedMetal", { fine = true })
		end
		for _, c in { { sm.u1 - 0.2, sm.v0 + 0.2 }, { sm.u1 - 0.2, sm.v1 - 0.2 }, { sm.u0 + 0.2, sm.v0 + 0.2 } } do
			bar("SummitPost", { c[1], sm.top, c[2] }, { c[1], sm.top + 3.6, c[2] }, 0.15, C.rust, "CorrodedMetal")
		end
		block("Toolbox", sm.u1 - 1.4, sm.top + 0.5, sm.v0 + 2, 1.2, 1, 2.2, C.red, "Metal", 0.3, { fine = true })
		note(sm.u1 - 0.33, sm.top + 2.6, sm.v0 + 6, -1, 0, "Car 7 never\ncame back\nto the\nstation.\n- Gus, ops", 2.2, 2.8)
		sign("Danger", sm.u1 - 0.3, sm.top + 2.8, sm.v1 - 3, 3.2, 1.6, -1, 0, "DANGER\nKEEP OFF", "#d6b23a", "#2a2219")
	end
	-- The train stuck at the top: three cars on the lift, the lead one tipped over the crest.
	for k = 0, 2 do
		local v = LIFT_TOP_V + 3 + k * 7.6
		local p = { LIFT_U, liftY(v), v }
		local d = { norm(0, LIFT_SLOPE, -1) }
		local dd = { d[1], d[2], d[3] }
		local X = across(dd)
		local Yx, Yy, Yz = cross(dd[1], dd[2], dd[3], X[1], X[2], X[3])
		local Y = { Yx, Yy, Yz }
		local rot = axes(X, Y, dd)
		if k == 0 then
			-- (Tipped forward and to the side.)
			rot = mul(rot, mul(rx(-0.35), rz(0.18)))
		end
		local function at3(dx: number, dy: number, dz: number): V3
			return { p[1] + X[1] * dx + Y[1] * dy + dd[1] * dz, p[2] + X[2] * dx + Y[2] * dy + dd[2] * dz, p[3] + X[3] * dx + Y[3] * dy + dd[3] * dz }
		end
		local body = at3(0, 1.9, 0)
		part("CoasterCar", "Block", body[1], body[2], body[3], 5.2, 2.2, 6.6, if k == 0 then "#9a3b2f" else "#7d3a30", "Metal", rot, { solid = true })
		local seat = at3(0, 2.9, 1.2)
		part("CarSeat", "Block", seat[1], seat[2], seat[3], 4.4, 0.4, 2.6, "#3a2a22", "Fabric", rot, { fine = true })
		local back = at3(0, 3.7, 2.7)
		part("CarBack", "Block", back[1], back[2], back[3], 4.6, 2, 0.5, "#7d3a30", "Metal", rot)
		local nose = at3(0, 2, -3.8)
		part("CarNose", "Block", nose[1], nose[2], nose[3], 5.2, 1.8, 1, C.yellow, "Metal", rot)
		local bar1 = at3(0, 3.9, -0.4)
		part("LapBar", "Block", bar1[1], bar1[2], bar1[3], 4, 0.3, 0.3, C.steel, "Metal", rot, { fine = true })
		-- (Its arms down to the car's sides: it isn't hanging in the air.)
		for _, sx in { -2.1, 2.1 } do
			local arm = at3(sx, 3.45, -0.4)
			part("LapArm", "Block", arm[1], arm[2], arm[3], 0.25, 1, 0.25, C.steel, "Metal", rot, { fine = true })
		end
		for _, sx in { -2.3, 2.3 } do
			for _, sz in { -2.4, 2.4 } do
				local wp = at3(sx, 0.6, sz)
				part("CarWheel", "Cylinder", wp[1], wp[2], wp[3], 0.5, 1.1, 1.1, C.steel, "Metal", rot)
			end
		end
		local num = at3(2.65, 1.9, 0)
		part("CarNum", "Block", num[1], num[2], num[3], 0.1, 1.4, 1.4, C.cream, "SmoothPlastic", mul(rot, ry(-math.pi / 2)), { text = tostring(6 - k), textFace = "Front", tc = "#5a1d18" })
	end
	-- The station: a long deck beside the track with a roof, its sign, a control booth, stairs.
	do
		local u0, u1, v0, v1, top = LIFT_U + 3.8, LIFT_U + 14, 44, 76, 3.5
		block("Station", (u0 + u1) / 2, top - 1.75, (v0 + v1) / 2, u1 - u0, 3.5, v1 - v0, C.woodGrey, "WoodPlanks", 0, { solid = true })
		block("StationEdge", u0 + 0.3, top + 0.05, (v0 + v1) / 2, 0.6, 0.1, v1 - v0, C.yellow, "SmoothPlastic")
		for v = v0 + 2, v1 - 2, 7.5 do
			bar("StationPost", { u1 - 0.8, top, v }, { u1 - 0.8, top + 11, v }, 0.4, C.red, "Wood", { solid = true })
			bar("StationPost", { u0 + 0.6, top, v }, { u0 + 0.6, top + 11, v }, 0.4, C.red, "Wood", { solid = true })
		end
		-- (The roof: a shallow slope, a board missing halfway along.)
		for k = 0, 7 do
			local v = v0 + 2 + k * 4
			if k == 3 then
				continue
			end
			part("StationRoof", "Block", (u0 + u1) / 2 - 1, top + 11.6, v, u1 - u0 + 6, 0.5, 4, if k % 2 == 0 then C.red else C.cream, "WoodPlanks", rz(-0.08), { solid = true })
		end
		sign("StationSign", u1 + 0.2, top + 13.4, (v0 + v1) / 2, 18, 3.4, 1, 0, "THUNDER PINE", "#3a2a2a", C.yellow, nil, 0.04)
		-- Stairs up from the path (east side).
		for k = 0, 3 do
			local h = 0.875 * (k + 1)
			block("Step", u1 + 0.65 + (3 - k) * 1.3, h / 2, 52, 1.3, h, 6, C.woodGrey, "WoodPlanks", 0, { solid = true })
		end
		-- The operator's booth at the station's south end, its lever and dead lights.
		block("OpBooth", u1 - 3, top + 3, v1 - 3, 5, 6, 5, C.cream, "WoodPlanks", 0, { solid = true })
		block("OpWindow", u1 - 5.55, top + 4, v1 - 3, 0.1, 2.4, 3.6, "#9fb3b8", "Glass", 0, { t = 0.5 })
		block("OpRoof", u1 - 3, top + 6.3, v1 - 3, 6, 0.6, 6, C.red, "WoodPlanks", 0, { solid = true })
		bar("Lever", { u1 - 6, top, v1 - 6.5 }, { u1 - 6.4, top + 2.4, v1 - 6.1 }, 0.15, C.steel, "Metal")
		ball("LeverKnob", u1 - 6.4, top + 2.5, v1 - 6.1, 0.5, 0.5, 0.5, C.red, "SmoothPlastic")
		-- The queue rails, a zig-zag of pipes on the ground east of the station.
		for k = 0, 3 do
			local v = v0 + 4 + k * 6
			bar("Queue", { u1 + 6, 2.8, v }, { u1 + 18, 2.8, v }, 0.15, C.steel, "Metal")
			for _, u in { u1 + 6, u1 + 12, u1 + 18 } do
				bar("QueuePost", { u, 0, v }, { u, 3, v }, 0.18, C.steel, "Metal", { fine = u ~= u1 + 6 })
			end
		end
		sign("Height", u1 + 6.5, 3.6, v0 + 1.4, 3.4, 3.6, 0, -1, "YOU MUST\nBE THIS\nTALL", C.yellow, "#3a2a2a")
		bar("HeightPost", { u1 + 6.5, 0, v0 + 1.6 }, { u1 + 6.5, 1.9, v0 + 1.6 }, 0.2, C.woodDark, "Wood")
		sign("Warn", u0 + 4.5, top + 3.2, v0 - 0.3, 3.6, 2.2, 0, -1, "CATWALK\nSTAFF ONLY", "#d6b23a", "#2a2219")
		bar("WarnPost", { u0 + 4.5, top, v0 - 0.12 }, { u0 + 4.5, top + 2.2, v0 - 0.12 }, 0.2, C.steel, "Metal")
	end
	-- The collapsed stretch: broken pilings standing (the climb), the fallen track in the grass.
	for i, p in PILINGS do
		local u, v, top = p[1], p[2], p[3]
		block("Piling", u, top / 2 - 0.25, v, PILE, top + 0.5, PILE, if i % 2 == 0 then C.woodGrey else C.wood, "Wood", (hash(i, 1, 61) - 0.5) * 0.3, { solid = true })
		-- Its broken top: splinters sticking up round the edge.
		part("Splinter", "Wedge", u - 0.9, top + 0.45, v + 0.9, 0.8, 0.9, 1.1, C.woodGrey, "Wood", ry(hash(i, 2, 61) * 6), { fine = true })
		part("Splinter", "Wedge", u + 1.0, top + 0.3, v - 0.8, 0.7, 0.6, 0.9, C.woodGrey, "Wood", ry(hash(i, 3, 61) * 6), { fine = true })
		-- Iron straps round it, rust running down, and the stub of a snapped cross-brace.
		local yaw = (hash(i, 1, 61) - 0.5) * 0.3
		for _, y in { top - 1.2, top * 0.45 } do
			block("Strap", u, y, v, PILE + 0.16, 0.45, PILE + 0.16, C.rustDark, "CorrodedMetal", yaw, { fine = true })
		end
		beam("BraceStub", { u, top * 0.55, v }, { u + (if i % 2 == 0 then 3.2 else -3.2), top * 0.55 - 2.2, v + 0.6 }, 0.6, 0.9, C.woodGrey, "Wood", { fine = true })
		if i % 3 == 0 then
			vine(u + 1.6, top - 1, v, top - 2)
		end
	end
	-- The fallen track: a run of ties and rails lying twisted in the grass below.
	do
		for k = 0, 9 do
			local v = 22 - k * 3.6
			local u = LIFT_U + 6 + math.sin(k * 0.6) * 4 - 9
			local yaw = 0.5 + math.sin(k) * 0.2
			block("FallenTie", u, 0.5, v, 7, 0.5, 1, C.woodGrey, "Wood", yaw, { solid = true })
		end
		for _, sg in { -1, 1 } do
			for k = 0, 2 do
				local a = { LIFT_U - 3 + sg * 2.3, 0.9, 22 - k * 12 }
				local b = { LIFT_U - 5 + sg * 2.3 + math.sin(k) * 2, 0.9, 22 - (k + 1) * 12 }
				beam("FallenRail", a, b, 0.45, 0.5, C.rust, "CorrodedMetal")
			end
		end
		-- Broken posts lying about, and the rails hanging from the break above.
		for k = 0, 5 do
			local u, v = LIFT_U - 6 + hash(k, 1, 71) * 10, 18 - k * 6
			local a = hash(k, 2, 71) * 3
			bar("FallenPost", { u, 0.5, v }, { u + math.cos(a) * 9, 0.5, v + math.sin(a) * 9 }, 0.5, C.woodGrey, "Wood", { solid = true })
		end
		for _, sg in { -1, 1 } do
			-- (From the last tie standing, at the break.)
			local top = liftY(28.4)
			local a = { LIFT_U + sg * 2.3, top + 0.25, 28.4 }
			beam("HangingRail", a, { LIFT_U + sg * 2.3 + sg * 0.8, top - 6, 23 }, 0.45, 0.5, C.rust, "CorrodedMetal")
			local t2 = liftY(-14)
			beam("HangingRail", { LIFT_U + sg * 2.3, t2 + 0.25, -14 }, { LIFT_U + sg * 2.3 - sg * 0.6, t2 - 8, -10 }, 0.45, 0.5, C.rust, "CorrodedMetal")
		end
		weeds(LIFT_U - 2, 10, 6)
		weeds(LIFT_U - 7, -2, 6)
		bush(LIFT_U - 10, 6, 2.2, 0)
	end
end
-- Where the climb starts (the station's deck by the catwalk) and its checkpoint (on the catwalk
-- just past the collapse), feet heights, looking up the lift (-v).
ThemePark.COASTER_START = at(LIFT_U + 9, 3.5, 50)
ThemePark.COASTER_CHECK = at(WALK_U, liftY(-17) - WALK_DROP, -17)
ThemePark.COASTER_START.yaw, ThemePark.COASTER_CHECK.yaw = 0, 0

-- ---------------------------------------------------------------------------------------------
-- The carousel in the plaza: its canopy's top holds the third Golden Ticket. Climb the crates by
-- the band organ's wagon, its roof, then jump onto the canopy's edge and walk up its slope. Once
-- the power's back it turns again (client/ThemePark spins everything tagged "spin").

local CAR_R = 15 -- the platform's radius
local EAVE_R, EAVE_Y = 17, 13.5 -- the canopy's edge
local CAP_R, CAP_Y = 3.4, 18 -- where its slope meets the cap on top (the cap's top is CAP_Y + 1)
ThemePark.CAROUSEL = { u = CAROUSEL.u, v = CAROUSEL.v, r = CAR_R, eave = EAVE_R, eaveY = EAVE_Y, capR = CAP_R, capY = CAP_Y + 1 }
-- The organ wagon (its middle) and the crates up to it, on the carousel's south-west.
local WAGON_A = math.rad(140) -- the way from the carousel's middle (from +u toward +v)
local WAGON_R = 22.5
local WAGON_TOP = 10

local function horse(u: number, v: number, a: number, y: number, fallen: boolean, colour: string, idx: number)
	-- A carousel horse: its body along the way round (tangent), on a brass pole.
	local tu, tv = -math.sin(a), math.cos(a) -- the way it faces
	local yaw = math.atan2(tu, tv) -- (Z along its facing)
	local r = ry(yaw)
	if fallen then
		r = mul(r, rz(math.pi / 2 * 0.95))
		y = 1.4 + 0.88
	end
	local function off(dx: number, dy: number, dz: number): (number, number, number)
		-- (Local to the horse: x across, y up, z forward.)
		local R = r
		return u + R[1] * dx + R[2] * dy + R[3] * dz, y + R[4] * dx + R[5] * dy + R[6] * dz, v + R[7] * dx + R[8] * dy + R[9] * dz
	end
	local function piece(n: string, s: string, dx: number, dy: number, dz: number, w: number, h: number, d: number, c: string, extra: { [string]: any }?, tilt: number?)
		local x, yy, z = off(dx, dy, dz)
		local rr = if tilt then mul(r, rx(tilt)) else r
		local e: { [string]: any } = { tag = "spin" }
		if extra then
			for k, val in extra do
				e[k] = val
			end
		end
		part(n, s, x, yy, z, w, h, d, c, "SmoothPlastic", rr, e)
	end
	piece("HorseBody", "Ball", 0, 0, 0, 1.6, 1.9, 4.2, colour, { solid = true })
	piece("HorseNeck", "Block", 0, 1.3, 1.7, 1.1, 2.2, 1.1, colour, nil, -0.5)
	piece("HorseHead", "Block", 0, 2.4, 2.6, 1, 1, 2, colour, nil, 0.3)
	piece("HorseMane", "Block", 0, 2, 1.2, 0.5, 1.8, 1.2, "#3a2a22", { fine = true }, -0.5)
	piece("HorseSaddle", "Block", 0, 0.9, -0.2, 1.8, 0.4, 1.6, ({ C.red, C.blue, C.purple, C.teal })[idx % 4 + 1])
	piece("HorseTail", "Block", 0, 0.4, -2.4, 0.4, 1.6, 0.5, "#3a2a22", { fine = true }, 0.6)
	for _, lx in { -0.45, 0.45 } do
		piece("HorseLeg", "Block", lx, -1.4, 1.3, 0.35, 1.8, 0.35, colour, { fine = true }, -0.7)
		piece("HorseLeg", "Block", lx, -1.4, -1.3, 0.35, 1.8, 0.35, colour, { fine = true }, 0.5)
	end
	if not fallen then
		bar("HorsePole", { u, 1.4, v }, { u, EAVE_Y, v }, 0.18, "#c9a44a", "Metal", { tag = "spin" })
		-- Its seat (unseen): on the saddle behind the pole, facing where the horse looks (a seat's
		-- rider faces its -Z, so turned half round from the horse's own Z).
		local sx, sy, sz = off(0, 1.15, -0.85)
		part("HorseSeat", "Block", sx, sy, sz, 1.2, 0.1, 1.2, colour, "SmoothPlastic", mul(r, ry(math.pi)), { tag = "spin", seat = "horse", t = 1 })
	else
		-- Its pole snapped: a stub on the platform, the rest above.
		local pu, pv = u + math.cos(a) * 1.5, v + math.sin(a) * 1.5
		bar("HorsePole", { pu, 1.4, pv }, { pu, 3.2, pv }, 0.18, "#c9a44a", "Metal", { tag = "spin" })
		bar("HorsePole", { pu, 9.5, pv }, { pu, EAVE_Y, pv }, 0.18, "#c9a44a", "Metal", { tag = "spin" })
	end
end

local function carousel()
	local u0, v0 = CAROUSEL.u, CAROUSEL.v
	-- The step ring (still) and the platform (turns).
	disc("CarouselStep", u0, 0.35, v0, CAR_R + 1.2, 0.7, C.woodGrey, "WoodPlanks", { solid = true })
	disc("CarouselDeck", u0, 0.95, v0, CAR_R, 0.9, C.wood, "WoodPlanks", { solid = true, tag = "spin" })
	-- The centre column: mirrored panels and painted boards.
	disc("CarouselCore", u0, (1.4 + EAVE_Y) / 2, v0, 3.2, EAVE_Y - 1.4, C.cream, "WoodPlanks", { solid = true, tag = "spin" })
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		local pu, pv = u0 + math.cos(a) * 3.25, v0 + math.sin(a) * 3.25
		part("CoreMirror", "Block", pu, 7.5, pv, 2.2, 6, 0.2, if k % 2 == 0 then "#b8c4c8" else C.purple, if k % 2 == 0 then "Glass" else "WoodPlanks", ry(facing(math.cos(a), math.sin(a))), { tag = "spin", refl = if k % 2 == 0 then 0.35 else nil })
	end
	-- The horses: an outer ring of eight, an inner ring of six; three fallen.
	local colours = { "#e6ddc8", "#c9b79a", "#8a6a4f", "#e6ddc8", "#d8c6a8", "#6f5a46" }
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2 + 0.2
		local fallen = k == 2 or k == 5
		horse(u0 + math.cos(a) * 11.5, v0 + math.sin(a) * 11.5, a, 5.2 + math.sin(k * 1.3) * 0.8, fallen, colours[k % #colours + 1], k)
	end
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2 + 0.6
		horse(u0 + math.cos(a) * 7.2, v0 + math.sin(a) * 7.2, a, 5.6 + math.cos(k * 1.7) * 0.8, k == 3, colours[(k + 3) % #colours + 1], k + 8)
	end
	-- The canopy: sixteen striped slopes up to a cap, a painted rounding board and scallops
	-- round its edge, bulbs under it (dead until the power's back).
	local n = 16
	local rise = CAP_Y - EAVE_Y
	for k = 0, n - 1 do
		local a = (k + 0.5) / n * math.pi * 2
		local mid = (EAVE_R + CAP_R) / 2
		local pu, pv = u0 + math.cos(a) * mid, v0 + math.sin(a) * mid
		local yaw = math.atan2(-math.cos(a), -math.sin(a)) -- (its tall +Z side toward the middle)
		local w = 2 * math.pi * EAVE_R / n + 0.5
		part("Canopy", "Wedge", pu, EAVE_Y + rise / 2, pv, w, rise, EAVE_R - CAP_R, if k % 2 == 0 then C.red else C.cream, "Fabric", ry(yaw), { solid = true, tag = "spin" })
		-- The rounding board below the edge, a painted panel each.
		local bu, bv = u0 + math.cos(a) * (EAVE_R - 0.2), v0 + math.sin(a) * (EAVE_R - 0.2)
		part("RoundingBoard", "Block", bu, EAVE_Y - 0.8, bv, w - 0.3, 1.6, 0.3, if k % 2 == 0 then C.teal else C.purple, "WoodPlanks", ry(facing(math.cos(a), math.sin(a))), { tag = "spin" })
		-- A scalloped valance under the board: half-discs whose top halves sit inside it.
		for j = -1, 1 do
			local t = j * (w - 0.3) / 3
			part("Scallop", "Cylinder", bu - math.sin(a) * t, EAVE_Y - 1.6, bv + math.cos(a) * t, 0.2, 1.8, 1.8, if (k * 3 + j) % 2 == 0 then C.yellow else C.cream, "SmoothPlastic", ry(-a), { tag = "spin", fine = j ~= 0 })
		end
		bulb(u0 + math.cos(a) * (EAVE_R - 0.6), EAVE_Y - 1.2 + 0.4, v0 + math.sin(a) * (EAVE_R - 0.6), 0.45)
		-- One torn panel hanging down.
		if k == 11 then
			part("Torn", "Block", u0 + math.cos(a) * EAVE_R, EAVE_Y - 2.6, v0 + math.sin(a) * EAVE_R, 3, 3.4, 0.1, C.cream, "Fabric", mul(ry(facing(math.cos(a), math.sin(a))), rz(0.3)), { tag = "spin" })
		end
	end
	disc("CanopyCap", u0, CAP_Y + 0.5, v0, CAP_R + 0.3, 1, C.yellow, "Metal", { solid = true, tag = "spin" })
	-- The flag pole on top (off the middle, where the ticket lies), its flag in tatters.
	bar("FlagPole", { u0 + 2.2, CAP_Y + 1, v0 }, { u0 + 2.2, CAP_Y + 6, v0 }, 0.15, C.yellow, "Metal", { tag = "spin" })
	part("Flag", "Wedge", u0 + 2.2, CAP_Y + 5.2, v0 + 1.1, 0.1, 1.4, 2, C.red, "Fabric", nil, { tag = "spin" })
	vine(u0 + math.cos(2.4) * (EAVE_R + 0.2), EAVE_Y - 0.5, v0 + math.sin(2.4) * (EAVE_R + 0.2), 6)
	vine(u0 + math.cos(5.1) * (EAVE_R + 0.2), EAVE_Y - 0.5, v0 + math.sin(5.1) * (EAVE_R + 0.2), 8)
	weeds(u0 + 16, v0 + 6, 4, 0.7)
	weeds(u0 - 12, v0 - 11, 4, 0.7)

	-- The band organ's wagon: a circus wagon facing the carousel, its pipes and drum, wheels.
	local ca, sa = math.cos(WAGON_A), math.sin(WAGON_A)
	local wu, wv = u0 + ca * WAGON_R, v0 + sa * WAGON_R
	local yaw = facing(-ca, -sa) -- (its front, with the pipes, toward the carousel)
	local r = ry(yaw)
	local function off(dx: number, dz: number): (number, number)
		return wu + r[1] * dx + r[3] * dz, wv + r[7] * dx + r[9] * dz
	end
	-- (The wagon's box: 9 across, 5 deep, its roof's top at WAGON_TOP.)
	local bodyBottom = 2.4
	local bu, bv = off(0, 0)
	part("Wagon", "Block", bu, (bodyBottom + WAGON_TOP - 0.6) / 2, bv, 9, WAGON_TOP - 0.6 - bodyBottom, 5, "#7a2f3a", "WoodPlanks", r, { solid = true })
	part("WagonRoof", "Block", bu, WAGON_TOP - 0.3, bv, 10, 0.6, 6, C.yellow, "WoodPlanks", r, { solid = true })
	for _, dx in { -3.4, 3.4 } do
		for _, dz in { -1.6, 1.6 } do
			local x, z = off(dx, dz * 1.72)
			-- (Wheels along its sides: axis across the wagon's depth.)
			part("WagonWheel", "Cylinder", x, 1.3, z + 0, 0.5, 2.6, 2.6, C.red, "Wood", mul(r, ry(math.pi / 2)), { fine = false })
		end
	end
	-- Its front: gold pipes, a drum, a little conductor figure, carved scrolls.
	local fx, fz = off(0, -2.55)
	part("OrganFront", "Block", fx, 6.3, fz, 7.4, 5.2, 0.2, "#3a2a2a", "Wood", r)
	for k = 0, 8 do
		local dx = -3.2 + k * 0.8
		local h = 2.2 + math.sin(k / 8 * math.pi) * 2
		local x, z = off(dx, -2.75)
		bar("OrganPipe", { x, 4.2, z }, { x, 4.2 + h, z }, 0.28, "#d2b25a", "Metal", { fine = k % 2 == 1 })
	end
	local dx2, dz2 = off(0, -2.8)
	part("OrganDrum", "Cylinder", dx2, 5, dz2, 0.6, 1.8, 1.8, C.red, "SmoothPlastic", mul(r, ry(math.pi / 2)))
	sign("OrganSign", fx, 9.1, fz, 6.4, 1, -ca, -sa, "BAND ORGAN", "#3a2a2a", C.gold)
	-- The crates up to its roof, on its far side from the carousel (outside the plaza's path).
	-- (Each: dx along the wagon, its top, the crates stacked under it; all 3 studs across, their
	-- near sides 0.5 behind the wagon's back.)
	ThemePark.CRATES = {}
	for i, c in { { -9.6, 3, 1 }, { -6, 6.2, 2 }, { -2.4, 9, 2 } } do
		local cx, cz = off(c[1], 2.5 + 0.5 + 1.5)
		local top, stack = c[2], c[3]
		local each = top / stack
		for k = 0, stack - 1 do
			local R = mul(r, ry((i + k) * 0.04))
			local cy = each * k + each / 2
			part("Crate", "Block", cx, cy, cz, 3, each - 0.04, 3, if k % 2 == 0 then "#8a6f4a" else "#7a6040", "WoodPlanks", R, { solid = true })
			-- (Its corner posts and braces, shared/PropDetail.)
			for _, t in PropDetail.crate(3, each - 0.04, 3) do
				local ax, ay, az = R[1] * t.x + R[2] * t.y + R[3] * t.z, R[4] * t.x + R[5] * t.y + R[6] * t.z, R[7] * t.x + R[8] * t.y + R[9] * t.z
				part(t.n, "Block", cx + ax, cy + ay, cz + az, t.w, t.h, t.d, PropDetail.POST, "Wood", if t.rz ~= 0 then mul(R, rz(t.rz)) else R)
			end
		end
		table.insert(ThemePark.CRATES, { u = cx, v = cz, top = top })
	end
	local nu, nv = off(4.5, 2.51)
	note(nu, 6, nv, ca, sa, "The organ\nstill plays\nat night.\nNobody\nwinds it.", 2.2, 2.8)
end

-- ---------------------------------------------------------------------------------------------
-- Laughing Jack's Funhouse, on the plaza's east: a two-storey striped hall behind a giant clown
-- face (its mouth is the door). Inside: the Hall of Faces, the spinning barrel, the mirror maze
-- (the second Golden Ticket lies in its far corner), stairs up to Jack's stage in the dark, and a
-- slide out of the north wall. Dim and lit by its own coloured lamps (client/ThemePark's indoor
-- light while you're in it).

local FH = FUNHOUSE
local FLOOR_Y = 0.5 -- the ground floor's top
local UP_Y = 14.5 -- the upper floor's top
local ROOF_Y = 28 -- the roof's underside
local MAZE = { u0 = 89, v0 = -39, cell = 3.6, n = 10 } -- the mirror maze's grid (u0, v0: its corner)
ThemePark.MAZE = MAZE
local LOBBY = { u0 = 71, u1 = 89, v0 = -16, v1 = 23 }
local STAIRS = { u0 = 116.5, u1 = 124.5, v0 = 2, v1 = 22 } -- rising toward +v
local SLIDE = { u = 78.5, top = UP_Y, v0 = FH.v0, v1 = FH.v0 - 21, foot = 1 }
ThemePark.SLIDE = SLIDE
ThemePark.STAIRS = STAIRS
local BARREL = { u0 = 89, u1 = 107, v = 10, r = 5.5 }
ThemePark.BARREL = BARREL

-- An axis-aligned wall from (u0, v0) to (u1, v1) (one of them the same), y0 to y1, `thick`
-- across, with doorways: holes { from, to, top } along it (in u or v), each open from y0 up.
local function wall(n: string, u0: number, v0: number, u1: number, v1: number, y0: number, y1: number, thick: number, c: string, m: string, holes: { { number } }?, extra: { [string]: any }?)
	local alongU = math.abs(v1 - v0) < 1e-6
	local a0, a1 = if alongU then math.min(u0, u1) else math.min(v0, v1), if alongU then math.max(u0, u1) else math.max(v0, v1)
	local list = holes or {}
	table.sort(list, function(x, y)
		return x[1] < y[1]
	end)
	local e: { [string]: any } = { solid = true }
	if extra then
		for k, val in extra do
			e[k] = val
		end
	end
	local function seg(b0: number, b1: number, sy0: number, sy1: number)
		if b1 - b0 < 0.05 or sy1 - sy0 < 0.05 then
			return
		end
		local mid, len = (b0 + b1) / 2, b1 - b0
		if alongU then
			block(n, mid, (sy0 + sy1) / 2, v0, len, sy1 - sy0, thick, c, m, 0, e)
		else
			block(n, u0, (sy0 + sy1) / 2, mid, thick, sy1 - sy0, len, c, m, 0, e)
		end
	end
	local at0 = a0
	for _, h in list do
		seg(at0, h[1], y0, y1)
		seg(h[1], h[2], h[3], y1)
		at0 = h[2]
	end
	seg(at0, a1, y0, y1)
end
ThemePark.wall = wall

-- The maze: a perfect maze over the grid (seeded, the same for everyone), from the lobby's door
-- (cell 1, 8: west side) to the way out into the barrel room (cell 10, 10: its +v side).
-- open[i][j] = { e = true (to i+1), s = true (to j+1) } (i along u, j along v, 1-based).
local MAZE_IN = { 1, 8 }
local MAZE_OUT = { 10, 10 }
local mazeOpen: { { { [string]: boolean } } } = {}
local MAZE_TICKET = { 1, 1 }
do
	local n = MAZE.n
	for i = 1, n do
		mazeOpen[i] = {}
		for j = 1, n do
			mazeOpen[i][j] = {}
		end
	end
	local seen: { [number]: boolean } = {}
	local seed = 7
	local function rnd(): number
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	local stack = { { MAZE_IN[1], MAZE_IN[2] } }
	seen[MAZE_IN[1] * 100 + MAZE_IN[2]] = true
	while #stack > 0 do
		local c = stack[#stack]
		local i, j = c[1], c[2]
		local opts = {}
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local ni, nj = i + d[1], j + d[2]
			if ni >= 1 and ni <= n and nj >= 1 and nj <= n and not seen[ni * 100 + nj] then
				table.insert(opts, { ni, nj })
			end
		end
		if #opts == 0 then
			table.remove(stack)
		else
			local pick = opts[math.floor(rnd() * #opts) + 1]
			local ni, nj = pick[1], pick[2]
			if ni > i then
				mazeOpen[i][j].e = true
			elseif ni < i then
				mazeOpen[ni][nj].e = true
			elseif nj > j then
				mazeOpen[i][j].s = true
			else
				mazeOpen[ni][nj].s = true
			end
			seen[ni * 100 + nj] = true
			table.insert(stack, { ni, nj })
		end
	end
	-- The ticket: in the dead end farthest from the way in (not the way out).
	local dist: { [number]: number } = { [MAZE_IN[1] * 100 + MAZE_IN[2]] = 0 }
	local queue = { { MAZE_IN[1], MAZE_IN[2] } }
	local best, bestD = MAZE_IN, -1
	local head = 1
	while head <= #queue do
		local c = queue[head]
		head += 1
		local i, j = c[1], c[2]
		local d0 = dist[i * 100 + j]
		local links = 0
		local function go(ni: number, nj: number, open: boolean?)
			if open then
				links += 1
				if dist[ni * 100 + nj] == nil then
					dist[ni * 100 + nj] = d0 + 1
					table.insert(queue, { ni, nj })
				end
			end
		end
		go(i + 1, j, mazeOpen[i][j].e)
		go(i - 1, j, i > 1 and mazeOpen[i - 1][j].e)
		go(i, j + 1, mazeOpen[i][j].s)
		go(i, j - 1, j > 1 and mazeOpen[i][j - 1].s)
		if links == 1 and d0 > bestD and not (i == MAZE_OUT[1] and j == MAZE_OUT[2]) then
			best, bestD = { i, j }, d0
		end
	end
	MAZE_TICKET = best
end
-- The turning mirrors: every MAZE_TURN seconds (the same moment for everyone: server time) some
-- mirrors swing a quarter turn on their post, from one side of a cell to the next, and the way
-- through changes. Each rotor: its post (pi, pj: grid corners, 1..n-1), the side it closes in
-- phase 0 (a: { "e" | "s", i, j }, as in mazeOpen: "e" between (i, j) and (i + 1, j), "s" between
-- (i, j) and (i, j + 1)) and the side it closes in phase 1 (b), and the cell it swings through.
-- Chosen so that in both phases every cell can be reached (tests/themepark), mostly on the way
-- to the ticket so the way you learnt shuts behind you.
ThemePark.MAZE_TURN = 30
ThemePark.MAZE_SWING = 1.6 -- seconds a swing takes
local MAZE_ROTORS: { { pi: number, pj: number, a: { any }, b: { any }, cell: { number } } } = {}
do
	local n = MAZE.n
	local function isOpen(o: { { { [string]: boolean } } }, e: { any }): boolean
		return o[e[2]][e[3]][e[1]] == true
	end
	local function setOpen(o: { { { [string]: boolean } } }, e: { any }, on: boolean)
		o[e[2]][e[3]][e[1]] = if on then true else nil
	end
	local function copy(): { { { [string]: boolean } } }
		local o = {}
		for i = 1, n do
			o[i] = {}
			for j = 1, n do
				o[i][j] = { e = mazeOpen[i][j].e, s = mazeOpen[i][j].s }
			end
		end
		return o
	end
	local function reach(o: { { { [string]: boolean } } }): number
		local seen = { [MAZE_IN[1] * 100 + MAZE_IN[2]] = true }
		local q, head, count = { { MAZE_IN[1], MAZE_IN[2] } }, 1, 1
		while head <= #q do
			local i, j = q[head][1], q[head][2]
			head += 1
			local function go(ni: number, nj: number, open: boolean?)
				if open and not seen[ni * 100 + nj] then
					seen[ni * 100 + nj] = true
					count += 1
					table.insert(q, { ni, nj })
				end
			end
			go(i + 1, j, o[i][j].e)
			go(i - 1, j, i > 1 and o[i - 1][j].e)
			go(i, j + 1, o[i][j].s)
			go(i, j - 1, j > 1 and o[i][j - 1].s)
		end
		return count
	end
	-- The way from the door to the ticket (cells), to favour rotors that cut it.
	local onPath: { [number]: boolean } = {}
	do
		local from: { [number]: number } = { [MAZE_IN[1] * 100 + MAZE_IN[2]] = -1 }
		local q, head = { { MAZE_IN[1], MAZE_IN[2] } }, 1
		while head <= #q do
			local i, j = q[head][1], q[head][2]
			head += 1
			local function go(ni: number, nj: number, open: boolean?)
				if open and from[ni * 100 + nj] == nil then
					from[ni * 100 + nj] = i * 100 + j
					table.insert(q, { ni, nj })
				end
			end
			go(i + 1, j, mazeOpen[i][j].e)
			go(i - 1, j, i > 1 and mazeOpen[i - 1][j].e)
			go(i, j + 1, mazeOpen[i][j].s)
			go(i, j - 1, j > 1 and mazeOpen[i][j - 1].s)
		end
		local k = MAZE_TICKET[1] * 100 + MAZE_TICKET[2]
		while k and k > 0 do
			onPath[k] = true
			k = from[k]
		end
	end
	local function cutsPath(e: { any }): boolean
		local i, j = e[2], e[3]
		local ni, nj = if e[1] == "e" then i + 1 else i, if e[1] == "s" then j + 1 else j
		return onPath[i * 100 + j] == true and onPath[ni * 100 + nj] == true
	end
	-- Candidates: each inner post's four quarters (an "e" side and an "s" side meeting there).
	local cands = {}
	for pi = 1, n - 1 do
		for pj = 1, n - 1 do
			for _, q in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
				local ei, ej = pi, pj + q[2] -- the "e" side above or below the post
				local si, sj = pi + q[1], pj -- the "s" side left or right of it
				local cell = { pi + q[1], pj + q[2] }
				local e, sd = { "e", ei, ej }, { "s", si, sj }
				for _, order in { { e, sd }, { sd, e } } do
					local a, b = order[1], order[2]
					-- (Phase 0 is the maze as made: a shut, b open.)
					if not isOpen(mazeOpen, a) and isOpen(mazeOpen, b) then
						table.insert(cands, { pi = pi, pj = pj, a = a, b = b, cell = cell, cut = cutsPath(b) })
					end
				end
			end
		end
	end
	local seed = 31
	local function rnd(): number
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	for k = #cands, 2, -1 do
		local m = math.floor(rnd() * k) + 1
		cands[k], cands[m] = cands[m], cands[k]
	end
	table.sort(cands, function(x, y)
		return x.cut and not y.cut
	end)
	local phase1 = copy()
	local usedPost, usedCell, usedSide = {}, {}, {}
	local function sideKey(e: { any }): string
		return `{e[1]}{e[2]},{e[3]}`
	end
	for _, c in cands do
		if #MAZE_ROTORS >= 10 then
			break
		end
		local pk, ck = c.pi * 100 + c.pj, c.cell[1] * 100 + c.cell[2]
		-- (Rotors keep apart: no two on a post, swinging through one cell, or by its posts' neighbours.)
		local near = false
		for _, r in MAZE_ROTORS do
			if math.abs(r.pi - c.pi) + math.abs(r.pj - c.pj) <= 1 then
				near = true
			end
		end
		-- (Never through the ticket's cell (its stand), or the door cells.)
		local special = false
		for _, sc in { MAZE_TICKET, MAZE_IN, MAZE_OUT } do
			if sc[1] == c.cell[1] and sc[2] == c.cell[2] then
				special = true
			end
		end
		if special or near or usedPost[pk] or usedCell[ck] or usedSide[sideKey(c.a)] or usedSide[sideKey(c.b)] then
			continue
		end
		setOpen(phase1, c.a, true)
		setOpen(phase1, c.b, false)
		if reach(phase1) == n * n then
			table.insert(MAZE_ROTORS, { pi = c.pi, pj = c.pj, a = c.a, b = c.b, cell = c.cell })
			usedPost[pk], usedCell[ck] = true, true
			usedSide[sideKey(c.a)], usedSide[sideKey(c.b)] = true, true
		else
			setOpen(phase1, c.a, false)
			setOpen(phase1, c.b, true)
		end
	end
end
ThemePark.MAZE_ROTORS = MAZE_ROTORS
-- Which way the mirrors stand at server time t: 0 (as made) or 1 (every rotor turned).
function ThemePark.mazePhase(t: number): number
	return math.floor(t / ThemePark.MAZE_TURN) % 2
end
-- The maze's open sides in a phase (phase 0: mazeOpen itself).
function ThemePark.mazeOpenAt(phase: number): { { { [string]: boolean } } }
	if phase % 2 == 0 then
		return mazeOpen
	end
	local o = {}
	for i = 1, MAZE.n do
		o[i] = {}
		for j = 1, MAZE.n do
			o[i][j] = { e = mazeOpen[i][j].e, s = mazeOpen[i][j].s }
		end
	end
	for _, r in MAZE_ROTORS do
		o[r.a[2]][r.a[3]][r.a[1]] = true
		o[r.b[2]][r.b[3]][r.b[1]] = nil
	end
	return o
end
-- A rotor's post (world x, z) and the quarter turn (about +y, radians) that swings its mirror
-- from side a to side b.
function ThemePark.rotorSwing(k: number): (number, number, number)
	local r = MAZE_ROTORS[k]
	local px, _, pz = W(MAZE.u0 + r.pi * MAZE.cell, 0, MAZE.v0 + r.pj * MAZE.cell)
	-- (Each side runs from the post toward its far end.)
	local function dir(e: { any }): (number, number)
		if e[1] == "e" then
			return 0, if e[3] > r.pj then 1 else -1
		end
		return if e[2] > r.pi then 1 else -1, 0
	end
	local ax, az = dir(r.a)
	local bx, bz = dir(r.b)
	-- (CFrame.Angles(0, phi, 0) takes (x, z) to (x cos + z sin, -x sin + z cos).)
	local phi = if bx == az and bz == -ax then math.pi / 2 else -math.pi / 2
	return px, pz, phi
end
ThemePark.mazeOpen = mazeOpen
ThemePark.MAZE_IN, ThemePark.MAZE_OUT, ThemePark.MAZE_TICKET = MAZE_IN, MAZE_OUT, MAZE_TICKET
local function cellMid(i: number, j: number): (number, number)
	return MAZE.u0 + (i - 0.5) * MAZE.cell, MAZE.v0 + (j - 0.5) * MAZE.cell
end
ThemePark.cellMid = cellMid

local function clownFace()
	-- On the facade (u = FH.u0, facing -u), over the door.
	local fu = FH.u0 - 0.6
	local function faceDisc(n: string, y: number, v: number, rad: number, thick: number, c: string, m: string, dx: number?)
		part(n, "Cylinder", fu - (dx or 0), y, v, thick, rad * 2, rad * 2, c, m)
	end
	faceDisc("Face", 18.5, 0, 9.5, 1, "#e9e1d2", "SmoothPlastic")
	-- Eyes (whites, pupils looking down at you), brows, nose, cheeks.
	for _, s in { -1, 1 } do
		ball("Eye", fu - 0.6, 21.2, s * 3.6, 1.2, 3.4, 2.6, C.white, "SmoothPlastic")
		ball("Pupil", fu - 1.15, 20.4, s * 3.4, 0.4, 1.4, 1.2, C.black, "SmoothPlastic")
		part("Brow", "Block", fu - 0.7, 24.2, s * 3.7, 0.4, 0.7, 3.6, C.black, "SmoothPlastic", rx(s * 0.32))
		ball("Cheek", fu - 0.65, 16.6, s * 5.6, 0.6, 2.4, 2.4, C.pink, "SmoothPlastic", nil, { fine = true })
		-- His hair: tufts of orange on each side.
		for k = 0, 3 do
			ball("Hair", fu - 0.2, 21 + k * 1.6 - (if k == 3 then 3 else 0), s * (9.4 + (k % 2) * 0.8), 2.6, 3.2, 3.4, "#c75a2a", "Fabric", nil, { fine = k == 3 })
		end
	end
	ball("Nose", fu - 1.6, 18.2, 0, 3, 3, 3, "#b5302a", "SmoothPlastic")
	-- The smile: lips curving round the top of the door, a crack across one side.
	for k = -4, 4 do
		-- (Inside the face's edge: the end lips overhung onto the wall; Studio walk 2026-12-21.)
		local v = k * 1.55
		local y = 10.9 + (k * k) * 0.12
		part("Lip", "Block", fu - 0.75, y, v, 0.5, 1.2, 1.7, "#a8302a", "SmoothPlastic", rx(k * 0.1))
	end
	-- (No painted crack across his cheek: it read as a stray black line; Studio walk 2026-12-21.)
	-- His hat over the roofline: a purple cone (stacked rings) with a pom-pom.
	for k = 0, 4 do
		local rad = 6 - k * 1.15
		part("Hat", "Cylinder", fu + 3, ROOF_Y + 1 + k * 1.6, 0, 1.6, rad * 2, rad * 2, if k == 1 then C.yellow else C.purple, "Fabric", rz(math.pi / 2))
	end
	ball("PomPom", fu + 3, ROOF_Y + 9.2, 0, 2, 2, 2, C.yellow, "Fabric")
end

local function funhouse()
	local u0, u1, v0, v1 = FH.u0, FH.u1, FH.v0, FH.v1
	local T = 1
	-- The floors: the ground slab, the upper floor (open over the stairs), the roof.
	-- (A hair inside the outer walls, so its edges don't flicker on their faces.)
	block("FunFloor", (u0 + u1) / 2, FLOOR_Y - 1, (v0 + v1) / 2, u1 - u0 - 0.1, 2, v1 - v0 - 0.1, "#4a3a4a", "WoodPlanks", 0, { solid = true })
	local up = UP_Y - 0.5
	-- (The upper floor in pieces round the stairwell.)
	block("UpperFloor", (u0 + T + STAIRS.u0) / 2, up, (v0 + v1) / 2, STAIRS.u0 - u0 - T, 1, v1 - v0 - 2 * T, "#3a2f3d", "WoodPlanks", 0, { solid = true })
	block("UpperFloor", (STAIRS.u0 + u1 - T) / 2, up, (v0 + T + STAIRS.v0) / 2, u1 - T - STAIRS.u0, 1, STAIRS.v0 - v0 - T, "#3a2f3d", "WoodPlanks", 0, { solid = true })
	block("UpperFloor", (STAIRS.u1 + u1 - T) / 2, up, (STAIRS.v0 + v1 - T) / 2, u1 - T - STAIRS.u1, 1, v1 - T - STAIRS.v0, "#3a2f3d", "WoodPlanks", 0, { solid = true })
	block("UpperFloor", (STAIRS.u0 + STAIRS.u1) / 2, up, (STAIRS.v1 + v1 - T) / 2, STAIRS.u1 - STAIRS.u0, 1, v1 - T - STAIRS.v1, "#3a2f3d", "WoodPlanks", 0, { solid = true })
	block("FunRoof", (u0 + u1) / 2, ROOF_Y + 0.3, (v0 + v1) / 2, u1 - u0 + 1, 0.6, v1 - v0 + 1, "#3a2f3d", "Slate", 0, { solid = true })
	-- The outside walls: striped purple and yellow, the facade's door under the clown's smile,
	-- the slide's hole in the north wall up top.
	local stripes = { C.purple, C.yellow }
	local function striped(a0: number, a1: number, fixed: number, alongU: boolean, holes: { { number } })
		local k = 0
		local a = a0
		while a < a1 - 0.01 do
			local b = math.min(a + 4, a1)
			local hs = {}
			for _, h in holes do
				if h[2] > a and h[1] < b then
					table.insert(hs, { math.max(h[1], a), math.min(h[2], b), h[3], h[4] or FLOOR_Y })
				end
			end
			local c = stripes[k % 2 + 1]
			if alongU then
				-- (Holes here may start above the floor: the slide's.)
				local list = {}
				for _, h in hs do
					table.insert(list, { h[1], h[2], h[3] })
				end
				if #hs > 0 and hs[1][4] > FLOOR_Y then
					-- A window-like hole from y h[4] to h[3]: wall below it, the rest as usual.
					local h = hs[1]
					wall("FunWall", a, fixed, b, fixed, FLOOR_Y - 1, h[4], T, c, "WoodPlanks")
					wall("FunWall", a, fixed, b, fixed, h[4], ROOF_Y, T, c, "WoodPlanks", { { h[1], h[2], h[3] } })
				else
					wall("FunWall", a, fixed, b, fixed, FLOOR_Y - 1, ROOF_Y, T, c, "WoodPlanks", list)
				end
			else
				local list = {}
				for _, h in hs do
					table.insert(list, { h[1], h[2], h[3] })
				end
				wall("FunWall", fixed, a, fixed, b, FLOOR_Y - 1, ROOF_Y, T, c, "WoodPlanks", list)
			end
			a = b
			k += 1
		end
	end
	-- West (the facade): the mouth door, v -4..4, 9 high.
	striped(v0, v1, u0 + T / 2, false, { { -4, 4, 9.6 } })
	striped(v0, v1, u1 - T / 2, false, {})
	-- North: the slide's hole up top; south: plain.
	striped(u0 + T, u1 - T, v0 + T / 2, true, { { SLIDE.u - 2.5, SLIDE.u + 2.5, UP_Y + 7, UP_Y } })
	striped(u0 + T, u1 - T, v1 - T / 2, true, {})
	-- The parapet and the sign on the roof's front.
	block("Parapet", u0 - 0.2, ROOF_Y + 1.4, (v0 + v1) / 2, 0.8, 2.2, v1 - v0 + 1, C.purple, "WoodPlanks", 0, { solid = true })
	sign("FunSign", u0 - 0.9, ROOF_Y + 3.4, -18, 22, 4.4, -1, 0, "LAUGHING JACK'S", "#2a1a30", C.yellow, nil, -0.05)
	sign("FunSign", u0 - 0.9, ROOF_Y + 3.2, 13, 14, 4, -1, 0, "FUNHOUSE", "#2a1a30", "#ff9fd2", nil, 0.07)
	for k = 0, 15 do
		bulb(u0 - 0.8, ROOF_Y + 0.9, v0 + 2 + k * 4, 0.5)
	end
	clownFace()
	-- Inside walls (ground floor): the lobby's east wall (doors to the maze and the barrel), the
	-- maze's north wall (its way out), the Hall of Faces' wall.
	local wallC, wallM = "#5a3a5a", "WoodPlanks"
	wall("InWall", LOBBY.u1, v0 + T, LOBBY.u1, v1 - T, FLOOR_Y, UP_Y - 1, T, wallC, wallM, {
		{ MAZE.v0 + (MAZE_IN[2] - 1) * MAZE.cell + 0.3, MAZE.v0 + MAZE_IN[2] * MAZE.cell - 0.3, 9 },
		{ BARREL.v - BARREL.r + 0.5, BARREL.v + BARREL.r - 0.5, 10.5 },
	})
	local mazeTop = MAZE.v0 + MAZE.n * MAZE.cell
	wall("InWall", LOBBY.u1 + T / 2, mazeTop, u1 - T, mazeTop, FLOOR_Y, UP_Y - 1, T, wallC, wallM, {
		{ MAZE.u0 + (MAZE_OUT[1] - 1) * MAZE.cell + 0.3, MAZE.u0 + MAZE_OUT[1] * MAZE.cell - 0.3, 9 },
	})
	wall("InWall", u0 + T, LOBBY.v0, LOBBY.u1 - T / 2, LOBBY.v0, FLOOR_Y, UP_Y - 1, T, wallC, wallM, { { 76, 81, 9 } })
	-- The maze: mirror panels between cells (except where it's open), black posts at the corners,
	-- a low black ceiling over it. The turning mirrors ("rotor:k", phase 0's side) swing on their
	-- posts (client/ThemePark), each with a brass collar on its post.
	local mz = MAZE
	local rotorSide: { [string]: number } = {}
	for k, r in MAZE_ROTORS do
		rotorSide[`{r.a[1]}{r.a[2]},{r.a[3]}`] = k
	end
	local MIRROR = { solid = true, refl = 0.12, t = 0.05 }
	local function mirror(cu: number, cv: number, w: number, d: number, side: string)
		local k = rotorSide[side]
		local e: { [string]: any } = MIRROR
		if k then
			e = { solid = true, refl = 0.12, t = 0.05, tag = `rotor:{k}` }
		end
		block("Mirror", cu, FLOOR_Y + 4.75, cv, w, 9.5, d, "#d2dbe0", "Glass", 0, e)
		-- (Its frame along the top and the foot: dark wood, so the panels read as panels.)
		local fe: { [string]: any } = { fine = true, tag = if k then `rotor:{k}` else nil }
		-- (A hair wider, longer and taller than the glass all round, so no face lies on the glass's.)
		block("MirrorFrame", cu, FLOOR_Y + 9.42, cv, w + (if w > d then 0.06 else 0.1), 0.22, d + (if d > w then 0.06 else 0.1), "#2a2030", "Wood", 0, fe)
		block("MirrorFrame", cu, FLOOR_Y + 0.15, cv, w + (if w > d then 0.06 else 0.1), 0.34, d + (if d > w then 0.06 else 0.1), "#2a2030", "Wood", 0, fe)
	end
	for i = 1, mz.n do
		for j = 1, mz.n do
			local cu, cv = cellMid(i, j)
			-- East side of cell (i, j) (not the last column: the house's wall is there).
			if i < mz.n and not mazeOpen[i][j].e then
				mirror(cu + mz.cell / 2, cv, 0.4, mz.cell - 0.6, `e{i},{j}`)
			end
			if j < mz.n and not mazeOpen[i][j].s then
				mirror(cu, cv + mz.cell / 2, mz.cell - 0.6, 0.4, `s{i},{j}`)
			end
		end
	end
	local turningPost: { [number]: boolean } = {}
	for _, r in MAZE_ROTORS do
		turningPost[r.pi * 100 + r.pj] = true
	end
	for i = 1, mz.n - 1 do
		for j = 1, mz.n - 1 do
			block("MirrorPost", mz.u0 + i * mz.cell, FLOOR_Y + 4.75, mz.v0 + j * mz.cell, 0.7, 9.5, 0.7, "#1d1b1a", "Metal", 0, { solid = true })
			if turningPost[i * 100 + j] then
				for _, y in { 0.6, 9.0 } do
					disc("PostCollar", mz.u0 + i * mz.cell, FLOOR_Y + y, mz.v0 + j * mz.cell, 0.6, 0.5, "#b08a3a", "Metal")
				end
			end
		end
	end
	block("MazeCeiling", mz.u0 + mz.n * mz.cell / 2, FLOOR_Y + 10.25, mz.v0 + mz.n * mz.cell / 2, mz.n * mz.cell, 0.5, mz.n * mz.cell, "#2e2734", "WoodPlanks", 0, { solid = true })
	for _, c in { { 2, 2 }, { 8, 3 }, { 5, 5 }, { 2, 8 }, { 8, 8 }, { 5, 9 } } do
		local cu, cv = cellMid(c[1], c[2])
		ball("MazeLamp", cu, FLOOR_Y + 9.85, cv, 0.7, 0.4, 0.7, "#c8a8ff", "Neon", nil, { light = { range = 14, brightness = 0.6, colour = "#b98aff" } })
	end
	-- A cardboard Jack in one corner of the maze (to make you jump): on a dead end's far side.
	do
		local ci, cj = 6, 3
		-- (Not where a mirror turns: in a cell one swings through, or on its east side.)
		local function rotorNear(i: number, j: number): boolean
			for _, r in MAZE_ROTORS do
				if (r.cell[1] == i and r.cell[2] == j) or rotorSide[`e{i},{j}`] or (r.b[1] == "e" and r.b[2] == i and r.b[3] == j) then
					return true
				end
			end
			return false
		end
		for i = 1, mz.n do
			for j = 1, mz.n do
				local o = mazeOpen[i][j]
				-- (A dead end open only to the west, not the ticket's: he stands against its east mirror.)
				if i < mz.n and not o.e and not o.s and (j == 1 or not mazeOpen[i][j - 1].s) and i > 1 and mazeOpen[i - 1][j].e and not (i == MAZE_TICKET[1] and j == MAZE_TICKET[2]) and i >= 4 and not rotorNear(i, j) then
					ci, cj = i, j
				end
			end
		end
		local cu, cv = cellMid(ci, cj)
		block("Cutout", cu + mz.cell / 2 - 0.45, FLOOR_Y + 3.5, cv, 0.15, 7, 2.6, C.cream, "SmoothPlastic", 0, { text = "HA HA HA", textFace = "Left", tc = "#a8302a" })
		ball("CutoutNose", cu + mz.cell / 2 - 0.65, FLOOR_Y + 5.6, cv, 0.6, 0.6, 0.6, "#b5302a", "SmoothPlastic")
	end
	-- How the maze works, by its door: the mirrors turn.
	sign("MazeRule", LOBBY.u1 - T / 2 - 0.2, 7.4, MAZE.v0 + (MAZE_IN[2] - 0.5) * MAZE.cell + 4.4, 3.6, 2.6, -1, 0, "THE MIRRORS\nMOVE!\nEVERY 30 SEC", "#2a1a30", "#ff9fd2")
	-- The lobby: a crooked room (its pictures and lamp hang askew), the ticket window for the
	-- house, warped floor stripes.
	for k = 0, 8 do
		block("FloorStripe", (LOBBY.u0 + LOBBY.u1) / 2, FLOOR_Y + 0.02, LOBBY.v0 + 2 + k * 4.2, LOBBY.u1 - LOBBY.u0 - 1, 0.04, 2, if k % 2 == 0 then "#2a2a2a" else "#d9cdb2", "SmoothPlastic", 0.15 * math.sin(k))
	end
	for k, p in { { 76, 6, 0.3 }, { 82, 7.5, -0.25 }, { 79, 10.5, 0.4 } } do
		local v = LOBBY.v1 - 0.09 -- (flat on the lobby's south wall)
		part("Picture", "Block", p[1], p[2], v, 3, 2.4, 0.15, ({ C.teal, C.purple, C.red })[k], "WoodPlanks", mul(ry(facing(0, -1)), rz(p[3])))
	end
	bar("LampCord", { 80, UP_Y - 1, 4 }, { 81.2, UP_Y - 4, 4 }, 0.06, C.black, "SmoothPlastic")
	ball("LobbyLamp", 81.4, UP_Y - 4.6, 4, 1.4, 1, 1.4, "#ff9a5a", "Neon", nil, { light = { range = 22, brightness = 0.8, colour = "#ff8a4a" } })
	sign("ThisWay", LOBBY.u1 - T / 2 - 0.2, 10, MAZE.v0 + (MAZE_IN[2] - 0.5) * MAZE.cell, 5, 1.4, -1, 0, "MIRROR MAZE", "#2a1a30", "#9fe8ff")
	sign("ThisWay", LOBBY.u1 - T / 2 - 0.2, 11.6, BARREL.v, 5, 1.4, -1, 0, "THE BARREL", "#2a1a30", C.yellow)
	-- The Hall of Faces (north of the lobby): clown masks all over its walls, a broken mirror.
	for k = 0, 9 do
		local fv = v0 + T + 0.3
		local u = u0 + 3 + k * 1.7
		ball("Mask", u, 4 + (k % 3) * 2.6, fv, 1.4, 1.7, 0.5, if k % 2 == 0 then C.white else "#f0c8c8", "SmoothPlastic", nil, { fine = k % 3 == 2 })
		ball("MaskNose", u, 3.7 + (k % 3) * 2.6, fv + 0.35, 0.45, 0.45, 0.45, "#b5302a", "SmoothPlastic", nil, { fine = true })
	end
	note(u0 + T + 0.04, 6, -26, 1, 0, "Jack kept\nlaughing\nafter they\ncut the\npower.", 2.2, 2.8)
	ball("HallLamp", 80, UP_Y - 1.25, -28, 1, 0.6, 1, "#ff5a6a", "Neon", nil, { light = { range = 18, brightness = 0.7, colour = "#ff4a5a" } })
	-- The barrel: a tunnel of staves round the way through from the lobby (it turns once the
	-- power's back), its floor still.
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		local y = FLOOR_Y + BARREL.r + math.sin(a) * BARREL.r
		local v = BARREL.v + math.cos(a) * BARREL.r
		if y < FLOOR_Y + 0.6 then
			continue
		end
		part("Stave", "Block", (BARREL.u0 + BARREL.u1) / 2, y, v, BARREL.u1 - BARREL.u0, 0.5, 2.9, if k % 2 == 0 then C.red else C.yellow, "WoodPlanks", rx(-a + math.pi / 2), { tag = "barrel", solid = y > FLOOR_Y + 6.2 })
	end
	-- The stairs up: a flight along +v by the east wall, a rail.
	local nSteps = 14
	for k = 0, nSteps - 1 do
		local top = FLOOR_Y + (k + 1) * (UP_Y - FLOOR_Y) / nSteps
		local run = (STAIRS.v1 - STAIRS.v0) / nSteps
		local v = STAIRS.v0 + (k + 0.5) * run
		block("Stair", (STAIRS.u0 + STAIRS.u1) / 2, (FLOOR_Y + top) / 2, v, STAIRS.u1 - STAIRS.u0, top - FLOOR_Y, run, if k % 2 == 0 then "#5a3a5a" else "#4a2f4a", "WoodPlanks", 0, { solid = true })
	end
	bar("StairRail", { STAIRS.u0 + 0.3, FLOOR_Y + 3.2, STAIRS.v0 }, { STAIRS.u0 + 0.3, FLOOR_Y + 3.2 + (UP_Y - FLOOR_Y) * 0.8, STAIRS.v0 + (STAIRS.v1 - STAIRS.v0) * 0.8 }, 0.15, C.steel, "Metal")
	for _, t in { 0.04, 0.4, 0.76 } do
		local y = FLOOR_Y + (UP_Y - FLOOR_Y) * t
		bar("StairPost", { STAIRS.u0 + 0.3, y, STAIRS.v0 + (STAIRS.v1 - STAIRS.v0) * t }, { STAIRS.u0 + 0.3, y + 3.2, STAIRS.v0 + (STAIRS.v1 - STAIRS.v0) * t }, 0.13, C.steel, "Metal")
	end
	bar("LampCord", { 120, ROOF_Y, 4 }, { 120, ROOF_Y - 3, 4 }, 0.06, C.black, "SmoothPlastic")
	ball("StairLamp", 120, ROOF_Y - 3.2, 4, 0.9, 0.6, 0.9, "#7affc8", "Neon", nil, { light = { range = 20, brightness = 0.6, colour = "#5affb0" } })
	-- Upstairs: Jack's stage at the west end, crooked portraits, and the slide's mouth.
	block("Stage", 76, UP_Y + 0.75, -14, 8, 1.5, 18, "#4a1a2a", "WoodPlanks", 0, { solid = true })
	for _, s in { -1, 1 } do
		part("Curtain", "Block", 77.5, UP_Y + 6.5, -14 + s * 8, 1, 10, 3, "#7a1a2a", "Fabric", nil, { fine = false })
	end
	-- Laughing Jack himself: a big clown animatronic (his head turns to watch you: "jack").
	do
		local ju, jy, jv = 75.5, UP_Y + 1.5, -14
		ball("JackBody", ju, jy + 3.2, jv, 3.6, 4.4, 4.2, "#6a2f7a", "Fabric", nil, { solid = true })
		for _, s in { -1, 1 } do
			ball("JackButton", ju + 1.75, jy + 3.6 + s * 0.8, jv, 0.4, 0.7, 0.7, C.yellow, "SmoothPlastic", nil, { fine = true })
			bar("JackArm", { ju, jy + 4.6, jv + s * 2 }, { ju + 2.2, jy + 6.2, jv + s * 3.6 }, 0.45, "#6a2f7a", "Fabric")
			ball("JackGlove", ju + 2.4, jy + 6.4, jv + s * 3.8, 1.2, 1.2, 1.2, C.white, "SmoothPlastic")
			bar("JackLeg", { ju, jy, jv + s * 1 }, { ju, jy + 1.6, jv + s * 1 }, 0.5, C.yellow, "Fabric")
		end
		ball("JackHead", ju, jy + 7, jv, 2.8, 3, 2.8, C.white, "SmoothPlastic", nil, { tag = "jack" })
		ball("JackNose", ju + 1.45, jy + 6.9, jv, 0.9, 0.9, 0.9, "#b5302a", "SmoothPlastic", nil, { tag = "jack" })
		for _, s in { -1, 1 } do
			ball("JackEye", ju + 1.25, jy + 7.7, jv + s * 0.6, 0.4, 0.55, 0.45, "#ff2a2a", "Neon", nil, { tag = "jack", light = if s > 0 then { range = 10, brightness = 0.6, colour = "#ff2020" } else nil })
			ball("JackHair", ju - 0.2, jy + 7.6, jv + s * 1.6, 1.2, 1.6, 1.4, "#c75a2a", "Fabric", nil, { tag = "jack" })
		end
		part("JackSmile", "Block", ju + 1.3, jy + 6.1, jv, 0.2, 0.35, 1.6, "#a8302a", "SmoothPlastic", nil, { tag = "jack" })
		for k = 0, 2 do
			part("JackHat", "Cylinder", ju - 0.2, jy + 8.6 + k * 0.9, jv, 0.9, 2 - k * 0.55, 2 - k * 0.55, C.purple, "Fabric", rz(math.pi / 2), { tag = "jack" })
		end
		sign("JackSign", 71.2, UP_Y + 10.5, -14, 10, 1.6, 1, 0, "LAUGHING JACK", "#2a1a30", "#ff6a6a")
	end
	for k, p in { { 95, -38.91, 0.4 }, { 104, -38.91, -0.3 }, { 113, -38.91, 0.2 } } do
		part("Portrait", "Block", p[1], UP_Y + 6, p[2], 3.4, 4.2, 0.15, ({ "#3a2a40", "#402a2a", "#2a3a40" })[k], "WoodPlanks", mul(ry(facing(0, 1)), rz(p[3])), { text = ":)", textFace = "Front", tc = "#d9cdb2" })
	end
	for _, l in { { 100, -10 }, { 84, -30 } } do
		bar("LampCord", { l[1], ROOF_Y, l[2] }, { l[1], ROOF_Y - 1.2, l[2] }, 0.06, C.black, "SmoothPlastic")
	end
	ball("UpLamp", 100, ROOF_Y - 1.4, -10, 1, 0.6, 1, "#ff5aa8", "Neon", nil, { light = { range = 26, brightness = 0.6, colour = "#ff4a9a" } })
	ball("UpLamp", 84, ROOF_Y - 1.4, -30, 1, 0.6, 1, "#8a7aff", "Neon", nil, { light = { range = 22, brightness = 0.6, colour = "#7a6aff" } })
	note(SLIDE.u + 3.2, UP_Y + 4.5, FH.v0 + T + 0.04, 0, 1, "The only\nway out is\nDOWN.\nWheee!", 2.2, 2.6)
	sign("SlideSign", SLIDE.u, UP_Y + 8.4, FH.v0 + T + 0.05, 5, 1.2, 0, 1, "EXIT SLIDE", "#2a1a30", C.yellow)
	-- The slide: a chute from the hole in the north wall down to the ground outside.
	do
		local a = { SLIDE.u, SLIDE.top - 0.25, SLIDE.v0 + 0.6 }
		local b = { SLIDE.u, SLIDE.foot - 0.25, SLIDE.v1 }
		beam("Slide", a, b, 4.4, 0.5, C.yellow, "SmoothPlastic", { solid = true })
		for _, s in { -1, 1 } do
			beam("SlideSide", { a[1] + s * 2.4, a[2] + 0.7, a[3] }, { b[1] + s * 2.4, b[2] + 0.7, b[3] }, 0.4, 1.8, C.red, "SmoothPlastic", { solid = true })
		end
		block("SlideRunout", SLIDE.u, 0.35, SLIDE.v1 - 3, 4.4, 0.7, 6, C.yellow, "SmoothPlastic", 0, { solid = true })
		for k = 1, 3 do
			local v = SLIDE.v0 - k * (SLIDE.v0 - SLIDE.v1) / 4
			local y = SLIDE.top + (SLIDE.foot - SLIDE.top) * k / 4
			bar("SlideLeg", { SLIDE.u - 1.8, -0.5, v }, { SLIDE.u - 1.8, y - 0.6, v }, 0.25, C.steel, "Metal")
			bar("SlideLeg", { SLIDE.u + 1.8, -0.5, v }, { SLIDE.u + 1.8, y - 0.6, v }, 0.25, C.steel, "Metal")
		end
	end
	vine(u1 + 0.6, ROOF_Y, -30, 14)
	vine(u1 + 0.6, ROOF_Y, 10, 20)
	vine(u0 - 0.6, 26, -36, 10)
	weeds(u0 - 2, -20, 5)
	weeds(u0 - 2, 18, 5)
	bush(u0 - 4, -34, 2.4, 0)
	bush(u1 + 4, 16, 2.6, 0)
end
-- Inside the funhouse (for its light and sounds), with margin m.
function ThemePark.inFunhouse(x: number, y: number, z: number, m: number?): boolean
	local u, v = x - CX, z - CZ
	local mm = m or 0
	return u > FH.u0 + 0.5 - mm and u < FH.u1 - 0.5 + mm and v > FH.v0 + 0.5 - mm and v < FH.v1 - 0.5 + mm and y > PY - 2 and y < PY + ROOF_Y + 0.5
end

-- ---------------------------------------------------------------------------------------------
-- The Big Wheel at the park's south end: it stopped on the last day with riders at the top, and
-- it's never turned since. Its wheel stands across the park's v (you see it face on from the
-- gate), its rims in two planes (v = WHEEL.v -+ 3), gondolas hanging between them.
--
-- The climb (on its north side, the side you come from): the service cage's gate (locked until
-- the power's back), ladder 1 up to the first platform (checkpoint), a girder west with a gap to
-- jump, the second platform, ladder 2 up to the hub deck (checkpoint), ladder 3 to the top, and
-- a gangway (a plank missing) right into the top gondola, where the chest is.

local W_FRONT, W_BACK = WHEEL.v - 3, WHEEL.v + 3 -- the rims' planes
local W_INNER = WHEEL.r - 4 -- the inner ring
local GONDOLAS = 16
local HANG = 11 -- a cabin's floor lies this far under its pivot
local CAB_W, CAB_D, CAB_H = 6, 4.6, 6.2 -- a cabin: across (u), deep (v), its walls' height to the roof
ThemePark.WHEEL_HANG = HANG
-- Once the chest is taken the wheel turns again (client/ThemePark): its rings, spokes, bulbs and
-- pivots (p.turn == "wheel") turn by theta about its axle (CFrame.Angles(0, 0, theta) at
-- WHEEL_AXLE); each gondola (p.ride == k) moves with its pivot, unturned, by gondolaShift(k, theta).
ThemePark.WHEEL_SPEED = 2 * math.pi / 90 -- (a turn in a minute and a half: a slow walk at the rim)
do
	local x, y, z = W(WHEEL.u, WHEEL.hub, WHEEL.v)
	ThemePark.WHEEL_AXLE = { x = x, y = y, z = z }
end
function ThemePark.gondolaShift(k: number, theta: number): (number, number)
	local a = k / GONDOLAS * math.pi * 2
	-- (A point at angle a, turned by theta about +z, is at angle a - theta.)
	return WHEEL.r * (math.sin(a - theta) - math.sin(a)), WHEEL.r * (math.cos(a - theta) - math.cos(a))
end
-- With the power back the wheel turns again (it used to wait for the chest): the same angle for
-- everyone, from server time, so the top gondola comes past the gangway once a turn.
function ThemePark.wheelAngle(t: number): number
	return (t * ThemePark.WHEEL_SPEED) % (math.pi * 2)
end
ThemePark.DOOR_OPEN = 0.16 -- the last riders' door is open while their car is this close to the top (radians)
local function wrapAngle(a: number): number
	return (a + math.pi) % (math.pi * 2) - math.pi
end
function ThemePark.doorOpen(theta: number): boolean
	return math.abs(wrapAngle(theta)) < ThemePark.DOOR_OPEN
end
-- Platforms on the climb (u0, u1, v0, v1, top).
local P1 = { u0 = 27, u1 = 35, v0 = 100, v1 = 106, top = 30 }
local P2 = { u0 = 3, u1 = 11, v0 = 100, v1 = 106, top = 30 }
local P3 = { u0 = 0, u1 = 12, v0 = 100, v1 = 106, top = 57.5 }
local TOP_PIVOT = WHEEL.hub + WHEEL.r -- the top gondola's pivot height
local CAB_FLOOR = TOP_PIVOT - HANG -- its floor's top
-- The girder from P1 to P2 (its top level with them), broken in the middle.
local GIRDER = { v = 103, w = 1.6, pieces = { { P1.u0, 22.5 }, { 19.5, P2.u1 } } }
-- The ladders (trusses: u, v, bottom, top), each beside a platform's edge.
local LADDERS = {
	{ u = P1.u1 + 1.5, v = 103, y0 = 0, y1 = P1.top + 0.5 },
	{ u = 8, v = P2.v0 - 1, y0 = P2.top, y1 = P3.top + 0.5 },
	{ u = 1, v = P3.v0 - 1, y0 = P3.top, y1 = CAB_FLOOR + 0.5 },
}
-- The gangway from the top of ladder 3 to the top gondola's open front (along +v at u 1), a plank
-- missing in between.
local GANG = { u = 1, w = 2.2, pieces = { { P3.v0, 105 }, { 108, W_FRONT + 3 - CAB_D / 2 + 0.6 } }, SHORT = W_FRONT - 1.2 }
ThemePark.WHEEL_CLIMB = { P1 = P1, P2 = P2, P3 = P3, GIRDER = GIRDER, LADDERS = LADDERS, GANG = GANG, CAB_FLOOR = CAB_FLOOR }
ThemePark.CHEST = at(0, CAB_FLOOR, WHEEL.v + 1) -- the last riders' chest, in the top gondola (feet height)
-- Where the chest is (feet height in front of it) with the wheel turned theta.
function ThemePark.chestAt(theta: number): (number, number, number)
	local dx, dy = ThemePark.gondolaShift(0, theta)
	local c = ThemePark.CHEST
	return c.x + dx, c.y + dy, c.z
end
-- Whether feet at (x, y, z) are at the chest at server time t (or just before: the client saw the
-- wheel a moment ago).
function ThemePark.atChest(x: number, y: number, z: number, t: number): boolean
	for _, back in { 0, 0.5, 1, 1.5 } do
		local cx, cy, cz = ThemePark.chestAt(ThemePark.wheelAngle(t - back))
		if (x - cx) ^ 2 + (z - cz) ^ 2 < 36 and math.abs(y - cy) < 4 then
			return true
		end
	end
	return false
end
-- The service cage round ladder 1's foot (its gate opens with the power).
local CAGE = { u0 = P1.u1 + 0.2, u1 = P1.u1 + 6, v0 = 98.5, v1 = 107.5, h = 11 }

local function wheelPoint(a: number, rad: number, v: number): V3
	-- (a = 0 at the top, going round toward +u.)
	return { WHEEL.u + math.sin(a) * rad, WHEEL.hub + math.cos(a) * rad, v }
end

local function cabin(k: number, a: number, pu: number, py: number, top: boolean)
	local colours = { "#c98a8a", "#8ab0c9", "#c9b98a", "#9ac98a", "#b08ac9", "#c9a08a" }
	-- (The top one, the last riders' car, is painted gold.)
	local col = if top then "#d9ae3e" else colours[k % #colours + 1]
	local tilt = if top then 0.03 else (hash(k, 1, 81) - 0.5) * 0.08
	local r = rz(tilt)
	local fy = py - HANG -- the floor's top
	local cv = WHEEL.v
	local function at3(du: number, dy: number, dv: number): (number, number, number)
		return pu + r[1] * du + r[2] * dy, fy + r[4] * du + r[5] * dy, cv + dv
	end
	local function piece(n: string, du: number, dy: number, dv: number, w: number, h: number, d: number, c: string, m: string, solid: boolean?, shape: string?, extra: { [string]: any }?)
		local x, y, z = at3(du, dy, dv)
		local e: { [string]: any } = { solid = solid, far = n == "CabinRoof" }
		if extra then
			for key, val in extra do
				e[key] = val
			end
		end
		part(n, shape or "Block", x, y, z, w, h, d, c, m, r, e)
	end
	piece("CabinFloor", 0, -0.25, 0, CAB_W, 0.5, CAB_D, "#4a4440", "DiamondPlate", true)
	-- Half walls on its sides and back (the front, toward the gate, is open with a gate bar).
	for _, s in { -1, 1 } do
		piece("CabinSide", s * (CAB_W / 2 - 0.15), 1.4, 0, 0.3, 2.8, CAB_D, col, "Metal", true)
		piece("CabinPost", s * (CAB_W / 2 - 0.2), CAB_H / 2, -CAB_D / 2 + 0.2, 0.35, CAB_H, 0.35, C.steel, "Metal", true)
		piece("CabinPost", s * (CAB_W / 2 - 0.2), CAB_H / 2, CAB_D / 2 - 0.2, 0.35, CAB_H, 0.35, C.steel, "Metal", true)
		piece("CabinBench", s * (CAB_W / 2 - 0.9), 0.9, 0, 1.2, 0.3, CAB_D - 1, "#5a3a2a", "WoodPlanks", true)
	end
	-- Its seat (unseen) on the -u bench, its rider facing across the cabin (+u, where the top
	-- gondola's note is): once the wheel turns again (client/ThemePark), riders hop in from the
	-- boarding deck as it comes by.
	do
		local x, y, z = at3(-(CAB_W / 2 - 0.9), 1.1, 0)
		part("CabinSeat", "Block", x, y, z, 1.2, 0.1, 1.2, col, "SmoothPlastic", mul(r, ry(-math.pi / 2)), { seat = "wheel", t = 1 })
	end
	piece("CabinBack", 0, 1.4, CAB_D / 2 - 0.15, CAB_W, 2.8, 0.3, col, "Metal", true)
	if top then
		-- The last riders' car: shut in (glass over its half walls) behind a gold roller shutter
		-- that only rolls up at the top of the wheel, by the gangway (client/ThemePark: "vipDoor"
		-- shrinks up into its box, "vipPlate" goes with it), so the only way in is the climb and a
		-- quick jump.
		local glassH = CAB_H - 2.8
		for _, s in { -1, 1 } do
			piece("CabinGlass", s * (CAB_W / 2 - 0.15), 2.8 + glassH / 2, 0, 0.2, glassH, CAB_D - 0.75, "#a9c6cf", "Glass", true, nil, { t = 0.55, refl = 0.1 })
		end
		piece("CabinGlass", 0, 2.8 + glassH / 2, CAB_D / 2 - 0.15, CAB_W - 0.75, glassH, 0.2, "#a9c6cf", "Glass", true, nil, { t = 0.55, refl = 0.1 })
		local dv = -CAB_D / 2 + 0.45 -- (inside the gate bar)
		local sw, sh = CAB_W - 0.7, CAB_H - 0.45 -- the shutter, floor up to its box (under the roof)
		piece("VipDoor", 0, sh / 2, dv, sw, sh, 0.15, C.gold, "CorrodedMetal", true, nil, { tag = "vipDoor" })
		piece("ShutterBox", 0, sh + 0.22, dv + 0.12, sw, 0.45, 0.45, C.black, "Metal")
		-- A hatch in its roof: anyone who jumps onto the roof drops through it into the car
		-- (client/ThemePark), so a jump that lands high still gets in.
		piece("RoofHatch", 1.1, CAB_H + 1.03, -0.4, 1.6, 0.06, 1.4, "#3a3328", "DiamondPlate")
		piece("HatchHandle", 1.1, CAB_H + 1.11, -0.95, 0.8, 0.1, 0.1, C.black, "Metal", nil, nil, { fine = true })
		piece("VipPlate", 0, 3.2, dv - 0.09, 2.6, 0.9, 0.02, "#2a1a10", "SmoothPlastic", nil, nil, { tag = "vipPlate", text = "LAST RIDE", textFace = "Front", tc = C.gold })
	end
	if not top then
		piece("CabinGateBar", 0, 2.2, -CAB_D / 2 + 0.15, CAB_W - 0.8, 0.2, 0.2, C.steel, "Metal", nil, nil, { fine = true })
	end
	-- Its roof: a little peaked canopy, the hanger up to the pivot.
	-- (Its overhang stops short of the rims' planes: the rims pass it once the wheel turns.)
	piece("CabinRoof", 0, CAB_H + 0.2, 0, CAB_W + 0.8, 0.4, CAB_D + 0.4, col, "Metal", true)
	piece("CabinRoofCap", 0, CAB_H + 0.7, 0, CAB_W - 1.2, 0.6, CAB_D - 1, C.cream, "Metal")
	local hx, hy, hz = at3(0, CAB_H + 1, 0)
	bar("Hanger", { hx, hy, hz }, { pu, py, cv }, 0.25, C.steel, "Metal")
	-- A light on its roof's corner (on with the power).
	local bx, by, bz = at3(CAB_W / 2, CAB_H + 0.6, -CAB_D / 2)
	bulb(bx, by, bz, 0.5, ({ "#ff8a7a", "#8ad1ff", "#ffd98a", "#9dff8a" })[k % 4 + 1])
end

local function wheel()
	local hubY = WHEEL.hub
	-- The axle and the hub drums.
	bar("Axle", { 0, hubY, W_FRONT - 7 }, { 0, hubY, W_BACK + 7 }, 2.5, C.steel, "Metal", { solid = true, far = true })
	for _, v in { W_FRONT, W_BACK } do
		bar("HubDrum", { 0, hubY, v - 0.6 }, { 0, hubY, v + 0.6 }, 5, C.rust, "CorrodedMetal", { solid = true, far = true })
	end
	-- Each plane: the outer and inner rings, the lacing between them, the spokes, bulbs (all of
	-- it turns once the wheel does).
	TURN = "wheel"
	local seg = 32
	for _, v in { W_FRONT, W_BACK } do
		for k = 0, seg - 1 do
			local a0, a1 = k / seg * math.pi * 2, (k + 1) / seg * math.pi * 2
			local o0, o1 = wheelPoint(a0, WHEEL.r, v), wheelPoint(a1, WHEEL.r, v)
			local i0, i1 = wheelPoint(a0, W_INNER, v), wheelPoint(a1, W_INNER, v)
			beam("Rim", o0, o1, 0.8, 0.8, C.rust, "CorrodedMetal", { solid = true, far = true })
			beam("InnerRim", i0, i1, 0.6, 0.6, C.rustLight, "CorrodedMetal", { solid = true })
			beam("Lacing", if k % 2 == 0 then o0 else i0, if k % 2 == 0 then i1 else o1, 0.35, 0.35, C.rust, "CorrodedMetal", { fine = true })
			if k % 2 == 1 then
				-- (Spokes halfway between the gondolas: none in the way at the top.)
				local h0 = wheelPoint(a0, 5, v)
				beam("Spoke", h0, i0, 0.6, 0.6, C.rust, "CorrodedMetal", { solid = true, far = v == W_FRONT })
				-- Bulbs along the front spokes.
				if v == W_FRONT then
					for b = 1, 4 do
						local p = wheelPoint(a0, 5 + (W_INNER - 5) * b / 5, v - 0.6)
						bulb(p[1], p[2], p[3], 0.6, if b % 2 == 0 then C.bulbOn else "#ff8ab8")
					end
				end
			end
		end
	end
	-- The gondolas: sixteen pivots on the outer ring, three cabins gone (fallen, smashed below),
	-- the top one where the last riders were.
	for k = 0, GONDOLAS - 1 do
		local a = k / GONDOLAS * math.pi * 2
		local p = wheelPoint(a, WHEEL.r, WHEEL.v)
		TURN = "wheel"
		bar("Pivot", { p[1], p[2], W_FRONT }, { p[1], p[2], W_BACK }, 0.35, C.steel, "Metal", { far = true })
		-- (Each cabin keeps upright as it goes round: it moves with its pivot, unturned.)
		TURN, RIDE = nil, k
		if k == 5 or k == 11 or k == 13 then
			-- (Only a bent hanger left.)
			bar("Hanger", { p[1], p[2], WHEEL.v }, { p[1] + 1.2, p[2] - 4, WHEEL.v + 0.6 }, 0.25, C.steel, "Metal")
		else
			cabin(k, a, p[1], p[2], k == 0)
		end
		RIDE = nil
	end
	TURN = nil
	-- The fallen cabins, smashed in the grass.
	for i, f in { { -40, 96, 0.4 }, { 34, 144, -0.7 }, { -30, 146, 1.9 } } do
		local col = ({ "#c98a8a", "#8ab0c9", "#9ac98a" })[i]
		local r = mul(ry(f[3]), rz(0.5 + i * 0.3))
		part("FallenCabin", "Block", f[1], 1.6, f[2], CAB_W, 3, CAB_D, col, "Metal", r, { solid = true })
		part("FallenRoof", "Block", f[1] + 2.5, 0.4, f[2] + 2, CAB_W + 0.8, 0.4, CAB_D + 0.8, col, "Metal", ry(f[3] + 1), { solid = true })
		weeds(f[1] - 3, f[2], 5)
	end
	-- The A-frames: legs from the ground to each end of the axle, braced across.
	for _, fb in { { W_FRONT - 7, W_FRONT - 9 }, { W_BACK + 7, W_BACK + 9 } } do
		local top = { 0, hubY, fb[1] }
		local feet = { { -26, 0, fb[2] }, { 26, 0, fb[2] } }
		for _, foot in feet do
			beam("Leg", foot, top, 2, 2, C.rust, "CorrodedMetal", { solid = true, far = true })
			block("LegFoot", foot[1], 0.4, foot[3], 4, 1.2, 4, "#8a8780", "Concrete", 0, { solid = true })
		end
		for _, y in { 18, 38 } do
			local s = 1 - y / hubY
			beam("LegBrace", { -26 * s, y, fb[2] + (fb[1] - fb[2]) * y / hubY }, { 26 * s, y, fb[2] + (fb[1] - fb[2]) * y / hubY }, 1, 1, C.rustDark, "CorrodedMetal", { solid = true })
		end
		-- X lacing inside each leg pair's triangle (thin).
		for _, y in { 0, 18 } do
			local s0, s1 = 1 - y / hubY, 1 - (y + 18) / hubY
			local v0 = fb[2] + (fb[1] - fb[2]) * y / hubY
			local v1 = fb[2] + (fb[1] - fb[2]) * (y + 18) / hubY
			beam("LegLace", { -26 * s0, y + 0.5, v0 }, { 26 * s1, y + 18, v1 }, 0.4, 0.4, C.rustDark, "CorrodedMetal", { fine = true })
			beam("LegLace", { 26 * s0, y + 0.5, v0 }, { -26 * s1, y + 18, v1 }, 0.4, 0.4, C.rustDark, "CorrodedMetal", { fine = true })
		end
	end
	-- The motor house at its foot (its gears stuck), and the boarding platform under the bottom.
	do
		local hu, hv = -14, WHEEL.v + 18
		block("MotorHouse", hu, 3, hv, 8, 6, 8, "#6a6a62", "Concrete", 0, { solid = true })
		block("MotorRoof", hu, 6.3, hv, 9, 0.6, 9, C.rustDark, "CorrodedMetal", 0, { solid = true })
		bar("Gear", { hu - 4.4, 3.4, hv }, { hu - 4.05, 3.4, hv }, 2.2, C.rust, "CorrodedMetal")
		sign("Motor", hu, 4.6, hv - 4.1, 3.8, 1.4, 0, -1, "DANGER\nHIGH VOLTAGE", "#d6b23a", "#2a2219")
	end
	local bottomFloor = WHEEL.hub - WHEEL.r - HANG
	block("Boarding", 0, (bottomFloor - 0.6) / 2, WHEEL.v - 4, 14, bottomFloor - 0.6, 6, C.woodGrey, "WoodPlanks", 0, { solid = true })
	for k = 0, 2 do
		local h = (bottomFloor - 0.6) * (k + 1) / 4
		block("BoardStep", 0, h / 2, WHEEL.v - 7.6 - (2 - k) * 1.2, 6, h, 1.2, C.woodGrey, "WoodPlanks", 0, { solid = true })
	end
	-- The entrance arch where the path ends, with its sign.
	for _, s in { -1, 1 } do
		bar("ArchPost", { s * 7, 0, WHEEL.v - 26 }, { s * 7, 11, WHEEL.v - 26 }, 0.45, C.red, "Wood", { solid = true })
	end
	sign("WheelSign", 0, 11.6, WHEEL.v - 26, 16, 2.6, 0, -1, "THE BIG WHEEL", "#3a2a2a", C.yellow, nil, -0.04)
	note(6.4, 5.4, WHEEL.v - 26.5, 0, -1, "Riders at the\ntop waited\nall night.\nNobody\nremembers\ngetting them\ndown.", 2.4, 3.4)
	vine(-24, 22, W_FRONT - 9 + 2, 18)
	vine(23, 16, W_BACK + 9 - 1.4, 14)

	-- The climb.
	-- The service cage round ladder 1's foot: bars on three sides, the gate on the fourth.
	local cg = CAGE
	for _, edge in { { cg.u0, cg.v0, cg.u1, cg.v0 }, { cg.u1, cg.v0, cg.u1, cg.v1 }, { cg.u0, cg.v1, cg.u1, cg.v1 } } do
		local len = math.sqrt((edge[3] - edge[1]) ^ 2 + (edge[4] - edge[2]) ^ 2)
		local n = math.floor(len / 0.9)
		for k = 0, n do
			local t = k / n
			local u, v = edge[1] + (edge[3] - edge[1]) * t, edge[2] + (edge[4] - edge[2]) * t
			bar("CageBar", { u, 0, v }, { u, cg.h, v }, 0.1, C.rustDark, "CorrodedMetal", { fine = k % 2 == 1 })
		end
		beam("CageWall", { edge[1], cg.h / 2, edge[2] }, { edge[3], cg.h / 2, edge[4] }, 0.3, cg.h, C.rustDark, "CorrodedMetal", { solid = true, t = 1 })
		beam("CageRail", { edge[1], cg.h, edge[2] }, { edge[3], cg.h, edge[4] }, 0.3, 0.3, C.rust, "CorrodedMetal")
	end
	-- The gate on the cage's west side, between it and the platform's leg (shut until the power
	-- comes on: tagged "gate"; open, it stands swung back against the cage).
	do
		local gu = cg.u0
		for k = 0, 8 do
			local v = cg.v0 + 0.5 + k * (cg.v1 - cg.v0 - 1) / 8
			bar("GateBar", { gu, 0, v }, { gu, cg.h, v }, 0.12, C.rust, "CorrodedMetal", { tag = "gate" })
		end
		block("GateWall", gu, cg.h / 2, (cg.v0 + cg.v1) / 2, 0.3, cg.h, cg.v1 - cg.v0, C.rust, "CorrodedMetal", 0, { solid = true, t = 1, tag = "gate" })
		block("GateLock", gu - 0.3, 4.2, (cg.v0 + cg.v1) / 2, 0.4, 1.4, 1, "#8a7a55", "Metal", 0, { tag = "gate" })
		sign("GateSign", gu - 0.35, 6.6, (cg.v0 + cg.v1) / 2, 3.6, 1.6, -1, 0, "NO POWER\nNO ENTRY", "#d6b23a", "#2a2219", { tag = "gate" })
		-- (Open: swung back flat against the cage's north side.)
		for k = 0, 8 do
			local u = gu + 0.5 + k * 0.6
			bar("GateBarOpen", { u, 0, cg.v0 - 0.4 }, { u, cg.h, cg.v0 - 0.4 }, 0.12, C.rust, "CorrodedMetal", { tag = "gateOpen" })
		end
	end
	-- The platforms, on posts, with railings on their open sides.
	for i, p in { P1, P2, P3 } do
		block("Platform", (p.u0 + p.u1) / 2, p.top - 0.3, (p.v0 + p.v1) / 2, p.u1 - p.u0, 0.6, p.v1 - p.v0, "#5a5650", "DiamondPlate", 0, { solid = true })
		if i < 3 then
			-- A lattice tower under it: four stout legs on footings, X-braced on its sides from
			-- head height up (you walk in under level 1 to the cage), ties where the braces meet.
			-- (Not level 1's east side: ladder 1 climbs right beside it.)
			local c00, c10, c01, c11 = { p.u0 + 0.5, p.v0 + 0.5 }, { p.u1 - 0.5, p.v0 + 0.5 }, { p.u0 + 0.5, p.v1 - 0.5 }, { p.u1 - 0.5, p.v1 - 0.5 }
			for _, c in { c00, c10, c01, c11 } do
				bar("PlatformPost", { c[1], -0.5, c[2] }, { c[1], p.top - 0.6, c[2] }, 0.5, C.rust, "CorrodedMetal", { solid = true })
				block("PostFoot", c[1], 0.3, c[2], 1.8, 0.9, 1.8, "#8a8780", "Concrete", 0, { solid = true })
			end
			local sides = { { c00, c10 }, { c01, c11 }, { c00, c01 } }
			if i == 2 then
				table.insert(sides, { c10, c11 })
			end
			local y0, y1 = 8, p.top - 1.2
			local mid = (y0 + y1) / 2
			for _, sd in sides do
				local a, b = sd[1], sd[2]
				for _, yy in { y0, mid, y1 } do
					beam("TowerTie", { a[1], yy, a[2] }, { b[1], yy, b[2] }, 0.4, 0.4, C.rustDark, "CorrodedMetal")
				end
				for _, span in { { y0, mid }, { mid, y1 } } do
					beam("TowerBrace", { a[1], span[1], a[2] }, { b[1], span[2], b[2] }, 0.3, 0.3, C.rust, "CorrodedMetal", { fine = true })
					beam("TowerBrace", { b[1], span[1], b[2] }, { a[1], span[2], a[2] }, 0.3, 0.3, C.rust, "CorrodedMetal", { fine = true })
				end
			end
		else
			-- (Two columns from the ground on its west side, two standing on level 2 on its east.)
			for _, c in { { p.u0 + 0.6, p.v0 + 0.6, 0 }, { p.u0 + 0.6, p.v1 - 0.6, 0 }, { P2.u1 - 0.6, p.v0 + 0.6, P2.top }, { P2.u1 - 0.6, p.v1 - 0.6, P2.top } } do
				bar("DeckColumn", { c[1], c[3] - 0.5, c[2] }, { c[1], p.top - 0.6, c[2] }, 0.45, C.rust, "CorrodedMetal", { solid = true })
				if c[3] == 0 then
					block("PostFoot", c[1], 0.3, c[2], 1.8, 0.9, 1.8, "#8a8780", "Concrete", 0, { solid = true })
				else
					block("ColumnShoe", c[1], c[3] + 0.15, c[2], 1.3, 0.3, 1.3, C.rustDark, "CorrodedMetal", 0)
				end
			end
			for _, yy in { 8, 20, 42 } do
				beam("TowerTie", { p.u0 + 0.6, yy, p.v0 + 0.6 }, { p.u0 + 0.6, yy, p.v1 - 0.6 }, 0.4, 0.4, C.rustDark, "CorrodedMetal")
			end
			beam("TowerBrace", { p.u0 + 0.6, 8, p.v0 + 0.6 }, { p.u0 + 0.6, 20, p.v1 - 0.6 }, 0.3, 0.3, C.rust, "CorrodedMetal", { fine = true })
			beam("TowerBrace", { p.u0 + 0.6, 20, p.v0 + 0.6 }, { p.u0 + 0.6, 42, p.v1 - 0.6 }, 0.3, 0.3, C.rust, "CorrodedMetal", { fine = true })
			beam("TowerBrace", { p.u0 + 0.6, 42, p.v0 + 0.6 }, { p.u0 + 0.6, p.top - 1.2, p.v1 - 0.6 }, 0.3, 0.3, C.rust, "CorrodedMetal", { fine = true })
			-- (The hub deck hangs off the front legs on struts.)
			for _, u in { p.u0 + 1, p.u1 - 1 } do
				beam("DeckStrut", { u, p.top - 0.6, p.v1 - 0.4 }, { 26 * (1 - (p.top - 8) / WHEEL.hub), p.top - 8, (W_FRONT - 9) + 2 * (p.top - 8) / WHEEL.hub }, 0.5, 0.5, C.rust, "CorrodedMetal")
			end
		end
		-- A railing along the south side (away from the climb's way).
		bar("PlatformRail", { p.u0, p.top + 3.2, p.v1 - 0.2 }, { p.u1, p.top + 3.2, p.v1 - 0.2 }, 0.12, C.rust, "CorrodedMetal")
		for _, u in { p.u0 + 0.2, p.u1 - 0.2 } do
			bar("PlatformRailPost", { u, p.top, p.v1 - 0.2 }, { u, p.top + 3.3, p.v1 - 0.2 }, 0.12, C.rust, "CorrodedMetal")
		end
	end
	sign("CheckSign", P1.u0 + 0.2, P1.top + 2, P1.v1 - 0.5, 2.8, 1.4, 0, -1, "LEVEL 1", "#d6b23a", "#2a2219")
	sign("CheckSign", P3.u1 - 1.6, P3.top + 2, P3.v1 - 0.5, 2.8, 1.4, 0, -1, "HUB", "#d6b23a", "#2a2219")
	-- The girder, broken in the middle (jump it), its ends bent.
	for _, g in GIRDER.pieces do
		beam("Girder", { g[1], P1.top - 0.5, GIRDER.v }, { g[2], P1.top - 0.5, GIRDER.v }, GIRDER.w, 1, C.rust, "CorrodedMetal", { solid = true })
	end
	beam("GirderBent", { 22.5, P1.top - 0.6, GIRDER.v }, { 21.2, P1.top - 3, GIRDER.v + 0.4 }, GIRDER.w * 0.8, 0.8, C.rust, "CorrodedMetal")
	-- The ladders (climbable trusses).
	for _, l in LADDERS do
		local h = l.y1 - l.y0
		part("Ladder", "Truss", l.u, l.y0 + h / 2, l.v, 2, h, 2, "#7a6a5a", "CorrodedMetal", nil, { solid = true })
	end
	-- The gangway to the top gondola: planks on a rusty frame, one gone. Once the wheel turns
	-- again (the power's back), its far end is drawn back clear of the passing gondolas, spokes
	-- and bulbs ("gangFar" -> "gangShort"): you jump the last bit into the car as it passes.
	for i, g in GANG.pieces do
		local ends = if i == 2 then { { g[2], "gangFar" }, { GANG.SHORT, "gangShort" } } else { { g[2], nil :: string? } }
		for _, e in ends do
			local g1, tag = e[1] :: number, e[2] :: string?
			beam("Gangway", { GANG.u, CAB_FLOOR - 0.25, g[1] }, { GANG.u, CAB_FLOOR - 0.25, g1 }, GANG.w, 0.5, C.wood, "WoodPlanks", { solid = true, tag = tag })
			bar("GangRail", { GANG.u - GANG.w / 2, CAB_FLOOR + 2.6, g[1] }, { GANG.u - GANG.w / 2, CAB_FLOOR + 2.6, g1 }, 0.1, C.rust, "CorrodedMetal", { tag = tag })
			for _, gv in { g[1] + 0.2, g1 - 0.2 } do
				if tag == "gangShort" and gv == g[1] + 0.2 then
					continue -- (that post is the same either way: drawn once, untagged, below)
				end
				bar("GangPost", { GANG.u - GANG.w / 2, CAB_FLOOR - 0.3, gv }, { GANG.u - GANG.w / 2, CAB_FLOOR + 2.65, gv }, 0.1, C.rust, "CorrodedMetal", { tag = if gv == g[1] + 0.2 then nil else tag })
			end
		end
	end
	-- Over the gangway's start: what the last car's door does.
	do
		local sv = GANG.pieces[1][1] + 1.2
		sign("GangSign", GANG.u, CAB_FLOOR + 6.1, sv, 2.8, 1.5, 0, -1, "THE GOLD CAR'S DOOR\nOPENS UP HERE ONLY", "#2a1a30", C.yellow)
		-- (On one post by the rail, held out over the planks above head height.)
		bar("GangSignPost", { GANG.u - GANG.w / 2, CAB_FLOOR - 0.3, sv + 0.12 }, { GANG.u - GANG.w / 2, CAB_FLOOR + 6.85, sv + 0.12 }, 0.1, C.rust, "CorrodedMetal")
	end
	-- (The gangway's far end rests on the wheel's pivot bar; its near end on ladder 3's top.)
	beam("GangStay", { GANG.u, CAB_FLOOR - 0.5, 104 }, { GANG.u - 1, P3.top + 12, P3.v0 + 1 }, 0.3, 0.3, C.rust, "CorrodedMetal")
	-- The top gondola's chest and the last riders' note.
	local ch = { u = 0, v = WHEEL.v + 1 } -- (ThemePark.CHEST)
	RIDE = 0 -- (the chest and the note go round with the top gondola)
	block("Chest", ch.u, CAB_FLOOR + 0.8, ch.v, 2.4, 1.6, 1.6, "#6a4a2a", "WoodPlanks", 0, { solid = true, tag = "chestShut" })
	block("ChestLid", ch.u, CAB_FLOOR + 1.85, ch.v, 2.5, 0.5, 1.7, "#7a5a32", "WoodPlanks", 0, { tag = "chestShut" })
	block("ChestBand", ch.u, CAB_FLOOR + 1.2, ch.v - 0.82, 2.5, 0.3, 0.05, C.gold, "Metal", 0, { tag = "chestShut" })
	block("ChestLock", ch.u, CAB_FLOOR + 1.3, ch.v - 0.85, 0.5, 0.6, 0.1, C.gold, "Metal", 0, { tag = "chestShut" })
	block("Chest", ch.u, CAB_FLOOR + 0.8, ch.v, 2.4, 1.6, 1.6, "#6a4a2a", "WoodPlanks", 0, { solid = true, tag = "chestOpen" })
	part("ChestLid", "Block", ch.u, CAB_FLOOR + 2.4, ch.v + 1, 2.5, 1.7, 0.4, "#7a5a32", "WoodPlanks", rx(-0.3), { tag = "chestOpen" })
	ball("ChestGlow", ch.u, CAB_FLOOR + 1.7, ch.v, 1.8, 0.5, 1, C.gold, "Neon", nil, { tag = "chestOpen", light = { range = 10, brightness = 1, colour = "#ffd060" } })
	note(CAB_W / 2 - 0.35, CAB_FLOOR + 3, WHEEL.v, -1, 0, "We waited\nfor it to\nturn again.\nIt never did.\nTake it.\n- the last\nriders", 2.4, 3.6)
	RIDE = nil
end
ThemePark.WHEEL_START = at(CAGE.u0 - 3, 0, (CAGE.v0 + CAGE.v1) / 2)
ThemePark.WHEEL_START.yaw = -math.pi / 2
ThemePark.WHEEL_CHECKS = {
	{ x = CX + (P1.u0 + P1.u1) / 2, y = PY + P1.top, z = CZ + (P1.v0 + P1.v1) / 2, yaw = math.pi / 2 },
	{ x = CX + (P3.u0 + P3.u1) / 2, y = PY + P3.top, z = CZ + (P3.v0 + P3.v1) / 2, yaw = 0 },
}
ThemePark.CAGE = CAGE

-- ---------------------------------------------------------------------------------------------
-- The smaller rides: the teacups, the bumper cars, the strength tester.

local function teacups()
	local u0, v0 = 60, -92
	disc("TeacupFloor", u0, 0.5, v0, 14, 1, "#6a8a9a", "Metal", { solid = true })
	disc("TeacupStep", u0, 0.25, v0, 15, 0.5, C.woodGrey, "Concrete", { solid = true })
	-- The giant teapot in the middle, its lid knocked off.
	ball("Teapot", u0, 4, v0, 6, 5.4, 6, "#d9d0f0", "SmoothPlastic", nil, { solid = true })
	disc("TeapotFoot", u0, 1.25, v0, 1.7, 0.6, "#d9d0f0", "SmoothPlastic")
	bar("Spout", { u0 + 2.6, 4, v0 }, { u0 + 5, 6.2, v0 }, 0.6, "#d9d0f0", "SmoothPlastic")
	part("Handle", "Cylinder", u0 - 3.1, 4.4, v0, 0.5, 2.6, 2.6, "#d9d0f0", "SmoothPlastic", ry(math.pi / 2))
	ball("TeapotLid", u0 + 4, 1.4, v0 + 6, 2.6, 1, 2.6, "#d9d0f0", "SmoothPlastic", nil, { solid = true })
	local cols = { "#e0a0b0", "#a0c8e0", "#e0d0a0", "#b0e0a8", "#c8a8e0", "#f0b890" }
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2 + 0.3
		local cu, cv = u0 + math.cos(a) * 9, v0 + math.sin(a) * 9
		local tip = k == 4
		disc("Saucer", cu, 1.15, cv, 3.4, 0.3, C.cream, "SmoothPlastic", { solid = true })
		if tip then
			-- (Rolled off its saucer, on its side.)
			part("Cup", "Cylinder", cu + 4.8, 2.3, cv + 1, 4, 4.6, 4.6, cols[k + 1], "SmoothPlastic", ry(a), { solid = true })
		else
			disc("Cup", cu, 2.9, cv, 2.6, 3.2, cols[k + 1], "SmoothPlastic", { solid = true })
			disc("CupRim", cu, 4.55, cv, 2.75, 0.25, C.white, "SmoothPlastic", { fine = true })
			disc("CupInside", cu, 4.5, cv, 2.2, 0.2, "#3a3036", "SmoothPlastic")
			disc("CupWheel", cu, 4.9, cv, 0.9, 0.5, C.steel, "Metal", { fine = true })
			part("CupHandle", "Cylinder", cu + math.cos(a) * 2.8, 3, cv + math.sin(a) * 2.8, 0.4, 1.8, 1.8, C.white, "SmoothPlastic", ry(-a + math.pi / 2), { fine = true })
		end
	end
	sign("TeacupSign", u0, 3, v0 + 15.6, 8, 1.6, 0, 1, "MAD TEACUPS", C.cream, C.purple)
	block("TeacupSignPost", u0, 1.1, v0 + 15.7, 7.6, 2.2, 0.3, C.woodDark, "Wood", 0, { solid = true })
	weeds(u0 + 12, v0 + 5, 5, 1)
	weeds(u0 - 8, v0 - 9, 4, 1)
	vine(u0 - 2.9, 6.5, v0, 4)
end

local function bumperCars()
	local u0, v0, w, d = 60, 70, 34, 24
	block("BumperFloor", u0, 0.3, v0, w, 0.6, d, "#4a4a52", "DiamondPlate", 0, { solid = true })
	-- The rail round the floor (a rubber bumper on posts), a gap to walk in.
	for _, e in { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } } do
		local cu, cv = u0 + e[1] * w / 2, v0 + e[2] * d / 2
		local len = if e[1] ~= 0 then d else w
		local holes = if e[1] == -1 then { { v0 - 3, v0 + 3, 2.2 } } else nil
		if e[1] ~= 0 then
			wall("BumperRail", cu, v0 - d / 2, cu, v0 + d / 2, 0.6, 2.2, 0.8, "#2a2a2a", "Rubber", holes)
		else
			wall("BumperRail", u0 - w / 2, cv, u0 + w / 2, cv, 0.6, 2.2, 0.8, "#2a2a2a", "Rubber")
		end
		local _ = len
	end
	-- The roof on posts, its ceiling grid (the cars' poles touched it), a sign.
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 }, { 0, -1 }, { 0, 1 } } do
		bar("PavilionPost", { u0 + c[1] * (w / 2 - 0.6), 0.6, v0 + c[2] * (d / 2 - 0.6) }, { u0 + c[1] * (w / 2 - 0.6), 14, v0 + c[2] * (d / 2 - 0.6) }, 0.5, C.blue, "Metal", { solid = true })
	end
	block("PavilionRoof", u0, 14.4, v0, w + 3, 0.8, d + 3, "#2f4f6f", "CorrodedMetal", 0, { solid = true })
	block("CeilingGrid", u0, 13.8, v0, w - 1, 0.2, d - 1, "#3a3a3a", "DiamondPlate", 0, { fine = true })
	-- A hole rusted through the roof.
	block("RoofHole", u0 + 6, 14.85, v0 - 3, 6, 0.1, 5, "#2a1f18", "CorrodedMetal", 0.2)
	sign("BumperSign", u0 - w / 2 - 1.6, 16.4, v0, 16, 2.8, -1, 0, "BUMPER CARS", "#2f4f6f", C.yellow, nil, 0.03)
	-- The cars, scattered where they stopped, one on its side.
	local cols = { "#c84a3a", "#3a7ac8", "#e0c040", "#4ab86a", "#c86ab0", "#ff8a3a" }
	for k = 0, 5 do
		local cu = u0 - 11 + (k % 3) * 11 + (hash(k, 1, 91) - 0.5) * 4
		local cv = v0 - 5 + math.floor(k / 3) * 10 + (hash(k, 2, 91) - 0.5) * 3
		local yaw = hash(k, 3, 91) * 6.28
		local side = k == 4
		local r = ry(yaw)
		if side then
			r = mul(r, rz(math.pi / 2))
		end
		local y = if side then 2.82 else 1.6
		-- A place on the car: across, up, along (its nose is -z), turned with it.
		local function at(px: number, py: number, pz: number): (number, number, number)
			return cu + r[1] * px + r[2] * py + r[3] * pz, y + r[4] * px + r[5] * py + r[6] * pz, cv + r[7] * px + r[8] * py + r[9] * pz
		end
		local function bit(n: string, s: string, px: number, py: number, pz: number, bw: number, bh: number, bd: number, c: string, m: string, turn: { number }?, extra: { [string]: any }?)
			local u, wy, v = at(px, py, pz)
			part(n, s, u, wy, v, bw, bh, bd, c, m, if turn then mul(r, turn) else r, extra)
		end
		-- A slab with round ends, seen from above: two discs and the middle between them.
		local function oval(n: string, py: number, bw: number, bl: number, bh: number, c: string, m: string, extra: { [string]: any }?)
			for _, e in { -1, 1 } do
				bit(n, "Cylinder", 0, py, e * (bl - bw) / 2, bh, bw, bw, c, m, rz(math.pi / 2), extra)
			end
			bit(n, "Block", 0, py, 0, bw, bh - 0.04, bl - bw, c, m, nil, extra)
		end
		local paint = cols[k + 1]
		oval("BumperRing", -0.62, 4.4, 5.8, 0.76, "#1f1f1f", "Rubber")
		oval("BumperCar", 0.15, 3.7, 5.1, 0.9, paint, "SmoothPlastic", { solid = true })
		oval("BumperTrim", -0.12, 3.84, 5.24, 0.14, "#b9bec4", "Metal", { fine = true })
		-- The cockpit sunk between the bonnet and the seat back, its cushion, dash and wheel.
		oval("BumperWell", 0.61, 2.9, 3.6, 0.08, "#1b1b1f", "Rubber", { fine = true })
		bit("BumperHood", "Ball", 0, 0.55, -1.35, 3.3, 1.5, 2.2, paint, "SmoothPlastic")
		bit("BumperStripe", "Ball", 0, 0.57, -1.35, 0.7, 1.54, 2.26, "#f3ead8", "SmoothPlastic", nil, { fine = true })
		bit("BumperDash", "Block", 0, 1.0, -0.5, 2.6, 0.5, 0.3, "#2a2a2e", "SmoothPlastic", rx(-0.35), { fine = true })
		bit("BumperColumn", "Cylinder", 0, 1.2, -0.25, 0.7, 0.16, 0.16, "#8d9298", "Metal", ry(math.pi / 2), { fine = true })
		bit("BumperWheel", "Cylinder", 0, 1.25, 0.08, 0.14, 1.1, 1.1, "#1b1b1f", "Rubber", ry(math.pi / 2), { fine = true })
		bit("BumperBoss", "Cylinder", 0, 1.25, 0.1, 0.18, 0.34, 0.34, C.yellow, "SmoothPlastic", ry(math.pi / 2), { fine = true })
		bit("BumperSeat", "Block", 0, 0.85, 1.0, 2.5, 0.45, 1.3, "#5a2a26", "Fabric", nil, { fine = true })
		bit("BumperSeat", "Block", 0, 1.45, 1.72, 2.5, 1.2, 0.35, "#5a2a26", "Fabric", rx(0.18), { fine = true })
		bit("BumperBack", "Block", 0, 1.35, 2.0, 2.9, 1.6, 0.3, paint, "SmoothPlastic", rx(0.18))
		for _, e in { -1, 1 } do
			bit("BumperLamp", "Ball", e * 1.05, 0.55, -2.15, 0.62, 0.62, 0.5, "#e9e4d2", "Glass", nil, { fine = true })
			bit("BumperBadge", "Cylinder", e * 1.86, 0.2, 0, 0.06, 0.8, 0.8, "#f3ead8", "SmoothPlastic", nil, { fine = true })
			-- Rust creeping up from the rubber.
			bit("BumperRust", "Block", e * 1.86, -0.05, e * 0.55, 0.05, 0.4, 0.5, "#7a4a2c", "CorrodedMetal", nil, { fine = true })
		end
		if not side then
			-- The pole up to the ceiling grid, on its socket behind the seat.
			local pu, _, pv = at(0, 0, 2.3)
			bit("BumperSocket", "Cylinder", 0, 0.75, 2.3, 0.5, 0.45, 0.45, "#5b5f66", "Metal", rz(math.pi / 2), { fine = true })
			bar("BumperPole", { pu, 2.4, pv }, { pu, 13.6, pv }, 0.12, C.steel, "Metal", { fine = true })
		end
		bit("BumperLight", "Ball", 0, 1.32, -1.35, 0.4, 0.4, 0.4, C.bulb, "Glass", nil, { tag = "off", fine = true })
	end
	weeds(u0 - w / 2 - 1, v0 + 8, 5)
	weeds(u0 + w / 2 + 1, v0 - 6, 5)
	vine(u0 + w / 2 - 0.6, 14, v0 + d / 2 - 0.6, 12)
end

local function strengthTester()
	local u0, v0 = 30, -62
	block("StrikerBase", u0, 0.6, v0, 3, 1.2, 3, "#6a4a3a", "WoodPlanks", 0, { solid = true })
	block("StrikerTower", u0, 10, v0, 1.4, 18, 0.6, C.cream, "WoodPlanks", 0, { solid = true })
	for k = 0, 8 do
		block("StrikerMark", u0, 2.5 + k * 1.9, v0 - 0.32, 1.2, 0.3, 0.05, ({ C.green, C.yellow, "#e08a3a", C.red })[math.floor(k / 2.5) + 1], "SmoothPlastic", 0)
	end
	disc("Bell", u0, 19.4, v0, 1.1, 1.2, C.yellow, "Metal")
	sign("StrikerSign", u0, 20.5, v0, 4, 1.6, 0, -1, "TEST YOUR\nSTRENGTH", C.red, C.cream)
	-- Its mallet, lying in the grass.
	bar("Mallet", { u0 + 2.4, 0.35, v0 - 2 }, { u0 + 6.4, 0.35, v0 - 0.6 }, 0.25, C.woodDark, "Wood")
	block("MalletHead", u0 + 6.8, 0.7, v0 - 0.5, 1.6, 1.4, 1.4, "#6a4a3a", "Wood", 0.3)
	weeds(u0 - 1.6, v0 + 1, 4)
end

-- ---------------------------------------------------------------------------------------------
-- The Golden Tickets: a gold card standing on a little stand, glowing (gone once you have it).

ThemePark.IDS = { "c", "f", "r" } -- the Thunder Pine, the funhouse, the carousel ("ride")
ThemePark.NAMES = { c = "Thunder Pine", f = "Laughing Jack's", r = "Carousel" }
do
	local mu, mv = cellMid(MAZE_TICKET[1], MAZE_TICKET[2])
	ThemePark.TICKETS = {
		c = at(WALK_U + 1.6, SUMMIT.top, LIFT_TOP_V - 8),
		f = at(mu, FLOOR_Y, mv),
		r = at(CAROUSEL.u, CAP_Y + 1, CAROUSEL.v),
	}
end

local function tickets()
	for _, id in ThemePark.IDS do
		local t = ThemePark.TICKETS[id]
		local u, y, v = t.x - CX, t.y - PY, t.z - CZ
		local tag = `ticket:{id}`
		-- (A little stand under it where it lies on a floor.)
		if id == "f" then
			block("TicketStool", u, y + 1.1, v, 1.6, 2.2, 1.6, C.red, "WoodPlanks", 0, { solid = true })
			y += 2.2
		elseif id == "c" then
			block("TicketCrate", u, y + 0.8, v, 1.8, 1.6, 1.8, "#8a6f4a", "WoodPlanks", 0.3, { solid = true })
			y += 1.6
		end
		local r = mul(ry(0.4), rx(-0.25))
		part("GoldenTicket", "Block", u, y + 0.75, v, 2.6, 1.3, 0.12, C.gold, "Foil", r, { tag = tag, text = "GOLDEN\nTICKET", textFace = "Front", tc = "#8a5a00" })
		ball("TicketGlow", u, y + 0.75, v, 3.4, 2, 3.4, "#ffe28a", "Neon", nil, { tag = tag, t = 0.82, light = { range = 12, brightness = 1.2, colour = "#ffcf5a" } })
	end
end

-- ---------------------------------------------------------------------------------------------
-- The puzzle's state (the server keeps each player's; the client draws it).

export type State = { have: { [string]: boolean }, power: boolean }

function ThemePark.fresh(): State
	return { have = {}, power = false }
end

local function close(p: { x: number, y: number, z: number }, x: number, y: number, z: number, r: number): boolean
	local dx, dy, dz = p.x - x, p.y - y, p.z - z
	return dx * dx + dy * dy * 0.5 + dz * dz <= r * r
end

-- Taking ticket id with the player's feet at (x, y, z): "took", or why not.
function ThemePark.take(s: State, id: string, x: number, y: number, z: number): string
	local spot = ThemePark.TICKETS[id]
	if not spot then
		return "none"
	end
	if s.have[id] then
		return "have"
	end
	if not close(spot, x, y, z, ThemePark.REACH + 3) then
		return "far"
	end
	s.have[id] = true
	return "took"
end

function ThemePark.count(s: State): number
	local n = 0
	for _, id in ThemePark.IDS do
		if s.have[id] then
			n += 1
		end
	end
	return n
end

-- Feeding Madame Zara: "power" (the park wakes), or why not ("need", "far", "done").
function ThemePark.feed(s: State, x: number, y: number, z: number): string
	if s.power then
		return "done"
	end
	if not close(ThemePark.ZARA_AT, x, y, z, ThemePark.REACH + 3) then
		return "far"
	end
	if ThemePark.count(s) < #ThemePark.IDS then
		return "need"
	end
	s.power = true
	return "power"
end

-- The state as text for the player's "ThemePark" attribute ("t=c,f;p=0"), and back.
function ThemePark.encode(s: State): string
	local have = {}
	for _, id in ThemePark.IDS do
		if s.have[id] then
			table.insert(have, id)
		end
	end
	return `t={table.concat(have, ",")};p={if s.power then 1 else 0}`
end
function ThemePark.decode(text: string?): State
	local s = ThemePark.fresh()
	if type(text) ~= "string" then
		return s
	end
	local t = string.match(text, "t=([%a,]*)")
	if t then
		for id in string.gmatch(t, "%a+") do
			if ThemePark.TICKETS[id] then
				s.have[id] = true
			end
		end
	end
	s.power = string.match(text, "p=1") ~= nil
	return s
end
-- Whether text is a state as encode writes it (server/Prefs keeps it).
function ThemePark.clean(raw: any): string?
	if type(raw) ~= "string" or #raw > 24 or not string.match(raw, "^t=[cfr,]*;p=[01]$") then
		return nil
	end
	return raw
end

-- ---------------------------------------------------------------------------------------------
-- Falls on the climbs: where each climb is, how high counts as climbing, where you come back.

-- Which climb (x, y, z) is over: "coaster" (the lift and its summit) or "wheel" (the climb's
-- side of the Big Wheel), any height; nil elsewhere.
function ThemePark.climbAt(x: number, z: number): string?
	local u, v = x - CX, z - CZ
	if u > LIFT_U - 6 and u < WALK_U + 10 and v > SUMMIT.v0 - 4 and v < 30 then
		return "coaster"
	end
	if u > -4 and u < CAGE.u1 + 4 and v > 94 and v < 118 then
		return "wheel"
	end
	return nil
end
ThemePark.CLIMB_FROM = 7 -- feet this high over the park's ground on a climb counts as climbing
ThemePark.LANDED = 3 -- and back under this, you've fallen
-- The checkpoint (feet at x, y, z) has reached on climb `which`: 1 or 2, or 0.
function ThemePark.checkpoint(which: string, x: number, y: number, z: number): number
	local u, fy, v = x - CX, y - PY, z - CZ
	if which == "coaster" then
		if math.abs(u - WALK_U) < WALK_W and v < -14 and v > SUMMIT.v0 and math.abs(fy - (liftY(v) - WALK_DROP)) < 3 then
			return 1
		end
		return 0
	end
	local function on(p: any): boolean
		return u > p.u0 - 0.5 and u < p.u1 + 0.5 and v > p.v0 - 0.5 and v < p.v1 + 0.5 and fy > p.top - 1 and fy < p.top + 4
	end
	if on(P3) then
		return 2
	end
	if on(P1) or on(P2) then
		return 1
	end
	return 0
end
-- Where a fall on climb `which` puts you back (checkpoint 0: the climb's start).
function ThemePark.backTo(which: string, check: number): { x: number, y: number, z: number, yaw: number }
	if which == "coaster" then
		return if check >= 1 then ThemePark.COASTER_CHECK else ThemePark.COASTER_START
	end
	if check >= 1 then
		return ThemePark.WHEEL_CHECKS[check]
	end
	return ThemePark.WHEEL_START
end

-- ---------------------------------------------------------------------------------------------
-- All of it.

local cache: { Piece }? = nil
function ThemePark.pieces(): { Piece }
	if cache then
		return cache
	end
	table.clear(out)
	ground()
	fence()
	gate()
	roadSign()
	midway()
	zara()
	coaster()
	carousel()
	funhouse()
	wheel()
	teacups()
	bumperCars()
	strengthTester()
	tickets()
	local list = table.clone(out)
	table.clear(out)
	cache = list
	return list
end
-- The pieces drawn from far away (the Big Wheel's outline over the hills).
function ThemePark.farPieces(): { Piece }
	local list = {}
	for _, p in ThemePark.pieces() do
		if p.far then
			table.insert(list, p)
		end
	end
	return list
end

return ThemePark
