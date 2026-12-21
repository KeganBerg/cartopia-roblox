--!nocheck
-- The knock card (client/Popups/Knock) on a laptop and a phone sideways:
--   lune run tools/emulate/knockcard.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/secretprize.json out.png build/knockcard-<size>-gui.json
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2, Color3 = roblox.Instance, roblox.Vector2, roblox.UDim2, roblox.Color3

local signals = {}
local function signalFor(inst, name)
	local key = tostring(inst:GetDebugId()) .. name
	local s = signals[key]
	if s then
		return s
	end
	local fns = {}
	s = { fns = fns }
	function s:Connect(fn)
		local c = { Connected = true }
		fns[c] = fn
		function c:Disconnect()
			fns[c] = nil
		end
		return c
	end
	function s:Once(fn)
		return s:Connect(fn)
	end
	function s:Wait() end
	function s:Fire(...)
		for _, fn in table.clone(fns) do
			fn(...)
		end
	end
	signals[key] = s
	return s
end
for _, pair in { { "GuiButton", "Activated" }, { "GuiButton", "MouseButton1Down" }, { "GuiButton", "MouseButton1Up" }, { "GuiObject", "MouseEnter" }, { "GuiObject", "MouseLeave" } } do
	pcall(roblox.implementProperty, pair[1], pair[2], function(inst)
		return signalFor(inst, pair[2])
	end)
end
pcall(roblox.implementMethod, "Instance", "GetDebugId", function(inst)
	local id = inst:GetAttribute("__dbg")
	if not id then
		id = tostring(math.random(1, 1e9))
		inst:SetAttribute("__dbg", id)
	end
	return id
end)

local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
-- For render.mjs:
--   lune run tools/emulate/secretprize.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/secretprize.json build/secretprize-<id>-<size>.png build/secretprize-<id>-<size>-gui.json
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
local store = emu.require(game:GetService("ReplicatedStorage").Shared.Game.store)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local Knock = emu.require(client.Popups.Knock)
for name, wh in { laptop = { 1280, 720 }, sideways = { 844, 390 } } do
	local W, H = wh[1], wh[2]
	local cam = Instance.new("Camera")
	cam.ViewportSize = Vector2.new(W, H)
	game.Workspace.CurrentCamera = cam
	local gui = Instance.new("ScreenGui")
	gui.Name = "Cartopia"
	gui.Parent = player.PlayerGui
	local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
	Ui.new("Frame", { Name = "Town", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#1b2430"), BorderSizePixel = 0, Parent = gui })
	local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
	Ui.new("UIScale", { Scale = sc, Parent = root })
	Knock.card(root, process.env.NAME or "Bergerun", function() end, function() end)
	fs.writeFile(`build/knockcard-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
	gui:Destroy()
end
fs.writeFile("build/secretprize.json", serde.encode("json", { parts = {} }))
print("ok")
