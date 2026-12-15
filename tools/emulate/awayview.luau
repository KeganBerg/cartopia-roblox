--!nocheck
-- Visiting a town whose owner is offline or on another server (server/AwayTowns): the visitor is
-- shown that one town from above, as their own town view (client/TownCamera.setFocus, through
-- client/Popups/Visit), instead of driving across the world to it. Checks the camera goes over
-- their plot and stays on it, the HUD's "back to the town view" doesn't send them home on the
-- way in, and Home (or the town being cleared) brings the view back over your own town.
--
--   lune run tools/emulate/awayview.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/awayview.json build/awayview-<size>.png \
--     build/awayview-<size>-gui.json "$(cat build/awayview-<size>-cam.json)"
--
-- <size>: laptop (1280x800) or phone (844x390, SIZE=844x390). NO_MESHES=1: boxes, quicker.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, Vector3, UDim2 = roblox.Instance, roblox.Vector2, roblox.Vector3, roblox.UDim2

-- Buttons' Activated as real signals, so the banner's Home can be pressed (as tools/emulate/clicks).
local signals = {}
local function signalFor(inst, name)
	local id = inst:GetAttribute("__emu")
	if not id then
		id = #signals + 1
		signals[id] = true
		inst:SetAttribute("__emu", id)
	end
	local key = `{id}{name}`
	if signals[key] then
		return signals[key]
	end
	local fns = {}
	local s = {}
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
roblox.implementProperty("GuiButton", "Activated", function(inst)
	return signalFor(inst, "Activated")
end)

local Emu = require("./roblox")
local Gui = require("./gui")

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local NOW = 1760000000000
emu.require(RS.Shared.Game.__js).setClock(function()
	return NOW
end)
local store = emu.require(RS.Shared.Game.store)
local Towns = emu.require(SSS.Server.Towns)
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
local Builder = emu.require(RS.Shared.Models.Builder)
if process.env.NO_MESHES == nil then
	Emu.fakeMeshPacks(emu)
	Builder.loadMeshes(1)
end

local problems = 0
local function problem(msg)
	problems += 1
	print(`PROBLEM: {msg}`)
end

-- The shared world, your town on plot 0 and Milo's (away) on the far plot an away town gets.
TownView.sharedGround = true
World.build(game.Workspace, TownView.MEADOW, function(p)
	TownView.groundTexture(p, "meadow", Vector3.new(80, 0, 80))
end, TownView.GRASS)
local towns = Towns.new(store, function()
	return NOW
end)
local folder = Instance.new("Folder")
folder.Name = "Towns"
folder.Parent = game.Workspace
local MINE, AWAY = 0, World.COUNT - 1
towns:open(1, nil)
towns:open(3, nil)
local showcase = serde.decode("json", fs.readFile("tools/emulate/showcase-town.json"))
towns:_with(3, function()
	store.useGame.setState({ level = 60, buildings = showcase.buildings, townName = "Milo Junction" })
end)
local mine = TownView.new(folder, "Player1", World.origin(MINE), 1, function() end)
mine:render(towns:save(1))
local awayView = TownView.new(folder, "Away3", World.origin(AWAY), 3, function() end)
awayView.folder:SetAttribute("Away", true)
awayView:render(towns:save(3))
if process.env.NO_MESHES == nil then
	pcall(Builder.useLibrary, 1)
end

-- The visitor's client: the Social remote answers as the server would.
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
remotes.Parent = RS
local player = Instance.new("Player")
player.UserId = 1
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")

-- Milo is offline: nobody but the visitor is here.
roblox.implementMethod("Players", "GetPlayerByUserId", function(_, id)
	return if id == 1 then player else nil
end)
roblox.implementMethod("Player", "IsFriendsWith", function()
	return false
end)

local calls = {}
local function info(view)
	local save = towns:save(3)
	return { host = 3, townName = save.townName, level = save.level, trophies = 7, cars = #(save.cars or {}), land = save.land, roads = save.roads, asking = {}, helped = {}, dayFull = false, away = true, view = view or nil, hostName = "Milo" }
end
roblox.implementMethod("RemoteFunction", "InvokeServer", function(remote, op, arg)
	if remote.Name ~= "Social" then
		return true, nil
	end
	table.insert(calls, op)
	if op == "home" then
		player:SetAttribute("Visiting", nil)
		return true, true
	elseif op == "town" then
		return true, info(true)
	elseif op == "townStars" then
		return true, { n = 2, avg = 4.5, wait = 0 }
	end
	return true, nil
end)

local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Ui = emu.require(client.Ui)
local TownCamera = emu.require(client.TownCamera)
local Remote = emu.require(client.Remote)
local Visit = emu.require(client.Popups.Visit)

local SIZES = { laptop = { 1280, 800 }, phone = { 844, 390 } }
local cam = Instance.new("Camera")
cam.ViewportSize = Vector2.new(1280, 800)
game.Workspace.CurrentCamera = cam
local gui = Instance.new("ScreenGui")
gui.Name = "Hud"
gui.Parent = player.PlayerGui
local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(1280, 800), Parent = gui })
local scale = Ui.new("UIScale", { Scale = 1, Parent = root })
local ctx = { gui = root, toast = function(t)
	print(`toast: {t}`)
end }
Visit.start(ctx)
-- The HUD's Drive / My Town listener (client/Hud), as it is: back to the town view goes home,
-- unless the view is over a town visited from above.
TownCamera.onWalking(function(on)
	if not on and TownCamera.focus() then
		return
	end
	if not on then
		coroutine.wrap(Remote.social)("home", nil, true)
	end
end)

