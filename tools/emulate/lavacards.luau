--!nocheck
-- The Lava Run's screens (client/Popups/LavaCards, client/Eruption): its card, a result, what it won, the
-- plate at the top on the way down, the two countdown boards and the needle's paper. CARD=<one>, SIZE=<one>.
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
--   lune run tools/emulate/lavacards.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/lavacards.json build/lavacards-<id>-<size>.png build/lavacards-<id>-<size>-gui.json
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
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local Ui = emu.require(client.Ui)
local store = emu.require(game:GetService("ReplicatedStorage").Shared.Game.store)
local Cards = emu.require(client.Popups.LavaCards)
local SIZES = { laptop = { 1280, 720 }, sideways = { 844, 390 }, upright = { 390, 844 } }
local RS = game:GetService("ReplicatedStorage")
local Eruption = emu.require(RS.Shared.Eruption)
local EK = emu.require(RS.Shared.EruptionKit)
local Client = emu.require(client.Eruption)
local SandKit = emu.require(client.SandKit)
local NOON = 1798304400
local ROWS = { { name = "PlayerNumberOneHere", score = 2610 }, { name = "Player Two", score = 1840 }, { name = "Player Three", score = 1275 }, { name = "Player Four", score = 890 }, { name = "Player Five", score = 40 } }
local function clock(t)
	return function()
		return t
	end
end
local BOARD = { EK.BOARD.w * 40, EK.BOARD.h * 40 }
local FLAT = { lamp = { 520, 280 }, top = BOARD, topfri = BOARD, foot = BOARD, footnow = BOARD, paper = { EK.PAPER.w * 100, EK.PAPER.h * 100 } }
local told = Instance.new("StringValue")
told.Name = "LavaRunBoard"
told.Parent = RS
local function places(text)
	told:SetAttribute("Places", text)
end
local DRAW = {
	card = function(ctx)
		Cards.runCard(ctx, { medal = 1, best = 0, gold = false }, clock(NOON - 42), function() end)
	end,
	-- (As the server tells it: one place left in the first wave; then none in any.)
	cardlast = function(ctx)
		places(`{NOON}:3:0`)
		Cards.runCard(ctx, { medal = 1, best = 0, gold = false }, clock(NOON - 42), function() end)
	end,
	cardfull = function(ctx)
		places(`{NOON}:4:0,{NOON + 120}:4:0,{NOON + 240}:4:0`)
		Cards.runCard(ctx, { medal = 1, best = 0, gold = false }, clock(NOON - 42), function() end)
	end,
	cardcalm = function(ctx)
		Cards.runCard(ctx, { medal = 3, best = 0, gold = true }, clock(NOON - 86400 * 2.2), function() end)
	end,
	result = function(ctx)
		emu.require(client.Popups.IslandRace)._result(ctx, Cards.resultOf({ medal = 2, lead = 1234, best = 1234, beat = true }), function() end, function() end)
	end,
	prize = function(ctx)
		Cards.prizeCard(ctx, { medal = 3, coins = 35000, gems = 100, first = true }, function() end)
	end,
	pill = function(ctx)
		SandKit.hud = function()
			return ctx.gui
		end
		Client.pill(nil)
		Client.pill({ left = "Lava behind", right = "12.4 s", bar = 0.4 })
	end,
	pour = function(ctx)
		SandKit.hud = function()
			return ctx.gui
		end
		emu.require(client.ForgeWorks)._panel()
	end,
	lamp = function(ctx)
		local f = Instance.new("Frame")
		f.Size, f.Position, f.BackgroundTransparency = UDim2.fromOffset(280, 280), UDim2.fromOffset(120, 0), 1
		f.Parent = ctx.gui
		emu.require(client.HomePics).item(f, "bottled-ember")
	end,
	top = function(ctx)
		Client.board(ctx.gui, NOON + 60, true, ROWS, 1234)
	end,
	topfri = function(ctx)
		Client.board(ctx.gui, NOON - 86400 * 1.3, true, {}, 0)
	end,
	foot = function(ctx)
		Client.board(ctx.gui, NOON - 86400 * 1.3, false, {}, 0)
	end,
	footnow = function(ctx)
		Client.board(ctx.gui, NOON + 60, false, {}, 0)
	end,
	paper = function(ctx)
		Client.paper(ctx.gui, { 3, 1, 2, 2, 1, 3 })
	end,
}
for id in DRAW do
	if process.env.CARD and process.env.CARD ~= id then
		continue
	end
	for name, wh in if FLAT[id] then { flat = FLAT[id] } else SIZES do
		if process.env.SIZE and process.env.SIZE ~= name and not FLAT[id] then
			continue
		end
		local W, H = wh[1], wh[2]
		local cam = Instance.new("Camera")
		cam.ViewportSize = Vector2.new(W, H)
		game.Workspace.CurrentCamera = cam
		local gui = Instance.new("ScreenGui")
		gui.Name = "LavaCards"
		gui.Parent = player.PlayerGui
		local sc = if FLAT[id] then 1 else math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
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
		fs.writeFile(`build/lavacards-{id}-{name}-gui.json`, serde.encode("json", { nodes = nodes, bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/lavacards.json", serde.encode("json", { parts = {} }))
print("ok")
