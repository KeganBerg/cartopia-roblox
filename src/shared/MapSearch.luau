--!strict
-- The search on the maps (Kegan, 2027-01-02: "Make any shop or location searchable and navigatible
-- within the M map menu"): every place in the world a player could look for, by name or by what it is.
-- client/Popups/MapFind draws the box and its list, on the world map (client/Popups/Warp) and on
-- Velora's own (client/Popups/CityMap).
--
--   build(pause, tr) : the list, made the first time anyone searches (3,300 or so, from the modules
--                      that place them, so it moves and renames with them). pause() is called between
--                      slices, to let a frame go by; tr puts a line in the player's language, so they
--                      can look for "flores" too.
--   search(q, me, can) : the best matches, the nearest first among equals. can(e) keeps one out.
--
-- What's still a secret stays one: shared/Places.SECRETS are in the list with `secret` set, and
-- search leaves each out until can says it's been found. Nothing else here is hidden on the maps.
--
-- An entry's x, z is where GUIDE ME takes you: a shop's door, a building's street side.
-- Plain Luau, so the tests can look for every one (tests/mapsearch).

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)("./" .. name)
end

local Search = {}

export type Entry = {
	id: string,
	name: string,
	icon: string,
	what: string, -- what it is ("Flower shop"), or a place's own line
	area: string?, -- the part of the world it's in, for a shop ("Old Town")
	x: number,
	z: number,
	mx: number?, -- where its pin stands on the map, when that isn't where the way there ends
	mz: number?,
	region: string, -- the map it's on (shared/MapRegions)
	shop: boolean,
	farm: boolean,
	secret: string?, -- the secret it gives away (shared/Places.SECRETS)
	title: string, -- its name's words as they're matched: " ivys flowers "
	terms: string, -- what else finds it, the same way
	group: string?, -- the quick button it's under (Search.GROUPS)
}

Search.MOST = 30 -- rows at most
Search.DOOR = 6 -- studs out from a shop's glass

