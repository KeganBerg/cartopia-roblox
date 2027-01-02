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
-- (when: d day, k dusk, n night, w a wet night. The last ones are Velora's, tools/studio/veloratour.)
local VIEWS = {
	{ "timber", -4301.9, 26, -9028.9, -4316, 30, -9043, when = "d" },
	{ "owner", -7672.8, 27.4, -7787.4, -7657.9, 31.4, -7772.6, when = "dn" },
	{ "neon", -4665.9, 26, -9201.9, -4680, 30, -9216, when = "dk" },
	{ "diner", -4575.9, 26, -9295.9, -4590, 30, -9310, when = "dn" },
	{ "granite", -7854.6, 26, -8629.6, -7839, 30, -8614, when = "dn" },
	{ "market", -4986.1, 26, -9297.9, -4972, 30, -9312, when = "d" },
	{ "dock", -9707.9, 26, -6847.9, -9722, 30, -6862, when = "d" },
	{ "pagoda", -5508.1, 26, -9952.1, -5494, 30, -9938, when = "n" },
	{ "modern", -4990.1, 26, -9396.1, -4976, 30, -9382, when = "n" },
	{ "corner", -6092.6, 26, -10456.6, -6111, 30, -10475, when = "dn" },
	{ "highvale", -5582, 13, -5860, -5602, 17, -5860, when = "dn" },
	{ "record", -4987.6, 27, -8736.7, -4948, 32, -8748, when = "dnw" },
	{ "hideout", -5452.3, 27, -10296.4, -5465, 31, -10261, when = "nw" },
	{ "steam", -4676.1, 29, -9175.9, -4669, 32, -9149, when = "d" },
	{ "chalk", -4464.3, 23, -8880.8, -4477, 23, -8885, when = "d" },
	{ "signstreet", -4700.5, 29, -9172.9, -4680, 29, -9216, when = "dnw" },
	{ "highstreet", -5588, 16, -5815, -5602, 16, -5860, when = "dn" },
	{ "tower", -7900, 40, -7800, -8141, 330, -8010, when = "n" },
	{ "street", -7397, 31, -7920, -7480, 60, -8026, when = "d" },
	{ "drivedown", -5887, 31, -9055, -5955, 25, -8982, when = "kn" },
	{ "driveold", -4543, 31, -9323, -4612, 25, -9251, when = "n" },
	{ "drivemarket", -5618, 31, -8786, -5687, 25, -8713, when = "dn" },
	{ "drivefin", -7768, 31, -8786, -7836, 25, -8713, when = "n" },
	{ "walkdown", -5924, 27, -9036, -5967, 26, -8994, when = "n" },
	{ "signal", -5538, 29, -8771, -5604, 23, -8837, when = "nw" },
	{ "signalold", -4729, 29, -9036, -4795, 23, -9102, when = "nw" },
	{ "up1", -8273, 27, -8273, -8132, 251, -8132, when = "d" },
	{ "up2", -8273, 27, -8273, -8415, 251, -8415, when = "d" },
	{ "up3", -8542, 27, -8004, -8407, 221, -8139, when = "d" },
	{ "upclassic", -5671, 60, -8205, -5672, 58, -8165, when = "d" },
	{ "corner1", -5190.6, 51, -8650.3, -5192.7, 79, -8716.1, when = "d" },
	{ "corner2", -7157.3, 51, -8867.1, -7091.6, 79, -8865, when = "d" },
	{ "corner3", -10790.3, 51, -6815.2, -10792.4, 79, -6881, when = "d" },
	{ "corner4", -5519, 51, -8862.1, -5521.2, 79, -8927.9, when = "d" },
	{ "skyline", -7000, 500, -9300, -8300, 400, -8300, when = "d" },
}
local RATE = { signstreet = true, highstreet = true, street = true, drivemarket = true, drivedown = true }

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
-- (A new save opens the Daily Spin over the town as it joins: its room's air keeps the streets' own lights
-- off, client/StreetGlow, and its shop is drawn for nothing. 2027-01-02's first run had it up throughout.)
local function closeMenus()
	local C = player.PlayerScripts.Client
	pcall(function()
		require(C.Hud).close()
	end)
	local DayNight = require(C.DayNight)
	if DayNight.raceFog or DayNight.indoor then
		print("SURFAIR a scene's air was up: cleared", DayNight.raceFog ~= nil, DayNight.indoor ~= nil)
		DayNight.setIndoor(nil)
		DayNight.setRaceFog(nil)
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
	for _, hour in { { "day", 0.1, "d" }, { "dusk", 0.265, "k" }, { "night", 0.52, "n" }, { "wet", 0.52, "w" } } do
		workspace:SetAttribute("SeaPhase", hour[2])
		TownWeather.pin(if hour[1] == "wet" then "clearing" else "clear")
		task.wait(3)
		for _, v in VIEWS do
			if not string.find(v.when, hour[3]) then
				continue
			end
			closeMenus()
			look(v)
			task.wait(7) -- (the letters, lamps and shop insides ease in)
			hideGuis()
			print("SURFSHOT", v[1] .. "-" .. hour[1])
			task.wait(3)
			if RATE[v[1]] then
				local n, from = 0, os.clock()
				while os.clock() - from < 4 do
					RunService.RenderStepped:Wait()
					n += 1
				end
				print(string.format("SURFRATE %s-%s: %.1f fps", v[1], hour[1], n / (os.clock() - from)))
				if v[1] == "signstreet" or v[1] == "highstreet" then
					-- The same view without the signs' pieces, and again with them: what they cost.
					local hidden, CS = {}, game:GetService("CollectionService")
					for _, p in workspace:GetDescendants() do
						if p:IsA("BasePart") and p:GetAttribute("Order") and p.LocalTransparencyModifier == 0 then
							p.LocalTransparencyModifier = 1
							table.insert(hidden, p)
						end
					end
					for _, with in { "without signs", "with signs" } do
						if with == "with signs" then
							for _, p in hidden do
								p.LocalTransparencyModifier = 0
							end
						end
						task.wait(1.5)
						n, from = 0, os.clock()
						while os.clock() - from < 4 do
							RunService.RenderStepped:Wait()
							n += 1
						end
						print(string.format("SURFRATE %s-%s %s: %.1f fps (%d pieces)", v[1], hour[1], with, n / (os.clock() - from), #hidden))
					end
					local C = player.PlayerScripts.Client
					local life = require(C:WaitForChild("SignLife")).state()
					local fade, wet = require(C:WaitForChild("StreetGlow")).now()
					local eye, near, lit = workspace.CurrentCamera.CFrame.Position, 0, 0
					for _, p in CS:GetTagged("SignGlow") do
						if p:IsDescendantOf(workspace) and (p:GetAttribute("GlowAt") - eye).Magnitude < 190 then
							near += 1
							lit += if require(C:WaitForChild("WindowLights")).nightFor(p) then 1 else 0
						end
					end
					print("SURFLIFE", v[1], hour[1], "pools", life.pools, "streaks", life.streaks, "lights", life.lights, "fade", fade, "wet", wet, "signs near", near, "lit", lit)
				end
			end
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
	local own = 0
	for _, m in workspace:GetDescendants() do
		own += if m.Name == "OwnSign" then 1 else 0
	end
	local life = require(player.PlayerScripts.Client:WaitForChild("SignLife")).state()
	print("SURFOWN", own, "SIGNLIFE", life.pools, life.streaks, life.lights)
	print("SURFRUN done")
end)
