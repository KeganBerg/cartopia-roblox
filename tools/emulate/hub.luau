--!nocheck
-- Draws the shared world's hub plaza (server/World + shared/HubPlaza, and the clients' Hall of Fame
-- and roadside, client/WorldLife) and writes parts and cameras for tools/emulate/render.mjs:
--
--   lune run tools/emulate/hub.luau build/place.rbxl
--
-- writes build/hub.json and build/hub-{above,walk,fountain,arch}-cam.json.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Vector3 = roblox.Vector3
local CFrame, Vector2, UDim2, Enum = roblox.CFrame, roblox.Vector2, roblox.UDim2, roblox.Enum

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
local Builder = emu.require(RS.Shared.Models.Builder)
if process.env.NO_MESHES == nil then
	Emu.fakeMeshPacks(emu)
	Builder.loadMeshes(1)
end

-- SEASON=winter (etc.) previews another season than the catalog's.
if process.env.SEASON then
	emu.require(RS.Shared.Models.Catalog).SEASON = process.env.SEASON
end
TownView.sharedGround = true
local world = World.build(game.Workspace, TownView.MEADOW, function(p)
	TownView.groundTexture(p, "meadow", Vector3.new(80, 0, 80))
end, TownView.GRASS)

-- Car Soccer's ball (server/Soccer adds it in the game).
emu.require(RS.Shared.SoccerField).ball(world)

-- The top-car stages' backdrops as client/HubShow fills them (sample rows; the cars themselves
-- are drawn on the clients).
-- render.mjs draws one label a part: show each line of a board on its own see-through strip.
local function strips(info)
	local gui = info:FindFirstChildOfClass("SurfaceGui")
	gui.Enabled = false
	for _, l in gui:GetChildren() do
		local h = l.Size.Y.Scale * info.Size.Y
		local strip = roblox.Instance.new("Part")
		strip.Size = Vector3.new(info.Size.X * l.Size.X.Scale, h, 0.1)
		strip.CFrame = info.CFrame * CFrame.new(0, info.Size.Y / 2 - (l.Position.Y.Scale * info.Size.Y + h / 2), 0.3)
		strip.Transparency = 1
		strip.Parent = info.Parent
		local g = roblox.Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Back
		g.CanvasSize = Vector2.new(gui.CanvasSize.X * l.Size.X.Scale, gui.CanvasSize.Y * l.Size.Y.Scale)
		g.Parent = strip
		local c = l:Clone()
		c.Size = UDim2.fromScale(1, 1)
		c.Position = UDim2.new()
		c.Parent = g
	end
end
for name, row in { ShowStage = { "Nebula GT", "PI 912", "owned by Kbergy" }, ServerStage = { "Thunder Coupe", "PI 655", "owned by Player1" } } do
	local gui = world.Hub.Plaza[name].Info:FindFirstChildOfClass("SurfaceGui")
	gui.Car.Text, gui.Pi.Text, gui.Owner.Text = row[1], row[2], row[3]
	strips(world.Hub.Plaza[name].Info)
	strips(world.Hub.Plaza[name].BackOut)
end
for _, d in world:GetDescendants() do
	if d:IsA("BasePart") and (d.Name == "BackSign" or d.Name == "BackBoard") then
		strips(d)
	end
end

local player = roblox.Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players

local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local WorldLife = emu.require(Client.WorldLife)
pcall(Builder.useLibrary, 1)
local step = WorldLife.attach(world)
step(0.1, Vector3.new(0, 60, 300), nil)
-- Motor Row's show cars, wash car and booth car (client/MotorRow), a few frames in.
local MotorRowClient = emu.require(Client.MotorRow)
local MotorRowLayout = emu.require(RS.Shared.MotorRow)
MotorRowClient.start()
if MotorRowClient.step then
	for _ = 1, 20 do
		MotorRowClient.step(0.25, Vector3.new(MotorRowLayout.CX, 20, MotorRowLayout.CZ))
	end
end

-- The hub's Crate Carousel (client/TownSquare, at shared/TownSquare.hubCrates since 2026-12-10).
emu.require(Client.TownSquare).preview(emu.require(RS.Shared.TownSquare).hubCrates(), game.Workspace, 1.2)

-- FORTS=1: the snowball fight's forts on the lawn, as server/HubEvents puts them up.
if process.env.FORTS then
	emu.require(RS.Shared.HubEvents).buildForts(world.Hub, 0.5, emu.require(RS.Shared.Models.Catalog).SEASON)
