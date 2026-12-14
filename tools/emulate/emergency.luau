--!nocheck
-- Emergencies in Meridian City (client/Emergency): a stand-in for the player's car runs into
-- someone on a street (hurt) or rams a city car (crash), and the run follows the call through:
--   hurt:  the person's knocked flying (client/Ragdoll), the ambulance is sent from the hospital
--          (or in from out of sight, on the way from there, when it's far), drives there with its
--          siren on, parks by them; the paramedic gets out, helps them up and in, and it drives off.
--   crash: the wreck smokes and stays put; the police car and the fire engine come, park behind it,
--          the hose goes on; the scene's cleared, the wreck's driver carries on and so do they.
-- Lune has no physics, so the ragdoll is stopped where it was hit after a moment.
--
--   lune run tools/emulate/emergency.luau build/place.rbxl [hurt|crash] [near|far]
--   (near: a street by the civic blocks; far: across the city from them)

local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local place = process.args[1] or "build/place.rbxl"
local KIND = process.args[2] or "hurt"
local WHERE = process.args[3] or "near"

local clock = 1000
roblox.implementMethod("Workspace", "GetServerTimeNow", function()
	return clock
end)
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
local CityServices = emu.require(RS.Shared.CityServices)
local Builder = emu.require(RS.Shared.Models.Builder)
local Crash = emu.require(RS.Shared.Crash)

local world = roblox.Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Pitch", 1400)
world:SetAttribute("Rings", 2)
world:SetAttribute("Reach", 4700)
world.Parent = game.Workspace

local WorldLife = emu.require(Client.WorldLife)
local CityLife = emu.require(Client.CityLife)
local Crashes = emu.require(Client.Crashes)
local CarDrive = emu.require(Client.CarDrive)
local Emergency = emu.require(Client.Emergency)
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)
local roads = WorldLife.attach(world)
local city = CityLife.attach()

