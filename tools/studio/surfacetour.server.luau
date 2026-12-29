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
	player:SetAttribute(name, value)
end)
