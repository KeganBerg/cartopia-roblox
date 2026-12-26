-- Clear-coat flake paint check views (Models/Paint.luau, MaterialService CarPaint). Run in the
-- CLIENT context of a Studio Play Solo (after the plot picker is done). It lines up five copies of
-- a car on an open road (white, black, red, silver, yellow, all gloss) beside a matte and a chrome
-- one, then:
--   _G.PaintShot.go(i)        i = 1 .. #_G.PaintShot.list: camera + time of day; wait ~4 s, screenshot
--   _G.PaintShot.coat(false)  the same cars in the old plain gloss (before/after); coat(true) back
--   _G.PaintShot.phone(true)  the phone flakes (client/PaintFlake via workspace DetailTest)
--   _G.PaintShot.use("b", 3)  candidate flake set b at 3 studs per tile (Try_b from lookup.luau)
--   _G.PaintShot.done()
-- (In edit mode first, if the place has no image ids yet: build/paintflake/studio.luau.)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local function req(name)
	local m = player.PlayerScripts:FindFirstChild(name, true)
	assert(m, "no module " .. name)
	return require(m)
end
local ClockShift = req("ClockShift")
local Shared = RS:WaitForChild("Shared")
local clock = require(Shared.Game.clock)
local Metro = require(Shared.Metro)
local Paint = require(Shared.Models.Paint)

local function nowFor(phase)
	local base = DateTime.now().UnixTimestampMillis
	local best, bestD = base, math.huge
	for k = 0, 1199 do
		local t = base + k * 1000
		local d = math.abs(clock.dayPhase(t) - phase)
		d = math.min(d, 1 - d)
		if d < bestD then
			best, bestD = t, d
		end
	end
	return best
end
local TIMES = { noon = nowFor(0.0), sunset = nowFor(0.28), night = nowFor(0.5) }

local rayParams = RaycastParams.new()
rayParams.FilterDescendantsInstances = { player.Character }
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function open(a, b)
	return workspace:Raycast(a, b - a, rayParams) == nil
end

-- An open stretch of world road (sky overhead) for the day views.
local function worldRoad()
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
		local top = d.Position + Vector3.new(0, d.Size.Y / 2, 0)
		local cam = top + sideV * 30 + Vector3.new(0, 6, 0)
		if open(cam, cam + Vector3.new(0, 300, 0)) and open(top + Vector3.new(0, 3, 0), top + Vector3.new(0, 300, 0)) and open(cam, top + Vector3.new(0, 3, 0)) then
			return top, alongV, sideV
		end
	end
	return nil
end

-- A lit Meridian street (lamps) for the night views.
local function cityStreet()
	local x, z = Metro.toWorld(380, 10600)
	local x2, z2 = Metro.toWorld(380, 11400)
	local hit = workspace:Raycast(Vector3.new(x, 3000, z), Vector3.new(0, -6000, 0), rayParams)
	local top = Vector3.new(x, if hit then hit.Position.Y else 20, z)
	local alongV = (Vector3.new(x2, 0, z2) - Vector3.new(x, 0, z)).Unit
	return top, alongV, Vector3.new(-alongV.Z, 0, alongV.X)
end

local dayTop, dayAlong, daySide = worldRoad()
if not dayTop then
	warn("PaintShot: no open world road, using the city street by day too")
	dayTop, dayAlong, daySide = cityStreet()
end
local nightTop, nightAlong, nightSide = cityStreet()

local JOBS = {
	{ color = "#fafafa", finish = "gloss" },
	{ color = "#161616", finish = "gloss" },
	{ color = "#e53935", finish = "gloss" },
	{ color = "#b0bec5", finish = "gloss" },
	{ color = "#ffd54f", finish = "gloss" },
	{ color = "#1e88e5", finish = "matte" },
	{ color = "#cfd8dc", finish = "chrome" },
}

local shown = {}
local coated = true
-- An ordinary car (not a bus or truck): painted, 8-14 studs long, under 7 tall.
local function source(): Model?
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and d:FindFirstChildWhichIsA("BasePart") then
			for _, p in d:GetChildren() do
				if p:IsA("BasePart") and p:GetAttribute("Paint") then
					local _, size = d:GetBoundingBox()
					local long = math.max(size.X, size.Z)
					if long >= 8 and long <= 14 and size.Y < 7 then
						return d
					end
					break
				end
			end
		end
	end
	return nil
end
local function paintAll()
	for i, m in shown do
		Paint.apply(m, JOBS[i])
		if not coated then
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") and p.MaterialVariant == Paint.VARIANT then
					p.MaterialVariant = ""
					p.Reflectance = 0.08
				end
			end
		end
	end
