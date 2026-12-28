--!nocheck
-- Knocking over the city's street furniture (client/Knocks), with the real pieces: a street round a
-- crossing of Velora City built as client/Farmland and client/CityProps build it, and a stand-in
-- car driven along the kerb's row of lamps, bins, benches and trees at speed. It checks that
-- nothing marked stops the car, that what's hit tumbles away from it, never sinks into the ground
-- or is left hanging, fades, and is back exactly where it stood once the player's gone; and that a
-- car only creeping up to a thing leaves it standing.
--
--   lune run tools/emulate/knocks.luau build/place.rbxl [speed] [scene.json: a picture mid-run]

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local place = process.args[1] or "build/place.rbxl"
local SPEED = tonumber(process.args[2] or "55")
local OUT = process.args[3]

_G.serverTimeNow = (function()
	return 1000
end)
pcall(roblox.implementMethod, "Workspace", "Raycast", function()
	return nil
end)
pcall(roblox.implementMethod, "Camera", "WorldToViewportPoint", function(cam, p)
	local rel = cam.CFrame:PointToObjectSpace(p)
	return Vector3.new(0, 0, 0), rel.Z < 0
end)
-- Tags, looked up over the street built here.
local street = nil
local byTag = {}
pcall(roblox.implementMethod, "CollectionService", "GetTagged", function(_, tag)
	-- (Looked up once: lune hands out a new wrapper each time, where Roblox's are the same.)
	local out = byTag[tag] or {}
	if not byTag[tag] then
		byTag[tag] = out
		for _, d in street:GetDescendants() do
			if d:HasTag(tag) then
				table.insert(out, d)
			end
		end
	end
	return table.clone(out)
end)
-- Solid parts by plain box overlap, square to the world.
local solid = {}
local touching = {} -- (what the last look found)
pcall(roblox.implementMethod, "Workspace", "GetPartBoundsInBox", function(_, cf, size)
	local out = {}
	local c = cf.Position
	local function reach(f, s, a)
		return (math.abs(f.XVector[a]) * s.X + math.abs(f.YVector[a]) * s.Y + math.abs(f.ZVector[a]) * s.Z) / 2
	end
	for _, q in solid do
		local p = q.part
		if math.abs(q.at.X - c.X) < 60 and math.abs(q.at.Z - c.Z) < 60 and p.CanCollide and p.Parent then
			local f, s = p.CFrame, p.Size
			local o = f.Position - c
			if math.abs(o.X) < reach(f, s, "X") + reach(cf, size, "X") and math.abs(o.Y) < reach(f, s, "Y") + reach(cf, size, "Y") and math.abs(o.Z) < reach(f, s, "Z") + reach(cf, size, "Z") then
				table.insert(out, p)
			end
		end
	end
	touching = out
	return out
end)

local emu = Emu.load(place)
require("./faces")(emu)
local Gui = require("./gui")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local me = Instance.new("Player")
me.Name = "Player1"
me.UserId = 1
game:GetService("Players").LocalPlayer = me
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Metro = emu.require(RS.Shared.Metro)
local PropHits = emu.require(RS.Shared.PropHits)
local Crash = emu.require(RS.Shared.Crash)
local Builder = emu.require(RS.Shared.Models.Builder)
local Farmland = emu.require(Client.Farmland)
local CityProps = emu.require(Client.CityProps)
local Crashes = emu.require(Client.Crashes)
local CarDrive = emu.require(Client.CarDrive)
local Knocks = emu.require(Client.Knocks)
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)
Builder.loadMeshes(2)

street = Instance.new("Folder")
street.Name = "Street"
street.Parent = game.Workspace

-- The row to drive: along one side of a street (city frame), 20 studs out from its middle.
local I = tonumber(process.env.I or "4")
local J = tonumber(process.env.J or "4")
local SIDE = tonumber(process.env.LINE or "20")
local v0 = Metro.V_LINES[J] + SIDE
local from, to = Metro.U_LINES[I] - 20, Metro.U_LINES[I + 1] + 20
local function near(x, z)
	local u, v = Metro.toCity(x, z)
	return u > from - 260 and u < to + 60 and math.abs(v - v0) < 240, u, v
