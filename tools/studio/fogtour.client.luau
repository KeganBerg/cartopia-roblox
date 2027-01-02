--!nocheck
-- The fog's Studio check, on the player's screen (tools/studio/fogbuild.py). Runs by itself once the town
-- is up; nothing to click. Each stop prints FOGSHOT <name> (the red label says it too) and holds still
-- for 5 s: picture the window then. FOGRATE lines are the frame rate with the fog as it is and with
-- half the banks and none under the lamps (about what was live before). FOGDONE ends it.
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
-- (A foggy day throughout; the last stops show a clear one.)
local FogLook = require(Shared:WaitForChild("FogLook"))
FogLook.dayRoll = function()
	return 1
end
local put = RS:WaitForChild("FogPut", 60)
local HOURS = { noon = 0, sunset = 0.265, night = 0.5, sunrise = 0.74 }

local QUICK = true -- three places and no frame rates, about 5 minutes; false: everything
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
	print(string.format("FOGSHOT %s: fog %.2f, wisps %d, lamps %d", name, g.fog, g.wisps, s.lamps))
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
-- Half the banks and none under the lamps (true), or the fog as it is.
local DayNight = require(Client:WaitForChild("DayNight"))
local NEW = { lamps = FogLight.LAMP.count, pool = GroundFog.POOL }
local function before(on, settle)
	FogLight.LAMP.count = if on then 0 else NEW.lamps
	GroundFog.POOL = if on then 16 else NEW.pool
	-- (Every bank is laid afresh: a race's fog for an instant clears them all.)
	DayNight.raceFog = { color = Color3.new(0.5, 0.5, 0.6), near = 5000, far = 9000 }
	RunService.RenderStepped:Wait()
	RunService.RenderStepped:Wait()
	DayNight.raceFog = nil
	task.wait(settle or 10)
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
		task.wait(12)
		shoot(s[1] .. " night")
		if s[1] == "velora-street" then
			-- (A car standing in it: does it stay easy to see?)
			local car = require(Shared.Models.Builder).build("gtr")
			if car then
				car:PivotTo(CFrame.lookAt(s[2] - Vector3.new(0, 4, 0) + s[3] * 45, s[2] - Vector3.new(0, 4, 0)) * CFrame.Angles(0, math.pi, 0))
				car.Parent = workspace
				task.wait(3)
				shoot("velora-street car in the fog")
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
		task.wait(12)
		shoot(s[1] .. " sunset, to the sun")
		view *= CFrame.Angles(0, math.rad(90), 0)
		task.wait(5)
		shoot(s[1] .. " sunset, across")
		stand(s[2], s[3], 12)
		shoot(s[1] .. " sunset, along the road")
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
-- A car driving through it, from its chase camera: client/FogWake's curls, at three strengths.
pcall(function()
	local FogWake = require(Client:WaitForChild("FogWake"))
	local real, peak = FogLook.thickness, FogWake.PEAK
	FogLook.thickness = function()
		return 1 -- (in a bank all the way: the most it ever is)
	end
	local s = STOPS[1]
	put:InvokeServer(s[2])
	local road = s[2] - Vector3.new(0, 4, 0)
	local face = CFrame.lookAt(Vector3.zero, s[3])
	for _, h in { "night", "sunset" } do
		hour(h)
		task.wait(8)
		for _, k in { peak, peak * 0.6 } do
			FogWake.PEAK = k
			local car = require(Shared.Models.Builder).build("gtr")
			car.Parent = workspace
			words.Text = string.format("TEST BUILD (Claude)  driving %s, strength %.2f", h, k)
			print(string.format("FOGDRIVE %s strength %.2f, 6 s: picture at 2 s and 4 s", h, k))
			local from, frames, was = os.clock(), 0, os.clock()
			while os.clock() - from < 6 do
				local now = os.clock()
				local at = face + road + s[3] * (90 * (now - from) % 300)
				car:PivotTo(at * CFrame.Angles(0, math.pi, 0))
				view = CFrame.lookAt((at * CFrame.new(0, 11, 27)).Position, (at * CFrame.new(0, 4, -12)).Position)
				FogWake.car("tour", nil, at * CFrame.new(0, 3, 0), 90, 20, now - was)
				was = now
				frames += 1
				RunService.RenderStepped:Wait()
			end
			print(string.format("FOGDRIVE %s fps %.1f", h, frames / 6))
			FogWake.drop("tour")
			car:Destroy()
			task.wait(2)
		end
	end
	FogWake.PEAK, FogLook.thickness = peak, real
	-- (And what most evenings are like.)
	FogLook.dayRoll = function()
		return 0.17
	end
	for _, h in { "sunset", "night" } do
		hour(h)
		stand(s[2], s[3], 12)
		shoot("velora-street, an ordinary " .. h)
	end
	FogLook.dayRoll = function()
		return 1
	end
end)
-- The player's own town from above, where nothing may hide a building.
view = nil
pcall(require(Client.TownCamera).setWalking, false)
for _, h in { "sunset", "night" } do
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
