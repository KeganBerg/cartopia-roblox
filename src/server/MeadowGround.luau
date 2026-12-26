--!strict
--!native
-- Lays the open meadow inside the last ring road as Terrain (shared/MeadowLand has its shape:
-- rolling drifts, snow with grass, earth and frozen puddles showing through in winter, trodden
-- paths), over every flat "Meadow" part: server/World's (round every town and the hub) and
-- server/TownView's (a town's land nobody has bought yet). It follows those parts: when a plot is
-- claimed or a town buys land, its meadow part goes and so does the ground over it, at once, so the
-- town's new lawn is never buried; when meadow comes back, so does the ground.
--
-- The flat parts stay underneath. The Terrain sits on them (its edges run down under them, so no
-- seam and nothing coplanar to flicker), and past the streaming radius, where Roblox draws no
-- Terrain, they're what players see (client/SeasonLook gives them the snow's colour in winter).
--
-- Anything standing on the meadow stays clear of it: flat things (pads, mats, a lane) keep their
-- own ground round them, and no drift piles up against anything taller (posts, signs, lamps).
-- Built in the background, nearest the players first, a slice of each frame at a time.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Land = require(Shared:WaitForChild("Landscape")) :: any
local MeadowLand = require(Shared:WaitForChild("MeadowLand")) :: any

local MeadowGround = {}

local V = 4 -- a voxel's size
local CHUNK = 32 -- voxels across a chunk (128 studs)
local S = CHUNK * V
local PAD = 4 -- voxels looked at round a chunk, for its edges' distances
local N = CHUNK + 2 * PAD
-- Roblox draws a column's surface about half a voxel above its filled height (server/Landscape).
local SURFACE_LIFT = V / 2
local TOP = MeadowLand.MEADOW_TOP
-- The rows written: down past the edges' sunk ground (with a full voxel under it), up past the
-- highest drift and the sled hills' tops (MeadowLand.HILL).
local Y0 = math.floor((TOP + MeadowLand.SINK - SURFACE_LIFT - 2 * V) / V) * V
local Y1 = math.ceil((TOP + 9 + MeadowLand.HILL.H - SURFACE_LIFT) / V) * V
-- Chunks reaching this far out share voxels with the countryside's (server/Landscape writes Air
-- over everything of its own chunks it doesn't fill), so they wait till it's done.
local SHARED_FROM = Land.INNER - S
local BUDGET = 0.006 -- seconds of each frame
local BIG = 99

