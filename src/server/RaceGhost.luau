--!strict
-- Cars in a race go through each other (Kegan, 2026-12-28: "make sure collision is off during
-- races"): rivals, other players and traffic can't knock a racer off, while the road, the walls and
-- the barriers stay solid.
--   - RaceGhost.add(fn): one kind of race says whether a player is in it (init.server adds each).
--   - The player's RaceGhost attribute is true from the race's start till it's over, however it
--     ended: client/Crashes then lets their car through every other one.
--   - Their avatar (the hidden driver the car is built round, which Roblox moves) goes in a
--     collision group that touches the world but no other player.
-- The demolition derby and Car Soccer aren't added: there the bumps are the game.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local RaceGhost = {}

RaceGhost.PEOPLE = "People" -- every player's avatar
RaceGhost.RACERS = "Racers" -- the ones in a race
RaceGhost.CLEAR = 14 -- studs: a race that ends inside another car stays a ghost till it's this far off
RaceGhost.CLEAR_MOST = 5 -- or this long after (s)
local RIDER = "Rider" -- the driver figures in the cars (server/Driver.GROUP)

local kinds: { (Player) -> boolean } = {}

function RaceGhost.add(fn: (Player) -> boolean)
	table.insert(kinds, fn)
end

local function racing(player: Player): boolean
	for _, fn in kinds do
		local ok, yes = pcall(fn, player)
		if ok and yes then
			return true
		end
	end
	return false
end

local function group(d: Instance, name: string)
	if d:IsA("BasePart") and d.CollisionGroup ~= RIDER and d.CollisionGroup ~= name then
		d.CollisionGroup = name
	end
end

local function groupOf(player: Player): string
	return if player:GetAttribute("RaceGhost") == true then RaceGhost.RACERS else RaceGhost.PEOPLE
end

local function dress(player: Player, character: Instance)
	local name = groupOf(player)
	for _, d in character:GetDescendants() do
		group(d, name)
	end
end

-- Whether another player's avatar is right by this one.
local function crowded(player: Player): boolean
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	for _, p in Players:GetPlayers() do
		local o = p ~= player and p.Character
		local r = o and o:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r and (r.Position - root.Position).Magnitude < RaceGhost.CLEAR then
			return true
		end
	end
	return false
end

function RaceGhost.start()
	local Physics = game:GetService("PhysicsService")
	for _, name in { RaceGhost.PEOPLE, RaceGhost.RACERS, RIDER } do
		pcall(function()
			Physics:RegisterCollisionGroup(name) -- (Rider: server/Driver has it already)
		end)
	end
	Physics:CollisionGroupSetCollidable(RaceGhost.RACERS, RaceGhost.RACERS, false)
	Physics:CollisionGroupSetCollidable(RaceGhost.RACERS, RaceGhost.PEOPLE, false)
	Physics:CollisionGroupSetCollidable(RIDER, RaceGhost.PEOPLE, false)
	Physics:CollisionGroupSetCollidable(RIDER, RaceGhost.RACERS, false)

	local function added(player: Player)
		local function character(c: Model)
			dress(player, c)
			c.DescendantAdded:Connect(function(d: Instance)
				group(d, groupOf(player))
			end)
		end
		player.CharacterAdded:Connect(character)
		if player.Character then
			character(player.Character)
		end
	end
	Players.PlayerAdded:Connect(added)
	for _, p in Players:GetPlayers() do
		added(p)
	end

	local overAt: { [Player]: number } = {}
	Players.PlayerRemoving:Connect(function(player: Player)
		overAt[player] = nil
	end)
	local function set(player: Player, on: boolean)
		player:SetAttribute("RaceGhost", if on then true else nil)
		if player.Character then
			dress(player, player.Character)
		end
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		for _, player in Players:GetPlayers() do
			local is = player:GetAttribute("RaceGhost") == true
			if racing(player) then
				overAt[player] = nil
				if not is then
					set(player, true)
				end
			elseif is then
				local now = os.clock()
				local over = overAt[player] or now
				overAt[player] = over
				if now - over > RaceGhost.CLEAR_MOST or not crowded(player) then
					overAt[player] = nil
					set(player, false)
				end
			end
		end
	end)
end

return RaceGhost
