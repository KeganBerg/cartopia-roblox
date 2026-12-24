--!nocheck
-- The Blueprint wrap card (client/TrackLab showWrap: Popups/RankUp, track theme), laptop and phone:
--
--   lune run tools/emulate/trackwrap.luau build/place.rbxl
--
-- writes build/trackwrap-<laptop|phone>-gui.json for render.mjs.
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
local RankUp = emu.require(client.Popups.RankUp)
local SIZES = { laptop = { 1280, 720 }, phone = { 844, 390 } }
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
	-- (client/TrackLab showWrap's card, as the server's "wrap" message opens it.)
	RankUp.show({ gui = root }, { head = "WRAP UNLOCKED!", theme = "track", big = "1,000", ribbon = "RACES ON YOUR TRACKS", skin = "blueprint" }, function() end)
	Emu.resumeWaits()
	for _, d in gui:GetDescendants() do
		if d:IsA("UIScale") and d.Parent ~= root then
			d.Scale = 1
		end
	end
	fs.writeFile(`build/trackwrap-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
	gui:Destroy()
	Emu.resumeWaits()
end
print("ok")
