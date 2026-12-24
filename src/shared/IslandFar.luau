--!strict
-- Mango Key's far copy: the island's ground as a coarse sheet of triangles (two wedges each) a
-- little under its real Terrain, so the far side of the island still stands there when it's further
-- off than Roblox streams Terrain to a player (the world's StreamingTargetRadius, 1,024 studs: the
-- island is 1,800 across). client/Island shows each tile of it only past NEAR studs from the
-- player, where the real ground may be gone; nearer, the real ground covers it anyway.
--
-- Plain arithmetic (shared/Island's own heights and materials), so the tests can check the wedges
-- meet at the triangles' corners.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Island = shared("Island")

local Far = {}

Far.STEP = 80 -- studs between the sheet's corners
Far.DOWN = 2.5 -- the sheet sits this far under the real ground
Far.TILE = 320 -- studs across a tile (shown or hidden as one)
Far.NEAR = 760 -- a tile shows only once its middle is this far from the player
Far.THICK = 0.4 -- the wedges' thickness

-- The colours of the island's ground (client/Island gives the real Terrain the same ones there).
Far.COLOURS = {
	Grass = "#5fae3e",
	LeafyGrass = "#3f8a32", -- (the lush patches: a deeper green)
	Sand = "#f1e3bd",
	Ground = "#7a5a3c",
	Rock = "#7d776f",
	Basalt = "#3b3836",
	CrackedLava = "#5a3326",
	Asphalt = "#4a4d52", -- (under the roads)
	Mud = "#5e4a33", -- (the mangroves' flats)
}

type V3 = { number }
local function sub(a: V3, b: V3): V3
	return { a[1] - b[1], a[2] - b[2], a[3] - b[3] }
end
local function add(a: V3, b: V3): V3
	return { a[1] + b[1], a[2] + b[2], a[3] + b[3] }
end
local function scale(a: V3, k: number): V3
	return { a[1] * k, a[2] * k, a[3] * k }
end
local function dot(a: V3, b: V3): number
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end
local function cross(a: V3, b: V3): V3
	return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end
local function unit(a: V3): V3
	local l = math.sqrt(dot(a, a))
	if l < 1e-9 then
		return { 0, 1, 0 }
	end
	return { a[1] / l, a[2] / l, a[3] / l }
end
Far.sub, Far.add, Far.scale, Far.dot, Far.cross = sub, add, scale, dot, cross

-- A wedge: its middle, its axes (right, up, back: a Roblox WedgePart's x, y, z; its tall face at
-- +z, its slope down toward -z) and its size along up (h) and back (d).
export type Wedge = { at: V3, right: V3, up: V3, back: V3, h: number, d: number, c: string }

-- The two wedges that fill triangle a, b, c (the usual way: split at the foot of the corner
-- opposite its longest side).
function Far.triangle(a: V3, b: V3, c: V3, colour: string): (Wedge?, Wedge?)
	local ab, ac, bc = sub(b, a), sub(c, a), sub(c, b)
	local abd, acd, bcd = dot(ab, ab), dot(ac, ac), dot(bc, bc)
	-- (Order the corners so bc is the longest side.)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = sub(b, a), sub(c, a), sub(c, b)
	local n = cross(ac, ab)
	if dot(n, n) < 1e-9 then
		return nil, nil
	end
	local right = unit(n)
	local up = unit(cross(bc, right))
	local back = unit(bc)
	local height = math.abs(dot(ab, up))
	local w1 = { at = scale(add(a, b), 0.5), right = right, up = up, back = back, h = height, d = math.abs(dot(ab, back)), c = colour }
	local w2 = { at = scale(add(a, c), 0.5), right = scale(right, -1), up = up, back = scale(back, -1), h = height, d = math.abs(dot(ac, back)), c = colour }
	return w1, w2
end

-- The corners of a wedge's triangular side (its middle plane): the bottom front, the bottom back
-- and the top back.
function Far.corners(w: Wedge): { V3 }
	local function at(y: number, z: number): V3
		return add(w.at, add(scale(w.up, y), scale(w.back, z)))
	end
	return { at(-w.h / 2, -w.d / 2), at(-w.h / 2, w.d / 2), at(w.h / 2, w.d / 2) }
end

-- The whole sheet: its wedges in tiles (key "ix,iz" -> { middle x, z, wedges }), only where the
-- island stands out of the sea (any corner of a square over the water).
local cache: { [string]: { x: number, z: number, wedges: { Wedge } } }? = nil
function Far.tiles(): { [string]: { x: number, z: number, wedges: { Wedge } } }
	if cache then
		return cache
	end
	local S = Far.STEP
	local x0, x1 = Island.X - Island.A - S * 2, Island.X + Island.A + S * 2
	local z0, z1 = Island.Z - Island.B - S * 2, Island.Z + Island.B + S * 2
	local nx, nz = math.ceil((x1 - x0) / S), math.ceil((z1 - z0) / S)
	-- The ground on a grid twice as fine; each corner takes the lowest of the nine round it, so
	-- the sheet stays under the ground in hollows (Mount Ember's crater, the valleys) as well as on
	-- the rises it cuts across.
	local fine: { { number } } = {}
	for i = -1, nx * 2 + 1 do
		local row = {}
		for j = -1, nz * 2 + 1 do
			row[j] = Island.sample(x0 + i * S / 2, z0 + j * S / 2).h
		end
		fine[i] = row
	end
	local hs: { { number } } = {}
	local ms: { { string } } = {}
	for i = 0, nx do
		local hr, mr = {}, {}
		for j = 0, nz do
			local low = math.huge
			for di = -1, 1 do
				for dj = -1, 1 do
					low = math.min(low, fine[i * 2 + di][j * 2 + dj])
				end
			end
			hr[j], mr[j] = low, Island.sample(x0 + i * S, z0 + j * S).mat
		end
		hs[i], ms[i] = hr, mr
	end
	local out: { [string]: { x: number, z: number, wedges: { Wedge } } } = {}
	local function put(a: V3, b: V3, c: V3, colour: string)
		local mx, mz = (a[1] + b[1] + c[1]) / 3, (a[3] + b[3] + c[3]) / 3
		local ix, iz = math.floor(mx / Far.TILE), math.floor(mz / Far.TILE)
		local key = `{ix},{iz}`
		local t = out[key]
		if not t then
			t = { x = (ix + 0.5) * Far.TILE, z = (iz + 0.5) * Far.TILE, wedges = {} }
			out[key] = t
		end
		local w1, w2 = Far.triangle(a, b, c, colour)
		if w1 and w2 then
			table.insert(t.wedges, w1)
			table.insert(t.wedges, w2)
		end
	end
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			local h00, h10, h01, h11 = hs[i][j], hs[i + 1][j], hs[i][j + 1], hs[i + 1][j + 1]
			if math.max(h00, h10, h01, h11) < Island.WATER + 0.5 then
				continue
			end
			local function corner(di: number, dj: number, h: number): V3
				-- (Down to the sea's top at most: a coast square's sea corners meet the water.)
				return { x0 + (i + di) * S, math.max(h, Island.WATER - 1) - Far.DOWN, z0 + (j + dj) * S }
			end
			local a, b, c, d = corner(0, 0, h00), corner(1, 0, h10), corner(0, 1, h01), corner(1, 1, h11)
			-- (Its colour: the material most of its corners show, the sand's on a beach.)
			local count: { [string]: number } = {}
			local best, bestN = "Grass", 0
			for _, m in { ms[i][j], ms[i + 1][j], ms[i][j + 1], ms[i + 1][j + 1] } do
				count[m] = (count[m] or 0) + 1
				if count[m] > bestN then
					best, bestN = m, count[m]
				end
			end
			local colour = Far.COLOURS[best] or Far.COLOURS.Grass
			put(a, b, d, colour)
			put(a, d, c, colour)
		end
	end
	cache = out
	return out
end

return Far
