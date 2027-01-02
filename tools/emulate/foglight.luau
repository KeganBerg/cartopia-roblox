--!nocheck
-- The fog's banks and the lit fog under street lamps (client/GroundFog, client/FogLight) run frame by
-- frame: it shows when and where it should and never otherwise, nothing pops from frame to frame, and
-- it all stands down for a race. (How it looks: tools/emulate/fogstreet.mjs.)
--
--   lune run tools/emulate/foglight.luau build/place.rbxl      LOW=1: a phone
local process = require("@lune/process")
local R = require("@lune/roblox")
local Emu = require("./roblox")
local Instance, Enum, CF, Color3 = R.Instance, R.Enum, R.CFrame, R.Color3
local V = R.Vector3.new

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local ws = game:GetService("Workspace")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local SH = game:GetService("ReplicatedStorage").Shared
local low = process.env.LOW == "1"
local cam = Instance.new("Camera")
cam.ViewportSize = if low then R.Vector2.new(844, 390) else R.Vector2.new(1366, 768)
ws.CurrentCamera = cam

local me = Instance.new("Player")
me.Name = "You"
local char = Instance.new("Model")
char.Name = "You"
char.Parent = ws
me.Character = char
me.Parent = game:GetService("Players")
game:GetService("Players").LocalPlayer = me

-- A street along z between two rows of buildings, flat ground at 0: boxes for the rays to meet.
local blocks = {}
for i = 0, 7 do
	for _, side in { -1, 1 } do
		local h = 40 + (i * 37 + side * 11) % 60
		if (i + side) % 5 ~= 1 then
			table.insert(blocks, { x = side * 62, z = -40 - i * 62, w = 44, d = 40, h = h })
		end
	end
end
local ground = Instance.new("Part")
ground.Name = "Asphalt"
ground.Parent = ws
pcall(R.implementMethod, "Workspace", "Raycast", function(_, o, d)
	local best, normal = nil, nil
	if d.Y < 0 and o.Y > 0 and o.Y + d.Y <= 0 then
		best, normal = o.Y / -d.Y, V(0, 1, 0)
	end
	for _, b in blocks do
		local a, z, n = 0, 1, nil
		for _, ax in { { o.X, d.X, b.x - b.w / 2, b.x + b.w / 2, V(1, 0, 0) }, { o.Y, d.Y, 0, b.h, V(0, 1, 0) }, { o.Z, d.Z, b.z - b.d / 2, b.z + b.d / 2, V(0, 0, 1) } } do
			if math.abs(ax[2]) < 1e-9 then
				if ax[1] < ax[3] or ax[1] > ax[4] then a, z = 1, 0 end
			else
				local p, q = (ax[3] - ax[1]) / ax[2], (ax[4] - ax[1]) / ax[2]
				if p > q then p, q = q, p end
				if p > a then a, n = p, ax[5] end
				z = math.min(z, q)
			end
		end
		if a <= z and n and (not best or a < best) then best, normal = a, n end
	end
	if not best then return nil end
	return { Position = o + d * best, Normal = normal, Instance = ground, Material = Enum.Material.Asphalt, Distance = d.Magnitude * best }
end)

pcall(R.implementMethod, "ParticleEmitter", "Emit", function() end)
pcall(R.implementMethod, "ParticleEmitter", "Clear", function() end)
local clock = emu.require(SH.Game.clock)
local phase = 0
clock.dayPhase = function() return phase end
local tex = emu.require(SH.AuraTextures)
tex.fogbank.id = if tex.fogbank.id == 0 then 901 else tex.fogbank.id
local DayNight = emu.require(client.DayNight)
local TownWeather = emu.require(client.TownWeather)
TownWeather.now = function() return { wind = 0, rain = 0, snow = 0 } end
TownWeather.skyFx = function() return { banks = 0 } end
local Refl = emu.require(client.Reflections)
local lamps, nightNow = {}, 0
for i = 0, 7 do
	for _, side in { -1, 1 } do
		local p = Instance.new("Part")
		p.Name = "Lamp"
		p.Color = Color3.fromHex("#ffd9a0")
		p.Size = V(2, 1, 2)
		p.CFrame = CF.new(side * 22, 24, -20 - i * 55 - (if side == 1 then 27 else 0))
		p.Position = p.CFrame.Position
		p.Parent = ws
		table.insert(lamps, p)
	end
