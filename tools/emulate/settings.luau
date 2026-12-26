--!nocheck
-- Menu > Settings on its own: pictures for render.mjs, and a test of every switch (about 10 s):
--   lune run tools/emulate/settings.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/empty.json build/settings-laptop.png build/settings-laptop-gui.json  (SIZE as below)
--
-- Writes build/settings-<name>-gui.json: laptop (1280x800), tall (1280x2300: the whole tab at
-- once), phone, phone-2, phone-3 (844x390, scrolled down), help and help-phone, swap and reset (the questions after Link and Reset settings), and tall-es, tall-pt.
-- Then it turns every setting the other way, keeps what the client sends with the server's own code
-- (server/Prefs), clears the client and "rejoins": every setting must come back as it was left.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, Vector3, CFrame = roblox.Instance, roblox.Vector2, roblox.Vector3, roblox.CFrame

-- Buttons keep their own Activated signal, so a press can be fired (as tools/emulate/levelup).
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
			-- (Handlers run in any order: the press's own may destroy the button before its bounce,
			-- UIMotion, reads it. Roblox lets a destroyed button be read; Lune doesn't.)
			local ok, err = pcall(fn, ...)
			if not ok and not string.find(tostring(err), "Instance has been destroyed", 1, true) then
				error(err, 0)
			end
		end
	end
	signals[key] = s
	return s
end
pcall(roblox.implementProperty, "GuiButton", "Activated", function(inst)
	return signalFor(inst, "Activated")
end)
pcall(roblox.implementMethod, "Instance", "GetDebugId", function(inst)
	local id = inst:GetAttribute("__dbg")
	if not id then
		id = tostring(math.random(1, 1e9))
		inst:SetAttribute("__dbg", id)
	end
	return id
end)
local function signal()
	local s = {}
	function s:Connect()
		return { Connected = true, Disconnect = function() end }
	end
	function s:Once()
		return s:Connect()
	end
	function s:Wait() end
	return s
end
pcall(roblox.implementProperty, "Player", "CharacterRemoving", signal)
pcall(roblox.implementProperty, "UserInputService", "TouchPinch", signal)
pcall(roblox.implementProperty, "Player", "AncestryChanged", signal)
pcall(roblox.implementMethod, "Workspace", "GetPartBoundsInBox", function(ws)
	local out = {}
	for _, d in ws:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and pcall(function()
			return d.Position
		end) then
			table.insert(out, d)
		end
	end
	return out
end)
local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink", "Homes" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart", "Prefs", "LevelPicture" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = game:GetService("ReplicatedStorage")
local RS = game:GetService("ReplicatedStorage")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local SH = RS.Shared
local store = emu.require(SH.Game.store)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player

local bad = 0
local function problem(msg)
	bad += 1
	print(`PROBLEM {msg}`)
end
-- What the client sends to be kept.
local sent = {}
roblox.implementMethod("RemoteEvent", "FireServer", function(remote, payload)
	if remote.Name == "Prefs" then
		-- (Over the wire, as Roblox sends it: a copy as it stands now.)
		table.insert(sent, serde.decode("json", serde.encode("json", payload)))
	end
end)
pcall(roblox.implementMethod, "HttpService", "JSONDecode", function(_, s)
	return serde.decode("json", s)
end)
pcall(roblox.implementMethod, "HttpService", "JSONEncode", function(_, v)
	return serde.encode("json", v)
end)
local cam = Instance.new("Camera")
cam.ViewportSize = Vector2.new(1280, 800)
game.Workspace.CurrentCamera = cam
local char = Instance.new("Model")
local head = Instance.new("Part")
head.Name = "Head"
head.Parent = char
char.Parent = game.Workspace
player.Character = char

local Prefs = emu.require(client.Prefs)
local Mixer = emu.require(client.Sounds.Mixer)
local Detail = emu.require(client.Detail)
local Motion = emu.require(client.Motion)
local Lang = emu.require(client.Lang)
local Menu = emu.require(client.Menu)
local ServerPrefs = emu.require(game:GetService("ServerScriptService"):FindFirstChild("Prefs", true))

-- Before the saved settings arrive: a tip seen and a sound changed send nothing yet, and go on top
-- of what was saved once it's in (they used to send every default along, over the saved ones).
Prefs.seeTip("first-drive")
Mixer.set({ music = { volume = 0.9 } })
for _ = 1, 3 do
	Emu.resumeWaits()
end
if #sent > 0 then
	problem(`{#sent} changes sent before the saved settings arrived`)
end
local kept = ServerPrefs.clean({ on = false, music = { on = true, volume = 0.2 }, effects = 0.4, ui = { graphics = "saver", fps = true, tips = { "gems" } } })
local function join()
	player:SetAttribute("SoundPrefs", serde.encode("json", kept))
	Mixer.load()
	player:SetAttribute("UiPrefs", serde.encode("json", kept.ui))
	Prefs.load()
	for _ = 1, 3 do
		Emu.resumeWaits()
	end
end
local function keep()
	for _ = 1, 3 do
		Emu.resumeWaits()
	end
	for _, raw in sent do
		kept = ServerPrefs.merge(kept, raw)
	end
	table.clear(sent)
end
join()
keep()
if kept.on ~= false or kept.effects ~= 0.4 or kept.music.volume ~= 0.9 or kept.ui.graphics ~= "saver" or not kept.ui.fps or #kept.ui.tips ~= 2 then
	problem(`early changes were not laid over the saved settings: {serde.encode("json", kept)}`)
end
if Mixer.master.Volume ~= 0 or not Mixer.muted() then
	problem("still muted from last time, but the sound is on")
end
kept = ServerPrefs.clean(nil)
join()

local root
local function open(w, h, scroll, which)
	cam.ViewportSize = Vector2.new(w, h)
	if root then
		root.Parent:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "Root"
	gui.Parent = player.PlayerGui
	-- (As client/Hud.fit lays it out.)
	local sc = math.clamp(math.min(w / 1280, h / 800), 0.66, 1)
	root = Instance.new("Frame")
	root.Name = "Hud"
	root.BackgroundTransparency = 1
	root.Size = roblox.UDim2.fromOffset(w / sc, h / sc)
	root.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale = sc
	scale.Parent = root
	pcall(function()
		root.AbsoluteSize = Vector2.new(w, h)
	end)
	Menu.open({ gui = root, close = function() end, toast = function() end, open = function() end })
	Emu.resumeWaits()
	local tab = root:FindFirstChild(which or "settings", true)
	signalFor(tab:FindFirstChild("Face") or tab, "Activated"):Fire()
	Emu.resumeWaits()
	if scroll then
		root:FindFirstChild("List", true).CanvasPosition = Vector2.new(0, scroll)
	end
	return gui
end
local function shot(name, w, h, scroll, which)
	local gui = open(w, h, scroll, which)
	Lang.sweep(gui)
	fs.writeFile(`build/settings-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, w, h), bubbles = {} }))
end
fs.writeFile("build/empty.json", serde.encode("json", { parts = {} }))
shot("laptop", 1280, 800)
shot("phone", 844, 390)
shot("phone-2", 844, 390, 340)
shot("phone-3", 844, 390, 680)
-- The Help tab (how karts steer is there).
shot("help", 1280, 800, nil, "help")
shot("help-phone", 844, 390, 60, "help")
-- The question after Link.
do
	local gui = open(1280, 800, 660)
	root:FindFirstChild("WebCode", true).Text = "ABCD2345"
	for _, d in root:FindFirstChild("WebCode", true).Parent.Parent:GetDescendants() do
		if d:IsA("TextButton") then
			signalFor(d, "Activated"):Fire()
		end
	end
	local ask = root:FindFirstChild("Confirm", true)
	if not ask or ask:FindFirstChild("DontAsk", true).Visible then
		problem("Link doesn't ask first every time")
	end
	fs.writeFile("build/settings-swap-gui.json", serde.encode("json", { nodes = Gui.dump(gui, 1280, 800), bubbles = {} }))
end
local function press(name)
	local at = root:FindFirstChild(name, true)
	signalFor(if at:IsA("TextButton") then at else at:FindFirstChildWhichIsA("TextButton", true), "Activated"):Fire()
end
do
	local gui = open(844, 390, 680)
	press("Reset")
	local ask = root:FindFirstChild("Confirm", true)
	if not ask or ask:FindFirstChild("DontAsk", true).Visible then
		problem("Reset doesn't ask first every time")
	end
	fs.writeFile("build/settings-reset-gui.json", serde.encode("json", { nodes = Gui.dump(gui, 844, 390), bubbles = {} }))
end
for _, id in { "es", "pt" } do
	Lang.set(id)
	shot(`tall-{id}`, 1280, 2300)
end
Lang.set("en")
-- With titles earned (one picked), and the sound off.
for i, t in { { "AuraName", "Halo", "#ffe27a" }, { "HubTitle", "Snowball Champ", "#9fe8ff" }, { "BossTitle", "Boss Slayer", "#ff8a80" } } do
	local g = Instance.new("BillboardGui")
	g.Name = t[1]
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = t[2]
	l.Font = roblox.Enum.Font.LuckiestGuy
	l.TextColor3 = roblox.Color3.fromHex(t[3])
	l.Parent = g
	g.Parent = head
end
Prefs.set({ title = "HubTitle" })
Mixer.mute(true)
shot("tall-titles", 1280, 2300)
Mixer.mute(false)
Prefs.set({ title = "all" })
head:ClearAllChildren()
shot("tall", 1280, 2300)
keep()

-- Every switch the other way.
local function row(text)
	for _, d in root:GetDescendants() do
		if d:IsA("TextLabel") and d.Text == text and d.Parent.Parent and d.Parent:FindFirstChildWhichIsA("TextButton") then
			return d.Parent
		end
	end
	return nil
end
local function flip(text)
	local r = row(text)
	if not r then
		problem(`no row "{text}"`)
		return
	end
	-- (The row's last button: a sound row has its slider first.)
	local b
	for _, c in r:GetChildren() do
		if c:IsA("TextButton") then
			b = c
		end
	end
	signalFor(b, "Activated"):Fire()
	Emu.resumeWaits()
end
local function state()
	local u, m = Prefs.get(), Mixer.settings()
	local out = {}
	for _, v in { m.on, m.music.on, m.effectsOn, m.town.on, m.music.volume, m.effects, m.town.volume, u.graphics, u.fps, u.auraFx, u.title, u.reduceMotion, u.calmFlash, u.chases, u.raceAsks, u.otherAuras, u.askSell, u.askLeave, u.lang } do
		table.insert(out, tostring(v))
	end
	return table.concat(out, " ")
end
local fresh = state()
for _, name in { "Music", "Effects", "Town sounds", "All sound", "Other players' auras", "FPS counter", "Aura glow", "Titles over your head", "Reduce motion", "Reduce flashing", "Race requests", "Police chases", "Ask before selling a car", "Ask before leaving Rusty's" } do
	local was = state()
	flip(name)
	if state() == was then
		problem(`"{name}" changed nothing`)
	end
end
for _, g in { "master", "music", "effects", "town" } do
	if Mixer[g].Volume ~= 0 then
		problem(`{g} still sounds with its switch off`)
	end
end
if player:GetAttribute("ReduceMotion") ~= true or not Motion.reduced() or not Motion.calmFlash() then
	problem("Reduce motion / flashing didn't reach the game")
end
if player:GetAttribute("HeadTitle") ~= "none" or player:GetAttribute("AuraFx") ~= false then
	problem("titles / aura didn't reach the game")
end
local saver = root:FindFirstChild("saver", true)
signalFor(saver, "Activated"):Fire()
if not Detail.low() or game:GetService("Lighting").GlobalShadows ~= false then
	problem("Saver doesn't draw less")
end
signalFor(root:FindFirstChild("pt", true), "Activated"):Fire()
keep()
local left = state()
-- Another session in between, then back.
local saved = kept
kept = ServerPrefs.clean(nil)
join()
if state() == left then
	problem("a fresh account has the other one's settings")
end
kept = ServerPrefs.clean(serde.decode("json", serde.encode("json", saved)))
join()
print(`fresh:  {fresh}`)
print(`left:   {left}`)
print(`rejoin: {state()}`)
if state() ~= left then
	problem("a rejoin changed the settings")
end
if Mixer.master.Volume ~= 0 then
	problem("muted, but loud after a rejoin")
end
-- Reset settings: everything back to a fresh account's, once they say yes; the tips seen, the
-- language and the places found stay.
Prefs.seeTip("gems")
kept.found = { "sewer" }
open(1280, 800)
press("Reset")
if state() ~= left then
	problem("Reset didn't wait for a yes")
end
press("Ok")
keep()
if state() ~= (string.gsub(fresh, "%S+$", "pt")) then
	problem(`Reset left {state()}`)
end
if not Prefs.seen("gems") or kept.found[1] ~= "sewer" then
	problem("Reset took more than the settings")
end
if ServerPrefs.clean(kept).ui.fps or kept.on ~= true then
	problem("Reset wasn't kept")
end
Lang.set("en")
-- Reduce motion off here wins over the device's own setting; Auto goes back to full detail.
Prefs.set({ reduceMotion = false, graphics = "auto" })
if player:GetAttribute("ReduceMotion") ~= false or Motion.reduced() then
	problem("Reduce motion off didn't turn it off")
end
if Detail.low() then
	problem("Auto still draws less")
end
print(if bad == 0 then "settings: every one works and is kept" else `settings: {bad} problems`)
process.exit(if bad == 0 then 0 else 1)
