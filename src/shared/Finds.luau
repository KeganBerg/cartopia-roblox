--!strict
-- A set of little things hidden round one of the far places, found by walking up to them (Mango
-- Key's 30 seashells, shared/IslandShells; the Sundown Badlands' 25 gold nuggets,
-- shared/DesertNuggets). Each set's module lists its spots, its prize and its saved keys;
-- Finds.dress adds what they all do with them. server/Finds decides when one's reached and pays the
-- prize, client/Finds draws the ones not found yet and the counter, client/FindsPanel the tracker.
--
-- Plain numbers (no Roblox calls), so the tests can check every spot.

local Finds = {}

export type Find = {
	id: string, -- saved by this: never change one
	area: string,
	hint: string,
	kind: string, -- how it's drawn (the set's own client module)
	x: number,
	y: number, -- its middle
	z: number,
}

-- set: { LIST, KEY (saved keys' start, "shell."), REACH (studs from the character's middle) }.
function Finds.dress(set: any): any
	set.TOTAL = #set.LIST

	local byId: { [string]: Find } = {}
	for _, s in set.LIST do
		byId[s.id] = s
	end
	set.byId = byId

	-- The saved state key of a find.
	function set.key(id: string): string
		return set.KEY .. id
	end

	-- What a player has found, from their side-quest state ({ [key] = number }), as a set of ids.
	function set.fromState(st: { [string]: number }?): { [string]: boolean }
		local out: { [string]: boolean } = {}
		for _, s in set.LIST do
			if st and (st[set.KEY .. s.id] or 0) > 0 then
				out[s.id] = true
			end
		end
		return out
	end

	-- "castle,pier,..." (in list order) and back. Unknown ids are dropped.
	function set.encode(found: { [string]: any }): string
		local ids = {}
		for _, s in set.LIST do
			if found[s.id] then
				table.insert(ids, s.id)
			end
		end
		return table.concat(ids, ",")
	end

	function set.decode(text: string?): { [string]: boolean }
		local out: { [string]: boolean } = {}
		for id in string.gmatch(text or "", "[^,]+") do
			if byId[id] then
				out[id] = true
			end
		end
		return out
	end

	function set.count(found: { [string]: any }): number
		local n = 0
		for _, s in set.LIST do
			if found[s.id] then
				n += 1
			end
		end
		return n
	end

	-- How many of an area's finds there are, and how many are found.
	function set.inArea(area: string, found: { [string]: any }): (number, number)
		local all, got = 0, 0
		for _, s in set.LIST do
			if s.area == area then
				all += 1
				if found[s.id] then
					got += 1
				end
			end
		end
		return got, all
	end

	-- The finds not yet found within REACH of (x, y, z).
	function set.near(x: number, y: number, z: number, found: { [string]: any }): { Find }
		local out = {}
		local r2 = set.REACH * set.REACH
		for _, s in set.LIST do
			if not found[s.id] then
				local dx, dy, dz = s.x - x, s.y - y, s.z - z
				if dx * dx + dy * dy + dz * dz <= r2 then
					table.insert(out, s)
				end
			end
		end
		return out
	end
	return set
end

return Finds
