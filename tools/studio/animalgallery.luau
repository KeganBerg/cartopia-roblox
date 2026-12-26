--!nocheck
-- Stands every dog (each breed and coat, some on leashes) and every sculpted animal up in a row in
-- Studio, drawn by the game's own code from the meshes Roblox really holds. For a place built from
-- this repository and never saved: paste it into the command bar (or a Studio MCP's run-code) in
-- edit mode. It prints what's missing, and leaves the shots' cameras in _G.shot(name).
local RS = game:GetService("ReplicatedStorage")
local Models = RS.Shared.Models
local Catalog, Meshes = require(Models.Catalog), require(Models.Meshes)

-- The meshes, as the server shares them.
local wanted, packs = {}, {}
for name, parts in Catalog.MODELS do
	if name:sub(1, 5) == "dogs:" or name:sub(1, 8) == "animals:" then
		for _, p in parts do
			if p[1] == "m" then
				wanted[p[13]] = name
				packs[Meshes.MESHES[p[13]].asset] = true
			end
		end
	end
end
local library = RS:FindFirstChild("MeshLibrary") or Instance.new("Folder")
library.Name = "MeshLibrary"
for id in packs do
	local ok, got = pcall(function()
		return { game:GetService("InsertService"):LoadAsset(id) }
	end)
	if not ok then
		ok, got = pcall(function()
			return game:GetObjects(`rbxassetid://{id}`)
		end)
	end
	if not ok then
		print("PACK FAILED", id, got)
		continue
	end
	for _, root in got do
		for _, d in root:GetDescendants() do
			if d:IsA("MeshPart") and wanted[d.Name] and not library:FindFirstChild(d.Name) then
				d:Clone().Parent = library
			end
		end
	end
end
-- Drawn at full detail, as the server has them (Builder.sharpenWheels): Roblox's own coarser copies
-- pull the coats' colours apart and make the joins ragged, which players never see.
local keys, at, busy, sharp = library:GetChildren(), 0, 12, 0
for _ = 1, busy do
	task.spawn(function()
		while at < #keys do
			at += 1
			local d = keys[at]
			local ok, made = pcall(function()
				return (game:GetService("AssetService") :: any):CreateMeshPartAsync((Content :: any).fromUri(d.MeshId), {
					RenderFidelity = Enum.RenderFidelity.Precise,
					CollisionFidelity = Enum.CollisionFidelity.Box,
				})
			end)
			if ok and made then
				made.Name, made.Anchored = d.Name, true
				made.Parent = library
				d:Destroy()
				sharp += 1
			end
		end
		busy -= 1
	end)
end
local began = os.clock()
while busy > 0 and os.clock() - began < 90 do
	task.wait(0.2)
end
print(`GALLERY {sharp} of {#keys} at full detail`)
library.Parent = RS
local missing, bad, count = {}, {}, 0
for key, name in wanted do
	count += 1
	local d = library:FindFirstChild(key)
	if not d then
		table.insert(missing, name)
	else
		local want, got = Meshes.MESHES[key].size, d.MeshSize
		for _, a in { "X", "Y", "Z" } do
			if want[a] > 0.2 and math.abs(got[a] / want[a] / (got.Magnitude / want.Magnitude) - 1) > 0.05 then
				bad[name] = `{got} for {want}`
			end
		end
	end
end
table.sort(missing)
print(`GALLERY {count} meshes, {#missing} missing: {table.concat(missing, " ")}`)
for name, why in bad do
	print("GALLERY wrong shape", name, why)
end

local C = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Dogs, AnimalMeshes, Animals = require(C.Dogs), require(C.AnimalMeshes), require(RS.Shared.Animals)
local Y = 2000
local old = workspace:FindFirstChild("AnimalGallery")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "AnimalGallery"
folder.Parent = workspace
local floor = Instance.new("Part")
floor.Anchored = true
floor.Size = Vector3.new(300, 1, 1000)
floor.Position = Vector3.new(0, Y - 0.5, 0)
floor.Color = Color3.fromRGB(120, 160, 90)
floor.Material = Enum.Material.SmoothPlastic
floor.Parent = folder

local function place(list, cfs)
	for i, p in list do
		p.CFrame = cfs[i]
	end
end
local shots = {}
local function row(name, middle: Vector3, wide: number, high: number)
	shots[name] = CFrame.lookAt(middle + Vector3.new(0, high, wide * 0.95), middle)
end

-- The dogs: a row a breed, each coat standing, then one walking on a leash, sitting and sniffing.
for r, breed in { "retriever", "husky", "corgi", "beagle", "dachshund", "poodle", "dalmatian" } do
	local z = -r * 14
	local coats = #Dogs.COATS[breed]
	for i = 1, coats + 3 do
		local extra = i - coats
		local dog = Dogs.new(folder, breed, if extra > 0 then 1 else i, "#1565c0", 1, i)
		local at = CFrame.new((i - (coats + 4) / 2) * 3, Y, z) * CFrame.Angles(0, 1, 0)
		local speed = if extra == 1 then 4.5 else 0
		local doing = if extra == 2 then "sit" elseif extra == 3 then "sniff" else nil
		for step = 0, 90 do
			local list, cfs = {}, {}
			local here = at * CFrame.new(0, 0, -speed * (90 - step) / 30)
			local hand = if extra == 1 then (here * CFrame.new(1.2, 2.6, 0.2)).Position else nil
			Dogs.pose(dog, here, step / 30, nil, hand, list, cfs, doing)
			place(list, cfs)
		end
	end
	row(`dogs-{breed}`, Vector3.new(0, Y + 1, z), 12, 2.5)
end

-- The animals: each kind standing, and again on the move, from its front quarter.
local groups = {
	{ "farm", 9, "cow", "horse", "pig", "sheep" },
	{ "deer", 9, "stag", "doe", "carousel" },
	{ "yard", 4, "hen", "rooster", "cat", "catnap", "rat", "crab" },
	{ "ducks", 4, "drake", "duckhen", "duckling", "crow", "gull", "fish" },
	{ "birds", 5, "owl", "kingfisher", "heron", "eagle", "parrot", "toucan" },
	{ "sea", 9, "gullfly", "pelican", "turtle", "dolphin", "whale" },
}
local drawn = {}
for r, g in groups do
	local z = 20 + r * 60
	local gap = g[2]
	for i = 3, #g do
		local kind = g[i]
		drawn[kind] = true
		for back = 0, 1 do
			local set = AnimalMeshes.set(folder, kind, 1)
			local state = if back == 1
				then { walk = 1, stride = 0.3, wing = 0.5, tip = -0.3, paddle = 1 }
				else {}
			local list, cfs = {}, {}
			local lift = if kind == "carousel" then 3 else 0
			AnimalMeshes.draw(
				set,
				CFrame.new((i - 2 - (#g - 1) / 2) * gap, Y + lift, z - back * gap) * CFrame.Angles(0, 2.4, 0),
				AnimalMeshes.bones(kind, 1, state),
				list,
				cfs
			)
			place(list, cfs)
		end
	end
	row(g[1], Vector3.new(0, Y + gap * 0.2, z - gap / 2), (#g - 2) * gap, gap * 0.7)
end
for kind in Animals.SHAPES do
	if not drawn[kind] then
		print("GALLERY not shown", kind)
	end
end
local names = {}
for name in shots do
	table.insert(names, name)
end
table.sort(names)
_G.shot = function(name: string)
	workspace.CurrentCamera.FieldOfView = 50
	workspace.CurrentCamera.CFrame = shots[name]
	workspace.CurrentCamera.Focus = shots[name] * CFrame.new(0, 0, -10)
end
_G.shots = shots
print("GALLERY shots", table.concat(names, " "))
