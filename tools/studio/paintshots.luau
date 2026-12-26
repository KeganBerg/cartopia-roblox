-- Clear-coat flake paint check views (Models/Paint.luau, MaterialService CarPaint). Run in the
-- CLIENT context of a Studio Play Solo (after the plot picker is done). It lines up copies of
-- a car on an open road (white, black, red, silver, yellow, burgundy, all gloss) beside a matte and a chrome
-- one, then:
--   _G.PaintShot.go(i)        i = 1 .. #_G.PaintShot.list: camera + time of day; wait ~4 s, screenshot
--   _G.PaintShot.coat(false)  the same cars in the old plain gloss (before/after); coat(true) back
--   _G.PaintShot.use("e", 6, "k", 0.08)  candidate set e at 6 studs per tile, set k on the black car,
--                             Reflectance 0.08 (the Try_<set> variants from lookup.luau)
--   _G.PaintShot.lamps(true)  two warm lamps beside the cars, for the night views
--   _G.PaintShot.done()
-- (In edit mode first, if the place has no image ids yet: build/paintflake/lookup.luau.)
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
	{ color = "#8c1d40", finish = "gloss" },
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
local trying: { set: string, dark: string?, reflect: number }? = nil
-- Every flat colour lifted by the set's gain, as Models/Paint will do once a set is chosen.
local function paintAll()
	for i, m in shown do
		Paint.apply(m, JOBS[i])
		if JOBS[i].finish ~= "gloss" then
			continue
		end
		local set = trying and (if JOBS[i].color == "#161616" and trying.dark then trying.dark else trying.set)
		local v = set and game:GetService("MaterialService"):FindFirstChild("Try_" .. set)
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p:GetAttribute("Paint") then
				if coated and trying and v then
					local g = v:GetAttribute("Gain") or 1
					p.Color = Color3.new(math.min(p.Color.R * g, 1), math.min(p.Color.G * g, 1), math.min(p.Color.B * g, 1))
					p.MaterialVariant = v.Name
					p.Reflectance = trying.reflect
				elseif trying or not coated then
					p.Color = Color3.fromHex(JOBS[i].color)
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
		local at = top + alongV * ((i - (#JOBS + 1) / 2) * 7.5)
		m:PivotTo(CFrame.lookAt(at, at + alongV) * CFrame.Angles(0, math.rad(70), 0))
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
	{ "close-noon", "noon", "day", -15, 10, 4.5, -15, 1.5 },
	{ "close-sunset", "sunset", "day", -15, 10, 4.5, -15, 1.5 },
	{ "wide-night-street", "night", "night", -10, 34, 7, 0, 2 },
	{ "close-night-street", "night", "night", -15, 10, 4.5, -15, 1.5 },
}

local held = nil
local function go(i)
	local v = L[i]
	local top, alongV, sideV = dayTop, dayAlong, daySide
	if v[3] == "night" then
		top, alongV, sideV = nightTop, nightAlong, nightSide
	end
	-- (Modules required from Studio's MCP context are their own copies, so ClockShift.frozen doesn't
	-- reach the game. In the local copy of the place, first make ClockShift.now() return
	-- workspace:GetAttribute("PaintClock") when it's set.)
	ClockShift.frozen = TIMES[v[2]]
	workspace:SetAttribute("PaintClock", TIMES[v[2]])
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

-- Wears a candidate set (nil: the game's own coat; coat(false) for plain gloss) on every gloss car, `dark` on the black one.
local function use(set, studs, dark, reflect)
	trying = if set then { set = set, dark = dark, reflect = reflect or 0.08 } else nil
	for _, name in { set or false, dark or false } do
		local v = name and game:GetService("MaterialService"):FindFirstChild("Try_" .. name)
		if v then
			v.StudsPerTile = studs or v.StudsPerTile
		elseif name then
			warn("PaintShot: no variant for set " .. tostring(name))
		end
	end
	paintAll()
	print("PaintShot using", set, studs, dark, reflect)
end

local lampParts = {}
local function lamps(on)
	for _, l in lampParts do
		l:Destroy()
	end
	table.clear(lampParts)
	local car = shown[1]
	if not on or not car then
		return
	end
	for _, i in { 1, 3 } do
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.Transparency, p.Size = true, false, 1, Vector3.one
		p.Position = shown[i]:GetPivot().Position + Vector3.new(0, 14, 0)
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = Color3.fromRGB(255, 214, 160), 32, 0.45
		light.Parent = p
		p.Parent = workspace
		table.insert(lampParts, p)
	end
end

_G.PaintShot = {
	list = L,
	go = go,
	use = use,
	coat = function(on)
		coated = on
		paintAll()
	end,
	lamps = lamps,
	done = function()
		if held then
			held:Disconnect()
		end
		ClockShift.frozen = nil
		workspace:SetAttribute("PaintClock", nil)
		lamps(false)
		for _, m in shown do
			m:Destroy()
		end
		table.clear(shown)
	end,
}
return #L
