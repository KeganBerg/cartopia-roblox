--!nocheck
-- Crashes (client/Crashes) on Velora City's streets: a stand-in for the player's car rams a city
-- car from behind, and the run checks that the car it hits is knocked on (shoved along, spun if hit
-- off centre), that the player's car is slowed, that the traffic behind stops for the wreck rather
-- than driving through it, and that the knocked car's driver pulls back into its lane and drives on.
--
--   lune run tools/emulate/crash.luau build/place.rbxl [speed] [offset] [none: no parked car]
--   (speed: the player's car, studs a second; offset: studs right of the car's middle it's aimed at)

local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Vector3, CFrame, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum

local place = process.args[1] or "build/place.rbxl"
local SPEED = tonumber(process.args[2] or "60")
local OFFSET = tonumber(process.args[3] or "0")

local clock = 1000
_G.serverTimeNow = (function()
	return clock
end)
-- No world geometry here: nothing for a knocked car to hit or ride up on. (But for the hill the last parked car's on.)
local hill = nil
pcall(roblox.implementMethod, "Workspace", "Raycast", function(_, from, way)
	if not hill or way.X ~= 0 or way.Z ~= 0 then
		return nil
	end
	return { Position = Vector3.new(from.X, hill.y + (from.X - hill.x) * 0.15, from.Z), Normal = Vector3.new(-0.15, 1, 0).Unit }
end)
pcall(roblox.implementMethod, "Camera", "WorldToViewportPoint", function(cam, p)
	local rel = cam.CFrame:PointToObjectSpace(p)
	return Vector3.new(0, 0, 0), rel.Z < 0
end)

-- Solid parts the check puts down (a parked car's box) are found by plain box overlap, square to
-- the world (enough for the upright boxes used here).
local solidParts = {}
pcall(roblox.implementMethod, "Workspace", "GetPartBoundsInBox", function(_, cf, size)
	local out = {}
	local c = cf.Position
	for _, p in solidParts do
		if not p.CanCollide then
			continue
		end
		local pc, sz = p.CFrame, p.Size
		local q = pc.Position
		local function ext(a)
			return math.abs(pc.XVector[a]) * sz.X + math.abs(pc.YVector[a]) * sz.Y + math.abs(pc.ZVector[a]) * sz.Z
		end
		local function qext(a)
			return math.abs(cf.XVector[a]) * size.X + math.abs(cf.YVector[a]) * size.Y + math.abs(cf.ZVector[a]) * size.Z
		end
		if math.abs(q.X - c.X) < (ext("X") + qext("X")) / 2 and math.abs(q.Z - c.Z) < (ext("Z") + qext("Z")) / 2 and math.abs(q.Y - c.Y) < (ext("Y") + qext("Y")) / 2 then
			table.insert(out, p)
		end
	end
	return out
end)

local emu = Emu.load(place)
local game = emu.game
-- (client/Crashes and the player's settings ask who's playing.)
local me = roblox.Instance.new("Player")
me.UserId = 1
game:GetService("Players").LocalPlayer = me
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
		floor = d.y,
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
-- (The city's traffic is light: one may take a while to come by.)
local target = nil
for _ = 1, 30 * 60 do
	for _, c in cars do
		if c.net.district and c.shown and not c.taken and not c.service and c.v > 20 and (c.shown.Position - eye).Magnitude < 400 and math.abs(c.shown.Position.Y - d.y) < 3 then
			target = c
			break
		end
	end
	if target then
		break
	end
	step()
end
assert(target, "no city car moving near the camera")
local pose = target.shown
local fwd = pose.ZVector
local right = Vector3.new(fwd.Z, 0, -fwd.X)
local start = pose.Position - fwd * 22 + right * OFFSET
drv = { x = start.X, z = start.Z, fx = fwd.X, fz = fwd.Z, vx = fwd.X * (target.v + SPEED), vz = fwd.Z * (target.v + SPEED) }
-- A parked car at the kerb a little way ahead, on the side the hit shoves it towards.
local PARKED = process.args[4] ~= "none"
local parkedBox = nil
if PARKED then
	local side = if OFFSET >= 0 then -1 else 1
	local at = pose.Position + fwd * 30 + right * side * 9.5
	local part = roblox.Instance.new("Part")
	part.Name = "ParkedCar"
	part.Anchored = true
	part.CanCollide = true
	part.Size = Vector3.new(6.5, 5, 15)
	part.CFrame = CFrame.new(at + Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, math.atan2(fwd.X, fwd.Z), 0)
	part.Parent = game.Workspace
	table.insert(solidParts, part)
	parkedBox = Crash.box(at.X, at.Z, fwd.X, fwd.Z, 7.5, 3.25)
	print(`  a parked car {side > 0 and "right" or "left"} of the lane, 30 studs ahead`)
end
local speed0 = math.sqrt(drv.vx ^ 2 + drv.vz ^ 2)
print(`ramming {target.uid} ({target.model:GetAttribute("Model")}) at {math.floor(speed0)} studs/s, it at {math.floor(target.v)}`)

local problems = {}
-- (The camera's behind the player's car, as in the game: cars out of view are drawn less often.)
eye = Vector3.new(drv.x, d.y + 14, drv.z) - fwd * 40
game.Workspace.CurrentCamera.CFrame = Emu.lookAt(eye, pose.Position)
local knockedAt, maxAway, maxSpin, recoveredAt, respawned = nil, 0, 0, nil, false
local lanePose = nil
local through = 0
local intoParked = 0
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
		-- Never inside the parked car.
		if parkedBox then
			local h = Crash.hit(Crashes._box(target.uid) or Crash.box(at.Position.X, at.Position.Z, at.ZVector.X, at.ZVector.Z, 6, 2.6), parkedBox)
			if h and h.depth > 1 then
				intoParked += 1
			end
		end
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
print(`  frames another car overlapped the wreck: {through}; frames inside the parked car: {intoParked}`)
if not knockedAt then
	table.insert(problems, "the car was never knocked")
end
if hits == 0 then
	table.insert(problems, "the player's car felt nothing")
end
if knockedAt and maxAway < 8 and not PARKED then
	table.insert(problems, "the knocked car barely moved")
end
if knockedAt and not recoveredAt then
	table.insert(problems, "the knocked car never rejoined the traffic")
end
if through > 0 then
	table.insert(problems, "another car drove through the wreck")
end
if intoParked > 0 then
	table.insert(problems, "the knocked car went into the parked car")
end
-- The player's own car into a lamp post (a cylinder turned upright, as the city builds them):
-- it stops against it, never sinks in.
do
	local here = Vector3.new(eye.X, d.y, eye.Z) + Vector3.new(0, 0, 400)
	local post = roblox.Instance.new("Part")
	post.Name = "LampPost"
	post.Anchored = true
	post.CanCollide = true
	post.Shape = Enum.PartType.Cylinder
	post.Size = Vector3.new(16, 1.2, 1.2)
	post.CFrame = CFrame.new(here + Vector3.new(0, 8, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	post.Parent = game.Workspace
	table.insert(solidParts, post)
	drv = { x = here.X + 1, z = here.Z - 30, fx = 0, fz = 1, vx = 0, vz = 40 }
	local deepest = 0
	for _ = 1, 60 do
		step()
		local box = Crash.box(drv.x, drv.z, drv.fx, drv.fz, HL, HW)
		local h = Crash.hit(box, Crash.box(here.X, here.Z, 0, 1, 0.6, 0.6))
		if h then
			deepest = math.max(deepest, h.depth)
		end
	end
	print(`  into a lamp post at 40 studs/s: deepest {string.format("%.2f", deepest)} studs in, now {string.format("%.1f", drv.vz)} studs/s`)
	if deepest > 1.5 or drv.vz > 5 then
		table.insert(problems, "the player's car drove into the lamp post")
	end
	drv = nil
end
-- A car parked at the kerb (client/CityProps marks them "Parked"): hit, it's shoved and stays
-- where it stops.
for _, sloping in { false, true } do
	local here = Vector3.new(eye.X, d.y, eye.Z) + Vector3.new(60, 0, if sloping then 900 else 400)
	hill = if sloping then { x = here.X, y = here.Y } else nil
	local m = roblox.Instance.new("Model")
	m.Name = "ParkedCar"
	m:SetAttribute("Parked", true)
	local body = roblox.Instance.new("Part")
	body.Anchored = true
	body.CanCollide = true
	body.Size = Vector3.new(6, 4.5, 14)
	body.CFrame = CFrame.new(here + Vector3.new(0, 2.25, 0))
	body.Parent = m
	m.PrimaryPart = body
	m.Parent = game.Workspace
	table.insert(solidParts, body)
	local start = m:GetPivot().Position
	drv = { x = here.X + 1.5, z = here.Z - 30, fx = 0, fz = 1, vx = 0, vz = 50 }
	local deepest, jerk, was = 0, 0, m:GetPivot().UpVector
	for k = 1, 30 * 5 do
		step()
		local up = m:GetPivot().UpVector
		jerk, was = math.max(jerk, math.deg((up - was).Magnitude)), up
		if k > 40 then
			drv.vx *= 0.8
			drv.vz *= 0.8
		end
		local at = m:GetPivot().Position
		local h = Crash.hit(Crash.box(drv.x, drv.z, drv.fx, drv.fz, HL, HW), Crash.box(at.X, at.Z, 0, 1, 6.5, 2.8))
		if h then
			deepest = math.max(deepest, h.depth)
		end
	end
	local moved = (m:GetPivot().Position - start).Magnitude
	local rest = m:GetPivot().Position
	for _ = 1, 30 * 6 do
		step()
	end
	local after = (m:GetPivot().Position - rest).Magnitude
	print(`  parked car hit at 50 studs/s: shoved {string.format("%.1f", moved)} studs, deepest {string.format("%.2f", deepest)} in; moved {string.format("%.1f", after)} studs in the 6 s after (stays put)`)
	if sloping then
		local lean = math.deg(math.acos(math.min(1, m:GetPivot().UpVector:Dot(Vector3.new(-0.15, 1, 0).Unit))))
		print(string.format("  on a hill: it rests %.1f degrees off the slope, tipping at most %.1f a frame", lean, jerk))
		if lean > 1 then
			table.insert(problems, "on a hill, the parked car didn't settle along the slope")
		end
	end
	if moved < 4 then
		table.insert(problems, "the parked car wasn't shoved")
	end
	if deepest > 1.5 then
		table.insert(problems, "the player's car sank into the parked car")
	end
	if after > 0.5 then
		table.insert(problems, "the parked car didn't stay where it stopped")
	end
	drv = nil
end
if #problems > 0 then
	print("PROBLEMS:\n  " .. table.concat(problems, "\n  "))
	process.exit(1)
end
print("ok")
