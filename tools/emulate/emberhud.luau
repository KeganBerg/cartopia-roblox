--!nocheck
-- The MOUNT EMBER card (client/Popups/EruptionCall): SHOW=warn (the minute before) or on.
--   SHOW=warn lune run tools/emulate/emberhud.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/empty.json out.png build/emberhud-gui.json
--   (SIZE=844x390 for a phone on its side)
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2 = roblox.Instance, roblox.Vector2, roblox.UDim2

pcall(roblox.implementProperty, "Frame", "AbsoluteSize", function(inst)
	return inst:GetAttribute("EmuAbs") or Vector2.zero
end)
local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink", "Homes", "Storm" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart", "LevelPicture", "StoryRace", "AfterDark", "StormNews" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = RS
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local SH = RS.Shared
local store = emu.require(SH.Game.store)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
store.useGame.setState({ coins = 48250, bucks = 145, level = 12, cars = { { uid = "c1", model = "kaze", color = "#1e88e5" } } })

local W, H = 1366, 768
if process.env.SIZE then
	local w, h = string.match(process.env.SIZE, "^(%d+)x(%d+)$")
	W, H = tonumber(w), tonumber(h)
end
local cam = Instance.new("Camera")
cam.ViewportSize = Vector2.new(W, H)
game.Workspace.CurrentCamera = cam

local gui = Instance.new("ScreenGui")
gui.Name = "Cartopia"
gui.Parent = player.PlayerGui
local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1.3) -- (client/Hud.fit)
local root = Instance.new("Frame")
root.Name = "Root"
root.BackgroundTransparency = 1
root.Size = UDim2.fromOffset(W / sc, H / sc)
root.Parent = gui
local scale = Instance.new("UIScale")
scale.Scale = sc
scale.Parent = root
root:SetAttribute("EmuAbs", Vector2.new(W, H))
local toasts = Instance.new("Frame")
toasts.Name = "Toasts"
toasts.BackgroundTransparency = 1
toasts.Parent = root
fs.writeFile("build/empty.json", serde.encode("json", { parts = {} }))

emu.require(client.RacewayHud).layout = function() end
local Eruption = emu.require(SH.Eruption)
emu.require(SH.AuraTextures).place_ember = { id = 1 }
local at = Eruption.next(1798304448)
local T = if process.env.SHOW == "on" then at + 40 else at - 42
assert(Eruption.calls(T) and not Eruption.calls(at - 70) and not Eruption.calls(at + 230))
emu.require(client.Popups.EruptionCall).card(root, function()
	return T
end)
for _, d in gui:GetDescendants() do
	if d:IsA("UIScale") and d.Parent ~= root then
		d.Scale = 1
	end
end
fs.writeFile("build/emberhud-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
print("ok")
