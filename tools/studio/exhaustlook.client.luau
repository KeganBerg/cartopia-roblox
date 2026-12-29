--!nocheck
-- The exhaust fire's Studio look (built by exhaustbuild.py). Runs by itself 60 seconds into Play, no
-- clicks: cars of every level stand on a slab in the sky, seen from behind by night, then by day.
--   STILL   each car's bang held at its brightest and then half out, 7 seconds each: take the picture
--           while the player's ExAt says "night 3 lambo bright" and the like
--   RATE    all of them popping at full speed, then none, 15 seconds each, from 7 minutes in: frames a second
-- Everything it prints starts with EXH; EXHEND when it's over.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local player = game:GetService("Players").LocalPlayer
local RS = game:GetService("ReplicatedStorage")
local Models = RS:WaitForChild("Shared"):WaitForChild("Models")
local Builder = require(Models:WaitForChild("Builder"))
local pics = require(RS.Shared:WaitForChild("AuraTextures"))
local Client = script.Parent:WaitForChild("Client")
local Exhaust = require(Client:WaitForChild("Exhaust"))
local CARS = { "civic", "firebolt", "lambo", "voidmonarch", "gravewalker", "bullion", "masquerade", "phantom" }

local view, dark = nil, nil
RunService:BindToRenderStep("ExhaustLook", 5000, function()
	if view then
		workspace.CurrentCamera.CFrame = view
		workspace.CurrentCamera.FieldOfView = 50
		Lighting.ClockTime = if dark then 0 else 14
		if dark then
			Lighting.Brightness, Lighting.ExposureCompensation = 0.5, 0
			Lighting.Ambient, Lighting.OutdoorAmbient = Color3.fromRGB(30, 34, 48), Color3.fromRGB(40, 46, 66)
		else
			-- (The game's own evening light would stay otherwise.)
			Lighting.Brightness, Lighting.ExposureCompensation = 2.5, 0
			Lighting.Ambient, Lighting.OutdoorAmbient = Color3.fromRGB(110, 110, 110), Color3.fromRGB(150, 150, 150)
		end
	end
end)

local began = os.clock()
task.wait(60)
print(`EXH pictures {pics.backfire.id} {pics.backflare.id}`)
-- (Nothing over the picture, whatever opens and whenever: the welcome gift, Daily Rewards, their blur.)
RunService:BindToRenderStep("ExhaustLookClear", 5001, function()
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled then
			g.Enabled = false
		end
	end
	for _, at in { Lighting, workspace.CurrentCamera } do
		for _, e in at:GetChildren() do
			if e:IsA("BlurEffect") or e:IsA("DepthOfFieldEffect") then
				e.Enabled = false
			end
		end
	end
end)
local folder = Instance.new("Folder")
folder.Name = "ExhaustLook"
folder.Parent = workspace
local slab = Instance.new("Part")
slab.Anchored, slab.Size, slab.Position = true, Vector3.new(400, 1, 120), Vector3.new(0, 1499.5, 0)
slab.Color, slab.Material = Color3.fromHex("#4a4e57"), Enum.Material.Asphalt
slab.Parent = folder
local rigs = {}
for i, id in CARS do
	local ok, m = pcall(Builder.build, id)
	if ok and m then
		m:ScaleTo(0.8)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		m:PivotTo(CFrame.new((i - 4.5) * 40, 1500, 0))
		m.Parent = folder
		local rig = Exhaust.fit(m, id, true)
		rigs[i] = rig
		print(`EXH {id} level {rig and rig.level} pipes {rig and #rig.tips}`)
	else
		print(`EXH {id} not built: {m}`)
	end
end
view = CFrame.lookAt(Vector3.new(0, 1520, -60), Vector3.new(0, 1500, 0))
task.wait(8)

local t = 0
for _, night in { true, false } do
	dark = night
	for i, id in CARS do
		local rig = rigs[i]
		if not rig then
			continue
		end
		local x = (i - 4.5) * 40
		view = CFrame.lookAt(Vector3.new(x + 6, 1506, -24), Vector3.new(x, 1502, -6))
		player:SetAttribute("ExAt", "moving")
		task.wait(1.5)
		_G.ExClock = function()
			return t
		end
		for _, s in rig.tips do
			s.puff.TimeScale = 1
		end
		Exhaust.pop(rig, { kind = "shift", force = 1 })
		task.wait(0.05)
		for _, s in rig.tips do
			s.puff.TimeScale = 0
		end
		for _, at in { { "bright", 0.045 }, { "fading", 0.06 } } do
			t += at[2]
			task.wait(0.3)
			player:SetAttribute("ExAt", `{if night then "night" else "day"} {i} {id} {at[1]}`)
			print("EXH", player:GetAttribute("ExAt"))
			task.wait(7)
		end
		t += 10
		for _, s in rig.tips do
			s.puff.TimeScale = 1
		end
		task.wait(0.3)
	end
end
_G.ExClock = nil
view = CFrame.lookAt(Vector3.new(0, 1520, -70), Vector3.new(0, 1500, 0))
dark = true
-- (Studio itself needs about 7 minutes of Play before its frame rate counts.)
player:SetAttribute("ExAt", "waiting to measure")
task.wait(math.max(0, 440 - (os.clock() - began)))
for _, popping in { true, false, true, false } do
	player:SetAttribute("ExAt", if popping then "popping" else "quiet")
	local n, sum, worst, last = 0, 0, 0, os.clock()
	local stop = os.clock() + 15
	while os.clock() < stop do
		local dt = RunService.RenderStepped:Wait()
		n += 1
		sum += dt
		worst = math.max(worst, dt)
		if popping and os.clock() - last > 0.09 then
			last = os.clock()
			local rig = rigs[math.random(#CARS)]
			if rig then
				Exhaust.pop(rig, { kind = if math.random() < 0.3 then "shift" else "crackle", force = 0.6 + 0.4 * math.random() })
			end
		end
	end
	print(string.format("EXH rate %s fps %.1f worst %.1f ms", if popping then "popping" else "quiet", n / sum, worst * 1000))
end
player:SetAttribute("ExAt", "over")
print("EXHEND")
