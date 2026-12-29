--!nocheck
-- The wet roads' Studio check, on the player's screen (see wetbuild.py). It runs by itself: a car drives
-- down a straight road in rain and in slush, by day and by night, with phone detail, seen from the chase
-- camera, the side, close behind and at its glass, and through puddles; then on Velora's own highway and a
-- country road; then, once Studio has settled, it times the frames with the effects drawn and left out.
-- Everything it prints starts with WET; MoAt says what's on screen.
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
local TownCamera = require(Client:WaitForChild("TownCamera"))
local TownWeather = require(Client:WaitForChild("TownWeather"))
local Shared = RS:WaitForChild("Shared")
local CityStreets = require(Shared:WaitForChild("CityStreets"))
local AuraTextures = require(Shared:WaitForChild("AuraTextures"))
local Pictures = require(Shared:WaitForChild("Pictures"))
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog"))
local put, pad = RS:WaitForChild("MoPut"), RS:WaitForChild("WetPad")
workspace:SetAttribute("DetailTest", "high")
workspace:SetAttribute("WetSky", "rain")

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
local want = Vector3.zero
local function root()
	return player.Character.HumanoidRootPart
end
local function from(a, b)
	return function()
		local cf = root().CFrame
		return CFrame.lookAt(cf * a, cf * b)
	end
end
local VIEWS = {
	chase = false,
	side = from(Vector3.new(-17, 3, 8), Vector3.new(0, 0, 3)),
	tire = from(Vector3.new(-8, 1.5, 12), Vector3.new(-1, -1.5, 3)),
	ahead = from(Vector3.new(-9, 2.5, -14), Vector3.new(0, -1, 0)),
	back = from(Vector3.new(-2.5, 4.2, 9.5), Vector3.new(0, 1, 0)),
	front = from(Vector3.new(2.5, 4.2, -9), Vector3.new(0, 1, 0)),
	-- A player following.
	behind = from(Vector3.new(0, 6, 42), Vector3.new(0, 0, 0)),
}
local function place(model, cf)
	want = Vector3.zero
	return put:InvokeServer(cf or CFrame.new(pad.Position + Vector3.new(0, pad.Size.Y / 2 + 4, pad.Size.Z / 2 - 60)), true, model)
end
local function count()
	local f, n, ponds, beams = workspace:FindFirstChild("WetRoads"), 0, 0, 0
	for _, e in if f then f:GetDescendants() else {} do
		if e:IsA("ParticleEmitter") and e.Rate > 0 then
			n += 1
		elseif e:IsA("Decal") and e.Transparency < 0.95 then
			ponds += 1
		end
	end
	local car = CarDrive.drawn()
	for _, b in if car then car:GetDescendants() else {} do
		if b:IsA("Beam") and b.Enabled then
			beams += 1
		end
	end
	return n, ponds, beams
end
-- Drives at `speed`, steered back to the middle line so the way is always straight.
local function drive(speed, secs, each)
	local t0 = os.clock()
	while os.clock() - t0 < secs do
		want = if speed > 0 then Vector3.new(0, 0, -1) else Vector3.zero
		if speed > 0 then
			CarDrive.setSpeed(speed)
		end
		if each then
			each(os.clock() - t0)
		end
		RunService.Heartbeat:Wait()
	end
end
local function shot(name)
	print("WETSHOT " .. name)
