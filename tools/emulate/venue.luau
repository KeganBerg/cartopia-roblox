--!nocheck
-- A drag race venue (Shared.Models.RaceScenery "race:<venue>", its far horizon, client/VenueDress)
-- as the race screen's chase camera sees it, for tools/emulate/render.mjs:
--
--   VENUE=beach [DRESS=0] [PHONE=1] [DIST=quarter|half|mile] lune run tools/emulate/venue.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/venue-<venue>-<shot>.json out.png build/venue-<venue>-<shot>-cam.json
--
-- Shots: card (an empty strip, the Race menu's picture), line (cars on the line), mid (half way), end (at the finish), side (from the crowd).
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Emu = require("./roblox")
local Gui = require("./gui")
local Vector3, CFrame, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local players = game:GetService("Players")
if not players.LocalPlayer then
	local pl = Instance.new("Player")
	pl.Name = "Player1"
	pl.UserId = 1
	players.LocalPlayer = pl
	pl.Parent = players
end
local Builder = emu.require(RS.Shared.Models.Builder)
Builder.previewMeshes = true
local venue = process.env.VENUE or "beach"
local dist = process.env.DIST or "quarter"
local len = if dist == "half" then 2000 elseif dist == "mile" then 4000 else 1000
local id = if dist == "quarter" then `race:{venue}` else `race:{venue}:{dist}`
local scene = Builder.build(id)
assert(scene, "no " .. id)
scene:PivotTo(CFrame.new(0, 0, 0))
scene.Parent = game.Workspace
local far = Builder.build(`race:{venue}:far`)
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
if process.env.PHONE then
	local Detail = emu.require(Client.Detail)
	Detail.phone = function()
		return true
	end
end
local dress = Instance.new("Model")
dress.Parent = game.Workspace
if process.env.DRESS ~= "0" then
	local VenueDress = emu.require(Client.VenueDress)
	VenueDress.build(dress, CFrame.new(0, 0, 0), venue, len, far)
	-- Main Street's shops, as the race adds them (client/DragStrip), from the server's library.
	if venue == "main" then
		local library = Instance.new("Folder")
		library.Name = "ModelLibrary"
		local buildings = Instance.new("Folder")
		buildings.Name = "Buildings"
		buildings.Parent = library
		library.Parent = RS
		for _, def in emu.require(RS.Shared.Game.data).BUILDINGS do
			local name = Builder.buildingName(def.id, 1)
			local m = name and Builder.build(name)
			if m then
				m.Name = def.id
				m.Parent = buildings
			end
		end
		local remotes = RS:FindFirstChild("Cartopia") or Instance.new("Folder")
		remotes.Name = "Cartopia"
		remotes.Parent = RS
		for class, names in { RemoteFunction = { "Act", "Crate", "Duel", "Kart", "Race", "Social", "WebLink", "Meshes" }, RemoteEvent = { "Raceway", "HubEvent", "Trial", "Town", "LevelPicture" } } do
			for _, n in names do
				if not remotes:FindFirstChild(n) then
					local r = Instance.new(class)
					r.Name = n
					r.Parent = remotes
				end
			end
		end
		emu.require(Client.DragStrip).mainStreet(dress, -90, Vector3.new(0, 0, 0))
	end
	-- STEP=1: a second of the race with both cars halfway down (movers moved, fans there jumping).
	if process.env.STEP then
		VenueDress.start()
		for _ = 1, 30 do
			VenueDress.step(1 / 30, { len * 0.5, len * 0.5 })
		end
	end
end

-- The towers' window pictures, by the name render.mjs draws them from.
for _, r in { dress, far } do
	for _, d in r:GetDescendants() do
		if d:IsA("Texture") and d.Name == "Windows" then
			d:SetAttribute("Pattern", d:GetAttribute("Image"))
			d:SetAttribute("Image", nil)
		end
	end
end
local base = {}
for _, root in { scene, dress } do
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(base, Gui.partOf(d))
		end
	end
end
print(`{id}: {#base} parts`)

local function shot(name, from, look, carZ)
	local out = table.clone(base)
	local folder = Instance.new("Folder")
	folder.Parent = game.Workspace
	if far then
		far:PivotTo(CFrame.new(0, 0, from.Z))
		far.Parent = folder
	end
	for i, at in { { 7.5, carZ, "#1e88e5" }, { -7.5, carZ, "#eceff1" } } do
		local b = Instance.new("Part")
		b.Size = Vector3.new(8, 5, 16)
		b.Color = roblox.Color3.fromHex(at[3])
		b.CFrame = CFrame.new(at[1], 2.5, at[2])
		b.Parent = folder
	end
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(out, Gui.partOf(d))
		end
	end
	if far then
		far.Parent = nil
	end
	folder:Destroy()
	fs.writeFile(`build/venue-{venue}-{name}.json`, serde.encode("json", { parts = out }))
	fs.writeFile(`build/venue-{venue}-{name}-cam.json`, serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { look.X, look.Y, look.Z }, fov = 55, far = 12000 }))
end
-- The chase camera (client/DragStrip): 22 up, 42 back, looking 30 ahead.
local function chase(name, mz)
	shot(name, Vector3.new(3.75, 22, mz - 50), Vector3.new(2.25, 3, mz + 30), mz)
end
chase("line", 0)
chase("mid", len * 0.5)
chase("end", len - 30)
shot("side", Vector3.new(-40, 9, 40), Vector3.new(0, 4, 120), 30)
-- Up the strip from the start line, for the Race menu's card (tools/auratex/places.mjs).
do
	local from = Vector3.new(-2, 9, 34)
	shot("card", from, Vector3.new(1, 11, 140), -400)
end
print("venue shots written")
