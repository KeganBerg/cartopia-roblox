--!strict
-- Every business in Meridian City and Downtown Highvale has its own invented name: no two shops
-- anywhere share one (Kegan, 2026-12-15: "every business is unique"). A kind's names come from its
-- PATTERNS, each filled from one word list (owners' names, place words, or a kind's own), so a kind
-- has #patterns x #list names. shared/Storefront.number hands every shop of a kind its own number
-- (Meridian counting up from 0, Highvale down from the top), and ShopNames.of turns that number
-- into a name: different numbers always give different names, as long as a kind has fewer shops
-- than ShopNames.size(kind) (tests/businesses checks it).
--
-- All invented: no real brands or real people.

local ShopNames = {}

-- Owners' names (first names and family names from all over).
local OWNERS = {
	"Rosa", "Hiro", "Amara", "Luca", "Priya", "Mateo", "Nadia", "Kofi", "Ines", "Otto",
	"Marisol", "Dev", "Yara", "Felix", "Noor", "Tomas", "Greta", "Omar", "Lena", "Sami",
	"Bea", "Arlo", "Mina", "Jonah", "Zola", "Ravi", "Elsa", "Theo", "Juno", "Basil",
	"Ivy", "Malik", "Clara", "Enzo", "Freya", "Hugo", "Leila", "Milo", "Odette", "Pablo",
	"Quinn", "Rufus", "Saoirse", "Tariq", "Ula", "Viggo", "Wren", "Ximena", "Yusuf", "Zeke",
}
-- Place words: Meridian's streets, its harbour and hills, and friendly words that read as a name.
local PLACES = {
	"Pier", "Beacon", "Moonlight", "Big Top", "Red Rocket", "Treetop", "Blue Moon", "Hot Rod", "Cloud Nine", "Main Street",
	"Jukebox", "Neon", "Sugar Hill", "Rooftop", "Daydream", "Wildcat", "Harbor", "Starlight", "Sundown", "Lemon Tree",
	"Cherry Bomb", "Pinball", "Cotton Candy", "Whirlwind", "Sunshine", "Firecracker", "Hilltop", "Banjo", "Paper Moon", "Polka Dot",
	"Tin Can", "Copper Kettle", "Silver Spoon", "Bluebird", "Redwood", "Lantern", "Crown", "Anchor", "Fox", "Robin",
	"Old Town", "Uptown", "Golden", "Lucky Star", "Juniper", "Clover", "Big City", "Top Hat", "Rocket", "Night Owl",
}
-- Japanese-style words, for the noodle bars and sushi counters.
local JAPANESE = {
	"Mori", "Hikari", "Kumo", "Sora", "Yuki", "Hana", "Kaze", "Umi", "Tora", "Ren",
	"Aki", "Natsu", "Haru", "Fuyu", "Kawa", "Yama", "Hoshi", "Tsuki", "Kiku", "Momo",
	"Sakura", "Kaede", "Nami", "Shio", "Taiyo", "Ishi", "Kobo", "Midori", "Akari", "Hotaru",
	"Koi", "Suzu", "Minato", "Asahi", "Yoru", "Kiri", "Tama", "Sumi", "Nori", "Ume",
	"Kasa", "Fune", "Iwa", "Hibiki", "Kokoro", "Tsubaki", "Hinata", "Shiki", "Miyabi", "Wa",
}
-- Chinatown's lucky words, for its dim sum halls and herbal shops.
local CHINESE = {
	"Golden Dragon", "Jade", "Lotus", "Peony", "Phoenix", "Bamboo", "Lucky Star", "Red Lantern", "Silver Moon", "Plum Blossom",
	"Pearl River", "Golden Koi", "Jade Rabbit", "Twin Dragon", "Double Happiness", "Lucky Cat", "Silk Road", "Crane", "Tiger Lily", "Jasmine",
	"Moon Gate", "Dragon Well", "Golden Lotus", "Orchid", "Red Phoenix", "Fortune", "Emerald Bay", "Panda", "Cloud Gate", "Lantern Moon",
	"Golden Bowl", "Jade Palace", "Sunrise", "Eight Treasures", "Spring Rain", "Golden Pagoda", "Lucky Bamboo", "Red Dragon", "Pearl", "Willow",
	"Golden Gate", "Kumquat", "Lychee", "Lucky Koi", "Jade Mountain", "Silver Dragon", "Moonbeam", "Cherry Blossom", "Ginkgo", "Golden Rooster",
}
-- Family names for the shops named after their owners.
local FAMILY = {
	"Chen", "Wong", "Lin", "Li", "Zhou", "Huang", "Liu", "Tang", "Wu", "Zhang",
	"Lam", "Chan", "Leung", "Ho", "Ng", "Lau", "Cheung", "Kwan", "Yip", "Fong",
	"Mak", "Tse", "Choi", "Tam", "Poon", "Lo", "Yu", "Ma", "Hu", "Guo",
	"Song", "Xu", "Sun", "Zhao", "Gao", "Luo", "Liang", "Xie", "Han", "Feng",
	"Deng", "Cao", "Peng", "Pan", "Yuan", "Jiang", "Cai", "Du", "Ye", "Wei",
}
-- Fancy words, for boutiques, galleries and hotels.
local FANCY = {
	"Aurelia", "Belvedere", "Clemence", "Delphine", "Esme", "Fontaine", "Giselle", "Halcyon", "Isola", "Juniper",
	"Lumiere", "Marigold", "Noir", "Opaline", "Paloma", "Rivoli", "Seraphine", "Tessaro", "Valencia", "Verona",
	"Amberley", "Bellamy", "Calloway", "Darcy", "Everly", "Fairmont", "Grayson", "Harlow", "Ivory", "Kensington",
	"Larkin", "Monroe", "Northcote", "Orchard", "Prescott", "Radcliffe", "Sterling", "Thornton", "Vale", "Whitmore",
	"Ashford", "Brightwater", "Carrow", "Dunmore", "Ellery", "Foxglove", "Gilded", "Hawthorne", "Linwood", "Marlowe",
}

