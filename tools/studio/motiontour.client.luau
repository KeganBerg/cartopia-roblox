--!nocheck
-- The animation pass's Studio check, on the player's screen (see motionbuild.py). Set on the player:
--   MoRun  "people"  stands in a Velora street; the camera walks beside a walker of each body style
--                    (20 s each), then says the frame time and what drawing a person costs, old and new
--          "car"     drives a hilly road by itself (away, slalom, brakes), filmed from the side
--          "driver"  the same drive in an open car, filmed close on its driver
--          "snow"    Snowcrest: two skaters on the rink, then a skier and a snowboarder (10 s each)
--          "seats"   in the driver's seat of six kinds of car, from the front and the side (8 s each), then out
--          "stop"    ends whatever's running
-- MoAt says what's on screen just now. Everything it prints starts with MO.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local Shared = RS:WaitForChild("Shared")
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local CityLife = require(Client:WaitForChild("CityLife"))
local TownLife = require(Client:WaitForChild("TownLife"))
local TownCamera = require(Client:WaitForChild("TownCamera"))
local CityStreets = require(Shared:WaitForChild("CityStreets"))
local Landscape = require(Shared:WaitForChild("Landscape"))
local d = CityStreets.MERIDIAN
local put = RS:WaitForChild("MoPut")
require(RS:WaitForChild("MotionSeats"))(require(Shared:WaitForChild("Models"):WaitForChild("Catalog")).CABINS)

local view = nil -- () -> CFrame?
RunService:BindToRenderStep("MoCam", 5000, function()
	local cf = view and view()
	if cf then
		workspace.CurrentCamera.CFrame = cf
		workspace.CurrentCamera.Focus = cf * CFrame.new(0, 0, -15)
	end
end)
local function frames(seconds)
	local n, worst, t0 = 0, 0, os.clock()
	while os.clock() - t0 < seconds do
		local dt = RunService.RenderStepped:Wait()
		n += 1
		worst = math.max(worst, dt)
	end
	return (os.clock() - t0) / n * 1000, worst * 1000
end

local function people()
	local x, z = CityStreets.toWorld(d, d.xs[6] + 20, (d.zs[5] + d.zs[6]) / 2)
	print("MO put", put:InvokeServer(CFrame.new(x, d.y + 5, z), false))
	task.wait(12)
	for _, human in { true, false } do
		local best, far = nil, math.huge
		for _, w in CityLife._walkers do
			local head = w.fig and w.fig.bits and w.fig.bits[1] and w.fig.bits[1].part
			if head and (w.fig.human == true) == human then
				local m = (head.Position - Vector3.new(x, d.y, z)).Magnitude
				-- (Only those out walking here: spare ones wait with the spare traffic, out of the world.)
				if m < far and m < 400 then
					best, far = head, m
				end
			end
		end
		if not best then
			print("MO no walker near of this style, human:", human)
			continue
		end
		player:SetAttribute("MoAt", if human then "human walker" else "blocky walker")
		local at, look = best.Position, best.CFrame.LookVector
		view = function()
			at = at:Lerp(best.Position, 0.2)
			return CFrame.lookAt(at + Vector3.new(9, 2, 8), at)
		end
		local ms, worst = frames(20)
		print(string.format("MO %s: %.1f ms a frame, worst %.1f", player:GetAttribute("MoAt"), ms, worst))
	end
	view = nil
	-- What one person costs to draw, old and new, turn about.
	local Old = Client:FindFirstChild("TownLifeOld")
	if Old then
		local sides = { new = TownLife, old = require(Old) }
		local folder = Instance.new("Folder")
		folder.Parent = workspace
		local crowd = {}
		for k, T in sides do
			crowd[k] = {}
			for i = 1, 40 do
				local p = T._person(`p{i * 7919}`, "1", { 0, 0 })
				p.type, p.state, p.pos = "walker", "walk", { i, 0 }
				p.fig = T._figure(p, folder)
				crowd[k][i] = p
			end
		end
		for round = 1, 3 do
			for k, T in sides do
				local spent = 0
				for f = 1, 60 do
					RunService.RenderStepped:Wait()
					local t0 = os.clock()
					local list, cfs = {}, {}
					for _, p in crowd[k] do
						p.stride += 0.1
						T._draw(Vector3.new(x, d.y + 60, z), p, os.clock(), Vector3.new(x, d.y + 60, z + 20), list, cfs)
					end
					workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
					spent += os.clock() - t0
				end
				print(string.format("MO cost %s: %.3f ms a frame for 40 people", k, spent / 60 * 1000))
			end
		end
		folder:Destroy()
	end
	print("MOEND people")
end

