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
	"Pier", "Beacon", "Linden", "Cedar", "Willow", "Maple", "Chestnut", "Walnut", "Birch", "Oak",
	"Elm", "Spruce", "Hazel", "Rowan", "Aspen", "Laurel", "Bayside", "Harbor", "Summit", "Ridge",
	"Union", "Mill", "Front Street", "Parkside", "Hillcrest", "Copper", "Golden", "Silver", "Bluebird", "Redwood",
	"Greenway", "Little", "Lucky", "Sunny", "Northside", "Southside", "Eastgate", "Westgate", "Corner", "Uptown",
	"Old Town", "Riverside", "Lantern", "Crown", "Anchor", "Fox", "Robin", "Juniper", "Clover", "Meadow",
}
-- Japanese-style words, for the noodle bars and sushi counters.
local JAPANESE = {
	"Mori", "Hikari", "Kumo", "Sora", "Yuki", "Hana", "Kaze", "Umi", "Tora", "Ren",
	"Aki", "Natsu", "Haru", "Fuyu", "Kawa", "Yama", "Hoshi", "Tsuki", "Kiku", "Momo",
	"Sakura", "Kaede", "Nami", "Shio", "Taiyo", "Ishi", "Kobo", "Midori", "Akari", "Hotaru",
	"Koi", "Suzu", "Minato", "Asahi", "Yoru", "Kiri", "Tama", "Sumi", "Nori", "Ume",
	"Kasa", "Fune", "Iwa", "Hibiki", "Kokoro", "Tsubaki", "Hinata", "Shiki", "Miyabi", "Wa",
}
-- Fancy words, for boutiques, galleries and hotels.
local FANCY = {
	"Aurelia", "Belvedere", "Clemence", "Delphine", "Esme", "Fontaine", "Giselle", "Halcyon", "Isola", "Juniper",
	"Lumiere", "Marigold", "Noir", "Opaline", "Paloma", "Rivoli", "Seraphine", "Tessaro", "Valencia", "Verona",
	"Amberley", "Bellamy", "Calloway", "Darcy", "Everly", "Fairmont", "Grayson", "Harlow", "Ivory", "Kensington",
	"Larkin", "Monroe", "Northcote", "Orchard", "Prescott", "Radcliffe", "Sterling", "Thornton", "Vale", "Whitmore",
	"Ashford", "Brightwater", "Carrow", "Dunmore", "Ellery", "Foxglove", "Gilded", "Hawthorne", "Linwood", "Marlowe",
}

