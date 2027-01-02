--!nocheck
-- The animation pass's Studio check, on the player's screen (see motionbuild.py). Set on the player:
--   MoRun  "people"  stands in a Velora street; the camera walks beside a walker of each body style
--                    (20 s each), then says the frame time and what drawing a person costs, old and new
--          "car"     drives a hilly road by itself (away, slalom, brakes), filmed from the side
--          "driver"  the same drive in an open car, filmed close on its driver
--          "snow"    Snowcrest: two skaters on the rink, then a skier and a snowboarder (10 s each)
--          "seats"   in the driver's seat of six kinds of car, from the front and the side (8 s each), then out
--          "doors"   the driver's door of five cars open and shut (one in a patterned skin), then getting
--                    out of and back into the player's own car
--          "mine"    (after it) the player's own car of the same models, out and in;
--          "moves"   on foot: standing, sprinting, jumping, a chest, snow, emotes, wind; then a town building and an arrest (3 min)
--          "friend"  (motiontour.server starts it) a stand-in for another player gets in and out of a car;
--                    says every change seen of it and what was ever wrong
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

local SHORT = false -- (only what a second look's for: motionbuild.py --short)
local town, arrest -- (run after the player's moves)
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

-- The driver's door, close up: open and held, then shut. Says what's drawn in its place and that all
-- of it is gone again after.
local function doors(warming, swapping)
	local CarDoor = require(Client:WaitForChild("CarDoor"))
	local CarDrive = require(Client:WaitForChild("CarDrive"))
	local GetIn = require(Client:WaitForChild("GetIn"))
	local Skins = require(Shared.Models.Skins)
	local store = require(Shared.Game.store)
	local remote = RS:WaitForChild("Cartopia"):WaitForChild("GetIn")
	local road = Landscape.ROADS[ROAD]
	local a, b = road[FROM], road[FROM + 3]
	local _, y = Landscape.road(a[1], a[2])
	local at = CFrame.lookAt(Vector3.new(a[1], y + 4, a[2]), Vector3.new(b[1], y + 4, b[2]))
	local function drawn()
		local folder = workspace:FindFirstChild("CarDoor")
		local n, off = 0, 0
		for _, v in if folder then folder:GetDescendants() else {} do
			n += if v:IsA("BasePart") then 1 else 0
		end
		local car = CarDrive.drawn()
		for _, v in if car then car:GetDescendants() else {} do
			off += if v:IsA("BasePart") and v.LocalTransparencyModifier > 0.9 then 1 else 0
		end
		return n, off
	end
	-- (From behind the driver's shoulder, level with the handle: side 1 is the car's +X, its left.)
	local function from(side, back, up, out)
		local root = player.Character.HumanoidRootPart
		view = function()
			local cf = root.CFrame
			return CFrame.lookAt(cf * Vector3.new(-side * out, up, back), cf * Vector3.new(0, 0, 0))
		end
	end
	-- (MoRun = "warm": fresh cars' first openings, close up.)
	if warming then
		do
			for _, id in { "stallion", "cw_van_n", "bug", "rally", "charger", "salon", "hellcat", "zenith", "shaggy", "fulmine", "miata", "stretch" } do
				put:InvokeServer(at, true, id)
				task.wait(1.5)
				pcall(function()
					remote:InvokeServer("door", { model = id })
				end)
				local t0 = os.clock()
				while not CarDoor.ready(id) and os.clock() - t0 < 8 do
					task.wait(0.1)
				end
				task.wait(1)
				local car = CarDrive.drawn()
				local name = `first {id}`
				from(CarDoor.side(), 6, 2.5, 9)
				task.wait(0.8)
				print("MO warm", name, "ready", CarDoor.ready(id), "drawn", car ~= nil)
				if car and CarDoor.ready(id) then
					player:SetAttribute("MoAt", name .. " open")
					CarDoor.open(car, id)
					task.wait(1.2)
					CarDoor.shut()
					task.wait(0.6)
				end
			end
		end
		view = nil
		print("MOEND warm")
		return
	end
	-- (MoRun = "swap": cars first turning up, the limo's side with its door open, then in and out twelve times: what goes wrong may only do so one time in three.)
	if swapping then
		for _, id in { "charger", "cw_van_n", "stretch" } do
			from(1, 6, 2.5, 12)
			player:SetAttribute("MoAt", `turns up {id}`)
			put:InvokeServer(at, true, id)
			task.wait(2.5)
		end
		pcall(function()
			remote:InvokeServer("door", { model = "stretch" })
		end)
		task.wait(3)
		local limo = CarDrive.drawn()
		from(1, 9, 2.5, 9)
		if limo then
			player:SetAttribute("MoAt", "stretch open")
			print("MO stretch", CarDoor.ready("stretch"), CarDoor.open(limo, "stretch"))
			task.wait(3)
			CarDoor.shut()
			task.wait(1.2)
		end
	end
	for _, c in if swapping then {} else { { "stallion" }, { "civic" }, { "civic", true }, { "lambo" }, { "cw_van_n" } } do
		local id, skin = c[1], c[2]
		print("MO put", put:InvokeServer(at, true, id))
		pcall(function()
			remote:InvokeServer("door", { model = id })
		end)
		local t0 = os.clock()
		while not CarDoor.ready(id) and os.clock() - t0 < 8 do
			task.wait(0.2)
		end
		task.wait(3)
		local car = CarDrive.drawn()
		print("MO door", id, "ready", CarDoor.ready(id), "drawn", car ~= nil)
		if not (car and CarDoor.ready(id)) then
			continue
		end
		if skin then
			Skins.apply(car, "hexcore", nil)
		end
		local name = id .. if skin then " skin" else ""
		from(CarDoor.side(), 6, 2.5, 9)
		player:SetAttribute("MoAt", name .. " shut")
		task.wait(1.5)
		local _, before = drawn()
		CarDoor.open(car, id)
		from(CarDoor.side(), 6, 2.5, 9)
		task.wait(1)
		local n, off = drawn()
		print(string.format("MO door %s open: %d pieces up, %d of the car's parts hidden", name, n, off - before))
		player:SetAttribute("MoAt", name .. " open")
		task.wait(3)
		from(CarDoor.side(), -6, 2.5, 9)
		player:SetAttribute("MoAt", name .. " open front")
		task.wait(2)
		CarDoor.shut()
		task.wait(1.2)
		n, off = drawn()
		print(string.format("MO door %s shut: %d pieces left, %d parts still hidden (none is right)", name, n, off - before))
	end
	-- The way a player does it, in the car they own. (Every change of what there is of the car, as it happens.)
	local last, t0 = "", os.clock()
	local watch = game:GetService("RunService").RenderStepped:Connect(function()
		local real = player.Character and player.Character:FindFirstChild("Car")
		local n = 0
		for _, d in if real then real:GetDescendants() else {} do
			n += if d:IsA("BasePart") then 1 else 0
		end
		local f = workspace:FindFirstChild("ParkedCar")
		local now = string.format("driving %s, real car %s (%d parts), copy %s, parked %d, door %s", tostring(player:GetAttribute("Driving")),
			tostring(real ~= nil), n, tostring(CarDrive.drawn() ~= nil), if f then #f:GetChildren() else 0, tostring(CarDoor.isOpen()))
		if now ~= last then
			last = now
			print(string.format("MO %.3f %s: %s", os.clock() - t0, tostring(player:GetAttribute("MoAt")), now))
		end
	end)
	put:InvokeServer(at, false)
	task.wait(1)
	local own = (store.useGame.getState().cars or {})[1]
	print("MO own car", own and own.uid, own and GetIn.spawn(own.uid))
	task.wait(4)
	for round = 1, if swapping then 12 else 1 do
		player:SetAttribute("MoAt", `getting out {round}`)
		from(CarDoor.side(), 9, 4, 12)
		task.wait(1)
		local still = workspace.CurrentCamera.CFrame
		view = function()
			return still
		end
		GetIn.exit()
		task.wait(2.5)
		local uid = GetIn.parked()
		local folder = workspace:FindFirstChild("ParkedCar")
		local parked = folder and uid and folder:FindFirstChild(uid)
		print("MO out: parked", parked ~= nil, "door still up", CarDoor.isOpen(), "(false is right)")
		if parked then
			player:SetAttribute("MoAt", `getting in {round}`)
			GetIn.enter(uid, parked)
			if round % 4 == 0 then
				-- (Every fourth time straight off down the road, before the car's had time to be drawn.)
				player:SetAttribute("MoAt", `getting in and off {round}`)
				local t1 = os.clock()
				while os.clock() - t1 < 1.2 do
					CarDrive.setSpeed(math.min(25, (os.clock() - t1) * 40))
					task.wait()
				end
			end
			task.wait(3)
			local n, off = drawn()
			print("MO back in:", GetIn.riding() == uid, "door still up", CarDoor.isOpen(), "pieces", n, "hidden", off)
		end
	end
	watch:Disconnect()
	view = nil
	print(if swapping then "MOEND swap" else "MOEND doors")
end

-- The biggest piece of a car to be seen (not its driver): the same one of the same model each time.
local function spot(m)
	local best, size = nil, 0
	for _, d in if m then m:GetDescendants() else {} do
		if d:IsA("BasePart") and d.Transparency < 0.9 and d.LocalTransparencyModifier < 0.5 and d.Size.Magnitude > size and not d:FindFirstAncestor("Driver") then
			best, size = d, d.Size.Magnitude
		end
	end
	return if best then best.Position else nil
end
-- Where each car belongs: where it's stood still for a second. Says how far off it is, once that's known.
local function placer()
	local home, last, since = {}, {}, {}
	return function(key, p)
		local now = os.clock()
		if not last[key] or (p - last[key]).Magnitude > 0.3 then
			last[key], since[key] = p, now
		end
		if not home[key] and now - since[key] > 1 then
			home[key] = p
		end
		return if home[key] then ((p - home[key]) * Vector3.new(1, 0, 1)).Magnitude else 0 -- (not up or down: with the door open the biggest piece is another)
	end
end

-- What a friend sees as somebody gets in and out (server/LeftCars, client/OtherBoarding).
local function friend()
	local other = { Character = workspace:WaitForChild("StandIn", 20) }
	-- (From the driver's side, near enough to see the door: from the front one time, the back the next.)
	local Catalog = require(Shared.Models.Catalog)
	local models = string.split(workspace:GetAttribute("MoModels") or "civic,miata", ",")
	view = function()
		local at, round = workspace:GetAttribute("MoCar"), workspace:GetAttribute("MoRound") or 1
		local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if not at or not root then
			return nil
		end
		if (root.Position - at.Position).Magnitude > 9 then
			at = at.Rotation + root.Position - Vector3.new(0, 3, 0) -- (driven off)
		end
		local id = models[math.ceil(round / 3)]
		local how = Catalog.DOORS[id] or (Catalog.CLIMBS or {})[id]
		local look = at * Vector3.new(0, 3, 0)
		return CFrame.lookAt(at * Vector3.new((if how then how.side else 1) * 14, 6.5, if round % 3 == 2 then -7 else 7), look)
	end
	local function count(m)
		local n = 0
		for _, d in if m then m:GetDescendants() else {} do
			if d:IsA("BasePart") and d.Transparency < 0.9 and d.LocalTransparencyModifier < 0.5 then
				n += 1
			end
		end
		return n
	end
	local last, t0, none, two, nobody, twice = "", os.clock(), 0, 0, 0, 0
	local seenCar, frame, slow = false, 0, 0
	local lost, short, most, moved, lastRoot = 0, 0, {}, 0, nil
	local off = placer()
	local watch = RunService.RenderStepped:Connect(function(dt)
		-- (Nothing over the picture.)
		for _, g in player.PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "TestBuild" then
				g.Enabled = false
			end
		end
		local c = other.Character
		local car = c and c:FindFirstChild("Car")
		local f = workspace:FindFirstChild("LeftCars")
		-- (The car they've just left is drawn by a copy of it for a moment: client/OtherBoarding.)
		local left = f and f:GetChildren()[1]
		local twin = workspace:FindFirstChild("LeavingCar")
		if twin and count(twin) > 3 then
			left = twin
		end
		local figure, door = workspace:FindFirstChild("GettingIn"), workspace:FindFirstChild("CarDoor")
		local a, b, k = count(car), count(left), count(door)
		local driver = car and car:FindFirstChild("Driver")
		local head = c and c:FindFirstChild("Head")
		local sliding = workspace:FindFirstChild("GettingOut")
		local foot = head ~= nil and head.Transparency < 0.5 and head.LocalTransparencyModifier < 0.5
		local there = figure ~= nil or count(driver) > 0 or count(sliding) > 0 or foot
		twice += if (if figure then 1 else 0) + (if count(driver) > 0 then 1 else 0) + (if count(sliding) > 0 then 1 else 0) + (if foot then 1 else 0) > 1 then 1 else 0
		seenCar = seenCar or a > 3
		if seenCar then
			frame += 1
			slow += if dt > 1 / 40 then 1 else 0
			none += if a + b + k <= 3 then 1 else 0
			two += if a > 3 and b > 3 then 1 else 0
			nobody += if there then 0 else 1
			local round, ground = workspace:GetAttribute("MoRound") or 1, workspace:GetAttribute("MoCar")
			for name, one in { driven = car, left = left } do
				local n = if name == "driven" then a - count(driver) else b
				local p = if n > 3 then spot(one) else nil
				if p then
					local key = name .. tostring(math.ceil(round / 3))
					most[key] = math.max(most[key] or 0, n)
					-- (As it sits in the car's place, which moves a little each time; the same for driven and left.)
					local by = if round % 3 == 0 then 0 else off(math.ceil(round / 3), ground:PointToObjectSpace(p))
					if by > 1.5 then
						lost += 1
						local r = c and c:FindFirstChild("HumanoidRootPart")
						print(string.format("MO %.3f %s car %.1f studs off its place; the avatar is at %s from it", os.clock() - t0, name, by, if r then tostring(ground:PointToObjectSpace(r.Position)) else "nowhere"))
					end
					if n < most[key] * 0.7 then
						short += 1
						print(string.format("MO %.3f %s car has %d of %d pieces", os.clock() - t0, name, n, most[key]))
					end
				end
			end
			local r = c and c:FindFirstChild("HumanoidRootPart")
			if r then
				-- (One jump into the seat and one out of it each time is how the game does it.)
				if lastRoot and (r.Position - lastRoot).Magnitude > 3 then
					moved += 1
					print(string.format("MO %.3f the friend's avatar moved %.1f studs in a frame", os.clock() - t0, (r.Position - lastRoot).Magnitude))
				end
				lastRoot = r.Position
			end
			if f and #f:GetChildren() > 1 then
				print(string.format("MO %.3f %d cars left standing", os.clock() - t0, #f:GetChildren()))
			end
		end
		local now = string.format("driven %d, left %d, door %d, standing copy %s, at the wheel %s, sliding out %s, on foot %s", if a > 3 then 1 else 0, if b > 3 then 1 else 0,
			if k > 0 then 1 else 0, tostring(figure ~= nil), tostring(count(driver) > 0), tostring(count(sliding) > 0), tostring(foot))
		if now ~= last then
			last = now
			print(string.format("MO %.3f round %s: %s", os.clock() - t0, tostring(workspace:GetAttribute("MoRound")), now))
		end
	end)
	task.wait(4 + (workspace:GetAttribute("MoRounds") or 6) * 9.9)
	watch:Disconnect()
	view = nil
	print(string.format("MO friend: %d frames (%d slow), no car %d, two cars %d, nobody %d, there twice %d, car out of place %d, short of pieces %d, avatar jumps %d", frame, slow, none, two, nobody, twice, lost, short, moved))
	print("MOEND friend watcher")
end

-- The player's own car, of each model there's a stand-in for: out of it and back in, twice, and whether
-- there's one car and one of them to be seen in every frame of it.
local function mine()
	local CarDoor = require(Client:WaitForChild("CarDoor"))
	local CarDrive = require(Client:WaitForChild("CarDrive"))
	local GetIn = require(Client:WaitForChild("GetIn"))
	local store = require(Shared.Game.store)
	local road = Landscape.ROADS[ROAD]
	local a, b = road[FROM], road[FROM + 3]
	local _, y = Landscape.road(a[1], a[2])
	local at = CFrame.lookAt(Vector3.new(a[1], y + 4, a[2]), Vector3.new(b[1], y + 4, b[2]))
	local function count(m)
		local n = 0
		for _, d in if m then m:GetDescendants() else {} do
			if d:IsA("BasePart") and d.Transparency < 0.9 and d.LocalTransparencyModifier < 0.5 then
				n += 1
			end
		end
		return n
	end
	local on, last, t0 = false, "", os.clock()
	local frame, none, nobody, twice, two, lost = 0, 0, 0, 0, 0, 0
	local off = placer()
	local watch = RunService.RenderStepped:Connect(function()
		for _, g in player.PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "TestBuild" then
				g.Enabled = false
			end
		end
		if not on then
			return
		end
		local c = player.Character
		local real, copy = c and c:FindFirstChild("Car"), CarDrive.drawn()
		local parked = workspace:FindFirstChild("ParkedCar")
		local wheel = count(real and real:FindFirstChild("Driver")) + (if copy ~= real then count(copy and copy:FindFirstChild("Driver")) else 0)
		local cars = count(real) + (if copy ~= real then count(copy) else 0) - wheel + count(parked)
		local head = c and c:FindFirstChild("Head")
		local foot = head ~= nil and head.Transparency < 0.5 and head.LocalTransparencyModifier < 0.5
		local figure = count(workspace:FindFirstChild("GettingIn"))
		local people = (if wheel > 0 then 1 else 0) + (if foot then 1 else 0) + (if figure > 0 then 1 else 0)
		frame += 1
		none += if cars <= 3 then 1 else 0
		nobody += if people == 0 then 1 else 0
		twice += if people > 1 then 1 else 0
		local up = 0
		for name, m in { real = real, drawn = if copy ~= real then copy else nil, parked = parked } do
			local p = if count(m) - count(m:FindFirstChild("Driver")) > 3 then spot(m) else nil
			if p then
				up += 1
				local by = off(workspace:GetAttribute("MoOwnNow"), p)
				if by > 1.5 then
					lost += 1
					print(string.format("MO %.3f own %s car %.1f studs off its place", os.clock() - t0, name, by))
				end
			end
		end
		if up > 1 then
			two += 1
			print(string.format("MO %.3f %d of your own cars to be seen at once", os.clock() - t0, up))
		end
		local now = string.format("car parts %d, door %s, at the wheel %s, on foot %s, standing copy %s", cars, tostring(CarDoor.isOpen()), tostring(wheel > 0), tostring(foot), tostring(figure > 0))
		if now ~= last then
			last = now
			print(string.format("MO %.3f %s: %s", os.clock() - t0, tostring(player:GetAttribute("MoAt")), now))
		end
	end)
	-- (Out of the view over the town: no car can be called from there.)
	require(Client:WaitForChild("TownCamera")).setWalking(true, true)
	local own = (store.useGame.getState().cars or {})[1]
	for _, id in string.split(workspace:GetAttribute("MoModels") or "", ",") do
		on = false
		view = nil
		workspace:SetAttribute("MoOwnNow", id)
		put:InvokeServer(at, false, id)
		task.wait(11) -- (A car can be called once in ten seconds.)
		print("MO mine", id, own and GetIn.spawn(own.uid, function(why)
			print("MO mine says", why)
		end))
		task.wait(4)
		local side = CarDoor.side()
		for round = 1, 2 do
			local cf = player.Character.HumanoidRootPart.CFrame
			local still = CFrame.lookAt(cf * Vector3.new(-side * 13, 5, 9), cf.Position)
			view = function()
				return still
			end
			on = true
			player:SetAttribute("MoAt", `{id} getting out {round}`)
			task.wait(0.5)
			GetIn.exit()
			task.wait(2.5)
			local uid = GetIn.parked()
			local folder = workspace:FindFirstChild("ParkedCar")
			local parked = folder and uid and folder:FindFirstChild(uid)
			print("MO mine out", id, "parked", parked ~= nil, "door still up", CarDoor.isOpen())
			if parked then
				player:SetAttribute("MoAt", `{id} getting in {round}`)
				GetIn.enter(uid, parked)
				task.wait(3)
				print("MO mine in", id, GetIn.riding() == uid, "door still up", CarDoor.isOpen())
			end
		end
		-- (In and straight out again.)
		GetIn.exit()
		task.wait(2.5)
		local uid = GetIn.parked()
		local folder = workspace:FindFirstChild("ParkedCar")
		local parked = folder and uid and folder:FindFirstChild(uid)
		if parked then
			player:SetAttribute("MoAt", `{id} in and straight out`)
			task.spawn(GetIn.enter, uid, parked)
			task.wait(0.5)
			print("MO mine hop", id, "riding", GetIn.riding())
			GetIn.exit()
			task.wait(3)
			print("MO mine hopped", id, "riding", GetIn.riding(), "parked", GetIn.parked(), "door still up", CarDoor.isOpen(), "copies left", workspace:FindFirstChild("GettingIn"), workspace:FindFirstChild("GettingOut"))
		end
	end
	watch:Disconnect()
	view = nil
	print(string.format("MO mine: %d frames, no car %d, two cars %d, nobody %d, there twice %d, car out of place %d", frame, none, two, nobody, twice, lost))
	print("MOEND mine")
end

-- One of their town's buildings turned where it stands (it lands), then sunk.
function town()
	local Remote = require(Client:WaitForChild("Remote"))
	local BuildLand = require(Client:WaitForChild("BuildLand"))
	local store = require(Shared.Game.store)
	player:SetAttribute("MoAt", "town")
	TownCamera.setWalking(false)
	task.wait(5)
	local function find(uid)
		for _, m in workspace:GetDescendants() do
			if m:IsA("Model") and m:GetAttribute("Uid") == uid and m:FindFirstChild("Hit") then
				return m
			end
		end
		return nil
	end
	local done = 0
	for _, b in store.useGame.getState().buildings or {} do
		local m = find(b.uid)
		if m and done < 2 then
			local hit = m.Hit
			local p, size = hit.Position, hit.Size
			view = function()
				return CFrame.lookAt(p + Vector3.new(size.X * 1.1 + 12, size.Y * 0.9 + 12, size.Z * 1.1 + 12), p)
			end
			task.wait(1.5)
			player:SetAttribute("MoAt", `turning {b.def}`)
			local ok = Remote.act("moveBuilding", b.uid, b.x, b.z, ((b.rot or 0) + 1) % 4)
			local seen, t0 = 0, os.clock()
			while os.clock() - t0 < 2 do
				RunService.RenderStepped:Wait()
				seen += if #BuildLand._ones > 0 then 1 else 0
			end
			local now = find(b.uid)
			print("MO town turned", b.def, ok, "frames landing", seen, "still there", now ~= nil)
			if ok and now then
				done += 1
				player:SetAttribute("MoAt", `sinking {b.def}`)
				print("MO town sinks for", BuildLand.sink(now))
				task.wait(1.6)
			end
		end
	end
	print("MOEND town", done)
end

-- Stood in the street with one star: an officer out of their door, and the arrest.
function arrest()
	local Police = require(Client:WaitForChild("Police"))
	TownCamera.setWalking(true, true)
	local x, z = CityStreets.toWorld(d, d.xs[9], (d.zs[5] + d.zs[6]) / 2)
	put:InvokeServer(CFrame.new(x, d.y + 4, z), false)
	player:SetAttribute("MoAt", "arrest")
	local t0 = os.clock()
	while #Police._cops == 0 and os.clock() - t0 < 12 do
		task.wait(0.2)
	end
	local c = Police._cops[1]
	if not c then
		print("MOEND arrest: no patrol car", Police.allowedHere())
		return
	end
	c.x, c.z = CityStreets.toWorld(d, d.xs[9], (d.zs[5] + d.zs[6]) / 2 - 90)
	view = function()
		-- (Looking at the car's left side, where the door is, from the front.)
		local f = Vector3.new(math.sin(c.a), 0, math.cos(c.a))
		local s = Vector3.new(f.Z, 0, -f.X)
		local at = if c.officer then Vector3.new(c.officer.x, c.officer.y + 3, c.officer.z) else Vector3.new(c.x, d.y + 3, c.z)
		return CFrame.lookAt(at + f * 13 + s * 13 + Vector3.new(0, 5, 0), at)
	end
	Police._setStars(1)
	t0 = os.clock()
	local out, back = nil, nil
	while os.clock() - t0 < 32 do
		RunService.RenderStepped:Wait()
		if c.officer and not out then
			out = os.clock() - t0
			player:SetAttribute("MoAt", "officer out")
		elseif out and not c.officer and not back then
			back = os.clock() - t0
		end
		if back and os.clock() - t0 > back + 2 then
			break
		end
	end
	print("MOEND arrest: officer out at", out, "back in at", back, "stars", Police.state().stars)
	Police._setStars(0)
end

-- The player's own moves on a bit of floor put up over the road: standing still on paving, a sprint through two
-- bends, a stop and two jumps, opening a chest by its own [E] prompt, standing in snow, a sprint off over it.
local function moves()
	local Motion = require(Client:WaitForChild("AvatarMotion"))
	local Reach = require(Client:WaitForChild("Reach"))
	local road = Landscape.ROADS[ROAD]
	local a = road[FROM]
	local _, y = Landscape.road(a[1], a[2])
	local base = CFrame.new(a[1], y + 160, a[2])
	local folder = Instance.new("Folder")
	folder.Name = "MoFloor"
	local function part(size, cf, colour, material)
		local p = Instance.new("Part")
		p.Anchored, p.Size, p.CFrame, p.Color, p.Material = true, size, base * cf, Color3.fromHex(colour), material
		p.Parent = folder
		return p
	end
	part(Vector3.new(160, 2, 160), CFrame.new(0, -1, 0), "#9a958c", Enum.Material.Concrete)
	part(Vector3.new(160, 2, 120), CFrame.new(0, -1, 140), "#f4f8ff", Enum.Material.Snow)
	part(Vector3.new(160, 2, 60), CFrame.new(0, -1, -110), "#5f8a3a", Enum.Material.Grass)
	local chest = part(Vector3.new(3.4, 2.2, 2), CFrame.new(20, 1.1, 0), "#8a4b22", Enum.Material.WoodPlanks)
	folder.Parent = workspace
	put:InvokeServer(base * CFrame.new(0, 4, 0), false)
	require(Client:WaitForChild("TownCamera")).setWalking(true, true)
	local hide = RunService.RenderStepped:Connect(function()
		for _, g in player.PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "TestBuild" and g.Name ~= "ProximityPrompts" then
				g.Enabled = false
			end
		end
	end)
	task.wait(6)
	local c = player.Character
	local human, root = c:FindFirstChildOfClass("Humanoid"), c.HumanoidRootPart
	local go, speed = Vector3.zero, 16
	RunService:BindToRenderStep("MoWalk", 4000, function()
		human.WalkSpeed = speed
		human:Move(go, false)
	end)
	local function at(name)
		player:SetAttribute("MoAt", name)
		print("MO at", name)
	end
	-- (`off`: where the camera is from them, in the floor's own directions.)
	local function follow(off, up)
		local seen = root.Position
		view = function()
			seen = seen:Lerp(root.Position, 0.35)
			return CFrame.lookAt(seen + off, seen + Vector3.new(0, up or 0, 0))
		end
	end
	local function face(cf)
		c:PivotTo(base * cf * CFrame.new(0, root.Size.Y / 2 + human.HipHeight, 0))
		root.AssemblyLinearVelocity = Vector3.zero
	end
	local joint = c:FindFirstChild("LeftUpperLeg") and (c.LeftUpperLeg:FindFirstChild("LeftHip"))
	print("MO body", human.RigType.Name, "joints", joint and joint.ClassName, "set", Motion._sets[player] ~= nil)
	-- (Its shape, in studs: what a pose looks like hangs on it.)
	for _, n in { "Head", "UpperTorso", "LowerTorso", "RightUpperArm", "RightLowerArm", "RightHand", "RightUpperLeg", "RightLowerLeg", "RightFoot" } do
		local v = c[n].Size
		print(string.format("MO   %s %.2f %.2f %.2f", n, v.X, v.Y, v.Z))
	end
	for _, v in c:GetChildren() do
		local h = v:IsA("Accessory") and v:FindFirstChild("Handle")
		if h then
			local o = c.Head.CFrame:PointToObjectSpace(h.Position)
			print(string.format("MO   worn: %.2f %.2f %.2f at %.2f %.2f %.2f from the head", h.Size.X, h.Size.Y, h.Size.Z, o.X, o.Y, o.Z))
		end
	end
	print(string.format("MO   hips %.2f over the floor", human.HipHeight))
	-- Stands for `secs`, and says what went on.
	local function stand(name, secs)
		at(name)
		local l, r = c.LeftFoot, c.RightFoot
		local slid, jump, hug, lean, last, apart = 0, 0, 0, 0, nil, 0
		local from, t0 = nil, os.clock()
		while os.clock() - t0 < secs do
			RunService.RenderStepped:Wait()
			local s = Motion._sets[player]
			local now = { l.Position, r.Position }
			if s and os.clock() - t0 > 1 then
				from = from or now
				slid = math.max(slid, (now[1] - from[1]).Magnitude, (now[2] - from[2]).Magnitude)
				lean, hug = math.max(lean, math.abs(s.idle.lean)), math.max(hug, s.idle.hug)
			end
			local up = root.CFrame:ToObjectSpace(c.UpperTorso.CFrame)
			if s and s.idle.hug == 1 then
				apart = math.max(apart, (c.LeftHand.Position - c.RightHand.Position).Magnitude)
			end
			if last then
				jump = math.max(jump, (up.Position - last.Position).Magnitude)
			end
			last = up
		end
		local s = Motion._sets[player]
		print(string.format("MO %s: free %s, cold %s, leant %.2f, hugged %.2f, feet moved %.3f, chest at most %.3f in a frame, warming hands %.2f apart", name, tostring(s and s.free), tostring(s and s.cold), lean, hug, slid, jump, apart))
		for _, t in human:FindFirstChildOfClass("Animator"):GetPlayingAnimationTracks() do
			print("MO   playing", t.Name, t.Animation and t.Animation.AnimationId, string.format("%.2f", t.WeightTarget))
		end
	end
	face(CFrame.Angles(0, math.pi, 0))
	follow(Vector3.new(2, 1.5, 9))
	if not SHORT then
		stand("standing", 14)
	end
	at("sprint and bends")
	follow(Vector3.new(11, 3, 9))
	speed = 26
	local t0, n, worst = os.clock(), 0, 0
	while os.clock() - t0 < (if SHORT then 3 else 6) do
		local t = os.clock() - t0
		local h = if t < 1.2 then 0 elseif t < 2.8 then (t - 1.2) * 1.9 elseif t < 4.6 then 3.04 - (t - 2.8) * 1.9 else -0.38
		go = Vector3.new(-math.sin(h), 0, -math.cos(h))
		local dt = RunService.RenderStepped:Wait()
		n += 1
		worst = math.max(worst, dt)
	end
	print(string.format("MO sprint: %.1f frames a second, worst %.1f ms", n / (os.clock() - t0), worst * 1000))
	go = Vector3.zero
	at("stop")
	task.wait(1.2)
	for i = 1, if SHORT then 1 else 2 do
		at("jump " .. i)
		go = if i == 2 then Vector3.new(0, 0, 1) else Vector3.zero
		human:ChangeState(Enum.HumanoidStateType.Jumping) -- (Jump alone is undone by the player's own controls.)
		task.wait(1.5)
	end
	go = Vector3.zero
	-- The chest.
	face(CFrame.new(20, 0, 3) * CFrame.identity)
	follow(Vector3.new(7, 2.5, 4))
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText, prompt.RequiresLineOfSight, prompt.MaxActivationDistance = "Open", "Chest", false, 12
	prompt.Parent = chest
	task.wait(2)
	for i = 1, if SHORT then 0 else 2 do
		at("opening a chest " .. i)
		local began = false
		local seen = prompt.Triggered:Connect(function()
			began = true
		end)
		prompt:InputHoldBegin()
		task.wait()
		prompt:InputHoldEnd()
		local near, t1 = math.huge, os.clock()
		while os.clock() - t1 < 1.6 do
			RunService.RenderStepped:Wait()
			for _, h in { c.RightHand, c.LeftHand } do
				local p, half = chest.CFrame:PointToObjectSpace(h.Position), chest.Size / 2
				near = math.min(near, (p - Vector3.new(math.clamp(p.X, -half.X, half.X), math.clamp(p.Y, -half.Y, half.Y), math.clamp(p.Z, -half.Z, half.Z))).Magnitude)
			end
		end
		seen:Disconnect()
		print(string.format("MO chest %d: prompt worked %s, hand came within %.2f studs, reach over %s", i, tostring(began), near, tostring(Reach.mine == nil)))
	end
	prompt:Destroy()
	face(CFrame.new(0, 0, 110) * CFrame.Angles(0, math.pi, 0))
	follow(Vector3.new(2, 1.5, 9))
	task.wait(0.5)
	stand("standing in snow", 14)
	at("sprint on snow")
	follow(Vector3.new(11, 3, 9))
	go = Vector3.new(0, 0, 1)
	task.wait(1.6)
	go = Vector3.zero
	task.wait(1)
	face(CFrame.new(-60, 0, -110) * CFrame.Angles(0, -math.pi / 2, 0))
	at("sprint on grass")
	go = Vector3.new(1, 0, 0)
	task.wait(1.8)
	go = Vector3.zero
	task.wait(1)
	-- Waving, cheering and sitting, as the buttons do them.
	local Emotes = require(Client:WaitForChild("Emotes"))
	face(CFrame.new(0, 0, 0) * CFrame.Angles(0, math.pi, 0))
	follow(Vector3.new(4, 1.5, 9))
	task.wait(1)
	local function lowest()
		local low = math.huge
		for _, n in { "LeftFoot", "RightFoot", "LowerTorso" } do
			low = math.min(low, (base:PointToObjectSpace(c[n].Position)).Y - c[n].Size.Y / 2)
		end
		return low
	end
	for _, what in { "wave", "cheer", "sit" } do
		at(what)
		Emotes.play(what)
		local low, t1 = math.huge, os.clock()
		while os.clock() - t1 < 3.2 do
			RunService.RenderStepped:Wait()
			low = math.min(low, lowest())
		end
		if what == "sit" then
			for _, n in { "Left", "Right" } do
				local hand, shin = c[n .. "Hand"], c[n .. "LowerLeg"]
				local o = shin.CFrame:PointToObjectSpace(hand.Position)
				print(string.format("MO sit: %s hand %.2f in front of the shin's middle (it's %.2f thick), %.2f up it, %.2f across, %.2f under the chin", n, -o.Z, shin.Size.Z, o.Y, o.X, c.Head.Position.Y - c.Head.Size.Y / 2 - hand.Position.Y))
			end
		end
		print(string.format("MO %s: told %s, doing %s, lowest %.2f over the floor, hips %.2f", what, tostring(player:GetAttribute("Emote")), tostring(Motion._sets[player].emote.what), low, base:PointToObjectSpace(c.LowerTorso.Position).Y))
	end
	at("up and off")
	go = Vector3.new(0, 0, 1)
	task.wait(1)
	go = Vector3.zero
	task.wait(0.6)
	print("MO up: told", player:GetAttribute("Emote"), "doing", Motion._sets[player].emote.what)
	-- A tornado's wind, made up: from ahead, rising, then walking into it, then from the side.
	local real, wind, from = Motion.wind, 0, Vector3.new(0, 0, 1)
	Motion.wind = function()
		return wind, from
	end
	face(CFrame.new(0, 0, 0) * CFrame.Angles(0, math.pi, 0))
	follow(Vector3.new(9, 2, 6))
	at("wind rising")
	local t2 = os.clock()
	while os.clock() - t2 < 4 do
		wind = math.min(1, (os.clock() - t2) / 3)
		RunService.RenderStepped:Wait()
	end
	local b = Motion._sets[player].brace
	print(string.format("MO wind: braced %.2f, arm %.2f, hand %.2f from the head", b.on, b.arm, ((if b.side < 0 then c.LeftHand else c.RightHand).Position - c.Head.Position).Magnitude))
	at("walking into the wind")
	speed, go = 10, Vector3.new(0, 0, 1)
	task.wait(2)
	go = Vector3.zero
	at("wind from the side")
	from = Vector3.new(1, 0, 0)
	task.wait(2)
	Motion.wind = real
	task.wait(1.5)
	RunService:UnbindFromRenderStep("MoWalk")
	hide:Disconnect()
	view = nil
	folder:Destroy()
	print("MOEND moves")
	for name, fn in { town = town, arrest = arrest } do
		local ok, why = pcall(fn)
		print("MO", name, if ok then "ran" else why)
		view = nil
	end
	put:InvokeServer("done")
end

player:GetAttributeChangedSignal("MoRun"):Connect(function()
	local v = player:GetAttribute("MoRun")
	if type(v) ~= "string" or v == "" then
		return
	end
	player:SetAttribute("MoRun", nil)
	view = nil
	if v ~= "stop" then
		if v == "warm" then
			task.spawn(doors, true)
		elseif v == "swap" then
			task.spawn(doors, false, true)
		elseif v == "driver" then
			task.spawn(car, "miata", true)
		else
			task.spawn(if v == "car" then car elseif v == "friend" then friend elseif v == "mine" then mine elseif v == "moves" then moves elseif v == "snow" then snow elseif v == "seats" then seats elseif v == "doors" then doors else people)
		end
	end
end)
-- So nobody takes this for the game.
local gui = Instance.new("ScreenGui")
gui.Name, gui.DisplayOrder, gui.ResetOnSpawn = "TestBuild", 9999, false
local label = Instance.new("TextLabel")
label.AnchorPoint, label.Position, label.Size = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -8), UDim2.fromOffset(420, 34)
label.BackgroundColor3, label.TextColor3 = Color3.fromHex("#b3261e"), Color3.new(1, 1, 1)
label.Font, label.TextSize, label.Text = Enum.Font.GothamBold, 20, "TEST BUILD (Claude is checking cars)"
label.Parent = gui
gui.Parent = player:WaitForChild("PlayerGui", 30)
print("MO client ready")
