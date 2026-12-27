--!nocheck
-- Studio only: every aura on a plain figure, four to a page, then driving, then the trophies. Set the
-- Workspace attribute LabPage from the server ("1" to "17", "car <aura>", "t96", "t170a", "t170b",
-- "t250"), LabNight (true for night) and LabTrail (the car trail's picture, "beam" unless set). LabSay tells what is up. Faults go to the output as
-- "AURALAB fault", and the attribute LabFaults on this player counts them.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local StarterGui = game:GetService("StarterGui")
local ContentProvider = game:GetService("ContentProvider")
local LogService = game:GetService("LogService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local modules = script.Parent:WaitForChild("Modules")
local me = Players.LocalPlayer
pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, false)

local faults = 0
local function fault(what)
	faults += 1
	me:SetAttribute("LabFaults", faults)
	warn(`AURALAB fault: {what}`)
end
LogService.MessageOut:Connect(function(text, kind)
	if kind == Enum.MessageType.MessageError then
		faults += 1
		me:SetAttribute("LabFaults", faults)
	end
end)

local Auras = require(modules:WaitForChild("Auras"))
local TrophyPic = require(modules:WaitForChild("TrophyPic"))
local Art = require(Shared:WaitForChild("TrophyArt"))
local ids = {}
for id in Auras.LOOKS do
	table.insert(ids, id)
end
table.sort(ids)

-- The game's own light (client/DayNight's DAY and NIGHT keys).
local function light(night)
	Lighting.GeographicLatitude = 0
	Lighting.ClockTime = if night then 14 else 14.5
	Lighting.Brightness = (if night then 0.95 else 1.8) * 1.4
	Lighting.ColorShift_Top = Color3.fromHex(if night then "#a4a8f0" else "#ffd9a2")
	local sky = Color3.fromHex(if night then "#7478c8" else "#cfd2ea"):Lerp(Color3.fromHex(if night then "#3a3450" else "#b09868"), 0.35)
	Lighting.OutdoorAmbient = sky:Lerp(Color3.new(), if night then 0.03 else 0)
	Lighting.Ambient = Lighting.OutdoorAmbient:Lerp(Color3.new(), if night then 0.35 else 0.5)
	Lighting.ExposureCompensation = math.log(if night then 1.1 else 0.94, 2)
	local b = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect", Lighting)
	b.Intensity, b.Threshold, b.Size = (if night then 0.9 else 0.32) * 0.6, (if night then 0.75 else 0.95) + 0.25, 24
	workspace.LabGround.Color = Color3.fromHex(if night then "#4a4a55" else "#b4ada0")
end

local function part(size, cf, color, parent)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.Size, p.CFrame, p.Color, p.Material = true, false, size, cf, Color3.fromHex(color), Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end
local ground = part(Vector3.new(2000, 2, 2000), CFrame.new(0, -1, 0), "#b4ada0", workspace)
ground.Name = "LabGround"

-- A plain figure the size of a Roblox body, its root 3 studs off the ground; every part keeps its
-- place beside the root.
local function figure(at, parent)
	local m = Instance.new("Model")
	local root = part(Vector3.new(2, 2, 1), at, "#ffffff", m)
	root.Transparency = 1
	local parts = {}
	for _, d in {
		{ Vector3.new(2, 2, 1), Vector3.new(0, 0, 0), "#2f6bd8" },
		{ Vector3.new(1, 2, 1), Vector3.new(-1.5, 0, 0), "#d9a877" },
		{ Vector3.new(1, 2, 1), Vector3.new(1.5, 0, 0), "#d9a877" },
		{ Vector3.new(0.98, 2, 1), Vector3.new(-0.5, -2, 0), "#24324a" },
		{ Vector3.new(0.98, 2, 1), Vector3.new(0.5, -2, 0), "#24324a" },
		{ Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 1.6, 0), "#d9a877" },
	} do
		table.insert(parts, { part(d[1], at * CFrame.new(d[2]), d[3], m), CFrame.new(d[2]) })
	end
	local head = parts[6][1]
	head.Name, head.Shape = "Head", Enum.PartType.Ball
	m.Parent = parent
	return root, head, parts
end

local cam = workspace.CurrentCamera
local stage, gui, tick
local function clear()
	if tick then
		tick:Disconnect()
		tick = nil
	end
	for _, i in { stage or false, gui or false } do
		if i then
			i:Destroy()
		end
	end
	stage = Instance.new("Folder", workspace)
	gui = nil
end
-- Builds one aura the way client/Auras does, and says so if it can't.
local function wear(id, root, head)
	local ok, made, anim = pcall(Auras.build, id, root, head, 1, id, "#ffffff")
	if not ok then
		fault(`{id} build: {made}`)
		return nil
	end
	return anim
end
local function animate(id, anim)
	local ok, why = pcall(Auras.animate, anim, os.clock())
	if not ok then
		fault(`{id} animate: {why}`)
		return false
	end
	return true
end

local PER = 4
local function auraPage(n)
	local on = {}
	for i = 1, PER do
		local id = ids[(n - 1) * PER + i]
		if id then
			local root, head = figure(CFrame.new((i - (PER + 1) / 2) * 11, 3, 0) * CFrame.Angles(0, math.pi, 0), stage)
			local anim = wear(id, root, head)
			if anim then
				table.insert(on, { id, anim })
			end
		end
	end
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 50
	-- As seen from the game's own camera height, near enough to judge the pictures.
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 8.5, 25), Vector3.new(0, 3.2, 0))
	tick = RunService.Heartbeat:Connect(function()
		for i = #on, 1, -1 do
			if not animate(on[i][1], on[i][2]) then
				table.remove(on, i)
			end
		end
	end)
	local names = {}
	for _, a in on do
		table.insert(names, a[1])
	end
	return table.concat(names, ", ")
