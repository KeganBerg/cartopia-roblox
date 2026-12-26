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

-- The free plot next to a friend's town in this server, if there's one (nil: the claim's default).
function AutoPlot.pick(player: Player): number?
	local world = workspace:FindFirstChild("World")
	local plots = world and world:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	type Lot = { i: number, o: Vector3, free: boolean, owner: number? }
	local lots: { Lot } = {}
	for _, m in plots:GetChildren() do
		local i = m:GetAttribute("Index")
		local o = m:GetAttribute("Origin")
		if type(i) == "number" and typeof(o) == "Vector3" then
			local owner = m:GetAttribute("Owner")
			table.insert(lots, { i = i, o = o, free = m:GetAttribute("Free") == true, owner = if type(owner) == "number" then owner else nil })
		end
	end
	table.sort(lots, function(a, b)
		return a.i < b.i
	end)
	local friends: { [number]: boolean } = {}
	for _, l in lots do
		local owner = l.owner
		if not l.free and owner and owner ~= player.UserId and friends[owner] == nil then
			local ok, yes = pcall(player.IsFriendsWith, player, owner)
			friends[owner] = ok and yes == true
		end
	end
	for _, l in lots do
		if l.free then
			for _, o in lots do
				if not o.free and o.owner and friends[o.owner] and (o.o - l.o).Magnitude < PITCH * 1.5 then
					return l.i
				end
			end
		end
	end
	return nil
end

-- Claims a plot for a returning player (yields: the claim waits for a new server's 3D shapes).
-- Returns whether they have a town now; false leaves them on the plot picker as before.
function AutoPlot.place(player: Player): boolean
	local claim = AutoPlot.claim
	if not claim or not player.Parent then
		return false
	end
	local want = AutoPlot.pick(player)
	local ok, slot = pcall(claim, player, want)
	if ok and slot == nil and want ~= nil then
		-- (Their friend's neighbour plot went in the meantime: the default one.)
		ok, slot = pcall(claim, player, nil)
	end
	return ok and slot ~= nil
end

return AutoPlot
