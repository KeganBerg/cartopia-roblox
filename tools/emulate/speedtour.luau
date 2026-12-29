--!nocheck
-- The phone speed check's screens (server/Admin/SpeedTour): the cover between two stops and the end,
-- on a laptop, a phone sideways and a phone upright:
--   lune run tools/emulate/speedtour.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/speedtour.json out.png build/speedtour-<stop|done>-<size>-gui.json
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
player.Parent = game:GetService("Players")
game:GetService("Players").LocalPlayer = player

local Tour = emu.require(game:GetService("ServerScriptService").Server.Admin.SpeedTour)
local Check = emu.require(game:GetService("ServerScriptService").Server.Admin.SpeedCheck)
for name, wh in { laptop = { 1280, 800 }, sideways = { 844, 390 }, upright = { 390, 844 } } do
	local W, H = wh[1], wh[2]
	local cam = Instance.new("Camera")
	cam.ViewportSize = Vector2.new(W, H)
	game.Workspace.CurrentCamera = cam
	for _, case in { "stop", "done" } do
		local cover = Tour.cover({ Ui = Ui }, player.PlayerGui)
		local gui = player.PlayerGui.SpeedTour
		if case == "stop" then
			cover.show(Check.STOPS[4], 4)
		else
			cover.done({ { "Everywhere, on average", "52 FPS" }, { "Smoothest: Highway to Velora", "60 FPS" }, { "Slowest: Downtown Highvale", "31 FPS" } }, true)
		end
		gui.Sheet.Position = UDim2.fromScale(0, 0)
		fs.writeFile(`build/speedtour-{case}-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
		gui:Destroy()
	end
end
fs.writeFile("build/speedtour.json", serde.encode("json", { parts = {} }))
print("ok")
