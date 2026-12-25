-- Sky/lighting check views. Run in the CLIENT context of a Studio Play Solo (after the plot picker
-- is done). Then call  _G.SkyShot.go(i)  for i = 1 .. #_G.SkyShot.list, wait ~4 s, screenshot the
-- viewport, save as <i>-<name>.png. _G.SkyShot.before(true) switches the air + reflections back to
-- the old numbers (for before/after; glass and wet-road reflectance stay new).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local function req(name)
	local m = player.PlayerScripts:FindFirstChild(name, true)
	assert(m, "no module " .. name)
	return require(m)
end
local DayNight = req("DayNight")
local ClockShift = req("ClockShift")
local TownWeather = req("TownWeather")
local Shared = RS:WaitForChild("Shared")
local clock = require(Shared.Game.clock)
local Metro = require(Shared.Metro)
local Desert = require(Shared.Desert)

local newAir = DayNight.air
local old = false
RunService:BindToRenderStep("SkyShotOld", Enum.RenderPriority.Camera.Value + 3, function()
	if old then
		Lighting.EnvironmentSpecularScale = Lighting.EnvironmentDiffuseScale
	end
end)

local function nowFor(phase)
	local base = DateTime.now().UnixTimestampMillis
	local best, bestD = base, math.huge
	for k = 0, 1199 do
		local t = base + k * 1000
		local p = clock.dayPhase(t)
		local d = math.abs(p - phase)
		d = math.min(d, 1 - d)
		if d < bestD then
			best, bestD = t, d
		end
	end
	return best
end
local TIMES = { noon = nowFor(0.0), sunset = nowFor(0.28), night = nowFor(0.5) }

local function ground(x, z)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { player.Character }
	params.FilterType = Enum.RaycastFilterType.Exclude
	local hit = workspace:Raycast(Vector3.new(x, 3000, z), Vector3.new(0, -6000, 0), params)
	return if hit then hit.Position.Y else 20
end
local function at(x, z, up)
	return Vector3.new(x, ground(x, z) + up, z)
end

local mx, mz = Metro.toWorld(380, 10600)
local mx2, mz2 = Metro.toWorld(380, 11400)
local sx, sz = Metro.toWorld(0, 6200)
local cx, cz = Metro.toWorld(0, 11200)
local dx, dz = Desert.toWorld(0, 9300)
local dx2, dz2 = Desert.toWorld(400, 11000)

local shown = {}
local function showCars(on, pos)
	for _, m in shown do
		m:Destroy()
	end
	table.clear(shown)
	if not on then
		return
	end
	local src
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and d:FindFirstChildWhichIsA("BasePart", true) then
			for _, p in d:GetDescendants() do
				if p:IsA("BasePart") and p:GetAttribute("Paint") then
					src = d
					break
				end
			end
		end
		if src then
			break
		end
	end
	if not src then
		warn("SkyShot: no painted car found")
		return
	end
	for i, colour in { Color3.fromHex("#f4f4f2"), Color3.fromHex("#1a1d24"), Color3.fromHex("#c62828") } do
		local m = src:Clone()
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
				if p:GetAttribute("Paint") then
					p.Color = colour
				end
			end
		end
		m:PivotTo(CFrame.new(pos + Vector3.new((i - 2) * 12, 0, 0)) * CFrame.Angles(0, math.rad(35), 0))
		m.Parent = workspace
		table.insert(shown, m)
	end
end

local hub = at(0, 0, 0)
local L = {
	{ "hub-noon", "noon", hub + Vector3.new(70, 22, 70), hub + Vector3.new(0, 8, 0) },
	{ "hub-sunset", "sunset", hub + Vector3.new(70, 22, 70), hub + Vector3.new(0, 8, 0) },
	{ "hub-night", "night", hub + Vector3.new(70, 22, 70), hub + Vector3.new(0, 8, 0) },
	{ "farhills-noon", "noon", at(3900, 1200, 60), at(9000, 2600, 500) },
	{ "farhills-sunset", "sunset", at(3900, 1200, 60), at(9000, 2600, 500) },
	{ "farhills-night", "night", at(3900, 1200, 60), at(9000, 2600, 500) },
	{ "skyline-noon", "noon", at(sx, sz, 40), Vector3.new(cx, 350, cz) },
	{ "skyline-sunset", "sunset", at(sx, sz, 40), Vector3.new(cx, 350, cz) },
	{ "meridian-street-noon", "noon", at(mx, mz, 9), at(mx2, mz2, 25) },
	{ "meridian-street-night", "night", at(mx, mz, 9), at(mx2, mz2, 25) },
	{ "desert-noon", "noon", at(dx, dz, 30), at(dx2, dz2, 60) },
	{ "desert-sunset", "sunset", at(dx, dz, 30), at(dx2, dz2, 60) },
	{ "cars-noon", "noon", hub + Vector3.new(30, 7, 34), hub + Vector3.new(30, 2, 0), cars = true },
	{ "cars-sunset", "sunset", hub + Vector3.new(30, 7, 34), hub + Vector3.new(30, 2, 0), cars = true },
	{ "cars-night", "night", hub + Vector3.new(30, 7, 34), hub + Vector3.new(30, 2, 0), cars = true },
	{ "wetroad-noon", "noon", at(mx, mz, 6), at(mx2, mz2, 2), weather = "clearing" },
	{ "wetroad-sunset", "sunset", at(mx, mz, 6), at(mx2, mz2, 2), weather = "clearing" },
}

local held = nil
local function go(i)
	local v = L[i]
	local name, time, from, to = v[1], v[2], v[3], v[4]
	ClockShift.frozen = TIMES[time]
	TownWeather.pin(v.weather)
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	local cf = CFrame.lookAt(from, to)
	if held then
		held:Disconnect()
	end
	-- Hold the camera and its Focus (lamp light is only drawn near Focus) every frame.
	held = RunService.RenderStepped:Connect(function()
		cam.CFrame = cf
		cam.Focus = CFrame.new(from:Lerp(to, 0.3))
	end)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		root.Anchored = true
		root.CFrame = CFrame.new(from - Vector3.new(0, 4, 0))
	end
	player:RequestStreamAroundAsync(from)
	showCars(v.cars == true, hub + Vector3.new(30, 0, 0) + Vector3.new(0, ground(30, 0) - hub.Y + 2.2, 0))
	return name
end

_G.SkyShot = {
	list = L,
	go = go,
	before = function(on)
		old = on
		DayNight.air = if on
			then function(phase, sky, groundC)
				local dusk = clock.duskAmount(phase)
				return { density = 0.08, offset = 0, color = sky, decay = groundC, glare = dusk * 0.3, haze = 0.5 + dusk * 0.5 }
			end
			else newAir
	end,
	done = function()
		if held then
			held:Disconnect()
		end
		ClockShift.frozen = nil
		TownWeather.pin(nil)
		showCars(false)
	end,
}
return #L