local ROAD, FROM = 1, 2270 -- (the steepest bit of the ring road through the pass)
local function car(model, close)
	-- (Velora's highway: wide, straight and flat, so it's still on the road after its bends.)
	local near = if math.abs(d.zs[1] - d.highway) < math.abs(d.zs[#d.zs] - d.highway) then d.zs[1] else d.zs[#d.zs]
	local ax, az = CityStreets.toWorld(d, 0, d.highway + (near - d.highway) * 0.1)
	local bx, bz = CityStreets.toWorld(d, 0, near)
	print("MO put", put:InvokeServer(CFrame.lookAt(Vector3.new(ax, d.y + 4, az), Vector3.new(bx, d.y + 4, bz)), true, model))
	task.wait(10)
	local controls = TownCamera.controls()
	local usual = controls.GetMoveVector
	local want = Vector3.zero
	controls.GetMoveVector = function()
		return want
	end
	local root = player.Character.HumanoidRootPart
	view = function()
		local cf = root.CFrame
		if close then
			return CFrame.lookAt(cf * Vector3.new(-3, 3.2, -9), cf * Vector3.new(0, 0.2, 0))
		end
		return CFrame.lookAt(cf * Vector3.new(-20, 3, -6), cf.Position)
	end
	for _, s in { { "stands", 0, 0, 2 }, { "pulls away", 0, 1, 3 }, { "bends right", 0.6, 1, 1.2 }, { "bends left", -0.6, 1, 1.2 }, { "straight", 0, 1, 2 }, { "jumps", 0, 1, 2 }, { "brakes", 0, -1, 1 }, { "rolls to a stop", 0, 0, 3 } } do
		player:SetAttribute("MoAt", s[1])
		want = Vector3.new(s[2], 0, -s[3])
		local t0, up, tip = os.clock(), 0, 0
		if s[1] == "jumps" then
			root.AssemblyLinearVelocity += Vector3.new(0, 45, 0)
		end
		local wasHips, shake = nil, 0
		while os.clock() - t0 < s[4] do
			RunService.RenderStepped:Wait()
			local shown = workspace:FindFirstChild("DrivenCar")
			local real = player.Character:FindFirstChild("Car")
			if shown and real then
				-- (The drawn car's own pivot stays where it was made: a part of its body tells, against the real one's.)
				local a, b = shown:FindFirstChildWhichIsA("MeshPart"), real:FindFirstChildWhichIsA("MeshPart")
				local off = if a and b then root.CFrame:ToObjectSpace(a.CFrame) * root.CFrame:ToObjectSpace(b.CFrame):Inverse() else CFrame.new()
				up = math.max(up, math.abs(off.UpVector.Z))
				tip = math.max(tip, math.abs(off.UpVector.X))
				-- (Their hips don't move in the seat at all.)
				local hips = shown:FindFirstChild("LowerTorso", true)
				if hips then
					local at = if a then a.CFrame:PointToObjectSpace(hips.Position) else hips.Position
					shake = if wasHips then math.max(shake, (at - wasHips).Magnitude) else 0
					wasHips = at
				end
			end
		end
		print(string.format("MO car %s: %.0f studs a second, body tipped up to %.1f deg nose to tail, %.1f side to side, driver slid %.3f", s[1], root.AssemblyLinearVelocity.Magnitude, math.deg(up), math.deg(tip), shake))
	end
	controls.GetMoveVector = usual
	view = nil
	print(if close then "MOEND driver" else "MOEND car")
end

-- How far the drawn driver sits from their place in the car (studs), and their head's top under its roof.
local function seated(id)
	local cab = require(Shared.Models.Catalog).CABINS[id]
	local Pose = require(Shared:WaitForChild("DriverPose"))
	local shown = workspace:FindFirstChild("DrivenCar")
	local driver = shown and shown:FindFirstChild("Driver")
	local root = player.Character.HumanoidRootPart
	local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
	if not (cab and driver) then
		print("MO sits", id, "nobody drawn")
		return
	end
	local real = player.Character.Car
	local k = real:GetScale()
	local at = root.CFrame * CFrame.new(0, -(root.Size.Y / 2 + humanoid.HipHeight), 0) * CFrame.Angles(0, math.pi, 0)
	for name, who in { drawn = driver, server = real:FindFirstChild("Driver") } do
		local want = Pose.pose(Pose.measure(who), cab, k, who:GetAttribute("Lean")).LowerTorso
		local is = at:ToObjectSpace(who.LowerTorso.CFrame)
		local top = -math.huge
		for _, v in who:GetDescendants() do
			if v:IsA("BasePart") then
				local cf = at:ToObjectSpace(v.CFrame)
				local h = (math.abs(cf.RightVector.Y) * v.Size.X + math.abs(cf.UpVector.Y) * v.Size.Y + math.abs(cf.LookVector.Y) * v.Size.Z) / 2
				top = math.max(top, cf.Y + h)
			end
		end
		print(string.format("MO sits %s (%s): %.2f studs off their seat, %.2f under the roof", id, name, (is.Position - want.Position).Magnitude, (cab.hip.Y + cab.roof) * k - top))
	end
end

local function seats()
	local road = Landscape.ROADS[ROAD]
	local a, b = road[FROM], road[FROM + 3]
	local _, y = Landscape.road(a[1], a[2])
	local at = CFrame.lookAt(Vector3.new(a[1], y + 4, a[2]), Vector3.new(b[1], y + 4, b[2]))
	for _, id in { "stallion", "civic", "miata", "lambo", "cw_van_n", "kingsway" } do
		print("MO put", put:InvokeServer(at, true, id))
		task.wait(5)
		local car = player.Character:FindFirstChild("Car")
		local driver = car and car:FindFirstChild("Driver")
		print(string.format("MO seat %s: car %s, driver %s, %d parts", id, tostring(car and car:GetAttribute("Model")), tostring(driver ~= nil), if driver then #driver:GetDescendants() else 0))
		seated(id)
		local root = player.Character.HumanoidRootPart
		for _, from in { { " front", Vector3.new(-3, 4, -11) }, { " side", Vector3.new(-9, 3.5, -1) } } do
			player:SetAttribute("MoAt", id .. from[1])
			view = function()
				local cf = root.CFrame
				return CFrame.lookAt(cf * from[2], cf.Position)
			end
			task.wait(4)
		end
	end
	view = nil
	-- (Out, and back in: the real avatar back whole, and just the one driver.)
	local function drivers()
		local n = 0
		for _, v in workspace:GetDescendants() do
			if v.Name == "Driver" and v:IsA("Model") then
				n += 1
			end
		end
		return n
	end
	put:InvokeServer(at, false)
	task.wait(3)
	local hidden = 0
	for _, v in player.Character:GetDescendants() do
		if v:IsA("BasePart") and v.Name ~= "HumanoidRootPart" and (v.Transparency > 0.9 or v.LocalTransparencyModifier > 0.9) then
			hidden += 1
		end
	end
	print("MO out: drivers left", drivers(), "parts of the avatar still hidden", hidden)
	-- (The car's own, and the driver's copy of it that's drawn: two in all.)
	print("MO back in", put:InvokeServer(at, true, "miata"))
	task.wait(5)
	print("MO back in: drivers", drivers(), "(two is right: the car's and its drawn copy's)")
	for _, id in { "monoposto" } do
		print("MO put", put:InvokeServer(at, true, id))
		task.wait(4)
		print("MO no seat in", id, ": drivers", drivers(), "(none is right)")
	end
	put:InvokeServer(at, false)
	print("MOEND seats")
end

local function snow()
	local Folk = require(Shared:WaitForChild("SnowFolk"))
	local Skiers = require(Shared:WaitForChild("SnowSkiers"))
	local seen = 0
	for _, f in Folk.people() do
		if f.kind == "skate" and seen == 0 then
			local x, y, z = Folk.at(f, 0)
			print("MO put", put:InvokeServer(CFrame.new(x, y + 5, z), false))
			seen = 1
		end
	end
	task.wait(12)
	local function watch(name, person, off)
		local head = person and person.fig.bits[1].part
		if not head then
			print("MO nobody:", name)
			return
		end
		player:SetAttribute("MoAt", name)
		local at = head.Position
		view = function()
			at = at:Lerp(head.Position, 0.25)
			return CFrame.lookAt(at + off, at - Vector3.new(0, 1.5, 0))
		end
		local ms, worst = frames(10)
		print(string.format("MO %s: %.1f ms a frame, worst %.1f", name, ms, worst))
	end
	local folk = require(Client:WaitForChild("SnowLife"))._folk()
	local n = 0
	for _, f in folk do
		if f.one.kind == "skate" and n < 2 then
			n += 1
			watch("skater " .. n, f, Vector3.new(8, 2, 9))
		end
	end
	for _, board in { false, true } do
		for _, f in require(Client:WaitForChild("SnowSkiers"))._folk() do
			local s = Skiers.at(f.one, workspace:GetServerTimeNow(), true)
			if s.mode == "ski" and (f.one.board == true) == board then
				put:InvokeServer(CFrame.new(s.x + 12, s.y + 8, s.z), false)
				task.wait(3)
				watch(if board then "snowboarder" else "skier", f, Vector3.new(9, 3, 10))
				break
			end
		end
	end
	view = nil
	print("MOEND snow")
end

player:GetAttributeChangedSignal("MoRun"):Connect(function()
	local v = player:GetAttribute("MoRun")
	if type(v) ~= "string" or v == "" then
		return
	end
	player:SetAttribute("MoRun", nil)
	view = nil
	if v ~= "stop" then
		if v == "driver" then
			task.spawn(car, "miata", true)
		else
			task.spawn(if v == "car" then car elseif v == "snow" then snow elseif v == "seats" then seats else people)
		end
	end
end)
print("MO client ready")
