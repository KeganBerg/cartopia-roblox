--!nocheck
-- The Citywide Mystery's drawings and cards (client/LineZeroArt, client/Popups/LineZero), on a laptop,
-- a phone sideways and a phone upright.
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
--   lune run tools/emulate/linezerocards.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/linezerocards.json build/linezerocards-<id>-<size>.png build/linezerocards-<id>-<size>-gui.json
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
-- (The empty shelf the server makes: client/ModelShelf builds each prize car onto it.)
pcall(function()
	local Builder = emu.require(game:GetService("ReplicatedStorage").Shared.Models.Builder)
	Builder.previewMeshes = true
	Emu.fakeMeshPacks(emu)
	Builder.loadMeshes(1)
end)
local shelf = Instance.new("Folder")
shelf.Name = "ModelLibrary"
for _, kind in { "Cars", "Buildings", "Stripes" } do
	local f = Instance.new("Folder")
	f.Name = kind
	f.Parent = shelf
end
shelf.Parent = game:GetService("ReplicatedStorage")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Ui = emu.require(client.Ui)
local store = emu.require(game:GetService("ReplicatedStorage").Shared.Game.store)
local Art = emu.require(client.LineZeroArt)
local LineZero = emu.require(game:GetService("ReplicatedStorage").Shared.LineZero)
local Cards = nil
require("./faces")(emu)

local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
Cards = emu.require(client.Popups.LineZero)
-- (No HUD here for the top card to find its place in.)
emu.require(client.RacewayHud).layout = function() end
emu.require(client.Motion).out = function() end
local SIZES = { laptop = { 1280, 720 }, sideways = { 844, 390 }, upright = { 390, 844 } }
local MON, DAY = LineZero.START, 86400
local function readList(maps)
	local out = table.create(10, false)
	for k in maps or {} do
		out[k] = true
	end
	return out
end
-- A player's screen at t, having read these maps and solved these clues.
local function view(t, read, solved, more)
	local raw = { seed = 7717, read = readList(read), solved = solved or {} }
	for k, v in more or {} do
		raw[k] = v
	end
	local rec = LineZero.clean(raw)
	return LineZero.view(rec, t)
end
local ALL = table.create(10, true)
-- One flat drawing, as big as fits.
local function flat(ctx, w, h, draw)
	local k = math.min(ctx.gui.Size.X.Offset / w, ctx.gui.Size.Y.Offset / h) * 0.96
	local hold = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(w, h), BackgroundColor3 = Color3.fromHex("#b98a55"), Parent = ctx.gui })
	Ui.new("UIScale", { Scale = k, Parent = hold })
	draw(hold)
end
-- One of the cards, for a player who's read and solved this much at t.
local function card(t, maps, solved, draw, more)
	return function(ctx)
		player:SetAttribute("LineZero", serde.encode("json", view(t, maps, solved, more)))
		game.Workspace:SetAttribute("LineZeroShift", t - game.Workspace:GetServerTimeNow())
		game.Workspace:SetAttribute("LineZeroSolves", "1284,37,512,96")
		draw(ctx)
	end
