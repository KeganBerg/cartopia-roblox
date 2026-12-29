--!nocheck
-- Suburbs Studio check: stands the player where suburbtour.client looks, so the ground there is sent.
if not game:GetService("RunService"):IsStudio() then return end
local move = Instance.new("RemoteEvent")
move.Name = "SuburbTourMove"
move.Parent = game:GetService("ReplicatedStorage")
move.OnServerEvent:Connect(function(player: Player, at: Vector3)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if typeof(at) ~= "Vector3" or not root then return end
	root.Anchored = true
	root.CFrame = CFrame.new(at)
	player:RequestStreamAroundAsync(at, 15)
end)
