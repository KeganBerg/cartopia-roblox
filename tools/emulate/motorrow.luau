--!nocheck
-- Draws only Motor Row (shared/MotorRow, with client/MotorRow's show cars) for a quick preview,
-- and checks the show cars sit centred on their stands at every turn (hub.luau draws the whole hub
-- and takes far longer):
--
--   lune run tools/emulate/motorrow.luau build/place.rbxl
--
-- writes build/motorrow.json and build/motorrow-{name}-cam.json for render.mjs.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Builder = emu.require(RS.Shared.Models.Builder)
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)

local MotorRow = emu.require(RS.Shared.MotorRow)
local world = roblox.Instance.new("Model")
world.Name = "World"
world.Parent = game.Workspace
MotorRow.build(world, nil)

local player = roblox.Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players
pcall(Builder.useLibrary, 1)

local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local MotorRowClient = emu.require(Client.MotorRow)
MotorRowClient.start()
local eye = Vector3.new(-380, 20, -380)
for _ = 1, 4 do
	MotorRowClient.step(0.25, eye)
end

-- Each show car's middle against its stand's, over a full turn of the turntables.
local showroom = world.MotorRow.Showroom
local worst = 0
for _ = 1, 40 do
	MotorRowClient.step(0.5, eye)
	local i = 0
	for _, car in showroom:GetChildren() do
		if car.Name == "ShowCar" then
			i += 1
			local box = car:GetBoundingBox()
			local t = showroom[`Turntable{i}`]
			local d = Vector3.new(box.Position.X - t.CFrame.Position.X, 0, box.Position.Z - t.CFrame.Position.Z).Magnitude
			worst = math.max(worst, d)
			if process.env.DEBUG then
				print(i, car:GetPivot().Position, box.Position, t.CFrame.Position)
			end
		end
	end
end
assert(worst < 0.5, "a show car sits off its turntable's middle")
print(`motorrow: show cars at most {string.format("%.2f", worst)} studs off their turntables' middles`)
local hot = showroom:FindFirstChild("HotCar")
if hot then
	local box = hot:GetBoundingBox()
	local p = showroom.Podium
	local local_ = p.CFrame:PointToObjectSpace(box.Position)
	-- And how far its lowest point is over the ramp's top.
	local top = MotorRowClient.topOf(p)
	local low = math.huge
	for _, d in hot:GetDescendants() do
		if d:IsA("BasePart") then
			for _, c in { Vector3.new(1, 1, 1), Vector3.new(-1, 1, 1), Vector3.new(1, -1, 1), Vector3.new(1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, 1, -1), Vector3.new(1, -1, -1), Vector3.new(-1, -1, -1) } do
				low = math.min(low, top:PointToObjectSpace(d.CFrame:PointToWorldSpace(d.Size / 2 * c)).Y)
			end
		end
	end
	print(`motorrow: hot car {string.format("%.2f", math.abs(local_.X))} across, {string.format("%.2f", math.abs(local_.Z))} along the ramp's middle, {string.format("%.2f", low)} over it`)
	assert(math.abs(local_.X) < 0.5 and math.abs(local_.Z) < 0.5 and math.abs(low) < 0.2, "the hot car sits off its ramp")
end

-- A stand-in avatar (5 studs) behind the middle plate, looking at it from the door.
local plate = showroom.Plate2
local foot = plate.CFrame.Position + (plate.CFrame.LookVector * 0) + Vector3.new(0, 0, 0)
local F = MotorRow.frame()
local base = CFrame.new(Vector3.new(foot.X, showroom.Plinth.CFrame.Position.Y + showroom.Plinth.Size.Y / 2, foot.Z)) * (F - F.Position) * CFrame.new(3, 0, -3)
local function bodyPart(name, size, off, colour)
	local q = roblox.Instance.new("Part")
	q.Name = name
	q.Size = size
	q.CFrame = base * CFrame.new(off)
	q.Color = colour
	q.Anchored = true
	q.Parent = game.Workspace
end
local skin, shirt, legs = roblox.Color3.fromRGB(245, 205, 48), roblox.Color3.fromRGB(30, 30, 40), roblox.Color3.fromRGB(40, 60, 120)
bodyPart("AvatarLegL", Vector3.new(0.9, 2, 0.9), Vector3.new(-0.5, 1, 0), legs)
bodyPart("AvatarLegR", Vector3.new(0.9, 2, 0.9), Vector3.new(0.5, 1, 0), legs)
bodyPart("AvatarTorso", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0), shirt)
bodyPart("AvatarArmL", Vector3.new(0.9, 2, 0.9), Vector3.new(-1.45, 3, 0), skin)
bodyPart("AvatarArmR", Vector3.new(0.9, 2, 0.9), Vector3.new(1.45, 3, 0), skin)
bodyPart("AvatarHead", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 4.6, 0), skin)
-- Its head title, where shared/HeadTitles stacks the first line.
local HeadTitles = emu.require(RS.Shared.HeadTitles)
local tp = roblox.Instance.new("Part")
tp.Size = Vector3.new(HeadTitles.WIDTH, HeadTitles.HEIGHT, 0.1)
tp.CFrame = base * CFrame.new(0, 4.6 + HeadTitles.FIRST, 0) * CFrame.Angles(0, math.pi, 0)
tp.Transparency = 1
tp.Anchored = true
tp.Parent = game.Workspace
local g = roblox.Instance.new("SurfaceGui")
g.Face = roblox.Enum.NormalId.Back
g.Parent = tp
local t = roblox.Instance.new("TextLabel")
t.Size = roblox.UDim2.fromScale(1, 1)
t.BackgroundTransparency = 1
t.Text = "Flame Ring"
t.TextScaled = true
t.Font = roblox.Enum.Font.LuckiestGuy
t.TextColor3 = roblox.Color3.fromRGB(255, 120, 40)
t.Parent = g
print(`motorrow: plate top {string.format("%.1f", plate.CFrame.Position.Y + 1.4 - base.Position.Y)} studs over the floor, head title {string.format("%.1f", 4.6 + HeadTitles.FIRST)}`)

local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and (d.Transparency < 1 or d:FindFirstChildOfClass("SurfaceGui")) then
		table.insert(parts, Gui.partOf(d))
	end
end
fs.writeFile("build/motorrow.json", serde.encode("json", { parts = parts }))
local function cam(name, from, at, fov)
	fs.writeFile(`build/motorrow-{name}-cam.json`, serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = fov, far = 12000 }))
end
local W = function(x, y, z)
	return F:PointToWorldSpace(Vector3.new(x, y, z))
end
cam("front", W(0, 40, -150), W(0, 10, 0), 60)
cam("showroom", Vector3.new(-316, 16, -316), Vector3.new(-401, 14, -401), 70)
cam("inside", Vector3.new(-382, 9, -382), Vector3.new(-430, 6, -430), 75)
-- On foot behind the stand-in, as Roblox's camera starts (14 back, a little up).
local headAt = (base * CFrame.new(0, 4.5, 0)).Position
cam("player", (base * CFrame.new(0, 9.5, -13)).Position, headAt - (base.LookVector * 20), 60)
cam("wash", Vector3.new(-274, 12, -345), Vector3.new(-295, 12, -408), 70)
cam("paint", Vector3.new(-352, 12, -281), Vector3.new(-423, 12, -309), 70)
cam("ramp", W(34, 8, -52), W(0, 4, -52), 60)
cam("above", W(0, 120, -60), W(0, 0, 40), 60)
print(`motorrow: {#parts} parts`)
