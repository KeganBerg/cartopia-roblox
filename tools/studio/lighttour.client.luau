--!nocheck
-- The lighting's Studio check, on the player's screen (tools/studio/lightbuild.py puts it in a
-- throwaway build). Set on workspace, from the client or the server:
--   LightShot  "<place> <hour> <weather>", e.g. "raceway night clear" : goes there and looks. Places:
--              town (its own view from above), raceway, pier, rim or any shared/Places id. Hours: noon, sunset, night, sunrise
--              Weathers: clear, snow, blizzard. It prints LIGHT ready when the view has settled.
--   LightOld   true : the light as it was before; false : the new one (a second to settle)
--   LightLift  exposure added on top, to try a brighter or darker night (0.15 is a small step)
--   LightTurn  degrees the camera turns to look round
--   LightFps   any new value : old and new light turn about every 3 s, four times, and LIGHTFPS says how fast each ran
--   LightCar   any new value : a car with its lamps lit and a headlight beam on it, in front of the camera
--              (starting "nose": the beam at the car's own nose, where the game hangs it)
--   LightShadow true : that beam casts shadows (false: as the game's headlights are now)
--              ("shadow 1", "shadow 2" ..: the LightCar beam's shadows on and off instead)
--   LightSea   a material's name : Mango Key's sea sheets made of it, to compare the sun's glare on them
--   LightSun   the island's lowest sun, in degrees (DayNight.ISLAND_SUN)
--   LightAir   "<air hex> <mix 0-1> <haze added>" : Snowcrest's day air (DayNight.AIR.snow)
--   LightCloth "<high> <low>" : how strongly sunlit cloth glows with the sun high and low (shared/SunCloth); "0 0" is off
--   LightFind  "<part name> <n>" : looks at the nth nearest piece of that sunlit cloth ("any 1": of any), from its
--              open side, and prints how many there are and of what
-- Left alone for 25 s after Play it runs the cloth's own look by itself: places with awnings, tents and flags, at
-- noon and sunset with the glow off, on and double, and at night. Each view holds still for 4 s after it prints
-- CLOTHSHOT <name> (the label on screen says it too), and CLOTHDONE ends it.
-- LIGHTLOG prints every 3 s: the sun's real direction against the one asked for, and the frame rate.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local player = game:GetService("Players").LocalPlayer
local Client = script.Parent:WaitForChild("Client")
local TownWeather = require(Client:WaitForChild("TownWeather"))
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock"))
local Places = require(Shared:WaitForChild("Places"))
local SunPath = require(Shared:WaitForChild("SunPath"))
local HOURS = { noon = 0, sunset = 0.25, night = 0.5, sunrise = 0.76 }

-- Places of its own: a spot and which way it looks.
local OWN = {
	raceway = { x = -7696, y = 21, z = -7368, dx = 0.71, dz = 0.71 }, -- on the track, looking along it
	pier = { x = -16687, y = 5.1, z = -11651, dx = -0.94, dz = -0.345 }, -- Port Sol's pier head, out past the lighthouse
	rim = { x = -17218, y = 214, z = -12278, dx = 0.26, dz = 0.97 }, -- the crater rim, out over the sea
}
local view = nil
RunService:BindToRenderStep("LightCam", 5000, function()
	if view then
		local c = workspace.CurrentCamera
		local cf = CFrame.new(view.at) * CFrame.Angles(0, view.yaw + math.rad(workspace:GetAttribute("LightTurn") or 0), 0) * CFrame.Angles(view.pitch, 0, 0)
		c.CFrame = cf
		c.Focus = cf * CFrame.new(0, 0, -25) -- (lamps are drawn round the focus)
	end
end)
local tag = Instance.new("ScreenGui")
tag.Name, tag.DisplayOrder, tag.IgnoreGuiInset, tag.ResetOnSpawn = "TestBuild", 9999, true, false
local words = Instance.new("TextLabel")
words.TextSize, words.Font = 14, Enum.Font.GothamBold
words.TextColor3, words.BackgroundColor3 = Color3.new(1, 1, 1), Color3.fromRGB(200, 30, 40)
words.Position, words.Size = UDim2.new(0, 0, 0.6, 0), UDim2.fromOffset(330, 20)
words.Parent = tag
tag.Parent = player:WaitForChild("PlayerGui")
local function label()
	local old = workspace:GetAttribute("LightOld") == true
	words.Text = `TEST BUILD (Claude)  {workspace:GetAttribute("LightShot") or "town"}  {if old then "OLD" else "NEW"}`
end
label()
workspace:GetAttributeChangedSignal("LightOld"):Connect(label)
workspace:GetAttributeChangedSignal("LightShot"):Connect(label)

workspace:GetAttributeChangedSignal("LightFps"):Connect(function()
	local n, count = { [true] = 0, [false] = 0 }, 0
	local spent = { [true] = 0, [false] = 0 }
	local c = RunService.RenderStepped:Connect(function()
		count += 1
	end)
	local which = if string.find(tostring(workspace:GetAttribute("LightFps")), "shadow") then "LightShadow" else "LightOld"
	for i = 1, 8 do
		local old = i % 2 == 1
		workspace:SetAttribute(which, old)
		task.wait(1)
		count = 0
		local t = os.clock()
		task.wait(2)
		n[old] += count
		spent[old] += os.clock() - t
	end
	c:Disconnect()
	print(string.format("LIGHTFPS %s %s true %.1f false %.1f", which, tostring(workspace:GetAttribute("LightShot")), n[true] / spent[true], n[false] / spent[false]))
end)

workspace:GetAttributeChangedSignal("LightSea"):Connect(function()
	for _, p in workspace:WaitForChild("MangoKeySea", 5):GetChildren() do
		p.Material = Enum.Material[workspace:GetAttribute("LightSea")]
	end
end)

workspace:GetAttributeChangedSignal("LightSun"):Connect(function()
	require(Client.DayNight).ISLAND_SUN = workspace:GetAttribute("LightSun")
end)
workspace:GetAttributeChangedSignal("LightAir"):Connect(function()
	local hex, mix, haze = string.match(tostring(workspace:GetAttribute("LightAir")), "(%S+)%s+(%S+)%s+(%S+)")
	local S = require(Client.DayNight).AIR.snow
	S.color, S.colorMix, S.haze = Color3.fromHex(hex), tonumber(mix), tonumber(haze)
end)

workspace:GetAttributeChangedSignal("LightCloth"):Connect(function()
	local S = require(Shared:WaitForChild("SunCloth"))
	local high, low = string.match(tostring(workspace:GetAttribute("LightCloth")), "(%S+)%s+(%S+)")
	S.HIGH, S.LOW = tonumber(high), tonumber(low)
	task.wait(0.5)
	local v = game:GetService("MaterialService"):FindFirstChild(S.VARIANT)
	print("LIGHT cloth", S.HIGH, S.LOW, "now", v and v.EmissiveStrength, v and v.EmissiveTint)
end)
workspace:GetAttributeChangedSignal("LightFind"):Connect(function()
	local name, nth = string.match(tostring(workspace:GetAttribute("LightFind")), "(%S+)%s+(%d+)")
	local from = workspace.CurrentCamera.CFrame.Position
	local found, kinds = {}, {}
	for _, p in workspace:GetDescendants() do
		if p:IsA("BasePart") and p.MaterialVariant == "SurfSunCloth" and p.Transparency < 1 then
			kinds[p.Name] = (kinds[p.Name] or 0) + 1
			if name == "any" or p.Name == name then
				table.insert(found, p)
			end
		end
	end
	table.sort(found, function(a, b)
		return (a.Position - from).Magnitude < (b.Position - from).Magnitude
	end)
	local list = {}
	for k, n in kinds do
		table.insert(list, k .. " " .. n)
	end
	print("LIGHT cloth found", #found, table.concat(list, ", "))
	local p = found[tonumber(nth) or 1]
	if not p then
		return
	end
	-- (The most open of eight ways to stand and look at it.)
	local best, look = -1, nil
	local rules = RaycastParams.new()
	rules.FilterDescendantsInstances = { p }
	local far = math.clamp(p.Size.Magnitude * 1.4, 12, 40)
	for k = 0, 7 do
		local a = k * math.pi / 4
		local way = Vector3.new(math.cos(a), -0.1, math.sin(a)).Unit
		local hit = workspace:Raycast(p.Position, way * far, rules)
		local open = if hit then hit.Distance else far
		if open > best then
			best, look = open, way
		end
	end
	local at = p.Position + look * math.max(best - 1, 6)
	local to = (p.Position - at).Unit
	view = { at = at, yaw = math.atan2(-to.X, -to.Z), pitch = math.asin(to.Y) }
	print("LIGHT looking at", p:GetFullName(), p.Position, p.Color:ToHex())
end)

local beam
workspace:GetAttributeChangedSignal("LightCar"):Connect(function()
	local cam = workspace.CurrentCamera.CFrame
	local ahead = Vector3.new(cam.LookVector.X, 0, cam.LookVector.Z).Unit
	local spot = cam.Position + ahead * 45
	local rules = RaycastParams.new()
	rules.FilterDescendantsInstances = { player.Character }
	local hit = workspace:Raycast(spot + Vector3.new(0, 30, 0), Vector3.new(0, -200, 0), rules)
	local ground = if hit then hit.Position else spot - Vector3.new(0, 14, 0)
	local car = require(Shared.Models.Builder).build("gtr")
	if not car then
		return warn("LIGHT no car")
	end
	local at = CFrame.lookAt(ground, ground + ahead:Cross(Vector3.yAxis))
	car:PivotTo(at)
	car.Parent = workspace
	-- (The beam a driver behind it would throw: client/Reflections' own numbers.)
	local HEAD = require(Client.Reflections).HEAD
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.Transparency, p.Size = true, false, 1, Vector3.one
	p.CFrame = CFrame.lookAt(ground - ahead * 25 + Vector3.new(0, 2.5, 0), ground + ahead * 10)
	if string.find(tostring(workspace:GetAttribute("LightCar")), "^nose") then
		p.CFrame = at * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, 2, -car:GetExtentsSize().Z / 2 - 0.5) * CFrame.Angles(math.rad(-8), 0, 0) -- (the model faces +Z)
	end
	beam = Instance.new("SpotLight")
	beam.Face, beam.Angle, beam.Range, beam.Brightness, beam.Color = Enum.NormalId.Front, HEAD.angle, HEAD.range, HEAD.brightness, HEAD.color
	beam.Shadows = workspace:GetAttribute("LightShadow") == true
	beam.Parent = p
	p.Parent = workspace
	print("LIGHT car", ground, if hit then hit.Instance:GetFullName() else "no ground")
	-- (It creeps to and fro, so it counts as driving.)
	for i = 1, 400 do
		if not car.Parent then
			break
		end
		car:PivotTo(at * CFrame.new(0, 0, if i % 2 == 0 then 0.6 else 0))
		task.wait(1)
	end
end)
workspace:GetAttributeChangedSignal("LightShadow"):Connect(function()
	if beam then
		beam.Shadows = workspace:GetAttribute("LightShadow") == true
	end
end)

local shot = 0
workspace:GetAttributeChangedSignal("LightShot"):Connect(function()
	shot += 1
	local mine = shot
	local id, hour, sky = string.match(tostring(workspace:GetAttribute("LightShot")), "(%S+)%s+(%S+)%s+(%S+)")
	if not id or not HOURS[hour] then
		return warn("LIGHT? <place> <hour> <weather>")
	end
	workspace:SetAttribute("SeaPhase", HOURS[hour])
	TownWeather.pin(sky)
	if id == "town" then
		view = nil
	else
		local s = OWN[id] or Places.spot(id)
		if not s then
			return warn("LIGHT no place " .. id)
		end
		local dir = Vector3.new(s.dx, 0, s.dz).Unit
		local at = Vector3.new(s.x, s.y, s.z)
		workspace:SetAttribute("SeaAt", nil)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			root.Anchored = true
			root.CFrame = CFrame.lookAt(at + Vector3.new(0, 4, 0), at + Vector3.new(0, 4, 0) + dir)
		end
		pcall(player.RequestStreamAroundAsync, player, at)
		view = { at = at + Vector3.new(0, 10, 0) - dir * 22, yaw = math.atan2(-dir.X, -dir.Z), pitch = math.rad(-4) }
	end
	task.wait(6) -- (lamps take a while to warm up after a jump)
	if mine == shot then
		print("LIGHT ready", id, hour, sky, if workspace:GetAttribute("LightOld") then "OLD" else "NEW")
	end
end)
local frames, since = 0, os.clock()
RunService.RenderStepped:Connect(function()
	frames += 1
	local dt = os.clock() - since
	if dt < 3 then
		return
	end
	local phase = clock.dayPhase()
	local x, y, z = SunPath.towards(phase, clock.nightAmount(phase))
	local s = Lighting:GetSunDirection()
	print(string.format("LIGHTLOG phase %.2f sun %.2f,%.2f,%.2f (%.0f deg up) wanted %.2f,%.2f,%.2f latitude %.1f fps %.0f", phase, s.X, s.Y, s.Z, math.deg(math.asin(s.Y)), x, y, z, Lighting.GeographicLatitude, frames / dt))
	frames, since = 0, os.clock()
end)
print("LIGHT tour ready")

task.spawn(function()
	local from = os.clock()
	while not (player.Character and player.Character.PrimaryPart) and os.clock() - from < 60 do
		task.wait(1)
	end
	task.wait(25)
	if workspace:GetAttribute("LightShot") then
		return
	end
	local S = require(Shared:WaitForChild("SunCloth"))
	local high, low = S.HIGH, S.LOW
	local function shoot(name)
		for _, g in player.PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") and g ~= tag then
				g.Enabled = false
			end
		end
		words.Text = "TEST BUILD  " .. name
		local v = game:GetService("MaterialService"):FindFirstChild(S.VARIANT)
		print("CLOTHSHOT", name, "strength", v and v.EmissiveStrength)
		task.wait(4)
	end
	for _, where in { "meridian", "chinatown", "mangokey", "sundown", "alpenglow" } do
		workspace:SetAttribute("LightShot", where .. " noon clear")
		task.wait(12)
		-- (The biggest piece about, seen from its most open side.)
		local near, best, size = workspace.CurrentCamera.CFrame.Position, nil, 0
		for _, p in workspace:GetDescendants() do
			if p:IsA("BasePart") and p.MaterialVariant == S.VARIANT and p.Transparency < 1 and (p.Position - near).Magnitude < 260 then
				local d = p.Size
				local area = math.max(d.X * d.Y, d.Y * d.Z, d.X * d.Z)
				if area > size and area < 400 then
					best, size = p, area
				end
			end
		end
		if not best then
			print("CLOTH none at", where)
			continue
		end
		best.Name ..= "_look"
		workspace:SetAttribute("LightFind", best.Name .. " 1")
		task.wait(3)
		for _, hour in { "noon", "sunset", "night" } do
			workspace:SetAttribute("SeaPhase", HOURS[hour])
			for name, k in if hour == "night" then { on = 1 } else { off = 0, on = 1, double = 2 } do
				S.HIGH, S.LOW = high * k, low * k
				task.wait(1.5)
				shoot(`{where}-{hour}-{name}`)
			end
		end
	end
	S.HIGH, S.LOW = high, low
	workspace:SetAttribute("SeaPhase", HOURS.sunset)
	for i = 1, 6 do
		S.LOW = if i % 2 == 0 then low else 0
		task.wait(1)
		local n, t = 0, os.clock()
		while os.clock() - t < 4 do
			RunService.RenderStepped:Wait()
			n += 1
		end
		print(string.format("CLOTHRATE %s %.1f fps", if i % 2 == 0 then "on" else "off", n / (os.clock() - t)))
	end
	print("CLOTHDONE")
end)
