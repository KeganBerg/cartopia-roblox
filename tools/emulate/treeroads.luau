--!nocheck
-- Scans the whole shared world for trees and other plants standing on a road, lane, car park or
-- path, and fails if it finds any:
--
--   lune run tools/emulate/treeroads.luau build/place.rbxl
--
-- It builds the world as the server does (server/World: roads, town spurs, the hub and its
-- attractions), then sweeps a camera over every road so the clients' scatterers plant all they
-- would (client/WorldLife's verges, client/TrialScenery's trial-road dressing), and adds the
-- countryside's trees (shared/Landscape, server/Landscape plants them) and the hub's own trees.
-- Every plant's footprint (a tree's crown, a bush's spread) is tested against every paved part's
-- real footprint (World.Roads, World.Spurs, the Meet lot, Car Soccer, the stunt pad, the hub's
-- paths) and the countryside roads' asphalt and shoulders. It does not use shared/RoadClear, so it
-- checks that rule against the real world rather than itself.
--
-- JSON=1 also writes build/treeroads.json (roads, plants and hits, x/z/r) for a map picture.
-- (Lune's Random isn't Roblox's: the verges' exact spots differ live, but every spot they could
-- pick goes through the same test, so a clean run here means the rule holds.)

local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame, Enum = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Enum
-- (The city traffic's lights read the server clock.)
roblox.implementMethod("Workspace", "GetServerTimeNow", function()
	return 0
end)

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Builder = emu.require(RS.Shared.Models.Builder)
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)
-- (Every mesh counts as here, so the verges plant their trees: client/TownTrees.)
Builder.previewMeshes = true
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
local Landscape = emu.require(RS.Shared.Landscape)

TownView.sharedGround = true
local world = World.build(game.Workspace, TownView.MEADOW, nil, TownView.GRASS)

local cam = Instance.new("Camera")
cam.FieldOfView = 70
cam.ViewportSize = roblox.Vector2.new(1280, 800)
game.Workspace.CurrentCamera = cam

-- Paved footprints: oriented rectangles in x/z { cx, cz, ux, uz, hu, hv } (u: the part's right
-- vector flattened; v: across it).
local paved = {}
local function addPart(p)
	if not p:IsA("BasePart") or p.Transparency >= 1 then
		return
	end
	local cf, size = p.CFrame, p.Size
	-- The part's three axes flattened onto x/z: keep the two that lie most flat.
	local axes = {}
	for i, v in { { cf.RightVector, size.X }, { cf.UpVector, size.Y }, { cf.LookVector, size.Z } } do
		local flat = math.sqrt(v[1].X ^ 2 + v[1].Z ^ 2)
		table.insert(axes, { flat = flat, x = v[1].X, z = v[1].Z, len = v[2] })
	end
	table.sort(axes, function(a, b)
		return a.flat > b.flat
	end)
	local a, b = axes[1], axes[2]
	if a.flat < 0.5 or b.flat < 0.5 then
		return
	end
	local ux, uz = a.x / a.flat, a.z / a.flat
	-- Round parts (cylinders standing up) are treated as their square: a little generous.
	table.insert(paved, { cf.Position.X, cf.Position.Z, ux, uz, a.len * a.flat / 2, b.len * b.flat / 2, p:GetFullName() })
end
local function addAll(inst)
	if not inst then
		return
	end
	for _, d in inst:GetDescendants() do
		addPart(d)
	end
end
addAll(world:FindFirstChild("Roads"))
addAll(world:FindFirstChild("Spurs"))
for _, name in { "MeetLot", "Soccer", "StuntPark" } do
	local m = world:FindFirstChild(name, true)
	if m then
		for _, d in m:GetDescendants() do
			-- Only what lies on the ground (asphalt, pads, lines), not walls, stands or ramps.
			if d:IsA("BasePart") and d.Size.Y <= 2 and d.CFrame.Position.Y < 1.5 then
				addPart(d)
			end
		end
	end
end
local hub = world:FindFirstChild("Hub")
for _, d in (if hub then hub:GetChildren() else {}) do
	if d.Name == "Path" and d:IsA("BasePart") and d.Shape ~= Enum.PartType.Cylinder then
		addPart(d)
	end
end
print(`{#paved} paved parts`)

-- Distance from (x, z) to a footprint (0 inside).
local function distTo(r, x, z)
	local dx, dz = x - r[1], z - r[2]
	local u = dx * r[3] + dz * r[4]
	local v = -dx * r[4] + dz * r[3]
	local ou = math.max(math.abs(u) - r[5], 0)
	local ov = math.max(math.abs(v) - r[6], 0)
	return math.sqrt(ou * ou + ov * ov)
end
-- A bucket grid so each plant only looks at the parts near it.
local CELL = 200
local grid = {}
for _, r in paved do
	local reach = math.sqrt(r[5] ^ 2 + r[6] ^ 2)
	for cx = math.floor((r[1] - reach) / CELL), math.floor((r[1] + reach) / CELL) do
		for cz = math.floor((r[2] - reach) / CELL), math.floor((r[2] + reach) / CELL) do
			local k = cx .. "," .. cz
			grid[k] = grid[k] or {}
			table.insert(grid[k], r)
		end
	end
