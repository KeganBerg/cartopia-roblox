--!nocheck
-- Films Velora's traffic, police and people as the game moves and lights them, 60 frames a second, for
-- tools/emulate/trafficfilm.mjs to draw: the camera rides behind and above a police car, or a car coming
-- up to a turn (its brake lights and turn signals).
--
--   lune run tools/emulate/trafficfilm.luau build/place.rbxl [police|turn|corner] [seconds] [out.json]
--   (SEED=n: another moment; AT=i,j: the crossing it starts round; WARM=s: how long the city runs first; CAR=id: that car; NIGHT=1: after dark, every car's lamps lit)

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local clock = 1000
_G.serverTimeNow = function()
	return clock
end
local Emu = require("./roblox")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Gui = require("./gui")
local WHAT = process.args[2] or "police"
local SECONDS = tonumber(process.args[3] or "8")
local OUT = process.args[4] or "build/traffic.json"
local SEED = tonumber(process.env.SEED or "1")

pcall(roblox.implementMethod, "Workspace", "GetPartBoundsInBox", function()
	return {}
end)
pcall(roblox.implementMethod, "Camera", "WorldToViewportPoint", function(cam, p)
	local at = cam.CFrame:PointToObjectSpace(p)
	return Vector3.new(0, 0, -at.Z), at.Z < 0
end)
local emu = Emu.load(process.args[1] or "build/place.rbxl")
require("./faces")(emu)
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local player = game:GetService("Players").LocalPlayer
if not player then
	player = Instance.new("Player")
	player.UserId = 1
	game:GetService("Players").LocalPlayer = player
end
local Builder = emu.require(RS.Shared.Models.Builder)
local Chase = emu.require(RS.Shared.Chase)
local CityStreets = emu.require(RS.Shared.CityStreets)
local Crash = emu.require(RS.Shared.Crash)
local d = CityStreets.MERIDIAN
local WALK = 16
roblox.implementMethod("Workspace", "Raycast", function(_, from, dir)
	if dir.Y < -5 then
		return { Position = Vector3.new(from.X, d.y, from.Z), Instance = game.Workspace }
	end
	local n = math.max(1, math.ceil(Vector3.new(dir.X, 0, dir.Z).Magnitude / 6))
	for i = 1, n do
		local q = from + dir * (i / n)
		local lx, lz = CityStreets.toLocal(d, q.X, q.Z)
		local sx, sz = Chase.toStreet(d, lx, lz)
		if math.abs(sx - lx) + math.abs(sz - lz) > WALK then
			return { Position = q, Instance = game.Workspace }
		end
	end
	return nil
end)
local world = Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Pitch", 1400)
world:SetAttribute("Rings", 2)
world:SetAttribute("Reach", 4700)
world.Parent = game.Workspace
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)
Builder.previewMeshes = true
local WorldLife = emu.require(Client.WorldLife)
local CarLamps = process.env.NIGHT and emu.require(Client.CarLamps)
local CarSignals = process.env.NIGHT and Client:FindFirstChild("CarSignals") and emu.require(Client.CarSignals)
local Crashes = emu.require(Client.Crashes)
local Police = emu.require(Client.Police)
Police._clock = function()
	return clock
end
local root = { Position = Vector3.zero, CFrame = CFrame.new(), AssemblyLinearVelocity = Vector3.zero }
Police._where = function()
	return root, true
end
Crashes._driver = function()
	return nil
end
local cam = game.Workspace.CurrentCamera or Instance.new("Camera")
game.Workspace.CurrentCamera = cam
local roads = WorldLife.attach(world)
local CityLife = emu.require(Client.CityLife)
local Metro = emu.require(RS.Shared.Metro)
local people = CityLife.attach()
local FPS = 60
local DT = 1 / FPS


math.randomseed(SEED)
local function corner(i, j)
	local x, z = CityStreets.toWorld(d, d.xs[i], d.zs[j])
	return Vector3.new(x, d.y + 3, z)