-- Fun words, for names with a grin in them.
local FUN = {
	"Jolly", "Happy", "Sunny", "Lucky", "Groovy", "Funky", "Cosmic", "Rocket", "Bubbly", "Zippy",
	"Snappy", "Dapper", "Peachy", "Dandy", "Fizzy", "Jazzy", "Wacky", "Merry", "Breezy", "Cheeky",
	"Plucky", "Spunky", "Twinkle", "Sparkle", "Wiggle", "Giggle", "Doodle", "Bumble", "Rumble", "Tumble",
	"Hopscotch", "Lollipop", "Gumdrop", "Moonbeam", "Sunbeam", "Rainbow", "Starry", "Thunder", "Lightning", "Popcorn",
	"Jellybean", "Marshmallow", "Butterscotch", "Honeybee", "Ladybug", "Firefly", "Pinwheel", "Kazoo", "Yo-Yo", "Bubblegum",
}
-- Big names for the towers.
local SKY = {
	"Skyhook", "Moonshot", "Rocket", "Thunderbolt", "Zigzag", "Supernova", "Comet", "Firefly", "Cloudbreaker", "Starburst",
	"Stardust", "Highwire", "Skylark", "Nimbus", "Zephyr", "Titan", "Goliath", "Colossus", "Beanstalk", "Lighthouse",
	"Pinnacle", "Apex", "Halo", "Aurora", "Galaxy", "Orbit", "Meteor", "Rainbow", "Lightning", "Sunburst",
	"Polaris", "Kingfisher", "Falcon", "Condor", "Albatross", "Peregrine", "Thunderbird", "Dragonfly", "Hummingbird", "Jetstream",
	"Tailwind", "Crosswind", "Mirage", "Spectra", "Prism", "Quasar", "Nebula", "Rocketship", "Trailblazer", "Sky Lantern",
}

