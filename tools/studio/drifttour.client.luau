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
	-- (The world's own walls and roofs that cross the pad: the car drives through them.)
	for _, w in workspace:GetPartBoundsInBox(pad.CFrame * CFrame.new(0, 60, 0), Vector3.new(pad.Size.X, 118, pad.Size.Z)) do
		if w.CanCollide and w.Name ~= "DriftPad" and not (player.Character and w:IsDescendantOf(player.Character)) then
			w.CanCollide = false
		end
	end
	local ok = put:InvokeServer(CFrame.new(top) * CFrame.new(-60, 0, 120), true, model)
	TownCamera.setWalking(true)
	local t0 = os.clock()
	while not CarDrive.isActive() and os.clock() - t0 < 8 do
		task.wait(0.1)
	end
	if not CarDrive.isActive() then
		print(string.format("DRIFT not driving: Driving %s, walking %s, paused %s, car %s", tostring(player:GetAttribute("Driving")), tostring(TownCamera.isWalking()), tostring(TownCamera.isPaused()), tostring(player.Character:FindFirstChild("Car") ~= nil)))
	end
	return ok
end
-- Nothing over the picture: a new player's cards and the whole HUD stay off, and none holds the camera.
task.spawn(function()
	while true do
		for _, g in player.PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") and g ~= gui and g.Enabled and g.Name ~= "Loading" then
				g.Enabled = false
			end
		end
		if TownCamera.isPaused() then
			TownCamera.setPaused(false)
		end
		task.wait(0.5)
	end
end)
-- Gets up to speed and drifts: right, or left with `side` -1.
local function slide(side)
	want = Vector3.new(0, 0, -1)
	-- (The body has to be going as fast as the car says, or CarDrive takes it for a wall.)
	local body = player.Character.HumanoidRootPart
	local t0 = os.clock()
	repeat
		body.AssemblyLinearVelocity = body.CFrame.LookVector * 58
		CarDrive.setSpeed(58)
		task.wait()
	until os.clock() - t0 > 0.4
	print(string.format("DRIFT away at %.0f studs a second", CarDrive.speed()))
	want = Vector3.new(0.62 * side, 0, -1)
	hold(true)
	-- (Getting in through the door takes a moment: the clock starts once the car really slides.)
	local t1 = os.clock()
	while not (CarDrive.drifting() and math.abs(CarDrive.slip()) > math.rad(10)) and os.clock() - t1 < 10 do
		if CarDrive.speed() < 30 then
			body.AssemblyLinearVelocity = body.CFrame.LookVector * 58
			CarDrive.setSpeed(58)
		end
		task.wait()
	end
	print(string.format("DRIFT sliding after %.1f s, slip %.0f deg", os.clock() - t1, math.deg(CarDrive.slip())))
end
local function root()
	return player.Character.HumanoidRootPart
end
local LOOK_ONLY = false -- (driftbuild.py <copy> look: the pictures without the timing)
local TIME_ONLY = false -- (driftbuild.py <copy> time: the timing without the pictures)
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
	task.wait(1.5)
	view = VIEWS[viewName] or nil
	slide(side)
	local t0 = os.clock()
	while os.clock() - t0 < (secs or 4) do
		at(string.format("%s, %s, held %.1f s", name, viewName, os.clock() - t0))
		task.wait(0.1)
	end
	local n = 0
	local marks = workspace:FindFirstChild("DriftMarks")
	for _, e in if marks then marks:GetDescendants() else {} do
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
-- Frames while drifting for `secs`, `others` more cars drifting; off: nil for the whole look, or what's left out
-- ("all", "smoke" or "marks").
local function measure(off, others, secs)
	local shared: any = _G
	shared.DriftOff = off -- (driftbuild.py; "all": no particles, marks, light or their sums)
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
		if t > 2.5 then
			n += 1
			worst = math.max(worst, dt)
			slow += if dt > 0.025 then 1 else 0
			gpu += stat("RenderGPUFrameTime")
			cpu += stat("RenderCPUFrameTime")
		end
	end
	local f = workspace:FindFirstChild("DriftMarks")
	print(string.format("DRIFT frames effects %s, %d other cars, %s: %.1f fps, worst %.1f ms, %d over 25 ms, graphics %.2f ms, cpu %.2f ms; %d things in the folder, own car %.0f studs from the others", if off == nil then "ON" elseif off == "all" then "OFF" else "without " .. off, others, tostring(workspace:GetAttribute("DetailTest")), n / secs, worst * 1000, slow, gpu / n * 1000, cpu / n * 1000, if f then #f:GetDescendants() else 0, (root().Position - mid - Vector3.new(-40, 0, 40)).Magnitude))
	for i, p in fakes do
		DriftFx.drop("fake" .. i)
		p:Destroy()
	end
	hold(false)
	shared.DriftOff = nil
	task.wait(5) -- (the last marks fade)
end

task.spawn(function()
	repeat
		task.wait(1)
	until player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	while player:GetAttribute("TownReady") ~= true or player.PlayerGui:FindFirstChild("Loading") do
		if os.clock() - began > 150 then
			print("DRIFT the loading screen is still up")
			break
		end
		task.wait(1)
	end
	task.wait(8)
	local controls = TownCamera.controls()
	usual = controls.GetMoveVector
	controls.GetMoveVector = function()
		return want
	end
	print("DRIFT start", place("miata"))
	task.wait(8)
	for _, v in if TIME_ONLY then {} else { "chase", "side", "tyre", "front", "behind" } do
		show("day", "miata", v, 1)
	end
	if not TIME_ONLY then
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
	end
	print("DRIFT pictures done")
	measure(nil, 3, 6)
	if LOOK_ONLY then
		print("DRIFTEND")
		return
	end
	-- (Studio runs slow for its first minutes whatever is on screen.)
	while os.clock() - began < 7 * 60 do
		at("waiting for Studio to settle")
		task.wait(1)
	end
	for _, detail in { "high", "phone" } do
		workspace:SetAttribute("DetailTest", detail)
		task.wait(3)
		for _, others in if TIME_ONLY then { if detail == "phone" then 2 else 4 } else { 0, if detail == "phone" then 2 else 4 } do
			for round = 1, if TIME_ONLY and detail == "phone" then 1 else 3 do
				for _, off in if TIME_ONLY and detail == "high" then { "all", "", "smoke", "marks" } else { "all", "" } do
					at(string.format("timing, left out: %s, %d other cars, %s", if off == "" then "nothing" else off, others, detail))
					measure(if off == "" then nil else off, others, 8)
				end
			end
		end
	end
	controls.GetMoveVector = usual
	at("done")
	print("DRIFTEND")
end)
print("DRIFT client ready")
