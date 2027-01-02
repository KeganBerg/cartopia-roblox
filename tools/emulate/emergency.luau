--!nocheck
-- Emergencies in Velora City (client/Emergency): a stand-in for the player's car runs into
-- someone on a street (hurt) or rams a city car (crash), and the run follows the call through:
--   hurt:  the person's knocked flying (client/Ragdoll), the ambulance is sent from the hospital
--          (or in from out of sight, on the way from there, when it's far), drives there with its
--          siren on, parks by them; the paramedic gets out, helps them up and in, and it drives off.
--   crash: the wreck smokes and stays put; the police car and the fire engine come, park behind it,
--          the hose goes on; the scene's cleared, the wreck's driver carries on and so do they.
-- Lune has no physics, so the ragdoll is stopped where it was hit after a moment.
--
--   bike:  a motorcyclist is rammed: the bike tumbles off on its own, the rider's thrown and the
--          ambulance comes for them as for anyone knocked over.
--
--   lune run tools/emulate/emergency.luau build/place.rbxl [hurt|crash|bike] [near|far]
--   FILM=build/scene.json films it from a second before they get there, for tools/emulate/film.mjs
--   (the camera's numbers are from the first vehicle there: +Z ahead of it); FILM_LONG=<seconds>.
--   (near: a street by the civic blocks; far: across the city from them)

local process = require("@lune/process")
local roblox = require("@lune/roblox")
-- (Our own clock, registered before the emulator's.)
local clock = 1000
_G.serverTimeNow = (function()
	return clock
end)
local Emu = require("./roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local place = process.args[1] or "build/place.rbxl"
local KIND = process.args[2] or "hurt"
local WHERE = process.args[3] or "near"

pcall(roblox.implementMethod, "Workspace", "Raycast", function()
	return nil
end)
pcall(roblox.implementMethod, "Camera", "WorldToViewportPoint", function(cam, p)
	local rel = cam.CFrame:PointToObjectSpace(p)
	return Vector3.new(0, 0, 0), rel.Z < 0
end)

-- (No solid street props here: nothing to stop against.)
pcall(roblox.implementMethod, "Workspace", "GetPartBoundsInBox", function()
	return {}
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
local CarDoor = emu.require(Client.CarDoor)
Emu.fakeMeshPacks(emu)
-- (Shapes of a model build that hasn't been published, such as the ambulance's back doors: taken as
-- uploaded. NODOOR=1 leaves them out, as before the publish.)
if not process.env.NODOOR then
	for _, m in emu.require(RS.Shared.Models.Meshes).MESHES do
		m.asset = if m.asset == 0 then 1 else m.asset
	end
end
Builder.loadMeshes(1)
-- (People ease from pose to pose by this run's clock, not by how long the run takes.)
do
	local Motion = emu.require(Client.PeopleMotion)
	local pose = Motion.pose
	Motion.pose = function(fig, what, _, ...)
		return pose(fig, what, clock, ...)
	end
end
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
		floor = d.y,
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
	CarDoor._step(dt)
end

for _ = 1, 20 * 6 do
	step()
end

-- A picture of the scene (env SHOT=<file.json>, SHOT_AT=<seconds after arriving>): the streets
-- and shops round it, the cars, people and riders, for tools/emulate/render.mjs.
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
	for _, folder in { "RoadTraffic", "CityPeople", "Riders", "Workspace" } do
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
	local wait = 0
	while KIND == "bike" and wait < 20 * 60 do
		local found = false
		for _, c in cars do
			if c.rider and c.net.district and c.shown and c.v > 20 and flat(c.shown.Position, eye) < 400 then
				found = true
			end
		end
		if found then
			break
		end
		step()
		wait += 1
	end
	for _, c in cars do
		if (KIND ~= "bike" or c.rider) and c.net.district and c.shown and not c.taken and not c.service and c.v > 20 and flat(c.shown.Position, eye) < 400 then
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
local riderSeen = nil
local tallest, tallestOf = 0, ""
local doorsSeen, fastest, medicAt = false, 0, nil
-- FILM: every part near the first vehicle there, each frame, measured from it.
local film = require("./filmer").new(game)
local function take(pose)
	film.take(pose, 26, function(x, folder)
		if folder == world or folder.Name == "CityLights" then
			return true
		end
		-- (Only who the scene's about: passers-by stroll in front of it.)
		local who = folder.Name == "CityPeople" and x:FindFirstAncestorOfClass("Model")
		local m = CityLife._medic()
		return who and not ((target.fig and who == target.fig.model) or (m and who == m.fig.model))
	end)
end
local filmAt = nil
t = 0
while t < 140 do
	if process.env.FILM and filmAt then
		dt = 1 / 30
	end
	step()
	t += dt
	local k = math.round(t * 20)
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
		-- (The call this run is about: a bike ram's rider is a hurt call, though the car can go on
		-- into another and make a crash call too.)
		if not call and c.kind == (if KIND == "crash" then "crash" else "hurt") then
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
	if KIND == "bike" then
		if game.Workspace:FindFirstChild("KnockedBike") then
			once("bike", "the bike tumbles off on its own")
		end
		for _, w in walkers do
			if w.temp then
				once("rider" .. w.state, `rider: {w.state}`)
				riderSeen = w
			end
		end
		if riderSeen and riderSeen.fade == 2 then
			once("ridergone", "rider gone")
		end
		if riderSeen and riderSeen.rag and t > (seen.riderfly or 0) + 0.4 then
			for _, b in riderSeen.rag.bodies do
				b.AssemblyLinearVelocity = Vector3.zero
				b.AssemblyAngularVelocity = Vector3.zero
			end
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
	-- (Nobody on the scene may leap: the paramedic climbs down and up, and walks.)
	for _, m in { CityLife._medic() } do
		if m.state ~= "off" then
			local at = m.at + Vector3.new(0, m.up or 0, 0)
			if medicAt and m.fade == 0 then
				fastest = math.max(fastest, (at - medicAt).Magnitude / dt)
			end
			medicAt = at
			once("medic" .. m.state, `paramedic: {m.state}`)
			doorsSeen = doorsSeen or m.door ~= nil
			-- (Nobody's head goes through its roof.)
			for _, who in { if m.up > 2 then m.fig else false, if m.patient and (m.patient.up or 0) > 0.6 then m.patient.fig else false } do
				for _, x in if who then who.model:GetDescendants() else {} do
					if x:IsA("BasePart") and x.CFrame.Position.Y < call.pos.Y + 30 then
						-- (Its top as if it were an egg: a head and its hair are round.)
						local cf, half = x.CFrame, x.Size / 2
						local up = math.sqrt((cf.XVector.Y * half.X) ^ 2 + (cf.YVector.Y * half.Y) ^ 2 + (cf.ZVector.Y * half.Z) ^ 2)
						local top = cf.Position.Y + up - call.car:GetPivot().Position.Y
						if top > tallest then
							tallest, tallestOf = top, `{if who == m.fig then "paramedic" else "patient"} {x.Name}, {if who.skirt then "skirt" else "no skirt"}, {if who.human then "human" else "blocky"}, up {m.patient and m.patient.up}`
						end
					end
				end
			end
		end
	end
	if call and not seen.near and t > seen.call + 2 then
		-- (The player comes over to look: the doors are only drawn for someone near.)
		once("near", "the camera comes near")
		eye = call.pos + Vector3.new(14, 9, 20)
		game.Workspace.CurrentCamera.CFrame = CFrame.lookAt(eye, call.pos)
	end
	if process.env.FILM and call and call.car then
		filmAt = filmAt or t
		local m = CityLife._medic()
		if (not m or m.state ~= "out") and t < filmAt + tonumber(process.env.FILM_LONG or "30") then
			take(call.car:GetPivot())
		end
	end
	if process.env.SHOT and seen.there and not seen.shot and t >= seen.there + tonumber(process.env.SHOT_AT or "3") then
		once("shot", "picture taken")
		local centre = call.rear or call.pos
		shot(centre, process.env.SHOT)
		-- From behind the first vehicle there, up a little, over the street.
		local first = nil
		for _, c in units do
			first = first or c
		end
		local pose = first.shown or first.model:GetPivot()
		local mid = (call.pos + pose.Position) / 2
		local from = (pose * CFrame.new(-9, 15, -38)).Position
		local serde = require("@lune/serde")
		print("  shot camera: " .. serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { mid.X, mid.Y + 1, mid.Z }, fov = 50, far = 6000 }))
	end
	if seen.done and t > seen.done + 6 then
		break
	end
end
if process.env.FILM then
	film.save(process.env.FILM, 30)
end
if KIND ~= "crash" then
	print(string.format("paramedic's fastest move %.0f studs a second, %s", fastest, if doorsSeen then "through the back doors" else "no doors"))
	print(string.format("highest head in the ambulance %.1f studs (its roof is 7.5): %s", tallest, tallestOf))
	if tallest > 7.55 then
		problem("a head went through the ambulance's roof")
	end
	if fastest > 30 then
		problem("the paramedic leapt")
	end
	if not doorsSeen and not process.env.NODOOR then
		problem("the ambulance's doors never opened")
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
elseif KIND == "bike" then
	if not seen.bike then
		problem("the bike didn't tumble off")
	end
	if not seen.riderfly then
		problem("the rider wasn't thrown")
	end
	if call and not seen.ridergone then
		problem("the rider wasn't taken aboard")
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
