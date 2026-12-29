--!nocheck
-- The race check's save (racerunbuild.py, in-memory saves only): a full tank and the tutorial done.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local function ready(player)
	local store = require(RS.Shared.Game.store).useGame
	for _ = 1, 120 do
		task.wait(1)
		local towns = _G.RrTowns
		local ok, snap = pcall(function()
			return towns:snapshot(player.UserId)
		end)
		if ok and snap and snap.save then
			task.wait(3)
			local good, err = pcall(function()
				towns:_with(player.UserId, function()
					store.setState({ fuel = 90, coins = 100000, tutorial = 99, updatedAt = os.time() * 1000 })
				end)
			end)
			print("RACERUN tank filled", good, err)
			player:SetAttribute("RrReady", true)
			return
		end
	end
end
Players.PlayerAdded:Connect(ready)
for _, p in Players:GetPlayers() do
	task.spawn(ready, p)
end
