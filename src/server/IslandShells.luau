--!strict
-- Mango Key's seashells on the server (shared/IslandShells has the spots and the prize;
-- client/IslandShells draws them and the 🐚 counter). Four times a second it checks where each
-- player's character is, and a shell they reach is theirs: the server decides, so a shell can't be
-- claimed from far away.
--
-- What a player has found is kept with their side quests (server/SideQuests mark, a
-- "shell.<id>" key each), so it loads, saves and merges with them. Their client sees it as the
-- player's "IslandShells" attribute ("castle,pier,..."; set once loaded, so nil means still
-- waiting). The 30th shell pays Kegan's prize once: 75,000 coins and 750 gems into their game
-- ("shellPrize.paid"), the Beachcomber title, and the Coral Reef paint ("shellPrize.paint", tried
-- again on joining until the game's paints know it).
--
--   IslandShell  RemoteEvent  server -> client: { op = "got", id, n }    a shell found (n of 30)
--                                               { op = "prize" }         all 30: the prize card

local roblox: any = (getfenv(1) :: any).game
local Shells = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("IslandShells"))
		else (require :: any)("../shared/IslandShells")
) :: any

local Server = {}
Server.__index = Server
Server.EVERY = 0.25

export type Opts = {
	sideQuests: any, -- server/SideQuests: state[uid], loaded[uid], mark(uid, key, value)
	pay: (userId: number, coins: number, gems: number) -> boolean, -- false: their game isn't open
	giveTitle: (userId: number, title: string) -> boolean,
	grantSkin: (userId: number, skin: string) -> boolean, -- false: not yet (try again later)
}

-- The box round every shell (and their reach), for a quick "nowhere near" test.
local box = { x0 = math.huge, x1 = -math.huge, z0 = math.huge, z1 = -math.huge }
for _, s in Shells.LIST do
	box.x0, box.x1 = math.min(box.x0, s.x - 20), math.max(box.x1, s.x + 20)
	box.z0, box.z1 = math.min(box.z0, s.z - 20), math.max(box.z1, s.z + 20)
end

function Server.new(opts: Opts)
	return setmetatable({ opts = opts }, Server)
end

-- The shells a player has found (nil until their side quests have loaded).
function Server.found(self: any, userId: number): { [string]: boolean }?
	local sq = self.opts.sideQuests
	if not sq.loaded[userId] then
		return nil
	end
	return Shells.fromState(sq.state[userId])
end

-- A player standing at (x, y, z): the shells they've just reached, each saved. Returns the events
-- for their client.
function Server.touch(self: any, userId: number, x: number, y: number, z: number): { { [string]: any } }
	local out = {}
	if x < box.x0 or x > box.x1 or z < box.z0 or z > box.z1 then
		return out
	end
	local found = self:found(userId)
	if not found then
		return out
	end
	for _, s in Shells.near(x, y, z, found) do
		if self.opts.sideQuests:mark(userId, Shells.key(s.id), 1) then
			found[s.id] = true
			table.insert(out, { op = "got", id = s.id, n = Shells.count(found) })
		end
	end
	if #out > 0 then
		for _, e in self:settle(userId) do
			table.insert(out, e)
		end
	end
	return out
end

-- Pays what's owed for all 30 (once each part: coins and gems with the title, then the paint).
function Server.settle(self: any, userId: number): { { [string]: any } }
	local out = {}
	local sq, opts = self.opts.sideQuests, self.opts
	local found = self:found(userId)
	if not found or Shells.count(found) < Shells.TOTAL then
		return out
	end
	local st = sq.state[userId]
	local prize = Shells.PRIZE
	if (st[Shells.PRIZE_KEY] or 0) < 1 and opts.pay(userId, prize.coins, prize.gems) then
		sq:mark(userId, Shells.PRIZE_KEY, 1)
		opts.giveTitle(userId, prize.title)
		table.insert(out, { op = "prize" })
	end
	if (st[Shells.PRIZE_KEY] or 0) >= 1 and (st[Shells.PAINT_KEY] or 0) < 1 and opts.grantSkin(userId, prize.skin) then
		sq:mark(userId, Shells.PAINT_KEY, 1)
	end
	return out
end

-- ---- In Roblox ------------------------------------------------------------------------------------

function Server.start(remotes: Instance, opts: Opts)
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local self = Server.new(opts)
	local event = Instance.new("RemoteEvent")
	event.Name = "IslandShell"
	event.Parent = remotes

	-- The attribute, once their side quests have loaded; and anything owed (the paint can't be
	-- given until the game's paints know it), tried again each minute while they play.
	local shown: { [number]: string } = {}
	local tried: { [number]: number } = {}
	local function show(player: Player)
		local found = self:found(player.UserId)
		if found then
			local text = Shells.encode(found)
			if shown[player.UserId] ~= text then
				shown[player.UserId] = text
				player:SetAttribute("IslandShells", text)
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
