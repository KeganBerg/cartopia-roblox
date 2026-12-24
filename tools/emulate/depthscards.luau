--!nocheck
-- The Endless Depths' cards (client/Popups/DepthsCards): the seal's card (with and without a camp),
-- the run card at the top, chest prizes (coins, gems, a paint, the aura) and the run's end, on a
-- laptop, a phone sideways and a phone upright.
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
--   lune run tools/emulate/depthscards.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/depthscards.json build/depthscards-<id>-<size>.png build/depthscards-<id>-<size>-gui.json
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
local Cards = emu.require(client.Popups.DepthsCards)
local SIZES = { laptop = { 1280, 720 }, sideways = { 844, 390 }, upright = { 390, 844 } }
local SHOTS = {
	seal = function(ctx)
		Cards.descend({ unlocked = true, best = 0, weekBest = 0, camp = 0 }, function() end)
	end,
	sealcamp = function(ctx)
		Cards.descend({ unlocked = true, best = 17, weekBest = 12, camp = 15 }, function() end)
	end,
	run = function(ctx)
		Cards.run(7, 2, "Bone Halls: Speedrun", function() end)
		Cards.clock("Bonus chest: 41s", true)
	end,
	coins = function(ctx)
		Cards.lootCard({ tier = "bronze", coins = 2350 }, function() end)
	end,
	gems = function(ctx)
		Cards.lootCard({ tier = "crystal", gems = 120 }, function() end)
	end,
	paint = function(ctx)
		Cards.lootCard({ tier = "gold", skin = "faultline", skinTier = "epic" }, function() end)
	end,
	potion = function(ctx)
		Cards.lootCard({ tier = "gold", potion = "lucky" }, function() end)
	end,
	aura = function(ctx)
		Cards.lootCard({ tier = "abyss", aura = "abyssal" }, function() end)
	end,
	sealdeep = function(ctx)
		Cards.descend({ unlocked = true, best = 36, weekBest = 12, camp = 35 }, function() end)
	end,
	prize10 = function(ctx)
		Cards.milestoneCard(10, function() end)
	end,
	prize25 = function(ctx)
		Cards.milestoneCard(25, function() end)
	end,
	prize50 = function(ctx)
		Cards.milestoneCard(50, function() end)
	end,
	prize100 = function(ctx)
		Cards.milestoneCard(100, function() end)
	end,
	week = function(ctx)
		Cards.weekCard(2, 1000, 34, function() end)
	end,
	-- The Deepest Floor board's words (a SurfaceGui in the game), flat on the screen.
	board = function(ctx)
		local f = Ui.new("Frame", { Name = "BoardFace", BackgroundColor3 = Color3.fromHex("#1c1715"), Size = UDim2.fromOffset(Cards.BOARD_W, Cards.BOARD_H), Parent = ctx.gui })
		Cards.board(f, { week = { { name = "Marlowe", value = 41 }, { name = "A_Very_Long_Player_Name", value = 28 }, { name = "Pip", value = 9 } }, all = { { name = "Marlowe", value = 107 }, { name = "Juniper", value = 66 }, { name = "Pip", value = 52 }, { name = "Oz", value = 31 }, { name = "Wren", value = 30 } } })
	end,
	over = function(ctx)
		Cards.overCard(12, "flames", 17, function() end)
	end,
}
for id, shot in SHOTS do
	if process.env.SHOT and process.env.SHOT ~= id then
		continue
	end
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
		end)
		store.useGame.setState({ level = 12 })
		local ctx = { gui = root, open = function() end, toast = function() end }
		Cards.start(ctx)
		shot(ctx)
		Emu.resumeWaits()
		local nodes = Gui.dump(gui, W, H)
		fs.writeFile(`build/depthscards-{id}-{name}-gui.json`, serde.encode("json", { nodes = nodes, bubbles = {} }))
		Cards.hideRun()
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/depthscards.json", serde.encode("json", { parts = {} }))
print("ok")
