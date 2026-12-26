--!strict
-- A hidden-things hunt on the server (shared/Hunt says what one is; client/Hunt draws it and its
-- counter). Four times a second it checks where each player's character is, and one they reach is
-- theirs: the server decides, so nothing can be claimed from far away.
--
-- What a player has found is kept with their side quests (server/SideQuests mark, a key each), so
-- it loads, saves and merges with them. Their client sees it as the hunt's ATTR attribute
-- ("castle,pier,..."; set once loaded, so nil means still waiting). The last one pays the prize once:
-- the coins and gems into their game (PRIZE_KEY), the title, and the paint (PAINT_KEY, tried again on
-- joining until the game's paints know it).
--
--   REMOTE  RemoteEvent  server -> client: { op = "got", id, n }    one found (n of TOTAL)
--                                          { op = "prize" }         all of them: the prize card

local Server = {}
Server.__index = Server
Server.EVERY = 0.25

export type Opts = {
	sideQuests: any, -- server/SideQuests: state[uid], loaded[uid], mark(uid, key, value)
	pay: (userId: number, coins: number, gems: number) -> boolean, -- false: their game isn't open
	giveTitle: (userId: number, title: string) -> boolean,
	grantSkin: (userId: number, skin: string) -> boolean, -- false: not yet (try again later)
}

-- H: the hunt (shared/Hunt).
function Server.new(H: any, opts: Opts)
	-- The box round every spot (and its reach), for a quick "nowhere near" test.
	local box = { x0 = math.huge, x1 = -math.huge, z0 = math.huge, z1 = -math.huge }
	for _, s in H.LIST do
		box.x0, box.x1 = math.min(box.x0, s.x - 20), math.max(box.x1, s.x + 20)
		box.z0, box.z1 = math.min(box.z0, s.z - 20), math.max(box.z1, s.z + 20)
	end
	return setmetatable({ hunt = H, opts = opts, box = box }, Server)
end

-- What a player has found (nil until their side quests have loaded).
function Server.found(self: any, userId: number): { [string]: boolean }?
	local sq = self.opts.sideQuests
	if not sq.loaded[userId] then
		return nil
	end
	return self.hunt.fromState(sq.state[userId])
end

-- A player standing at (x, y, z): what they've just reached, each saved. Returns the events
-- for their client.
function Server.touch(self: any, userId: number, x: number, y: number, z: number): { { [string]: any } }
	local out = {}
	local H, box = self.hunt, self.box
	if x < box.x0 or x > box.x1 or z < box.z0 or z > box.z1 then
		return out
	end
	local found = self:found(userId)
	if not found then
		return out
	end
	for _, s in H.near(x, y, z, found) do
		if self.opts.sideQuests:mark(userId, H.key(s.id), 1) then
			found[s.id] = true
			table.insert(out, { op = "got", id = s.id, n = H.count(found) })
		end
	end
	if #out > 0 then
		for _, e in self:settle(userId) do
			table.insert(out, e)
		end
	end
	return out
end

-- Pays what's owed for finding them all (once each part: coins and gems with the title, then the paint).
function Server.settle(self: any, userId: number): { { [string]: any } }
	local out = {}
	local H = self.hunt
	local sq, opts = self.opts.sideQuests, self.opts
	local found = self:found(userId)
	if not found or H.count(found) < H.TOTAL then
		return out
	end
	local st = sq.state[userId]
	local prize = H.PRIZE
	if (st[H.PRIZE_KEY] or 0) < 1 and opts.pay(userId, prize.coins, prize.gems) then
		sq:mark(userId, H.PRIZE_KEY, 1)
		opts.giveTitle(userId, prize.title)
		table.insert(out, { op = "prize" })
	end
	if (st[H.PRIZE_KEY] or 0) >= 1 and (st[H.PAINT_KEY] or 0) < 1 and opts.grantSkin(userId, prize.skin) then
		sq:mark(userId, H.PAINT_KEY, 1)
	end
	return out
end

-- ---- In Roblox ------------------------------------------------------------------------------------

function Server.start(H: any, remotes: Instance, opts: Opts)
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local self = Server.new(H, opts)
	local event = Instance.new("RemoteEvent")
	event.Name = H.REMOTE
	event.Parent = remotes

	-- The attribute, once their side quests have loaded; and anything owed (the paint can't be
	-- given until the game's paints know it), tried again each minute while they play.
	local shown: { [number]: string } = {}
	local tried: { [number]: number } = {}
	local function show(player: Player)
		local found = self:found(player.UserId)
		if found then
			local text = H.encode(found)
			if shown[player.UserId] ~= text then
				shown[player.UserId] = text
				player:SetAttribute(H.ATTR, text)
			end
		end
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		shown[player.UserId] = nil
		tried[player.UserId] = nil
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < Server.EVERY then
			return
		end
		acc = 0
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			local uid = player.UserId
			if not shown[uid] then
				show(player)
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local p = root.Position
				local ok, events = pcall(self.touch, self, uid, p.X, p.Y, p.Z)
				if ok and #events > 0 then
					show(player)
					for _, e in events do
						event:FireClient(player, e)
					end
				end
			end
			if shown[uid] and now - (tried[uid] or -math.huge) > 60 then
				tried[uid] = now
				local ok, events = pcall(self.settle, self, uid)
				if ok then
					for _, e in events do
						event:FireClient(player, e)
					end
				end
			end
		end
	end)
	return self
end

return Server
