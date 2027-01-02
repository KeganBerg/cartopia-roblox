--!strict
-- The Explorer's Book (Kegan's pick, 2026-12-23: "endless things to do and explore"): one page for
-- every place, secret, side quest, Golden Key and rare roll in Cartopia. A page starts dark with a
-- hint and fills in, stamped with the day, the moment the player finds what it's about. Every new
-- page pays PAGE_COINS, a whole chapter pays its CHAPTERS prize, and every page (the gold bonus
-- pages aside) pays the BOOK prize: the Wayfinder car and aura, the Master Explorer title, coins
-- and gems. Kegan approved every number here on 2026-12-23 ("Build it as proposed").
--
-- Used by:
--   server/ExplorerBook      works out which pages a player has (ExplorerBook.found) and pays
--   client/Panels/Book       the 📖 menu (its pages, hints, counts and prizes)
--   client/Popups/BookPage   the NEW PAGE card and the chapter / whole-book prize cards
--
-- ── Adding a page (new places, secrets, Endless Depths floors, the island...) ────────────────────
-- One line in PAGES below, or from another module at load:
--
--   ExplorerBook.add({ id = "island:volcano", chapter = "island", name = "Mount Ember",
--       icon = "🌋", hint = "Smoke rises from the island's peak", how = { kind = "flag", key = "island.volcano" } })
--
-- and, for a "flag" page, server/ExplorerBook.mark(userId, "island.volcano") when it's found. A
-- new chapter goes in CHAPTERS (its tab appears by itself; give it a prize or prize = nil).
-- Page ids are saved: never rename one. tests/explorerbook checks every page has a chapter, a
-- hint, an icon and a way to be found, and that its place / quest / key really exists.
--
-- Ways a page is found (how.kind):
--   place  drove or walked into shared/Places id `key` (or found it before: FoundPlaces)
--   quest  finished shared/SideQuests quest `key`
--   key    picked up shared/GoldenKeys key `key`
--   rank   owns a car of the shared/RollOdds rank named `key` (lower-case tier name: "legendary")
--   flag   another system said so (server/ExplorerBook.mark)

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		local folder = env.game:GetService("ReplicatedStorage"):WaitForChild("Shared")
		return require(folder:WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local GoldenKeys = shared("GoldenKeys")

local ExplorerBook = {}

export type How = { kind: string, key: string }
export type Page = {
	id: string, -- saved: never rename
	chapter: string,
	name: string,
	icon: string,
	hint: string, -- shown while it's still dark (a secret's is only ever its rumour, never its spot)
	how: How,
	bonus: boolean?, -- a gold bonus page: pays its own prize, never needed for the chapter or book
	gems: number?, -- a bonus page's prize
	fish: string?, -- a Fish Book page: the fish (shared/Fishing) its card draws
}
export type Prize = { coins: number, gems: number, title: string?, car: string?, aura: string? }
-- free: a chapter of its own (the Fish Book, the Case Files): its pages pay nothing, show no NEW
-- PAGE card and aren't counted in the whole book (fishing and the cases pay for themselves).
export type Chapter = { id: string, name: string, icon: string, color: string, prize: Prize?, free: boolean? }

