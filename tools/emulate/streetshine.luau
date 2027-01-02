--!nocheck
-- A night drive down a street of lamps with a traffic light at its end (client/StreetShine): the lamps'
-- shine must rise and fall on the car without a jump, the traffic light's colour must come and go softly
-- and change with it, and nothing shows by day.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/streetshine.luau build/place.rbxl

local process = require("@lune/process")
local Emu = require("./roblox")
local R = require("@lune/roblox")
local V3, CF, Color3 = R.Vector3, R.CFrame, R.Color3

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local client = emu.game:GetService("StarterPlayer").StarterPlayerScripts.Client
local ws = emu.game.Workspace
local cam = ws.CurrentCamera or R.Instance.new("Camera")
cam.Parent = ws
ws.CurrentCamera = cam
local bad = 0
local function check(ok, msg)
	print((if ok then "  ok   " else "  FAIL ") .. msg)
	bad += if ok then 0 else 1
end
local function part(name, at, parent)
	local p = R.Instance.new("Part")
	p.Name, p.Size, p.Color = name, V3.new(1, 1, 1), Color3.fromHex("#ffd39a")
	p.CFrame = CF.new(at.X, at.Y, at.Z)
	p.Position = at
	p.Parent = parent
	return p
end

local me = R.Instance.new("Player")
me.Parent = emu.game:GetService("Players")
emu.game:GetService("Players").LocalPlayer = me
local char = R.Instance.new("Model")
char.Parent = ws
me.Character = char
local root = part("HumanoidRootPart", V3.new(0, 3, 0), char)
local car = R.Instance.new("Model")
car.Name = "Car"
car.Parent = char
part("Body", V3.new(0, 2, 0), car).Size = V3.new(6, 4, 14)
me:SetAttribute("Driving", true)

local Refl, Glow, Shine = emu.require(client.Reflections), emu.require(client.StreetGlow), emu.require(client.StreetShine)
local night, wet = 1, 1
Glow.now = function()
	return night, wet
end
-- Lamps 84 studs apart down both kerbs, one side half a gap on from the other.
local lamps = {}
for i = -2, 12 do
	table.insert(lamps, part("Lamp", V3.new(-20, 17, -i * 84), ws))
end
Refl.street = function()
	return lamps
end
local signal = part("SignalLit", V3.new(17, 15, -600), ws)
signal.Color = Color3.fromHex("#ff3b30")
signal:SetAttribute("Out", V3.new(0, 0, 1))
signal:SetAttribute("Mid", V3.new(-17, 0, 0))
signal:SetAttribute("Road", 0)
Shine.lamps = function()
	return { signal }
end

local most, least, jump, last, streak = 0, math.huge, 0, nil, 0
local DT = 1 / 30
local function at(z)
	root.CFrame = CF.new(0, 3, z)
	root.Position = V3.new(0, 3, z)
	cam.CFrame = CF.new(0, 9, z + 24)
	Shine.step(DT)
	return Shine.state()
end
for k = 0, 180 do -- (90 studs a second)
	local s = at(-k * 3)
	if k > 10 then
		most, least = math.max(most, s.shine), math.min(least, s.shine)
		jump = math.max(jump, math.abs(s.shine - last))
	end
	last = s.shine
	streak = math.max(streak, s.streaks)
end
print(string.format("  shine %.2f to %.2f, most in a frame %.2f", least, most, jump))
check(most > 1.5 and least < most / 8, "each lamp's shine rises and falls")
check(jump < most / 6, "no jump on the car")
check(streak == 1, "the traffic light's streak on a wet road")
check(at(-540).lights == 1, "and its light on the road")
signal.Color = Color3.fromHex("#2ee86f")
for _ = 1, 15 do
	at(-540)
end
local green = false
for _, d in ws:GetDescendants() do
	if d:IsA("SpotLight") and d.Parent.Name == "SignalLight" then
		green = d.Color.G > d.Color.R
	end
end
check(green, "the road turns green with the light")
me:SetAttribute("Driving", nil)
check(at(-540).sweeps == 0, "no shine on foot")
me:SetAttribute("Driving", true)
night = 0
for _ = 1, 10 do
	at(-540)
end
local s = at(-540)
check(s.sweeps + s.lights + s.pools + s.streaks == 0, "nothing by day")
print(if bad == 0 then "all ok" else bad .. " FAILED")
process.exit(if bad == 0 then 0 else 1)
