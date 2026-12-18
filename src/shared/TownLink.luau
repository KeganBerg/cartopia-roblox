--!strict
-- The road that joins each town to the world's roads (server/World), so players can drive out of
-- their town and over to everyone else's.
--
-- It has two parts:
--  * the spur: a short road from the world road in front of the town (the hub side, as the town
--    square, shared/TownSquare) to the edge of the town's furthest land (560 studs from its
--    middle). It runs just right of the town square (looking from the road at the town), beside
--    the teleport pad, along one tile column of the town's grid, so it lines up with the town's
--    own road tiles. server/World draws it, with the world roads' kerbs and paint, and cuts the
--    meadow's Texture out from under it.
--  * the lane in: road tiles of the town's own grid from the spur in to the town's nearest road,
--    found fresh for every save (tiles), so it goes round the player's buildings. They're drawn by
--    server/TownView like any road tile, but they're not in the save: buildings, the economy and
--    the web game's rules never see them. When the town's own road already reaches the spur, the
--    lane is empty.
--
-- Plain Luau (no Vector3) so the tests can run it.

local TownSquare = (if (getfenv(1) :: any).game
	then require((getfenv(1) :: any).game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TownSquare"))
	else (require :: any)("./TownSquare")) :: any

local TownLink = {}

TownLink.TILE = 20 -- studs per town tile (data.TILE * Catalog.SCALE)
TownLink.GRID = 24 -- data.GRID: the tile grid is centred on the town's middle
TownLink.LO = -16 -- the furthest land tiles either way (land plots -2..4 of 8 tiles)
TownLink.HI = 39
TownLink.OFFSET = 130 -- the spur's middle, studs right of the town square's middle
TownLink.WIDTH = 20 -- the spur, sidewalks and all: one town tile
TownLink.KERB = 0 -- meadow kept clear either side of it
TownLink.NEAR = 560 -- from the town's middle: the edge of its furthest land...
TownLink.FAR = 678 -- ...to the world road's asphalt (World.PITCH / 2 - World.ROAD_W / 2)
TownLink.TOWN_TOP = 0.2 -- the town's asphalt top (server/TownView), where the spur meets it
TownLink.ROAD_TOP = -0.5 -- the world road's top (server/World)

-- The way to the hub (dx, dz) and the way right (rx, rz) looking from the road at the town (the
-- town square's frame: RightVector = up x toHub).
local function axes(ox: number, oz: number): (number, number, number, number)
	local dx, dz = TownSquare.toHubXZ(ox, oz)
	return dx, dz, dz, -dx
end

-- A tile index from studs off the town's middle.
local function tileOf(o: number): number
	return math.round(o / TownLink.TILE + (TownLink.GRID - 1) / 2)
end

-- The spur's footprint as x0, x1, z0, z1 in world studs (its kerbs included), for the town whose
-- middle is (ox, oz): for the world's meadow to keep off, and the roadside trees.
function TownLink.rectXZ(ox: number, oz: number): (number, number, number, number)
	local dx, dz, rx, rz = axes(ox, oz)
	local half = TownLink.WIDTH / 2 + TownLink.KERB
	local mx, mz = ox + rx * TownLink.OFFSET, oz + rz * TownLink.OFFSET
	if dx ~= 0 then
		local a, b = ox + dx * TownLink.NEAR, ox + dx * TownLink.FAR
		return math.min(a, b), math.max(a, b), mz - half, mz + half
	end
	local a, b = oz + dz * TownLink.NEAR, oz + dz * TownLink.FAR
	return mx - half, mx + half, math.min(a, b), math.max(a, b)
end

-- The spur's middle line: where it starts at the town's land (x, z), its far end on the world
-- road, and the way out (dx, dz).
function TownLink.spurXZ(ox: number, oz: number): (number, number, number, number, number, number)
	local dx, dz, rx, rz = axes(ox, oz)
	local mx, mz = ox + rx * TownLink.OFFSET, oz + rz * TownLink.OFFSET
	return mx + dx * TownLink.NEAR, mz + dz * TownLink.NEAR, mx + dx * TownLink.FAR, mz + dz * TownLink.FAR, dx, dz
end

-- Whether world point (x, z) is on a town's spur (with `pad` studs to spare round it). Plots sit
-- on the PITCH grid; the hub's middle (0, 0) has none.
function TownLink.covers(x: number, z: number, pad: number?): boolean
	local gx, gz = math.round(x / TownSquare.PITCH), math.round(z / TownSquare.PITCH)
	if (gx == 0 and gz == 0) or TownSquare.spare(gx, gz) then
		return false
	end
	local m = pad or 0
	local x0, x1, z0, z1 = TownLink.rectXZ(gx * TownSquare.PITCH, gz * TownSquare.PITCH)
	return x >= x0 - m and x <= x1 + m and z >= z0 - m and z <= z1 + m
end

-- The town tile where the spur comes in (on the furthest land toward the hub), and the one past
-- it (off the land, under the spur), whose only use is to give the lane its open end.
function TownLink.entry(ox: number, oz: number): (string, string)
	local dx, dz, rx, rz = axes(ox, oz)
	local edge = TownLink.NEAR - TownLink.TILE / 2
	local tx = tileOf(dx * edge + rx * TownLink.OFFSET)
	local tz = tileOf(dz * edge + rz * TownLink.OFFSET)
	return `{tx},{tz}`, `{tx + dx},{tz + dz}`
end

-- The tiles a town's buildings stand on (not those in storage), for the lane to go round.
-- defOf: data.buildingDef.
function TownLink.blockedOf(buildings: { any }, defOf: (string) -> any): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, b in buildings do
		if b.stored then
			continue
		end
		local def = defOf(b.def)
		local w, h = (def and def.w) or 1, (def and def.h) or 1
		if (b.rot or 0) % 2 == 1 then
			w, h = h, w
		end
		for i = 0, w - 1 do
			for j = 0, h - 1 do
				out[`{b.x + i},{b.z + j}`] = true
			end
		end
	end
	return out
end

local TURN = 3 -- extra cost of a bend, in tiles: the lane runs straight where it can
local STEPS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

-- The lane's tiles, from the spur in to the town's nearest road (that road tile not included),
-- going round `blocked` tiles. Empty when the town has no roads, the town's road already meets the
-- spur, or there's no way through. The lane may cross land not bought yet.
-- The last lane found for each town (its middle), and what it was found for: saves change every
-- few seconds (jobs, coins) far more often than their roads or buildings do.
local memo: { [string]: { key: string, lane: { string } } } = {}

function TownLink.tiles(ox: number, oz: number, roads: { string }, blocked: { [string]: boolean }): { string }
	if #roads == 0 then
		return {}
	end
	local cut = {}
	for k in blocked do
		table.insert(cut, k)
	end
	table.sort(cut)
	local key = table.concat(roads, ";") .. "|" .. table.concat(cut, ";")
	local town = `{ox},{oz}`
	local hit = memo[town]
	if hit and hit.key == key then
		return table.clone(hit.lane)
	end
	local lane = TownLink._find(ox, oz, roads, blocked)
	memo[town] = { key = key, lane = lane }
	return table.clone(lane)
end

function TownLink._find(ox: number, oz: number, roads: { string }, blocked: { [string]: boolean }): { string }
	local isRoad: { [string]: boolean } = {}
	for _, k in roads do
		isRoad[k] = true
	end
	local start = TownLink.entry(ox, oz)
	if isRoad[start] or blocked[start] then
		return {}
	end
	local sx, sz = string.match(start, "^(-?%d+),(-?%d+)$")
	local dx, dz = TownSquare.toHubXZ(ox, oz)
	-- Cheapest way in, by tiles and bends: a bucket queue of states (tile, heading).
	type State = { x: number, z: number, h: number, cost: number, prev: State? }
	local best: { [string]: number } = {}
	local buckets: { { State } } = {}
	local function push(s: State)
		local key = `{s.x},{s.z},{s.h}`
		if best[key] and best[key] <= s.cost then
			return
		end
		best[key] = s.cost
		local b = buckets[s.cost + 1]
		if not b then
			b = {}
			buckets[s.cost + 1] = b
		end
		table.insert(b, s)
	end
	-- Heading in: away from the hub.
	local h0 = 1
	for i, st in STEPS do
		if st[1] == -dx and st[2] == -dz then
			h0 = i
		end
	end
	push({ x = tonumber(sx) :: number, z = tonumber(sz) :: number, h = h0, cost = 0, prev = nil })
	local found: State? = nil
	local cost = 0
	local limit = (TownLink.HI - TownLink.LO + 1) ^ 2 * (1 + TURN)
	while not found and cost <= limit do
		local b = buckets[cost + 1]
		local i = 1
		while b and i <= #b do
			local s = b[i]
			i += 1
			if best[`{s.x},{s.z},{s.h}`] < s.cost then
				continue
			end
			for h, st in STEPS do
				local nx, nz = s.x + st[1], s.z + st[2]
				if nx < TownLink.LO or nx > TownLink.HI or nz < TownLink.LO or nz > TownLink.HI then
					continue
				end
				local k = `{nx},{nz}`
				if isRoad[k] then
					found = s
					break
				end
				if blocked[k] then
					continue
				end
				push({ x = nx, z = nz, h = h, cost = s.cost + 1 + (if h == s.h then 0 else TURN), prev = s })
			end
			if found then
				break
			end
		end
		cost += 1
	end
	local out = {}
	local s = found
	while s do
		table.insert(out, 1, `{s.x},{s.z}`)
		s = s.prev
	end
	return out
end

-- The roads to draw for a town: its own, the lane in, and the tile past the entry (only there to
-- open the lane's end onto the spur; never drawn). Returns that list, the lane, and the past tile.
function TownLink.roadsFor(ox: number, oz: number, roads: { string }, blocked: { [string]: boolean }): ({ string }, { string }, string)
	local lane = TownLink.tiles(ox, oz, roads, blocked)
	local _, past = TownLink.entry(ox, oz)
	local all = table.clone(roads)
	for _, k in lane do
		table.insert(all, k)
	end
	table.insert(all, past)
	return all, lane, past
end

-- Takes the wild meadow's plants and stones (a "wilds:x,z" model, client/Countryside and
-- client/WorldLife) off the lane's tiles, for the town whose middle is (ox, oz). lane: the lane's
-- tiles as a set. The wilds are merged into big meshes (a sheet of grass can be 140 studs
-- across), so a piece whose footprint touches the lane goes whole, and with it whatever stands on
-- the same spot (a tree's trunk with its crown).
function TownLink.clearWilds(model: Instance, ox: number, oz: number, lane: { [string]: boolean })
	if next(lane) == nil then
		return
	end
	local half = TownLink.TILE / 2
	local boxes = {}
	for k in lane do
		local x, z = string.match(k, "^(-?%d+),(-?%d+)$")
		local cx = ox + ((tonumber(x) :: number) - (TownLink.GRID - 1) / 2) * TownLink.TILE
		local cz = oz + ((tonumber(z) :: number) - (TownLink.GRID - 1) / 2) * TownLink.TILE
		table.insert(boxes, { cx - half - 2, cx + half + 2, cz - half - 2, cz + half + 2 })
	end
	local parts: { BasePart } = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(parts, p :: BasePart)
		end
	end
	local gone: { Vector3 } = {}
	local keep: { BasePart } = {}
	for _, p in parts do
		local c, s = p.CFrame.Position, p.Size
		local hit = false
		for _, r in boxes do
			if c.X - s.X / 2 < r[2] and c.X + s.X / 2 > r[1] and c.Z - s.Z / 2 < r[4] and c.Z + s.Z / 2 > r[3] then
				hit = true
				break
			end
		end
		if hit then
			table.insert(gone, c)
			p:Destroy()
		else
			table.insert(keep, p)
		end
	end
	for _, p in keep do
		local c = p.CFrame.Position
		for _, g in gone do
			if math.abs(c.X - g.X) < 2 and math.abs(c.Z - g.Z) < 2 then
				p:Destroy()
				break
			end
		end
	end
end

return TownLink
