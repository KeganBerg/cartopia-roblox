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

local roadTop, along, side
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
		local p = pos + along * ((i - 2) * 14)
		local _, size = m:GetBoundingBox()
		m:PivotTo(CFrame.lookAt(p, p + along) * CFrame.new(0, size.Y / 2, 0))
		m.Parent = workspace
		table.insert(shown, m)
	end
end

-- A long straight Meridian street (a Road part under workspace.Metro), for the cars and the wet road.
local function street()
	local best, bestLen = nil, 0
	local metro = workspace:FindFirstChild("Metro")
	for _, d in (if metro then metro:GetChildren() else {}) do
		if d:IsA("BasePart") and d:GetAttribute("Road") == true then
			local len = math.max(d.Size.X, d.Size.Z)
			if len > bestLen and math.min(d.Size.X, d.Size.Z) > 20 then
				best, bestLen = d, len
			end
		end
	end
	return best
end
-- Meridian's streets are built near the camera only: go there first and let them build.
do
	local spot = at(mx, mz, 30)
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = CFrame.lookAt(spot, at(mx2, mz2, 10))
	cam.Focus = CFrame.new(spot)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		root.Anchored = true
		root.CFrame = CFrame.new(spot)
	end
	pcall(player.RequestStreamAroundAsync, player, spot)
	task.wait(10)
end
local road = street()
print("SkyShot street:", road and road:GetFullName(), road and tostring(road.Size))
if road then
	local cf = road.CFrame
	along = if road.Size.X > road.Size.Z then cf.RightVector else cf.LookVector
	side = if road.Size.X > road.Size.Z then cf.LookVector else cf.RightVector
	roadTop = road.Position + Vector3.new(0, road.Size.Y / 2, 0)
else
	warn("SkyShot: no Meridian street found; using the street spot")
	along = (Vector3.new(mx2, 0, mz2) - Vector3.new(mx, 0, mz)).Unit
	side = Vector3.new(-along.Z, 0, along.X)
	roadTop = at(mx, mz, 0)
end
local carsAt = roadTop
local hub = at(0, 0, 0)
-- Lifts a far view's camera until nothing stands within 900 studs in front of it (hills, rim
-- cliffs, gully walls), so the far land is really in frame.
local function clear(from, to)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { player.Character }
	params.FilterType = Enum.RaycastFilterType.Exclude
	for _ = 1, 12 do
		local dir = (to - from).Unit * 900
		if not workspace:Raycast(from, dir, params) then
			break
		end
		from += Vector3.new(0, 80, 0)
	end
	return from
end
local function high(x, z, up)
	return Vector3.new(x, math.max(ground(x, z), 20) + up, z)
end
local L = {
	{ "hub-noon", "noon", hub + Vector3.new(70, 22, 70), hub + Vector3.new(0, 8, 0) },
	{ "hub-sunset", "sunset", hub + Vector3.new(70, 22, 70), hub + Vector3.new(0, 8, 0) },
	{ "hub-night", "night", hub + Vector3.new(70, 22, 70), hub + Vector3.new(0, 8, 0) },
	-- Up high, so the view clears the near hills and looks out over the far land.
	{ "farhills-noon", "noon", clear(high(3600, 1100, 120), Vector3.new(9500, 450, 2900)), Vector3.new(9500, 450, 2900) },
	{ "farhills-sunset", "sunset", clear(high(3600, 1100, 120), Vector3.new(9500, 450, 2900)), Vector3.new(9500, 450, 2900) },
	{ "farhills-night", "night", clear(high(3600, 1100, 120), Vector3.new(9500, 450, 2900)), Vector3.new(9500, 450, 2900) },
	{ "skyline-noon", "noon", clear(high(sx, sz, 40), Vector3.new(cx, 300, cz)), Vector3.new(cx, 300, cz) },
	{ "skyline-sunset", "sunset", clear(high(sx, sz, 40), Vector3.new(cx, 300, cz)), Vector3.new(cx, 300, cz) },
	{ "meridian-street-noon", "noon", roadTop + Vector3.new(0, 9, 0) - along * 120, roadTop + Vector3.new(0, 30, 0) + along * 400 },
	{ "meridian-street-night", "night", roadTop + Vector3.new(0, 9, 0) - along * 120, roadTop + Vector3.new(0, 30, 0) + along * 400 },
	{ "desert-noon", "noon", clear(high(dx, dz, 40), high(dx2, dz2, 120)), high(dx2, dz2, 120) },
	{ "desert-sunset", "sunset", clear(high(dx, dz, 40), high(dx2, dz2, 120)), high(dx2, dz2, 120) },
	{ "cars-noon", "noon", carsAt + side * 26 + Vector3.new(0, 6, 0), carsAt + Vector3.new(0, 2, 0), cars = true },
	{ "cars-sunset", "sunset", carsAt + side * 26 + Vector3.new(0, 6, 0), carsAt + Vector3.new(0, 2, 0), cars = true },
	{ "cars-night", "night", carsAt + side * 26 + Vector3.new(0, 6, 0), carsAt + Vector3.new(0, 2, 0), cars = true },
	{ "wetroad-noon", "noon", roadTop + Vector3.new(0, 5, 0) - along * 40, roadTop + along * 160, weather = "clearing" },
	{ "wetroad-sunset", "sunset", roadTop + Vector3.new(0, 5, 0) - along * 40, roadTop + along * 160, weather = "clearing" },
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
	pcall(player.RequestStreamAroundAsync, player, from)
	showCars(v.cars == true, carsAt)
	print(("SkyShot %d %s camera %s -> %s"):format(i, name, tostring(from), tostring(to)))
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
