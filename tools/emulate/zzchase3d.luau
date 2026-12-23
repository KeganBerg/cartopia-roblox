--!nocheck
-- scratch: police chase scene (not committed)
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local clock = 1000
_G.serverTimeNow = (function() return clock end)
local Emu = require("./roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
pcall(roblox.implementMethod, "Workspace", "Raycast", function() return nil end)
local camCF = CFrame.new()
pcall(roblox.implementMethod, "Camera", "WorldToViewportPoint", function(cam, p)
	local rel = cam.CFrame:PointToObjectSpace(p)
	return Vector3.new(0, 0, -rel.Z), rel.Z < 0 and math.abs(rel.X) < -rel.Z and math.abs(rel.Y) < -rel.Z
end)
pcall(roblox.implementMethod, "Workspace", "GetPartBoundsInBox", function() return {} end)
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local CityStreets = emu.require(RS.Shared.CityStreets)
local Builder = emu.require(RS.Shared.Models.Builder)
local world = roblox.Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Pitch", 1400)
world:SetAttribute("Rings", 2)
world:SetAttribute("Reach", 4700)
world.Parent = game.Workspace
local WorldLife = emu.require(Client.WorldLife)
local Crashes = emu.require(Client.Crashes)
local CarDrive = emu.require(Client.CarDrive)
CarDrive.engine = function() return { top = 90, throttle = 1, air = false, boost = false } end
CarDrive.speed = function() return 70 end
CarDrive.setSpeed = function() end
CarDrive.shake = function() end
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)
local roads = WorldLife.attach(world)
local Police = emu.require(Client.Police)
local d = CityStreets.MERIDIAN
local SCENE = process.env.SCENE or "chase"
local i, j = math.floor(#d.xs / 2) + 4, 3
local X = d.xs[i]
local lz = d.zs[j] - 40
local speed = 60
local fake = { Position = Vector3.zero, CFrame = CFrame.new(), AssemblyLinearVelocity = Vector3.zero }
local function place()
	local wx, wz = CityStreets.toWorld(d, X + 6, lz)
	local fx, fz = CityStreets.toWorld(d, 0, 1)
	fake.Position = Vector3.new(wx, d.y + 2, wz)
	fake.CFrame = CFrame.new(fake.Position) * CFrame.Angles(0, math.atan2(-fx, -fz), 0)
	fake.AssemblyLinearVelocity = Vector3.new(fx, 0, fz) * speed
end
place()
Police._where = function() return fake, true end
Police._clock = function() return clock end
local dt = 1 / 20
local camFrom, camAt = Vector3.zero, Vector3.zero
local cam = game.Workspace.CurrentCamera
local function step()
	clock += dt
	lz += speed * dt
	place()
	local look = fake.CFrame.LookVector
	camFrom = fake.Position - look * 70 + Vector3.new(0, 30, 0)
	camAt = fake.Position + look * 30
	local dd = camAt - camFrom
	cam.CFrame = CFrame.new(camFrom) * CFrame.Angles(0, math.atan2(-dd.X, -dd.Z), 0) * CFrame.Angles(math.atan2(dd.Y, math.sqrt(dd.X * dd.X + dd.Z * dd.Z)), 0, 0)
	Crashes._tick()
	roads(dt, cam.CFrame.Position, nil, false)
	Police._step(dt)
end
for _ = 1, 40 do step() end
Police._setStars(1)
for t = 1, 20 * 6 do
	step()
	if t % 20 == 0 then
		for k, c in Police._cops do
			local lx, lzz = CityStreets.toLocal(d, c.x, c.z)
			local wp = c.route[1]
			local wl = wp and { CityStreets.toLocal(d, wp[1], wp[2]) } or {}
			print(string.format("t%d cop%d local %.0f,%.0f a=%.2f v=%.0f route#%d wp=%s,%s player %.0f,%.0f seen=%s", t, k, lx, lzz, c.a, c.speed, #c.route, tostring(wl[1] and math.floor(wl[1])), tostring(wl[2] and math.floor(wl[2])), X + 6, lz, tostring(c.seen)))
		end
	end
end
local s = Police._state
print("cops", #Police._cops, "stars", s.stars, "losing", s.losing)
if SCENE ~= "chase" then
	Police._setStars(5)
	for _ = 1, 20 * 4 do step() end
	local C = emu.require(RS.Shared.Chase)
	local plx, plz = CityStreets.toLocal(d, fake.Position.X, fake.Position.Z)
	local lk = fake.CFrame.LookVector
	print("player local", plx, plz, "look local", CityStreets.toLocal(d, lk.X, lk.Z), "onStreet", C.onStreet(d, X, plz + 300), CityStreets.halfAt(d, "z", X, plz + 300))
	print("ahead", Police._ahead(d, fake.Position, fake.CFrame.LookVector, 300))
	for _, b in Police._blocks do print("block", b.kind, b.x, b.z) end
	print("cops", #Police._cops, "blocks", #Police._blocks, "heli", Police._heli() ~= nil)
end
for k, c in Police._cops do
	local lx, lzz = CityStreets.toLocal(d, c.x, c.z)
	print("cop", k, c.mode, math.floor(c.x), math.floor(c.z), "speed", math.floor(c.speed), "street", emu.require(RS.Shared.Chase).onStreet(d, lx, lzz))
end
local function shot(centre, file)
	local fs = require("@lune/fs")
	local serde = require("@lune/serde")
	local Gui = require("./gui")
	local Metro = emu.require(RS.Shared.Metro)
	local parts = {}
	local function near(x, z, r)
		return Vector3.new(x - centre.X, 0, z - centre.Z).Magnitude < r
	end
	local function add(shape, cf, size, color, material)
		local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
		if not color then return end
		table.insert(parts, { shape = shape, cf = { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 }, size = { size.X, size.Y, size.Z }, color = string.gsub(color, "#", ""), material = material or "SmoothPlastic", transparency = 0 })
	end
	for _, p in Metro.fixed("winter") do
		if near(p.x, p.z, 900) and not p.hidden then
			add("Block", CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(p.rx or 0, 0, 0), Vector3.new(p.w, p.h, p.d), p.c, p.m)
		end
	end
	for _, sp in Metro.spots("winter") do
		if near(sp.x, sp.z, 500) then
			local frame = CFrame.new(sp.x, sp.y - 0.6, sp.z) * CFrame.Angles(0, sp.yaw, 0)
			for _, p in sp.pieces do
				if p.lod ~= "mid" then
					local cf = frame * CFrame.new(p.u, p.y, p.v) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(0, 0, p.rz or 0)
					if p.rx then
						cf = cf * CFrame.Angles(p.rx, 0, 0)
					end
					local shape = if p.s == "Cylinder" then "Cylinder" elseif p.s == "Ball" then "Ball" elseif p.s == "Wedge" then "Wedge" else "Block"
					add(shape, cf, Vector3.new(p.w, p.h, p.d), p.c, p.m)
				end
			end
		end
	end
	for _, t in Metro.towers(true) do
		if near(t[1], t[3], 1200) then
			add("Block", CFrame.new(t[1], t[2], t[3]) * CFrame.Angles(0, t[7], 0), Vector3.new(t[4], t[5], t[6]), t[8], "Concrete")
		end
	end
	for _, folder in { "RoadTraffic", "PoliceChase", "MostWantedSign", "Workspace" } do
		local f = if folder == "Workspace" then game.Workspace else game.Workspace:FindFirstChild(folder)
		local list = if folder == "Workspace" then {} else (if f then f:GetDescendants() else {})
		if folder == "Workspace" then
			for _, x in game.Workspace:GetChildren() do
				if x.Name == "KnockedBike" or x.Name == "Hose" then
					for _, y in x:GetDescendants() do
						table.insert(list, y)
					end
					table.insert(list, x)
				end
			end
		end
		for _, x in list do
			if x:IsA("BasePart") and x.Transparency < 1 and near(x.CFrame.Position.X, x.CFrame.Position.Z, 500) then
				table.insert(parts, Gui.partOf(x))
			end
		end
	end
	fs.writeFile(file, serde.encode("json", { parts = parts }))
	print(`  wrote {#parts} parts to {file}`)
end


if SCENE == "sign" then
	local Server = emu.require(game:GetService("ServerScriptService").Server.Chase)
	local face = Server.buildSign(game.Workspace)
	local pos = face.Position
	local look = face.CFrame.LookVector
	camFrom = pos + look * 45 + Vector3.new(0, 6, 0)
	camAt = pos
	shot(pos, "build/zzchase.json")
else
	shot(fake.Position, "build/zzchase.json")
end
require("@lune/fs").writeFile("build/zzchase-cam.json", require("@lune/serde").encode("json", { from = { camFrom.X, camFrom.Y, camFrom.Z }, at = { camAt.X, camAt.Y, camAt.Z }, fov = 70 }))
