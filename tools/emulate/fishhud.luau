--!nocheck
-- Fishing on the HUD (client/Fishing's panel, client/Popups/Fishing's cards) on a laptop and a
-- phone on its side: the panel ready to cast, the power bar, a bite, the reel bar; the free rod's
-- card, a catch's card (a first Rare, a Mythic with gems, junk) and Lake Angler's card.
--   lune run tools/emulate/fishhud.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/shot-fd-deck.json out.png build/fishhud-<case>-<laptop|phone>-gui.json
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2 = roblox.Instance, roblox.Vector2, roblox.UDim2
local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink", "Fish" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart", "LevelPicture" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = game:GetService("ReplicatedStorage")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Ui = emu.require(client.Ui)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local Rules = emu.require(game:GetService("ReplicatedStorage").Shared.Fishing)
local Fishing = emu.require(client.Fishing)
local Prize = emu.require(client.Popups.Fishing)

local lake = Rules.fishAt("lake")
local CASES = {
	ready = { panel = "ready" },
	power = { panel = "power" },
	bite = { panel = "bite" },
	reel = { panel = "reel" },
	rod = { card = "rod" },
	shop = { card = "shop" },
	bought = { card = "bought" },
	rare = { card = "catch", result = { fish = lake[3].id, rarity = "rare", kg = 2.48, coins = 250, xp = 20, gems = 0, first = true, total = 4, milestones = {} } },
	frost = { card = "catch", result = { fish = lake[3].id, rarity = "rare", kg = 2.48, coins = 375, xp = 20, gems = 0, first = true, total = 4, spot = "frostfall", milestones = {} } },
	mythic = { card = "catch", result = { fish = lake[6].id, rarity = "mythic", kg = 18.6, coins = 15000, xp = 250, gems = 50, best = true, total = 40, milestones = {} } },
	junk = { card = "catch", result = { fish = "boot", rarity = "junk", kg = 1.2, coins = 10, xp = 0, gems = 0, total = 41, milestones = {} } },
	angler = { card = "milestone", ms = { key = "spot:lake", title = "Lake Angler", coins = 15000, gems = 25 } },
	master = { card = "milestone", ms = { key = "master", all = true, title = "Master Angler", coins = 0, gems = 0, aura = "undertow", car = "reelrover" } },
}
local only = process.env.CASES
local SIZES = { laptop = { 1280, 720 }, phone = { 844, 390 } }
for case, c in CASES do
	if only and not string.find(only, case, 1, true) then
		continue
	end
	for name, wh in SIZES do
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
		pcall(function() root.AbsoluteSize = Vector2.new(W, H) end)
		local ctx = { gui = root, open = function() end, toast = function() end, close = function() end }
		if c.panel then
			Fishing._preview(ctx, c.panel)
		elseif c.card == "shop" then
			local rec = Rules.clean(nil)
			rec.rods.starter = true
			rec.rods.carbon = true
			rec.rod = "carbon"
			player:SetAttribute("Fish", Rules.encode(rec))
			Prize.shop(ctx)
		elseif c.card == "bought" then
			Prize.bought(ctx, "golden", function() end)
		elseif c.card == "rod" then
			Prize.rod(ctx, function() end)
		elseif c.card == "catch" then
			Prize.catch(ctx, c.result, function() end)
		elseif c.card == "milestone" then
			Prize.milestone(ctx, c.ms, function() end)
		end
		Emu.resumeWaits()
		for _, dd in gui:GetDescendants() do
			if dd:IsA("UIScale") and dd.Parent ~= root and dd.Parent.Name ~= "JackpotFit" and dd.Name ~= "ShopFit" then
				dd.Scale = 1
			end
		end
		fs.writeFile(`build/fishhud-{case}-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
print("ok")
