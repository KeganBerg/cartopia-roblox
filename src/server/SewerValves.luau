--!strict
-- The three valves of the sewer's maze on the server (shared/Sewer.valves; client/Sewer draws the
-- wheels and asks). A player who has held a wheel till it gave, standing at it, on that valve's
-- step: the server marks it in their quest state (Sewer.valveKey, saved with their quests), which
-- lets that step of the sewer quest count.
--
--   SewerValves  RemoteEvent  client -> server: (valve number)

-- (Plain requires outside Roblox, so tests/sewervalves can run SewerValves.turn.)
local env = (getfenv(1) :: any)
local Shared = if env.game then env.game:GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local Sewer = (if Shared then require(Shared:WaitForChild("Sewer")) else (require :: any)("../shared/Sewer")) :: any
local Quests = (if Shared then require(Shared:WaitForChild("SideQuests")) else (require :: any)("../shared/SideQuests")) :: any

local SewerValves = {}

SewerValves.GAP = 0.5 -- seconds between one player's tries

-- Each valve's step of the quest.
local steps: { [number]: number } = {}
for i, s in Quests.byId.sewer.steps do
	for k in Sewer.valves() do
		if s.needs == Sewer.valveKey(k) then
			steps[k] = i
		end
	end
end
SewerValves.STEPS = steps

-- A player standing at pos turns valve k (whatever the client sent) at time now: marks it, and says
-- whether it counted. last: when each player last tried.
function SewerValves.turn(sideQuests: any, last: { [number]: number }, uid: number, k: any, pos: any, now: number): boolean
	if type(k) ~= "number" or not steps[k] then
		return false
	end
	if last[uid] and now - last[uid] < SewerValves.GAP then
		return false
	end
	last[uid] = now
	local p = sideQuests.progress[uid]
	if not p or (p.sewer or 0) ~= steps[k] or not pos or not Sewer.atValve(k, pos.X, pos.Y, pos.Z) then
		return false
	end
	sideQuests:mark(uid, Sewer.valveKey(k), 1)
	return true
end

function SewerValves.start(remotes: Instance, sideQuests: any)
	local Players = game:GetService("Players")
	local event = Instance.new("RemoteEvent")
	event.Name = "SewerValves"
	event.Parent = remotes
	local last: { [number]: number } = {}

	event.OnServerEvent:Connect(function(player: Player, k: any)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		SewerValves.turn(sideQuests, last, player.UserId, k, root and root.Position, os.clock())
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId] = nil
	end)
end

return SewerValves