end
local function lineUp(top, alongV)
	for _, m in shown do
		m:Destroy()
	end
	table.clear(shown)
	local src = source()
	if not src then
		warn("PaintShot: no painted car found")
		return
	end
	for i in JOBS do
		local m = src:Clone()
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
				p.CanCollide = false
			end
		end
		local at = top + alongV * ((i - (#JOBS + 1) / 2) * 13)
		m:PivotTo(CFrame.lookAt(at, at + alongV) * CFrame.Angles(0, math.rad(25), 0))
		local box, size = m:GetBoundingBox()
		m:PivotTo(m:GetPivot() + Vector3.new(0, at.Y - (box.Position.Y - size.Y / 2), 0))
		m.Parent = workspace
		table.insert(shown, m)
	end
	paintAll()
end

-- name, time, which road, camera offset (along, side, up), look offset (along, up)
local L = {
	{ "wide-noon", "noon", "day", -10, 34, 7, 0, 2 },
	{ "close-noon", "noon", "day", -6, 9, 3.5, -6, 2 },
	{ "close-sunset", "sunset", "day", -6, 9, 3.5, -6, 2 },
	{ "wide-night-street", "night", "night", -10, 34, 7, 0, 2 },
	{ "close-night-street", "night", "night", -6, 9, 3.5, -6, 2 },
}

local held = nil
local function go(i)
	local v = L[i]
	local top, alongV, sideV = dayTop, dayAlong, daySide
	if v[3] == "night" then
		top, alongV, sideV = nightTop, nightAlong, nightSide
	end
	-- (Modules required from Studio's MCP context are their own copies, so ClockShift.frozen may not
	-- reach the game's clock: for night views, wait for the real night too, up to 12 minutes.)
	ClockShift.frozen = TIMES[v[2]]
	if v[2] == "night" then
		local t0 = os.clock()
		while os.clock() - t0 < 720 do
			local p = clock.dayPhase(DateTime.now().UnixTimestampMillis)
			if p > 0.42 and p < 0.58 then
				break
			end
			task.wait(2)
		end
	end
	lineUp(top, alongV)
	local from = top + alongV * v[4] + sideV * v[5] + Vector3.new(0, v[6], 0)
	local to = top + alongV * v[7] + Vector3.new(0, v[8], 0)
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	local cf = CFrame.lookAt(from, to)
	if held then
		held:Disconnect()
	end
	held = RunService.RenderStepped:Connect(function()
		cam.CFrame = cf
		cam.Focus = CFrame.new(from:Lerp(to, 0.5))
	end)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		root.Anchored = true
		root.CFrame = CFrame.new(from - Vector3.new(0, 30, 0))
	end
	pcall(player.RequestStreamAroundAsync, player, from)
	print(("PaintShot %d %s coat=%s"):format(i, v[1], tostring(Paint.coated())))
	return v[1]
end

-- Puts a candidate set (a MaterialVariant "Try_<set>" from build/paintflake/lookup.luau) under the
-- name "CarPaint" for every coated car, at `studs` per tile; use(nil) puts the real one back.
local function use(set, studs)
	local MaterialService = game:GetService("MaterialService")
	for _, mv in MaterialService:GetChildren() do
		if mv:IsA("MaterialVariant") and mv.Name == "CarPaint" and mv:GetAttribute("Set") then
			mv.Name = if mv:GetAttribute("Role") then "CarPaintReal" else "Try_" .. mv:GetAttribute("Set")
		end
	end
	local pick = if set then MaterialService:FindFirstChild("Try_" .. set) else MaterialService:FindFirstChild("CarPaintReal")
	if pick then
		pick.Name = "CarPaint"
		if studs then
			pick.StudsPerTile = studs
		end
	else
		warn("PaintShot: no variant for set " .. tostring(set))
	end
	print("PaintShot using set", set, "studs", studs)
end

_G.PaintShot = {
	list = L,
	go = go,
	use = use,
	coat = function(on)
		coated = on
		paintAll()
	end,
	phone = function(on)
		-- What client/PaintFlake does on a phone, done here directly (this script's PaintFlake may
		-- be its own copy): the two variants swap names on this client.
		local MaterialService = game:GetService("MaterialService")
		local full, lite
		for _, mv in MaterialService:GetChildren() do
			if mv:GetAttribute("Role") == "full" then
				full = mv
			elseif mv:GetAttribute("Role") == "lite" then
				lite = mv
			end
		end
		if full and lite then
			full.Name = if on then "CarPaintLite" else "CarPaint"
			lite.Name = if on then "CarPaint" else "CarPaintLite"
		end
		workspace:SetAttribute("DetailTest", if on then "phone" else nil)
	end,
	done = function()
		if held then
			held:Disconnect()
		end
		ClockShift.frozen = nil
		_G.PaintShot.phone(false)
		for _, m in shown do
			m:Destroy()
		end
		table.clear(shown)
	end,
}
return #L
