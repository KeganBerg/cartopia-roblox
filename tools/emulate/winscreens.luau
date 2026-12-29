--!nocheck
-- The end of a race as it plays: the finish shots (shared/FinishFilm) and the win screen
-- (client/WinScreen) over them: a real race driven through client/DragStrip (win, loss, rich: every
-- prize at once), a kart race on autopilot (client/KartRun), or a lap race's result with the car on a
-- plain slab (client/LapRun).
--
--   CASE=win|loss|ghost|rich|lap|laploss|kart|kartloss SIZE=1280x800|844x390 [VENUE=docks] [FPS=60] [AT=0.8,1.6,3,6] lune run tools/emulate/winscreens.luau build/place.rbxl
--
-- writes build/win-<case>-<size>.json: the street (`parts`), the cars (`actors`, each a list of
-- parts) and a list of frames ({ t, cam, at = each actor's place, gui }), t in seconds since the
-- finish line. AT= keeps only those moments. For render.mjs (FRAME=<n> in its scene).

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
pcall(roblox.implementMethod, "ParticleEmitter", "Emit", function() end)
local Instance, Vector2, UDim2 = roblox.Instance, roblox.Vector2, roblox.UDim2
local Emu = require("./roblox")
local Gui = require("./gui")

local CASE = process.env.CASE or "win"
local W, H = string.match(process.env.SIZE or "1280x800", "(%d+)x(%d+)")
W, H = tonumber(W), tonumber(H)
local FPS = tonumber(process.env.FPS or "60")
local AT = nil
if process.env.AT then
	AT = {}
	for n in string.gmatch(process.env.AT, "[%d.]+") do
		table.insert(AT, tonumber(n))
	end
end

local signals = {}
for _, pair in { { "GuiButton", "Activated" }, { "GuiObject", "InputBegan" }, { "UserInputService", "InputBegan" }, { "UserInputService", "InputEnded" } } do
	pcall(roblox.implementProperty, pair[1], pair[2], function()
		return { Connect = function(_, fn)
			table.insert(signals, fn)
			return { Disconnect = function() end, Connected = true }
		end, Once = function() end, Wait = function() end }
	end)
end
local steps = {}
Emu.onBind = function(_, name, _, fn)
	steps[name] = fn
end
Emu.onUnbind = function(_, name)
	steps[name] = nil
end

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart", "LevelPicture", "LapRace" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = RS
local player = Instance.new("Player")
player.Name = "Player1"
local pg = Instance.new("PlayerGui")
pg.Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local cam = Instance.new("Camera")
cam.ViewportSize = Vector2.new(W, H)
game.Workspace.CurrentCamera = cam
if fs.isFile("build/icons/list.json") then
	emu.require(RS.Shared.IconImages).sheet = 1
end
local Builder = emu.require(RS.Shared.Models.Builder)
Builder.previewMeshes = true
local data = emu.require(RS.Shared.Game.data)
local lib = Instance.new("Folder")
lib.Name = "ModelLibrary"
lib:SetAttribute("Ready", true)
for _, kind in { "Cars", "Buildings", "Stripes" } do
	local f = Instance.new("Folder")
	f.Name = kind
	f.Parent = lib
end
for _, id in { "pip", "civic", "bug", "scatto" } do
	local m = Builder.build(id, roblox.Color3.fromHex("#e53935"))
	if m then
		m.Name = id
		m.Parent = lib.Cars
	else
		print("no model for", id)
	end
end
for _, def in data.BUILDINGS do
	local ok, m = pcall(function()
		local name = Builder.buildingName(def.id, 1)
		return name and Builder.build(name)
	end)
	if ok and m then
		m.Name = def.id
		m.Parent = lib.Buildings
	end
end
lib.Parent = RS

local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Remote = emu.require(Client.Remote)
local DragRace = emu.require(RS.Shared.DragRace)
local WinScreen = emu.require(Client.WinScreen)
local DragStrip = emu.require(Client.DragStrip)
WinScreen.previewAt = 0

local gui = Instance.new("ScreenGui")
gui.Name = "Cartopia"
gui.Parent = pg
local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
local root = Instance.new("Frame")
root.Name = "Root"
root.BackgroundTransparency = 1
root.Size = UDim2.fromOffset(math.ceil(W / sc), math.ceil(H / sc))
local us = Instance.new("UIScale")
us.Scale = sc
us.Parent = root
root.Parent = gui

-- What's drawn: a model as an actor (its parts about its own middle) and everything else.
local parts, actors, models = {}, {}, {}
local function still(root, skip)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 and not (skip and d:IsDescendantOf(skip)) then
			table.insert(parts, Gui.partOf(d))
		end
	end
end
local function actor(m)
	table.insert(models, m)
	local list = {}
	local cf = m:GetPivot()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local was = d.CFrame
			d.CFrame = cf:ToObjectSpace(was)
			table.insert(list, Gui.partOf(d))
			d.CFrame = was
		end
	end
	table.insert(actors, list)
end
local frames, stagedAt = {}, nil
local LAST = if AT then AT[#AT] else tonumber(process.env.LAST or "7.5")
-- One moment, t seconds after the line: moves the win screen on, and keeps the picture if asked for.
-- step: seconds between calls. Returns whether that was the last one.
local function film(t, screenGui, step)
	local s = WinScreen.previewed
	if s then
		stagedAt = stagedAt or t
		s:set(math.min(t - stagedAt, s.length + 0.01))
	end
	local take = if AT then false else math.floor(t * FPS + 0.01) ~= math.floor((t - step) * FPS + 0.01)
	for _, a in AT or {} do
		take = take or math.abs(a - t) <= step / 2
	end
	if take then
		local at = {}
		for i, m in models do
			at[i] = { m:GetPivot():GetComponents() }
			if m.Parent == nil or (m:GetAttribute("Aside") or 0) > 0.5 then
				at[i][2] -= 900 -- (faded out of the camera's way)
			end
		end
		local c = game.Workspace.CurrentCamera
		local p, l = c.CFrame.Position, c.CFrame.Position + c.CFrame.LookVector * 40
		table.insert(frames, {
			t = t,
			cam = { from = { p.X, p.Y, p.Z }, at = { l.X, l.Y, l.Z }, fov = c.FieldOfView, near = 1, far = 6000 },
			at = if #at > 0 then at else nil,
			gui = { nodes = Gui.dump(screenGui, W, H), bubbles = {} },
		})
	end
	return t >= LAST
end
local function save()
	print(`{CASE}: win screen {stagedAt} s after the line, {#parts} parts, {#frames} frames`)
	fs.writeFile(`build/win-{CASE}-{W}x{H}.json`, serde.encode("json", { parts = parts, actors = if #actors > 0 then actors else nil, frames = frames }))
end
local ctx = { gui = root, open = function() end, toast = function() end }

-- The smaller result cards (WinScreen.reveal), over a plain sky.
local CARDS = {
	night = function()
		emu.require(Client.AfterDarkRace)._card({ op = "won", ix = 1, ms = 61240, rival = 63870, coins = 1500, xp = 40, rep = 30 })
	end,
	nightloss = function()
		emu.require(Client.AfterDarkRace)._card({ op = "lost", ix = 1, ms = 66240, rival = 63870 })
	end,
	drift = function()
		emu.require(Client.AfterDarkBattle)._card({ op = "won", owl = 1, pts = 12840, target = 9000, coins = 900, xp = 30, rep = 25 })
	end,
	story = function()
		emu.require(Client.StoryRace)._card(true, "jett1", 58200, 61400)
	end,
	trial = function()
		local rows = { { place = 1, name = "Rosa", ms = 81200 }, { place = 2, name = "You", ms = 83450, me = true }, { place = 3, name = "Mika", ms = 85010 } }
		emu.require(Client.Trials)._card({ route = emu.require(RS.Shared.TrialRoutes).LIST[1].id, ms = 83450, best = 83450, pb = true, place = 2, server = rows, all = rows })
	end,
	derby = function()
		emu.require(Client.Derby).showResult({ won = true, place = 1, wrecks = 3, order = { { name = "You", number = 27, color = "#1e88e5", wrecks = 3 }, { name = "Mad Molly", number = 13, color = "#8e24aa", wrecks = 2 }, { name = "Rivet Rhonda", number = 44, color = "#1e88e5", wrecks = 1 } }, pay = { coins = 1200, xp = 40, gems = 3 } })
	end,
	licence = function()
		local L = emu.require(Client.LicenceRun)
		L.setCtx(ctx)
		L._result({ n = 1, pass = true, time = 21.4, par = 25, chapter = "Chapter 1" })
	end,
	licencefail = function()
		local L = emu.require(Client.LicenceRun)
		L.setCtx(ctx)
		L._result({ n = 1, pass = false, par = 25, why = "Too slow: beat the par time" })
	end,
	island = function()
		emu.require(Client.Popups.IslandRace)._result(ctx, { id = emu.require(RS.Shared.IslandRaces).LIST[1].id, ms = 71320, medal = "silver", pb = true, best = 71320, missed = 0 }, function() end, function() end)
	end,
}
if CARDS[CASE] then
	CARDS[CASE]()
	assert(WinScreen.previewed, "the card didn't open in lines")
	for _, d in root:GetDescendants() do
		if d:IsA("UIScale") and d ~= us and d.Scale < 0.95 then
			d.Scale = 1 -- (the card's own pop: tweens don't run here)
		end
	end
	table.insert(parts, { shape = "Block", size = { 900, 1, 900 }, cf = { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, color = "8d969e", material = "Asphalt", transparency = 0 })
	cam.CFrame = roblox.CFrame.lookAt(roblox.Vector3.new(0, 20, 0), roblox.Vector3.new(0, 20, -40))
	for i = 0, 60 * 20 do
		if film(i / 60, gui, 1 / 60) then
			break
		end
	end
	save()
	return
end

if string.sub(CASE, 1, 4) == "kart" then
	local KartRun = emu.require(Client.KartRun)
	local field = {}
	for i, c in { { "Vortex", "civic", "#1e88e5" }, { "Dash", "pip", "#fdd835" }, { "Bolt", "bug", "#43a047" }, { "Rosa", "scatto", "#8e24aa" }, { "Turbo Tim", "civic", "#fb8c00" }, { "You", "pip", "#e53935" } } do
		field[i] = { name = c[1], model = c[2], color = c[3], pi = if CASE == "kart" then 300 else 520, ai = i < 6, skill = 0.5 + i * 0.05 }
	end
	field[6].pi, field[6].ai = if CASE == "kart" then 520 else 420, false
	Remote.meshesForRacers = function() end
	Remote.race = function()
		return true, { coins = 2400, xp = 35, trophies = if CASE == "kart" then 1 else 0 }
	end
	KartRun.run(ctx, { kind = "blast", track = 0, field = field, seed = 5, rules = {}, prize = 2400, title = "Bumper Blast" }, function() end, function() end)
	KartRun.autopilot = true
	local circuit = game.Workspace:FindFirstChild("KartCircuit", true)
	local karts = circuit:FindFirstChild("KartRace", true)
	still(circuit, karts)
	for _, m in karts:GetChildren() do
		if m:IsA("Model") then
			actor(m)
		end
	end
	local dt = 1 / 60
	local over = nil
	for i = 1, 60 * 200 do
		steps.KartRun(dt)
		Emu.resumeWaits()
		if not over and pg.Race:FindFirstChild("HeroSkip", true) then
			over = i
		end
		if over and film((i - over) * dt, pg.Race, dt) then
			break
		end
	end
	save()
	return
elseif string.sub(CASE, 1, 3) == "lap" then
	local LapRun = emu.require(Client.LapRun)
	local CarDrive = emu.require(Client.CarDrive)
	-- (Its layout reads on-screen sizes the emulator does not keep.)
	emu.require(Client.RacewayHud).layout = function() end
	pcall(roblox.implementMethod, "WorldRoot", "Raycast", function() end)
	local HRP = Instance.new("Part")
	HRP.Name = "HumanoidRootPart"
	HRP.CFrame = roblox.CFrame.new(0, 503, 0) * roblox.CFrame.Angles(0, 0.4, 0)
	local char = Instance.new("Model")
	HRP.Parent = char
	char.Parent = game.Workspace
	player.Character = char
	local car = Builder.build("pip", roblox.Color3.fromHex("#e53935"))
	car:ScaleTo(0.8)
	car:PivotTo(roblox.CFrame.new(0, 500, 0) * roblox.CFrame.Angles(0, 0.4 + math.pi, 0))
	actor(car)
	table.insert(parts, { shape = "Block", size = { 900, 1, 900 }, cf = { 0, 499.5, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, color = "8d969e", material = "Asphalt", transparency = 0 })
	local field = {}
	for i, n in { "Rosa", "Mika", "Dash" } do
		field[i] = { name = n, model = "civic", color = "#1e88e5", pi = 400, pace = 1.2, slot = i, rival = i == 1 }
	end
	local first = CASE == "lap"
	LapRun.run(ctx, { lap = { track = "hub", laps = 1, me = 4, field = field, seed = 3, myPi = 420 }, rival = { name = "Rosa", prize = 1800, pi = 455 } }, { model = "pip", color = "#e53935" }, function() end, nil)
	local places = { { name = "Rosa", time = 63.2, rival = true, color = "#1e88e5" }, { name = "Mika", time = 64.92, color = "#fdd835" }, { name = "Dash", time = 71.02, color = "#43a047" } }
	table.insert(places, if first then 1 else 4, { name = "You", me = true, time = if first then 61.48 else 74.4, color = "#e53935" })
	local Podium = emu.require(Client.Podium)
	Podium.show = function(_, _, _, _, done)
		done()
		return function() end
	end
	local current = LapRun._current()
	current.event({ op = "done", result = { won = first, place = if first then 1 else 4, places = places, coins = if first then 1800 else 0, xp = if first then 40 else 10, trophies = if first then 3 else 0, stars = if first then 3 else nil } })
	for i = 1, 60 * 20 do
		for _, f in table.clone(Emu.frames) do
			if f.on then
				local ok, err = pcall(f.fn, 1 / 60)
				if not ok and i == 1 then
					print(err)
				end
			end
		end
		cam.CFrame = CarDrive.showCam or cam.CFrame
		cam.FieldOfView = 70
		if film(i / 60, pg.LapWin, 1 / 60) then
			break
		end
	end
	save()
	return
end

local won = CASE ~= "loss"
local rivalPi = if won then 470 else 560
local spec = { myPi = tonumber(process.env.PI or "520"), seed = 7, track = 400, ghost = if CASE == "ghost" then tonumber(process.env.GHOST or "5.5") else nil, rival = { pi = rivalPi, shift = 0.7 } }
local rival = { name = "Rosa", carName = "Civic", model = "civic", color = "#1e88e5", pi = rivalPi, shift = 0.7 }
local race
local realNew = DragRace.new
DragRace.new = function(s)
	race = realNew(s)
	return race
end
Remote.meshesForRacers = function() end
Remote.race = function(op)
	assert(op == "finish")
	local r = race
	local res = { won = r.me.finished < (r.them.finished or math.huge), myTime = r.me.finished, theirTime = r.them.finished, launch = "PERFECT LAUNCH", perfect = 3, shifts = 4, top = r.top, coins = if won then 1250 else 0, xp = if won then 35 else 8, bucks = 0, trophies = if won then 2 else 0 }
	if CASE == "rich" then
		res.stars, res.bucks, res.paint = 2, 15, data.PAINTS[5].color
		res.mastery = { model = "pip", tier = 1, xp = 250, classes = {}, first = {} }
	end
	return true, res
end
local extras = nil
if CASE == "rich" then
	extras = {
		quote = function()
			return "Fine. You win this one, but I want a rematch!"
		end,
		buttons = function()
			return { { text = "Back", kind = "garage" }, { text = "↻ Rematch   🪙 12,500" } }
		end,
	}
end
DragStrip.run(ctx, { spec = spec, rival = rival, mode = "quick", venue = { id = process.env.VENUE or "main", name = "Main Street", icon = "🏁" } }, { model = process.env.CAR or "pip", color = "#e53935" }, function() end, extras)

-- The street, once; the cars, as they stand on the line.
local strip = game.Workspace:FindFirstChild("DragStrip")
local cars = strip:FindFirstChild("RaceCars", true)
still(strip, cars)
for _, m in cars:GetChildren() do
	if m:IsA("Model") then
		actor(m)
	end
end

local held, t0, n = false, nil, 0
local dt = 1 / 60
while n < 60 * 60 do
	n += 1
	steps.DragStrip(dt)
	Emu.resumeWaits()
	-- A good driver.
	if not race.held and not race.me.launched and race.tick > 40 and race.tick < DragRace.GO_TICK then
		DragRace.input(race, "down")
		held = true
	elseif held and race.tick >= DragRace.GO_TICK then
		DragRace.input(race, "up")
		held = false
	elseif race.me.launched and race.me.rpm >= 0.93 then
		DragRace.input(race, "down")
	end
	if race.me.finished and not t0 then
		t0 = n
	end
	if t0 and film((n - t0) * dt, pg.Race, dt) then
		break
	end
end
save()
