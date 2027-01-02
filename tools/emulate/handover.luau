--!nocheck
-- Gets in and out of a car (client/GetIn, client/CarDrive, client/CarDoor) frame by frame, with the server
-- answering soon or late and the car's parts turning up with it or well after, and checks what's to be seen
-- in every frame: each part of the car once, and never both its open door and its shut side. Roblox takes a
-- third of a second to draw a part it has just been given, and so does this. (In Studio, 2026-12-29, wheels
-- went missing for a moment, two cars showed one in the other, and a car stood shut behind its open door.)
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/handover.luau build/place.rbxl [car,car]

local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local DRAWING = 0.33 -- how long Roblox takes over a new part
local DT = 1 / 60
local clock = 0
Emu.clock = function()
	return clock
end
local sleeping = {}
local function wake(co)
	local ok, err = coroutine.resume(co)
	assert(ok, err)
end
Emu.task.wait = function(t)
	table.insert(sleeping, { at = clock + (t or 0), co = coroutine.running() })
	coroutine.yield()
	return t or 0
end
Emu.task.delay = function(t, fn, ...)
	local args = { ... }
	table.insert(sleeping, { at = clock + (t or 0), co = coroutine.create(function()
		fn(table.unpack(args))
	end) })
end
Emu.task.spawn = function(fn, ...)
	local co = coroutine.create(fn)
	local ok, err = coroutine.resume(co, ...)
	assert(ok, err)
	return co
end

-- The ground: a hand's breadth under where the car thinks it stands, on a hillside.
local LOW, ACROSS, ALONG = -0.15, 0.09, 0.06
pcall(roblox.implementMethod, "Workspace", "Raycast", function(_, from, way)
	return if way.X == 0 and way.Z == 0 then { Position = Vector3.new(from.X, LOW + from.X * ACROSS + from.Z * ALONG, from.Z), Normal = Vector3.new(-ACROSS, 1, -ALONG).Unit } else nil
end)
pcall(roblox.implementMethod, "Workspace", "BulkMoveTo", function(_, parts, cfs)
	for i, p in parts do
		p.CFrame = cfs[i]
	end
end)
pcall(roblox.implementMethod, "Humanoid", "Move", function() end)
pcall(roblox.implementMethod, "UserInputService", "GetFocusedTextBox", function()
	return nil
end)
local serve = nil
pcall(roblox.implementMethod, "RemoteFunction", "InvokeServer", function(_, op, spec)
	return serve(op, spec)
end)

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
-- (Roblox lets a script touch a part that's been destroyed; Lune stops there. So here they're only put away.)
-- (And no event ever fires in Lune: CarDrive hears of more of the car arriving through `arrived`.)
local arrived = nil
_G.carAdded = {
	Connect = function(_, fn)
		arrived = fn
		return { Disconnect = function() end }
	end,
}
for _, name in { "CarDrive", "CarDoor", "GetIn", "OtherBoarding" } do
	local module = Client[name]
	module.Source = string.gsub(string.gsub(module.Source, ":Destroy%(%)", ".Parent = nil"), "copy%.PrimaryPart = nil", "")
	module.Source = string.gsub(module.Source, "UserInputService%.MouseBehavior == Enum", "nil == Enum")
	module.Source = string.gsub(module.Source, "car%.DescendantAdded", "_G.carAdded")
end
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink", "GetIn" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart", "LevelPicture" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = RS
local steps = {}
Emu.onBind = function(_, name, _, fn)
	steps[name] = fn
end

