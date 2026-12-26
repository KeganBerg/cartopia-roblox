-- Scratch: night on request and "driving" for the Studio check.
local RS = game:GetService("ReplicatedStorage")
local clock = require(RS.Shared.Game.clock)
local e = Instance.new("RemoteEvent")
e.Name = "CheckOps"
e.Parent = RS
e.OnServerEvent:Connect(function(p, op, v)
	if op == "night" then
		workspace:SetAttribute("CheckNight", v)
		clock.forceNight(if v then function() return 1 end else nil)
	elseif op == "driving" then
		p:SetAttribute("Driving", v)
	end
end)
