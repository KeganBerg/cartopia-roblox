--!nocheck
-- Draws the Golden Keys (shared/GoldenKeys, client/GoldenKeys) in the shared world, and the 🔑
-- tracker (client/Panels/Keys), and writes parts, screens and cameras for tools/emulate/render.mjs:
--
--   lune run tools/emulate/keys.luau build/place.rbxl
--
-- writes build/keys.json, build/keys-panel-gui.json and build/keys-<view>-cam.json. (The
-- countryside's Terrain isn't drawn: its keys show floating over nothing.)

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance, Vector3 = roblox.Instance, roblox.Vector3

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
local Keys = emu.require(RS.Shared.GoldenKeys)

TownView.sharedGround = true
World.build(game.Workspace, TownView.MEADOW, function(p)
	TownView.groundTexture(p, "meadow", Vector3.new(80, 0, 80))
end, TownView.GRASS)

local player = Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players
local pg = Instance.new("PlayerGui")
pg.Parent = player
local W, H = 1280, 800
local gui = Instance.new("ScreenGui")
gui.Name = "Cartopia"
gui.Parent = pg
local root = Instance.new("Frame")
root.Name = "Root"
root.BackgroundTransparency = 1
root.Size = roblox.UDim2.fromOffset(W, H)
root.Parent = gui

local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local CKeys = emu.require(Client.GoldenKeys)
player:SetAttribute("GoldenKeys", "pass,summit,lakebed,goal,pines,westroad,eastridge")
CKeys._sync()

local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		local p = d.CFrame.Position
		if math.abs(p.X) < 5000 and math.abs(p.Z) < 5000 then
			table.insert(parts, Gui.partOf(d))
		end
	end
end
fs.writeFile("build/keys.json", serde.encode("json", { parts = parts }))
print(`keys: {#parts} parts drawn, {#game.Workspace.GoldenKeys:GetChildren()} keys`)

local Panel = emu.require(Client.Panels.Keys)
Panel.open({ gui = gui, close = function() end })
fs.writeFile("build/keys-panel-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))

local function cam(name, from, at, fov)
	fs.writeFile(`build/keys-{name}-cam.json`, serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = fov, far = 12000 }))
end
local function key(id)
	local x, y, z = Keys.at(Keys.byId[id])
	return Vector3.new(x, y, z)
end
cam("fountain", key("fountain") + Vector3.new(-14, 6, -40), key("fountain") + Vector3.new(0, 2, 0), 55)
cam("hedge", key("hedge") + Vector3.new(28, 8, 18), key("hedge"), 55)
cam("stunt", Vector3.new(-200, 70, 330), Vector3.new(-420, 30, 540), 65)
cam("close", key("passwest") + Vector3.new(0, 2, -16), key("passwest") + Vector3.new(0, 1, 0), 50)
print("cameras written")
