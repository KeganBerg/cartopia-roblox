-- Scratch: the hour on request, for the Studio look.
local e = Instance.new("RemoteEvent")
e.Name = "CheckOps"
e.Parent = game:GetService("ReplicatedStorage")
e.OnServerEvent:Connect(function(_, op, v)
	if op == "phase" then workspace:SetAttribute("CheckPhase", v) end
end)
