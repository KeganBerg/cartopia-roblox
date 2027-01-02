--!nocheck
-- Themed Streets on screen (client/StreetCard on the upgrade sheet, the hint over the edit bar, the
-- Shop's ribbon) on a laptop and a phone on its side.
--   lune run tools/emulate/themedstreets.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/blank-cam.json out.png build/streets-<case>-<laptop|phone>-gui.json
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
local Themed = emu.require(RS.Shared.ThemedStreets)
local G = RS.Shared.Game
Themed.apply({ data = data, merge = emu.require(G.merge), placement = emu.require(G.placement), store = store, lualib = emu.require(G.lualib_bundle) })
-- (The buildings, on the shelf their pictures take them from.)
local Builder = emu.require(RS.Shared.Models.Builder)
Emu.fakeMeshPacks(emu)
pcall(Builder.loadMeshes, 1)
pcall(Builder.useLibrary, 1)
Builder.previewMeshes = true
local lib, shelf = Instance.new("Folder"), Instance.new("Folder")
lib.Name, shelf.Name = "ModelLibrary", "Buildings"
lib:SetAttribute("Ready", true)
shelf.Parent, lib.Parent = lib, RS
for _, t in Themed.THEMES do
	for _, id in t.shops do
		local name = Builder.buildingName(id, 1)
		local model = name and Builder.build(name)
		if model then
			model.Name, model.Parent = id, shelf
		end
	end
end
-- (The Inferno theme's swatch isn't shown, and its quests need the whole world.)
Emu.onLoad = function(module, fn)
	return if module.Name == "Inferno" then { ID = "inferno", unlocked = function() return false end } else fn()
end
emu.require(client.Remote).levelPicture = function(id)
	return id
end
local Upgrade = emu.require(client.Upgrade)
local Placement = emu.require(client.Placement)
local Shop = emu.require(client.Shop)

local function row(defs)
	local out, x = {}, 2
	for i, id in defs do
		local d = data.buildingDef(id)
		table.insert(out, { uid = `s{i}`, def = id, x = x, z = 10 - d.h, level = 2 })
		x += d.w
	end
	return out
end
local CASES = {
	one = { "pizza" },
	two = { "pizza", "donut" },
	three = { "pizza", "donut", "burger" },
	five = { "pizza", "donut", "burger", "coffee", "tacos" },
	motor = { "tires", "lube", "muffler", "brakes" },
	downtown = { "library", "police", "hospital" },
	fun = { "arcade", "bowling", "cinema" },
	away = { "pizza", away = true },
	hint = { "pizza", "donut", over = "burger" },
	hint2 = { "arcade", over = "bowling" },
	shop = { "lube", "muffler", shop = true },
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
		local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = root })
		pcall(function()
			root.AbsoluteSize = Vector2.new(W, H)
		end)
		local roads = {}
		for i = 0, 20 do
			table.insert(roads, `{i},{if c.away then 20 else 10}`)
		end
		store.useGame.setState({ level = 30, coins = 50000, parts = 500, fuel = 40, tutorial = 99, buildings = row(c), roads = roads, cars = {} })
		local ctx = { gui = root, open = function() end, toast = function() end, close = function() end }
		if c.over then
			Placement.place(c.over, root, ctx)
			Placement._overStreet(c.over, 6, 10 - data.buildingDef(c.over).h)
		elseif c.shop then
			Shop.open(ctx)
		else
			Upgrade.open(ctx, "s1")
			-- (Down to the street's card: LIST=0 keeps the top of the sheet.)
			local list = root:FindFirstChild("List", true)
			if list and process.env.LIST ~= "0" then
				for _, k in { "Preview", "Pips" } do
					local p = list:FindFirstChild(k)
					if p then
						p:Destroy()
					end
				end
			end
		end
		Emu.resumeWaits()
		fs.writeFile(`build/streets-{case}-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
		if c.over then
			Placement.cancel()
		end
		gui:Destroy()
		Emu.resumeWaits()
	end
end
print("ok")
