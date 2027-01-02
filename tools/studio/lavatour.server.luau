--!nocheck
-- The Lava Run's Studio check, server side (tools/studio/lavabuild.py puts it in a throwaway build):
-- finishes the tutorial in the in-memory save, sets the mountain's clock and moves the player.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local E = require(RS:WaitForChild("Shared"):WaitForChild("Eruption"))
local Places = require(RS.Shared:WaitForChild("Places"))
local ask = Instance.new("RemoteFunction")
ask.Name = "LavaTourAsk"
ask.Parent = RS
ask.OnServerInvoke = function(player, op, arg)
	if op == "clock" then
		workspace:SetAttribute("LavaShift", arg - workspace:GetServerTimeNow())
		return true
	elseif op == "park" then
		local s = Places.spot("mountember")
		local at = Vector3.new(s.x, s.y + 1, s.z)
		return _G.LvPlace(player, CFrame.lookAt(at, at + Vector3.new(s.dx, 0, s.dz)))
	elseif op == "line" then
		local x, y, z, dx, dz = E.at(-9)
		local at = Vector3.new(x, y + 1, z)
		return _G.LvPlace(player, CFrame.lookAt(at, at + Vector3.new(dx, 0, dz)))
	elseif op == "cars" then
		local Builder = require(RS.Shared:WaitForChild("Models"):WaitForChild("Builder"))
		for _, id in arg do
			Builder.loadCar(id, 15)
		end
		return true
	elseif op == "kept" then
		local s = _G.LvServer
		return s and s:kept(player.UserId)
	end
	return nil
end
local function ready(player)
	local store = require(RS.Shared.Game.store).useGame
	for _ = 1, 120 do
		task.wait(1)
		local ok, snap = pcall(function()
			return _G.LvTowns:snapshot(player.UserId)
		end)
		if ok and snap and snap.save then
			task.wait(3)
			print("LAVA save", pcall(function()
				_G.LvTowns:_with(player.UserId, function()
					store.setState({ fuel = 90, coins = 100000, tutorial = 99, updatedAt = os.time() * 1000 })
				end)
			end))
			player:SetAttribute("LvReady", true)
			return
		end
	end
end
Players.PlayerAdded:Connect(ready)
for _, p in Players:GetPlayers() do
	task.spawn(ready, p)
end
