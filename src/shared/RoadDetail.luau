--!strict
-- Wear and fittings on the roads of players' towns, near the camera. What lies flat is a soft see-through
-- picture (tools/auratex/road.mjs: the lanes' tone, a crack, a patch, tar, worn paint, slush or leaves in
-- the gutter); what stands up is made: covers and grates with a pattern, joints in the kerb, knobs on
-- the yellow pads. Worked out once a tile from what server/TownView writes on it, so every player
-- sees the same road. Pieces as in shared/StreetDetail, whose kit draws them; one with `pic` is only
-- that picture on its top, tinted by `tint` ("road": drawn against the road's own colour, so it's
-- right in rain and snow too).
--
-- The tile's words: "x,z,arms,crossings,oneWay,drains,manhole,look,seed" (arms, crossings and drains a 0 or
-- 1 for each side: east, west, south, north; look and seed as shared/RoadCare has them).
--
-- Heights: the asphalt's top is 0.2. Up close the paint lies 0.04 over it and the kerb's grime 0.02
-- (shared/FlatPaint), and these go between and over them, each kind at its own height so that no two
-- share one.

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
local TONE, SKID, MARK, WORN = TOP + 0.024, TOP + 0.03, TOP + 0.036, TOP + 0.055

local function hash(a: number, b: number): number
	local n = bit32.bxor(math.floor(a) * 73856093 % 4294967296, math.floor(b) * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515 + 12345) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n % 65536 / 65536
end

export type Tile = { x: number, z: number, arms: { boolean }, xing: { boolean }, oneWay: number, drains: { boolean }, manhole: boolean, look: number?, seed: number? }

function RoadDetail.write(t: Tile): string
	local function bits(list: { boolean }): string
		local s = ""
		for i = 1, 4 do
			s ..= if list[i] then "1" else "0"
		end
		return s
	end
	return `{t.x},{t.z},{bits(t.arms)},{bits(t.xing)},{t.oneWay},{bits(t.drains)},{if t.manhole then 1 else 0},{t.look or 2},{t.seed or 0}`
end

-- The same tile, looking as worn as this (shared/RoadCare).
function RoadDetail.aged(words: string, look: number, seed: number): string
	return (string.gsub(words, ",%d+,%d+$", `,{look},{seed}`))
end

function RoadDetail.read(text: string): Tile?
	local x, z, arms, xing, one, drains, hole, look, seed = string.match(text, "^(%-?%d+),(%-?%d+),(%d%d%d%d),(%d%d%d%d),(%-?%d+),(%d%d%d%d),(%d),(%d+),(%d+)$")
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
	return { x = tonumber(x) :: number, z = tonumber(z) :: number, arms = list(arms), xing = list(xing), oneWay = tonumber(one) :: number, drains = list(drains), manhole = hole == "1", look = tonumber(look), seed = tonumber(seed) }
end

