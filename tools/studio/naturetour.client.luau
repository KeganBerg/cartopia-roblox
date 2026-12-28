--!nocheck
-- The countryside plants' Studio check, on the player's screen (see naturetour.server.luau). Set on
-- workspace from the CLIENT:
--   NatRun   true : the measuring round. At each spot, at PC and then at phone detail, it waits for the
--            land to settle and prints NATLOG: frames a second, the slowest frames (95th in a hundred,
--            ms), the scene's triangles and draw calls, and the frame's own CPU and GPU time.
--   NatCam   "x,z,up,yaw,pitch" : look from there (up over the ground, yaw and pitch in degrees); ""
--            gives the camera back
--   NatWalk  "foot" or "car" : with NatCam set, your avatar walks (or drives) back and forth through
--            the plants ahead of the camera, to see them lean and the tracks in the snow; "" stops
--   NatStill true : the plants stop moving (client/PlantSway), to see what that costs
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared", 60)
local Land = require(Shared:WaitForChild("Landscape", 30))
local remote = game:GetService("ReplicatedStorage"):WaitForChild("NatGo", 60)

-- (Two open stretches with trees and rocks, and the thickest of the forest.)
local SPOTS = { { -5430, -2500, -43 }, { -3200, 3700, 149 }, { -1400, -3800, -97 } }
local SETTLE, MEASURE = 9, 5

local view = nil
local function look(x, z, up, yaw, pitch)
	local eye = Vector3.new(x, Land.sample(x, z).h + up, z)
	view = CFrame.new(eye) * CFrame.Angles(0, math.rad(yaw) + math.pi, 0) * CFrame.Angles(math.rad(pitch), 0, 0)
end
RunService:BindToRenderStep("NatCam", 5000, function()
	if view then
		local c = workspace.CurrentCamera
		c.CFrame = view
		c.Focus = view * CFrame.new(0, 0, -20)
	end
end)
workspace:GetAttributeChangedSignal("NatCam"):Connect(function()
	local t = {}
	for n in string.gmatch(tostring(workspace:GetAttribute("NatCam") or ""), "-?[%d%.]+") do
		table.insert(t, tonumber(n))
	end
	if #t == 5 then
		remote:FireServer(t[1], t[2] + 14)
		look(table.unpack(t))
	else
		view = nil
	end
end)

-- The plants' own script time, and a switch for it.
local swayMs, swayN = 0, 0
task.spawn(function()
	local module = game:GetService("Players").LocalPlayer.PlayerScripts:FindFirstChild("PlantSway", true)
	if not module then
		return
	end
	local Sway = require(module)
	local step = Sway.step
	Sway.step = function(...)
		if workspace:GetAttribute("NatStill") then
			return
		end
		local t0 = os.clock()
		step(...)
		swayMs += (os.clock() - t0) * 1000
		swayN += 1
	end
end)
local player = game:GetService("Players").LocalPlayer
local Client = player:WaitForChild("PlayerScripts", 30):WaitForChild("Client", 30)
local CarDrive = require(Client:WaitForChild("CarDrive", 30))
local feel = require(Shared:WaitForChild("CarFeel", 30)).new()
local side = 1
workspace:GetAttributeChangedSignal("NatWalk"):Connect(function()
	local walk = workspace:GetAttribute("NatWalk")
	if view and (walk == "foot" or walk == "car") then
		local at = view * CFrame.new(0, 0, if walk == "car" then -22 else -13)
		remote:FireServer(at.X, at.Z, walk)
	end
end)
RunService.Heartbeat:Connect(function()
	local walk = workspace:GetAttribute("NatWalk")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local human = character and character:FindFirstChildOfClass("Humanoid")
	if not (view and root and human) or (walk ~= "foot" and walk ~= "car") then
		return
	end
	local car = walk == "car"
	local ahead, far = if car then -22 else -13, if car then 40 else 12
	local here = view:PointToObjectSpace(root.Position)
	if here.X * side > far then
		side = -side
	end
	local to = view * Vector3.new(side * (far + 8), 0, ahead)
	local flat = (to - root.Position) * Vector3.new(1, 0, 1)
	if car then
		feel.speed = 32
		CarDrive.carriedAt(feel, flat.Unit)
	else
		human:MoveTo(root.Position + flat)
	end
end)

-- So nobody takes this for the game.
local gui = Instance.new("ScreenGui")
gui.Name, gui.DisplayOrder, gui.ResetOnSpawn = "TestBuild", 9999, false
local label = Instance.new("TextLabel")
label.AnchorPoint, label.Position, label.Size = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -8), UDim2.fromOffset(260, 34)
label.BackgroundColor3, label.TextColor3 = Color3.fromHex("#b3261e"), Color3.new(1, 1, 1)
label.Font, label.TextSize, label.Text = Enum.Font.BuilderSansExtraBold, 22, "TEST BUILD"
label.Parent = gui
gui.Parent = player:WaitForChild("PlayerGui", 30)

local function stat(name)
	local ok, v = pcall(function()
		return Stats[name]
	end)
	return if ok and type(v) == "number" then v else -1
end
local function measure(label)
	local times, tris, calls, cpu, gpu = {}, 0, 0, 0, 0
	swayMs, swayN = 0, 0
	local t0 = os.clock()
	while os.clock() - t0 < MEASURE do
		table.insert(times, RunService.RenderStepped:Wait() * 1000)
		tris = math.max(tris, stat("SceneTriangleCount"))
		calls = math.max(calls, stat("SceneDrawcallCount"))
		cpu += stat("RenderCPUFrameTime")
		gpu += stat("RenderGPUFrameTime")
	end
	local n = #times
	local sum = 0
	for _, t in times do
		sum += t
	end
	table.sort(times)
	print(string.format("NATLOG %s fps=%.0f p95=%.1fms tris=%d calls=%d cpu=%.2f gpu=%.2f sway=%.2fms", label, n * 1000 / sum, times[math.ceil(n * 0.95)], tris, calls, cpu / n, gpu / n, swayMs / math.max(swayN, 1)))
end

local busy = false
workspace:GetAttributeChangedSignal("NatRun"):Connect(function()
	if busy or not workspace:GetAttribute("NatRun") then
		return
	end
	busy = true
	local season = require(Shared.Models.Catalog).SEASON
	local kit = Shared:FindFirstChild("Nature") ~= nil
	for k, s in SPOTS do
		for _, detail in { "high", "phone" } do
			workspace:SetAttribute("DetailTest", detail)
			-- (Away and back, so the cover and the trees are built again for this detail.)
			remote:FireServer(s[1] + 1500, s[2])
			look(s[1] + 1500, s[2], 6, s[3], -8)
			task.wait(2)
			remote:FireServer(s[1], s[2] + 14)
			look(s[1], s[2], 6, s[3], -8)
			task.wait(SETTLE)
			measure(string.format("%s %s spot%d %s", season, if kit then "NEW" else "OLD", k, detail))
			if kit and k == 1 then
				workspace:SetAttribute("NatStill", true)
				measure(string.format("%s STILL spot%d %s", season, k, detail))
				workspace:SetAttribute("NatStill", nil)
			end
		end
	end
	workspace:SetAttribute("DetailTest", nil)
	busy = false
	print("NATLOG done")
end)
print("NAT client ready")