-- Each kind of business (shared/Interiors.KINDS): its picture, what it's called, and what else finds it.
local KINDS: { [string]: { string } } = {
	deli = { "🥪", "Deli", "food sandwich sandwiches lunch" },
	ramen = { "🍜", "Ramen bar", "food noodles restaurant" },
	boutique = { "👗", "Clothes shop", "boutique fashion clothing dress" },
	gallery = { "🖼️", "Art gallery", "paintings pictures" },
	bagels = { "🥯", "Bakery", "food bagels donuts bread coffee cafe" },
	sushi = { "🍣", "Sushi bar", "food fish restaurant" },
	juice = { "🥤", "Juice bar", "drinks smoothies" },
	vinyl = { "🎵", "Record shop", "music vinyl records" },
	shoes = { "👟", "Shoe shop", "shoes sneakers" },
	optics = { "👓", "Glasses shop", "optics eyewear sunglasses" },
	bistro = { "🍽️", "Restaurant", "food bistro cafe dinner" },
	games = { "🎮", "Game shop", "games arcade toys" },
	florist = { "💐", "Flower shop", "flowers florist plants" },
	tea = { "🍵", "Tea house", "drinks tea cafe" },
	burgers = { "🍔", "Burger place", "food burgers fries grill" },
	books = { "📚", "Bookshop", "books bookstore reading" },
	hotel = { "🏨", "Hotel", "rooms bed stay" },
	bank = { "🏦", "Bank", "money" },
	pharmacy = { "💊", "Pharmacy", "medicine drugstore chemist" },
	gym = { "🏋️", "Gym", "fitness workout" },
	lobby = { "🏢", "Tower", "building skyscraper office lobby" },
	dimsum = { "🥟", "Dim sum", "food dumplings restaurant" },
	herbal = { "🌿", "Herb shop", "herbs medicine" },
	broker = { "📈", "Broker", "stocks money finance" },
	jeweler = { "💎", "Jewelry shop", "jewelry jeweler rings diamonds" },
	fish = { "🐟", "Fish market", "food seafood" },
	chowder = { "🥣", "Chowder house", "food soup seafood restaurant" },
	surf = { "🏄", "Surf shop", "surfboards beach" },
	rentals = { "🛴", "Rental shop", "rent hire" },
	souvenir = { "🎁", "Gift shop", "souvenirs gifts" },
	tackle = { "🎣", "Fishing shop", "bait tackle rods fish" },
	post = { "📮", "Post office", "mail letters" },
	gasshop = { "⛽", "Gas station", "fuel petrol mini mart store snacks" },
	diner = { "🍳", "Diner", "food breakfast restaurant" },
	general = { "🛒", "General store", "groceries supplies" },
	fondue = { "🧀", "Cafe", "food fondue cocoa coffee" },
	skirent = { "🎿", "Ski rentals", "skis snowboard rent hire" },
	tickets = { "🎟️", "Ticket hall", "lift pass map" },
	gear = { "🧗", "Gear shop", "outdoor supplies climbing" },
	bakery = { "🥐", "Bakery", "food bread pastry cake" },
	inn = { "🛏️", "Inn", "hotel rooms bed stay" },
	snowmart = { "⛽", "Gas station", "fuel petrol mini mart store snacks" },
	lodgelobby = { "🏨", "Hotel", "lodge lobby rooms stay" },
	lodgedine = { "🍽️", "Restaurant", "dining room food dinner" },
	lodgelibrary = { "📚", "Library", "books reading" },
	bathhouse = { "♨️", "Hot springs", "bath spa pools" },
	warmhut = { "🔥", "Warm-up hut", "fire cocoa" },
	rescuehut = { "🚑", "Ski patrol", "rescue help" },
	summitcafe = { "☕", "Summit cafe", "food cocoa coffee" },
	halfway = { "🚠", "Lift station", "chairlift cocoa" },
	["55starlight"] = { "🍨", "Diner", "food shakes restaurant" },
}
Search.KINDS = KINDS

-- The quick buttons over the results (client/Popups/MapFind): the nearest of each.
Search.GROUPS = {
	{ id = "gas", icon = "⛽", name = "Gas" },
	{ id = "food", icon = "🍔", name = "Food" },
	{ id = "clothes", icon = "👗", name = "Clothes" },
	{ id = "cars", icon = "🚘", name = "Cars" },
	{ id = "homes", icon = "🏠", name = "Homes" },
}
local GROUP: { [string]: string } = { gasshop = "gas", snowmart = "gas", boutique = "clothes", shoes = "clothes" }
for _, k in { "deli", "ramen", "bagels", "sushi", "juice", "bistro", "tea", "burgers", "dimsum", "chowder", "diner", "fondue", "bakery", "lodgedine", "summitcafe", "55starlight" } do
	GROUP[k] = "food"
end
local HOME_TERMS = "home homes house apartment flat rent buy live"

