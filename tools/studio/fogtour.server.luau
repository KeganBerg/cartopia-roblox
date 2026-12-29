--!nocheck
-- The fog's Studio check, server side (tools/studio/fogbuild.py): stands the player where fogtour.client
-- asks, so the real ground there is sent (moved on the client alone it never comes).
if not game:GetService("RunService"):IsStudio() then
	return
end
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local put = Instance.new("RemoteFunction")
put.Name = "FogPut"
put.OnServerInvoke = function(player, at)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if typeof(at) ~= "Vector3" or not root then
		return false
	end
	pcall(player.RequestStreamAroundAsync, player, at, 6)
	pcall(function()
		require(Server.Landscape).prepare(at)
	end)
	root.Anchored = true
	player.Character:PivotTo(CFrame.new(at))
	return true
end
put.Parent = game:GetService("ReplicatedStorage")
print("FOG server ready")
