--!nocheck
-- The Velora buildings' Studio check, on the player's screen (tools/studio/velorabuild.py): each kind of
-- building by day, some at dusk and by night, holding still for a few seconds after it prints SURFSHOT <name>; last
-- the speed on three spots. SURFRUN done ends it.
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
	{ "sky", -7000, 420, -7100, -8100, 300, -8100 },
	{ "tower", -7900, 40, -7800, -8141, 330, -8010 },
	{ "street", -7397, 31, -7920, -7480, 60, -8026 },
	{ "glass", -5896, 43, -8480, -5957, 73, -8478 },
	{ "teal", -5712, 43, -8717, -5773, 73, -8715 },
	{ "ribbon", -7098, 43, -8392, -7036, 73, -8394 },
	{ "fins", -7176, 43, -8314, -7115, 73, -8316 },
	{ "deco", -5148, 43, -8690, -5209, 73, -8688 },
	{ "bronze", -6223, 43, -8153, -6284, 73, -8151 },
	{ "office", -4669, 43, -9169, -4730, 73, -9167 },
	{ "brick", -5091, 43, -9287, -5152, 73, -9285 },
	{ "classic", -5027, 43, -8851, -4965, 73, -8853 },
	{ "flats", -6551, 43, -11052, -6613, 73, -11050 },
	{ "loft", -5207, 43, -9171, -5269, 73, -9169 },
	{ "rowchinatown", -5204, 30, -9712, -5289, 59, -9683 },
	{ "rowold", -4281, 30, -9022, -4366, 59, -8994 },
	{ "roof", -4652, 201, -9188, -4838, 151, -9290 },
	{ "topmarket", -5343, 131, -8486, -5469, 61, -8542 },
	-- Along the street from a driving car's camera and at walking height (the game drives at 70 degrees too).
	{ "drivedown", -5887, 31, -9055, -5955, 25, -8982 },
	{ "driveold", -4543, 31, -9323, -4612, 25, -9251 },
	{ "drivemarket", -5618, 31, -8786, -5687, 25, -8713 },
	{ "drivefin", -7768, 31, -8786, -7836, 25, -8713 },
	{ "walkdown", -5924, 27, -9036, -5967, 26, -8994 },
	-- At a traffic light (client/StreetShine): the nearest ones are on the left and right of the crossing.
	{ "signal", -5538, 29, -8771, -5604, 23, -8837 },
	{ "signalold", -4729, 29, -9036, -4795, 23, -9102 },
	{ "up1", -8273, 27, -8273, -8132, 251, -8132 },
	{ "up2", -8273, 27, -8273, -8415, 251, -8415 },
	{ "up3", -8542, 27, -8004, -8407, 221, -8139 },
	{ "upclassic", -5671, 60, -8205, -5672, 58, -8165 },
	{ "corner1", -5190.6, 51, -8650.3, -5192.7, 79, -8716.1 },
	{ "corner2", -7157.3, 51, -8867.1, -7091.6, 79, -8865 },
	{ "corner3", -10790.3, 51, -6815.2, -10792.4, 79, -6881 },
	{ "corner4", -5519, 51, -8862.1, -5521.2, 79, -8927.9 },
	{ "skyline", -7000, 500, -9300, -8300, 400, -8300 },
	{ "alley2", -4681, 33, -8625, -4725, 55, -8677 },
}
local NAMES = {}
for i, v in VIEWS do
	NAMES[i] = v[1]
end
-- (By day: a whole round of every view took longer than a turn in Studio. Add names to look at more.)
local DAY = { street = true, tower = true, sky = true, deco = true, drivemarket = true, up1 = true, up2 = true, up3 = true, upclassic = true, corner1 = true, corner2 = true, corner3 = true, corner4 = true, skyline = true }
local NIGHT = { up1 = true, skyline = true, sky = true, tower = true, street = true, drivedown = true, driveold = true, drivemarket = true, drivefin = true, walkdown = true, signal = true, signalold = true }
local WET = { signal = true, signalold = true, drivemarket = true, drivefin = true, driveold = true, walkdown = true }
local DUSK = { drivedown = true, street = true }

