--!nocheck
-- A car driving through the ground fog (client/FogWake): it stirs it only where fog lies and only on the
-- move, faintly, out to the sides, easing in and out, and leaves nothing behind.
--
--   lune run tools/emulate/fogwake.luau build/place.rbxl      LOW=1: a phone
local process = require("@lune/process")
local R = require("@lune/roblox")
local Emu = require("./roblox")
local Instance, CF, V = R.Instance, R.CFrame, R.Vector3.new
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local ws = game:GetService("Workspace")
local low = process.env.LOW == "1"
local cam = Instance.new("Camera")
cam.ViewportSize = if low then R.Vector2.new(844, 390) else R.Vector2.new(1366, 768)
ws.CurrentCamera = cam
local me = Instance.new("Player")
me.Parent = game:GetService("Players")
game:GetService("Players").LocalPlayer = me
local char, root = Instance.new("Model"), Instance.new("Part")
root.Name, root.Size, root.Parent = "HumanoidRootPart", V(2, 2, 1), char
char.Parent = ws
me.Character = char
pcall(R.implementMethod, "ParticleEmitter", "Emit", function() end)

local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local SH = game:GetService("ReplicatedStorage").Shared
local DayNight, Drive, Weather = emu.require(client.DayNight), emu.require(client.CarDrive), emu.require(client.TownWeather)
local Detail = emu.require(client.Detail)
Detail.low = function() return low end
local Fog, FogLook, Wake = emu.require(client.GroundFog), emu.require(SH.FogLook), emu.require(client.FogWake)
local speed, driving, wet, thick = 0, true, 0, 1
Drive.isActive = function() return driving end
Drive.speed = function() return speed end
Drive.wheels = function() return nil end
Weather.road = function() return { wet = wet, slush = 0 } end
FogLook.thickness = function() return thick end

local bad = 0
local function check(ok, msg)
	print((if ok then "  ok   " else "  FAIL ") .. msg)
	if not ok then bad += 1 end
end
local z, jump = 0, 0
local function level()
	local w = Wake.state().me
	return if w then w.level else 0
end
local function run(secs)
	jump = 0
	for _ = 1, secs * 30 do
		z -= speed / 30
		root.CFrame = CF.new(0, 3, z)
		local was = level()
		Wake.step(1 / 30)
		jump = math.max(jump, math.abs(level() - was))
	end
	return level()
end

DayNight.mist = 0.8
check(run(3) == 0, "nothing standing still")
speed = 12
check(run(3) == 0, "nothing at a crawl")
speed = 110
local full = run(4)
check(full > 0.6 and full <= 0.81, `it stirs at speed ({full})`)
check(jump < 0.08, `and eases in ({jump})`)
local w = Wake.state().me
local peak = 1
for _, k in w.sides[1].air.Transparency.Keypoints do peak = math.min(peak, k.Value) end
check((1 - peak) * full < 0.3, `each curl stays faint ({(1 - peak) * full})`)
check(w.sides[1].air.Rate * 1.6 * 2 <= (if low then 34 else 75), "few of them")
for i, sign in { -1, 1 } do
	local s = w.sides[i]
	check(math.sign(s.x) == sign and math.abs(s.x) > 3 and math.sign(s.part.CFrame.Position.X) == sign, `off its own side ({s.x})`)
	check(s.air.RotSpeed.Min * sign < 0, "and rolling outwards")
end
check(Fog.opening > 0.5 and (Fog.opened - root.CFrame.Position).Magnitude < 1, "the bank parts at the car")
thick = 0
check(run(6) == 0 and next(Wake.state()) == nil, "none on clear road between the banks")
check(jump < 0.08, `and eases out ({jump})`)
check(Fog.opening == 0, "the bank closes")
thick, wet = 1, 0.8
check(run(3) == 0, "none in the spray of a wet road")
wet, DayNight.mist = 0, 0
check(run(3) == 0, "none without fog (races, indoors, from above)")
DayNight.mist = 0.8
run(3)
driving = false
check(run(1) == 0 and Fog.opening == 0, "gone once you're out")
Wake.car("1", nil, root.CFrame, 110, 60, 1 / 30)
check((Wake.state()["1"] == nil) == low, if low then "no other players' on a phone" else "another player's shows too")
for i = 2, 9 do Wake.car(tostring(i), nil, root.CFrame, 110, 60, 1 / 30) end
local n = 0
for _ in Wake.state() do n += 1 end
check(n <= Wake.MOST, `never many at once ({n})`)
if bad > 0 then error(bad .. " failed") end
