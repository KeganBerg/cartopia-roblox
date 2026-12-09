--!nocheck
-- Draws the time trials (server/Trials, server/TrialGates, client/Trials) on the shared world: each
-- route's start gate and board, and the next checkpoint rings, plus the timer and the result card,
-- and writes parts, screens and cameras for tools/emulate/render.mjs:
--
--   lune run tools/emulate/trials.luau build/place.rbxl
--
-- writes build/trials.json, build/trials-{timer,card}-gui.json and build/trials-<view>-cam.json.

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
local Trials = emu.require(SSS.Server.Trials)
local Gates = emu.require(SSS.Server.TrialGates)
local TrialRoutes = emu.require(RS.Shared.TrialRoutes)

local Builder = emu.require(RS.Shared.Models.Builder)
if process.env.NO_MESHES == nil then
	Emu.fakeMeshPacks(emu)
	Builder.loadMeshes(1)
end
TownView.sharedGround = true
local world = World.build(game.Workspace, TownView.MEADOW, function(p)
	TownView.groundTexture(p, "meadow", Vector3.new(80, 0, 80))
end, TownView.GRASS)

local t = Trials.new(nil, World.PITCH)
local top = world:GetAttribute("RoadTop") or -0.5
t:setHeights(function()
	return top
end)
local folder = Instance.new("Folder")
folder.Name = "Trials"
folder.Parent = game.Workspace
for _, r in TrialRoutes.LIST do
	local b = Gates.build(folder, r, t.gates[r.id], World.PITCH)
	Gates.show(b, if r.id == "halo" then { { name = "Kbergy", ms = 61230 }, { name = "Speedy", ms = 64870 }, { name = "Ann", ms = 70010 } } else {})
end

-- The client, with the HUD's root to draw in.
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
local CTrials = emu.require(Client.Trials)

-- A run on Halo Ring, two checkpoints in.
local route = process.env.ROUTE or "halo"
local count = t:tick(1, t.gates[route].x, t.gates[route].z, 0, true, 0)
CTrials._event(count[1])
CTrials._event({ op = "go", route = route, startAt = 0, n = #t.points[route] })
CTrials._event({ op = "cp", route = route, i = 1, n = #t.points[route], ms = 9000 })
fs.writeFile("build/trials-timer-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))

-- The roadside round the camera at the route's start: the world's verges and wild meadow
-- (client/WorldLife) and the route's race-track dressing (client/TrialScenery).
pcall(Builder.useLibrary, 1)
-- EYE=x,z puts the camera somewhere else along the routes.
local eyeAt = Vector3.new(t.gates[route].x, 12, t.gates[route].z)
if process.env.EYE and process.env.EYE ~= "" then
	local ex, ez = string.match(process.env.EYE, "([-%d.]+),([-%d.]+)")
	eyeAt = Vector3.new(tonumber(ex), 12, tonumber(ez))
end
local WorldLife = emu.require(Client.WorldLife)
local ok, err = pcall(function()
	WorldLife.attach(world)(0.1, eyeAt, nil, nil)
end)
if not ok then
	print("WorldLife:", err)
end
emu.require(Client.TrialScenery).attach(world)(eyeAt)

local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		local p = d.CFrame.Position
		if (Vector3.new(p.X, 0, p.Z) - Vector3.new(eyeAt.X, 0, eyeAt.Z)).Magnitude < 1600 then
			table.insert(parts, Gui.partOf(d))
		end
	end
end
fs.writeFile("build/trials.json", serde.encode("json", { parts = parts }))
print(`trials: {#parts} parts drawn`)

CTrials._event({
	op = "done", route = route, ms = 63480, best = 63480, pb = true, first = false, place = 2,
	server = { { name = "Speedy", ms = 61900, place = 1 }, { name = "Player1", ms = 63480, place = 2, me = true } },
	all = { { name = "Kbergy", ms = 61230, place = 1 }, { name = "Player1", ms = 63480, place = 2, me = true }, { name = "Speedy", ms = 64870, place = 3 } },
})
fs.writeFile("build/trials-card-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))

local function cam(name, from, at, fov)
	fs.writeFile(`build/trials-{name}-cam.json`, serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = fov, far = 12000 }))
end
for _, r in TrialRoutes.LIST do
	local g = t.gates[r.id]
	local at = Vector3.new(g.x, top, g.z)
	local dir = Vector3.new(g.dx, 0, g.dz)
	-- A driver's view rolling up to the gate.
	cam(`{r.id}-gate`, at - dir * 110 + Vector3.new(0, 14, 0), at + dir * 40 + Vector3.new(0, 18, 0), 70)
end
local p1 = t.points[route][2]
cam("ring", Vector3.new(p1.x, top, p1.z) - Vector3.new(p1.dx, 0, p1.dz) * 90 + Vector3.new(0, 12, 0), Vector3.new(p1.x, top + 20, p1.z), 70)
cam("above", Vector3.new(0, 4200, 900), Vector3.new(0, 0, 0), 60)
print("cameras written")
local sc = game.Workspace:FindFirstChild("TrialScenery")
if sc then
	local n, chunks = 0, #sc:GetChildren()
	for _, d in sc:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	print(`race dressing: {n} parts in {chunks} chunks round the camera`)
end
if process.env.BREAKDOWN and sc then
	local by = {}
	for _, ch in sc:GetChildren() do
		for _, x in ch:GetChildren() do
			local k = if x:IsA("Model") then (x.Name ~= "" and x.Name or "model") else "part"
			local n = if x:IsA("BasePart") then 1 else 0
			for _, d in x:GetDescendants() do
				if d:IsA("BasePart") then
					n += 1
				end
			end
			by[k] = (by[k] or 0) + n
		end
	end
	for k, n in by do
		print(`  {k}: {n}`)
	end
end
