--!nocheck
-- Meridian City's civic blocks (shared/CityServices) with the city round them, for a look:
-- the services' buildings built like client/CityServices builds them, the streets, sidewalks,
-- street props (client/CityProps' models), towers as boxes, and a few seconds of traffic so the
-- buildings can be seen next to the cars. Checks the buildings stay inside their blocks' lots.
--
--   lune run tools/emulate/civic.luau build/place.rbxl <eye u,v,h> <look u,v,h> [out.json]
--   node tools/emulate/render.mjs <web repo> build/civic.json build/civic.png - '<camera json printed>'
--
-- u/v are in the city's frame (shared/Metro), h over the street's top.
--
-- DEPOT=1: Meridian Parcel Co.'s courier depot (server/TaxiRank.buildDepot) on the post office's
-- forecourt, looked at from across the avenue (the eye and look default to it), with a car at its
-- kerb carrying the roof parcel rack (GOLD=1: rank 5's gold one) and a load waiting by the door.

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
local E = triple(process.args[2], "-40,9300,60")
local L = triple(process.args[3], "-150,9800,20")
local DEPOT = process.env.DEPOT == "1"
local out = process.args[4] or "build/civic.json"

local clock = 1000
_G.serverTimeNow = (function()
	return clock
end)

local emu = Emu.load(place)
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Metro = emu.require(RS.Shared.Metro)
local CityServices = emu.require(RS.Shared.CityServices)
local Builder = emu.require(RS.Shared.Models.Builder)
local Gui = require("./gui")
local Server = emu.require(game:GetService("ServerScriptService").Server.CityServices)

local world = Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Pitch", 1400)
world:SetAttribute("Rings", 2)
world:SetAttribute("Reach", 4700)
world.Parent = game.Workspace
local WorldLife = emu.require(Client.WorldLife)
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)
Builder.loadLate()
local roads = WorldLife.attach(world)

local Courier = emu.require(RS.Shared.Courier)
local depot = Courier.depots()[1]
if DEPOT and not process.args[2] then
	-- (Looking at the middle of its furniture along the front.)
	local mid = (depot.layout.cage + depot.layout.stack) / 2
	local ox, oz = math.sin(depot.yaw), math.cos(depot.yaw)
	local du, dv = Metro.toCity(depot.x + oz * mid, depot.z - ox * mid)
	local k = tonumber(process.env.K or "1")
	E = { du + 34 * k, dv + 16 * k * tonumber(process.env.SIDE or "-1"), 9 * k }
	L = { du - 2, dv + 2, 3 }
end
local ex, ez = Metro.toWorld(E[1], E[2])
local lx, lz = Metro.toWorld(L[1], L[2])
local eye = Vector3.new(ex, Metro.Y + E[3], ez)
local look = Vector3.new(lx, Metro.Y + L[3], lz)
game.Workspace.CurrentCamera.CFrame = CFrame.lookAt(eye, look)
local dt = 1 / 15
for _ = 1, 150 do
	clock += dt
	roads(dt, eye, nil, false)
end

local problems = {}
local parts = {}
local R = 900
local function near(x, z, r)
	return Vector3.new(x - eye.X, 0, z - eye.Z).Magnitude < (r or R)
end
local function add(shape, cf, size, color, material, transparency)
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	table.insert(parts, { shape = shape, cf = { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 }, size = { size.X, size.Y, size.Z }, color = string.gsub(color or "#9e9e9e", "#", ""), material = material or "SmoothPlastic", transparency = transparency or 0 })
end
local function model(m)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(parts, Gui.partOf(d))
		end
	end
end

local SINK = 0.6
for _, p in Metro.fixed("summer") do
	if near(p.x, p.z, 2600) and not p.hidden then
		add("Block", CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(p.rx or 0, 0, 0), Vector3.new(p.w, p.h, p.d), p.c, p.m)
	end
end
for _, s in Metro.spots("summer") do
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
for _, t in Metro.towers(true) do
	if near(t[1], t[3], 2400) then
		add("Block", CFrame.new(t[1], t[2], t[3]) * CFrame.Angles(0, t[7], 0), Vector3.new(t[4], t[5], t[6]), t[8], "Concrete")
	end
end
-- Street props near the camera (trees, lamps, parked cars) as client/CityProps builds them.
for _, q in Metro.props() do
	if near(q.x, q.z, 500) and q.name ~= "car" then
		local m = Builder.build(q.name)
		if m then
			if q.scale ~= 1 then
				m:ScaleTo(m:GetScale() * q.scale)
			end
			m:PivotTo(CFrame.new(q.x, q.y, q.z) * CFrame.Angles(0, q.yaw, 0))
			model(m)
		end
	end
end
-- The services.
local LOTS = 163
for _, b in CityServices.buildings() do
	local m = Server.build(b)
	if not m then
		table.insert(problems, `no model {b.name}`)
		continue
	end
	-- Inside its block's lots?
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local pos = d.CFrame.Position
			local u, v = Metro.toCity(pos.X, pos.Z)
			lo = Vector3.new(math.min(lo.X, u), math.min(lo.Y, pos.Y), math.min(lo.Z, v))
			hi = Vector3.new(math.max(hi.X, u), math.max(hi.Y, pos.Y), math.max(hi.Z, v))
		end
	end
	local bu = Metro.STEP * math.floor(b.u / Metro.STEP) + Metro.STEP / 2
	local bv = Metro.V0 + Metro.STEP * math.floor((b.v - Metro.V0) / Metro.STEP) + Metro.STEP / 2
	print(`  {b.name}: u {math.floor(lo.X - bu)}..{math.floor(hi.X - bu)} v {math.floor(lo.Z - bv)}..{math.floor(hi.Z - bv)} y {math.floor(lo.Y - Metro.Y)}..{math.floor(hi.Y - Metro.Y)}`)
	if lo.X - bu < -LOTS or hi.X - bu > LOTS or lo.Z - bv < -LOTS or hi.Z - bv > LOTS then
		table.insert(problems, `{b.name} spills out of its block`)
	end
	model(m)
end
-- REF=u,v[,du,dv]: for scale, two 5-stud players at (u, v) and a fire engine (drawn at 0.8, as
-- traffic) du, dv from them.
-- (REF=<service id>: in front of that building's door instead.)
local refAt = process.env.REF
if refAt and not string.find(refAt, ",") then
	for _, b in CityServices.buildings() do
		if b.id == refAt then
			local f = b.front or b.d / 2
			local du = if b.face == "+u" then 1 elseif b.face == "-u" then -1 else 0
			local dv = if b.face == "+v" then 1 elseif b.face == "-v" then -1 else 0
			refAt = `{b.u + du * (f + 6) + 8 * dv},{b.v + dv * (f + 6) - 8 * du},{du * 6},{dv * 6 - 14}`
		end
	end
end
if refAt then
	local r = triple(refAt)
	local function figure(u, v)
		local x, z = Metro.toWorld(u, v)
		local y = Metro.Y + 0.4
		add("Block", CFrame.new(x, y + 1, z), Vector3.new(1.6, 2, 0.9), "#1e3a8a")
		add("Block", CFrame.new(x, y + 3, z), Vector3.new(2, 2, 1), "#e11d48")
		add("Block", CFrame.new(x, y + 4.5, z), Vector3.new(1.1, 1, 1.1), "#facc15")
	end
	figure(r[1], r[2])
	figure(r[1] + 1, r[2] + 2.5)
	local car = Builder.build(process.env.CAR or "fireline")
	if car then
		car:ScaleTo(0.8)
		local x, z = Metro.toWorld(r[1] + (r[3] or 0), r[2] + (r[4] or 12))
		car:PivotTo(CFrame.new(x, Metro.Y, z) * CFrame.Angles(0, Metro.YAW + math.pi / 2, 0))
		model(car)
	end
end
if DEPOT then
	local TaxiRank = emu.require(game:GetService("ServerScriptService").Server.TaxiRank)
	local folder = Instance.new("Folder")
	folder.Parent = game.Workspace
	local built = TaxiRank.buildDepot(depot, folder)
	local rows = {}
	for i, n in { "ParcelPat", "Zoomer", "Kbergy" } do
		table.insert(rows, { id = i, name = n, stars = 90 - i * 17 })
	end
	pcall(TaxiRank.drawBoard, built.board, rows, true)
	model(folder)
	local car = Builder.build(process.env.CAR or "starter")
	if car then
		local yaw = depot.yaw + math.pi / 2
		car:PivotTo(CFrame.new(depot.cx, depot.cy, depot.cz) * CFrame.Angles(0, yaw, 0))
		local root = Instance.new("Part")
		root.CFrame = car:GetPivot()
		root.Parent = folder
		TaxiRank.roofRack(car, root, process.env.GOLD == "1")
		car.Parent = folder
		model(car)
	end
	-- A load waiting by the door (client/Taxi.buildLoad), each kind in a row along the front.
	local Taxi = emu.require(Client.Taxi)
	local frame = CFrame.new(depot.x, depot.y, depot.z) * CFrame.Angles(0, depot.yaw, 0)
	for i, kind in { "parcel", "food", "fragile", "farm", "freight", "express" } do
		local m = Taxi.buildLoad(kind, frame * CFrame.new(-58 + i * 4.5, 0, 4) * CFrame.Angles(0, math.pi, 0), folder)
		model(m)
	end
end
local f = game.Workspace:FindFirstChild("RoadTraffic")
for _, x in (if f then f:GetDescendants() else {}) do
	if x:IsA("BasePart") and x.Transparency < 1 and x.CFrame.Position.Y > -100 and near(x.CFrame.Position.X, x.CFrame.Position.Z) then
		table.insert(parts, Gui.partOf(x))
	end
end
fs.writeFile(out, serde.encode("json", { parts = parts }))
print(`  wrote {#parts} parts to {out}`)
print(`  camera: {serde.encode("json", { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z }, fov = 60, far = 6000 })}`)
for _, p in problems do
	print("  PROBLEM " .. p)
end
if #problems > 0 then
	process.exit(1)
end
