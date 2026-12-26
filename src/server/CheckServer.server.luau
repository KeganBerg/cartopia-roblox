-- Scratch: the hour, the storm and quest flags on request, for the Studio check.
local RS = game:GetService("ReplicatedStorage")
local Sand = require(RS:WaitForChild("Shared"):WaitForChild("Sandglass"))
local e = Instance.new("RemoteEvent")
e.Name = "CheckOps"
e.Parent = RS
e.OnServerEvent:Connect(function(p, op, v)
	if op == "phase" then
		workspace:SetAttribute("CheckPhase", v)
	elseif op == "storm" then
		workspace:SetAttribute("CheckStorm", v)
	elseif op == "flag" then
		_G.SandServer.opts.sideQuests:mark(p.UserId, Sand.key(v), 1)
	elseif op == "driving" then
		p:SetAttribute("Driving", v)
	end
end)
