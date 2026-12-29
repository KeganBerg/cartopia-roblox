--!nocheck
-- The countryside plants' Studio check, server side (tools/studio/naturebuild.py puts it in a
-- throwaway build). workspace's NatAt = "x,z", set from the SERVER or by the client's tour through
-- the NatGo remote, stands the player there, held still on the ground.
if not game:GetService("RunService"):IsStudio() then
	return
end
local Players = game:GetService("Players")
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local Land = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Landscape"))

-- how: nil stands them there, held still; "foot" lets them walk; "car" puts them in a car.
local function go(x: number, z: number, how: string?)
	local player = Players:GetPlayers()[1]
	local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local at = Vector3.new(x, Land.sample(x, z).h + 4, z)
	pcall(function()
		player:RequestStreamAroundAsync(at, 6)
	end)
	pcall(function()
		require(Server.Landscape).prepare(at)
	end)
	local Drive, GetIn = require(Server.Drive), require(Server.GetIn)
	if how ~= "car" and Drive.isDriving(player) then
		pcall(GetIn.exit, player)
		Drive.set(player, false)
	end
	root.Anchored = how == nil
	player.Character:PivotTo(CFrame.new(at))
	if how == "car" and not Drive.isDriving(player) then
		for _, model in { "stallion", "miata", "baron" } do
			local ok, why = GetIn.enter(player, nil, { model = model, color = "#e5654b", cf = CFrame.new(at - Vector3.new(0, 3, 0)) })
			if ok then
				break
			end
			warn("NAT car", model, why)
		end
	end
	print("NAT at", at)
end
workspace:GetAttributeChangedSignal("NatAt"):Connect(function()
	local x, z = string.match(tostring(workspace:GetAttribute("NatAt")), "(-?[%d%.]+),(-?[%d%.]+)")
	if x then
		go(tonumber(x), tonumber(z))
	end
end)
local remote = Instance.new("RemoteEvent")
remote.Name = "NatGo"
remote.OnServerEvent:Connect(function(_, x, z, how)
	go(x, z, how)
end)
remote.Parent = game:GetService("ReplicatedStorage")
print("NAT server ready")