end
local at = string.split(process.env.AT or "6,6", ",")
local gi, gj = tonumber(at[1]), tonumber(at[2])
local pos, goal = corner(gi, gj), corner(gi, gj)
local heading = Vector3.zAxis
local eye, look = pos + Vector3.new(30, 30, 30), pos
local target, started = nil, nil
local function poseOfTarget()
	if target.shown or target.net then
		return target.shown
	end
	return CFrame.new(target.x, d.y, target.z) * CFrame.Angles(0, target.a, 0)
end
-- Someone worth filming now.
local function pick()
	local best, far = nil, 300
	local cops = {}
	for _, c in Police._cops do
		table.insert(cops, { c, Vector3.new(c.x, d.y, c.z), c.speed })
	end
	for _, c in WorldLife._cars do
		if c.shown and not c.taken and c.net.district == d then
			if WHAT == "police" and string.find(c.uid, "svc:police", 1, true) then
				table.insert(cops, { c, c.shown.Position, c.v })
			elseif WHAT == "turn" and not string.find(c.uid, "svc:", 1, true) and c.turn ~= 0 and c.plan and math.abs(c.plan - c.s) > 130 and math.abs(c.plan - c.s) < 190 and c.v > 30 and (not process.env.CAR or string.find(tostring(c.model:GetAttribute("Model")) .. tostring(c.model:GetAttribute("Build")), process.env.CAR, 1, true)) then
				table.insert(cops, { c, c.shown.Position, c.v })
			end
		end
	end
	for _, q in cops do
		local r = (q[2] - pos).Magnitude
		if q[3] > 15 and r < far then
			best, far = q[1], r
		end
	end
	return best
end

local parts, frames, looks, cams = {}, {}, {}, {}
local function seen(p)
	local ok, v = pcall(function()
		return p.LocalTransparencyModifier
	end)
	return math.max(p.Transparency, ok and v or 0)
end
local function lookOf(p)
	return { p.Color:ToHex(), seen(p), p.Material.Name == "Neon" and 1 or 0 }
end
local was = {}
local function record()
	local f = #frames + 1
	local row = table.create(#parts * 12)
	local live = {}
	for _, p in game.Workspace:GetDescendants() do
		if p:IsA("BasePart") and p.CFrame.Position.Y > -100 and (p.CFrame.Position - look).Magnitude < 230 then
			local shown = seen(p) < 1
			-- (The emulator hands out a new wrapper for the same part each time: a number on it instead.)
			local i = p:GetAttribute("Film")
			if not i and shown then
				table.insert(parts, Gui.partOf(p))
				i = #parts
				p:SetAttribute("Film", i)
				was[i] = lookOf(p)
				parts[i].transparency = was[i][2]
				parts[i].neon = was[i][3]
			end
			if i then
				live[i] = p
				local l = lookOf(p)
				local w = was[i]
				if l[1] ~= w[1] or l[2] ~= w[2] or l[3] ~= w[3] then
					was[i] = l
					table.insert(looks, { f, i, l[1], l[2], l[3] })
				end
			end
		end
	end
	for i, p in live do
		local c = { p.CFrame:GetComponents() }
		local o = (i - 1) * 12
		for n = 1, 12 do
			row[o + n] = math.floor(c[n] * 1e4 + 0.5) / 1e4
		end
	end
	for n = 1, #parts * 12 do
		row[n] = row[n] or 0
	end
	table.insert(frames, row)
	table.insert(cams, { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z } })
end

