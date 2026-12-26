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
-- Wet streaks ship switched off until they pass this check: switch them on here.
local Reflections = req("Reflections")
Reflections.ON.heads = true
Reflections.ON.streaks = true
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
		-- Side by side across the road, noses along it, so the camera sees all three.
		local p = pos + side * ((i - 2) * 11)
		m:PivotTo(CFrame.lookAt(p, p + along))
		-- Sit the wheels on the road: lift or drop by where the bounding box's bottom lands.
		local box, size = m:GetBoundingBox()
		local bottom = box.Position.Y - size.Y / 2
		m:PivotTo(m:GetPivot() + Vector3.new(0, p.Y - bottom, 0))
		m.Parent = workspace
		table.insert(shown, m)
	end
end

-- An open stretch of world road near the Hub (server/World's Roads: asphalt under open sky), for
-- the cars and the wet road. Every spot is raycast: nothing overhead of the camera or the cars, and
-- nothing between them, or the next spot is tried.
local rayParams = RaycastParams.new()
rayParams.FilterDescendantsInstances = { player.Character }
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function open(a, b)
	return workspace:Raycast(a, b - a, rayParams) == nil
end
local function spotClear(top, alongV, sideV)
	local cam = top + sideV * 26 + Vector3.new(0, 6, 0)
	local car = top + Vector3.new(0, 3, 0)
	local wetCam = top + Vector3.new(0, 5, 0) - alongV * 40
	return open(cam, cam + Vector3.new(0, 300, 0))
		and open(car, car + Vector3.new(0, 300, 0))
		and open(cam, car)
		and open(wetCam, top + alongV * 160 + Vector3.new(0, 1, 0))
end
local function street()
	local world = workspace:FindFirstChild("World")
	local roads = world and world:FindFirstChild("Roads")
	local list = {}
	for _, d in (if roads then roads:GetChildren() else {}) do
		if d:IsA("BasePart") and (d.Name == "Road" or d:GetAttribute("Road") == true) then
			local len, wide = math.max(d.Size.X, d.Size.Z), math.min(d.Size.X, d.Size.Z)
			local dist = Vector3.new(d.Position.X, 0, d.Position.Z).Magnitude
			if len > 300 and wide > 8 and dist > 400 then
				table.insert(list, { d, dist })
			end
		end
	end
	table.sort(list, function(x, y)
		return x[2] < y[2]
	end)
	for _, e in list do
		local d = e[1]
		local cf = d.CFrame
		local alongV = if d.Size.X > d.Size.Z then cf.RightVector else cf.LookVector
		local sideV = if d.Size.X > d.Size.Z then cf.LookVector else cf.RightVector
		local half = math.max(d.Size.X, d.Size.Z) / 2 - 180
		for _, off in { 0, -half, half } do
			for _, sgn in { 1, -1 } do
				local top = d.Position + alongV * off + Vector3.new(0, d.Size.Y / 2, 0)
				if spotClear(top, alongV, sideV * sgn) then
					return d, top, alongV, sideV * sgn
				end
			end
		end
	end
	return nil
end
local road, top0, along0, side0 = street()
print("SkyShot street:", road and road:GetFullName(), road and tostring(road.Size), top0 and tostring(top0))
if road then
	roadTop, along, side = top0, along0, side0
else
	warn("SkyShot: no open world road found; using the street spot")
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
-- Roadside lamps only build once the tree meshes are ready, which a local test build never is:
-- let preview stand-ins count, and look down the lamp road for a moment so they build.
do
	local okB, Builder = pcall(require, Shared.Models.Builder)
	if okB then
		Builder.previewMeshes = true
	end
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	local spot = at(680, 0, 40)
	cam.CFrame = CFrame.lookAt(spot, spot + Vector3.new(0, -10, 60))
	cam.Focus = CFrame.new(spot)
	task.wait(3)
end
-- A street lamp by a world road near the Hub (client/WorldLife's Lamp models), for the night
-- reflection views: the camera stands down the road from it, the cars under it.
local lampAt, lampRoad, lampLane, laneAlong
do
	local best, bestD = nil, math.huge
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and d.Name == "Lamp" then
			local g = d:FindFirstChild("Glow")
			if g and g:IsA("BasePart") then
				local dist = Vector3.new(g.Position.X, 0, g.Position.Z).Magnitude
				if dist > 300 and dist < bestD then
					best, bestD = g, dist
				end
			end
		end
	end
	if best then
		lampAt = best.Position
		local gY = ground(lampAt.X, lampAt.Z)
		lampRoad = Vector3.new(lampAt.X, gY, lampAt.Z)
		-- The lamp stands on the verge: the near lane of the road beside it is where a car drives
		-- (the headlight view sat the car on the snow before).
		local world = workspace:FindFirstChild("World")
		local roads = world and world:FindFirstChild("Roads")
		local bestR, bestRD = nil, math.huge
		for _, d in (if roads then roads:GetChildren() else {}) do
			if d:IsA("BasePart") and (d.Name == "Road" or d:GetAttribute("Road") == true) then
				local rel = d.CFrame:PointToObjectSpace(lampRoad)
				local ox = math.max(math.abs(rel.X) - d.Size.X / 2, 0)
				local oz = math.max(math.abs(rel.Z) - d.Size.Z / 2, 0)
				local dd = math.sqrt(ox * ox + oz * oz)
				if dd < bestRD and math.max(d.Size.X, d.Size.Z) > 60 then
					bestR, bestRD = d, dd
				end
			end
		end
		if bestR and bestRD < 40 then
			local cf, sz = bestR.CFrame, bestR.Size
			local rel = cf:PointToObjectSpace(lampRoad)
			local wideX = sz.X < sz.Z
			local half = (if wideX then sz.X else sz.Z) / 2
			local acrossOff = (if wideX then rel.X else rel.Z)
			-- A quarter of the way in from the lamp's edge: the middle of the near lane.
			local lane = math.sign(acrossOff) * half * 0.5
			local local3 = if wideX then Vector3.new(lane, sz.Y / 2, rel.Z) else Vector3.new(rel.X, sz.Y / 2, lane)
			lampLane = cf:PointToWorldSpace(local3)
			laneAlong = if wideX then cf.LookVector else cf.RightVector
			laneAlong = Vector3.new(laneAlong.X, 0, laneAlong.Z).Unit
		end
		print("SkyShot lamp lane:", lampLane, bestR and bestR:GetFullName())
	end
	print("SkyShot lamp:", lampAt)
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
if lampRoad then
	local away = (Vector3.new(lampRoad.X, 0, lampRoad.Z)).Unit -- out from the Hub
	local alongR = Vector3.new(-away.Z, 0, away.X)
	local eyeL = lampRoad + alongR * 45 + Vector3.new(0, 6, 0)
	table.insert(L, { "lamp-wet-night", "night", eyeL, lampRoad + Vector3.new(0, 4, 0) - alongR * 10, weather = "clearing" })
	table.insert(L, { "lamp-dry-night", "night", eyeL, lampRoad + Vector3.new(0, 4, 0) - alongR * 10, weather = "clear" })
	table.insert(L, { "lamp-cars-night", "night", lampRoad + along * 32 + side * 6 + Vector3.new(0, 8, 0), lampRoad + Vector3.new(0, 2, 0), cars = true, carsHere = lampRoad, weather = "clear" })
end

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
	showCars(v.cars == true, v.carsHere or carsAt)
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
	-- Headlights without the server's car (the test place can't hand one out): a plain body in
	-- the avatar named Car and the Driving flag set on this client, which is all client/Reflections
	-- looks for. Stand the avatar on the lamp road facing along it first.
	fakeDrive = function(on, sideSign)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root then
			return "no avatar"
		end
		local old = char:FindFirstChild("Car")
		if old then
			old:Destroy()
		end
		if not on then
			player:SetAttribute("Driving", nil)
			return "off"
		end
		local dirA = laneAlong or along
		local spot = (lampLane or lampRoad or roadTop) + Vector3.new(0, 3, 0) - dirA * 80 -- (ahead of the lamp: behind it is paving past the road's end)
		root.Anchored = true
		root.CFrame = CFrame.lookAt(spot, spot - dirA)
		local m = Instance.new("Model")
		m.Name = "Car"
		local body = Instance.new("Part")
		body.Size = Vector3.new(16, 6, 34)
		body.Transparency = 1
		body.CanCollide = false
		body.Anchored = true
		body.CFrame = root.CFrame
		body.Parent = m
		m.PrimaryPart = body
		m.Parent = char
		player:SetAttribute("Driving", true)
		local cam = workspace.CurrentCamera
		cam.CameraType = Enum.CameraType.Scriptable
		if held then
			held:Disconnect()
		end
		-- Behind and off to one side (sideSign 1 or -1), high enough to see over the car, so no lamp
		-- post stands between the camera and the lit road ahead.
		local sideA = Vector3.new(-dirA.Z, 0, dirA.X)
		local eye = spot + dirA * 26 + sideA * 10 * (sideSign or 1) + Vector3.new(0, 12, 0)
		held = RunService.RenderStepped:Connect(function()
			cam.CFrame = CFrame.lookAt(eye, spot - dirA * 45)
			cam.Focus = CFrame.new(spot)
		end)
		return "on"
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
