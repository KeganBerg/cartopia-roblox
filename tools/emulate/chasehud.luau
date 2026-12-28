--!nocheck
-- A police chase on the HUD (client/Popups/Chase): the WANTED bar at three stars, losing them,
-- being busted at four, hiding at five; the ESCAPED cards (three stars with a new title, five with
-- gems) and the BUSTED card (also caught by a player on duty); a player on duty as police
-- (client/Popups/CopHud): the ON DUTY bar, busting a driver, the ON DUTY card and the BUSTED card
-- with and without TOP COP; on a laptop and a phone on its side.
--   lune run tools/emulate/chasehud.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/chasehud.json out.png build/chasehud-<case>-<laptop|phone>-gui.json
--   (SIZE=844x390 for the phone)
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
remotes.Parent = game:GetService("ReplicatedStorage")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Ui = emu.require(client.Ui)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local ChaseHud = emu.require(client.Popups.Chase)
local CopHud = emu.require(client.Popups.CopHud)
-- Two wanted drivers in the server, for the ON DUTY bar's count.
for i = 1, 2 do
	local other = Instance.new("Player")
	other.Name = `Robber{i}`
	other:SetAttribute("Wanted", i + 1)
	other.Parent = game:GetService("Players")
end
local STATES = {
	wanted = { stars = 3, bounty = 1800, losing = 0, hiding = 0, bust = 0 },
	losing = { stars = 3, bounty = 1800, losing = 0.62, hiding = 0, bust = 0 },
	bust = { stars = 4, bounty = 3200, losing = 0, hiding = 0, bust = 0.7 },
	run = { stars = 2, bounty = 1000, losing = 0, hiding = 0, bust = 0.4, foot = true },
	hiding = { stars = 5, bounty = 6000, losing = 0, hiding = 0.45, bust = 0 },
	escaped = "card",
	escaped5 = "card",
	busted = "card",
	caught = "card",
	duty = "cop",
	busting = "cop",
	dutycard = "card",
	bustcard = "card",
	topcop = "card",
}
local SIZES = { laptop = { 1280, 720 }, phone = { 844, 390 } }
for case, st in STATES do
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
		if st == "card" then
			if case == "escaped" then
				ChaseHud._escaped(ctx, { stars = 3, coins = 1800, xp = 90, gems = 0, title = "Getaway Driver" }, function() end)
			elseif case == "escaped5" then
				ChaseHud._escaped(ctx, { stars = 5, coins = 6000, xp = 220, gems = 15, title = "Most Wanted" }, function() end)
			elseif case == "caught" then
				ChaseHud._busted(ctx, { stars = 4, bounty = 3200, by = "SpeedyMcSpeedface" }, function() end)
			elseif case == "dutycard" then
				CopHud._duty(ctx, function() end)
			elseif case == "bustcard" then
				CopHud._bust(ctx, { stars = 3, coins = 900, xp = 45, gems = 0, name = "Rosa", paid = true }, function() end)
			elseif case == "topcop" then
				CopHud._bust(ctx, { stars = 5, coins = 3000, xp = 110, gems = 0, name = "Rosa", paid = true, title = "Top Cop" }, function() end)
			else
				ChaseHud._busted(ctx, { stars = 4, bounty = 3200 }, function() end)
			end
		elseif st == "cop" then
			player:SetAttribute("OnDuty", true)
			player:SetAttribute("Busting", if case == "busting" then 0.6 else nil)
			player:SetAttribute("BustingName", if case == "busting" then "SpeedyMcSpeedface" else nil)
			local update = CopHud.make(root, ctx)
			update()
		else
			local update = ChaseHud.make(root, ctx)
			update(st)
		end
		Emu.resumeWaits()
		-- (The harness doesn't step tweens: pop-ins are run to the end, the card's own fit kept.)
		for _, d in gui:GetDescendants() do
			if d:IsA("UIScale") and d.Parent ~= root and d.Parent.Name ~= "JackpotFit" then
				d.Scale = 1
			end
		end
		fs.writeFile(`build/chasehud-{case}-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/chasehud.json", serde.encode("json", { parts = {} }))
print("ok")
