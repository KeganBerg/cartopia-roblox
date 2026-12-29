--!nocheck
-- Coast to Coast's Studio check, server side (coastbuild.py, in-memory saves only): one car to race in,
-- and the avatar moved from here, so the ground loads round it.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local C = require(RS:WaitForChild("Shared"):WaitForChild("CoastRace"))
local NONE = { engine = 0, turbo = 0, tires = 0, weight = 0 }

local go = Instance.new("RemoteEvent")
go.Name = "CoastTourGo"
go.Parent = RS
go.OnServerEvent:Connect(function(player, cf, still)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		character:PivotTo(cf)
		root.Anchored = still == true
	end
end)

-- The second half: hops from stage to stage don't count as warps, the forecast with the tornado, and
-- the Sunchaser in the Sunrise paint to race in.
local second = Instance.new("RemoteEvent")
second.Name = "CoastTourSecond"
second.Parent = RS
second.OnServerEvent:Connect(function(player)
	C.JUMP, C.LOST, C.IDLE = 1e9, 1e9, 1e9
	C.forecastOf = function()
		return C.FORECASTS[1], 1
	end
	local store = require(RS.Shared.Game.store).useGame
	local good, err = pcall(function()
		_G.CtTowns:_with(player.UserId, function()
			store.setState({ cars = { { uid = "ctsun", model = C.FIRST_GOLD.car, color = "#ff7a1a", skin = C.ALL_GOLD.paint, upgrades = NONE } }, raceCar = "ctsun", skins = { C.ALL_GOLD.paint }, updatedAt = os.time() * 1000 })
		end)
	end)
	print("COAST second half ready", good, err)
end)

local function ready(player)
	local store = require(RS.Shared.Game.store).useGame
	for _ = 1, 120 do
		task.wait(1)
		local ok, snap = pcall(function()
			return _G.CtTowns:snapshot(player.UserId)
		end)
		if ok and snap and snap.save then
			task.wait(3)
			local good, err = pcall(function()
				_G.CtTowns:_with(player.UserId, function()
					store.setState({ cars = { { uid = "ctcar", model = "lemans", color = "#c62828", upgrades = NONE } }, raceCar = "ctcar", showcase = {}, fuel = 90, level = 30, coins = 0, tutorial = 99, updatedAt = os.time() * 1000 })
				end)
			end)
			print("COAST save ready", good, err)
			player:SetAttribute("CtReady", true)
			-- What's been paid and handed over.
			while player.Parent do
				task.wait(10)
				pcall(function()
					local save = _G.CtTowns:snapshot(player.UserId).save
					local names = {}
					for _, c in save.cars or {} do
						table.insert(names, c.model)
					end
					local line = `COAST save: {save.coins} coins, {save.gems} gems, cars {table.concat(names, " ")}`
					if line ~= player:GetAttribute("CtSaid") then
						player:SetAttribute("CtSaid", line)
						print(line)
					end
				end)
			end
			return
		end
	end
	print("COAST FAIL no save")
end
Players.PlayerAdded:Connect(ready)
for _, p in Players:GetPlayers() do
	task.spawn(ready, p)
end
