--!nocheck
-- The animation pass's Studio check, server side (tools/studio/motionbuild.py puts it in a throwaway
-- build): stands the player where motiontour.client.luau asks, on foot or in a car.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RS = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local Catalog = require(RS:WaitForChild("Shared"):WaitForChild("Models"):WaitForChild("Catalog"))
require(RS:WaitForChild("MotionSeats"))(Catalog.CABINS)
local put = Instance.new("RemoteFunction")
put.Name = "MoPut"
put.Parent = RS
put.OnServerInvoke = function(player, cf, car, first)
	if cf == "done" then
		workspace:SetAttribute("MoDone", true)
		return true
	end
	local GetIn = require(Server.GetIn)
	local Drive = require(Server.Drive)
	player:RequestStreamAroundAsync(cf.Position, 6)
	pcall(require(Server.Landscape).prepare, cf.Position)
	-- (Out of the last car for another.)
	-- (Their own car is a car of this model from now on: motionbuild.py --friend.)
	workspace:SetAttribute("MoOwn", if not car then first else nil)
	if Drive.isDriving(player) and (not car or first) then
		pcall(GetIn.exit, player)
		Drive.set(player, false)
	end
	local character = player.Character
	-- (The low Lambo's driver has their hair up in a tall bun: what hair does under a low roof.)
	if first == "lambo" then
		local human = character:FindFirstChildOfClass("Humanoid")
		local ok, why = pcall(function()
			local look = human:GetAppliedDescription()
			look.HairAccessory = "62724852"
			human:ApplyDescription(look)
		end)
		for _, a in character:GetChildren() do
			local h = a:IsA("Accessory") and a:FindFirstChild("Handle")
			if h then
				print("MO hair up", ok, why, a.Name, a.AccessoryType.Name, "handle", h.Size)
			end
		end
	end
	character.PrimaryPart.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(cf)
	if car and not Drive.isDriving(player) then
		for _, model in { first or "stallion", "stallion", "miata", "baron" } do
			local ok, why = GetIn.enter(player, nil, { model = model, color = "#e5654b", cf = (cf - Vector3.new(0, 3, 0)) * CFrame.Angles(0, math.pi, 0) })
			if ok then
				return model
			end
			warn("MO car", model, why)
		end
	end
	return true
end
-- A stand-in for a second player (motiontour.client "friend"): a copy of the avatar the server gets in and
-- out of a car, through the game's own server/GetIn. motionbuild.py --friend has client/OtherCars take it for
-- a player, and sets this going by itself.
local FRIEND = false
local SHORT = false -- (motionbuild.py --short: not the player's own cars again)
local MODELS = { "civic", "miata" } -- (each three times over)
local function friend(player)
	local GetIn = require(Server.GetIn)
	local Landscape = require(RS.Shared.Landscape)
	-- (A level bit of the ring road.)
	local road = Landscape.ROADS[1]
	local ground, least = nil, math.huge
	for i = 1, #road - 3, 40 do
		local a, b = road[i], road[i + 3]
		local _, y = Landscape.road(a[1], a[2])
		local _, y2 = Landscape.road(b[1], b[2])
		if y and y2 and math.abs(y2 - y) < least then
			least = math.abs(y2 - y)
			ground = CFrame.lookAt(Vector3.new(a[1], y, a[2]), Vector3.new(b[1], y, b[2])) * CFrame.Angles(0, math.pi, 0)
		end
	end
	print("MO level road, rise", least, ground.Position)
	player:RequestStreamAroundAsync(ground.Position, 6)
	pcall(require(Server.Landscape).prepare, ground.Position)
	local character = player.Character
	character.Archivable = true
	local body = character:Clone()
	body.Name = "StandIn"
	for _, d in body:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	character:PivotTo(ground * CFrame.new(16, 5, 10))
	body:PivotTo(ground * CFrame.new(7, 4, 0))
	body.Parent = workspace
	body.PrimaryPart:SetNetworkOwner(nil)
	local attributes = {}
	local fake = { Character = body, UserId = -99, Name = "StandIn", Parent = game:GetService("Players") }
	function fake:SetAttribute(k, v)
		attributes[k] = v
	end
	function fake:GetAttribute(k)
		return attributes[k]
	end
	task.wait(6)
	workspace:SetAttribute("MoRounds", #MODELS * 3)
	workspace:SetAttribute("MoModels", table.concat(MODELS, ","))
	workspace:SetAttribute("MoCar", ground)
	workspace:SetAttribute("MoRound", 1)
	player:SetAttribute("MoRun", "friend")
	task.wait(4)
	local at = ground
	for round = 1, #MODELS * 3 do
		workspace:SetAttribute("MoRound", round)
		local model = MODELS[math.ceil(round / 3)]
		pcall(require(RS.Shared.Models.Builder).loadDoor, model)
		task.wait(1)
		local ok, why = GetIn.enter(fake, nil, { uid = "visitor:standin", model = model, color = "#1e88e5", cf = at })
		print("MO stand-in in", round, model, ok, why)
		if round % 3 == 0 then
			-- (Straight off down the road.)
			local root = body.PrimaryPart
			local t0 = os.clock()
			while os.clock() - t0 < 1.2 do
				root.CFrame *= CFrame.new(0, 0, -14 * task.wait())
			end
		end
		task.wait(4)
		body.Car:SetAttribute("Door", "out")
		-- (As long as client/GetIn waits for its own door.)
		task.wait(0.55)
		local left = GetIn.exit(fake, {})
		print("MO stand-in out", round, left ~= nil)
		at = left or at
		workspace:SetAttribute("MoCar", at)
		task.wait(3.5)
	end
	print("MOEND friend server")
	if SHORT then
		return
	end
	-- (Then the player's own, in cars of the same models.)
	task.wait(3)
	player:SetAttribute("MoRun", "mine")
end
if FRIEND then
	task.spawn(function()
		local Players = game:GetService("Players")
		while not (Players:GetPlayers()[1] and Players:GetPlayers()[1].Character) do
			task.wait(1)
		end
		task.wait(45) -- (Loaded, their town built.)
		local player = Players:GetPlayers()[1]
		player:SetAttribute("MoRun", "moves")
		local t0 = os.clock()
		while not workspace:GetAttribute("MoDone") and os.clock() - t0 < 260 do
			task.wait(1)
		end
		friend(Players:GetPlayers()[1])
	end)
end
print("MO server ready")
