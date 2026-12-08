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

local parts, n = {}, 0
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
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
cam("stage", Vector3.new(30, 14, 150), Vector3.new(62, 8, 208), 70)
-- Close up: a lamp, benches and string lights; the Hall of Fame's podium.
cam("bench", Vector3.new(150, 14, 60), Vector3.new(150, 16, 130), 70)
cam("fame", Vector3.new(95, 22, 95), Vector3.new(180, 26, 180), 70)
-- The stunt park (shared/StuntPark) off the -x, +z corner: from over the hub, along the Kicker's
-- lane, at the loop, and the board from the square.
cam("stunt-above", Vector3.new(-120, 260, 160), Vector3.new(-480, 0, 480), 55)
cam("stunt-kicker", Vector3.new(-330, 22, 352), Vector3.new(-520, 6, 340), 70)
cam("stunt-loop", Vector3.new(-420, 30, 560), Vector3.new(-500, 24, 620), 70)
cam("stunt-board", Vector3.new(-150, 18, 150), Vector3.new(-276, 28, 276), 60)
print("cameras written")
