--!nocheck
-- The landmarks' Studio check, on the player's screen (see landmarktour.server.luau). Set on the
-- player:
--   LkShot "def,distance,height,yaw,up" : look at that landmark ("" gives the camera back)
--   LkEscape true : tells the police chase it was lost, every second, as client/Police would
-- and LKLOG prints when the rocket goes, what the board says, and any dolphin or penguin moving.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local RS = game:GetService("ReplicatedStorage")

-- (Kegan may see the window: it says what it is.)
local tag = Instance.new("ScreenGui")
tag.Name, tag.DisplayOrder, tag.IgnoreGuiInset, tag.ResetOnSpawn = "TestBuild", 9999, true, false
local words = Instance.new("TextLabel")
words.Text, words.TextSize, words.Font = "TEST BUILD", 14, Enum.Font.GothamBold
words.TextColor3, words.BackgroundColor3 = Color3.new(1, 1, 1), Color3.fromRGB(200, 30, 40)
words.AnchorPoint, words.Position, words.Size = Vector2.new(0, 0.5), UDim2.new(0, 0, 0.6, 0), UDim2.fromOffset(110, 18)
words.Parent = tag
tag.Parent = player:WaitForChild("PlayerGui")

local Show = require(RS:WaitForChild("Shared"):WaitForChild("LandmarkShow"))

local function find(def)
	for _, t in workspace:WaitForChild("Towns"):GetChildren() do
		local bs = t:FindFirstChild("Buildings")
		for _, m in if bs then bs:GetChildren() else {} do
			if m:GetAttribute("Def") == def and m:FindFirstChild("Hit") then
				return m
			end
		end
	end
	return nil
end
local cam = nil
local star = nil
player:GetAttributeChangedSignal("LkShot"):Connect(function()
	local def, d, h, yaw, up = string.match(tostring(player:GetAttribute("LkShot") or ""), "^(%w+),([%d%.]+),(%-?[%d%.]+),(%-?[%d%.]+),(%-?[%d%.]+)$")
	star = nil
	if def == "star" then
		-- The gold star over a car on show: the camera keeps with it as the car drives.
		local n = 0
		for _, p in workspace:GetDescendants() do
			if p.Name == "ShowcaseStar" then
				local part = p:FindFirstChildWhichIsA("BasePart", true)
				if part and part.Transparency < 1 then
					n += 1
					star = star or { part = part, off = Vector3.new(math.sin(math.rad(tonumber(yaw))) * d, tonumber(h), math.cos(math.rad(tonumber(yaw))) * d) }
				end
			end
		end
		print("LKLOG stars showing", n, star and star.part:IsA("MeshPart") and star.part.MeshId ~= "" and "mesh in" or "no mesh")
		cam = nil
		return
	end
	local m = def and find(def)
	if not m then
		cam = nil
		return
	end
	local at = m.Hit.Position - Vector3.new(0, m.Hit.Size.Y / 2, 0)
	local turn = (m:GetAttribute("Turn") or 0) * math.pi / 2 + math.rad(tonumber(yaw))
	local eye = at + Vector3.new(math.sin(turn) * d, tonumber(h), math.cos(turn) * d)
	cam = CFrame.lookAt(eye, at + Vector3.new(0, tonumber(up), 0))
end)
RunService:BindToRenderStep("LkCam", 5000, function()
	if star and star.part.Parent then
		cam = CFrame.lookAt(star.part.Position + star.off, star.part.Position)
	end
	if cam then
		workspace.CurrentCamera.CFrame = cam
		workspace.CurrentCamera.Focus = cam * CFrame.new(0, 0, -30)
	end
end)
task.spawn(function()
	local chase = RS:WaitForChild("Cartopia"):WaitForChild("Chase")
	local said
	while true do
		task.wait(1)
		if player:GetAttribute("LkEscape") then
			chase:FireServer("escape")
		end
		local t, left = Show.clock(workspace:GetServerTimeNow())
		local m = find("spacecenter")
		local board
		for _, p in if m then m:GetDescendants() else {} do
			if p:IsA("BasePart") and string.sub(p:GetAttribute("Live") or "", 1, 5) == "board" then
				local l = p:FindFirstChildWhichIsA("TextLabel", true)
				board = l and l.Text
			end
		end
		if t < Show.DOWN + 8 or left < 15 or math.floor(left) % 30 == 0 then
			local h = Show.height(workspace:GetServerTimeNow())
			print(string.format("LKLOG t+%.0f / t-%.0f board %s up %s fps %.0f", t, left, tostring(board), if h then string.format("%.0f", h) else "away", workspace:GetRealPhysicsFPS()))
		end
	end
end)
print("LK client ready")