end

-- A stand-in avatar (5 studs tall, Roblox's usual size) in front of a bench by the round path, and
-- a camera as Roblox's on-foot camera starts (TownCamera: 14 studs back, FOV 60): writes
-- build/hub-player-cam.json, to check the hub's props against a player.
local avatarAt
for _, seat in world.Hub.Plaza:GetDescendants() do
	if seat.Name == "BenchSlat" then
		local b = seat.Parent
		local cf = seat.CFrame
		local foot = (cf * CFrame.new(1.5, 0, -4)).Position
		local top = cf.Position.Y - seat.Size.Y / 2 - (b:FindFirstChild("BenchLeg").Size.Y)
		avatarAt = { pos = Vector3.new(foot.X, top, foot.Z), face = cf }
		break
	end
end
if avatarAt then
	local y = avatarAt.pos.Y
	local base = CFrame.new(avatarAt.pos) * (avatarAt.face - avatarAt.face.Position)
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
	local eye = avatarAt.pos + Vector3.new(0, 4.5, 0)
	local back = (base * CFrame.new(0, 0, -1)).Position - avatarAt.pos -- away from the bench
	local camFrom = eye + (back.Unit * 13 + Vector3.new(0, 5, 0))
	fs.writeFile("build/hub-player-cam.json", serde.encode("json", { from = { camFrom.X, camFrom.Y, camFrom.Z }, at = { eye.X, eye.Y, eye.Z }, fov = 60, far = 12000 }))
	print(`hub: stand-in avatar at {avatarAt.pos}, floor {y}`)
end

local parts, n = {}, 0
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and (d.Transparency < 1 or d:FindFirstChildOfClass("SurfaceGui")) then
		local p = d.CFrame.Position
		if math.abs(p.X) < 1000 and math.abs(p.Z) < 1000 then
			table.insert(parts, Gui.partOf(d))
			if math.abs(p.X) < 170 and math.abs(p.Z) < 170 then
				n += 1
			end
		end
	end
end
fs.writeFile("build/hub.json", serde.encode("json", { parts = parts }))
print(`hub: {n} parts on the square, {#parts} drawn`)
local function cam(name, from, at, fov)
	fs.writeFile(`build/hub-{name}-cam.json`, serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = fov, far = 12000 }))
end
-- Like Kegan's screenshot: high over a corner of the square.
cam("above", Vector3.new(220, 170, 280), Vector3.new(0, 0, 0), 50)
-- Straight down over the whole hub cell (the square and the four corner areas, out to the ring road).
cam("top", Vector3.new(0, 1700, 1), Vector3.new(0, 0, 0), 50)
-- Walking in from the south road, under the arch.
cam("walk", Vector3.new(8, 12, 220), Vector3.new(0, 18, 60), 70)
-- On foot by the fountain, a player's eye height.
cam("eye", Vector3.new(0, 6, 110), Vector3.new(0, 8, 0), 70)
cam("fountain", Vector3.new(45, 16, 70), Vector3.new(0, 12, 0), 70)
cam("arch", Vector3.new(50, 30, -250), Vector3.new(0, 30, -150), 70)
-- Car Soccer: from the hub side, and low on the pitch.
cam("soccer", Vector3.new(230, 120, -140), Vector3.new(380, 0, -380), 60)
cam("soccer-low", Vector3.new(300, 14, -320), Vector3.new(460, 10, -400), 70)
cam("soccer-park", Vector3.new(560, 110, 40), Vector3.new(380, 0, -250), 60)
cam("soccer-stand", Vector3.new(380, 12, -150), Vector3.new(380, 6, -300), 60)
-- The stalls, the centrepiece and the show stage.
cam("stalls", Vector3.new(80, 14, -10), Vector3.new(124, 10, 54), 70)
cam("tree", Vector3.new(15, 16, -80), Vector3.new(54, 20, -124), 70)
cam("stage", Vector3.new(20, 12, 90), Vector3.new(54, 12, 124), 70)
cam("stage-server", Vector3.new(-20, 12, -90), Vector3.new(-54, 12, -124), 70)
-- Close up: a lamp, benches and string lights; the Hall of Fame's podium.
cam("bench", Vector3.new(90, 12, 30), Vector3.new(96, 14, 80), 70)
cam("fame", Vector3.new(60, 18, 60), Vector3.new(125, 22, 125), 70)
-- The stunt park (shared/StuntPark) off the -x, +z corner: from over the hub, along the Kicker's
-- lane, at the loop, and the board from the square.
cam("stunt-above", Vector3.new(-20, 260, 60), Vector3.new(-380, 0, 380), 55)
cam("stunt-kicker", Vector3.new(-230, 22, 252), Vector3.new(-420, 6, 240), 70)
cam("stunt-loop", Vector3.new(-320, 30, 460), Vector3.new(-400, 24, 520), 70)
cam("stunt-board", Vector3.new(-90, 18, 90), Vector3.new(-176, 28, 176), 60)
-- Where a goal's Go drops you in your car (shared/Places.spot), from just behind the car.
do
	local Places = emu.require(RS.Shared.Places)
	for _, id in { "stuntpark", "soccer", "trial" } do
		local sp = Places.spot(id)
		local at = Vector3.new(sp.x, sp.y, sp.z)
		local way = Vector3.new(sp.dx, 0, sp.dz)
		cam(`go-{id}`, at - way * 30 + Vector3.new(0, 12, 0), at + way * 90 + Vector3.new(0, 5, 0), 70)
	end
