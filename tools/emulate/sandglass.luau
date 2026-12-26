--!nocheck
-- Sandglass City's cards for the previews and the text checks (client/Popups/Sandglass):
--   lune run tools/emulate/sandglass.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/sandglass.json out.png build/sandglass-<id>-<size>-gui.json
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
--   lune run tools/emulate/sandglass.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/sandglass.json build/sandglass-<id>-<size>.png build/sandglass-<id>-<size>-gui.json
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
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Ui = emu.require(client.Ui)
local store = emu.require(game:GetService("ReplicatedStorage").Shared.Game.store)
local Cards = emu.require(client.Popups.Sandglass)
local Sand = emu.require(game:GetService("ReplicatedStorage").Shared.Sandglass)
local CityC = emu.require(client.SandglassCity)
local SandC = emu.require(client.Sandglass)
local function state(flags)
	return Sand.decode(`f={flags}`)
end
local CASES = {
	mapnew = function(ctx)
		Cards.mapCard(ctx, state(""), nil)
	end,
	mapmid = function(ctx)
		Cards.mapCard(ctx, state("safe,mesa,slot"), nil)
	end,
	mapstorm = function(ctx)
		Cards.mapCard(ctx, state("safe,mine,mesa,salt,slot,shards,dial"), "Next storm: 4 min.")
	end,
	safe = function(ctx)
		Cards.safeCard(ctx, nil)
	end,
	song = function(ctx)
		Cards.songCard(ctx)
	end,
	-- The escape's countdown, and the counter in the desert.
	timer = function()
		CityC._hideCard()
		CityC._card(72, 330, 215)
	end,
	timerlow = function()
		CityC._hideCard()
		CityC._card(9, 860, 830)
	end,
	pill = function()
		CityC._hideCard()
		SandC._pill(false)
		SandC._pill(true)
	end,
}
local SIZES = { laptop = { 1280, 720 }, sideways = { 844, 390 }, upright = { 390, 844 } }
for id, show in CASES do
	for name, wh in SIZES do
		if process.env.SIZE and process.env.SIZE ~= name then
			continue
		end
		local W, H = wh[1], wh[2]
		local cam = Instance.new("Camera")
		cam.ViewportSize = Vector2.new(W, H)
		game.Workspace.CurrentCamera = cam
		local gui = Instance.new("ScreenGui")
		gui.Name = "Cartopia"
		gui.Parent = player.PlayerGui
		local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
		Ui.new("Frame", { Name = "Town", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#2a2420"), BorderSizePixel = 0, Parent = gui })
		local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = root })
		pcall(function()
			root.AbsoluteSize = Vector2.new(W, H)
			root.AbsolutePosition = Vector2.new(0, 0)
		end)
		store.useGame.setState({ level = 12 })
		local ctx = { gui = root, open = function() end, toast = function() end }
		show(ctx)
		Emu.resumeWaits()
		local nodes = Gui.dump(gui, W, H)
		fs.writeFile(`build/sandglass-{id}-{name}-gui.json`, serde.encode("json", { nodes = nodes, bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/sandglass.json", serde.encode("json", { parts = {} }))
print("ok")