-- The tile's pieces, its middle on the ground at 0, 0, 0. K is shared/StreetDetail's kit.
function RoadDetail.build(K: any, t: Tile, season: string)
	local arms, xing = t.arms, t.xing
	local seed = t.x * 131 + t.z * 17 + 7 + (t.seed or 0) * 53
	local fresh, used, worn = t.look == 0, (t.look or 2) >= 2, t.look == 3
	local function r(k: number): number
		return hash(seed, k)
	end
	local straightX = (arms[1] or arms[2]) and not arms[3] and not arms[4]
	local straightZ = (arms[3] or arms[4]) and not arms[1] and not arms[2]
	local straight = straightX or straightZ

	-- A picture (tools/auratex/road.mjs) laid flat, `u` along the road and `v` across it, `w` by `d`. The
	-- part itself is never seen.
	local function lay(key: string, u: number, v: number, top: number, w: number, d: number, clear: number, turn: number?, tint: string?): Piece
		local p = if straightZ then K.box(-v, top - 0.01, u, w, 0.02, d, "ffffff", "SmoothPlastic") else K.box(u, top - 0.01, v, w, 0.02, d, "ffffff", "SmoothPlastic")
		p.pic, p.t, p.tint, p.far = key, clear, tint or "road", top < WORN
		p.ry = (if straightZ then -math.pi / 2 else 0) + (turn or 0)
		return p
	end
	local function either(k: number): number
		return if r(k) < 0.5 then 0 else math.pi
	end
	-- A worn stretch's mark: one of those there's room for.
	local function mark(kinds: { string }): string?
		return if worn then kinds[math.floor(r(1) * #kinds) + 1] else nil
	end

	if straight then
		-- Which end has a crossing: its stop line reaches in to 4.7 from the middle.
		local lo, hi = xing[if straightX then 2 else 4], xing[if straightX then 1 else 3]
		local clean = not lo and not hi
		local mid = if lo and not hi then 2.4 elseif hi and not lo then -2.4 else 0
		local side = if r(2) < 0.5 then -1 else 1
		if fresh then
			lay("roadfresh", 0, 0, TONE, 20, 11.36, 0, either(3))
		else
			lay(if r(6) < 0.5 then "roadtone" else "roadtonetwo", 0, 0, TONE, 20, 11.36, 0, either(3))
		end
		local kinds = { "roadpatch", "roadcracktwo" }
		if clean then
			table.insert(kinds, "roadseal")
			table.insert(kinds, "roadcrack")
		end
		if not t.manhole then
			table.insert(kinds, "roadcraze")
		end
		local kind = mark(kinds)
		if kind == "roadseal" then
			lay(kind, (r(4) - 0.5) * 4, side * 2.9, MARK, 11, 2.75, 0.12, either(5))
		elseif kind == "roadpatch" then
			lay(kind, mid + (r(4) - 0.5) * 2, side * 3.1, MARK, 5.4, 3.06, 0.12, either(5))
		elseif kind == "roadcrack" then
			lay(kind, (r(4) - 0.5) * 6, side * 2.6, MARK, 8, 4, 0.05, either(5))
		elseif kind == "roadcracktwo" then
			-- (Its foot is at the kerb.)
			lay(kind, mid + (r(4) - 0.5) * 3, side * 3.5, MARK, 4.4, 4.4, 0.05, if side > 0 then 0 else math.pi)
		elseif kind then
			lay(kind, mid + (r(4) - 0.5) * 3, side * 2.9, MARK, 4.6, 4.6, 0.15, r(5) * 6)
		end
		-- The paint, worn through to the road.
		for _, s in if used then { -1, 1 } else {} do
			if if s < 0 then lo else hi then
				lay("roadzebra", s * 6.8, 0, WORN, 3.5, 10.6, 0.05, either(6 + s))
				-- What stopping cars leave, in the lane that runs up to it: on its right.
				-- (The stop line goes the same way as the bars.)
				local way = if straightX then (if s > 0 then 0 else 1) else (if s > 0 then 2 else 3)
				local stops = t.oneWay < 0 or t.oneWay == way
				if stops then
					lay("roaddash", s * 4.2, s * 2.95, WORN, 5, 0.9, 0.05, math.pi / 2)
				end
				if stops and r(9 + s) < 0.4 then
					lay("roadskid", s * 1.6, s * 2.9, SKID, 5.2, 2.6, 0.3, if s > 0 then 0 else math.pi)
				end
			else
				lay("roaddash", s * 5, 0, WORN, 4.5, 0.8, 0.05, either(6 + s))
			end
		end
	else
		-- Where roads meet, and bends.
		lay(if fresh then "roadfresh" else "roadmeet", 0, 0, TONE, 20, 20, 0, math.floor(r(7) * 4) * math.pi / 2)
		local u, v, turn = (r(2) - 0.5) * 4, (r(3) - 0.5) * 4, r(4) * 6
		local kind = mark({ "roadpatch", "roadcrack", "roadcraze" })
		if kind == "roadpatch" then
			lay("roadpatch", u, v, MARK, 5.4, 3.06, 0.12, math.floor(r(5) * 4) * math.pi / 2)
		elseif kind == "roadcrack" then
			lay("roadcrack", u, v, MARK, 8, 4, 0.05, turn)
		elseif kind then
			lay("roadcraze", u, v, MARK, 5, 5, 0.15, turn)
		end
		local a, b = (if r(12) < 0.5 then -1 else 1) * 3.8, (if r(13) < 0.5 then -1 else 1) * 3.8
		K.tube(a, 0.1, b, 0.15, 1.1, "4a5156")
		K.tube(a, 0.1, b, 0.17, 0.86, "79828a")
		K.box(a, 0.25, b, 0.5, 0.06, 0.12, "2a2f33")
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
		if not straight and not fresh then
			local p = F(0, TOP + 0.02, 5, 12, 0.02, 2, "ffffff", "SmoothPlastic")
			p.pic, p.t, p.tint = "roadkerb", 0, "road"
			p.ry += math.pi
		end
		-- The gutter: slush shoved up against the kerb, or the leaves blown there. One picture from end to
		-- end of the tile, leaning on the kerb, so the next tile's carries straight on from it.
		local what = if season == "winter" then "roadslush" elseif season == "autumn" then "roadleaves" else nil
		if what then
			local stop0, stop1 = if a > -9 then a - 0.4 else -10, if b < 9 then b + 0.4 else 10
			local deep = if what == "roadslush" then 0.3 else 0.03
			for k = 0, 1 do
				local u0, u1 = if k == 0 then stop0 else 0, if k == 0 then 0 else stop1
				if u1 - u0 < 0.5 then
					continue
				end
				local p = F((u0 + u1) / 2, TOP + 0.03 + deep / 2, 4.95, u1 - u0, 0.02, 1.9, "ffffff", "SmoothPlastic")
				p.pic, p.t, p.tint = what, 0, "snow"
				p.ry += math.pi
				p.rx = math.atan2(deep, 1.9)
			end
		end
	end
end

return RoadDetail
