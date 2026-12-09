--!nocheck
-- Rough performance census (run in the emulator): how many parts and other instances a town and
-- the shared world make, grouped by folder, and how long the busiest per-frame client steps
-- (TownLife's town traffic and people, WorldLife's road traffic) take per frame in Lune. Lune's
-- instances are slower than Roblox's, so read the times as a ranking, not real frame costs.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/perf.luau build/place.rbxl
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local NOW = 1760000000000
emu.require(RS.Shared.Game.__js).setClock(function()
	return NOW
end)
local store = emu.require(RS.Shared.Game.store)
local Towns = emu.require(SSS.Server.Towns)
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
local Builder = emu.require(RS.Shared.Models.Builder)
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)

local function census(root: Instance, label: string)
	local kinds, total, parts, shadow, collide, touch, query, lights, guis = {}, 0, 0, 0, 0, 0, 0, 0, 0
	for _, d in root:GetDescendants() do
		total += 1
		kinds[d.ClassName] = (kinds[d.ClassName] or 0) + 1
		if d:IsA("BasePart") then
			parts += 1
			local function get(p)
				local ok, v = pcall(function()
					return d[p]
				end)
				return ok and v
			end
			if get("CastShadow") ~= false then shadow += 1 end
			if get("CanCollide") ~= false then collide += 1 end
			if get("CanTouch") ~= false then touch += 1 end
			if get("CanQuery") ~= false then query += 1 end
		elseif d:IsA("Light") then
			lights += 1
		elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
			guis += 1
		end
	end
	print(string.format("%-28s %6d instances %6d parts (shadow %d, collide %d, touch %d, query %d) %d lights %d 3D guis", label, total, parts, shadow, collide, touch, query, lights, guis))
	return kinds
end

TownView.sharedGround = true
local world = World.build(game.Workspace, TownView.MEADOW, function(p)
	TownView.groundTexture(p, "meadow", Vector3.new(80, 0, 80))
end, TownView.GRASS)
local towns = Towns.new(store, function()
	return NOW
end)
local folder = Instance.new("Folder")
folder.Name = "Towns"
folder.Parent = game.Workspace
local views = {}
for i = 0, 2 do
	local id = i + 1
	towns:open(id, nil)
	if i == 1 then
		towns:_with(id, function(s)
			local save = towns:save(id)
			save.coins = 1e6
			save.level = 20
			s.loadSave(save)
		end)
		towns:run(id, "placeBuilding", "rescue", 12, 12)
	end
	local view = TownView.new(folder, `Player{id}`, World.origin(i), id, function() end)
	view:render(towns:save(id))
	World.setOwner(world, i, id, "P" .. id)
	views[id] = view
end
pcall(Builder.useLibrary, 1)

local cam = Instance.new("Camera")
cam.FieldOfView = 70
cam.ViewportSize = roblox.Vector2.new(1280, 800)
game.Workspace.CurrentCamera = cam
local o = World.origin(0)
cam.CFrame = CFrame.lookAt(o + Vector3.new(0, 60, -80), o)

local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local TownLife = emu.require(client.TownLife)
local update, stepTown = TownLife.attach(views[1].folder)
update(towns:save(1))
local WorldLife = emu.require(client.WorldLife)
local stepRoads = WorldLife.attach(world)

local function timeIt(label, n, fn)
	for _ = 1, 30 do
		fn()
	end
	local t0 = os.clock()
	for _ = 1, n do
		fn()
	end
	local ms = (os.clock() - t0) * 1000 / n
	print(string.format("%-28s %7.3f ms/frame (Lune)", label, ms))
	return ms
end
local eye = o + Vector3.new(0, 60, -80)
timeIt("TownLife step (town view)", 300, function()
	stepTown(1 / 30)
end)
timeIt("WorldLife step (town view)", 300, function()
	stepRoads(1 / 30, eye, nil, true)
end)
local road = World.gate(0).Position + Vector3.new(-260, 3, 0)
cam.CFrame = CFrame.lookAt(road + Vector3.new(0, 6, -14), road)
timeIt("WorldLife step (driving)", 300, function()
	stepRoads(1 / 30, road, road, false)
end)
local CarDetail = emu.require(client.CarDetail)
local spent = {}
for _, f in { "wheels", "lod" } do
	local orig = CarDetail[f]
	spent[f] = 0
	CarDetail[f] = function(...)
		local t0 = os.clock()
		orig(...)
		spent[f] += os.clock() - t0
	end
end
timeIt("  (again, timing CarDetail)", 300, function()
	stepRoads(1 / 30, road, road, false)
end)
for f, t in spent do
	print(string.format("    CarDetail.%s %.3f ms/frame", f, t * 1000 / 330))
end
timeIt("TownLife step (street level)", 300, function()
	stepTown(1 / 30)
end)

print("")
local all = census(game.Workspace, "Workspace (3 towns + world)")
for _, c in game.Workspace:GetChildren() do
	if #c:GetChildren() > 0 then
		census(c, "  " .. c.Name)
	end
end
for id, v in views do
	census(v.folder, `  town {id}`)
end
-- What the shared world is made of.
for _, c in world:GetChildren() do
	if #c:GetDescendants() > 50 then
		census(c, "    World " .. c.Name)
	end
end
-- The hub's biggest pieces, by part count.
do
	local hub = world:FindFirstChild("Hub")
	local byName = {}
	for _, d in (if hub then hub:GetChildren() else {}) do
		local n = if d:IsA("BasePart") then 1 else 0
		for _, x in d:GetDescendants() do
			if x:IsA("BasePart") then
				n += 1
			end
		end
		byName[d.Name] = (byName[d.Name] or 0) + n
	end
	local rows = {}
	for k, n in byName do
		table.insert(rows, { k, n })
	end
	table.sort(rows, function(a, b)
		return a[2] > b[2]
	end)
	for i = 1, math.min(10, #rows) do
		print(string.format("      hub %-24s %d parts", rows[i][1], rows[i][2]))
	end
end
-- What a fresh town is made of.
for _, c in views[1].folder:GetChildren() do
	if #c:GetDescendants() > 20 then
		census(c, "    town 1 " .. c.Name)
	end
end
local list = {}
for k, n in all do
	table.insert(list, { k, n })
end
table.sort(list, function(a, b)
	return a[2] > b[2]
end)
for i = 1, math.min(14, #list) do
	print(string.format("    %-20s %d", list[i][1], list[i][2]))
end