local MATERIALS = {
	Snow = Enum.Material.Snow,
	Grass = Enum.Material.Grass,
	Earth = Enum.Material.Ground,
	Ice = Enum.Material.Glacier,
	-- A fun spot's frozen pond (MeadowLand.SPOTS): Terrain Ice, used nowhere else, so its colour is
	-- this module's: a clear blue that reads as a pond from above (Glacier's own white grain hid it).
	Pond = Enum.Material.Ice,
}
local POND_COLOUR = Color3.fromHex("#8fc8e8")
-- The trodden path: packed snow in winter (Concrete: its fine grain reads as packed snow, and nothing
-- else uses it, so its colour is this module's), earth the rest of the year.
-- (Not Salt: that's the desert's salt flats, which took this colour, a dull blue-grey.)
local PACKED = Enum.Material.Concrete
local PACKED_COLOUR = Color3.fromHex("#c3ccd6") -- (a shade under the snow, so the paths show)

type Rect = { x0: number, x1: number, z0: number, z1: number }

local season: string? = nil
local rects: { [BasePart]: Rect } = {}
-- Rects by chunk key, for the chunks they overlap (padded).
local byChunk: { [number]: { [BasePart]: Rect } } = {}
local written: { [number]: boolean } = {} -- chunks holding this module's ground
local dirty: { [number]: number } = {} -- chunk key -> priority (0 first: ground to take away)

local function key(ix: number, iz: number): number
	return (ix + 512) * 1024 + (iz + 512)
end
local function unkey(k: number): (number, number)
	return k // 1024 - 512, k % 1024 - 512
end

local function chunksOf(r: Rect): (number, number, number, number)
	local m = PAD * V
	return math.floor((r.x0 - m) / S), math.floor((r.x1 + m) / S), math.floor((r.z0 - m) / S), math.floor((r.z1 + m) / S)
end

local function mark(r: Rect, priority: number)
	local a, b, c, d = chunksOf(r)
	for ix = a, b do
		for iz = c, d do
			local k = key(ix, iz)
			dirty[k] = math.min(dirty[k] or priority, priority)
		end
	end
end

-- A flat meadow part: its top at the meadow's, lying flat.
local function rectOf(p: BasePart): Rect?
	if p.Name ~= "Meadow" then
		return nil
	end
	local cf = p.CFrame
	if math.abs(cf.UpVector.Y) < 0.999 or math.abs(cf.Position.Y + p.Size.Y / 2 - TOP) > 0.2 then
		return nil
	end
	local rx = math.abs(cf.RightVector.X) * p.Size.X + math.abs(cf.LookVector.X) * p.Size.Z
	local rz = math.abs(cf.RightVector.Z) * p.Size.X + math.abs(cf.LookVector.Z) * p.Size.Z
	local x, z = cf.Position.X, cf.Position.Z
	return { x0 = x - rx / 2, x1 = x + rx / 2, z0 = z - rz / 2, z1 = z + rz / 2 }
end

local function add(p: Instance)
	if not p:IsA("BasePart") or rects[p] then
		return
	end
	local r = rectOf(p)
	if not r then
		return
	end
	-- Only inside the ring road (the countryside's meadow colour is its own Terrain).
	local R = MeadowLand.REACH
	if r.x1 < -R or r.x0 > R or r.z1 < -R or r.z0 > R then
		return
	end
	rects[p] = r
	local a, b, c, d = chunksOf(r)
	for ix = a, b do
		for iz = c, d do
			local k = key(ix, iz)
			local list = byChunk[k]
			if not list then
				list = {}
				byChunk[k] = list
			end
			list[p] = r
		end
	end
	mark(r, 1)
end

local function remove(p: Instance)
	local r = rects[p :: any]
	if not r then
		return
	end
	rects[p :: any] = nil
	local a, b, c, d = chunksOf(r)
	for ix = a, b do
		for iz = c, d do
			local list = byChunk[key(ix, iz)]
			if list then
				list[p :: any] = nil
			end
		end
	end
	-- Taken away first, before the next frame's new ground (a town's new lawn) is buried.
	mark(r, 0)
end

-- Two-pass chamfer distance (studs) from every cell to the nearest `seed` cell, capped at BIG.
local DIAG = math.sqrt(2) * V
local function distance(seed: { boolean }): { number }
	local d = table.create(N * N, BIG)
	for i = 1, N * N do
		if seed[i] then
			d[i] = 0
		end
	end
	for j = 0, N - 1 do
		for i = 0, N - 1 do
			local k = j * N + i + 1
			local v = d[k]
			if v > 0 then
				if i > 0 then
					v = math.min(v, d[k - 1] + V)
				end
				if j > 0 then
					v = math.min(v, d[k - N] + V)
					if i > 0 then
						v = math.min(v, d[k - N - 1] + DIAG)
					end
					if i < N - 1 then
						v = math.min(v, d[k - N + 1] + DIAG)
					end
				end
				d[k] = v
			end
		end
	end
	for j = N - 1, 0, -1 do
		for i = N - 1, 0, -1 do
			local k = j * N + i + 1
			local v = d[k]
			if v > 0 then
				if i < N - 1 then
					v = math.min(v, d[k + 1] + V)
				end
				if j < N - 1 then
					v = math.min(v, d[k + N] + V)
					if i < N - 1 then
						v = math.min(v, d[k + N + 1] + DIAG)
					end
					if i > 0 then
						v = math.min(v, d[k + N - 1] + DIAG)
					end
				end
				d[k] = v
			end
		end
	end
	return d
end

-- What stands on the meadow round a chunk: cells under flat things (kept clear, with the meadow's
-- own flat ground) and under anything taller (no drift against it).
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
local function standing(x0: number, z0: number, clear: { boolean }, cap: { boolean })
	local skip: { Instance } = { workspace.Terrain }
	local world = workspace:FindFirstChild("World")
	local ground = world and world:FindFirstChild("Ground")
	if ground then
		table.insert(skip, ground)
	end
	-- (The fun spots' things, server/FunSpots: their ground is MeadowLand's own shape.)
	local spots = world and world:FindFirstChild("FunSpots")
	if spots then
		table.insert(skip, spots)
	end
	local towns = workspace:FindFirstChild("Towns")
	if towns then
		for _, t in towns:GetChildren() do
			local m = t:FindFirstChild("Meadow")
			if m then
				table.insert(skip, m)
			end
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(skip, player.Character)
		end
	end
	overlap.FilterDescendantsInstances = skip
	local w = N * V
	local box = CFrame.new(x0 - PAD * V + w / 2, TOP + 4.5, z0 - PAD * V + w / 2)
	local found = workspace:GetPartBoundsInBox(box, Vector3.new(w, 9, w), overlap)
	for _, p in found do
		if not p.Anchored or p.Transparency >= 1 then
			continue
		end
		local cf, size = p.CFrame, p.Size
		local hx = (math.abs(cf.RightVector.X) * size.X + math.abs(cf.UpVector.X) * size.Y + math.abs(cf.LookVector.X) * size.Z) / 2
		local hy = (math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z) / 2
		local hz = (math.abs(cf.RightVector.Z) * size.X + math.abs(cf.UpVector.Z) * size.Y + math.abs(cf.LookVector.Z) * size.Z) / 2
		local bottom = cf.Position.Y - hy
		if bottom > TOP + 3 then
			continue -- (up in the air: a lamp's head, a sign board)
		end
		local flat = hy * 2 < 2.5
		local grow = if flat then 1.5 else 2
		local into = if flat then clear else cap
		local i0 = math.max(0, math.floor((cf.Position.X - hx - grow - (x0 - PAD * V)) / V))
		local i1 = math.min(N - 1, math.floor((cf.Position.X + hx + grow - (x0 - PAD * V)) / V))
		local j0 = math.max(0, math.floor((cf.Position.Z - hz - grow - (z0 - PAD * V)) / V))
		local j1 = math.min(N - 1, math.floor((cf.Position.Z + hz + grow - (z0 - PAD * V)) / V))
		for j = j0, j1 do
			for i = i0, i1 do
				into[j * N + i + 1] = true
			end
		end
	end
end

-- Writes (or clears) this module's ground in chunk (ix, iz).
local function build(terrain: Terrain, ix: number, iz: number)
	local k = key(ix, iz)
	local list = byChunk[k]
	local x0, z0 = ix * S, iz * S
	local R = MeadowLand.REACH
	-- Which columns (chunk and pad) are meadow.
	local member = table.create(N * N, false)
	local any = false
	if list and next(list) then
		local all: { Rect } = {}
		for _, r in list do
			table.insert(all, r)
		end
		for j = 0, N - 1 do
			local z = z0 + (j - PAD) * V + V / 2
			for i = 0, N - 1 do
				local x = x0 + (i - PAD) * V + V / 2
				if math.abs(x) < R and math.abs(z) < R then
					for _, r in all do
						if x > r.x0 and x < r.x1 and z > r.z0 and z < r.z1 then
							member[j * N + i + 1] = true
							any = true
							break
						end
					end
				end
			end
		end
	end
	if not any and not written[k] then
		return
	end
	local edge, capD
	if any then
		local clear = table.create(N * N, false)
		local cap = table.create(N * N, false)
		standing(x0, z0, clear, cap)
		local seed = table.create(N * N, false)
		for i = 1, N * N do
			seed[i] = not member[i] or clear[i]
			if clear[i] then
				member[i] = false
			end
		end
		edge = distance(seed)
		capD = distance(cap)
	end
	local region = Region3.new(Vector3.new(x0, Y0, z0), Vector3.new(x0 + S, Y1, z0 + S))
	local mats, occs = terrain:ReadVoxels(region, V)
	local ny = (Y1 - Y0) // V
	local Air = Enum.Material.Air
	local winter = season == "winter"
	for u = 1, CHUNK do
		local x = x0 + (u - 1) * V + V / 2
		local mu, ou = mats[u], occs[u]
		for v = 1, CHUNK do
			local z = z0 + (v - 1) * V + V / 2
			if Land.inside(x, z) then
				continue -- (the countryside's)
			end
			local c = (v - 1 + PAD) * N + (u - 1 + PAD) + 1
			if not member[c] then
				for y = 1, ny do
					mu[y][v], ou[y][v] = Air, 0
				end
				continue
			end
			local top, what = MeadowLand.surface(x, z, season, edge[c], capD[c])
			local m = if what == "Path" then (if winter then PACKED else Enum.Material.Ground) else MATERIALS[what] or Enum.Material.Snow
			local fill = TOP + top - SURFACE_LIFT
			for y = 1, ny do
				local lo = Y0 + (y - 1) * V
				local solid = math.clamp((fill - lo) / V, 0, 1)
				if solid > 0 then
					mu[y][v], ou[y][v] = m, solid
				else
					mu[y][v], ou[y][v] = Air, 0
				end
			end
		end
	end
	terrain:WriteVoxels(region, V, mats, occs)
	written[k] = if any then true else nil
end

local function focuses(): { Vector3 }
	local spots = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		if root then
			table.insert(spots, root.Position)
		end
		local focus = player.ReplicationFocus
		if focus and focus:IsA("BasePart") then
			table.insert(spots, focus.Position)
		end
	end
	return spots
end

local started = false
-- Starts watching the meadow parts and building over them. buildSeason: Catalog.SEASON (the
-- season the world was built for, as server/Landscape).
function MeadowGround.start(buildSeason: string?)
	if started then
		return
	end
	started = true
	season = buildSeason
	local terrain = workspace.Terrain
	terrain:SetMaterialColor(PACKED, PACKED_COLOUR)
	terrain:SetMaterialColor(Enum.Material.Ice, POND_COLOUR)
	local function watch(root: Instance)
		for _, d in root:GetDescendants() do
			add(d)
		end
		root.DescendantAdded:Connect(add)
		root.DescendantRemoving:Connect(remove)
	end
	local world = workspace:WaitForChild("World")
	watch(world:WaitForChild("Ground"))
	watch(workspace:WaitForChild("Towns"))
	-- (A meadow part renamed or moved after it's added isn't followed: World and TownView make
	-- them once and only ever take them away or put them back.)
	task.spawn(function()
		local landDone = false
		local waited = os.clock()
		local spots: { Vector3 } = {}
		local sorted = -math.huge
		while true do
			if not landDone then
				local landscape = world:FindFirstChild("Landscape")
				landDone = (landscape ~= nil and landscape:GetAttribute("TerrainSeconds") ~= nil) or os.clock() - waited > 300
			end
			if os.clock() - sorted > 1 then
				spots = focuses()
				sorted = os.clock()
			end
			local budget = os.clock()
			while os.clock() - budget < BUDGET do
				-- The next chunk: ground to take away first, then nearest a player.
				local best, bestScore = nil, math.huge
				for k, pr in dirty do
					local ix, iz = unkey(k)
					local cx, cz = ix * S + S / 2, iz * S + S / 2
					if not landDone and math.max(math.abs(cx), math.abs(cz)) + S / 2 > SHARED_FROM then
						continue
					end
					local near = 1e6
					for _, p in spots do
						near = math.min(near, math.max(math.abs(cx - p.X), math.abs(cz - p.Z)))
					end
					local score = pr * 1e7 + near
					if score < bestScore then
						best, bestScore = k, score
					end
				end
				if not best then
					break
				end
				dirty[best] = nil
				local ix, iz = unkey(best)
				local ok, err = pcall(build, terrain, ix, iz)
				if not ok then
					warn(`MeadowGround: chunk {ix},{iz}: {err}`)
				end
			end
			RunService.Heartbeat:Wait()
		end
	end)
end

return MeadowGround
