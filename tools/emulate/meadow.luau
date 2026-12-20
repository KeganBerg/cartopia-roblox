--!nocheck
-- Pictures the open meadow inside the ring road (shared/MeadowLand, server/MeadowGround,
-- client/MeadowProps) without Studio: the ground server/MeadowGround would lay, as a height grid,
-- and the things client/MeadowProps would stand on it, as parts.
--
--   lune run tools/emulate/meadow.luau build/place.rbxl <x> <z> <radius> [season] [out.json]
--
-- The world is built as the server builds it (server/World, with free plots: a claimed town's
-- unbought land is the same meadow), every "Meadow" part counts as meadow as it does for
-- server/MeadowGround, and the edges' distances are worked out the same way (4-stud columns).
-- Writes { ground = { x0, z0, step, n, top, mat }, parts } (default build/meadow.json).

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Vector3 = roblox.Vector3

local args = process.args
local emu = Emu.load(args[1] or "build/place.rbxl")
local CX, CZ, R = tonumber(args[2] or "0") :: number, tonumber(args[3] or "-500") :: number, tonumber(args[4] or "200") :: number
local SEASON = args[5] or "winter"
local OUT = args[6] or "build/meadow.json"

local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
local MeadowLand = emu.require(RS.Shared.MeadowLand)

TownView.sharedGround = true
World.build(game.Workspace, TownView.MEADOW, nil, TownView.GRASS)

-- The meadow's rectangles (server/MeadowGround's rectOf).
local rects = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Name == "Meadow" then
		local p, s = d.CFrame.Position, d.Size
		if math.abs(p.Y + s.Y / 2 - MeadowLand.MEADOW_TOP) < 0.2 then
			table.insert(rects, { p.X - s.X / 2, p.X + s.X / 2, p.Z - s.Z / 2, p.Z + s.Z / 2 })
		end
	end
end
local REACH = MeadowLand.REACH
local function member(x, z)
	if math.abs(x) >= REACH or math.abs(z) >= REACH then
		return false
	end
	for _, r in rects do
		if x > r[1] and x < r[2] and z > r[3] and z < r[4] then
			return true
		end
	end
	return false
end

-- Edge distances on 4-stud columns (chamfer, as server/MeadowGround), over the area plus a pad.
local V = 4
local PAD = 8
local x0 = math.floor((CX - R) / V) * V - PAD * V
local z0 = math.floor((CZ - R) / V) * V - PAD * V
local N = math.ceil(2 * R / V) + 2 * PAD + 1
local mem, dist = {}, {}
for j = 0, N - 1 do
	for i = 0, N - 1 do
		local k = j * N + i + 1
		mem[k] = member(x0 + i * V + V / 2, z0 + j * V + V / 2)
		dist[k] = if mem[k] then 99 else 0
	end
end
local D = math.sqrt(2) * V
for pass = 1, 2 do
	local a, b, st = 0, N - 1, 1
	if pass == 2 then
		a, b, st = N - 1, 0, -1
	end
	for j = a, b, st do
		for i = a, b, st do
			local k = j * N + i + 1
			local v = dist[k]
			if v > 0 then
				local function try(ii, jj, w)
					if ii >= 0 and ii < N and jj >= 0 and jj < N then
						v = math.min(v, dist[jj * N + ii + 1] + w)
					end
				end
				try(i - st, j, V)
				try(i, j - st, V)
				try(i - st, j - st, D)
				try(i + st, j - st, D)
				dist[k] = v
			end
		end
	end
end
local function col(x, z)
	local i, j = math.floor((x - x0) / V), math.floor((z - z0) / V)
	if i < 0 or j < 0 or i >= N or j >= N then
		return nil
	end
	return j * N + i + 1
end

-- The ground, every STEP studs (finer than a voxel, as Roblox smooths it).
local STEP = 2
local gx0, gz0 = CX - R, CZ - R
local n = math.floor(2 * R / STEP) + 1
local tops, mats = table.create(n * n, 0), table.create(n * n, "")
local function surfaceAt(x, z)
	local c = col(x, z)
	if not c or not mem[c] then
		return nil, nil
	end
	return MeadowLand.surface(x, z, SEASON, dist[c], 99)
end
for j = 0, n - 1 do
	for i = 0, n - 1 do
		local x, z = gx0 + i * STEP, gz0 + j * STEP
		local top, mat = surfaceAt(x, z)
		local k = j * n + i + 1
		tops[k] = if top then MeadowLand.MEADOW_TOP + top else -99
		mats[k] = mat or ""
	end
end

-- client/MeadowProps on that ground.
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Catalog = emu.require(RS.Shared.Models.Catalog)
Catalog.SEASON = SEASON
local Props = emu.require(Client.MeadowProps)
Props._ground = function(x, z)
	local top, mat = surfaceAt(x, z)
	if not top or top < -0.5 or mat == "Path" or mat == "Ice" or mat == "Pond" then
		return nil, nil
	end
	return MeadowLand.MEADOW_TOP + top, nil
end
local folder = roblox.Instance.new("Folder")
folder.Name = "MeadowProps"
folder.Parent = game.Workspace
local C = MeadowLand.CELL
local count = 0
for ix = math.floor((CX - R) / C), math.floor((CX + R) / C) do
	for iz = math.floor((CZ - R) / C), math.floor((CZ + R) / C) do
		for _, p in MeadowLand.cell(ix, iz, SEASON) do
			if math.abs(p.x - CX) < R and math.abs(p.z - CZ) < R then
				local m = Props._build(p)
				if m then
					m.Parent = folder
					count += 1
				end
			end
		end
	end
end

-- server/FunSpots' sled hills, campfires and ponds.
local Fun = emu.require(SSS.Server.FunSpots)
for _, sp in MeadowLand.spots(SEASON) do
	if math.abs(sp.x - CX) < R + 140 and math.abs(sp.z - CZ) < R + 140 then
		Fun._build(sp, SEASON).Parent = folder
		count += 1
	end
end

local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 and d.Name ~= "Meadow" and d.Name ~= "Base" then
		local p = d.CFrame.Position
		if math.abs(p.X - CX) < R + 60 and math.abs(p.Z - CZ) < R + 60 and math.max(d.Size.X, d.Size.Z) < 3000 then
			table.insert(parts, Gui.partOf(d))
		end
	end
end
fs.writeFile(OUT, serde.encode("json", { ground = { x0 = gx0, z0 = gz0, step = STEP, n = n, top = tops, mat = mats }, parts = parts, season = SEASON }))
print(`{count} things, {#parts} parts -> {OUT}`)
