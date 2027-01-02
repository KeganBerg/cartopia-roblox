--!nocheck
-- The shop signs' Studio check, on the player's screen (tools/studio/signbuild.py): one shop of each
-- style, a corner, an owner's own sign and Highvale, by day and by night, holding still for a few seconds
-- after it prints SURFSHOT <name>, and the speed on two streets. SURFRUN done ends it.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer

-- (Kegan may see the window: it says what it is.)
local tag = Instance.new("ScreenGui")
tag.Name, tag.DisplayOrder, tag.IgnoreGuiInset, tag.ResetOnSpawn = "TestBuild", 9999, true, false
local words = Instance.new("TextLabel")
words.Text, words.TextSize, words.Font = "TEST BUILD", 14, Enum.Font.GothamBold
words.TextColor3, words.BackgroundColor3 = Color3.new(1, 1, 1), Color3.fromRGB(200, 30, 40)
words.AnchorPoint, words.Position, words.Size = Vector2.new(0, 0.5), UDim2.new(0, 0, 0.6, 0), UDim2.fromOffset(110, 18)
words.Parent = tag
local gui = player:WaitForChild("PlayerGui")
tag.Parent = gui

-- name, the eye, what it looks at
local VIEWS = {
	{ "timber", -4301.9, 26.0, -9028.9, -4316, 30.0, -9043 },
	{ "owner", -7672.8, 27.4, -7787.4, -7657.9, 31.4, -7772.6 },
	{ "brick", -4333.4, 26.0, -9160.6, -4349, 30.0, -9145 },
	{ "neon", -4665.9, 26.0, -9201.9, -4680, 30.0, -9216 },
	{ "diner", -4575.9, 26.0, -9295.9, -4590, 30.0, -9310 },
	{ "cafe", -4331.9, 26.0, -8998.9, -4346, 30.0, -9013 },
	{ "boutique", -4429.9, 26.0, -9254.1, -4444, 30.0, -9240 },
	{ "stone", -4630.4, 26.0, -9238.4, -4646, 30.0, -9254 },
	{ "granite", -7854.6, 26.0, -8629.6, -7839, 30.0, -8614 },
	{ "market", -4986.1, 26.0, -9297.9, -4972, 30.0, -9312 },
	{ "dock", -9707.9, 26.0, -6847.9, -9722, 30.0, -6862 },
	{ "pagoda", -5508.1, 26.0, -9952.1, -5494, 30.0, -9938 },
	{ "modern", -4990.1, 26.0, -9396.1, -4976, 30.0, -9382 },
	{ "corner", -6092.6, 26.0, -10456.6, -6111, 30.0, -10475 },
	{ "highvale", -5582.0, 13.0, -5860.0, -5602, 17.0, -5860 },
	{ "window", -4343.9, 25.0, -9002.4, -4346, 26.0, -9013 },
	{ "street", -4700.5, 29.0, -9172.9, -4680, 29.0, -9216 },
	{ "highstreet", -5588.0, 16.0, -5815.0, -5602, 16.0, -5860 },
}
local DARK = { owner = true, brick = true, neon = true, diner = true, stone = true, granite = true, modern = true, corner = true, highvale = true, window = true, street = true }

local seeing: CFrame? = nil
RunService:BindToRenderStep("SignCam", 5001, function()
	local cam = workspace.CurrentCamera
	if seeing and cam then
		cam.CFrame = seeing
		cam.Focus = seeing * CFrame.new(0, 0, -30)
		cam.FieldOfView = 70
	end
end)
local function look(v)
	local at = Vector3.new(v[2], v[3], v[4])
	seeing = CFrame.lookAt(at, Vector3.new(v[5], v[6], v[7]))
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		root.Anchored = true
		player.Character:PivotTo(CFrame.new(at - Vector3.new(0, 0, 0) + seeing.LookVector * -12))
	end
end
local function hideGuis()
	for _, g in gui:GetChildren() do
		if g:IsA("ScreenGui") and g ~= tag then
			g.Enabled = false
		end
	end
end

task.spawn(function()
	repeat
		task.wait(1)
	until player.Character and workspace:FindFirstChild("HorizonCity", true)
	task.wait(20)
	local TownWeather = require(player:WaitForChild("PlayerScripts"):WaitForChild("Client"):WaitForChild("TownWeather"))
	TownWeather.pin("clear")
	for _, hour in { { "day", 0.1 }, { "night", 0.5 } } do
		workspace:SetAttribute("SeaPhase", hour[2])
		task.wait(3)
		for _, v in VIEWS do
			if hour[1] == "night" and not DARK[v[1]] then
				continue
			end
			look(v)
			task.wait(7) -- (the letters, lamps and shop insides ease in)
			hideGuis()
			print("SURFSHOT", v[1] .. "-" .. hour[1])
			task.wait(3)
			if v[1] == "street" or v[1] == "highstreet" then
				local n, from = 0, os.clock()
				while os.clock() - from < 5 do
					RunService.RenderStepped:Wait()
					n += 1
				end
				print(string.format("SURFRATE %s-%s: %.1f fps", v[1], hour[1], n / (os.clock() - from)))
			end
		end
	end
	local own = 0
	for _, m in workspace:GetDescendants() do
		own += if m.Name == "OwnSign" then 1 else 0
	end
	print("SURFOWN", own)
	print("SURFRUN done")
end)
