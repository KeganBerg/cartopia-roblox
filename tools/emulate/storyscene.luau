--!nocheck
-- The story's things in the world (client/Story: Mei's van and Mei, a Kings roadblock, the Kings'
-- truck, Gus and a ledger page and the flood in the tunnels), as render.mjs parts:
--   SHOW=van|block|truck|gus lune run tools/emulate/storyscene.luau build/place.rbxl
-- writes build/storyscene.json (the things; merge with the city or sewer round them) and
-- build/storyscene-at.json (the point to build the surroundings round, and a camera).
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local SH = RS.Shared
local Story = emu.require(SH.Story)
local Quests = emu.require(SH.SideQuests)
local Metro = emu.require(SH.Metro)
local QuestFolk = emu.require(client.QuestFolk)
local StoryClient = emu.require(client.Story)
local S = StoryClient._scene
local f = Instance.new("Folder")
f.Parent = game.Workspace
-- (Car models need the meshes the emulator hasn't: a plain box the car's size stands in.)
local function carBox(cf, color)
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = Vector3.new(11, 5, 25)
	p.Color = roblox.Color3.fromHex(color)
	p.CFrame = cf * CFrame.new(0, 2.5, 0)
	p.Parent = f
end
local function folk(who, st)
	local look = Quests.LOOKS[Story.CAST[who].look]
	local m = Instance.new("Model")
	m.Parent = f
	local fk = QuestFolk.build(`story:{who}`, look, CFrame.new(st.x, st.y, st.z) * CFrame.Angles(0, st.yaw, 0), m)
	QuestFolk.setHold(fk, look.hold)
	QuestFolk.update(fk, 0, nil)
end
local show = process.env.SHOW or "van"
local at, cam

-- The sewer cells round a spot (plain parts from shared/Sewer's pieces, like client/Sewer's make).
local function tunnels(x: number, z: number)
	local SewerL = emu.require(SH.Sewer)
	for _, c in SewerL.cellsNear(x, z, 40) do
		for _, p in SewerL.cell(c[1], c[2]) do
			if p.s ~= "Mesh" and (p.t or 0) < 1 then
				local q: BasePart = if p.s == "Wedge" then Instance.new("WedgePart") else Instance.new("Part")
				if p.s == "Cylinder" then (q :: Part).Shape = roblox.Enum.PartType.Cylinder elseif p.s == "Ball" then (q :: Part).Shape = roblox.Enum.PartType.Ball end
				q.Anchored = true
				q.Size = Vector3.new(p.w, p.h, p.d)
				q.CFrame = CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(0, 0, p.rz or 0)
				q.Color = roblox.Color3.fromHex(p.c)
				if p.t then q.Transparency = p.t end
				q.Parent = f
			end
		end
	end
end

if show == "van" then
	local c2 = Story.chapter2()
	local v = c2.van
	carBox(S.carCf(v.x, Metro.Y, v.z, math.sin(v.yaw), math.cos(v.yaw)), "#c62828")
	folk("mei", c2.meiVan)
	at = v
	local fx, fz = math.sin(v.yaw), math.cos(v.yaw)
	-- (From across the street, up a little: the van at the kerb, Mei on the sidewalk by it.)
	local ox, oz = v.x - c2.meiVan.x, v.z - c2.meiVan.z
	local ol = math.sqrt(ox * ox + oz * oz)
	cam = { from = { v.x + ox / ol * 34 - fx * 14, Metro.Y + 14, v.z + oz / ol * 34 - fz * 14 }, at = { (v.x + c2.meiVan.x) / 2, Metro.Y + 2, (v.z + c2.meiVan.z) / 2 } }
elseif show == "block" then
	local c2 = Story.chapter2()
	local b = c2.fares[tonumber(process.env.N) or 1].blocks[1]
	S.roadblock(f, b)
	for _, d in f:GetDescendants() do
		if d:IsA("Model") then
			local cf = d:GetPivot()
			carBox(cf, Story.KINGS)
		end
	end
	at = b
	local l = math.sqrt(b.dx * b.dx + b.dz * b.dz)
	cam = { from = { b.x + b.dx / l * 45 + (-b.dz / l) * 12, Metro.Y + 12, b.z + b.dz / l * 45 + (b.dx / l) * 12 }, at = { b.x, Metro.Y + 2, b.z } }