-- The first few of each kind are puns of their own (one shop each), the rest from the patterns.
local PUNS: { [string]: { string } } = {
	deli = { "Lettuce Eat", "Brisket Case", "The Big Dill", "Rye Not", "Sub Culture", "Pickle Me Pink" },
	ramen = { "Oodles of Noodles", "Use Your Noodle", "Ramen Holiday", "Slurp City", "Broth Kings", "The Noodle Doodle" },
	boutique = { "Frock Star", "Thread Carefully", "Dress to Impress", "Glitter & Gold", "Hem & Haw", "Sew Fancy" },
	gallery = { "Brush With Fame", "The Art Attack", "Pigment Palace", "Easel Does It", "Frame Game", "Canvas Kingdom" },
	bagels = { "Bread Pitt", "Rolling Scones", "Knead to Know", "Yeast of Eden", "Holey Moley Bagels", "Loaf Actually" },
	sushi = { "Roll With It", "Sushi Fever", "Wasabi Wave", "Totally Raw", "Fishful Thinking", "The Roll Model" },
	juice = { "Juice Crew", "Squeeze the Day", "Berry Good", "Citrus Circus", "Totally Kale", "Smooth Operator" },
	vinyl = { "Spin Doctor", "Wax Attack", "Groove Machine", "Track Star Records", "Needle Drop Inn", "Vinyl Countdown" },
	shoes = { "Sole Mates", "Heel Good", "Kick It", "Shoe Biz", "Lace Up Lounge", "Toe Tally Shoes" },
	optics = { "Eye Candy", "Spectacular Specs", "Look Sharp", "Frame of Mind", "Sight for Sore Eyes", "Iris Wish" },
	bistro = { "Thyme Out", "Fork Yeah", "The Hungry Fox", "Brunch Bunch", "Salt & Sizzle", "Plate Expectations" },
	games = { "Game Over", "Press Start", "Pixel Palace", "Joystick Jungle", "High Score Hideout", "Bonus Round" },
	florist = { "Petal to the Metal", "Bloom Boom", "Rose to the Occasion", "Stem Cell", "Flower Power", "Bud & Breakfast" },
	tea = { "Tea Rex", "Steep Thoughts", "Brew Ha Ha", "Tea for Two", "Leaf It To Us", "The Tea Spot" },
	burgers = { "Patty Party", "Bun Intended", "Grill Seeker", "Burger Bonanza", "The Big Cheese", "Flip Out Burgers" },
	books = { "Novel Idea", "Page Turners", "Bound to Please", "Shelf Help", "The Plot Thickens", "Between the Lines" },
	hotel = { "The Snooze Inn", "Hotel Dreamland", "The Comfy Crown", "Pillow Palace", "The Sleepy Owl", "The Grand Yawn" },
	bank = { "Piggy Bank & Trust", "Coin Castle", "Golden Vault Bank", "Money Tree Savings", "The Big Safe", "Penny Wise Bank" },
	pharmacy = { "Pill Hill", "Feel Better Pharmacy", "The Cure Corner", "Get Well Drugstore", "Healthy Hearts Pharmacy", "Remedy Rocket" },
	dimsum = { "Dim Sum Fun", "Bao Wow", "Dumpling Darling", "Bun Voyage", "Steam Team", "Wok This Way" },
	fish = { "The Codfather", "Fin and Tonic", "Hook Line and Sinker", "Salt and Scale", "Oh My Cod", "The Plaice To Be" },
	chowder = { "The Salty Spoon", "Clam Jam", "Chowder Power", "Shell Shocked", "Dock Holiday", "Lobster Mobster" },
	herbal = { "Root of It All", "Herb Your Enthusiasm", "Ginseng Things", "The Thyme Keeper", "Leaf of Faith", "Jar Jar Herbs" },
	broker = { "Bull Market Brokers", "Stock Stars", "Bear With Us", "Money Moves", "The Profit Prophets", "Dividend Divas" },
	jeweler = { "Bling Bling", "Ring Leaders", "Carat Cake", "Gem Dandy", "Rock Solid Jewels", "Hidden Gems" },
	gym = { "Muscle Beach Gym", "Sweat Shop Fitness", "Lift Off Gym", "Pump House", "Rep It Up", "The Iron Paradise" },
}
ShopNames.PUNS = PUNS

