-- Does the game slow down the longer it runs? Only in a measuring build (tools/perf/labbuild.py
-- <copy> soak). Starts by itself: a line starting SOAKLAB every 15 seconds with the frame rate, the
-- slowest frame and how many of everything there is, so whatever grows with a falling frame rate shows.
-- Ten minutes in one place come first (five as a new player, five with the tutorial skipped), then the
-- Hub, the own town again, and a Velora street with and without a guide line. The last is "SOAKLAB DONE".
-- `front` is false for any stretch the window spent in the background: Studio slows it to 15 there,
-- so those lines say nothing about the game.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local player = Players.LocalPlayer
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")

local EVERY = 15
local began = os.clock()
local out: { any } = {}
local function say(row: any)
	row.t = math.floor(os.clock() - began)
	table.insert(out, row)
	print("SOAKLAB " .. HttpService:JSONEncode(row))
end

local front, wasBack = true, false
UserInputService.WindowFocused:Connect(function()
	front = true
end)
UserInputService.WindowFocusReleased:Connect(function()
	front, wasBack = false, true
end)

local gaps: { number } = {}
local last = os.clock()
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	table.insert(gaps, t - last)
	last = t
end)
local function stat(n: string): number
	local ok, v = pcall(function()
		return (Stats :: any)[n]
	end)
	return if ok and type(v) == "number" then math.floor(v * 100000 + 0.5) / 100 else -1
end
local function count(): any
	local n = { all = 0, parts = 0, loose = 0, emitters = 0, lights = 0, sounds = 0, gui = 0, tracks = 0 }
	for _, d in workspace:GetDescendants() do
		n.all += 1
		if d:IsA("BasePart") then
			n.parts += 1
			if not d.Anchored then
				n.loose += 1
			end
		elseif d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") then
			if (d :: any).Enabled then
				n.emitters += 1
			end
		elseif d:IsA("Light") and d.Enabled then
			n.lights += 1
		elseif d:IsA("Animator") then
			n.tracks += #d:GetPlayingAnimationTracks()
		end
	end
	for _, home in { workspace, game:GetService("SoundService"), player.PlayerGui } :: { Instance } do
		for _, d in home:GetDescendants() do
			if d:IsA("Sound") and d.IsPlaying then
				n.sounds += 1
			end
		end
	end
	n.gui = #player.PlayerGui:GetDescendants()
	return n
end

