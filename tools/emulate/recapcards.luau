--!nocheck
-- The season recap card (client/Popups/Recap) on a laptop and a phone on its side, and the order
-- things come up in on joining: the recap and other cards wait while Daily Rewards is open, and the
-- Daily Spin waits for the cards; and the Flashing lights warning, which stays away from a race, its
-- countdown and its result card, and comes up once per player. Fails if one comes up over another.
--   lune run tools/emulate/recapcards.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/recapcards.json out.png build/recapcards-<recap|flash>-<laptop|phone>-gui.json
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
		-- (Listeners run in any order here: one reading a button another just closed is fine in Roblox,
		-- and only Lune calls it an error.)
		for _, fn in table.clone(fns) do
			local ok, err = pcall(fn, ...)
			if not ok and not string.find(tostring(err), "Instance has been destroyed", 1, true) then
				error(err, 0)
			end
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

local store = emu.require(RS.Shared.Game.store)
local Remote = emu.require(client.Remote)
local Prefs = emu.require(client.Prefs)
local Kit = emu.require(client.Popups.Kit)
local Recap = emu.require(client.Popups.Recap)
local DailySpin = emu.require(client.Popups.DailySpin)

local RECAP = { n = 2, name = "Season 2", icon = "🏁", races = 10, wins = 5, trophies = 93, coins = 272919, cars = 48, stars = 9, tiers = 1, repFrom = 0, repTo = 1 }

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