elseif show == "truck" then
	local x, y, z, dx, dz = Story.truckAt(0)
	carBox(S.carCf(x, y, z, dx, dz), Story.TRUCK.color)
	at = { x = x, z = z }
	cam = { from = { x - dx * 40 + dz * 14, y + 12, z - dz * 40 - dx * 14 }, at = { x, y + 2, z } }
elseif show == "gus" then
	local c3 = Story.chapter3()
	local g = c3.gus
	folk("gus", g)
	tunnels(g.x, g.z)
	at = g
	local fx, fz = math.sin(g.yaw), math.cos(g.yaw)
	cam = { from = { g.x + fx * 9, g.y + 4.5, g.z + fz * 9 }, at = { g.x, g.y + 2.6, g.z } }
elseif show == "page" then
	local c3 = Story.chapter3()
	local p = c3.pages[tonumber(process.env.N) or 1].at
	S.ledgerPage(f, p)
	tunnels(p.x, p.z)
	local w = S.floodWater(f)
	w.CFrame = CFrame.new(w.CFrame.Position.X, p.y + 0.6, w.CFrame.Position.Z) * w.CFrame.Rotation
	at = p
	local fx, fz = math.sin(p.yaw), math.cos(p.yaw)
	cam = { from = { p.x + fx * 8, p.y + 4, p.z + fz * 8 }, at = { p.x, p.y + 1.4, p.z } }
elseif show == "fire" then
	-- The hotel's front in Chapter 4: Reyes, the three in the smoke (flames and smoke are particles
	-- the renderer doesn't draw).
	local c4 = Story.chapter4()
	folk("reyes", c4.reyesFire)
	for k, p in c4.people do
		local look = Quests.LOOKS[`guest{k}`]
		local m = Instance.new("Model")
		m.Parent = f
		local fk = QuestFolk.build(`story:guest{k}`, look, CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, p.yaw, 0), m)
		QuestFolk.update(fk, 0, nil)
	end
	S.hotelFire(f, c4.hotel, false)
	local d = c4.getawayFrom
	local x, y, z, dx, dz = Story.driverAt("getaway", 0)
	carBox(S.carCf(x, y, z, dx, dz), Story.KINGS)
	local fr = c4.front
	at = fr
	local fx, fz = math.sin(fr.yaw), math.cos(fr.yaw)
	cam = { from = { fr.x + fx * 40 - fz * 10, fr.y + 14, fr.z + fz * 40 + fx * 10 }, at = { fr.x - fx * 4, fr.y + 6, fr.z - fz * 4 } }
elseif show == "roof" then
	-- Steele on his tower's roof (shared/Floors' roof pieces, by the lift).
	local Floors = emu.require(SH.Floors)
	local T = Story.steeleTower()
	local R = T.roof
	local frame = CFrame.new(R.x, R.y, R.z) * CFrame.Angles(0, R.yaw, 0)
	for _, p in Floors.room(R) do
		if p.s ~= "Mesh" and (p.t or 0) < 1 and p.w and p.h and p.d then
			local q = if p.s == "Wedge" then Instance.new("WedgePart") else Instance.new("Part")
			if p.s == "Cylinder" then q.Shape = roblox.Enum.PartType.Cylinder elseif p.s == "Ball" then q.Shape = roblox.Enum.PartType.Ball end
			q.Anchored = true
			q.Size = Vector3.new(p.w, p.h, p.d)
			q.CFrame = frame * CFrame.new(p.u or 0, p.y or 0, p.v or 0) * CFrame.Angles(p.rx or 0, p.ry or 0, p.rz or 0)
			q.Color = roblox.Color3.fromHex(p.c or "#999999")
			if p.t then q.Transparency = p.t end
			q.Parent = f
		end
	end
	folk("steele", T.steele)
	local st = T.steele
	at = st
	local fx, fz = math.sin(st.yaw), math.cos(st.yaw)
	cam = { from = { st.x + fx * 6 + fz * 6, st.y + 6.5, st.z + fz * 6 - fx * 6 }, at = { st.x, st.y + 2.5, st.z } }
end
Emu.resumeWaits()
local parts = {}
for _, d in f:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		table.insert(parts, Gui.partOf(d))
	end
end
fs.writeFile("build/storyscene.json", serde.encode("json", parts))
cam.fov, cam.near = 55, 0.2
fs.writeFile("build/storyscene-at.json", serde.encode("json", { x = at.x, z = at.z, cam = cam }))
print("ok", show, #parts)