end
-- The Lucky Roll machine (shared/RollMachine) in the -x, +z stall slot: from the path, and close.
cam("roll", Vector3.new(-30, 14, 90), Vector3.new(-54, 12, 124), 70)
cam("roll-close", Vector3.new(-42, 9, 104), Vector3.new(-54, 13, 124), 70)
-- The Crate Carousel (client/TownSquare) in the -x side's +z stall slot: from the path, and close.
cam("crates", Vector3.new(-80, 16, 20), Vector3.new(-124, 10, 54), 70)
cam("crates-close", Vector3.new(-100, 8, 40), Vector3.new(-124, 12, 54), 70)
-- The Trading Post (shared/TradingPost) in the -x side stall slot: from the path, and close.
cam("trade", Vector3.new(-90, 16, -30), Vector3.new(-124, 11, -54), 70)
cam("trade-close", Vector3.new(-100, 10, -42), Vector3.new(-124, 12, -54), 70)
-- Motor Row (shared/MotorRow) on the -x road: from over the hub, driving out to it, from its car
-- park, and each shop up close (cameras in its own frame: x along its front, -z out to the road).
do
	local F = MotorRowLayout.frame()
	local function W(x, y, z)
		return F:PointToWorldSpace(Vector3.new(x, y, z))
	end
	cam("motor-above", W(-140, 120, -260), W(0, 0, -40), 55)
	cam("motor-road", Vector3.new(-170, 9, -8), Vector3.new(-420, 6, -12), 70)
	cam("motor-path", W(0, 14, -171), W(0, 10, 0), 70)
	cam("motor-showroom", W(0, 16, -90), W(0, 14, 30), 70)
	cam("motor-inside", W(0, 9, 3), W(0, 6, 70), 75)
	cam("motor-wash", W(-55, 12, -105), W(-80, 12, -40), 70)
	cam("motor-paint", W(70, 12, -100), W(81, 12, -15), 70)
end
-- The hub events (shared/HubEvents): the Meet Lot, the Grand Prix's START arch and grid, the forts.
cam("event-lot-above", Vector3.new(150, 200, 150), Vector3.new(380, 0, 380), 55)
cam("event-lot-low", Vector3.new(230, 16, 230), Vector3.new(380, 10, 380), 70)
cam("event-lot-bays", Vector3.new(420, 30, 280), Vector3.new(370, 4, 400), 70)
cam("event-lot-map", Vector3.new(190, 520, 281), Vector3.new(190, 0, 280), 60)
cam("event-lot-road", Vector3.new(-12, 9, 380), Vector3.new(300, 4, 380), 70)
cam("event-lot-join", Vector3.new(-30, 40, 440), Vector3.new(30, 0, 380), 60)
cam("event-lot-corner", Vector3.new(140, 8, 140), Vector3.new(300, 5, 300), 70)
cam("event-lot-ends", Vector3.new(200, 60, 140), Vector3.new(240, 0, 240), 60)
cam("event-arch", Vector3.new(30, 18, -170), Vector3.new(0, 24, -322), 70)
cam("event-arch-out", Vector3.new(-40, 22, -422), Vector3.new(0, 24, -322), 70)
cam("event-forts", Vector3.new(100, 40, 100), Vector3.new(0, 4, 0), 60)
print("cameras written")
