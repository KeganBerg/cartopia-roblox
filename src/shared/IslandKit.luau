--!strict
-- Things Mango Key is dressed with (shared/Island, shared/IslandTown): palm trees, beach umbrellas
-- and loungers, lamps, benches, planters, crates and the like, as pieces in shared/FarmProps' shape
-- ({ n, s, u, y, v, w, h, d, ry, rz, rx, c, m, lod, solid, ... }) in whatever frame the caller's
-- spot has. Plain arithmetic, so the tests and preview tools can use it.
--
-- lod: "near" (close up, client/Farmland NEAR), "mid" (the simple shape further off), "both", or
-- "fine" (the smallest trimmings, only right up close).

local Kit = {}

type Piece = { [string]: any }
type Out = { Piece }

local HALF_PI = math.pi / 2

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end
Kit.hash = hash

-- A piece, added to out and returned (so a caller can add text, a lamp and so on).
function Kit.box(out: Out, n: string, s: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, m: string?, extra: { [string]: any }?): Piece
	-- (A Ball part is always round, as wide as its smallest side: a stretched one is drawn as an Egg.)
	if s == "Ball" and (math.abs(w - h) > 0.01 or math.abs(w - d) > 0.01) then
		s = "Egg"
	end
	local p: Piece = { n = n, s = s, u = u, y = y, v = v, w = w, h = h, d = d, c = c, m = m or "SmoothPlastic" }
	if extra then
		for k, x in extra do
			p[k] = x
		end
	end
	table.insert(out, p)
	return p
end
local box = Kit.box

-- A cylinder standing up from (u, y0, v), len tall, dia across.
function Kit.post(out: Out, n: string, u: number, y0: number, v: number, len: number, dia: number, c: string, m: string?, extra: { [string]: any }?): Piece
	local p = box(out, n, "Cylinder", u, y0 + len / 2, v, len, dia, dia, c, m, extra)
	p.rz = HALF_PI
	return p
end