-- The parts of Velora (shared/Storefront's districts), as the maps and banners name them.
local DISTRICTS: { [string]: string } = {
	old = "Old Town",
	market = "Market District",
	downtown = "Downtown Velora",
	chinatown = "Chinatown",
	financial = "Financial District",
	seaport = "Seaport",
}

-- ---- Words --------------------------------------------------------------------------------------

local PLAIN: { [string]: string } = {}
for plain, list in {
	a = "áàâãäåÁÀÂÃÄÅ",
	e = "éèêëÉÈÊË",
	i = "íìîïÍÌÎÏ",
	o = "óòôõöÓÒÔÕÖ",
	u = "úùûüÚÙÛÜ",
	n = "ñÑ",
	c = "çÇ",
} :: { [string]: string } do
	for ch in string.gmatch(list, "[\192-\247][\128-\191]+") do
		PLAIN[ch] = plain
	end
end

-- The words of a line as they're matched: lowercase, no accents or punctuation ("Ivy's" = "ivys").
function Search.words(text: string): string
	local s = string.gsub(text, "[\192-\247][\128-\191]+", function(ch: string): string
		-- (A curly apostrophe's dropped like a straight one; an emoji or a dash parts words.)
		return PLAIN[ch] or (if ch == "’" or ch == "‘" then "" else " ")
	end)
	s = string.gsub(string.lower(s), "[%.']", "")
	s = string.gsub(s, "[^%w]+", " ")
	return (string.match(s, "^%s*(.-)%s*$") :: string)
end
local words = Search.words

-- A shop's name as the list shows it. Their signs are lettered every way ("ZIGZAG SPIRE", "menya
-- kawa"): here they all read alike.
local SMALL = { ["and"] = true, ["of"] = true, ["the"] = true, ["on"] = true, ["at"] = true, ["in"] = true }
function Search.titled(name: string): string
	if string.upper(name) ~= name and string.lower(name) ~= name then
		return name
	end
	local first = true
	return (string.gsub(string.lower(name), "[%w'’]+", function(w: string): string
		local small = SMALL[w] and not first
		first = false
		return if small then w else string.upper(string.sub(w, 1, 1)) .. string.sub(w, 2)
	end))
end

-- ---- The list -----------------------------------------------------------------------------------

local list: { Entry }? = nil
local busy = false

-- What makes each part of it: a slice each, so the game runs on while it's made.
type Add = (e: { [string]: any }) -> ()

-- The shops in `units` (client/Interiors' units), all in one area or each in its own.
-- towers: the ones of theirs with homes up in them, by seed.
local function shops(add: Add, units: { any }, area: string?, pause: () -> (), towers: { [number]: boolean }?)
	for i, u in units do
		local k = KINDS[u.kind]
		if k and u.name then
			local home = towers ~= nil and towers[u.seed] == true
			add({
				id = `shop:{u.seed}:{math.floor(u.x)}`,
				name = Search.titled(u.name),
				icon = k[1],
				what = if home then "Tower with homes" else k[2],
				more = if home then `{k[2]} {k[3]} {HOME_TERMS} penthouse` else k[3],
				group = if home then "homes" else GROUP[u.kind],
				area = area or DISTRICTS[u.district or ""] or "Velora City",
				-- (Out on the sidewalk: a unit's -z is its way out.)
				x = u.x - math.sin(u.yaw) * Search.DOOR,
				z = u.z - math.cos(u.yaw) * Search.DOOR,
				shop = true,
			})
		end
		if i % 150 == 0 then
			pause()
		end
	end
end

-- The towers with homes in them (shared/HomeBand), by their lobby's seed.
local function homeTowers(lobbies: { any }): { [number]: boolean }
	local out = {}
	for _, t in lobbies do
		if shared("HomeBand").of(t) then
			out[t.unit.seed] = true
		end
	end
	return out
end

local STEPS: { (add: Add, pause: () -> ()) -> () } = {
	-- The Hub and its corners.
	function(add)
		-- (These two are built with Roblox's own Vector3, so the tests, outside it, get a stand-in.)
		local function at(name: string): { X: number, Z: number }
			return if roblox then shared(name).AT else { X = -90, Z = 90 }
		end
		local Roll, Post = at("RollMachine"), at("TradingPost")
		local Row, Lot = shared("MotorRow"), shared("HubEvents").LOT
		local Soccer, Stunt = shared("SoccerField"), shared("StuntPark")
		add({ id = "hub", name = "The Hub", icon = "⛲", what = "The square in the middle of it all", more = "plaza fountain center centre spawn", x = 0, z = 30 })
		add({ id = "luckyroll", name = "Lucky Roll", icon = "🎲", what = "Roll for free cars", more = "machine potions luck", area = "The Hub", x = Roll.X, z = Roll.Z })
		add({ id = "tradingpost", name = "Trading Post", icon = "🤝", what = "Trade cars with other players", more = "trades swap", area = "The Hub", x = Post.X, z = Post.Z })
		add({ id = "stuntpark", name = "Stunt Park", icon = "🛞", what = "Ramps, a loop and a drift ring", more = "tricks jumps", area = "The Hub", x = Stunt.CX, z = Stunt.CZ })
		add({ id = "carsoccer", name = "Car Soccer", icon = "⚽", what = "Score goals with your car", more = "football stadium", area = "The Hub", x = Soccer.CX + Soccer.GATE_AT, z = Soccer.CZ + 130 })
		add({ id = "carmeet", name = "Car Meet", icon = "🚗", what = "Show off your car every hour", more = "meet lot parking", area = "The Hub", x = Lot.x, z = Lot.z })
		for _, s in { { "showroom", 0, 2, "🚘", "Car showroom", "dealer cars buy" }, { "wash", -80, -44, "🧽", "Car wash", "clean shine" }, { "paint", 81, -48, "🎨", "Paint shop", "colour color wraps" } } :: { { any } } do
			local x, z = Row.worldXZ(s[2], s[3])
			add({ id = `motorrow:{s[1]}`, name = Row.SHOPS[s[1]], icon = s[4], what = s[5], more = `{s[6]} motor row`, area = "Motor Row", x = x, z = z, shop = true, group = "cars" })
		end
	end,
	-- The world's places, the farms among them, and the secrets.
	function(add)
		local P, Regions = shared("Places"), shared("MapRegions")
		local Route = shared("CityRoute")
		for _, p in P.LIST do
			-- (The stop and the suburbs round Velora: below, where they really are.)
			if p.id == "roadside" or p.id == "suburbs" then
				continue
			end
			-- Where you'd drive in: its warp spot, if it has one.
			local ok, s = pcall(P.spot, p.id)
			local at = if ok and s then s else p
			if p.id == "seaportfish" then
				at = p -- (its warp's the district's: the quay's a walk away)
			elseif p.id == "raceway" then
				local r = Route.get("raceway")
				local x, z = shared("Metro").toWorld(r.u, r.v)
				at = { x = x, z = z }
			end
			add({ id = `place:{p.id}`, name = p.name, icon = p.icon, what = if p.id == "arena" then "Watch the Meteors play" else p.sub, more = if p.farm then "farm barn" elseif p.id == "arena" then "basketball game town league" else nil, x = at.x, z = at.z, mx = p.x, mz = p.z, farm = p.farm ~= nil })
		end
		for _, sec in P.SECRETS do
			-- (Far underground, or out of the world: no road goes there.)
			local ok, s = pcall(P.secretSpot, sec.id)
			if ok and s and not s.deep and Regions.at(s.x, s.z) then
				add({ id = `secret:{sec.id}`, name = sec.name, icon = sec.icon, what = sec.sub, more = "secret", x = s.x, z = s.z, secret = sec.id })
			end
		end
	end,
	-- Velora's own: its services, sights, subway stations, car parks and green spaces.
	function(add)
		local Metro, Route = shared("Metro"), shared("CityRoute")
		local LINES: { [string]: { string } } = {
			ferry = { "Sails to Port Sol", "boat ship harbour mango key island" },
			cityhall = { "The mayor's office", "town hall" },
			hospital = { "Doctors and ambulances", "nurse" },
			firehouse = { "Home of the fire trucks", "firehouse" },
		}
		for _, p in Route.places() do
			if p.kind == "raceway" or p.kind == "arena" or p.kind == "taxi" or p.kind == "parcel" then
				continue -- (the world's places have them)
			end
			local x, z = Metro.toWorld(p.u, p.v)
			local l = LINES[p.id] or (if p.kind == "station" then { "Subway station", "metro train underground" } else { "Car park", "parking garage" })
			add({ id = `city:{p.id}`, name = p.name, icon = p.icon, what = l[1], more = l[2], x = x, z = z })
		end
		local FACE = { ["+u"] = { 1, 0 }, ["-u"] = { -1, 0 }, ["+v"] = { 0, 1 }, ["-v"] = { 0, -1 } }
		for _, b in shared("CityServices").buildings() do
			local l = ({ police = { "Police Station", "🚓", "Home of the police cars", "cops sheriff" }, busdepot = { "Bus Depot", "🚌", "Where the city buses start", "bus station" } } :: { [string]: { string } })[b.id]
			if l then
				local f = FACE[b.face]
				local x, z = Metro.toWorld(b.u + f[1] * (b.front + 12), b.v + f[2] * (b.front + 12))
				add({ id = `city:{b.id}`, name = l[1], icon = l[2], what = l[3], more = l[4], x = x, z = z })
			end
		end
		local Reserve, Exchange, Museum = shared("Reserve"), shared("Exchange"), shared("Museum")
		local rx, rz = Reserve.toWorld(0, Reserve.L1 + 16)
		add({ id = "city:reserve", name = Reserve.NAME, icon = "🏦", what = "The biggest bank in the city", more = "money vault heist", x = rx, z = rz })
		local ex, ez = Exchange.toWorld(0, Exchange.L1 + 16)
		add({ id = "city:exchange", name = Exchange.NAME, icon = "💎", what = "The city's diamond showroom", more = "jewels jewelry jeweler heist", x = ex, z = ez })
		local mx, mz = Museum.toWorld(0, Museum.L1 + 16)
		add({ id = "city:museum", name = Museum.NAME, icon = "🏛️", what = "Paintings and old treasures", more = "art gallery", x = mx, z = mz })
		local Harbour = shared("Harbour")
		local hu, hv = Metro.harbourBlock()
		local lx, lz = Metro.toWorld(hu + Harbour.LIGHT.u, hv + Harbour.PIER.v1 - 12)
		add({ id = "city:lighthouse", name = "Seaport Lighthouse", icon = "🗼", what = "At the end of the harbour's pier", more = "light pier", x = lx, z = lz })
		local C = Harbour.CRUZ
		local cx, cz = Metro.toWorld(hu + C.u - C.w / 2 - 8, hv + C.v)
		add({ id = "city:cruz", name = "Cruz Customs", icon = "🔧", what = "Tuning garage", more = "cars maya mechanic", area = "Seaport", x = cx, z = cz, shop = true, group = "cars" })
		for _, p in shared("MetroEdge").parks() do
			add({ id = `park:{p.name}`, name = Search.titled(p.name), icon = "🌳", what = "City park", more = "green trees", area = "Velora Suburbs", x = p.x, z = p.z })
		end
	end,
	-- Round Velora: the roadside stop's shops, Auto Row, the suburbs' first home.
	function(add)
		local ROAD: { [string]: { string } } = {
			gas = { "Roadside Gas", "⛽", "Gas station", "fuel petrol" },
			diner = { "Roadside Diner", "🍳", "Diner", "food breakfast restaurant" },
			coffee = { "Roadside Coffee", "☕", "Coffee shop", "cafe drinks" },
			burger = { "Roadside Burgers", "🍔", "Burger place", "food burgers fries" },
			market = { "Roadside Market", "🛒", "Grocery store", "food groceries supermarket" },
			tires = { "Roadside Tires", "🛞", "Tire shop", "tyres wheels" },
			pizza = { "Roadside Pizza", "🍕", "Pizza place", "food restaurant" },
			motel = { "Roadside Motel", "🛏️", "Motel", "hotel rooms bed stay" },
		}
		local P = shared("Places")
		local sub: any, near: number = nil, math.huge
		for _, l in shared("MetroEdge").lots() do
			local x, z = l.x + math.sin(l.yaw) * (l.deep + 8), l.z + math.cos(l.yaw) * (l.deep + 8)
			local r = ROAD[l.kind]
			if l.shop and r then
				add({ id = `road:{l.kind}`, name = r[1], icon = r[2], what = r[3], more = r[4], area = "Velora Roadside Stop", x = x, z = z, shop = true, group = ({ gas = "gas", tires = "cars", diner = "food", coffee = "food", burger = "food", pizza = "food" } :: { [string]: string })[l.kind] })
				if l.kind == "gas" then
					local p = P.get("roadside")
					add({ id = "place:roadside", name = p.name, icon = p.icon, what = p.sub, more = "gas food motel", x = x, z = z })
				end
			elseif not l.shop then
				local d = x * x + z * z
				if d < near then
					sub, near = { x = x, z = z }, d
				end
			end
		end
		if sub then
			local p = P.get("suburbs")
			add({ id = "place:suburbs", name = p.name, icon = p.icon, what = p.sub, more = "houses homes", x = sub.x, z = sub.z })
		end
		local x, _, z, yaw = shared("AutoRow").frame("garage")
		add({ id = "autorow", name = "Auto Row", icon = "🚘", what = "Car businesses you can own", more = "car wash garage dealer business", area = "Velora Suburbs", x = x + math.sin(yaw) * 30, z = z + math.cos(yaw) * 30, group = "cars" })
	end,
	-- The ghost town's fronts, and Alpenglow's rink.
	function(add)
		local D = shared("DesertPlaces")
		local GULCH: { [string]: { string } } = {
			saloon = { "🍺", "Old saloon" },
			bank = { "🏦", "Old bank" },
			assay = { "⚖️", "Old gold office" },
			hotel = { "🏨", "Old hotel" },
			sheriff = { "⭐", "Old sheriff's office" },
			store = { "🛒", "Old store" },
			barber = { "💈", "Old barber shop" },
			livery = { "🐴", "Old stables" },
		}
		for k, h in D.GULCH_HOUSES do
			local f, g = D.house(k), GULCH[h.kind]
			local own = string.find(h.name, "GULCH") or string.find(h.name, "DROP")
			add({ id = `gulch:{h.kind}`, name = if own then Search.titled(h.name) else `Gulch City {Search.titled(h.name)}`, icon = g[1], what = g[2], more = "ghost town", area = "Gulch City", x = f.x - math.sin(f.yaw) * 8, z = f.z - math.cos(f.yaw) * 8, shop = true })
		end
		local S = shared("SnowTown")
		local x, z = S.at(S.RINK.a, S.RINK.b + S.RINK.wid / 2 + 5)
		add({ id = "icerink", name = "Alpenglow Ice Rink", icon = "⛸️", what = "Skate round the village square", more = "skating", area = "Alpenglow Village", x = x, z = z })
	end,
	-- Every shop with a door: the villages', Highvale's and Velora's.
	function(add, pause)
		shops(add, shared("IslandTown").units(), "Port Sol", pause)
		shops(add, shared("DesertTown").units(), "Cactus Junction", pause)
		shops(add, shared("SnowTown").units(), "Alpenglow Village", pause)
		shops(add, shared("SnowPlaces").units(), "Snowcrest Peaks", pause)
		shops(add, shared("SnowSlopes").units(), "Snowcrest Peaks", pause)
		pause()
		local Downtown, Landscape = shared("Downtown"), shared("Landscape")
		shops(add, Downtown.units(Landscape), "Downtown Highvale", pause, homeTowers(Downtown.lobbies(Landscape)))
	end,
	function(add, pause)
		local Metro = shared("Metro")
		shops(add, Metro.units(), nil, pause, homeTowers(Metro.lobbies()))
	end,
	-- The homes over the shops: the door to each.
	function(add)
		local TIERS = shared("Homes").TIERS
		for _, h in shared("HomeStreet").list() do
			add({
				id = `home:{h.id}`,
				name = `{Search.titled(TIERS[h.tier].name)} over {Search.titled(h.shop.name)}`,
				icon = "🏠",
				what = "Home to rent or buy",
				more = HOME_TERMS,
				area = DISTRICTS[h.area] or "Velora City",
				x = h.door.x,
				z = h.door.z,
				shop = true,
				group = "homes",
			})
		end
	end,
}

-- The list, or nil while someone else's call is still making it.
function Search.build(pause: (() -> ())?, tr: ((string) -> string)?): { Entry }?
	if list or busy then
		return list
	end
	busy = true
	local rest = pause or function() end
	local Regions = shared("MapRegions")
	local out: { Entry } = {}
	local said: { [string]: string } = {}
	local function say(line: string): string
		if not tr then
			return ""
		end
		local s = said[line]
		if not s then
			s = tr(line)
			s = if s == line then "" else ` {s}`
			said[line] = s
		end
		return s
	end
	local seen: { [string]: boolean } = {}
	local function add(e: { [string]: any })
		local title = ` {words(e.name)} `
		-- (One of each: the same place in two lists shows once.)
		local key = `{title}{if e.shop then e.area else ""}`
		if seen[key] then
			return
		end
		seen[key] = true
		table.insert(out, {
			id = e.id,
			name = e.name,
			icon = e.icon,
			what = e.what,
			area = e.area,
			x = e.x,
			z = e.z,
			mx = e.mx,
			mz = e.mz,
			group = e.group,
			region = Regions.at(e.x, e.z).id,
			shop = e.shop == true,
			farm = e.farm == true,
			secret = e.secret,
			title = title,
			terms = ` {words(`{e.what} {e.more or ""} {e.area or ""}{say(e.what)}{if e.area then say(e.area) else ""}{if e.shop then "" else say(e.name)}`)} `,
		})
	end
	for _, step in STEPS do
		-- (One part failing leaves the rest to be found.)
		local ok, err = pcall(step :: any, add, rest)
		if not ok then
			if roblox then
				(getfenv(1) :: any).warn(`[Cartopia] map search: {err}`)
			end
			Search.failed = tostring(err)
		end
		rest()
	end
	list, busy = out, false
	return out
end
Search.failed = nil :: string?

-- The list again from nothing (a new language).
function Search.forget()
	if not busy then
		list = nil
	end
end

function Search.ready(): boolean
	return list ~= nil
end

-- ---- Searching ----------------------------------------------------------------------------------

-- How well the word `w` fits an entry: a whole word of its name, the start of one, a whole word of
-- what it is, the start of one, or somewhere inside its name. nil: not at all.
local function fits(e: Entry, w: string): number?
	if string.find(e.title, ` {w} `, 1, true) or string.find(e.title, ` {w}s `, 1, true) then
		return 10 -- ("ivy": Ivy's too)
	elseif #w == 1 then
		return if string.find(e.title, ` {w}`, 1, true) then 6 else nil
	elseif string.find(e.terms, ` {w} `, 1, true) then
		return 7
	elseif string.find(e.title, ` {w}`, 1, true) then
		return 6
	elseif string.find(e.terms, ` {w}`, 1, true) then
		return 4
	elseif #w >= 3 and string.find(e.title, w, 1, true) then
		return 2
	end
	return nil
end

-- Whether `a` is one slip from `b` (a letter wrong, missing, extra, or two swapped), or from its start.
local function slip(a: string, b: string): boolean
	local n, m = #a, #b
	if m < n - 1 then
		return false
	end
	local i = 1
	while i <= n and i <= m and string.byte(a, i) == string.byte(b, i) do
		i += 1
	end
	local function rest(x: number, y: number): boolean
		local tail = string.sub(a, x)
		return string.sub(b, y, y + #tail - 1) == tail
	end
	return rest(i + 1, i + 1)
		or rest(i + 1, i)
		or rest(i, i + 1)
		or (string.sub(a, i, i) == string.sub(b, i + 1, i + 1) and string.sub(a, i + 1, i + 1) == string.sub(b, i, i) and rest(i + 2, i + 2))
end
Search.slip = slip

type Me = { x: number, z: number }?
local function ranked(hits: { { e: Entry, n: number, d: number } }): { Entry }
	table.sort(hits, function(a, b)
		if a.n ~= b.n then
			return a.n > b.n
		elseif a.d ~= b.d then
			return a.d < b.d
		end
		return a.e.id < b.e.id
	end)
	local out = {}
	for i = 1, math.min(#hits, Search.MOST) do
		out[i] = hits[i].e
	end
	return out
end

local function away(e: Entry, me: Me): number
	return if me then (e.x - me.x) ^ 2 + (e.z - me.z) ^ 2 else 0
end

local function look(all: { Entry }, parts: { string }, whole: string, me: Me, can: (Entry) -> boolean): { { e: Entry, n: number, d: number } }
	local hits = {}
	local joined = if #parts > 1 then table.concat(parts) else nil
	for _, e in all do
		local n = 0
		for _, w in parts do
			local f = fits(e, w)
			if not f then
				n = -1
				break
			end
			n += f
		end
		if joined and string.find(e.title, ` {joined}`, 1, true) then
			n = math.max(n, 30) -- ("china town")
		end
		if n >= 0 and can(e) then
			-- (What it is, over a word of a name: "bank" finds banks before Bank St. The name itself over
			-- all, then names that start that way.)
			if string.sub(e.terms, 1, #whole + 2) == ` {whole} ` then
				n += 4
			end
			if e.group and (e.group == whole or e.group == whole .. "s") then
				n += 8 -- ("home": one to live in, over the police cars')
			end
			if e.title == ` {whole} ` then
				n += 100
			elseif #parts > 1 and string.find(e.title, ` {whole}`, 1, true) then
				n += 20
			elseif string.sub(e.title, 1, #whole + 1) == ` {whole}` then
				n += 2
			elseif not e.shop and not e.farm then
				n += 1
			end
			table.insert(hits, { e = e, n = n, d = away(e, me) })
		end
	end
	return hits
end

-- A quick button's places, the nearest first.
function Search.near(group: string, me: Me, can: (Entry) -> boolean): { Entry }
	local hits = {}
	for _, e in list or {} do
		if e.group == group and can(e) then
			table.insert(hits, { e = e, n = 0, d = away(e, me) })
		end
	end
	return ranked(hits)
end

-- What q finds, the best first; the world's places nearest you while there's nothing typed.
function Search.search(q: string, me: Me, can: (Entry) -> boolean): { Entry }
	local all = list
	if not all then
		return {}
	end
	local whole = words(q)
	if whole == "" then
		local hits = {}
		for _, e in all do
			if (e.id == "hub" or string.sub(e.id, 1, 6) == "place:") and can(e) then
				table.insert(hits, { e = e, n = 0, d = away(e, me) })
			end
		end
		return ranked(hits)
	end
	local parts = string.split(whole, " ")
	local hits = look(all, parts, whole, me, can)
	if #hits == 0 then
		-- Nothing: a slip of the finger, perhaps. Each word that finds nothing stands for the words it's
		-- one slip from.
		local vocab: { [string]: boolean } = {}
		for _, e in all do
			if can(e) then
				for w in string.gmatch(e.title .. e.terms, "%w+") do
					vocab[w] = true
				end
			end
		end
		local options: { { string } } = {}
		for i, w in parts do
			local o = {}
			for v in vocab do
				if string.sub(v, 1, #w) == w then
					o = { w }
					break
				elseif #w >= 4 and slip(w, v) then
					table.insert(o, v)
				end
			end
			options[i] = o
		end
		for _, e in all do
			local n = 0
			for _, o in options do
				local best: number? = nil
				for _, w in o do
					best = math.max(best or 0, fits(e, w) or 0)
				end
				if not best or best == 0 then
					n = -1
					break
				end
				n += best
			end
			if n >= 0 and can(e) then
				table.insert(hits, { e = e, n = n, d = away(e, me) })
			end
		end
	end
	return ranked(hits)
end

return Search