end
-- Everything stands still just as it was, the spray in the air too, long enough for a picture. (Taking one
-- holds Studio up, so what's moving is never where it should be.)
local speedOf, held = CarDrive.speed, nil
CarDrive.speed = function()
	return held or speedOf()
end
local function still(name)
	local r, f = root(), workspace:FindFirstChild("WetRoads")
	held = speedOf()
	local scales = {}
	for _, e in if f then f:GetDescendants() else {} do
		if e:IsA("ParticleEmitter") then
			scales[e] = true
			e.TimeScale = 0
		end
	end
	local v = r.AssemblyLinearVelocity
	r.Anchored = true
	task.wait(0.2)
	shot(name)
	task.wait(1.8)
	r.Anchored = false
	r.AssemblyLinearVelocity = v
	for e in scales do
		if e.Parent then
			e.TimeScale = 1
		end
	end
	held = nil
end
local function show(name, model, viewName, speed, cf, secs)
	print("WET car", place(model, cf))
	at(name .. ", " .. viewName)
	task.wait(3)
	view = VIEWS[viewName] or nil
	drive(speed, secs or 2.5)
	local n, ponds, beams = count()
	print(string.format("WET %s %s: %.0f studs a second, %d emitters going, %d puddles, %d strips of rain", name, viewName, CarDrive.speed(), n, ponds, beams))
	still((name:gsub(" ", "-")) .. "-" .. viewName)
	view = nil
end
-- Slowly over the nearest puddle ahead, watched from the side: stops the clock's worth of pictures at it.
local function puddle(name, model)
	place(model)
	at(name .. ", a puddle")
	task.wait(3)
	local f = workspace:FindFirstChild("WetRoads")
	local best
	for _, p in if f then f:GetChildren() else {} do
		if p.Name == "Puddle" and p.Decal.Transparency < 0.5 then
			local d = root().Position.Z - p.Position.Z
			if d > 60 and (not best or d < root().Position.Z - best.Z) then
				best = p.Position
			end
		end
	end
	if not best then
		print("WET no puddle in sight")
		return
	end
	view = function()
		return CFrame.lookAt(best + Vector3.new(-14, 5, 10), best)
	end
	task.wait(1)
	shot(name .. "-puddle-still")
	task.wait(2)
	local top = pad.Position + Vector3.new(0, pad.Size.Y / 2 + 4, 0)
	put:InvokeServer(CFrame.new(best.X + 2.4, top.Y, best.Z + 130), true, model)
	task.wait(1.5)
	-- (A front wheel is just past the middle of it: its water is a tenth of a second up.)
	local t0 = os.clock()
	while os.clock() - t0 < 4 and root().Position.Z > best.Z - 4 do
		want = Vector3.new(0, 0, -1)
		CarDrive.setSpeed(75)
		RunService.Heartbeat:Wait()
	end
	still(name .. "-puddle-splash")
	-- (And with the puddle under the spray, from the game's own camera.)
	view = nil
	t0 = os.clock()
	while os.clock() - t0 < 2 and root().Position.Z > best.Z - 18 do
		want = Vector3.new(0, 0, -1)
		CarDrive.setSpeed(75)
		RunService.Heartbeat:Wait()
	end
	still(name .. "-puddle-behind")
	view = nil
end
-- Whether a beam's picture keeps its place when its pace changes, and which way one that doesn't face the
-- camera lies: three over the pad, the first never moved, the second moved a while and stopped.
local function beams()
	at("beams")
	place("miata")
	local up = pad.Position + Vector3.new(0, 14, 0)
	local host = Instance.new("Part")
	host.Anchored, host.CanCollide, host.Transparency, host.Size, host.Position = true, false, 1, Vector3.one, up
	host.Parent = workspace
	local list = {}
	for i = 1, 3 do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		-- (x up, y across: they lie facing the camera, which looks along -z.)
		local cf = CFrame.fromMatrix(Vector3.new((i - 2) * 7, -4, 0), Vector3.yAxis, Vector3.xAxis)
		a.CFrame, b.CFrame = cf, cf + Vector3.new(0, 8, 0)
		a.Parent, b.Parent = host, host
		local m = Instance.new("Beam")
		m.FaceCamera, m.Attachment0, m.Attachment1, m.Width0, m.Width1 = false, a, b, 6, 6
		m.TextureMode, m.TextureLength, m.TextureSpeed = Enum.TextureMode.Stretch, 1, 0
		m.LightInfluence, m.Transparency = 0, NumberSequence.new(0)
		Pictures.set(m, "Texture", AuraTextures.rainglass.id)
		m.Parent = host
		list[i] = m
	end
	view = function()
		return CFrame.lookAt(up + Vector3.new(0, 0, 18), up)
	end
	-- (How big a particle of Size 4 is: beside the same picture on a part 4 across.)
	local plate = Instance.new("Part")
	plate.Anchored, plate.CanCollide, plate.Color, plate.Size = true, false, Color3.new(0, 0, 0), Vector3.new(4, 4, 0.2)
	plate.Position = up + Vector3.new(-3, 7.5, 0)
	plate.Parent = host
	local spot = Instance.new("Attachment")
	spot.Position = Vector3.new(3, 7.5, 0)
	spot.Parent = host
	local ruler = Instance.new("ParticleEmitter")
	ruler.Texture, ruler.Size, ruler.Speed, ruler.LockedToPart = "", NumberSequence.new(4), NumberRange.new(0), true
	ruler.Lifetime, ruler.Rate, ruler.Transparency, ruler.LightInfluence = NumberRange.new(2), 2, NumberSequence.new(0), 0
	Pictures.set(ruler, "Texture", AuraTextures.puddle.id)
	ruler.Parent = spot
	local face = Instance.new("Decal")
	face.Face = Enum.NormalId.Back
	Pictures.set(face, "Texture", AuraTextures.puddle.id)
	face.Parent = plate
	plate.Transparency = 1
	task.wait(3)
	shot("beams-1-all-still")
	task.wait(2)
	list[2].TextureSpeed, list[3].TextureSpeed = 0.21, 0.21
	task.wait(1.5)
	list[2].TextureSpeed = 0
	task.wait(1)
	shot("beams-2-middle-moved-then-stopped")
	task.wait(2.5)
	view = nil
	host:Destroy()
end

local function stat(n)
	local ok, v = pcall(function()
		return Stats[n]
	end)
	return if ok and type(v) == "number" then v else 0
end
local function hide(off)
	local f = workspace:FindFirstChild("WetRoads")
	for _, e in if f then f:GetDescendants() else {} do
		if e:IsA("ParticleEmitter") then
			e.Enabled = not off
		elseif e:IsA("Decal") and off then
			e.Transparency = 1
		end
	end
	local car = CarDrive.drawn()
	for _, b in if car then car:GetDescendants() else {} do
		if b:IsA("Beam") and b.Name == "Rain" then
			b.Enabled = not off
		end
	end
end
local function measure(on, secs)
	place("miata")
	task.wait(2)
	local n, worst, slow, gpu, cpu, spent = 0, 0, 0, 0, 0, 0
	local con = RunService.RenderStepped:Connect(function(dt)
		if not on then
			hide(true)
		end
		spent += dt
		if spent > 2 then
			n += 1
			worst = math.max(worst, dt)
			slow += if dt > 0.025 then 1 else 0
			gpu += stat("RenderGPUFrameTime")
			cpu += stat("RenderCPUFrameTime")
		end
	end)
	drive(110, secs + 2)
	con:Disconnect()
	hide(false)
	print(string.format("WET frames effects %s, %s: %.1f fps, worst %.1f ms, %d over 25 ms, graphics %.2f ms, cpu %.2f ms", if on then "ON " else "OFF", tostring(workspace:GetAttribute("DetailTest")), n / (spent - 2), worst * 1000, slow, gpu / n * 1000, cpu / n * 1000))
end

task.spawn(function()
	repeat
		task.wait(1)
	until player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	task.wait(40)
	local controls = TownCamera.controls()
	local usual = controls.GetMoveVector
	controls.GetMoveVector = function()
		return want
	end
	local panes = 0
	for _ in Catalog.PANES or {} do
		panes += 1
	end
	print("WET cars with their windows measured", panes, "pictures", AuraTextures.puddle.id, AuraTextures.puddletwo.id, AuraTextures.watersheet.id, AuraTextures.wetmist.id, AuraTextures.rainglass.id)
	print("WET start", place("miata"))
	task.wait(8)
	local r = TownWeather.road()
	print("WET road", r.wet, r.slush, r.drops, r.snow)
	beams()
	for _, v in { "chase", "side", "tire", "ahead", "behind" } do
		show("rain", "civic", v, 95)
	end
	show("rain", "civic", "back", 95)
	show("rain", "civic", "front", 95)
	show("rain standing", "civic", "front", 0)
	show("rain lambo", "lambo", "front", 95)
	puddle("rain", "miata")
	workspace:SetAttribute("WetSky", "slush")
	task.wait(5)
	for _, v in { "chase", "side", "back" } do
		show("slush", "civic", v, 95)
	end
	puddle("slush", "miata")
	workspace:SetAttribute("WetSky", "rain")
	workspace:SetAttribute("WetNight", true)
	task.wait(6)
	show("rain night", "civic", "chase", 95)
	show("rain night", "civic", "back", 95)
	workspace:SetAttribute("WetNight", nil)
	workspace:SetAttribute("DetailTest", "phone")
	task.wait(4)
	show("rain phone", "civic", "chase", 95)
	workspace:SetAttribute("DetailTest", "high")
	-- The game's own roads: Velora's highway into the city, then the nearest long country road.
	local d = CityStreets.MERIDIAN
	local x, z = CityStreets.toWorld(d, 8, d.zs[1] - 420)
	local ax, az = CityStreets.toWorld(d, 0, 1)
	local spot = Vector3.new(x, d.y + 6, z)
	show("highway", "civic", "chase", 60, CFrame.lookAt(spot, spot + Vector3.new(ax, 0, az)), 1.6)
	local far, road = math.huge, nil
	for _, p in workspace:GetDescendants() do
		if p:IsA("BasePart") and p ~= workspace:FindFirstChild("WetPad") and p:GetAttribute("Road") == true and math.min(p.Size.X, p.Size.Z) > 8 and math.max(p.Size.X, p.Size.Z) > 200 and p.Position.Magnitude < far then
			far, road = p.Position.Magnitude, p
		end
	end
	if road then
		local long = if road.Size.X > road.Size.Z then road.CFrame.RightVector else road.CFrame.LookVector
		local on = road.Position + Vector3.new(0, 5, 0) - long * 60
		show("country road", "civic", "chase", 50, CFrame.lookAt(on, on + long), 1.2)
	else
		print("WET no country road came in")
	end
	workspace:SetAttribute("WetSky", "dry")
	task.wait(5)
	show("dry", "civic", "chase", 95)
	workspace:SetAttribute("WetSky", "rain")
	print("WET pictures done")
	if workspace:GetAttribute("WetQuick") then
		print("WETEND")
		return
	end
	-- (Studio runs slow for its first minutes whatever is on screen.)
	while os.clock() - began < 6.5 * 60 do
		at("waiting for Studio to settle")
		task.wait(1)
	end
	for _, detail in { "high", "phone" } do
		workspace:SetAttribute("DetailTest", detail)
		task.wait(3)
		for _ = 1, 2 do
			for _, on in { false, true } do
				at(string.format("timing, effects %s, %s", if on then "on" else "off", detail))
				measure(on, 7)
			end
		end
	end
	controls.GetMoveVector = usual
	at("done")
	print("WETEND")
end)
print("WET client ready")
