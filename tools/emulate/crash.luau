--!nocheck
-- Crashes (client/Crashes) on Meridian City's streets: a stand-in for the player's car rams a city
-- car from behind, and the run checks that the car it hits is knocked on (shoved along, spun if hit
-- off centre), that the player's car is slowed, that the traffic behind stops for the wreck rather
-- than driving through it, and that the knocked car's driver pulls back into its lane and drives on.
--
--   lune run tools/emulate/crash.luau build/place.rbxl [speed] [offset]
--   (speed: the player's car, studs a second; offset: studs right of the car's middle it's aimed at)

local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local place = process.args[1] or "build/place.rbxl"
local SPEED = tonumber(process.args[2] or "60")
local OFFSET = tonumber(process.args[3] or "0")

local clock = 1000
roblox.implementMethod("Workspace", "GetServerTimeNow", function()
	return clock
end)
-- No world geometry here: nothing for a knocked car to hit or ride up on.
pcall(roblox.implementMethod, "Workspace", "Raycast", function()
	return nil
end)
pcall(roblox.implementMethod, "Camera", "WorldToViewportPoint", function(cam, p)
	local rel = cam.CFrame:PointToObjectSpace(p)
	return Vector3.new(0, 0, 0), rel.Z < 0
end)

local emu = Emu.load(place)
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local CityStreets = emu.require(RS.Shared.CityStreets)
local Builder = emu.require(RS.Shared.Models.Builder)
local Crash = emu.require(RS.Shared.Crash)

local world = roblox.Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Pitch", 1400)
world:SetAttribute("Rings", 2)
world:SetAttribute("Reach", 4700)
world.Parent = game.Workspace

local WorldLife = emu.require(Client.WorldLife)
local Crashes = emu.require(Client.Crashes)
local CarDrive = emu.require(Client.CarDrive)
-- (Plain crashes here: no police or fire engine holding the wreck, tools/emulate/emergency.luau.)
emu.require(Client.Emergency).CRASH_HIT = math.huge
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)
local roads = WorldLife.attach(world)

local d = CityStreets.MERIDIAN
local i, j = math.floor(#d.xs / 2), math.floor(#d.zs / 2)
local ex, ez = CityStreets.toWorld(d, d.xs[i] + 9, d.zs[j] - 95)
local tx, tz = CityStreets.toWorld(d, d.xs[i] - 4, d.zs[j] + 10)
local eye = Vector3.new(ex, d.y + 26, ez)
game.Workspace.CurrentCamera.CFrame = CFrame.lookAt(eye, Vector3.new(tx, d.y + 2, tz))

-- The player's car: a 7 x 15 box, driven straight (no CarDrive here: its hits are added in).
local HL, HW = 7.5, 3.5
local drv = nil
local hits, shakes = 0, 0
CarDrive.knock = function(dvx, dvz)
	print(`    hit: speed change {string.format("%.1f, %.1f", dvx, dvz)}`)
	drv.vx += dvx
	drv.vz += dvz
	hits += 1
end
CarDrive.nudge = function(dx, dz)
	drv.x += dx
	drv.z += dz
end
CarDrive.shake = function()
	shakes += 1
end
Crashes._driver = function()
	if not drv then
		return nil
	end
	local m = Crash.mass(HL, HW)
	return {
		box = Crash.box(drv.x, drv.z, drv.fx, drv.fz, HL, HW),
		body = { vx = drv.vx, vz = drv.vz, w = 0, m = m, i = math.huge },
		at = Vector3.new(drv.x, d.y, drv.z),
	}
end

local cars = WorldLife._cars
local dt = 1 / 30
local function step()
	clock += dt
	Crashes._tick()
	if drv then
		drv.x += drv.vx * dt
		drv.z += drv.vz * dt
	end
	roads(dt, eye, nil, false)
end

-- Let the traffic settle, then pick a city car near the camera that's moving.
for _ = 1, 90 do
	step()
end
local target = nil
for _, c in cars do
	if c.net.district and c.shown and not c.taken and c.v > 20 and (c.shown.Position - eye).Magnitude < 400 then
		target = c
		break
	end
end
assert(target, "no city car moving near the camera")
local pose = target.shown
local fwd = pose.ZVector
local right = Vector3.new(fwd.Z, 0, -fwd.X)
local start = pose.Position - fwd * 22 + right * OFFSET
drv = { x = start.X, z = start.Z, fx = fwd.X, fz = fwd.Z, vx = fwd.X * (target.v + SPEED), vz = fwd.Z * (target.v + SPEED) }
local speed0 = math.sqrt(drv.vx ^ 2 + drv.vz ^ 2)
print(`ramming {target.uid} ({target.model:GetAttribute("Model")}) at {math.floor(speed0)} studs/s, it at {math.floor(target.v)}`)

local problems = {}
local knockedAt, maxAway, maxSpin, recoveredAt, respawned = nil, 0, 0, nil, false
local lanePose = nil
local through = 0
for k = 1, 30 * 14 do
	step()
	local t = k * dt
	if drv and t > 1.2 then
		-- The player brakes and stops after the hit.
		drv.vx *= 0.9
		drv.vz *= 0.9
	end
	if Crashes.knocked(target.uid) then
		if not knockedAt then
			knockedAt = t
			pose = target.shown
			lanePose = nil
			print(`  knocked at {string.format("%.2f", t)} s; the player's car now {math.floor(math.sqrt(drv.vx ^ 2 + drv.vz ^ 2))} studs/s`)
		end
		local at = target.shown
		local away = (at.Position - pose.Position).Magnitude
		maxAway = math.max(maxAway, away)
		local turn = math.acos(math.clamp(at.ZVector:Dot(fwd), -1, 1))
		maxSpin = math.max(maxSpin, turn)
		-- Nobody drives through the wreck.
		local wbox = Crash.box(at.Position.X, at.Position.Z, at.ZVector.X, at.ZVector.Z, 6, 2.6)
		for _, o in cars do
			if o ~= target and o.shown and not o.taken and not Crashes.knocked(o.uid) then
				local p = o.shown.Position
				local h = Crash.hit(wbox, Crash.box(p.X, p.Z, o.shown.ZVector.X, o.shown.ZVector.Z, 6, 2.6))
				if h and h.depth > 1.5 then
					through += 1
				end
			end
		end
	elseif knockedAt and not recoveredAt then
		recoveredAt = t
		if not target.shown then
			respawned = true
		end
		drv = nil
	end
end
print(`  hits on the player's car: {hits}, camera shakes: {shakes}`)
print(`  knocked car: furthest {string.format("%.1f", maxAway)} studs from where it was hit, turned up to {math.floor(math.deg(maxSpin))} deg`)
if recoveredAt then
	print(`  back in traffic at {string.format("%.1f", recoveredAt)} s{if respawned then " (sent elsewhere, out of sight)" else ""}; now {math.floor(target.v)} studs/s`)
end
print(`  frames another car overlapped the wreck: {through}`)
if not knockedAt then
	table.insert(problems, "the car was never knocked")
end
if hits == 0 then
	table.insert(problems, "the player's car felt nothing")
end
if knockedAt and maxAway < 8 then
	table.insert(problems, "the knocked car barely moved")
end
if knockedAt and not recoveredAt then
	table.insert(problems, "the knocked car never rejoined the traffic")
end
if through > 0 then
	table.insert(problems, "another car drove through the wreck")
end
if #problems > 0 then
	print("PROBLEMS:\n  " .. table.concat(problems, "\n  "))
	process.exit(1)
end
print("ok")
