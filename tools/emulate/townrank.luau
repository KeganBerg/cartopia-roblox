--!nocheck
-- Town Ranks on screen (client/Panels/TownRank, client/Popups/TownRank) on a laptop and a phone on
-- its side: the page at the start, half way, with a rank ready, at the top; the rank up moment for
-- one rank, for several at once and for Metropolis.
--   lune run tools/emulate/townrank.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/blank-cam.json out.png build/townrank-<case>-<laptop|phone>-gui.json
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2, Color3 = roblox.Instance, roblox.Vector2, roblox.UDim2, roblox.Color3
local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart", "LevelPicture" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
local RS = game:GetService("ReplicatedStorage")
remotes.Parent = RS
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
-- (The pictures as uploaded, for the previews.)
emu.require(RS.Shared.IconImages).sheet = 1
emu.require(RS.Shared.IconImages).ranks = 1
local Ui = emu.require(client.Ui)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local store = emu.require(RS.Shared.Game.store)
local data = emu.require(RS.Shared.Game.data)
local TownRanks = emu.require(RS.Shared.TownRanks)
TownRanks.apply(data, store)
-- (CAR: another car in the parade car's place, where its model isn't built yet.)
if process.env.CAR then
	TownRanks.LIST[5].car = process.env.CAR
end
-- (The car itself, on the shelf its picture takes it from.)
local Builder = emu.require(RS.Shared.Models.Builder)
Emu.fakeMeshPacks(emu)
pcall(Builder.loadMeshes, 1)
pcall(Builder.useLibrary, 1)
Builder.previewMeshes = true
local lib, shelf = Instance.new("Folder"), Instance.new("Folder")
lib.Name, shelf.Name = "ModelLibrary", "Cars"
lib:SetAttribute("Ready", true)
shelf.Parent, lib.Parent = lib, RS
local model = Builder.build(TownRanks.LIST[5].car, Color3.fromHex("#888888"))
if model then
	model.Name, model.Parent = TownRanks.LIST[5].car, shelf
end
local Panel = emu.require(client.Panels.TownRank)
local Moment = emu.require(client.Popups.TownRank)

local function built(kinds, homes, upgraded, at)
	local list = {}
	for _, d in data.BUILDINGS do
		if #list < kinds and TownRanks.isShop(d) and not d.event then
			table.insert(list, { uid = `s{#list}`, def = d.id, x = 0, z = 0, level = if #list < upgraded then at else 1 })
		end
	end
	for i = 1, homes do
		table.insert(list, { uid = `h{i}`, def = "house", x = 0, z = 0, level = 1 })
	end
	return list
end

local CASES = {
	start = { rank = 0, level = 2, built = built(3, 1, 0, 1) },
	half = { rank = 3, level = 10, built = built(11, 8, 3, 5) },
	ready = { rank = 3, level = 12, built = built(14, 8, 5, 5) },
	late = { rank = 6, level = 24, built = built(23, 14, 2, 10) },
	top = { rank = 7, level = 60, built = built(30, 20, 9, 10) },
	up4 = { up = { 3, 4 } },
	up3 = { up = { 0, 3 } },
	up6 = { up = { 5, 6 } },
	up5 = { up = { 4, 5 } },
	all = { up = { 0, 7 } },
	car = { up = { 6, 6 } },
	city = { rank = 4, level = 13, built = built(15, 9, 3, 6) },
	up7 = { up = { 6, 7 } },
}
local only = process.env.CASES
for case, c in CASES do
	if only and not string.find(`,{only},`, `,{case},`, 1, true) then
		continue
	end
	for name, wh in { laptop = { 1280, 720 }, phone = { 844, 390 } } do
		local W, H = wh[1], wh[2]
		if not game.Workspace.CurrentCamera then
			game.Workspace.CurrentCamera = Instance.new("Camera")
		end
		game.Workspace.CurrentCamera.ViewportSize = Vector2.new(W, H)
		local gui = Instance.new("ScreenGui")
		gui.Name = "Cartopia"
		gui.Parent = player.PlayerGui
		local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
		if c.up then
			Moment.draw(gui, sc, Vector2.new(W, H), c.up[1], c.up[2], function() end)
		else
			local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
			Ui.new("UIScale", { Scale = sc, Parent = root })
			pcall(function()
				root.AbsoluteSize = Vector2.new(W, H)
			end)
			store.useGame.setState({ level = c.level, buildings = c.built, stats = { townRank = c.rank } })
			Panel.open({ gui = root, open = function() end, toast = function() end, close = function() end }, nil)
		end
		Emu.resumeWaits()
		fs.writeFile(`build/townrank-{case}-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
print("ok")
