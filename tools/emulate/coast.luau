--!nocheck
-- Coast to Coast's screens: the line, driving, a pit stop, the result, the prize cards and the Race
-- menu's page, on a laptop and a phone on its side. For render.mjs:
--   lune run tools/emulate/coast.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/coast.json build/coast-<case>-<size>.png build/coast-<case>-<size>-gui.json
-- CASES=race,pit and SIZE=laptop|phone narrow it.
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

local RS = game:GetService("ReplicatedStorage")
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink", "Kart", "Duel" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "LevelPicture", "CoastRace", "HubEvent", "Trial", "Raceway" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = RS
_G.serverTimeNow = function()
	return 1798550000
end
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local C = emu.require(RS.Shared.CoastRace)
local board = Instance.new("StringValue")
board.Name = "CoastBoard"
board.Value = serde.encode("json", { { name = "SnowEagle", score = 3600000 - 561230 }, { name = "kbergy", score = 3600000 - 588010 }, { name = "Mia_Racer_2014_the_Fast", score = 3600000 - 633000 }, { name = "Dune", score = 3600000 - 710020 } })
board.Parent = remotes
local Ui = emu.require(client.Ui)
local store = emu.require(RS.Shared.Game.store)
local player = Instance.new("Player")
player.Name = "kbergy"
player.UserId = 1
pcall(function()
	player.DisplayName = "kbergy"
end)
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
player:SetAttribute("CoastMedals", "3,0,2,0")
player:SetAttribute("CoastBests", "561230,0,640000,0")
store.useGame.setState({ level = 22, cars = { { uid = "a", model = "muscle", color = "#2a6cf0", upgrades = { engine = 2, turbo = 2, tires = 2, weight = 2 } } }, raceCar = "a" })

local Hud = emu.require(client.CoastHud)
local Popup = emu.require(client.Popups.Coast)
local WinScreen = emu.require(client.WinScreen)
WinScreen.previewAt = 30
local f = C.forecastOf(0)
local DRIVERS = { { "Rosa", "#ff4d4d" }, { "Dex", "#2ecc71" }, { "YOU", "#2a6cf0" }, { "Otis", "#ffb520" }, { "Juno", "#b06cff" }, { "Mia_Racer_2014", "#ffffff" }, { "Frankie", "#35d0ff" }, { "Big Lou", "#202020" } }
local function field(me, ms)
	local all = {}
	for i, d in DRIVERS do
		table.insert(all, { place = i, name = d[1], color = Color3.fromHex(d[2]), gap = if i == 1 then "" else `+{string.format("%.1f", (i - 1) * 2.3)}`, me = d[1] == "YOU", s = 50000 - i * 900, ms = if ms and i <= 5 then 561230 + i * 2310 else nil })
	end
	return all, me
end
local function racing(root, touch, W, H)
	local hud = Hud.new(root, f, touch, function() end)
	hud:race()
	hud:boost(0.62)
	hud:order(field(3))
	hud:show(3, 27180, 284.6)
	hud:speed(214, 260)
	-- (LEAVE RACE as client/GetIn places it, for the room it takes.)
	return hud
