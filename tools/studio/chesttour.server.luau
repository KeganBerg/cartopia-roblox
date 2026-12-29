--!nocheck
-- The bone chest trail's Studio check, server side (tools/studio/chestbuild.py puts it in a throwaway
-- build). The client's tour asks through the ChGo remote: stand the player at a spot, held still, or
-- (open) have the chest opened already.
if not game:GetService("RunService"):IsStudio() then
	return
end
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local remote = Instance.new("RemoteEvent")
remote.Name = "ChGo"
remote.OnServerEvent:Connect(function(player, x, y, z, open)
	if open then
		print("CHEST open", pcall(function()
			local quests = _G.MpServer.opts.sideQuests
			-- (What the chest listens to is the player's own record, shown on them as SideQuests.)
			local mine = quests.progress[player.UserId]
			mine.cata1 = 2
			player:SetAttribute("SideQuests", quests:text(player.UserId))
		end))
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return print("CHEST no character yet")
	end
	local at = Vector3.new(x, y, z)
	root.Anchored = true
	player.Character:PivotTo(CFrame.new(at))
	pcall(require(Server.Landscape).prepare, at)
	print("CHEST at", at)
end)
remote.Parent = game:GetService("ReplicatedStorage")
print("CHEST server ready")
