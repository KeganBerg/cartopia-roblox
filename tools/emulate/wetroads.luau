--!nocheck
-- A car driving down a wet road (client/WetRoads, client/RainGlass) with the game's own code: checks that
-- the tires spray only on a wet road, splash through puddles and leave nothing behind, and that the rain
-- lies on the car's glass. With a second argument, writes what was drawn each frame for a picture.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/wetroads.luau build/place.rbxl [out.json] [car] [slush]

local fs, serde, process = require("@lune/fs"), require("@lune/serde"), require("@lune/process")
local Emu = require("./roblox")
local Gui = require("./gui")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame, Color3 = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3

local out, id, slushy = process.args[2], process.args[3] or "civic", process.args[4] == "slush"
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
Emu.fakeMeshPacks(emu)
local Builder = emu.require(RS.Shared.Models.Builder)
Builder.loadMeshes(1)
local Textures = emu.require(RS.Shared.AuraTextures)
for _, k in { "puddle", "puddletwo", "watersheet", "rainglass", "wetmist" } do
	Textures[k] = { id = math.max(if Textures[k] then Textures[k].id else 0, 1) } -- (drawn, whether or not it's uploaded yet)
end
local now = 100
Emu.clock = function()
	return now
end

local me = Instance.new("Player")
me.Name = "You"
me.Parent = game:GetService("Players")
game:GetService("Players").LocalPlayer = me
local character = Instance.new("Model")
local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.Size = Vector3.new(2, 2, 1)
root.Parent = character
character.PrimaryPart = root
character.Parent = game.Workspace
me.Character = character

-- A road 44 studs wide down the Z axis, grass beside it.
local road = Instance.new("Part")
road.Name = "Asphalt"
road.Size = Vector3.new(44, 1, 4000)
local grass = Instance.new("Part")
grass.Name = "Turf"
grass.Size = Vector3.new(1, 1, 1)
local looks = 0
roblox.implementMethod("Workspace", "Raycast", function(_, from, dir)
	looks += 1
	if dir.Y > 0 or from.Y < 0 or from.Y + dir.Y > 0 then
		return nil
	end
	local on = if math.abs(from.X) < 22 then road else grass
	return { Instance = on, Position = Vector3.new(from.X, 0, from.Z), Normal = Vector3.new(0, 1, 0), Material = roblox.Enum.Material.Asphalt }
end)
local bursts = {}
roblox.implementMethod("ParticleEmitter", "Emit", function(e, n)
	table.insert(bursts, { e = e, n = n })
end)
roblox.implementMethod("Beam", "SetTextureOffset", function() end)

local C = game:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("Client") or game:GetService("StarterPlayer").StarterPlayerScripts:GetChildren()[1]
local Weather, Drive, Camera = emu.require(C.TownWeather), emu.require(C.CarDrive), emu.require(C.TownCamera)
local WetRoads, RainGlass = emu.require(C.WetRoads), emu.require(C.RainGlass)
local WetLook = emu.require(RS.Shared.WetLook)
local Wheels = emu.require(RS.Shared.Models.Wheels)

local weather = WetLook.DRY
Weather.road = function()
	return weather
end
local speed, driving, rig = 0, true, nil
Drive.isActive = function()
	return driving
end
Drive.speed = function()
	return speed
end
Drive.wheels = function()
	return rig
end
Camera.isWalking = function()
	return true
end

local FLIP = CFrame.Angles(0, math.pi, 0)
local car = Builder.build(id, Color3.fromHex("#c8402f"))
car:SetAttribute("Model", id)
car:ScaleTo(0.8)
car:PivotTo(FLIP)
car.Parent = game.Workspace
local parts, rest = {}, {}
for _, d in car:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		table.insert(parts, d)
		table.insert(rest, d.CFrame)
	end
end
rig = Wheels.rig(car, id, FLIP)
if not rig then
	-- (A quick model build leaves the wheels out: a middling car's.)
	rig = { corners = {} }
	for _, v in { { -2.7, 3.7 }, { 2.7, 3.7 }, { -2.7, -3.9 }, { 2.7, -3.9 } } do
		table.insert(rig.corners, { front = v[2] > 0, centre = Vector3.new(v[1], 1.1, v[2]) })
	end
end

local x, z = 6, 0
local function at()
	return CFrame.new(x, 0, z)
end
local function frame(dt)
	now += dt
	z -= speed * dt
	for i, p in parts do
		p.CFrame = at() * rest[i]
	end
	root.CFrame = at() * CFrame.new(0, 3, 0)
	table.clear(bursts)
	WetRoads.step()
	RainGlass.car("me", car, speed, 0)
end
local function kids(name)
	local f = game.Workspace:FindFirstChild("WetRoads")
	local n = {}
	for _, p in if f then f:GetChildren() else {} do
		if p.Name == name then
			table.insert(n, p)
		end
	end
	return n
end
local bad = 0
local function check(ok, msg)
	print((if ok then "  ok   " else "  FAIL ") .. msg)
	if not ok then
		bad += 1
	end
end

speed = 90
for _ = 1, 30 do
	frame(1 / 60)
end
check(#kids("Spray") == 0 and #kids("Puddle") == 0 and car:FindFirstChildWhichIsA("Beam", true) == nil, "a dry road: no spray, no puddles, no rain on the glass")

weather = if slushy then WetLook.road({ wet = 0, cover = 1, rain = 0, snow = 0.6 }) else WetLook.road({ wet = 1, cover = 0, rain = 1, snow = 0 })
speed = 0
for _ = 1, 240 do
	frame(1 / 60)
end
local spray = 0
for _, p in kids("Spray") do
	spray += p.Mist.Rate
end
check(spray == 0, "standing in the wet: no spray")
local ponds = {}
for _, p in kids("Puddle") do
	if p:FindFirstChildOfClass("Decal").Transparency < 0.9 then
		table.insert(ponds, p)
	end
end
check(#ponds >= 3, `{#ponds} puddles lie on the road close by`)
local off = 0
for _, p in ponds do
	if math.abs(p.CFrame.X) + p.Size.Z * 0.4 > 22 then
		off += 1
	end
end
check(off == 0, "all of them on the road, none over its edge")
local frames, splashes = {}, 0
speed = 110
-- (Steered through the next puddle ahead, on its left wheels.)
local aim
for _, p in ponds do
	if p.CFrame.Z < z - 60 and (not aim or p.CFrame.Z > aim.CFrame.Z) then
		aim = p
	end
end
if aim then
	x = aim.CFrame.X + 2.7
end
local looked = looks
for f = 1, 150 do
	frame(1 / 60)
	splashes += #bursts
	if out then
		local row = { car = { at():GetComponents() }, speed = speed, spray = {}, ponds = {}, bursts = {} }
		for i, p in kids("Spray") do
			row.spray[i] = { cf = { p.CFrame:GetComponents() }, jet = { (p.CFrame * p.Jet.CFrame):GetComponents() }, mist = p.Mist.Rate, drops = p.Jet.Drops.Rate }
			for _, b in bursts do
				if b.e:IsDescendantOf(p) then
					table.insert(row.bursts, { i, b.e.Name, b.n })
				end
			end
		end
		for _, p in kids("Puddle") do
			local d = p:FindFirstChildOfClass("Decal")
			if d.Transparency < 1 then
				table.insert(row.ponds, { cf = { p.CFrame:GetComponents() }, size = { p.Size.X, p.Size.Z }, t = d.Transparency, color = d.Color3:ToHex(), kind = d.Texture })
			end
		end
		table.insert(frames, row)
	end
end
print(`  {(looks - looked) / 150} rays a frame`)
check((looks - looked) / 150 < 25, "few looks at the ground a frame")
spray = 0
for _, p in kids("Spray") do
	spray += p.Mist.Rate
end
check(#kids("Spray") >= 4 and spray > 10, `driving in the wet: both back tires spray ({#kids("Spray")} wheels, {spray} puffs a second)`)
check(not aim or splashes > 0, "a puddle splashes")
local beams = {}
for _, b in car:GetDescendants() do
	if b:IsA("Beam") then
		table.insert(beams, b)
	end
end
check(#beams == 3 or #beams == 6, `{#beams} strips of rain on the glass`)

if out then
	local list, glass = {}, {}
	for i, p in parts do
		local d = Gui.partOf(p)
		d.cf = { rest[i]:GetComponents() }
		table.insert(list, d)
	end
	for _, b in beams do
		local a0, a1 = b.Attachment0, b.Attachment1
		local w0, w1 = at():Inverse() * b.Parent.CFrame * a0.CFrame, at():Inverse() * b.Parent.CFrame * a1.CFrame
		local k = {}
		for _, q in b.Transparency.Keypoints do
			table.insert(k, { q.Time, q.Value })
		end
		table.insert(glass, { a = { w0:GetComponents() }, b = { w1:GetComponents() }, c0 = b.CurveSize0, c1 = b.CurveSize1, w0 = b.Width0, w1 = b.Width1, speed = b.TextureSpeed, long = b.TextureLength, t = k })
	end
	local e = kids("Spray")[1]
	local function seq(s)
		local k = {}
		for _, q in s.Keypoints do
			table.insert(k, { q.Time, q.Value, q.Envelope })
		end
		return k
	end
	local kinds = {}
	for _, n in { "Mist", "Drops", "Sheet" } do
		local p = e:FindFirstChild(n, true)
		kinds[n] = { locked = p.LockedToPart, size = seq(p.Size), t = seq(p.Transparency), life = { p.Lifetime.Min, p.Lifetime.Max }, speed = { p.Speed.Min, p.Speed.Max }, spread = { p.SpreadAngle.X, p.SpreadAngle.Y }, ay = p.Acceleration.Y, drag = p.Drag, z = p.ZOffset, color = p.Color.Keypoints[1].Value:ToHex(), squash = if n == "Drops" then p.Squash.Keypoints[1].Value else 0, box = { e.Size.X, e.Size.Y, e.Size.Z } }
	end
	fs.writeFile(out, serde.encode("json", { parts = list, frames = frames, glass = glass, kinds = kinds }))
end

driving = false
speed = 0
weather = WetLook.DRY
for _ = 1, 400 do
	frame(1 / 60)
end
check(#kids("Puddle") == 0 and car:FindFirstChildWhichIsA("Beam", true) == nil, "dry again: puddles and rain are gone")
if bad > 0 then
	process.exit(1)
end
