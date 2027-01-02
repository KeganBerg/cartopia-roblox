--!strict
-- Wear and fittings on the roads of players' towns, near the camera: patched and sealed asphalt,
-- cracks, a trench dug across and filled in, worn paint, oil spots and skid marks where cars
-- stop, covers and grates with a pattern, joints in the kerb, knobs on the yellow pads, and what
-- each season leaves in the gutter. Worked out once a tile from what server/TownView writes on it,
-- so every player sees the same road. Pieces as in shared/StreetDetail, whose kit draws them.
--
-- The tile's words: "x,z,arms,crossings,oneWay,drains,manhole" (arms, crossings and drains a 0 or 1
-- for each side: east, west, south, north).
--
-- Heights: the asphalt's top is 0.2. Up close the paint lies 0.04 over it and the kerb's grime 0.02
-- (shared/FlatPaint), and these go between and over them, each kind at its own height so that no two
-- share one. See-through darks, so rain and slush still show on the road under them.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Nature = shared("Nature")

local RoadDetail = {}

type Piece = { [string]: any }

local TOP = 0.2
local PATCH, TAR, CRACK, CHIP, STAIN = TOP + 0.03, TOP + 0.036, TOP + 0.034, TOP + 0.055, TOP + 0.026

local function hash(a: number, b: number): number
	local n = bit32.bxor(math.floor(a) * 73856093 % 4294967296, math.floor(b) * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515 + 12345) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n % 65536 / 65536
end

export type Tile = { x: number, z: number, arms: { boolean }, xing: { boolean }, oneWay: number, drains: { boolean }, manhole: boolean }

function RoadDetail.write(t: Tile): string
	local function bits(list: { boolean }): string
		local s = ""
		for i = 1, 4 do
			s ..= if list[i] then "1" else "0"
		end
		return s
	end
	return `{t.x},{t.z},{bits(t.arms)},{bits(t.xing)},{t.oneWay},{bits(t.drains)},{if t.manhole then 1 else 0}`
end

function RoadDetail.read(text: string): Tile?
	local x, z, arms, xing, one, drains, hole = string.match(text, "^(%-?%d+),(%-?%d+),(%d%d%d%d),(%d%d%d%d),(%-?%d+),(%d%d%d%d),(%d)$")
	if not x then
		return nil
	end
	local function list(s: any): { boolean }
		local out = {}
		for i = 1, 4 do
			out[i] = string.sub(s, i, i) == "1"
		end
		return out
	end
	return { x = tonumber(x) :: number, z = tonumber(z) :: number, arms = list(arms), xing = list(xing), oneWay = tonumber(one) :: number, drains = list(drains), manhole = hole == "1" }
end

