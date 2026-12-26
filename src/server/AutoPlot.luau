--!strict
-- Every player's plot, picked for them as they join, so the loading screen lifts straight into
-- their own finished town (Kegan, 2026-12-26: "you click play ... automatically assigned a plot
-- and their city is built and they're in the town view ready to play"). Before, everyone picked a
-- plot on every join and then waited for their town to load a second time ("Building your town…")
-- after the loading screen. The plot picker (client/Popups/Claim) is only the fallback when no plot
-- can be claimed.
--
-- The pick is the picker's own "best spot": a free plot next to a friend's town, else the free one
-- nearest the hub (the claim's default when given no plot).

local AutoPlot = {}

-- The server's claim (set by init.server once it's defined): claim(player, plot?) -> (slot?, why?).
AutoPlot.claim = nil :: ((Player, any) -> (number?, string?))?

local FRIEND_WAIT = 2 -- seconds the friends lookup may add to a join
local PITCH = 1400 -- server/World.PITCH: plots this far apart (and diagonals) are neighbours

export type Lot = { i: number, o: Vector3, free: boolean, owner: number? }

-- The first free lot (by index) next to a town whose owner isFriend says is a friend, else nil.
function AutoPlot.nearFriend(lots: { Lot }, isFriend: (number) -> boolean): number?
	local sorted = table.clone(lots)
	table.sort(sorted, function(a, b)
		return a.i < b.i
	end)
	local friends: { [number]: boolean } = {}
	for _, l in sorted do
		local owner = l.owner
		if not l.free and owner and friends[owner] == nil then
			friends[owner] = isFriend(owner)
		end
	end
	for _, l in sorted do
		if l.free then
			for _, o in sorted do
				if not o.free and o.owner and friends[o.owner] and (o.o - l.o).Magnitude < PITCH * 1.5 then
					return l.i
				end
			end
		end
	end
	return nil
end

-- The free plot next to a friend's town in this server, if there's one (nil: the claim's default).
function AutoPlot.pick(player: Player): number?
	local world = workspace:FindFirstChild("World")
	local plots = world and world:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	local lots: { Lot } = {}
	for _, m in plots:GetChildren() do
		local i = m:GetAttribute("Index")
		local o = m:GetAttribute("Origin")
		if type(i) == "number" and typeof(o) == "Vector3" then
			local owner = m:GetAttribute("Owner")
			table.insert(lots, { i = i, o = o, free = m:GetAttribute("Free") == true, owner = if type(owner) == "number" then owner else nil })
		end
	end
	-- Who among the plots' owners is a friend: asked all at once and given FRIEND_WAIT seconds
	-- at most (Roblox's friends lookup is a web call; asked one after another on a busy server it
	-- could hold the join far too long). Anyone not answered in time counts as not a friend.
	local friends: { [number]: boolean } = {}
	local asked = 0
	for _, l in lots do
		local owner = l.owner
		if not l.free and owner and owner ~= player.UserId and friends[owner] == nil then
			friends[owner] = false
			asked += 1
			task.spawn(function()
				local ok, yes = pcall(player.IsFriendsWith, player, owner)
				friends[owner] = ok and yes == true
				asked -= 1
			end)
		end
	end
	local waitFrom = os.clock()
	while asked > 0 and os.clock() - waitFrom < FRIEND_WAIT do
		task.wait(0.05)
	end
	local answer = table.clone(friends)
	return AutoPlot.nearFriend(lots, function(owner)
		return answer[owner] == true
	end)
end

-- Claims a plot for a joining player (yields: the claim waits up to 45 s for a new server's 3D shapes).
-- Returns whether they have a town now; false leaves them on the plot picker as before.
function AutoPlot.place(player: Player): boolean
	local claim = AutoPlot.claim
	if not claim or not player.Parent then
		return false
	end
	local want = AutoPlot.pick(player)
	return AutoPlot.claimWith(claim, player, want)
end

-- Claims want, else (taken, or the claim failed) the claim's default plot; true if they got one.
function AutoPlot.claimWith(claim: (Player, any) -> (number?, string?), player: Player, want: number?): boolean
	local ok, slot = pcall(claim, player, want)
	if not ok or slot == nil then
		-- (Their friend's neighbour plot went in the meantime, or a step failed: the default one,
		-- which also finishes a claim that got as far as taking the plot.)
		ok, slot = pcall(claim, player, nil)
	end
	return ok and slot ~= nil
end

return AutoPlot
