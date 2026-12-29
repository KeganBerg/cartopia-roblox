--!nocheck
-- The surfaces' Studio check, on the player's screen (tools/studio/surfacebuild.py). It runs by
-- itself once the town is in: Velora, the wall, then 1955, each view off and on, holding still for a
-- few seconds after it prints SURFSHOT <name>, and last the speed in 1955 (Studio's own is no guide in
-- the first seven minutes). Setting SfStop stops it. To look by hand, set these on the player:
--   SfOn    false : every part back on Roblox's stock materials; true : the game's surfaces again
--   SfRate  seconds : off and on in turn, three times each, that long a go; prints for each the
--           frame rate, the CPU's and graphics card's own time for a frame, the memory pictures
--           take, and whether the window was in front (Studio slows one that isn't)
--   SfSee   "i,j" : stands at Velora's crossing of its i-th and j-th streets and looks along the
--           shopfronts to the next one (add ",down" to look at the ground instead); "" gives the
--           camera back. Leave 1955 first.
--   SfWall  true : a wall high in the air, looked at square on: every surface on one colour, Roblox's
--           own material above and the game's below, and prints where each square is on the screen,
--           to compare how dark they are (`shade` in tools/surfaces/build.mjs); false clears it
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local player = game:GetService("Players").LocalPlayer

-- (Kegan may see the window: it says what it is.)
local tag = Instance.new("ScreenGui")
tag.Name, tag.DisplayOrder, tag.IgnoreGuiInset, tag.ResetOnSpawn = "TestBuild", 9999, true, false
local words = Instance.new("TextLabel")
words.Text, words.TextSize, words.Font = "TEST BUILD", 14, Enum.Font.GothamBold
words.TextColor3, words.BackgroundColor3 = Color3.new(1, 1, 1), Color3.fromRGB(200, 30, 40)
words.AnchorPoint, words.Position, words.Size = Vector2.new(0, 0.5), UDim2.new(0, 0, 0.6, 0), UDim2.fromOffset(110, 18)
words.Parent = tag
tag.Parent = player:WaitForChild("PlayerGui")

local UserInputService = game:GetService("UserInputService")
local front = "unknown"
UserInputService.WindowFocused:Connect(function()
	front = "front"
end)
UserInputService.WindowFocusReleased:Connect(function()
	front = "behind"
end)

local on = true
local wore = {} -- (not a weak table: it would forget them)
local function off(d)
	if d:IsA("BasePart") and string.sub(d.MaterialVariant, 1, 4) == "Surf" then
		wore[d] = d.MaterialVariant
		d.MaterialVariant = ""
	end
end
player:GetAttributeChangedSignal("SfOn"):Connect(function()
	on = player:GetAttribute("SfOn") ~= false
	if on then
		for d, v in wore do
			d.MaterialVariant = v
		end
		table.clear(wore)
	else
		for _, d in workspace:GetDescendants() do
			off(d)
		end
	end
	print("SURF", if on then "on" else "off")
end)
workspace.DescendantAdded:Connect(function(d)
	if not on then
		task.defer(off, d)
	end
end)

local function read(name)
	local ok, v = pcall(function()
		return (Stats :: any)[name]
	end)
	return if ok and type(v) == "number" then v else -1
end

local function rate(long)
	local times, cpu, gpu, from = {}, 0, 0, os.clock()
	while os.clock() - from < long do
		table.insert(times, RunService.RenderStepped:Wait())
		cpu += read("RenderCPUFrameTime")
		gpu += read("RenderGPUFrameTime")
	end
	table.sort(times)
	local sum = 0
	for _, t in times do
		sum += t
	end
	local n = #times
	print(string.format("SURFRATE %s: %.1f fps, slowest 1%% %.1f ms, draw cpu %.2f gpu %.2f, calls %d, pictures %.0f MB, window %s", if on then "on" else "off", n / sum, times[math.max(1, math.floor(n * 0.99))] * 1000, cpu / n, gpu / n, read("SceneDrawcallCount"), Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.GraphicsTexture), front))
end

player:GetAttributeChangedSignal("SfRate"):Connect(function()
	local long = tonumber(player:GetAttribute("SfRate"))
	if not long then
		return
	end
	player:SetAttribute("SfRate", nil)
	for _ = 1, 3 do
		for _, want in { false, true } do
			player:SetAttribute("SfOn", want)
			task.wait(3)
			rate(long)
		end
	end
	local worn, all = 0, 0
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") then
			all += 1
			if string.sub(d.MaterialVariant, 1, 4) == "Surf" then
				worn += 1
			end
		end
	end
	print("SURFRATE done:", worn, "of", all, "parts wear a surface")
end)

