--!strict
-- What stands in the Lost Valley (shared/LostValley) round its temple (shared/ValleyTemple): the Vine
-- Gate in the cliffs, the tunnel's roots and glowing mushrooms, the first-look ledge, Pilar's Camp, the
-- snapped rope bridge, the giant fallen tree over the river, the Twin Falls, the hole the river pours
-- into, the old ruins, the lookout tree, the warm springs and the landing glade. As spots for
-- client/Farmland: { x, y, z, yaw, make } whose pieces are in shared/FarmProps' shape, carrying their
-- real heights. Plain arithmetic, so the tests and the preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Valley = shared("LostValley")
local Kit = shared("IslandKit")
local Jungle = shared("IslandJungle")
local Temple = shared("ValleyTemple")

local Places = {}

type Piece = { [string]: any }
type Out = { Piece }

local box, post, span, rod, blade, hash = Kit.box, Kit.post, Kit.span, Kit.rod, Kit.blade, Kit.hash
local HALF_PI = math.pi / 2
local SINK = 0.6
local STONE: { string }, MOSS: { string }, JADE: { string } = Temple.STONE, Temple.MOSS, Temple.JADE
local GOLD = Temple.GOLD
local ROCK = { "#7f7668", "#8b8172", "#736a5d", "#94897a" }
local WOOD, WOOD_DARK, BARK = "#8a6a48", "#5a4330", { "#6f5a44", "#7d6650", "#63503c" }
local ROPE = "#c8a878"
local VINE = "#3f6b2a"
local GLOW = { "#7ff0c8", "#8fe3ff", "#b6f59a" }

local function ground(x: number, z: number): number
	return Valley.sample(x, z).h
end

-- The ground as it's drawn: server/Landscape works its shape out every 8 studs and fills in between,
-- so at a sheer face the drawn rock is a few studs off the shape itself.
local drawnAt: { [number]: number } = {}
local function drawn(x: number, z: number): number
	local i, j = math.floor(x / 8), math.floor(z / 8)
	local tx, tz = x / 8 - i, z / 8 - j
	local function h(a: number, b: number): number
		local key = a * 8192 + b
		local got = drawnAt[key]
		if not got then
			got = ground(a * 8, b * 8)
			drawnAt[key] = got
		end
		return got
	end
	local n, s = h(i, j) + (h(i + 1, j) - h(i, j)) * tx, h(i, j + 1) + (h(i + 1, j + 1) - h(i, j + 1)) * tx
	return n + (s - n) * tz
end

-- Pieces built in a local frame (u across, v forward, at (x, z) turned yaw), moved into the world less
-- (cx, cz).
local function place(out: Out, list: Out, x: number, z: number, yaw: number, cx: number, cz: number)
	local c, s = math.cos(yaw), math.sin(yaw)
	for _, p in list do
		local u, v = p.u, p.v
		p.u, p.v = x + u * c + v * s - cx, z - u * s + v * c - cz
		p.ry = (p.ry or 0) + yaw
		table.insert(out, p)
	end
end

-- A spot whose make() works in world (x, z) less its middle.
local function spot(kind: string, x: number, z: number, make: (Out, number, number) -> (), extra: { [string]: any }?): { [string]: any }
	local s: { [string]: any } = {
		x = x,
		y = SINK,
		z = z,
		yaw = 0,
		kind = kind,
		make = function()
			local out: Out = {}
			make(out, x, z)
			return out
		end,
	}
	if extra then
		for k, v in extra do
			s[k] = v
		end
	end
	return s
end

local function boulder(out: Out, x: number, y: number, z: number, r: number, seed: number, lod: string?, solid: boolean?)
	box(out, "ValleyRock", "Egg", x, y, z, r * 2.2, r * 1.6, r * 1.9, ROCK[seed % 4 + 1], "Rock", { lod = lod or "near", ry = seed * 1.3, rz = (hash(seed, 3) - 0.5) * 0.6, solid = solid })
	-- (A coat of moss lying over its top, off to one side; some have none.)
	if hash(seed, 9) > 0.3 then
		local a = seed * 2.1
		box(out, "RockMoss", "Egg", x + math.sin(a) * r * 0.22, y + r * 0.3, z + math.cos(a) * r * 0.2, r * 1.75, r * 1.12, r * 1.5, MOSS[seed % 3 + 1], "Grass", { lod = "near", ry = seed * 1.3, rz = (hash(seed, 3) - 0.5) * 0.9 })
	end
	-- A smaller lump against it, so it isn't a plain egg.
	if r > 2.4 then
		local a = seed * 1.7 + 1
		box(out, "ValleyRock", "Egg", x + math.sin(a) * r * 0.75, y - r * 0.2, z + math.cos(a) * r * 0.65, r * 1.25, r * 0.95, r * 1.1, ROCK[(seed + 1) % 4 + 1], "Rock", { lod = "near", ry = a, rz = 0.3 })
	end
end

-- A hanging vine: its cord with leaves in pairs down it.
local function vine(out: Out, x: number, top: number, z: number, long: number, seed: number, thick: number?)
	local w = thick or 0.35
	local sway = (hash(seed, 1) - 0.5) * 1.2
	rod(out, "Vine", { x, top, z }, { x + sway, top - long, z + sway * 0.5 }, w, VINE, "Grass", { lod = "near" })
	for l = 1, math.floor(long / 2.4) do
		local t = l * 2.4 / long
		local a = hash(seed, l) * 6.28
		blade(out, "VineLeaf", { x + sway * t, top - l * 2.4, z + sway * t * 0.5 }, { x + sway * t + math.sin(a) * 1.5, top - l * 2.4 - 0.9, z + sway * t * 0.5 + math.cos(a) * 1.5 }, 0.9, 0.3, 0, MOSS[l % 3 + 1], "Grass", { lod = "fine" })
	end
end

-- A clump of glowing mushrooms, lighting the rock round it.
local function mushrooms(out: Out, x: number, y: number, z: number, seed: number, lit: boolean?)
	local c = GLOW[seed % 3 + 1]
	for i = 0, 4 do
		local a, r = i * 2.4 + seed, 0.4 + i * 0.45
		local h = 2.6 - i * 0.4 + hash(seed, i) * 0.6
		local mx, mz = x + math.sin(a) * r, z + math.cos(a) * r
		post(out, "GlowStem", mx, y - 0.4, mz, h + 0.4, 0.34 - i * 0.03, "#e6ead8", "SmoothPlastic", { lod = "near" })
		local cap = box(out, "GlowCap", "Egg", mx, y + h, mz, 1.9 - i * 0.22, 0.85 - i * 0.08, 1.9 - i * 0.22, c, "Neon", { lod = "near", t = 0.15 })
		if i == 0 and lit then
			cap.light = { range = 24, brightness = 0.9, colour = c }
		end
	end
end

-- ---- The Vine Gate and the tunnel -----------------------------------------------------------------

-- Where the gate's curtain hangs: in the rock's face, across the tunnel; (nx, nz) the way in.
do
	local x, z, tx, tz = Valley.at(Valley.TUNNEL, Valley.TUNNEL_IN + 14)
	Places.GATE = { x = x, z = z, y = Valley.GATE_Y, nx = tx, nz = tz, yaw = math.atan2(tx, tz), half = 17, high = 26 }
end

-- The curtain itself, in the gate's frame (u across, v in): strands side by side from the arch to the
-- floor. client/LostValley builds them and draws them aside for whoever comes up to them.
-- side: -1 or 1, the way each one's drawn.
function Places.curtain(): { { side: number, u: number, pieces: Out } }
	local G = Places.GATE
	local out = {}
	for row = 0, 1 do
		for i = 0, 15 do
			local u = -G.half + (i + 0.5 + row * 0.4) * G.half * 2 / 16
			local seed = row * 40 + i
			local top = G.high * math.sqrt(math.max(0.12, 1 - (u / (G.half + 2)) ^ 2)) + 1
			local list: Out = {}
			local long = top - 0.8 - hash(seed, 5) * 2.4
			rod(list, "Vine", { u, top, row * 1.3 }, { u + (hash(seed, 6) - 0.5), top - long, row * 1.3 }, 0.5, VINE, "Grass", { lod = "near" })
			for l = 0, math.floor(long / 1.7) do
				local ly = top - 0.5 - l * 1.7
				local s = if l % 2 == 0 then 1 else -1
				box(list, "VineLeaf", "Egg", u + s * 0.8, ly, row * 1.3 - 0.25, 2.5, 1.7, 0.3, MOSS[(l + i) % 3 + 1], "Grass", { lod = "near", rz = s * -0.6, ry = (hash(seed, l) - 0.5) * 0.9 })
			end
			if i % 5 == 2 then
				box(list, "VineFlower", "Egg", u, top - long * 0.55, -0.7, 1.5, 1.5, 0.7, ({ "#ff8fb1", "#ffd25e", "#ffffff" })[seed % 3 + 1], "SmoothPlastic", { lod = "near" })
			end
			table.insert(out, { side = if u < 0 then -1 else 1, u = u, pieces = list })
		end
	end
	return out
end

local function gatePieces(out: Out, cx: number, cz: number)
	local G = Places.GATE
	local list: Out = {}
	-- How far in the cliff's face is at (u across, height y over the floor).
	local function face(u: number, y: number): number
		for v = -20, 40 do
			if drawn(G.x + G.nz * u + G.nx * v, G.z - G.nx * u + G.nz * v) > G.y + y + 2 then
				return v
			end
		end
		return 40
	end
	-- Fallen rock heaped round the opening, no two alike, the biggest at its feet; roots and ivy over it.
	for i = 0, 16 do
		local a = math.pi * (i + (hash(i, 61) - 0.5) * 0.7) / 16
		local low = 1 - math.sin(a)
		local r = 2.6 + 3.2 * hash(i, 62) + 2.4 * low
		local e = G.half + 1.5 + r * 0.8
		local u, y = math.cos(a) * e, G.y + math.sin(a) * (G.high + r * 0.7) - 1
		boulder(list, u, y, 1 + hash(i, 1) * 2.5 - low * 2, r, i * 3 + 1, "both", i < 2 or i > 14)
		if hash(i, 63) > 0.45 then
			boulder(list, u * 1.13, y - 1.5 + 3 * hash(i, 64), -1.5, r * 0.5, i * 5 + 2, "near")
		end
		if i > 1 and i < 15 and i % 2 == 0 then
			vine(list, u * 0.9, y, -3.2, 5 + 8 * hash(i, 2), 200 + i, 0.45)
		end
	end
	-- Ivy down the cliff over it and beside it: thick over the arch, thinning out to the sides.
	for i = 0, 27 do
		local u = -44 + 88 * (i + hash(i, 71)) / 28
		local over = math.abs(u) < G.half + 3
		local top = 14 + (44 - math.abs(u)) * 0.95 + 14 * (hash(i, 73) - 0.5)
		local foot = if over then G.high * 0.9 else 3 + 10 * hash(i, 74)
		local y, n = top, 0
		while y > foot do
			local thin = 1 - 0.5 * math.clamp((top - y) / 30, 0, 1)
			for k = 0, 1 do
				local seed = i * 31 + n * 2 + k
				local lu = u + (hash(seed, 76) - 0.5) * 5.5 * thin
				local ly = y + hash(seed, 77) * 1.8
				local v = face(lu, ly)
				if v < 30 then
					local s = (1.7 + 1.5 * hash(seed, 75)) * (0.6 + 0.4 * thin)
					box(list, "GateIvy", "Egg", lu, G.y + ly, v - 0.4, s * 1.25, s * 1.1, 0.8, MOSS[seed % 3 + 1], "Grass", { lod = if seed % 5 == 0 then "both" else "near", rz = (hash(seed, 78) - 0.5) * 2.4, rx = -0.45 + 0.3 * hash(seed, 79), ry = (hash(seed, 80) - 0.5) * 0.8 })
				end
			end
			y -= 1.9
			n += 1
		end
	end
	for _, s in { -1, 1 } do
		-- Loose rock along the cliff's foot, scattered, not in a row.
		for i = 0, 6 do
			local u = s * (G.half + 7 + i * 4.2 + 3 * hash(i, 81 + s))
			local v = face(u, 6) - 3 - 10 * hash(i, 83 + s)
			local r = 1.4 + 2.8 * hash(i, 85 + s) * (1 - i * 0.08)
			boulder(list, u, drawn(G.x + G.nz * u + G.nx * v, G.z - G.nx * u + G.nz * v) + r * 0.25, v, r, 20 + i * 3 + s, "near", true)
		end
		Jungle.fern(list, s * (G.half + 1), G.y, -8, 31 + s)
		Jungle.fern(list, s * (G.half + 7), G.y + 0.4, -13, 37 + s)
		Jungle.fern(list, s * (G.half - 3), G.y, -15, 39 + s)
		Jungle.flowerBush(list, s * (G.half + 4), G.y, -11, 41 + s)
		-- A root grown down over the rocks, bending with them.
		local pts = { { s * 4, G.y + G.high + 9, 0 }, { s * 9, G.y + G.high + 2, -3 }, { s * (G.half - 1), G.y + 17, -4 }, { s * (G.half + 2.5), G.y + 8, -4.6 }, { s * (G.half + 2), G.y - 1, -8 } }
		for k = 1, #pts - 1 do
			rod(list, "GateRoot", pts[k], pts[k + 1], 1 + k * 0.3, BARK[k % 3 + 1], "Wood", { lod = "near" })
			box(list, "GateRoot", "Ball", pts[k + 1][1], pts[k + 1][2], pts[k + 1][3], 1.1 + k * 0.32, 1.1 + k * 0.32, 1.1 + k * 0.32, BARK[k % 3 + 1], "Wood", { lod = "near" })
		end
	end
	-- Warm breath coming out through the leaves (the one thing to notice from the road).
	for _, u in { -9, 0, 9 } do
		box(list, "GateMist", "Block", u, G.y + 1, -6, 1, 0.4, 1, "#ffffff", "SmoothPlastic", { lod = "near", t = 1, spray = { size = 6, rate = 3, speed = 9, life = 2.6, spread = 60 } })
	end
	place(out, list, G.x, G.z, G.yaw, cx, cz)