-- Each kind's patterns: { text with % where the word goes, which list }. Every pattern of a kind
-- must make a different name from every other for any two words (they differ in their fixed words).
local O, P, J, F = OWNERS, PLACES, JAPANESE, FANCY
local PATTERNS: { [string]: { { any } } } = {
	deli = { { "%'s Deli", O }, { "% Deli", P }, { "% & Sons Deli", O }, { "The % Pickle", P }, { "% Delicatessen", P }, { "%'s Sandwiches", O }, { "% Sandwich Co", P }, { "%'s Corner Deli", O } },
	ramen = { { "% Ramen", J }, { "Ramen %", J }, { "% Noodle Bar", J }, { "% Ramen House", J }, { "Menya %", J }, { "% Broth Co", J }, { "% Noodle Shop", J }, { "Ramen Ya %", J } },
	boutique = { { "Maison %", F }, { "% Boutique", F }, { "Atelier %", F }, { "% & Vine", F }, { "% Lane", F }, { "The % Edit", F }, { "% Studio", F }, { "House of %", F } },
	gallery = { { "Gallery %", F }, { "% Gallery", P }, { "% Fine Art", F }, { "Studio %", F }, { "% Art House", P }, { "The % Room", F }, { "% Contemporary", F }, { "% Prints", P } },
	bagels = { { "%'s Bagels", O }, { "% Bakery", P }, { "% Bagel Co", P }, { "% Bread Co", P }, { "%'s Bakehouse", O }, { "% Rise Bakery", P }, { "% Dough Bros", P }, { "The % Oven", P } },
	sushi = { { "% Sushi", J }, { "Sushi %", J }, { "% Sushi Bar", J }, { "% Fish House", J }, { "% Roll House", J }, { "Sushi Ya %", J }, { "% Omakase", J }, { "% Sushi Counter", J } },
	juice = { { "% Juice Bar", P }, { "% Juicery", P }, { "% Squeeze", P }, { "%'s Smoothies", O }, { "% Press", P }, { "% Blend Co", P }, { "%'s Juice Co", O }, { "% Fresh", P } },
	vinyl = { { "% Records", P }, { "%'s Vinyl", O }, { "% Wax Works", P }, { "% Needle Drop", P }, { "% Sound Shop", P }, { "% B Sides", P }, { "% Groove", P }, { "% Record Bar", O } },
	shoes = { { "% Shoes", P }, { "%'s Shoes", O }, { "% Sole Co", P }, { "% Footwear", F }, { "% Kicks", P }, { "% Lace & Last", F }, { "% Sneakers", P }, { "% Sneaker Co", P } },
	optics = { { "% Optics", F }, { "% Opticians", P }, { "%'s Eyewear", O }, { "% Lens & Frame", P }, { "% Optical", P }, { "% Vision Care", P }, { "% Spectacles", F }, { "% Eye Studio", P } },
	bistro = { { "Bistro %", F }, { "% Bistro", P }, { "Cafe %", F }, { "%'s Kitchen", O }, { "The % Table", P }, { "% Brasserie", F }, { "% Copper Pot", P }, { "%'s Cafe", O } },
	games = { { "% Arcade", P }, { "% Games", P }, { "% Arcade Bar", P }, { "% Pixel Pit", P }, { "% Power Up", P }, { "% Game Den", P }, { "% Joystick", P }, { "%'s Game Shop", O } },
	florist = { { "% Florist", P }, { "%'s Flowers", O }, { "% Bloom & Stem", P }, { "% Flower Co", P }, { "% Petals", P }, { "% Garden Shop", P }, { "%'s Roses", O }, { "% Wildflowers", P } },
	tea = { { "% Tea House", P }, { "%'s Tea Room", O }, { "% Tea Co", P }, { "% Kettle", P }, { "% Steep House", P }, { "% Leaf Tea", P }, { "% Teapot", P }, { "% Matcha", J } },
	burgers = { { "%'s Diner", O }, { "% Burgers", P }, { "% Grill", P }, { "% Smash Burgers", P }, { "% Burger Joint", P }, { "%'s Burgers", O }, { "% Patty Co", P }, { "% Shake Shop", P } },
	books = { { "% Books", P }, { "%'s Bookshop", O }, { "% Book Co", P }, { "% Chapter & Verse", P }, { "% Paper & Ink", P }, { "% Second Shelf", P }, { "% Reading Room", F }, { "%'s Books", O } },
	hotel = { { "Hotel %", F }, { "The % Hotel", F }, { "% Inn", P }, { "Grand % Hotel", F }, { "The %", F }, { "% Suites", F }, { "% House Hotel", P }, { "% Lodge", P } },
	bank = { { "% Trust", P }, { "% Savings Bank", P }, { "First % Bank", F }, { "% Federal", F }, { "% Credit Union", P }, { "% & Co Bank", F }, { "% National Bank", F }, { "% Savings & Loan", P } },
	pharmacy = { { "% Pharmacy", P }, { "%'s Pharmacy", O }, { "% Chemist", P }, { "% Health", P }, { "% Drugstore", P }, { "% Apothecary", F }, { "% Care Pharmacy", P }, { "% Remedies", P } },
	gym = { { "% Gym", P }, { "% Fitness", P }, { "%'s Boxing Club", O }, { "% Iron Works", P }, { "% Athletic Club", F }, { "% Strength", P }, { "% Yoga & Gym", P }, { "%'s Gym", O } },
	lobby = { { "% Tower", F }, { "One % Plaza", F }, { "% Building", F }, { "% Center", P }, { "% House", F }, { "% Place", F }, { "% Exchange", F }, { "% Point", P } },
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
	return #list * n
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
	local size = ShopNames.size(kind)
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
