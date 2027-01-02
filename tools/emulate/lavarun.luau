--!nocheck
-- A whole Lava Run on the player's own screen (client/Eruption), without Roblox: down for a wave, the
-- grid, 3 2 1 GO, down the road with the plate counting, home; then one stood still, caught by the lava;
-- and somebody stood in its way who isn't running. Fails if a step errs or goes missing.
--   lune run tools/emulate/lavarun.luau build/place.rbxl
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, Vector2, CFrame, UDim2 = roblox.Instance, roblox.Vector3, roblox.Vector2, roblox.CFrame, roblox.UDim2
local Emu = require("./roblox")
pcall(roblox.implementMethod, "ParticleEmitter", "Emit", function() end)
local sent = {}
pcall(roblox.implementMethod, "RemoteEvent", "FireServer", function(_, ...)
	table.insert(sent, { ... })
end)
local emu = Emu.load(process.args[1])
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart", "LevelPicture", "LavaRun" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = RS
local S = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local player = Instance.new("Player")
player.UserId = 1
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player:SetAttribute("OnIsland", true)
player:SetAttribute("Driving", true)
Emu.fakeMeshPacks(emu)
Emu.lavaPictures(emu)
local E = emu.require(RS.Shared.Eruption)
local Client = emu.require(S.Eruption)
local SandKit = emu.require(S.SandKit)
local CarDrive = emu.require(S.CarDrive)
local RaceLock = emu.require(S.RaceLock)
local Cards = emu.require(S.Popups.LavaCards)
local Show = emu.require(S.EruptionShow)
local cam = Instance.new("Camera")
cam.ViewportSize = Vector2.new(1280, 720)
game.Workspace.CurrentCamera = cam
local gui = Instance.new("ScreenGui")
gui.Parent = player.PlayerGui
local hud = Instance.new("Frame")
hud.Size = UDim2.fromOffset(1280, 720)
hud.Parent = gui
SandKit.hud = function()
	return hud
end
local said = {}
SandKit.toast = function(t)
	table.insert(said, t)
end
local moved = 0
SandKit.move = function()
	moved += 1
	return true
end
local root = Instance.new("Part")
SandKit.body = function()
	return root, root, nil
end
local speed, placed, home = 0, 0, nil
CarDrive.speed = function()
	return speed
end
CarDrive.setSpeed = function(v)
	speed = v
end
CarDrive.place = function()
	placed += 1
end
Cards.home = function(e)
	home = e
end
pcall(roblox.implementMethod, "Workspace", "Raycast", function()
	return nil
end)
local unix = 1798304400 - 30
Client._clock(function()
	return unix
end)
Client._build()
Show.build(game.Workspace)
Client._wire(remotes.LavaRun)
local function pill()
	local f = hud:FindFirstChild("LavaPill")
	return f and f.Left.Text, f and f:FindFirstChild("Right") and f.Right.Text
end
local bad = {}
local function want(ok, what)
	if not ok then
		table.insert(bad, what)
	end
end
local at = -9
local function step(dt)
	unix += dt
	local x, y, z = E.at(at)
	root.CFrame = CFrame.new(x, y + 2, z)
	cam.CFrame = CFrame.new(x, y + 12, z)
	Client.step(dt)
end
local function count(op)
	local n = 0
	for _, s in sent do
		n += if s[1] == op then 1 else 0
	end
	return n
end
Client._event({ op = "down", go = unix + 30 })
for _ = 1, 30 do
	step(0.05)