local Metro = require(game:GetService("ReplicatedStorage").Shared.Metro)
local seeing: CFrame? = nil
player:GetAttributeChangedSignal("SfSee"):Connect(function()
	local asked = player:GetAttribute("SfSee") or ""
	local i, j, down = string.match(asked, "^(%d+),(%d+),?(%a*)")
	local u, v = Metro.U_LINES[tonumber(i) or 0], Metro.V_LINES[tonumber(j) or 0]
	local v2 = Metro.V_LINES[(tonumber(j) or 0) + 1]
	seeing = nil
	if not (u and v and v2) then
		return
	end
	local x, z = Metro.toWorld(u + 4, v + 40)
	local tx, tz = Metro.toWorld(u + 30, v2)
	local eye = Vector3.new(x, Metro.Y + 7, z)
	local to = Vector3.new(tx, Metro.Y + 9, tz)
	if down == "down" then
		to = eye + (to - eye).Unit * 14 - Vector3.new(0, 7, 0)
	end
	-- (Behind the camera, on the ground.)
	local back = Vector3.new(eye.X - to.X, 0, eye.Z - to.Z).Unit * 10
	game:GetService("ReplicatedStorage"):WaitForChild("SfAsk"):FireServer("SfPut", CFrame.new(eye.X + back.X, Metro.Y + 4, eye.Z + back.Z))
	seeing = CFrame.lookAt(eye, to)
	print("SURF see", asked, eye)
end)
RunService:BindToRenderStep("SfSee", 5001, function()
	local cam = workspace.CurrentCamera
	if seeing and cam then
		cam.CFrame = seeing
		cam.Focus = seeing * CFrame.new(0, 0, -20)
	end
end)

local wall = Instance.new("Folder")
wall.Name = "SfWall"
wall.Parent = workspace
player:GetAttributeChangedSignal("SfWall"):Connect(function()
	wall:ClearAllChildren()
	seeing = nil
	if not player:GetAttribute("SfWall") then
		return
	end
	local root = workspace.CurrentCamera.CFrame.Position
	local at = CFrame.new(root.X, root.Y + 300, root.Z)
	local all = {}
	for _, v in game:GetService("MaterialService"):GetChildren() do
		if v:IsA("MaterialVariant") and string.sub(v.Name, 1, 4) == "Surf" then
			table.insert(all, v)
		end
	end
	table.sort(all, function(a, b)
		return a.Name < b.Name
	end)
	local squares = {}
	for i, v in all do
		for row, name in { "", v.Name } do
			local p = Instance.new("Part")
			p.Anchored, p.CanCollide, p.CastShadow = true, false, false
			p.Size, p.Color = Vector3.new(9, 9, 1), Color3.fromRGB(170, 150, 130)
			p.Material, p.MaterialVariant = v.BaseMaterial, name
			p.CFrame = at * CFrame.new((i - (#all + 1) / 2) * 10, if row == 1 then 5 else -5, 0)
			p.Parent = wall
			table.insert(squares, { v.Name, if row == 1 then "stock" else "ours", p })
		end
	end
	local cam = workspace.CurrentCamera
	local wide = 2 * math.tan(math.rad(cam.FieldOfView) / 2) * cam.ViewportSize.X / cam.ViewportSize.Y
	seeing = CFrame.lookAt(at * Vector3.new(0, 0, (#all * 10 + 4) / wide), at.Position)
	task.wait(1)
	for _, q in squares do
		local a = cam:WorldToViewportPoint(q[3].CFrame * Vector3.new(-3.5, 3.5, 0.5))
		local b = cam:WorldToViewportPoint(q[3].CFrame * Vector3.new(3.5, -3.5, 0.5))
		print(string.format("SURFWALL %s %s x %d to %d, y %d to %d", q[1], q[2], a.X, b.X, a.Y, b.Y))
	end
	print("SURFWALL done, view", cam.ViewportSize)
end)

-- The run by itself.
local HOLD, SETTLE = 6, 420
local gui = player:WaitForChild("PlayerGui")
local function set(name, value)
	if player:GetAttribute(name) == value then
		player:SetAttribute(name, nil)
		task.wait()
	end
	player:SetAttribute(name, value)
end
local function clear()
	for _, g in gui:GetChildren() do
		if g:IsA("ScreenGui") and g ~= tag then
			g.Enabled = false
		end
	end
end
task.spawn(function()
	local ask = game:GetService("ReplicatedStorage"):WaitForChild("SfAsk", 30)
	local start = os.clock()
	while not (player.Character and player.Character.PrimaryPart) and os.clock() - start < 90 do
		task.wait(1)
	end
	task.wait(25)
	local function stopped()
		return player:GetAttribute("SfStop") == true
	end
	local function shot(name)
		clear()
		print("SURFSHOT", name)
		task.wait(HOLD)
	end
	local function pair(name)
		for _, want in { false, true } do
			if stopped() then
				return
			end
			set("SfOn", want)
			task.wait(2)
			shot(name .. if want then "-on" else "-off")
		end
	end
	print("SURFRUN velora")
	for i, see in { "7,4", "7,4,down", "12,5", "4,6" } do
		set("SfSee", see)
		task.wait(12)
		pair("velora" .. i)
	end
	set("SfWall", true)
	task.wait(8)
	shot("wall")
	set("SfWall", false)
	print("SURFRUN 1955")
	ask:FireServer("PtIn", true)
	task.wait(25)
	ask:FireServer("PtAt", "-79,-8")
	task.wait(10)
	for _, v in { { "shop1", "-79,-8,5.5 -90.5,-30,7.2" }, { "shop2", "-86,-16,5.5 -118,-21,7.5" }, { "street", "0,0,8 60,0,8" }, { "bricks", "-90,-24,6 -90.5,-30,7.2" } } do
		set("PtCam", v[2])
		task.wait(3)
		pair(v[1])
	end
	set("PtCam", "-79,-8,5.5 -118,-21,7.5")
	while os.clock() - start < SETTLE and not stopped() do
		task.wait(1)
	end
	clear()
	print("SURFRUN speed")
	set("SfRate", 8)
	task.wait(72)
	print("SURFRUN done")
end)
