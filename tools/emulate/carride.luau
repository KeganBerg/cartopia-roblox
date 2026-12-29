--!nocheck
-- Films a car on its springs (shared/Suspension), for tools/emulate/film.mjs to draw: it pulls away,
-- goes over a hill, off a ramp, round a bend and brakes to a stop, as client/CarDrive draws it.
--
--   lune run tools/emulate/carride.luau build/place.rbxl build/ride.json <car,car> [seconds]
--   node tools/emulate/film.mjs <folder with three and playwright> build/ride.json build/ride.mp4 '{"fov":34,"from":[0,0,0],"at":[0,0,0]}'
-- (The film's camera follows the cars; only its fov is read.)
--
-- FPS=60, FROM=0 (seconds in), TRACE=4 (says how it sits as it goes), NEAR=34 (how far off the side view is), STIFF=1 for a car with no springs (how it was drawn before),
-- VIEW=side|chase|front|close (the wheels in their arches). It also says the most each part of the ride moved, and how far any tyre went
-- under the road or off it. The meshes need the model build.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame, Color3 = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3

local place, out, ids = process.args[1], process.args[2], string.split(process.args[3] or "civic", ",")
local SECONDS = tonumber(process.args[4] or "") or 9
local FPS = tonumber(process.env.FPS or "") or 60
local FROM = tonumber(process.env.FROM or "") or 0
local STIFF, VIEW = process.env.STIFF ~= nil, process.env.VIEW or "side"
local emu = Emu.load(place)
local game = emu.game
local Shared = game:GetService("ReplicatedStorage").Shared
Emu.fakeMeshPacks(emu)
local Builder = emu.require(Shared.Models.Builder)
Builder.loadMeshes(1)
local Wheels = emu.require(Shared.Models.Wheels)
local Suspension = emu.require(Shared.Suspension)
local CarFeel = emu.require(Shared.CarFeel)
local Gui = require("./gui")
local FLIP = CFrame.Angles(0, math.pi, 0)
local GAP = 16
local NEAR = tonumber(process.env.NEAR or "") or 34 -- how far off the side view is (studs)

local folder = Instance.new("Folder")
folder.Parent = game.Workspace

-- The road, straight along -Z: a hill, then a ramp to fly off.
local HILL, TOP, LONG = 70, 7, 45
local RAMP, RISE = 250, 4
local function groundAt(z)
	local s = -z
	if s > HILL and s < HILL + 2 * LONG then
		return TOP * (1 - math.cos((s - HILL) / LONG * math.pi)) / 2
	elseif s > RAMP and s < RAMP + 24 then
		return RISE * (s - RAMP) / 24
	end
	return 0
end
local cars = {}
local span = #ids * GAP
for s = HILL, HILL + 2 * LONG - 3, 3 do
	local a, b = Vector3.new(0, groundAt(-s), -s), Vector3.new(0, groundAt(-s - 3), -s - 3)
	local p = Instance.new("Part")
	p.Size = Vector3.new(span + 30, 0.5, (b - a).Magnitude + 0.1)
	p.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -0.25, 0)
	p.Color = Color3.fromRGB(120, 124, 130)
	p.Parent = folder
end
local ramp = Instance.new("Part")
ramp.Size = Vector3.new(span + 6, 0.5, math.sqrt(24 ^ 2 + RISE ^ 2))
ramp.CFrame = CFrame.lookAt(Vector3.new(0, RISE / 2, -RAMP - 12), Vector3.new(0, RISE, -RAMP - 24)) * CFrame.new(0, -0.25, 0)
ramp.Color = Color3.fromRGB(230, 150, 60)
ramp.Parent = folder
-- (The road itself, dark enough to see the wheels against.)
for _, r in { { -60, HILL }, { HILL + 2 * LONG, 900 } } do
	local p = Instance.new("Part")
	p.Size = Vector3.new(span + 30, 0.02, r[2] - r[1])
	p.CFrame = CFrame.new(0, 0, -(r[1] + r[2]) / 2)
	p.Color = Color3.fromRGB(120, 124, 130)
	p.Parent = folder
end
for s = 0, 700, 20 do
	local p = Instance.new("Part")
	p.Size = Vector3.new(0.6, 0.1, 8)
	p.CFrame = CFrame.new(-span / 2, groundAt(-s) + 0.02, -s)
	p.Color = Color3.fromRGB(250, 250, 250)
	p.Parent = folder
end

