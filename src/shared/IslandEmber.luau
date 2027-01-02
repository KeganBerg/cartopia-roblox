--!strict
-- Mount Ember (step 2 of the island plan): the switchback road from the Coast Road up the volcano's
-- side (shared/Island.EMBER_ROAD: its line, heights and the ground cut to it), its crash barriers and
-- hairpin chevrons, the car park under the crater rim with the viewing platform over the lava, the
-- Ember Observatory, and the lava tubes in the slopes. As spots for client/Farmland: { x, y, z, yaw,
-- pieces | make } whose pieces are in shared/FarmProps' shape, carrying their real heights (the
-- spots sit at y = SINK). Plain arithmetic, so the tests and the preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Island = shared("Island")
local Kit = shared("IslandKit")
local Eruption = shared("Eruption")
local Jump = shared("CraterJump")

local Ember = {}

type Piece = { [string]: any }
type Out = { Piece }

local SINK = 0.6
local HALF_PI = math.pi / 2
local ASPHALT = "#4a4d52"
local STEEL = "#b8bec4"
local WOOD = "#8a6a48"
local WOOD_DARK = "#5a4330"
local hash = Kit.hash

-- ---- The road -------------------------------------------------------------------------------------

local CHUNK = 20 -- road points per spot

-- Which sides of the road at point k fall away (want a barrier): -1 inland/uphill, 1 downhill.
local function dropSides(k: number): (boolean, boolean)
	local p = Island.EMBER_ROAD[k]
	local half = Island.emberHalf(k)
	local function low(side: number): boolean
		local x, z = p.x + p.nx * side * (half + 3.5), p.z + p.nz * side * (half + 3.5)
		return Island.sample(x, z).h < p.y - 1.2
	end
	return low(-1), low(1)
end

