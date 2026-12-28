--!nocheck
-- Car collisions off in a race (client/Crashes with the player's RaceGhost attribute, server/RaceGhost):
-- a stand-in for the player's car drives through a traffic car, another racer, a parked car and a
-- wall, out of a race and in one. In a race only the wall stops it, and the parked car is solid
-- again afterwards.
--
--   lune run tools/emulate/raceghost.luau build/place.rbxl

local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local near = {} -- what the overlap check finds
pcall(roblox.implementMethod, "Workspace", "Raycast", function()
	return nil
end)
pcall(roblox.implementMethod, "Workspace", "GetPartBoundsInBox", function(_, cf, size)
	local out = {}
	for _, p in near do
		if p.CanCollide and math.abs(p.CFrame.Position.Z - cf.Position.Z) < (p.Size.Z + size.Z) / 2 then
			table.insert(out, p)
		end
	end
	return out
end)
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local Players = game:GetService("Players")
local me = Instance.new("Player")
me.Name, me.UserId = "P1", 1
Players.LocalPlayer = me
me.Parent = Players
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Crash = emu.require(game:GetService("ReplicatedStorage").Shared.Crash)
local Crashes = emu.require(Client.Crashes)
local CarDrive = emu.require(Client.CarDrive)

local hits = 0
CarDrive.knock = function()
	hits += 1
end
CarDrive.nudge = function() end
CarDrive.shake = function() end
local z = 0
Crashes._driver = function()
	return {
		box = Crash.box(0, z, 0, 1, 7.5, 3.5),
		body = { vx = 0, vz = 60, w = 0, m = Crash.mass(7.5, 3.5), i = math.huge },
		at = Vector3.new(0, 0, z),
		floor = 0,
	}
end

local function box(name, at, parent)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide = name, true, true
	p.Size = Vector3.new(6, 5, 14)
	p.CFrame = CFrame.new(0, 2.5, at)
	p.Parent = parent
	return p
end
-- Drives the car from z = -40 to 40 through whatever stands at 0; returns how many hits it felt.
local n = 0
local function drive(what)
	hits, n = 0, n + 1
	table.clear(near)
	Crashes.racers = nil
	local m = Instance.new("Model")
	m.Name = what
	local p = box("Body", 0, m)
	m.PrimaryPart = p
	m.Parent = game.Workspace
	if what == "parked" then
		m:SetAttribute("Parked", true)
		near = { p }
	elseif what == "wall" then
		p.Parent = game.Workspace
		near = { p }
	elseif what == "racer" then
		Crashes.racers = function()
			return { { box = Crash.box(0, 0, 0, 1, 7, 3), body = { vx = 0, vz = 0, w = 0, m = Crash.mass(7, 3), i = math.huge }, at = Vector3.zero, floor = 0 } }
		end
	end
	for k = -40, 40, 2 do
		z = k
		Crashes._tick()
		if what == "traffic" then
			Crashes.car(`t{n}`, m, CFrame.new(0, 0, 0), CFrame.new(0, 0, 0), 1 / 30)
		else
			Crashes.mine(1 / 30)
		end
	end
	return hits, p
end

local bad = 0
local function check(ok, text)
	print(if ok then "  ok   " .. text else "  FAIL " .. text)
	if not ok then
		bad += 1
	end
end
for _, what in { "traffic", "racer", "parked", "wall" } do
	me:SetAttribute("RaceGhost", nil)
	local out = drive(what)
	me:SetAttribute("RaceGhost", true)
	local racing, part = drive(what)
	check(out > 0, `{what}: {out} hits outside a race`)
	if what == "wall" then
		check(racing > 0, `wall: still solid in a race ({racing} hits)`)
	else
		check(racing == 0, `{what}: gone through in a race ({racing} hits)`)
	end
	if what == "parked" then
		check(part.CanCollide == false, "parked: not solid while racing")
		me:SetAttribute("RaceGhost", nil)
		z = 200
		Crashes._tick()
		Crashes.mine(1 / 30)
		check(part.CanCollide == true, "parked: solid again after the race")
	end
end
if bad > 0 then
	process.exit(1)
end
