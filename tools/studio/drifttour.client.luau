--!nocheck
-- The drift look's Studio check, on the player's screen (see driftbuild.py). It runs by itself: the car
-- drifts round a pad and is shown from the chase camera, the side and close behind the tyre, by day and by
-- night, with phone detail and with Reduce motion; then, once Studio has settled, it times the frames with
-- the drift's effects drawn and left out. Everything it prints starts with DRIFT; MoAt says what's on screen.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Stats = game:GetService("Stats")
local player = game:GetService("Players").LocalPlayer
local began = os.clock()
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local CarDrive = require(Client:WaitForChild("CarDrive"))
local DriftFx = require(Client:WaitForChild("DriftFx"))
local TownCamera = require(Client:WaitForChild("TownCamera"))
local put = RS:WaitForChild("MoPut")
local pad = RS:WaitForChild("DriftPad")
workspace:SetAttribute("DetailTest", "high")

local gui = Instance.new("ScreenGui")
gui.Name, gui.DisplayOrder, gui.ResetOnSpawn = "TestBuild", 9999, false
local label = Instance.new("TextLabel")
label.AnchorPoint, label.Position, label.Size = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -8), UDim2.fromOffset(620, 34)
label.BackgroundColor3, label.TextColor3 = Color3.fromHex("#b3261e"), Color3.new(1, 1, 1)
label.Font, label.TextSize = Enum.Font.GothamBold, 20
label.Parent = gui
gui.Parent = player:WaitForChild("PlayerGui", 30)
local function at(s)
	player:SetAttribute("MoAt", s)
	label.Text = "TEST BUILD: " .. s
end
at("waiting")

local view = nil
RunService:BindToRenderStep("MoCam", 5000, function()
	local cf = view and view()
	if cf then
		workspace.CurrentCamera.CFrame = cf
		workspace.CurrentCamera.Focus = cf * CFrame.new(0, 0, -15)
	end
end)

local usual, want = nil, Vector3.zero
local function hold(on)
	(_G :: any).DriftTour = on
end
local function place(model)
	hold(false)
	want = Vector3.zero
	local top = pad.Position + Vector3.new(0, pad.Size.Y / 2 + 4, 0)
	return put:InvokeServer(CFrame.new(top) * CFrame.new(-60, 0, 120), true, model)
end
-- Gets up to speed and drifts: right, or left with `side` -1.
local function slide(side)
	want = Vector3.new(0, 0, -1)
	CarDrive.setSpeed(62)
	task.wait(0.3)
	want = Vector3.new(0.62 * side, 0, -1)
	hold(true)
end
local function root()
	return player.Character.HumanoidRootPart
end
local VIEWS = {
	chase = false,
	side = function()
		local cf = root().CFrame
		return CFrame.lookAt(cf * Vector3.new(-17, 4, 9), cf * Vector3.new(0, 0, 3))
	end,
	tyre = function()
		local cf = root().CFrame
		return CFrame.lookAt(cf * Vector3.new(-9, 1.5, 11), cf * Vector3.new(-1, -1.5, 3))
	end,
	front = function()
		local cf = root().CFrame
		return CFrame.lookAt(cf * Vector3.new(-9, 2.5, -13), cf * Vector3.new(0, -1, 0))
	end,
	-- A player following through the smoke.
	behind = function()
		local cf = root().CFrame
		local v = root().AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		local go = if v.Magnitude > 5 then v.Unit else cf.LookVector
		return CFrame.lookAt(cf.Position - go * 42 + Vector3.new(0, 6, 0), cf.Position)
	end,
}
local function show(name, model, viewName, side, secs)
	place(model)
	task.wait(2.5)
	view = VIEWS[viewName] or nil
	slide(side)
	local t0 = os.clock()
	while os.clock() - t0 < (secs or 4) do
		at(string.format("%s, %s, held %.1f s", name, viewName, os.clock() - t0))
		task.wait(0.1)
	end
	local n = 0
	for _, e in workspace.DriftMarks:GetDescendants() do
		if e:IsA("ParticleEmitter") and e.Rate > 0 then
			n += 1
		end
	end
	print(string.format("DRIFT %s %s: slip %.0f deg, %.0f studs a second, %d emitters going", name, viewName, math.deg(CarDrive.slip()), CarDrive.speed(), n))
	hold(false)
	at(name .. ", let go")
	task.wait(1.2)
	view = nil
end

