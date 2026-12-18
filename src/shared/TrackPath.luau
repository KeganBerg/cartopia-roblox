--!strict
-- A closed racing lap from its corners: straights between them and each corner rounded to its
-- radius (the same arithmetic as shared/Raceway's lap), with the points round it, the nearest
-- point of the lap to anywhere, and whether a point is inside the loop.
--
--   local lap = TrackPath.new(corners, startX, startZ)
--
-- corners: { { x, z, radius } } in driving order; the start line is on the straight after the
-- first corner, at the point nearest (startX, startZ). Plain arithmetic (tests, previews, both
-- sides of the game).

local TrackPath = {}
TrackPath.__index = TrackPath

export type Piece = {
	kind: string, -- "line" | "arc"
	s0: number,
	len: number,
	ax: number,
	az: number,
	bx: number,
	bz: number,
	cx: number,
	cz: number,
	r: number,
	a0: number,
	da: number,
	turn: number, -- +1 right, -1 left (arcs)
	corner: number,
}

local function unit(x: number, z: number): (number, number)
	local m = math.sqrt(x * x + z * z)
	if m < 1e-9 then
		return 0, 1
	end
	return x / m, z / m
end
TrackPath.unit = unit

local CELL = 100
local REACH = 260

local function buildPieces(C: { { number } }): ({ Piece }, number)
	local n = #C
	local fillets = {}
	for i = 1, n do
		local a, b, c = C[(i - 2) % n + 1], C[i], C[i % n + 1]
		local r = b[3]
		local u1x, u1z = unit(a[1] - b[1], a[2] - b[2])
		local u2x, u2z = unit(c[1] - b[1], c[2] - b[2])
		local ang = math.acos(math.clamp(u1x * u2x + u1z * u2z, -1, 1))
		local t = r / math.tan(ang / 2)
		local bx, bz = unit(u1x + u2x, u1z + u2z)
		local d = r / math.sin(ang / 2)
		local cx, cz = b[1] + bx * d, b[2] + bz * d
		local p1x, p1z = b[1] + u1x * t, b[2] + u1z * t
		local p2x, p2z = b[1] + u2x * t, b[2] + u2z * t
		local a0 = math.atan2(p1z - cz, p1x - cx)
		local a1 = math.atan2(p2z - cz, p2x - cx)
		local da = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
		local hx, hz = -u1x, -u1z
		local cross = hx * u2z - hz * u2x
		fillets[i] = { p1x = p1x, p1z = p1z, p2x = p2x, p2z = p2z, cx = cx, cz = cz, r = r, a0 = a0, da = da, turn = if cross > 0 then 1 else -1, tan = t }
	end
	local pieces: { Piece } = {}
	local s = 0
	for i = 1, n do
		local f = fillets[i]
		local g = fillets[i % n + 1]
		local alen = math.abs(f.da) * f.r
		table.insert(pieces, { kind = "arc", s0 = s, len = alen, cx = f.cx, cz = f.cz, r = f.r, a0 = f.a0, da = f.da, turn = f.turn, corner = i, ax = 0, az = 0, bx = 0, bz = 0 })
		s += alen
		local llen = math.sqrt((g.p1x - f.p2x) ^ 2 + (g.p1z - f.p2z) ^ 2)
		table.insert(pieces, { kind = "line", s0 = s, len = llen, ax = f.p2x, az = f.p2z, bx = g.p1x, bz = g.p1z, cx = 0, cz = 0, r = 0, a0 = 0, da = 0, turn = 0, corner = 0 })
		s += llen
	end
	return pieces, s
end

export type TrackPath = typeof(setmetatable(
	{} :: {
		corners: { { number } },
		pieces: { Piece },
		length: number,
		startS: number,
		path: { { number } },
		buckets: { [number]: { number } },
		box: { x0: number, x1: number, z0: number, z1: number },
	},
	TrackPath
))

local function key(cx: number, cz: number): number
	return (cx + 1000) * 4096 + (cz + 1000)
end

function TrackPath.new(corners: { { number } }, startX: number, startZ: number, step: number?): TrackPath
	local pieces, length = buildPieces(corners)
	local self = setmetatable({ corners = corners, pieces = pieces, length = length, startS = 0, path = {}, buckets = {}, box = { x0 = math.huge, x1 = -math.huge, z0 = math.huge, z1 = -math.huge } }, TrackPath)
	-- The start line: on the straight after the first corner, nearest (startX, startZ).
	local p = pieces[2]
	local vx, vz = p.bx - p.ax, p.bz - p.az
	local t = math.clamp(((startX - p.ax) * vx + (startZ - p.az) * vz) / math.max(vx * vx + vz * vz, 1e-9), 0, 1)
	self.startS = p.s0 + t * p.len
	local st = step or 8
	local k = math.ceil(length / st)
	for i = 0, k - 1 do
		local s = i * length / k
		local x, z, dx, dz = self:at(s)
		table.insert(self.path, { x, z, s, dx, dz })
	end
	local path = self.path
	for i = 1, #path do
		local a, b = path[i], path[i % #path + 1]
		for cx = math.floor((math.min(a[1], b[1]) - REACH) / CELL), math.floor((math.max(a[1], b[1]) + REACH) / CELL) do
			for cz = math.floor((math.min(a[2], b[2]) - REACH) / CELL), math.floor((math.max(a[2], b[2]) + REACH) / CELL) do
				local kk = key(cx, cz)
				local list = self.buckets[kk]
				if not list then
					list = {}
					self.buckets[kk] = list
				end
				table.insert(list, i)
			end
		end
		local bx = self.box
		bx.x0, bx.x1 = math.min(bx.x0, a[1]), math.max(bx.x1, a[1])
		bx.z0, bx.z1 = math.min(bx.z0, a[2]), math.max(bx.z1, a[2])
	end
	return self
end

-- The point s round the lap from the first corner (wrapping): x, z, dx, dz.
function TrackPath.raw(self: TrackPath, s: number): (number, number, number, number)
	s = s % self.length
	for _, p in self.pieces do
		if s <= p.s0 + p.len + 1e-6 then
			local f = math.clamp((s - p.s0) / math.max(p.len, 1e-6), 0, 1)
			if p.kind == "line" then
				local dx, dz = unit(p.bx - p.ax, p.bz - p.az)
				return p.ax + (p.bx - p.ax) * f, p.az + (p.bz - p.az) * f, dx, dz
			end
			local a = p.a0 + p.da * f
			local sgn = if p.da >= 0 then 1 else -1
			return p.cx + p.r * math.cos(a), p.cz + p.r * math.sin(a), -math.sin(a) * sgn, math.cos(a) * sgn
		end
	end
	return self:raw(0)
end

-- The point s studs on from the start line (wrapping): x, z, dx, dz.
function TrackPath.at(self: TrackPath, s: number): (number, number, number, number)
	return self:raw(self.startS + s)
end

-- The piece s studs on from the start line is part of.
function TrackPath.pieceAt(self: TrackPath, s: number): Piece
	local r = (self.startS + s) % self.length
	for _, p in self.pieces do
		if r <= p.s0 + p.len + 1e-6 then
			return p
		end
	end
	return self.pieces[1]
end

-- The nearest point of the lap's middle line to (x, z): how far, the distance round from the
-- start line, and the side (+1 right of the way cars go, -1 left). huge, nil, 0 past REACH.
function TrackPath.nearest(self: TrackPath, x: number, z: number): (number, number?, number)
	local list = self.buckets[key(math.floor(x / CELL), math.floor(z / CELL))]
	if not list then
		return math.huge, nil, 0
	end
	local path = self.path
	local best, bestS, bestSide = math.huge, nil, 0
	for _, i in list do
		local a, b = path[i], path[i % #path + 1]
		local vx, vz = b[1] - a[1], b[2] - a[2]
		local len2 = vx * vx + vz * vz
		local t = if len2 > 0 then math.clamp(((x - a[1]) * vx + (z - a[2]) * vz) / len2, 0, 1) else 0
		local px, pz = a[1] + vx * t, a[2] + vz * t
		local d = math.sqrt((x - px) ^ 2 + (z - pz) ^ 2)
		if d < best then
			best = d
			local sb = if i == #path then self.length else b[3]
			bestS = a[3] + (sb - a[3]) * t
			local side = (x - px) * -vz + (z - pz) * vx
			bestSide = if side >= 0 then 1 else -1
		end
	end
	if best > REACH then
		return math.huge, nil, 0
	end
	return best, bestS, bestSide
end

-- Whether (x, z) is inside the lap's loop (the infield).
function TrackPath.inside(self: TrackPath, x: number, z: number): boolean
	local inside = false
	local path = self.path
	local n = #path
	for i = 1, n do
		local a, b = path[i], path[i % n + 1]
		if (a[2] > z) ~= (b[2] > z) then
			local xi = a[1] + (z - a[2]) / (b[2] - a[2]) * (b[1] - a[1])
			if xi > x then
				inside = not inside
			end
		end
	end
	return inside
end

-- Checkpoints about every `every` studs, the last on the start line, `laps` laps of them:
-- { x, z, dx, dz, corner }.
function TrackPath.checkpoints(self: TrackPath, every: number, laps: number?): { any }
	local per = math.max(4, math.floor(self.length / every + 0.5))
	local out = {}
	for _ = 1, laps or 1 do
		for i = 1, per do
			local x, z, dx, dz = self:at(self.length * i / per)
			table.insert(out, { x = x, z = z, dx = dx, dz = dz, corner = false })
		end
	end
	return out
end

return TrackPath
