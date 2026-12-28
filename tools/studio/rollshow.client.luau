--!nocheck
-- The Lucky Roll celebration's Studio check, on the player's screen (built by rollshowbuild.py):
-- by itself, plays all eight levels, twice, as a PC and as a phone (client/Detail), with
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
local PASSES = 2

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
local start = os.clock()
print("ROLLRATE ready")
-- (Someone may be looking at this window: it says what it is. Stand-in pictures were once taken for the design.)
do
	local g = Instance.new("ScreenGui")
	g.Name, g.DisplayOrder, g.IgnoreGuiInset, g.ResetOnSpawn = "SpeedTest", 1000, true, false
	local l = Instance.new("TextLabel")
	l.Size, l.Position, l.AnchorPoint = UDim2.new(0, 560, 0, 34), UDim2.new(0.5, 0, 1, -8), Vector2.new(0.5, 1)
	l.BackgroundColor3, l.BackgroundTransparency, l.TextColor3 = Color3.new(0, 0, 0), 0.25, Color3.new(1, 1, 1)
	l.Font, l.TextSize = Enum.Font.LuckiestGuy, 20
	l.Text = "Speed test only, the garage uses stand-in art"
	l.Parent = g
	g.Parent = player.PlayerGui
end
task.wait(45)
for pass = 1, PASSES do
	for _, device in { "high", "phone" } do
		workspace:SetAttribute("DetailTest", device)
		for level = 1, 8 do
			local tag = string.format("pass %d  %3d s  %-5s level %d", pass, os.clock() - start, device, level)
			print(`ROLLRATE {tag}  before: {sample(1.5)}`)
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
			if ok then
				local at = PackOpen.T.shake + RollShow.charge(level)
				local ride = RollWorld.set(level).time
				print(`ROLLRATE {tag}  knocks: {sample(at - ride)}`)
				print(`ROLLRATE {tag}  ride  : {sample(ride)}`)
				print(`ROLLRATE {tag}  card  : {sample(3)}`)
				gui:Destroy()
			else
				print("ROLLRATE failed", tag, gui)
			end
			task.wait(1)
		end
	end
end
workspace:SetAttribute("DetailTest", nil)
print("ROLLRATE done")
