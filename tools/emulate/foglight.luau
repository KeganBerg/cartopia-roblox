--!nocheck
-- The fog with its depth and light (client/GroundFog, client/FogLight) run frame by frame: lamps,
-- headlights and sun shafts show in it when and where they should and never otherwise, nothing
-- pops from frame to frame, and it all stands down for a race. The scene is written out for
-- foglight.mjs to picture.
--
--   lune run tools/emulate/foglight.luau build/place.rbxl build/foglight.json      LOW=1: a phone
local fs = require("@lune/fs")
local serde = require("@lune/serde")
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
tex.foglight.id = if tex.foglight.id == 0 then 901 else tex.foglight.id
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
local Fog, Light = emu.require(client.GroundFog), emu.require(client.FogLight)

local bad = 0
local function check(ok, msg)
	print((if ok then "  ok   " else "  FAIL ") .. msg)
	if not ok then bad += 1 end
end

local function head(on)
	local h = char:FindFirstChild("Headlights")
	if on and not h then
		h = Instance.new("Part")
		h.Name = "Headlights"
		h.CFrame = CF.new(-7, 2, -14) * CF.Angles(math.rad(-8), 0, 0)
		h.Parent = char
	elseif h and not on then
		h:Destroy()
	end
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
		Light.step(0, t, 1 / 30)
		local f = ws:FindFirstChild("FogLight")
		for i, p in f:GetChildren() do
			local b = p:FindFirstChildOfClass("Beam")
			local a = if b.Enabled then 1 - b.Transparency.Keypoints[2].Value else 0
			if was[i] then jump = math.max(jump, math.abs(a - was[i])) end
			was[i] = a
		end
	end
	return jump
end

local out = {}
local function rgb(c) return { c.R, c.G, c.B } end
local function v3(v) return { v.X, v.Y, v.Z } end
local function dump(name)
	local s = { beams = {}, puffs = {}, cam = { v3(cam.CFrame.Position), v3(cam.CFrame.LookVector) }, mist = DayNight.mist }
	for _, p in ws.FogLight:GetChildren() do
		local b = p:FindFirstChildOfClass("Beam")
		if b.Enabled then
			local keys = {}
			for _, k in b.Transparency.Keypoints do table.insert(keys, { k.Time, 1 - k.Value }) end
			table.insert(s.beams, { name = p.Name, p0 = v3((p.CFrame * CF.new(b.Attachment0.Position)).Position), p1 = v3((p.CFrame * CF.new(b.Attachment1.Position)).Position), w0 = b.Width0, w1 = b.Width1, a = keys, color = rgb(b.Color.Keypoints[1].Value) })
		end
	end
	for _, w in Fog.state().list do
		if w.on then
			local e = w.air
			table.insert(s.puffs, { at = v3(w.part.CFrame.Position), box = w.part.Size.X, size = e.Size.Keypoints[1].Value, peak = 1 - e.Transparency.Keypoints[2].Value, show = 1 - e.LocalTransparencyModifier, squash = e.Squash.Keypoints[1].Value, z = e.ZOffset, li = e.LightInfluence, color = rgb(e.Color.Keypoints[1].Value), tall = w.tall })
		end
	end
	s.sun = { emu.require(SH.SunPath).towards(phase, clock.nightAmount(phase)) }
	s.night, s.dusk, s.blocks = clock.nightAmount(phase), clock.duskAmount(phase), blocks
	s.lamps = {}
	for _, p in lamps do table.insert(s.lamps, v3(p.CFrame.Position)) end
	out[name] = s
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
head(true)
local j = run(24)
local n = Light.state()
print("  night street", n.lamps, n.heads, n.shafts, "mist", DayNight.mist)
check(n.lamps >= (if low then 2 else 4) and n.lamps <= (if low then 3 else 8) and n.heads == 2 and n.shafts == 0, "lamps and headlights stand in the night fog, no sun shafts")
check(j < 0.05, `nothing jumps, standing ({j})`)
dump("night")
j = run(8, 40)
check(j < 0.05, `nothing jumps, driving past the lamps ({j})`)
cam.CFrame = STREET
DayNight.raceFog = { color = Color3.new(), near = 0, far = 100 }
run(3)
n = Light.state()
check(n.lamps + n.heads + n.shafts == 0, "a race clears it")
DayNight.raceFog = nil
head(false)

-- The hour the low sun is most golden, looking towards it across the street.
local best = 0
for p = 0.15, 0.45, 0.005 do
	local k = clock.duskAmount(p) * math.clamp((0.45 - clock.nightAmount(p)) / 0.2, 0, 1)
	if k > best then best, phase = k, p end
end
local sx, sy, sz = emu.require(SH.SunPath).towards(phase, clock.nightAmount(phase))
print("  sunset phase", phase, "sun", sx, sy, sz)
local toward = V(sx, 0, sz).Unit
cam.CFrame = look(V(0, 9, -330), toward + V(0, 0.08, 0))
j = run(30)
n = Light.state()
print("  sunset", n.lamps, n.heads, n.shafts)
check((n.shafts > 2) == not low, "sun shafts at sunset, none on a phone")
check(j < 0.05, `shafts come and go softly ({j})`)
dump("sunset")
phase = 0
run(8)
n = Light.state()
check(n.lamps + n.heads + n.shafts == 0, "no lights standing in it at noon")
-- Lanterns hang on posts and arches: no cone of their own (Snowcrest's gate).
local names = {}
for _, p in lamps do
	names[p] = p.Name
	p.Name = "ArchLantern"
end
phase, cam.CFrame = 0.5, STREET
run(12)
check(Light.state().lamps == 0, "no cones under lanterns")
for p, name in names do p.Name = name end
cam.CFrame = STREET
run(16)
dump("noon")
if process.args[2] then fs.writeFile(process.args[2], serde.encode("json", out)) end
if bad > 0 then process.exit(1) end
