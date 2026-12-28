--!nocheck
-- Canary Deep's Studio check, server side (tools/studio/minebuild.py puts it in a throwaway build).
-- Set on the player from the SERVER:
--   MnCamp  "u,y,v,yaw" : stood there, in the camp's numbers (yaw in degrees)
--   MnDone  number      : that many done: the boards, the canary, four galleries (with their pages),
--                         the Deep Line, the car, the way out
if not game:GetService("RunService"):IsStudio() then
	return
end
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local Mine = require(Shared:WaitForChild("Mine"))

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
				print("MN", name, v, pcall(f, v))
			end
		end)
	end
	on("MnCamp", function(v)
		local t = numbers(v)
		local x, y, z = Mine.camp(t[1], t[2], t[3])
		stand(player, x, y, z, t[4])
	end)
	on("MnDone", function(n)
		local keys = { { Mine.DOOR_KEY }, { Mine.BIRD_KEY } }
		for _, id in Mine.GALLERIES do
			table.insert(keys, { Mine.key(id), Mine.pageKey(id) })
		end
		for _, id in { "deep", "car" } do
			table.insert(keys, { Mine.key(id) })
		end
		table.insert(keys, { Mine.key("climb"), Mine.OUT_KEY })
		local quests = _G.MnServer.opts.sideQuests
		for i, list in keys do
			for _, k in if i <= n then list else {} do
				quests:mark(player.UserId, k, 1)
			end
		end
	end)
end
Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do
	watch(p)
end
print("MN server ready")
