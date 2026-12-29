--!nocheck
-- The countryside plants' Studio check, on the player's screen (see naturetour.server.luau). Set on
-- workspace from the CLIENT:
--   NatRun   true : the measuring round. At each spot, at PC and then at phone detail, it waits for the
--            land to settle and prints NATLOG: frames a second, the slowest frames (95th in a hundred,
--            ms), the scene's triangles and draw calls, and the frame's own CPU and GPU time.
--   NatCam   "x,z,up,yaw,pitch" : look from there (up over the ground, yaw and pitch in degrees); ""
--            gives the camera back
--   NatWalk  "foot" or "car" : with NatCam set, your avatar walks (or drives) back and forth through
--            the plants ahead of the camera, to see them lean and the tracks in the snow; "" stops
--   NatShrub true : looks at a shrub near the first spot and walks your avatar back and forth past it;
--            prints NATSHRUB how far it tipped. NatCam "" ends it.
--   NatAB    true : what it all costs, in one session: at each spot and detail, and then driving, it
--            swaps every few seconds between ALL (as the game is), STILL (no swaying, tracks or specks
--            in the air) and BARE (the nature kit's pieces taken away too), and prints NATAB for each.
--            About 6 minutes. Keep the window in front, and only trust it once Play has run 7 minutes.
-- By itself, with nothing set: NatShrub at 100, 220 and 320 seconds into Play, then NatAB at 7 minutes.
-- Every line also goes to Studio's own log file (%LOCALAPPDATA%\Roblox\logs), and NATAUTO says where
-- it's got to. NatAuto false (from the client, before it's due) leaves the rest out.
--   NatStill true : the plants stop moving (client/PlantSway), to see what that costs
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared", 60)
local Land = require(Shared:WaitForChild("Landscape", 30))
local remote = game:GetService("ReplicatedStorage"):WaitForChild("NatGo", 60)

-- (Two open stretches with trees and rocks, and the thickest of the forest.)
local SPOTS = { { -5430, -2500, -43 }, { -3200, 3700, 149 }, { -1400, -3800, -97 } }
local SETTLE, MEASURE = 9, 5

local view = nil
local function look(x, z, up, yaw, pitch)
	local eye = Vector3.new(x, Land.sample(x, z).h + up, z)
	view = CFrame.new(eye) * CFrame.Angles(0, math.rad(yaw) + math.pi, 0) * CFrame.Angles(math.rad(pitch), 0, 0)
end
RunService:BindToRenderStep("NatCam", 5000, function()
	if view then
		local c = workspace.CurrentCamera
		c.CFrame = view
		c.Focus = view * CFrame.new(0, 0, -20)
	end
end)
workspace:GetAttributeChangedSignal("NatCam"):Connect(function()
	local t = {}
	for n in string.gmatch(tostring(workspace:GetAttribute("NatCam") or ""), "-?[%d%.]+") do
		table.insert(t, tonumber(n))
	end
	if #t == 5 then
		remote:FireServer(t[1], t[2] + 14)
		look(table.unpack(t))
	else
		view = nil
	end
end)

-- The plants' own script time, and a switch for it.
local swayMs, swayN = 0, 0
task.spawn(function()
	local module = game:GetService("Players").LocalPlayer.PlayerScripts:FindFirstChild("PlantSway", true)
	if not module then
		return
	end
	local Sway = require(module)
	local step = Sway.step
	Sway.step = function(...)
		if workspace:GetAttribute("NatStill") then
			return
		end
		local t0 = os.clock()
		step(...)
		swayMs += (os.clock() - t0) * 1000
		swayN += 1
	end
end)

-- Every piece of the nature kit as it's made, and the shrubs' own (for NatAB and NatShrub).
local kitParts, shrubs = setmetatable({}, { __mode = "k" }), {}
local player = game:GetService("Players").LocalPlayer
local Client = player:WaitForChild("PlayerScripts", 30):WaitForChild("Client", 30)
local CarDrive = require(Client:WaitForChild("CarDrive", 30))
local Meshes, Sway = require(Client:WaitForChild("AnimalMeshes", 30)), require(Client:WaitForChild("PlantSway", 30))
local Tracks, Air = require(Client:WaitForChild("SnowTracks", 30)), require(Client:WaitForChild("WildAir", 30))
do
	local part, add = Meshes.part, Sway.add
	Meshes.part = function(p, ...)
		local out = table.pack(part(p, ...))
		if string.sub(p.mesh or "", 1, 7) == "nature:" then
			kitParts[out[1]] = true
		end
		return table.unpack(out, 1, out.n)
	end
	Sway.add = function(model, piece, sway, frame)
		if sway.r > 1 and sway.give < 0.2 then
			table.insert(shrubs, { part = piece, r = sway.r, foot = frame * Vector3.new(sway.x, sway.y, sway.z) })
		end
		return add(model, piece, sway, frame)
	end
	for _, at in { { Tracks, "car" }, { Tracks, "walk" }, { Air, "look" } } do
		local was = at[1][at[2]]
		at[1][at[2]] = function(...)
			if not workspace:GetAttribute("NatStill") then
				return was(...)
			end
		end
	end
