--!nocheck
-- The story races' Studio check, on the player's screen (see trialbuild.py). Set on the player:
--   TtRun   a race's id ("jett1"): sits in its box, presses RACE and drives the course by itself
--   TtCam   true: looks at the rival's car from the side (false: the game's own camera)
-- It prints TTCLIENT for every event the server sends, and once a second where the car is.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local SR = require(RS:WaitForChild("Shared"):WaitForChild("StoryRace"))
local ready = RS:WaitForChild("TtReady")
local remote = RS:WaitForChild("Cartopia"):WaitForChild("StoryRace")
local driving = nil
local function rootNow()
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end
remote.OnClientEvent:Connect(function(e)
	if e.op ~= "drift" then
		print("TTCLIENT", e.op, e.id or "", e.i or "", e.why or "", e.ms or "")
	end
	if e.op == "count" then
		driving = { r = SR.byId[e.id], goAt = e.goAt, k = 1 }
	elseif e.op ~= "cp" and e.op ~= "drift" then
		driving = nil
	end
end)
RunService.PreSimulation:Connect(function()
	local d, r = driving, rootNow()
	if not d or not r then
		_G.ttMove = nil
		return
	end
	if workspace:GetServerTimeNow() < d.goAt then
		_G.ttMove = Vector3.zero
		return
	end
	local path = d.r.path
	local p, v = r.Position, r.AssemblyLinearVelocity.Magnitude
	local ahead = 12 + v * 0.35
	while d.k < #path and (path[d.k][1] - p.X) ^ 2 + (path[d.k][2] - p.Z) ^ 2 < ahead * ahead do
		d.k += 1
	end
	local look = r.CFrame.LookVector
	local to = Vector3.new(path[d.k][1] - p.X, 0, path[d.k][2] - p.Z)
	local bend = 0
	for j = d.k, math.min(#path - 1, d.k + 14) do
		local a, b, c = path[math.max(1, j - 1)], path[j], path[j + 1]
		local u, w = Vector2.new(b[1] - a[1], b[2] - a[2]), Vector2.new(c[1] - b[1], c[2] - b[2])
		if u.Magnitude > 0 and w.Magnitude > 0 then
			bend = math.max(bend, math.acos(math.clamp(u.Unit:Dot(w.Unit), -1, 1)))
		end
	end
	local cap = if bend > 0.08 then 34 else 75
	local side = look.X * to.Z - look.Z * to.X
	local steer = math.clamp(math.atan2(side, look.X * to.X + look.Z * to.Z) * 3, -1, 1)
	_G.ttMove = Vector3.new(steer, 0, if v > cap + 6 then 1 elseif v > cap then 0 else -1)
end)
player:GetAttributeChangedSignal("TtRun"):Connect(function()
	local id = player:GetAttribute("TtRun")
	if not id then
		return
	end
	print("TTCLIENT sat in a car", ready:InvokeServer(id))
	task.wait(3)
	remote:FireServer("race", id)
end)
RunService:BindToRenderStep("TtCam", 5000, function()
	if player:GetAttribute("TtCam") ~= true then
		return
	end
	local f = workspace:FindFirstChild("StoryRace")
	for _, m in f and f:GetChildren() or {} do
		local base = m:FindFirstChild("KingsBase")
		if base then
			workspace.CurrentCamera.CFrame = CFrame.lookAt(base.Position + base.CFrame.RightVector * 20 + base.CFrame.LookVector * 14 + Vector3.new(0, 7, 0), base.Position)
		end
	end
end)
while true do
	task.wait(1)
	local r = rootNow()
	if driving and r then
		print("TTCLIENT", string.format("car at %.0f %.0f %.0f going %.0f", r.Position.X, r.Position.Y, r.Position.Z, r.AssemblyLinearVelocity.Magnitude))
	end
end
