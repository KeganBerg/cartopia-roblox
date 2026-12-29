--!nocheck
-- The sense of speed's Studio check, on the player's screen (see speedbuild.py). By itself, a moment
-- after joining, it drives Velora's highway with the game's own camera: away, flat out, a drift each
-- way, on boost, hard on the brakes. Once each with a PC's detail, a phone's, and Reduce motion on (the
-- camera must stay still), then, 7 minutes in, when Studio has settled, back and forth for the frame rate
-- with it all on and off. SpAt says what's on screen. Everything it prints starts with SP; SPEND at the end.
if not game:GetService("RunService"):IsStudio() then
	return
end
local joined = os.clock()
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local Shared = RS:WaitForChild("Shared")
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local TownCamera = require(Client:WaitForChild("TownCamera"))
local TownWeather = require(Client:WaitForChild("TownWeather"))
local CarDrive = require(Client:WaitForChild("CarDrive"))
local Drift = require(Shared:WaitForChild("Drift"))
local CityStreets = require(Shared:WaitForChild("CityStreets"))
local d = CityStreets.MERIDIAN
local put = RS:WaitForChild("SpPut")

local held = false
local step = Drift.step
Drift.step = function(s, dt, before, yaw, speed, steer, _, grip)
	return step(s, dt, before, yaw, speed, steer, held, grip)
end

local LEGS = {
	{ "stands", 0, 0, 1.5 }, { "pulls away", 0, 1, 2 }, { "flat out", 0, 1, 3 },
	{ "drifts right", 0.55, 1, 1.5, true }, { "straightens", -0.35, 1, 1 }, { "drifts left", -0.55, 1, 1.5, true },
	{ "straight", 0.3, 1, 1.5 }, { "brakes", 0, -1, 1.6 }, { "stopped", 0, 0, 2 },
}
local function drive(name)
	local near = if math.abs(d.zs[1] - d.highway) < math.abs(d.zs[#d.zs] - d.highway) then d.zs[1] else d.zs[#d.zs]
	local ax, az = CityStreets.toWorld(d, 0, d.highway + (near - d.highway) * 0.1)
	local bx, bz = CityStreets.toWorld(d, 0, near)
	local cf = CFrame.lookAt(Vector3.new(ax, d.y + 4, az), Vector3.new(bx, d.y + 4, bz))
	put:InvokeServer(cf)
	task.wait(3)
	CarDrive.place(cf)
	task.wait(3)
	local controls = TownCamera.controls()
	local usual = controls.GetMoveVector
	local want = Vector3.zero
	controls.GetMoveVector = function()
		return want
	end
	local cam = workspace.CurrentCamera
	local all, n, worst = 0, 0, 0
	for _, s in LEGS do
		player:SetAttribute("SpAt", `{name}: {s[1]}`)
		want, held = Vector3.new(s[2], 0, -s[3]), s[5] == true
		local t0, roll, near2, far, specks, jerk, was = os.clock(), 0, math.huge, 0, 0, 0, nil
		while os.clock() - t0 < s[4] do
			local dt = RunService.RenderStepped:Wait()
			RunService.Heartbeat:Wait()
			all += dt
			n += 1
			worst = math.max(worst, dt)
			local root = player.Character.HumanoidRootPart
			local _, _, z = cam.CFrame:ToOrientation()
			if math.abs(z) > math.abs(roll) then roll = z end
			local dist = (cam.CFrame.Position - root.Position).Magnitude
			near2, far = math.min(near2, dist), math.max(far, dist)
			if was then jerk = math.max(jerk, math.abs(dist - was)) end
			was = dist
			for _, p in workspace:GetChildren() do
				if p.Name == "SpeedWake" then
					for _, e in p:GetChildren() do specks = math.max(specks, e.Rate) end
				end
			end
		end
		print(string.format("SP %s, %s: %.0f studs a second, camera %.1f to %.1f away (most in a frame %.2f), tilt %.1f deg, view %.0f, wake %.0f", name, s[1], CarDrive.speed(), near2, far, jerk, math.deg(roll), cam.FieldOfView, specks))
	end
	controls.GetMoveVector = usual
	held = false
	print(string.format("SP %s: %.2f ms a frame, worst %.1f", name, all / n * 1000, worst * 1000))
end

task.spawn(function()
	repeat task.wait(1) until player.Character and player.Character.PrimaryPart and TownCamera.controls()
	task.wait(40)
	TownWeather.pin("clear")
	print("SP put", put:InvokeServer(player.Character:GetPivot()))
	task.wait(3)
	local function run(name, detail, calm)
		workspace:SetAttribute("DetailTest", detail)
		player:SetAttribute("ReduceMotion", calm)
		local ok, why = pcall(drive, name)
		if not ok then print("SP FAILED", name, why) end
	end
	drive("getting there")
	run("PC", "high", false)
	run("phone", "phone", false)
	run("reduce motion", "high", true)
	player:SetAttribute("SpAt", "waiting to settle")
	task.wait(math.max(0, 420 - (os.clock() - joined)))
	for i = 1, 3 do
		run(`settled, on {i}`, "high", false)
		run(`settled, off {i}`, "high", true)
	end
	print("SPEND")
end)
print("SP client ready")