end
local function nearestPaved(x, z)
	local best, what = math.huge, nil
	for _, r in grid[math.floor(x / CELL) .. "," .. math.floor(z / CELL)] or {} do
		local d = distTo(r, x, z)
		if d < best then
			best, what = d, r[7]
		end
	end
	-- The countryside roads are Terrain: their asphalt and shoulders, from the middle line.
	local d = Landscape.road(x, z) - Landscape.SHOULDER
	if math.max(math.abs(x), math.abs(z)) > Landscape.INNER - 40 and d < best then
		best, what = d, "Landscape road"
	end
	return best, what
end

-- Plants: { x, z, r (how far it reaches), what }.
local plants = {}
local seen = {}
local function addPlant(x, z, r, what)
	local key = string.format("%.1f,%.1f,%s", x, z, what)
	if seen[key] then
		return
	end
	seen[key] = true
	table.insert(plants, { x, z, r, what })
end
-- A model's spread round its pivot, from its parts.
local function spread(m)
	local pivot = m:GetPivot().Position
	local r = 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local p = d.CFrame.Position
			local half = math.max(d.Size.X, d.Size.Z) / 2
			r = math.max(r, math.sqrt((p.X - pivot.X) ^ 2 + (p.Z - pivot.Z) ^ 2) + half)
		end
	end
	return pivot, r
end
local PLANTS = { bush = true, ["tree@1"] = true, ["pine@1"] = true }
local function plantName(n)
	return PLANTS[n] or string.match(n, "^rock:") or string.match(n, "^tuft:")
end
local function collect(folder)
	if not folder then
		return
	end
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "TreeCrown" then
			addPlant(d.CFrame.Position.X, d.CFrame.Position.Z, d.Size.X / 2, "verge tree")
		elseif d:IsA("Model") and plantName(d.Name) then
			local p, r = spread(d)
			addPlant(p.X, p.Z, r, d.Name)
		end
	end
end

-- Sweep the camera along every road line (both ways) and round the hub, stepping the clients'
-- scatterers so they build every stretch they would.
local WorldLife = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.WorldLife)
local TrialScenery = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.TrialScenery)
local lifeStep = WorldLife.attach(world)
local trialStep = TrialScenery.attach(world)
local lines = {}
for k = -2, 3 do
	table.insert(lines, (k - 0.5) * World.PITCH)
end
table.insert(lines, 0)
local stops = 0
for _, l in lines do
	for s = -3600, 3600, 300 do
		for _, eye in { Vector3.new(s, 40, l), Vector3.new(l, 40, s) } do
			cam.CFrame = CFrame.new(eye)
			lifeStep(1, eye, nil, false)
			trialStep(eye)
			collect(game.Workspace:FindFirstChild("Verges"))
			collect(game.Workspace:FindFirstChild("TrialScenery"))
			stops += 1
		end
	end
end
print(`{stops} camera stops`)
-- Whatever TrialScenery's folder is called.
for _, f in game.Workspace:GetChildren() do
	if f:IsA("Folder") and f.Name ~= "Verges" then
		collect(f)
	end
end

-- The countryside's trees (server/Landscape scales the towns' oak/pine; crown ~6.6 studs round).
for _, season in { "winter", "summer" } do
	for _, t in Landscape.trees(season) do
		addPlant(t[1], t[2], 6.6 * t[5], `country {t[4]}`)
	end
end
-- The hub's and Motor Row's own trees.
collect(hub)
collect(world:FindFirstChild("MotorRow", true))

local counts, hits = {}, {}
for _, p in plants do
	counts[p[4]] = (counts[p[4]] or 0) + 1
	local d, what = nearestPaved(p[1], p[2])
	if d < p[3] then
		table.insert(hits, { p = p, d = d, what = what })
	end
end
local kinds = {}
for k, n in counts do
	table.insert(kinds, `{k} {n}`)
end
table.sort(kinds)
print(`{#plants} plants: {table.concat(kinds, ", ")}`)
table.sort(hits, function(a, b)
	return a.d < b.d
end)
for i, h in hits do
	if i > 40 then
		print(`  ... and {#hits - 40} more`)
		break
	end
	local p = h.p
	print(string.format("  %s at %.0f, %.0f reaches %.1f studs over %s", p[4], p[1], p[2], p[3] - h.d, h.what))
end

if process.env.JSON then
	local fs = require("@lune/fs")
	local serde = require("@lune/serde")
	local out = { roads = {}, plants = {}, hits = {} }
	for _, r in paved do
		table.insert(out.roads, { r[1], r[2], r[3], r[4], r[5], r[6] })
	end
	for _, p in plants do
		table.insert(out.plants, { p[1], p[2], p[3], p[4] })
	end
	for _, h in hits do
		table.insert(out.hits, { h.p[1], h.p[2], h.p[3], h.p[4], h.d })
	end
	out.country = Landscape.ROADS
	fs.writeFile("build/treeroads.json", serde.encode("json", out))
end

print(`{#hits} plants on a road, lane, car park or path`)
if #hits > 0 then
	error("plants on roads", 0)
end
print("ok")