for i, id in ids do
	local m = Builder.build(id, Color3.fromHex(if i % 2 == 1 then "#d6283b" else "#1e88e5"))
	m:ScaleTo(0.8)
	m:PivotTo(FLIP)
	m.Parent = folder
	local parts, rel = {}, {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
			table.insert(rel, d.CFrame)
		end
	end
	local rig = Wheels.rig(m, id, FLIP, parts)
	cars[i] = {
		id = id, parts = parts, rel = rel, rig = rig, feel = CarFeel.new(), tune = CarFeel.tune(nil), yaw = 0, side = 0,
		pos = Vector3.new((i - (#ids + 1) / 2) * GAP, 0, 0), vy = 0, air = false,
		sway = Suspension.new(rig and Wheels.spots(rig)), most = { 0, 0, 0, 0 }, gap = { 0, 0 },
	}
end

local SUB = 60
local frames, cams, parts, order = {}, {}, {}, nil
for f = 0, SECONDS * SUB - 1 do
	local t = f / SUB
	for _, c in cars do
		local dt = 1 / SUB
		-- (Round a bend after the ramp, then hard on the brakes.)
		local steer = if t > 6 and t < 7.2 then 1 elseif t > 7.2 and t < 8 then -0.8 else 0
		local throttle = if t < 0.4 then 0 elseif t < 7.6 then 1 else -1
		if c.feel.speed <= 0.5 and t > 7.6 then
			throttle = 0
		end
		c.feel = CarFeel.step(c.feel, dt, throttle, steer, false, c.tune)
		c.yaw -= c.feel.turn * dt
		c.side += (c.feel.speed * c.feel.turn - c.side) * (1 - math.exp(-12 * dt))
		local going = Vector3.new(-math.sin(c.yaw), 0, -math.cos(c.yaw))
		local p = c.pos + going * c.feel.speed * dt
		local g = groundAt(p.Z)
		if c.air then
			c.vy -= 196 * dt
			p = Vector3.new(p.X, p.Y + c.vy * dt, p.Z)
			if p.Y <= g then
				p, c.air = Vector3.new(p.X, g, p.Z), false
			end
		elseif g < c.pos.Y - 1.5 then
			c.air, c.vy = true, 14
		else
			p = Vector3.new(p.X, g, p.Z)
		end
		c.pos = p
		local at = CFrame.new(p) * CFrame.Angles(0, c.yaw, 0)
		local plane, base, lift = at, at, nil
		if not STIFF then
			local under = {}
			for i, w in c.sway.wheels do
				local q = at * Vector3.new(w.x, 0, w.z)
				local h = groundAt(q.Z) - p.Y
				under[i] = if h >= -Suspension.REACH then h else nil
			end
			Suspension.step(c.sway, dt, { ahead = c.feel.accel, side = c.side, y = p.Y, speed = c.feel.speed }, under)
			plane = at * Suspension.ground(c.sway)
			base = plane * Suspension.body(c.sway)
			lift = c.sway.lift
			local s = c.sway
			if process.env.TRACE and f % (tonumber(process.env.TRACE) or 4) == 0 then
				print(string.format("%5.2f %s y %.2f h %+.2f nose %+.1f + %+.1f side %+.1f", t, if c.air then "air " else "road", p.Y, s.h, math.deg(s.pitch), math.deg(s.p), math.deg(s.r)))
			end
			for i, v in { s.h, s.p, s.r, s.pitch } do
				c.most[i] = math.max(c.most[i], math.abs(v))
			end
			if not c.air and -p.Z < RAMP - 15 then
				for i, w in s.wheels do
					local q = plane * Vector3.new(w.x, s.lift[i], w.z)
					local d = q.Y - groundAt(q.Z)
					c.gap = { math.min(c.gap[1], d), math.max(c.gap[2], d) }
				end
			end
		else
			base = at * CFrame.Angles(math.clamp(c.feel.accel * 0.0009, -0.045, 0.03), 0, math.clamp(c.side * 0.0011, -0.06, 0.06))
			plane = base
		end
		local cfs = {}
		for i, r in c.rel do
			cfs[i] = base * r
		end
		if c.rig then
			Wheels.turn(c.rig, dt, c.feel.speed, c.feel.steer * CarFeel.STEER_SLOW)
			Wheels.into(c.rig, plane * FLIP, cfs, lift)
		end
		if t >= FROM and f % (SUB / FPS) == 0 then
			for i, d in c.parts do
				d.CFrame = cfs[i]
			end
		end
	end
	if t < FROM or f % (SUB / FPS) ~= 0 then
		continue
	end
	if not order then
		order = {}
		for _, d in folder:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				table.insert(order, d)
				table.insert(parts, Gui.partOf(d))
			end
		end
	end
	local row = {}
	for i, d in order do
		local c = { d.CFrame:GetComponents() }
		for j = 1, 12 do
			row[(i - 1) * 12 + j] = math.round(c[j] * 10000) / 10000
		end
	end
	table.insert(frames, row)
	local mid = Vector3.zero
	for _, c in cars do
		mid += c.pos / #cars
	end
	if VIEW == "close" then
		mid = cars[1].pos - Vector3.new(0, 1, 0)
	end
	local from = mid + (if VIEW == "chase" then Vector3.new(4, 11, 34) elseif VIEW == "front" then Vector3.new(-14, 6, -34) elseif VIEW == "close" then CFrame.Angles(0, cars[1].yaw, 0) * Vector3.new(-13, 2.5, -14) else Vector3.new(-NEAR - span / 2, 4.5, -7))
	table.insert(cams, { from = { from.X, from.Y, from.Z }, at = { mid.X, mid.Y + 2.5, mid.Z } })
end
for _, c in cars do
	print(string.format("%s: body moved %.2f studs, pitch %.1f deg, roll %.1f deg on its springs; lay along %.1f deg of hill; tyres %.2f under to %.2f over the road", c.id, c.most[1], math.deg(c.most[2]), math.deg(c.most[3]), math.deg(c.most[4]), -c.gap[1], c.gap[2]))
end
fs.writeFile(out, serde.encode("json", { fps = FPS, parts = parts, frames = frames, cams = cams, width = 60 }))
print(`filmed {#cars} cars, {#order} parts, {#frames} frames`)
