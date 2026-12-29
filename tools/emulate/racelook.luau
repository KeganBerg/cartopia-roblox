--!nocheck
-- A race on the city's streets as the driver sees it (client/Trials): the road's arrows, the gates
-- (client/RaceGates) and the bar at the top, from behind the car short of a checkpoint. The car is a
-- plain box of its size.
--
--   RACE=jett1 AT=<checkpoint> BACK=<studs short of it> GUI_W=1280 GUI_H=800 \
--     lune run tools/emulate/racelook.luau build/place.rbxl -1160,11690,14 -900,11700,22 build/look.json
--   node tools/emulate/render.mjs <web repo> build/look.json look.png build/look-gui.json "$(cat build/look-cam.json)"

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local place = process.args[1] or "build/place.rbxl"
local function triple(s, def)
	local t = {}
	for n in string.gmatch(s or def, "[^,]+") do
		table.insert(t, tonumber(n))
	end
	return t
end
local E = triple(process.args[2], "-1160,11690,14")
local L = triple(process.args[3], "-900,11700,22")
local out = process.args[4] or "build/streetrace.json"

local clock = 1000
_G.serverTimeNow = (function()
	return clock
end)

local emu = Emu.load(place)
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Metro = emu.require(RS.Shared.Metro)
local TrialRoutes = emu.require(RS.Shared.TrialRoutes)
local Builder = emu.require(RS.Shared.Models.Builder)
local Trials = emu.require(SSS.Server.Trials)
local Gates = emu.require(SSS.Server.TrialGates)
local Gui = require("./gui")

-- (The traffic reads the player's settings.)
do
	local players = game:GetService("Players")
	if not players.LocalPlayer then
		local pl = Instance.new("Player")
		pl.Name = "Player1"
		pl.UserId = 1
		players.LocalPlayer = pl
		pl.Parent = players
	end
end

local world = Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Pitch", 1400)
world:SetAttribute("Rings", 2)
world:SetAttribute("Reach", 4700)
world.Parent = game.Workspace
local WorldLife = emu.require(Client.WorldLife)
local CityLife = emu.require(Client.CityLife)
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)
Builder.loadLate()
local roads = WorldLife.attach(world)
local people = CityLife.attach()

local ex, ez = Metro.toWorld(E[1], E[2])
local lx, lz = Metro.toWorld(L[1], L[2])
local eye = Vector3.new(ex, Metro.Y + E[3], ez)
-- (moved to the race below)
local look = Vector3.new(lx, Metro.Y + L[3], lz)
game.Workspace.CurrentCamera.CFrame = CFrame.lookAt(eye, look)
local dt = 1 / 15
for _ = 1, 2 do
	clock += dt
	roads(dt, eye, nil, false)
	pcall(people, dt, eye)
end

local SR = emu.require(RS.Shared.StoryRace)
local race = SR.byId[process.env.RACE or "jett1"]
local folder = Instance.new("Folder")
folder.Name = "Trials"
folder.Parent = game.Workspace

local player = game:GetService("Players").LocalPlayer
local pg = Instance.new("PlayerGui")
pg.Parent = player
local W, H = tonumber(process.env.GUI_W or "1280"), tonumber(process.env.GUI_H or "800")
local gui = Instance.new("ScreenGui")
gui.Name = "Cartopia"
gui.Parent = pg
local root = Instance.new("Frame")
root.Name = "Root"
root.BackgroundTransparency = 1
root.Size = roblox.UDim2.fromOffset(W, H)
root.Parent = gui
local char = Instance.new("Model")
char.Name = "Player1"
local hrp = Instance.new("Part")
hrp.Name = "HumanoidRootPart"
hrp.CFrame = CFrame.new(race.box.x, race.box.y + 3, race.box.z)
hrp.Parent = char
char.Parent = game.Workspace
pcall(function() player.Character = char end)
local before = {}
for _, x in game.Workspace:GetChildren() do before[x] = true end
local CTrials = emu.require(Client.Trials)
CTrials._event({ op = "count", route = "story:jett1", goAt = clock + 5, points = race.cps, info = { name = race.name, color = "#a06bff", radius = 34 } })
local at = tonumber(process.env.AT or "1")
CTrials._event({ op = "go", startAt = clock - 8.97 })
if at > 1 then CTrials._event({ op = "cp", i = at - 1 }) end
local cp = race.cps[at]
local back = tonumber(process.env.BACK or "70")
local pos = Vector3.new(cp[1] - cp[4] * back, cp[2], cp[3] - cp[5] * back)
eye = pos + Vector3.new(-cp[4] * 24, 11, -cp[5] * 24)
look = pos + Vector3.new(cp[4] * 30, 5, cp[5] * 30)
hrp.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
local ld = (look - eye).Unit
game.Workspace.CurrentCamera.CFrame = CFrame.new(eye) * CFrame.Angles(0, math.atan2(-ld.X, -ld.Z), 0)
CTrials._step()
for _, x in game.Workspace:GetChildren() do
	if x.Name == "RaceGate" or x.Name == "RouteGuide" then x.Parent = folder end
