--!nocheck
-- TEST BUILD ONLY: the whole-game audit's tour. Starts when LocalPlayer's "AuditGo" attribute is
-- set to "all" (or to a comma list of stop names), stands at each stop by day then by night with the
-- game's own HUD up, and names the stop in the "AuditAt" attribute and the Output ("TOUR ...").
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
local go0 = player:GetAttribute("AuditGo")
local ClockShift = require(Client:WaitForChild("ClockShift"))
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
local TIMES = { day = nowFor(0), night = nowFor(0.5) }

local stops = {}
local function add(name, x, y, z, lx, lz, back, up)
	table.insert(stops, { name = name, x = x, y = y, z = z, lx = lx, lz = lz, back = back or 34, up = up or 13 })
end
add("hub", 0, 1, 90, 0, 0, 30, 14)
add("stuntpark", -250, 1, 250, -390, 390, 30, 26)
add("carsoccer", 330, 2, -300, 390, -520, 24, 22)
for _, p in Places.LIST do
	local ok, s = pcall(Places.spot, p.id)
	if ok and s then
		add(p.id, s.x, s.y, s.z, s.x + s.dx * 40, s.z + s.dz * 40)
	end
end
for _, p in Places.SECRETS do
	local ok, s = pcall(Places.secretSpot, p.id)
	if ok and s then
		add("secret-" .. p.id, s.x, s.y, s.z, s.lx, s.lz, 22, 9)
	end
end

local Land = require(Shared.Landscape)
add("meetlot", 330, 1, 330, 380, 380, 40, 24)
do
	local b = Land.BRIDGE
	local mid = (b.z0 + b.z1) / 2
	add("bridge", b.x, Land.DECK + 1, mid - 150, b.x, mid, 20, 9)
	for _, c in Land.CAMPS do
		if c.kind == "quarry" then
			add("quarry", c.x - c.ox * 40, c.y + 1, c.z - c.oz * 40, c.x, c.z, 24, 14)
		end
	end
end
local LAPTOP = "hub,stuntpark,carsoccer,meetlot,bridge,quarry,raceway,derby,highvale,seaport,alpenglow,mangokey,secret-skyframe,secret-manor,secret-museum,secret-cove,secret-funland,secret-temple"
-- Every place and secret by day only (a phone-size run).
local DAY = go0 == "day" or go0 == "phone"
local cam = workspace.CurrentCamera
local want
RunService:BindToRenderStep("AuditTour", Enum.RenderPriority.Last.Value, function()
	if want then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = want
		cam.Focus = want * CFrame.new(0, 0, -30)
	end
end)
local frames, since = 0, os.clock()
RunService.Heartbeat:Connect(function()
	frames += 1
end)
local go = player:GetAttribute("AuditGo")
local only = if go == "all" or go == "day" or go == true then nil else string.split(if go == "laptop" then LAPTOP else go, ",")
for i, s in stops do
	if only and not table.find(only, s.name) then
		continue
	end
	ev:FireServer(s.x, s.y, s.z, s.lx, s.lz)
	local at = Vector3.new(s.x, s.y, s.z)
	local f = Vector3.new(s.lx - s.x, 0, s.lz - s.z)
	f = if f.Magnitude > 0.1 then f.Unit else Vector3.zAxis
	want = CFrame.lookAt(at - f * s.back + Vector3.new(0, s.up, 0), at + f * 30 + Vector3.new(0, 5, 0))
	for _, t in (if go == "laptop" or player:GetAttribute("AuditDay") or DAY then { "day" } else { "day", "night" }) do
		ClockShift.frozen = TIMES[t]
		player:SetAttribute("AuditAt", nil)
		task.wait(if t == "day" then 7 else 2.5)
		frames, since = 0, os.clock()
		player:SetAttribute("AuditAt", `{s.name}-{t}`)
		task.wait(4)
		print(`TOUR {i}/{#stops} {s.name}-{t} fps {math.round(frames / (os.clock() - since))} mem {math.round(Stats:GetTotalMemoryUsageMb())} MB`)
	end
end
player:SetAttribute("AuditAt", "done")
print("TOUR done")
want = nil
ClockShift.frozen = nil
cam.CameraType = Enum.CameraType.Custom
ev:FireServer(nil)
