--!nocheck
-- The sense of speed's Studio check, server side (tools/studio/speedbuild.py puts it in a throwaway
-- build): stands the player where speedtour.client.luau asks, in a car.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RS = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local put = Instance.new("RemoteFunction")
put.Name = "SpPut"
put.Parent = RS
put.OnServerInvoke = function(player, cf)
	local GetIn = require(Server.GetIn)
	local Drive = require(Server.Drive)
	player:RequestStreamAroundAsync(cf.Position, 6)
	pcall(require(Server.Landscape).prepare, cf.Position)
	local character = player.Character
	character.PrimaryPart.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(cf)
	if not Drive.isDriving(player) then
		for _, model in { "stallion", "miata", "baron" } do
			local ok, why = GetIn.enter(player, nil, { model = model, color = "#e5654b", cf = (cf - Vector3.new(0, 3, 0)) * CFrame.Angles(0, math.pi, 0) })
			if ok then
				return model
			end
			warn("SP car", model, why)
		end
	end
	return true
end
print("SP server ready")