end
want(pill() == "Next wave" and select(2, pill()) == "0:29", `the wait says "{pill()}" {select(2, pill())}`)
unix = 1798304400 - 5
Client._event({ op = "grid", go = 1798304400, slot = 1 })
want(CarDrive.held and CarDrive.medium == E.MEDIUM and RaceLock.active() and placed == 1, "not held on the grid")
-- (Round in front of the car first, looking back at the rim; the chase view's again two seconds before GO.)
local back, late, jump, last = 0, 0, 0, nil
while unix < 1798304400 + 0.1 do
	step(0.05)
	local cf = CarDrive.showCam
	if cf and CarDrive.showBlend > 0 then
		back += 1
		late += if unix > 1798304400 - 1.9 then 1 else 0
		jump = math.max(jump, if last then (cf.Position - last).Magnitude else 0)
		last = cf.Position
	end
end
want(back > 40 and late == 0 and CarDrive.showCam == nil and CarDrive.showBlend == 0, `the look back: {back} frames, {late} of them too late`)
want(jump < 3.5, `the look back jumps {jump} studs in a frame`)
want(not CarDrive.held, "still held after GO")
local leads = 0
while at < E.FINISH + 8 and unix < 1798304400 + 70 do
	at += 37 * 0.05
	step(0.05)
	leads += if pill() == "Lava behind" then 1 else 0
end
want(count("pass") == #E.GATES, `{count("pass")} of {#E.GATES} gates told`)
want(count("caught") == 0, "caught at 37 studs a second")
-- The ash: thick by now, and gone again once the road's clear.
local Ash, DayNight = emu.require(S.EruptionAsh), emu.require(S.DayNight)
want(DayNight.ash == 1, `the ash is {DayNight.ash} in mid eruption`)
want(Ash.amount(1798304400 - 1) == 0 and Ash.amount(1798304400 + E.OVER) == 0, "ash outside an eruption")
-- Down in a cave it goes, its colour too, and it's back outside; off the island it's gone.
local mid, was = 1798304400 + 60, emu.require(S.EruptionAsh) and DayNight.indoor
local function pass(from, secs, near)
	for i = 1, secs * 10 do
		Ash.step(from + i / 10, near)
	end
end
pass(mid, 4, true)
want(DayNight.ash == 1, "no ash outside")
DayNight.indoor = {}
pass(mid + 4, 1, true)
want(DayNight.ash > 0 and DayNight.ash < 1, "the ash went out at once indoors")
pass(mid + 5, 4, true)
want(DayNight.ash == 0, `ash indoors: {DayNight.ash}`)
DayNight.indoor = was
pass(mid + 9, 4, true)
want(DayNight.ash == 1, "the ash didn't come back outside")
pass(mid + 13, 4, false)
want(DayNight.ash == 0, "ash off the island")
want(leads > 500, "no plate on the way down")
Client._event({ op = "home", lead = 1200, medal = 2, coins = 15000, gems = 0, first = false, out = true, best = 1200, beat = true, week = 1 })
want(not RaceLock.active() and CarDrive.medium == nil and pill() == nil, "not let go at the end")
-- Stood still, the next wave.
at = -9
unix = 1798304400 + 115
Client._event({ op = "grid", go = 1798304400 + 120, slot = 2 })
while unix < 1798304400 + 130 and count("caught") == 0 do
	step(0.05)
end
want(count("caught") == 1, "the lava went by a car stood still")
for _ = 1, 20 do
	step(0.05)
end
want(count("caught") == 1, "caught more than once")
Client._event({ op = "caught", go = 1798304400 + 240 })
step(0.25)
want(pill() == "Next wave", "not down for the next one")
Client._event({ op = "quit" })
want(pill() == nil, "the plate's still up")
-- And not running, in its way.
at = 40
for _ = 1, 10 do
	step(0.05)
end
want(count("hot") == 1, `told it's hot {count("hot")} times`)
player:SetAttribute("Driving", false)
unix += 3
step(0.05)
want(moved == 1, "on foot, left in the lava")
want(string.find(table.concat(said, "\n"), "Too hot!") ~= nil, "nobody said why")
for _, b in bad do
	print("PROBLEM", b)
end
print(if #bad == 0 then "lava run: ok" else `lava run: {#bad} problems`)
process.exit(if #bad == 0 then 0 else 1)
