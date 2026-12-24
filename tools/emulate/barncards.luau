--!nocheck
-- Barn finds' cards (client/Popups/BarnFinds): the tarp pulled (a Common, a Rare), towed home (a
-- Scarce; all six in a week), and the milestone cards (title, aura); on a laptop and a phone on
-- its side.
--   lune run tools/emulate/barncards.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/barncards.json out.png build/barncards-<case>-<laptop|phone>-gui.json
--   (SIZE=844x390 for the phone; CASES=found,home picks some)
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2, Vector3, CFrame = roblox.Instance, roblox.Vector2, roblox.UDim2, roblox.Vector3, roblox.CFrame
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
remotes.Parent = game:GetService("ReplicatedStorage")
local RS = game:GetService("ReplicatedStorage")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Ui = emu.require(client.Ui)
local Barn = emu.require(RS.Shared.BarnFinds)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
-- A character standing somewhere (the map's YOU dot and how far).
local character = Instance.new("Model")
character.Name = "Player1"
local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.Parent = character
character.Parent = game.Workspace
player.Character = character

local Prize = emu.require(client.Popups.BarnFinds)

local CASES = {
	found = function(ctx)
		return Prize.found(ctx, { slot = 2, model = "bug", rarity = "common", kind = "barn" }, function() end)
	end,
	rare = function(ctx)
		return Prize.found(ctx, { slot = 6, model = "gullwing", rarity = "rare", kind = "shed" }, function() end)
	end,
	home = function(ctx)
		return Prize.home(ctx, { slot = 3, model = "bandit", rarity = "scarce", kind = "barn", pay = Barn.PAY.scarce, full = false, total = 3, milestones = {} }, function() end)
	end,
	full = function(ctx)
		return Prize.home(ctx, { slot = 6, model = "lemans", rarity = "rare", kind = "shed", pay = Barn.PAY.shed, full = true, total = 6, milestones = { 1 } }, function() end)
	end,
	title = function(ctx)
		return Prize.milestone(ctx, 1, function() end)
	end,
	aura = function(ctx)
		return Prize.milestone(ctx, 2, function() end)
	end,
}
local SIZES = { laptop = { 1280, 720 }, phone = { 844, 390 } }
for case, fn in CASES do
	if process.env.CASES and not table.find(string.split(process.env.CASES, ","), case) then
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
		local hudRoot = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = hudRoot })
		pcall(function()
			hudRoot.AbsoluteSize = Vector2.new(W, H)
		end)
		local ctx = { gui = hudRoot, open = function() end, toast = function() end, close = function() end }
		local ok, err = pcall(fn, ctx)
		if not ok then
			print(`{case}: {err}`)
		end
		Emu.resumeWaits()
		-- (The harness doesn't step tweens: pop-ins are run to the end, the card's own fit kept.)
		for _, d in gui:GetDescendants() do
			if d:IsA("UIScale") and d.Parent ~= hudRoot and d.Parent.Name ~= "JackpotFit" then
				d.Scale = 1
			end
		end
		fs.writeFile(`build/barncards-{case}-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/barncards.json", serde.encode("json", { parts = {} }))
print("ok")
