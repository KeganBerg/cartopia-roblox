--!nocheck
-- The sea's Studio check, server side (tools/studio/seabuild.py puts it in a throwaway build).
-- Set on workspace from the SERVER:
--   SeaAt     "x,y,z" : the player stands there (held still in the air if there's no ground)
--   SeaFloor  "lagoon,shallow" studs: the lagoon's sand that deep, and no shallower than that at the
--             water's edge ("-4,0" as it was, "-6,-3.5", "-10,-3.5"), written again round Port Sol
--   SeaOld    true: every solid voxel dry, as the old way of writing it did (then set SeaFloor)
--   SeaPhase  the hour: 0 noon, 0.5 midnight
if not game:GetService("RunService"):IsStudio() then
	return
end
local Players = game:GetService("Players")
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
workspace:GetAttributeChangedSignal("SeaAt"):Connect(function()
	local x, y, z = string.match(tostring(workspace:GetAttribute("SeaAt")), "(-?[%d%.]+),(-?[%d%.]+),(-?[%d%.]+)")
	local player = Players:GetPlayers()[1]
	local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not x or not root then
		return
	end
	local at = Vector3.new(tonumber(x), tonumber(y), tonumber(z))
	player:RequestStreamAroundAsync(at, 6)
	pcall(require(Server.Landscape).prepare, at)
	root.Anchored = true
	player.Character:PivotTo(CFrame.new(at))
	print("SEA at", at)
end)
workspace:GetAttributeChangedSignal("SeaFloor"):Connect(function()
	local Island = require(game:GetService("ReplicatedStorage").Shared.Island)
	local IslandServer = require(Server.Island)
	local a, b = string.match(workspace:GetAttribute("SeaFloor"), "(-?[%d%.]+),(-?[%d%.]+)")
	Island.LAGOON, Island.SHALLOW = tonumber(a), tonumber(b)
	local terrain = workspace.Terrain
	local old = workspace:GetAttribute("SeaOld")
	local into = {
		WriteVoxelChannels = function(_, region, v, data)
			if old then
				for x, sheet in data.SolidOccupancy do
					for y, row in sheet do
						for z, o in row do
							if o >= 0.5 then
								data.LiquidOccupancy[x][y][z] = 0
							elseif o > 0 and data.LiquidOccupancy[x][y][z] > 0 then
								data.SolidOccupancy[x][y][z], data.SolidMaterial[x][y][z] = 0, Enum.Material.Air
							end
						end
					end
				end
			end
			terrain:WriteVoxelChannels(region, v, data)
		end,
	}
	local t0 = os.clock()
	for k, c in IslandServer.CHUNKS do
		if c[3] < 700 then
			IslandServer.chunk(into, c[1], c[2])
			if k % 4 == 0 then
				task.wait()
			end
		end
	end
	print("SEA floor", Island.LAGOON, Island.SHALLOW, old and "old" or "new", os.clock() - t0)
end)
print("SEA server ready")