local seeing: CFrame? = nil
local function hold()
	local cam = workspace.CurrentCamera
	if seeing and cam then
		cam.CFrame = seeing
		cam.Focus = seeing * CFrame.new(0, 0, -30)
		cam.FieldOfView = 70
	end
end
-- (Before the game's own steps read the camera too: held only at the end, the fog, the street's glow
-- and the traffic lights' colour were laid round wherever the game's camera was, and never in the picture.)
RunService:BindToRenderStep("VeloraCamFirst", Enum.RenderPriority.Camera.Value + 2, hold)
RunService:BindToRenderStep("VeloraCam", 5001, hold)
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
	local CT = require(game:GetService("ReplicatedStorage").Shared.CityTextures)
	local have = 0
	for _, t in CT do
		have += (if t.day.image ~= 0 then 1 else 0) + (if t.night.image ~= 0 then 1 else 0)
	end
	print("VELORA pictures", have)
	local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
	local TownWeather = require(Client:WaitForChild("TownWeather"))
	for _, hour in { { "day", 0.1 }, { "dusk", 0.265 }, { "night", 0.5 }, { "wet", 0.5 } } do
		workspace:SetAttribute("SeaPhase", hour[2])
		TownWeather.pin(if hour[1] == "wet" then "clearing" else "clear")
		task.wait(3)
		for _, v in VIEWS do
			if hour[1] == "day" and not DAY[v[1]] then
				continue
			end
			if hour[1] == "night" and not NIGHT[v[1]] then
				continue
			end
			if hour[1] == "wet" and not WET[v[1]] then
				continue
			end
			if hour[1] == "dusk" and not DUSK[v[1]] then
				continue
			end
			look(v)
			task.wait(9) -- (lamps, shop insides and far shops ease in)
			hideGuis()
			print("SURFSHOT", v[1] .. "-" .. hour[1])
			task.wait(4)
		end
		for _, k in if hour[1] == "wet" then { table.find(NAMES, "signal") :: number } else { 1, 3, 12, table.find(NAMES, "drivemarket") :: number } do
			look(VIEWS[k])
			task.wait(4)
			local n, from = 0, os.clock()
			while os.clock() - from < 5 do
				RunService.RenderStepped:Wait()
				n += 1
			end
			print(string.format("SURFRATE %s-%s: %.1f fps", VIEWS[k][1], hour[1], n / (os.clock() - from)))
		end
	end
	-- A car of your own going by under the street lamps, a quarter of the way to the next lamp a picture: their
	-- shine should move over it (client/StreetShine).
	local ok, err = pcall(function()
		TownWeather.pin("clear")
		local car = require(game:GetService("ReplicatedStorage").Shared.Models.Builder).build("lambo")
		car.Name = "Car"
		for _, p in car:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored, p.CanCollide = true, false
			end
		end
		local root = player.Character.HumanoidRootPart
		-- (Nobody else's car in the picture.)
		local traffic = workspace:FindFirstChild("RoadTraffic", true)
		if traffic then
			for _, p in traffic:GetDescendants() do
				if p:IsA("BasePart") then
					p.Transparency = 1
				end
			end
			traffic.DescendantAdded:Connect(function(p)
				if p:IsA("BasePart") then
					p.Transparency = 1
				end
			end)
		end
		for k = 0, 4 do
			local at = Vector3.new(-5900 - 14.3 * k, 21, -9041 + 15.3 * k)
			local way = CFrame.lookAt(at, at + Vector3.new(-68, 0, 73))
			seeing = CFrame.lookAt((way * CFrame.new(5, 9, 19)).Position, at + Vector3.new(0, 3, 0))
			root.Anchored = true
			root.CFrame = way * CFrame.new(0, 3, 0)
			car:PivotTo(way)
			local box, size = car:GetBoundingBox()
			car:PivotTo(car:GetPivot() + Vector3.new(0, 21 - (box.Position.Y - size.Y / 2), 0))
			car.Parent = player.Character
			player:SetAttribute("Driving", true)
			task.wait(if k == 0 then 8 else 3)
			hideGuis()
			print("SURFSHOT", "ride" .. k .. "-night")
			task.wait(4)
		end
		player:SetAttribute("Driving", nil)
		car:Destroy()
	end)
	if not ok then
		print("SURFRIDE skipped:", err)
	end
	print("SURFRUN done")
end)
