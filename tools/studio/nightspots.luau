-- Night light check. Run in the CLIENT context of a Studio Play Solo (after the plot picker is done).
-- For i = 1 .. #_G.NightSpots.list call  _G.NightSpots.go(i)  (it takes about 14 s: it arrives by
-- day so the street lamps load unlit, as they do for a player, then turns to night), screenshot the
-- viewport, then  _G.NightSpots.look(yaw)  turns the camera that many degrees to look round.
-- _G.NightSpots.done() puts everything back. go prints the lamp lights in use and the lights the
-- place has of its own.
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
local TownWeather = req("TownWeather")
local Shared = RS:WaitForChild("Shared")
local clock = require(Shared.Game.clock)
local Places = require(Shared.Places)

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
local NOON, NIGHT = nowFor(0), nowFor(0.5)

-- { place id, studs on past its Warp spot to look from (nil: from behind the spot), degrees the camera looks up (nil: -12) }
local list = {
	{ "stuntpark" }, { "soccer" }, { "arena" }, { "hideout" }, { "seaport" }, { "financial" },
	{ "meridian" }, { "highvale" }, { "hubcircuit" }, { "dragway" }, { "seaportfish" }, { "derby" },
	{ "derby", 150 }, { "derby", 90, 6 }, { "fishing" }, { "camp_lookout" }, { "tunnel" }, { "tunnel", 110 }, { "temple" },
	{ "templevault" }, { "icecave" }, { "icecavein" }, { "roadlamp" },
}
-- Where to stand for each: the Warp menu's spots, and inside the two secret rooms.
local function spotOf(id)
	if id == "templevault" then
		local v = require(Shared.IslandTemple).VAULT
		local dx, dz = math.sin(v.yaw), math.cos(v.yaw)
		return { x = v.x - dx * 10, y = v.y, z = v.z - dz * 10, dx = dx, dz = dz }
	elseif id == "icecavein" then
		local a = require(Shared.IceCave).ARRIVE
		return { x = a.x, y = a.y - 3, z = a.z, dx = 0, dz = -1 }
	end
	if id == "seaportfish" then
		-- (Its Warp spot is the Seaport's.) At the quay's sign, looking at it.
		local g = require(Shared.Fishing).SEAPORT_SIGN
		local dx, dz = math.sin(g.yaw), math.cos(g.yaw)
		return { x = g.x + dx * 12, y = g.y, z = g.z + dz * 12, dx = -dx, dz = -dz }
	end
	if id == "roadlamp" then
		-- On the world road out from the Hub, its lamps on the snowy verges in winter.
		return { x = 680, y = -0.5, z = 0, dx = 1, dz = 0 }
	end
	local s = Places.spot(id) or Places.secretSpot(id)
	return s and { x = s.x, y = s.y, z = s.z, dx = s.dx or s.lx - s.x, dz = s.dz or s.lz - s.z }
end

local held, from, yaw, pitch
local function hold()
	if held then
		held:Disconnect()
	end
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	held = RunService.RenderStepped:Connect(function()
		local cf = CFrame.new(from) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
		cam.CFrame = cf
		cam.Focus = cf * CFrame.new(0, 0, -25)
	end)
end
local function report()
	local lamps, own = {}, {}
	local focus = workspace.CurrentCamera.Focus.Position
	local mine = workspace:FindFirstChild("Reflections")
	for _, d in workspace:GetDescendants() do
		if d:IsA("Light") and d.Enabled and d.Brightness > 0.02 then
			local p = d.Parent
			local at = if p:IsA("Attachment") then p.WorldPosition elseif p:IsA("BasePart") then p.Position else nil
			if at and (at - focus).Magnitude < 120 then
				local line = ("%s %d studs, brightness %.2f, range %d"):format(p.Name, (at - focus).Magnitude, d.Brightness, d.Range)
				table.insert(if mine and d:IsDescendantOf(mine) then lamps else own, line)
			end
		end
	end
	print("  lamp lights:", #lamps, table.concat(lamps, " | "))
	print("  own lights:", #own, table.concat(own, " | ", 1, math.min(#own, 12)))
end
local function go(i)
	local e = list[i]
	local ok, s = pcall(spotOf, e[1])
	if not ok or not s then
		warn("NightSpots: no spot for", e[1], s)
		return
	end
	local dir = Vector3.new(s.dx, 0, s.dz).Unit
	local at = Vector3.new(s.x, s.y, s.z) + dir * (e[2] or 0)
	ClockShift.frozen = NOON
	TownWeather.pin("clear")
	from = at + Vector3.new(0, 10, 0) - dir * 22
	yaw = math.atan2(-dir.X, -dir.Z)
	pitch = math.rad(e[3] or -12)
	-- (In a tunnel or a room: no room behind or above.)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { player.Character }
	params.FilterType = Enum.RaycastFilterType.Exclude
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		root.Anchored = true
		root.CFrame = CFrame.new(at + Vector3.new(0, 3, 0))
	end
	pcall(player.RequestStreamAroundAsync, player, at)
	hold()
	task.wait(4)
	local eye = at + Vector3.new(0, 5, 0)
	local hit = workspace:Raycast(eye, from - eye, params)
	if hit then
		from = hit.Position + (eye - hit.Position).Unit * 1.5
	end
	ClockShift.frozen = NIGHT
	task.wait(10)
	print(("NightSpots %d %s at %s"):format(i, e[1], tostring(at)))
	report()
end
_G.NightSpots = {
	list = list,
	go = go,
	look = function(deg)
		yaw += math.rad(deg)
		task.wait(2)
		report()
	end,
	done = function()
		if held then
			held:Disconnect()
		end
		ClockShift.frozen = nil
		TownWeather.pin(nil)
		workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			root.Anchored = false
		end
	end,
}
print("NightSpots ready:", #list, "spots")
