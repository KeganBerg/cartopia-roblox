--!strict
-- Lets the home world stream out for a player who's away in Meridian City (shared/Metro).
--
-- The world's ground, roads, town squares and plot lawns are Persistent models (server/World and
-- others): every player holds all of them all the time, so no one ever sees a hole in the ground
-- while it streams. Out in the city, 9,000 studs from home, that's thousands of parts nobody can
-- see. So each Persistent model is made PersistentPerPlayer instead, persistent for everyone at
-- home; a player who drives out past the world's corner is taken off them (Roblox then streams
-- them out like anything else that far off), and put back on as they come home.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Landscape = require(Shared:WaitForChild("Landscape")) :: any

local Districts = {}

-- Only plain ground and scenery that nothing on the client keeps hold of: the Hub, warp pads and
-- the like stay Persistent (client scripts find their parts once and keep them).
local SCENERY = { Ground = true, Roads = true, Squares = true, Spurs = true, Meadow = true, Bridge = true, Far = true }
function Districts.scenery(name: string): boolean
	return SCENERY[name] == true or string.match(name, "^Plot%d+$") ~= nil
end

local AWAY_MARGIN = 120 -- this far into the city's highway or ground counts as away
local HOME_IN = 150 -- back inside the world's edge by this much counts as home again

-- Is a player at (x, z) away in the city, given whether they were? (Kept apart so the two edges
-- never flicker a player on and off.)
function Districts.away(x: number, z: number, was: boolean): boolean
	if was then
		return math.max(math.abs(x), math.abs(z)) > Landscape.REACH - HOME_IN
	end
	return Metro.inside(x, z) and math.max(math.abs(x), math.abs(z)) > Landscape.REACH + AWAY_MARGIN
end

function Districts.start()
	local models: { [Model]: boolean } = {}
	local away: { [Player]: boolean } = {}
	local function claim(m: Model)
		if models[m] or m.ModelStreamingMode ~= Enum.ModelStreamingMode.Persistent or not Districts.scenery(m.Name) then
			return
		end
		local ok = pcall(function()
			m.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
			for _, p in Players:GetPlayers() do
				if not away[p] then
					m:AddPersistentPlayer(p)
				end
			end
		end)
		if ok then
			models[m] = true
			m.Destroying:Connect(function()
				models[m] = nil
			end)
		end
	end
	local function scan()
		for _, d in workspace:GetDescendants() do
			if d:IsA("Model") then
				claim(d)
			end
		end
	end
	Players.PlayerAdded:Connect(function(p)
		for m in models do
			pcall(m.AddPersistentPlayer, m, p)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		away[p] = nil
	end)
	-- Models made Persistent after they're in the workspace: caught as they come, and in a sweep.
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Model") then
			task.delay(1, function()
				if d.Parent then
					claim(d)
				end
			end)
		end
	end)
	scan()
	task.spawn(function()
		local sweep = 0
		while true do
			task.wait(1)
			sweep += 1
			if sweep % 30 == 0 then
				scan()
			end
			for _, p in Players:GetPlayers() do
				local character = p.Character
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not root then
					continue
				end
				local was = away[p] == true
				local now = Districts.away(root.Position.X, root.Position.Z, was)
				if now ~= was then
					away[p] = now or nil
					for m in models do
						pcall(function()
							if now then
								m:RemovePersistentPlayer(p)
							else
								m:AddPersistentPlayer(p)
							end
						end)
					end
				end
			end
		end
	end)
end

return Districts
