--!nocheck
-- Opens another screen's scene (the Daily Spin's shop) while driving fast, and checks the car's
-- camera lets go at once: one last frame of it left its wide, fast view on the shop, which drew the
-- wheel half its size (Kegan, 2026-12-28). Then checks the spin never opens itself over a drive, a
-- race or a chase.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/spincamera.luau build/place.rbxl

local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

pcall(roblox.implementMethod, "Workspace", "Raycast", function()
	return nil
end)
pcall(roblox.implementMethod, "Humanoid", "Move", function() end)
pcall(roblox.implementMethod, "UserInputService", "GetFocusedTextBox", function()
	return nil
end)

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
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
local steps = {}
Emu.onBind = function(_, name, _, fn)
	steps[name] = fn
end

local players = game:GetService("Players")
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
player.Parent = players
players.LocalPlayer = player
local character = Instance.new("Model")
local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.CFrame = CFrame.new(0, 3, 0)
root.AssemblyLinearVelocity = Vector3.new(0, 0, -70)
root.Position = Vector3.new(0, 3, 0)
root.Parent = character
local humanoid = Instance.new("Humanoid")
humanoid.Health = 100
humanoid.Parent = character
local car = Instance.new("Model")
car.Name = "Car"
car.Parent = character
character.Parent = game.Workspace
player.Character = character
player:SetAttribute("Driving", true)

local TownCamera = emu.require(client.TownCamera)
local paused = false
TownCamera.isWalking = function()
	return true
end
TownCamera.isPaused = function()
	return paused
end
TownCamera.controls = function()
	return nil
end

TownCamera.follow = function() end

local CarDrive = emu.require(client.CarDrive)
Emu.frameTag = "drive"
CarDrive.start(function()
	return false
end)

-- Its physics step, run by hand (the emulator keeps what connects to a frame event).
local physics = nil
for _, c in Emu.frames do
	if c.tag == "drive" then
		physics = c.fn
	end
end

local cam = game.Workspace.CurrentCamera
cam.FieldOfView = 70
-- Drive flat out until the speed view has opened up.
physics(1 / 60)
assert(CarDrive.isActive(), "the car isn't being driven")
for _ = 1, 120 do
	CarDrive.setSpeed(70)
	steps.CarDrive(1 / 60)
end
assert(cam.FieldOfView > 75, `the speed view never opened: {cam.FieldOfView}`)
print(`  driving flat out: view {string.format("%.1f", cam.FieldOfView)} degrees`)
-- Another screen takes the camera between two frames: the car's step still runs once more before
-- physics lets go of the car.
paused = true
cam.FieldOfView = 40
local at = CFrame.new(-30000, 30, 12000)
cam.CFrame = at
steps.CarDrive(1 / 60)
assert(math.abs(cam.FieldOfView - 40) < 0.01, `the car's camera left its view on the other screen: {cam.FieldOfView}`)
assert((cam.CFrame.Position - at.Position).Magnitude < 0.01, "the car's camera moved the other screen's view")
print("spincamera: the car lets go of the camera at once")

-- And nothing opens by itself over that drive (or a race, or a chase), only once it's over.
local DailySpin = emu.require(client.Popups.DailySpin)
local RaceLock = emu.require(client.RaceLock)
local function moving(speed)
	root.AssemblyLinearVelocity = Vector3.new(0, 0, -speed)
end
assert(DailySpin.occupied(), "a car at speed counts as free")
moving(0)
assert(not DailySpin.occupied(), "a stopped car counts as busy")
for _, name in { "Racing", "Wanted", "InDerby", "TaxiJob", "JobKind", "HeistStars", "MineRide" } do
	player:SetAttribute(name, if name == "Racing" then true else 2)
	assert(DailySpin.occupied(), `{name} counts as free`)
	player:SetAttribute(name, nil)
end
RaceLock.set("trial", function() end)
assert(DailySpin.occupied(), "a time trial counts as free")
RaceLock.set("trial", nil)
local opened = false
DailySpin.whenFree("test", function()
	opened = true
end)
assert(not opened, "it opened in a car that had only just stopped")
player:SetAttribute("Driving", nil)
moving(16)
assert(not DailySpin.occupied(), "a walk counts as busy")
DailySpin.whenFree("foot", function()
	opened = true
end)
assert(opened, "it didn't open for somebody on foot")
print("spincamera: the spin waits for the drive, race or chase to end")
