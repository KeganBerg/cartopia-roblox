--!strict
-- Gus's lost log on the server (shared/Sewer.logPages; client/Popups/SewerLog draws the pages and
-- asks). On the sewer quest's pages step, a player by a page takes it; the server marks it in
-- their quest state ("sewer.log1".."sewer.log8", saved with their quests) and, once all eight are
-- taken, Sewer.LOG_KEY, which lets the next step (the lift down to Joe's rematch) count.
--
--   SewerLog  RemoteEvent  client -> server: ("take", page number)
--                          server -> client: ("took", page number, how many taken)
--   Player attribute SewerLogs: the pages taken, as "1" / "0" per page ("10010000").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sewer = require(Shared:WaitForChild("Sewer")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any

local SewerLog = {}

function SewerLog.start(remotes: Instance, sideQuests: any)
	local event = Instance.new("RemoteEvent")
	event.Name = "SewerLog"
	event.Parent = remotes
	local pages = Sewer.logPages()
	local step = 0
	for i, s in Quests.byId.sewer.steps do
		if s.needs == Sewer.LOG_KEY then
			step = i
		end
	end
	local last: { [number]: number } = {}

	local function taken(uid: number): (string, number)
		local st = sideQuests.state[uid] or {}
		local bits, n = {}, 0
		for k = 1, #pages do
			local got = (st[`sewer.log{k}`] or 0) > 0
			bits[k] = if got then "1" else "0"
			if got then
				n += 1
			end
		end
		return table.concat(bits), n
	end
	local function show(player: Player)
		local bits = taken(player.UserId)
		if player:GetAttribute("SewerLogs") ~= bits then
			player:SetAttribute("SewerLogs", bits)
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
		local page = pages[k]
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not p or (p.sewer or 0) ~= step or not page or not root then
			return
		end
		local pos = root.Position
		local r = Sewer.LOG_NEAR + 4
		if (pos.X - page.x) ^ 2 + (pos.Z - page.z) ^ 2 > r * r or math.abs(pos.Y - page.y) > 12 then
			return
		end
		if sideQuests:mark(uid, `sewer.log{k}`, 1) then
			local _, n = taken(uid)
			if n >= #pages then
				sideQuests:mark(uid, Sewer.LOG_KEY, 1)
			end
			show(player)
			event:FireClient(player, "took", k, n)
		end
	end)

	-- (Their pages as they join, and kept in step.)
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

return SewerLog