end

local function carPage(id)
	local at = CFrame.new(0, 3, 0)
	local root, head, parts = figure(at, stage)
	local body = {}
	for _, d in { { Vector3.new(7, 1.6, 15), Vector3.new(0, -1.7, 0), "#d8362b" }, { Vector3.new(6, 1.2, 0.4), Vector3.new(0, -0.3, -3.2), "#20262e" } } do
		table.insert(body, { part(d[1], at, d[3], stage), CFrame.new(d[2]) })
	end
	local seat = Instance.new("VehicleSeat")
	seat.Anchored, seat.CanCollide, seat.Size, seat.Transparency = true, false, Vector3.new(2, 1, 2), 1
	seat.Parent = stage
	local anim = wear(id, root, head)
	local ok, why = pcall(Auras.trail, id, seat)
	if not ok then
		fault(`{id} trail: {why}`)
	end
	local t0 = os.clock()
	tick = RunService.RenderStepped:Connect(function()
		-- Round a wide circle at 80 studs a second, the camera behind as the game's is.
		local a = (os.clock() - t0) * 80 / 160
		local f = CFrame.new(math.cos(a) * 160, 3, math.sin(a) * 160) * CFrame.Angles(0, -a + math.pi, 0)
		root.CFrame, seat.CFrame = f, f * CFrame.new(0, -1.5, 0)
		for _, p in parts do
			p[1].CFrame = f * p[2]
		end
		for _, p in body do
			p[1].CFrame = f * p[2]
		end
		cam.CameraType, cam.FieldOfView = Enum.CameraType.Scriptable, 60
		cam.CFrame = CFrame.lookAt((f * CFrame.new(5, 9, 28)).Position, (f * CFrame.new(0, 0, -6)).Position)
		if anim and not animate(id, anim) then
			anim = nil
		end
	end)
	return `driving with {id}`
end

local function trophyPage(size, from, to)
	gui = Instance.new("ScreenGui")
	gui.IgnoreGuiInset = true
	gui.Parent = me.PlayerGui
	local back = Instance.new("Frame", gui)
	back.Size, back.BackgroundColor3 = UDim2.fromScale(1, 1), Color3.fromHex("#1b2a4a")
	local keys = {}
	for key in Art.ids do
		table.insert(keys, key)
	end
	table.sort(keys)
	local view = cam.ViewportSize
	local step = size + 8
	local cols = math.max(1, view.X // step)
	for i = from, math.min(to, #keys) do
		local k = i - from
		local at = UDim2.fromOffset((k % cols + 0.5) * step, (k // cols + 0.5) * step)
		local ok, why = pcall(TrophyPic.fromId, back, keys[i], size, at)
		if not ok then
			fault(`trophy {keys[i]}: {why}`)
		end
	end
	return `trophies {from} to {math.min(to, #keys)} of {#keys} at {size}, {cols} across, screen {view.X} x {view.Y}`
end

local function show()
	clear()
	Auras.TRAIL_PIC = workspace:GetAttribute("LabTrail") or "beam"
	light(workspace:GetAttribute("LabNight") == true)
	local page = tostring(workspace:GetAttribute("LabPage") or "1")
	local say
	if page == "t96" then
		say = trophyPage(96, 1, 99)
	elseif page == "t170a" then
		say = trophyPage(170, 1, 23)
	elseif page == "t170b" then
		say = trophyPage(170, 24, 99)
	elseif page == "t250" then
		say = trophyPage(250, 1, 15)
	elseif string.sub(page, 1, 4) == "car " then
		say = carPage(string.sub(page, 5))
	else
		say = auraPage(tonumber(page) or 1)
	end
	print(`AURALAB page {page}: {say}; faults so far {faults}`)
end
show()
for _, attr in { "LabPage", "LabNight", "LabTrail" } do
	workspace:GetAttributeChangedSignal(attr):Connect(show)
end

-- Every aura once, unseen, so a fault shows at once whichever page is up.
local test = Instance.new("Folder", workspace)
for _, id in ids do
	local root, head = figure(CFrame.new(0, -500, 0), test)
	local anim = wear(id, root, head)
	if anim then
		animate(id, anim)
	end
	local ok, why = pcall(Auras.trail, id, root)
	if not ok then
		fault(`{id} trail: {why}`)
	end
end
test:Destroy()
print(`AURALAB built all {#ids} auras, faults {faults}`)

-- Every picture really loads (one Roblox refused would leave a hole).
while not string.find(workspace:GetAttribute("LabPictures") or "", "^(%d+) of %1") do
	task.wait(1)
end
local list = {}
for key, value in workspace:GetAttributes() do
	if string.sub(key, 1, 6) == "Splash" then
		table.insert(list, value)
	end
end
local refused = 0
ContentProvider:PreloadAsync(list, function(id, status)
	if status ~= Enum.AssetFetchStatus.Success then
		refused += 1
		warn(`AURALAB picture won't load: {id} {status}`)
	end
end)
print(`AURALAB pictures: {workspace:GetAttribute("LabPictures")}; {refused} of {#list} won't load; faults {faults}`)
