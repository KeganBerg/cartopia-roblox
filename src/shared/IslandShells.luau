--!strict
-- Mango Key's seashells: 30 shiny shells hidden round the island (on its beaches, up high on
-- towers and decks, in the jungle and up Mount Ember). Find all 30 for Kegan's prize (2026-12-23):
-- 75,000 coins, 750 gems, the Beachcomber title and the Coral Reef paint.
--
-- server/IslandShells decides when a player has reached one (it checks where their character is)
-- and keeps what each player has found with their side quests (server/SideQuests mark,
-- "shell.<id>"); client/IslandShells draws the shells they haven't found yet and the 🐚 counter
-- (only while on the island); client/Panels/Shells is the tracker it opens.
--
-- Each spot was picked on a surface a player can stand on, with nothing solid in the shell's
-- space (tests/island checks both against the island's pieces). y is the shell's middle.
--
-- Plain numbers (no Roblox calls), so the tests can check every spot.

local Shells = {}

Shells.TITLE = "Beachcomber"
Shells.PRIZE = { coins = 75000, gems = 750, title = "Beachcomber", skin = "coralreef", skinName = "Coral Reef" }
-- How close (studs, from the character's middle) counts as reaching a shell.
Shells.REACH = 7
-- The saved keys (server/SideQuests only keeps "name.part" keys): one per shell, the prize paid
-- (coins, gems, title) and the paint given (tried again until the game's paints know it).
Shells.KEY = "shell."
Shells.PRIZE_KEY = "shellPrize.paid"
Shells.PAINT_KEY = "shellPrize.paint"

export type Shell = {
	id: string, -- saved by this: never change one
	area: string,
	hint: string,
	kind: string, -- "scallop" or "conch" (how it's drawn)
	x: number,
	y: number,
	z: number,
}

-- The areas, in the tracker's order.
Shells.AREAS = { "Beaches", "Up High", "Jungle", "Volcano" }
Shells.ICONS = { Beaches = "🏖️", ["Up High"] = "🗼", Jungle = "🌴", Volcano = "🌋" }

Shells.LIST = {
	-- The beaches round the coast.
	{ id = "castle", area = "Beaches", hint = "By the sandcastles on Palm Beach", kind = "scallop", x = -17045, y = 1.8, z = -11570 },
	{ id = "volley", area = "Beaches", hint = "Near the beach volleyball net", kind = "conch", x = -16940, y = 3.2, z = -11603.6 },
	{ id = "driftwood", area = "Beaches", hint = "By the driftwood near the turtle nests", kind = "scallop", x = -17266.8, y = 3.0, z = -11627.9 },
	{ id = "stacks", area = "Beaches", hint = "On the sand facing the sea stacks", kind = "conch", x = -17835.3, y = 2.5, z = -11713.1 },
	{ id = "boulders", area = "Beaches", hint = "On a big boulder below the lighthouse", kind = "scallop", x = -18068.8, y = 6.3, z = -12189.7 },
	{ id = "market", area = "Beaches", hint = "On the fishing village's deck", kind = "conch", x = -18139.2, y = 4.0, z = -12475.8 },
	{ id = "cabana", area = "Beaches", hint = "On a day bed at the Beach Resort", kind = "scallop", x = -16407, y = 5.3, z = -11963.5 },
	{ id = "dunetop", area = "Beaches", hint = "On top of the tallest sand dune", kind = "conch", x = -17600.9, y = 21.0, z = -12889.2 },
	{ id = "mangrove", area = "Beaches", hint = "On the mangrove boardwalk", kind = "scallop", x = -16756.6, y = 4.2, z = -13014.4 },
	{ id = "surfclub", area = "Beaches", hint = "By the surfboard rack at Surf Point", kind = "conch", x = -16615.7, y = 5.1, z = -12736.2 },
	{ id = "seaplane", area = "Beaches", hint = "At the end of the seaplane jetty", kind = "scallop", x = -17125.4, y = 3.8, z = -13141.1 },
	{ id = "pier", area = "Beaches", hint = "At the far end of the ferry pier", kind = "conch", x = -16729.4, y = 6.7, z = -11600.5 },
	-- Up high: towers, decks and the grandstand.
	{ id = "lifeguard", area = "Up High", hint = "Up the lifeguard tower at Surf Point", kind = "scallop", x = -16667.1, y = 12.3, z = -12780.3 },
	{ id = "lookout", area = "Up High", hint = "At the very top of the jungle treehouse", kind = "conch", x = -17784.1, y = 46.3, z = -12476.5 },
	{ id = "tower", area = "Up High", hint = "Up the ladder on the airstrip's tower", kind = "scallop", x = -17285.8, y = 21.9, z = -12796 },
	{ id = "lighthouse", area = "Up High", hint = "On the grassy top of Lighthouse Point", kind = "conch", x = -18059.3, y = 15.6, z = -12143.2 },
	{ id = "grandstand", area = "Up High", hint = "On a bench in the dunes grandstand", kind = "scallop", x = -17431.6, y = 9.5, z = -12947.8 },
	-- The jungle.
	{ id = "ruins", area = "Jungle", hint = "Up the steps of the jungle ruins", kind = "conch", x = -17657.3, y = 21.9, z = -12042.4 },
	{ id = "trail", area = "Jungle", hint = "On the jungle trail by the banana plants", kind = "scallop", x = -17722.0, y = 17.2, z = -12216.5 },
	{ id = "poolrock", area = "Jungle", hint = "On a big rock by the waterfall's pool", kind = "conch", x = -17617.1, y = 17.6, z = -12369.0 },
	{ id = "bridge", area = "Jungle", hint = "Halfway over the rope bridge", kind = "scallop", x = -17706.3, y = 14.3, z = -11972.6 },
	{ id = "log", area = "Jungle", hint = "On a mossy log by the jungle trail", kind = "conch", x = -17947.3, y = 7.2, z = -12304.4 },
	{ id = "landing", area = "Jungle", hint = "Where the zipline lands", kind = "scallop", x = -17990.4, y = 7.2, z = -12542.4 },
	-- Mount Ember.
	{ id = "rim", area = "Volcano", hint = "On the deck at the crater's rim", kind = "conch", x = -17159.5, y = 219.7, z = -12378.4 },
	{ id = "observatory", area = "Volcano", hint = "Inside the volcano observatory", kind = "scallop", x = -17118.8, y = 219.4, z = -12393.6 },
	{ id = "tube1", area = "Volcano", hint = "At the mouth of the lower lava tube", kind = "conch", x = -17138.7, y = 77.6, z = -12062.2 },
	{ id = "tube2", area = "Volcano", hint = "At the mouth of the upper lava tube", kind = "scallop", x = -17166.2, y = 134.7, z = -12147.1 },
	{ id = "hairpin", area = "Volcano", hint = "On a hairpin bend up Mount Ember", kind = "conch", x = -17315.1, y = 142.7, z = -12177.0 },
	{ id = "embersign", area = "Volcano", hint = "By the sign at the foot of Mount Ember", kind = "scallop", x = -17281.0, y = 9.8, z = -11774.4 },
	{ id = "summit", area = "Volcano", hint = "On the last bend below the summit", kind = "conch", x = -17323.8, y = 197.2, z = -12281.6 },
} :: { Shell }

Shells.TOTAL = #Shells.LIST

local byId: { [string]: Shell } = {}
for _, s in Shells.LIST do
	byId[s.id] = s
end
Shells.byId = byId

-- The saved state key of a shell.
function Shells.key(id: string): string
	return Shells.KEY .. id
end

-- The shells found in a player's side-quest state ({ [key] = number }), as a set of ids.
function Shells.fromState(st: { [string]: number }?): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, s in Shells.LIST do
		if st and (st[Shells.KEY .. s.id] or 0) > 0 then
			out[s.id] = true
		end
	end
	return out
end

-- "castle,pier,..." (in list order) and back. Unknown ids are dropped.
function Shells.encode(found: { [string]: any }): string
	local ids = {}
	for _, s in Shells.LIST do
		if found[s.id] then
			table.insert(ids, s.id)
		end
	end
	return table.concat(ids, ",")
end

function Shells.decode(text: string?): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for id in string.gmatch(text or "", "[^,]+") do
		if byId[id] then
			out[id] = true
		end
	end
	return out
end

function Shells.count(found: { [string]: any }): number
	local n = 0
	for _, s in Shells.LIST do
		if found[s.id] then
			n += 1
		end
	end
	return n
end

-- How many of an area's shells there are, and how many are found.
function Shells.inArea(area: string, found: { [string]: any }): (number, number)
	local all, got = 0, 0
	for _, s in Shells.LIST do
		if s.area == area then
			all += 1
			if found[s.id] then
				got += 1
			end
		end
	end
	return got, all
end

-- The shells not yet found within REACH of (x, y, z).
function Shells.near(x: number, y: number, z: number, found: { [string]: any }): { Shell }
	local out = {}
	local r2 = Shells.REACH * Shells.REACH
	for _, s in Shells.LIST do
		if not found[s.id] then
			local dx, dy, dz = s.x - x, s.y - y, s.z - z
			if dx * dx + dy * dy + dz * dz <= r2 then
				table.insert(out, s)
			end
		end
	end
	return out
end

return Shells