end
local CASES = {
	line = function(ctx, touch)
		local hud = Hud.new(ctx.gui, f, touch, function() end)
		hud:line()
		hud:tick(17)
	end,
	count = function(ctx, touch)
		local hud = Hud.new(ctx.gui, f, touch, function() end)
		hud:line()
		hud:tick(3)
	end,
	race = function(ctx, touch)
		racing(ctx.gui, touch)
	end,
	pit = function(ctx, touch)
		local hud = racing(ctx.gui, touch)
		hud:pit(2, "wet")
		hud:mark(0.4)
	end,
	pitok = function(ctx, touch)
		local hud = racing(ctx.gui, touch)
		hud:pit(2, "wet")
		hud:mark(0.55)
		hud:judged(true)
	end,
	result = function(ctx)
		Popup.finish({ parent = ctx.gui, size = Vector2.new(ctx.gui.Size.X.Offset, ctx.gui.Size.Y.Offset), result = { ms = 568160, place = 3, medal = "silver", coins = 3000, pb = true, pi = 80 }, all = (field(3, true)), again = function() end, close = function() end })
	end,
	resultgold = function(ctx)
		Popup.finish({ parent = ctx.gui, size = Vector2.new(ctx.gui.Size.X.Offset, ctx.gui.Size.Y.Offset), result = { ms = 541160, place = 1, medal = "gold", coins = 6000, pb = true, firstGold = true, pi = 80 }, all = (field(3, true)), again = function() end, close = function() end })
	end,
	gold = function(ctx)
		Popup._firstGold(ctx, function() end)
	end,
	allgold = function(ctx)
		Popup._allGold(ctx, function() end)
	end,
	week = function(ctx)
		Popup._weekly(ctx, { place = 1, coins = 10000, gems = 150 }, function() end)
	end,
	menu = function(ctx)
		emu.require(client.RaceMenu).open(ctx, "coast")
	end,
	tracks = function(ctx)
		emu.require(client.RaceMenu).open(ctx, "tracks")
	end,
	weekpage = function(ctx)
		emu.require(client.RaceMenu).open(ctx, "week")
	end,
}
local SIZES = { laptop = { 1366, 768 }, phone = { 844, 390 } }
-- DRIVE=1: a whole race run through client/CoastRace, as fast as it goes, with the server's side of it
-- played here: every checkpoint, two pit stops, the finish.
if process.env.DRIVE then
	pcall(roblox.implementMethod, "WorldRoot", "Raycast", function()
		return nil
	end)
	pcall(roblox.implementMethod, "Workspace", "Raycast", function()
		return nil
	end)
	local now = 1798550000
	_G.serverTimeNow = function()
		return now
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "Cartopia"
	gui.Parent = player.PlayerGui
	local cam = Instance.new("Camera")
	cam.ViewportSize = Vector2.new(1366, 768)
	game.Workspace.CurrentCamera = cam
	local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(1366, 768), Parent = gui })
	local character = Instance.new("Model")
	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Size = roblox.Vector3.new(2, 2, 1)
	hrp.Parent = character
	local hum = Instance.new("Humanoid")
	hum.Parent = character
	character.Parent = game.Workspace
	player.Character = character
	local Race = emu.require(client.CoastRace)
	local said = {}
	Popup.start({ gui = root, open = function() end, close = function() end, toast = function(s)
		table.insert(said, s)
	end })
	local Drive = emu.require(client.CarDrive)
	local v = 0
	Drive.speed = function()
		return v
	end
	Drive.engine = function()
		return { boost = v > 100, model = "muscle" }
	end
	Drive.place = function(cf)
		hrp.CFrame = cf
	end
	local R = emu.require(RS.Shared.RivalDriver)
	local week = 0
	local bots = {}
	local Phantom = nil
	for g = 2, 8 do
		table.insert(bots, { grid = g, name = `Driver {g}`, model = "muscle", color = "#ff4d4d", secs = 560 + g * 12, seed = g })
	end
	local fired = { pass = 0 }
	Race._remote({ FireServer = function(_, op, a)
		fired[op] = (fired[op] or 0) + 1
		if op == "pass" then
			Race._event({ op = "cp", i = a })
		elseif op == "tap" then
			Race._event({ op = "pitdone", k = 1, ok = true, till = now + 3 })
		end
	end })
	Race._event({ op = "line", goAt = now + 6, grid = 1, week = week, pi = 80, humans = { { id = 1, name = "kbergy", grid = 1 } }, bots = bots })
	local run = Race._current()
	assert(run, "no race")
	local s = C.slot(1)
	local dt = 1 / 20
	local pitted, worst = {}, 0
	for i = 1, 20 * 620 do
		now += dt
		local t = now - run.goAt
		v = 0
		if t > 0 and not Drive.held then
			v = 120
			for k, p in C.PITS do
				if not pitted[k] and s > p.s - 60 and s < p.s then
					v = 40
				end
			end
			s += v * dt
		end
		local right = 0
		for k, p in C.PITS do
			if math.abs(s - p.s) < 12 and not pitted[k] then
				right = C.PIT_SIDE
				if Drive.held and not run.pit then
					pitted[k] = true
					Race._event({ op = "pit", k = k, at = now })
				end
			end
		end
		local x, y, z, dx, dz = C.at(s, right)
		hrp.CFrame = roblox.CFrame.lookAt(roblox.Vector3.new(x, y + 3, z), roblox.Vector3.new(x + dx, y + 3, z + dz))
		local c0 = os.clock()
		run.step(dt)
		worst = math.max(worst, os.clock() - c0)
		if run.pit and not run.pit.till and now - run.pit.at > 1.6 then
			run.hud.onTap()
		end
		if i % (20 * 60) == 0 then
			print(string.format("t %.0f s %.0f at %s tank %.2f tyre %s pit %s place %s passed %d grip %s", t, run.s, C.miles(run.s), run.tank / C.TANK, run.tyre, tostring(run.pit ~= nil), root.CoastTop.Card.Face.POSITION.Pair.Big.Text, run.passed, tostring(Drive.raceGrip)))
		end
		if run.passed >= #C.checkpoints() then
			break
		end
	end
	print("passes", fired.pass, "of", #C.checkpoints(), "taps", fired.tap, "worst step ms", worst * 1000)
	Race._event({ op = "stage", i = 6, coins = 1000 })
	Race._event({ op = "done", ms = 561000, place = 2, medal = "gold", coins = 4000, finish = 4000, pb = true, firstGold = false, allGold = false, golds = 1, pi = 80 })
	run.step(dt)
	print("said", table.concat(said, " | "))
	run.stop()
	assert(Race._current() == nil and not Drive.held and not Drive.noBoost and Drive.raceGrip == nil)
	print("bare", root:GetAttribute("BareRace"), "left", #root:GetChildren())
	return
end
for case, fn in CASES do
	if process.env.CASES and not table.find(string.split(process.env.CASES, ","), case) then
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
		Ui.new("Frame", { Name = "Town", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#4d6a78"), BorderSizePixel = 0, Parent = gui })
		local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = root })
		pcall(function()
			root.AbsoluteSize = Vector2.new(W, H)
		end)
		local ok, err = pcall(fn, { gui = root, open = function() end, toast = function() end, close = function() end }, name == "phone")
		if not ok then
			print(`{case} {name}: {err}`)
		end
		if string.sub(case, 1, 6) ~= "result" then
			Emu.resumeWaits()
		end
		fs.writeFile(`build/coast-{case}-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
		gui:Destroy()
		if string.sub(case, 1, 6) ~= "result" then
			Emu.resumeWaits()
		end
	end
end
fs.writeFile("build/coast.json", serde.encode("json", { parts = {} }))
print("ok")
