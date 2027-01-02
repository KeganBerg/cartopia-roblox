--!nocheck
-- A real Velora street in the fog: the city's own pieces, street lamps, trees and cars round one
-- crossing, with client/GroundFog and client/FogLight run over it frame by frame, for fogstreet.mjs
-- to picture (the look; tools/emulate/foglight.luau does the checks).
--
--   lune run tools/emulate/fogstreet.luau build/place.rbxl build/fogstreet.json
--   HOUR=night|sunset|noon   SECS=40 (how long the fog has run)   R=360 (how far the street is built)
--   SCENE=town: a town on the snow instead of the street, from above, or VIEW=road: from its road
--   DRIVE=100: your car going that fast (studs a second), from its chase camera, stirring the fog (client/FogWake)
--   Needs build/meshes.json (tools/models/build.mjs on a web checkout) for the lamps, trees and cars.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local R = require("@lune/roblox")
local Emu = require("./roblox")
local Gui = require("./gui")
local Instance, Enum, CF, Color3 = R.Instance, R.Enum, R.CFrame, R.Color3
local V = R.Vector3.new
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local ws = game:GetService("Workspace")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local SH = game:GetService("ReplicatedStorage").Shared
local Builder = emu.require(SH.Models.Builder)
Emu.fakeMeshPacks(emu)
pcall(Builder.loadMeshes, 1)
pcall(Builder.useLibrary, 1)
Builder.previewMeshes = true
local HOUR = process.env.HOUR or "night"
local RANGE = tonumber(process.env.R or "360")
math.randomseed(tonumber(process.env.SEED or "7"))

local cam = Instance.new("Camera")
cam.ViewportSize = R.Vector2.new(1366, 768)
ws.CurrentCamera = cam
local me = Instance.new("Player")
local char = Instance.new("Model")
char.Parent = ws
me.Character = char
me.Parent = game:GetService("Players")
game:GetService("Players").LocalPlayer = me

