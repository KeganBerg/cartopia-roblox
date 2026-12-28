--!nocheck
-- Blackgull's Studio check, server side (tools/studio/prisonbuild.py puts it in a throwaway build).
-- Set on the player from the SERVER:
--   PrAt    "u,y,v,yaw" : stood there, in the island's numbers (yaw in degrees)
--   PrWorld "x,y,z,yaw" : stood there, in the world's
--   PrDone  number      : the chain off and that many of the six challenges done
--   PrCar   true        : in a car where they stand
-- and on workspace PrTide = seconds added to the tide's clock (PrLow on the player finds a low tide).
if not game:GetService("RunService"):IsStudio() then
	return
end
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local Gull = require(Shared:WaitForChild("Blackgull"))
local Prison = require(Shared:WaitForChild("Prison"))

local function numbers(s)
	local t = {}
	for n in string.gmatch(tostring(s or ""), "-?[%d%.]+") do
		table.insert(t, tonumber(n))
	end
	return t
end
local function stand(player, x, y, z, yaw)
	local at = Vector3.new(x, y, z)
	player:RequestStreamAroundAsync(at, 6)
	pcall(require(Server.Landscape).prepare, at)
	player.Character:PivotTo(CFrame.new(at) * CFrame.Angles(0, math.rad(yaw or 0), 0))
end
local function watch(player)
	local function on(name, f)
		player:GetAttributeChangedSignal(name):Connect(function()
			local v = player:GetAttribute(name)
			if v ~= nil then
				player:SetAttribute(name, nil)
				print("PR", name, v, pcall(f, v))
			end
		end)
	end
	on("PrAt", function(v)
		local t = numbers(v)
		local x, z = Gull.fromIsland(t[1], t[3])
		stand(player, x, t[2], z, t[4])
	end)
	on("PrWorld", function(v)
		local t = numbers(v)
		stand(player, t[1], t[2], t[3], t[4])
	end)
	on("PrDone", function(n)
		local quests = _G.PrServer.opts.sideQuests
		quests:mark(player.UserId, Prison.GATE_KEY, 1)
		for i, s in Prison.STAGES do
			if i <= n then
				quests:mark(player.UserId, Prison.key(s.id), 1)
			end
		end
	end)
	on("PrLow", function()
		local now = workspace:GetServerTimeNow()
		for k = 0, 480, 5 do
			workspace:SetAttribute("PrTide", k)
			local _, low, left = Gull.tide(now)
			if low and left > 150 then
				return k
			end
		end
		return "no low tide found"
	end)
	on("PrCar", function()
		local GetIn = require(Server.GetIn)
		local p = player.Character:GetPivot()
		local _, yaw = p:ToEulerAnglesYXZ()
		for _, model in { "stallion", "miata", "baron" } do
			local ok, why = GetIn.enter(player, nil, { model = model, color = "#e5654b", cf = CFrame.new(p.Position - Vector3.new(0, 3, 0)) * CFrame.Angles(0, yaw + math.pi, 0) })
			if ok then
				return model
			end
			warn("PR car", model, why)
		end
	end)
end
Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do
	watch(p)
end
print("PR server ready")