-- Is point k on a hairpin (or the spur's bend)?
local function onBend(k: number): boolean
	local leg = Island.EMBER_ROAD[k].leg
	return leg % 1 ~= 0
end

-- Does it turn enough at point k to be laid and painted like a bend? (Where the top leg eases in and out of
-- the run's straight, too.)
local function curving(k: number): boolean
	local pts = Island.EMBER_ROAD
	if onBend(k) then
		return true
	end
	if k < 2 or Island.emberHalf(k) == Island.EMBER.half and pts[k].leg < Island.EMBER.legs then
		return false
	end
	local a, b = pts[k - 1], pts[math.min(k + 1, #pts)]
	return a.tx * b.tx + a.tz * b.tz < 0.992
end

-- Point k's left: square to the road, the same side all the way along (its nx, nz point downhill,
-- which swaps sides round a hairpin).
local function leftOf(k: number): (number, number)
	local p = Island.EMBER_ROAD[k]
	return p.tz, -p.tx
end

-- Which side (of leftOf) is a bend's outside at point k: away from the way the road turns.
local function outsideOf(k: number): number
	local pts = Island.EMBER_ROAD
	local a, b = pts[math.max(1, k - 1)], pts[math.min(#pts, k + 1)]
	local lx, lz = leftOf(k)
	local dot = lx * (b.tx - a.tx) + lz * (b.tz - a.tz)
	return if dot > 0 then -1 else 1
end

-- The road's middle, t of the way from point k to the next, along its curve (not the straight line
-- between them), and its left there.
local function along(k: number, t: number): (number, number, number, number, number)
	local a, b = Island.EMBER_ROAD[k], Island.EMBER_ROAD[k + 1]
	if t <= 0 or t >= 1 then
		local p = if t <= 0 then a else b
		return p.x, p.y, p.z, leftOf(if t <= 0 then k else k + 1)
	end
	local m = math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
	local t2, t3 = t * t, t * t * t
	local h1, h2, h3, h4 = 2 * t3 - 3 * t2 + 1, t3 - 2 * t2 + t, 3 * t2 - 2 * t3, t3 - t2
	local d1, d2, d3, d4 = 6 * t2 - 6 * t, 3 * t2 - 4 * t + 1, 6 * t - 6 * t2, 3 * t2 - 2 * t
	local tx = d1 * a.x + d2 * m * a.tx + d3 * b.x + d4 * m * b.tx
	local tz = d1 * a.z + d2 * m * a.tz + d3 * b.z + d4 * m * b.tz
	local tm = math.sqrt(tx * tx + tz * tz)
	return h1 * a.x + h2 * m * a.tx + h3 * b.x + h4 * m * b.tx, a.y + (b.y - a.y) * t, h1 * a.z + h2 * m * a.tz + h3 * b.z + h4 * m * b.tz, tz / tm, -tx / tm
end

-- A three-cornered piece of road with its top on a, b and c exactly: two wedges on their sides, back to
-- back along the longest edge.
local GROW = 0.01 -- studs it's let out all round, so no light shows between two
local function slab3(out: Out, a: { number }, b: { number }, c: { number }, lod: string, name: string?, colour: string?, material: string?)
	local function sub(p: { number }, q: { number }): { number }
		return { p[1] - q[1], p[2] - q[2], p[3] - q[3] }
	end
	local function dot(p: { number }, q: { number }): number
		return p[1] * q[1] + p[2] * q[2] + p[3] * q[3]
	end
	-- (b to c the longest.)
	local ab, bc, ca = dot(sub(a, b), sub(a, b)), dot(sub(b, c), sub(b, c)), dot(sub(c, a), sub(c, a))
	if ab > bc and ab >= ca then
		a, b, c = c, a, b
	elseif ca > bc and ca > ab then
		a, b, c = b, c, a
	end
	local long = sub(c, b)
	local size = math.sqrt(dot(long, long))
	local Z = { long[1] / size, long[2] / size, long[3] / size }
	local foot = dot(sub(a, b), Z)
	local up = { a[1] - b[1] - Z[1] * foot, a[2] - b[2] - Z[2] * foot, a[3] - b[3] - Z[3] * foot }
	local tall = math.sqrt(dot(up, up))
	local Y = { up[1] / tall, up[2] / tall, up[3] / tall }
	for side = 1, 2 do
		-- Each half: its upright edge on the line from a square to b-c, sloping away to b or to c.
		local w = if side == 1 then foot else size - foot
		local e = if side == 1 then 1 else -1
		local z = { Z[1] * e, Z[2] * e, Z[3] * e }
		local x = { Y[2] * z[3] - Y[3] * z[2], Y[3] * z[1] - Y[1] * z[3], Y[1] * z[2] - Y[2] * z[1] }
		local down = if x[2] > 0 then -1 else 1
		local corner = if side == 1 then b else c
		-- (Let out by GROW along all three edges, so grown about the middle of the circle inside it.)
		local r = (w + tall - math.sqrt(w * w + tall * tall)) / 2
		-- (A thin one's sharp end no more than a hair further: it would stick out past the road's edge.)
		local k = 1 + math.min(GROW / r, 0.12 / math.max(w, tall))
		local oy, oz = (k - 1) * (tall / 2 - r), (k - 1) * (r - w / 2)
		local function mid(i: number): number
			return corner[i] + z[i] * (w / 2 + oz) + Y[i] * (tall / 2 + oy) + x[i] * down * Island.SLAB / 2
		end
		local p = Kit.box(out, name or "Asphalt", "Wedge", mid(1), mid(2), mid(3), Island.SLAB, tall * k, w * k, colour or ASPHALT, material or "Asphalt", { solid = lod ~= "mid", road = true, lod = lod })
		Kit.orient(p, x, Y, z)
	end
end
Ember.slab3 = slab3

local BENDS = 3 -- pieces of painted line and rail from one point to the next round a bend
local ACROSS = { 11, 8.7, 5.6, 1.5, -4, -11 } -- a bend's strips: their edges, from its inside
-- The surface: every piece has its corners on the next one's, so it's one skin with no cracks and no steps.
-- (Flat slabs laid end to end opened dark wedges round every bend, whatever they lapped. Kegan, 2027-01-02.)
local function roadChunk(k0: number, k1: number): Out
	local out: Out = {}
	local pts = Island.EMBER_ROAD
	local n = #pts
	local half = Island.EMBER.half
	local function edge(k: number, t: number, o: number): { number }
		local x, y, z, lx, lz = along(k, t)
		-- (The spur starts at the Coast Road's edge, a hair under its top.)
		return { x + lx * o, if k == 1 and t == 0 then y - 0.03 else y, z + lz * o }
	end
	-- (Its edge on one side, pulled in by `by`, as wide as it is there.)
	local function rim(k: number, t: number, side: number, by: number): { number }
		local h = Island.emberHalf(k)
		return edge(k, t, side * (h + (Island.emberHalf(math.min(k + 1, n)) - h) * t - by))
	end
	local function quad(a: { number }, b: { number }, c: { number }, d: { number }, lod: string)
		slab3(out, a, b, c, lod)
		slab3(out, a, c, d, lod)
	end
	local last = math.min(k1, n - 1)
	local k = k0
	while k <= last do
		local a, b = pts[k], pts[k + 1]
		local c = pts[k + 2]
		if curving(k) or curving(k + 1) then
			-- (A climbing bend is steeper the nearer its inside: in strips, narrow there and wider outside, no two
			-- pieces side by side lie more than three degrees apart. From far off one strip does.)
			local inside = -outsideOf(if curving(k) then k else k + 1)
			-- (As wide as it is there.)
			local w0, w1 = Island.emberHalf(k) / half, Island.emberHalf(k + 1) / half
			for i = 0, 1 do
				local t0, t1 = i / 2, (i + 1) / 2
				local m0, m1 = w0 + (w1 - w0) * t0, w0 + (w1 - w0) * t1
				for n = 2, #ACROSS do
					local o0, o1 = ACROSS[n - 1] * inside, ACROSS[n] * inside
					quad(edge(k, t0, o0 * m0), edge(k, t0, o1 * m0), edge(k, t1, o1 * m1), edge(k, t1, o0 * m1), "near")
				end
				quad(edge(k, t0, -half * m0), edge(k, t0, half * m0), edge(k, t1, half * m1), edge(k, t1, -half * m1), "mid")
			end
			k += 1
		elseif k > 1 and k < last and c and not curving(k + 2) and a.tx * c.tx + a.tz * c.tz > 0.998 and math.abs(a.y + c.y - 2 * b.y) < 0.02 and Island.emberHalf(k + 2) == half then
			-- (Near enough straight: two at a time.)
			quad(rim(k, 0, -1, 0), rim(k, 0, 1, 0), rim(k + 1, 1, 1, 0), rim(k + 1, 1, -1, 0), "both")
			k += 2
		else
			quad(rim(k, 0, -1, 0), rim(k, 0, 1, 0), rim(k, 1, 1, 0), rim(k, 1, -1, 0), "both")
			k += 1
		end
	end
	local function line(name: string, p: { number }, q: { number }, w: number, c: string)
		local dx, dy, dz = q[1] - p[1], q[2] - p[2], q[3] - p[3]
		local flat = math.sqrt(dx * dx + dz * dz)
		table.insert(out, { n = name, s = "Block", u = (p[1] + q[1]) / 2, y = (p[2] + q[2]) / 2 + 0.035, v = (p[3] + q[3]) / 2, w = w, h = 0.06, d = math.sqrt(flat * flat + dy * dy) + 0.05, ry = math.atan2(dx, dz), rx = -math.atan2(dy, flat), c = c, m = "SmoothPlastic", lod = "both" })
	end
	-- (How far in from the edge its line runs: out nearer it where the road's wide.)
	local function lineIn(k: number, t: number): number
		local wider = Island.emberHalf(k) * (1 - t) + Island.emberHalf(k + 1) * t - half
		return 1.2 - 0.8 * wider / Island.EMBER_WIDER
	end
	for k = math.max(3, k0), last do
		local bend = onBend(k) or onBend(k + 1)
		local parts = if bend or curving(k) or curving(k + 1) then BENDS else 1
		for i = 0, parts - 1 do
			for _, side in { -1, 1 } do
				line("EdgeLine", rim(k, i / parts, side, lineIn(k, i / parts)), rim(k, (i + 1) / parts, side, lineIn(k, (i + 1) / parts)), 0.45, "#f2f2ee")
			end
			-- The middle line: solid yellow round the bends (no overtaking), dashed on the legs, none through
			-- the run's start boxes.
			if bend then
				line("MiddleLine", edge(k, i / parts, 0), edge(k, (i + 1) / parts, 0), 0.4, "#f2c230")
			elseif i == 0 and k % 2 == 0 and not Eruption.onGrid(pts[#pts].s - pts[k].s - Eruption.LINE) then
				line("MiddleLine", edge(k, 0.2, 0), edge(k, 0.8, 0), 0.4, "#f2c230")
			end
		end
	end
	-- Crash barriers where the ground falls away: a post every other point, two-rail steel beam.
	for k = math.max(3, k0), math.min(k1, n - 2) do
		local lo, hi = dropSides(k)
		local p, q = pts[k], pts[k + 1]
		local plx, plz = leftOf(k)
		local qlx, qlz = leftOf(k + 1)
		-- (dropSides' sides are along nx; turn them to leftOf's. A bend's outside always gets one.)
		local flip = if plx * p.nx + plz * p.nz >= 0 then 1 else -1
		local bend = onBend(k) and onBend(k + 1)
		local out1 = if bend then outsideOf(k) else 0
		for _, side in { -1, 1 } do
			local nside = side * flip
			local wants = (nside == -1 and lo) or (nside == 1 and hi)
			if bend then
				wants = side == out1
			end
			if wants then
				local pnx, pnz, qnx, qnz = plx, plz, qlx, qlz
				local o, o2 = Island.emberHalf(k) + 1.4, Island.emberHalf(k + 1) + 1.4
				local ax, az = p.x + pnx * side * o, p.z + pnz * side * o
				local bx, bz = q.x + qnx * side * o2, q.z + qnz * side * o2
				-- (Nor where the crater jump's far track comes down onto the road.)
				local foot = Jump.DOWN[#Jump.DOWN - 2]
				if math.abs(p.y - foot.y) < 8 and ((ax + bx) / 2 - foot.x) ^ 2 + ((az + bz) / 2 - foot.z) ^ 2 < 144 then
					continue
				end
				-- (None across an old lava flow: a way down past the bend, shared/Eruption.)
				if Eruption.inWay((ax + bx) / 2, (az + bz) / 2, 1.5) then
					continue
				end
				if k % 2 == 0 then
					Kit.post(out, "BarrierPost", ax, p.y - 1.5, az, 4.3, 0.45, "#8d949a", "Metal", { lod = "near", solid = true })
					Kit.box(out, "BarrierBlock", "Block", ax - pnx * side * 0.35, p.y + 2.2, az - pnz * side * 0.35, 0.3, 0.6, 0.5, "#8d949a", "Metal", { lod = "fine", ry = math.atan2(p.tx, p.tz) })
				end
				-- (Round a bend it follows the curve, as the road does.)
				local parts = if bend then BENDS else 1
				for i = 0, parts - 1 do
					local a, b = rim(k, i / parts, side, -0.85), rim(k, (i + 1) / parts, side, -0.85)
					local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
					local flat = math.sqrt(dx * dx + dz * dz)
					local ry, rx, len = math.atan2(dx, dz), -math.atan2(dy, flat), math.sqrt(flat * flat + dy * dy) + 0.1
					local mx, my, mz = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, (a[3] + b[3]) / 2
					table.insert(out, { n = "BarrierRail", s = "Block", u = mx, y = my + 2.2, v = mz, w = 0.18, h = 0.55, d = len, ry = ry, rx = rx, c = STEEL, m = "DiamondPlate", lod = "near", solid = true })
					table.insert(out, { n = "BarrierRail", s = "Block", u = mx, y = my + 1.55, v = mz, w = 0.18, h = 0.55, d = len, ry = ry, rx = rx, c = STEEL, m = "DiamondPlate", lod = "fine" })
				end
				-- A reflector on every fourth post.
				if k % 8 == 0 then
					Kit.box(out, "BarrierReflector", "Block", ax - pnx * side * 0.67, p.y + 2.3, az - pnz * side * 0.67, 0.08, 0.3, 0.5, "#ff8f00", "Neon", { lod = "fine", ry = math.atan2(p.tx, p.tz), lamp = "#ffb74d" })
				end
			end
		end
	end
	return out
end

-- The chevron boards round each hairpin's outside, pointing the way the road turns.
local function chevrons(out: Out)
	local pts = Island.EMBER_ROAD
	local half = Island.EMBER.half
	local first: { [number]: number } = {}
	local count: { [number]: number } = {}
	for k, p in pts do
		if p.leg % 1 ~= 0 and p.leg > 1 then
			first[p.leg] = first[p.leg] or k
			count[p.leg] = (count[p.leg] or 0) + 1
		end
	end
	for leg, k0 in first do
		local nk = count[leg]
		for _, f in { 0.2, 0.5, 0.8 } do
			local k = k0 + math.floor(f * (nk - 1) + 0.5)
			local p = pts[k]
			-- The hairpin's outside: away from its middle, which lies across the road from the
			-- turning side. (The turn's middle: the point half a hairpin across.)
			local mid = pts[k0 + nk // 2]
			local other = pts[k0 + nk - 1]
			local cx, cz = (pts[k0].x + other.x) / 2, (pts[k0].z + other.z) / 2
			local ox, oz = p.x - cx, p.z - cz
			local m = math.sqrt(ox * ox + oz * oz)
			ox, oz = ox / m, oz / m
			local d = half + 4.2
			local bx, bz = p.x + ox * d, p.z + oz * d
			local g = Island.sample(bx, bz).h
			local foot = math.min(g, p.y) - 0.8
			local top = p.y + 4.4
			Kit.post(out, "ChevronPost", bx, foot, bz, top - foot - 1.2, 0.35, "#5f6368", "Metal", { lod = "near" })
			-- The board faces the hairpin's middle (its front, -v, toward it).
			local ry = math.atan2(ox, oz)
			-- Seen from the middle looking out, the travel at the apex runs to the viewer's right or left.
			local rx_, rz_ = oz, -ox -- (viewer's right when looking along +o)
			local right = (mid.tx * rx_ + mid.tz * rz_) > 0
			local b = Kit.box(out, "ChevronBoard", "Block", bx, top, bz, 3.6, 2.6, 0.2, "#111111", "SmoothPlastic", { lod = "near", ry = ry })
			b.text, b.tc, b.ts, b.font, b.both = if right then ">>" else "<<", "#ffcc00", "none", "LuckiestGuy", false
			Kit.box(out, "ChevronBack", "Block", bx + ox * 0.15, top, bz + oz * 0.15, 3.8, 2.8, 0.1, "#ffcc00", "SmoothPlastic", { lod = "fine", ry = ry })
		end
	end
end

-- ---- The way in: the sign at the Coast Road ---------------------------------------------------

local function entrance(out: Out)
	local pts = Island.EMBER_ROAD
	local p = pts[3]
	local half = Island.EMBER.half
	-- Beside the spur's first stretch, on its left as you turn in, facing the Coast Road.
	local sx, sz = p.x - p.nx * (half + 9.5), p.z - p.nz * (half + 9.5)
	-- (nx points downhill / away from the volcano: on the spur that's sideways; pick the side
	-- clear of the Coast Road's verge.)
	local g = Island.sample(sx, sz).h
	local ry = math.atan2(p.tx, p.tz)
	local su, sv = math.cos(ry), -math.sin(ry) -- along the board
	for _, e in { -6.1, 6.1 } do -- (just past the board's ends, clear of its words)
		Kit.post(out, "SignPost", sx + su * e, g - 1, sz + sv * e, 11, 0.9, WOOD_DARK, "Wood", { lod = "both", solid = true })
	end
	local b = Kit.box(out, "EmberSign", "Block", sx, g + 7.6, sz, 11, 3.2, 0.5, "#f1dfb8", "Wood", { lod = "both", ry = ry })
	b.text, b.tc, b.ts, b.font, b.both = "MOUNT EMBER", "#7a2e12", "none", "LuckiestGuy", false
	local s2 = Kit.box(out, "EmberSignSub", "Block", sx, g + 5, sz, 8.4, 1.8, 0.4, "#c0441c", "Wood", { lod = "near", ry = ry })
	s2.text, s2.tc, s2.ts, s2.font, s2.both = "CRATER RIM ^", "#fff3e0", "none", "LuckiestGuy", false
	Kit.box(out, "EmberSignCap", "Block", sx, g + 9.5, sz, 13.8, 0.5, 1, WOOD_DARK, "Wood", { lod = "near", ry = ry })
	-- A pair of lava-rock cairns either side of the turn.
	for _, side in { -1, 1 } do
		local q = pts[2]
		local cx, cz = q.x + q.nx * side * (half + 4), q.z + q.nz * side * (half + 4)
		local cg = Island.sample(cx, cz).h
		for i = 0, 2 do
			local r = 2.4 - i * 0.6
			Kit.box(out, "CairnStone", "Block", cx, cg + 0.3 + i * 1.3, cz, r * 2, 1.4, r * 1.8, ({ "#3d3734", "#4a4440", "#2f2a28" })[i + 1], "Basalt", { lod = "near", ry = i * 0.7 + side })
		end
		Kit.torch(out, cx, cg + 3.6, cz)
	end
end

-- ---- The car park, the viewing platform and the observatory ----------------------------------

-- In the car park's frame (u across, + toward the crater; v along, + on past the road's end).
local function parkPieces(): Out
	local out: Out = {}
	local P = Island.EMBER_PARK
	local y = P.y
	local L, Wd = P.len, P.wide
	-- The pad.
	Kit.box(out, "ParkAsphalt", "Block", 0, y - Island.SLAB / 2, 0, Wd, Island.SLAB, L, ASPHALT, "Asphalt", { lod = "both", solid = true, road = true })
	-- Kerbs round three sides (the road comes in at v = -L/2), stone.
	Kit.box(out, "ParkKerb", "Block", -Wd / 2 - 0.5, y + 0.2, 0, 1, 1.4, L + 2, "#9e9a94", "Concrete", { lod = "near", solid = true })
	Kit.box(out, "ParkKerb", "Block", Wd / 2 + 0.5, y + 0.2, 0, 1, 1.4, L + 2, "#9e9a94", "Concrete", { lod = "near", solid = true })
	-- (Open at its far end where the crater jump's track goes out: shared/IslandJump, u 5 and 9 each side.)
	for _, e in { { -Wd / 2, -4.6 }, { 14.6, Wd / 2 } } do
		Kit.box(out, "ParkKerb", "Block", (e[1] + e[2]) / 2, y + 0.2, L / 2 + 0.5, e[2] - e[1], 1.4, 1, "#9e9a94", "Concrete", { lod = "near", solid = true })
	end
	-- Parking bays along the downhill side (nose in), white lines.
	for i = 0, 6 do
		local v = -L / 2 + 14 + i * 7
		Kit.box(out, "BayLine", "Block", -Wd / 2 + 6, y + 0.03, v, 11, 0.06, 0.35, "#f2f2ee", "SmoothPlastic", { lod = "near" })
	end
	-- Wheel stops.
	for i = 0, 5 do
		local v = -L / 2 + 17.5 + i * 7
		Kit.box(out, "WheelStop", "Block", -Wd / 2 + 1.4, y + 0.25, v, 0.6, 0.5, 4.2, "#d8d4cc", "Concrete", { lod = "fine" })
	end
	-- Lamps on the downhill kerb, a bin and a bench at the far end.
	for _, v in { -L / 2 + 10, L / 2 - 10 } do
		Kit.lamp(out, -Wd / 2 - 0.5, y + 0.9, v, HALF_PI)
	end
	Kit.bench(out, -14, y, L / 2 - 2.6, math.pi)
	Kit.bench(out, -7.6, y, L / 2 - 2.6, math.pi)
	Kit.post(out, "BinPost", 16.4, y, L / 2 - 2.2, 2.6, 0.25, "#3a3a3a", "Metal", { lod = "fine" })
	Kit.box(out, "Bin", "Cylinder", 16.4, y + 2.2, L / 2 - 2.2, 2.4, 1.5, 1.5, "#2e7d32", "Metal", { lod = "near", rz = HALF_PI })
	Kit.box(out, "BinLid", "Cylinder", 16.4, y + 3.5, L / 2 - 2.2, 0.25, 1.7, 1.7, "#1b5e20", "Metal", { lod = "fine", rz = HALF_PI })
	-- Picnic tables on the crater side of the pad, lava-rock bollards along its uphill kerb.
	for i, v in { -18, -6 } do
		local tu = Wd / 2 - 7
		Kit.box(out, "PicnicTop", "Block", tu, y + 2.7, v, 3, 0.3, 6, "#a0703f", "WoodPlanks", { lod = "near", solid = true })
		for _, e in { -1, 1 } do
			Kit.box(out, "PicnicSeat", "Block", tu + e * 2.4, y + 1.6, v, 1.1, 0.25, 6, "#a0703f", "WoodPlanks", { lod = "near" })
			for _, f in { -2.2, 2.2 } do
				local leg = Kit.box(out, "PicnicLeg", "Block", tu + e * 1.1, y + 1.3, v + f, 0.3, 2.9, 0.3, "#7a5530", "Wood", { lod = "fine" })
				leg.rz = -e * 0.55
			end
			Kit.box(out, "PicnicRail", "Block", tu, y + 1.45, v + e * 2.2, 5.2, 0.3, 0.3, "#7a5530", "Wood", { lod = "fine" })
		end
		local _ = i
	end
	for i = 0, 7 do
		local v = L / 2 - 6 - i * 7.5
		if math.abs(v) > 15 then
			local s = 1.6 + 0.6 * hash(i, 91)
			local b = Kit.box(out, "LavaBollard", "Block", Wd / 2 - 1.4, y + s * 0.45, v, s, s * 0.9, s * 1.1, ({ "#3d3734", "#2f2a28", "#4a4440" })[i % 3 + 1], "Basalt", { lod = "near", solid = true })
			b.ry = i * 0.9
		end
	end
	-- An information board by the steps up to the platform: a little roofed frame with the volcano
	-- on it.
	do
		local iu, iv = Wd / 2 - 3, 17
		for _, e in { -1.8, 1.8 } do
			Kit.post(out, "InfoPost", iu, y, iv + e, 5.6, 0.4, WOOD_DARK, "Wood", { lod = "near" })
		end
		local b = Kit.box(out, "InfoBoard", "Block", iu, y + 3.6, iv, 3.6, 2.6, 0.25, "#f1dfb8", "Wood", { lod = "near", ry = -HALF_PI })
		b.text, b.tc, b.ts, b.font, b.both = "🌋", "#c0441c", "none", "LuckiestGuy", true
		local roofP = Kit.box(out, "InfoRoof", "Block", iu, y + 5.8, iv, 1.6, 0.25, 4.6, "#7a2e12", "WoodPlanks", { lod = "near" })
		roofP.rz = 0.3
	end
	-- The viewing platform out over the crater: a deck on legs, a rail round it, binoculars and a sign.
	do
		local u0, u1 = Wd / 2 + 1, Wd / 2 + 13
		local v0, v1 = -14, 14
		local top = y + 0.9
		local cu, cv = (u0 + u1) / 2, (v0 + v1) / 2
		Kit.box(out, "PlatformDeck", "Block", cu, top - 0.35, cv, u1 - u0, 0.7, v1 - v0, "#6b4f36", "WoodPlanks", { lod = "both", solid = true })
		Kit.box(out, "PlatformEdge", "Block", cu, top - 0.85, cv, u1 - u0 + 0.6, 0.4, v1 - v0 + 0.6, "#4a3726", "Wood", { lod = "near" })
		local P2 = Island.EMBER_PARK
		local c, sn = math.cos(P2.yaw), math.sin(P2.yaw)
		local function ground(u: number, v: number): number
			return Island.sample(P2.x + u * c + v * sn, P2.z - u * sn + v * c).h
		end
		for _, u in { u0 + 1, (u0 + u1) / 2, u1 - 1 } do
			for _, v in { v0 + 1, 0, v1 - 1 } do
				local g = ground(u, v) - 1
				if g < top - 1.6 then
					Kit.post(out, "PlatformLeg", u, g, v, top - 1.05 - g, 0.9, "#3d3734", "Concrete", { lod = "near", solid = true })
				end
			end
		end
		-- Railing: posts and two rails on the three outer sides.
		local function railRun(a: { number }, b: { number })
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local len = math.sqrt(dx * dx + dz * dz)
			local n = math.max(1, math.floor(len / 4 + 0.5))
			for i = 0, n do
				local t = i / n
				Kit.post(out, "RailPost", a[1] + dx * t, top, a[2] + dz * t, 3.6, 0.3, "#2b2f33", "Metal", { lod = "near" })
			end
			Kit.span(out, "RailTop", "Block", { a[1], top + 3.5, a[2] }, { b[1], top + 3.5, b[2] }, 0.35, 0.3, "#2b2f33", "Metal", { lod = "near", solid = true })
			Kit.span(out, "RailMid", "Block", { a[1], top + 1.8, a[2] }, { b[1], top + 1.8, b[2] }, 0.2, 0.2, "#2b2f33", "Metal", { lod = "fine" })
		end
		railRun({ u0 + 0.3, v0 + 0.3 }, { u1 - 0.3, v0 + 0.3 })
		railRun({ u1 - 0.3, v0 + 0.3 }, { u1 - 0.3, v1 - 0.3 })
		railRun({ u1 - 0.3, v1 - 0.3 }, { u0 + 0.3, v1 - 0.3 })
		-- Coin binoculars at the rail.
		for _, v in { -6, 6 } do
			local bu = u1 - 1.8
			Kit.post(out, "ScopePost", bu, top, v, 3.6, 0.5, "#c0441c", "Metal", { lod = "near" })
			local body = Kit.box(out, "ScopeBody", "Block", bu, top + 4.1, v, 1.6, 1.1, 1.2, "#c0441c", "Metal", { lod = "near", ry = HALF_PI })
			body.rx = -0.25
			for _, e in { -0.35, 0.35 } do
				Kit.box(out, "ScopeLens", "Cylinder", bu + 0.9, top + 4.25, v + e, 0.4, 0.5, 0.5, "#1b1f22", "Glass", { lod = "fine" })
			end
		end
		-- The sign facing the car park (front, -v, toward -u).
		local sg = Kit.box(out, "RimSign", "Block", u0 + 0.6, top + 5.6, 0, 9, 2.6, 0.4, "#2b2f33", "Metal", { lod = "near", ry = -HALF_PI })
		sg.text, sg.tc, sg.ts, sg.font, sg.both = "CRATER RIM", "#ffb74d", "none", "LuckiestGuy", true
		for _, v in { -4, 4 } do
			Kit.post(out, "RimSignPost", u0 + 0.6, top, v, 4.4, 0.3, "#2b2f33", "Metal", { lod = "near" })
		end
		-- A warning board on the rail.
		local wb = Kit.box(out, "WarnBoard", "Block", u1 - 0.1, top + 2.6, -11, 2.6, 1.6, 0.15, "#ffcc00", "SmoothPlastic", { lod = "fine" })
		wb.text, wb.tc, wb.ts, wb.font = "HOT!", "#b71c1c", "none", "LuckiestGuy"
		wb.ry = HALF_PI
	end
	-- The Ember Observatory at the far downhill corner: a white lab with a dome, dishes, a weather mast,
	-- solar panels and a seismometer.
	do
		local ou, ov = -Wd / 2 + 9, L / 2 - 11
		local w, d, H = 13, 12, 9
		local base = y
		Kit.box(out, "LabFloor", "Block", ou, base + 0.3, ov, w + 1, 0.6, d + 1, "#9e9a94", "Concrete", { lod = "near", solid = true })
		-- Walls: back, sides; the front (+u, facing the car park) has a door and a window.
		Kit.box(out, "LabWall", "Block", ou - w / 2 + 0.3, base + 0.6 + H / 2, ov, 0.6, H, d, "#f4f4f0", "Concrete", { lod = "both", solid = true })
		for _, e in { -1, 1 } do
			Kit.box(out, "LabWall", "Block", ou, base + 0.6 + H / 2, ov + e * (d / 2 - 0.3), w - 1.2, H, 0.6, "#f4f4f0", "Concrete", { lod = "both", solid = true })
			-- Side windows.
			Kit.box(out, "LabWindow", "Block", ou - 1, base + 5.4, ov + e * (d / 2 - 0.05), 4, 2.4, 0.2, "#7fb3c8", "Glass", { lod = "near", t = 0.2 })
			Kit.box(out, "LabWindowFrame", "Block", ou - 1, base + 5.4, ov + e * (d / 2 + 0.02), 4.5, 2.9, 0.15, "#2b2f33", "Metal", { lod = "fine" })
		end
		local fu = ou + w / 2 - 0.3
		Kit.box(out, "LabWall", "Block", fu, base + 0.6 + H / 2, ov - d / 4 - 1.1, 0.6, H, d / 2 - 2.2, "#f4f4f0", "Concrete", { lod = "both", solid = true })
		Kit.box(out, "LabWall", "Block", fu, base + 0.6 + H / 2, ov + d / 4 + 1.1, 0.6, H, d / 2 - 2.2, "#f4f4f0", "Concrete", { lod = "both", solid = true })
		Kit.box(out, "LabWall", "Block", fu, base + 0.6 + 8.1, ov, 0.6, 1.8, 4.4, "#f4f4f0", "Concrete", { lod = "both" })
		Kit.box(out, "LabDoor", "Block", fu - 0.1, base + 0.6 + 3.6, ov - 1.1, 0.2, 7.2, 2.2, "#c0441c", "Metal", { lod = "near" })
		Kit.box(out, "LabInside", "Block", fu - 0.5, base + 0.6 + 3.6, ov + 1.05, 0.1, 7.2, 2, "#1f2326", "SmoothPlastic", { lod = "near" })
		Kit.box(out, "LabDoorFrame", "Block", fu + 0.1, base + 0.6 + 7.4, ov, 0.4, 0.4, 4.8, "#2b2f33", "Metal", { lod = "fine" })
		-- The roof slab, a parapet, the dome.
		local roof = base + 0.6 + H
		Kit.box(out, "LabRoof", "Block", ou, roof + 0.3, ov, w + 0.6, 0.6, d + 0.6, "#d8d4cc", "Concrete", { lod = "both" })
		Kit.box(out, "LabDomeDrum", "Cylinder", ou - 1.5, roof + 1.6, ov, 2, 7.4, 7.4, "#e8e8e4", "Metal", { lod = "both", rz = HALF_PI })
		Kit.box(out, "LabDome", "Ball", ou - 1.5, roof + 2.6, ov, 7.2, 7.2, 7.2, "#f4f4f0", "Metal", { lod = "both" })
		Kit.box(out, "LabDomeSlit", "Block", ou + 0.9, roof + 4.6, ov, 1.6, 4, 1.2, "#1f2326", "Metal", { lod = "near", rz = -0.6 })
		-- The sign over the door.
		local sg = Kit.box(out, "LabSign", "Block", fu + 0.4, roof - 1.1, ov, 9.5, 1.5, 0.3, "#1f4e79", "Metal", { lod = "near" })
		sg.text, sg.tc, sg.ts, sg.font, sg.ry = "OBSERVATORY", "#ffffff", "none", "LuckiestGuy", -HALF_PI
		-- A dish on a mast beside it.
		do
			local du, dv = ou - 1, ov - d / 2 - 4.5
			Kit.post(out, "DishMast", du, base, dv, 7, 0.6, "#9aa0a6", "Metal", { lod = "near", solid = true })
			Kit.rod(out, "DishMount", { du, base + 6.8, dv }, { du + 0.6, base + 8, dv }, 0.45, "#9aa0a6", "Metal", { lod = "near" })
			local dish = Kit.box(out, "Dish", "Cylinder", du + 0.6, base + 8, dv, 0.5, 5.2, 5.2, "#f4f4f0", "Metal", { lod = "near" })
			dish.rz = 0.5
			Kit.box(out, "DishFeed", "Block", du + 2, base + 8.9, dv, 0.25, 0.25, 0.25, "#2b2f33", "Metal", { lod = "fine" })
			Kit.rod(out, "DishArm", { du + 0.9, base + 8.2, dv }, { du + 2, base + 8.9, dv }, 0.15, "#2b2f33", "Metal", { lod = "fine" })
		end
		-- The weather mast with its wind cups and a vane.
		do
			local mu, mv = ou - w / 2 - 2.5, ov + 3
			Kit.post(out, "WeatherMast", mu, base, mv, 14, 0.35, "#9aa0a6", "Metal", { lod = "near" })
			Kit.box(out, "CupArm", "Block", mu, base + 14.1, mv, 2.4, 0.15, 0.15, "#2b2f33", "Metal", { lod = "fine" })
			Kit.box(out, "CupArm", "Block", mu, base + 14.1, mv, 0.15, 0.15, 2.4, "#2b2f33", "Metal", { lod = "fine" })
			for _, o in { { 1.2, 0 }, { -1.2, 0 }, { 0, 1.2 }, { 0, -1.2 } } do
				Kit.box(out, "WindCup", "Ball", mu + o[1], base + 14.1, mv + o[2], 0.5, 0.5, 0.5, "#e8e8e4", "Metal", { lod = "fine" })
			end
			Kit.box(out, "Vane", "Block", mu, base + 13, mv, 0.1, 0.6, 2.2, "#c0441c", "Metal", { lod = "fine" })
		end
		-- Solar panels on a frame.
		for i = 0, 1 do
			local pv = ov - 2.5 + i * 5
			local pu = ou - w / 2 - 6
			Kit.post(out, "PanelLeg", pu - 1, base, pv, 2.2, 0.25, "#9aa0a6", "Metal", { lod = "fine" })
			Kit.post(out, "PanelLeg", pu + 1, base, pv, 3.4, 0.25, "#9aa0a6", "Metal", { lod = "fine" })
			local sp = Kit.box(out, "SolarPanel", "Block", pu, base + 3, pv, 3, 0.15, 4.4, "#1a3a6b", "Glass", { lod = "near" })
			sp.rz = 0.45
		end
		-- The seismometer: a little box on a plinth with a cable to the lab, a drum recorder.
		do
			local su, sv = ou + 2, ov - d / 2 - 3
			Kit.box(out, "SeismoPlinth", "Block", su, base + 0.5, sv, 2.4, 1, 2.4, "#6d6862", "Concrete", { lod = "near", solid = true })
			Kit.box(out, "Seismometer", "Block", su, base + 1.6, sv, 1.4, 1.2, 1.4, "#ffcc00", "Metal", { lod = "near" })
			Kit.box(out, "SeismoLight", "Block", su + 0.71, base + 1.8, sv, 0.05, 0.3, 0.3, "#76ff03", "Neon", { lod = "fine", lamp = "#76ff03" })
			Kit.span(out, "SeismoCable", "Block", { su, base + 0.15, sv + 1.2 }, { su, base + 0.15, ov - d / 2 }, 0.2, 0.2, "#1f1f1f", "Rubber", { lod = "fine" })
		end
	end
	return out
end

-- ---- The crater: the lava lake ----------------------------------------------------------------

local function lavaPieces(): Out
	local out: Out = {}
	local V = Island.VOLCANO
	local r = V.crater * 0.5
	local y = Island.natural(V.x + r, V.z) + 0.4
	-- The molten lake, a brighter heart, dark crust plates floating on it.
	Kit.box(out, "LavaLake", "Cylinder", 0, y, 0, 0.6, r * 2, r * 2, "#ff5a1f", "Neon", { lod = "both", rz = HALF_PI, lamp = "#ff7a2f", heat = true })
	Kit.box(out, "LavaHeart", "Cylinder", 0, y + 0.35, 0, 0.3, r * 0.9, r * 0.9, "#ffb03a", "Neon", { lod = "near", rz = HALF_PI })
	for i = 0, 13 do
		local a = i * 2.39996
		local d = r * (0.35 + 0.55 * hash(i, 71))
		local s = 3 + 5 * hash(i, 72)
		local p = Kit.box(out, "LavaCrust", "Block", math.cos(a) * d, y + 0.4, math.sin(a) * d, s, 0.4, s * (0.6 + 0.6 * hash(i, 73)), "#2a2422", "Basalt", { lod = "near" })
		p.ry = a
	end
	-- Rocks jutting out of the edge.
	for i = 0, 9 do
		local a = i * 0.628 + 0.3
		local d = r * 0.97
		local s = 4 + 4 * hash(i, 74)
		local p = Kit.box(out, "LavaRock", "Block", math.cos(a) * d, y + 0.6, math.sin(a) * d, s, s * 0.7, s * 0.9, "#3d3734", "Basalt", { lod = "near" })
		p.ry = a * 1.7
	end
	return out
end

-- ---- The lava tubes -----------------------------------------------------------------------------

-- Three dark cave mouths in the slope on the uphill side of the road (legs 2, 4 and 6).
local TUBE_LEGS = { 2, 4, 6 }
function Ember.tubes(): { { x: number, z: number, y: number, face: number } }
	local out = {}
	local pts = Island.EMBER_ROAD
	for _, leg in TUBE_LEGS do
		local ks = {}
		for k, p in pts do
			if p.leg == leg then
				table.insert(ks, k)
			end
		end
		local p = pts[ks[math.floor(#ks * 0.4) + 1]]
		local o = Island.EMBER.half + 9
		local x, z = p.x - p.nx * o, p.z - p.nz * o
		table.insert(out, { x = x, z = z, y = Island.sample(x, z).h, face = math.atan2(p.nx, p.nz) })
	end
	return out
end

local function tubePieces(t: { x: number, z: number, y: number, face: number }, i: number): Out
	local out: Out = {}
	local fu, fv = math.sin(t.face), math.cos(t.face) -- out of the cave, toward the road
	local su, sv = fv, -fu
	local y = t.y
	-- The dark mouth, set back into the slope. (Only up close, with its arch: alone from afar it was
	-- a black square on the volcano, and hung in the sky until the slope behind it was drawn.)
	local m = Kit.box(out, "TubeMouth", "Block", -fu * 1.5, y + 4, -fv * 1.5, 10, 8.5, 6, "#0b0a0a", "SmoothPlastic", { lod = "near" })
	m.ry = t.face
	-- Its arch of lava rock: blocks round the edge, a lintel slab on top.
	for k = 0, 8 do
		local a = k / 8 * math.pi
		local ru, ry_ = math.cos(a) * 6.2, math.sin(a) * 6.4
		local s = 2.6 + 1.6 * hash(i * 13 + k, 81)
		local p = Kit.box(out, "TubeRock", "Block", su * ru + fu * 0.6, y + 1 + ry_, sv * ru + fv * 0.6, s, s * 0.9, s * 1.1, ({ "#3d3734", "#2f2a28", "#4a4440" })[k % 3 + 1], "Basalt", { lod = "near" })
		p.ry = t.face + k * 0.4
		p.rz = (hash(i, k) - 0.5) * 0.6
	end
	-- Fallen rubble in front, a faint warm glow deep inside.
	for k = 0, 4 do
		local du, dv = (hash(i, k + 20) - 0.5) * 10, 3 + 4 * hash(i, k + 30)
		local s = 1 + 1.2 * hash(i, k + 40)
		local ru, rv = su * du + fu * dv, sv * du + fv * dv
		local g = Island.sample(t.x + ru, t.z + rv).h
		Kit.box(out, "TubeRubble", "Block", ru, g + s * 0.3, rv, s * 1.3, s, s, "#3d3734", "Basalt", { lod = "fine", ry = k })
	end
	Kit.box(out, "TubeGlow", "Ball", -fu * 4.2, y + 2, -fv * 4.2, 2, 2, 2, "#ff7a2f", "Neon", { lod = "near", t = 0.35, lamp = "#ff7a2f" })
	return out
end

-- ---- Spots ----------------------------------------------------------------------------------------

-- Every Mount Ember spot for client/Farmland.
function Ember.spots(): { { [string]: any } }
	local out = {}
	local pts = Island.EMBER_ROAD
	local n = #pts
	-- The road in chunks, each about its own middle.
	for k0 = 1, n - 1, CHUNK do
		local k1 = math.min(n - 1, k0 + CHUNK - 1)
		local mid = pts[math.floor((k0 + k1) / 2)]
		local a, b = k0, k1
		table.insert(out, {
			x = mid.x,
			y = SINK,
			z = mid.z,
			yaw = 0,
			kind = "emberroad",
			road = true,
			make = function()
				local pieces = roadChunk(a, b)
				if a == 1 then
					entrance(pieces)
				end
				for _, p in pieces do
					p.u -= mid.x
					p.v -= mid.z
				end
				return pieces
			end,
		})
	end
	-- The chevrons (one spot round the switchbacks' middle).
	do
		local V = Island.VOLCANO
		local c = pts[math.floor(n * 0.6)]
		table.insert(out, {
			x = c.x,
			y = SINK,
			z = c.z,
			yaw = 0,
			kind = "emberchevrons",
			make = function()
				local pieces = {}
				chevrons(pieces)
				for _, p in pieces do
					p.u -= c.x
					p.v -= c.z
				end
				return pieces
			end,
		})
		local _ = V
	end
	-- The car park, the platform and the observatory.
	do
		local P = Island.EMBER_PARK
		table.insert(out, { x = P.x, y = SINK, z = P.z, yaw = P.yaw, kind = "emberpark", make = parkPieces })
	end
	-- The lava lake.
	do
		local V = Island.VOLCANO
		table.insert(out, { x = V.x, y = SINK, z = V.z, yaw = 0, kind = "emberlava", make = lavaPieces })
	end
	-- The lava tubes.
	for i, t in Ember.tubes() do
		table.insert(out, {
			x = t.x,
			y = SINK,
			z = t.z,
			yaw = 0,
			kind = "embertube",
			make = function()
				return tubePieces(t, i)
			end,
		})
	end
	return Kit.dressSpots(out)
end

-- Dressing elsewhere keeps off Mount Ember's road (palms: shared/IslandCoast).
function Ember.onRoad(x: number, z: number, margin: number?): boolean
	local list = Island.ember(x, z, Island.EMBER.half + (margin or 0))
	return #list > 0
end

return Ember