-- (Lune's CFrame.lookAt faces backwards.)
local function look(from, at)
	local l = (at - from).Unit
	local r = l:Cross(V(0, 1, 0)).Unit
	local u = r:Cross(l)
	return CF.new(from.X, from.Y, from.Z, r.X, u.X, -l.X, r.Y, u.Y, -l.Y, r.Z, u.Z, -l.Z)
end

local Metro = emu.require(SH.Metro)
local Farmland = emu.require(client.Farmland)
local C = emu.require(SH.CityStreets)
local PropHits = emu.require(SH.PropHits)
local d = C.MERIDIAN
local cx, cz = C.toWorld(d, d.xs[tonumber(process.env.STREET or "9")], (d.zs[5] + d.zs[6]) / 2)
local along = V(math.sin(d.yaw), 0, math.cos(d.yaw))
local side = V(along.Z, 0, -along.X)
local at = V(cx, Metro.Y, cz)
cam.CFrame = look(at + V(0, 9, 0) - along * 6 + side * 3, at + V(0, 12, 0) + along * 80 + side * 0)
-- (VIEW=above: looking down on it as the town view does.)
if process.env.VIEW == "above" then
	cam.CFrame = look(at + along * 160 + V(75, 80, 75).Unit * 480, at + along * 160)
end
local DRIVE = tonumber(process.env.DRIVE or "0")
local mine = at + along * 60 - side * 9
if DRIVE > 0 then
	cam.CFrame = look(mine - along * 27 + V(0, 11, 0), mine + along * 12 + V(0, 4, 0))
end
local function near(x, z, r) return (x - cx - along.X * 160) ^ 2 + (z - cz - along.Z * 160) ^ 2 < r * r end

local town = Instance.new("Folder")
town.Parent = ws
local TOWN = process.env.SCENE == "town"
local function street()
local function put(q)
	local p = Instance.new("Part")
	p.Size, p.Color = V(q.w, q.h, q.d), Color3.fromHex(q.c)
	p.CFrame = CF.new(q.x, q.y, q.z) * CF.Angles(0, q.ry or 0, 0) * CF.Angles(q.rx or 0, 0, 0)
	p.Material = Enum.Material[q.m or "SmoothPlastic"] or Enum.Material.SmoothPlastic
	p.Parent = town
end
for _, q in Metro.fixed("winter") do
	if not q.hidden and near(q.x, q.z, RANGE + 1600) then put(q) end
end
for _, s in Metro.spots("winter", true) do
	local far = not near(s.x, s.z, RANGE)
	if near(s.x, s.z, RANGE + 700) and (not far or s.far or s.rows) then
		local f = CF.new(s.x, s.y - 0.6, s.z) * CF.Angles(0, s.yaw or 0, 0)
		for _, q in s.make() do
			if not (far and (q.lod == "fine" or q.lod == "near")) then
				local ok, p = pcall(Farmland.make, q, f)
				if ok and p then p.Parent = town end
			end
		end
	end
end
-- The towers with their windows (client/Facades): whole rooms close by, lit panes further off.
local Shape = emu.require(SH.Facades)
local dark = HOUR == "night"
for k, t in Metro.towers(false) do
	local x, y, z, w, h, dd, yaw, wall = t[1], t[2], t[3], t[4], t[5], t[6], t[7], t[8]
	if near(x, z, 2600) then
		put({ x = x, y = y, z = z, w = w, h = h, d = dd, ry = yaw, c = wall, m = "Concrete" })
		local mid = CF.new(x, y - h / 2, z) * CF.Angles(0, yaw, 0)
		local style = Shape.style(k)
		for n = 0, 3 do
			local wide, deep = if n % 2 == 0 then w else dd, if n % 2 == 0 then dd else w
			local frame = mid * CF.Angles(0, n * math.pi / 2, 0) * CF.new(0, 0, deep / 2)
			local eye = frame:PointToObjectSpace(cam.CFrame.Position)
			if eye.Z < 0 then continue end
			local f = Shape.face(wide, h, wall, k * 4 + n, style)
			local nci, ncj = Shape.chunks(f)
			for ci = 0, nci - 1 do
				for cj = 0, ncj - 1 do
					local x0, x1, y0, y1 = Shape.rect(f, ci, cj)
					local dx, dy = math.max(0, x0 - eye.X, eye.X - x1), math.max(0, y0 - eye.Y, eye.Y - y1)
					local away = math.sqrt(dx * dx + dy * dy + eye.Z * eye.Z)
					local list = if away < 230 then Shape.chunk(f, ci, cj, true) else {}
					for _, q in list do
						local p = Instance.new("Part")
						p.Size, p.CFrame, p.Color = V(q.w, q.h, q.d), frame * CF.new(q.x, q.y, q.z), Color3.fromHex(if dark and q.lit then q.lit else q.c)
						p.Material = if dark and q.lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
						if q.t then p.Transparency = q.t end
						p.Parent = town
					end
				end
			end
			if eye.Magnitude > 200 and eye.Magnitude < 1800 then
				for i = 0, f.nU - 1 do
					for j = 0, f.nV - 1 do
						local at0 = V((i + 0.5) * f.cu - wide / 2, (j + 0.5) * f.cv, 0)
						local cj, ci = j // Shape.CHUNK, i // Shape.CHUNK
						local x0, x1, y0, y1 = Shape.rect(f, ci, cj)
						local dx, dy = math.max(0, x0 - eye.X, eye.X - x1), math.max(0, y0 - eye.Y, eye.Y - y1)
						if math.sqrt(dx * dx + dy * dy + eye.Z * eye.Z) >= 230 then
							local hex = dark and Shape.lit(f, i, j)
							local p = Instance.new("Part")
							p.Size, p.CFrame = V(f.cu * 0.62, f.cv * 0.62, 0.4), frame * CF.new(at0)
							p.Color = Color3.fromHex(hex or "#26303e")
							p.Material = if hex then Enum.Material.Neon else Enum.Material.SmoothPlastic
							p.Parent = town
						end
					end
				end
			end
		end
	end
end
local CARS = string.split(process.env.CARS or "kaze,hauler,camper", ",")
local pool = {}
for _, id in CARS do
	local ok, m = pcall(Builder.build, id)
	if ok and m and not Builder.boxed(m) then table.insert(pool, id) end
end
print("cars drawn:", table.concat(pool, " "))
for _, q in Metro.props() do
	if near(q.x, q.z, RANGE) then
		local id = if q.name == "car" then pool[q.seed % math.max(#pool, 1) + 1] else q.name
		local ok, m = pcall(Builder.build, id)
		if ok and m then
			if q.scale and q.scale ~= 1 then pcall(function() m:ScaleTo(q.scale) end) end
			m:PivotTo(CF.new(q.x, q.y - (PropHits.FOOT[q.name] or 0) * (q.scale or 1), q.z) * CF.Angles(0, q.yaw or 0, 0))
			m.Name = q.name
			for _, p in m:GetDescendants() do
				if q.name == "prop:lamp" and p:IsA("BasePart") and p.Material == Enum.Material.Neon then p:SetAttribute("Night", "#ffd890") end
			end
			m.Parent = town
		end
	end
end
-- Your own car, a little ahead.
do
	local ok, m = pcall(Builder.build, process.env.MINE or "kaze")
	if ok and m then
		local from = if DRIVE > 0 then mine + V(0, 0.1, 0) else at + along * 24 + side * 9 + V(0, 0.1, 0)
		m:PivotTo(if DRIVE > 0 then look(from, from - along * 60) else look(from, from + along * 66))
		m.Parent = ws
	end
end
end
local function snowTown()
	local ss = game:GetService("ServerScriptService").Server
	emu.require(SH.Game.__js).setClock(function() return 1760000000000 end)
	local towns = emu.require(ss.Towns).new(emu.require(SH.Game.store), function() return 1760000000000 end)
	towns:open(1, nil)
	local file = serde.decode("json", fs.readFile("tools/emulate/showcase-town.json"))
	towns:_with(1, function() emu.require(SH.Game.store).useGame.setState({ level = 60, buildings = file.buildings }) end)
	local save = towns:snapshot(1).save
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "Towns", town
	emu.require(ss.TownView).new(folder, "You", V(0, 0, 0), 1, function() end):render(save)
	local done = false
	coroutine.resume(coroutine.create(function()
		emu.require(client.Countryside).draw(V(0, 0, 0), folder)(save)
		done = true
	end))
	while not done do Emu.resumeWaits() end
	local snow = Instance.new("Part")
	snow.Name, snow.Size, snow.CFrame, snow.Color, snow.Parent = "Snow", V(4000, 2, 4000), CF.new(0, -1.6, 0), Color3.fromHex("#f0f3f8"), town
	-- (A winter lawn, whatever season the models were drawn for.)
	for _, p in folder:GetDescendants() do
		if p:IsA("BasePart") and math.max(p.Size.X, p.Size.Z) > 20 and p.Size.Y < 6 and p.Color.G > p.Color.R and p.Color.G > p.Color.B then p.Color = Color3.fromHex("#f0f3f8") end
	end
	cam.CFrame = look(V(75, 80, 75).Unit * 800, V(0, 0, 0))
	if process.env.VIEW == "road" then cam.CFrame = look(V(150, 11, 210), V(20, 14, 20)) end
end
if TOWN then snowTown() else street() end

-- The rays see the city's plan: streets and sidewalks flat, everything else the blocks' buildings.
local Asphalt, Roof = Instance.new("Part"), Instance.new("Part")
Asphalt.Name, Roof.Name = "Asphalt", "Tower"
local cy, sy = math.cos(Metro.YAW), math.sin(Metro.YAW)
local function inStreet(x, z)
	local ox, oz = Metro.toWorld(0, 0)
	local dx, dz = x - ox, z - oz
	local u, v = dx * cy - dz * sy, dx * sy + dz * cy
	for _, l in Metro.U_LINES do if math.abs(u - l) < 26 then return true end end
	for _, l in Metro.V_LINES do if math.abs(v - l) < 26 then return true end end
	return false
end
assert(TOWN or inStreet(cx, cz), "the camera stands in a street")
pcall(R.implementMethod, "Workspace", "Raycast", function(_, o, dir)
	if math.abs(dir.X) + math.abs(dir.Z) > 1e-3 or dir.Y > 0 then return nil end
	if TOWN then
		Asphalt.Name = if math.max(math.abs(o.X), math.abs(o.Z)) > 130 then "Meadow" else "Roof"
		return { Position = V(o.X, 0, o.Z), Normal = V(0, 1, 0), Instance = Asphalt, Material = Enum.Material.Snow, Distance = o.Y }
	end
	return { Position = V(o.X, Metro.Y, o.Z), Normal = V(0, 1, 0), Instance = if inStreet(o.X, o.Z) then Asphalt else Roof, Material = Enum.Material.Asphalt, Distance = o.Y - Metro.Y }
end)
pcall(R.implementMethod, "ParticleEmitter", "Emit", function() end)
pcall(R.implementMethod, "ParticleEmitter", "Clear", function() end)
local clock = emu.require(SH.Game.clock)
local phase = ({ night = 0.5, sunset = 0.265, noon = 0 })[HOUR]
clock.dayPhase = function() return phase end
local TownWeather = emu.require(client.TownWeather)
TownWeather.now = function() return { wind = 0, rain = 0, snow = 0 } end
TownWeather.skyFx = function() return { banks = 0 } end
local night = clock.nightAmount(phase)

-- The lamps, as client/Reflections picks them: nearest first.
local Refl = emu.require(client.Reflections)
local lamps, seen = {}, {}
for _, p in town:GetDescendants() do
	if p:IsA("BasePart") and p:GetAttribute("Night") and math.max(p.Size.X, p.Size.Y, p.Size.Z) < 14 then
		local n = string.lower(p.Name)
		local owner = p.Parent
		local pos = p.CFrame.Position
		if ((owner and owner.Name == "prop:lamp") or string.find(n, "lantern") or string.find(n, "lamp")) and pos.Y - Metro.Y > 6 then
			local k = math.floor(pos.X / 6) .. "," .. math.floor(pos.Z / 6)
			if not seen[k] then
				seen[k] = true
				p.Color = Color3.fromHex(p:GetAttribute("Night"))
				pcall(function() p.Position = pos end)
				table.insert(lamps, p)
			end
		end
	end
end
table.sort(lamps, function(a, b) return (a.CFrame.Position - cam.CFrame.Position).Magnitude < (b.CFrame.Position - cam.CFrame.Position).Magnitude end)
print("lamps", #lamps)
Refl.lamps = function() return if night > 0.02 then lamps else {}, night end
Refl.ground = function() return Metro.Y end

local tex = emu.require(SH.AuraTextures)
tex.stormpuff.id = 901
if tex.fogbank then tex.fogbank.id = if process.env.OLD then 0 else 902 end
-- (A foggy day, or DAY=clear: what most are like.)
emu.require(SH.FogLook).dayRoll = function() return if process.env.DAY == "clear" then 0.17 else 1 end
local Fog, Light = emu.require(client.GroundFog), emu.require(client.FogLight)
if process.env.OLD then
	-- (The fog as it was live before: PR 1083's numbers.)
	Fog.POOL, Fog.PEAK, Fog.NEAR_GONE, Fog.NEAR_FULL, Fog.SIZE, Fog.SPREAD, Fog.TALL.every = 16, 0.5, 26, 80, 42, 1.8, 1000
	emu.require(SH.FogLook).NIGHT = 0.6
end
local stir
if DRIVE > 0 then
	local Wake = emu.require(client.FogWake)
	TownWeather.road = function() return { wet = 0, slush = 0 } end
	emu.require(SH.FogLook).thickness = function() return 1 end -- (the most it ever is)
	stir = function(dt) Wake.car("me", nil, look(mine + V(0, 3, 0), mine + V(0, 3, 0) + along * 10), DRIVE, 0, dt) end
end
local t = 0
for _ = 1, tonumber(process.env.SECS or "40") * 30 do
	t += 1 / 30
	Fog.step(0, t, 1 / 30)
	if not process.env.OLD then Light.step(t, 1 / 30) end
	if DRIVE > 0 and not process.env.STILL then stir(1 / 30) end
end

local out = { parts = {}, puffs = {}, lamps = {} }
local function rgb(c) return { c.R, c.G, c.B } end
local function v3(v) return { v.X, v.Y, v.Z } end
local n = 0
for _, p in ws:GetDescendants() do
	if p:IsA("BasePart") and p.Transparency < 1 then
		local o = Gui.partOf(p)
		local hex = p:GetAttribute("Night")
		if hex and night > 0.5 then
			o.color, o.material, o.transparency = string.gsub(hex, "#", ""), "Neon", 0
		elseif p:GetAttribute("RoomKind") and night > 0.5 then
			n += 1
			if (n * 7919) % 100 < 42 then o.color, o.material = ({ "ffd890", "ffc878", "ffe6b4" })[n % 3 + 1], "Neon" else o.color = "1a2233" end
		end
		table.insert(out.parts, o)
	end
end
for _, p in ws:GetDescendants() do
	if p:IsA("ParticleEmitter") and p.Enabled and p.LocalTransparencyModifier < 0.995 then
		local e, part = p, p.Parent
		local function seq(s) local l = {} for _, k in s.Keypoints do table.insert(l, { k.Time, k.Value, k.Envelope }) end return l end
		table.insert(out.puffs, { name = part.Name, tex = if string.find(e.Texture, "902") then "fogbank" else "stormpuff", down = e.EmissionDirection == Enum.NormalId.Bottom, spread = e.SpreadAngle.X, spin = { e.Rotation.Min, e.Rotation.Max }, cf = { part.CFrame:GetComponents() }, box = v3(part.Size), size = seq(e.Size), clear = seq(e.Transparency), squash = seq(e.Squash), show = 1 - e.LocalTransparencyModifier,
			z = e.ZOffset, li = e.LightInfluence, le = e.LightEmission, bright = e.Brightness, color = rgb(e.Color.Keypoints[1].Value), rate = e.Rate, life = { e.Lifetime.Min, e.Lifetime.Max }, speed = { e.Speed.Min, e.Speed.Max } })
	end
end
for i = 1, math.min(#lamps, 20) do table.insert(out.lamps, { at = v3(lamps[i].CFrame.Position), color = rgb(lamps[i].Color) }) end
out.cam = { from = v3(cam.CFrame.Position), at = v3(cam.CFrame.Position + cam.CFrame.LookVector * 10) }
out.sun = { emu.require(SH.SunPath).towards(phase, night) }
out.night, out.dusk, out.ground, out.fog = night, clock.duskAmount(phase), Metro.Y, Fog.state().fog
fs.writeFile(process.args[2] or "build/fogstreet.json", serde.encode("json", out))
print("parts", #out.parts, "puffs", #out.puffs, "fog", out.fog)
