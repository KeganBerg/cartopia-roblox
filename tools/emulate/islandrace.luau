--!nocheck
-- Mango Key race cards (client/Popups/IslandRace, Panels/IslandRace, client/IslandRaces boards).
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
-- Mango Key race cards (and Island Rentals' menu): the start menu, result cards, prize cards and a best-time board face,
-- on a laptop and a phone on its side. For render.mjs:
--   lune run tools/emulate/islandrace.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/islandrace.json build/islandrace-<case>-<size>.png build/islandrace-<case>-<size>-gui.json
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
local Popup = emu.require(client.Popups.IslandRace)
local Panel = emu.require(client.Panels.IslandRace)
local Board = emu.require(client.IslandRaces)
local RentalsPanel = emu.require(client.Panels.Rentals)
local Races = emu.require(game:GetService("ReplicatedStorage").Shared.IslandRaces)
-- (Snowcrest Peaks' ski runs use the same cards and boards.)
local SkiPanel = emu.require(client.Panels.SkiRun)
local SkiRaces = emu.require(game:GetService("ReplicatedStorage").Shared.SkiRaces)
local Slopes = emu.require(game:GetService("ReplicatedStorage").Shared.SnowSlopes)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
store.useGame.setState({ level = 12 })
local medals = Races.decode("coast=3:36120,ember=2:51800,dunes=0:0")
local skiMedals = SkiRaces.decode("bunny=3:21480,edelweiss=2:71300,devil=0:0")
local function skiEnd(e)
	e.race, e.prizes = SkiRaces.get(e.id), SkiRaces
	return e
end
local CASES = {
	skistart = function(ctx)
		SkiPanel.open(ctx, { id = "edelweiss", medals = skiMedals, go = function() end })
	end,
	skistartnew = function(ctx)
		SkiPanel.open(ctx, { id = "devil", medals = SkiRaces.decode(nil), go = function() end })
	end,
	skigold = function(ctx)
		Popup._result(ctx, skiEnd({ id = "devil", ms = 103220, medal = "gold", best = 103220, pb = true, missed = 0 }), function() end, function() end)
	end,
	skimiss = function(ctx)
		Popup._result(ctx, skiEnd({ id = "edelweiss", ms = 82450, medal = "bronze", best = 71300, missed = 2 }), function() end, function() end)
	end,
	skifirst = function(ctx)
		Popup._firstGold(ctx, skiEnd({ id = "devil" }), function() end)
	end,
	skiall = function(ctx)
		Popup._allGold(ctx, function() end, SkiRaces)
	end,
	skiboard = function(ctx)
		local B = Slopes.BOARD
		local face = Ui.new("Frame", { Name = "BoardFace", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset((B.w - 0.4) * 40, (B.h - 0.2) * 40), BackgroundColor3 = Color3.fromHex("#13283d"), Parent = ctx.gui })
		Board._draw(face, SkiRaces.get("devil"), { { name = "AlpineAce", ms = 101480 }, { name = "kbergy", ms = 108030 }, { name = "Mia_Racer_2014", ms = 113900 } })
	end,
	start = function(ctx)
		Panel.open(ctx, { id = "coast", medals = medals, go = function() end })
	end,
	startdunes = function(ctx)
		Panel.open(ctx, { id = "dunes", medals = medals, go = function() end })
	end,
	gold = function(ctx)
		Popup._result(ctx, { id = "coast", ms = 36120, medal = "gold", best = 36120, pb = true }, function() end, function() end)
	end,
	none = function(ctx)
		Popup._result(ctx, { id = "ember", ms = 71450, best = 51800, pb = false }, nil, function() end)
	end,
	firstgold = function(ctx)
		Popup._firstGold(ctx, { id = "coast" }, function() end)
	end,
	allgold = function(ctx)
		Popup._allGold(ctx, function() end)
	end,
	rentals = function(ctx)
		RentalsPanel.open(ctx, { riding = "jeep", rent = function() end })
	end,
	board = function(ctx)
		local B = Races.BOARD
		local face = Ui.new("Frame", { Name = "BoardFace", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset((B.w - 0.2) * 40, (B.h - 0.2) * 40), BackgroundColor3 = Color3.fromHex("#13283d"), Parent = ctx.gui })
		Board._draw(face, Races.get("dunes"), { { name = "SandShark", ms = 21480 }, { name = "kbergy", ms = 22030 }, { name = "Mia_Racer_2014", ms = 23900 } })
	end,
}
-- (No upright phone: the game turns phones on their side, LandscapeSensor.)
local SIZES = { laptop = { 1280, 720 }, sideways = { 844, 390 } }
for case, fn in CASES do
	if process.env.CASES and not table.find(string.split(process.env.CASES, ","), case) then
		continue
	end
	for name, wh in SIZES do
		if process.env.SIZE and process.env.SIZE ~= name then
			continue
		end
		if (case == "board" or case == "skiboard") and name ~= "laptop" then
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
		Ui.new("Frame", { Name = "Town", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#2a3a44"), BorderSizePixel = 0, Parent = gui })
		local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = root })
		pcall(function()
			root.AbsoluteSize = Vector2.new(W, H)
		end)
		local ok, err = pcall(fn, { gui = root, open = function() end, toast = function() end, close = function() end })
		if not ok then
			print(`{case} {name}: {err}`)
		end
		-- (Not the result cards: their own 20 s close would run.)
		if case ~= "gold" and case ~= "none" and case ~= "skigold" and case ~= "skimiss" then
			Emu.resumeWaits()
		end
		local nodes = Gui.dump(gui, W, H)
		fs.writeFile(`build/islandrace-{case}-{name}-gui.json`, serde.encode("json", { nodes = nodes, bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/islandrace.json", serde.encode("json", { parts = {} }))
print("ok")
