--!nocheck
-- TEST BUILD ONLY: the resort's tour. Starts when LocalPlayer's "AuditGo" attribute is set ("all",
-- or a comma list of name beginnings), prints "TOUR <name>" when a view is ready and holds it 3 s.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Stats = game:GetService("Stats")
local player = Players.LocalPlayer
local Shared = RS:WaitForChild("Shared")
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local ev = RS:WaitForChild("AuditTour")
while not player:GetAttribute("AuditGo") do
	task.wait(0.5)
end
local ClockShift = require(Client:WaitForChild("ClockShift"))
local clock = require(Shared.Game.clock)
local Snow = require(Shared.Snowcrest)
local SP = require(Shared.SnowPlaces)
local ST = require(Shared.SnowTown)
local SS = require(Shared.SnowSlopes)
local Runs = require(Shared.SnowRuns)
local PlacesList = require(Shared.Places)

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
local TIMES = { day = nowFor(0), night = nowFor(0.5) }

local stops = {}
local function add(name, eye, look, fov, night)
	table.insert(stops, { name = name .. "-day", eye = eye, look = look, fov = fov, t = "day" })
	if night then
		table.insert(stops, { name = name .. "-night", eye = eye, look = look, fov = fov, t = "night" })
	end
end
-- Wide views where a player arrives.
for _, id in { "whitepine", "alpenglow", "hollowmere", "steamvale", "eagleleap", "oldline", "rescuehut", "snowcatdepot", "halfway", "mounthalvard" } do
	local ok, s = pcall(PlacesList.spot, id)
	if ok and s then
		local f = Vector3.new(s.dx, 0, s.dz)
		local at = Vector3.new(s.x, s.y, s.z)
		add("wide-" .. id, at - f * 24 + Vector3.new(0, 16, 0), at + f * 40 + Vector3.new(0, 6, 0), 70, true)
	else
		warn("TOUR no spot", id)
	end
end
-- Every building: its front, its back, and its room from two corners.
for _, list in { ST.units(), SP.units(), SS.units() } do
	for _, u in list do
		local f = { x = u.x, z = u.z, yaw = u.yaw }
		local function p(x, y, z)
			local wx, wz = SP.toWorld(f, x, z)
			return Vector3.new(wx, u.y + y, wz)
		end
		local w = u.w
		add("b-" .. u.kind .. "-front", p(w * 0.3, 10, -38), p(0, 9, 0), 70, true)
		add("b-" .. u.kind .. "-back", p(-w * 0.35, 12, 64), p(0, 9, 30), 70, false)
		add("b-" .. u.kind .. "-in1", p(-w / 2 + 3, 9, 3), p(w * 0.2, 3, 20), 80, false)
		add("b-" .. u.kind .. "-in2", p(w / 2 - 3, 9, 26), p(-w * 0.2, 3, 8), 80, false)
	end
end
-- Down each run.
for _, r in Runs.LIST do
	local len = Runs.line(r.key).len
	for i, k in { 0.03, 0.35, 0.7, 0.97 } do
		local u, v, h, du, dv = Runs.at(r.key, len * k)
		local x, z = Snow.toWorld(u - du * 30, v - dv * 30)
		local x2, z2 = Snow.toWorld(u + du * 40, v + dv * 40)
		local _, _, h2 = Runs.at(r.key, len * k + 40)
		add(`run-{r.key}{i}`, Vector3.new(x, h + 22, z), Vector3.new(x2, h2 + 4, z2), 70, i == 4)
	end
end
-- The rink, the lake and the plaza from above.
local function uv(u, v, y)
	local x, z = Snow.toWorld(u, v)
	return Vector3.new(x, y, z)
end
add("lake-track", uv(900, 9960, 100), uv(860, 9780, 66), 70, true)
add("east-wing", uv(-350, 10850, 172), uv(-350, 10910, 162), 70, true)

local cam = workspace.CurrentCamera
local want, fov
RunService:BindToRenderStep("AuditTour", Enum.RenderPriority.Last.Value, function()
	if want then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = fov
		cam.CFrame = want
		cam.Focus = want * CFrame.new(0, 0, -30)
		local c = player.Character
		if c then
			for _, q in c:GetDescendants() do
				if q:IsA("BasePart") then
					q.LocalTransparencyModifier = 1
				end
			end
		end
	end
end)
local frames, since = 0, os.clock()
RunService.Heartbeat:Connect(function()
	frames += 1
end)
local function tour(go)
	local only = if go == "all" then nil else string.split(go, ",")
	local last: Vector3? = nil
	for i, s in stops do
		if only then
			local hit = false
			for _, o in only do
				hit = hit or string.sub(s.name, 1, #o) == o
			end
			if not hit then
				continue
			end
		end
		ev:FireServer(s.eye)
		want, fov = CFrame.lookAt(s.eye, s.look), s.fov
		ClockShift.frozen = TIMES[s.t]
		task.wait(if last and (last - s.eye).Magnitude < 150 then 2.5 else 7)
		last = s.eye
		frames, since = 0, os.clock()
		player:SetAttribute("AuditAt", s.name)
		print(`TOUR {s.name}`)
		task.wait(3)
		print(`FPS {s.name} {math.round(frames / (os.clock() - since))} mem {math.round(Stats:GetTotalMemoryUsageMb())}`)
	end
	player:SetAttribute("AuditAt", "done")
	print("TOUR done")
end
while true do
	local go = player:GetAttribute("AuditGo")
	player:SetAttribute("AuditGo", nil)
	if go then
		tour(go)
	end
	task.wait(0.5)
end
