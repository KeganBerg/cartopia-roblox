--!nocheck
-- Coast to Coast's rain and snow (client/CoastFall): no drop comes within NEAR studs of the lens however
-- fast the car goes, it all lies ahead of the camera, and stopping puts everything back. Prints the
-- numbers of each fall (kind, speed, plate, how long it lives, how many are in the air).
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/coastfall.luau build/place.rbxl

local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local RS = game:GetService("ReplicatedStorage")
local me = roblox.Instance.new("Player")
me.Name = "Player1"
game:GetService("Players").LocalPlayer = me
me.Parent = game:GetService("Players")
local cam = game.Workspace.CurrentCamera or roblox.Instance.new("Camera")
cam.Parent = game.Workspace
game.Workspace.CurrentCamera = cam
cam.ViewportSize = roblox.Vector2.new(1366, 768)

local Fall = emu.require(client.CoastFall)
local TownWeather = emu.require(client.TownWeather)
local C = emu.require(RS.Shared.CoastRace)

local bad = 0
local function check(ok, msg)
	if not ok then
		bad += 1
		print("FAIL " .. msg)
	end
end

local eye = Vector3.new(100, 40, -300)
for _, yaw in { 0, 1.1, 2.6, 4 } do
	local ahead = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
	for _, k in { { 160, 0 }, { 160, 45 }, { 24, 0 }, { 24, 26 } } do
		for _, rush in { 0, 40, 90, 140 } do
			local f = Fall.plate(eye, ahead, k[1], k[2], rush)
			local near, far = math.huge, -math.huge
			for _, u in { -0.5, 0, 0.5 } do
				for t = 0, 10 do
					local p = f.cframe:PointToWorldSpace(Vector3.new(0, 0, f.size.Z * u) + Vector3.new(0, -1, 0) * (f.speed * f.life * t / 10))
					local d = (p - eye):Dot(ahead)
					near, far = math.min(near, d), math.max(far, d)
				end
			end
			check(near > Fall.NEAR - 1, `{near} studs off the lens (fall {k[1]}, rush {rush})`)
			check(far > 120 and far < 420, `reaches {far} (fall {k[1]}, rush {rush})`)
			local down = -f.cframe.UpVector
			check(down.Y < 0 and down:Dot(ahead) <= 1e-3, `falls the wrong way (fall {k[1]}, rush {rush})`)
		end
	end
end

local terrain = game.Workspace.Terrain
Fall.start()
local kit = Fall.kit()
cam.CFrame = CFrame.lookAt(eye, eye + Vector3.new(0, -0.2, -1))
for _, kind in { "rain", "storm", "drizzle", "snow", "blizzard", "fog", "clear" } do
	local w = TownWeather.of(kind)
	Fall.step(w, 1, C.START + 500, 1 / 60)
	local n = 0
	for _, e in kit.rain do
		n += if e.Enabled then e.Rate * e.Lifetime.Max else 0
	end
	for _, e in kit.snow do
		n += if e.Enabled then e.Rate * e.Lifetime.Max else 0
	end
	print(kind, `in the air {math.floor(n)}`, `splashes {kit.splash.Enabled and kit.splash.Rate or 0}`, `clouds {kit.clouds.Enabled} {kit.clouds.Cover} {kit.clouds.Density}`)
	check((n > 60) == (w.rain > 0 or w.snow > 0), `{kind}: {n} in the air`)
	check(kit.clouds.Enabled == (w.cloud > 0 or kind == "fog"), `{kind}: its cloud`)
	check(n < 400, `{kind}: too many`)
end
Fall.stop()
check(Fall.kit() == nil and terrain:FindFirstChildOfClass("Clouds") == nil and game.Workspace:FindFirstChild("CoastFall") == nil, "something left behind")
print(if bad == 0 then "ok" else `{bad} wrong`)
if bad > 0 then
	process.exit(1)
end