local lampsOf = {}
local WARM = tonumber(process.env.WARM or "12")
local t = 0
while #frames < SECONDS * FPS and t < 90 do
	local dt = if started then DT else 1 / 30
	clock += dt
	t += dt
	local v = goal - pos
	if v.Magnitude < 2 then
		local ways = {}
		for _, o in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local x, z = d.xs[gi + o[1]], d.zs[gj + o[2]]
			if x and z and Chase.onStreet(d, (x + d.xs[gi]) / 2, (z + d.zs[gj]) / 2) then
				table.insert(ways, o)
			end
		end
		local o = ways[math.random(#ways)]
		gi, gj = gi + o[1], gj + o[2]
		goal = corner(gi, gj)
	elseif not started then
		heading = v.Unit
		pos += heading * math.min(30 * dt, v.Magnitude)
	end
	root.Position, root.CFrame = pos, CFrame.lookAt(pos, pos + heading)
	root.AssemblyLinearVelocity = heading * (if started then 0 else 30)
	if not started and t > WARM then
		target = pick()
		if target then
			started = t
		end
	end
	if started and target then
		local cf = poseOfTarget()
		if not cf then
			break
		end
		local p, face = cf.Position, cf.ZVector
		local back = tonumber(process.env.BACK or "30")
		local want = p - face * back + Vector3.new(0, back * 0.55, 0)
		local k = if #frames == 0 then 1 else 1 - math.exp(-3.2 * dt)
		eye = eye:Lerp(want, k)
		look = look:Lerp(p + face * 10 + Vector3.new(0, 1, 0), if #frames == 0 then 1 else 1 - math.exp(-7 * dt))
	else
		eye, look = pos - heading * 40 + Vector3.new(0, 30, 0), pos
	end
	cam.CFrame = CFrame.lookAt(eye, look)
	Crashes._tick()
	roads(dt, eye, pos, false)
	people(dt, eye, clock)
	Police._step(dt)
	if CarLamps then
		-- (Every car's lamps known once, its tail lamps by the same wrapper its brakes use.)
		for _, c in WorldLife._cars do
			if c.model and not lampsOf[c] then
				lampsOf[c] = true
				if CarSignals then
					CarSignals.brake(c.model, true)
					CarSignals.brake(c.model, false)
				end
				for _, p in c.model:GetDescendants() do
					if p:IsA("BasePart") and p:HasTag("CarLamp") and not (CarSignals and CarLamps.isTail(p)) then
						CarLamps.add(p)
					end
				end
			end
		end
		CarLamps.step(1, clock)
	end
	if started then
		record()
	end
end
assert(#frames > 0, "nothing to film")
-- (A part that turned up later: nowhere before.)
for _, row in frames do
	for n = #row + 1, #parts * 12 do
		row[n] = 0
	end
end

-- The streets round the whole way.
local still = {}
local lo, hi = Vector3.new(1e9, 0, 1e9), Vector3.new(-1e9, 0, -1e9)
for _, c in cams do
	lo = Vector3.new(math.min(lo.X, c.at[1]), 0, math.min(lo.Z, c.at[3]))
	hi = Vector3.new(math.max(hi.X, c.at[1]), 0, math.max(hi.Z, c.at[3]))
end
local function away(x, z)
	return math.max(lo.X - x, x - hi.X, lo.Z - z, z - hi.Z)
end
local function add(shape, cf, w, h, dd, color, t0, m)
	if color then
		table.insert(still, { shape, { cf:GetComponents() }, w, h, dd, (string.gsub(color, "#", "")), t0 or 0, if m == "Neon" then 1 else 0 })
	end
end
for _, p in Metro.fixed("winter") do
	if not p.hidden and away(p.x, p.z) < 2600 then
		add("Block", CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(p.rx or 0, 0, 0), p.w, p.h, p.d, p.c, p.t)
	end
end
for _, s in Metro.spots("winter") do
	local r = away(s.x, s.z)
	if r < 520 then
		local frame = CFrame.new(s.x, s.y - 0.6, s.z) * CFrame.Angles(0, s.yaw, 0)
		for _, p in s.pieces do
			if p.lod ~= "mid" and p.s ~= "Mesh" and (r < 260 or p.lod ~= "fine") then
				local cf = frame * CFrame.new(p.u, p.y, p.v) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(0, 0, p.rz or 0) * CFrame.Angles(p.rx or 0, 0, 0)
				add(if p.s == "Cylinder" or p.s == "Ball" or p.s == "Wedge" then p.s else "Block", cf, p.w, p.h, p.d, p.c, p.t, p.m)
			end
		end
	end
end
for _, q in Metro.towers(true) do
	if away(q[1], q[3]) < 1500 then
		add("Block", CFrame.new(q[1], q[2], q[3]) * CFrame.Angles(0, q[7], 0), q[4], q[5], q[6], q[8])
	end
end
fs.writeFile(OUT, serde.encode("json", { fps = FPS, parts = parts, frames = frames, looks = looks, cams = cams, still = still }))
print(`{#frames} frames from {math.floor(started * 10) / 10} s: {#parts} moving parts, {#looks} changes of light, {#still} still ones -> {OUT}`)