end
local CARDS = {
	boardart0 = function(ctx)
		flat(ctx, 1120, 660, function(f)
			Art.board(f, { view = view(MON - 3 * DAY), now = MON - 3 * DAY })
		end)
	end,
	boardart = function(ctx)
		flat(ctx, 1120, 660, function(f)
			Art.board(f, { view = view(MON + 8 * DAY, ALL, { MON }), now = MON + 8 * DAY })
		end)
	end,
	mapart = function(ctx)
		flat(ctx, 880, 680, function(f)
			Art.map(f, { here = 4, ghost = "flicker" })
		end)
	end,
	mapart6 = function(ctx)
		flat(ctx, 880, 680, function(f)
			Art.map(f, { here = 6, ghost = "on" })
		end)
	end,
	evidence = function(ctx)
		flat(ctx, 900, 300, function(f)
			Art.ticket(f, 15, 20)
			Art.logbook(f, 460, 20)
		end)
	end,
	evidence2 = function(ctx)
		flat(ctx, 900, 300, function(f)
			Art.tape(f, 15, 20)
			Art.key(f, 460, 20)
		end)
	end,
	trackart = function(ctx)
		flat(ctx, 1060, 330, function(f)
			Art.track(f, 1060, 330, view(MON + 22 * DAY, nil, { MON, MON, MON }, { boards = 1 }).track)
		end)
	end,
	powerart = function(ctx)
		flat(ctx, 1060, 330, function(f)
			Art.power(f, 1060, 330)
		end)
	end,
	board4 = card(MON + 22 * DAY, ALL, { MON, MON, MON }, function(ctx)
		Cards.boardCard(ctx)
	end),
	photocall = card(MON + 15 * DAY, nil, { MON, MON }, function(ctx)
		Cards.photoCard(ctx, 3)
	end),
	photosignal = card(MON + 26 * DAY, nil, { MON, MON, MON }, function(ctx)
		Cards.photoCard(ctx, 4)
	end),
	phone = card(MON + 15 * DAY, nil, { MON, MON }, function(ctx)
		Cards.phoneCard(ctx, { n = 2, notes = { 1, 4 }, secs = 74 })
	end),
	tune = card(MON + 15 * DAY, nil, { MON, MON }, function(ctx)
		local tune = Cards.view().tune
		Cards.phoneCard(ctx, nil, { tune[1], tune[2], tune[3], tune[4] })
	end, { heard = true }),
	track1 = card(MON + 22 * DAY, nil, { MON, MON, MON }, function(ctx)
		Cards.trackCard(ctx, { false, true, false }, 2.4)
	end),
	track2 = card(MON + 22 * DAY, nil, { MON, MON, MON }, function(ctx)
		Cards.trackCard(ctx)
	end, { boards = 1 }),
	track3 = card(MON + 22 * DAY, nil, { MON, MON, MON }, function(ctx)
		Cards.trackCard(ctx, { true, false, false, true, false })
	end, { boards = 2 }),
	tape = card(MON + 22 * DAY, nil, { MON, MON, MON }, function(ctx)
		Cards.evidenceCard(ctx, 3)
	end),
	key = card(MON + 22 * DAY, nil, { MON, MON, MON, MON }, function(ctx)
		Cards.evidenceCard(ctx, 4)
	end),
	gate = card(LineZero.OPENING + DAY, nil, { MON, MON, MON, MON }, function(ctx)
		Cards.gateCard(ctx, function() end, { 3, 9, 4, 8 })
	end),
	gate2 = card(LineZero.OPENING + DAY, nil, { MON, MON }, function(ctx)
		Cards.gateCard(ctx, function() end)
	end),
	keyopen = card(LineZero.OPENING + DAY, nil, { MON, MON, MON, MON }, function(ctx)
		Cards.evidenceCard(ctx, 4)
	end),
	station = card(MON + 22 * DAY, nil, { MON, MON }, function(ctx)
		Cards.stationCard(ctx)
	end),
	stationopen = card(LineZero.OPENING + DAY, nil, { MON, MON, MON, MON }, function(ctx)
		Cards.stationCard(ctx)
	end),
	boardpower = card(MON + 22 * DAY, ALL, { MON, MON, MON }, function(ctx)
		game.Workspace:SetAttribute("LineZeroPower", "1929,3210,0")
		Cards.boardCard(ctx)
	end),
	boardopen = card(LineZero.OPENING + DAY, ALL, { MON, MON, MON, MON }, function(ctx)
		game.Workspace:SetAttribute("LineZeroPower", "3400,3210,1")
		Cards.boardCard(ctx)
	end),
	bonus = card(LineZero.OPENING + DAY, ALL, { MON, MON, MON, MON }, function(ctx)
		Cards.bonusPrize(ctx, function() end)
	end),
	first = card(MON + 22 * DAY, ALL, { MON, MON, MON }, function(ctx)
		Cards.prize(ctx, 4, function() end)
	end),
	newopen = card(LineZero.OPENING + DAY, nil, nil, function(ctx)
		Cards.newClue(ctx.gui, ctx, 5)
	end),
	prize3 = card(MON, nil, nil, function(ctx)
		Cards.prize(ctx, 3, function() end)
	end),
	prize4 = card(MON, nil, nil, function(ctx)
		Cards.prize(ctx, 4, function() end)
	end),
	new3 = card(MON, nil, nil, function(ctx)
		Cards.newClue(ctx.gui, ctx, 3)
	end),
	new4 = card(MON, nil, nil, function(ctx)
		Cards.newClue(ctx.gui, ctx, 4)
	end),
	board0 = card(MON - 3 * DAY, nil, nil, function(ctx)
		Cards.boardCard(ctx)
	end),
	board1 = card(MON + 5 * DAY, { true, [6] = true }, nil, function(ctx)
		Cards.boardCard(ctx)
	end),
	board2 = card(MON + 8 * DAY, ALL, { MON }, function(ctx)
		Cards.boardCard(ctx)
	end),
	boarddone = card(MON + 8 * DAY, ALL, { MON, MON }, function(ctx)
		Cards.boardCard(ctx)
	end),
	map = card(MON + DAY, { true, [6] = true }, nil, function(ctx)
		Cards.mapCard(ctx, 4)
	end),
	mapread = card(MON + DAY, { true, [6] = true }, nil, function(ctx)
		Cards.mapCard(ctx, 6)
	end),
	word1 = card(MON + DAY, { true, [6] = true }, nil, function(ctx)
		Cards.wordCard(ctx, { 6 })
	end),
	word = card(MON + DAY, ALL, nil, function(ctx)
		Cards.wordCard(ctx, { 6, 1, 2 })
	end),
	photo = card(MON + 8 * DAY, nil, nil, function(ctx)
		Cards.photoCard(ctx, 2)
	end),
	photo3 = card(MON + 12 * DAY, nil, nil, function(ctx)
		Cards.photoCard(ctx, 2)
	end),
	hatch = card(MON + 8 * DAY, nil, nil, function(ctx)
		Cards.hatchCard(ctx, { 3, 9, 4, 8 })
	end),
	ticket = card(MON + 8 * DAY, nil, { MON }, function(ctx)
		Cards.evidenceCard(ctx, 1)
	end),
	log = card(MON + 8 * DAY, nil, { MON, MON }, function(ctx)
		Cards.evidenceCard(ctx, 2)
	end),
	prize1 = card(MON, nil, nil, function(ctx)
		Cards.prize(ctx, 1, function() end)
	end),
	prize2 = card(MON, nil, nil, function(ctx)
		Cards.prize(ctx, 2, function() end)
	end),
	new1 = card(MON, nil, nil, function(ctx)
		Cards.newClue(ctx.gui, ctx, 1)
	end),
	new2 = card(MON, nil, nil, function(ctx)
		Cards.newClue(ctx.gui, ctx, 2)
	end),
}
for id, draw in CARDS do
	if process.env.CARD and process.env.CARD ~= id then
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
		gui.Name = "LineZeroCards"
		gui.Parent = player.PlayerGui
		local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
		Ui.new("Frame", { Name = "Town", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#2a2420"), BorderSizePixel = 0, Parent = gui })
		local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = root })
		pcall(function()
			root.AbsoluteSize = Vector2.new(W, H)
		end)
		-- Roblox's own menu and chat buttons, which a phone's cards keep clear of.
		Ui.topbar = if name == "laptop" then nil else { left = tonumber(process.env.TOPBAR) or 104, height = 58 }
		if name ~= "laptop" then
			for k = 0, 1 do
				Ui.new("Frame", { Name = "RobloxButton", Position = UDim2.fromOffset(12 + k * 48, 11), Size = UDim2.fromOffset(42, 42), BackgroundColor3 = Color3.fromHex("#0f1014"), ZIndex = 99, Parent = gui }, { Ui.round() })
			end
		end
		store.useGame.setState({ level = 12 })
		local ctx = { gui = root, open = function() end, toast = function() end }
		-- (Set before drawing: a button's words are translated as it's made.)
		if process.env.LANG_ID then
			(emu.require(client.Lang)).set(process.env.LANG_ID)
		end
		draw(ctx)
		Emu.resumeWaits()
		-- (LANG_ID=es or pt: as a Spanish or Portuguese player sees it.)
		if process.env.LANG_ID then
			local Lang = emu.require(client.Lang)
			Lang.set(process.env.LANG_ID)
			Lang.sweep(gui)
		end
		local nodes = Gui.dump(gui, W, H)
		fs.writeFile(`build/linezerocards-{id}-{name}-gui.json`, serde.encode("json", { nodes = nodes, bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/linezerocards.json", serde.encode("json", { parts = {} }))
print("ok")
