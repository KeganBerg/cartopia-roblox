--!nocheck
-- Heat haze (client/HeatHaze) run frame by frame, every effect in turn, checking what a picture
-- can't show here (this renderer doesn't bend light, so the look itself is judged in Studio): each
-- shimmer comes on where and when it should, stays off otherwise, eases instead of popping, keeps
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
pcall(roblox.implementMethod, "Workspace", "Raycast", function(_, origin, dir)
	if dir.Y > 0 then
		return if roof then { Position = origin + V(0, 10, 0), Material = Enum.Material.Metal } else nil
	end
	return { Position = V(origin.X, ground(origin.X, origin.Z), origin.Z), Material = Enum.Material.Sand, Normal = V(0, 1, 0) }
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

HeatHaze.canBend = function() return not S.low end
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
for _, p in folder:GetChildren() do
	p.CFrame = CFrame.new() -- (no default to read here)
end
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
local function shown(name)
	local n, most = 0, 0
	for _, p in folder:GetChildren() do
		if p.Name == name and p.Transparency < 0.99999 then
			n += 1
			most = math.max(most, 1 - p.Transparency)
		end
	end
	return n, most
end
-- Steps `secs`, watching every sheet: the biggest change in clearness in a frame (as a share of
-- full), the biggest jump of one that stays in view, and any position that isn't a number.
local pop, popAt, jump, jumpAt, nan = 0, "", 0, "", false
local function run(secs, each)
	for _ = 1, math.floor(secs * 60 + 0.5) do
		now += 1 / 60
		ws:SetAttribute("EmuNow", now)
		if each then each() end
		local before = {}
		for i, p in folder:GetChildren() do
			before[i] = { p.Transparency, p.CFrame.Position }
		end
		tick(1 / 60)
		for i, p in folder:GetChildren() do
			local a, b = before[i], p.CFrame.Position
			if b.X ~= b.X or b.Y ~= b.Y or b.Z ~= b.Z then nan = true end
			local d = math.abs(p.Transparency - a[1]) / (1 - HeatHaze.CLEAR)
			if d > pop then pop, popAt = d, `{p.Name} {a[1]} -> {p.Transparency}` end
			if a[1] < 0.9999 and p.Transparency < 0.9999 then
				local m = (b - a[2]).Magnitude
				if m > jump then jump, jumpAt = m, p.Name end
			end
		end
	end
end
local function smooth(what)
	check(not nan, what .. ": every position is a real one")
	check(pop < 0.2, `{what}: no popping (most in a frame {math.floor(pop * 100)}% {popAt})`)
	check(jump < 1.5, `{what}: nothing jumps (most in a frame {math.floor(jump * 100) / 100} studs {jumpAt})`)
	pop, popAt, jump, jumpAt, nan = 0, "", 0, "", false
end

print("Roads")
run(2)
check(shown("Shimmer") == 0, "none in the cold town")
DayNight.desert = true
run(2)
check(shown("Shimmer") == 5, "five bands in the desert by day")
smooth("desert")
S.phase = 0.5
run(2)
check(shown("Shimmer") == 0, "none at night")
S.phase = 0
run(2)
roof = true
run(2)
check(shown("Shimmer") == 0, "none under a roof")
roof = false
run(2)
smooth("night and roof")
-- Driving at 150 studs a second over rolling dunes, buildings coming up ahead.
-- (None where the camera itself is: a car doesn't drive through them.)
local dz = 20
ground = function(x, z)
	return if z % 900 < 120 and math.abs(z - dz) > 70 then 40 else math.sin(z / 90) * 4
end
run(10, function()
	dz -= 2.5
	look(V(0, 12, dz), V(0, 10, dz - 100))
end)
check(jump < 4 and pop < 0.2 and not nan, `driving over dunes past buildings: smooth (jump {jump} {jumpAt}, pop {pop} {popAt})`)
ground = function() return 0 end
level()
run(2)
pop, popAt, jump, jumpAt = 0, "", 0, ""
look(V(0, 8, 0), V(0, 0, -0.01))
run(2)
check(shown("Shimmer") == 0, "none looking straight down")
smooth("looking down")
level()
run(2)
S.low = true
run(2)
check(shown("Shimmer") == 0, "none on phones and low graphics")
S.low = false
smooth("phones")
DayNight.desert = false
run(2)

print("Exhaust")
S.active, S.speed, S.throttle = true, 40, 1
run(2)
check(shown("ExhaustShimmer") == 0, "none in the cold town")
S.boost = true
run(2)
check(shown("ExhaustShimmer") == 1, "on boost in town")
S.speed, S.throttle = 0, 0
run(2)
check(shown("ExhaustShimmer") == 0, "none holding boost while parked")
S.speed, S.throttle = 40, 1
TownWeather.last = { weather = { snow = 0.5 } }
run(2)
check(shown("ExhaustShimmer") == 0, "none while it snows")
TownWeather.last = nil
run(2)
S.drift = true
run(1)
S.drift = false
run(3)
check(shown("ExhaustShimmer") == 0, "none while the drift smoke hangs")
run(3)
check(shown("ExhaustShimmer") == 1, "back once it's gone")
S.boost = false
run(2)
smooth("exhaust")

print("Hot engine")
S.speed = 95
run(21)
check(shown("BonnetShimmer") == 0, "none on the move")
S.speed = 0
run(3)
check(shown("BonnetShimmer") == 1, "on once stopped after a hard run")
run(20)
check(shown("BonnetShimmer") == 0, "gone after a while")
smooth("hot engine")
S.active = false

print("Fires")
local tags = game:GetService("CollectionService")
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
local f1, e1 = fire(4, -20, V(1, 1, 1), true)
run(2)
check(shown("FireShimmer") == 1, "over a lit fire")
smooth("fire lit")
e1.Enabled = false
run(2)
check(shown("FireShimmer") == 0, "gone when it's put out")
smooth("fire put out")
e1.Enabled = true
for i = 1, 9 do fire(-20 + i * 4, -30 - i, V(1, 1, 1), true) end
run(2)
check(shown("FireShimmer") == 6, "no more than six at once")
smooth("many fires")
-- Walking past them: which six are nearest keeps changing.
local z = 20
run(6, function()
	z -= 0.25
	look(V(0, 8, z), V(0, 6, z - 100))
end)
smooth("walking past fires")
for _, c in ws:GetChildren() do if c.Name == "Fire" then c:Destroy() end end
level()
run(1)
smooth("fires gone")
fire(0, -150, V(300, 1, 300), false)
run(2)
check(shown("FireShimmer") == 1, "one band over lava")
local yaw = 0
run(4, function()
	yaw += math.rad(90) / 60
	look(V(0, 8, 20), V(math.sin(yaw) * 100, 6, 20 - math.cos(yaw) * 100))
end)
check(not nan, "lava: every position is a real one while looking round")
for _, c in ws:GetChildren() do if c.Name == "Fire" then c:Destroy() end end
level()
run(1)
pop, jump, nan = 0, 0, false

print("Fireworks and fly-overs")
local k = 0
run(6, function()
	k += 1
	if k % 9 == 0 then
		HeatHaze.burst(V(-60 + (k / 9 % 4) * 40, 5, -80), 3, 1.4)
	end
end)
check(shown("BurstShimmer") > 0, "over the mortars")
smooth("fireworks")
run(2)
check(shown("BurstShimmer") == 0, "gone after the show")
smooth("the show's end")
local x = -300
run(5, function()
	x += 1
	HeatHaze.trail("flyover", V(x, 200, -300), 20)
end)
check(shown("BurstShimmer") == 1, "behind a plane")
smooth("plane")
HeatHaze.trail("flyover", nil, 0)
run(1)
check(shown("BurstShimmer") == 0, "gone with the plane")
smooth("the plane gone")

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
	local z = folder:FindFirstChild("ExhaustShimmer").CFrame.Position.Z
	check(z > half + 1.2 and z < half + 1.8, `a car {half * 2} long: just behind its tail ({math.floor((z - half) * 10) / 10} clear)`)
	car:Destroy()
end
S.active = false
run(1)
pop, popAt, jump, jumpAt = 0, "", 0, ""
local own = fire(4, -20, V(1, 1, 1), true)
run(2)
own:Destroy()
run(2)
check(shown("FireShimmer") == 0, "gone when the place it's in is taken down")
smooth("a place taken down")
check(not broke, "never stood down on an error")

print(`\n{checks} checks, {fails} failed`)
process.exit(if fails > 0 then 1 else 0)