end
local feel = require(Shared:WaitForChild("CarFeel", 30)).new()
local side = 1
workspace:GetAttributeChangedSignal("NatWalk"):Connect(function()
	local walk = workspace:GetAttribute("NatWalk")
	if view and (walk == "foot" or walk == "car") then
		local at = view * CFrame.new(0, 0, if walk == "car" then -22 else -13)
		remote:FireServer(at.X, at.Z, walk)
	end
end)
RunService.Heartbeat:Connect(function()
	local walk = workspace:GetAttribute("NatWalk")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local human = character and character:FindFirstChildOfClass("Humanoid")
	if not (view and root and human) or (walk ~= "foot" and walk ~= "car") then
		return
	end
	local car = walk == "car"
	local ahead, far = if car then -22 else -13, if car then 40 else 12
	local here = view:PointToObjectSpace(root.Position)
	if here.X * side > far then
		side = -side
	end
	local to = view * Vector3.new(side * (far + 8), 0, ahead)
	local flat = (to - root.Position) * Vector3.new(1, 0, 1)
	if car then
		feel.speed = 32
		CarDrive.carriedAt(feel, flat.Unit)
	else
		human:MoveTo(root.Position + flat)
	end
end)

-- So nobody takes this for the game.
local gui = Instance.new("ScreenGui")
gui.Name, gui.DisplayOrder, gui.ResetOnSpawn = "TestBuild", 9999, false
local label = Instance.new("TextLabel")
label.AnchorPoint, label.Position, label.Size = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -8), UDim2.fromOffset(260, 34)
label.BackgroundColor3, label.TextColor3 = Color3.fromHex("#b3261e"), Color3.new(1, 1, 1)
label.Font, label.TextSize, label.Text = Enum.Font.BuilderSansExtraBold, 22, "TEST BUILD"
label.Parent = gui
gui.Parent = player:WaitForChild("PlayerGui", 30)

local function stat(name)
	local ok, v = pcall(function()
		return Stats[name]
	end)
	return if ok and type(v) == "number" then v else -1
end
local function measure(label)
	local times, tris, calls, cpu, gpu = {}, 0, 0, 0, 0
	swayMs, swayN = 0, 0
	local t0 = os.clock()
	while os.clock() - t0 < MEASURE do
		table.insert(times, RunService.RenderStepped:Wait() * 1000)
		tris = math.max(tris, stat("SceneTriangleCount"))
		calls = math.max(calls, stat("SceneDrawcallCount"))
		cpu += stat("RenderCPUFrameTime")
		gpu += stat("RenderGPUFrameTime")
	end
	local n = #times
	local sum = 0
	for _, t in times do
		sum += t
	end
	table.sort(times)
	print(string.format("NATLOG %s fps=%.0f p95=%.1fms tris=%d calls=%d cpu=%.2f gpu=%.2f sway=%.2fms", label, n * 1000 / sum, times[math.ceil(n * 0.95)], tris, calls, cpu / n, gpu / n, swayMs / math.max(swayN, 1)))
end

local busy = false
workspace:GetAttributeChangedSignal("NatRun"):Connect(function()
	if busy or not workspace:GetAttribute("NatRun") then
		return
	end
	busy = true
	local season = require(Shared.Models.Catalog).SEASON
	local kit = Shared:FindFirstChild("Nature") ~= nil
	for k, s in SPOTS do
		for _, detail in { "high", "phone" } do
			workspace:SetAttribute("DetailTest", detail)
			-- (Away and back, so the cover and the trees are built again for this detail.)
			remote:FireServer(s[1] + 1500, s[2])
			look(s[1] + 1500, s[2], 6, s[3], -8)
			task.wait(2)
			remote:FireServer(s[1], s[2] + 14)
			look(s[1], s[2], 6, s[3], -8)
			task.wait(SETTLE)
			measure(string.format("%s %s spot%d %s", season, if kit then "NEW" else "OLD", k, detail))
			if kit and k == 1 then
				workspace:SetAttribute("NatStill", true)
				measure(string.format("%s STILL spot%d %s", season, k, detail))
				workspace:SetAttribute("NatStill", nil)
			end
		end
	end
	workspace:SetAttribute("DetailTest", nil)
	busy = false
	print("NATLOG done")
end)

