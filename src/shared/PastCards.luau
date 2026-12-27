--!strict
-- The 20 vintage postcards hidden round Velora in 1955, for whoever's solved its mystery (Kegan
-- approved them 2026-12-27): find them all for 75,000 coins, 750 gems and the Seafoam 1955 paint.
--
-- A set of finds like the Sundown Badlands' gold nuggets (shared/Finds): server/PastCards decides when
-- a player has reached one, kept with their side quests ("card55.<id>"); client/PastCards draws the ones
-- they haven't found yet and the counter, only in 1955 and only once they've driven the Tomorrow home;
-- client/Panels/Postcards is the tracker it opens, client/Popups/Postcards the prize card.
--
-- Each spot is on something a player can stand on, with nothing in the card's space (tests/pastcards
-- checks both against the town's pieces and the shops' rooms). Plain numbers (no Roblox calls).

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Finds = shared("Finds")
local Past = shared("Past")
local Places = shared("PastPlaces")
local Town = shared("PastTown")

local Cards = {}

Cards.PRIZE = { coins = 75000, gems = 750, skin = "seafoam55", skinName = "Seafoam 1955" }
-- How close (studs, from the character's middle) counts as reaching one.
Cards.REACH = 7
-- The saved keys (server/SideQuests only keeps "name.part" keys).
Cards.KEY = "card55."
Cards.PRIZE_KEY = "card55Prize.paid"
Cards.PAINT_KEY = "card55Prize.paint"
-- The player's attribute with what they've found, the remote the server tells their client by.
Cards.ATTR = "PastCards"
Cards.REMOTE = "PastCard"
-- Only once their evening's put right (shared/PastCase).
Cards.NEEDS = "past55.home"

Cards.AREAS = { "Main Street", "The Square", "The Avenue", "Back Streets", "Out of Town" }
Cards.ICONS = { ["Main Street"] = "🎬", ["The Square"] = "⛲", ["The Avenue"] = "📮", ["Back Streets"] = "🏡", ["Out of Town"] = "🛣️" }

export type Card = {
	id: string, -- saved by this: never change one
	area: string,
	hint: string,
	kind: string, -- the picture on its front (client/PastCards)
	x: number,
	y: number, -- its middle
	z: number,
}

local UP = 1.9 -- a card's middle over what it stands on
local list = {} :: { Card }

local function add(area: string, id: string, kind: string, hint: string, a: number, b: number, y: number)
	local x, z = Past.toWorld(a, b)
	table.insert(list, { id = id, area = area, hint = hint, kind = kind, x = x, y = Past.Y + y + UP, z = z })
end
-- In a place's own frame ({ u, y, v }, shared/PastPlaces) and in a shop's room (from its door).
local function at(area: string, id: string, kind: string, hint: string, place: any, u: number, y: number, v: number)
	add(area, id, kind, hint, Places.point(place, { u, y, v }))
end
local function inside(area: string, id: string, kind: string, hint: string, name: string, u: number, v: number)
	for _, l in Town.SHOPS do
		if l.shop.name == name then
			local a, b, yaw = Town.front(l.on, l.at)
			add(area, id, kind, hint, Places.point({ a = a, b = b, yaw = yaw }, { u, 0, v }))
			return
		end
	end
	error(`no shop called {name}`)
end

inside("Main Street", "hats", "hat", "Between the hats at Pearl's", "PEARL'S HATS", 5, 12)
inside("Main Street", "hotel", "hotel", "In the lobby of the Hotel Velora", "HOTEL VELORA", 0, 14)
inside("Main Street", "records", "music", "At the back of the record shop", "RECORDS", 0, 20)
at("Main Street", "bijou", "bijou", "Round the back of the Bijou", Places.BIJOU, 0, -0.85, 60)

add("The Square", "garden", "square", "In the garden, behind the motor show's stage", 0, 28, 0.7)
add("The Square", "sapling", "tree", "By the little tree on the corner lawn", -70, 68, 0.55)
at("The Square", "quill", "car", "Behind the Quill Motor Works", Places.QUILL, 0, -0.85, 60)
at("The Square", "diner", "diner", "Behind the Starlight Diner", Places.DINER, 10, -0.85, 40)

inside("The Avenue", "post", "mail", "Waiting in line at the Post Office", "POST OFFICE", 0, 10)
inside("The Avenue", "candy", "candy", "Among the jars in the candy shop", "CANDY", 0, 14)
at("The Avenue", "exchange", "phone", "Behind the Telephone Exchange", Places.EXCHANGE, 0, -0.85, 50)
at("The Avenue", "herald", "news", "Behind the Velora Herald", Places.HERALD, 0, -0.85, 50)

add("Back Streets", "north", "house", "On the lawn between two houses up north", -74, -255, 0)
add("Back Streets", "south", "city", "On the lawn between two houses down south", 52, 255, 0)
add("Back Streets", "alley", "soda", "Down the alley behind the soda fountain", -140, -90, 0)
add("Back Streets", "tower", "tower", "Between the water tower's legs", Places.TOWER.a + 6, Places.TOWER.b, 0)

at("Out of Town", "mast", "radio", "On the lowest deck of the radio mast", Places.RADIO, 0, 37.4, 44)
at("Out of Town", "drivein", "film", "Behind the drive-in's big screen", Places.DRIVEIN, 6, -0.7, 82.5)
at("Out of Town", "barn", "barn", "On the hay bales in the barn", Places.BARN, 15.8, 4.3, 19)
at("Out of Town", "dock", "cannery", "On the old cannery's loading dock", Places.CANNERY, -40, 3.8, -3)

Cards.LIST = list

return Finds.dress(Cards)
