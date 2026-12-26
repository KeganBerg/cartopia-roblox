--!nocheck
-- Heat haze (client/HeatHaze) run frame by frame, every effect in turn, checking what a picture
-- can't show here (the look itself is judged in Studio): each
-- one comes on where and when it should, stays off otherwise, eases instead of popping, keeps
-- its place from frame to frame, and never gets a broken position.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/heathaze.luau
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Vector3, CFrame, Instance, Enum = roblox.Vector3, roblox.CFrame, roblox.Instance, roblox.Enum
local V = Vector3.new

local emu = Emu.load("build/place.rbxl")
local game = emu.game
local ws = game:GetService("Workspace")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client

-- (Lune's parts have no Position of their own, so HeatHaze reads it off the CFrame here.)
-- A flat world at y = 0, with a roof overhead when `roof` is set.
local roof = false
local ground = function() return 0 end
-- The road: 34 wide, along x = road(z), sand either side.
local road = function() return 0 end
pcall(roblox.implementMethod, "Workspace", "Raycast", function(_, origin, dir)
	if dir.Y > 0 then
		return if roof then { Position = origin + V(0, 10, 0), Material = Enum.Material.Metal } else nil
	end
	return { Position = V(origin.X, ground(origin.X, origin.Z), origin.Z), Material = if math.abs(origin.X - road(origin.Z)) < 17 then Enum.Material.Asphalt else Enum.Material.Sand, Normal = V(0, 1, 0) }
end)
local fires = {}
pcall(roblox.implementMethod, "CollectionService", "GetTagged", function(_, tag)
	local out = {}
	-- (The same list each time: Lune gives a part a new handle on every lookup.)
	for _, c in fires do
		if tag == "HeatSource" and c.Parent then table.insert(out, c) end
	end
	return out
end)
local me = Instance.new("Player")
me.Name = "Me"
local char = Instance.new("Model")
char.Name = "Me"
char.Parent = ws
local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.CFrame = CFrame.new(0, 3, 0)
root.Parent = char
me.Character = char
me.Parent = game:GetService("Players")
game:GetService("Players").LocalPlayer = me
Emu.players = { me }

local tick
Emu.onBind = function(_, name, _, fn)
	if name == "HeatHaze" then
		tick = fn
	end
end
local broke = false
Emu.onUnbind = function(_, name)
	broke = broke or name == "HeatHaze"
end

local DayNight = emu.require(client.DayNight)
local CarDrive = emu.require(client.CarDrive)
local Detail = emu.require(client.Detail)
local TownWeather = emu.require(client.TownWeather)
local clock = emu.require(game:GetService("ReplicatedStorage").Shared.Game.clock)
-- It reads the time from here, so a check doesn't wait for real seconds.
local now = 1000
ws:SetAttribute("EmuNow", now)
client.HeatHaze.Source = 'local os = { clock = function() return workspace:GetAttribute("EmuNow") end }\n' .. client.HeatHaze.Source:gsub("src%.Position", "src.CFrame.Position"):gsub("hit%.CFrame%.Position", "hit.Position")
local HeatHaze = emu.require(client.HeatHaze)

-- The game's state, set by hand.
local S = { active = false, speed = 0, throttle = 0, boost = false, drift = false, slip = 0, low = false, phase = 0 }
CarDrive.isActive = function() return S.active end
CarDrive.speed = function() return S.speed end
CarDrive.engine = function() return { throttle = S.throttle, top = 100, air = false, boost = S.boost } end
CarDrive.drifting = function() return S.drift end
CarDrive.slip = function() return S.slip end
Detail.low = function() return S.low end
clock.dayPhase = function() return S.phase end

-- (Its pictures count as uploaded here.)
local pics = emu.require(game:GetService("ReplicatedStorage").Shared.AuraTextures)
for _, k in { "hazeroad", "hazeair" } do
	if not pics[k] or pics[k].id == 0 then pics[k] = { id = 1 } end
end
local emitted = 0
pcall(roblox.implementMethod, "ParticleEmitter", "Emit", function(_, n) emitted += n end)
HeatHaze.start()
local cam = ws.CurrentCamera
local function look(at, to)
	local l = (to - at).Unit
	local right = l:Cross(V(0, 1, 0))
	right = if right.Magnitude < 1e-3 then V(1, 0, 0) else right.Unit
	local up, b = right:Cross(l), -l
	cam.CFrame = CFrame.new(at.X, at.Y, at.Z, right.X, up.X, b.X, right.Y, up.Y, b.Y, right.Z, up.Z, b.Z)
end
local function level() look(V(0, 8, 20), V(0, 6, -100)) end
level()

local folder = ws:FindFirstChild("HeatHaze")
local fails, checks = 0, 0
local function check(ok, what)
	checks += 1
	if not ok then
		fails += 1
		print("  FAIL " .. what)
	else
		print("  ok   " .. what)
	end
end
local anchor = folder:FindFirstChild("MirageAnchor")
local bandList = {}
for _, c in anchor:GetChildren() do
	-- (Each band is a pair of beams that go together: one of each.)
	if c.ClassName == "Beam" and c.TextureSpeed ~= 0 and math.abs(c.TextureSpeed) < 0.1 then table.insert(bandList, c) end
	if c.ClassName == "Attachment" then c.Position = V(0, 0, 0) end -- (no default to read here)
end
local vents = {}
for _, p in folder:GetChildren() do
	local e = p:FindFirstChild("Air")
	if e then table.insert(vents, { part = p, air = e }) end
end
local function clear(b)
	local best = 1
	if b.Enabled then
		for _, k in b.Transparency.Keypoints do best = math.min(best, k.Value) end
	end
	return best
end
local function showing()
	local n = 0
	for _, b in bandList do if clear(b) < 0.999 then n += 1 end end
	return n
end
local function blowing(name)
	local n = 0
	for _, v in vents do if v.part.Name == name and v.air.Rate > 0 then n += 1 end end
	return n
end
-- Steps `secs`, watching every band and vent: the biggest change in a band's clearness in a frame,
-- the biggest jump of one that stays in view (against the camera, which carries it), any position
-- that isn't a number, and any vent whose strands change size, or that hops, while some are in the air.
local pop, jump, nan, resized, hopped = 0, 0, false, "", ""
local seen = {}
local function run(secs, each)
	for _ = 1, math.floor(secs * 60 + 0.5) do
		now += 1 / 60
		ws:SetAttribute("EmuNow", now)
		local cam0 = cam.CFrame.Position
		if each then each() end
		local moved = cam.CFrame.Position - cam0
		local before = {}
		for i, b in bandList do before[i] = { clear(b), b.Attachment0.Position } end
		tick(1 / 60)
		for i, b in bandList do
			local a, p = before[i], b.Attachment0.Position
			if p.X ~= p.X or p.Y ~= p.Y or p.Z ~= p.Z then nan = true end
			pop = math.max(pop, math.abs(clear(b) - a[1]))
			if a[1] < 0.999 and clear(b) < 0.999 then
				jump = math.max(jump, (p - a[2] - moved).Magnitude)
			end
		end
		for i, v in vents do
			local p = v.part.CFrame.Position
			if p.X ~= p.X or p.Y ~= p.Y or p.Z ~= p.Z then nan = true end
			local size = tostring(v.air.Size)
			local s = seen[i]
			if s and now - s.last < 1.2 then
				if s.size ~= size then resized = v.part.Name end
				if v.part.Name == "FireAir" and (p - s.p).Magnitude > 3 then hopped = v.part.Name end
			end
			seen[i] = { size = size, p = p, last = if v.air.Rate > 0 then now else (if s then s.last else -1e9) }
		end
	end
end
local function smooth(what, far)
	check(not nan, what .. ": every position is a real one")
	check(pop < 0.06, `{what}: no band pops (most in a frame {pop})`)
	check(jump < (far or 0.5), `{what}: no band jumps (most in a frame {jump})`)
	check(resized == "" and hopped == "", `{what}: strands in the air keep their size and place {resized}{hopped}`)
	pop, jump, nan, resized, hopped = 0, 0, false, "", ""
end

print("Mirage")
run(2)
check(showing() == 0, "none in the cold town")
DayNight.desert = true
run(2)
check(showing() == 4, "four bands in the desert by day")
smooth("desert")
S.phase = 0.5
run(2)
check(showing() == 0, "none at night")
S.phase = 0
run(2)
roof = true
run(2)
check(showing() == 0, "none under a roof")
roof = false
run(2)
smooth("night and roof")
-- Driving at 150 studs a second over rolling dunes, buildings coming up ahead.
-- (None where the camera itself is: a car doesn't drive through them.)
local dz = 20
ground = function(x, z)
	return if z % 900 < 120 and math.abs(z - dz) > 70 then 40 else math.sin(z / 90) * 4
end
look(V(0, 12, dz), V(0, 10, dz - 100))
run(2)
pop, jump = 0, 0
run(10, function()
	dz -= 2.5
	look(V(0, 12, dz), V(0, 10, dz - 100))
end)
smooth("driving over dunes past buildings", 1.5)
ground = function() return 0 end
level()
run(2)
pop, jump = 0, 0
-- A bend: the bands stay on the road as it swings off to the side, and go when it's out of reach.
local bent = 0
road = function(z) return if z < -100 then bent else 0 end
run(3, function() bent = math.min(bent + 0.25, 14) end)
local mid = bandList[4].Attachment0.Position:Lerp(bandList[4].Attachment1.Position, 0.5).X
check(math.abs(mid - 14) < 6 and showing() == 4, `on the road round a slight bend ({mid} of 14)`)
run(3, function() bent = math.min(bent + 0.25, 40) end)
check(showing() == 0, "none across a sharp bend")
bent = 300
run(2)
check(showing() == 0, "none over open sand, off the road")
road = function() return 0 end
run(2)
smooth("round a bend", 1.5)
look(V(0, 8, 0), V(0, 0, -0.01))
run(2)
check(showing() == 0, "none looking straight down")
local h = 8
run(3, function()
	h += 0.4
	look(V(0, h, 20), V(0, h - 2, -100))
end)
check(showing() == 0, "none from the town's top-down view")
pop, jump, nan = 0, 0, false
level()
run(2)
S.low = true
run(2)
check(showing() == 2, "two bands on phones")
S.low = false
run(2)
smooth("phones")
DayNight.desert = false
run(2)

print("Exhaust")
S.active, S.speed, S.throttle = true, 40, 1
run(2)
check(blowing("ExhaustAir") == 0, "none in the cold town")
S.boost = true
run(2)
check(blowing("ExhaustAir") == 1, "on boost in town")
S.speed, S.throttle = 0, 0
run(2)
check(blowing("ExhaustAir") == 0, "none holding boost while parked")
S.speed, S.throttle = 40, 1
TownWeather.last = { weather = { snow = 0.5 } }
run(2)
check(blowing("ExhaustAir") == 0, "none while it snows")
TownWeather.last = nil
S.boost = false
run(2)
smooth("exhaust")

print("Hot engine")
S.speed = 95
run(21)
check(blowing("BonnetAir") == 0, "none on the move")
S.speed = 0
run(3)
check(blowing("BonnetAir") == 1, "on once stopped after a hard run")
run(20)
check(blowing("BonnetAir") == 0, "gone after a while")
smooth("hot engine")
S.active = false

print("Fires")
local function fire(x, z, size, emitter)
	local p = Instance.new("Part")
	p.Name = "Fire"
	p.Anchored = true
	p.Size = size
	p.CFrame = CFrame.new(x, 1, z)
	table.insert(fires, p)
	local e
	if emitter then
		e = Instance.new("ParticleEmitter")
		e.Enabled = true
		e.Parent = p
	end
	p.Parent = ws
	return p, e
end
local function douse()
	for _, c in ws:GetChildren() do if c.Name == "Fire" then c:Destroy() end end
	level()
	run(3)
end
local f1, e1 = fire(4, -20, V(1, 1, 1), true)
run(1)
check(blowing("FireAir") == 1, "over a lit fire")
e1.Enabled = false
run(1)
check(blowing("FireAir") == 0, "stops when it's put out")
e1.Enabled = true
for i = 1, 9 do fire(-20 + i * 4, -30 - i, V(i % 3 + 1, 1, 1), true) end
run(3)
check(blowing("FireAir") == 6, "no more than six at once")
S.low = true
run(3)
check(blowing("FireAir") == 3, "three on phones")
S.low = false
run(3)
-- Walking past them: which six are nearest keeps changing.
local z = 20
run(6, function()
	z -= 0.25
	look(V(0, 8, z), V(0, 6, z - 100))
end)
smooth("walking past fires")
douse()
check(blowing("FireAir") == 0, "gone when the place they're in is taken down")
local near = fire(0, 20, V(1, 1, 1), true)
run(2)
check(blowing("FireAir") == 0, "none from a fire right under the camera")
near:Destroy()
douse()
fire(0, -150, V(300, 1, 300), false)
run(2)
check(blowing("FireAir") == 1, "off a patch of lava")
local yaw = 0
run(4, function()
	yaw += math.rad(90) / 60
	look(V(0, 8, 20), V(math.sin(yaw) * 100, 6, 20 - math.cos(yaw) * 100))
end)
check(not nan, "lava: every position is a real one while looking round")
douse()
pop, jump, nan, resized, hopped = 0, 0, false, "", ""

print("Fireworks and fly-overs")
local k = 0
run(6, function()
	k += 1
	if k % 9 == 0 then
		HeatHaze.burst(V(-60 + (k / 9 % 4) * 40, 5, -80), 3, 1.4)
	end
end)
check(emitted > 0, `puffs over the mortars ({emitted} strands)`)
local x = -300
run(5, function()
	x += 1
	HeatHaze.trail("flyover", V(x, 200, -300), 20)
end)
check(blowing("TrailAir") == 1, "behind a plane")
HeatHaze.trail("flyover", nil, 0)
run(1)
check(blowing("TrailAir") == 0, "gone with the plane")
smooth("fireworks and planes")

print("Car sizes")
for _, half in { 5, 9, 14 } do
	local car = Instance.new("Model")
	car.Name = "DrivenCar"
	local b = Instance.new("Part")
	b.Size = V(7, 4, half * 2)
	b.Transparency = 0
	b.CFrame = root.CFrame
	b.Parent = car
	car.Parent = ws
	S.active, S.speed, S.boost, S.throttle = true, 40, true, 1
	run(2)
	local back = folder:FindFirstChild("ExhaustAir").CFrame.Position.Z
	check(back > half + 2 and back < half + 4, `a car {half * 2} long: just behind its tail ({math.floor((back - half) * 10) / 10} clear)`)
	car:Destroy()
end
check(not broke, "never stood down on an error")

print(`\n{checks} checks, {fails} failed`)
process.exit(if fails > 0 then 1 else 0)