-- Each kind's patterns: { text with % where the word goes, which list }. Every pattern of a kind
-- must make a different name from every other for any two words (they differ in their fixed words).
local O, P, J, F, U, C, Y = OWNERS, PLACES, JAPANESE, FANCY, FUN, CHINESE, FAMILY
local PATTERNS: { [string]: { { any } } } = {
	deli = { { "%'s Deli", O }, { "% Deli", P }, { "% & Sons Deli", O }, { "The % Pickle", U }, { "% Delicatessen", P }, { "%'s Sandwiches", O }, { "% Sandwich Co", P }, { "%'s Corner Deli", O } },
	ramen = { { "% Ramen", J }, { "Ramen %", J }, { "% Noodle Bar", J }, { "% Ramen House", J }, { "Menya %", J }, { "% Broth Co", J }, { "% Noodle Party", U }, { "Ramen Ya %", J } },
	boutique = { { "Maison %", F }, { "% Boutique", F }, { "Atelier %", F }, { "% & Vine", F }, { "% Lane", F }, { "The % Edit", F }, { "% Threads", U }, { "House of %", F } },
	gallery = { { "Gallery %", F }, { "% Gallery", P }, { "% Fine Art", F }, { "Studio %", F }, { "% Art House", P }, { "The % Room", F }, { "% Contemporary", F }, { "% Art Shack", U } },
	bagels = { { "%'s Bagels", O }, { "% Bakery", P }, { "% Bagel Co", P }, { "% Bread Co", P }, { "%'s Bakehouse", O }, { "% Rise Bakery", P }, { "% Donut Bros", U }, { "The % Oven", P } },
	sushi = { { "% Sushi", J }, { "Sushi %", J }, { "% Sushi Bar", J }, { "% Fish House", J }, { "% Roll Rocket", U }, { "Sushi Ya %", J }, { "% Omakase", J }, { "% Sushi Counter", J } },
	juice = { { "% Juice Bar", P }, { "% Juicery", P }, { "% Squeeze", P }, { "%'s Smoothies", O }, { "% Press", P }, { "% Blend Co", P }, { "%'s Juice Co", O }, { "% Smoothie Shack", U } },
	vinyl = { { "% Records", P }, { "%'s Vinyl", O }, { "% Wax Works", P }, { "% Needle Drop", P }, { "% Sound Shop", P }, { "% B Sides", P }, { "% Grooves", U }, { "% Record Bar", O } },
	shoes = { { "% Shoes", P }, { "%'s Shoes", O }, { "% Sole Co", P }, { "% Footwear", F }, { "% Kicks", U }, { "% Lace & Last", F }, { "% Sneakers", P }, { "% Sneaker Co", P } },
	optics = { { "% Optics", F }, { "% Opticians", P }, { "%'s Eyewear", O }, { "% Lens & Frame", P }, { "% Optical", P }, { "% Vision Care", P }, { "% Spectacles", U }, { "% Eye Studio", P } },
	bistro = { { "Bistro %", F }, { "% Bistro", P }, { "Cafe %", F }, { "%'s Kitchen", O }, { "The % Table", P }, { "% Brasserie", F }, { "% Kitchen Club", U }, { "%'s Cafe", O } },
	games = { { "% Arcade", P }, { "% Games", P }, { "% Arcade Bar", P }, { "% Pixel Pit", P }, { "% Power Up", P }, { "% Game Den", P }, { "% Joystick", U }, { "%'s Game Shop", O } },
	florist = { { "% Florist", P }, { "%'s Flowers", O }, { "% Bloom & Stem", P }, { "% Flower Co", P }, { "% Petals", U }, { "% Garden Shop", P }, { "%'s Roses", O }, { "% Wildflowers", P } },
	tea = { { "% Tea House", P }, { "%'s Tea Room", O }, { "% Tea Co", P }, { "% Kettle", P }, { "% Steep House", P }, { "% Leaf Tea", P }, { "% Teapot", U }, { "% Matcha", J } },
	burgers = { { "%'s Diner", O }, { "% Burgers", P }, { "% Grill", P }, { "% Smash Burgers", P }, { "% Burger Joint", P }, { "%'s Burgers", O }, { "% Patty Co", P }, { "% Shake Shack", U } },
	books = { { "% Books", P }, { "%'s Bookshop", O }, { "% Book Co", P }, { "% Chapter & Verse", P }, { "% Paper & Ink", P }, { "% Bookworm", U }, { "% Reading Room", F }, { "%'s Books", O } },
	hotel = { { "Hotel %", F }, { "The % Hotel", F }, { "% Inn", P }, { "Grand % Hotel", F }, { "The %", F }, { "% Suites", F }, { "% House Hotel", P }, { "% Lodge", U } },
	bank = { { "% Trust", P }, { "% Savings Bank", P }, { "First % Bank", F }, { "% Federal", F }, { "% Credit Union", P }, { "% & Co Bank", F }, { "% National Bank", F }, { "% Piggy Bank", U } },
	pharmacy = { { "% Pharmacy", P }, { "%'s Pharmacy", O }, { "% Chemist", P }, { "% Health", P }, { "% Drugstore", P }, { "% Apothecary", F }, { "% Care Pharmacy", P }, { "% Remedies", U } },
	gym = { { "% Gym", P }, { "% Fitness", P }, { "%'s Boxing Club", O }, { "% Iron Works", P }, { "% Athletic Club", F }, { "% Muscle Club", U }, { "% Yoga & Gym", P }, { "%'s Gym", O } },
	dimsum = { { "% Dim Sum", C }, { "% Dumpling House", C }, { "%'s Dim Sum", Y }, { "% Tea Garden", C }, { "% Bao House", C }, { "%'s Dumplings", Y }, { "% Dim Sum Palace", C }, { "% Noodle & Dim Sum", Y } },
	fish = { { "% Fish Co", P }, { "%'s Fishmongers", O }, { "% Seafood", P }, { "%'s Catch", O }, { "% Fish Market", U }, { "% Oyster Bar", P }, { "%'s Wet Fish", O }, { "% Shellfish", U } },
	chowder = { { "% Chowder House", P }, { "%'s Clam Shack", O }, { "% Crab Shack", U }, { "%'s Fish and Chips", O }, { "% Lobster Pot", P }, { "% Seafood Grill", U }, { "%'s Galley", O }, { "% Fry House", P } },
	herbal = { { "% Herbs", C }, { "%'s Herbal Shop", Y }, { "% Apothecary", C }, { "% Ginseng Co", C }, { "%'s Herb House", Y }, { "% Root & Leaf", C }, { "% Remedies", Y }, { "% Tea & Tonics", C } },
	broker = { { "% Capital", SKY }, { "% Securities", P }, { "%'s Brokerage", O }, { "% & Partners", O }, { "% Investments", P }, { "% Wealth Co", U }, { "% Stock Shop", U }, { "% Asset Group", SKY } },
	jeweler = { { "% Jewels", P }, { "%'s Jewellers", O }, { "% Diamonds", P }, { "% Gold & Gems", U }, { "%'s Fine Jewelry", O }, { "% Diamond Co", SKY }, { "% Rings", P }, { "% Gem Vault", SKY } },
	lobby = { { "% Tower", SKY }, { "The % Building", SKY }, { "% Heights", SKY }, { "% Spire", SKY }, { "% Plaza", SKY }, { "% Point", SKY }, { "The % Tower", F }, { "% Center", SKY } },
}
ShopNames.PATTERNS = PATTERNS

