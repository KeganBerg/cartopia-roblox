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
-- Wide views, front and back.
local function uv(u, v, y)
	local x, z = Snow.toWorld(u, v)
	return Vector3.new(x, y, z)
end
for name, f in { lodge = SP.FRAMES.lodge, steamvale = SP.FRAMES.steamvale, glassmere = SP.FRAMES.glassmere, hut = SP.FRAMES.hut, depot = SP.FRAMES.depot, oldline = SP.FRAMES.oldline, halfway = SS.FRAMES.halfway, summit = SS.FRAMES.summit } do
	local far = if name == "lodge" then 125 else 75
	local function p(x, y, z)
		local wx, wz = SP.toWorld(f, x, z)
		return Vector3.new(wx, f.y + y, wz)
	end
	add("wide-" .. name, p(far * 0.35, 22, -far), p(0, 8, 0), 70, true)
	add("wide-" .. name .. "-back", p(-far * 0.35, 26, 40 + far * 0.7), p(0, 8, 15), 70, false)
end
add("wide-village", uv(-60, 9890, 112), uv(-60, 10060, 74), 70, true)
add("wide-village2", uv(130, 10170, 112), uv(-60, 10040, 74), 70, true)
add("wide-village3", uv(-260, 10170, 112), uv(-60, 10040, 74), 70, false)
local ax, az = ST.archAt()
local av = Vector3.new(ax, 80, az)
add("wide-pass", av + Vector3.new(-45, 16, 45), av, 70, true)
add("wide-leap", uv(-1122, 10150, 112), uv(-1122, 10230, 92), 70, true)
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
-- What the first walk missed or found.
add("re-depot", uv(520, 9900, 102), uv(470, 9965, 70), 65, true)
add("re-leapboard", uv(-1035, 10272, 112), uv(-1017, 10323, 100), 55, false)
add("re-bunnyboard", uv(512, 10178, 120), uv(493, 10137, 112), 50, false)
add("re-hutflag", uv(1450, 10745, 245), uv(1480, 10810, 232), 70, false)
add("re-summitback", uv(760, 11215, 775), uv(704, 11165, 750), 70, false)
add("re-halfwayback", uv(290, 10955, 325), uv(336, 10910, 298), 70, false)
add("re-lodge", uv(-380, 10760, 185), uv(-460, 10890, 165), 70, true)
add("re-eastwing", uv(-330, 10820, 182), uv(-380, 10900, 162), 70, false)
add("re-steamvale", uv(-1160, 9680, 130), uv(-1235, 9800, 96), 70, true)
do
	-- In the woods: eye height by the thickest cells.
	local list = {}
	for _, sp in require(Shared.SnowWoods).spots() do
		table.insert(list, { n = #sp.make(), x = sp.x, y = sp.y, z = sp.z })
	end
	table.sort(list, function(a, b)
		return a.n > b.n
	end)
	for i, k in { 1, 6, 12 } do
		local s = list[k]
		local x, z = s.x - 95, s.z - 95
		add("re-woods" .. i, Vector3.new(x, Snow.sample(x, z).h + 9, z), Vector3.new(s.x, s.y + 12, s.z), 70, i == 1)
		add("re-woodsfar" .. i, Vector3.new(s.x - 420, s.y + 110, s.z - 420), Vector3.new(s.x, s.y, s.z), 60, false)
	end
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
