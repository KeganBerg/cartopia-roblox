--!strict
-- A returning player's plot, picked for them as they join, so the loading screen lifts straight
-- into their own town: only a brand-new player gets the plot picker (client/Popups/Claim). Before,
-- everyone picked a plot on every join and then waited for their town to load a second time
-- ("Building your town…") after the loading screen (Kegan, 2026-12-26).
--
-- The pick is the picker's own "best spot": a free plot next to a friend's town, else the free one
-- nearest the hub (the claim's default when given no plot).

local AutoPlot = {}

-- The server's claim (set by init.server once it's defined): claim(player, plot?) -> (slot?, why?).
AutoPlot.claim = nil :: ((Player, any) -> (number?, string?))?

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
	return AutoPlot.nearFriend(lots, function(owner)
		if owner == player.UserId then
			return false
		end
		local ok, yes = pcall(player.IsFriendsWith, player, owner)
		return ok and yes == true
	end)
end

-- Claims a plot for a returning player (yields: the claim waits for a new server's 3D shapes).
-- Returns whether they have a town now; false leaves them on the plot picker as before.
function AutoPlot.place(player: Player): boolean
	local claim = AutoPlot.claim
	if not claim or not player.Parent then
		return false
	end
	local want = AutoPlot.pick(player)
	return AutoPlot.claimWith(claim, player, want)
end

-- Claims want, or the claim's default plot if want went in the meantime; true if they got one.
function AutoPlot.claimWith(claim: (Player, any) -> (number?, string?), player: Player, want: number?): boolean
	local ok, slot = pcall(claim, player, want)
	if ok and slot == nil and want ~= nil then
		-- (Their friend's neighbour plot went in the meantime: the default one.)
		ok, slot = pcall(claim, player, nil)
	end
	return ok and slot ~= nil
end

return AutoPlot