-- How many names a kind has (0 for a kind with no patterns).
function ShopNames.size(kind: string): number
	local list = PATTERNS[kind]
	if not list then
		return 0
	end
	local n = 0
	for _, p in list do
		n = math.max(n, #p[2])
	end
	return #list * n + #(PUNS[kind] or {})
end

local function gcd(a: number, b: number): number
	while b ~= 0 do
		a, b = b, a % b
	end
	return a
end

-- The n-th (from 0) name of a kind. Names spread over the patterns and words (n steps through a
-- fixed shuffle of them), so the shops on one street don't run "Rosa's Deli", "Rosa & Sons Deli".
function ShopNames.of(kind: string, n: number): string?
	local list = PATTERNS[kind]
	if not list then
		return nil
	end
	local puns = PUNS[kind] or {}
	if n < #puns then
		return puns[n + 1]
	end
	n -= #puns
	local size = ShopNames.size(kind) - #puns
	-- A stride with no common factor with size walks every name once before repeating.
	local stride = 37
	while gcd(stride, size) ~= 1 do
		stride += 2
	end
	local p = (n * stride + #kind * 7) % size
	local pat = list[1 + p % #list]
	local words = pat[2]
	local w = words[1 + (p // #list) % #words]
	return (string.gsub(pat[1], "%%", w))
end

return ShopNames