end

-- The tunnel between s0 and s1 along it: roots down its walls, ferns, moss, mushrooms that light the way.
local function tunnelPieces(out: Out, s0: number, s1: number, cx: number, cz: number)
	local W = Valley.TUNNEL_HALF
	for s = s0, s1 - 1, 9 do
		local x, z, tx, tz = Valley.at(Valley.TUNNEL, s)
		local floor, roof = Valley.bore(x, z)
		if not floor or not roof or ground(x, z) < roof + Valley.TUNNEL_SKIN + 6 then
			continue
		end
		local i = math.floor(s / 9)
		for _, sd in { -1, 1 } do
			local e = W - 2.4 + hash(i, 5 + sd) * 1.6
			local wx, wz = x - tz * e * sd - cx, z + tx * e * sd - cz
			local r = hash(i, 11 + sd)
			if r < 0.3 then
				boulder(out, wx, floor + 0.4, wz, 1.8 + 1.8 * r * 3, i * 2 + sd, "near", true)
			elseif r < 0.55 then
				Jungle.fern(out, wx, floor, wz, i * 7 + sd)
			elseif r < 0.8 then
				mushrooms(out, wx, floor, wz, i + sd + 3, (i + sd) % 4 == 1)
			end
			if (i + sd) % 3 == 0 then
				-- A root coming through the wall and down it.
				rod(out, "TunnelRoot", { wx - tz * sd * 1.6, floor + 17, wz + tx * sd * 1.6 }, { wx, floor + 8, wz }, 0.9, BARK[i % 3 + 1], "Wood", { lod = "near" })
				rod(out, "TunnelRoot", { wx, floor + 8, wz }, { wx - tz * sd * 0.8 + tx * 2, floor - 0.6, wz + tx * sd * 0.8 + tz * 2 }, 1.2, BARK[i % 3 + 1], "Wood", { lod = "near" })
			end
		end
		if i % 2 == 0 then
			for k = 0, 2 do
				local a = (hash(i, 30 + k) - 0.5) * 16
				local _, over = Valley.bore(x - tz * a, z + tx * a)
				vine(out, x - tz * a - cx, (over or roof) + 1.5, z + tx * a - cz, 4 + 5 * hash(i, 40 + k), i * 5 + k)
			end
		end
	end
end

-- ---- The ledge: the first look at the valley ------------------------------------------------------

local function ledgePieces(out: Out, cx: number, cz: number)
	local L = Valley.LEDGE
	local y = Valley.LEDGE_Y
	-- (Its open side faces the temple.)
	local yaw = math.atan2(Valley.TEMPLE.x - L.x, Valley.TEMPLE.z - L.z)
	local list: Out = {}
	-- A paved half round, its old balustrade broken where the track leaves it.
	for i = 0, 6 do
		for j = 0, 3 do
			local a = (i - 3) * 0.36
			local r = 12 + j * 8.4
			box(list, "LedgeSlab", "Block", math.sin(a) * r, y + 0.05 + hash(i, j) * 0.12, math.cos(a) * r, r * 0.35, 0.8, 7.8, STONE[(i * 2 + j) % 4 + 1], "Cobblestone", { lod = "near", ry = a })
		end
	end
	for i = -5, 5 do
		local a = i * 0.21
		local r = L.r - 3
		local u, v = math.sin(a) * r, math.cos(a) * r
		local gone = i == -4 or i == 1
		box(list, "LedgePost", "Block", u, y + (if gone then 1 else 2.2), v, 1.8, if gone then 2.6 else 5, 1.8, STONE[(i + 6) % 4 + 1], "Cobblestone", { lod = "near", ry = a, solid = true })
		if i < 5 and not gone and i ~= 0 then
			local b = a + 0.105
			box(list, "LedgeRail", "Block", math.sin(b) * r, y + 3.9, math.cos(b) * r, r * 0.21 - 1.4, 1.1, 2.2, STONE[1], "Limestone", { lod = "near", ry = b, solid = true })
			box(list, "LedgeRail", "Block", math.sin(b) * r, y + 1.7, math.cos(b) * r, r * 0.21 - 1.6, 1.8, 0.9, STONE[2], "Cobblestone", { lod = "near", ry = b, solid = true })
		end
	end
	-- Two stone serpents reared either side, fire bowls by them.
	for _, s in { -1, 1 } do
		local u, v = s * 25, 26
		local prev: { number }? = nil
		for i = 0, 9 do
			local t = i / 9
			local a = t * 7
			local rr = 4.6 * (1 - t)
			local cur = { u + math.sin(a) * rr, y + 1.6 + t * 15, v + math.cos(a) * rr }
			if prev then
				rod(list, "LedgeSerpent", prev, cur, 3.8 - t * 0.9, JADE[i % 3 + 1], "Marble", { lod = "both", solid = i < 4 })
			end
			prev = cur
		end
		Temple.head(list, u, y + 16, v - 0.5, 0, 0.36, 0.4)
		Temple.brazier(list, s * 34, y, 14)
	end
	place(out, list, L.x, L.z, yaw, cx, cz)
end

-- ---- Pilar's Camp ---------------------------------------------------------------------------------

-- A canvas tent (u across its door, v out of it): ridge pole, two leaning sides, back, open flaps, bed.
local function tent(out: Out, x: number, z: number, yaw: number, cx: number, cz: number, canvas: string, trim: string, seed: number)
	local y = Valley.FLOOR_Y
	local list: Out = {}
	local W, H, D = 8, 10.5, 17
	for _, s in { -1, 1 } do
		span(list, "TentSide", "Block", { s * W, y + 0.3, 0 }, { 0, y + H, 0 }, D, 0.3, canvas, "Fabric", { lod = "both", solid = true })
		for _, v in { -D / 2 + 0.2, D / 2 - 0.2 } do
			span(list, "TentHem", "Block", { s * (W + 0.15), y + 0.2, v }, { 0, y + H + 0.25, v }, 0.9, 0.35, trim, "Fabric", { lod = "near" })
			rod(list, "TentPole", { s * (W + 0.4), y, v }, { -s * 0.7, y + H + 1.1, v }, 0.45, WOOD, "Wood", { lod = "near" })
		end
		-- The door's flap, tied back.
		blade(list, "TentFlap", { s * 0.6, y + H - 0.6, D / 2 + 0.2 }, { s * 5.6, y + 0.5, D / 2 + 1 }, 4, 0.25, s * 1.2, canvas, "Fabric", { lod = "near" })
		for _, v in { -D / 2 - 3.6, D / 2 + 3.6 } do
			rod(list, "GuyRope", { 0, y + H, v * 0.7 }, { s * (W + 1.5), y + 0.2, v }, 0.14, ROPE, "Fabric", { lod = "fine" })
			box(list, "TentPeg", "Block", s * (W + 1.5), y + 0.3, v, 0.3, 1.2, 0.3, WOOD_DARK, "Wood", { lod = "fine", rz = s * 0.4 })
		end
	end
	rod(list, "TentRidge", { 0, y + H + 0.2, -D / 2 - 1 }, { 0, y + H + 0.2, D / 2 + 1 }, 0.5, WOOD, "Wood", { lod = "near" })
	for i = 0, 6 do
		local h = (i + 0.5) * H / 7
		box(list, "TentBack", "Block", 0, y + h, -D / 2 + 0.6, (W * 2 - 0.8) * (1 - h / H), H / 7 + 0.05, 0.3, canvas, "Fabric", { lod = "near" })
	end
	box(list, "GroundSheet", "Block", 0, y + 0.18, 0, W * 2 - 2, 0.3, D - 1, "#7a6448", "Fabric", { lod = "near" })
	-- A camp bed with its blanket and pillow, a lantern on a crate.
	local bu = if seed % 2 == 0 then -3.4 else 3.4
	box(list, "BedFrame", "Block", bu, y + 1.3, -1.5, 3.6, 0.4, 9, WOOD, "Wood", { lod = "near" })
	box(list, "BedBlanket", "Block", bu, y + 1.8, -0.4, 3.5, 0.7, 6.4, ({ "#b5533c", "#3e7c8c", "#c79a3e" })[seed % 3 + 1], "Fabric", { lod = "near" })
	box(list, "BedPillow", "Egg", bu, y + 1.9, -4.6, 2.8, 0.9, 1.6, "#f1ead9", "Fabric", { lod = "near" })
	for _, a in { -4.6, 1.8 } do
		box(list, "BedLeg", "Block", bu, y + 0.6, a, 3.2, 1.2, 0.35, WOOD_DARK, "Wood", { lod = "fine" })
	end
	box(list, "TentCrate", "Block", -bu, y + 1.3, -4.6, 2.6, 2.4, 2.6, WOOD, "WoodPlanks", { lod = "near" })
	-- (Its lid, a batten round either end, and a rope handle.)
	box(list, "TentCrateLid", "Block", -bu, y + 2.58, -4.6, 2.8, 0.22, 2.8, "#9a7a52", "WoodPlanks", { lod = "near" })
	for _, s in { -1, 1 } do
		box(list, "TentCrateBatten", "Block", -bu + s * 0.95, y + 1.3, -4.6, 0.34, 2.3, 2.8, WOOD_DARK, "Wood", { lod = "near" })
	end
	box(list, "TentCrateHandle", "Cylinder", -bu, y + 1.7, -3.2, 1.1, 0.2, 0.2, ROPE, "Fabric", { lod = "fine" })
	box(list, "TentLantern", "Cylinder", -bu, y + 3.2, -4.6, 1.3, 0.9, 0.9, "#ffe2a0", "Neon", { lod = "near", rz = HALF_PI, light = { range = 16, brightness = 0.8, colour = "#ffd48a" } })
	box(list, "LanternCap", "Cylinder", -bu, y + 4, -4.6, 0.3, 1.1, 1.1, "#3a3f42", "Metal", { lod = "fine", rz = HALF_PI })
	place(out, list, x, z, yaw, cx, cz)
