--!nocheck
-- The Lucky Roll celebration's Studio check, on the player's screen (built by rollshowbuild.py):
-- by itself, plays three levels to settle, all eight, then a few as a phone (client/Detail), with
-- the plain game measured just before each, and prints a ROLLRATE line for every one. Keep the
-- window in front. The second pass counts: Studio is still settling through the first.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local player = game:GetService("Players").LocalPlayer
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local X = { 40, 450, 4200, 52000, 380000, 4500000, 38000000, 1200000000 }
local COLORS = { "#3cc85a", "#3cc85a", "#2f8bff", "#a64dff", "#ff3d7f", "#ff3d7f", "#7df9ff", "#c9a2ff" }

local function read(name)
	local ok, v = pcall(function()
		return Stats[name]
	end)
	return if ok and type(v) == "number" then v * 1000 else 0
end
local function sample(seconds)
	local dts, cpu, gpu, t = {}, 0, 0, 0
	_G.ShowWork = 0
	while t < seconds do
		local dt = RunService.RenderStepped:Wait()
		t += dt
		cpu += read("RenderCPUFrameTime")
		gpu += read("RenderGPUFrameTime")
		table.insert(dts, dt * 1000)
	end
	local n = #dts
	local late = 0
	for _, dt in dts do
		late += if dt > 20.5 then 1 else 0
	end
	table.sort(dts)
	return string.format("fps %.1f  p99 %.1f ms  worst %.1f ms  late %d of %d  render cpu %.2f gpu %.2f  script %.2f ms", n / t, dts[math.max(1, math.floor(n * 0.99))], dts[n], late, n, cpu / n, gpu / n, _G.ShowWork / n * 1000)
end

player:WaitForChild("PlayerGui")
local root = nil
while not root do
	task.wait(1)
	root = player.PlayerGui:FindFirstChild("Root", true)
end
local PackOpen = require(Client.Popups.PackOpen)
local RollShow = require(Client.Popups.RollShow)
local RollWorld = require(Client.RollWorld)
local Away = require(Client.Away)
local start = os.clock()
print("ROLLRATE ready")
-- (Someone may be looking at this window: it says what it is. Stand-in pictures were once taken for the design.)
do
	local g = Instance.new("ScreenGui")
	g.Name, g.DisplayOrder, g.IgnoreGuiInset, g.ResetOnSpawn = "SpeedTest", 1000, true, false
	local l = Instance.new("TextLabel")
	l.Size, l.Position, l.AnchorPoint = UDim2.new(1, 0, 0, 120), UDim2.fromScale(0.5, 0.62), Vector2.new(0.5, 0.5)
	l.BackgroundColor3, l.BackgroundTransparency, l.TextColor3 = Color3.new(0, 0, 0), 0.25, Color3.new(1, 1, 1)
	l.Font, l.TextSize = Enum.Font.LuckiestGuy, 64
	l.Text = "TEST BUILD, stand-in art"
	l.Parent = g
	g.Parent = player.PlayerGui
end
-- One roll, measured. trial: something left out, to see what it costs.
local function roll(tag, level, trial)
	print(`ROLLRATE {tag}  before: {sample(1.5)}`)
	_G.RollStill = trial == "still"
	local color = Color3.fromHex(COLORS[level])
	local ok, gui = pcall(PackOpen.show, { gui = root, open = function() end, toast = function() end }, {
		head = RollShow.head(level),
		opener = "orb",
		button = "Keep rolling",
		charge = RollShow.charge(level),
		scene = RollShow.scene(level, X[level], color),
		burst = { rank = RollShow.rank(level), color = color, rainbow = level >= 7 },
		items = { { name = "Test prize", rank = RollShow.rank(level), color = color, tag = "TEST", chips = { "TEST" }, art = function() end } },
	}, function() end)
	if not ok then
		print("ROLLRATE failed", tag, gui)
		return
	end
	local ride = RollWorld.set(level).time
	print(`ROLLRATE {tag}  knocks: {sample(PackOpen.T.shake + RollShow.charge(level) - ride)}`)
	local place = workspace:FindFirstChild("RollWorld")
	if trial == "town" then
		Away.on = false
	elseif trial == "pictures" and place then
		for _, d in place:GetDescendants() do
			if d:IsA("LayerCollector") then
				d.Enabled = false
			end
		end
	elseif trial == "screen" then
		gui.Visible = false
	elseif trial == "place" and place then
		place.Parent = nil
	end
	print(`ROLLRATE {tag}  ride  : {sample(ride)}`)
	print(`ROLLRATE {tag}  card  : {sample(2.5)}`)
	gui:Destroy()
	_G.RollStill = false
	task.wait(0.8)
	print(`ROLLRATE {tag}  after : {sample(1.2)}`)
end
task.wait(45)
for pass = 1, 2 do
	workspace:SetAttribute("DetailTest", "high")
	-- (The first pass is only for settling: three levels will do.)
	for _, level in if pass == 1 then { 1, 4, 8 } else { 1, 2, 3, 4, 5, 6, 7, 8 } do
		roll(string.format("pass %d  %3d s  high  level %d", pass, os.clock() - start, level), level)
	end
	-- What a ride's frames go on: the same roll with one thing at a time left out.
	for _, level in if pass == 1 then { 1 } else { 5 } do
		for _, trial in { "none", "still", "pictures", "screen", "place", "town" } do
			roll(string.format("trial   %3d s  high  level %d  without %s", os.clock() - start, level, trial), level, trial)
		end
	end
end
workspace:SetAttribute("DetailTest", "phone")
for _, level in { 1, 5, 8 } do
	roll(string.format("pass 3  %3d s  phone level %d", os.clock() - start, level), level)
end
workspace:SetAttribute("DetailTest", nil)
print("ROLLRATE done")
