--!strict
-- The three valves of the sewer's maze on the server (shared/Sewer.valves; client/Sewer draws the
-- wheels and asks). A player who has held a wheel till it gave, standing at it, on that valve's
-- step: the server marks it in their quest state (Sewer.valveKey, saved with their quests), which
-- lets that step of the sewer quest count.
--
--   SewerValves  RemoteEvent  client -> server: (valve number)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sewer = require(Shared:WaitForChild("Sewer")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any

local SewerValves = {}

function SewerValves.start(remotes: Instance, sideQuests: any)
	local event = Instance.new("RemoteEvent")
	event.Name = "SewerValves"
	event.Parent = remotes
	local valves = Sewer.valves()
	-- Each valve's step of the quest.
	local steps: { [number]: number } = {}
	for i, s in Quests.byId.sewer.steps do
		for k in valves do
			if s.needs == Sewer.valveKey(k) then
				steps[k] = i
			end
		end
	end
	local last: { [number]: number } = {}

	event.OnServerEvent:Connect(function(player: Player, k: any)
		if type(k) ~= "number" or not valves[k] then
			return
		end
		local uid = player.UserId
		local t = os.clock()
		if t - (last[uid] or 0) < 0.5 then
			return
		end
		last[uid] = t
		local p = sideQuests.progress[uid]
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not p or (p.sewer or 0) ~= steps[k] or not root then
			return
		end
		local pos = root.Position
		if Sewer.atValve(k, pos.X, pos.Y, pos.Z) then
			sideQuests:mark(uid, Sewer.valveKey(k), 1)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId] = nil
	end)
end

return SewerValves
