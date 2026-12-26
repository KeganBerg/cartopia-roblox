--!strict
-- The Sundown Badlands' Fossil Dig on the server (shared/DesertQuests, shared/SideQuests "fossils"):
-- a bone dug up counts only when the player is on foot by it and it's the one their quest is on.
-- It's kept with their side quests ("fossils.dug<k>"), which the quest's step needs.
--
--   DesertDig  RemoteEvent  client -> server: (k)   dug up bone k

local roblox: any = (getfenv(1) :: any).game
local DesertQuests = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("DesertQuests"))
		else (require :: any)("../shared/DesertQuests")
) :: any

local Server = {}

export type Opts = {
	sideQuests: any, -- server/SideQuests: progress[uid], loaded[uid], mark(uid, key, value)
}

-- A player on foot at (x, y, z) digs up bone k: whether it's theirs now.
function Server.dig(opts: Opts, userId: number, k: any, x: number, y: number, z: number): boolean
	local sq = opts.sideQuests
	if type(k) ~= "number" or not sq.loaded[userId] then
		return false
	end
	local b = DesertQuests.fossils().bones[k]
	if not b or (sq.progress[userId] or {}).fossils ~= k then
		return false
	end
	-- (A little over the prompt's own reach, for where they are now.)
	local reach = DesertQuests.DIG_REACH + 4
	if (x - b.x) ^ 2 + (z - b.z) ^ 2 > reach * reach or math.abs(y - b.y) > 14 then
		return false
	end
	return sq:mark(userId, DesertQuests.dugKey(k), 1)
end

function Server.start(remotes: Instance, opts: Opts)
	local event = Instance.new("RemoteEvent")
	event.Name = "DesertDig"
	event.Parent = remotes
	event.OnServerEvent:Connect(function(player: Player, k: any)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or player:GetAttribute("Driving") == true then
			return
		end
		local p = root.Position
		Server.dig(opts, player.UserId, k, p.X, p.Y, p.Z)
	end)
end

return Server