local players = game:GetService("Players")
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
player.UserId = 3
player.Parent = players
players.LocalPlayer = player
local character = Instance.new("Model")
local root = Instance.new("Part")
-- (Lune keeps a part's Position apart from its CFrame.)
local function stand(cf)
	root.CFrame, root.Position = cf, cf.Position
end
root.Name = "HumanoidRootPart"
root.Size = Vector3.new(2, 2, 1)
stand(CFrame.new(6, 3, 0))
root.Transparency = 1
root.Parent = character
root.AssemblyLinearVelocity = Vector3.zero
local humanoid = Instance.new("Humanoid")
humanoid.Health = 100
humanoid.HipHeight = 2
humanoid.Parent = character
character.Parent = game.Workspace
player.Character = character

Emu.fakeMeshPacks(emu)
for _, m in emu.require(RS.Shared.Models.Meshes).MESHES do
	m.asset = if m.asset == 0 then 1 else m.asset
end
local Builder = emu.require(RS.Shared.Models.Builder)
Builder.loadMeshes(1)
Builder.previewMeshes = true
local TownCamera = emu.require(Client.TownCamera)
TownCamera.isWalking = function()
	return true
end
TownCamera.isPaused = function()
	return false
end
local pedal = nil -- (held forward: they drive straight off)
TownCamera.controls = function()
	return pedal
end
local FORWARD = { GetMoveVector = function()
	return Vector3.new(0, 0, -1)
end }
TownCamera.follow = function() end
local TownLife = emu.require(Client.TownLife)
TownLife.take = function()
	return nil
end
TownLife.give = function() end

local CarDrive = emu.require(Client.CarDrive)
local CarDoor = emu.require(Client.CarDoor)
Emu.frameTag = "drive"
CarDrive.start(function()
	return false
end)
CarDoor.start()
Emu.frameTag = "getin"
local GetIn = emu.require(Client.GetIn)
local physics = {}
for _, c in Emu.frames do
	if c.tag == "drive" then
		table.insert(physics, c.fn)
	end
end
assert(#physics == 1, `{#physics} physics steps`)

local function dim(d)
	local ok, v = pcall(function()
		return d.LocalTransparencyModifier
	end)
	return if ok and type(v) == "number" then v else 0
end

local born = {} -- (by id: Lune hands out a new value for the same part each time)
local function shows(p)
	if p.Transparency >= 1 then
		return false
	end
	local v = dim(p)
	if v >= 1 then
		return false
	end
	local id = p:GetDebugId()
	born[id] = born[id] or clock
	return v < 0.5 and clock - born[id] >= DRAWING
end

-- One frame, in Roblox's order. `look` sees it as it's drawn.
local ground = CFrame.new()
local beside = nil -- the car you're standing by
local function frame(look)
	clock += DT
	local due = {}
	for i = #sleeping, 1, -1 do
		if sleeping[i].at <= clock then
			table.insert(due, 1, table.remove(sleeping, i).co)
		end
	end
	for _, co in due do
		wake(co)
	end
	for _, c in table.clone(Emu.frames) do
		if c.on and c.tag == "getin" then
			c.fn(DT)
		end
	end
	-- (As client/GetIn does for the car you could get in or out of.)
	local car = CarDrive.drawn() or beside
	if car then
		CarDoor.near(car, car:GetAttribute("Model"))
	end
	steps.CarDrive(DT)
	steps.CarDoor(DT)
	if look then
		look()
	end
	physics[1](DT)
end

local Climb = emu.require(RS.Shared.Climb)
local CABINS = emu.require(RS.Shared.Models.Catalog).CABINS
local Seat = emu.require(game:GetService("ServerScriptService").Server.Driver)
local person = require("./r15")
-- Someone sitting in a car that's climbed into, as server/Driver seats them.
local function sitter(id, at, scale)
	local s, lean = Seat.scaleFor(person(1), CABINS[id], scale)
	local rig = person(s)
	Seat.place(rig, CABINS[id], scale, at, lean)
	rig:SetAttribute("Lean", lean)
	return rig
end
local WHEELS = emu.require(RS.Shared.Models.Catalog).WHEELS
local OtherBoarding = emu.require(Client.OtherBoarding)
local LeftCars = Instance.new("Folder")
LeftCars.Name = "LeftCars"
LeftCars.Parent = game.Workspace
-- Getting out, the server's news comes in any order.
local ORDERS = { "all at once", "their move first", "the car first", "that they're out first" }
local turnOut = 0
local ids = string.split(process.args[2] or "civic,stallion", ",")
for _, id in ids do
	Builder.loadDoor(id)
	local hasDoor, climb = CarDoor.has(id), Climb.of(id)
	assert(CarDoor.ready(id) or not hasDoor and climb, `{id}'s door isn't in`)
	for nth, slow in { { 0.05, 0 }, { 0.3, 0 }, { 0.05, 0.6 }, { 0.05, 0, 0.2 }, { 0.05, 0, 0.7 }, { 0.05, 0, 1.3 } } do
		-- (One of them alone, to run them side by side: CASE=1 to 6.)
		if process.env.CASE and tonumber(process.env.CASE) ~= nth then
			continue
		end
		turnOut = nth
		local answer, late, driver = slow[1], slow[2], slow[3]
		local how = `{id}, answer after {answer} s, its parts {late} s later{if driver then `, its driver after {driver} s` else ""}`
		local function build()
			local m = Builder.build(id)
			m:SetAttribute("Model", id)
			for i, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					p:SetAttribute("N", i)
				end
			end
			return m
		end
		-- (The server: sits the avatar in a car of its own, or stands it by the car.)
		serve = function(op)
			-- (Word for the others' screens: tools/emulate/boarding.luau.)
			if op ~= "enter" and op ~= "exit" then
				return true
			end
			Emu.task.wait(answer)
			if op == "exit" then
				local car = character:FindFirstChild("Car")
				turnOut += 1
				local order = ORDERS[turnOut % #ORDERS + 1]
				local beside = CFrame.new(7, 3, 0) * CFrame.Angles(0, math.pi, 0)
				local function leave()
					car.Parent = LeftCars
					local ok, err = pcall(OtherBoarding._came, car)
					if not ok then
						print("  came:", err)
					end
				end
				if order == "their move first" then
					stand(beside)
					Emu.task.wait(0.1)
					leave()
				elseif order == "the car first" then
					leave()
					Emu.task.wait(0.1)
				elseif order == "that they're out first" then
					player:SetAttribute("Driving", nil)
					Emu.task.wait(0.1)
					leave()
				else
					leave()
				end
				player:SetAttribute("Driving", nil)
				stand(beside)
				return true, ground, "own"
			end
			stand(ground * CFrame.new(0, 3.1, 0) * CFrame.Angles(0, math.pi, 0))
			local car = build()
			local bits = car:GetChildren()
			car:PivotTo(ground * CFrame.new(0, 0.1, 0))
			car.Name = "Car"
			if late > 0 then
				for _, p in bits do
					p.Parent = nil
				end
				Emu.task.delay(late, function()
					for _, p in bits do
						p.Parent = car
					end
				end)
			end
			car.Parent = character
			if driver then
				Emu.task.delay(driver, function()
					local rider = if climb then sitter(id, root.CFrame * CFrame.new(0, -3, 0) * CFrame.Angles(0, math.pi, 0), car:GetScale()) else Instance.new("Model")
					rider.Name = "Driver"
					local head = rider:FindFirstChild("Head") or Instance.new("Part")
					if not climb then
						head.Name = "Head"
						head.CFrame = root.CFrame
						head.Parent = rider
					end
					rider.Parent = car
					if arrived then
						arrived(head)
					end
				end)
			end
			player:SetAttribute("Driving", true)
			return true
		end
		local first = build()
		first:PivotTo(ground)
		first.Parent = game.Workspace
		local whole = {}
		for _, p in first:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 then
				whole[p:GetAttribute("N")] = p.Transparency > 0.05
			end
		end
		local cut, opened = {}, nil
		local bad, worst = {}, {}
		local phase = "standing"
		local empty, copies = 0, {}
		local wheel, rose = nil, 0
		local stoodAt = nil
		local hip, leap, climbed = nil, 0, {} -- how they go over its side: the furthest from their seat, by phase
		local function fault(what)
			local k = `{phase}: {what}`
			if not bad[k] then
				bad[k] = 0
				table.insert(worst, k)
			end
			bad[k] += 1
			if process.env.SAY then
				print(string.format("%.3f %s, door %s, copy %s", clock, k, tostring(CarDoor.isOpen()), tostring(CarDrive.drawn() ~= nil)))
			end
		end
		local function look()
			local seen, pieces = {}, 0
			for _, d in game.Workspace:GetDescendants() do
				-- (Put away: out of sight.)
				if d:IsA("BasePart") and d.CFrame.Position.Magnitude < 60 then
					local up = shows(d)
					local n = d:GetAttribute("N")
					if n and up then
						seen[n] = (seen[n] or 0) + 1
					elseif not n and up and d.Transparency <= 0.05 and d:FindFirstAncestor("CarDoor") then
						pieces += 1
					end
				end
			end
			-- (Who's getting in: by the car, or in it.)
			if string.find(phase, " in") and player:GetAttribute("Driving") and driver then
				local someone = game.Workspace:FindFirstChild("GettingIn")
				local copy = CarDrive.drawn()
				-- (Its wheels stand where the parked car's did, from the first.)
				local w = copy and copy:FindFirstChild(tostring(WHEELS[id][1]))
				if w and wheel then
					rose = math.max(rose, (w.CFrame.Position - wheel).Magnitude)
				end
				if copy then
					copies[copy:GetDebugId()] = true
				end
				if not someone and not (copy and copy:FindFirstChild("Driver")) then
					empty += 1
				end
			end
			local copy = climb and CarDrive.drawn()
			local low = copy and copy:FindFirstChild("Driver") and copy.Driver:FindFirstChild("LowerTorso")
			if low and shows(low) then
				local p = low.CFrame.Position
				climbed[phase] = math.max(climbed[phase] or 0, math.abs(p.X))
				leap = if hip then math.max(leap, (p - hip).Magnitude) else leap
				hip = p
			else
				hip = nil
			end
			-- (Nor does it go anywhere as they get out.)
			local drawn = string.find(phase, "getting out") and CarDrive.drawn()
			if drawn and drawn:FindFirstChild(tostring(WHEELS[id][1])) then
				local w = drawn[tostring(WHEELS[id][1])].CFrame.Position
				if stoodAt and (w - stoodAt).Magnitude > 1 then
					fault("the car went with them")
				end
				stoodAt = stoodAt or w
			else
				stoodAt = nil
			end
			-- (Its pieces stand over the shut side for a moment before it swings.)
			opened = if CarDoor.isOpen() then opened or clock else nil
			local swung = pieces > 0 and opened ~= nil and clock - opened > 0.15
			for n, glass in whole do
				local want = if swung and cut[n] then 0 else 1
				local have = seen[n] or 0
				-- (A window may be a moment late: nothing shows through that wasn't to be seen.)
				if have > want then
					fault(if want == 0 then "shut side behind the open door" else "part drawn twice")
				elseif have < want and not glass and not (cut[n] and pieces > 0) then
					fault("part missing")
				end
			end
		end
		local function run(secs, name, fn)
			phase = name
			if fn then
				Emu.task.spawn(fn)
			end
			for _ = 1, math.ceil(secs / DT) do
				frame(look)
			end
		end
		beside = first
		for _ = 1, 40 do
			frame(look)
		end
		-- (What its open door stands in for.)
		CarDoor.open(first, id)
		for _ = 1, 40 do
			frame(look)
		end
		for _, p in first:GetDescendants() do
			if p:IsA("BasePart") and dim(p) == 1 then
				cut[p:GetAttribute("N")] = true
			end
		end
		assert(next(cut) or not hasDoor, `{id}'s door opens with its shut side showing`)
		CarDoor.shut()
		for _ = 1, 90 do
			frame(look)
		end
		table.clear(bad)
		table.clear(worst)
		run(4, "getting in", function()
			beside = nil
			GetIn.enter("own", first)
		end)
		assert(CarDrive.isActive() and CarDrive.drawn(), `{how}: the car isn't being driven`)
		assert(not CarDoor.isOpen(), `{how}: its door's still up`)
		for turn = 1, 2 do
			run(3, `getting out {turn}`, function()
				GetIn.exit()
			end)
			local uid = GetIn.parked()
			local parked = game.Workspace.ParkedCar:FindFirstChild("own")
			assert(uid == "own" and parked and not CarDrive.isActive(), `{how}: it isn't parked`)
			stand(CFrame.new(6, 3, 0))
			beside = parked
			run(1, "standing by it")
			wheel = parked:FindFirstChild(tostring(WHEELS[id][1])).CFrame.Position
			local under = LOW + parked:GetPivot().Position.X * ACROSS + parked:GetPivot().Position.Z * ALONG
			assert(math.abs(parked:GetPivot().Position.Y - under) < 0.03 and parked:GetPivot().UpVector:Dot(Vector3.new(-ACROSS, 1, -ALONG).Unit) > 0.9995, `{how}: parked, it doesn't lie along the hill`)
			run(4, `getting back in {turn}`, function()
				beside = nil
				GetIn.enter("own", parked)
			end)
			assert(CarDrive.drawn(), `{how}: the car isn't being driven again`)
			wheel = nil
			assert(#game.Workspace.ParkedCar:GetChildren() == 0, `{how}: the old car's still standing`)
		end
		-- (In and straight out again.)
		run(3, "getting out before a hop", function()
			GetIn.exit()
		end)
		do
			local parked = game.Workspace.ParkedCar:FindFirstChild("own")
			stand(CFrame.new(6, 3, 0))
			beside = parked
			run(1, "standing by it")
			run(5, "a hop in and out", function()
				beside = nil
				GetIn.enter("own", parked)
				GetIn.exit()
			end)
			parked = game.Workspace.ParkedCar:FindFirstChild("own")
			assert(parked and not CarDrive.isActive(), `{how}: after a hop it isn't parked`)
			stand(CFrame.new(6, 3, 0))
			beside = parked
			run(1, "standing by it")
			run(4, "back in after a hop", function()
				beside = nil
				GetIn.enter("own", parked)
			end)
			assert(CarDrive.drawn(), `{how}: after a hop the car isn't driven`)
		end
		-- (A driver who's there before the car is drawn is in it from the first.)
		if driver and driver < 1 and empty > 0 then
			fault(`nobody in or by the car, {empty} frames`)
		end
		if rose > 0.12 then
			fault(string.format("wheels moved %.2f studs from the parked car's", rose))
		end
		if climb and driver then
			for _, k in { "getting in", "getting back in 1", "getting out 1", "getting out 2", "getting back in 2" } do
				local want = climb.out * 0.8
				-- (Too late a driver is in their seat from the first.)
				if (climbed[k] or 0) < want and (driver < 1 or string.find(k, "out")) then
					fault(string.format("they didn't climb over its side %s: %.1f studs of %.1f", k, climbed[k] or 0, want))
				end
			end
			if leap > 0.75 then
				fault(string.format("they jumped %.2f studs from one frame to the next", leap))
			end
		end
		local n = 0
		for _ in copies do
			n += 1
		end
		if n > 5 then
			fault(`the car was made {n} times over in 5 drives`)
		end
		if driver then
			assert(CarDrive.drawn():FindFirstChild("Driver"), `{how}: nobody's at the wheel`)
		end
		for _, k in worst do
			print(`  {how}: {k}, {bad[k]} times`)
		end
		if #worst > 0 then
			_G.failed = true
		end
		-- (And driven straight off, before the car's ready: once their driver's to be seen they stay so, and the
		-- door doesn't hang open down the road.)
		if driver and driver > 0.5 then
			run(3, "getting out to drive off", function()
				GetIn.exit()
			end)
			local parked = game.Workspace.ParkedCar:FindFirstChild("own")
			stand(CFrame.new(6, 3, 0))
			beside = nil
			phase = "driving off"
			Emu.task.spawn(function()
				GetIn.enter("own", parked)
			end)
			local met, gone, open = false, 0, 0
			for _ = 1, 180 do
				pedal = if player:GetAttribute("Driving") then FORWARD else nil
				frame(function()
					local there = false
					for _, d in game.Workspace:GetDescendants() do
						if d.Name == "Head" and d:FindFirstAncestor("Driver") and shows(d) then
							there = true
						end
					end
					met = met or there
					gone += if met and not there then 1 else 0
					open += if CarDrive.drawn() and CarDoor.isOpen() then 1 else 0
				end)
			end
			pedal = nil
			assert(met, `{how}: driving off, nobody's ever at the wheel`)
			assert(gone == 0, `{how}: driving off, its driver went again for {gone} frames`)
			assert(open < 30, `{how}: driving off, its door hung open for {open} frames`)
		end
		-- (Out again, and the car put away, for the next.)
		run(3, "end", function()
			GetIn.exit()
		end)
		game.Workspace.ParkedCar:FindFirstChild("own").Parent = nil
		first.Parent = nil
	end
end
assert(not _G.failed, "the car wasn't whole all the way in and out")
print(`handover: {table.concat(ids, ", ")} whole, once, in every frame in and out`)
