--!strict
-- Players' hands going out to what they open, as the others near them see it (client/Reach). What's opened is
-- mostly each player's own screen's business, so a player's game says where their hand is going, and it's passed
-- on to those close enough to see. Looks only: nothing's opened by it.
--
--   Reached  UnreliableRemoteEvent
--     client -> server: (where, seconds on it)
--     server -> clients near: (player, where, seconds)

local Reaches = {}

local FAR = 14 -- studs from them: nobody reaches further (a prompt's range, and a little)
local LONGEST = 8 -- seconds on it
local EACH, SPARE = 0.25, 6 -- one each so many seconds, with a few in hand for someone quick
Reaches.SEEN = 120 -- studs: who's told

export type Purse = { left: number, at: number }

function Reaches.purse(now: number): Purse
	return { left = SPARE, at = now }
end

-- Whether what they sent is a reach, `from` where they stand. What's passed on, or nil.
function Reaches.take(purse: Purse, now: number, x: number, y: number, z: number, secs: unknown, from: { X: number, Y: number, Z: number }): number?
	purse.left = math.min(SPARE, purse.left + (now - purse.at) / EACH)
	purse.at = now
	if purse.left < 1 then
		return nil
	end
	purse.left -= 1
	local away = (x - from.X) ^ 2 + (y - from.Y) ^ 2 + (z - from.Z) ^ 2
	-- (Not a number fails every comparison.)
	if not (away <= FAR * FAR) or type(secs) ~= "number" or not (secs > 0) then
		return nil
	end
	return math.min(secs, LONGEST)
end

local function rootOf(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

function Reaches.start(remotes: Instance)
	local Players = game:GetService("Players")
	local event = Instance.new("UnreliableRemoteEvent")
	event.Name = "Reached"
	event.Parent = remotes
	local purses: { [Player]: Purse } = {}
	Players.PlayerRemoving:Connect(function(player)
		purses[player] = nil
	end)
	event.OnServerEvent:Connect(function(player: Player, at: unknown, secs: unknown)
		local root = rootOf(player)
		if typeof(at) ~= "Vector3" or not root then
			return
		end
		local now = os.clock()
		local purse = purses[player] or Reaches.purse(now)
		purses[player] = purse
		local p = at :: Vector3
		local ok = Reaches.take(purse, now, p.X, p.Y, p.Z, secs, root.Position)
		if not ok then
			return
		end
		for _, other in Players:GetPlayers() do
			local r = if other ~= player then rootOf(other) else nil
			if r and (r.Position - root.Position).Magnitude < Reaches.SEEN then
				event:FireClient(other, player, p, ok)
			end
		end
	end)
end

return Reaches
