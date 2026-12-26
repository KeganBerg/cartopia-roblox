--!nocheck
-- The Build Wall and Build of the Week with builds on them (server/BuildVotes), for render.mjs:
--
--   lune run tools/emulate/buildwall.luau build/place.rbxl
--
-- needs a Catalog with the cw_ workshop cars (after a publish, or a scratch one). EMPTY=1: no
-- votes yet (the empty cards). Writes
-- build/buildwall.json, build/buildwall-<laptop|phone>-gui.json (the cards) and the cameras
-- build/buildwall-<name>-cam.json.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Vector3 = roblox.Vector3
local Instance = roblox.Instance

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
local S = emu.require(RS.Shared.Sparkplug)
local BV = emu.require(RS.Shared.BuildVotes)
local CustomCars = emu.require(RS.Shared.CustomCars)
local Builder = emu.require(RS.Shared.Models.Builder)
Builder.previewMeshes = true
TownView.sharedGround = true
World.build(game.Workspace, TownView.MEADOW, function(p)
	TownView.groundTexture(p, "meadow", Vector3.new(80, 0, 80))
end, TownView.GRASS)

local builds = {
	{ body = "wedge", roof = "f", front = "hidden", back = "wing", color = "#d7263d", name = "Red Comet", serial = 9901, n = 7 },
	{ body = "super", roof = "l", front = "quad", back = "ducktail", color = "#ffd23f", name = "Yellow Jacket", serial = 9902, n = 4 },
	{ body = "muscle", roof = "n", front = "round", back = "clean", color = "#1b98e0", name = "Blue Thunder 18", serial = 9903, n = 2 },
	{ body = "rally", roof = "f", front = "quad", back = "lightbar", color = "#2ec4b6", name = "Gravel Ghost", serial = 9904, n = 6 },
}
CustomCars.install(emu.require(RS.Shared.Game.data), emu.require(RS.Shared.Models.Catalog))
roblox.implementMethod("RunService", "IsServer", function()
	return true
end)
local EMPTY = process.env.EMPTY ~= nil
local BuildVotes = emu.require(SSS.Server.BuildVotes)
local rec = nil
for i, b in builds do
	b.engine, b.tyres, b.panels = "v8", "race", "alloy"
	local model = CustomCars.register(b)
	assert(model, "not registered: " .. b.name)
	if not EMPTY then
		if i < 4 then
			BuildVotes.add(model, b.n, 1, "kbergy")
		else
			rec = BV.add(nil, model, b.n, 1, "kbergy", CustomCars.build(model))
		end
	end
end
-- The DataStore, as last week's record.
local store = { GetAsync = function()
	return rec
end, UpdateAsync = function() end }
roblox.implementMethod("DataStoreService", "GetDataStore", function()
	return store
end)
pcall(BuildVotes.start) -- (the emulator has no BindToClose; the drawing loop has started by then)
require("@lune/task").wait(0.2)

local X0, X1, Z0, Z1 = S.CX - 420, S.CX + 420, S.CZ - 420, S.CZ + 380
local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		local p = d.CFrame.Position
		if p.X > X0 and p.X < X1 and p.Z > Z0 and p.Z < Z1 then
			table.insert(parts, Gui.partOf(d))
		end
	end
end
fs.writeFile("build/buildwall.json", serde.encode("json", { parts = parts }))
local show = game.Workspace:FindFirstChild("BuildShow")
local cars = 0
for _, a in show:GetChildren() do
	local card = a:FindFirstChild("BuildCard")
	if a:FindFirstChildOfClass("Model") then
		cars += 1
	end
	print(`{a.Name}: "{card:FindFirstChild("Name").Text}" / "{card.By.Text}" / "{card.Votes.Text}"`)
end
print(`buildwall: {#parts} parts, {cars} cars`)

local function w(x, y, z)
	local wx, wz = S.toWorld(x, z)
	return Vector3.new(wx, S.TOP + y, wz)
end
local cams = {
	road = { w(10, 9, -150), w(63, 5, -58) },
	wall = { w(60, 9, -104), w(63, 5, -52) },
	wallnear = { w(70, 7, -84), w(81, 5, -58) },
	podium = { w(-70, 7, -96), w(-78, 6, -56) },
}
-- The cards as a player's screen lays them out, from each camera.
local holder = Instance.new("Folder")
holder.Parent = game.Workspace
local screen = Instance.new("ScreenGui")
screen.Parent = holder
for _, a in show:GetChildren() do
	local card = a:FindFirstChild("BuildCard")
	card.Adornee = a
	card.Parent = holder
end
for name, c in cams do
	fs.writeFile(`build/buildwall-{name}-cam.json`, serde.encode("json", { from = { c[1].X, c[1].Y, c[1].Z }, at = { c[2].X, c[2].Y, c[2].Z }, fov = 60, far = 12000 }))
	game.Workspace.CurrentCamera.CFrame = roblox.CFrame.lookAt(c[1], c[2])
	game.Workspace.CurrentCamera.FieldOfView = 60
	for _, size in { { "laptop", 1280, 720 }, { "phone", 844, 390 } } do
		fs.writeFile(`build/buildwall-{name}-{size[1]}-gui.json`, serde.encode("json", { nodes = Gui.dump(screen, size[2], size[3]), bubbles = {} }))
	end
end
