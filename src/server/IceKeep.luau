--!strict
-- The lost explorers' keepsakes on the server (shared/IceCave.KEEPS; client/IceCave draws them and
-- asks, client/Popups/IceKeep shows each one's card). On the ice cave quest's keepsakes step, a
-- player by one takes it; the server marks it in their quest state ("ice.k1".."ice.k6", saved with
-- their quests) and, once all six are taken, IceCave.KEEP_KEY, which lets the carving's step count.
--
--   IceKeep  RemoteEvent  client -> server: ("take", keepsake number)
--                         server -> client: ("took", keepsake number, how many taken)
--   Player attribute IceKeeps: the keepsakes taken, as "1" / "0" each ("100100").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cave = require(Shared:WaitForChild("IceCave")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any

local IceKeep = {}

function IceKeep.start(remotes: Instance, sideQuests: any)
	local event = Instance.new("RemoteEvent")
	event.Name = "IceKeep"
	event.Parent = remotes
	local keeps = Cave.KEEPS
	local step = 0
	for i, s in Quests.byId.icecave.steps do
		if s.needs == Cave.KEEP_KEY then
			step = i
		end
	end
	local last: { [number]: number } = {}

	local function taken(uid: number): (string, number)
		local st = sideQuests.state[uid] or {}
		local bits, n = {}, 0
		for k = 1, #keeps do
			local got = (st[`ice.k{k}`] or 0) > 0
			bits[k] = if got then "1" else "0"
			if got then
				n += 1
			end
		end
		return table.concat(bits), n
	end
	local function show(player: Player)
		local bits = taken(player.UserId)
		if player:GetAttribute("IceKeeps") ~= bits then
			player:SetAttribute("IceKeeps", bits)
		end
	end

	event.OnServerEvent:Connect(function(player: Player, action: any, k: any)
		if action ~= "take" or type(k) ~= "number" then
			return
		end
		local uid = player.UserId
		local t = os.clock()
		if t - (last[uid] or 0) < 0.4 then
			return
		end
		last[uid] = t
		local p = sideQuests.progress[uid]
		local keep = keeps[k]
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not p or (p.icecave or 0) ~= step or not keep or not root then
			return
		end
		local pos = root.Position
		local r = Cave.KEEP_NEAR + 4
		if not Cave.inside(pos.X, pos.Y, pos.Z) or (pos.X - keep.x) ^ 2 + (pos.Z - keep.z) ^ 2 > r * r or math.abs(pos.Y - keep.y) > 12 then
			return
		end
		if sideQuests:mark(uid, `ice.k{k}`, 1) then
			local _, n = taken(uid)
			if n >= #keeps then
				sideQuests:mark(uid, Cave.KEEP_KEY, 1)
			end
			show(player)
			event:FireClient(player, "took", k, n)
		end
	end)

	-- (Their keepsakes as they join, and kept in step.)
	task.spawn(function()
		while true do
			task.wait(3)
			for _, player in Players:GetPlayers() do
				if sideQuests.state[player.UserId] then
					show(player)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId] = nil
	end)
end

return IceKeep