end
Refl.lamps = function()
	if nightNow < 0.02 then return {}, nightNow end
	return lamps, nightNow
end
Refl.ground = function() return 0 end
-- (A foggy day: most are nearly clear.)
emu.require(SH.FogLook).dayRoll = function() return 1 end
local Fog, Light = emu.require(client.GroundFog), emu.require(client.FogLight)

local bad = 0
local function check(ok, msg)
	print((if ok then "  ok   " else "  FAIL ") .. msg)
	if not ok then bad += 1 end
end

-- Runs `secs` of frames at 30 a second; returns the biggest change of any light in one frame.
local t = 0
local function run(secs, move)
	local was, jump = {}, 0
	for _ = 1, secs * 30 do
		t += 1 / 30
		if move then cam.CFrame = cam.CFrame + V(0, 0, -move / 30) end
		nightNow = clock.nightAmount(phase)
		Fog.step(0, t, 1 / 30)
		Light.step(t, 1 / 30)
		for i, p in ws.FogLight:GetChildren() do
			local e = p:FindFirstChildOfClass("ParticleEmitter")
			local a = if e.Enabled then 1 - e.LocalTransparencyModifier else 0
			if was[i] then jump = math.max(jump, math.abs(a - was[i])) end
			was[i] = a
		end
	end
	return jump
end

-- (Lune's CFrame.lookAt faces backwards.)
local function look(from, dir)
	local l = dir.Unit
	local r = l:Cross(V(0, 1, 0)).Unit
	local u = r:Cross(l)
	return CF.new(from.X, from.Y, from.Z, r.X, u.X, -l.X, r.Y, u.Y, -l.Y, r.Z, u.Z, -l.Z)
end
local STREET = look(V(0, 9, 14), V(0, 0, -1))
phase, cam.CFrame = 0.5, STREET
local j = run(24)
local n, banks = Light.state().lamps, Fog.state().wisps
print("  night street", n, banks, "mist", DayNight.mist)
check(n >= (if low then 2 else 4) and n <= (if low then 3 else 9), "the fog under the lamps is lit at night")
check(banks >= (if low then 3 else 8), "banks lie along the street")
for _, o in Light.state().list do
	local y, h = o.part.CFrame.Position.Y, o.part.Size.Y / 2
	check(y - h > -1 and y - h < 4 and y + h > 22 and y + h < 30, `it stands from the ground to the lamp ({y - h} to {y + h})`)
	break
end
check(j < 0.05, `nothing jumps, standing ({j})`)
j = run(8, 40)
check(j < 0.05, `nothing jumps, driving past the lamps ({j})`)
cam.CFrame = STREET
DayNight.raceFog = { color = Color3.new(), near = 0, far = 100 }
run(3)
check(Light.state().lamps == 0, "a race clears it")
DayNight.raceFog = nil
run(16)
check(Light.state().lamps > 0, "and it comes back after")
phase = 0
run(12)
check(Light.state().lamps == 0, "no lit fog at noon")
-- From above (the town view, and a phone's, which stands lower): no fog at all, and it's back after.
phase = 0.5
for _, up in { 300, 40 } do
	cam.CFrame = STREET
	run(16)
	check(Fog.state().wisps > 0, "fog on the street")
	cam.CFrame = look(V(0, up, 14), V(0, -0.6, -0.8))
	run(8)
	check(Fog.state().wisps == 0 and Light.state().lamps == 0 and DayNight.mist < 0.01, `none from {up} studs up, looking down`)
end
cam.CFrame = STREET
-- Small lanterns hang on posts and arches: none under those (Snowcrest's gate). The old town's street
-- lamps are called LanternGlass, and have it.
for _, p in lamps do p.Name = "ArchLantern" end
phase = 0.5
run(12)
check(Light.state().lamps == 0, "none under small lanterns")
for _, p in lamps do p.Name = "LanternGlass" end
run(12)
check(Light.state().lamps > 0, "the old town's street lamps have it")
if bad > 0 then process.exit(1) end