end
do
	local c = Instance.new("Part")
	c.Name = "Car"
	c.Size = Vector3.new(6.4, 3.6, 13)
	c.Color = roblox.Color3.fromHex("#35a7d8")
	c.CFrame = CFrame.new(pos + Vector3.new(0, 2.4, 0)) * CFrame.Angles(0, math.atan2(cp[4], cp[5]), 0)
	c.Parent = folder
	for _, d in root:GetDescendants() do
		if d.Name == "TrialBig" then d:Destroy() break end
	end
end

local problems = {}
local parts = {}
local R = 380
local function near(x, z, r)
	return Vector3.new(x - eye.X, 0, z - eye.Z).Magnitude < (r or R)
end
local function add(shape, cf, size, color, material, transparency)
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	table.insert(parts, { shape = shape, cf = { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 }, size = { size.X, size.Y, size.Z }, color = (string.gsub(color or "#9a9a9a", "#", "")), material = material or "SmoothPlastic", transparency = transparency or 0 })
end
local function model(m)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(parts, Gui.partOf(d))
		end
	end
end

local SEASON = process.env.SEASON or "winter"
local SINK = 0.6
for _, p in Metro.fixed(SEASON) do
	if near(p.x, p.z, 1500) and not p.hidden then
		add("Block", CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(p.rx or 0, 0, 0), Vector3.new(p.w, p.h, p.d), p.c, p.m)
	end
end
for _, s in Metro.spots(SEASON) do
	if near(s.x, s.z, R + 200) then
		local frame = CFrame.new(s.x, s.y - SINK, s.z) * CFrame.Angles(0, s.yaw, 0)
		for _, p in s.pieces do
			if p.lod ~= "mid" then
				local cf = frame * CFrame.new(p.u, p.y, p.v) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(0, 0, p.rz or 0)
				if p.rx then
					cf = cf * CFrame.Angles(p.rx, 0, 0)
				end
				local shape = if p.s == "Cylinder" then "Cylinder" elseif p.s == "Ball" then "Ball" elseif p.s == "Wedge" then "Wedge" else "Block"
				add(shape, cf, Vector3.new(p.w, p.h, p.d), p.c, p.m, p.t)
			end
		end
	end
end
for _, tw in Metro.towers(true) do
	if near(tw[1], tw[3], 900) then
		add("Block", CFrame.new(tw[1], tw[2], tw[3]) * CFrame.Angles(0, tw[7], 0), Vector3.new(tw[4], tw[5], tw[6]), tw[8], "Concrete")
	end
end
for _, q in Metro.props() do
	if near(q.x, q.z, 260) then
		local m = Builder.build(if q.name == "car" then "car:hatch" else q.name)
		if m then
			if q.scale ~= 1 then
				m:ScaleTo(m:GetScale() * q.scale)
			end
			m:PivotTo(CFrame.new(q.x, q.y, q.z) * CFrame.Angles(0, q.yaw, 0))
			model(m)
		end
	end
end
for _, d in folder:GetDescendants() do
	if d:IsA("BasePart") then
		table.insert(parts, Gui.partOf(d))
	end
end
for _, name in { "RoadTraffic", "CityPeople", "CityLights" } do
	local f = game.Workspace:FindFirstChild(name)
	for _, x in (if f then f:GetDescendants() else {}) do
		if x:IsA("BasePart") and x.Transparency < 1 and x.CFrame.Position.Y > -100 and near(x.CFrame.Position.X, x.CFrame.Position.Z) then
			table.insert(parts, Gui.partOf(x))
		end
	end
end
fs.writeFile(out, serde.encode("json", { parts = parts }))
print(`  wrote {#parts} parts to {out}`)
fs.writeFile(`{(string.gsub(out, "%.json$", ""))}-cam.json`, serde.encode("json", { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z }, fov = 70, far = 8000 }))
print(`  camera: {serde.encode("json", { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z }, fov = 70, far = 8000 })}`)

fs.writeFile(`{(string.gsub(out, "%.json$", ""))}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
