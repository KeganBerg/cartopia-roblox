--!nocheck
-- The ride photo's card (client/Popups/MineCards.photoCard, client/RidePhoto), on a laptop, a phone
-- sideways and a phone upright. The car is a stand-in of blocks (its meshes only exist on Roblox) and
-- the rider a blocky body.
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
--   lune run tools/emulate/prisoncards.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/ridephoto.json build/ridephoto-<id>-<size>.png build/ridephoto-<id>-<size>-gui.json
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
local Cards = emu.require(client.Popups.MineCards)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local SIZES = { laptop = { 1280, 720 }, sideways = { 844, 390 }, upright = { 390, 844 } }
-- (Stand-ins.)
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local function part(m, n, cf, size, hex)
	local p = Instance.new("Part")
	p.Name, p.CFrame, p.Size, p.Color = n, cf, size, Color3.fromHex(hex)
	p.Parent = m
	return p
end
-- (REAL=1: the car's own meshes, when build/meshes.json holds them.)
if process.env.REAL then
	emu.require(game:GetService("ReplicatedStorage").Shared.Models.Builder).previewMeshes = true
else
	emu.require(client.DesertHQ).build = function(at)
	local m = Instance.new("Model")
	part(m, "Body", at * CFrame.new(0, 1.9, 0), Vector3.new(2.8, 2, 11), "#cf6a2c")
	part(m, "Cowl", at * CFrame.new(0, 3, 0.2), Vector3.new(2.6, 0.8, 3), "#d9ae55")
	for _, x in { -1, 1 } do
		for _, z in { -4, 4 } do
			part(m, "Wheel", at * CFrame.new(x * 2.4, 1.5, z), Vector3.new(0.8, 3, 3), "#1d1d1f")
			part(m, "Fender", at * CFrame.new(x * 2.4, 3.1, z), Vector3.new(1.2, 0.4, 3.6), "#cf6a2c")
		end
	end
	return m
end
end
do
	local c = Instance.new("Model")
	c.Name = "Kegan"
	local root = part(c, "HumanoidRootPart", CFrame.identity, Vector3.new(2, 2, 1), "#ffffff")
	root.Transparency = 1
	local function limb(n, joint, size, hex, c0, c1, from)
		local p = part(c, n, CFrame.identity, size, hex)
		local j = Instance.new("Motor6D")
		j.Name, j.Part0, j.Part1, j.C0, j.C1 = joint, from, p, c0, c1
		j.Parent = from
		return p
	end
	local lower = limb("LowerTorso", "Root", Vector3.new(2, 0.4, 1), "#2f5fa8", CFrame.new(0, -0.8, 0), CFrame.identity, root)
	local upper = limb("UpperTorso", "Waist", Vector3.new(2, 1.6, 1), "#39a0ed", CFrame.new(0, 0.2, 0), CFrame.new(0, -0.8, 0), lower)
	limb("Head", "Neck", Vector3.new(1.2, 1.2, 1.2), "#f3c9a0", CFrame.new(0, 0.8, 0), CFrame.new(0, -0.6, 0), upper)
	for _, q in { { "Right", 1 }, { "Left", -1 } } do
		local arm = limb(q[1] .. "UpperArm", q[1] .. "Shoulder", Vector3.new(0.9, 1.1, 0.9), "#39a0ed", CFrame.new(q[2], 0.55, 0), CFrame.new(-q[2] * 0.45, 0.4, 0), upper)
		limb(q[1] .. "LowerArm", q[1] .. "Elbow", Vector3.new(0.9, 1.2, 0.9), "#f3c9a0", CFrame.new(0, -0.45, 0), CFrame.new(0, 0.5, 0), arm)
		local leg = limb(q[1] .. "UpperLeg", q[1] .. "Hip", Vector3.new(0.95, 1.2, 0.95), "#2f5fa8", CFrame.new(q[2] * 0.5, -0.2, 0), CFrame.new(0, 0.5, 0), lower)
		limb(q[1] .. "LowerLeg", q[1] .. "Knee", Vector3.new(0.95, 1.2, 0.95), "#2f5fa8", CFrame.new(0, -0.5, 0), CFrame.new(0, 0.5, 0), leg)
	end
	c.Parent = game.Workspace
	player.Character = c
	player.DisplayName = "Player One"
end
-- (And Gem Rush's: the board's card, a result, what it won, the writing on the board. CARD=<one>.)
local Rush = emu.require(game:GetService("ReplicatedStorage").Shared.GemRush)
local RushClient = emu.require(client.GemRush)
local WEEK = 2973 + (tonumber(process.env.WEEK) or 0)
local DRAW = {
	photo = function(ctx)
		Cards.photoCard(ctx)
	end,
	rush = function(ctx)
		Cards.rushCard(ctx, WEEK, { medal = 1, best = 0, gold = false }, 0, function() end)
	end,
	result = function(ctx)
		local l = Rush.layout(WEEK)
		emu.require(client.Popups.IslandRace)._result(ctx, Cards.rushResult({ score = l.goals[2] + 340, medal = 2, best = l.goals[2] + 340, beat = true }, WEEK), function() end, function() end)
	end,
	prize = function(ctx)
		Cards.rushPrize(ctx, { medal = 3, coins = 35000, gems = 100, first = true }, function() end)
	end,
	board = function(ctx)
		RushClient.board(ctx.gui, WEEK, 5.5 * 86400, { medal = 1, best = 2140, gold = false }, 2140, { { name = "PlayerNumberOneHere", score = 6920 }, { name = "Player Two", score = 5310 }, { name = "Player Three", score = 2140 }, { name = "Player Four", score = 1980 }, { name = "Player Five", score = 720 } })
	end,
}
for id in DRAW do
	if process.env.CARD and process.env.CARD ~= id then
		continue
	end
	for name, wh in if id == "board" then { board = { 630, 345 } } else SIZES do
		if process.env.SIZE and process.env.SIZE ~= name and id ~= "board" then
			continue
		end
		local W, H = wh[1], wh[2]
		local cam = Instance.new("Camera")
		cam.ViewportSize = Vector2.new(W, H)
		game.Workspace.CurrentCamera = cam
		local gui = Instance.new("ScreenGui")
		gui.Name = "RidePhoto"
		gui.Parent = player.PlayerGui
		local sc = if id == "board" then 1 else math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
		Ui.new("Frame", { Name = "Town", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#2a2420"), BorderSizePixel = 0, Parent = gui })
		local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = root })
		pcall(function()
			root.AbsoluteSize = Vector2.new(W, H)
		end)
		store.useGame.setState({ level = 12 })
		local ctx = { gui = root, open = function() end, toast = function() end }
		DRAW[id](ctx)
		-- (A result closes itself after a while: that wait's among them.)
		if id ~= "result" then
			Emu.resumeWaits()
		end
		local nodes = Gui.dump(gui, W, H)
		fs.writeFile(`build/ridephoto-{id}-{name}-gui.json`, serde.encode("json", { nodes = nodes, bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/ridephoto.json", serde.encode("json", { parts = {} }))
print("ok")
