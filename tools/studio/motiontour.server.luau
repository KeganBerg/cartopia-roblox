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
Cabins.miata = Cabins.miata or { hip = Vector3.new(-1.32, 3.21, -0.75), back = 0.18, wheel = Vector3.new(-1.32, 3.9, -0.024), tilt = -0.9, rim = 0.55, pedals = Vector3.new(-1.32, 2.992, 0.976), roof = 6 }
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
