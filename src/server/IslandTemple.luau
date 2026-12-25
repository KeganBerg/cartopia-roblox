--!strict
-- The Temple of the Sun on the server (shared/IslandTemple has the places and the rules;
-- client/IslandTemple draws the masks and the prompts and asks). Each player takes the four stone
-- masks (E at each), then sets them on the Sun Altar in the carving's order (a wrong one drops every
-- mask set so far back out); the server checks they're really there and keeps what they hold.
--
-- The masks are kept with their side quests (server/SideQuests mark: "temple.<id>", then
-- "temple.masks" once all four are held and "temple.open" once the altar's done: the quest's
-- steps need those flags, shared/SideQuests "temple"). Which masks are on the altar so far is only
-- remembered while they're on this server. Their client sees it all as the player's "Temple"
-- attribute (shared/IslandTemple encode; set once their quests have loaded).
--
--   IslandTemple  RemoteEvent  client -> server: ("take", mask id) | ("place", mask id)
--                              server -> client: (action, id, result) for the sound and the words

local roblox: any = (getfenv(1) :: any).game
local Temple = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("IslandTemple"))
		else (require :: any)("../shared/IslandTemple")
) :: any

local Server = {}
Server.__index = Server

export type Opts = {
	sideQuests: any, -- server/SideQuests: state[uid], loaded[uid], mark(uid, key, value)
}

function Server.new(opts: Opts)
	return setmetatable({ opts = opts, sets = {} :: { [number]: { string } } }, Server)
end

-- A player's state (nil until their side quests have loaded): the masks held and the altar's
-- progress on this server.
function Server.state(self: any, userId: number): any
	local sq = self.opts.sideQuests
	if not sq.loaded[userId] then
		return nil
	end
	local s = Temple.fromState(sq.state[userId])
	local set = self.sets[userId] or {}
	for _, id in set do
		if s.have[id] and not table.find(s.set, id) then
			table.insert(s.set, id)
		end
	end
	return s
end

-- An action from the player with their character's middle at (x, y, z): its result (see
-- shared/IslandTemple take, place), or nil when it's ignored (not loaded, unknown).
function Server.act(self: any, userId: number, action: string, id: string, x: number, y: number, z: number): string?
	local s = self:state(userId)
	if not s or not Temple.MASKS[id] then
		return nil
	end
	local sq = self.opts.sideQuests
	if action == "take" then
		local result = Temple.take(s, id, x, y, z)
		if result == "took" then
			sq:mark(userId, Temple.key(id), 1)
			if Temple.count(s) >= #Temple.IDS then
				sq:mark(userId, Temple.MASKS_KEY, 1)
			end
		end
		return result
	elseif action == "place" then
		local result = Temple.place(s, id, x, y, z)
		self.sets[userId] = table.clone(s.set)
		if result == "open" then
			sq:mark(userId, Temple.OPEN_KEY, 1)
		end
		return result
	end
	return nil
end

function Server.forget(self: any, userId: number)
	self.sets[userId] = nil
end

-- ---- In Roblox ------------------------------------------------------------------------------------

function Server.start(remotes: Instance, opts: Opts)
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local self = Server.new(opts)
	local event = Instance.new("RemoteEvent")
	event.Name = "IslandTemple"
	event.Parent = remotes
	local last: { [number]: number } = {}
	local shown: { [number]: string } = {}

	local function show(player: Player)
		local s = self:state(player.UserId)
		if s then
			local text = Temple.encode(s)
			if shown[player.UserId] ~= text then
				shown[player.UserId] = text
				player:SetAttribute("Temple", text)
			end
		end
	end

	event.OnServerEvent:Connect(function(player: Player, action: any, id: any)
		if type(action) ~= "string" or type(id) ~= "string" or #id > 8 then
			return
		end
		-- (A few a second at most.)
		local now = os.clock()
		if now - (last[player.UserId] or 0) < 0.2 then
			return
		end
		last[player.UserId] = now
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local p = root.Position
		local ok, result = pcall(self.act, self, player.UserId, action, id, p.X, p.Y, p.Z)
		if not ok or result == nil then
			return
		end
		show(player)
		event:FireClient(player, action, id, result)
	end)

	-- The attribute once their quests have loaded (checked each second until then).
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 1 then
			return
		end
		acc = 0
		for _, player in Players:GetPlayers() do
			if not shown[player.UserId] then
				show(player)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId] = nil
		shown[player.UserId] = nil
		self:forget(player.UserId)
	end)
	return self
end

return Server