end

-- Pilar's old truck: open-topped, canvas roll, spare wheel, jerrycans, mud to the sills. +v its nose.
local function truck(out: Out, x: number, z: number, yaw: number, cx: number, cz: number)
	local y = Valley.FLOOR_Y
	local list: Out = {}
	local C, D = "#5f7a4a", "#4d653b"
	local function b(n: string, u: number, dy: number, v: number, w: number, h: number, d: number, c: string, m: string?, extra: { [string]: any }?): Piece
		local e: { [string]: any } = extra or {}
		e.lod = e.lod or "near"
		return box(list, n, e.s or "Block", u, y + dy, v, w, h, d, c, m or "SmoothPlastic", e)
	end
	b("TruckFrame", 0, 1.9, 0, 6, 0.8, 15, "#2d2f2c", "Metal", { lod = "both" })
	b("TruckTub", 0, 3.3, -3, 7.4, 2.2, 8.4, C, nil, { lod = "both", solid = true })
	b("TruckHood", 0, 3.7, 4.6, 6, 2.2, 5.6, C, nil, { lod = "both", solid = true })
	b("TruckHoodTop", 0, 4.95, 4.6, 5, 0.4, 5.5, D)
	b("TruckGrille", 0, 3.6, 7.5, 4.6, 1.8, 0.3, D)
	for i = -3, 3 do
		b("GrilleSlot", i * 0.55, 3.6, 7.68, 0.24, 1.4, 0.15, "#20231d", nil, { lod = "fine" })
	end
	b("TruckBumper", 0, 2.2, 8.1, 7.6, 0.8, 0.6, "#3a3d38", "Metal")
	b("TruckBumper", 0, 2.4, -7.6, 7.4, 0.7, 0.5, "#3a3d38", "Metal")
	-- Windscreen, seats, wheel, roll bar.
	for _, s in { -1, 1 } do
		b("ScreenPost", s * 3.1, 5.9, 1.4, 0.3, 2.9, 0.3, D, nil, { rx = 0.18 })
		b("TruckSeat", s * 1.7, 4.6, -1.6, 2.4, 0.7, 2.4, "#8a5f3c", "Leather")
		b("SeatBack", s * 1.7, 6, -2.9, 2.4, 2.6, 0.6, "#8a5f3c", "Leather", { rx = -0.15 })
		b("RollBar", s * 3.2, 6.2, -4, 0.35, 3.8, 0.35, "#2d2f2c", "Metal")
		b("TruckLamp", s * 2.4, 4, 7.5, 0.5, 1.4, 1.4, "#fff3cf", "Glass", { s = "Cylinder", ry = HALF_PI })
		b("LampRing", s * 2.4, 4, 7.42, 0.4, 1.7, 1.7, "#b9bdb6", "Metal", { s = "Cylinder", ry = HALF_PI, lod = "fine" })
		b("TailLamp", s * 3.1, 3.4, -7.3, 0.7, 0.7, 0.3, "#c23a2e", nil, { lod = "fine" })
		b("TruckMud", s * 3.74, 2.66, -3, 0.12, 0.8, 8, "#7d6242", "Mud", { lod = "fine" })
		for _, v in { 4.9, -4.6 } do
			b("Fender", s * 3.7, 4.1, v, 1.7, 0.4, 4.4, D, nil, { lod = "both" })
			b("Fender", s * 3.7, 3.4, v + 2.4, 1.7, 1.6, 0.4, D, nil, { rx = -0.35 })
			b("TruckTyre", s * 3.7, 1.9, v, 1.5, 3.8, 3.8, "#23241f", "SmoothPlastic", { s = "Cylinder", lod = "both", solid = true })
			b("TruckRim", s * 4.1, 1.9, v, 0.8, 2, 2, "#c9c5b2", "Metal", { s = "Cylinder" })
			b("TruckHub", s * 4.35, 1.9, v, 0.5, 0.7, 0.7, "#6b6a5e", "Metal", { s = "Cylinder", lod = "fine" })
			for k = 0, 7 do
				local a = k * math.pi / 4
				b("TyreLug", s * 3.7, 1.9 + math.cos(a) * 1.88, v + math.sin(a) * 1.88, 1.55, 0.3, 0.7, "#1a1b17", nil, { lod = "fine", rx = a })
			end
		end
	end
	b("ScreenFrame", 0, 7.3, 1.14, 6.5, 0.3, 0.3, D)
	b("ScreenGlass", 0, 6, 1.38, 6, 2.6, 0.1, "#cfe8ec", "Glass", { t = 0.6, rx = 0.18 })
	b("RollBar", 0, 8.1, -4, 6.75, 0.35, 0.35, "#2d2f2c", "Metal")
	-- (A rim, three spokes and a boss, leaning on the column.)
	do
		local tilt = 0.5
		local x, h, z = -1.7, y + 5.7, 0.2
		-- A point on the wheel at angle a, r out, and how a piece along the rim there is turned.
		local function on(a: number, r: number): (number, number, number)
			return x + math.cos(a) * r, h + math.sin(a) * r * math.cos(tilt), z + math.sin(a) * r * math.sin(tilt)
		end
		for k = 0, 11 do
			local a0, a1 = k / 12 * math.pi * 2, (k + 1) / 12 * math.pi * 2
			local x0, y0, z0 = on(a0, 0.88)
			local x1, y1, z1 = on(a1, 0.88)
			rod(list, "SteeringWheel", { x0, y0, z0 }, { x1, y1, z1 }, 0.2, "#20211d", "SmoothPlastic", { lod = "near" })
		end
		for _, a in { math.pi / 2, math.pi * 7 / 6, math.pi * 11 / 6 } do
			local x1, y1, z1 = on(a, 0.85)
			rod(list, "WheelSpoke", { x, h, z }, { x1, y1, z1 }, 0.16, "#3a3d38", "Metal", { lod = "fine" })
		end
		rod(list, "SteeringColumn", { x, h, z }, { x, h - 1.5 * math.sin(tilt), z + 1.5 * math.cos(tilt) }, 0.3, "#3a3d38", "Metal", { lod = "near" })
	end
	b("CanvasRoll", 0, 5, -6.6, 6.8, 1.5, 1.5, "#cdbb8f", "Fabric", { s = "Cylinder" })
	for _, u in { -2, 2 } do
		b("RollStrap", u, 5, -6.6, 0.35, 1.62, 1.62, "#6b4a2a", "Leather", { s = "Cylinder", lod = "fine" })
	end
	b("SpareWheel", 0, 4.2, -8, 1.2, 3.6, 3.6, "#23241f", nil, { s = "Cylinder", ry = HALF_PI })
	b("SpareHub", 0, 4.2, -8.5, 0.5, 1.9, 1.9, "#c9c5b2", "Metal", { s = "Cylinder", ry = HALF_PI })
	b("Jerrycan", 3.95, 4.1, -1.6, 0.7, 1.8, 1.4, "#a5402f", "Metal")
	b("Jerrycan", 3.95, 4.1, -3.3, 0.7, 1.8, 1.4, "#4f6b43", "Metal")
	b("TruckCrate", 1.6, 5, -5, 2.6, 1.7, 2.2, WOOD, "WoodPlanks")
	-- (Up close it's the real old pickup, tools/servicecars, its canvas rolled in the bed.)
	for _, p in list do
		if p.n == "CanvasRoll" or p.n == "RollStrap" then
			p.y, p.v = y + 4.6, -6
			if p.n == "CanvasRoll" then
				p.w = 5
			else
				p.u *= 0.8
			end
		else
			p.instead = "svc:pickup55"
		end
	end
	b("Truck", 0, 0, 0, 1, 1, 1, "#41553a", nil, { s = "Car", car = "svc:pickup55", sc = 1.12 })
	place(out, list, x, z, yaw, cx, cz)
end

-- Where Pilar Sorrel stands, and which way they look (over their table, to the ledge's track).
Places.QUILL = { x = -6240, z = 6660, y = Valley.FLOOR_Y }
-- Where the Warp menu puts you once you've found the temple: a few steps from Pilar, facing
-- them with the temple behind.
function Places.warpSpot(): { [string]: number }
	return { x = -6228, y = Valley.FLOOR_Y, z = 6650, lx = Places.QUILL.x, lz = Places.QUILL.z }
end

local function campPieces(out: Out, cx: number, cz: number)
	local y = Valley.FLOOR_Y
	local C = Valley.CAMP
	tent(out, -6294, 6622, 2.2, cx, cz, "#d98a45", "#a65f2a", 0)
	tent(out, -6300, 6690, 1.35, cx, cz, "#d9c48f", "#a8915c", 1)
	tent(out, -6262, 6720, 0.35 + math.pi, cx, cz, "#4f8fa6", "#356a7d", 2)
	truck(out, -6205, 6628, 2.5, cx, cz)
	-- The fire: a ring of stones, crossed logs, a pot on a tripod, three log seats.
	local fx, fz = -6262, 6664
	for i = 0, 9 do
		local a = i * math.pi / 5
		box(out, "FireStone", "Egg", fx + math.cos(a) * 3.6 - cx, y + 0.4, fz + math.sin(a) * 3.6 - cz, 2.1, 1.3, 1.7, ROCK[i % 4 + 1], "Rock", { lod = "near", ry = a })
	end
	for i = 0, 3 do
		local a = i * 0.8
		rod(out, "FireLog", { fx - math.cos(a) * 2.5 - cx, y + 0.4, fz - math.sin(a) * 2.5 - cz }, { fx + math.cos(a) * 1.4 - cx, y + 1.5, fz + math.sin(a) * 1.4 - cz }, 0.8, "#3d2c20", "Wood", { lod = "near" })
	end
	box(out, "FireEmbers", "Cylinder", fx - cx, y + 0.5, fz - cz, 0.6, 4, 4, "#ff8a30", "Neon", { lod = "near", rz = HALF_PI, fire = true, light = { range = 34, brightness = 1.4, colour = "#ffb066" } })
	for i = 0, 2 do
		local a = i * 2.094 + 0.4
		rod(out, "PotLeg", { fx + math.cos(a) * 3.2 - cx, y, fz + math.sin(a) * 3.2 - cz }, { fx - cx, y + 7.4, fz - cz }, 0.3, WOOD_DARK, "Wood", { lod = "near" })
		local sa = i * 2.094 + 1.5
		local sx, sz = fx + math.cos(sa) * 9, fz + math.sin(sa) * 9
		rod(out, "LogSeat", { sx - math.sin(sa) * 3.6 - cx, y + 0.9, sz + math.cos(sa) * 3.6 - cz }, { sx + math.sin(sa) * 3.6 - cx, y + 0.9, sz - math.cos(sa) * 3.6 - cz }, 2.1, BARK[i + 1], "Wood", { lod = "both", solid = true })
		for _, e in { -1, 1 } do
			rod(out, "LogEnd", { sx - math.sin(sa) * 3.61 * e - cx, y + 0.9, sz + math.cos(sa) * 3.61 * e - cz }, { sx - math.sin(sa) * 3.68 * e - cx, y + 0.9, sz + math.cos(sa) * 3.68 * e - cz }, 1.8, "#c79f6b", "Wood", { lod = "fine" })
		end
	end
	rod(out, "PotChain", { fx - cx, y + 7.2, fz - cz }, { fx - cx, y + 4.8, fz - cz }, 0.14, "#4a4d4f", "Metal", { lod = "near" })
	box(out, "CampPot", "Egg", fx - cx, y + 3.9, fz - cz, 2.7, 2.2, 2.7, "#2f3234", "Metal", { lod = "near" })
	box(out, "PotRim", "Cylinder", fx - cx, y + 4.8, fz - cz, 0.25, 2.2, 2.2, "#44484a", "Metal", { lod = "fine", rz = HALF_PI })
	-- Pilar's map table: trestles, the valley's map with its temple drawn on it, a compass, books, a lamp.
	do
		local list: Out = {}
		for _, s in { -1, 1 } do
			for _, v in { -1.4, 1.4 } do
				span(list, "TableLeg", "Block", { s * 3.6, y, v }, { s * 3.6, y + 3.1, -v * 0.5 }, 0.4, 0.4, WOOD_DARK, "Wood", { lod = "near" })
			end
		end
		box(list, "MapTable", "Block", 0, y + 3.25, 0, 10, 0.4, 5, WOOD, "WoodPlanks", { lod = "both", solid = true })
		box(list, "ValleyMap", "Block", -0.6, y + 3.5, 0, 6.6, 0.1, 4, "#efe0b8", "Fabric", { lod = "near", ry = 0.06 })
		box(list, "MapGreen", "Cylinder", -0.6, y + 3.57, 0, 0.06, 3.4, 3.4, "#8db46a", "SmoothPlastic", { lod = "fine", rz = HALF_PI })
		box(list, "MapRiver", "Block", -0.1, y + 3.62, 0, 0.35, 0.05, 3, "#4f9fb8", "SmoothPlastic", { lod = "fine", ry = 0.4 })
		box(list, "MapTemple", "Block", -1.2, y + 3.63, 0.1, 0.9, 0.08, 0.9, "#a69e7b", "SmoothPlastic", { lod = "fine", ry = 0.78 })
		box(list, "Compass", "Cylinder", 2.9, y + 3.6, 1, 0.3, 1.1, 1.1, GOLD, "Metal", { lod = "near", rz = HALF_PI })
		box(list, "CompassFace", "Cylinder", 2.9, y + 3.78, 1, 0.06, 0.85, 0.85, "#f7f2e0", "SmoothPlastic", { lod = "fine", rz = HALF_PI })
		for b = 0, 2 do
			box(list, "FieldBook", "Block", 3.8, y + 3.65 + b * 0.42, -1.2, 1.9, 0.38, 1.4, ({ "#8c3b3b", "#3d6b57", "#c79a3e" })[b + 1], "Leather", { lod = "near", ry = b * 0.25 })
		end
		box(list, "TableLantern", "Cylinder", -4.2, y + 4.3, -1.4, 1.5, 1, 1, "#ffe2a0", "Neon", { lod = "near", rz = HALF_PI, light = { range = 20, brightness = 0.9, colour = "#ffd48a" } })
		box(list, "LanternCap", "Cylinder", -4.2, y + 5.2, -1.4, 0.35, 1.2, 1.2, "#3a3f42", "Metal", { lod = "near", rz = HALF_PI })
		-- A board behind with sketches pinned to it: the snake, the car, the seven rooms.
		for _, s in { -1, 1 } do
			post(list, "BoardPost", s * 4.4, y, -4.4, 8.4, 0.5, WOOD_DARK, "Wood", { lod = "near", solid = true })
		end
		box(list, "SketchBoard", "Block", 0, y + 5.6, -4.4, 9.2, 5, 0.35, "#b58d5d", "WoodPlanks", { lod = "both", solid = true })
		for i, c in { { -2.9, 6.3, "#f4ead0" }, { 0.2, 6, "#efe0b8" }, { 3, 6.4, "#f4ead0" }, { -1.6, 4.2, "#efe0b8" }, { 2, 4.1, "#f4ead0" } } do
			box(list, "Sketch", "Block", c[1] :: number, y + (c[2] :: number), -4.17, 2.3, 1.7, 0.06, c[3] :: string, "Fabric", { lod = "near", rz = (hash(i, 9) - 0.5) * 0.25 })
			box(list, "SketchPin", "Ball", c[1] :: number, y + (c[2] :: number) + 0.7, -4.1, 0.22, 0.22, 0.22, "#c23a2e", "SmoothPlastic", { lod = "fine" })
			if i == 2 then
				box(list, "SketchCar", "Block", 0.2, y + 5.85, -4.12, 1.5, 0.35, 0.05, JADE[1], "SmoothPlastic", { lod = "fine" })
				box(list, "SketchCar", "Block", 0.3, y + 6.12, -4.12, 0.7, 0.3, 0.05, JADE[1], "SmoothPlastic", { lod = "fine" })
			else
				for l = 0, 2 do
					box(list, "SketchInk", "Block", c[1] :: number, y + (c[2] :: number) - 0.4 + l * 0.35, -4.12, 1.6 - l * 0.4, 0.1, 0.04, "#5a4a34", "SmoothPlastic", { lod = "fine", rz = (hash(i, l) - 0.5) * 0.4 })
				end
			end
		end
		place(out, list, Places.QUILL.x, Places.QUILL.z, 0.75, cx, cz)
	end
	-- Crates, barrels, a radio mast, washing on a line, lights strung tent to tent.
	do
		local list: Out = {}
		Kit.crates(list, 0, y, 0, 4, 5)
		Kit.barrel(list, 5.4, y, 1.5, "#4f8fa6")
		Kit.barrel(list, 7.4, y, -1.2)
		post(list, "RadioMast", -5, y, 0, 25, 0.4, "#b9bdb6", "Metal", { lod = "both", solid = true })
		for i = 0, 3 do
			box(list, "MastArm", "Block", -5, y + 16 + i * 2.6, 0, 5.4 - i * 1.1, 0.18, 0.18, "#b9bdb6", "Metal", { lod = "near", ry = 0.4 })
		end
		box(list, "MastLight", "Ball", -5, y + 25.4, 0, 0.8, 0.8, 0.8, "#ff5b4a", "Neon", { lod = "near" })
		place(out, list, -6306, 6650, 1.2, cx, cz)
	end
	local tops = { { -6290, y + 13, 6634 }, { -6236, y + 14, 6644 }, { -6292, y + 13, 6684 }, { -6252, y + 14, 6706 } }
	for i, t in tops do
		post(out, "LightPole", t[1] - cx, y, t[3] - cz, t[2] - y, 0.5, WOOD, "Wood", { lod = "near", solid = true })
		if i % 2 == 0 then
			local p = tops[i - 1]
			Kit.lights(out, { p[1] - cx, p[2], p[3] - cz }, { t[1] - cx, t[2], t[3] - cz }, 3, i)
		end
	end
	Kit.lights(out, { tops[1][1] - cx, tops[1][2], tops[1][3] - cz }, { tops[3][1] - cx, tops[3][2], tops[3][3] - cz }, 3, 9)
	-- Where cars stop: a log across the footpath's start, a painted board on it.
	do
		local px, pz, tx, tz = Valley.at(Valley.PATHS[1], 16)
		local g = ground(px, pz)
		local list: Out = {}
		for _, s in { -1, 1 } do
			post(list, "PathPost", s * 5.4, g - 1, 0, 8.4, 0.9, WOOD_DARK, "Wood", { lod = "both", solid = true })
			post(list, "PathCap", s * 5.4, g + 7.4, 0, 0.4, 1.2, WOOD, "Wood", { lod = "fine" })
			post(list, "PathBollard", s * 2.6, g - 1, 0, 3.2, 1.1, BARK[1], "Wood", { lod = "near", solid = true })
		end
		local sign = box(list, "PathSign", "Block", 0, g + 6.4, 0, 9.6, 2.2, 0.4, "#f1dfb8", "Wood", { lod = "both" })
		sign.text, sign.tc, sign.ts, sign.font, sign.both = "TO THE TEMPLE", "#2f5a3c", "none", "LuckiestGuy", true
		box(list, "PathSignFrame", "Block", 0, g + 6.4, 0, 10.2, 2.8, 0.26, "#6b4a2a", "Wood", { lod = "near" })
		place(out, list, px, pz, math.atan2(tx, tz), cx, cz)
	end
	local _ = C
end

-- ---- The river: the snapped bridge, the fallen tree, the falls, the hole ---------------------------

-- The rope bridge on the avenue's line, its middle gone: planks still hanging from each end.
local function bridgePieces(out: Out, cx: number, cz: number)
	-- Each bank's edge: where the ground drops away, coming at the river along the line.
	local function edge(from: number, step: number): number
		local v = from
		while math.abs(v - from) < 90 and Temple.groundAt(0, v) > Valley.FLOOR_Y - 9 do
			v += step
		end
		return v
	end
	local T = Valley.TEMPLE
	local list: Out = {}
	for _, e in { { edge(270, 1), 1 }, { edge(470, -1), -1 } } do
		local v0, way = e[1] - 2 * e[2], e[2]
		local g = Temple.groundAt(0, v0 - way * 5)
		for _, s in { -1, 1 } do
			post(list, "BridgePost", s * 5.4, g - 3, v0 - way * 4, 11, 1.4, WOOD_DARK, "Wood", { lod = "both", solid = true })
			post(list, "BridgeCap", s * 5.4, g + 8, v0 - way * 4, 0.5, 1.8, WOOD, "Wood", { lod = "near" })
			box(list, "BridgeKnot", "Cylinder", s * 5.4, g + 5.6, v0 - way * 4, 1.1, 1.8, 1.8, ROPE, "Fabric", { lod = "near", rz = HALF_PI })
			-- The hand rope, slack, and its frayed end swinging below.
			local a = { s * 5.4, g + 5.6, v0 - way * 4 }
			local b = { s * 5, g + 1.5, v0 + way * 7 }
			local c = { s * 4.6, g - 10, v0 + way * 10.5 }
			rod(list, "BridgeRope", a, b, 0.4, ROPE, "Fabric", { lod = "near" })
			rod(list, "BridgeRope", b, c, 0.4, ROPE, "Fabric", { lod = "near" })
			for f = 0, 2 do
				rod(list, "RopeFray", c, { c[1] + (f - 1) * 0.6, c[2] - 1.8, c[3] + way * 0.4 }, 0.14, ROPE, "Fabric", { lod = "fine" })
			end
			rod(list, "BridgeRope", { s * 4, g + 0.2, v0 - way * 3 }, { s * 4, g - 5, v0 + way * 8 }, 0.45, ROPE, "Fabric", { lod = "near" })
			rod(list, "BridgeRope", { s * 4, g - 5, v0 + way * 8 }, { s * 4, g - 20, v0 + way * 10 }, 0.45, ROPE, "Fabric", { lod = "near" })
		end
		for i = 0, 12 do
			if i == 5 or i == 9 or i == 11 then
				continue
			end
			local t = i / 12
			local y, v, tilt
			if t < 0.45 then
				y, v, tilt = g + 0.4 - t * 11, v0 - way * 2 + way * t * 22, way * 0.45
			else
				y, v, tilt = g - 5 - (t - 0.45) * 27, v0 + way * (8 + (t - 0.45) * 3.6), way * 1.42
			end
			box(list, "BridgePlank", "Block", (hash(i, way + 5) - 0.5) * 0.8, y, v, 9.4 - hash(i, 7) * 1.5, 0.4, 1.7, if i % 3 == 0 then "#9a7a52" else WOOD, "WoodPlanks", { lod = if i % 2 == 0 then "both" else "near", rx = tilt, rz = (hash(i, 8) - 0.5) * 0.22, solid = i < 2 })
		end
	end
	place(out, list, T.x, T.z, T.yaw, cx, cz)
end

-- The giant fallen tree: the way over the river. Its flat worn top is walked on.
Places.TREE = { a = { x = -6758, z = 6288 }, b = { x = -6816, z = 6512 }, r = 6.5 }
local function treePieces(out: Out, cx: number, cz: number)
	local A, B, R = Places.TREE.a, Places.TREE.b, Places.TREE.r
	local ya, yb = ground(A.x, A.z), ground(B.x, B.z)
	local top = math.max(ya, yb) + 4.6 -- the walked top's height, level all along
	local dx, dz = B.x - A.x, B.z - A.z
	local L = math.sqrt(dx * dx + dz * dz)
	local list: Out = {}
	local y = top - R - 0.05
	-- (v from the root plate, A, to the broken top, B.) The trunk in lengths, a bit thinner each.
	local N = 6
	for i = 0, N - 1 do
		local v0, v1 = L * i / N, L * (i + 1) / N
		local d = (R - i * 0.32) * 2
		rod(list, "GiantTrunk", { 0, y + i * 0.32, v0 - 0.6 }, { 0, y + i * 0.32, v1 }, d, BARK[i % 3 + 1], "Wood", { lod = "both", solid = true, shadow = true })
		-- Ridges of bark along it, and moss over its shoulders.
		for k = 0, 5 do
			local a = 0.7 + k * 0.72 + hash(i, k) * 0.3
			rod(list, "BarkRidge", { math.sin(a) * d * 0.49, y + i * 0.32 + math.cos(a) * d * 0.49, v0 + 2 }, { math.sin(a + 0.1) * d * 0.48, y + i * 0.32 + math.cos(a + 0.1) * d * 0.48, v1 - 3 }, 1.3, BARK[(i + k) % 3 + 1], "Wood", { lod = "near" })
		end
		for _, s in { -1, 1 } do
			local mv = v0 + (v1 - v0) * hash(i, 20 + s)
			box(list, "TrunkMoss", "Egg", s * (R - 2.1), y + R * 0.62, mv, 4.6, 2.4, 11 + 8 * hash(i, 30 + s), MOSS[(i + s) % 3 + 1], "Grass", { lod = "near", rz = s * -0.75 })
			if (i + s) % 2 == 0 then
				vine(list, s * R * 0.94, y + 1, mv + 5, 7 + 9 * hash(i, 40 + s), i * 9 + s)
				Jungle.fern(list, s * (R - 1.4), y + R * 0.7, mv - 7, i * 5 + s)
			end
		end
	end
	-- The worn way along the top: flat, pale, a hair over the round of it.
	box(list, "TrunkWalk", "Block", 0, top - 0.45, L / 2, 6.2, 0.9, L - 2, "#a5845c", "Wood", { lod = "both", solid = true })
	for i = 0, math.floor(L / 13) - 1 do
		box(list, "TrunkCrack", "Block", (hash(i, 51) - 0.5) * 3.6, top + 0.01, 8 + i * 13, 0.3, 0.06, 6 + 3 * hash(i, 52), "#6f5a44", "Wood", { lod = "fine", ry = (hash(i, 53) - 0.5) * 0.2 })
	end
	-- The root plate, torn up behind the near end: a disc of earth, roots reaching out of it.
	box(list, "RootPlate", "Cylinder", 0, y + 3, -4, 5, 27, 27, "#5b4531", "Ground", { lod = "both", ry = HALF_PI, solid = true })
	box(list, "RootEarth", "Egg", 0, y + 2.5, -7, 22, 21, 7, "#6b5038", "Ground", { lod = "near" })
	for i = 0, 12 do
		local a = i * math.pi * 2 / 13 + 0.2
		local r0, r1 = 9, 17 + 6 * hash(i, 61)
		local m = { math.sin(a) * r0 * 1.4, y + 3 + math.cos(a) * r0 * 1.3, -7 }
		rod(list, "TreeRoot", { math.sin(a) * 4, y + 3 + math.cos(a) * 4, -3 }, m, 2.4, BARK[i % 3 + 1], "Wood", { lod = "both" })
		if y + 3 + math.cos(a) * r1 > ya - 3 then
			rod(list, "TreeRoot", m, { math.sin(a + 0.18) * r1, y + 3 + math.cos(a + 0.18) * r1, -9 - 4 * hash(i, 62) }, 1.2, BARK[(i + 1) % 3 + 1], "Wood", { lod = "near" })
		end
	end
	-- Up onto it: rough steps cut in from the side, by the roots; and off the far end down a slope of earth.
	for _, e in { { 14, ya, -1 }, { L - 8, yb, 1 } } do
		local v, g, sd = e[1], e[2], e[3]
		local n = 5
		for i = 1, n do
			local h = g + (top - g) * i / n
			box(list, "TrunkStep", "Block", sd * (3 + (n - i) * 2.1 + 1.2), (h + g - 2) / 2 - 0.05, v, 2.6, h - g + 1.9, 7, if i % 2 == 0 then "#a5845c" else "#94744e", "Wood", { lod = if i % 2 == 0 then "both" else "near", solid = true })
		end
	end
	-- Its broken top, and dead branches along it.
	for i = 0, 8 do
		local a = i * 0.7
		rod(list, "TrunkSplinter", { math.sin(a) * 3, y + 1.8 + math.cos(a) * 3, L - 1 }, { math.sin(a) * 3.6, y + 1.8 + math.cos(a) * 3.6, L + 3 + 4 * hash(i, 71) }, 1.2, "#b9966a", "Wood", { lod = "near" })
	end
	for i, b in { { 0.3, 1 }, { 0.52, -1 }, { 0.72, 1 } } do
		local v, s = L * b[1], b[2]
		rod(list, "DeadBranch", { s * 4.5, y + 1.5, v }, { s * 14, y + 6 + i, v + 6 }, 2.2, BARK[2], "Wood", { lod = "both" })
		rod(list, "DeadBranch", { s * 14, y + 6 + i, v + 6 }, { s * 21, y + 13, v + 8 }, 1.2, BARK[1], "Wood", { lod = "near" })
		rod(list, "DeadBranch", { s * 14, y + 6 + i, v + 6 }, { s * 19, y + 5, v + 14 }, 1, BARK[3], "Wood", { lod = "near" })
		box(list, "BranchLeaves", "Egg", s * 21, y + 14, v + 8, 9, 5, 8, "#3b8f3a", "Grass", { lod = "both" })
	end
	place(out, list, A.x, A.z, math.atan2(dx, dz), cx, cz)
end

-- One of the Twin Falls: down the cliffs into the pool, from the cliff's lip toward (dx, dz) from it.
local function fall(out: Out, dx: number, dz: number, wide: number, seed: number, cx: number, cz: number)
	local P = Valley.POOL
	local len = math.sqrt(dx * dx + dz * dz)
	dx /= len
	dz /= len
	-- The rock's profile, going out from the pool's middle; the water stands off its steepest front.
	local pts: { { r: number, y: number } } = {}
	local r = P.r - 34
	local high = Valley.RIVER_Y
	while r < 330 and high < 215 do
		local h = -math.huge
		for _, a in { -wide / 2, 0, wide / 2 } do
			h = math.max(h, ground(P.x + dx * r - dz * a, P.z + dz * r + dx * a))
		end
		if h > high + 9 or #pts == 0 then
			high = math.max(high, h)
			table.insert(pts, { r = r - 3.5, y = high + 2 })
		end
		r += 2
	end
	pts[1].y = Valley.RIVER_Y - 1
	local function at(k: number, a: number, off: number): { number }
		local p = pts[k]
		return { P.x + dx * (p.r - off) - dz * a - cx, p.y, P.z + dz * (p.r - off) + dx * a - cz }
	end
	for k = 1, #pts - 1 do
		for i = -1, 1 do
			local w = wide / 3 + 1
			local s = span(out, "FallsWater", "Block", at(k, i * wide / 3, i * i + k % 2 * 0.2), at(k + 1, i * wide / 3, i * i + k % 2 * 0.2), w - k % 2 * 0.14, 1, ({ "#c4ecf7", "#a8e0f2", "#b7e7f5" })[(i + k) % 3 + 1], "Glass", { lod = "both", t = 0.12 })
			s.d += 1.5
			Kit.orient(s, { -dz, 0, dx }, (function()
				local a, b = at(k, 0, 0), at(k + 1, 0, 0)
				local ex, ey, ez = b[1] - a[1], b[2] - a[2], b[3] - a[3]
				local l = math.sqrt(ex * ex + ey * ey + ez * ez)
				ex, ey, ez = ex / l, ey / l, ez / l
				-- (Y = Z x X.)
				return { ey * dx, ez * -dz - ex * dx, -ey * -dz }
			end)(), (function()
				local a, b = at(k, 0, 0), at(k + 1, 0, 0)
				local ex, ey, ez = b[1] - a[1], b[2] - a[2], b[3] - a[3]
				local l = math.sqrt(ex * ex + ey * ey + ez * ez)
				return { ex / l, ey / l, ez / l }
			end)())
		end
		for q = 0, 3 do
			local a = (hash(seed + k, q) - 0.5) * wide * 0.9
			rod(out, "FallsStreak", at(k, a, 1.8), at(k + 1, a + 0.6, 1.8), 0.7, "#f7fdff", "SmoothPlastic", { lod = "near", t = 0.25 })
		end
		for _, s in { -1, 1 } do
			if hash(seed + k, s + 30) < 0.36 then
				local e = at(k, s * (wide / 2 + 2 + 3 * hash(k, s + 5)), -1)
				boulder(out, e[1], e[2], e[3], 2.6 + 4 * hash(seed + k, s + 9), seed + k, "near")
				Jungle.fern(out, e[1], e[2] + 2.5, e[3], seed * 3 + k)
			end
		end
	end
	-- It comes out of a dark cleft high in the rock, ivy round it.
	do
		local n = #pts
		local e = at(n, 0, -2)
		local hole = box(out, "FallsCleft", "Egg", e[1], e[2] + 6, e[3], wide * 1.2, 24, 9, "#141c1a", "SmoothPlastic", { lod = "both", ry = math.atan2(dx, dz) })
		local _ = hole
		for i = 0, 8 do
			local a = math.pi * i / 8
			local b = at(n, math.cos(a) * wide * 0.66, 0)
			boulder(out, b[1], b[2] + 3 + math.sin(a) * 15, b[3], 3.6 + 3 * hash(seed, i + 60), seed + i, "both")
			if i > 1 and i < 7 then
				vine(out, b[1] - dx * 4, b[2] + 2 + math.sin(a) * 13, b[3] - dz * 4, 5 + 8 * hash(seed, i + 70), seed * 7 + i, 0.6)
			end
		end
	end
	-- Where it lands: foam, spray, mist.
	local foot = at(1, 0, 4)
	local W = Valley.RIVER_Y
	box(out, "FallsFoam", "Cylinder", foot[1], W + 0.12, foot[3], 0.3, wide * 1.9, wide * 1.5, "#f2fbff", "SmoothPlastic", { lod = "both", rz = HALF_PI, t = 0.2 })
	box(out, "FallsFoam", "Cylinder", foot[1], W + 0.3, foot[3], 0.25, wide * 1.1, wide * 0.9, "#ffffff", "SmoothPlastic", { lod = "near", rz = HALF_PI, t = 0.05 })
	for i = -1, 1 do
		box(out, "FallsSpray", "Block", foot[1] - dz * i * wide * 0.35, W, foot[3] + dx * i * wide * 0.35, 1, 0.4, 1, "#ffffff", "SmoothPlastic", { lod = "near", t = 1, spray = { size = 4, rate = 9, speed = 20, life = 1.4, spread = 34 } })
	end
	box(out, "FallsMist", "Block", foot[1], W + 2, foot[3], 1, 0.4, 1, "#ffffff", "SmoothPlastic", { lod = "near", t = 1, spray = { size = 11, rate = 5, speed = 8, life = 2.6, spread = 75 } })
end

local function fallsPieces(out: Out, cx: number, cz: number)
	fall(out, -0.7, -0.62, 25, 3, cx, cz)
	fall(out, 0.3, -0.95, 18, 17, cx, cz)
	local P = Valley.POOL
	for i = 0, 11 do
		local a = i * math.pi / 6 + 0.3
		local r = P.r - 30 + hash(i, 5) * 5
		local x, z = P.x + math.cos(a) * r, P.z + math.sin(a) * r
		local size = 2.2 + 2.4 * hash(i, 6)
		boulder(out, x - cx, Valley.RIVER_Y - 0.6, z - cz, size, i, "near", true)
		-- (Its foot, down to the pool's bed: the water's clear.)
		local bed, up = ground(x, z), Valley.RIVER_Y - 0.4
		box(out, "ValleyRock", "Egg", x - cx, (bed + up) / 2 - 0.6, z - cz, size * 1.9, up - bed + 1.6, size * 1.7, ROCK[(i + 1) % 4 + 1], "Rock", { lod = "near", ry = i * 1.3 })
	end
end

-- The hole the river pours into, at the foot of the far wall: a rock brow over the dark.
local function holePieces(out: Out, cx: number, cz: number)
	local R = Valley.RIVER
	local x, z, tx, tz = Valley.at(R, R.len - 24)
	local W = Valley.RIVER_Y
	local list: Out = {}
	box(list, "RiverHole", "Egg", 0, W + 1, 14, 46, 34, 24, "#0d1412", "SmoothPlastic", { lod = "both" })
	for i = 0, 10 do
		local a = math.pi * i / 10
		boulder(list, math.cos(a) * 25, W + math.sin(a) * 18, 5 + 3 * hash(i, 4), 6 + 3 * hash(i, 5), i + 3, "both")
		if i > 1 and i < 9 then
			vine(list, math.cos(a) * 21, W + math.sin(a) * 15, 0.5, 5 + 7 * hash(i, 6), 300 + i, 0.5)
		end
	end
	for i = -1, 1 do
		box(list, "RiverFoam", "Egg", i * 11, W + 0.1, 1, 12, 0.7, 7, "#eaf8fb", "SmoothPlastic", { lod = "near", t = 0.25 })
		box(list, "RiverSpray", "Block", i * 11, W, 3, 1, 0.4, 1, "#ffffff", "SmoothPlastic", { lod = "near", t = 1, spray = { size = 6, rate = 4, speed = 7, life = 2, spread = 60 } })
	end
	place(out, list, x, z, math.atan2(tx, tz), cx, cz)
end

-- The pebble beach down in the gorge: smooth stones, driftwood, a serpent's head half sunk in the sand.
local function beachPieces(out: Out, cx: number, cz: number)
	local B = Valley.BEACH
	for i = 0, 54 do
		local a, r = hash(i, 1) * 6.283, math.sqrt(hash(i, 2))
		local x, z = B.x + math.cos(a) * r * B.rx * 0.95, B.z + math.sin(a) * r * B.rz * 0.95
		local g = ground(x, z)
		if g < Valley.RIVER_Y - 1.5 or g > 19 then
			continue
		end
		local s = 0.7 + 1.5 * hash(i, 3) ^ 2
		box(out, "Pebble", "Egg", x - cx, g + s * 0.15, z - cz, s * 1.7, s * 0.8, s * 1.3, ({ "#c9bfa9", "#a79c88", "#ded6c3", "#8f8775" })[i % 4 + 1], "Pebble", { lod = if s > 1.4 then "near" else "fine", ry = i })
	end
	local g = ground(B.x - 6, B.z + 18)
	rod(out, "Driftwood", { B.x - 10 - cx, g + 0.7, B.z + 12 - cz }, { B.x - cx, g + 1, B.z + 25 - cz }, 1.5, "#cdbb9c", "Wood", { lod = "near", solid = true })
	rod(out, "Driftwood", { B.x - 5 - cx, g + 0.9, B.z + 18 - cz }, { B.x - 8 - cx, g + 3.4, B.z + 22 - cz }, 0.7, "#c2ae8c", "Wood", { lod = "near" })
	Temple.head(out, B.x - 9 - cx, ground(B.x - 9, B.z - 22) - 3.2, B.z - 22 - cz, 1.1, 0.7, 0.25)
end

-- ---- The vine swings and the serpent's mouth -------------------------------------------------------

-- The only way into the temple: from the beach, stone by stone up the river on the vines hanging from
-- trees fallen across the gorge, to the stone serpent's mouth. (client/Serpent swings the vines.)
-- STONES: the tops to land on. SWINGS: between each and the next, the last onto the mouth's ledge;
-- pivot (x, y, z), the way it swings (yaw: its own +v is onward), how long the vine is.
Places.STONES = {
	{ x = -6526, y = 18, z = 6750 },
	{ x = -6514, y = 18, z = 6789 },
	{ x = -6520, y = 19, z = 6828 },
	{ x = -6533, y = 20, z = 6866 },
}
Places.MOUTH_LAND = { x = -6563, y = Valley.MOUTH.y, z = 6893 }
Places.VINE = 27
Places.SWINGS = {} :: { { x: number, y: number, z: number, yaw: number, from: number, to: any } }
for i, a in Places.STONES do
	local b = Places.STONES[i + 1] or Places.MOUTH_LAND
	Places.SWINGS[i] = { x = (a.x + b.x) / 2, y = 52 + (i % 2), z = (a.z + b.z) / 2, yaw = math.atan2(b.x - a.x, b.z - a.z), from = i, to = b }
end
Places.MOUTH = { x = -6594, y = Valley.MOUTH.y - 1.6, z = 6901, yaw = HALF_PI + 0.12, k = 1.3 }
Places.MOUTH_PROMPT = { x = -6580, y = Valley.MOUTH.y + 7, z = 6900 }
Places.MOUTH_OUT = { x = -6564, y = Valley.MOUTH.y + 0.2, z = 6898, yaw = -HALF_PI }
Places.BEACH_LAND = { x = Valley.BEACH.x + 3, y = 11, z = Valley.BEACH.z + 6, yaw = math.pi }

local function swingPieces(out: Out, cx: number, cz: number)
	for i, q in Places.STONES do
		-- A drowned column's stump: drums, a jade band, a flat top with a serpent ring on it.
		local list: Out = {}
		local drop = q.y + 8
		post(list, "SwingStump", 0, q.y - drop, 0, drop - 1.2, 8.6, STONE[i % 4 + 1], "Cobblestone", { lod = "both", solid = true })
		for b = 0, 2 do
			post(list, "StumpBand", 0, q.y - 3.4 - b * 4.4, 0, 0.8, 9.1, JADE[b % 3 + 1], "Marble", { lod = "near" })
		end
		post(list, "StumpTop", 0, q.y - 1.3, 0, 1.3, 10.6, STONE[3], "Limestone", { lod = "both", solid = true })
		for k = 0, 11 do
			local a = k / 12 * math.pi * 2
			box(list, "StumpRing", "Block", math.sin(a) * 3.6, q.y + 0.02, math.cos(a) * 3.6, 1.7, 0.14, 0.6, if k % 3 == 0 then GOLD else JADE[1], "Marble", { lod = "near", ry = a })
		end
		for k = 0, 3 do
			local a = k * 1.7 + i
			box(list, "StumpMoss", "Egg", math.sin(a) * 4.6, q.y - 0.5, math.cos(a) * 4.6, 2.8, 1.1, 2.4, MOSS[k % 3 + 1], "Grass", { lod = "near", ry = a })
			vine(list, math.sin(a) * 5.2, q.y - 0.6, math.cos(a) * 5.2, 3 + 3 * hash(i, k), i * 11 + k)
		end
		post(list, "StumpFoam", 0, Valley.RIVER_Y - 0.1, 0, 0.3, 11.4, "#dff5f2", "SmoothPlastic", { lod = "near", t = 0.45 })
		place(out, list, q.x, q.z, i, cx, cz)
	end
	-- The steps up from the beach onto the first.
	for k = 0, 3 do
		local a = Places.STONES[1]
		local x, z = a.x - 3 - k * 2.4, a.z - 6.2 - k * 2.6
		local top = a.y - 1.6 - k * 1.7
		box(out, "SwingStep", "Block", x - cx, top - 3, z - cz, 6, 6, 4.4, STONE[k % 4 + 1], "Cobblestone", { lod = "near", solid = true, ry = 0.7 })
	end
	-- The trees the vines hang from, bank to bank.
	for i, q in Places.SWINGS do
		-- (Across the gorge from the vine, each way, till it's well into the bank.)
		local ends: { [number]: { number } } = {}
		local ux, uz = math.cos(q.yaw), -math.sin(q.yaw)
		for _, s in { -1, 1 } do
			local d = 12
			while d < 78 and ground(q.x + ux * s * d, q.z + uz * s * d) < q.y - 9 do
				d += 1
			end
			ends[s] = { q.x + ux * s * (d + 8) - cx, math.max(q.y - 1, ground(q.x + ux * s * (d + 8), q.z + uz * s * (d + 8)) + 1.4), q.z + uz * s * (d + 8) - cz }
		end
		local mid = { q.x - cx, q.y + 1.4, q.z - cz }
		rod(out, "SwingTree", ends[-1], mid, 4.6, BARK[i % #BARK + 1], "Wood", { lod = "both", solid = true })
		rod(out, "SwingTree", mid, ends[1], 3.9, BARK[(i + 1) % #BARK + 1], "Wood", { lod = "both", solid = true })
		for k = 0, 8 do
			local t = k / 8
			local e = if t < 0.5 then ends[-1] else ends[1]
			local w = math.abs(t - 0.5) * 2
			local x, y, z = mid[1] + (e[1] - mid[1]) * w, mid[2] + (e[2] - mid[2]) * w, mid[3] + (e[3] - mid[3]) * w
			box(out, "SwingTreeMoss", "Egg", x, y + 2, z, 5 + 3 * hash(i, k), 1.3, 3.8, MOSS[k % 3 + 1], "Grass", { lod = "near", ry = q.yaw })
			if w > 0.25 then
				vine(out, x, y - 1.6, z, 5 + 8 * hash(k, i), i * 17 + k)
			end
			if k % 3 == 1 then
				rod(out, "SwingBranch", { x, y, z }, { x + ux * 3, y + 7, z + uz * 3 + 3 }, 1, BARK[1], "Wood", { lod = "near" })
				box(out, "SwingLeaves", "Egg", x + ux * 3, y + 8, z + uz * 3 + 3, 8, 4.4, 7, MOSS[(k + i) % 3 + 1], "LeafyGrass", { lod = "both" })
			end
		end
		rod(out, "SwingKnot", { mid[1] - math.sin(q.yaw) * 2.6, mid[2] - 0.4, mid[3] - math.cos(q.yaw) * 2.6 }, { mid[1] + math.sin(q.yaw) * 2.6, mid[2] - 0.4, mid[3] + math.cos(q.yaw) * 2.6 }, 2.2, "#4a7d31", "Wood", { lod = "near" })
	end
end
-- A swinging vine, hanging from (0, 0, 0): two cords wound together, leaves, a knot to hold.
function Places.swingVine(): Out
	local out: Out = {}
	local L = Places.VINE
	for k = 0, 8 do
		local a, b = k / 9 * L, (k + 1) / 9 * L
		for _, s in { 0, math.pi } do
			local p, q = k * 1.2 + s, (k + 1) * 1.2 + s
			rod(out, "SwingVine", { math.sin(p) * 0.3, -a, math.cos(p) * 0.3 }, { math.sin(q) * 0.3, -b, math.cos(q) * 0.3 }, 0.55, if s == 0 then "#4a7d31" else "#5e9440", "Wood", { lod = "near" })
		end
		for _, s in { -1, 1 } do
			box(out, "SwingLeaf", "Egg", s * 0.9, -a - 1, 0, 1.7, 0.3, 1, MOSS[k % 3 + 1], "Grass", { lod = "near", rz = s * -0.6, ry = k })
		end
	end
	box(out, "SwingGrip", "Egg", 0, -L, 0, 1.7, 1.9, 1.7, "#d6b45c", "Fabric", { lod = "near" })
	box(out, "SwingTail", "Egg", 0, -L - 1.7, 0, 0.8, 2.2, 0.8, "#5e9440", "Grass", { lod = "near" })
	return out
end

local function mouthPieces(out: Out, cx: number, cz: number)
	local M = Places.MOUTH
	local list: Out = {}
	Temple.head(list, 0, 0, 0, 0, M.k, 1.05)
	-- The dark behind its throat, the cliff's own stones round it, plumes carved up the rock.
	box(list, "MouthDark", "Block", 0, 9.5, -1, 12, 12, 1.4, "#14100c", "Slate", { lod = "both" })
	-- (And between the jaws, in front of where the rock's slope runs through the head.)
	box(list, "MouthDark", "Block", 0, 10.2, 6.6, 12.4, 12, 5, "#14100c", "Slate", { lod = "both" })
	for _, s in { -1, 1 } do
		for k = 0, 3 do
			box(list, "MouthJamb", "Block", s * (12.6 + 0.6 * hash(k, s + 3)), 3 + k * 5.2, 1.5 - k * 0.4, 6.2, 5, 9 - k, STONE[k % 4 + 1], "Cobblestone", { lod = "both", solid = true, ry = s * 0.12 })
		end
		for f = 0, 4 do
			box(list, "MouthPlume", "Block", s * (4.4 + f * 4.6), 29.5 - f * 3.4, -3 + f * 0.5, 3.4, 12, 1.6, if f % 2 == 0 then JADE[1] else GOLD, "Slate", { lod = "both", rz = s * -(0.22 + f * 0.2) })
		end
		-- Braziers either side of the ledge.
		Temple.brazier(list, s * 13, 1.6, 17)
		vine(list, s * 8, 21, 6, 8, 70 + s)
		vine(list, s * 11, 25, 3, 12, 80 + s)
	end
	box(list, "MouthPlume", "Block", 0, 31.5, -3, 3.4, 13, 1.7, GOLD, "Slate", { lod = "both" })
	-- A ramp of worn steps up onto its tongue.
	for k = 0, 2 do
		box(list, "MouthStep", "Block", 0, 0.9 + k * 1.3 - 0.4, 30 - k * 2.2, 11 - k % 2 * 0.12, 2 + k * 1.3, 2.6, STONE[k + 1], "Limestone", { lod = "near", solid = true })
	end
	local walk = box(list, "MouthWalk", "Wedge", 0, 3.4, 29.4, 10, 4.4, 8, STONE[2], "Limestone", { lod = "near", solid = true, t = 1 })
	walk.ry = math.pi
	for _, p in list do
		p.y += M.y
	end
	place(out, list, M.x, M.z, M.yaw, cx, cz)
end

-- ---- The ruins, the lookout, the springs, the glade -------------------------------------------------

local function ruinsPieces(out: Out, cx: number, cz: number)
	local R = Valley.RUINS
	local function wall(x0: number, z0: number, x1: number, z1: number, H: number, seed: number)
		local len = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
		local ry = math.atan2(-(z1 - z0), x1 - x0)
		local n = math.floor(len / 5)
		for i = 0, n - 1 do
			local t = (i + 0.5) / n
			local x, z = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
			local g = ground(x, z)
			local courses = math.max(1, math.floor(H * (0.3 + 0.7 * math.abs(math.sin(i * 1.1 + seed))) / 2.4))
			for c = 0, courses - 1 do
				box(out, "RuinBlock", "Block", x - cx, g - 0.8 + c * 2.4 + 1.2, z - cz, len / n - 0.15, 2.3, 3 - c * 0.08, STONE[(i + c + seed) % 4 + 1], "Cobblestone", { lod = if c == 0 or c == courses - 1 then "both" else "near", solid = true, ry = ry + (hash(i + seed, c) - 0.5) * 0.05 })
			end
			if i % 2 == 0 then
				box(out, "RuinMoss", "Egg", x - cx, g - 0.8 + courses * 2.4 + 0.1, z - cz, 5, 1, 3.4, MOSS[i % 3 + 1], "Grass", { lod = "near", ry = ry })
			end
		end
	end
	wall(R.x - 46, R.z - 40, R.x + 20, R.z - 46, 13, 1)
	wall(R.x - 48, R.z - 32, R.x - 42, R.z + 34, 10, 5)
	wall(R.x + 34, R.z - 30, R.x + 40, R.z + 6, 9, 9)
	wall(R.x - 14, R.z + 44, R.x + 30, R.z + 38, 8, 13)
	-- A court of columns, some still carrying their beam; one down in drums.
	for i = 0, 7 do
		local x, z = R.x - 24 + (i % 4) * 16, R.z - 16 + (i // 4) * 32
		local g = ground(x, z)
		local h = if i == 2 then 6 elseif i == 5 then 9 else 17
		box(out, "ColumnFoot", "Block", x - cx, g + 0.6, z - cz, 5.4, 1.8, 5.4, STONE[4], "Limestone", { lod = "near", solid = true })
		post(out, "RuinColumn", x - cx, g + 1, z - cz, h, 3.6, STONE[i % 4 + 1], "Cobblestone", { lod = "both", solid = true })
		for b = 1, math.floor(h / 4) do
			post(out, "ColumnBand", x - cx, g + b * 4, z - cz, 0.7, 3.95, JADE[b % 3 + 1], "Marble", { lod = "near" })
		end
		if h > 10 then
			box(out, "ColumnCap", "Block", x - cx, g + 1.9 + h, z - cz, 5.2, 1.9, 5.2, STONE[1], "Limestone", { lod = "both" })
		end
		vine(out, x + 2 - cx, g + h + 1, z - cz, h * 0.8, 60 + i)
	end
	for _, z in { -16, 16 } do
		local g = math.max(ground(R.x + 8, R.z + z), ground(R.x + 24, R.z + z), ground(R.x - 24, R.z + z))
		local x = if z < 0 then R.x - 16 else R.x + 16
		box(out, "RuinBeam", "Block", x - cx, g + 21, R.z + z - cz, 21, 2.6, 4, STONE[2], "Limestone", { lod = "both" })
	end
	for d = 0, 2 do
		local x, z = R.x + 12 + d * 6, R.z - 6 + d * 3
		box(out, "ColumnDrum", "Cylinder", x - cx, ground(x, z) + 1.6, z - cz, 5, 3.6, 3.6, STONE[d + 1], "Cobblestone", { lod = "near", solid = true, ry = 0.4 + d * 0.3 })
	end
	-- In the middle, an old offering stone with a serpent on it.
	local g = ground(R.x, R.z)
	box(out, "OfferingStone", "Cylinder", R.x - cx, g + 1.4, R.z - cz, 3.4, 13, 13, STONE[3], "Limestone", { lod = "both", solid = true, rz = HALF_PI })
	box(out, "OfferingRing", "Cylinder", R.x - cx, g + 3.2, R.z - cz, 0.4, 10.5, 10.5, JADE[2], "Marble", { lod = "near", rz = HALF_PI })
	Temple.head(out, R.x - cx, g + 3.3, R.z - 3 - cz, 0.5, 0.5, 0.4)
	for i = 0, 11 do
		local x, z = R.x + (hash(i, 81) - 0.5) * 90, R.z + (hash(i, 82) - 0.5) * 84
		local s = 1.6 + 2 * hash(i, 83)
		box(out, "Rubble", "Block", x - cx, ground(x, z) + s * 0.25, z - cz, s * 1.5, s, s * 1.2, STONE[i % 4 + 1], "Cobblestone", { lod = "near", ry = i, rz = 0.2 })
	end
end

-- The lookout: a great tree with a deck round it, a ladder up, a rail and a spyglass.
Places.LOOKOUT = { x = -7038, z = 7214 }
local function lookoutPieces(out: Out, cx: number, cz: number)
	local L = Places.LOOKOUT
	local g = ground(L.x, L.z)
	local x, z = L.x - cx, L.z - cz
	Jungle.canopyTree(out, x, g, z, 5, 2.5)
	local deck = g + 40
	for i = 0, 11 do
		local a = i * math.pi / 6
		-- (Boards fanned round the trunk; posts, rails and braces at their ends.)
		box(out, "DeckBoard", "Block", x + math.sin(a) * 9.5, deck - 0.4 - i % 2 * 0.04, z + math.cos(a) * 9.5, 6.9, 0.8, 11, if i % 2 == 0 then WOOD else "#9a7a52", "WoodPlanks", { lod = "both", solid = true, ry = a })
		local px, pz = x + math.sin(a) * 14.3, z + math.cos(a) * 14.3
		post(out, "DeckPost", px, deck, pz, 4, 0.6, WOOD_DARK, "Wood", { lod = "near", solid = true })
		rod(out, "DeckBrace", { x + math.sin(a) * 3.4, deck - 11, z + math.cos(a) * 3.4 }, { px, deck - 0.8, pz }, 0.8, WOOD_DARK, "Wood", { lod = if i % 3 == 0 then "both" else "near" })
		if i ~= 0 then
			local b = a + math.pi / 6
			if i ~= 11 then
				for _, h in { 1.9, 3.8 } do
					rod(out, "DeckRail", { px, deck + h, pz }, { x + math.sin(b) * 14.3, deck + h, z + math.cos(b) * 14.3 }, 0.35, ROPE, "Fabric", { lod = "near" })
				end
				box(out, "DeckGuard", "Block", x + math.sin(a + math.pi / 12) * 13.9, deck + 2.5, z + math.cos(a + math.pi / 12) * 13.9, 7.4, 5, 0.4, WOOD, "Wood", { lod = "near", solid = true, t = 1, ry = a + math.pi / 12 })
			end
		end
	end
	-- The ladder, up through the gap in the rail on the path's side.
	local a = math.pi / 12
	local lx, lz = x + math.sin(a) * 15.6, z + math.cos(a) * 15.6
	box(out, "LadderClimb", "Truss", lx, (g + deck + 2) / 2, lz, 2, deck + 2 - g, 2, WOOD, "Wood", { lod = "near", solid = true, t = 1, ry = a })
	for _, s in { -1, 1 } do
		rod(out, "LadderSide", { lx + math.cos(a) * s * 1.6, g - 1, lz - math.sin(a) * s * 1.6 }, { lx + math.cos(a) * s * 1.6, deck + 3.4, lz - math.sin(a) * s * 1.6 }, 0.5, WOOD_DARK, "Wood", { lod = "both" })
	end
	for r = 1, 19 do
		rod(out, "LadderRung", { lx - math.cos(a) * 1.6, g + r * 2.05, lz + math.sin(a) * 1.6 }, { lx + math.cos(a) * 1.6, g + r * 2.05, lz - math.sin(a) * 1.6 }, 0.36, WOOD, "Wood", { lod = "near" })
	end
	-- A spyglass on its stand, trained on the temple's roof.
	local ty = math.atan2(Valley.TEMPLE.x - L.x, Valley.TEMPLE.z - L.z)
	local sx, sz = x + math.sin(ty) * 11.5, z + math.cos(ty) * 11.5
	post(out, "SpyglassStand", sx, deck, sz, 3.4, 0.4, "#7a5a2e", "Metal", { lod = "near" })
	rod(out, "Spyglass", { sx - math.sin(ty) * 1.8, deck + 3.4, sz - math.cos(ty) * 1.8 }, { sx + math.sin(ty) * 1.6, deck + 4, sz + math.cos(ty) * 1.6 }, 0.6, GOLD, "Metal", { lod = "near" })
	rod(out, "Spyglass", { sx + math.sin(ty) * 1.4, deck + 3.95, sz + math.cos(ty) * 1.4 }, { sx + math.sin(ty) * 2.6, deck + 4.2, sz + math.cos(ty) * 2.6 }, 0.85, GOLD, "Metal", { lod = "near" })
end

local function springsPieces(out: Out, cx: number, cz: number)
	local S = Valley.SPRINGS
	for i, p in { { 4, -8, 23, 1.9 }, { -28, 15, 15, 1.1 }, { 15, 28, 12, 0.6 } } do
		local x, z, r = S.x + p[1], S.z + p[2], p[3]
		local y = S.y + p[4]
		-- Each basin's stepped mineral rim, its water, and a paler shallow in the middle.
		box(out, "SpringStep", "Cylinder", x - cx, y - 2, z - cz, 3, r * 2 + 4, r * 2 + 4, "#b7a985", "Limestone", { lod = "both", solid = true, rz = HALF_PI })
		box(out, "SpringWater", "Cylinder", x - cx, y - 0.15, z - cz, 0.6, r * 2 + 1, r * 2 + 1, "#4fd0c4", "Glass", { lod = "both", rz = HALF_PI, t = 0.15 })
		box(out, "SpringWater", "Cylinder", x - cx, y + 0.18, z - cz, 0.08, r * 1.1, r * 1.1, "#a5f0e2", "Glass", { lod = "near", rz = HALF_PI, t = 0.35 })
		-- The rim: weathered mineral stones of every size, mossy here and there, with loose ones outside.
		local n = math.floor(r * 1.25)
		for k = 0, n - 1 do
			local a = (k + 0.5 * hash(k, 90 + i)) * math.pi * 2 / n
			local big = 0.75 + 0.7 * hash(k, 91 + i)
			local e = r + 1.6 + 1.4 * hash(k, 92 + i)
			box(out, "SpringRim", "Egg", x + math.cos(a) * e - cx, y - 0.2 + 0.5 * hash(k, 93), z + math.sin(a) * e - cz, 5.4 * big, 2.3 * big + 0.6, 4.6 * big, ({ "#cbbf9f", "#b7a985", "#d8cca8", "#a89c80" })[math.floor(hash(k, 94 + i) * 4) % 4 + 1], "Limestone", { lod = if k % 3 == 0 then "both" else "near", ry = HALF_PI - a + (hash(k, 95) - 0.5), rz = (hash(k, 96) - 0.5) * 0.4, solid = true })
			if hash(k, 97 + i) > 0.72 then
				boulder(out, x + math.cos(a + 0.1) * (e + 3.4) - cx, S.y + 0.2, z + math.sin(a + 0.1) * (e + 3.4) - cz, 1.3 + 1.6 * hash(k, 98), k * 5 + i, "near", true)
			end
		end
		for k = 0, 2 do
			local a = k * 2.1 + i
			box(out, "SpringSteam", "Block", x + math.cos(a) * r * 0.5 - cx, y + 0.4, z + math.sin(a) * r * 0.5 - cz, 1, 0.4, 1, "#ffffff", "SmoothPlastic", { lod = "near", t = 1, spray = { size = 5, rate = 2, speed = 9, life = 2.4, spread = 30 } })
		end
	end
	for i = 0, 6 do
		local a = i * 0.9 + 0.5
		local x, z = S.x + math.cos(a) * 46, S.z + math.sin(a) * 46
		if i % 2 == 0 then
			Jungle.flowerBush(out, x - cx, ground(x, z), z - cz, 500 + i)
		else
			boulder(out, x - cx, ground(x, z) + 0.6, z - cz, 3 + 2 * hash(i, 7), i, "near", true)
		end
	end
end

-- The landing glade: a ring of old standing stones, a jade serpent laid in the grass inside it.
local function gladePieces(out: Out, cx: number, cz: number)
	local G = Valley.GLADE
	local y = Valley.FLOOR_Y
	-- (Open toward the temple, where the leap comes in, and toward the track out.)
	local inA = math.atan2(Valley.TEMPLE.z - G.z, Valley.TEMPLE.x - G.x)
	local outA = math.atan2(7105 - G.z, -6360 - G.x)
	for i = 0, 17 do
		local a = i * math.pi / 9
		local function near(b: number, w: number): boolean
			local d = (a - b + math.pi) % (math.pi * 2) - math.pi
			return math.abs(d) < w
		end
		if near(inA, 0.62) or near(outA, 0.3) then
			continue
		end
		local x, z = G.x + math.cos(a) * 76, G.z + math.sin(a) * 76
		local h = 9 + 5 * hash(i, 3)
		box(out, "GladeStone", "Block", x - cx, y + h / 2 - 1, z - cz, 5.4, h + 1, 3.2, STONE[i % 4 + 1], "Cobblestone", { lod = "both", solid = true, ry = HALF_PI - a, rz = (hash(i, 4) - 0.5) * 0.16 })
		box(out, "GladeEye", "Cylinder", x - math.cos(a) * 1.7 - cx, y + h * 0.62, z - math.sin(a) * 1.7 - cz, 0.4, 2.8, 2.8, JADE[i % 3 + 1], "Marble", { lod = "near", ry = -a })
		box(out, "GladeMoss", "Egg", x - cx, y + h - 0.5, z - cz, 5, 1.2, 3.6, MOSS[i % 3 + 1], "Grass", { lod = "near", ry = HALF_PI - a })
	end
	for i = 0, 63 do
		local t = i / 63
		local a = t * 11 + 0.6
		local r = 9 + 46 * t
		box(out, "GladeSerpent", "Block", G.x + math.cos(a) * r - cx, y + 0.12 + i % 2 * 0.03, G.z + math.sin(a) * r - cz, 0.18 * r + 0.7, 0.5, 4.4, JADE[i % 3 + 1], "Marble", { lod = if i % 2 == 0 then "both" else "near", ry = -a + HALF_PI })
	end
	for _, e in { -1, 1 } do
		box(out, "GladeSerpentEye", "Cylinder", G.x + e * 1.6 + 5 - cx, y + 0.45, G.z + 4 - cz, 0.3, 1.8, 1.8, GOLD, "Slate", { lod = "near", rz = HALF_PI })
	end
end

-- Parrots and toucans on the wing, for client/LostValley: each wheels round (x, z) at height y, r out.
-- The first two circle over the Vine Gate, seen from the farms' south-west bend: the rumour's parrots.
function Places.birds(): { { [string]: any } }
	local G = Places.GATE
	local out = {}
	local function add(x: number, y: number, z: number, r: number, look: string)
		local n = #out + 1
		table.insert(out, { x = x, y = y, z = z, r = r, look = look, speed = (if n % 2 == 0 then 1 else -1) * (0.4 + hash(n, 41) * 0.2), phase = hash(n, 42) * 40, gate = n <= 2 })
	end
	add(G.x + 26, G.y + 46, G.z - 26, 17, "parrot")
	add(G.x + 34, G.y + 38, G.z - 20, 22, "parrot")
	for i, p in { { -6300, 6420 }, { -6420, 6560 }, { -6560, 6700 }, { -6690, 6560 }, { -6840, 6640 }, { -7040, 6560 }, { -6700, 7010 }, { -6430, 7000 }, { -7000, 7060 }, { -7130, 6420 } } do
		local g = math.max(Valley.FLOOR_Y, ground(p[1], p[2]))
		add(p[1], g + 44 + hash(i, 43) * 26, p[2], 22 + hash(i, 44) * 26, if i % 3 == 0 then "toucan" else "parrot")
	end
	return out
end

-- Where warm mist drifts, for client/LostValley: { x, y, z, how wide, how thick }.
function Places.mist(): { { number } }
	local G = Places.GATE
	local P, S = Valley.POOL, Valley.SPRINGS
	return {
		{ G.x - G.nx * 6, G.y + 1, G.z - G.nz * 6, 26, 1.3 },
		{ G.x - G.nx * 20, G.y + 1, G.z - G.nz * 20, 30, 0.8 },
		{ P.x, Valley.RIVER_Y + 1, P.z, 70, 1.6 },
		{ P.x + 50, Valley.RIVER_Y + 1, P.z + 50, 50, 0.8 },
		{ S.x - 16, S.y + 1, S.z - 6, 26, 0.9 },
		{ S.x + 18, S.y + 1, S.z + 14, 26, 0.9 },
		{ Valley.MOUTH.x + 8, Valley.MOUTH.y - 6, Valley.MOUTH.z - 6, 24, 0.7 },
	}
end

-- The leap: out of the blind doorway high on the temple's glade side in the Basilisk, over the river,
-- down in the landing glade (feet; yaw as a character's, which faces -z).
do
	local x, z = Valley.fromTemple(-47, 4)
	local G = Valley.GLADE
	local dx, dz = G.x - x, G.z - z
	local d = math.sqrt(dx * dx + dz * dz)
	dx, dz = dx / d, dz / d
	local yaw = math.atan2(-dx, -dz)
	Places.LAUNCH = { x = x, y = Temple.TOP + 6, z = z, yaw = yaw }
	Places.LANDING = { x = G.x - dx * 52, y = Valley.FLOOR_Y + 0.4, z = G.z - dz * 52, yaw = yaw }
	Places.LEAP = { time = 3.6, high = 46 }
end
-- Where they are `t` of the way over (0 to 1): feet, and how steeply they're climbing (radians).
function Places.leapAt(t: number): (number, number, number, number)
	local A, B, L = Places.LAUNCH, Places.LANDING, Places.LEAP
	local x, z = A.x + (B.x - A.x) * t, A.z + (B.z - A.z) * t
	local y = A.y + (B.y - A.y) * t + 4 * L.high * t * (1 - t)
	local flat = math.sqrt((B.x - A.x) ^ 2 + (B.z - A.z) ^ 2)
	return x, y, z, math.atan2(B.y - A.y + 4 * L.high * (1 - 2 * t), flat)
end

function Places.spots(): { { [string]: any } }
	local out = {}
	local G = Places.GATE
	table.insert(out, spot("vinegate", G.x, G.z, gatePieces))
	local STEP = 108
	for s = Valley.TUNNEL_IN + 24, Valley.TUNNEL.len - 40, STEP do
		local s1 = math.min(s + STEP, Valley.TUNNEL.len - 30)
		local x, z = Valley.at(Valley.TUNNEL, (s + s1) / 2)
		table.insert(out, spot("valleytunnel", x, z, function(list: Out, cx: number, cz: number)
			tunnelPieces(list, s, s1, cx, cz)
		end))
	end
	table.insert(out, spot("valleyledge", Valley.LEDGE.x, Valley.LEDGE.z, ledgePieces))
	table.insert(out, spot("quillcamp", Valley.CAMP.x, Valley.CAMP.z, campPieces))
	local bx, bz = Valley.fromTemple(0, 370)
	table.insert(out, spot("snappedbridge", bx, bz, bridgePieces, { far = true }))
	local T = Places.TREE
	table.insert(out, spot("fallentree", (T.a.x + T.b.x) / 2, (T.a.z + T.b.z) / 2, treePieces, { far = true }))
	table.insert(out, spot("twinfalls", Valley.POOL.x, Valley.POOL.z, fallsPieces, { far = true }))
	local R = Valley.RIVER
	table.insert(out, spot("riverhole", R.x[#R.x], R.z[#R.z], holePieces))
	table.insert(out, spot("pebblebeach", Valley.BEACH.x, Valley.BEACH.z, beachPieces))
	table.insert(out, spot("vineswings", -6522, 6812, swingPieces))
	table.insert(out, spot("serpentmouth", Places.MOUTH.x, Places.MOUTH.z, mouthPieces, { far = true }))
	table.insert(out, spot("valleyruins", Valley.RUINS.x, Valley.RUINS.z, ruinsPieces, { far = true }))
	table.insert(out, spot("lookouttree", Places.LOOKOUT.x, Places.LOOKOUT.z, lookoutPieces, { far = true }))
	table.insert(out, spot("warmsprings", Valley.SPRINGS.x, Valley.SPRINGS.z, springsPieces))
	table.insert(out, spot("landingglade", Valley.GLADE.x, Valley.GLADE.z, gladePieces, { far = true }))
	for _, s in out do
		s.valley = s.kind ~= "vinegate" and s.kind ~= "valleytunnel"
	end
	return Kit.dressSpots(out)
end

return Places