-- ── The pictures ────────────────────────────────────────────────────────────────────────────────
local FlashWarning = emu.require(client.Popups.FlashWarning)
local CARDS = {
	recap = function(root)
		Recap.show({ gui = root, toast = function() end }, RECAP, function() end)
	end,
	flash = function(root)
		FlashWarning.show(root)
	end,
}
for name, wh in { laptop = { 1280, 720 }, phone = { 844, 390 } } do
	for card, show in CARDS do
		local gui, root = screen(wh[1], wh[2])
		show(root)
		Emu.resumeWaits()
		-- (The harness doesn't step tweens: pop-ins are run to the end.)
		for _, d in gui:GetDescendants() do
			if d:IsA("UIScale") and d.Parent ~= root then
				d.Scale = 1
			end
		end
		fs.writeFile(`build/recapcards-{card}-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, wh[1], wh[2]), bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/recapcards.json", serde.encode("json", { parts = {} }))

-- ── One at a time ───────────────────────────────────────────────────────────────────────────────
local _, root = screen(1280, 720)
local opened = {}
-- (A menu as client/Hud opens one: a "Panel" on the root, its name in MenuName.)
local function openMenu(name)
	table.insert(opened, name)
	root:SetAttribute("MenuName", name)
	return Ui.new("Frame", { Name = "Panel", Parent = root })
end
local function closeMenu(menu)
	root:SetAttribute("MenuName", nil)
	menu:Destroy()
end
local ctx = { gui = root, open = openMenu, toast = function() end }
local function settle()
	for _ = 1, 6 do
		Emu.resumeWaits()
	end
end
Prefs.loaded = true
Kit.launched()
store.useGame.setState({ level = 5, tutorial = 99, lastDaily = "" })

-- Daily Rewards open; the season recap and a card with no rule of its own both arrive under it.
local login = openMenu("login")
Remote.last = { save = { recap = RECAP } }
Recap.start(ctx)
local cardDone
Kit.push(ctx, "someCard", 1, function(done)
	cardDone = done
end)
settle()
assert(Kit.showing() == nil, `{Kit.showing()} came up over Daily Rewards`)

-- Closed: the first card, with the spin waiting behind it.
closeMenu(login)
Kit.pump()
assert(Kit.showing() == "someCard", `{Kit.showing()} showing once Daily Rewards closed`)
DailySpin.tryOpen(ctx)
settle()
assert(#opened == 1, `{opened[2]} opened over a card`)

-- Then the recap, never over another menu.
local race = openMenu("race")
cardDone()
settle()
assert(Kit.showing() == nil, `{Kit.showing()} came up over the Race menu`)
closeMenu(race)
Kit.pump()
assert(Kit.showing() == "recap", `{Kit.showing()} showing, not the recap`)
DailySpin.tryOpen(ctx)
settle()
assert(#opened == 2, `{opened[3]} opened over the recap`)

-- The recap closed: the spin's turn.
local button = root:FindFirstChild("On to the new season!", true):FindFirstChildWhichIsA("TextButton", true)
-- (Lune refuses the button's own press motion once the card is gone; Roblox doesn't.)
pcall(function()
	signalFor(button, "Activated"):Fire()
end)
assert(Kit.showing() == nil, "the recap didn't close")
settle()
assert(opened[3] == "daily", "the Daily Spin never came after the cards")

-- ── A police chase ──────────────────────────────────────────────────────────────────────────────
-- (A Level Up's round badge landed on the WANTED stars: Kegan, 2026-12-28.) A card that comes by
-- itself waits for the chase to end, and no pop-up shares the top centre with the stars or the goal.
local Behind = emu.require(client.Popups.Behind)
local ChaseHud = emu.require(client.Popups.Chase)
Behind.sync(root) -- (the preview fires no Destroying: the recap has gone)
local center = Ui.new("Frame", { Name = "Center", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(420, 120), Parent = root })
local goal = Ui.new("Frame", { Name = "GoalTracker", Size = UDim2.fromOffset(200, 25), Parent = center })
local corner = Ui.new("Frame", { Name = "Left", Size = UDim2.fromOffset(200, 100), Parent = root })
local chase = ChaseHud.make(root, ctx)
local bar = root:FindFirstChild("WantedBar")
local WANTED = { stars = 3, bounty = 1800, losing = 0, hiding = 0, bust = 0 }
local CALM = { stars = 0, bounty = 0, losing = 0, hiding = 0, bust = 0 }
chase(WANTED)
settle()
assert(bar.Visible, "no WANTED stars in a chase")
assert(not goal.Visible, "the goal pill stayed up in a chase")
local overlays, dones = {}, {}
local function card(key)
	return function(done)
		dones[key] = done
		overlays[key] = Kit.overlay(ctx, true)
	end
end
Kit.push(ctx, "chaseLevel", 1, card("chaseLevel"))
settle()
Kit.pump()
assert(overlays.chaseLevel == nil, "a card came up in the middle of a chase")
-- (Something just bought still shows at once; the stars and the goal step aside for it.)
Kit.push(ctx, "chaseBought", 0, card("chaseBought"))
settle()
assert(overlays.chaseBought, "a purchase waited for the chase to end")
assert(not bar.Visible, "the WANTED stars stayed up behind a pop-up")
assert(not center.Visible, "the goal stayed up behind a pop-up")
assert(corner.Visible, "a corner piece went too")
overlays.chaseBought:Destroy()
Behind.sync(root)
dones.chaseBought()
settle()
assert(bar.Visible and center.Visible, "the top centre didn't come back after a pop-up")
chase(CALM)
assert(not Kit.chasing, "the chase never ended for the pop-ups")
assert(goal.Visible, "the goal pill never came back after the chase")
Kit.pump()
settle()
assert(overlays.chaseLevel, "the waiting card never came after the chase")
overlays.chaseLevel:Destroy()
Behind.sync(root)
dones.chaseLevel()
settle()
assert(not bar.Visible and center.Visible, "the top centre came back wrong once the chase was over")
for _, g in { bar, center, corner } do
	g:Destroy()
end

-- ── The Flashing lights warning and races ───────────────────────────────────────────────────────
local RaceLock = emu.require(client.RaceLock)
local function warning()
	return root:FindFirstChild("FlashWarning") ~= nil
end
local function look()
	settle()
	Kit.pump()
	settle()
	return warning()
end
closeMenu(root:FindFirstChild("Panel")) -- (the spin)
Prefs.set({ flashHide = false })
-- A lap race already on as the settings come in: it waits, then for the result card.
Kit.lap = true
FlashWarning.start(ctx)
assert(not look(), "the warning came up over a lap race")
Kit.lap = false
local result = Ui.new("Frame", { Name = "TrialResult", Parent = root })
assert(not look(), "the warning came up over a result card")
result:Destroy()
assert(look(), "the warning never came after the race")
-- A street race that starts under it: it goes away, and is back after.
RaceLock.set("trial", function() end)
assert(not look(), "the warning stayed up over a race that began")
assert(not look(), "the warning came back during the race")
RaceLock.set("trial", nil)
assert(look(), "the warning never came back after the race")
-- Once per player: Got it puts it away for good, with the Reduce flashing they picked, and the next
-- visit (the settings as server/Prefs kept them) goes straight on without it.
do
	local card = root:FindFirstChild("FlashWarning")
	assert(not card:FindFirstChild("DontShow", true), "the tick box is still on the card")
	assert(not Prefs.get().flashHide, "a warning a race put away counted as answered")
	local calmWas = Prefs.calmFlash()
	for _, name in { "Calm", "GotIt" } do
		for _, d in card:GetDescendants() do
			if d.Name == name and d:IsA("GuiButton") then
				signalFor(d, "Activated"):Fire()
				break
			end
		end
	end
	assert(not look(), "Got it didn't close the warning")
	assert(not Kit.launchHold(), "the other pop-ups still wait after Got it")
	local Server = emu.require(game:GetService("ServerScriptService").Server.Prefs)
	local kept = Server.merge(nil, { ui = Prefs.get() })
	player:SetAttribute("UiPrefs", serde.encode("json", Server.clean(kept).ui))
	Prefs.load()
	assert(Prefs.get().flashHide and Prefs.calmFlash() ~= calmWas, "the answer wasn't kept with the account")
	FlashWarning.start(ctx)
	assert(not look(), "the warning came back on the next visit")
	Prefs.reset()
	FlashWarning.start(ctx)
	assert(not look(), "Reset settings brought the warning back")
end

print("recapcards: one at a time")
