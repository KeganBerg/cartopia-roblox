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
	e.races = SkiRaces
	return e
end
-- The canyon rally (shared/DesertRally) on the same menus and cards.
local Rally = emu.require(game:GetService("ReplicatedStorage").Shared.DesertRally)
local Ice = emu.require(game:GetService("ReplicatedStorage").Shared.IceRaces)
local IceBoard = emu.require(client.IceRaces)
local iceMedals = Ice.decode("oval=3:41200,drift=1:1840,rally=0:0,champ=0:0")
local rallyMedals = Rally.decode("mesa=3:26900,rattle=2:24800,hoodoo=1:31200,champ=0:0")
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
		Popup._allGold(ctx, { races = SkiRaces }, function() end)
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
		Popup._allGold(ctx, {}, function() end)
	end,
	rallystart = function(ctx)
		Panel.open(ctx, { id = "mesa", medals = rallyMedals, go = function() end, races = Rally })
	end,
	rallychamp = function(ctx)
		Panel.open(ctx, { id = "champ", medals = rallyMedals, go = function() end, races = Rally })
	end,
	rallyopen = function(ctx)
		Panel.open(ctx, { id = "champ", medals = Rally.decode("mesa=3:26900,rattle=2:24800,hoodoo=2:25200,champ=0:0"), go = function() end, races = Rally })
	end,
	rallygold = function(ctx)
		Popup._result(ctx, { id = "rattle", ms = 21480, medal = "gold", best = 21480, pb = true, races = Rally }, nil, function() end)
	end,
	rallyfirstgold = function(ctx)
		Popup._firstGold(ctx, { id = "hoodoo", races = Rally }, function() end)
	end,
	rallyallgold = function(ctx)
		Popup._allGold(ctx, { races = Rally }, function() end)
	end,
	speedcard = function(ctx)
		local Speed = emu.require(client.DesertSpeed)
		for i, c in { { 2314, 2314, true, 2 }, { 2071, 2071, true, 7 }, { 1988, 2314, false, 2 } } do
			local line, color = Speed.line(c[1], c[2], c[3], c[4])
			local f = Speed.card(ctx.gui, c[1], line, color)
			f.Position = UDim2.new(0.5, 0, 0, 20 + (i - 1) * 120)
		end
	end,
	speedboard = function(ctx)
		local Speed = emu.require(client.DesertSpeed)
		local f = Ui.new("Frame", { Name = "BoardFace", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(Speed.BOARD_W, Speed.BOARD_H), BackgroundColor3 = Color3.fromHex("#0f1c2b"), Parent = ctx.gui })
		Speed.drawBoard(f, { { name = "SandShark", score = 2587 }, { name = "kbergy", score = 2411 }, { name = "Mia_Racer_2014_the_Fast", score = 2390 }, { name = "Dune", score = 998 } }, 2411)
	end,
	speedscreen = function(ctx)
		local Speed = emu.require(client.DesertSpeed)
		local f = Ui.new("Frame", { Name = "Screen", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(Speed.SCREEN_W, Speed.SCREEN_H), BackgroundColor3 = Color3.fromHex("#14181d"), Parent = ctx.gui })
		local a, b = Speed.drawScreen(f)
		Ui.setText(a, "MIA_RACER_2014")
		Ui.setText(b, "241.1 MPH")
	end,
	-- Eagle Leap: the distance climbing as you fly, its card and its board.
	leapcard = function(ctx)
		local Speed, Jump = emu.require(client.DesertSpeed), emu.require(client.SnowLeap)
		local _, label = Jump.pill(ctx.gui)
		Ui.setText(label, Jump.LOOK.say(1034))
		label:FindFirstAncestor("SpeedCard").Position = UDim2.new(0.5, 0, 0, 14)
		for i, c in { { 1214, 1214, true, 2 }, { 871, 871, true, 7 }, { 988, 1214, false, 2 } } do
			local line, color = Speed.line(c[1], c[2], c[3], c[4], Jump.LOOK)
			local f = Speed.card(ctx.gui, c[1], line, color, Jump.LOOK)
			f.Position = UDim2.new(0.5, 0, 0, 86 + (i - 1) * 100)
		end
	end,
	leapboard = function(ctx)
		local Speed, Jump = emu.require(client.DesertSpeed), emu.require(client.SnowLeap)
		local f = Ui.new("Frame", { Name = "BoardFace", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(Speed.BOARD_W, Speed.BOARD_H), BackgroundColor3 = Color3.fromHex("#0f1c2b"), Parent = ctx.gui })
		Speed.drawBoard(f, { { name = "SnowEagle", score = 1587 }, { name = "kbergy", score = 1411 }, { name = "Mia_Racer_2014_the_Fast", score = 1390 }, { name = "Dune", score = 398 } }, 1411, Jump.LOOK)
	end,
	-- Snowcrest Peaks' ice races.
	icestart = function(ctx)
		Panel.open(ctx, { id = "oval", medals = iceMedals, go = function() end, races = Ice })
	end,
	icedrift = function(ctx)
		Panel.open(ctx, { id = "drift", medals = iceMedals, go = function() end, races = Ice })
	end,
	icechamp = function(ctx)
		Panel.open(ctx, { id = "champ", medals = iceMedals, go = function() end, races = Ice })
	end,
	iceopen = function(ctx)
		Panel.open(ctx, { id = "champ", medals = Ice.decode("oval=3:41200,drift=2:2410,rally=2:29010,champ=0:0"), go = function() end, races = Ice })
	end,
	icegold = function(ctx)
		Popup._result(ctx, { id = "drift", ms = 3124, medal = "gold", best = 3124, pb = true, races = Ice }, nil, function() end)
	end,
	icebest = function(ctx)
		Popup._result(ctx, { id = "drift", ms = 1840, medal = "bronze", best = 2410, races = Ice }, function() end, function() end)
	end,
	icechampdone = function(ctx)
		Popup._result(ctx, { id = "champ", ms = 71240, medal = "silver", best = 71240, pb = true, races = Ice }, nil, function() end)
	end,
	icefirstgold = function(ctx)
		Popup._firstGold(ctx, { id = "oval", races = Ice }, function() end)
	end,
	iceallgold = function(ctx)
		Popup._allGold(ctx, { races = Ice }, function() end)
	end,
	iceboard = function(ctx)
		local B = Ice.BOARD
		local face = Ui.new("Frame", { Name = "BoardFace", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset((B.w - 0.2) * 40, (B.h - 0.2) * 40), BackgroundColor3 = Color3.fromHex("#1b1612"), Parent = ctx.gui })
		IceBoard._draw(face, Ice.get("drift"), { { name = "SandShark", ms = 3480 }, { name = "kbergy", ms = 2903 } })
	end,
	rallynotes = function(ctx)
		local Notes = emu.require(client.PaceNotes)
		for i, c in { { way = -1, grade = 1, word = "HAIRPIN LEFT" }, { way = 1, grade = 2, word = "SHARP RIGHT" }, { way = -1, grade = 3, word = "LEFT" }, { way = 1, grade = 4, word = "EASY RIGHT" }, { way = 0, grade = 0, word = "JUMP" } } do
			local f = Ui.new("Frame", { Name = "Note", BackgroundTransparency = 1, Position = UDim2.fromOffset(20 + ((i - 1) % 3) * 260, 30 + ((i - 1) // 3) * 180), Size = UDim2.fromOffset(240, 151), Parent = ctx.gui })
			Notes.draw(f, c)
		end
	end,
	rallyboard = function(ctx)
		local B = Rally.BOARD
		local face = Ui.new("Frame", { Name = "BoardFace", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset((B.w - 0.2) * 40, (B.h - 0.2) * 40), BackgroundColor3 = Color3.fromHex("#1b1612"), Parent = ctx.gui })
		Board._draw(face, Rally.get("champ"), { { name = "SandShark", ms = 70480 }, { name = "kbergy", ms = 74030 } })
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
		if (case == "board" or case == "rallyboard" or case == "skiboard" or case == "iceboard") and name ~= "laptop" then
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
		if case ~= "gold" and case ~= "none" and case ~= "rallygold" and case ~= "icegold" and case ~= "icebest" and case ~= "icechampdone" and case ~= "skigold" and case ~= "skimiss" then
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