local function stat(n)
	local ok, v = pcall(function()
		return Stats[n]
	end)
	return if ok and type(v) == "number" then v else 0
end
-- Frames while drifting for `secs`, the drift's particles and lights drawn or not, `others` more cars drifting.
local function measure(on, others, secs)
	place("miata")
	task.wait(2)
	slide(1)
	local fakes = {}
	for i = 1, others do
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Size = Vector3.new(5.4, 3, 11)
		p.Color = Color3.fromHex("#2a7de1")
		p.Parent = workspace
		fakes[i] = p
	end
	local t0, n, worst, gpu, cpu, slow = os.clock(), 0, 0, 0, 0, 0
	local mid = pad.Position + Vector3.new(0, pad.Size.Y / 2 + 1.6, 0)
	while os.clock() - t0 < secs + 2.5 do
		local dt = RunService.RenderStepped:Wait()
		local t = os.clock() - t0
		for i, p in fakes do
			local a = t * 1.2 + i * 2.1
			p.CFrame = CFrame.new(mid + Vector3.new(math.cos(a) * 45 - 40, 0, math.sin(a) * 45 + 40)) * CFrame.Angles(0, math.pi - a - 0.6, 0)
			DriftFx.other("fake" .. i, p, 0.6)
		end
		local f = workspace:FindFirstChild("DriftMarks")
		if f and not on then
			for _, h in f:GetChildren() do
				for _, e in h:GetChildren() do
					if e:IsA("ParticleEmitter") or e:IsA("PointLight") then
						e.Enabled = false
					end
				end
			end
		end
		if t > 2.5 then
			n += 1
			worst = math.max(worst, dt)
			slow += if dt > 0.025 then 1 else 0
			gpu += stat("RenderGPUFrameTime")
			cpu += stat("RenderCPUFrameTime")
		end
	end
	print(string.format("DRIFT frames effects %s, %d other cars, %s: %.1f fps, worst %.1f ms, %d over 25 ms, graphics %.2f ms, cpu %.2f ms", if on then "ON " else "OFF", others, tostring(workspace:GetAttribute("DetailTest")), n / secs, worst * 1000, slow, gpu / n * 1000, cpu / n * 1000))
	for i, p in fakes do
		DriftFx.drop("fake" .. i)
		p:Destroy()
	end
	hold(false)
	local f = workspace:FindFirstChild("DriftMarks")
	if f and not on then
		for _, e in f:GetDescendants() do
			if e:IsA("ParticleEmitter") or e:IsA("PointLight") then
				e.Enabled = true
			end
		end
	end
	task.wait(1)
end

task.spawn(function()
	repeat
		task.wait(1)
	until player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	task.wait(40)
	local controls = TownCamera.controls()
	usual = controls.GetMoveVector
	controls.GetMoveVector = function()
		return want
	end
	print("DRIFT start", place("miata"))
	task.wait(8)
	for _, v in { "chase", "side", "tyre", "front", "behind" } do
		show("day", "miata", v, 1)
	end
	show("day left", "miata", "chase", -1)
	show("day muscle", "muscle", "chase", 1)
	workspace:SetAttribute("DrNight", true)
	task.wait(6)
	for _, v in { "chase", "side", "tyre" } do
		show("night", "miata", v, 1)
	end
	workspace:SetAttribute("DetailTest", "phone")
	task.wait(3)
	show("night phone", "miata", "chase", 1)
	workspace:SetAttribute("DrNight", nil)
	task.wait(6)
	show("day phone", "miata", "chase", 1)
	workspace:SetAttribute("DetailTest", "high")
	player:SetAttribute("ReduceMotion", true)
	show("reduce motion", "miata", "chase", 1)
	player:SetAttribute("ReduceMotion", false)
	print("DRIFT pictures done")
	-- (Studio runs slow for its first minutes whatever is on screen.)
	while os.clock() - began < 7 * 60 do
		at("waiting for Studio to settle")
		task.wait(1)
	end
	for _, detail in { "high", "phone" } do
		workspace:SetAttribute("DetailTest", detail)
		task.wait(3)
		for _, others in { 0, if detail == "phone" then 2 else 4 } do
			for round = 1, 3 do
				for _, on in { false, true } do
					at(string.format("timing, effects %s, %d other cars, %s", if on then "on" else "off", others, detail))
					measure(on, others, 8)
				end
			end
		end
	end
	controls.GetMoveVector = usual
	at("done")
	print("DRIFTEND")
end)
print("DRIFT client ready")