local store
-- Watches one place for `secs`.
local function watch(place: string, secs: number)
	for _ = 1, math.max(1, math.floor(secs / EVERY)) do
		table.clear(gaps)
		wasBack = not front
		task.wait(EVERY)
		local g = table.clone(gaps)
		table.sort(g)
		local sum = 0
		for _, x in g do
			sum += x
		end
		-- (Counted after the frames are taken: the count is a hitch of its own.)
		local ok, n = pcall(count)
		say({
			place = place,
			front = not wasBack,
			fps = math.floor(#g / math.max(sum, 0.001) * 10 + 0.5) / 10,
			mid = math.floor(g[math.ceil(#g / 2)] * 10000 + 0.5) / 10,
			slow = math.floor(g[math.ceil(#g * 0.95)] * 10000 + 0.5) / 10,
			worst = math.floor(g[#g] * 10000 + 0.5) / 10,
			beat = stat("HeartbeatTime"),
			cpu = stat("RenderCPUFrameTime"),
			gpu = stat("RenderGPUFrameTime"),
			draws = math.floor(stat("SceneDrawcallCount") / 1000),
			lua = math.floor(gcinfo() / 1024),
			mem = math.floor(Stats:GetTotalMemoryUsageMb()),
			step = store.useGame.getState().tutorial,
			n = if ok then n else tostring(n),
		})
	end
end

-- (Anyone at this computer sees what it is.)
do
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoakLab"
	gui.DisplayOrder = 1000
	gui.ResetOnSpawn = false
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = UDim2.new(0.5, 0, 0, 4)
	l.Size = UDim2.fromOffset(420, 30)
	l.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
	l.TextColor3 = Color3.new(1, 1, 1)
	l.Font = Enum.Font.GothamBold
	l.TextSize = 18
	l.Text = "TEST BUILD: frame rate check"
	l.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
end

-- How much of Velora's ground is in, and what stands under nine points of the screen.
local function metro(when: string)
	local n = { Street = 0, Deck = 0, all = 0 }
	local folder = workspace:FindFirstChild("Metro")
	for _, d in if folder then folder:GetChildren() else {} do
		n.all += 1
		if d.Name == "Street" or d.Name == "Deck" then
			(n :: any)[d.Name] += 1
		end
	end
	local cam = workspace.CurrentCamera
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.FilterDescendantsInstances = if player.Character then { player.Character } else {}
	local seen = {}
	for _, fy in { 0.6, 0.75, 0.9 } do
		for _, fx in { 0.2, 0.5, 0.8 } do
			local ray = cam:ViewportPointToRay(cam.ViewportSize.X * fx, cam.ViewportSize.Y * fy)
			local hit = workspace:Raycast(ray.Origin, ray.Direction * 1500, p)
			table.insert(seen, if hit then `{hit.Instance.Name}/{hit.Material.Name}` else "nothing")
		end
	end
	local c = cam.CFrame.Position
	say({ name = when, metro = n, seen = seen, cam = { math.floor(c.X), math.floor(c.Y), math.floor(c.Z) } })
end

local function run()
	repeat
		task.wait(1)
	until player:GetAttribute("CoverLifted") == true
	local view = workspace.CurrentCamera.ViewportSize
	say({ name = "started", screen = { view.X, view.Y } })
	metro("just in")
	task.delay(10, metro, "ten seconds in")
	store = require(Shared:WaitForChild("Game"):WaitForChild("store")) :: any
	local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
	local TownCamera = require(Client:WaitForChild("TownCamera")) :: any
	local Remote = require(Client:WaitForChild("Remote")) :: any
	local CityGps = require(Client:WaitForChild("CityGps")) :: any
	local Rules = require(Shared:WaitForChild("Tutorial")) :: any
	watch("town, new player", 300)
	for _ = 1, 3 do
		pcall(Remote.act, "skipTutorial", Rules.PICK_STEP)
		task.wait(1)
	end
	pcall(Remote.act, "setTutorial", 99)
	watch("town, tutorial skipped", 300)
	say({ name = "TEN MINUTES DONE" })

	local keep: RBXScriptConnection? = nil
	local function stand(at: Vector3, look: Vector3)
		if keep then
			keep:Disconnect()
		end
		TownCamera.setWalking(true, true)
		local character = player.Character or player.CharacterAdded:Wait()
		local root = character:WaitForChild("HumanoidRootPart") :: BasePart
		local spot = CFrame.lookAt(at, Vector3.new(look.X, at.Y, look.Z))
		keep = RunService.PreSimulation:Connect(function()
			character:PivotTo(spot)
			root.AssemblyLinearVelocity = Vector3.zero
		end)
		pcall(function()
			player:RequestStreamAroundAsync(at, 8)
		end)
		task.wait(20)
	end
	stand(Vector3.new(0, 6, 134), Vector3.new(0, 6, 0))
	watch("Hub", 120)
	if keep then
		keep:Disconnect()
	end
	TownCamera.setWalking(false)
	task.wait(10)
	watch("town again", 60)
	-- A real warp, as the map's own button does it: what's in front of the camera, twice a second.
	TownCamera.setWalking(true, true)
	task.wait(4)
	metro("before the warp")
	local asked = os.clock()
	local okWarp, res = Remote.social("place", "meridian")
	say({ name = "warp", ok = okWarp, res = tostring(res), took = math.floor((os.clock() - asked) * 10) / 10 })
	for i = 1, 40 do
		if i <= 20 or i % 4 == 0 then
			metro("after the warp")
		end
		task.wait(0.5)
	end
	watch("Velora, warped in", 45)
	stand(Vector3.new(-7397, 28, -7920), Vector3.new(-7471, 28, -8014))
	watch("Velora street", 60)
	local on = false
	for _, p in (require(Shared:WaitForChild("CityRoute")) :: any).places() do
		on = CityGps.set(p.id)
		if on then
			break
		end
	end
	say({ name = "guide line", on = on, seen = CityGps.visible() })
	watch("Velora street, guide line", 60)
	CityGps.set(nil)
	watch("Velora street, line off again", 45)
end

task.spawn(function()
	local ok, err = pcall(run)
	if not ok then
		say({ name = "ERROR", err = tostring(err) })
	end
	workspace:SetAttribute("SoakLabOut", HttpService:JSONEncode(out))
	print("SOAKLAB DONE")
end)
