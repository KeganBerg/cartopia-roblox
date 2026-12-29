--!nocheck
-- Every character portrait (client/StoryTalk.portrait), for render.mjs: each cast member's face big, and
-- at every size a card uses it, so a face cropped by its frame or poking past its corners shows.
--   lune run tools/emulate/portraits.luau build/place.rbxl
--   node tools/emulate/render.mjs /tmp/web build/empty.json out.png build/portraits-faces-gui.json
-- (The motor museum's cars and the people need the models: RBX_ONLY=cars node tools/models/build.mjs <web>.)
-- Also build/portraits-<who>-laptop-gui.json: the talk card with that face, for the motor museum's four
-- and Maya.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2, Color3 = roblox.Instance, roblox.Vector2, roblox.UDim2, roblox.Color3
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
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink", "Homes" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart", "LevelPicture", "StoryRace" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = RS
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local SH = RS.Shared
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
local W, H = 1280, 800
local cam = Instance.new("Camera")
cam.ViewportSize = Vector2.new(W, H)
game.Workspace.CurrentCamera = cam
emu.require(SH.Models.Builder).previewMeshes = true
emu.require(client.RacewayHud).layout = function() end
local StoryTalk = emu.require(client.StoryTalk)

local function screen(): (any, any)
	local old = player.PlayerGui:FindFirstChild("Cartopia")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "Cartopia"
	gui.Parent = player.PlayerGui
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundColor3 = Color3.fromHex("#2f4a7d")
	root.Size = UDim2.fromOffset(W, H)
	root.Parent = gui
	return gui, root
end
local function write(gui: any, name: string)
	fs.writeFile(`build/portraits-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
end
if not fs.isFile("build/empty.json") then
	fs.writeFile("build/empty.json", serde.encode("json", { parts = {} }))
end

local who = {}
for _, m in { "Story", "AfterDark", "Storms", "LineZero", "MotorMuseum" } do
	local ids = {}
	for id in emu.require(SH[m]).CAST do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		table.insert(who, id)
	end
end
local Ui = emu.require(client.Ui)
local gui, root = screen()
for i, id in who do
	local x, y = 14 + ((i - 1) % 7) * 180, 14 + ((i - 1) // 7) * 255
	StoryTalk.portrait(id, root, 160, UDim2.fromOffset(x, y), 5)
	StoryTalk.portrait(id, root, 84, UDim2.fromOffset(x, y + 167), 5)
	StoryTalk.portrait(id, root, 40, UDim2.fromOffset(x + 94, y + 167), 5)
	Ui.text({ Text = id, TextSize = 14, Position = UDim2.fromOffset(x + 90, y + 222), Size = UDim2.fromOffset(84, 20), Parent = root })
end
write(gui, "faces")
for id, line in { maya = "You made it! The Kings are out tonight.", duchess = "Psst! Marge has gone home. We can move now!", pip = "Race you round the hall!", bigsix = "Who's that down there?", bumps = "We've done this a thousand times!" } do
	local g = screen()
	g.Root.BackgroundTransparency = 1
	StoryTalk._draw({ who = id, line = line }, false)
	write(g, `{id}-laptop`)
end
print(`portraits: {#who} faces`)
