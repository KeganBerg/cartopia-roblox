--!nocheck
-- The time trial's street race down Park Street (shared/TrialRoutes, shared/Metro.RACE) with the
-- city round it, for a look: the boulevard's streets and sidewalks, street props (client/CityProps'
-- models), towers as boxes, a few seconds of traffic and people, the start and finish arches, the
-- board and the start box (server/TrialGates). Also draws the race's screens (client/Trials): the
-- waiting card, the countdown's timer and the result card.
--
--   lune run tools/emulate/streetrace.luau build/place.rbxl <eye u,v,h> <look u,v,h> [out.json]
--   node tools/emulate/render.mjs <web repo> build/streetrace.json build/streetrace.png - '<camera json printed>'
--   node tools/emulate/render.mjs <web repo> build/streetrace.json build/wait.png build/streetrace-wait-gui.json '<camera>'
--
-- u/v are in the city's frame (shared/Metro), h over the street's top. GUI_W/GUI_H: the screen's
-- size for the screens (1280x800 by default).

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
local look = Vector3.new(lx, Metro.Y + L[3], lz)
game.Workspace.CurrentCamera.CFrame = CFrame.lookAt(eye, look)
local dt = 1 / 15
for _ = 1, 240 do
	clock += dt
	roads(dt, eye, nil, false)
	pcall(people, dt, eye)
end

-- The race's arches, board and start box.
local t = Trials.new(nil, 1400)
local folder = Instance.new("Folder")
folder.Name = "Trials"
folder.Parent = game.Workspace
for _, r in TrialRoutes.LIST do
	local b = Gates.build(folder, r, t.gates[r.id], 1400)
	Gates.show(b, { { name = "Kbergy", ms = 21230 }, { name = "Speedy", ms = 22870 }, { name = "Ann", ms = 24010 } })
end

local problems = {}
local parts = {}
local R = 1100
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
	if near(p.x, p.z, 2600) and not p.hidden then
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
	if near(tw[1], tw[3], 3000) then
		add("Block", CFrame.new(tw[1], tw[2], tw[3]) * CFrame.Angles(0, tw[7], 0), Vector3.new(tw[4], tw[5], tw[6]), tw[8], "Concrete")
	end
end
for _, q in Metro.props() do
	if near(q.x, q.z, 600) then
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
-- Nothing on the race's road: no traffic driving along it, nobody walking it off a zebra.
local Rc = Metro.RACE
local f = game.Workspace:FindFirstChild("RoadTraffic")
local along = 0
for _, x in (if f then f:GetChildren() else {}) do
	local pos = x:IsA("Model") and x:GetPivot().Position or (x:IsA("BasePart") and x.CFrame.Position)
	if pos then
		local u, v = Metro.toCity(pos.X, pos.Z)
		local mid = math.huge
		for _, l in Metro.U_LINES do
			mid = math.min(mid, math.abs(u - l))
		end
		if math.abs(v - Rc.v) < Rc.half and u > Rc.u0 + 40 and u < Rc.u1 - 40 and mid > 40 then
			along += 1
		end
	end
end
if along > 0 then
	table.insert(problems, `{along} traffic cars on the race's boulevard between crossings`)
end
fs.writeFile(out, serde.encode("json", { parts = parts }))
print(`  wrote {#parts} parts to {out}`)
fs.writeFile(`{(string.gsub(out, "%.json$", ""))}-cam.json`, serde.encode("json", { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z }, fov = 70, far = 8000 }))
print(`  camera: {serde.encode("json", { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z }, fov = 70, far = 8000 })}`)

-- The race's screens.
local player = Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players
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
local CTrials = emu.require(Client.Trials)
local id = TrialRoutes.LIST[1].id
local stem = string.gsub(out, "%.json$", "")
CTrials._event({ op = "wait", route = id, have = 1, need = 2 })
fs.writeFile(`{stem}-wait-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
-- Alone in the box: how long till the solo run.
CTrials._event({ op = "wait", route = id, have = 1, need = 2, soloAt = clock + TrialRoutes.LIST[1].solo })
fs.writeFile(`{stem}-solowait-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
local pts = {}
for _, c in t.points[id] do
	table.insert(pts, { c.x, c.y or 0, c.z, c.dx, c.dz })
end
CTrials._event({ op = "count", route = id, goAt = clock + 5, points = pts, of = 2 })
fs.writeFile(`{stem}-count-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
CTrials._event({ op = "go", route = id, startAt = clock, n = #pts })
CTrials._event({ op = "cp", route = id, i = 1, n = #pts, ms = 6000 })
fs.writeFile(`{stem}-timer-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
CTrials._event(Trials.raceDone({
	op = "done", route = id, ms = 22480, best = 22480, pb = true, first = false, place = 2,
	all = { { name = "Kbergy", ms = 21230, place = 1 }, { name = "Player1", ms = 22480, place = 2, me = true }, { name = "Speedy", ms = 22870, place = 3 } },
}, { place = 1, of = 2, rows = { { name = "Player1", ms = 22480, place = 1, me = true } } }))
fs.writeFile(`{stem}-card-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
CTrials._event(Trials.raceDone({
	op = "done", route = id, ms = 22480, best = 22480, pb = true, first = false, place = 2,
	all = { { name = "Kbergy", ms = 21230, place = 1 }, { name = "Player1", ms = 22480, place = 2, me = true }, { name = "Speedy", ms = 22870, place = 3 } },
}, { place = 1, of = 1, rows = { { name = "Player1", ms = 22480, place = 1, me = true } } }))
fs.writeFile(`{stem}-solocard-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))

for _, p in problems do
	print("  PROBLEM " .. p)
end
if #problems > 0 then
	process.exit(1)
end
