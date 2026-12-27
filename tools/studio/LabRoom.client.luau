--!nocheck
-- Studio only (never published): a plain test room for the cliff lab's five experiments
-- (shared/LabDrive, client/LabRide), high over the world. Put it in StarterPlayerScripts as a
-- LocalScript, press Play and get in a car (Warp > Get In, or the CARS menu's DRIVE). Then set the
-- player's attribute LabGo to feather, magnet, bounce, phase, flip or stop. The attribute LabSay
-- shows what the car is doing, four times a second.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local client = script.Parent:WaitForChild("Client", 30) or script.Parent
local LabRide = require(client:FindFirstChild("LabRide", true))

local Y = 3000
local folder = Instance.new("Folder")
folder.Name = "LabRoomTest"
folder.Parent = workspace

local function box(at: CFrame, size: Vector3, color: string, more: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = at
	p.Color = Color3.fromHex(color)
	p.Material = Enum.Material.SmoothPlastic
	for k, v in more or {} do
		if k == "Transparency" then
			p.Transparency = v
		else
			p:SetAttribute(k, v)
		end
	end
	p.Parent = folder
	return p
end

local starts: { [string]: CFrame } = {}
local function station(i: number): Vector3
	return Vector3.new(0, Y, i * 400)
end
local EAST = Vector3.new(1, 0, 0)

-- Feather Field: a run-up, a 35 degree ramp, a 170 stud pit and a landing.
do
	local o = station(0)
	local a = math.rad(35)
	box(CFrame.new(o + Vector3.new(-160, -1, 0)), Vector3.new(320, 2, 60), "#8b98a8")
	box(CFrame.new(o) * CFrame.Angles(0, 0, a) * CFrame.new(15, -1, 0), Vector3.new(30, 2, 40), "#ffd23f")
	box(CFrame.new(o + Vector3.new(24.6 + 170 + 150, 16, 0)), Vector3.new(300, 2, 60), "#8b98a8")
	starts.feather = CFrame.lookAt(o + Vector3.new(-250, 0, 0), o)
end

-- Magnet Mile: a ring of steel, floor, wall, ceiling, wall, with stripes to show the speed.
do
	local o = station(1)
	local W, H, R, HALF = 83, 100, 22, 24
	local function strip(x: number, y: number, len: number, a: number, color: string)
		box(CFrame.new(o + Vector3.new(x, y, 0)) * CFrame.Angles(0, 0, a), Vector3.new(len, 2, HALF), color, { Steel = true })
	end
	for i = 0, 9 do
		local w = (2 * (W - R)) / 10
		local x = -(W - R) + (i + 0.5) * w
		strip(x, -1, w, 0, if i % 2 == 0 then "#2b6fa8" else "#3a86c4")
		strip(x, H + 1, w, 0, if i % 2 == 0 then "#2b6fa8" else "#3a86c4")
	end
	for _, q in { 1, -1 } do
		strip(q * (W + 1), H / 2, H - 2 * R, math.pi / 2, "#2b6fa8")
	end
	for _, q in { { 1, 1, 0 }, { -1, 1, 1 }, { -1, -1, 2 }, { 1, -1, 3 } } do
		for i = 0, 11 do
			local a = (q[3] + (i + 0.5) / 12) * math.pi / 2
			local cx, cy = q[1] * (W - R), H / 2 + q[2] * (H / 2 - R)
			strip(cx + math.cos(a) * (R + 1), cy + math.sin(a) * (R + 1), 2 * R * math.tan(math.pi / 48) + 0.3, a + math.pi / 2, if i % 2 == 0 then "#2b6fa8" else "#3a86c4")
		end
	end
	starts.magnet = CFrame.lookAt(o + Vector3.new(-50, 0, 0), o)
end

-- Bounce Shaft: three ledges, 13.3 apart.
do
	local o = station(2)
	box(CFrame.new(o + Vector3.new(0, -1, 0)), Vector3.new(160, 2, 80), "#8b98a8")
	for i = 1, 3 do
		box(CFrame.new(o + Vector3.new(if i % 2 == 1 then 38 else 0, 13.3 * i - 1, 0)), Vector3.new(26, 2, 24), "#2fae62")
	end
	starts.bounce = CFrame.lookAt(o + Vector3.new(-30, 0, 0), o)
end

-- Phase Maze: a red wall and a blue one; the car is red.
do
	local o = station(3)
	box(CFrame.new(o + Vector3.new(0, -1, 0)), Vector3.new(260, 2, 80), "#8b98a8")
	box(CFrame.new(o + Vector3.new(-20, 6.5, 0)), Vector3.new(1.5, 13, 80), "#ff5d73", { Phase = "red", Transparency = 0.5 })
	box(CFrame.new(o + Vector3.new(70, 6.5, 0)), Vector3.new(1.5, 13, 80), "#3aa8ff", { Phase = "blue", Transparency = 0.5 })
	starts.phase = CFrame.lookAt(o + Vector3.new(-100, 0, 0), o)
end

-- Flip Tunnel: a long floor and ceiling, 46 apart.
do
	local o = station(4)
	for i = 0, 29 do
		local c = if i % 2 == 0 then "#6d5a9a" else "#8b78b8"
		box(CFrame.new(o + Vector3.new(i * 40, -1, 0)), Vector3.new(40, 2, 60), c)
		box(CFrame.new(o + Vector3.new(i * 40, 47, 0)), Vector3.new(40, 2, 60), c)
	end
	for _, q in { -1, 1 } do
		box(CFrame.new(o + Vector3.new(580, 23, q * 31)), Vector3.new(1200, 46, 2), "#39435a")
	end
	starts.flip = CFrame.lookAt(o + Vector3.new(0, 0, 0), o + EAST)
end

local last = ""
local function go()
	local mode = player:GetAttribute("LabGo")
	if mode == "stop" then
		LabRide.stop()
	elseif starts[mode] then
		LabRide.start({ folder }, starts[mode], mode, function(name)
			last = name
		end)
		if mode == "phase" then
			LabRide.state().colour = "red"
		end
	end
end
player:GetAttributeChangedSignal("LabGo"):Connect(go)

local at = 0
RunService.Heartbeat:Connect(function()
	local s = LabRide.state()
	if s and s.pos.Y < Y - 90 then
		LabRide.place(starts[s.mode])
		last = "fell"
	end
	if os.clock() - at > 0.25 then
		at = os.clock()
		player:SetAttribute("LabSay", if s then string.format("%s pos %.0f %.0f %.0f up %.2f %.2f speed %.0f ground %s last %s", s.mode, s.pos.X, s.pos.Y - Y, s.pos.Z, s.up.X, s.up.Y, s.feel.speed, tostring(s.grounded), last) else "off")
	end
end)
player:SetAttribute("LabSay", "ready")
