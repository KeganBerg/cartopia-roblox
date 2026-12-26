--!nocheck
-- The tornado as client/Storms draws it (its own build and step), at any moment of a storm of any
-- rating: every part, beam, decal and particle emitter written out for stormfx.mjs to draw.
--   EF=0..5  AT=<seconds after touchdown; negative: still forming>  NIGHT=1  LOW=1 (a phone)
--   BOLT=1 shows a lightning strike
--   lune run tools/emulate/stormfx.luau build/place.rbxl build/stormfx.json
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, Vector3 = roblox.Instance, roblox.Vector2, roblox.Vector3
local Emu = require("./roblox")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local SH = game:GetService("ReplicatedStorage").Shared
local cam = Instance.new("Camera")
cam.ViewportSize = if process.env.LOW then Vector2.new(844, 390) else Vector2.new(1366, 768)
game.Workspace.CurrentCamera = cam

-- (The storm's own pictures count as uploaded here.)
local tex = emu.require(SH.AuraTextures)
for i, k in { "stormfunnel", "stormswirl", "stormcloud", "stormrain", "stormbank", "stormglow", "stormpuff" } do
	tex[k].id = 900 + i
end
local ids = {}
for k, v in tex do
	ids[tostring(v.id)] = { key = k, grid = v.grid }
end
local Rules = emu.require(SH.Storms)
local ef, at = tonumber(process.env.EF or "3"), tonumber(process.env.AT or "60")
local i = tonumber(process.env.STORM or "2000000")
while Rules.storm(i).rating.ef ~= ef do
	i += 1
end
local s = Rules.storm(i)
local t = s.touch + at
_G.serverTimeNow = function()
	return t
end
local offsets = {}
pcall(roblox.implementMethod, "Beam", "SetTextureOffset", function(b, v)
	offsets[b] = v
end)
pcall(roblox.implementMethod, "WorldRoot", "BulkMoveTo", function(_w, parts, cfs)
	for n, p in parts do
		p.CFrame = cfs[n]
	end
end)
local ClockShift = emu.require(client.ClockShift)
local clockRules = emu.require(SH.Game.clock)
local night = process.env.NIGHT == "1"
for k = 0, 400 do
	local n = k * 5000
	local a = clockRules.nightAmount(clockRules.dayPhase(n))
	if (night and a > 0.98) or (not night and a < 0.01) then
		ClockShift.now = function()
			return n
		end
		break
	end
end
local Storms = emu.require(client.Storms)
local st = Rules.at(t)
-- CAM=x,z: where you watch from (studs from the funnel), as in stormfx.mjs's views.
local cx, cz = string.match(process.env.CAM or "430,120", "^(-?%d+),(-?%d+)$")
cam.CFrame = roblox.CFrame.new(st.x + tonumber(cx), 10, st.z + tonumber(cz))
local k = Storms._build()
Storms._step(k, t, 100 + at)
Storms._step(k, t, if process.env.BOLT then 100.03 + at else 101.5 + at)

local g = emu.require(SH.Landscape).sample(st.x, st.z).h
local function rel(v)
	return { v.X - st.x, v.Y - g, v.Z - st.z }
end
local function cf(c)
	local v = { c:GetComponents() }
	v[1] -= st.x
	v[2] -= g
	v[3] -= st.z
	return v
end
local function kn(sq)
	local o = {}
	for _, p in sq.Keypoints do
		table.insert(o, { p.Time, p.Value })
	end
	return o
end
local function kc(sq)
	local o = {}
	for _, p in sq.Keypoints do
		table.insert(o, { p.Time, p.Value.R, p.Value.G, p.Value.B })
	end
	return o
end
local function pic(name)
	local id = string.match(name or "", "rbxassetid://(%d+)")
	return if id then ids[id] else nil
end
local out = { parts = {}, beams = {}, decals = {}, emitters = {}, night = night, dir = { s.dx, s.dz }, w = st.width, ef = ef }
for _, d in k.folder:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		local m = d:FindFirstChildOfClass("SpecialMesh")
		local size = if m then m.Scale * 4 else d.Size
		table.insert(out.parts, { name = d.Name, shape = if m then "ball" elseif d.Shape == roblox.Enum.PartType.Cylinder then "cyl" else "box", cf = cf(d.CFrame), size = { size.X, size.Y, size.Z }, color = d.Color:ToHex(), clear = d.Transparency })
	elseif d:IsA("Decal") and d.Transparency < 1 then
		table.insert(out.decals, { cf = cf(d.Parent.CFrame), size = d.Parent.Size.X, color = d.Color3:ToHex(), clear = d.Transparency, pic = pic(d.Texture) })
	elseif d:IsA("Beam") and d.Enabled and (process.env.BOLT ~= nil or string.sub(d.Name, 1, 4) ~= "Bolt") then
		local a0, a1 = d.Attachment0.CFrame, d.Attachment1.CFrame
		table.insert(out.beams, {
			name = d.Name, p0 = rel(a0.Position), p1 = rel(a1.Position), x0 = { a0.RightVector.X, a0.RightVector.Y, a0.RightVector.Z }, x1 = { a1.RightVector.X, a1.RightVector.Y, a1.RightVector.Z },
			c0 = d.CurveSize0, c1 = d.CurveSize1, w0 = d.Width0, w1 = d.Width1, color = kc(d.Color), clear = kn(d.Transparency), li = d.LightInfluence, le = d.LightEmission, pic = pic(d.Texture), off = offsets[d] or 0, z = d.ZOffset, seg = d.Segments, tl = d.TextureLength,
		})
	elseif d:IsA("ParticleEmitter") and d.Enabled and d.Rate > 0 and d.Parent.Name ~= "StormRain" then
		table.insert(out.emitters, { name = d.Parent.Name, cf = cf(d.Parent.CFrame), size = { d.Parent.Size.X, d.Parent.Size.Y, d.Parent.Size.Z }, rate = d.Rate, life = { d.Lifetime.Min, d.Lifetime.Max }, speed = { d.Speed.Min, d.Speed.Max }, accel = { d.Acceleration.X, d.Acceleration.Y, d.Acceleration.Z }, drag = d.Drag, psize = kn(d.Size), clear = kn(d.Transparency), color = kc(d.Color), rot = { d.Rotation.Min, d.Rotation.Max }, li = d.LightInfluence, pic = pic(d.Texture), box = d.Shape == roblox.Enum.ParticleEmitterShape.Box, inward = d.ShapeInOut == roblox.Enum.ParticleEmitterShapeInOut.Inward })
	end
end
fs.writeFile(process.args[2] or "build/stormfx.json", serde.encode("json", out))
print(`EF{ef} at {at}: {#out.parts} parts, {#out.beams} beams, {#out.decals} sheets, {#out.emitters} emitters, width {st.width}`)
