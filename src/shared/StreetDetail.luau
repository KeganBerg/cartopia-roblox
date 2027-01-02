--!strict
-- Fine detail on the street furniture of players' towns: the bolts, brackets, hinges and lettering
-- the plain models leave out, real backs on the signs, and snow on top in winter. Worked out once a
-- kind, in the thing's own frame, as pieces in shared/TownDetail's shape; client/StreetDetail
-- builds them near the camera.
--
--   prop:<kind>   sidewalk furniture (server/TownView, its front to -z, the pavement at y = 0.8)
--   lamp:<kind>   the town's street lamps (shared/StreetLamps, the foot at y = 0)
--   decor:<def>   what players place themselves (benches, bus stops...), the ground at y = 0
--
-- A piece with sign = "speed" carries the speed limit's lettering on its -z face ("plaque": its +z).
-- One with s = "Mesh" is a mesh of shared/Nature's kit; rx, ry, rz turn a piece (up first, then over).

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Park = shared("ParkDetail") -- (the decorations' own lists)
local Road = shared("RoadDetail") -- (the road tiles' own)
local Nature = shared("Nature")

local StreetDetail = {}

type Piece = { [string]: any }

local SNOW = "f4f8fc"
local STEEL, STEEL_DARK, IRON, BRASS = "8f999f", "5d676d", "20262d", "c9a24a"

local function kit(out: { Piece }, winter: boolean)
	local K = {}
	local ox, oy, oz = 0, 0, 0
	local function add(s: string?, x: number, y: number, z: number, w: number, h: number, d: number, c: string, m: string?, far: boolean?): Piece
		local p: Piece = { x = ox + x, y = oy + y, z = oz + z, w = w, h = h, d = d, c = c, m = m or "Metal", s = s, far = far }
		table.insert(out, p)
		return p
	end
	function K.box(x: number, y: number, z: number, w: number, h: number, d: number, c: string, m: string?): Piece
		return add(nil, x, y, z, w, h, d, c, m)
	end
	-- Measured from this corner from here on.
	function K.from(x: number, z: number)
		ox, oz = x, z
	end
	-- Everything from here on so much higher.
	function K.lift(y: number)
		oy = y
	end
	-- A round bar from one point to another.
	function K.rod(x1: number, y1: number, z1: number, x2: number, y2: number, z2: number, thick: number, c: string, m: string?): Piece
		local dx, dy, dz = x2 - x1, y2 - y1, z2 - z1
		local flat = math.sqrt(dx * dx + dz * dz)
		local p = add("CylZ", (x1 + x2) / 2, (y1 + y2) / 2, (z1 + z2) / 2, thick, thick, math.sqrt(flat * flat + dy * dy), c, m)
		p.ry, p.rx = math.atan2(dx, dz), -math.atan2(dy, flat)
		return p
	end
	-- Boxes on a wall that faces `a` round from +z: how far along it, up, and out from the middle.
	function K.face(a: number)
		local sin, cos = math.sin(a), math.cos(a)
		return function(u: number, y: number, out: number, w: number, h: number, d: number, c: string, m: string?): Piece
			local p = add(nil, u * cos + out * sin, y, out * cos - u * sin, w, h, d, c, m)
			p.ry = a
			return p
		end
	end
	-- Plants and rocks of shared/Nature's kit. With `far`, their bigger pieces are seen from far too.
	function K.plant(grow: ({ Piece }) -> (), far: boolean)
		local list: { Piece } = {}
		grow(list)
		for _, q in list do
			local role = string.match(q.mesh, ":(%w+)$")
			local p = add("Mesh", q.u, q.y, q.v, q.w, q.h, q.d, string.sub(q.c, 2), q.m, far and role ~= "shade" and role ~= "heart" and role ~= "stem")
			p.mesh, p.ry, p.n = q.mesh, q.ry, q.n
		end
	end
	-- Standing up, its foot at y0.
	function K.tube(x: number, y0: number, z: number, h: number, d: number, c: string, m: string?)
		add("Cyl", x, y0 + h / 2, z, d, h, d, c, m)
	end
	-- Facing along z: a disc or bolt head.
	function K.disc(x: number, y: number, z: number, d: number, thick: number, c: string, m: string?)
		add("CylZ", x, y, z, d, d, thick, c, m)
	end
	function K.ball(x: number, y: number, z: number, d: number, c: string, m: string?): Piece
		return add("Drop", x, y, z, d, d, d, c, m)
	end
	-- Snow lying on something whose top is at y: a soft mound, or a run of mounds (on a slab, on a roof).
	function K.snow(x: number, y: number, z: number, w: number, d: number, deep: number, tilt: number?): Piece?
		if not winter then
			return nil
		end
		-- (A mound's own uneven outline: shared/Nature. Each place's is always the same one.)
		local p = Nature.cover(ox + x, oy + y, oz + z, w, d, deep, math.floor(math.abs(x * 31 + z * 57 + y * 13)) + 1)
		p.far = w * d > 4
		table.insert(out, p)
		if tilt then
			p.slope = { x = ox + x, y = oy + y, z = oz + z, wide = w, run = d, thick = deep * 2, axis = "z", sign = 1, tilt = tilt }
		end
		return p
	end
	function K.drift(x: number, y: number, z: number, w: number, d: number, deep: number)
		if not winter then
			return
		end
		-- (A sheet over all of it, and low swells on that: mounds alone read as a row of white ovals.)
		add(nil, x, y + deep * 0.28, z, w * 0.98, deep * 0.56, d * 0.95, SNOW, "Snow", w * d > 30)
		local along = w >= d
		local long, short = math.max(w, d), math.min(w, d)
		local n = math.clamp(math.floor(long / short + 0.5), 2, 4)
		for i = 1, n do
			-- (Overlapping, and the end ones flush with the sheet's ends.)
			local l, tall = long / n * 1.3, deep * (if i % 2 == 0 then 1.9 else 1.5)
			local o = ((i - 1) / (n - 1) - 0.5) * (long * 0.96 - l)
			table.insert(out, Nature.cover(ox + x + (if along then o else 0), oy + y + deep * 0.5, oz + z + (if along then 0 else o), if along then l else short * 0.96, if along then short * 0.96 else l, tall * 0.4, i * 7 + math.floor(math.abs(x + z) * 3)))
		end
	end
	-- Four bolts round a middle.
	function K.bolts(x: number, y: number, z: number, r: number, c: string)
		for _, a in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
			K.tube(x + a[1] * r, y, z + a[2] * r, 0.12, 0.2, c)
		end
	end
	return K
end

local BUILD: { [string]: (any, boolean) -> () } = {}

-- ---- Sidewalk furniture --------------------------------------------------------------------------

BUILD["prop:sign"] = function(K)
	-- The face: a black line round the edge and the lettering set out as on a real sign.
	local z = -0.25
	local face = K.box(0, 6.4, z + 0.005, 1.6, 2, 0.02, "fafafa", "SmoothPlastic")
	face.sign = "speed"
	for _, s in { -1, 1 } do
		K.box(s * 0.74, 6.4, z - 0.01, 0.05, 1.9, 0.02, "14171a", "SmoothPlastic")
		K.box(0, 6.4 + s * 0.93, z - 0.01, 1.53, 0.05, 0.02, "14171a", "SmoothPlastic")
	end
	-- The back: two channels behind the plate, clamped round the post and bolted through.
	for _, y in { 5.72, 7.12 } do
		K.box(0, y, -0.09, 1.5, 0.16, 0.08, STEEL_DARK)
		K.tube(0, y - 0.11, 0, 0.22, 0.42, STEEL)
		for _, s in { -1, 1 } do
			K.disc(s * 0.58, y, -0.02, 0.12, 0.06, "d7dde0")
		end
	end
	-- The foot: a flange and its bolts.
	K.tube(0, 0.8, 0, 0.12, 0.9, STEEL_DARK)
	K.bolts(0, 0.92, 0, 0.26, "d7dde0")
	K.snow(0, 7.45, -0.16, 1.55, 0.3, 0.12)
end

BUILD["prop:bin"] = function(K)
	K.snow(0, 3.84, 0.14, 1.35, 1.2, 0.22)
	-- The lock and its plate on the back, where it's emptied.
	K.box(0, 2.35, 0.79, 0.42, 0.62, 0.05, "2c5134")
	K.disc(0, 2.45, 0.83, 0.16, 0.05, "d7dde0")
	K.box(0, 2.22, 0.83, 0.05, 0.14, 0.04, "1c1f22")
end

BUILD["prop:news"] = function(K)
	for i, s in { -1, 1 } do
		local x = s * 0.85
		local dark = if i == 1 then "8a1620" else "12467e"
		-- The back: a riveted panel, and the lid's two hinges.
		K.box(x, 2.15, 0.72, 1.12, 1.15, 0.05, dark)
		for _, a in { { -1, 1 }, { 1, 1 }, { -1, -1 }, { 1, -1 } } do
			K.disc(x + a[1] * 0.46, 2.15 + a[2] * 0.48, 0.75, 0.08, 0.04, "c9d0d4")
		end
		for _, h in { -1, 1 } do
			K.box(x + h * 0.4, 2.94, 0.74, 0.22, 0.2, 0.08, "2b3035")
		end
		-- (Along the lid, which falls away to the back.)
		K.snow(x, 3.2, 0.12, 1.36, 1.1, 0.13, 0.245)
	end
end

BUILD["prop:mail"] = function(K)
	-- The back: the collection door, its hinges and lock, and the card with the times.
	local z = 0.71
	K.box(0, 2.72, z, 1.24, 1.7, 0.05, "173f86")
	K.box(0, 2.72, z + 0.03, 1.1, 1.56, 0.04, "20509f")
	for _, y in { 2.2, 3.24 } do
		K.box(-0.6, y, z + 0.05, 0.12, 0.3, 0.08, "9fb0c4")
	end
	K.disc(0.38, 2.72, z + 0.06, 0.2, 0.05, "c9d0d4")
	K.box(0, 3.12, z + 0.06, 0.62, 0.4, 0.02, "f4f6f8", "SmoothPlastic")
	for i = 0, 2 do
		K.box(if i == 2 then -0.08 else 0, 3.23 - i * 0.1, z + 0.075, if i == 2 then 0.3 else 0.46, 0.035, 0.02, "3a4652", "SmoothPlastic")
	end
	K.snow(0, 4.25, 0.1, 1.1, 1.05, 0.2)
end

BUILD["prop:bollards"] = function(K)
	for x = -3, 3, 3 do
		K.bolts(x, 0.95, 0, 0.29, "8f999f")
		K.snow(x, 2.93, 0, 0.5, 0.5, 0.15)
	end
end

BUILD["prop:planter"] = function(K)
	-- Raised panels on the long sides and ends, and blocks it stands on at the corners.
	for _, s in { -1, 1 } do
		for _, x in { -0.72, 0.72 } do
			K.box(x, 1.55, s * 0.765, 1.2, 0.84, 0.06, "c9c4b9", "Concrete")
			K.box(x, 1.55, s * 0.79, 0.92, 0.56, 0.05, "aaa497", "Concrete")
		end
		K.box(s * 1.515, 1.55, 0, 0.06, 0.84, 1.1, "c9c4b9", "Concrete")
		K.box(s * 1.54, 1.55, 0, 0.05, 0.56, 0.82, "aaa497", "Concrete")
		K.snow(s * 1.55, 2.43, 0, 0.24, 1.7, 0.1)
		K.snow(0, 2.43, s * 0.79, 2.9, 0.22, 0.1)
	end
end

BUILD["prop:box"] = function(K)
	-- Hinges down the doors' outer edges, and louvres and a cable duct on the back and ends.
	for _, s in { -1, 1 } do
		for _, y in { 1.55, 2.6, 3.65 } do
			K.box(s * 1.13, y, -0.62, 0.09, 0.26, 0.07, STEEL_DARK)
		end
		for i = 0, 4 do
			K.box(s * 1.21, 3.1 + i * 0.16, 0, 0.05, 0.07, 0.8, "4f5d64")
		end
	end
	K.box(0, 2.55, 0.61, 2.0, 2.3, 0.05, "6d7f88")
	for i = 0, 5 do
		K.box(-0.35, 1.75 + i * 0.16, 0.65, 0.9, 0.07, 0.05, "4f5d64")
	end
	for _, a in { { -1, 1 }, { 1, 1 }, { -1, -1 }, { 1, -1 } } do
		K.disc(a[1] * 0.88, 2.55 + a[2] * 1.03, 0.64, 0.1, 0.04, "c9d0d4")
	end
	K.tube(0.62, 1.05, 0.75, 1.75, 0.2, "4a5359")
	K.box(0.62, 2.85, 0.72, 0.36, 0.3, 0.2, "4a5359")
	K.drift(0, 4.31, 0, 2.55, 1.36, 0.22)
end

BUILD["prop:bikes"] = function(K)
	for _, x in { -2, 0, 2 } do
		K.snow(x, 2.77, 0, 0.26, 0.75, 0.1)
	end
	K.snow(-1.65, 2.67, 1.05, 0.5, 0.36, 0.14)
end

BUILD["prop:meter"] = function(K)
	for _, s in { -1, 1 } do
		local x = s * 1.55
		-- The back: the coin door and its lock; on the post, the bay's number.
		K.box(x, 3.82, 0.265, 0.32, 0.5, 0.04, "4f5b62")
		K.disc(x, 3.86, 0.295, 0.12, 0.04, "d7dde0")
		K.box(x, 2.95, -0.15, 0.3, 0.24, 0.04, "2f6fb0", "SmoothPlastic")
		K.box(x, 2.95, -0.175, 0.14, 0.12, 0.02, "f4f6f8", "SmoothPlastic")
		K.tube(x, 3.3, 0, 0.14, 0.36, STEEL_DARK)
		K.snow(x, 4.43, 0, 0.44, 0.46, 0.13)
	end
end

BUILD["prop:hydrant"] = function(K)
	K.snow(0, 3.45, 0, 0.86, 0.86, 0.17)
	K.snow(0, 3.79, 0, 0.26, 0.26, 0.08)
	for _, s in { -1, 1 } do
		K.snow(s * 0.8, 2.74, 0, 0.3, 0.3, 0.08)
	end
end

-- ---- Street lamps ----------------------------------------------------------------------------------

-- Round the plinth: upright ribs, as cast iron has.
local function ribs(K: any, r: number, y0: number, h: number, n: number, d: number, c: string)
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		K.tube(math.cos(a) * r, y0, math.sin(a) * r, h, d, c)
	end
end

BUILD["lamp:cobra"] = function(K)
	-- Bolted down, with the hatch its wires are reached by, a number plate and a brace to the arm.
	K.box(0, 0.1, 0, 2.1, 0.2, 2.1, "7b858c")
	K.bolts(0, 0.2, 0, 0.88, "d7dde0")
	K.box(0, 2.15, 0.47, 0.44, 1.1, 0.07, "59646f")
	K.disc(0, 2.5, 0.51, 0.12, 0.04, "d7dde0")
	K.tube(0, 3.4, 0, 0.16, 1.05, "59646f")
	K.box(0, 5.6, 0.31, 0.44, 0.7, 0.05, "f0c23a", "SmoothPlastic")
	K.box(0, 5.72, 0.34, 0.26, 0.09, 0.02, "1c1f22", "SmoothPlastic")
	K.box(0, 5.52, 0.34, 0.26, 0.09, 0.02, "1c1f22", "SmoothPlastic")
	K.tube(0, 16.05, 0, 0.7, 0.86, "4b5763")
	K.tube(0, 14.5, 0, 0.3, 0.78, "4b5763")
	local brace = K.box(0, 15.75, -1.2, 0.18, 0.18, 3.4, "4b5763")
	brace.slope = { x = 0, y = 15.75, z = -1.2, wide = 0.18, run = 3.4, thick = 0.18, axis = "z", sign = 1, tilt = 0.79 }
	K.box(0, 17.42, -4.5, 1.5, 0.1, 3.1, "2b323b")
	K.box(0, 17.66, -2.95, 0.7, 0.34, 0.3, "4b5763")
	K.snow(0, 17.8, -4.9, 1.3, 2.1, 0.17)
	K.snow(0, 17.3, 0, 0.78, 0.78, 0.13)
end

BUILD["lamp:lantern"] = function(K)
	K.tube(0, 0.8, 0, 0.18, 1.66, "39434d")
	ribs(K, 0.66, 0.98, 1.5, 10, 0.17, "39434d")
	K.tube(0, 5.4, 0, 0.22, 0.82, "39434d")
	K.tube(0, 9.3, 0, 0.18, 0.8, "39434d")
	K.tube(0, 10.95, 0, 0.25, 1, "39434d")
	for _, s in { -1, 1 } do
		K.ball(s * 1.62, 10.2, 0, 0.42, BRASS)
	end
	-- The lantern's own bars: a rail across each pane and one down it, a foot and a deep eave.
	for _, s in { -1, 1 } do
		K.box(0, 13.25, s * 0.78, 1.5, 0.09, 0.08, IRON)
		K.box(s * 0.78, 13.25, 0, 0.08, 0.09, 1.5, IRON)
		K.box(0, 12.7, s * 0.775, 0.09, 2.2, 0.07, IRON)
		K.box(s * 0.775, 12.7, 0, 0.07, 2.2, 0.09, IRON)
	end
	K.box(0, 11.66, 0, 1.86, 0.16, 1.86, IRON)
	K.box(0, 13.76, 0, 1.96, 0.12, 1.96, BRASS)
	for _, a in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		K.ball(a[1] * 1.04, 14.24, a[2] * 1.04, 0.28, BRASS)
	end
	for _, s in { -1, 1 } do
		K.snow(s * 0.92, 14.14, 0, 0.44, 1.7, 0.14)
		K.snow(0, 14.14, s * 0.92, 1.7, 0.44, 0.14)
	end
	K.snow(0, 14.58, 0, 1.25, 1.25, 0.16)
end

BUILD["lamp:globe"] = function(K)
	K.tube(0, 0.7, 0, 0.16, 1.56, "39434d")
	ribs(K, 0.61, 0.86, 0.95, 10, 0.16, "39434d")
	K.tube(0, 1.9, 0, 0.16, 0.95, "39434d")
	K.tube(0, 6.9, 0, 0.2, 0.74, "39434d")
	-- Leaves cupping the globe, and a brass tip on its crown.
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		K.ball(math.cos(a) * 0.86, 11.42, math.sin(a) * 0.86, 0.44, "b08c3c")
	end
	K.tube(0, 14, 0, 0.16, 0.5, IRON)
	K.ball(0, 14.3, 0, 0.42, BRASS)
	K.snow(0, 13.74, 0, 1.75, 1.75, 0.2)
end

-- ---- What players place ------------------------------------------------------------------------------

BUILD["decor:bench"] = function(K)
	-- Snow along the seat's back half and the top rail; the front edge is brushed clear.
	K.drift(0, 1.32, 0.55, 10.2, 1.5, 0.2)
	K.snow(0, 4.24, 1.95, 10.2, 0.32, 0.12)
	K.snow(7.4, 3.72, 0.9, 1.3, 1.2, 0.22)
end

BUILD["decor:picnic"] = function(K)
	for _, s in { -1, 1 } do
		K.drift(0, 2.53, s * 4.45, 10.9, 1.4, 0.2)
	end
	K.drift(0, 4, 1.65, 10.9, 1.4, 0.16)
end

BUILD["decor:lamp"] = function(K)
	K.snow(2.2, 17.43, 0, 2.9, 0.34, 0.12)
	K.snow(0.1, 17.74, 0, 0.8, 0.8, 0.14)
	K.snow(4, 16.5, 0, 0.9, 0.9, 0.12)
end

BUILD["decor:busstop"] = function(K)
	-- The sign's back: bare metal with two straps round the pole, and a rim round the plate.
	K.disc(6, 15.5, 5.33, 3.5, 0.05, "a9b3b8")
	for _, y in { 14.7, 16.2 } do
		K.box(6, y, 5.27, 2.4, 0.26, 0.1, STEEL_DARK)
		for _, s in { -1, 1 } do
			K.disc(6 + s * 0.9, y, 5.21, 0.18, 0.06, "d7dde0")
		end
	end
	K.disc(6, 15.5, 5.5, 3.76, 0.16, "dfe5e8")
	-- The shelter: a gutter along the back of the roof with its pipe, and feet bolted to the slab.
	K.box(0, 12.72, -5.1, 14.9, 0.3, 0.3, "2e3a40")
	K.box(-7.15, 6.5, -5.1, 0.3, 12.2, 0.3, "2e3a40")
	for _, x in { -6.5, 6.5 } do
		for _, z in { -4.15, 0.55 } do
			K.box(x, 0.56, z, 1, 0.12, 1, "2e3a40")
			K.bolts(x, 0.62, z, 0.38, "b9c2c7")
		end
	end
	K.drift(0, 13.15, -1.8, 14.5, 6.1, 0.36)
	K.snow(6, 17.28, 5.5, 1.5, 0.34, 0.16)
end

BUILD["decor:billboard"] = function(K)
	-- The back: a steel frame the board is bolted to, with a strut from each post.
	for _, y in { 13.9, 17, 20.1 } do
		K.box(0, y, -0.5, 17.6, 0.36, 0.22, "67777f")
	end
	for _, x in { -8.4, -2.5, 2.5, 8.4 } do
		K.box(x, 17, -0.47, 0.3, 7.2, 0.16, "7c8d96")
	end
	for _, x in { -5, 5 } do
		K.box(x, 17, -0.66, 1.3, 0.7, 0.12, "4f5d64")
		K.box(x, 13.9, -0.66, 1.3, 0.7, 0.12, "4f5d64")
		for _, y in { 13.9, 17 } do
			for _, s in { -1, 1 } do
				K.disc(x + s * 0.48, y, -0.74, 0.2, 0.06, "d7dde0")
			end
		end
		K.box(x, 0.2, 0, 2.2, 0.4, 2.2, "a8a59c", "Concrete")
		K.bolts(x, 0.4, 0, 0.85, "b9c2c7")
	end
	K.drift(0, 21, 0, 17.8, 0.8, 0.2)
end

-- The pieces for one kind of thing ("prop:sign"), or nil if there's nothing to add to it.
local made: { [string]: { Piece } } = {}
function StreetDetail.pieces(kind: string, season: string, level: number?): { Piece }?
	local make, grow = BUILD[kind], Park.BUILD[kind]
	if not make and not grow then
		return nil
	end
	local grade = Park.grade(kind, level or 1)
	local key = `{kind}|{season}|{grade}`
	local have = made[key]
	if not have then
		have = {}
		local winter = season == "winter"
		if make then
			make(kit(have, winter), winter)
		end
		if grow then
			grow(kit(have, winter), winter, grade)
		end
		made[key] = have
	end
	return have
end

-- Where the middles are of the plain model's pieces this list stands in for (none: nil).
function StreetDetail.hides(kind: string, season: string): { { number } }?
	return Park.HIDE[kind] or (if season == "winter" then Park.WINTER_HIDE[kind] else nil)
end

-- Leaves and petals for the plain trees, flowers and hedges a level has put round a decoration
-- (ParkDetail.garden; `boxes` lists its pieces), and the middles of what they stand in for.
function StreetDetail.garden(kind: string, season: string, boxes: () -> { any }): ({ Piece }, { { number } })
	local out: { Piece } = {}
	if not Park.GARDEN[kind] then
		return out, {}
	end
	return out, Park.garden(kit(out, season == "winter"), boxes(), season == "winter", kind)
end

-- The pieces for a road tile, from what server/TownView wrote on it (shared/RoadDetail).
local roads: { [string]: { Piece } } = {}
function StreetDetail.road(text: string, season: string): { Piece }?
	local key = `{text}|{season}`
	local have = roads[key]
	if not have then
		local tile = Road.read(text)
		if not tile then
			return nil
		end
		have = {}
		Road.build(kit(have, season == "winter"), tile, season)
		roads[key] = have
	end
	return have
end

function StreetDetail.kinds(): { string }
	local out = {}
	for k in BUILD do
		table.insert(out, k)
	end
	for k in Park.BUILD do
		if not BUILD[k] then
			table.insert(out, k)
		end
	end
	table.sort(out)
	return out
end

return StreetDetail