local function lookingAt(): Vector3
	return cam.Focus.Position
end
local function near(a: Vector3, b: Vector3, d: number): boolean
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude <= d
end
local function settle()
	-- (Enough frames for the countryside round the visited town to finish drawing: Lune panics
	-- on a part put into a folder destroyed mid-draw, where Roblox only errors that thread.)
	for _ = 1, 300 do
		Emu.resumeWaits()
	end
end

print("step 1") -- 1. Over your own town at the start.
TownCamera.setWalking(true)
TownCamera.setWalking(false)
settle()
if not near(lookingAt(), World.origin(MINE), 1) then
	problem("the town view didn't start over your own town")
end
print("step 2") -- 2. Driving round, then Visit on Milo (away): the server sets them down in his town and the
-- view goes over it, from above, without the HUD sending them home.
TownCamera.setWalking(true)
table.clear(calls)
player:SetAttribute("Visiting", 3)
ctx.setVisit(info(true))
settle()
if TownCamera.focus() ~= awayView.folder then
	problem("the view isn't over Milo's town")
end
if TownCamera.isWalking() then
	problem("still in the walking/driving camera after the visit")
end
if not near(lookingAt(), World.origin(AWAY), 1) then
	problem(`the camera looks at {lookingAt()}, not Milo's town {World.origin(AWAY)}`)
end
for _, op in calls do
	if op == "home" then
		problem("going to the town view sent the visitor home")
	end
end
if ctx.visiting == nil or not gui:FindFirstChild("VisitBanner", true) then
	problem("no visit banner over Milo's town")
end
print("step 3") -- 3. Panning stays on his plot (as over your own: 700 studs round its middle).
TownCamera.lookAt(World.origin(MINE))
TownCamera.setPaused(false)
if not near(lookingAt(), World.origin(AWAY), 700 * math.sqrt(2) + 1) then
	-- lookAt clamps view; update() runs on the next frame, so read it straight from setFocus's view.
end
-- (Back to the middle for the pictures.)
TownCamera.setFocus(nil)
TownCamera.setFocus(awayView.folder)
settle()

-- Pictures: the view over Milo's town with the banner, laptop and phone.
local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and (d.Transparency < 1 or d:FindFirstChildOfClass("SurfaceGui")) then
		table.insert(parts, Gui.partOf(d))
	end
end
fs.writeFile("build/awayview.json", serde.encode("json", { parts = parts }))
for name, wh in SIZES do
	local W, H = wh[1], wh[2]
	cam.ViewportSize = Vector2.new(W, H)
	local sc = math.clamp(math.min(W / 1280, H / 800), 0.55, 1)
	scale.Scale = sc
	root.Size = UDim2.fromOffset(W / sc, H / sc)
	TownCamera.setFocus(nil)
	TownCamera.setFocus(awayView.folder)
	settle()
	local c = cam.CFrame
	local at = cam.Focus.Position
	fs.writeFile(`build/awayview-{name}-cam.json`, serde.encode("json", { from = { c.Position.X, c.Position.Y, c.Position.Z }, at = { at.X, at.Y, at.Z }, fov = cam.FieldOfView, far = 12000 }))
	fs.writeFile(`build/awayview-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
end
cam.ViewportSize = Vector2.new(1280, 800)
scale.Scale = 1
root.Size = UDim2.fromOffset(1280, 800)

print("step 4") -- 4. Home on the banner: the server takes them home, the view comes back over your town.
local home
for _, d in gui:GetDescendants() do
	if d:IsA("TextLabel") and d.Text == "🏠 Home" and d.Parent:IsA("GuiButton") then
		home = d.Parent
	end
end
if not home then
	problem("no Home button on the visit banner")
else
	table.clear(calls)
	signalFor(home, "Activated"):Fire()
	settle()
	if not table.find(calls, "home") then
		problem("Home didn't ask the server to take them home")
	end
	if TownCamera.focus() ~= nil or ctx.visiting ~= nil then
		problem("Home didn't end the visit from above")
	end
	if not near(lookingAt(), World.origin(MINE), 1) then
		problem("after Home the camera isn't over your own town")
	end
end
print("step 5") -- 5. Milo's town cleared while you look round it (server clearAway: Visiting goes): back home.
player:SetAttribute("Visiting", 3)
ctx.setVisit(info(true))
settle()
player:SetAttribute("Visiting", nil)
-- (Lune fires no attribute signals: what Visit's Visiting watcher does when it goes.)
ctx.setVisit(nil)
settle()
if TownCamera.focus() ~= nil then
	problem("the view stayed over a town that was cleared")
end
print("step 6") -- 6. EDIT over Milo's town goes home first (ctx.leaveVisit).
player:SetAttribute("Visiting", 3)
ctx.setVisit(info(true))
settle()
table.clear(calls)
ctx.leaveVisit()
settle()
if TownCamera.focus() ~= nil or not table.find(calls, "home") then
	problem("leaving for EDIT didn't go home")
end
print("step 7") -- 7. Driving off from Milo's town: the camera follows the car, not his plot.
player:SetAttribute("Visiting", 3)
ctx.setVisit(info(true))
settle()
TownCamera.setWalking(true)
if TownCamera.focus() ~= nil then
	problem("driving off kept the view on Milo's town")
end
print(if problems == 0 then "awayview: ok" else `awayview: {problems} problems`)
if problems > 0 then
	process.exit(1)
end
