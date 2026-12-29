--!nocheck
-- The fog's Studio check, on the player's screen (tools/studio/fogbuild.py). Runs by itself once the town
-- is up, about 13 minutes; nothing to click. BEFORE is the fog as it was, AFTER the new one. Each stop prints FOGSHOT <name> (the red label says it too)
-- and holds still for 5 s: picture the window then. FOGRATE lines are the frame rate with the light in
-- the fog on and off. FOGDONE ends it.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local Shared = RS:WaitForChild("Shared")
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local Places = require(Shared:WaitForChild("Places"))
local C = require(Shared:WaitForChild("CityStreets"))
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock"))
local SunPath = require(Shared:WaitForChild("SunPath"))
local TownWeather = require(Client:WaitForChild("TownWeather"))
local GroundFog, FogLight = require(Client:WaitForChild("GroundFog")), require(Client:WaitForChild("FogLight"))
local put = RS:WaitForChild("FogPut", 60)
local HOURS = { noon = 0, sunset = 0.265, night = 0.5, sunrise = 0.74 }

local QUICK = true -- only what was retuned after the first look, each also at 1.5 times the light (STRONG), and no frame rates; false: everything
local view, slide = nil, 0
RunService:BindToRenderStep("FogTourCam", Enum.RenderPriority.Camera.Value, function(dt)
	if view then
		if slide ~= 0 then
			view *= CFrame.new(0, 0, -slide * dt)
		end
		local c = workspace.CurrentCamera
		c.CameraType = Enum.CameraType.Scriptable
		c.CFrame, c.FieldOfView, c.Focus = view, 65, view * CFrame.new(0, 0, -25)
	end
end)
local tag = Instance.new("ScreenGui")
tag.Name, tag.DisplayOrder, tag.IgnoreGuiInset, tag.ResetOnSpawn = "TestBuild", 9999, true, false
local words = Instance.new("TextLabel")
words.TextSize, words.Font = 14, Enum.Font.GothamBold
words.TextColor3, words.BackgroundColor3 = Color3.new(1, 1, 1), Color3.fromRGB(200, 30, 40)
words.Size = UDim2.fromOffset(380, 20)
words.Text = "TEST BUILD (Claude)  fog"
words.Parent = tag
tag.Parent = player:WaitForChild("PlayerGui")
local function hide()
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g ~= tag then
			g.Enabled = false
		end
	end
end

local function shoot(name)
	hide()
	words.Text = "TEST BUILD (Claude)  " .. name
	local s, g = FogLight.state(), GroundFog.state()
	print(string.format("FOGSHOT %s: fog %.2f, wisps %d, lamps %d, heads %d, shafts %d", name, g.fog, g.wisps, s.lamps, s.heads, s.shafts))
	task.wait(5)
end
local function hour(name)
	workspace:SetAttribute("SeaPhase", HOURS[name])
end
-- Towards the low sun, a little up.
local function sunward(name)
	local p = HOURS[name]
	local x, _, z = SunPath.towards(p, clock.nightAmount(p))
	return Vector3.new(x, 0.05, z).Unit
end
local function stand(at, dir, settle)
	put:InvokeServer(at)
	view = CFrame.lookAt(at + Vector3.new(0, 5, 0), at + Vector3.new(0, 5, 0) + dir)
	task.wait(settle or 9)