-- The tile's pieces, its middle on the ground at 0, 0, 0. K is shared/StreetDetail's kit.
function RoadDetail.build(K: any, t: Tile, season: string)
	local arms, xing = t.arms, t.xing
	local seed = t.x * 131 + t.z * 17 + 7
	local function r(k: number): number
		return hash(seed, k)
	end
	local straightX = (arms[1] or arms[2]) and not arms[3] and not arms[4]
	local straightZ = (arms[3] or arms[4]) and not arms[1] and not arms[2]
	local straight = straightX or straightZ

	-- A flat mark `u` along the road and `v` across it, its top at `top`.
	local function flat(u: number, v: number, top: number, w: number, d: number, c: string, clear: number, turn: number?): Piece
		local p = if straightZ then K.box(v, top - 0.05, u, w, 0.1, d, c, "SmoothPlastic") else K.box(u, top - 0.05, v, w, 0.1, d, c, "SmoothPlastic")
		p.t = clear
		p.ry = (if straightZ then -math.pi / 2 else 0) + (turn or 0)
		if p.ry == 0 then
			p.ry = nil
		end
		return p
	end
	-- From one point to another.
	local function line(u1: number, v1: number, u2: number, v2: number, top: number, wide: number, c: string, clear: number)
		local du, dv = u2 - u1, v2 - v1
		-- (Along the other axis the tile is mirrored, so the turn goes the other way.)
		local a = if straightZ then math.atan2(dv, du) else -math.atan2(dv, du)
		flat((u1 + u2) / 2, (v1 + v2) / 2, top, math.sqrt(du * du + dv * dv) + wide * 0.4, wide, c, clear, a)
	end
	-- A patch of newer asphalt, sealed round its edge.
	local function patch(u: number, v: number, w: number, d: number)
		flat(u, v, PATCH, w, d, "2f3439", 0.55)
		for _, s in { -1, 1 } do
			flat(u, v + s * d / 2, TAR, w + 0.14, 0.14, "16191c", 0.3)
			flat(u + s * w / 2, v, TAR, 0.14, d - 0.14, "16191c", 0.3)
		end
	end
	-- A crack that wanders off from a point, `n` steps long, perhaps with a branch.
	local function crack(u: number, v: number, a: number, n: number, k: number, u0: number, u1: number, v0: number, v1: number, wide: number)
		for i = 1, n do
			a += (r(k + i) - 0.5) * 1.5
			local long = 0.7 + r(k + i + 20) * 0.9
			local nu, nv = math.clamp(u + math.cos(a) * long, u0, u1), math.clamp(v + math.sin(a) * long, v0, v1)
			if math.abs(nu - u) + math.abs(nv - v) < 0.2 then
				return
			end
			line(u, v, nu, nv, CRACK, wide * (1.1 - 0.5 * i / n), "1c1f22", 0.25)
			if i == 2 and n > 3 then
				line(nu, nv, math.clamp(nu + math.cos(a + 1.1) * 1, u0, u1), math.clamp(nv + math.sin(a + 1.1) * 1, v0, v1), CRACK, wide * 0.6, "1c1f22", 0.25)
			end
			u, v = nu, nv
		end
	end
	-- Worn spots in a bar of paint.
	local function chips(u: number, v: number, w: number, d: number, n: number, k: number)
		for i = 1, n do
			local cw, cd = 0.12 + r(k + i) ^ 2 * 0.5, 0.08 + r(k + i + 9) * 0.14
			local ou, ov = (r(k + i + 17) - 0.5) * (w - cw), (if r(k + i + 23) < 0.5 then -1 else 1) * (d / 2 - cd * r(k + i + 31))
			flat(u + ou, v + ov, CHIP, cw, cd, "8f959c", 0.1, (r(k + i + 37) - 0.5) * 0.9)
		end
	end

	if straight then
		-- Which end has a crossing: its marks reach in to 4.7 from the middle.
		local lo, hi = xing[if straightX then 2 else 4], xing[if straightX then 1 else 3]
		local u0, u1 = if lo then -3.6 else -9.6, if hi then 3.6 else 9.6
		local clean = not lo and not hi
		local sort = math.floor(r(1) * 5)
		local side = if r(2) < 0.5 then -1 else 1
		local trench = sort == 0 and clean and not t.manhole
		if trench then
			-- (Between two dashes of the line, right across.)
			flat(0, 0, PATCH, 1.7, 11.8, "2f3439", 0.55)
			for _, s in { -1, 1 } do
				flat(s * 0.85, 0, TAR, 0.14, 11.8, "16191c", 0.3)
			end
		elseif sort <= 2 then
			local w = 2.4 + r(3) * 2.2
			patch(u0 + w / 2 + 0.3 + r(4) * (u1 - u0 - w - 0.6), side * 1.45, w, 1.7)
		elseif sort == 3 then
			-- A long crack, sealed: a snake of tar.
			local function at(u: number): number
				return -side * (1.45 + 0.55 * math.sin(u * 0.8 + r(3) * 6) + 0.22 * math.sin(u * 2.3 + r(4) * 6))
			end
			local from, n = u0 + 0.4 + r(5), math.floor((u1 - u0 - 2) / 0.8)
			for i = 1, n do
				local u = from + (i - 1) * 0.8
				line(u, at(u), u + 0.8, at(u + 0.8), TAR, 0.17, "16191c", 0.3)
			end
		end
		crack(u0 + 1 + r(5) * 4, -side * (0.8 + r(6)), r(7) * 0.8, if trench then 3 else 5, 50, u0, u1, if side > 0 then -2.6 else 0.5, if side > 0 then -0.5 else 2.6, 0.09)
		-- The kerb's grime thins out toward the middle (server/TownView's strip ends in a hard edge).
		local g0, g1 = if lo then -3.8 else -10, if hi then 3.8 else 10
		for _, s in { -1, 1 } do
			flat((g0 + g1) / 2, s * 2.62, TOP + 0.02, g1 - g0, 0.36, "5f646b", 0.7)
			flat((g0 + g1) / 2, s * 2.26, TOP + 0.02, g1 - g0, 0.36, "5f646b", 0.86)
		end
		-- The dashed line: worn, with a stud between its dashes.
		for _, s in { -1, 1 } do
			if if s < 0 then lo else hi then
				chips(s * 3.1, 0, 2.2, 0.7, 3, 80 + s * 30)
			else
				chips(s * 5, 0, 4.5, 0.7, 6, 80 + s * 30)
			end
		end
		if not trench then
			flat(if lo then 0.4 elseif hi then -0.4 else 0, 0, TOP + 0.05, 0.42, 0.42, "3a3f44", 0).m = "Metal"
			flat(if lo then 0.4 elseif hi then -0.4 else 0, 0, TOP + 0.09, 0.3, 0.3, "f2f4f5", 0)
		end
		-- The crossings: worn bars, and what stopping cars leave before them.
		for e, s in { -1, 1 } do
			if not (if s < 0 then lo else hi) then
				continue
			end
			for i, v in { -4.5, -1.5, 1.5, 4.5 } do
				chips(s * 6.8, v, 3.4, 1.6, 4, 140 + i * 31 + e * 7)
			end
			local way = if straightX then (if s > 0 then 0 else 1) else (if s > 0 then 2 else 3)
			if t.oneWay < 0 or t.oneWay == way then
				-- (The lane that runs up to it: on its right.)
				local lane = (if straightX then s else -s) * 3.2
				local long = 2.4 + r(8 + e) * 1.4
				if r(10 + e) < 0.6 then
					for _, o in { -0.95, 0.95 } do
						flat(s * (3.6 - long / 2), lane + o, STAIN, long, 0.42, "1b1d20", 0.68)
					end
				end
				for i = 1, 3 do
					local p = K.ball(0, 0, 0, 1, "1b1d20", "SmoothPlastic")
					local u, v = s * (1.9 - i * 0.55), lane + (r(12 + i + e * 4) - 0.5) * 0.9
					p.x, p.z = if straightZ then v else u, if straightZ then u else v
					p.y, p.w, p.h, p.d, p.t = TOP, 0.5 + r(20 + i) * 0.7, 0.048, 0.4 + r(24 + i) * 0.6, 0.6
				end
			end
		end
	else
		-- Where roads meet, and bends: a patch, cracks, and a small round cover.
		if r(1) < 0.7 then
			patch((r(2) - 0.5) * 5, (r(3) - 0.5) * 5, 2.4 + r(4) * 2, 1.9 + r(5) * 1.2)
		end
		crack((r(6) - 0.5) * 7, (r(7) - 0.5) * 7, r(8) * 6, 6, 50, -5.2, 5.2, -5.2, 5.2, 0.1)
		crack((r(9) - 0.5) * 7, (r(10) - 0.5) * 7, r(11) * 6, 4, 90, -5.2, 5.2, -5.2, 5.2, 0.08)
		local u, v = (if r(12) < 0.5 then -1 else 1) * 3.8, (if r(13) < 0.5 then -1 else 1) * 3.8
		K.tube(u, 0.1, v, 0.15, 1.1, "4a5156")
		K.tube(u, 0.1, v, 0.17, 0.86, "79828a")
		K.box(u, 0.25, v, 0.5, 0.06, 0.12, "2a2f33")
	end

	-- The big cover (server/TownView lays the plate): a rim, ribs and two lifting holes.
	if t.manhole and straight then
		local x, z = if straightX then 0 else 4.5, if straightX then 4.5 else 0
		K.tube(x, 0.2, z, 0.145, 3.1, "50585e")
		K.tube(x, 0.2, z, 0.16, 2.75, "79828a")
		for i = -2, 2 do
			local half = math.sqrt(1.3 * 1.3 - (i * 0.45) ^ 2)
			K.box(x, 0.355, z + i * 0.45, half * 2, 0.05, 0.14, "565f65")
		end
		for _, s in { -1, 1 } do
			K.box(x + s * 0.85, 0.37, z + 0.225, 0.26, 0.04, 0.12, "15181b")
		end
	end

	-- Each side with a sidewalk.
	for i = 1, 4 do
		if arms[i] then
			continue
		end
		local way = ({ math.pi / 2, -math.pi / 2, 0, math.pi })[i]
		local F = K.face(way)
		-- What's at its two ends: (the sides at -u and +u, as server/TownView's ENDS).
		local ends = ({ { 3, 4 }, { 4, 3 }, { 2, 1 }, { 1, 2 } })[i]
		local a, b = -9.6, 9.6
		local pads = {}
		for k, j in ends do
			local s = if k == 1 then -1 else 1
			if not arms[j] then
				if s < 0 then a = -5 else b = 5 end
			elseif xing[j] then
				table.insert(pads, s * 6.8)
				if s < 0 then a = -4.6 else b = 4.6 end
			end
		end
		-- The kerbstones' joints.
		for u = -7.5, 7.5, 5 do
			if u > a and u < b then
				F(u, 0.56, 6.28, 0.07, 0.71, 0.67, "8d989d", "SmoothPlastic")
			end
		end
		-- Knobs on the yellow pads at the crossings.
		for _, u in pads do
			for k = 0, 9 do
				F(u - 1.16 + (k % 5) * 0.58, 0.865, 6.5 + math.floor(k / 5) * 0.5, 0.26, 0.07, 0.26, "d6a42c", "SmoothPlastic").s = "Cyl"
			end
		end
		-- The grate's slots.
		if t.drains[i] then
			-- (server/TownView's plate lies 5 along its side.)
			for k = -3, 3 do
				F(5 + k * 0.4, 0.31, 5.4, 0.16, 0.05, 0.96, "15181b", "SmoothPlastic")
			end
			F(5, 0.3, 5.92, 3.1, 0.07, 0.1, "5f686d")
			F(5, 0.3, 4.88, 3.1, 0.07, 0.1, "5f686d")
		end
		-- The gutter: ploughed snow, or fallen leaves.
		if season == "winter" then
			K.plant(function(out)
				for k = 1, 2 do
					local long = 3.4 + r(240 + i * 9 + k) * 2.6
					local u = a + (k - 0.5 + (r(200 + i * 9 + k) - 0.5) * 0.4) * (b - a) / 2
					if b - a < 9 and k == 2 or t.drains[i] and math.abs(u - 5) < 1.6 + long / 2 or t.manhole and math.abs(u) < 1.9 + long / 2 then
						continue
					end
					Nature.drift(out, "Gutter", u * math.cos(way) + 5.5 * math.sin(way), TOP - 0.05, 5.5 * math.cos(way) - u * math.sin(way), long, 0.42, way, i * 9 + k + seed)
					local q = out[#out] -- (a narrow ridge along the kerb)
					q.d *= 0.55
				end
			end, false)
		elseif season == "autumn" then
			for k = 1, 7 do
				local u = a + r(300 + i * 11 + k) * (b - a)
				local p = F(u, 0.24, 5.9 - r(340 + i * 11 + k) * 1.1, 0.3, 0.03, 0.22, ({ "c2571f", "d98b2b", "a8452a", "c9a13a" })[1 + k % 4], "SmoothPlastic")
				p.ry += r(380 + k) * 3
			end
		end
	end
end

return RoadDetail
