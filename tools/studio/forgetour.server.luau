--!nocheck
-- The Ember Forge's Studio check, server side (tools/studio/lavabuild.py puts it in a throwaway build,
-- after the Lava Run's): puts the player on foot anywhere in the forge, and marks what a failed step
-- would have.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RS = game:GetService("ReplicatedStorage")
local Forge = require(RS:WaitForChild("Shared"):WaitForChild("Forge"))
local Rooms = require(RS.Shared:WaitForChild("ForgeRooms"))
local Places = require(RS.Shared:WaitForChild("ForgePlaces"))
local ask = Instance.new("RemoteFunction")
ask.Name = "ForgeTourAsk"
ask.Parent = RS
local function put(player, at, yaw)
	if player:GetAttribute("Driving") == true and _G.FgWalk then
		_G.FgWalk(player)
		task.wait(1)
	end
	player:RequestStreamAroundAsync(at, 5)
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	if r then
		r.AssemblyLinearVelocity = Vector3.zero
		c:PivotTo(CFrame.new(at + Vector3.new(0, 3.3, 0)) * CFrame.Angles(0, yaw or math.pi, 0))
	end
	return r ~= nil
end
ask.OnServerInvoke = function(player, op, a, u, y, v)
	local forge = _G.FgServer
	if not forge then
		return "no forge"
	elseif op == "door" then
		local o = Places.DOOR_OUT
		return put(player, Vector3.new(o.x, o.y, o.z), o.yaw)
	elseif op == "stand" then
		local w = Rooms.at(a, u, y, v)
		return put(player, Vector3.new(w.x, w.y, w.z))
	elseif op == "mark" then
		forge.opts.sideQuests:mark(player.UserId, a, 1)
		return true
	elseif op == "state" then
		return Forge.encode(forge:state(player.UserId))
	end
	return nil
end
