--!nocheck
-- The surfaces' Studio check, server side: passes on what the client's own run asks for, because
-- pasttour.server listens for attributes set on the server (tools/studio/surfacebuild.py).
if not game:GetService("RunService"):IsStudio() then
	return
end
local ask = Instance.new("RemoteEvent")
ask.Name = "SfAsk"
ask.Parent = game:GetService("ReplicatedStorage")
ask.OnServerEvent:Connect(function(player, name, value)
	if name == "SfPut" then
		-- (Moved from here, not on the client, or Roblox never sends the ground round the new place.)
		pcall(player.RequestStreamAroundAsync, player, value.Position, 10)
		if player.Character then
			player.Character:PivotTo(value)
		end
		return
	end
	player:SetAttribute(name, value)
end)
