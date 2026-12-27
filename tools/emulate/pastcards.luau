--!nocheck
-- The 1955 mystery's cards for the previews and the text checks (client/Popups/PastCase):
--   lune run tools/emulate/pastcards.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/pastcards.json out.png build/pastcards-<id>-<size>-gui.json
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
--   lune run tools/emulate/pastcards.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/pastcards.json build/pastcards-<id>-<size>.png build/pastcards-<id>-<size>-gui.json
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
local Cards = emu.require(client.Popups.PastCase)
local Case = emu.require(game:GetService("ReplicatedStorage").Shared.PastCase)
local CASES = {
	talk = function(ctx)
		Cards.talkCard(ctx, "Dottie Quill", { Case.SAYS.met[3] })
	end,
	tireright = function(ctx)
		Cards.tireCard(ctx, nil, Case.RIGHT_TRUCK)
	end,
	tirewrong = function(ctx)
		Cards.tireCard(ctx, nil, 8)
	end,
	slips = function(ctx)
		Cards.slipsCard(ctx, 7)
	end,
	juke = function(ctx)
		Cards.jukeCard(ctx, nil, { 4, 9 })
	end,
	reel = function(ctx)
		Cards.reelCard(ctx, nil, 7)
	end,
	reelright = function(ctx)
		Cards.reelCard(ctx, nil, 7, true)
	end,
	tray = function(ctx)
		Cards.printsCard(ctx, nil, 7, "tray")
	end,
	prints = function(ctx)
		Cards.printsCard(ctx, nil, 7, "order")
	end,
	board = function(ctx)
		Cards.boardCard(ctx, nil, 5)
	end,
	safe = function(ctx)
		Cards.safeCard(ctx, nil, 7, { 1, Case.combo(7)[2] - 2 })
	end,
	wake = function(ctx)
		Cards.wakeCard(ctx, nil, { 1, 0.7 })
	end,
	suspects = function(ctx)
		Cards.stageCard(ctx, nil, 7)
	end,
	proofs = function(ctx)
		Cards.stageCard(ctx, nil, 7, { 3, 1, 4 })
	end,
	neon = function(ctx)
		Cards.neonCard(ctx, nil, 2)
	end,
	photo = function(ctx)
		Cards.photoCard(ctx)
	end,
	tape = function(ctx)
		Cards.tapeCard(ctx, nil, { 2, 11.25 })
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
		-- Roblox's own menu and chat buttons, which a phone's cards keep clear of.
		Ui.topbar = if name == "sideways" then { left = 224, height = 58 } else nil
		if name == "sideways" then
			Ui.new("Frame", { Name = "RobloxButton", Position = UDim2.fromOffset(12, 11), Size = UDim2.fromOffset(204, 42), BackgroundColor3 = Color3.fromHex("#0f1014"), ZIndex = 99, Parent = gui }, { Ui.round() })
		end
		store.useGame.setState({ level = 12 })
		local ctx = { gui = root, open = function() end, toast = function() end }
		show(ctx)
		Emu.resumeWaits()
		local nodes = Gui.dump(gui, W, H)
		fs.writeFile(`build/pastcards-{id}-{name}-gui.json`, serde.encode("json", { nodes = nodes, bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/pastcards.json", serde.encode("json", { parts = {} }))
print("ok")