end
local at0 = {} -- every part's place at the start
local function keep(inst)
	for _, d in if inst:IsA("BasePart") then { inst } else inst:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = 0
			at0[#at0 + 1] = { part = d, cf = d.CFrame, solid = d.CanCollide, parent = d.Parent }
			if d.CanCollide then
				table.insert(solid, { part = d, at = d.CFrame.Position })
			end
		end
	end
end
local ids = {} -- id -> { kind, u, v }
for _, s in Metro.spots("winter") do
	local ok = near(s.x, s.z)
	if ok then
		local frame = CFrame.new(s.x, s.y - 0.6, s.z) * CFrame.Angles(0, s.yaw, 0)
		local m = Instance.new("Model")
		m.Name = "Near"
		for _, p in s.pieces do
			if p.lod ~= "mid" and not p.who and p.s ~= "Model" then
				local at = frame * CFrame.new(p.u, p.y, p.v)
				if near(at.X, at.Z) and (OUT or p.solid or p.knock or p.hang) then
					local part = Farmland.make(p, frame)
					part.Parent = m
					keep(part)
					if p.knock then
						ids[p.knock] = ids[p.knock] or { at = at.Position }
					end
				end
			end
		end
		m.Parent = street
	end
end
for _, p in Metro.props() do
	if near(p.x, p.z) and (p.name ~= "car") then
		p.at = Vector3.new(p.x, p.y, p.z)
		local m = CityProps._build(p, {})
		if m then
			m.Parent = street
			keep(m)
			local id = nil
			for _, d in m:GetDescendants() do
				id = id or Knocks.idOf(d)
			end
			if id then
				ids[id] = ids[id] or { at = p.at }
			end
		end
	end
end

local problems = {}
local function problem(msg)
	if #problems < 20 then
		table.insert(problems, msg)
	end
end
for id in ids do
	local kind = string.match(id, "^[^|]+")
	if not PropHits.KNOCK[kind] then
		problem(`{id}: no such kind in PropHits.KNOCK`)
	end
end

local HL, HW = 8, 3.3
local sx, sz = Metro.toWorld(from, v0)
local ex, ez = Metro.toWorld(to, v0)
local dir = Vector3.new(ex - sx, 0, ez - sz).Unit
local car, v = Vector3.new(sx, Metro.Y, sz), dir * SPEED
local stops, slow = {}, 0
CarDrive.knock = function(dvx, dvz)
	v += Vector3.new(dvx, 0, dvz)
end
CarDrive.nudge = function(dx, dz)
	car += Vector3.new(dx, 0, dz)
end
CarDrive.shake = function() end
local driving = true
Crashes._driver = function()
	if not driving then
		return nil
	end
	return {
		box = Crash.box(car.X, car.Z, dir.X, dir.Z, HL, HW),
		body = { vx = v.X, vz = v.Z, w = 0, m = Crash.mass(HL, HW), i = math.huge },
		at = car,
		floor = Metro.Y + 0.3,
	}
end
local cam = game.Workspace.CurrentCamera
local function aim()
	cam.CFrame = CFrame.lookAt(car - dir * 26 + Vector3.new(0, 11, 0), car + dir * 20)
end

local DT = 1 / 30
-- The standing things it's up against.
local function against(): string
	local names = {}
	for _, p in touching do
		if p.CanCollide and not Knocks.idOf(p) and not table.find(names, p.Name) then
			table.insert(names, p.Name)
		end
	end
	return table.concat(names, "/")
end
local hit, order = {}, {}
local rested = {}
local t, lost, wrote = 0, 0, false
local low = 0
local function look()
	for id, k in Knocks._downs do
		if not hit[id] then
			hit[id] = { t = t, v = v.Magnitude, d = k }
			table.insert(order, id)
		end
		if k.state ~= "gone" then
			local r = k.rot
			local under = Knocks._reach(k)
			local sunk = k.floor - (k.pos.Y - under)
			low = math.max(low, sunk)
			if sunk > 0.05 then
				problem(`{id} sank {string.format("%.2f", sunk)} studs into the ground`)
			end
			if k.state == "lying" and sunk < -0.6 then
				problem(`{id} lies {string.format("%.2f", -sunk)} studs off the ground`)
			end
			if k.state == "lying" and not rested[id] then
				rested[id] = true
				-- (Nothing's left standing as it stood, nor up on end.)
				local up, h = math.deg(math.asin(math.clamp(r.YVector.Y, -1, 1))), k.half
				local flat = h.Y < math.min(h.X, h.Z) * 0.45
				if up > 45 and not flat then
					problem(`{id} came to rest standing up`)
				end
				if string.match(id, "^cart") and math.abs(r.XVector.Y) > 0.7 then
					problem(`{id} came to rest on its short end`)
				end
				if process.env.TRACE then
					print(`  {id}: {string.format("%.0f x %.0f x %.0f", h.X * 2, h.Y * 2, h.Z * 2)}, its top {math.floor(up)} deg up, {math.floor((k.pos - k.home).Magnitude)} studs away, {string.format("%.1f", k.age)} s`)
				end
			end
			if k.pos.X ~= k.pos.X or (k.pos - k.home).Magnitude > 150 then
				problem(`{id} flew off {math.floor((k.pos - k.home).Magnitude)} studs`)
			end
		end
	end
end

-- 1. Creeping up to the first thing on the row: it stands.
do
	local first, best = nil, math.huge
	for id, q in ids do
		local rel = q.at - car
		local along = rel:Dot(dir)
		local off = (rel - dir * along)
		if PropHits.KNOCK[string.match(id, "^[^|]+")].need > 4 and along > 12 and along < best and Vector3.new(off.X, 0, off.Z).Magnitude < 1.5 then
			first, best = id, along
		end
	end
	if first then
		local was, wasV = car, v
		car = ids[first].at - dir * 11
		car = Vector3.new(car.X, Metro.Y, car.Z)
		v = dir * 2
		for _ = 1, 60 do
			aim()
			Crashes._tick()
	Crashes.mine(DT)
			Knocks._step(DT)
			car += v * DT
		end
		if Knocks.down(first) then
			problem(`{first} went over at 2 studs/s`)
		end
		print(`creeping up to {first} at 2 studs/s: it stands, the car's at {string.format("%.1f", v.Magnitude)}`)
		car, v = was, wasV
	end
end

-- 2. The whole row at speed, foot down (the car picks up again as a driver's would).
local SHOT = tonumber(process.env.SHOT or "3.2")
while (car - Vector3.new(sx, 0, sz)):Dot(dir) < (to - from) and t < 30 do
	t += DT
	aim()
	local before = v.Magnitude
	Crashes._tick()
	Crashes.mine(DT)
	Knocks._step(DT)
	look()
	if v.Magnitude < before - 8 then
		lost += 1
		if v.Magnitude < 12 then
			table.insert(stops, `{against()} {math.floor(Vector3.new(car.X - sx, 0, car.Z - sz).Magnitude)} studs along`)
			-- (Round it.)
			car += dir * 16
			v = dir * SPEED * 0.6
		end
	end
	if process.env.TRACE and math.floor(t * 30) % 10 == 0 then
		local names = {}
		for _, p in touching do
			table.insert(names, `{p.Name} {p.Size} {Knocks.idOf(p)}`)
		end
		print(string.format("%.1f", t), math.floor((car - Vector3.new(sx, 0, sz)):Dot(dir)), math.floor(v.Magnitude), table.concat(names, "; "))
	end
	v = dir * math.min(SPEED, math.max(v:Dot(dir), 0) + 22 * DT)
	car += v * DT
	-- (Back on to the row.)
	local rel = car - Vector3.new(sx, Metro.Y, sz)
	car = Vector3.new(sx, Metro.Y, sz) + dir * rel:Dot(dir)
	if OUT and not wrote and t >= SHOT then
		wrote = true
		local parts = {}
		for _, d in street:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 and d.LocalTransparencyModifier < 0.9 then
				table.insert(parts, Gui.partOf(d))
			end
		end
		local function box(cf, size, color)
			local x, y, z, a, b, c, e, f, g, h, i, j = cf:GetComponents()
			table.insert(parts, { shape = "Block", cf = { x, y, z, a, b, c, e, f, g, h, i, j }, size = { size.X, size.Y, size.Z }, color = color, material = "SmoothPlastic", transparency = 0 })
		end
		local yaw = CFrame.Angles(0, math.atan2(dir.X, dir.Z), 0)
		for _, p in Metro.fixed("winter") do
			if math.abs(p.x - car.X) < 2600 and math.abs(p.z - car.Z) < 2600 and not p.hidden then
				box(CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(p.rx or 0, 0, 0), Vector3.new(p.w, p.h, p.d), (string.gsub(p.c, "#", "")))
			end
		end
		box(CFrame.new(car + Vector3.new(0, 2.2, 0)) * yaw, Vector3.new(6.4, 2.6, 16), "d3322c")
		box(CFrame.new(car + Vector3.new(0, 4.2, 0) - dir) * yaw, Vector3.new(5.4, 1.8, 8), "22262c")
		local e, a = car - dir * tonumber(process.env.BEHIND or "30") + Vector3.new(0, 13, 0) + dir:Cross(Vector3.yAxis) * tonumber(process.env.OFF or "-9"), car + dir * tonumber(process.env.AHEAD or "26")
		-- (AT=<id>: a close look at that thing instead, wherever it is by then.)
		local on = process.env.AT and Knocks._downs[process.env.AT]
		local q = if on then on.pos elseif process.env.AT and ids[process.env.AT] then ids[process.env.AT].at else nil
		if q then
			a = q
			e = q - dir * 9 + Vector3.new(0, 7, 0) + dir:Cross(Vector3.yAxis) * 14
		end
		fs.writeFile(OUT, serde.encode("json", { parts = parts, camera = { from = { e.X, e.Y, e.Z }, at = { a.X, a.Y, a.Z }, fov = 60, far = 6000 } }))
		print(`wrote {#parts} parts to {OUT} at {string.format("%.1f", t)} s`)
	end
end
print(`{math.floor(to - from)} studs along the pavement's edge at {SPEED} studs/s in {string.format("%.1f", t)} s: {#order} things knocked over, stopped by a standing one {#stops} times {if #stops > 0 then `({table.concat(stops, ", ")})` else ""}`)
local byKind = {}
for _, id in order do
	local kind = string.match(id, "^[^|]+")
	byKind[kind] = (byKind[kind] or 0) + 1
end
local list = {}
for kind, n in byKind do
	table.insert(list, `{kind} {n}`)
end
table.sort(list)
print("  " .. table.concat(list, ", "))

-- 3. Once it's all lain a moment, it's faded and gone...
driving = false
for _ = 1, 30 * 9 do
	Knocks._step(DT)
	look()
end
for id, k in Knocks._downs do
	if k.state ~= "gone" then
		problem(`{id} is still {k.state} 9 s later`)
	end
end
-- ...and once the player's gone, everything's back as it was.
cam.CFrame = CFrame.new(car + Vector3.new(0, 20, 2000))
Knocks._step(DT)
Knocks._step(DT)
if next(Knocks._downs) then
	problem("not everything came back")
end
local off = 0
for _, q in at0 do
	local p = q.part
	if p.Parent ~= q.parent or (p.CFrame.Position - q.cf.Position).Magnitude > 1e-3 or p.CFrame.XVector:Dot(q.cf.XVector) < 0.999 or p.CanCollide ~= q.solid or p.LocalTransparencyModifier ~= 0 then
		off += 1
		if off < 4 then
			print(`  {p.Name}: parent {p.Parent} (was {q.parent}), {(p.CFrame.Position - q.cf.Position).Magnitude} off, solid {p.CanCollide} (was {q.solid}), see-through {p.LocalTransparencyModifier}`)
		end
	end
end
if off > 0 then
	problem(`{off} parts aren't back as they were`)
end
print(`everything back in place: {#at0 - off} of {#at0} parts`)
for _, p in problems do
	print("  PROBLEM " .. p)
end
if #problems > 0 then
	process.exit(1)
end
print("ok")
