--!strict
-- What Fathom (shared/Fathom) is built from: glass tunnels in brass ribs, sea lanterns, corals,
-- kelp, rocks, streams of bubbles, seahorse statues, and what the sea has done to the town's shops
-- (which stand on shared/PastKit's), as pieces in shared/IslandKit's shape, each in its caller's
-- frame (u, v flat, y up). shared/FathomTown and shared/FathomGate lay it out. Plain arithmetic, so
-- the tests and preview tools can use it.
--
-- lod: "near" (close up), "both" (near, and the simple shape further off), "mid" (only further
-- off), "fine" (the smallest trimmings, only right up close).

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Kit = shared("IslandKit")
local Past = shared("PastKit")

local F = {}

type Piece = { [string]: any }
type Out = { Piece }
type More = { [string]: any }

local PI, HALF_PI = math.pi, math.pi / 2
local box, post, span, rod, blade, hash, shade = Kit.box, Kit.post, Kit.span, Kit.rod, Kit.blade, Kit.hash, Kit.shade

local BRASS, BRASS_DARK = "#b98a3e", "#7d5c2c"
local VERDIGRIS = "#4f9484" -- old brass gone green
local PANE = "#bfeef4"
local GLOW, WARM = "#7ff0ff", "#ffd48a"
local ROCKS = { "#3c5a66", "#345059", "#466874", "#2e464f" }
local SAND = "#b9ad8c"
local CORAL = { "#ff6f61", "#ffa24d", "#c86bfa", "#ff86c2", "#3fd0c0", "#f7d154" }
local KELP = { "#3f8a4a", "#2f7a52", "#5a9a3e", "#2c6b4c" }
F.BRASS, F.BRASS_DARK, F.VERDIGRIS, F.GLOW, F.WARM, F.SAND, F.PANE, F.ROCKS, F.CORAL = BRASS, BRASS_DARK, VERDIGRIS, GLOW, WARM, SAND, PANE, ROCKS, CORAL

local function pick(list: { any }, seed: number, k: number): any
	return list[math.floor(hash(seed, k) * #list) + 1]
end
F.pick = pick

-- A flat slab from (u0, v0) to (u1, v1), its top at y.
function F.slab(out: Out, n: string, u0: number, u1: number, v0: number, v1: number, y: number, thick: number, c: string, m: string?, more: More?): Piece
	local e: More = { lod = "both", solid = true }
	for k, x in (more or {}) :: More do
		e[k] = x
	end
	return box(out, n, "Block", (u0 + u1) / 2, y - thick / 2, (v0 + v1) / 2, math.abs(u1 - u0), thick, math.abs(v1 - v0), c, m, e)
end

-- A ring of straight pieces lying flat round (u, v): its middle line's radius r, w across, its top
-- at y. from, to: the part of the circle (0 is +v, turning toward +u).
function F.ring(out: Out, n: string, u: number, v: number, r: number, w: number, y: number, thick: number, c: string, m: string?, count: number, more: More?, from: number?, to: number?)
	local a0, a1 = from or 0, to or PI * 2
	local each = (a1 - a0) / count
	for k = 0, count - 1 do
		local an = a0 + (k + 0.5) * each
		local e: More = { lod = "both", solid = true }
		for key, x in (more or {}) :: More do
			e[key] = x
		end
		local p = box(out, n, "Block", u + math.sin(an) * r, y - thick / 2 - (k % 2) * 0.008, v + math.cos(an) * r, 2 * (r + w / 2) * math.tan(each / 2) + 0.05, thick, w, c, m, e)
		p.ry = an
	end
end

-- A round slab, its top at y.
function F.disc(out: Out, n: string, u: number, v: number, r: number, y: number, thick: number, c: string, m: string?, more: More?): Piece
	local e: More = { lod = "both", solid = true }
	for k, x in (more or {}) :: More do
		e[k] = x
	end
	return post(out, n, u, y - thick, v, thick, r * 2, c, m, e)
end
local disc = F.disc

-- ---- What grows ---------------------------------------------------------------------------------

-- A branching coral: a stem forking twice, a bright bead on every tip.
function F.branch(out: Out, u: number, y: number, v: number, seed: number, size: number?)
	local k = (size or 1) * (0.8 + 0.5 * hash(seed, 1))
	local c = pick(CORAL, seed, 2)
	local tip = shade(c, 1.35)
	for i = 0, 2 do
		local an = seed + i * 2.1 + hash(seed, 10 + i) * 0.6
		local lean = 0.35 + hash(seed, 20 + i) * 0.35
		local a = { u + math.sin(an) * 0.2 * k, y - 0.2, v + math.cos(an) * 0.2 * k }
		local b = { u + math.sin(an) * lean * 2.6 * k, y + 2 * k, v + math.cos(an) * lean * 2.6 * k }
		rod(out, "Coral", a, b, 0.62 * k, c, "SmoothPlastic", { lod = "near" })
		for j = -1, 1, 2 do
			local a2 = an + j * 0.7
			local e = { b[1] + math.sin(a2) * 1.1 * k, b[2] + (1.3 + 0.5 * hash(seed, i * 5 + j)) * k, b[3] + math.cos(a2) * 1.1 * k }
			rod(out, "Coral", b, e, 0.42 * k, c, "SmoothPlastic", { lod = "near" })
			box(out, "CoralTip", "Ball", e[1], e[2], e[3], 0.56 * k, 0.56 * k, 0.56 * k, tip, "Neon", { lod = "fine" })
		end
	end
	box(out, "CoralFar", "Egg", u, y + 1.5 * k, v, 3.4 * k, 3.2 * k, 3.4 * k, c, "SmoothPlastic", { lod = "mid" })
end

-- A sea fan: flat ribs spread from one foot, thin webbing between them.
function F.fan(out: Out, u: number, y: number, v: number, seed: number, size: number?)
	local k = (size or 1) * (0.8 + 0.5 * hash(seed, 1))
	local c = pick({ "#c86bfa", "#ff86c2", "#ff6f61", "#f7d154" }, seed, 2)
	local ry = hash(seed, 3) * PI
	local cu, cv = math.cos(ry), -math.sin(ry)
	for i = -3, 3 do
		local an = i * 0.3
		local len = (4.2 - math.abs(i) * 0.35) * k
		local e = { u + cu * math.sin(an) * len, y + math.cos(an) * len, v + cv * math.sin(an) * len }
		rod(out, "SeaFanRib", { u, y - 0.1, v }, e, 0.2 * k, c, "SmoothPlastic", { lod = "near" })
		if i < 3 then
			local m = an + 0.15
			local web = box(out, "SeaFanWeb", "Block", u + cu * math.sin(m) * len * 0.52, y + math.cos(m) * len * 0.52, v + cv * math.sin(m) * len * 0.52, 0.22 * len, len * 0.9, 0.06, shade(c, 0.8), "Fabric", { lod = "near" })
			web.ry, web.rz = ry, -m
		end
	end
end

-- Tube sponges: a clump of open pipes.
function F.tubes(out: Out, u: number, y: number, v: number, seed: number, size: number?)
	local k = (size or 1) * (0.8 + 0.5 * hash(seed, 1))
	local c = pick({ "#f7d154", "#3fd0c0", "#ff86c2", "#8f7bff" }, seed, 2)
	for i = 0, 4 do
		local an = i * 1.26 + seed
		local h = (1.6 + 2.2 * hash(seed, 5 + i)) * k
		local r = if i == 0 then 0 else 0.95 * k
		local pu, pv = u + math.sin(an) * r, v + math.cos(an) * r
		post(out, "Sponge", pu, y - 0.3, pv, h + 0.3, 0.95 * k, c, "SmoothPlastic", { lod = if i < 2 then "both" else "near" })
		post(out, "SpongeLip", pu, y + h - 0.16, pv, 0.24, 1.12 * k, shade(c, 1.15), "SmoothPlastic", { lod = "fine" })
		post(out, "SpongeHole", pu, y + h + 0.06, pv, 0.05, 0.72 * k, shade(c, 0.4), "SmoothPlastic", { lod = "fine" })
	end
end

-- A brain coral: a dome with a groove or two over it.
function F.brain(out: Out, u: number, y: number, v: number, seed: number, size: number?)
	local k = (size or 1) * (0.7 + 0.8 * hash(seed, 1))
	local c = pick({ "#e58a6a", "#d9b45a", "#8fc27a", "#d47fb0" }, seed, 2)
	box(out, "BrainCoral", "Egg", u, y + 0.5 * k, v, 3.6 * k, 2.7 * k, 3.4 * k, c, "Pebble", { lod = "both" })
	for i = 0, 2 do
		local p = box(out, "BrainGroove", "Egg", u, y + 0.52 * k, v, 3.68 * k, 2.76 * k, 0.24 * k, shade(c, 0.7), "SmoothPlastic", { lod = "fine" })
		p.ry = i * PI / 3 + seed
	end
end

-- A starfish lying on something level.
function F.star(out: Out, u: number, y: number, v: number, seed: number, size: number?)
	local k = size or 1
	local c = pick({ "#ff7a4d", "#ffb347", "#e0568a", "#b77bff" }, seed, 2)
	for i = 0, 4 do
		local an = i * PI * 0.4 + seed
		blade(out, "StarArm", { u, y + 0.14, v }, { u + math.sin(an) * 1.05 * k, y + 0.1, v + math.cos(an) * 1.05 * k }, 0.42 * k, 0, 0, c, "Pebble", { lod = "fine" })
	end
	box(out, "StarHeart", "Egg", u, y + 0.16, v, 0.72 * k, 0.32 * k, 0.72 * k, shade(c, 1.12), "Pebble", { lod = "fine" })
end

-- One strand of kelp, `tall` high: a stalk curving up with leaves off both sides, little floats.
function F.kelp(out: Out, u: number, y: number, v: number, seed: number, tall: number?)
	local h = tall or (16 + 14 * hash(seed, 1))
	local c = pick(KELP, seed, 2)
	local dir = hash(seed, 3) * PI * 2
	local n = math.max(4, math.floor(h / 5))
	local prev = { u, y - 0.4, v }
	for i = 1, n do
		local t = i / n
		local sway = math.sin(t * 2.6 + seed) * h * 0.07
		local q = { u + math.sin(dir) * sway, y + h * t, v + math.cos(dir) * sway }
		rod(out, "KelpStalk", prev, q, 0.34 - 0.16 * t, shade(c, 0.75), "SmoothPlastic", { lod = "near" })
		for s = -1, 1, 2 do
			local an = seed * 1.7 + i * 1.3 + (if s > 0 then 0 else PI)
			local len = 4.6 * (1.15 - 0.5 * t)
			-- (Up and out from the stalk, then its tip bent over, narrower.)
			local green, l = if (i + s) % 2 == 0 then c else shade(c, 1.2), if i % 2 == 0 then "near" else "fine"
			local from = { q[1], q[2] - 0.6, q[3] }
			local mid = { q[1] + math.sin(an) * len * 0.44, q[2] + len * 0.55, q[3] + math.cos(an) * len * 0.44 }
			local tip = { q[1] + math.sin(an + s * 0.3) * len * 0.98, q[2] + len * 0.68, q[3] + math.cos(an + s * 0.3) * len * 0.98 }
			blade(out, "KelpLeaf", from, mid, 0.72, s * 0.35, 0, green, "SmoothPlastic", { lod = l })
			blade(out, "KelpLeaf", mid, tip, 0.44, s * 0.35, 0, green, "SmoothPlastic", { lod = l })
		end
		prev = q
	end
	-- (Further off: two tall flat ribbons.)
	for s = 0, 1 do
		local p = box(out, "KelpFar", "Block", u + math.sin(dir) * h * 0.03, y + h / 2, v + math.cos(dir) * h * 0.03, 2.4, h, 0.2, c, "SmoothPlastic", { lod = "mid" })
		p.ry, p.rz = seed + s * HALF_PI, (hash(seed, 9) - 0.5) * 0.16
	end
end

-- A tuft of sea grass.
function F.grass(out: Out, u: number, y: number, v: number, seed: number)
	for i = 0, 5 do
		local an, h = i * 1.05 + seed, 1.4 + 1.8 * hash(seed, 4 + i)
		blade(out, "SeaGrass", { u + math.sin(an) * 0.4, y - 0.1, v + math.cos(an) * 0.4 }, { u + math.sin(an) * 1.1, y + h, v + math.cos(an) * 1.1 }, 0.34, 0, 0, pick(KELP, seed, 30 + i), "SmoothPlastic", { lod = "fine" })
	end
end

-- A boulder: two or three worn lumps grown into each other.
function F.rock(out: Out, u: number, y: number, v: number, seed: number, size: number, solid: boolean?)
	local n = 2 + math.floor(hash(seed, 1) * 2)
	for i = 0, n - 1 do
		local k = size * (1 - i * 0.24)
		local an = seed + i * 2.2
		local r = if i == 0 then 0 else size * 0.42
		local p = box(out, "SeaRock", "Block", u + math.sin(an) * r, y + k * 0.26, v + math.cos(an) * r, k, k * (0.75 + 0.3 * hash(seed, 7 + i)), k * 0.86, pick(ROCKS, seed, 11 + i), "Slate", { lod = if i == 0 then "both" else "near", solid = solid and i == 0 })
		p.ry, p.rz, p.rx = an, (hash(seed, 15 + i) - 0.5) * 0.7, (hash(seed, 19 + i) - 0.5) * 0.7
	end
end

-- A little garden of whatever grows, `n` things within r of (u, v).
function F.reef(out: Out, u: number, y: number, v: number, seed: number, r: number, n: number, size: number?)
	for i = 1, n do
		local an, d = hash(seed, i * 3) * PI * 2, r * math.sqrt(hash(seed, i * 3 + 1))
		local pu, pv = u + math.sin(an) * d, v + math.cos(an) * d
		local s = seed * 13 + i
		local k = math.floor(hash(seed, i * 3 + 2) * 6)
		if k == 0 then
			F.branch(out, pu, y, pv, s, size)
		elseif k == 1 then
			F.fan(out, pu, y, pv, s, size)
		elseif k == 2 then
			F.tubes(out, pu, y, pv, s, size)
		elseif k == 3 then
			F.brain(out, pu, y, pv, s, size)
		elseif k == 4 then
			F.grass(out, pu, y, pv, s)
			F.star(out, pu + 1.2, y, pv + 0.8, s, 0.9)
		else
			F.branch(out, pu, y, pv, s + 5, (size or 1) * 0.7)
			F.grass(out, pu + 1, y, pv - 0.7, s)
		end
	end
end

-- Barnacles and weed along the foot of a wall, from (u0, v) to (u1, v), its face looking to -v.
-- door: half a doorway's width left clear in the middle.
function F.crust(out: Out, u0: number, u1: number, y: number, v: number, seed: number, up: number?, door: number?)
	local len = math.abs(u1 - u0)
	for i = 0, math.floor(len / 2.3) do
		local u = math.min(u0, u1) + hash(seed, i * 2) * len
		local h = (up or 2.4) * hash(seed, i * 2 + 1) ^ 2
		local k = 0.3 + 0.35 * hash(seed, i + 90)
		if door and math.abs(u) < door then
			continue
		end
		local p = box(out, "Barnacle", "Egg", u, y + h + 0.1, v - 0.05, k, k, k * 0.7, if i % 3 == 0 then "#e9e2cf" else "#b9c4b8", "Pebble", { lod = "fine" })
		p.rz = seed + i
	end
end

-- Weed hanging off a ledge from (u0, y, v) to (u1, y, v).
function F.drape(out: Out, u0: number, u1: number, y: number, v: number, seed: number)
	local len = math.abs(u1 - u0)
	for i = 0, math.floor(len / 2.6) do
		if hash(seed, i + 40) < 0.62 then
			local u = math.min(u0, u1) + (i + hash(seed, i)) * 2.6
			if u < math.max(u0, u1) then
				local h = 1 + 3.2 * hash(seed, i + 60)
				local p = box(out, "HangingWeed", "Block", u, y - h / 2, v + (i % 2) * 0.12, 0.5 + 0.5 * hash(seed, i + 70), h, 0.1, pick(KELP, seed, i + 80), "SmoothPlastic", { lod = "near" })
				p.rz = (hash(seed, i + 85) - 0.5) * 0.24
			end
		end
	end
end

-- Weed under whatever sticks out of a building's front (`own`, its face at v = 0 looking to -v)
-- between y0 and y1 up it, a strand every so often from u0 to u1.
function F.hang(out: Out, own: Out, u0: number, u1: number, y0: number, y1: number, seed: number)
	for i = 0, math.floor((u1 - u0) / 2.6) do
		local u = u0 + (i + hash(seed, i)) * 2.6
		if hash(seed, i + 40) < 0.62 and u < u1 then
			-- (The ledge furthest out over the street there; its underside is where the weed holds on.)
			local ledge: Piece? = nil
			for _, p in own do
				local low = p.y - p.h / 2
				if p.s == "Block" and not p.text and not p.rx and not p.ry and not p.rz and (p.t or 0) == 0 and p.w > 1 and low > y0 and low < y1 and math.abs(p.u - u) < p.w / 2 - 0.4 and p.v - p.d / 2 < -0.7 then
					if not ledge or p.v - p.d / 2 < ledge.v - ledge.d / 2 then
						ledge = p
					end
				end
			end
			if ledge then
				local h = 1 + 3.2 * hash(seed, i + 60)
				local p = box(out, "HangingWeed", "Block", u, ledge.y - ledge.h / 2 - h / 2 + 0.12, ledge.v - ledge.d / 2 + 0.1 + (i % 2) * 0.12, 0.5 + 0.5 * hash(seed, i + 70), h, 0.1, pick(KELP, seed, i + 80), "SmoothPlastic", { lod = "near" })
				p.rz = (hash(seed, i + 85) - 0.5) * 0.24
			end
		end
	end
end

-- Takes out whatever's wholly inside a rock (nobody would ever see it): `rocks`, or the boulders in
-- `out` itself.
local function turned(p: Piece): { number }
	local a, b, c = p.ry or 0, p.rz or 0, p.rx or 0
	local ca, sa, cb, sb, cc, sc = math.cos(a), math.sin(a), math.cos(b), math.sin(b), math.cos(c), math.sin(c)
	-- (Round y, then z, then x: client/Farmland's order.)
	return {
		ca * cb, -ca * sb * cc + sa * sc, ca * sb * sc + sa * cc,
		sb, cb * cc, -cb * sc,
		-sa * cb, sa * sb * cc + ca * sc, -sa * sb * sc + ca * cc,
	}
end
function F.prune(out: Out, rocks: Out?): Out
	local solid = {}
	for _, p in rocks or out do
		if rocks or p.n == "SeaRock" then
			table.insert(solid, { p = p, m = turned(p) })
		end
	end
	local kept: Out = {}
	for _, q in out do
		local buried = false
		for _, r in solid do
			local p, m = r.p, r.m
			if p == q or p.w * p.h * p.d <= q.w * q.h * q.d then
				continue
			end
			local du, dy, dv = q.u - p.u, q.y - p.y, q.v - p.v
			local function out_(x: number, y: number, z: number): boolean
				return math.abs(m[1] * x + m[4] * y + m[7] * z) > p.w / 2
					or math.abs(m[2] * x + m[5] * y + m[8] * z) > p.h / 2
					or math.abs(m[3] * x + m[6] * y + m[9] * z) > p.d / 2
			end
			if out_(du, dy, dv) then
				continue
			end
			local t = turned(q)
			local all = true
			for c = 0, 7 do
				local x = (if c % 2 == 0 then 0.5 else -0.5) * q.w
				local y = (if math.floor(c / 2) % 2 == 0 then 0.5 else -0.5) * q.h
				local z = (if c < 4 then 0.5 else -0.5) * q.d
				if out_(du + t[1] * x + t[2] * y + t[3] * z, dy + t[4] * x + t[5] * y + t[6] * z, dv + t[7] * x + t[8] * y + t[9] * z) then
					all = false
					break
				end
			end
			if all then
				buried = true
				break
			end
		end
		if not buried then
			table.insert(kept, q)
		end
	end
	return kept
end

-- ---- The town's own things ----------------------------------------------------------------------

-- A sea lantern: a fluted green-brass post, two curled arms, a round glass lamp under each and one
-- on top. lit: it throws light of its own (a few of them do).
function F.lantern(out: Out, u: number, y: number, v: number, face: number, lit: boolean?, colour: string?)
	local c = colour or WARM
	local cu, cv = math.cos(face), -math.sin(face)
	post(out, "LanternFoot", u, y, v, 0.7, 2.2, BRASS_DARK, "Metal", { lod = "near", solid = true })
	post(out, "LanternFoot", u, y + 0.7, v, 0.8, 1.5, VERDIGRIS, "Metal", { lod = "near" })
	post(out, "LanternPost", u, y + 1, v, 12.4, 0.66, VERDIGRIS, "Metal", { lod = "both", solid = true })
	for _, h in { 3.4, 7.6, 11.6 } do
		post(out, "LanternBand", u, y + h, v, 0.36, 0.98, BRASS, "Metal", { lod = "fine" })
	end
	for s = -1, 1, 2 do
		local function at(d: number, h: number): { number }
			return { u + cu * d * s, y + h, v + cv * d * s }
		end
		rod(out, "LanternArm", at(0, 11.2), at(1.3, 12.3), 0.28, BRASS, "Metal", { lod = "near" })
		rod(out, "LanternArm", at(1.3, 12.3), at(2.5, 12), 0.28, BRASS, "Metal", { lod = "near" })
		local g = at(2.6, 10.8)
		box(out, "LanternCap", "Egg", g[1], g[2] + 0.82, g[3], 1.5, 0.7, 1.5, BRASS, "Metal", { lod = "near" })
		box(out, "LanternGlow", "Ball", g[1], g[2], g[3], 1.55, 1.55, 1.55, c, "Neon", { lod = "both" })
		box(out, "LanternBead", "Ball", g[1], g[2] - 0.95, g[3], 0.42, 0.42, 0.42, BRASS, "Metal", { lod = "fine" })
	end
	box(out, "LanternCrown", "Ball", u, y + 14.1, v, 1.9, 1.9, 1.9, c, "Neon", { lod = "both", light = if lit then { range = 38, brightness = 0.95, colour = c } else nil })
	box(out, "LanternSpike", "Ball", u, y + 15.3, v, 0.6, 0.6, 0.6, BRASS, "Metal", { lod = "fine" })
	box(out, "LanternCup", "Egg", u, y + 13.1, v, 1.7, 0.8, 1.7, BRASS, "Metal", { lod = "near" })
end

-- A stretch of glass tunnel along v from v0 to v1 (its road along the middle, top at y0..y1): brass
-- ribs, curved panes, a road with a lit kerb. `gaps`: panes missing (0 none, 1 all).
-- open: no rib at its far end (another stretch starts there).
F.TUBE_SIDES = 7
function F.tube(out: Out, v0: number, v1: number, y0: number, y1: number, r: number, half: number, seed: number, gaps: number?, bay: number?, open: boolean?)
	local len = v1 - v0
	local n = math.max(1, math.floor(len / (bay or 13) + 0.5))
	local each = len / n
	local slope = math.atan2(y1 - y0, len)
	local long = each / math.cos(slope)
	-- The arch springs from beside the road and goes over: each side a chord of it.
	local S = F.TUBE_SIDES
	local low = math.acos(half / r) -- where the road's edge meets the round
	local first, last = -low, PI + low
	local step = (last - first) / S
	local chord = 2 * r * math.sin(step / 2)
	local mid = r * math.cos(step / 2)
	local rise = r * math.sin(low) -- the round's middle over the road
	for i = 0, n do
		local v, y = v0 + i * each, y0 + (y1 - y0) * i / n
		if i == n and open then
			break -- (the next stretch has it)
		end
		for k = 0, S - 1 do
			local an = first + (k + 0.5) * step
			local p = box(out, "TubeRib", "Block", math.cos(an) * (mid + 0.35), y + rise + math.sin(an) * (mid + 0.35), v, 0.9, chord + 0.45, 1.1 - (k % 2) * 0.06, if (i + k) % 5 == 0 then BRASS else VERDIGRIS, "Metal", { lod = "both" })
			p.rz = an
		end
		if i % 2 == 0 then
			box(out, "TubeLamp", "Egg", 0, y + rise + r - 1.1, v, 2.4, 1, 1.5, WARM, "Neon", { lod = "both", light = if i % 4 == 0 then { range = 34, brightness = 1.1, colour = WARM } else nil })
		end
		if i < n then
			local cv, cy = v + each / 2, y + (y1 - y0) / n / 2
			local function lay(p: Piece): Piece
				p.rx = -slope
				return p
			end
			lay(box(out, "TubeRoad", "Block", 0, cy - 0.5, cv, half * 2 - 1.6, 1, long + 0.1, "#58717c", "Asphalt", { lod = "both", solid = true }))
			for s = -1, 1, 2 do
				lay(box(out, "TubeKerb", "Block", s * (half - 0.45), cy - 0.2, cv, 0.95, 1.4, long + 0.1, "#8fa5a6", "Concrete", { lod = "both", solid = true }))
				lay(box(out, "TubeStrip", "Block", s * (half - 0.45), cy + 0.56, cv, 0.24, 0.14, long, GLOW, "Neon", { lod = "both" }))
				-- (Unseen: nobody drives through the glass.)
				lay(box(out, "TubeWall", "Block", s * (half + 0.4), cy + 7, cv, 0.8, 14, long + 0.1, PANE, nil, { lod = "both", solid = true, t = 1 }))
			end
			if i % 2 == 0 then
				lay(box(out, "TubeDash", "Block", 0, cy + 0.03, cv, 0.5, 0.06, 6, "#dfeee9", "SmoothPlastic", { lod = "near" }))
			end
			for k = 0, S - 1 do
				if hash(seed + i * 17, k) >= (gaps or 0) then
					local an = first + (k + 0.5) * step
					local p = box(out, "TubePane", "Block", math.cos(an) * mid, cy + rise + math.sin(an) * mid, cv, 0.22, chord, long - 0.9, PANE, "SmoothPlastic", { lod = "both", t = 0.86 })
					-- (Curved round the tunnel, then tipped with it: its thin side in, its length along the road.)
					local cs, sn = math.cos(slope), math.sin(slope)
					local X = { math.cos(an), math.sin(an) * cs, -math.sin(an) * sn }
					local Z = { 0, sn, cs }
					Kit.orient(p, X, { Z[2] * X[3] - Z[3] * X[2], Z[3] * X[1] - Z[1] * X[3], Z[1] * X[2] - Z[2] * X[1] }, Z)
				end
			end
		end
	end
end

-- A stream of bubbles' brass grate in the ground (client/FathomLife has the bubbles rise).
function F.vent(out: Out, u: number, y: number, v: number)
	disc(out, "VentRim", u, v, 6.2, y + 0.16, 0.6, BRASS, "Metal", { solid = false })
	disc(out, "VentWell", u, v, 5.4, y + 0.2, 0.6, "#12323c", "SmoothPlastic", { solid = false })
	disc(out, "VentGlow", u, v, 4.4, y + 0.23, 0.6, GLOW, "Neon", { solid = false, light = { range = 26, brightness = 1.2, colour = GLOW } })
	for k = -4, 4 do
		local w = 2 * math.sqrt(5.4 ^ 2 - (k * 1.15) ^ 2)
		box(out, "VentBar", "Block", u + k * 1.15, y + 0.26, v, 0.34, 0.16, w, BRASS_DARK, "Metal", { lod = "near" })
	end
	for k = 0, 7 do
		local an = k * PI / 4
		box(out, "VentBolt", "Egg", u + math.sin(an) * 5.85, y + 0.2, v + math.cos(an) * 5.85, 0.5, 0.3, 0.5, "#e2bd6b", "Metal", { lod = "fine" })
	end
end

-- A seahorse in weathered brass on a stone plinth, `k` its size, looking along `face`.
function F.seahorse(out: Out, u: number, y: number, v: number, face: number, k: number, plinth: boolean?)
	local fu, fv = math.sin(face), math.cos(face)
	local base = y
	if plinth ~= false then
		post(out, "StatueStep", u, y, v, 0.8, 5.4 * k, "#8b9ea0", "Limestone", { lod = "both", solid = true })
		post(out, "StatuePlinth", u, y + 0.8, v, 2.6 * k, 3.6 * k, "#a5b4b1", "Limestone", { lod = "both", solid = true })
		post(out, "StatueLip", u, y + 0.8 + 2.6 * k, v, 0.4, 4.2 * k, "#8b9ea0", "Limestone", { lod = "near" })
		base = y + 1.2 + 2.6 * k - 0.66 * k -- (its tail curls onto the plinth)
	end
	-- (Forward d, up h.)
	local function at(d: number, h: number): { number }
		return { u + fu * d * k, base + h * k, v + fv * d * k }
	end
	local function lump(n: string, d: number, h: number, wide: number, tall: number, deep: number, c: string, lod: string?)
		local q = at(d, h)
		local p = box(out, n, "Egg", q[1], q[2], q[3], wide * k, tall * k, deep * k, c, "Metal", { lod = lod or "both" })
		p.ry = face
		return p
	end
	-- The tail, curling forward and in on itself.
	local px, py = 0.0, 2.9
	local an = PI * 0.94
	for i = 0, 9 do
		local len = 0.62 - i * 0.03
		local nx, ny = px + math.sin(an) * len, py + math.cos(an) * len
		rod(out, "Seahorse", at(px, py), at(nx, ny), (0.95 - i * 0.075) * k, if i % 2 == 0 then VERDIGRIS else "#5fa694", "Metal", { lod = "near" })
		px, py = nx, ny
		an -= 0.2 + i * 0.075
	end
	lump("Seahorse", 0.1, 3.6, 1.5, 2.4, 1.7, VERDIGRIS)
	lump("Seahorse", 0.38, 4.7, 1.7, 2.3, 2, "#5fa694")
	lump("Seahorse", 0.1, 6.1, 1.15, 1.9, 1.2, VERDIGRIS)
	lump("SeahorseHead", 0.45, 7.1, 1.15, 1.25, 1.6, "#5fa694")
	rod(out, "SeahorseNose", at(0.9, 7), at(2.15, 6.55), 0.5 * k, VERDIGRIS, "Metal", { lod = "both" })
	lump("SeahorseNose", 2.2, 6.53, 0.62, 0.62, 0.36, "#5fa694", "near")
	for i = 0, 4 do
		local q0, q1 = at(-0.05 - i * 0.12, 7.6 - i * 0.55), at(-0.5 - i * 0.2, 8.4 - i * 0.7)
		rod(out, "SeahorseCrest", q0, q1, 0.2 * k, BRASS, "Metal", { lod = "near" })
	end
	-- (Rings round the belly, a fin at the back, an eye each side.)
	for i = 0, 3 do
		lump("SeahorseRing", 0.24 + i * 0.05, 3.3 + i * 0.55, 1.72 + (i % 2) * 0.05, 0.16, 1.9 + i * 0.04, BRASS, "fine")
	end
	lump("SeahorseFin", -0.62, 4.6, 0.14, 1.7, 1.3, BRASS, "near")
	for s = -1, 1, 2 do
		local q = at(0.72, 7.3)
		box(out, "SeahorseEye", "Ball", q[1] + fv * s * 0.5 * k, q[2], q[3] - fu * s * 0.5 * k, 0.3 * k, 0.3 * k, 0.3 * k, "#ffe9a8", "Neon", { lod = "fine" })
	end
end

-- A brass railing from a to b (u, y, v each): posts, two rails, a ball on each post.
-- solid: false lets a car through it; ended: something else stands at its two ends already.
function F.rail(out: Out, a: { number }, b: { number }, solid: boolean?, ended: boolean?)
	local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[3] - a[3]) ^ 2)
	local n = math.max(1, math.floor(len / 7 + 0.5))
	for i = 0, n do
		if ended and (i == 0 or i == n) then
			continue
		end
		local t = i / n
		local u, y, v = a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
		post(out, "RailPost", u, y, v, 3.5, 0.4, VERDIGRIS, "Metal", { lod = "near" })
		box(out, "RailBall", "Ball", u, y + 3.7, v, 0.66, 0.66, 0.66, BRASS, "Metal", { lod = "fine" })
	end
	for _, h in { 1.6, 3.2 } do
		rod(out, "Rail", { a[1], a[2] + h, a[3] }, { b[1], b[2] + h, b[3] }, 0.26, if h > 2 then BRASS else VERDIGRIS, "Metal", { lod = if h > 2 then "both" else "near" })
	end
	if solid ~= false then
		span(out, "RailWall", "Block", { a[1], a[2] + 3, a[3] }, { b[1], b[2] + 3, b[3] }, 0.6, 7, PANE, nil, { lod = "both", solid = true, t = 1 })
	end
end

-- A fingerpost: arms pointing the ways (each { words, angle }), a lamp on top.
function F.signpost(out: Out, u: number, y: number, v: number, arms: { { any } })
	post(out, "PostFoot", u, y, v, 0.8, 1.9, BRASS_DARK, "Metal", { lod = "near", solid = true })
	post(out, "SignPole", u, y, v, 11.6, 0.6, VERDIGRIS, "Metal", { lod = "both", solid = true })
	box(out, "PostLamp", "Ball", u, y + 12.2, v, 1.5, 1.5, 1.5, WARM, "Neon", { lod = "both", light = { range = 26, brightness = 1, colour = WARM } })
	for i, arm in arms do
		local words, an = arm[1] :: string, arm[2] :: number
		local w = 2.4 + #words * 0.62
		local h = 10.2 - (i - 1) * 1.95
		-- (The board runs out along the angle, words on both faces.)
		local du, dv = math.sin(an), math.cos(an)
		local p = box(out, "PostArm", "Block", u + du * (w / 2 + 0.2), y + h, v + dv * (w / 2 + 0.2), w, 1.6, 0.36, "#1f5a63", "Wood", { lod = "near", text = words, both = true, tc = "#fff3d0", ts = "#0d2c33", tw = 3, noFrame = true, dressed = true, px = 30 })
		p.ry = an - HALF_PI
		local tip = box(out, "PostTip", "Block", u + du * (w + 0.2), y + h, v + dv * (w + 0.2), 1.12, 1.12, 0.3, "#1f5a63", "Wood", { lod = "near" })
		tip.ry, tip.rz = an - HALF_PI, PI / 4
		for _, e in { -0.72, 0.72 } do
			local q = box(out, "PostTrim", "Block", u + du * (w / 2 + 0.2), y + h + e, v + dv * (w / 2 + 0.2), w, 0.14, 0.44, BRASS, "Metal", { lod = "fine" })
			q.ry = an - HALF_PI
		end
	end
end

-- One of Lantern Street's shops: shared/PastKit's building in seaside paint, and what the sea has
-- done to it. Its frame is PastKit's (u along the front, v in from the glass).
function F.shop(out: Out, s: any, seed: number)
	local own: Out = {}
	Past.shop(own, s, seed)
	for _, p in own do
		-- (Painted boards, not brick; nobody's lamp waits for night down here; no one's home.)
		if p.m == "Brick" then
			p.m = "WoodPlanks"
		end
		if p.n == "BladeSign" then
			p.n = "BladeBoard" -- (its name is in the letters down it)
		elseif p.n == "UpperGlass" then
			p.room = nil
			p.m = "SmoothPlastic"
			local on = hash(seed, math.floor(p.u * 3 + p.y * 7)) < 0.34
			-- (Lit, but not Neon: a whole street of it washed the shopfronts out to white.)
			p.c, p.t = if on then "#e9b45e" else "#1c4a58", 0
		elseif p.n == "ShopPaper" then
			p.c, p.lamp = shade(s.paint, 0.55), nil
		elseif p.lamp and p.m == "Neon" then
			p.lamp = nil
		elseif p.lamp then
			p.c, p.m, p.lamp = p.lamp, "Neon", nil
		end
		if p.m == "Glass" then
			p.m = "SmoothPlastic"
			p.t = math.max(p.t or 0, 0.62)
		end
		table.insert(out, p)
	end
	local W, H1, top = s.w, Past.H1, Past.H1 + s.up * Past.H2
	F.crust(out, -W / 2, W / 2, 0, -0.95, seed + 1, 2, 4.4)
	F.hang(out, own, -W / 2 + 1, W / 2 - 1, top - 1.4, top + 4, seed + 2)
	-- (Under the shop's sign only at its two ends: its name stays clear.)
	local clear = math.min(W - 3.4, 4 + #s.name * 1.15) / 2 + 1.4
	for e = -1, 1, 2 do
		if W / 2 - 0.4 - clear > 1 then
			F.hang(out, own, math.min(e * clear, e * (W / 2 - 0.4)), math.max(e * clear, e * (W / 2 - 0.4)), 12, H1 + 0.6, seed + 3 + e)
		end
	end
	-- Coral grown along the roof's edge and in the corners by the door.
	for i = 0, 2 do
		F.reef(out, -W / 2 + 4 + i * (W - 8) / 2, top + 0.5, 4 + 5 * hash(seed, i + 3), seed * 3 + i, 2, 1, 1.3)
	end
	for e = -1, 1, 2 do
		if hash(seed, 50 + e) < 0.7 then
			F.reef(out, e * (W / 2 - 1.6), 0, -2.6, seed * 5 + e, 0.8, 1, 0.75)
		end
	end
end

-- What's inside a shop, seen through its glass: a counter, shelves, tables gone over, a glow left on.
function F.shopRoom(out: Out, s: any, seed: number)
	local W = s.w - 2
	box(out, "RoomLamp", "Egg", 0, 11.2, 10, 2.6, 1, 2.6, s.neon, "Neon", { lod = "near", light = { range = 24, brightness = 0.6, colour = s.neon } })
	rod(out, "RoomCord", { 0, 11.6, 10 }, { 0, 16.5, 10 }, 0.16, "#2f3f44", "Metal", { lod = "near" })
	for e = -1, 1 do
		box(out, "ShelfEnd", "Block", e * (W - 4) / 2, 5.4, 28, 0.3, 10.8, 1.7, "#6a4a30", "Wood", { lod = "near" })
	end
	box(out, "Counter", "Block", W * 0.2, 1.7, 17, W * 0.46, 3.4, 2.2, shade(s.paint, 0.9), "Wood", { lod = "near" })
	box(out, "CounterTop", "Block", W * 0.2, 3.5, 17, W * 0.46 + 0.6, 0.3, 2.8, "#d8d2bf", "Marble", { lod = "near" })
	for k = 0, 2 do
		local y = 4.4 + k * 2.5
		box(out, "Shelf", "Block", 0, y, 28, W - 4, 0.24, 1.6, "#7a5a3a", "Wood", { lod = "near" })
		for i = 0, math.floor((W - 6) / 2.1) do
			if hash(seed + k, i) < 0.6 then
				local h = 0.8 + hash(seed + k, i + 30)
				box(out, "ShelfThing", if i % 3 == 0 then "Egg" else "Block", -W / 2 + 3.4 + i * 2.1, y + (if i % 3 == 0 then -0.08 else 0.12) + h / 2, 28, 1.1, h, 0.9, pick(CORAL, seed + k, i + 60), "SmoothPlastic", { lod = "fine" })
			end
		end
	end
	for i = 0, 1 do
		local u, v = -W * 0.28 + i * 3.5, 7 + i * 7
		if i == 0 then
			post(out, "Table", u, 2.5, v, 0.24, 3.4, "#e9e2cf", "Marble", { lod = "near" })
			post(out, "TableLeg", u, 0, v, 2.5, 0.4, "#3a4a4c", "Metal", { lod = "near" })
		else
			local p = box(out, "FallenTable", "Cylinder", u, 1.6, v, 0.24, 3.4, 3.4, "#e9e2cf", "Marble", { lod = "near" })
			p.ry = seed
			F.grass(out, u + 1, 0, v + 1.6, seed)
		end
	end
	F.reef(out, W * 0.3, 0, 8, seed * 7, 2.4, 2, 0.8)
end

return F
