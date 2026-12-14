--!strict
-- Towns of players who aren't in this server (offline, or playing on another server), built
-- read-only on a spare plot so anyone who presses Visit on them can look round it (shown from
-- above, one plot, as their own town view: client/Popups/Visit, TownCamera.setFocus).
--
-- This keeps the bookkeeping only: which away town is on which plot, when someone last stood on
-- it, and which plot a new one (or a joining player) gets. server/init builds and clears the
-- towns themselves: it opens the town from its last save (Saves.peek) without taking its lock, so
-- nothing here is ever written back; a copy is just as the owner last left it.
--
-- Plots are shared with real players, who always come first: an away town gives way to a player
-- who wants its plot, and to its owner joining this server.

local AwayTowns = {}
AwayTowns.__index = AwayTowns

-- At most this many away towns in a server at once (each is a whole town in memory).
AwayTowns.MAX = 4
-- An away town nobody has stood on for this long (seconds) is cleared.
AwayTowns.IDLE = 3 * 60
-- One somebody stood on this recently (seconds) is in use: a new one never clears it.
AwayTowns.BUSY = 20

export type Entry = { userId: number, plot: number, at: number, view: any? }
export type AwayTowns = typeof(setmetatable({} :: { now: () -> number, byPlot: { [number]: Entry } }, AwayTowns))

function AwayTowns.new(now: () -> number): AwayTowns
	return setmetatable({ now = now, byPlot = {} }, AwayTowns)
end

-- The away town of this player, if one is built here.
function AwayTowns.of(self: AwayTowns, userId: number): Entry?
	for _, e in self.byPlot do
		if e.userId == userId then
			return e
		end
	end
	return nil
end

-- Whose away town is on plot i, or nil.
function AwayTowns.at(self: AwayTowns, plot: number): number?
	local e = self.byPlot[plot]
	return if e then e.userId else nil
end

function AwayTowns.count(self: AwayTowns): number
	local n = 0
	for _ in self.byPlot do
		n += 1
	end
	return n
end

-- Where a new away town goes: the first plot no player owns and no away town is on, or the plot
-- of the away town left alone longest when there are already MAX of them (returned as evict, to
-- clear first). nil when every plot is a player's, or all MAX are in use.
function AwayTowns.pick(self: AwayTowns, plots: number, owned: (number) -> boolean): (number?, Entry?)
	if self:count() < AwayTowns.MAX then
		for i = plots - 1, 0, -1 do
			-- From the far end, so the plots nearest the hub stay free for players joining.
			if not owned(i) and not self.byPlot[i] then
				return i, nil
			end
		end
	end
	-- Never one somebody is looking round right now (touched within BUSY seconds).
	local oldest: Entry? = nil
	local t = self.now()
	for _, e in self.byPlot do
		if t - e.at >= AwayTowns.BUSY and (not oldest or e.at < oldest.at) then
			oldest = e
		end
	end
	if oldest then
		return oldest.plot, oldest
	end
	return nil, nil
end

-- What a peek at their save (pcall(Saves.peek)) gives to show: the save, or why not ("no town":
-- they never played; "couldn't load": the read failed or the save isn't a town). Nothing that
-- isn't a real town is ever opened, so no blank town is built in its place.
function AwayTowns.usable(ok: boolean, save: any): (any?, string?)
	if not ok then
		return nil, "couldn't load"
	end
	if save == nil then
		return nil, "no town"
	end
	if type(save) ~= "table" or type(save.level) ~= "number" or type(save.buildings) ~= "table" then
		return nil, "couldn't load"
	end
	return save, nil
end

-- How long a visit waits for their save to be read (seconds) before saying to try again.
AwayTowns.WAIT = 15

function AwayTowns.add(self: AwayTowns, userId: number, plot: number, view: any?): Entry
	local e: Entry = { userId = userId, plot = plot, at = self.now(), view = view }
	self.byPlot[plot] = e
	return e
end

-- Someone is on plot i (or just asked to visit it): it isn't idle.
function AwayTowns.touch(self: AwayTowns, plot: number)
	local e = self.byPlot[plot]
	if e then
		e.at = self.now()
	end
end

function AwayTowns.remove(self: AwayTowns, plot: number): Entry?
	local e = self.byPlot[plot]
	self.byPlot[plot] = nil
	return e
end

-- The away towns nobody has stood on for IDLE seconds.
function AwayTowns.idle(self: AwayTowns): { Entry }
	local out = {}
	local t = self.now()
	for _, e in self.byPlot do
		if t - e.at >= AwayTowns.IDLE then
			table.insert(out, e)
		end
	end
	return out
end

return AwayTowns
