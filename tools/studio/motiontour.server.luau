--!nocheck
-- The animation pass's Studio check, server side (tools/studio/motionbuild.py puts it in a throwaway
-- build): stands the player where motiontour.client.luau asks, on foot or in a car.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RS = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
-- (The miata's seat, in case this build's catalogue has none: they come with a publish's model build.)
local Cabins = require(RS:WaitForChild("Shared"):WaitForChild("Models"):WaitForChild("Catalog")).CABINS
Cabins.miata = Cabins.miata or { hip = Vector3.new(-1.32, 3.21, -0.75), back = 0.18, wheel = Vector3.new(-1.32, 3.9, -0.024), tilt = -0.9, rim = 0.55, pedals = Vector3.new(-1.32, 2.992, 0.976), roof = 6 },
	["miata"] = { ["twintips"] = { 3, 4 }, ["sidepipes"] = { 3, 4 }, ["flamepipes"] = { 3, 4 }, ["streetkit"] = { 3 }, ["widebody"] = { 3 }, ["carbonkit"] = { 3 }, ["vented"] = { 3 }, ["ramscoop"] = { 3 }, ["blower"] = { 3 }, ["chrome"] = { 15, 17, 19, 21 }, ["goldmesh"] = { 15, 17, 19, 21 }, ["forged"] = { 15, 17, 19, 21 }, ["quadtips"] = { 3, 4 }, ["zoomies"] = { 3, 4 }, ["titan"] = { 3, 4 }, ["rallykit"] = { 3 }, ["boxflares"] = { 3 }, ["aerokit"] = { 3 }, ["cowl"] = { 3 }, ["louvres"] = { 3 }, ["twinturbo"] = { 3 }, ["candy"] = { 15, 17, 19, 21 }, ["beadlock"] = { 15, 17, 19, 21 }, ["turbine"] = { 15, 17, 19, 21 }, ["goldwire"] = { 15, 17, 19, 21 } },
	["miata"] = { 14, 15, 16, 17, 18, 19, 20, 21 },
	["miata"] = { 15, 17, 19, 21 },
	["miata"] = { 1, 2 },
	["miata"] = { ["tint"] = { 11 }, ["lights"] = { 10 } },
	["miata"] = { side = -1, hinge = Vector3.new(-3.18, 0.76, 1.824), back = -1.6, cut = { 1, 2 }, door = { 1, 2, 0 }, shell = { 1, 2, 0 }, panels = { cut = { { "body", 1 }, { "body", 2 }, { "hood", 1 }, { "hood", 2 }, { "doors", 1 }, { "doors", 2 } }, door = { { "body", 1 }, { "body", 2 }, { "hood", 1 }, { "hood", 2 }, { "doors", 1 }, { "doors", 2 } }, shell = { { "body", 1 }, { "body", 2 }, { "hood", 1 }, { "hood", 2 }, { "doors", 1 }, { "doors", 2 } } } },
	["miata"] = { lowered = -0.264, lifted = 1.208, slammed = -0.511 },
	["miata"] = { 0.864, 0.528, 0.8 }
local put = Instance.new("RemoteFunction")
put.Name = "MoPut"
put.Parent = RS
put.OnServerInvoke = function(player, cf, car, first)
	local GetIn = require(Server.GetIn)
	local Drive = require(Server.Drive)
	player:RequestStreamAroundAsync(cf.Position, 6)
	pcall(require(Server.Landscape).prepare, cf.Position)
	if Drive.isDriving(player) and not car then
		pcall(GetIn.exit, player)
		Drive.set(player, false)
	end
	local character = player.Character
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
print("MO server ready")
