--!nocheck
-- The sea's Studio check, server side (tools/studio/seabuild.py puts it in a throwaway build).
-- Set on workspace from the SERVER:
--   SeaAt     "x,y,z" : the player stands there (held still in the air if there's no ground)
--   SeaPhase  the hour: 0 noon, 0.5 midnight
if not game:GetService("RunService"):IsStudio() then
	return
end
local Players = game:GetService("Players")
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
workspace:GetAttributeChangedSignal("SeaAt"):Connect(function()
	local x, y, z = string.match(tostring(workspace:GetAttribute("SeaAt")), "(-?[%d%.]+),(-?[%d%.]+),(-?[%d%.]+)")
	local player = Players:GetPlayers()[1]
	local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not x or not root then
		return
	end
	local at = Vector3.new(tonumber(x), tonumber(y), tonumber(z))
	player:RequestStreamAroundAsync(at, 6)
	pcall(require(Server.Landscape).prepare, at)
	root.Anchored = true
	player.Character:PivotTo(CFrame.new(at))
	print("SEA at", at)
end)
print("SEA server ready")
