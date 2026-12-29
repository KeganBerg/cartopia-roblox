--!nocheck
-- The animation pass's Studio check, server side (tools/studio/motionbuild.py puts it in a throwaway
-- build): stands the player where motiontour.client.luau asks, on foot or in a car.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RS = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local Catalog = require(RS:WaitForChild("Shared"):WaitForChild("Models"):WaitForChild("Catalog"))
require(RS:WaitForChild("MotionSeats"))(Catalog.CABINS)
local put = Instance.new("RemoteFunction")
put.Name = "MoPut"
put.Parent = RS
put.OnServerInvoke = function(player, cf, car, first)
	local GetIn = require(Server.GetIn)
	local Drive = require(Server.Drive)
	player:RequestStreamAroundAsync(cf.Position, 6)
	pcall(require(Server.Landscape).prepare, cf.Position)
	-- (Out of the last car for another.)
	if Drive.isDriving(player) and (not car or first) then
		pcall(GetIn.exit, player)
		Drive.set(player, false)
	end
	local character = player.Character
	-- (The low Lambo's driver has their hair up in a tall bun: what hair does under a low roof.)
	if first == "lambo" then
		local human = character:FindFirstChildOfClass("Humanoid")
		local ok, why = pcall(function()
			local look = human:GetAppliedDescription()
			look.HairAccessory = "62724852"
			human:ApplyDescription(look)
		end)
		for _, a in character:GetChildren() do
			local h = a:IsA("Accessory") and a:FindFirstChild("Handle")
			if h then
				print("MO hair up", ok, why, a.Name, a.AccessoryType.Name, "handle", h.Size)
			end
		end
	end
	character.PrimaryPart.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(cf)
	if car and not Drive.isDriving(player) then
		for _, model in { first or "stallion", "stallion", "miata", "baron" } do
			local ok, why = GetIn.enter(player, nil, { model = model, color = "#e5654b", cf = (cf - Vector3.new(0, 3, 0)) * CFrame.Angles(0, math.pi, 0) })
			if ok then
				return model
			end
			warn("MO car", model, why)
		end
	end
	return true
end
print("MO server ready")
