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
for name, row in { ShowStage = { "Nebula GT", "PI 912", "owned by Kbergy" }, ServerStage = { "Thunder Coupe", "PI 655", "owned by Player1" } } do
	local gui = world.Hub.Plaza[name].Info:FindFirstChildOfClass("SurfaceGui")
	gui.Car.Text, gui.Pi.Text, gui.Owner.Text = row[1], row[2], row[3]
	-- render.mjs draws one label a part: show each line on its own see-through strip.
	local info = gui.Parent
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
MotorRowClient.start()
if MotorRowClient.step then
	for _ = 1, 20 do
		MotorRowClient.step(0.25, Vector3.new(-480, 20, -480))
	end
end

-- FORTS=1: the snowball fight's forts on the lawn, as server/HubEvents puts them up.
if process.env.FORTS then
	emu.require(RS.Shared.HubEvents).buildForts(world.Hub, 0.5, emu.require(RS.Shared.Models.Catalog).SEASON)
end

local parts, n = {}, 0
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and (d.Transparency < 1 or d:FindFirstChildOfClass("SurfaceGui")) then
		local p = d.CFrame.Position
		if math.abs(p.X) < 1000 and math.abs(p.Z) < 1000 then
			table.insert(parts, Gui.partOf(d))
			if math.abs(p.X) < 270 and math.abs(p.Z) < 270 then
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
cam("above", Vector3.new(330, 260, 420), Vector3.new(0, 0, 0), 50)
-- Walking in from the south road, under the arch.
cam("walk", Vector3.new(8, 12, 330), Vector3.new(0, 18, 120), 70)
cam("fountain", Vector3.new(70, 22, 110), Vector3.new(0, 20, 0), 70)
cam("arch", Vector3.new(60, 30, -360), Vector3.new(0, 30, -250), 70)
-- Car Soccer: from the hub side, and low on the pitch.
cam("soccer", Vector3.new(330, 120, -240), Vector3.new(480, 0, -480), 60)
cam("soccer-low", Vector3.new(400, 14, -420), Vector3.new(560, 10, -500), 70)
-- The stalls, the centrepiece and the show stage.
cam("stalls", Vector3.new(150, 18, -10), Vector3.new(215, 10, 50), 70)
cam("tree", Vector3.new(20, 20, -140), Vector3.new(62, 25, -214), 70)
cam("stage", Vector3.new(30, 14, 150), Vector3.new(62, 14, 208), 70)
cam("stage-server", Vector3.new(-30, 14, -150), Vector3.new(-62, 14, -208), 70)
-- Close up: a lamp, benches and string lights; the Hall of Fame's podium.
cam("bench", Vector3.new(150, 14, 60), Vector3.new(150, 16, 130), 70)
cam("fame", Vector3.new(95, 22, 95), Vector3.new(180, 26, 180), 70)
-- The stunt park (shared/StuntPark) off the -x, +z corner: from over the hub, along the Kicker's
-- lane, at the loop, and the board from the square.
cam("stunt-above", Vector3.new(-120, 260, 160), Vector3.new(-480, 0, 480), 55)
cam("stunt-kicker", Vector3.new(-330, 22, 352), Vector3.new(-520, 6, 340), 70)
cam("stunt-loop", Vector3.new(-420, 30, 560), Vector3.new(-500, 24, 620), 70)
cam("stunt-board", Vector3.new(-150, 18, 150), Vector3.new(-276, 28, 276), 60)
-- The Lucky Roll machine (shared/RollMachine) in the -x, +z stall slot: from the path, and close.
cam("roll", Vector3.new(-34, 16, 168), Vector3.new(-62, 12, 208), 70)
cam("roll-close", Vector3.new(-48, 9, 186), Vector3.new(-62, 13, 208), 70)
-- The Trading Post (shared/TradingPost) in the -x side stall slot: from the path, and close.
cam("trade", Vector3.new(-160, 20, -34), Vector3.new(-208, 11, -62), 70)
cam("trade-close", Vector3.new(-180, 10, -50), Vector3.new(-208, 12, -62), 70)
-- Motor Row (shared/MotorRow) off the -x, -z corner: from over the hub, down the path through the
-- gate, and each shop up close.
cam("motor-above", Vector3.new(-170, 190, -170), Vector3.new(-480, 0, -480), 55)
cam("motor-path", Vector3.new(-300, 12, -300), Vector3.new(-430, 12, -430), 70)
cam("motor-showroom", Vector3.new(-416, 16, -416), Vector3.new(-501, 14, -501), 70)
cam("motor-inside", Vector3.new(-482, 9, -482), Vector3.new(-530, 6, -530), 75)
cam("motor-wash", Vector3.new(-374, 12, -445), Vector3.new(-395, 12, -508), 70)
cam("motor-wash-in", Vector3.new(-381, 7, -494), Vector3.new(-423, 6, -537), 75)
cam("motor-paint", Vector3.new(-452, 12, -381), Vector3.new(-523, 12, -409), 70)
cam("motor-paint-in", Vector3.new(-505, 8, -391), Vector3.new(-544, 5, -430), 75)
-- The hub events (shared/HubEvents): the Meet Lot, the Grand Prix's START arch and grid, the forts.
cam("event-lot-above", Vector3.new(250, 200, 250), Vector3.new(480, 0, 480), 55)
cam("event-lot-low", Vector3.new(330, 16, 330), Vector3.new(480, 10, 480), 70)
cam("event-lot-bays", Vector3.new(520, 30, 380), Vector3.new(470, 4, 500), 70)
cam("event-arch", Vector3.new(30, 18, -270), Vector3.new(0, 24, -420), 70)
cam("event-arch-out", Vector3.new(-40, 22, -520), Vector3.new(0, 24, -420), 70)
cam("event-forts", Vector3.new(160, 40, 160), Vector3.new(0, 4, 0), 60)
print("cameras written")