-- The camera over a street: near the civic blocks (Metro u -380..380, v first two rows), or far
-- across the city from them.
local d = CityStreets.MERIDIAN
local i, j
if WHERE == "near" then
	i, j = math.floor(#d.xs / 2) - 1, 3
else
	i, j = #d.xs - 3, #d.zs - 2
end
local X, Z = d.xs[i], d.zs[j]
local ex, ez = CityStreets.toWorld(d, X + 9, Z - 95)
local tx, tz = CityStreets.toWorld(d, X - 4, Z + 10)
local eye = Vector3.new(ex, d.y + 26, ez)
game.Workspace.CurrentCamera.CFrame = CFrame.lookAt(eye, Vector3.new(tx, d.y + 2, tz))

local HL, HW = 7.5, 3.5
local drv = nil
CarDrive.knock = function(dvx, dvz)
	if drv then
		drv.vx += dvx
		drv.vz += dvz
	end
end
CarDrive.nudge = function() end
CarDrive.shake = function() end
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
local walkers = CityLife._walkers
local dt = 1 / 20
local problems = {}
local function problem(msg)
	if #problems < 20 then
		table.insert(problems, msg)
	end
end
local function step()
	clock += dt
	Crashes._tick()
	if drv then
		drv.x += drv.vx * dt
		drv.z += drv.vz * dt
	end
	roads(dt, eye, nil, false)
	city(dt, eye, clock)
end

for _ = 1, 20 * 6 do
	step()
end

local hospital, police, firehouse
for _, b in CityServices.buildings() do
	if b.id == "hospital" then
		hospital = Vector3.new(b.x, 0, b.z)
	elseif b.id == "police" then
		police = Vector3.new(b.x, 0, b.z)
	elseif b.id == "firehouse" then
		firehouse = Vector3.new(b.x, 0, b.z)
	end
end
local function flat(a, b)
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local target = nil
if KIND == "hurt" then
	-- Someone walking on a sidewalk near the camera, run into at 45 studs a second.
	for _, w in walkers do
		if w.state == "walk" and w.d and w.bones then
			local wx, wz = CityStreets.toWorld(w.d, w.x, w.z)
			if flat(Vector3.new(wx, 0, wz), eye) < 160 then
				target = w
				break
			end
		end
	end
	assert(target, "nobody walking near the camera")
	local wx, wz = CityStreets.toWorld(target.d, target.x, target.z)
	local dir = Vector3.new(1, 0, 0.3).Unit
	local start = Vector3.new(wx, 0, wz) - dir * 14
	drv = { x = start.X, z = start.Z, fx = dir.X, fz = dir.Z, vx = dir.X * 45, vz = dir.Z * 45 }
	print(`running into {target.person.id} at 45 studs/s`)
else
	for _, c in cars do
		if c.net.district and c.shown and not c.taken and not c.service and c.v > 20 and flat(c.shown.Position, eye) < 400 then
			target = c
			break
		end
	end
	assert(target, "no city car moving near the camera")
	local pose = target.shown
	local fwd = pose.ZVector
	local start = pose.Position - fwd * 22
	drv = { x = start.X, z = start.Z, fx = fwd.X, fz = fwd.Z, vx = fwd.X * (target.v + 60), vz = fwd.Z * (target.v + 60) }
	print(`ramming {target.uid} at {math.floor(target.v + 60)} studs/s`)
end

local t = 0
local seen = {}
local function once(key, msg)
	if not seen[key] then
		seen[key] = t
		print(string.format("  %5.1f s  %s", t, msg))
	end
end
local call, units = nil, {}
local startAt = {}
local maxSiren = 0
for k = 1, 20 * 140 do
	step()
	t = k * dt
	if drv and t > 1 then
		drv = nil -- (the player drives off)
	end
	if KIND == "hurt" then
		if target.state == "fly" then
			once("fly", "knocked flying")
			if target.rag and t > 0.4 then
				-- (No physics here: it comes to rest where it is.)
				for _, b in target.rag.bodies do
					b.AssemblyLinearVelocity = Vector3.zero
					b.AssemblyAngularVelocity = Vector3.zero
				end
			end
		elseif target.state == "down" then
			once("down", "lying still")
		elseif target.state == "rise" then
			once("rise", "getting up")
		elseif target.state == "stand" then
			once("stand", "on their feet")
		elseif target.state == "off" then
			once("off", if target.led then "walking to the ambulance" else "walking off alone")
		elseif target.state == "gone" and seen.off then
			once("gone", "gone (aboard, or off out of sight)")
		end
	end
	for _, c in Emergency.calls() do
		if not call then
			call = c
			once("call", `{c.kind} call made`)
		end
	end
	if call then
		for _, c in cars do
			if c.job and c.job.call == call and not units[c.uid] then
				units[c.uid] = c
				local from = (c.net.frame * CFrame.new(if c.along == "x" then c.s else c.line, 0, if c.along == "z" then c.s else c.line)).Position
				startAt[c.uid] = from
				local home = if c.uid:find("ambulance") then hospital elseif c.uid:find("police") then police else firehouse
				once("sent" .. c.uid, `{c.uid} sent, starting {math.floor(flat(from, home))} studs from its station, {math.floor(flat(from, call.pos))} from the call`)
			end
		end
		for uid, c in units do
			if process.env.TRACE and c.job and k % 40 == 0 then
				print(string.format("      %s %s line %d s %d dir %d v %.0f hold %s turn %d goal %s %d %d", uid, c.along, c.line, c.s, c.dir, c.v, tostring(c.hold), c.turn, c.job.along, c.job.line, c.job.s))
			end
			if process.env.TRACE and c.job and k % 200 == 0 and c.hold then
				for _, o in cars do
					if o ~= c and o.net == c.net and o.along ~= c.along and math.abs(o.line - (c.plan or 0)) < 1 then
						print(string.format("         cross: %s s %d dir %d v %.0f gap %.0f job %s", o.uid, o.s, o.dir, o.v, (c.line - o.s) * o.dir, tostring(o.job ~= nil)))
					end
				end
			end
			if c.job and c.job.parked then
				local p = c.shown or c.model:GetPivot()
				once("parked" .. uid, `{uid} parked {math.floor(flat(p.Position, call.pos))} studs from it`)
			end
			if not c.job and seen["parked" .. uid] then
				once("left" .. uid, `{uid} drove off`)
			end
		end
		if call.state == "there" then
			once("there", "on the scene")
		end
		if call.state == "done" then
			once("done", "call over")
		end
	end
	if KIND == "crash" and call then
		local smoke = target.model:FindFirstChild("WreckSmoke", true)
		if smoke then
			once("smoke", "the wreck smokes")
		end
		if game.Workspace:FindFirstChild("Hose") then
			once("hose", "hose on the wreck")
		end
		if not Crashes.knocked(target.uid) and seen.there then
			once("cleared", "wreck back in traffic")
		end
	end
	if seen.done and t > seen.done + 6 then
		break
	end
end
if not call then
	problem("no call was made")
end
if call and not seen.there then
	problem("nobody got there")
end
if call and not seen.done then
	problem("the call never ended")
end
if call and seen.there and seen.call and seen.there - seen.call > 70 then
	problem(`too slow: {math.floor(seen.there - seen.call)} s to get there`)
end
if KIND == "hurt" then
	if not seen.fly then
		problem("the person wasn't knocked over")
	end
	if call and not seen.gone then
		problem("the person wasn't taken aboard")
	end
else
	if not seen.smoke then
		problem("no smoke from the wreck")
	end
	if not seen.hose then
		problem("the fire engine's hose never came on")
	end
end
for uid in units do
	if not seen["left" .. uid] then
		problem(`{uid} never drove off`)
	end
end
if #problems > 0 then
	print("PROBLEMS:\n  " .. table.concat(problems, "\n  "))
	process.exit(1)
end
print("ok")
