--!nocheck
-- Suburbs Studio check. workspace attribute "SbGo" (client): street, gate, yard, back, front, corner, park, row. "SbMeasure"=true: fps at 3 spots,
-- with and without the suburbs' polish in turn (it also starts by itself 7 minutes in).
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
	yard = { at(1085, 9150, 14), at(1130, 9176, 1) },
	back = { at(1100, 9168, 9), at(1160, 9143, 3) },
	front = { at(260, 9232, 8), at(180, 9230, 2) },
	corner = { at(3440, 9240, 14), at(3560, 9290, 1) },
	park = { at(3530, 9262, 26), at(3522, 9310, 0) },
	row = { at(384, 9235, 16), at(384, 9200, 2) },
}
local go
local move = game:GetService("ReplicatedStorage"):WaitForChild("SuburbTourMove") :: RemoteEvent
RunService:BindToRenderStep("SbTour", 5000, function()
	local v = VIEW[workspace:GetAttribute("SbGo")]
	if not v then return end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and go ~= v then
		go = v
		-- (The server moves the player: moved here only, the server still has them in town and sends no
		-- Terrain, and everything stands over the land's far copy, 6 studs down: Studio 2026-12-29.)
		move:FireServer(v[1] + (v[1] - v[2]).Unit * 6)
		task.spawn(function()
			for _ = 1, 40 do
				task.wait(0.5)
				local only = RaycastParams.new()
				only.FilterType = Enum.RaycastFilterType.Include
				only.FilterDescendantsInstances = { workspace.Terrain }
				local hit = workspace:Raycast(v[2] + Vector3.new(0, 30, 0), Vector3.new(0, -60, 0), only)
				if go ~= v then return end
				if hit then
					print(string.format("SBGROUND %s real ground at %.1f", tostring(workspace:GetAttribute("SbGo")), hit.Position.Y))
					return
				end
			end
			print(`SBGROUND {workspace:GetAttribute("SbGo")} NO REAL GROUND: don't judge this spot`)
		end)
	end
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = CFrame.lookAt(v[1], v[2])
	cam.Focus = CFrame.new(v[2])
end)
-- What the suburbs' polish put in: the streets' parts (Metro's folder) and the yards and paint
-- (client/Farmland's models over the suburbs' ground).
local Edge = require(Shared:WaitForChild("MetroEdge"))
local function added(): { Instance }
	local out = {}
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and string.sub(d.Name, 1, 6) == "Suburb" then
			table.insert(out, d)
		elseif d:IsA("Model") and (d.Name == "Near" or d.Name == "Fine" or d.Name == "Mid") then
			local p = d:FindFirstChildWhichIsA("BasePart", true)
			if p then
				local u, v = Metro.toCity(p.Position.X, p.Position.Z)
				local B = Edge.BOX
				local far = math.max(B.u0 - u, u - B.u1, B.v0 - v, v - B.v1)
				if far > 60 and far < 245 then
					table.insert(out, d)
				end
			end
		end
	end
	return out
end
local UIS = game:GetService("UserInputService")
local front = true
UIS.WindowFocused:Connect(function()
	front = true
end)
UIS.WindowFocusReleased:Connect(function()
	front = false
end)
local function read(name: string, which: string)
	task.wait(1)
	local times, t0 = {}, os.clock()
	local was = front
	while os.clock() - t0 < 5 do
		table.insert(times, RunService.RenderStepped:Wait())
	end
	table.sort(times)
	print(string.format("SBMEASURE %s %s fps=%.1f slowest1pc=%dms front=%s", name, which, #times / (os.clock() - t0), times[math.ceil(#times * 0.99)] * 1000, tostring(was and front)))
end
-- With and without what was added, in turn, seconds apart at one spot.
local function measure()
	for _, name in { "corner", "street", "gate" } do
		workspace:SetAttribute("SbGo", name)
		task.wait(12)
		for turn = 1, 2 do
			read(name, `with {turn}`)
			local list, home, parts = added(), {}, 0
			for i, d in list do
				home[i] = d.Parent
				parts += if d:IsA("BasePart") then 1 else #d:GetDescendants()
				d.Parent = nil
			end
			read(name, `without {turn} ({parts} fewer)`)
			for i, d in list do
				d.Parent = home[i]
			end
		end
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
-- (By itself once Studio's frame rate has settled, 7 minutes into Play, so a dropped link can't stop
-- it: the readings are in Studio's log.)
task.delay(420, measure)
print("SBTOUR client ready")
