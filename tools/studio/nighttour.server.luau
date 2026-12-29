--!nocheck
-- The night's Studio tour, server side (tools/studio/nightbuild.py): stands the player where
-- nighttour.client asks, held still ("foot": free to walk), so the ground there is sent.
if not game:GetService("RunService"):IsStudio() then
	return
end
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local put = Instance.new("RemoteFunction")
put.Name = "NtPut"
put.OnServerInvoke = function(player, at, foot)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if typeof(at) ~= "Vector3" or not root then
		return false
	end
	pcall(function()
		local GetIn, Drive = require(Server.GetIn), require(Server.Drive)
		if Drive.isDriving(player) then
			GetIn.exit(player)
			Drive.set(player, false)
		end
	end)
	pcall(function()
		player:RequestStreamAroundAsync(at, 6)
	end)
	pcall(function()
		require(Server.Landscape).prepare(at)
	end)
	root.Anchored = not foot
	player.Character:PivotTo(CFrame.new(at))
	return true
end
put.Parent = game:GetService("ReplicatedStorage")
print("NT server ready")
