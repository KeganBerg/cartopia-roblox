--!strict
-- Snowcrest Peaks' snow globes: 25 hidden all over the resort (in Alpenglow Village, along the lifts
-- and runs, on Lake Glassmere, round the lodge and the hot springs, up at Eagle Leap and the Old
-- Line). Find all 25 for Kegan's prize (2026-12-26): 75,000 coins, 750 gems, the Globe Hunter title
-- and the Glacier Pearl paint.
--
-- A set of finds like Mango Key's seashells (shared/Finds): server/SnowGlobes decides when a player
-- has reached one, kept with their side quests ("globe.<id>"); client/SnowGlobes draws the ones they
-- haven't found yet and the counter (only while at the resort); client/Panels/Globes is the tracker
-- it opens, client/Popups/Globes the prize card.
--
-- Each spot was picked on a surface a player can stand on, with nothing in the globe's space
-- (tests/snowglobes checks both against the resort's pieces). y is the globe's middle.
--
-- Plain numbers (no Roblox calls), so the tests can check every spot.

local env = (getfenv(1) :: any)
local Finds = (
	if env.game
		then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Finds"))
		else (require :: any)("./Finds")
) :: any

local Globes = {}

Globes.TITLE = "Globe Hunter"
Globes.PRIZE = { coins = 75000, gems = 750, title = "Globe Hunter", skin = "glacierpearl", skinName = "Glacier Pearl" }
-- How close (studs, from the character's middle) counts as reaching a globe.
Globes.REACH = 7
-- The saved keys (server/SideQuests only keeps "name.part" keys): one per globe, the prize paid
-- (coins, gems, title) and the paint given (tried again until the game's paints know it).
Globes.KEY = "globe."
Globes.PRIZE_KEY = "globePrize.paid"
Globes.PAINT_KEY = "globePrize.paint"

-- The player's attribute with what they've found, the remote the server tells their client by.
Globes.ATTR = "SnowGlobes"
Globes.REMOTE = "SnowGlobe"

export type Globe = {
	id: string, -- saved by this: never change one
	area: string,
	hint: string,
	kind: string, -- what's inside: "pine", "cabin" or "snowman"
	x: number,
	y: number,
	z: number,
}

-- The areas, in the tracker's order.
Globes.AREAS = { "Alpenglow Village", "Lifts & Slopes", "Lake Glassmere", "Lodge & Springs", "Eagle Leap & Old Line" }
Globes.ICONS = { ["Alpenglow Village"] = "🏘️", ["Lifts & Slopes"] = "⛷️", ["Lake Glassmere"] = "⛸️", ["Lodge & Springs"] = "♨️", ["Eagle Leap & Old Line"] = "🦅" }

Globes.LIST = {
	{ id = "cafe", area = "Alpenglow Village", hint = "Behind the Fondue & Fireside cafe", kind = "pine", x = 7141.8, y = 71.6, z = -7226.6 },
	{ id = "tree", area = "Alpenglow Village", hint = "By the big tree in the plaza", kind = "cabin", x = 7118.4, y = 72.4, z = -7097.2 },
	{ id = "rink", area = "Alpenglow Village", hint = "Right in the middle of the ice rink", kind = "snowman", x = 7046.3, y = 72.6, z = -7152.4 },
	{ id = "icebox", area = "Alpenglow Village", hint = "Behind the ice machine at Peak Fuel", kind = "pine", x = 7116.3, y = 71.6, z = -6825 },
	{ id = "gallery", area = "Alpenglow Village", hint = "Beside the avalanche tunnel on the pass", kind = "cabin", x = 6186.5, y = 34.3, z = -6195 },
	{ id = "gondola", area = "Lifts & Slopes", hint = "At the foot of a gondola tower", kind = "pine", x = 7658, y = 121.6, z = -7339.8 },
	{ id = "halfway", area = "Lifts & Slopes", hint = "Round the back of Halfway Station", kind = "cabin", x = 7962.7, y = 287.9, z = -7489 },
	{ id = "gun", area = "Lifts & Slopes", hint = "Behind a snow gun on Bunny Slope", kind = "snowman", x = 7823.4, y = 124, z = -7236.5 },
	{ id = "cairn", area = "Lifts & Slopes", hint = "By the stones on Mount Halvard's top", kind = "pine", x = 8417.4, y = 739.6, z = -7379.4 },
	{ id = "rescue", area = "Lifts & Slopes", hint = "Round the back of Rescue Hut 7", kind = "cabin", x = 8716.5, y = 220.6, z = -6609.3 },
	{ id = "island", area = "Lake Glassmere", hint = "With a snowman in the drift rings", kind = "snowman", x = 7491.1, y = 71.5, z = -6214.1 },
	{ id = "stand", area = "Lake Glassmere", hint = "Top row of the ice races' grandstand", kind = "pine", x = 7392.1, y = 81.9, z = -6041.5 },
	{ id = "hut", area = "Lake Glassmere", hint = "Inside a hut out on the ice", kind = "cabin", x = 7713.1, y = 68.7, z = -6242.3 },
	{ id = "warm", area = "Lake Glassmere", hint = "Behind the Glassmere Hut", kind = "pine", x = 7740, y = 70.6, z = -6467.2 },
	{ id = "timing", area = "Lake Glassmere", hint = "Under the stairs of the timing tower", kind = "cabin", x = 7472.7, y = 67.6, z = -5965.2 },
	{ id = "fountain", area = "Lodge & Springs", hint = "On the lodge fountain's ice", kind = "snowman", x = 7351.1, y = 153.8, z = -8006.7 },
	{ id = "terrace", area = "Lodge & Springs", hint = "Out on Hollowmere Lodge's terrace", kind = "cabin", x = 7293.8, y = 152.3, z = -8114.1 },
	{ id = "lodge", area = "Lodge & Springs", hint = "Behind Hollowmere Lodge", kind = "pine", x = 7415.4, y = 151.6, z = -8064.6 },
	{ id = "pool", area = "Lodge & Springs", hint = "Floating in a hot spring", kind = "snowman", x = 6036.6, y = 97.9, z = -7852.4 },
	{ id = "vents", area = "Lodge & Springs", hint = "Behind the bathhouse, by the steam", kind = "cabin", x = 6108, y = 95.6, z = -7854.5 },
	{ id = "ramp", area = "Eagle Leap & Old Line", hint = "Under the end of Eagle Leap's ramp", kind = "pine", x = 6689.9, y = 166.9, z = -8413.9 },
	{ id = "judges", area = "Eagle Leap & Old Line", hint = "Under the judges' tower", kind = "snowman", x = 6687.1, y = 128.5, z = -8264 },
	{ id = "gate", area = "Eagle Leap & Old Line", hint = "Behind Eagle Leap's start gate", kind = "cabin", x = 6798.8, y = 212.2, z = -8637.3 },
	{ id = "station", area = "Eagle Leap & Old Line", hint = "Inside the Old Line's top station", kind = "pine", x = 7017.3, y = 231.3, z = -8662.1 },
	{ id = "cabin", area = "Eagle Leap & Old Line", hint = "On the cable car that fell", kind = "cabin", x = 6984.8, y = 231, z = -8609.7 },
} :: { Globe }

return Finds.dress(Globes)
