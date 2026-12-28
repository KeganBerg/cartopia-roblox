--!nocheck
-- Suburbs Studio check. workspace attribute "SbGo" (client): street, gate, yard, back, front, corner, park, row. "SbMeasure"=true: fps at 3 spots.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Metro = require(Shared:WaitForChild("Metro"))
local player = Players.LocalPlayer
local function at(u, v, h) local x, z = Metro.toWorld(u, v) return Vector3.new(x, 20.5 + h, z) end
local VIEW = {
	street = { at(1000, 9235, 8), at(1085, 9226, 3) },
	gate = { at(740, 9262, 10), at(775, 9225, 2) },
	yard = { at(1215, 9172, 14), at(1170, 9190, 1) },
	back = { at(1100, 9168, 9), at(1160, 9143, 3) },
	front = { at(260, 9232, 8), at(180, 9230, 2) },
	corner = { at(3440, 9240, 14), at(3560, 9290, 1) },
	park = { at(3530, 9262, 26), at(3522, 9310, 0) },
	row = { at(384, 9235, 16), at(384, 9200, 2) },
}
local go
RunService:BindToRenderStep("SbTour", 5000, function()
	local v = VIEW[workspace:GetAttribute("SbGo")]
	if not v then return end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and go ~= v then
		go = v
		root.Anchored = true
		root.CFrame = CFrame.new(v[1] + (v[1] - v[2]).Unit * 6)
	end
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = CFrame.lookAt(v[1], v[2])
	cam.Focus = CFrame.new(v[2])
end)
local function measure()
	for _, name in { "street", "gate", "corner" } do
		workspace:SetAttribute("SbGo", name)
		task.wait(12)
		local n, worst, last, t0 = 0, 0, os.clock(), os.clock()
		local c = RunService.RenderStepped:Connect(function()
			local t = os.clock()
			worst = math.max(worst, t - last)
			last = t
			n += 1
		end)
		task.wait(8)
		c:Disconnect()
		local fps = n / (os.clock() - t0)
		local parts = 0
		for _, d in workspace:GetDescendants() do
			if d:IsA("BasePart") then parts += 1 end
		end
		local S = game:GetService("Stats")
		print(string.format("SBMEASURE %s fps=%.1f worstMs=%d cpuMs=%s gpuMs=%s memMb=%d parts=%d detail=%s", name, fps, worst * 1000, tostring(S.RenderCPUFrameTime), tostring(S.RenderGPUFrameTime), S:GetTotalMemoryUsageMb(), parts, tostring(workspace:GetAttribute("DetailTest"))))
	end
	print("SBMEASURE done")
end
workspace:GetAttributeChangedSignal("SbMeasure"):Connect(function()
	if workspace:GetAttribute("SbMeasure") then
		workspace:SetAttribute("SbMeasure", nil)
		task.spawn(measure)
	end
end)
local g = Instance.new("ScreenGui")
g.Name, g.DisplayOrder, g.ResetOnSpawn = "TestBuildLabel", 9999, false
local l = Instance.new("TextLabel")
l.Size, l.Position, l.AnchorPoint = UDim2.fromOffset(260, 34), UDim2.new(0.5, 0, 1, -8), Vector2.new(0.5, 1)
l.BackgroundColor3, l.TextColor3 = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
l.Text, l.TextSize, l.FontFace = "TEST BUILD: suburbs", 22, Font.fromEnum(Enum.Font.BuilderSansBold)
l.Parent = g
g.Parent = player:WaitForChild("PlayerGui")
print("SBTOUR client ready")
