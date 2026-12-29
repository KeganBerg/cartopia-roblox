--!nocheck
-- The prize cards a race leaves (client/Popups/Prizes) on a laptop and a phone on its side, and the
-- order things come up in after a race: every card on its own, then the Race menu, never a card over
-- the menu (Kegan's photo of "Sunny Sprocket beaten!" on the Race menu, 2026-12-28).
--   lune run tools/emulate/racecards.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/racecards.json out.png build/racecards-<card>-<laptop|phone>-gui.json
--   (SIZE=844x390 for the phone)
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2 = roblox.Instance, roblox.Vector2, roblox.UDim2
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
-- (Closing the recap tells the server.)
pcall(roblox.implementMethod, "RemoteFunction", "InvokeServer", function()
	return true
end)
remotes.Parent = game:GetService("ReplicatedStorage")
local RS = game:GetService("ReplicatedStorage")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Ui = emu.require(client.Ui)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
player:SetAttribute("CoverLifted", true) -- (the loading screen gone: Picking.active)

local data = emu.require(RS.Shared.Game.data)
local store = emu.require(RS.Shared.Game.store)
local Remote = emu.require(client.Remote)
local Prefs = emu.require(client.Prefs)
local Kit = emu.require(client.Popups.Kit)
local Prizes = emu.require(client.Popups.Prizes)
local LevelUp = emu.require(client.Popups.LevelUp)
local events = emu.require(RS.Shared.Game.events)

local CAR = { uid = "a", model = "civic", color = "#1e88e5", mods = {}, engine = 0, turbo = 0, tires = 0, weight = 0 }
local e = events.eventFor()
local CARDS = {
	paintPrize = "sunny",
	tunerPrize = "downforce",
	masteryPrize = { model = "civic", tier = 1, classes = {}, galaxy = false, first = { "compact" }, xp = 250 },
	cupPrize = "compact-1",
	tourPrize = { leg = 4, coins = 1700 },
	tourRank = { leg = 1, coins = 1700 },
	eventPrize = { id = e.id, skin = e.skin, coins = 2300 },
	gpPrize = { series = data.GP_SERIES[1].id, model = "gtr", color = "#e53935" },
	campaignPrize = { chapter = "c1", coins = 1000, bucks = 15, trophies = 3, cleared = true, perfect = true },
}

local function screen(W, H)
	local cam = Instance.new("Camera")
	cam.ViewportSize = Vector2.new(W, H)
	game.Workspace.CurrentCamera = cam
	local gui = Instance.new("ScreenGui")
	gui.Name = "Cartopia"
	gui.Enabled = true
	gui.Parent = player.PlayerGui
	local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
	local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
	Ui.new("UIScale", { Scale = sc, Parent = root })
	pcall(function()
		root.AbsoluteSize = Vector2.new(W, H)
	end)
	return gui, root
end

-- (Real car meshes and coin pictures, where build/meshes.json and build/icons have them.)
Emu.fakeMeshPacks(emu)
local Builder = emu.require(RS.Shared.Models.Builder)
pcall(Builder.loadMeshes, 1)
pcall(Builder.useLibrary, 1)
Builder.previewMeshes = true
if fs.isFile("build/icons/list.json") then
	emu.require(RS.Shared.IconImages).sheet = 1
end
local lib = Instance.new("Folder")
lib.Name = "ModelLibrary"
lib:SetAttribute("Ready", true)
local shelf = Instance.new("Folder")
shelf.Name = "Cars"
shelf.Parent = lib
lib.Parent = RS
for _, id in { "civic", "gtr", "hauler" } do
	local m = Builder.build(id, roblox.Color3.fromHex("#888888"))
	if m then
		m.Name = id
		m.Parent = shelf
	end
end

-- ── The pictures ────────────────────────────────────────────────────────────────────────────────
store.useGame.setState({ level = 5, tutorial = 99, cars = { CAR }, campaign = { c1 = { 3, 3, 3, 3, 3 } } })
local function press(gui, words)
	for _, l in gui:GetDescendants() do
		if l:IsA("TextLabel") and l.Text == words then
			-- (Lune refuses a button's own press motion once its card is gone; Roblox doesn't.)
			pcall(function()
				signalFor(l:FindFirstAncestorWhichIsA("TextButton"), "Activated"):Fire()
			end)
			return
		end
	end
	error(`no "{words}" button`)
end
for size, wh in { laptop = { 1280, 800 }, phone = { 844, 390 } } do
	for key, prize in CARDS do
		local gui, root = screen(wh[1], wh[2])
		local function picture(name)
			Emu.resumeWaits()
			-- (The harness doesn't step tweens: pop-ins are run to the end.)
			for _, d in gui:GetDescendants() do
				if d:IsA("UIScale") and d.Parent ~= root and d.Parent.Name ~= "JackpotFit" then
					d.Scale = 1
				end
			end
			fs.writeFile(`build/racecards-{name}-{size}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, wh[1], wh[2]), bubbles = {} }))
		end
		Prizes.SHOW[if key == "tourRank" then "tourPrize" else key]({ gui = root, toast = function() end, open = function() end }, prize, function() end)
		picture(key)
		if key == "gpPrize" then
			press(gui, "Open it!")
			picture("gpCar")
		end
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/racecards.json", serde.encode("json", { parts = {} }))

-- ── One at a time ───────────────────────────────────────────────────────────────────────────────
local _, root = screen(1280, 800)
local opened = {}
-- (A menu as client/Hud opens one: a "Panel" on the root, its name in MenuName.)
local function openMenu(name)
	table.insert(opened, name)
	root:SetAttribute("MenuName", name)
	return Ui.new("Frame", { Name = "Panel", Parent = root })
end
local function closeMenu()
	root:SetAttribute("MenuName", nil)
	root.Panel:Destroy()
end
local ctx = { gui = root, open = openMenu, toast = function() end }
local function settle()
	for _ = 1, 6 do
		Emu.resumeWaits()
	end
end
Prefs.loaded = true
Kit.launched()
local s = store.useGame.getState()
for _, name in { "closePaintPrize", "closeCupPrize" } do
	assert(s[name], name)
end

-- Two prizes and a level-up come in during a race.
Kit.lap = true
store.useGame.setState({ paintPrize = "sunny", cupPrize = "compact-1", levelUp = { from = 5, to = 6, coins = 1200, bucks = 5 } })
Prizes.start(ctx)
LevelUp.start(ctx)
settle()
assert(Kit.showing() == nil, `{Kit.showing()} came up during a race`)

-- The race over: each in turn, the menu only after the last.
Kit.lap = false
Kit.backToMenu(ctx, "race", "row")
local seen = {}
for _ = 1, 6 do
	local now = Kit.showing()
	if not now then
		break
	end
	table.insert(seen, now)
	assert(#opened == 0, `the menu opened with {now} up`)
	local cards = 0
	for _, c in root:GetChildren() do
		cards += if c.Name == "Popup" then 1 else 0
	end
	assert(cards == 1, `{cards} cards at once`)
	press(root.Popup, if now == "levelUp" then "CONTINUE" elseif now == "cupPrize" then "Later" else "Nice!")
	settle()
end
print(`racecards: {table.concat(seen, ", ")}, then {opened[1]}`)
assert(#seen == 3 and #opened == 1 and opened[1] == "race", "not every card in turn, then the menu")

-- A card that comes in with the menu open waits for it to close.
store.useGame.setState({ paintPrize = "sunny" })
Prizes.start(ctx)
settle()
assert(Kit.showing() == nil, "a prize came up over the Race menu")
closeMenu()
Kit.pump()
assert(Kit.showing() == "paintPrize", "the prize never came once the menu closed")

-- Its own button goes where it says, and the Race menu doesn't follow.
Kit.backToMenu(ctx, "race", "row")
press(root.Popup, "🎨 Paint it")
settle()
assert(opened[2] == "garage" and #opened == 2, `Paint it opened {table.concat(opened, ", ", 2)}`)
closeMenu()

-- Nothing to show: straight back to the menu.
Kit.backToMenu(ctx, "race", "hub")
assert(opened[3] == "race", "the menu didn't come straight back")
print("racecards: one at a time")
