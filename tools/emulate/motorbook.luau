--!nocheck
-- The motor museum's notebook for the night (client/Popups/MotorBook), on a laptop, a phone
-- sideways and a phone upright.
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
--   lune run tools/emulate/motorbook.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/motorbook.json build/motorbook-<id>-<size>.png build/motorbook-<id>-<size>-gui.json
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
-- (The museum's meshes stand in as in motormuseumrun.)
local Builder = emu.require(game:GetService("ReplicatedStorage").Shared.Models.Builder)
local sizes = {}
for name, list in emu.require(game:GetService("ReplicatedStorage").Shared.MotorShapes) do
	for _, m in list do
		sizes[`motor:{name}:{m[1]}:{m[2]}`] = roblox.Vector3.new(m[6], m[7], m[8])
	end
end
local has, complete, make = Builder.has, Builder.complete, Builder.build
Builder.has = function(id)
	return sizes[id] ~= nil or has(id)
end
Builder.complete = function(id)
	return sizes[id] ~= nil or complete(id)
end
Builder.build = function(id, ...)
	if not sizes[id] then
		return make(id, ...)
	end
	local model, part = Instance.new("Model"), Instance.new("MeshPart")
	part.Size = sizes[id]
	part:SetAttribute("Mesh", id)
	part.Parent = model
	return model
end
local Cards = emu.require(client.Popups.MotorBook)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local SIZES = { laptop = { 1280, 720 }, sideways = { 844, 390 }, upright = { 390, 844 } }
for _, id in { "none", "some", "all", "map" } do
	for name, wh in SIZES do
		if process.env.SIZE and process.env.SIZE ~= name then
			continue
		end
		local W, H = wh[1], wh[2]
		local cam = Instance.new("Camera")
		cam.ViewportSize = Vector2.new(W, H)
		game.Workspace.CurrentCamera = cam
		local gui = Instance.new("ScreenGui")
		gui.Name = "MotorBook"
		gui.Parent = player.PlayerGui
		local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
		Ui.new("Frame", { Name = "Town", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#2a2420"), BorderSizePixel = 0, Parent = gui })
		local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = root })
		pcall(function()
			root.AbsoluteSize = Vector2.new(W, H)
		end)
		store.useGame.setState({ level = 12 })
		Ui.topbar = if name == "laptop" then nil else { left = 180, height = 58 }
		local ctx = { gui = root, open = function() end, toast = function() end }
		local facts = if id == "some" then { [1] = true, [3] = false } elseif id == "all" then { true, true, true, false } else {}
		local s = { closing = true, done = { facts[1] ~= nil, facts[2] ~= nil, facts[3] ~= nil, facts[4] ~= nil }, facts = facts, fake = false, out = false, gold = {}, tries = 0 }
		Cards.card(ctx, s, -80, 10, id == "map")
		Emu.resumeWaits()
		local nodes = Gui.dump(gui, W, H)
		fs.writeFile(`build/motorbook-{id}-{name}-gui.json`, serde.encode("json", { nodes = nodes, bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/motorbook.json", serde.encode("json", { parts = {} }))
print("ok")
