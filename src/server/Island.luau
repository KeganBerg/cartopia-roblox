--!strict
--!native
-- Mango Key on the server (shared/Island has its shape): its ground as Terrain, written in the
-- background a chunk at a time (Port Sol's first), and the Sunbird ferry's rides (shared/Ferry).
--
--   Ferry  RemoteFunction  client -> server: "sail" (at the Seaport terminal's window: to Port Sol)
--                                            "home" (at Port Sol's booth: back to the Seaport)
--          returns true, or nil and why not.
--
-- The ride itself is the client's (client/Island: the fade, the Sunbird sailing in, SKIP). The
-- server checks you're at a window and not racing, builds the island's ground round Port Sol if it
-- isn't in yet, and puts you in your car: for "sail" out of sight under Port Sol's pier while the
-- ship sails in (the client holds you there, then sets you on the pier); for "home" on the street by
-- the Seaport terminal.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Island = require(Shared:WaitForChild("Island")) :: any
local Ferry = require(Shared:WaitForChild("Ferry")) :: any

local IslandServer = {}

local V = 4 -- a voxel's size (server/Landscape's)
local CHUNK = Island.CHUNK // V -- voxels across a chunk (128 studs)
local SAMPLE = 2 -- the ground's shape is worked out every SAMPLE voxels and filled in between
local SURFACE_LIFT = V / 2 -- (as server/Landscape: Roblox draws a column's top this much over its fill)
local BUDGET = 0.006 -- seconds of each frame the background build may take

-- The lagoon's floor turns from pale sand to turquoise on its way down: Roblox tints its water about
-- the same at any depth, so with one sand all the way the lagoon was one flat pale colour out to a hard
-- line. Two materials that lie nowhere else in the world (a Terrain colour is the whole world's: snow,
-- tried first, turned the mainland's peaks green); client/Island colours them while you're there.
IslandServer.BED = { mid = -2.2, deep = -5, midMaterial = Enum.Material.Concrete, deepMaterial = Enum.Material.Cobblestone }

local MATERIALS: { [string]: Enum.Material } = {
	Sand = Enum.Material.Sand,
	Grass = Enum.Material.Grass,
	LeafyGrass = Enum.Material.LeafyGrass,
	Ground = Enum.Material.Ground,
	Rock = Enum.Material.Rock,
	Basalt = Enum.Material.Basalt,
	CrackedLava = Enum.Material.CrackedLava,
	Asphalt = Enum.Material.Asphalt,
	Mud = Enum.Material.Mud,
}

-- One chunk of the island's ground and sea: x0, z0 its corner (on the voxel grid).
local function chunk(terrain: Terrain, x0: number, z0: number)
	local ns = CHUNK // SAMPLE + 3
	local hs: { { number } } = {}
	local ms: { { string } } = {}
	local ws: { { number } } = {} -- (the water's top over each sample: the sea's, or a pool's)
	for i = 1, ns do
		local hr, mr, wr = {}, {}, {}
		for j = 1, ns do
			local s = Island.sample(x0 + (i - 2) * SAMPLE * V, z0 + (j - 2) * SAMPLE * V)
			hr[j], mr[j], wr[j] = s.h, s.mat, s.water or Island.WATER
		end
		hs[i], ms[i], ws[i] = hr, mr, wr
	end
	-- A column's height, filled in between the samples (u, v: voxel columns from the corner).
	local function heightAt(u: number, v: number): number
		local fu, fv = u / SAMPLE + 2 + 0.5 / SAMPLE, v / SAMPLE + 2 + 0.5 / SAMPLE
		local iu, iv = math.clamp(math.floor(fu), 1, ns - 1), math.clamp(math.floor(fv), 1, ns - 1)
		local tu, tv = fu - iu, fv - iv
		local a, b = hs[iu][iv], hs[iu + 1][iv]
		local c, d = hs[iu][iv + 1], hs[iu + 1][iv + 1]
		return (a + (b - a) * tu) + ((c + (d - c) * tu) - (a + (b - a) * tu)) * tv
	end
	-- Its material: the nearest sample's.
	local function materialAt(u: number, v: number): string
		local iu = math.clamp(math.floor(u / SAMPLE + 2 + 0.5), 1, ns)
		local iv = math.clamp(math.floor(v / SAMPLE + 2 + 0.5), 1, ns)
		return ms[iu][iv]
	end
	-- Its water's top: the nearest sample's.
	local function waterAt(u: number, v: number): number
		local iu = math.clamp(math.floor(u / SAMPLE + 2 + 0.5), 1, ns)
		local iv = math.clamp(math.floor(v / SAMPLE + 2 + 0.5), 1, ns)
		return ws[iu][iv]
	end
	local H: { { number } } = {}
	for u = -1, CHUNK do
		local row = {}
		for v = -1, CHUNK do
			row[v + 2] = heightAt(u, v)
		end
		H[u + 2] = row
	end
	local top, bottom = Island.WATER, math.huge
	local tops: { { number } } = {}
	local floors: { { number } } = {}
	local mats: { { Enum.Material } } = {}
	local waters: { { number } } = {}
	for u = 0, CHUNK - 1 do
		local tr, fr, mr, wr = {}, {}, {}, {}
		for v = 0, CHUNK - 1 do
			local h = H[u + 2][v + 2]
			-- (Filling in between samples can lift a column over Mount Ember's road at its hairpins.)
			h = Island.underEmber(x0 + u * V + V / 2, z0 + v * V + V / 2, h)
			local l, r, dn, up = H[u + 1][v + 2], H[u + 3][v + 2], H[u + 2][v + 1], H[u + 2][v + 3]
			local low = math.min(h, l, r, dn, up) - 12
			local m = MATERIALS[materialAt(u, v)] or Enum.Material.Grass
			-- (Steep faces above the beach show rock.)
			local slope = math.sqrt((r - l) ^ 2 + (up - dn) ^ 2) / (2 * V)
			if slope > 1.1 and (m == Enum.Material.Grass or m == Enum.Material.LeafyGrass) then
				m = Enum.Material.Rock
			end
			local w = waterAt(u, v)
			tr[v + 1], fr[v + 1], mr[v + 1], wr[v + 1] = h, low, m, w
			top = math.max(top, h, w)
			bottom = math.min(bottom, low)
		end
		tops[u + 1], floors[u + 1], mats[u + 1], waters[u + 1] = tr, fr, mr, wr
	end
	local y0 = math.floor(bottom / V) * V
	local y1 = math.ceil((top + V) / V) * V
	local ny = (y1 - y0) // V
	local material, occupancy, liquid = {}, {}, {}
	local Air = Enum.Material.Air
	for u = 1, CHUNK do
		local mx, ox, lx = {}, {}, {}
		for y = 1, ny do
			mx[y], ox[y], lx[y] = table.create(CHUNK, Air), table.create(CHUNK, 0), table.create(CHUNK, 0)
		end
		material[u], occupancy[u], liquid[u] = mx, ox, lx
		for v = 1, CHUNK do
			local h, floor, m = tops[u][v], floors[u][v], mats[u][v]
			local WATER = waters[u][v]
			if h < WATER and WATER == Island.WATER and m == Enum.Material.Sand then
				-- (In drifts, and scattered voxel by voxel where one gives way to the next.)
				local x, z = x0 + u * V, z0 + v * V
				local B = IslandServer.BED
				local d = h + math.noise(x / 37, z / 37, 4.7) * 1.4 + (math.noise(x * 0.731, z * 0.677, 9.1)) * 2.2
				if d < B.deep then
					m = B.deepMaterial
				elseif d < B.mid then
					m = B.midMaterial
				end
			end
			for y = 1, ny do
				local lo = y0 + (y - 1) * V
				local hi = lo + V
				local solid = if hi <= floor then 0 else math.clamp((h - SURFACE_LIFT - lo) / V, 0, 1)
				if solid > 0 then
					local deep = h - hi > V * 1.5
					local fill = if not deep then m elseif m == Enum.Material.Sand then Enum.Material.Sand elseif m == Enum.Material.Basalt or m == Enum.Material.CrackedLava then Enum.Material.Basalt else Enum.Material.Rock
					mx[y][v], ox[y][v] = fill, solid
				end
				-- (The water fills what the sand leaves of a voxel, in under the beach's edge as well.
				-- Written as sand or water, a voxel with a little sand in it held no water at all, and
				-- the sea was drawn with holes and a ragged edge over the shallows.)
				if lo < WATER and hi > floor and solid < 1 then
					lx[y][v] = math.clamp((WATER - lo) / V, 0, 1)
				end
			end
		end
	end
	local region = Region3.new(Vector3.new(x0, y0, z0), Vector3.new(x0 + CHUNK * V, y1, z0 + CHUNK * V))
	terrain:WriteVoxelChannels(region, V, { SolidMaterial = material, SolidOccupancy = occupancy, LiquidOccupancy = liquid } :: any)
end
IslandServer.chunk = chunk

-- Every chunk of the island's box, nearest Port Sol first: { x0, z0, distance, built? }.
local chunks: { { number } } = {}
do
	local S = CHUNK * V
	local B = Island.BOX
	local a = Ferry.islandArrive()
	local x = math.floor(B.x0 / S) * S
	while x < B.x1 do
		local z = math.floor(B.z0 / S) * S
		while z < B.z1 do
			local d = math.max(math.abs(x + S / 2 - a.x), math.abs(z + S / 2 - a.z))
			table.insert(chunks, { x, z, d })
			z += S
		end
		x += S
	end
	table.sort(chunks, function(p, q)
		return p[3] < q[3]
	end)
end
IslandServer.CHUNKS = chunks

-- Builds the ground round pos (within reach studs) now if it isn't in yet: before someone is put
-- there. Yields while it builds.
function IslandServer.prepare(pos: Vector3, reach: number?)
	local terrain = workspace.Terrain
	local R = reach or 700
	local S = CHUNK * V
	local budget = os.clock()
	for _, c in chunks do
		if not c[4] and math.max(math.abs(c[1] + S / 2 - pos.X), math.abs(c[2] + S / 2 - pos.Z)) < R + S / 2 then
			c[4] = 1
			chunk(terrain, c[1], c[2])
			if os.clock() - budget > 0.02 then
				RunService.Heartbeat:Wait()
				budget = os.clock()
			end
		end
	end
end

-- The island's Terrain colours (Basalt and CrackedLava are the island's alone; the client gives its
-- grass, sand and rock their tropical colours while you're there: client/Island).
local function colours(terrain: Terrain)
	terrain:SetMaterialColor(Enum.Material.Basalt, Color3.fromHex("#3b3836"))
	terrain:SetMaterialColor(Enum.Material.CrackedLava, Color3.fromHex("#5a3326"))
end

function IslandServer.start(remotes: Instance, opts: { place: (Player, CFrame) -> boolean, busy: (Player) -> boolean, unrent: ((Player) -> ())? })
	local terrain = workspace.Terrain
	colours(terrain)
	-- The ground, in the background (Port Sol's first, so it's in long before anyone sails).
	task.spawn(function()
		task.wait(5)
		local t = os.clock()
		for _, c in chunks do
			if not c[4] then
				c[4] = 1
				local ok, err = pcall(chunk, terrain, c[1], c[2])
				if not ok then
					warn(`[Cartopia] Mango Key ground: {err}`)
				end
			end
			if os.clock() - t > BUDGET then
				RunService.Heartbeat:Wait()
				t = os.clock()
			end
		end
	end)

	local fn = Instance.new("RemoteFunction")
	fn.Name = "Ferry"
	fn.Parent = remotes
	local last: { [number]: number } = {}
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId] = nil
	end)
	fn.OnServerInvoke = function(player: Player, op: any): (boolean?, string?)
		if op ~= "sail" and op ~= "home" then
			return nil, "no such ride"
		end
		local now = os.clock()
		if now - (last[player.UserId] or -math.huge) < Ferry.COOLDOWN then
			return nil, "too soon"
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return nil, "no character"
		end
		if opts.busy(player) then
			return nil, "finish race"
		end
		local p = root.Position
		if not Ferry.near(op, p.X, p.Z) then
			return nil, "too far"
		end
		last[player.UserId] = now
		if op == "sail" then
			local a = Ferry.islandArrive()
			pcall(IslandServer.prepare, Vector3.new(a.x, 0, a.z), 700)
			local hp = Ferry.hold()
			local h = Vector3.new(hp.x, hp.y, hp.z)
			if not opts.place(player, CFrame.lookAt(h, h + Vector3.new(a.dx, 0, a.dz))) then
				return nil, "can't drive here"
			end
		else
			-- (An island rental stays on the island: home in their own car.)
			if opts.unrent then
				pcall(opts.unrent, player)
			end
			local a = Ferry.meridianArrive()
			local at = Vector3.new(a.x, a.y, a.z)
			if not opts.place(player, CFrame.lookAt(at, at + Vector3.new(a.dx, 0, a.dz))) then
				return nil, "can't drive here"
			end
		end
		return true, nil
	end
end

return IslandServer
