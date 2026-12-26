--!strict
-- The Sundown Badlands' gold nuggets: 25 hidden all over the desert (round Cactus Junction and Gulch
-- City, by the railway and the mine, up ridges and down canyons, out in the open). Find all 25 for
-- Kegan's prize (2026-12-25): 75,000 coins, 750 gems, the Prospector title and the Desert Copper
-- paint.
--
-- A set of finds like Mango Key's seashells (shared/Finds): server/DesertNuggets decides when a
-- player has reached one, kept with their side quests ("nugget.<id>"); client/DesertNuggets draws
-- the ones they haven't found yet and the counter (only while in the desert); client/Panels/Nuggets
-- is the tracker it opens, client/Popups/Nuggets the prize card.
--
-- Each spot was picked on a surface a player can stand on, with nothing in the nugget's space
-- (tests/desertquests checks both against the desert's pieces). y is the nugget's middle.
--
-- Plain numbers (no Roblox calls), so the tests can check every spot.

local env = (getfenv(1) :: any)
local Finds = (
	if env.game
		then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Finds"))
		else (require :: any)("./Finds")
) :: any

local Nuggets = {}

Nuggets.TITLE = "Prospector"
Nuggets.PRIZE = { coins = 75000, gems = 750, title = "Prospector", skin = "desertcopper", skinName = "Desert Copper" }
-- How close (studs, from the character's middle) counts as reaching a nugget.
Nuggets.REACH = 7
-- The saved keys (server/SideQuests only keeps "name.part" keys): one per nugget, the prize paid
-- (coins, gems, title) and the paint given (tried again until the game's paints know it).
Nuggets.KEY = "nugget."
Nuggets.PRIZE_KEY = "nuggetPrize.paid"
Nuggets.PAINT_KEY = "nuggetPrize.paint"

-- The player's attribute with what they've found, the remote the server tells their client by.
Nuggets.ATTR = "DesertNuggets"
Nuggets.REMOTE = "DesertNugget"

export type Nugget = {
	id: string, -- saved by this: never change one
	area: string,
	hint: string,
	kind: string, -- "lump" or "quartz" (gold in white crystal)
	x: number,
	y: number,
	z: number,
}

-- The areas, in the tracker's order.
Nuggets.AREAS = { "Cactus Junction", "Gulch City", "Rails & Mine", "Rocks & Ridges", "Open Desert" }
Nuggets.ICONS = { ["Cactus Junction"] = "⛽", ["Gulch City"] = "🏚️", ["Rails & Mine"] = "🚂", ["Rocks & Ridges"] = "🦅", ["Open Desert"] = "🌵" }

Nuggets.LIST = {
	{ id = "pool", area = "Cactus Junction", hint = "In the middle of the motel's pool", kind = "lump", x = 6767, y = 6.8, z = 6699.1 },
	{ id = "watertower", area = "Cactus Junction", hint = "Under the tall water tower", kind = "lump", x = 6798.1, y = 6.6, z = 6560.5 },
	{ id = "gasback", area = "Cactus Junction", hint = "Behind the Last Chance Gas mini mart", kind = "quartz", x = 6582.5, y = 6.6, z = 6762.1 },
	{ id = "petes", area = "Cactus Junction", hint = "Round the back of Prickly Pete's", kind = "lump", x = 6739.4, y = 6.6, z = 6868.1 },
	{ id = "welcome", area = "Cactus Junction", hint = "Behind the Welcome sign on the way in", kind = "lump", x = 6634.8, y = 6.4, z = 6582.5 },
	{ id = "graves", area = "Gulch City", hint = "In the old church's graveyard", kind = "quartz", x = 7819.5, y = 13.6, z = 6941.2 },
	{ id = "windmill", area = "Gulch City", hint = "Up the ladder, on top of the windmill", kind = "lump", x = 8022.3, y = 36.8, z = 6878.7 },
	{ id = "hotel", area = "Gulch City", hint = "Behind the Grand Hotel", kind = "lump", x = 8047.6, y = 6.6, z = 7003.9 },
	{ id = "livery", area = "Gulch City", hint = "Inside the old livery stable", kind = "quartz", x = 7997.7, y = 6.6, z = 6926.5 },
	{ id = "porch", area = "Gulch City", hint = "On the Grand Hotel's front porch", kind = "lump", x = 8031.9, y = 7.5, z = 6975.5 },
	{ id = "cart", area = "Rails & Mine", hint = "On top of the mine's ore cart", kind = "lump", x = 9063.5, y = 12.2, z = 7048.9 },
	{ id = "tunnel", area = "Rails & Mine", hint = "Deep in the Lucky Strike Mine", kind = "quartz", x = 9082.6, y = 6.8, z = 7037.7 },
	{ id = "trestle", area = "Rails & Mine", hint = "Down in the gorge, under the trestle", kind = "lump", x = 7986.1, y = -40.1, z = 7556.1 },
	{ id = "walk", area = "Rails & Mine", hint = "On the trestle's walkway, by the train", kind = "lump", x = 7972.3, y = 10.3, z = 7545.4 },
	{ id = "bridge", area = "Rails & Mine", hint = "Down in the gorge, under the road bridge", kind = "quartz", x = 7857.4, y = -40.2, z = 7738.6 },
	{ id = "bend", area = "Rocks & Ridges", hint = "On the floor of Rattlesnake Canyon", kind = "lump", x = 8630.2, y = -36.5, z = 6664.5 },
	{ id = "rim", area = "Rocks & Ridges", hint = "On the very edge of Rattlesnake Canyon", kind = "lump", x = 8564.5, y = 4.8, z = 6694.9 },
	{ id = "mesa", area = "Rocks & Ridges", hint = "On the red rocks at Eagle Mesa's foot", kind = "quartz", x = 7662.2, y = 19, z = 6081.1 },
	{ id = "ridge", area = "Rocks & Ridges", hint = "On top of Bone Ridge", kind = "lump", x = 7078.8, y = 25.9, z = 8959.8 },
	{ id = "dial", area = "Rocks & Ridges", hint = "In the middle of the giant sun dial", kind = "lump", x = 8131.6, y = 8.8, z = 7919.5 },
	{ id = "salt", area = "Open Desert", hint = "Past the far end of the salt flats' lane", kind = "quartz", x = 6417, y = 4.6, z = 8432.2 },
	{ id = "timing", area = "Open Desert", hint = "Under the timing tower on the salt flats", kind = "lump", x = 6572.6, y = 4.6, z = 8191.8 },
	{ id = "dune", area = "Open Desert", hint = "On top of a tall dune in the Dune Sea", kind = "lump", x = 8114.8, y = 37.1, z = 9183.9 },
	{ id = "cactus", area = "Open Desert", hint = "Behind a tall cactus by the Gulch Road", kind = "quartz", x = 7283.6, y = 5.7, z = 7069.3 },
	{ id = "tent", area = "Open Desert", hint = "Inside a tent at the Bone Ridge dig", kind = "lump", x = 7084.8, y = 6.7, z = 8824.3 },
} :: { Nugget }

return Finds.dress(Nuggets)