-- Every new page (Kegan's OK, 2026-12-23).
ExplorerBook.PAGE_COINS = 2500

-- In tab order. color: the chapter's tab, frame and stamp.
ExplorerBook.CHAPTERS = {
	{ id = "places", name = "Places", icon = "🗺️", color = "#2f8bff", prize = { coins = 50000, gems = 500, title = "Globetrotter" } },
	{ id = "secrets", name = "Secrets", icon = "🗝️", color = "#a64dff", prize = { coins = 500000, gems = 5000, title = "Secret Keeper" } },
	{ id = "quests", name = "Side Quests", icon = "📜", color = "#2fae35", prize = { coins = 150000, gems = 1500, title = "Good Neighbour" } },
	-- (The Key Master title already comes with the keys: server/GoldenKeys.)
	{ id = "keys", name = "Golden Keys", icon = "🔑", color = "#f0a400", prize = { coins = 100000, gems = 1000 } },
	{ id = "rare", name = "Rare Finds", icon = "🎲", color = "#ff3d7f", prize = { coins = 75000, gems = 750, title = "Lucky Hand" } },
	-- The story, Velora Nights (shared/Story): a page a chapter. No prize of its own: each story
	-- chapter pays its own (Kegan's plan, 2026-12-24).
	{ id = "story", name = "Story", icon = "⭐", color = "#ffb300", prize = nil },
	{ id = "cases", name = "Case Files", icon = "🔍", color = "#c0392b", free = true },
	{ id = "fish", name = "Fish Book", icon = "🎣", color = "#1fa3c9", free = true },
} :: { Chapter }

-- Every page but the bonus ones (Kegan's OK, 2026-12-23): a car one PI above the Sky Climb's
-- Stratos (145, the top secret car), as the book needs the Sky Climb too.
ExplorerBook.BOOK = { coins = 1000000, gems = 10000, title = "Master Explorer", car = "wayfinder", aura = "wayfinder" } :: Prize
ExplorerBook.CAR_NAME = "Wayfinder"
ExplorerBook.AURA_NAME = "Wayfinder"

-- The titles the book gives, best first (the one the menu's cover wears).
ExplorerBook.TITLES = { "Master Explorer", "Secret Keeper", "Globetrotter", "Good Neighbour", "Lucky Hand" }

local function place(id: string, name: string, icon: string, hint: string): Page
	return { id = "place:" .. id, chapter = "places", name = name, icon = icon, hint = hint, how = { kind = "place", key = id } }
end
local function secret(id: string, name: string, icon: string, hint: string): Page
	return { id = "secret:" .. id, chapter = "secrets", name = name, icon = icon, hint = hint, how = { kind = "quest", key = id } }
end
local function quest(id: string, name: string, icon: string, hint: string): Page
	return { id = "quest:" .. id, chapter = "quests", name = name, icon = icon, hint = hint, how = { kind = "quest", key = id } }
end
local function story(n: number, quest: string, name: string, icon: string, hint: string): Page
	return { id = `story:{n}`, chapter = "story", name = name, icon = icon, hint = hint, how = { kind = "quest", key = quest } }
end
local function rare(rank: string, name: string, hint: string, bonus: number?): Page
	return { id = "rare:" .. rank, chapter = "rare", name = name, icon = "🎲", hint = hint, how = { kind = "rank", key = rank }, bonus = if bonus then true else nil, gems = bonus }
end

ExplorerBook.PAGES = {
	-- ── The story's chapters (shared/Story): each found once its last mission's done ─────────────
	story(1, "story1d", "New in Town", "🔧", "Maya Cruz needs a hand at her Seaport garage"),
	story(2, "story2d", "Friends in Low Places", "🥟", "The Chrome Kings are squeezing Mei and Sal"),
	story(3, "story3d", "Under the City", "🐀", "A Kings truck, a manhole and an old sewer keeper"),
	story(4, "story4d", "The Big Fire", "🚒", "Smoke over the docks, and Captain Reyes needs you"),
	story(5, "story5d", "King of Velora", "👑", "Victor Steele races at midnight"),
	-- ── Places (shared/Places.LIST): found by driving or walking in ──────────────────────────────
	place("motorrow", "Motor Row", "🚗", "Car shops on the road west out of the Hub"),
	place("dragway", "The Dragway", "🏁", "A drag strip off the Hub's north-east corner"),
	place("derby", "Scrapyard Bowl", "💥", "A demolition derby past Motor Row"),
	place("sparkplug", "Sparkplug Customs", "🔧", "A car workshop past the Hub's Car Meet lot"),
	place("hubcircuit", "The Hub Circuit", "🏁", "A race track off the Hub's south-west corner"),
	place("tracklab", "Track Lab", "🛠️", "A workshop by the Hub Circuit's pits"),
	place("raceway", "Cartopia Raceway", "🏟️", "A walled stadium in downtown Velora"),
	place("arena", "Velora Arena", "🏀", "Across the avenue from the Raceway"),
	place("motormuseum", "Velora Motor Museum", "🚘", "Sixteen great cars on the old town's front street"),
	place("streetrace", "Downtown Half Mile", "⏱️", "A street race down Park Street, Velora"),
	place("taxi", "Sal's Cabs", "🚕", "A taxi rank by the Lollipop Lodge in Velora"),
	place("parcel", "Velora Parcel Co.", "📦", "The post office's parcel depot in Velora"),
	place("crewrow", "Crew Row", "🏭", "Six brick warehouses beside the Seaport"),
	place("hideout", "The Hideout", "💰", "A garage behind the Velora Reserve bank"),
	place("meridian", "Velora City", "🏙️", "The big city at the end of the highway"),
	place("chinatown", "Chinatown", "🏮", "Through the gates on Velora's west side"),
	place("financial", "Financial District", "📈", "Where Velora's bronze bull stands"),
	place("seaport", "Seaport", "⚓", "Velora's harbour, by the lighthouse"),
	place("seaportfish", "Seaport Fishing", "🎣", "On the harbour's quay by the fish market"),
	place("mangokey", "Mango Key", "🏝️", "Take the Sunbird ferry from Velora's Seaport"),
	-- The Sundown Badlands (shared/Desert), past the farms' south-east corner.
	place("sundown", "Sundown Badlands", "🌵", "The canyon road off the Farm Loop's far corner, opposite Velora"),
	place("cactusjunction", "Cactus Junction", "⛽", "The desert town at the Sundown Gap's mouth"),
	place("redrockmesas", "Redrock Mesas", "🏜️", "Up the Mesa Road from Cactus Junction"),
	place("saltflats", "Bonewhite Salt Flats", "🧂", "Off the Salt Road, east of Cactus Junction"),
	place("gulchcity", "Gulch City", "🏚️", "Out along the Gulch Road"),
	place("rattlesnake", "Rattlesnake Canyon", "🐍", "Past Gulch City, where the land drops away"),
	place("coyotegorge", "Coyote Gorge", "🌉", "Where the Hoodoo Road crosses the railway's gorge"),
	place("hoodoovalley", "Hoodoo Valley", "🗿", "At the end of the Hoodoo Road"),
	place("luckystrike", "Lucky Strike Mine", "⛏️", "Follow the railway to its end"),
	place("boneridge", "Bone Ridge Dig", "🦴", "At the far end of the Salt Road"),
	place("dunesea", "The Dune Sea", "🐪", "Past the hoodoos, as far as the sand goes"),
	-- Snowcrest Peaks (shared/Snowcrest), past the farms' north-east corner.
	place("snowcrest", "Snowcrest Peaks", "⛷️", "Up the mountain road off the Farm Loop's north-east corner"),
	place("whitepine", "Whitepine Pass", "🌲", "The cliff road up from the Farm Loop to the snow"),
	place("alpenglow", "Alpenglow Village", "🏔️", "At the top of Whitepine Pass"),
	place("coastrace", "Coast to Coast", "🏁", "The big arch on the lake road by Alpenglow Village"),
	place("glassmere", "Lake Glassmere", "🧊", "Down the lake road from Alpenglow Village"),
	place("snowcatdepot", "Snowcat Depot", "🚜", "On the lake road, just before the ice"),
	place("hollowmere", "Hollowmere Lodge", "🏨", "At the end of the Lodge Road, above the village"),
	place("steamvale", "Steamvale Hot Springs", "♨️", "Off the first hairpin of Whitepine Pass"),
	place("eagleleap", "Eagle Leap", "🦅", "Follow the blue flags up from the Steamvale Road"),
	place("oldline", "The Old Cable Line", "🚡", "Follow the red flags up from Hollowmere Lodge"),
	place("rescuehut", "Rescue Hut 7", "🚑", "Follow the orange flags up from Lake Glassmere"),
	place("halfway", "Halfway Station", "🚠", "Ride the Halfway Chair up from Alpenglow Village"),
	place("mounthalvard", "Mount Halvard", "🏔️", "Ride the Halvard Gondola to the very top"),
	place("bunnyslope", "Bunny Slope", "⛷️", "Take the Magic Carpet by the Snowcat Depot"),
	place("edelweissglide", "Edelweiss Glide", "🎿", "Ski down from Halfway Station"),
	place("devilsdrop", "Devil's Drop", "🏂", "Ski down from the top of Mount Halvard"),
	-- Mango Key's coast spots (shared/IslandSpots), round the Coast Road.
	place("palmbeach", "Palm Beach", "🏖️", "Just round the Coast Road from Port Sol"),
	place("turtlebeach", "Turtle Beach", "🐢", "Where the sea turtles nest on Mango Key"),
	place("seastacks", "The Sea Stacks", "⛰️", "Rock towers out in Mango Key's lagoon"),
	place("lighthousepoint", "Lighthouse Point", "🗼", "Mango Key's old light on the rocks"),
	place("snapperbay", "Snapper Bay", "🎣", "Fishing huts on stilts round the island's far side"),
	place("coralsands", "Coral Sands Resort", "🏨", "A pink hotel with a pool on the Coast Road"),
	place("surfpoint", "Surf Point", "🏄", "Surfboards and a lifeguard tower on the Coast Road"),
	place("mountember", "Mount Ember", "🌋", "Turn off the Coast Road for the volcano's hairpins"),
	place("craterrim", "Crater Rim", "🌋", "Drive to the very top of Mount Ember"),
	place("jungletrail", "Jungle Trail", "🌴", "A dirt track off the Coast Road on Mango Key's west side"),
	place("jungleruins", "Jungle Ruins", "🗿", "Old stones beside the Jungle Trail"),
	place("treehouse", "The Treehouse", "🌳", "Up a giant tree on the Jungle Trail, with a zipline"),
	place("emeraldfalls", "Emerald Falls", "💦", "Where the Jungle Trail passes under Mount Ember"),
	place("airstrip", "Mango Key Airfield", "✈️", "A grass runway off the Coast Road on Mango Key's north side"),
	place("plantation", "Coconut Plantation", "🥥", "A coconut farm off the Coast Road on Mango Key's east side"),
	place("buggydunes", "Buggy Dunes", "🏁", "Sand dunes by the Coast Road on Mango Key's north shore"),
	place("mangroves", "The Mangroves", "🦀", "A boardwalk off the beach on Mango Key's north-east shore"),
	place("coralreef", "Coral Reef", "🐠", "Follow the buoys out from the mangroves to the old wreck"),
	place("fishing", "Lakeside Fishing", "🎣", "A fishing deck on the long bridge over the lake"),
	place("stormcenter", "Storm Center", "🌪️", "A blue barn lab with a radar dome on the Farm Loop"),
	place("highvale", "Downtown Highvale", "🏬", "The towers on the road to Velora"),
	place("suburbs", "Velora Suburbs", "🏡", "Quiet streets round the big city"),
	place("roadside", "Velora Roadside Stop", "⛽", "Gas, food and a bed outside the city"),
	-- The camps at the foot of the world's edge cliffs (shared/Landscape.CAMPS).
	place("camp_ranger", "Ironcrag Ranger Station", "🌲", "A rangers' cabin under the north cliffs"),
	place("camp_lookout", "Eagle Rock Lookout", "🦅", "A fire tower under the east cliffs"),
	place("camp_stargazer", "Stargazer Point", "🔭", "A little observatory under the south cliffs"),
	place("camp_quarry", "Old Granite Quarry", "⛏️", "A granite quarry in the west cliffs"),

	-- ── Secrets (shared/SideQuests secret quests): found by solving them ────────────────────────
	-- Hints are rumours (shared/Places.RUMOURS where there is one), never the spot.
	secret("circle", "Strange Signals", "📡", "Farmers find rings pressed into their fields overnight"),
	secret("cityKey", "The Founder's Key", "🗝️", "Something is scratched on the back of the HIGHVALE sign"),
	secret("lantern", "The Lantern Trail", "🏮", "A lantern glows in a farm hedgerow where no one lives"),
	secret("sewer", "Down the Drain", "🐀", "Locals swear something lives in the drains under Velora's city square"),
	secret("gus", "The Keeper's Pipes", "🔧", "Water Works men say a warm draft blows from a vent at the sewer maze's far corner"),
	secret("midnight", "The Midnight Run", "🚇", "Truckers say the ring road's dead end by the city towers once hosted midnight races"),
	secret("icecave", "Frostfall Cavern", "🧊", "Drivers swear a waterfall at the top of the mountain pass never thaws"),
	secret("cove", "The Saltwind's Hoard", "🏴‍☠️", "Fishermen on the lake bridge see a lantern at night in an old wreck's crow's nest"),
	secret("cata1", "The Bone Halls", "💀", "An old man at the quarry says his brother went under the city and never came up"),
	secret("cata2", "The Drowned Crypts", "💀", "Below the Bone Halls, the water never stops rising"),
	secret("cata3", "The Dungeons", "⛓️", "Deeper still, chains rattle in the dark"),
	secret("cata4", "The Inferno Gate", "🔥", "At the very bottom, a gate glows red hot"),
	-- (Found on the first run down: server/Depths marks "depths.entered".)
	{ id = "secret:depths", chapter = "secrets", name = "The Endless Depths", icon = "🕳️", hint = "Behind the Hellhound in the Inferno's vault, the floor is cracked", how = { kind = "flag", key = "depths.entered" } },
	secret("skyframe", "The Skyframe", "🏗️", "Dockers say a crane by the Seaport still has its cab light on"),
	secret("rooftop", "The Rooftop Run", "🏙️", "Couriers say a fire escape by Velora's tallest tower keeps going up"),
	secret("skyclimb", "The Sky Climb", "☁️", "Past the top of the Rooftop Run, the tower keeps going"),
	secret("funland", "Hollow Pines Funland", "🎡", "Campers in the southern pine hills hear an old fairground organ playing at night"),
	secret("museum", "The Midnight Museum", "🖼️", "The old town museum's famous painting vanished, and its lights come on after dark"),
	secret("phantom", "The Phantom", "👻", "Late-night drivers swear a pale car races past them on the Highvale highway"),
	secret("breakaway", "The Breakaway", "🔗", "A red car with no driver roams the map. Follow its tyre marks, then keep up until its tank runs dry"),
	secret("bunker", "Bunker 9", "📻", "Hikers hear numbers read out over the old radio masts on the hills"),
	secret("temple", "The Temple of the Sun", "☀️", "An old fisherman on Port Sol's pier mumbles about a temple in the volcano"),
	secret("manor", "Grimsworth Manor", "🕯️", "Country folk say a candle burns at midnight in the old manor on the western hills"),
	secret("sandglass", "Sandglass City", "⏳", "A prospector at the Rusty Spur talks of a city that sank in a single night"),
	secret("cometvault", "The Comet Vault", "☄️", "The old clock in Hollowmere Lodge is missing five pins, and one wing is chained shut"),
	secret("clifflab", "Halloran's Lab", "🧲", "A slate-grey truck goes down the southern farm road at night, straight into the cliffs"),
	secret("stoneserpent", "Temple of the Stone Serpent", "🐍", "Farmers say warm mist and parrots come over the south-west cliffs"),

	-- ── Side Quests (shared/SideQuests everyday quests): found by finishing them ────────────────
	quest("cows", "Runaway Cows", "🐄", "A farmer's cows have got loose"),
	quest("pie", "Still Warm", "🥧", "A pie needs taking somewhere fast"),
	quest("hats", "Hats Off", "🎩", "Hats have blown all over the farms"),
	quest("courier", "Rush Hour", "📦", "A courier in Highvale is swamped with parcels"),
	quest("hay", "Hay Day", "🌾", "A farm needs its hay brought in"),
	quest("photos", "Picture Perfect", "📷", "Someone wants photos of the farmland's best views"),
	quest("fares", "Rush Hour Fares", "🚕", "Riders in Velora need a lift"),
	quest("dumplings", "Dumpling Dash", "🥟", "Hot dumplings to deliver across Chinatown"),
	quest("crates", "Dockside Crates", "📦", "The Seaport needs crates moved"),
	quest("biscuit", "Where's Biscuit?", "🐶", "A dog has run off in Velora"),
	quest("busker", "Busker's Blues", "🎸", "A busker at a Velora station needs a hand"),
	quest("paint", "Paint the Town", "🎨", "An artist in Velora needs supplies"),
	quest("mascot", "Mascot Mix-Up", "🏀", "The Meteors' mascot has gone missing"),
	quest("cats", "Cat Up a Tree", "🐱", "The fire station has a cat to rescue"),
	quest("hikers", "Lost Hikers", "🥾", "Hikers are lost round the cliff camps"),
	quest("birds", "Birdwatch", "🦅", "A professor at a cliff camp wants rare birds photographed"),
	quest("errands", "Silas's Errands", "📮", "An old man by the quarry needs his shopping fetched"),
	quest("survey", "Night Sky Survey", "☄️", "An astronomer at a cliff camp wants comets logged"),
	-- Mango Key's everyday quests (shared/IslandQuests), givers in Port Sol.
	quest("coconuts", "Coconut Run", "🥥", "Port Sol's smoothie bar has run out of coconuts"),
	quest("surfboard", "Lost Board", "🏄", "A Port Sol surfer has lost his lucky board"),
	quest("turtles", "Turtle Night", "🐢", "Turtle eggs on Mango Key are about to hatch"),
	quest("fossils", "Fossil Dig", "🦴", "The giant skeleton at Bone Ridge is missing some bones"),
	quest("water", "Water for the Spur", "💧", "The Rusty Spur's taps have run dry"),
	quest("losthiker", "Lost in the Canyon", "🔦", "Someone never came back from Rattlesnake Canyon"),
	quest("lostskier", "Lost Skier", "⛑️", "Rescue Hut 7 is missing a skier"),
	quest("cocoarun", "Cocoa Run", "☕", "The patrol up at Halfway Station is freezing"),
	quest("ploughpass", "Plough the Pass", "🚜", "Fresh snow has blocked Whitepine Pass"),

	-- (Golden Keys: one page per key, added from shared/GoldenKeys below.)

	-- ── Rare Finds (shared/RollOdds ranks): your first car of each rank ─────────────────────────
	rare("uncommon", "First Uncommon", "Own an Uncommon car. Try your luck at the Lucky Roll!"),
	rare("rare", "First Rare", "Own a Rare car. Try your luck at the Lucky Roll!"),
	rare("epic", "First Epic", "Own an Epic car. Try your luck at the Lucky Roll!"),
	rare("legendary", "First Legendary", "Own a Legendary car. Try your luck at the Lucky Roll!"),
	-- Gold bonus pages (Kegan's OK, 2026-12-23): they can take millions of rolls, so they pay their
	-- own gems but are never needed for the chapter or the book.
	rare("mythic", "Mythic", "Own a Mythic car. Try your luck at the Lucky Roll!", 1000),
	rare("celestial", "Celestial", "Own a Celestial car. Try your luck at the Lucky Roll!", 2500),
	rare("divine", "Divine", "Own a Divine car. Try your luck at the Lucky Roll!", 5000),
	rare("ethereal", "Ethereal", "Own an Ethereal car. Try your luck at the Lucky Roll!", 10000),
} :: { Page }
-- (Velora in 1955, once it's open: shared/Past. After the other secrets, before the side quests.)
if shared("Past").OPEN then
	for i, p in ExplorerBook.PAGES do
		if p.id == "secret:cometvault" then
			table.insert(ExplorerBook.PAGES, i + 1, secret("past55", "Velora, 1955", "🕰️", "Someone scratched the name off an empty statue base in Velora's old town"))
			break
		end
	end
end
-- (And Fathom, on the sea floor, once that is: shared/Fathom.)
if shared("Fathom").OPEN then
	for i, p in ExplorerBook.PAGES do
		if p.id == "secret:cometvault" then
			table.insert(ExplorerBook.PAGES, i + 1, secret("fathom", "Fathom", "🐠", "Dockers hear dance music coming up through the Seaport's harbour floor"))
			break
		end
	end
end
-- (The Ember Forge, once it's open: shared/Forge.)
if shared("Forge").OPEN then
	for i, p in ExplorerBook.PAGES do
		if p.id == "secret:stoneserpent" then
			table.insert(ExplorerBook.PAGES, i + 1, secret("emberforge", "The Ember Forge", "🌋", "Hammering has been heard inside Mount Ember when the lava runs"))
			break
		end
	end
end
-- (Blackgull Prison, once it's open: shared/Blackgull.)
if shared("Blackgull").OPEN then
	for i, p in ExplorerBook.PAGES do
		if p.id == "secret:stoneserpent" then
			table.insert(ExplorerBook.PAGES, i + 1, secret("blackgull", "Blackgull Prison", "🔦", "Ironcrag's rangers hear a foghorn behind their cliffs, where no map shows any sea"))
			break
		end
	end
end
-- (And Canary Deep, once its boards are open: shared/Mine.)
if shared("Mine").OPEN then
	for i, p in ExplorerBook.PAGES do
		if p.id == "secret:stoneserpent" then
			table.insert(ExplorerBook.PAGES, i + 1, secret("canarydeep", "Canary Deep", "🐤", "Something still sings behind the boards at the old quarry"))
			break
		end
	end
end
-- (And the night at the Velora Motor Museum, once it opens: shared/MotorNight.)
if shared("MotorMuseum").NIGHT_OPEN then
	for i, p in ExplorerBook.PAGES do
		if p.id == "secret:stoneserpent" then
			table.insert(ExplorerBook.PAGES, i + 1, secret("nightmuseum", "Night at the Museum", "🌙", "The cars in the Velora Motor Museum are never parked quite the same way in the morning"))
			break
		end
	end
end

-- One page per Golden Key, in the keys' own order, before the Rare Finds.
do
	local at = #ExplorerBook.PAGES + 1
	for i, p in ExplorerBook.PAGES do
		if p.chapter == "rare" then
			at = i
			break
		end
	end
	for i, k in GoldenKeys.LIST do
		table.insert(ExplorerBook.PAGES, at + i - 1, {
			id = "key:" .. k.id,
			chapter = "keys",
			name = `Key {i}`,
			icon = "🔑",
			hint = k.hint,
			how = { kind = "key", key = k.id },
		})
	end
end

-- The Case Files: one page per clue of the Citywide Mystery that's in the game (shared/LineZero),
-- found once it's solved (server/LineZero marks its flag).
do
	local LineZero = shared("LineZero")
	local icons = { dot = "🚇", carriage = "🚃", call = "📞", signal = "🚦" }
	for k = 1, LineZero.BUILT do
		local c = LineZero.CLUES[k]
		table.insert(ExplorerBook.PAGES, {
			id = "case:linezero." .. c.id,
			chapter = "cases",
			name = c.name,
			icon = icons[c.id] or "🔍",
			hint = "Ask Detective Quill at the Case Board in Velora Square",
			how = { kind = "flag", key = c.flag },
		})
	end
	table.insert(ExplorerBook.PAGES, {
		id = "case:linezero.station13",
		chapter = "cases",
		name = "Station 13",
		icon = "🚉",
		hint = "Solve all four clues, then ride the subway to a stop that isn't on any map",
		how = { kind = "quest", key = "station13" },
	})
end

-- The Fish Book: one page per fish at each fishing spot that's open (shared/Fishing), found the
-- first time it's caught (server/Fishing marks "fish.<id>").
do
	local Fishing = shared("Fishing")
	for _, spot in Fishing.SPOTS do
		if not spot.open then
			continue
		end
		for _, f in Fishing.fishAt(spot.id) do
			local r = Fishing.rarity(f.rarity)
			table.insert(ExplorerBook.PAGES, {
				id = "fish:" .. f.id,
				chapter = "fish",
				name = f.name,
				icon = "🐟",
				hint = `{r.name} catch at {spot.name}` .. (if f.rarity == "mythic" then ", only at night" else ""),
				how = { kind = "flag", key = Fishing.flag(f.id) },
				fish = f.id,
			})
		end
	end
end

local byId: { [string]: Page } = {}
local function index()
	table.clear(byId)
	for _, p in ExplorerBook.PAGES do
		byId[p.id] = p
	end
end
index()

function ExplorerBook.get(id: string): Page?
	return byId[id]
end

function ExplorerBook.chapter(id: string): Chapter?
	for _, c in ExplorerBook.CHAPTERS do
		if c.id == id then
			return c
		end
	end
	return nil
end

-- Adds a page (another module's, at load). Errors on a reused id, so two can't share a save slot.
function ExplorerBook.add(page: Page)
	assert(byId[page.id] == nil, `ExplorerBook: page {page.id} already exists`)
	table.insert(ExplorerBook.PAGES, page)
	byId[page.id] = page
end

-- The pages of one chapter, in order.
function ExplorerBook.pagesOf(chapter: string): { Page }
	local out: { any } = {}
	for _, p in ExplorerBook.PAGES do
		if p.chapter == chapter then
			table.insert(out, p)
		end
	end
	return out
end

-- What a player has done, as the server sees it:
--   places: { [place id] = true }      quests: { [quest id] = step } (SideQuests.DONE = finished)
--   keys: { [key id] = true }          ranks: { [rank] = true }      flags: { [flag] = true }
export type Facts = {
	places: { [string]: boolean }?,
	quests: { [string]: number }?,
	keys: { [string]: boolean }?,
	ranks: { [string]: boolean }?,
	flags: { [string]: boolean }?,
}

ExplorerBook.DONE = 99 -- shared/SideQuests.DONE (kept here so this module needn't load SideQuests)

-- Whether page p is found by these facts.
function ExplorerBook.has(p: Page, facts: Facts): boolean
	local k, key = p.how.kind, p.how.key
	if k == "place" then
		return (facts.places or {})[key] == true
	elseif k == "quest" then
		return ((facts.quests or {})[key] or 0) >= ExplorerBook.DONE
	elseif k == "key" then
		return (facts.keys or {})[key] == true
	elseif k == "rank" then
		return (facts.ranks or {})[key] == true
	elseif k == "flag" then
		return (facts.flags or {})[key] == true
	end
	return false
end

-- Every page these facts find: { [page id] = true }.
function ExplorerBook.found(facts: Facts): { [string]: boolean }
	local out: { any } = {}
	for _, p in ExplorerBook.PAGES do
		if ExplorerBook.has(p, facts) then
			out[p.id] = true
		end
	end
	return out
end

-- A chapter's count: found, out of (bonus pages left out of both).
function ExplorerBook.count(chapter: string, pages: { [string]: any }): (number, number)
	local got, total = 0, 0
	for _, p in ExplorerBook.PAGES do
		if p.chapter == chapter and not p.bonus then
			total += 1
			if pages[p.id] then
				got += 1
			end
		end
	end
	return got, total
end

-- Whether a chapter is full (every page but the bonus ones).
function ExplorerBook.full(chapter: string, pages: { [string]: any }): boolean
	local got, total = ExplorerBook.count(chapter, pages)
	return total > 0 and got >= total
end

-- The whole book's count (bonus pages and free chapters left out).
function ExplorerBook.total(pages: { [string]: any }): (number, number)
	local got, total = 0, 0
	for _, c in ExplorerBook.CHAPTERS do
		if c.free then
			continue
		end
		local g, t = ExplorerBook.count(c.id, pages)
		got += g
		total += t
	end
	return got, total
end

-- Whether every page (but the bonus ones) is found.
function ExplorerBook.done(pages: { [string]: any }): boolean
	local got, total = ExplorerBook.total(pages)
	return total > 0 and got >= total
end

-- The prizes owed for these pages that aren't in `paid` yet, in the order to pay them: each new
-- page (and its bonus gems), then each chapter now full, then the book. Each is
-- { key = the ledger key ("page:<id>", "chapter:<id>", "book"), coins, gems, title?, car?, aura?,
-- page? / chapter? }.
function ExplorerBook.owed(pages: { [string]: any }, paid: { [string]: any }): { any }
	local out: { any } = {}
	for _, p in ExplorerBook.PAGES do
		local ch = ExplorerBook.chapter(p.chapter)
		if ch and ch.free then
			continue
		end
		if pages[p.id] and not paid["page:" .. p.id] then
			table.insert(out, { key = "page:" .. p.id, page = p.id, coins = ExplorerBook.PAGE_COINS, gems = p.gems or 0 })
		end
	end
	for _, c in ExplorerBook.CHAPTERS do
		if c.prize and ExplorerBook.full(c.id, pages) and not paid["chapter:" .. c.id] then
			table.insert(out, { key = "chapter:" .. c.id, chapter = c.id, coins = c.prize.coins, gems = c.prize.gems, title = c.prize.title })
		end
	end
	if ExplorerBook.done(pages) and not paid.book then
		local b = ExplorerBook.BOOK
		table.insert(out, { key = "book", coins = b.coins, gems = b.gems, title = b.title, car = b.car, aura = b.aura })
	end
	return out
end

-- The best book title among these, or nil.
function ExplorerBook.bestTitle(titles: { string }): string?
	for _, t in ExplorerBook.TITLES do
		if table.find(titles, t) then
			return t
		end
	end
	return nil
end

-- The "Book" attribute (server -> client): "<page id>=<when>,..." (when: os.time it was found).
function ExplorerBook.encode(pages: { [string]: number }): string
	local ids = {}
	for id in pages do
		table.insert(ids, id)
	end
	table.sort(ids)
	local parts = {}
	for _, id in ids do
		table.insert(parts, `{id}={math.floor(pages[id] or 0)}`)
	end
	return table.concat(parts, ",")
end

-- The "Book" attribute back: { [page id] = when }. Unknown ids are dropped.
function ExplorerBook.decode(text: any): { [string]: number }
	local out: { any } = {}
	if type(text) ~= "string" then
		return out
	end
	for id, at in string.gmatch(text, "([^,=]+)=(%d+)") do
		if byId[id] then
			out[id] = tonumber(at) or 0
		end
	end
	return out
end

return ExplorerBook
