--!nocheck
-- The townspeople's Studio check (a line-up, a street, the race stands, and frame rate against an
-- older TownLife). Never part of the game: run it in a throwaway local build with in-memory saves,
-- as StarterPlayerScripts' script, beside a server script that stands the player where the
-- "AuditTour" remote says (commit a8e41d1's tour/), and the older module as
-- src/client/TownLifeOld.luau. Starts when LocalPlayer's "PeopleGo"
-- attribute is set (true, or a comma list of stop names). Each picture stop names itself in the
-- "PeopleAt" attribute once ready and stays until "PeopleNext" changes (or 25 s goes by). Numbers print as
-- "PEOPLE ...".
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Stats = game:GetService("Stats")
local player = Players.LocalPlayer
local Shared = RS:WaitForChild("Shared")
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local ev = RS:WaitForChild("AuditTour")
while not player:GetAttribute("PeopleGo") do
	task.wait(0.3)
end
local New = require(Client:WaitForChild("TownLife"))
local Old = require(Client:WaitForChild("TownLifeOld"))
local Meshes = require(Client:WaitForChild("AvatarMeshes"))
local Faces = require(Shared.AvatarFaces)
local Streets = require(Shared.CityStreets)
local R = require(Shared.Raceway)
local ClockShift = require(Client:WaitForChild("ClockShift"))
local clock = require(Shared.Game.clock)
local base0, bestD = DateTime.now().UnixTimestampMillis, math.huge
local noon = base0
for k = 0, 1199 do
	local t = base0 + k * 1000
	local d = math.abs(clock.dayPhase(t))
	d = math.min(d, 1 - d)
	if d < bestD then
		noon, bestD = t, d
	end
end
ClockShift.frozen = noon

local t0 = os.clock()
while not Meshes.ready() and os.clock() - t0 < 60 do
	task.wait(0.5)
end
print(`PEOPLE meshes ready {Meshes.ready()} after {math.round(os.clock() - t0)} s, face id {Faces.faces.smile}`)

local cam = workspace.CurrentCamera
local want, fov
RunService:BindToRenderStep("PeopleCam", 5000, function()
	if want then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = want
		cam.Focus = want * CFrame.new(0, 0, -20)
		cam.FieldOfView = fov or 60
	end
end)
local function hud(on)
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") then
			if not on and g.Enabled then
				g:SetAttribute("PeopleWas", true)
				g.Enabled = false
			end
		end
	end
end
local go = player:GetAttribute("PeopleGo")
local only = if type(go) == "string" and go ~= "all" then string.split(go, ",") else nil
local function wanted(name)
	return not only or table.find(only, name) ~= nil
end
local function look(from, at, f)
	want, fov = CFrame.lookAt(from, at), f
end
local function shot(name)
	hud(false)
	task.wait(1.2)
	local was = player:GetAttribute("PeopleNext")
	player:SetAttribute("PeopleAt", name)
	print("PEOPLE at " .. name)
	local s = os.clock()
	while player:GetAttribute("PeopleNext") == was and os.clock() - s < 25 do
		task.wait(0.1)
	end
	player:SetAttribute("PeopleAt", nil)
end
local function stand(x, y, z, lx, lz)
	ev:FireServer(x, y, z, lx, lz)
end
local folder = Instance.new("Folder")
folder.Name = "PeopleCheck"
folder.Parent = workspace
local function place(TL, people, origin, t, eye)
	local list, cfs = {}, {}
	for _, p in people do
		TL._draw(origin, p, t, eye, list, cfs)
	end
	workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- ---- The line-up, on a stage in the open air ----
local S = Vector3.new(0, 400, 0)
local LOOKS = {
	{ "human", "jacket", "short", false, nil, false, "walk" },
	{ "blocky", "hoodie", "spiky", false, nil, false, "walk" },
	{ "human", "tee", "long", true, "dress", false, "linger" },
	{ "blocky", "jacket", "ponytail", true, nil, false, "walk" },
	{ "human", "hoodie", "curly", true, nil, false, "linger" },
	{ "blocky", "tee", "braids", true, "skirt", false, "linger" },
	{ "human", "stripe", "beanie", false, nil, false, "walk" },
	{ "blocky", "polo", "cap", false, nil, true, "walk" },
	{ "human", "tee", "bun", true, nil, true, "jog" },
	{ "blocky", "stripe", "long", true, nil, false, "dog" },
	{ "human", "polo", "buzz", false, nil, false, "sit" },
	{ "blocky", "tee", "curly", false, nil, false, "sit" },
	{ "human", "tee", "ponytail", true, "dress", false, "sit" },
	{ "blocky", "hoodie", "bun", true, "skirt", false, "sit" },
}
local GAP = 4.4
local function X(i)
	return (i - (#LOOKS + 1) / 2) * GAP
end
if wanted("lineup") then
	stand(S.X, S.Y, S.Z - 40, S.X, S.Z)
	local floor = Instance.new("Part")
	floor.Anchored = true
	floor.Size = Vector3.new(110, 1, 90)
	floor.CFrame = CFrame.new(S - Vector3.new(0, 0.5, 0))
	floor.Color = Color3.fromRGB(176, 170, 162)
	floor.Material = Enum.Material.Concrete
	floor.Parent = folder
	local HAIR = { "#3e2723", "#212121", "#6d4c41", "#fbc02d", "#bf360c", "#5d4037" }
	local people = {}
	for i, l in LOOKS do
		local p = New._person(`p{i * 7919}`, "1", { 0, 0 })
		p.look.body, p.look.top, p.look.hair, p.look.woman, p.look.skirt, p.look.shorts = l[1], l[2], l[3], l[4], l[5], l[6]
		p.colors.hair = if l[3] == "beanie" then "#d32f2f" else HAIR[i % #HAIR + 1]
		p.type = if l[7] == "dog" then "dog" elseif l[7] == "jog" then "jogger" else "walker"
		p.pos = { X(i) / 10, 0 }
		p.dogPos = { p.pos[1] + 0.25, 0.25 }
		p.heading = 0
		p.state = if l[7] == "linger" or l[7] == "sit" then "linger" else "walk"
		p.sit = l[7] == "sit"
		p.stride = i * 0.9
		if p.sit then
			local seat = Instance.new("Part")
			seat.Anchored = true
			seat.Size = Vector3.new(2.6, 0.3, 1.1)
			seat.CFrame = CFrame.new(S + Vector3.new(X(i), 2.88, -0.3))
			seat.Color = Color3.fromRGB(140, 94, 58)
			seat.Parent = folder
		end
		p.fig = New._figure(p, folder)
		table.insert(people, p)
	end
	-- Whoever the game's own dice make, three rows behind the camera's far side.
	local crowd = {}
	for i = 1, 24 do
		local p = New._person(`p{i * 104729}`, "1", { 0, 0 })
		p.pos = { ((i - 1) % 12 - 5.5) * 0.42, -3 - ((i - 1) // 12) * 0.6 }
		p.dogPos = { p.pos[1] + 0.22, p.pos[2] + 0.25 }
		p.heading = 0
		p.state = if i % 3 == 0 then "linger" else "walk"
		p.sit = false
		p.stride = i * 0.9
		p.fig = New._figure(p, folder)
		table.insert(crowd, p)
	end
	place(New, people, S, 1.3)
	place(New, crowd, S, 1.3)
	task.wait(2)
	place(New, people, S, 1.3)
	place(New, crowd, S, 1.3)
	local function at(i0, i1, name, back, y, f, behind)
		local x = (X(i0) + X(i1)) / 2
		local s = if behind then -1 else 1
		look(S + Vector3.new(x, y, back * s), S + Vector3.new(x, y - 0.4, 0), f)
		shot(name)
	end
	at(1, 7, "row1", 27, 4.5, 50)
	at(8, 14, "row2", 27, 4.5, 50)
	at(1, 3, "heads1", 14, 5.6, 34)
	at(4, 6, "heads2", 14, 5.6, 34)
	at(7, 9, "heads3", 14, 5.6, 34)
	at(11, 13, "seated", 16, 4.4, 40)
	at(1, 7, "backs", 27, 4.5, 50, true)
	look(S + Vector3.new(0, 7, 2), S + Vector3.new(0, 2.5, -33), 62)
	for _, p in people do
		p.fig.model.Parent = nil
	end
	shot("crowd")
	folder:ClearAllChildren()
end

-- ---- A busy street in Meridian: the game's own walkers, then a crowd of ours for the numbers ----
local D = Streets.MERIDIAN
local cx, cz, hx, hz = Streets.block(D, 3, 3)
local zl = cz - hz + D.ring
local function W(lx, lz, y)
	local x, z = Streets.toWorld(D, lx, lz)
	return Vector3.new(x, D.y + D.walk + (y or 0), z)
end
local lenx = (hx - D.ring) * 2
local x0 = cx - lenx / 2
if wanted("street") or wanted("fps") then
	local a = W(cx, zl)
	local b = W(cx + 10, zl)
	stand(a.X, a.Y, a.Z, b.X, b.Z)
	look(W(x0 - 6, zl - 5, 6.5), W(x0 + 30, zl, 3), 60)
	task.wait(9)
end
local function makeCrowd(TL, n)
	local c = {}
	for i = 1, n do
		local p = TL.person(`{i * 7}:citywalker`, "", { 0, 0 })
		if p.type == "dog" then
			p.type = "walker"
		end
		p.fig = TL.figure(p, folder)
		p.s0 = 4 + (i - 1) // 3 * 3.6
		p.lane = ((i - 1) % 3 - 1) * 3
		p.way = if i % 2 == 0 then 1 else -1
		table.insert(c, p)
	end
	return c
end
local yaw = (function()
	local a, b = W(0, 0), W(10, 0)
	return math.atan2((b - a).X, (b - a).Z)
end)()
local function step(TL, c, t)
	local list, cfs = {}, {}
	local eye = cam.CFrame.Position
	for i, p in c do
		local s = (p.s0 + p.way * t * 5) % math.min(lenx, 110)
		local st = t * 6 + i
		local sw = math.sin(st)
		local at = CFrame.new(W(x0 + s, zl + p.lane)) * CFrame.Angles(0, yaw + (if p.way < 0 then math.pi else 0), 0)
		TL.pose(p.fig, at, {
			hip = TL.LEG + math.abs(math.cos(st)) * 0.025, lean = 0.05, twist = sw * 0.12, nod = 0, look = 0,
			legs = { { sw * 0.6, math.max(0, -sw) * 0.7 }, { -sw * 0.6, math.max(0, sw) * 0.7 } },
			arms = { CFrame.Angles(-sw * 0.6, 0, -0.08), CFrame.Angles(sw * 0.6, 0, 0.08) },
		}, eye, list, cfs)
	end
	workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end
local function run(TL, n, seconds, name)
	local c = if TL then makeCrowd(TL, n) else {}
	local parts = 0
	for _, p in c do
		parts += #p.fig.bits
	end
	task.wait(1.5)
	local posing, frames, worst, start = 0, 0, 0, nil
	local cpu, gpu, tris, draws = 0, 0, 0, 0
	local t = 0
	local con = RunService.RenderStepped:Connect(function(dt)
		t += dt
		local s = os.clock()
		if TL then
			step(TL, c, t)
		end
		if t < 1.5 then
			return
		end
		start = start or s
		posing += os.clock() - s
		frames += 1
		worst = math.max(worst, dt)
		pcall(function()
			cpu += Stats.RenderCPUFrameTime
			gpu += Stats.RenderGPUFrameTime
			tris += Stats.SceneTriangleCount
			draws += Stats.SceneDrawcallCount
		end)
	end)
	task.wait(seconds + 1.5)
	con:Disconnect()
	local span = os.clock() - start
	print(string.format("PEOPLE fps %s: %d people, %d parts, %.1f fps, worst %.0f ms, posing %.2f ms, render cpu %.2f gpu %.2f ms, tris %.0f, draws %.0f",
		name, #c, parts, frames / span, worst * 1000, posing / frames * 1000, cpu / frames, gpu / frames, tris / frames, draws / frames))
	for _, p in c do
		p.fig.model:Destroy()
	end
	task.wait(0.5)
end
if wanted("street") then
	shot("street-game") -- the game's own walkers and traffic
	local c = makeCrowd(New, 18)
	local t = 0
	local con = RunService.RenderStepped:Connect(function(dt)
		t += dt
		step(New, c, t)
	end)
	look(W(x0 - 7, zl - 2, 5.5), W(x0 + 30, zl, 2.6), 55)
	shot("walk-near")
	look(W(x0 - 60, zl - 8, 9), W(x0 + 30, zl, 2.6), 50)
	shot("walk-far")
	con:Disconnect()
	for _, p in c do
		p.fig.model:Destroy()
	end
end
if wanted("fps") then
	look(W(x0 - 7, zl - 3, 6.5), W(x0 + 30, zl, 3), 60)
	print(`PEOPLE detail {workspace:GetAttribute("DetailTest")} view {cam.ViewportSize}`)
	for _, n in { 36, 90 } do
		run(nil, 0, 5, "none")
		run(Old, n, 7, "old")
		run(New, n, 7, "new")
		run(New, n, 7, "new")
		run(Old, n, 7, "old")
	end
end
-- ---- The race stands ----
if wanted("stands") then
	local G = R.GRANDSTAND
	local gz = (G.z0 + G.z1) / 2 + 40
	local function T(x, z, y)
		local wx, wz = R.toWorld(x, z)
		return Vector3.new(wx, R.worldY(10) + y, wz)
	end
	local a, b = T(G.x0 - 12, gz, 0), T(G.x0 + 10, gz, 0)
	stand(a.X, a.Y, a.Z, b.X, b.Z)
	look(T(G.x0 - 16, gz - 8, 13), T(G.x0 + 12, gz + 4, 9), 50)
	task.wait(10)
	shot("stands")
end
player:SetAttribute("PeopleAt", "done")
print("PEOPLE done")