-- A part from point a to point b (u, y, v each), w wide and h thick across it (a beam, a rope, a
-- frond's rib).
function Kit.span(out: Out, n: string, s: string, a: { number }, b: { number }, w: number, h: number, c: string, m: string?, extra: { [string]: any }?): Piece
	local du, dy, dv = b[1] - a[1], b[2] - a[2], b[3] - a[3]
	local flat = math.sqrt(du * du + dv * dv)
	local len = math.sqrt(flat * flat + dy * dy)
	local p = box(out, n, s, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, (a[3] + b[3]) / 2, w, h, len, c, m, extra)
	p.ry = math.atan2(du, dv)
	p.rx = -math.atan2(dy, flat)
	return p
end
local span = Kit.span

-- A cylinder from point a to point b, dia across (a Cylinder's length lies along its own x).
function Kit.rod(out: Out, n: string, a: { number }, b: { number }, dia: number, c: string, m: string?, extra: { [string]: any }?): Piece
	local du, dy, dv = b[1] - a[1], b[2] - a[2], b[3] - a[3]
	local flat = math.sqrt(du * du + dv * dv)
	local len = math.sqrt(flat * flat + dy * dy)
	local p = box(out, n, "Cylinder", (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, (a[3] + b[3]) / 2, len, dia, dia, c, m, extra)
	p.ry = if flat > 1e-6 then math.atan2(-dv, du) else 0
	p.rz = math.atan2(dy, flat)
	return p
end
local rod = Kit.rod

-- Sets a piece's ry, rz, rx so its own x, y and z axes point along X, Y and Z (unit vectors, at
-- right angles): the rest frame is Angles(0, ry, 0) * Angles(0, 0, rz) * Angles(rx, 0, 0).
function Kit.orient(p: Piece, X: { number }, Y: { number }, Z: { number })
	p.rz = math.asin(math.clamp(X[2], -1, 1))
	if math.abs(X[2]) > 1 - 1e-9 then
		-- (Its x straight up or down: turned by rx alone.)
		p.ry, p.rx = 0, math.atan2(Y[3], if X[2] > 0 then -Y[1] else Y[1])
		return
	end
	p.ry = math.atan2(-X[3], X[1])
	p.rx = math.atan2(-Z[2], Y[2])
end

local function unit(a: { number }): { number }
	local l = math.sqrt(a[1] * a[1] + a[2] * a[2] + a[3] * a[3])
	return { a[1] / l, a[2] / l, a[3] / l }
end
local function cross(a: { number }, b: { number }): { number }
	return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end

-- A thin flat blade from a to b, w wide, rolled `roll` about its length (0 = lying flat) and
-- shifted `side` studs across (along its rolled width): one half of a palm frond, a leaf.
function Kit.blade(out: Out, n: string, a: { number }, b: { number }, w: number, roll: number, side: number, c: string, m: string?, extra: { [string]: any }?): Piece
	local Z = unit({ b[1] - a[1], b[2] - a[2], b[3] - a[3] })
	local X0 = unit(cross({ 0, 1, 0 }, Z))
	local Y0 = cross(Z, X0)
	local cr, sr = math.cos(roll), math.sin(roll)
	local X = { X0[1] * cr + Y0[1] * sr, X0[2] * cr + Y0[2] * sr, X0[3] * cr + Y0[3] * sr }
	local Y = cross(Z, X)
	local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2)
	local p = box(out, n, "Block", (a[1] + b[1]) / 2 + X[1] * side, (a[2] + b[2]) / 2 + X[2] * side, (a[3] + b[3]) / 2 + X[3] * side, w, 0.18, len, c, m, extra)
	Kit.orient(p, X, Y, Z)
	return p
end

local blade = Kit.blade

-- ---- Palm trees ---------------------------------------------------------------------------------

local TRUNK = { "#8a6a48", "#7b5d3e" } -- its bark rings, light and dark
local FROND = { "#2f8f3a", "#3aa046", "#2a7d34", "#46a84a" }
local COCONUT = "#5a3f22"

-- A coconut palm standing at (u, y, v): its ringed trunk leaning and curving up (lean toward the
-- angle `toward`, in the frame), a crown of drooping fronds, coconuts under them. seed varies it.
-- Near: about 22 parts; mid: 6 (two trunk pieces and four fronds); fine: the coconuts.
function Kit.palm(out: Out, u: number, y: number, v: number, seed: number, toward: number?, scale: number?, leanBy: number?)
	local k = scale or (0.85 + 0.35 * hash(seed, 1))
	local height = (24 + 10 * hash(seed, 2)) * k
	local lean = leanBy or (0.12 + 0.22 * hash(seed, 3))
	local dir = toward or hash(seed, 4) * math.pi * 2
	local du, dv = math.sin(dir), math.cos(dir)
	-- The trunk: a gentle curve, leaning more toward the top (offset grows as t^1.6).
	local SEG = 5
	local pts = {}
	for i = 0, SEG do
		local t = i / SEG
		local off = height * lean * t ^ 1.6
		table.insert(pts, { u + du * off, y + height * t, v + dv * off })
	end
	for i = 1, SEG do
		-- (Each segment starts a little below the last one's end, so the curve shows no gaps.)
		local dia = (2.1 - 0.75 * (i - 1) / (SEG - 1)) * k
		local from = { pts[i][1], pts[i][2] - (if i > 1 then 0.3 else 0), pts[i][3] }
		rod(out, "PalmTrunk", from, pts[i + 1], dia, TRUNK[i % 2 + 1], "Wood", { lod = "near", solid = i <= 2, shadow = true })
	end
	-- The far shape: the trunk as two pieces.
	rod(out, "PalmTrunk", pts[1], pts[4], 1.9 * k, TRUNK[1], "Wood", { lod = "mid" })
	rod(out, "PalmTrunk", pts[4], pts[SEG + 1], 1.6 * k, TRUNK[1], "Wood", { lod = "mid" })
	local top = pts[SEG + 1]
	-- The crown's heart.
	box(out, "PalmHeart", "Ball", top[1], top[2] + 0.3, top[3], 2.2 * k, 2.2 * k, 2.2 * k, "#3d7a2e", "Grass", { lod = "near" })
	-- Fronds: each a stiff inner part rising a little, then the drooping outer half, tapering.
	local fronds = 6
	local spin = hash(seed, 5) * math.pi
	for f = 0, fronds - 1 do
		local a = spin + f / fronds * math.pi * 2 + (hash(seed, 10 + f) - 0.5) * 0.35
		local fu, fv = math.sin(a), math.cos(a)
		local len1 = (6.2 + 1.6 * hash(seed, 20 + f)) * k
		local len2 = (6.5 + 2 * hash(seed, 30 + f)) * k
		local up = (0.15 + 0.25 * hash(seed, 40 + f))
		local p0 = { top[1], top[2] + 0.4, top[3] }
		local p1 = { top[1] + fu * len1, top[2] + 0.4 + len1 * up, top[3] + fv * len1 }
		local droop = 0.3 + 0.2 * hash(seed, 50 + f)
		local p2 = { p1[1] + fu * len2 * 0.62, p1[2] - len2 * droop, p1[3] + fv * len2 * 0.62 }
		local p3 = { p2[1] + fu * len2 * 0.36, p2[2] - len2 * (droop + 0.08), p2[3] + fv * len2 * 0.36 }
		local col = FROND[(seed + f) % #FROND + 1]
		-- Each half of the frond hangs from its rib in a soft V, narrowing to the tip.
		local V = 0.42
		local q1 = { p1[1] + fu * 0.25, p1[2] - 0.08, p1[3] + fv * 0.25 }
		local q2 = { p2[1] + fu * 0.2, p2[2] - 0.12, p2[3] + fv * 0.2 }
		blade(out, "PalmFrond", p0, q1, 1.45 * k, -V, 0.7 * k, col, "Grass", { lod = "near" })
		blade(out, "PalmFrond", p0, q1, 1.45 * k, V, -0.7 * k, col, "Grass", { lod = "near" })
		blade(out, "PalmFrond", p1, q2, 1.15 * k, -V - 0.1, 0.55 * k, col, "Grass", { lod = "near" })
		blade(out, "PalmFrond", p1, q2, 1.15 * k, V + 0.1, -0.55 * k, col, "Grass", { lod = "near" })
		blade(out, "PalmFrond", p2, p3, 0.65 * k, -V - 0.2, 0.3 * k, col, "Grass", { lod = "near" })
		blade(out, "PalmFrond", p2, p3, 0.65 * k, V + 0.2, -0.3 * k, col, "Grass", { lod = "near" })
		if f % 2 == 0 then
			-- The far shape's four fronds.
			span(out, "PalmFrond", "Block", p0, { (p1[1] + p2[1]) / 2, (p1[2] + p2[2]) / 2, (p1[3] + p2[3]) / 2 }, 3 * k, 0.4, col, "Grass", { lod = "mid" })
		end
	end
	-- Coconuts in a bunch under the crown.
	for c = 0, 2 do
		local a = spin + c * 2.1
		box(out, "Coconut", "Ball", top[1] + math.sin(a) * 0.9 * k, top[2] - 0.6, top[3] + math.cos(a) * 0.9 * k, 1.05 * k, 1.05 * k, 1.05 * k, COCONUT, "SmoothPlastic", { lod = "fine" })
	end
end

-- ---- Street and beach things ------------------------------------------------------------------

-- A lamp post at (u, y, v): a dark green post, a curved arm and a lantern that lights after dark
-- (client/WindowLights), facing the angle `face`.
function Kit.lamp(out: Out, u: number, y: number, v: number, face: number)
	local fu, fv = math.sin(face), math.cos(face)
	Kit.post(out, "LampPost", u, y, v, 13, 0.55, "#24483c", "Metal", { lod = "both", solid = true })
	Kit.post(out, "LampFoot", u, y, v, 1.2, 1.1, "#24483c", "Metal", { lod = "near" })
	span(out, "LampArm", "Block", { u, y + 12.6, v }, { u + fu * 2.6, y + 13.2, v + fv * 2.6 }, 0.3, 0.3, "#24483c", "Metal", { lod = "near" })
	box(out, "LampCap", "Block", u + fu * 2.6, y + 13.5, v + fv * 2.6, 1.6, 0.4, 1.6, "#24483c", "Metal", { lod = "near" })
	box(out, "LampGlass", "Block", u + fu * 2.6, y + 12.7, v + fv * 2.6, 1.1, 1.2, 1.1, "#fff4d6", "SmoothPlastic", { lod = "near", lamp = "#ffe7b0" })
end

-- A tiki torch: a bamboo pole with a flame-coloured cup that glows after dark.
function Kit.torch(out: Out, u: number, y: number, v: number)
	Kit.post(out, "TorchPole", u, y, v, 6, 0.35, "#c9a46a", "Wood", { lod = "near" })
	for i = 1, 3 do
		Kit.post(out, "TorchBand", u, y + i * 1.5, v, 0.12, 0.42, "#6b4a2a", "Wood", { lod = "fine" })
	end
	box(out, "TorchCup", "Cylinder", u, y + 6.3, v, 0.9, 0.8, 0.8, "#4a3424", "Wood", { lod = "near", rz = HALF_PI })
	box(out, "TorchFlame", "Ball", u, y + 7.05, v, 0.75, 0.75, 0.75, "#ffb347", "Neon", { lod = "fine", lamp = "#ffb347", t = 0.15 })
end

-- A park bench facing the angle `face` (its seat's back to the other side).
function Kit.bench(out: Out, u: number, y: number, v: number, face: number)
	local fu, fv = math.sin(face), math.cos(face)
	local su, sv = fv, -fu -- along the seat
	box(out, "BenchSeat", "Block", u, y + 1.6, v, 5, 0.3, 1.6, "#a0703f", "WoodPlanks", { lod = "near", ry = face, solid = true })
	box(out, "BenchBack", "Block", u - fu * 0.85, y + 2.7, v - fv * 0.85, 5, 1.4, 0.25, "#a0703f", "WoodPlanks", { lod = "near", ry = face })
	for _, e in { -2.1, 2.1 } do
		box(out, "BenchLeg", "Block", u + su * e, y + 0.8, v + sv * e, 0.3, 1.6, 1.4, "#2b2f33", "Metal", { lod = "fine", ry = face })
		box(out, "BenchLeg", "Block", u + su * e - fu * 0.85, y + 1.9, v + sv * e - fv * 0.85, 0.3, 2.2, 0.3, "#2b2f33", "Metal", { lod = "fine", ry = face })
	end
end

-- A beach umbrella with two loungers under it, the angle `face` toward the sea.
local STRIPES = { { "#ef5350", "#fff8e7" }, { "#29b6f6", "#fff8e7" }, { "#ffca28", "#ff7043" }, { "#66bb6a", "#fff8e7" }, { "#ab47bc", "#fff8e7" } }
function Kit.umbrella(out: Out, u: number, y: number, v: number, face: number, seed: number)
	local cols = STRIPES[seed % #STRIPES + 1]
	Kit.post(out, "UmbrellaPole", u, y - 1, v, 9.5, 0.3, "#f4f1ea", "Metal", { lod = "near" })
	-- The canopy: eight panels sloping down from the top, in two colours.
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2 + seed
		local p = span(out, "UmbrellaPanel", "Block", { u, y + 8.6, v }, { u + math.sin(a) * 4.6, y + 7.0, v + math.cos(a) * 4.6 }, 3.7, 0.15, cols[i % 2 + 1], "Fabric", { lod = "near" })
		p.d += 0.2
	end
	box(out, "UmbrellaTip", "Ball", u, y + 8.9, v, 0.5, 0.5, 0.5, "#f4f1ea", "SmoothPlastic", { lod = "fine" })
	box(out, "UmbrellaFar", "Cylinder", u, y + 7.8, v, 1.2, 9, 9, cols[1], "Fabric", { lod = "mid", rz = HALF_PI })
	local fu, fv = math.sin(face), math.cos(face)
	local su, sv = fv, -fu
	for _, e in { -1.9, 1.9 } do
		local lu, lv = u + su * e + fu * 1, v + sv * e + fv * 1
		box(out, "Lounger", "Block", lu, y + 1.1, lv, 1.9, 0.3, 5.4, "#f4f1ea", "SmoothPlastic", { lod = "near", ry = face })
		span(out, "LoungerBack", "Block", { lu - fu * 2.4, y + 1.1, lv - fv * 2.4 }, { lu - fu * 3.6, y + 3.2, lv - fv * 3.6 }, 1.9, 0.3, "#f4f1ea", "SmoothPlastic", { lod = "near" })
		-- Four short legs down into the sand.
		for _, a in { -2.2, 2.2 } do
			for _, b in { -0.75, 0.75 } do
				Kit.post(out, "LoungerLeg", lu + fu * a + su * b, y - 0.6, lv + fv * a + sv * b, 1.6, 0.2, "#d8d4cc", "Metal", { lod = "fine" })
			end
		end
		box(out, "Towel", "Block", lu + fu * 0.6, y + 1.3, lv + fv * 0.6, 1.6, 0.1, 3.2, cols[2] == "#fff8e7" and cols[1] or cols[2], "Fabric", { lod = "fine", ry = face })
	end
end

-- A planter box with a little palm or flowering shrub in it.
function Kit.planter(out: Out, u: number, y: number, v: number, seed: number)
	box(out, "Planter", "Block", u, y + 1.1, v, 4.4, 2.2, 4.4, "#d9c9a8", "Concrete", { lod = "near", solid = true })
	box(out, "PlanterSoil", "Block", u, y + 2.25, v, 3.8, 0.2, 3.8, "#5a4330", "Ground", { lod = "fine" })
	if seed % 2 == 0 then
		Kit.palm(out, u, y + 2.2, v, seed * 7 + 3, nil, 0.42)
	else
		local cols = { "#e53975", "#ff8a3d", "#f9d649", "#c04ad6" }
		box(out, "Shrub", "Ball", u, y + 3.6, v, 3.6, 2.8, 3.6, "#3d8b3a", "Grass", { lod = "near", s = "Egg" })
		for f = 0, 5 do
			local a = f * 1.05 + seed
			box(out, "Bloom", "Ball", u + math.sin(a) * 1.4, y + 4.1 + (f % 2) * 0.6, v + math.cos(a) * 1.4, 0.7, 0.7, 0.7, cols[(seed + f) % 4 + 1], "SmoothPlastic", { lod = "fine" })
		end
	end
end

-- A stack of wooden crates (n of them) round (u, v), turned a little.
function Kit.crates(out: Out, u: number, y: number, v: number, n: number, seed: number)
	for i = 0, n - 1 do
		local up = math.floor(i / 2)
		local s = 2.6
		local cu, cy, cv, ry = u + (i % 2) * (s + 0.2), y + s / 2 + up * s, v + (if up > 0 then 0.6 else 0), (hash(seed, i) - 0.5) * 0.3
		box(out, "Crate", "Block", cu, cy, cv, s, s, s, "#b08a5a", "WoodPlanks", { lod = "near", ry = ry, solid = up == 0 })
		-- Battens: a band round the top and bottom, an upright across the middle of each side.
		for _, h in { -1, 1 } do
			box(out, "CrateBatten", "Block", cu, cy + h * (s / 2 - 0.2), cv, s + 0.12, 0.35, s + 0.12, "#8a6a40", "Wood", { lod = "fine", ry = ry })
		end
		box(out, "CrateBatten", "Block", cu, cy, cv, 0.4, s - 0.75, s + 0.1, "#8a6a40", "Wood", { lod = "fine", ry = ry })
		box(out, "CrateBatten", "Block", cu, cy, cv, s + 0.1, s - 0.75, 0.4, "#8a6a40", "Wood", { lod = "fine", ry = ry })
	end
end

-- A wooden barrel.
function Kit.barrel(out: Out, u: number, y: number, v: number, c: string?)
	box(out, "Barrel", "Cylinder", u, y + 1.6, v, 3.2, 2.4, 2.4, c or "#7a5a3a", "WoodPlanks", { lod = "near", rz = HALF_PI, solid = true })
	for _, h in { 0.5, 2.7 } do
		box(out, "BarrelHoop", "Cylinder", u, y + h, v, 0.2, 2.5, 2.5, "#3a3a3a", "Metal", { lod = "fine", rz = HALF_PI })
	end
end

-- A string of party lights from a to b (u, y, v), sagging, with little coloured bulbs that glow
-- after dark.
local BULBS = { "#ffd54f", "#ff7043", "#4fc3f7", "#81c784", "#f06292" }
function Kit.lights(out: Out, a: { number }, b: { number }, sag: number, seed: number)
	local N = math.max(4, math.floor(math.sqrt((b[1] - a[1]) ^ 2 + (b[3] - a[3]) ^ 2) / 3.2))
	local prev = a
	for i = 1, N do
		local t = i / N
		local q = { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t - sag * 4 * t * (1 - t), a[3] + (b[3] - a[3]) * t }
		span(out, "LightWire", "Block", prev, q, 0.08, 0.08, "#2b2b2b", "SmoothPlastic", { lod = "fine" })
		if i < N then
			box(out, "LightSocket", "Block", q[1], q[2] - 0.13, q[3], 0.15, 0.25, 0.15, "#2b2b2b", "SmoothPlastic", { lod = "fine" })
			box(out, "LightBulb", "Ball", q[1], q[2] - 0.35, q[3], 0.45, 0.45, 0.45, BULBS[(seed + i) % #BULBS + 1], "SmoothPlastic", { lod = "fine", lamp = BULBS[(seed + i) % #BULBS + 1] })
		end
		prev = q
	end
end

-- Bunting: little triangle flags on a line from a to b.
local FLAGS = { "#e53935", "#fdd835", "#1e88e5", "#43a047", "#fb8c00", "#8e24aa" }
function Kit.bunting(out: Out, a: { number }, b: { number }, sag: number, seed: number)
	local N = math.max(4, math.floor(math.sqrt((b[1] - a[1]) ^ 2 + (b[3] - a[3]) ^ 2) / 2.4))
	local prev = a
	local ry = math.atan2(b[1] - a[1], b[3] - a[3])
	for i = 1, N do
		local t = i / N
		local q = { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t - sag * 4 * t * (1 - t), a[3] + (b[3] - a[3]) * t }
		span(out, "BuntingLine", "Block", prev, q, 0.07, 0.07, "#f4f1ea", "SmoothPlastic", { lod = "fine" })
		if i < N then
			-- (A wedge stood on its point: a little pennant hanging under the line.)
			box(out, "BuntingFlag", "Wedge", q[1], q[2] - 0.75, q[3], 0.06, 1.3, 1.1, FLAGS[(seed + i) % #FLAGS + 1], "Fabric", { lod = "fine", ry = ry + HALF_PI, rx = math.pi })
		end
		prev = q
	end
end

-- ---- Signs ---------------------------------------------------------------------------------------

-- Every island sign dressed alike (the project's signage rule, 2026-12-24: no plain default-looking
-- boards): light letters with a thick dark outline (the sign's own dark colour, so each keeps its
-- look), and a raised frame round the board in a darker shade of it (dark wood on the pale
-- carved-wood boards). Road chevrons stay plain; emoji keep no outline.
local function hexRgb(c: string): (number, number, number)
	return tonumber(string.sub(c, 2, 3), 16) :: number, tonumber(string.sub(c, 4, 5), 16) :: number, tonumber(string.sub(c, 6, 7), 16) :: number
end
local function shade(c: string, k: number): string
	local r, g, b = hexRgb(c)
	return string.format("#%02x%02x%02x", math.min(255, math.floor(r * k)), math.min(255, math.floor(g * k)), math.min(255, math.floor(b * k)))
end
local function light(c: string): number
	local r, g, b = hexRgb(c)
	return (0.299 * r + 0.587 * g + 0.114 * b) / 255
end
local PALE_WOOD = { ["#f1dfb8"] = true, ["#f3e3c2"] = true, ["#f4f1ea"] = true }
local DARK_WOOD = "#6b4426"
Kit.shade = shade

function Kit.dressSigns(pieces: Out): Out
	local add: Out = {}
	for _, p in pieces do
		if not p.text or p.who or string.match(p.text, "^[<>%s]+$") or p.ticker then
			continue
		end
		if p.dressed then
			continue
		end
		p.dressed = true
		local emoji = not string.match(p.text, "%a")
		if not emoji then
			local tc = p.tc or "#ffffff"
			local dark
			if light(tc) > 0.55 then
				dark = if light(p.c) < 0.5 then shade(p.c, 0.45) else shade(tc, 0.3)
			else
				dark, tc = tc, if PALE_WOOD[p.c] then "#fff8e8" else "#ffffff"
			end
			p.tc, p.ts, p.tw = tc, dark, 4
		end
		-- The frame: four bars just outside the board's edges, standing a little proud both sides.
		if p.noFrame or (p.rx and p.rx ~= 0) or (p.rz and p.rz ~= 0) or p.d > 1.5 or p.s ~= "Block" then
			continue
		end
		local t = math.clamp(math.min(p.w, p.h) * 0.07, 0.12, 0.35)
		local depth = p.d + 0.16
		local col = if PALE_WOOD[p.c] then DARK_WOOD else shade(p.c, if light(p.c) > 0.6 then 0.6 else 0.55)
		local ry = p.ry or 0
		local cr, sr = math.cos(ry), math.sin(ry)
		local function bar(ox: number, oy: number, w: number, h: number)
			table.insert(add, {
				n = "SignFrame",
				s = "Block",
				u = p.u + ox * cr,
				y = p.y + oy,
				v = p.v - ox * sr,
				w = w,
				h = h,
				d = depth,
				ry = ry,
				c = col,
				m = "Wood",
				lod = p.lod,
				glow = nil,
			})
		end
		-- (Over the board's own edge, inside the clear margin round its words, just past its outline
		-- so no face lies flush with the board's: the frame never reaches whatever it's hung under.)
		local e = 0.03
		-- (frameEnds = false: a board whose ends run into posts gets only its top and bottom bars.)
		if p.frameEnds ~= false then
			bar(-(p.w / 2 - t / 2 + e), 0, t, p.h + 2 * e)
			bar(p.w / 2 - t / 2 + e, 0, t, p.h + 2 * e)
		end
		bar(0, p.h / 2 - t / 2 + e, p.w - 2 * t + 0.02, t)
		bar(0, -(p.h / 2 - t / 2 + e), p.w - 2 * t + 0.02, t)
	end
	for _, q in add do
		table.insert(pieces, q)
	end
	return pieces
end

-- A module's spot list with every spot's signs dressed (Kit.dressSigns) when its pieces are made.
function Kit.dressSpots(list: { any }): { any }
	for _, sp in list do
		if sp.pieces then
			Kit.dressSigns(sp.pieces)
		end
		local make = sp.make
		if make then
			sp.make = function(...)
				return Kit.dressSigns(make(...))
			end
		end
	end
	return list
end

-- A boat's wheelhouse you can see into: a base up to the sill, corner posts, a header and clear glass
-- all round, with a ship's wheel, screens, a chair and a chart table inside (cabin: a yacht's, with
-- cushions and a table instead). Real geometry, not client/WindowRooms: it's small, glazed all round,
-- and the Sunbird's sails with the ship. In the boat's own frame (u across, v along it, +v the bow),
-- its middle at (0, z). y0..top: its height; sill..head: the glass.
export type Wheelhouse = { z: number, w: number, d: number, y0: number, sill: number, head: number, top: number, c: string, solid: boolean?, cabin: boolean?, bars: number? }
function Kit.wheelhouse(o: Wheelhouse): { Piece }
	local out: { Piece } = {}
	local W, D, z = o.w, o.d, o.z
	local gh = o.head - o.sill
	local k = gh / 1.4
	local P = 0.35 * math.clamp(k, 0.7, 1.4) -- the corner posts
	local mid = (o.sill + o.head) / 2
	local function put(n: string, s: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, m: string, extra: { [string]: any }?)
		return box(out, n, s, u, y, z + v, w, h, d, c, m, extra or { lod = "fine" })
	end
	put("CabinBase", "Block", 0, (o.y0 + o.sill) / 2, 0, W, o.sill - o.y0, D, o.c, "SmoothPlastic", { lod = "near", solid = o.solid })
	put("CabinHead", "Block", 0, (o.head + o.top) / 2, 0, W, o.top - o.head, D, o.c, "SmoothPlastic", { lod = "near", solid = o.solid })
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			put("CabinPost", "Block", sx * (W - P) / 2, mid, sz * (D - P) / 2, P, gh, P, o.c, "SmoothPlastic", { lod = "near" })
		end
		put("CabinBar", "Block", sx * (W / 2 - 0.08), mid, 0, 0.16, gh, 0.2, o.c, "SmoothPlastic")
	end
	local bars = o.bars or 2
	for q = 1, bars do
		put("CabinBar", "Block", -W / 2 + q * W / (bars + 1), mid, D / 2 - 0.08, 0.2, gh, 0.16, o.c, "SmoothPlastic")
	end
	put("CabinGlass", "Block", 0, mid, 0, W - 0.2, gh, D - 0.2, "#a9cbd6", "Glass", { lod = "near", t = 0.75 })
	local f = o.sill
	put("CabinFloor", "Block", 0, f + 0.02, 0, W - 0.5, 0.04, D - 0.5, "#6e5038", "WoodPlanks", { lod = "near" })
	-- (Named for the rooms' ceiling light, so client/Reflections doesn't take it for a street lamp.)
	put("RoomLamp", "Block", 0, o.head - 0.04, 0, W * 0.25, 0.08, D * 0.2, "#fff3d6", "SmoothPlastic", { lod = "fine", lamp = "#ffd89a" })
	if o.cabin then
		for _, sx in { -1, 1 } do
			put("CabinSeat", "Block", sx * (W / 2 - 0.65), f + 0.14 * k, 0, 0.7, 0.28 * k, D - 1.4, "#2f5d7c", "Fabric")
			for q = -1, 1 do
				put("CabinCushion", "Block", sx * (W / 2 - 0.45), f + 0.5 * k, q * (D - 2.2) / 3, 0.22, 0.5 * k, (D - 2.2) / 3 - 0.15, if q == 0 then "#e9d8b4" else "#d9694a", "Fabric")
			end
		end
		put("CabinTable", "Block", 0, f + 0.42 * k, 0, W * 0.28, 0.08, D * 0.35, "#9a6b42", "Wood")
		put("CabinTableLeg", "Block", 0, f + 0.19 * k, 0, 0.14, 0.38 * k, 0.14, "#2f3337", "Metal")
		return out
	end
	-- The helm: a console under the front glass with two lit screens, the ship's wheel at it.
	local cz = D / 2 - 0.85
	put("HelmDesk", "Block", 0, f + 0.16 * k, cz, W - 1.1, 0.32 * k, 0.8, "#3a4a55", "SmoothPlastic")
	for _, sx in { -1, 1 } do
		put("HelmScreen", "Block", sx * (W * 0.27), f + 0.52 * k, cz, 0.95 * k, 0.42 * k, 0.12, "#8fd0dd", "SmoothPlastic", { lod = "fine", lamp = "#7fd0e0" })
	end
	local wz, wy = cz - 0.62, f + 0.6 * k
	for q = 0, 3 do
		put("HelmWheel", "Block", 0, wy, wz, 1.05 * k, 0.09 * k, 0.09, "#9a6b42", "Wood", { lod = "fine", rz = q * math.pi / 4 })
	end
	put("HelmHub", "Cylinder", 0, wy, wz, 0.12, 0.7 * k, 0.7 * k, "#7a5030", "Wood", { lod = "fine", ry = math.pi / 2 })
	put("HelmCap", "Cylinder", 0, wy, wz, 0.18, 0.22 * k, 0.22 * k, "#d9b24a", "Metal", { lod = "fine", ry = math.pi / 2 })
	-- The captain's chair behind it, a chart table and a locker at the back.
	put("HelmSeat", "Block", 0, f + 0.22 * k, wz - 1.25, 0.9 * k, 0.16 * k, 0.8, "#24303a", "Fabric")
	put("HelmSeatBack", "Block", 0, f + 0.62 * k, wz - 1.6, 0.9 * k, 0.8 * k, 0.16, "#24303a", "Fabric")
	put("ChartTable", "Block", -W / 2 + 1.35, f + 0.3 * k, -D / 2 + 0.95, 1.8, 0.12 * k, 1.1, "#9a6b42", "Wood")
	put("Chart", "Block", -W / 2 + 1.35, f + 0.38 * k, -D / 2 + 0.95, 1.3, 0.04, 0.8, "#efe6c8", "SmoothPlastic")
	put("Locker", "Block", W / 2 - 1.15, f + 0.42 * k, -D / 2 + 0.75, 1.3, 0.84 * k, 0.7, "#b3261e", "Metal")
	return out
end

return Kit