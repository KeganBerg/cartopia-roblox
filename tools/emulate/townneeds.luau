--!nocheck
-- Draws towns with only the 3D shapes a new server fetches first for them (shared/TownNeeds,
-- Builder.fetchFirst) and counts any piece left as a stand-in box. Prints how many of the mesh packs
-- each town waits for.
--
--   lune run tools/emulate/townneeds.luau build/place.rbxl

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3 = roblox.Instance, roblox.Vector3

local showcase = serde.decode("json", fs.readFile("tools/emulate/showcase-town.json"))
local failed = false

-- Only the packs a town asked for bring anything.
local allowed, meshList = {}, {}
roblox.implementMethod("InsertService", "LoadAsset", function(_, asset)
	local model = Instance.new("Model")
	for key, m in meshList do
		if m.asset == asset and allowed[asset] then
			local part = Instance.new("MeshPart")
			part.Name = key
			part.Size = m.size
			part:SetAttribute("Mesh", key)
			part.Parent = model
		end
	end
	return model
end)

local function try(name, change)
	local emu = Emu.load(process.args[1] or "build/place.rbxl")
	local game = emu.game
	local Shared = game:GetService("ReplicatedStorage").Shared
	local NOW = 1760000000000
	local function now()
		return NOW
	end
	emu.require(Shared.Game.__js).setClock(now)
	local store = emu.require(Shared.Game.store)
	local data = emu.require(Shared.Game.data)
	local Builder = emu.require(Shared.Models.Builder)
	local Catalog = emu.require(Shared.Models.Catalog)
	local Meshes = emu.require(Shared.Models.Meshes)
	local TownNeeds = emu.require(Shared.TownNeeds)
	local Server = game:GetService("ServerScriptService").Server
	local Towns = emu.require(Server.Towns)
	local TownView = emu.require(Server.TownView)
	local towns = Towns.new(store, now)
	towns:open(2, nil)
	if change then
		towns:_with(2, function()
			change(store, data, Catalog)
		end)
	end
	local save = towns:snapshot(2).save
	for _, b in save.buildings do
		TownView.withLevels(b.def)
	end
	local want = {}
	for _, n in TownNeeds.names(save, data.buildingLevel) do
		want[n] = true
	end
	local need, all, packs = {}, {}, 0
	for model, parts in Catalog.MODELS do
		for _, p in parts do
			local m = p[1] == "m" and Meshes.MESHES[p[13]]
			if m and m.asset ~= 0 and not m.lazy and not m.late then
				all[m.asset] = true
				if TownNeeds.has(want, model) and not need[m.asset] then
					need[m.asset] = true
					packs += 1
				end
			end
		end
	end
	allowed, meshList = need, Meshes.MESHES
	local loaded = false
	coroutine.wrap(function()
		Builder.loadMeshes(1)
		loaded = true
	end)()
	while not loaded do
		Emu.resumeWaits()
	end
	local ws = game:GetService("Workspace")
	local view = TownView.new(ws, "Town", Vector3.zero, 2, function() end)
	view:render(save)
	local boxes, meshes, seen = 0, 0, {}
	for _, d in view.folder:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Mesh") ~= nil then
			if d:IsA("MeshPart") then
				meshes += 1
			else
				boxes += 1
				local m = d:FindFirstAncestorWhichIsA("Model")
				while m and not m:GetAttribute("Uid") and m.Parent and m.Parent:IsA("Model") do
					m = m.Parent
				end
				local k = if m then tostring(m:GetAttribute("Def") or m:GetAttribute("Model") or m.Name) else "?"
				seen[k] = (seen[k] or 0) + 1
			end
		end
	end
	local total = 0
	for _ in all do
		total += 1
	end
	print(`{name}: {#save.buildings} buildings, {#save.cars} cars, {packs} of {total} packs, {meshes} meshes, {boxes} boxes`)
	for k, n in seen do
		print("   boxes in", k, n)
	end
	if boxes > 0 or meshes == 0 then
		failed = true
	end
end

try("new player")
try("showcase", function(store)
	store.useGame.setState({ level = 60, buildings = showcase.buildings })
end)
try("showcase at the top level, 60 cars", function(store, data)
	local list = {}
	for _, b in showcase.buildings do
		local c = table.clone(b)
		c.level = 10
		table.insert(list, c)
	end
	local cars = {}
	for i, d in data.CARS do
		if i <= 60 then
			table.insert(cars, { uid = `car{i}`, model = d.id, color = "#e53935", upgrades = { engine = 0, tires = 0, turbo = 0, weight = 0 } })
		end
	end
	store.useGame.setState({ level = 60, buildings = list, cars = cars })
end)
try("merged blocks, a hat and stripes", function(store)
	local list = {}
	local function block(def, level, x0, z0, w, h)
		for x = 0, w - 1 do
			for z = 0, h - 1 do
				table.insert(list, { uid = `{def}{x0 + x}_{z0 + z}`, def = def, x = x0 + x, z = z0 + z, level = level, jobEndsAt = nil })
			end
		end
	end
	block("house", 10, 2, 2, 4, 2) -- the Globe Tower
	block("house", 10, 8, 2, 2, 2) -- a Vanguard Tower
	block("house", 6, 12, 2, 2, 1)
	block("tree", 3, 2, 8, 2, 2)
	block("pizza", 4, 6, 8, 2, 1)
	store.useGame.setState({ level = 60, buildings = list, cars = {
		{ uid = "c1", model = "civic", color = "#e53935", stripe = "#ffffff", hat = { id = "crown" }, upgrades = { engine = 0, tires = 0, turbo = 0, weight = 0 } },
	} })
end)
process.exit(if failed then 1 else 0)
