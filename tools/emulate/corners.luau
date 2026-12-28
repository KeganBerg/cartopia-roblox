--!nocheck
-- How client/WorldLife's traffic takes its corners: runs the traffic round a camera (in Velora or
-- out on the world roads) and measures each car as it's drawn, frame to frame: how fast it moves on
-- screen against the speed it's meant to be going (a car "zipping" round a corner shows up as drawn
-- speed well over its own), how hard it slows down and speeds up, and how fast it swings round.
-- Writes every turning car's speed trace to a CSV for a graph.
--
--   lune run tools/emulate/corners.luau build/place.rbxl [meridian|world] [seconds] [out.csv]

local fs = require("@lune/fs")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local place = process.args[1] or "build/place.rbxl"
local where = process.args[2] or "meridian"
local SECONDS = tonumber(process.args[3] or "60")
local out = process.args[4] or "build/corners.csv"

local clock = 1000
_G.serverTimeNow = (function()
	return clock
end)

pcall(roblox.implementMethod, "Camera", "WorldToViewportPoint", function(cam, p)
	local rel = cam.CFrame:PointToObjectSpace(p)
	return Vector3.new(0, 0, 0), rel.Z < 0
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
local roads = WorldLife.attach(world)
local city = CityLife.attach()

local eye
if where == "world" then
	eye = Vector3.new(700, 60, 700)
else
	local d = CityStreets.MERIDIAN
	local i, j = math.floor(#d.xs / 2), math.floor(#d.zs / 2)
	local ex, ez = CityStreets.toWorld(d, d.xs[i], d.zs[j])
	eye = Vector3.new(ex, d.y + 40, ez)
end
game.Workspace.CurrentCamera.CFrame = CFrame.lookAt(eye, eye + Vector3.new(0, -1, 1))

local dt = 1 / 30
local steps = math.floor(SECONDS / dt)
local last = {}
local lastSpeed = {}
local lastYaw = {}
local turning = {}
local rows = { "car,t,drawn,sim,yawrate,x,z" }
local worst = { zip = 0, zipCar = "", slow = 0, slowCar = "", yaw = 0, turns = 0, frames = 0 }
local function yawOf(cf)
	local l = cf.LookVector
	return math.atan2(l.X, l.Z)
end
for k = 1, steps do
	clock += dt
	roads(dt, eye, nil, false)
	city(dt, eye, clock)
	for _, c in WorldLife._cars do
		local key = c.uid
		if c.taken or c.idle > 0 or not c.shown or c.v ~= c.v then
			last[key] = nil
			continue
		end
		local cf = c.shown
		local p = cf.Position
		local prev = last[key]
		last[key] = { p = p, along = c.along, line = c.line, net = c.net.name }
		if not prev or prev.net ~= c.net.name or (p - prev.p).Magnitude > 60 or k < 30 then
			lastSpeed[key], lastYaw[key] = nil, nil
			continue
		end
		local drawn = Vector3.new(p.X - prev.p.X, 0, p.Z - prev.p.Z).Magnitude / dt
		local yaw = yawOf(cf)
		local yr = 0
		if lastYaw[key] then
			local dy = (yaw - lastYaw[key] + math.pi) % (2 * math.pi) - math.pi
			yr = math.abs(dy) / dt
		end
		lastYaw[key] = yaw
		local swinging = yr > 0.05
		if swinging then
			turning[key] = clock
		end
		local nearTurn = turning[key] and clock - turning[key] < 4
		worst.frames += 1
		if swinging then
			worst.turns += 1
		end
		-- Drawn faster than it's going (how far over, studs a second).
		local over = drawn - c.v
		if over > worst.zip then
			worst.zip, worst.zipCar = over, `{key} drawn {math.floor(drawn)} v {math.floor(c.v)} at {math.floor(clock - 1000)} s`
		end
		if lastSpeed[key] and nearTurn and not c.hold then
			local decel = (lastSpeed[key] - drawn) / dt
			if decel > worst.slow then
				worst.slow, worst.slowCar = decel, `{key} {math.floor(lastSpeed[key])} -> {math.floor(drawn)} at {math.floor(clock - 1000)} s`
			end
		end
		lastSpeed[key] = drawn
		if yr > worst.yaw then
			worst.yaw = yr
		end
		table.insert(rows, `{key},{clock - 1000},{drawn},{c.v},{yr},{p.X},{p.Z}`)
	end
end
fs.writeFile(out, table.concat(rows, "\n"))
print(`{where}: {SECONDS} s, {worst.frames} car-frames, {worst.turns} turning`)
print(`  most drawn over its own speed: {math.floor(worst.zip * 10) / 10} studs/s ({worst.zipCar})`)
print(`  hardest slow-down near a turn (not at a light): {math.floor(worst.slow)} studs/s² ({worst.slowCar})`)
print(`  fastest swing round: {math.floor(worst.yaw * 57.3)}°/s`)
print(`  wrote {out}`)