workspace:GetAttributeChangedSignal("NatShrub"):Connect(function()
	if not workspace:GetAttribute("NatShrub") then
		return
	end
	local s = SPOTS[1]
	remote:FireServer(s[1], s[2] + 14)
	look(s[1], s[2], 6, s[3], -8)
	task.wait(SETTLE)
	local best, near = nil, math.huge
	for _, b in shrubs do
		local d = (b.foot - Vector3.new(s[1], b.foot.Y, s[2])).Magnitude
		if b.part:IsDescendantOf(workspace) and b.part.Transparency < 1 and d < near then
			best, near = b, d
		end
	end
	if not best then
		print("NATSHRUB none found of", #shrubs)
		return
	end
	-- (The walk runs 13 studs ahead of the camera, just this side of its leaves.)
	local eye = best.foot + Vector3.new(0, 0, 13 + best.r + 0.8)
	look(eye.X, eye.Z, 5.5, 180, -12)
	view = CFrame.new(eye.X, best.foot.Y + 5.5, eye.Z) * CFrame.Angles(math.rad(-12), 0, 0)
	workspace:SetAttribute("NatWalk", "foot")
	local rest, most, t0 = best.part.CFrame, 0, os.clock()
	while os.clock() - t0 < 14 do
		RunService.Heartbeat:Wait()
		most = math.max(most, math.acos(math.clamp(rest.UpVector:Dot(best.part.CFrame.UpVector), -1, 1)))
	end
	workspace:SetAttribute("NatWalk", "")
	print(string.format("NATSHRUB r=%.1f tipped %.1f degrees", best.r, math.deg(most)))
end)

-- Takes the kit's pieces out of the world, and puts them back.
local away = {}
local function bare(on)
	if on then
		for part in kitParts do
			if part.Parent then
				away[part] = part.Parent
				part.Parent = nil
			end
		end
	else
		for part, parent in away do
			pcall(function()
				part.Parent = parent
			end)
		end
		table.clear(away)
	end
end
local function middle(t)
	table.sort(t)
	return t[math.ceil(#t / 2)] or -1
end
local STATES = { "ALL", "STILL", "BARE" }
local function compare(label)
	local got = {}
	for _, s in STATES do
		got[s] = { ms = {}, cpu = {}, gpu = {}, tris = 0, calls = 0 }
	end
	for round = 0, 3 do
		for k = 1, 3 do
			local s = STATES[(k + round) % 3 + 1] -- (a different one first each round)
			workspace:SetAttribute("NatStill", if s == "ALL" then nil else true)
			local box = workspace:FindFirstChild("WildAir")
			for _, e in box and s ~= "ALL" and box:GetChildren() or {} do
				e.Enabled = false
				e:Clear()
			end
			bare(s == "BARE")
			task.wait(1)
			local g, t0 = got[s], os.clock()
			while os.clock() - t0 < 2 do
				table.insert(g.ms, RunService.RenderStepped:Wait() * 1000)
				table.insert(g.cpu, stat("RenderCPUFrameTime"))
				table.insert(g.gpu, stat("RenderGPUFrameTime"))
				g.tris = math.max(g.tris, stat("SceneTriangleCount"))
				g.calls = math.max(g.calls, stat("SceneDrawcallCount"))
			end
		end
	end
	bare(false)
	workspace:SetAttribute("NatStill", nil)
	for _, s in STATES do
		local g = got[s]
		local sum = 0
		for _, t in g.ms do
			sum += t
		end
		local mean, half = sum / #g.ms, middle(g.ms)
		print(string.format("NATAB %s %s fps=%.1f median=%.2fms p95=%.2fms cpu=%.2f gpu=%.2f tris=%d calls=%d frames=%d", label, s, 1000 / mean, half, g.ms[math.ceil(#g.ms * 0.95)], middle(g.cpu), middle(g.gpu), g.tris, g.calls, #g.ms))
	end
end
workspace:GetAttributeChangedSignal("NatAB"):Connect(function()
	if busy or not workspace:GetAttribute("NatAB") then
		return
	end
	busy = true
	print(string.format("NATAB starts %.0f s into Play", workspace.DistributedGameTime))
	workspace:SetAttribute("NatWalk", "")
	for k, s in SPOTS do
		for _, detail in { "high", "phone" } do
			workspace:SetAttribute("DetailTest", detail)
			remote:FireServer(s[1] + 1500, s[2])
			look(s[1] + 1500, s[2], 6, s[3], -8)
			task.wait(2)
			remote:FireServer(s[1], s[2] + 14)
			look(s[1], s[2], 6, s[3], -8)
			task.wait(SETTLE)
			compare(string.format("spot%d %s", k, detail))
			if k == 1 then
				workspace:SetAttribute("NatWalk", "car")
				task.wait(4)
				compare(string.format("spot%d %s driving", k, detail))
				workspace:SetAttribute("NatWalk", "")
			end
		end
	end
	workspace:SetAttribute("DetailTest", nil)
	busy = false
	print("NATAB done")
end)

task.spawn(function()
	local function due(at)
		while workspace.DistributedGameTime < at or not (player.Character and player.Character:FindFirstChild("HumanoidRootPart")) do
			task.wait(1)
		end
		return workspace:GetAttribute("NatAuto") ~= false
	end
	for _, step in { { 100, "NatShrub" }, { 220, "NatShrub" }, { 320, "NatShrub" }, { 420, "NatAB" } } do
		if not due(step[1]) then
			return
		end
		print(string.format("NATAUTO %s at %.0f s", step[2], workspace.DistributedGameTime))
		workspace:SetAttribute("NatWalk", "")
		workspace:SetAttribute(step[2], nil)
		task.wait(0.5)
		workspace:SetAttribute(step[2], true)
	end
end)
print("NAT client ready")