end
-- The fog as it was (true) or as it is now.
local DayNight, FogLook = require(Client:WaitForChild("DayNight")), require(Shared:WaitForChild("FogLook"))
local NEW = { lamp = FogLight.LAMP.strength, head = FogLight.HEAD.strength, sun = FogLight.SUN.strength, pool = GroundFog.POOL, low = GroundFog.POOL_LOW, peak = GroundFog.PEAK, gone = GroundFog.NEAR_GONE, full = GroundFog.NEAR_FULL, solid = GroundFog.TALL.solid, night = FogLook.NIGHT, glow = GroundFog.MOONGLOW }
local function before(on, settle)
	FogLight.LAMP.strength = if on then 0 else NEW.lamp
	FogLight.HEAD.strength = if on then 0 else NEW.head
	FogLight.SUN.strength = if on then 0 else NEW.sun
	GroundFog.POOL = if on then 16 else NEW.pool
	GroundFog.PEAK = if on then 0.5 else NEW.peak
	GroundFog.NEAR_GONE = if on then 26 else NEW.gone
	GroundFog.NEAR_FULL = if on then 80 else NEW.full
	GroundFog.TALL.solid = if on then 0 else NEW.solid
	GroundFog.MOONGLOW = if on then 0 else NEW.glow
	FogLook.NIGHT = if on then 0.6 else NEW.night
	-- (Every bank is laid afresh: a race's fog for an instant clears them all.)
	DayNight.raceFog = { color = Color3.new(0.5, 0.5, 0.6), near = 5000, far = 9000 }
	RunService.RenderStepped:Wait()
	RunService.RenderStepped:Wait()
	DayNight.raceFog = nil
	task.wait(settle or 10)
end
-- (A cone takes its brightness when it's hung: the ones already up are given it here.)
local function hung(bright)
	FogLight.LAMP.bright = bright
	for _, p in workspace:WaitForChild("FogLight"):GetChildren() do
		if p.Name == "LampCone" then
			p:FindFirstChildOfClass("Beam").Brightness = bright
		end
	end
end
local function both(name)
	before(true)
	shoot(name .. " BEFORE")
	before(false)
	shoot(name .. " AFTER")
	if QUICK then
		local L, S = FogLight.LAMP, FogLight.SUN
		hung(L.bright * 1.5)
		before(false)
		S.strength = NEW.sun * 1.5
		task.wait(8)
		shoot(name .. " STRONG")
		hung(L.bright / 1.5)
		S.strength = NEW.sun
	end
end
-- Before and after by turns; each turn is counted for 4 s.
local function rate(name)
	local n, t = { after = 0, before = 0 }, { after = 0, before = 0 }
	for i = 1, 6 do
		local which = if i % 2 == 0 then "after" else "before"
		before(which == "before", 6)
		local from = os.clock()
		while os.clock() - from < 4 do
			RunService.RenderStepped:Wait()
			n[which] += 1
		end
		t[which] += os.clock() - from
	end
	print(string.format("FOGRATE %s after %.1f before %.1f", name, n.after / t.after, n.before / t.before))
end

while not player:GetAttribute("CoverLifted") do
	task.wait(0.5)
end
local t0 = os.clock()
task.wait(5)
pcall(require(Client:WaitForChild("TownCamera")).setWalking, true, true)
TownWeather.pin("clear")
local d = C.MERIDIAN
local cx, cz = C.toWorld(d, d.xs[9], (d.zs[5] + d.zs[6]) / 2)
local along = Vector3.new(math.sin(d.yaw), 0, math.cos(d.yaw))
local STOPS = {
	{ "velora-street", Vector3.new(cx, d.y + 4, cz), along },
}
for _, id in if QUICK then { "highvale", "snowcrest" } else { "stuntpark", "highvale", "suburbs", "snowcrest" } do
	local ok, s = pcall(Places.spot, id)
	if ok and s then
		table.insert(STOPS, { id, Vector3.new(s.x, s.y + 4, s.z), Vector3.new(s.dx, 0, s.dz).Unit })
	else
		print("FOG no place", id)
	end
end
-- (Velora last: a build without the bake step works its ground out slowly, and shows blue water till then.)
local order = {}
for i = 2, #STOPS do
	table.insert(order, STOPS[i])
end
table.insert(order, STOPS[1])
for _, s in order do
	local ok, why = pcall(function()
		hour("night")
		stand(s[2], s[3], 8)
		both(s[1] .. " night")
		if s[1] == "velora-street" then
			-- (What a driver's headlights would hang on, at the nose of a car.)
			local h = Instance.new("Part")
			h.Name, h.Anchored, h.CanCollide, h.Transparency, h.Size = "Headlights", true, false, 1, Vector3.one * 0.2
			local ground = s[2] - Vector3.new(0, 4, 0)
			local car = require(Shared.Models.Builder).build("gtr")
			local nose = CFrame.lookAt(ground + s[3] * 22, ground + s[3] * 60)
			if car then
				car:PivotTo(nose * CFrame.Angles(0, math.pi, 0))
				car.Parent = workspace
			end
			h.CFrame = nose * CFrame.new(0, 2.2, -8) * CFrame.Angles(math.rad(-8), 0, 0)
			h.Parent = player.Character
			task.wait(3)
			shoot("velora-street headlights")
			view = view * CFrame.new(22, 0, -20) * CFrame.Angles(0, math.rad(50), 0)
			task.wait(3)
			shoot("velora-street headlights from the side")
			h:Destroy()
			if car then
				car:Destroy()
			end
			stand(s[2], s[3], 4)
			slide = 40
			print("FOGMOVE velora-street night, sliding down the street for 5 s")
			task.wait(5)
			slide = 0
		end
		hour("sunset")
		stand(s[2], sunward("sunset"), 3)
		both(s[1] .. " sunset, to the sun")
		view *= CFrame.Angles(0, math.rad(90), 0)
		task.wait(5)
		shoot(s[1] .. " sunset, across")
		if s[1] == "velora-street" or s[1] == "stuntpark" then
			hour("noon")
			task.wait(7)
			shoot(s[1] .. " noon")
		end
	end)
	slide = 0
	if not ok then
		print("FOGFAIL", s[1], why)
	end
end
-- The player's own town from above, where nothing may hide a building.
view = nil
pcall(require(Client.TownCamera).setWalking, false)
for _, h in if QUICK then {} else { "sunset", "night" } do
	hour(h)
	task.wait(10)
	shoot("town from above " .. h)
end
-- The frame rate last: Studio takes about 7 minutes after Play to settle.
while not QUICK and os.clock() - t0 < 450 do
	task.wait(1)
end
pcall(require(Client.TownCamera).setWalking, true, true)
for _, s in if QUICK then {} else { STOPS[1], STOPS[2] } do
	for _, h in { "night", "sunset" } do
		hour(h)
		stand(s[2], if h == "night" then s[3] else sunward(h), 8)
		rate(s[1] .. " " .. h)
	end
end
before(false, 0)
print(string.format("FOGDONE %.0f s", os.clock() - t0))
