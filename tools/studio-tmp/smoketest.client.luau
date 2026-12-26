-- Drift smoke Studio check (thread "Add thick volumetric drift smoke", PR 943). Run in the CLIENT
-- context of a Play test (not the server), e.g. through the Studio MCP's run-code tool.
-- Fake drifting cars are anchored invisible parts moved round circles; DriftFx draws their smoke
-- exactly as it draws other players' drifts. The camera can ride behind one of them.
--
-- Settings (edit before running):
local CARS = 1 -- how many fake drifting cars (use 4 for the frame-rate check)
local VIEW = "behind" -- "behind" (chase camera 0.9 s behind car 1, like a player following it),
-- "side" (standing 45 studs off the circle) or "far" (150 studs off: the full cloud)
local LAG = 0.9 -- seconds the "behind" view trails the car: try 0.5 (close), 0.9 and 1.5 (far)
local SECONDS = 20

if workspace:GetAttribute("DetailTest") == nil then
	workspace:SetAttribute("DetailTest", "high") -- a laptop's own setting can quietly pick the light version
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local client = Players.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("Client")
local DriftFx = require(client:WaitForChild("DriftFx"))

-- Self-contained: its own asphalt pad far from everything, so it works even if the town or the
-- game's server never loaded (no DataStores needed).
local centre = Vector3.new(30000, 500, 30000)
local pad = Instance.new("Part")
pad.Name = "SmokeTestPad"
pad.Anchored = true
pad.Size = Vector3.new(400, 2, 400)
pad.CFrame = CFrame.new(centre - Vector3.new(0, 1, 0))
pad.Material = Enum.Material.Asphalt
pad.Color = Color3.fromHex("#4a4d52")
pad.Parent = workspace
for k = -4, 4 do
	local l = Instance.new("Part")
	l.Anchored, l.CanCollide = true, false
	l.Size = Vector3.new(0.6, 0.05, 400)
	l.CFrame = CFrame.new(centre + Vector3.new(k * 40, 0.03, 0))
	l.Color = Color3.fromHex("#d8d8d0")
	l.Material = Enum.Material.SmoothPlastic
	l.Parent = pad
end
local R, SPEED, SLIP = 46, 44, math.rad(34)

local roots = {}
for i = 1, CARS do
	local p = Instance.new("Part")
	p.Name = "SmokeTestCar" .. i
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Size = Vector3.new(8, 4, 17)
	p.Color = Color3.fromHex(i == 1 and "#d2283a" or "#2a7de1")
	p.Transparency = 0
	p.Parent = workspace
	roots[i] = p
end

local function pose(i: number, t: number): (CFrame, Vector3)
	local a = t * SPEED / R + (i - 1) * (math.pi * 2 / CARS)
	local c = centre + Vector3.new((i - 1) * 0, 0, 0)
	local pos = c + Vector3.new(math.cos(a) * R, 3.2, math.sin(a) * R)
	local travel = Vector3.new(-math.sin(a), 0, math.cos(a))
	local nose = (CFrame.fromAxisAngle(Vector3.yAxis, SLIP) * CFrame.new(Vector3.zero, travel)).LookVector
	-- Avatar-root convention: the root looks along the nose (-Z forward).
	return CFrame.lookAt(pos, pos + nose), travel
end

local cam = workspace.CurrentCamera
local t0 = os.clock()
local frames, worst = 0, 0
local reported = false
-- Last of all, so the game's own cameras can't take the view back.
Players.LocalPlayer:SetAttribute("NeedsPlot", false)
RunService:BindToRenderStep("SmokeTest", Enum.RenderPriority.Last.Value, function(dt)
	local t = os.clock() - t0
	frames += 1
	if t > 3 then
		worst = math.max(worst, dt)
	end
	cam.CameraType = Enum.CameraType.Scriptable
	if VIEW == "behind" then
		local cf, travel = pose(1, t - LAG)
		local at = cf.Position
		cam.CFrame = CFrame.lookAt(at - travel * 32 + Vector3.new(0, 12, 0), at + travel * 10 + Vector3.new(0, 3, 0))
		cam.FieldOfView = 79
	elseif VIEW == "side" or VIEW == "far" then
		local d = if VIEW == "far" then 150 else 45
		local cf = pose(1, t)
		local out = (cf.Position - centre) * Vector3.new(1, 0, 1)
		cam.CFrame = CFrame.lookAt(centre + out.Unit * (R + d) + Vector3.new(0, 7, 0), cf.Position)
		cam.FieldOfView = 60
	end
	cam.Focus = CFrame.new(roots[1].Position)
	-- (After the camera is placed: DriftFx picks the see-through smoke by how near the camera is.)
	for i, p in roots do
		local cf = pose(i, t)
		p.CFrame = cf
		DriftFx.other("smoketest" .. i, p, SLIP)
	end
	if not reported and t > 3 then
		reported = true
		local n, live = 0, 0
		local f = workspace:FindFirstChild("DriftMarks")
		for _, d in (f and f:GetDescendants() or {}) do
			if d:IsA("ParticleEmitter") then
				n += 1
				if d.Rate > 0 then
					live += 1
				end
			end
		end
		print(string.format("SMOKETEST check: %d smoke emitters, %d emitting (want > 0), camera to car %.0f studs. Near the camera (under 110) want 4 emitting per car on high; 5 means the thick kind", n, live, (cam.CFrame.Position - roots[1].Position).Magnitude))
	end
	if t > SECONDS then
		RunService:UnbindFromRenderStep("SmokeTest")
		for i, p in roots do
			DriftFx.drop("smoketest" .. i)
			p:Destroy()
		end
		pad:Destroy()
		cam.CameraType = Enum.CameraType.Custom
		print(string.format("SMOKETEST %d cars, view %s: avg %.1f fps, worst frame %.1f ms", CARS, VIEW, frames / t, worst * 1000))
	end
end)
