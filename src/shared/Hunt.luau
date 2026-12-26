--!strict
-- A hidden-things hunt out in the world: Mango Key's seashells (shared/IslandShells) and others like
-- them. Each is a table of its own words, spots and prize (Hunt.make fills in the rest); server/Hunt
-- decides when a player has reached one and pays the prize, client/Hunt draws what's left to find
-- and the counter, client/HuntPanel is the tracker and client/HuntPrize the prize card.
--
-- What a hunt gives:
--   LIST    { id, area, hint, kind, x, y, z }: every spot; saved by id, never change one
--   AREAS, ICONS   the tracker's areas in order, and each one's emoji
--   PRIZE   { coins, gems, title, skin, skinName }
--   REACH   how close (studs, from the character's middle) counts as reaching one
--   KEY, PRIZE_KEY, PAINT_KEY   the saved keys (server/SideQuests keeps "name.part" keys)
--   ATTR    the player attribute with the ids found; ZONE the one that's true while they're there
--   REMOTE  the server's event; PANEL the tracker's id; PILL the counter's name
--   TITLE_WORDS, PRIZE_WORDS   the tracker's title and the prize card's headline
--   ICON    its emoji; COLORS { tile, tileEdge, chip, chipText, bar0, bar1 } the tracker's
--
-- Plain numbers (no Roblox calls), so the tests can check every spot.

local Hunt = {}

function Hunt.make(H: any): any
	H.TOTAL = #H.LIST

	local byId: { [string]: any } = {}
	for _, s in H.LIST do
		byId[s.id] = s
	end
	H.byId = byId

	-- The saved state key of one.
	function H.key(id: string): string
		return H.KEY .. id
	end

	-- What's found in a player's side-quest state ({ [key] = number }), as a set of ids.
	function H.fromState(st: { [string]: number }?): { [string]: boolean }
		local out: { [string]: boolean } = {}
		for _, s in H.LIST do
			if st and (st[H.KEY .. s.id] or 0) > 0 then
				out[s.id] = true
			end
		end
		return out
	end

	-- "castle,pier,..." (in list order) and back. Unknown ids are dropped.
	function H.encode(found: { [string]: any }): string
		local ids = {}
		for _, s in H.LIST do
			if found[s.id] then
				table.insert(ids, s.id)
			end
		end
		return table.concat(ids, ",")
	end

	function H.decode(text: string?): { [string]: boolean }
		local out: { [string]: boolean } = {}
		for id in string.gmatch(text or "", "[^,]+") do
			if byId[id] then
				out[id] = true
			end
		end
		return out
	end

	function H.count(found: { [string]: any }): number
		local n = 0
		for _, s in H.LIST do
			if found[s.id] then
				n += 1
			end
		end
		return n
	end

	-- How many an area has, and how many are found.
	function H.inArea(area: string, found: { [string]: any }): (number, number)
		local all, got = 0, 0
		for _, s in H.LIST do
			if s.area == area then
				all += 1
				if found[s.id] then
					got += 1
				end
			end
		end
		return got, all
	end

	-- What's not yet found within REACH of (x, y, z).
	function H.near(x: number, y: number, z: number, found: { [string]: any }): { any }
		local out = {}
		local r2 = H.REACH * H.REACH
		for _, s in H.LIST do
			if not found[s.id] then
				local dx, dy, dz = s.x - x, s.y - y, s.z - z
				if dx * dx + dy * dy + dz * dz <= r2 then
					table.insert(out, s)
				end
			end
		end
		return out
	end
	return H
end

return Hunt
