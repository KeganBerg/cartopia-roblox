--!nocheck
-- Coast to Coast's Studio check, server side (coastbuild.py, in-memory saves only): one car to race in,
-- and the avatar moved from here, so the ground loads round it.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local mode = RS:GetAttribute("CoastTour")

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

local function ready(player)
	local store = require(RS.Shared.Game.store).useGame
	local C = require(RS.Shared.CoastRace)
	for _ = 1, 120 do
		task.wait(1)
		local ok, snap = pcall(function()
			return _G.CtTowns:snapshot(player.UserId)
		end)
		if ok and snap and snap.save then
			task.wait(3)
			local none = { engine = 0, turbo = 0, tires = 0, weight = 0 }
			local car = if mode == "phone"
				then { uid = "ctcar", model = C.FIRST_GOLD.car, color = "#ff7a1a", skin = C.ALL_GOLD.paint, upgrades = none }
				else { uid = "ctcar", model = "lemans", color = "#c62828", upgrades = none }
			local good, err = pcall(function()
				_G.CtTowns:_with(player.UserId, function()
					store.setState({ cars = { car }, raceCar = "ctcar", showcase = {}, skins = { C.ALL_GOLD.paint }, fuel = 90, level = 30, coins = 0, tutorial = 99, updatedAt = os.time() * 1000 })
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
