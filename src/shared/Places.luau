--!strict
-- The places out past the towns that players should be able to find (Kegan, 2026-12-14: "guide
-- players to the new places"): where each one is, what to call it, how the Warp menu gets you
-- there, and the hints for the secret ones (never their spot).
--
-- Used by:
--   client/PlaceBanner   the big title as you arrive (Places.at)
--   client/Popups/Warp   the Places section: the world map's pins, Go! rows and the rumours
--   server/init          the Warp menu's "place" travel (Places.spot: in your car, at the way in)
--   shared/Signposts     the road signs pointing the way (Places.ROUTES)
--
-- Plain arithmetic from the places' own modules (shared/Metro, Downtown, Raceway, MetroEdge), so a
-- place that moves (the Raceway moving downtown) moves here too, and the tests can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		local folder = env.game:GetService("ReplicatedStorage"):WaitForChild("Shared")
		return require(folder:WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Landscape = shared("Landscape")
local Metro = shared("Metro")
local Downtown = shared("Downtown")
local Raceway = shared("Raceway")
local Arena = shared("Arena")
local MetroEdge = shared("MetroEdge")
local MotorRow = shared("MotorRow")
local FarmProps = shared("FarmProps")
local Dragway = shared("Dragway")
local Derby = shared("Derby")
local Sparkplug = shared("Sparkplug")
local Reserve = shared("Reserve")
local MotorMuseum = shared("MotorMuseum")
local CrewRow = shared("CrewRow")
local HubCircuit = shared("HubCircuit")
local TrackLab = shared("TrackLab")
local Harbour = shared("Harbour")
local Island = shared("Island")
local IslandSpots = shared("IslandSpots")
local Fishing = shared("Fishing")
local Storms = shared("Storms")
local Desert = shared("Desert")
local Snowcrest = shared("Snowcrest")
local SnowRuns = shared("SnowRuns")
local SnowLeap = shared("SnowLeap")

local Places = {}

-- The modules it reads (the Warp menu's map draws from them too).
function Places.landscape(): any
	return Landscape
end
function Places.metro(): any
	return Metro
end

export type Place = {
	id: string,
	name: string, -- the banner's title and the Warp row's name
	sub: string, -- one short line under it
	icon: string,
	x: number, -- the map pin's spot
	z: number,
	warp: boolean, -- a Go! row of its own in the Warp menu's Places section
	pin: boolean, -- a pin on the Warp menu's map
	pinX: number?, -- (the pin's spot on the map when it isn't the place's own: Mango Key's, at the ferry)
	pinZ: number?,
}

-- ---- Where they are ------------------------------------------------------------------------------

-- Velora's streets and blocks (not its highway in, nor the outskirts round it).
local function inMeridian(x: number, z: number, m: number): boolean
	local u, v = Metro.toCity(x, z)
	local e = Metro.EDGE + m
	return u >= Metro.U0 - e and u <= Metro.U1 + e and v >= Metro.V0 - e and v <= Metro.V1 + e
end

-- Inside the Raceway's arena wall in downtown Velora (shared/Raceway), `m` studs to spare.
local function inRaceway(x: number, z: number, m: number): boolean
	return Raceway.inArenaWorld(x, z, 40 + m)
end

local function inHighvale(x: number, z: number, m: number): boolean
	return Downtown.inside(Landscape, x, z, 20 + m)
end

-- The drivable suburbs and the roadside stop come with "Let players drive into Velora's
-- suburbs" (MetroEdge.reachable / roadside); until then nobody can get there, so no banner.
local function edgeTest(name: string): (x: number, z: number) -> boolean
	return function(x: number, z: number): boolean
		local fn = (MetroEdge :: any)[name]
		return type(fn) == "function" and fn(x, z) == true
	end
end
local inRoadside = edgeTest("roadside")
local inSuburbs = edgeTest("reachable")

-- Velora's pin: halfway out along its left-hand side (seen from the highway), clear of the
-- Raceway's pin downtown on the right of the main avenue.
local cityX, cityZ = Metro.toWorld(Metro.U0 * 0.5, (Metro.V0 + Metro.V1) / 2)
local hv = Landscape.CITY_LINES
local hvMid = (hv[1] + hv[#hv]) / 2
-- The street race (shared/TrialRoutes): its pin on the start arch; "there" is its boulevard.
local streetX, streetZ = Metro.toWorld(Metro.RACE.from, Metro.RACE.v)
local function inStreetRace(x: number, z: number, m: number): boolean
	local u, v = Metro.toCity(x, z)
	local R = Metro.RACE
	return math.abs(v - R.v) <= R.half + 14 + m and u >= R.from - 180 - m and u <= R.to + 40 + m
end
local CT = Metro.CHINATOWN
local function inChinatown(x: number, z: number, m: number): boolean
	local u, v = Metro.toCity(x, z)
	local U, V = Metro.U_LINES, Metro.V_LINES
	return u >= U[CT[1]] - m and u <= U[CT[2] + 1] + m and v >= V[CT[3]] - m and v <= V[CT[4] + 1] + m
end
local FD = Metro.FINANCIAL
local function inFinancial(x: number, z: number, m: number): boolean
	local u, v = Metro.toCity(x, z)
	local U, V = Metro.U_LINES, Metro.V_LINES
	return u >= U[FD[1]] - m and u <= U[FD[2] + 1] + m and v >= V[FD[3]] - m and v <= V[FD[4] + 1] + m
end
local SP = Metro.SEAPORT
local function inSeaport(x: number, z: number, m: number): boolean
	local u, v = Metro.toCity(x, z)
	local U, V = Metro.U_LINES, Metro.V_LINES
	return u >= U[SP[1]] - m and u <= U[SP[2] + 1] + m and v >= V[SP[3]] - m and v <= V[SP[4] + 1] + m
end
-- The Seaport ferry terminal (shared/Harbour.TERMINAL, in the harbour block's frame).
local ferryX, ferryZ
-- (Mango Key's own spot: Port Sol, between the Coast Road and the beach; the island's middle is
-- Mount Ember.)
local portX, portZ = Island.alongRoad(0, 40)
do
	local bu, bv = Metro.harbourBlock()
	ferryX, ferryZ = Metro.toWorld(bu + Harbour.TERMINAL.u, bv + Harbour.TERMINAL.v)
end
local spX, spZ = Metro.toWorld((Metro.U_LINES[SP[1]] + Metro.U_LINES[SP[2] + 1]) / 2, (Metro.V_LINES[SP[3]] + Metro.V_LINES[SP[4] + 1]) / 2)
local fdX, fdZ = Metro.toWorld((Metro.U_LINES[FD[1]] + Metro.U_LINES[FD[2] + 1]) / 2, (Metro.V_LINES[FD[3]] + Metro.V_LINES[FD[4] + 1]) / 2)
local ctX, ctZ = Metro.toWorld((Metro.U_LINES[CT[1]] + Metro.U_LINES[CT[2] + 1]) / 2, (Metro.V_LINES[CT[3]] + Metro.V_LINES[CT[4] + 1]) / 2)
local arenaX, arenaZ = Arena.toWorld(0, 0)
local raceX, raceZ = Raceway.toWorld((Raceway.BOX.x0 + Raceway.BOX.x1) / 2, (Raceway.BOX.z0 + Raceway.BOX.z1) / 2)

-- In the order they're checked: the Raceway first (it may stand inside Velora), the roadside
-- stop before the suburbs it's part of.
Places.TAXI_X, Places.TAXI_Z = -7126, -6553 -- Sal's Cabs (shared/Jobs.ranks' Velora rank)
Places.TAXI_NEAR = 45
Places.PARCEL_X, Places.PARCEL_Z = -7370, -7418 -- Velora Parcel Co. (shared/Courier.depots' Velora one)
Places.PARCEL_NEAR = 45
local motorX, motorZ = MotorMuseum.toWorld(0, 0)
local rowX, rowZ = CrewRow.toWorld(0, 0)
local hideX, hideZ = Reserve.toWorld(Reserve.TABLE.a, Reserve.TABLE.l)
-- Lakeside Fishing: the deck off the lake bridge (shared/Fishing.DECK), its pin out on the boards.
local FD_ = Fishing.DECK
local fishX, fishZ = FD_.x - FD_.out / 2, FD_.z

-- Cactus Junction's middle (shared/Desert.JUNCTION), in the Sundown Badlands.
local sdJX, sdJZ = Desert.toWorld(Desert.JUNCTION.u, Desert.JUNCTION.v)
-- ... and the open desert's, well past the town.
local sdX, sdZ = Desert.toWorld(0, (Desert.V_TOP + Desert.V_END) / 2 + 400)
-- Alpenglow Village's middle, Lake Glassmere's, the pass's and the valley's, in Snowcrest Peaks.
local scVX, scVZ = Snowcrest.toWorld(Snowcrest.VILLAGE.u, Snowcrest.VILLAGE.v)
local scLX, scLZ = Snowcrest.toWorld(Snowcrest.LAKE.u, Snowcrest.LAKE.v)
local scPX, scPZ = Snowcrest.toWorld(0, (Snowcrest.CORNER_V + Snowcrest.V_TOP) / 2)
local scX, scZ = Snowcrest.toWorld(0, (Snowcrest.V_TOP + Snowcrest.V_END) / 2)

-- The Coast to Coast's start arch, and the way the race goes under it (tests/coastrace checks it's
-- shared/CoastRace's).
Places.COAST = { x = 7191.02, z = -6881.76, y = 70, dx = -0.67767, dz = -0.73536 }

Places.LIST = {
	-- Beside the hub (on its -x road): a Warp row and an arrival banner, no map pin (it would sit
	-- on the hub's own).
	{ id = "motorrow", name = "Motor Row", sub = "Car showroom, car wash and paint shop", icon = "🚗", x = MotorRow.CX, z = MotorRow.CZ, warp = true, pin = false },
	-- The drag strip in the spare land off the hub's +x, -z corner (shared/Dragway): the same.
	{ id = "dragway", name = Dragway.NAME, sub = "Stop in a lane's box at the line to race", icon = "🏁", x = Dragway.SX, z = Dragway.SZ - Dragway.LENGTH / 2, warp = true, pin = false },
	-- Scrapyard Bowl, the demolition derby off the hub's -x, -z corner (shared/Derby): the same.
	{ id = "derby", name = Derby.NAME, sub = "Demolition derby: drive onto the glowing pad to join", icon = "💥", x = Derby.CX, z = Derby.CZ, warp = true, pin = false },
	-- Sparkplug Customs, the build-your-own car workshop off the hub's +x, +z corner (shared/Sparkplug): the same.
	{ id = "sparkplug", name = Sparkplug.NAME, sub = "Build your own car: drive onto a lift and press G", icon = "🔧", x = Sparkplug.CX, z = Sparkplug.CZ, warp = true, pin = false },
	-- The Track Lab, the workshop in the Hub Circuit's infield beside the pits where players build
	-- their own race tracks (shared/TrackLab): first, as it's inside the circuit's cell.
	{ id = "tracklab", name = TrackLab.NAME, sub = "Build your own race track at the blueprint table", icon = "🛠️", x = TrackLab.CX, z = TrackLab.CZ, warp = true, pin = false },
	-- The Hub Circuit in the spare land off the hub's -x, +z corner (shared/HubCircuit): the same.
	{ id = "hubcircuit", name = HubCircuit.NAME, sub = "Free laps, the Best Lap board and the Grand Prix", icon = "🏁", x = -1400, z = 1400, warp = true, pin = false },
	{ id = "raceway", name = Raceway.NAME, sub = "Free laps, the Best Lap board and the Grand Prix", icon = "🏁", x = raceX, z = raceZ, warp = false, pin = true },
	-- Velora Arena, across Velora Ave from the Raceway (shared/Arena): a banner as you walk or
	-- drive onto its block, a Warp row once Velora's found; no pin (it would sit on the Raceway's).
	{ id = "arena", name = Arena.NAME, sub = "The Meteors play a Town League game every day", icon = "🏀", x = arenaX, z = arenaZ, warp = true, pin = false },
	{ id = "streetrace", name = "Downtown Half Mile", sub = "Street race on Park Street, others or the clock", icon = "⏱️", x = streetX, z = streetZ, warp = true, pin = true },
	-- Chinatown, in Velora's west side (Metro.CHINATOWN): its own banner as you drive in under a
	-- gate and a Warp row once found, no pin (it would crowd Velora's own).
	-- The Financial District downtown (Metro.FINANCIAL): the same, no pin.
	-- The Hideout, the garage behind the Velora Reserve in the Financial District (shared/Reserve,
	-- where heists are planned): a banner as you walk in and a Warp row once Velora's found; no
	-- pin (it would sit on Velora's).
	{ id = "hideout", name = "The Hideout", sub = "Plan a heist with your crew at the table", icon = "💰", x = hideX, z = hideZ, warp = true, pin = false },
	-- The Velora Motor Museum on the old town's front street (shared/MotorMuseum): a banner as you walk
	-- in, its own pin and a Warp row once Velora's found.
	{ id = "motormuseum", name = MotorMuseum.NAME, sub = "Sixteen great cars, and free to see", icon = "🚘", x = motorX, z = motorZ, warp = true, pin = true },
	-- Crew Row, beside the Seaport (shared/CrewRow): where the crews' headquarters are.
	{ id = "crewrow", name = CrewRow.NAME, sub = "Crew headquarters, and the cars they show off", icon = "🏭", x = rowX, z = rowZ, warp = true, pin = true },
	-- Seaport Fishing, on the harbour's west quay by the fish market (shared/Fishing): its own banner
	-- as you walk up (ahead of the Seaport's), a Warp row once the Seaport's found, no pin.
	{ id = "seaportfish", name = "Seaport Fishing", sub = "Cast off the quay by the fish market", icon = "🎣", x = Fishing.SEAPORT_SIGN.x, z = Fishing.SEAPORT_SIGN.z, warp = true, pin = false },
	{ id = "seaport", name = "Seaport", sub = "The harbour, the lighthouse, fish and chowder", icon = "⚓", x = spX, z = spZ, warp = true, pin = false },
	{ id = "financial", name = "Financial District", sub = "Brokers, jewellers, tickers and the bronze bull", icon = "📈", x = fdX, z = fdZ, warp = true, pin = false },
	{ id = "chinatown", name = "Chinatown", sub = "Dim sum, herbal shops and lantern-lit streets", icon = "🏮", x = ctX, z = ctZ, warp = true, pin = false },
	-- Sal's Cabs, the taxi rank outside the Lollipop Lodge (shared/Jobs.ranks, where shifts start):
	-- a banner as you walk up and a Warp row once Velora's found; no pin (it would sit on
	-- Velora's). (Its spot by number: working it out takes the city's shops, too slow here;
	-- tests/jobs checks it against the rank.)
	{ id = "taxi", name = "Sal's Cabs", sub = "Taxi shifts: drive riders round the city for coins", icon = "🚕", x = Places.TAXI_X, z = Places.TAXI_Z, warp = true, pin = false },
	-- Velora Parcel Co., the post office's forecourt (shared/Courier.depots, where courier shifts
	-- start): the same (tests/courier checks the spot).
	{ id = "parcel", name = "Velora Parcel Co.", sub = "Courier shifts: deliver parcels round the city for coins", icon = "📦", x = Places.PARCEL_X, z = Places.PARCEL_Z, warp = true, pin = false },
	{ id = "meridian", name = "Velora City", sub = "Towers, shops and lifts to the rooftops", icon = "🏙️", x = cityX, z = cityZ, warp = true, pin = true },
	{ id = "roadside", name = "Velora Roadside Stop", sub = "Gas, food and a bed for the night", icon = "⛽", x = cityX, z = cityZ, warp = false, pin = false },
	{ id = "suburbs", name = "Velora Suburbs", sub = "Quiet streets round the big city", icon = "🏡", x = cityX, z = cityZ, warp = false, pin = false },
	-- Lakeside Fishing, the deck off the lake bridge where Old Pete gives out free rods
	-- (shared/Fishing): a banner as you walk on or drive past on the bridge, a pin and a Warp row.
	{ id = "fishing", name = "Lakeside Fishing", sub = "Get a free rod from Old Pete and catch fish", icon = "🎣", x = fishX, z = fishZ, warp = true, pin = true },
	-- The Storm Center, Dr. Rae's tornado lab on the Farm Loop's east side (shared/Storms,
	-- shared/StormCenter): a banner as you drive onto its lot, a pin and a Warp row.
	{ id = "stormcenter", name = "Storm Center", sub = "Chase tornadoes with Dr. Rae", icon = "🌪️", x = Storms.CENTER.x, z = Storms.CENTER.z, warp = true, pin = true },
	{ id = "highvale", name = "Downtown Highvale", sub = "Shops and towers on the road to Velora", icon = "🏬", x = hvMid, z = hvMid, warp = true, pin = true },
	-- Mango Key, the tropical island out past Velora (shared/Island), reached by the Sunbird ferry
	-- from the Seaport (shared/Ferry). The world map doesn't reach that far out, so its pin stands at
	-- the ferry terminal; a Warp row once you've been.
	-- (Mango Key's coast spots, shared/IslandSpots, are put in just before this: inside the island,
	-- each gets its own banner as you walk or drive in under its arch.)
	{ id = "mangokey", name = "Mango Key", sub = "Port Sol, palm beaches and the Coast Road", icon = "🏝️", x = portX, z = portZ, warp = true, pin = true, pinX = ferryX, pinZ = ferryZ },
	-- The Sundown Badlands, the desert past the farms' south-east corner (shared/Desert), down the
	-- Sundown Gap's canyon road from the Farm Loop. Cactus Junction first (its own banner as you
	-- drive onto its pad, inside the desert's); then the desert, its pin at the canyon's top where
	-- the world map ends (the way there), a Warp row once you've been.
	-- The desert's places, each with its own banner as you arrive (ahead of the desert's own: Places.at
	-- takes the first match); no Warp rows or pins (the map ends at the canyon's top).
	{ id = "gulchcity", name = "Gulch City", sub = "A ghost town on the Gulch Road", icon = "🏚️", x = 0, z = 0, warp = false, pin = false, desert = { Desert.PADS.gulch.u, Desert.PADS.gulch.v } },
	{ id = "luckystrike", name = "Lucky Strike Mine", sub = "An old gold mine at the end of the line", icon = "⛏️", x = 0, z = 0, warp = false, pin = false, desert = { Desert.PADS.mine.u, Desert.PADS.mine.v } },
	{ id = "hoodoovalley", name = "Hoodoo Valley", sub = "Rock spires round an old sun dial", icon = "🗿", x = 0, z = 0, warp = false, pin = false, desert = { Desert.PADS.dial.u, Desert.PADS.dial.v } },
	{ id = "boneridge", name = "Bone Ridge Dig", sub = "Dinosaur bones dug out of a red ridge", icon = "🦴", x = 0, z = 0, warp = false, pin = false, desert = { Desert.PADS.dig.u, Desert.PADS.dig.v } },
	{ id = "coyotegorge", name = "Coyote Gorge", sub = "A rail trestle and a rusty bridge over the drop", icon = "🌉", x = 0, z = 0, warp = false, pin = false, desert = { Desert.COYOTE[3][1], Desert.COYOTE[3][2] } },
	{ id = "rattlesnake", name = "Rattlesnake Canyon", sub = "A winding red canyon", icon = "🐍", x = 0, z = 0, warp = false, pin = false, desert = { Desert.RATTLESNAKE[2][1], Desert.RATTLESNAKE[2][2] } },
	{ id = "saltflats", name = "Bonewhite Salt Flats", sub = "Set a top speed at the Speed Trap", icon = "🧂", x = 0, z = 0, warp = false, pin = false, desert = { Desert.SALT.u, Desert.SALT.v } },
	{ id = "redrockmesas", name = "Redrock Mesas", sub = "Flat-topped towers of red rock", icon = "🏜️", x = 0, z = 0, warp = false, pin = false, desert = { Desert.MESAS[1].u, Desert.MESAS[1].v } },
	{ id = "dunesea", name = "The Dune Sea", sub = "Rolling dunes to the edge of the world", icon = "🐪", x = 0, z = 0, warp = false, pin = false, desert = { 0, Desert.DUNES_V + 300 } },
	{ id = "cactusjunction", name = "Cactus Junction", sub = "Gas, a diner and a motel at the canyon's mouth", icon = "⛽", x = sdJX, z = sdJZ, warp = false, pin = false },
	{ id = "sundown", name = "Sundown Badlands", sub = "Red canyons, a desert town and open sand", icon = "🌵", x = sdX, z = sdZ, warp = true, pin = true, pinX = Landscape.REACH - 140, pinZ = Landscape.REACH - 140 },
	-- The Coast to Coast race's start arch (shared/CoastRace, server/CoastSites) on the lake road by
	-- Alpenglow Village: a Warp row and its spot on Snowcrest's own map, always open, as the race is.
	{ id = "coastrace", name = "Coast to Coast", sub = "Race 14 miles from the snow to the desert", icon = "🏁", x = Places.COAST.x, z = Places.COAST.z, warp = true, pin = false },
	-- Snowcrest Peaks, the snowy mountain resort past the farms' north-east corner (shared/Snowcrest),
	-- up Whitepine Pass from the Farm Loop. Its places first, each with its own banner as you arrive
	-- (no pins or Warp rows: the map ends at the pass's foot); then the resort, its pin where the
	-- world map ends (the way there), a Warp row once you've been.
	{ id = "hollowmere", name = "Hollowmere Lodge", sub = "A grand old hotel with one wing nobody opens", icon = "🏨", x = 0, z = 0, warp = false, pin = false, snow = "lodge" },
	{ id = "steamvale", name = "Steamvale Hot Springs", sub = "Warm pools in the snow", icon = "♨️", x = 0, z = 0, warp = false, pin = false, snow = "steamvale" },
	{ id = "eagleleap", name = "Eagle Leap", sub = "Boost your car off the edge and fly", icon = "🦅", x = 0, z = 0, warp = false, pin = false, snow = "leap" },
	{ id = "oldline", name = "The Old Cable Line", sub = "Out of order since 1931", icon = "🚡", x = 0, z = 0, warp = false, pin = false, snow = "oldline" },
	{ id = "rescuehut", name = "Rescue Hut 7", sub = "The ski patrol's hut on the ridge", icon = "🚑", x = 0, z = 0, warp = false, pin = false, snow = "hut" },
	{ id = "snowcatdepot", name = "Snowcat Depot", sub = "Where the snow ploughs sleep", icon = "🚜", x = 0, z = 0, warp = false, pin = false, snow = "depot" },
	{ id = "halfway", name = "Halfway Station", sub = "Hot chocolate at the top of the chairlift", icon = "🚠", x = 0, z = 0, warp = false, pin = false, snow = "halfway" },
	{ id = "mounthalvard", name = "Mount Halvard", sub = "The summit cafe and the longest view there is", icon = "🏔️", x = 0, z = 0, warp = false, pin = false, snow = "summit" },
	{ id = "bunnyslope", name = "Bunny Slope", sub = "The green run, the best place to learn", icon = "⛷️", x = 0, z = 0, warp = false, pin = false, run = "bunny" },
	{ id = "edelweissglide", name = "Edelweiss Glide", sub = "The blue run, long and wide", icon = "🎿", x = 0, z = 0, warp = false, pin = false, run = "edelweiss" },
	{ id = "devilsdrop", name = "Devil's Drop", sub = "The black run, steep from the first turn", icon = "🏂", x = 0, z = 0, warp = false, pin = false, run = "devil" },
	{ id = "alpenglow", name = "Alpenglow Village", sub = "Chalet shops, an ice rink and hot cocoa", icon = "🏔️", x = scVX, z = scVZ, warp = false, pin = false },
	{ id = "glassmere", name = "Lake Glassmere", sub = "Race your own car on the ice", icon = "🧊", x = scLX, z = scLZ, warp = false, pin = false },
	{ id = "whitepine", name = "Whitepine Pass", sub = "The road up through the cliffs to the snow", icon = "🌲", x = scPX, z = scPZ, warp = false, pin = false },
	{ id = "snowcrest", name = "Snowcrest Peaks", sub = "A snowy mountain resort", icon = "⛷️", x = scX, z = scZ, warp = true, pin = true, pinX = Landscape.REACH - 140, pinZ = -(Landscape.REACH - 140) },
} :: { Place }

-- (Snowcrest's places' middles, from their pads.)
for _, p in Places.LIST do
	local key = (p :: any).snow
	if key then
		p.x, p.z = Snowcrest.toWorld(Snowcrest.PADS[key].u, Snowcrest.PADS[key].v)
	end
end
-- (Its ski runs', a little way down each.)
for _, p in Places.LIST do
	local key = (p :: any).run
	if key then
		local u, v = SnowRuns.at(key, 130)
		p.x, p.z = Snowcrest.toWorld(u, v)
	end
end
-- (The desert places' middles, from the desert's own frame.)
for _, p in Places.LIST do
	local d = (p :: any).desert
	if d then
		p.x, p.z = Desert.toWorld(d[1], d[2])
		;(p :: any).desert = nil
	end
end

-- Mango Key's coast spots (shared/IslandSpots): a banner each, ahead of the island's own (Places.at
-- takes the first match); no Warp row, no pin (the map doesn't reach the island).
do
	local at = #Places.LIST
	for i, p in Places.LIST do
		if p.id == "mangokey" then
			at = i
		end
	end
	for k, d in IslandSpots.LIST do
		local x, z = IslandSpots.toWorld(IslandSpots.frame(d.id), 0, (Island.ROAD_HALF + d.reach) / 2)
		table.insert(Places.LIST, at + k - 1, { id = d.id, name = d.name, sub = d.sub, icon = d.icon, x = x, z = z, warp = false, pin = false })
	end
	-- Mount Ember (shared/IslandEmber): the crater rim's car park first (it's on the mountain), then
	-- the mountain and its road.
	at += #IslandSpots.LIST
	local P, V = Island.EMBER_PARK, Island.VOLCANO
	table.insert(Places.LIST, at, { id = "craterrim", name = "Crater Rim", sub = "Look down on the lava from the top", icon = "🌋", x = P.x, z = P.z, warp = false, pin = false })
	-- The jungle (shared/IslandJungle): its landmarks, then the trail (the falls' top is on the
	-- mountain's slope, so they come before it).
	local J = shared("IslandJungle")
	local W = Island.FALLS
	local R, T = J.RUINS, J.TREE
	local tp = Island.TRAIL[math.floor(#Island.TRAIL / 2)]
	for i, e in {
		{ id = "emeraldfalls", name = "Emerald Falls", sub = "A waterfall pours into a jungle pool", icon = "💦", x = W.x, z = W.z },
		{ id = "jungleruins", name = "Jungle Ruins", sub = "Old stones and a giant stone head", icon = "🗿", x = R.x, z = R.z },
		{ id = "treehouse", name = "The Treehouse", sub = "Climb up and ride the zipline to the beach", icon = "🌳", x = T.x, z = T.z },
		{ id = "jungletrail", name = "Jungle Trail", sub = "A dirt track through the jungle", icon = "🌴", x = tp.x, z = tp.z },
	} do
		e.warp, e.pin = false, false
		table.insert(Places.LIST, at + i, e :: any)
	end
	-- The airfield and its seaplane jetty (shared/IslandSites) on the north coast.
	do
		local F, A = Island.AIRSTRIP_FRAME, Island.AIRSTRIP
		local x, z = Island.frameWorld(F, 0, A.v)
		table.insert(Places.LIST, at + 5, { id = "airstrip", name = "Mango Key Airfield", sub = "A grass runway, a hangar and a seaplane", icon = "✈️", x = x, z = z, warp = false, pin = false })
	end
	do
		local F, P = Island.PLANTATION_FRAME, Island.PLANTATION
		local x, z = Island.frameWorld(F, 0, P.field.v)
		table.insert(Places.LIST, at + 6, { id = "plantation", name = "Coconut Plantation", sub = "Rows of palms and a farm full of coconuts", icon = "🥥", x = x, z = z, warp = false, pin = false })
	end
	do
		local F, D = Island.DUNES_FRAME, Island.DUNES
		local x, z = Island.frameWorld(F, 0, D.loop.v)
		table.insert(Places.LIST, at + 7, { id = "buggydunes", name = "Buggy Dunes", sub = "Sand dunes with jumps and a loop to race round", icon = "🏁", x = x, z = z, warp = false, pin = false })
	end
	do
		local F, M = Island.MANGROVE_FRAME, Island.MANGROVE
		local x, z = Island.frameWorld(F, M.walk[3][1], M.walk[3][2])
		table.insert(Places.LIST, at + 8, { id = "mangroves", name = "The Mangroves", sub = "A boardwalk through trees standing in the sea", icon = "🦀", x = x, z = z, warp = false, pin = false })
	end
	do
		local F, R = Island.REEF_FRAME, Island.REEF
		local x, z = Island.frameWorld(F, R.wreck.u, R.wreck.v)
		table.insert(Places.LIST, at + 9, { id = "coralreef", name = "Coral Reef", sub = "Swim out to the corals and the old wreck", icon = "🐠", x = x, z = z, warp = false, pin = false })
	end
	table.insert(Places.LIST, at + 10, { id = "mountember", name = "Mount Ember", sub = "Six hairpins up the volcano", icon = "🌋", x = V.x, z = V.z, warp = true, pin = false })
end

-- The camps at the foot of the cliffs round the world's edge (shared/Landscape.CAMPS): a pin each
-- on the map, road signs out to them (Places.routes) and a banner as you arrive (Kegan, 2026-12-18:
-- "I dont see a quarry in the game").
local CAMP_LOOK: { [string]: { string } } = {
	-- { name, line, icon, the road signs' shorter name }
	ranger = { "Ironcrag Ranger Station", "The rangers' cabin under the north cliffs", "🌲", "Ironcrag Rangers" },
	lookout = { "Eagle Rock Lookout", "A fire tower under the east cliffs", "🦅", "Eagle Rock Lookout" },
	stargazer = { "Stargazer Point", "A little observatory under the south cliffs", "🔭", "Stargazer Point" },
	quarry = { "Old Granite Quarry", "A terraced granite quarry in the west cliffs", "⛏️", "Old Granite Quarry" },
}
local campTests: { [string]: (x: number, z: number, m: number) -> boolean } = {}
for _, c in Landscape.CAMPS do
	local look = CAMP_LOOK[c.kind]
	if look then
		local id = `camp_{c.kind}`
		table.insert(Places.LIST, { id = id, name = look[1], sub = look[2], icon = look[3], x = c.x, z = c.z, warp = false, pin = true })
		campTests[id] = function(x: number, z: number, m: number): boolean
			local d, near = Landscape.camp(x, z)
			return near == c and d <= 10 + m
		end
	end
end

-- The farms round the Farm Loop (shared/Landscape.FARMS): each its own name and look
-- (FarmProps.look), so its name rises on screen as you drive into its yard (Kegan, 2026-12-18: the
-- farms all looked the same, so quests that named one were impossible). No Warp row and no big
-- pin: the Warp map marks them with their own small figures (Places.FARMS).
export type FarmPlace = { id: string, name: string, sub: string, icon: string, x: number, z: number, farm: any }
Places.FARMS = {} :: { FarmPlace }
local farmTests: { [string]: (x: number, z: number, m: number) -> boolean } = {}
for _, f in Landscape.FARMS do
	local look = FarmProps.look(f.kind, f.seed)
	local id = `farm_{f.seed}`
	local sub = string.upper(string.sub(FarmProps.describe(f.kind, f.seed), 1, 1)) .. string.sub(FarmProps.describe(f.kind, f.seed), 2)
	local p = { id = id, name = FarmProps.title(f.kind, f.seed), sub = sub, icon = look.figure.icon, x = f.x, z = f.z, warp = false, pin = false, farm = f }
	table.insert(Places.LIST, p :: any)
	table.insert(Places.FARMS, p)
	-- In its yard or on its drive: (a, o) along the road and away from it, from the yard's middle.
	local halfW, halfD, gap = Landscape.YARD_W / 2, Landscape.YARD_D / 2, Landscape.YARD_GAP
	farmTests[id] = function(x: number, z: number, m: number): boolean
		local dx, dz = x - f.x, z - f.z
		local a, o = dx * f.ax + dz * f.az, dx * f.ox + dz * f.oz
		return math.abs(a) <= halfW + m and o <= halfD + m and o >= -halfD - gap * 0.5 - m
	end
end

local TESTS: { [string]: (x: number, z: number, m: number) -> boolean } = {
	motorrow = function(x, z, m)
		return MotorRow.inside(x, z, m)
	end,
	taxi = function(x, z, m)
		return (x - Places.TAXI_X) ^ 2 + (z - Places.TAXI_Z) ^ 2 <= (Places.TAXI_NEAR + m) ^ 2
	end,
	parcel = function(x, z, m)
		return (x - Places.PARCEL_X) ^ 2 + (z - Places.PARCEL_Z) ^ 2 <= (Places.PARCEL_NEAR + m) ^ 2
	end,
	-- In The Hideout's garage.
	hideout = function(x, z, m)
		local a, l = Reserve.toBlock(x, z)
		local g = Reserve.GARAGE
		return a >= g.a0 - m and a <= g.a1 + m and l >= g.l0 - m and l <= g.l1 + m
	end,
	motormuseum = function(x, z, m)
		return MotorMuseum.inside(x, z, m)
	end,
	crewrow = function(x, z, m)
		return CrewRow.onBlock(x, z, 20 + m)
	end,
	dragway = function(x, z, m)
		return Dragway.covers(x, z, m)
	end,
	derby = function(x, z, m)
		return Derby.covers(x, z, m)
	end,
	sparkplug = function(x, z, m)
		return Sparkplug.covers(x, z, m)
	end,
	tracklab = function(x, z, m)
		return TrackLab.inside(x, z, m)
	end,
	hubcircuit = function(x, z, m)
		return HubCircuit.covers(x, z, m)
	end,
	raceway = inRaceway,
	arena = function(x, z, m)
		return Arena.onBlock(x, z, m)
	end,
	streetrace = inStreetRace,
	financial = inFinancial,
	seaport = inSeaport,
	chinatown = inChinatown,
	meridian = inMeridian,
	roadside = function(x, z, _m)
		return inRoadside(x, z)
	end,
	suburbs = function(x, z, _m)
		return inSuburbs(x, z)
	end,
	highvale = inHighvale,
	-- Round its marks and sign on the quay.
	seaportfish = function(x, z, m)
		local S = Fishing.SEAPORT_SIGN
		return (x - S.x) ^ 2 + (z - S.z) ^ 2 <= (26 + m) ^ 2
	end,
	-- On the deck, or on the bridge beside it.
	fishing = function(x, z, m)
		local B = Landscape.BRIDGE
		return x >= FD_.x - FD_.out - 2 - m and x <= B.x + Landscape.ROAD_HALF + 5 + m and math.abs(z - FD_.z) <= FD_.len / 2 + 25 + m
	end,
	-- On the Storm Center's lot or its drive.
	stormcenter = function(x, z, m)
		return Landscape.stormLot(x, z) <= 4 + m
	end,
	-- On the island or its beach (out to the sand's edge in the water), not out at sea.
	mangokey = function(x, z, m)
		if not Island.inBox(x, z, m) then
			return false
		end
		local dx, dz = x - Island.X, z - Island.Z
		-- (Port Sol's pier too: the ferry lets you off out on it.)
		return math.sqrt(dx * dx + dz * dz) <= Island.shore(math.atan2(dz, dx)) + 30 + m or shared("IslandTown").onPier(x, z)
	end,
}
for id, t in campTests do
	TESTS[id] = t
end
-- On Cactus Junction's pad (out past the world's edge: the pad is the desert's).
TESTS.cactusjunction = function(x: number, z: number, m: number): boolean
	return math.max(math.abs(x), math.abs(z)) > Landscape.REACH and Desert.junction(x, z) <= m
end
-- The desert's places, in its own frame (shared/Desert): round their level pads, along the gorge
-- and the canyon, on the salt, by the mesas, out on the dunes.
local function inDesert(x: number, z: number): (boolean, number, number)
	if math.max(math.abs(x), math.abs(z)) <= Landscape.REACH then
		return false, 0, 0
	end
	local u, v = Desert.frame(x, z)
	return true, u, v
end
local function nearPad(id: string, reach: number): (number, number, number) -> boolean
	return function(x, z, m)
		local ok, u, v = inDesert(x, z)
		local P = Desert.PADS[id]
		return ok and math.sqrt((u - P.u) ^ 2 + (v - P.v) ^ 2) <= P.r + reach + m
	end
end
TESTS.gulchcity = nearPad("gulch", 30)
TESTS.luckystrike = nearPad("mine", 40)
TESTS.boneridge = nearPad("dig", 50)
-- (Hoodoo Valley: the spires' field round the sun dial, shared/DesertPlaces.HOODOO.)
TESTS.hoodoovalley = function(x, z, m)
	local ok, u, v = inDesert(x, z)
	return ok and ((u - 140) / (300 + m)) ^ 2 + ((v - 11400) / (170 + m)) ^ 2 <= 1
end
TESTS.coyotegorge = function(x, z, m)
	local ok, u, v = inDesert(x, z)
	if not ok then
		return false
	end
	local d, depth = Desert.gorge(u, v)
	return depth > 2 and d <= Desert.GORGE_FLOOR + Desert.GORGE_WALL + 20 + m
end
TESTS.rattlesnake = function(x, z, m)
	local ok, u, v = inDesert(x, z)
	if not ok then
		return false
	end
	local d, depth = Desert.canyon(u, v)
	return depth > 4 and d <= Desert.CANYON_FLOOR + Desert.CANYON_WALL + m
end
TESTS.saltflats = function(x, z, m)
	local ok, u, v = inDesert(x, z)
	local S = Desert.SALT
	return ok and ((u - S.u) / (S.ru + m)) ^ 2 + ((v - S.v) / (S.rv + m)) ^ 2 <= 1
end
TESTS.redrockmesas = function(x, z, m)
	local ok, u, v = inDesert(x, z)
	if not ok then
		return false
	end
	for _, M in Desert.MESAS do
		if M.name ~= "mine" and M.name ~= "bone" and math.sqrt((u - M.u) ^ 2 + (v - M.v) ^ 2) <= M.r + 60 + m then
			return true
		end
	end
	return false
end
TESTS.dunesea = function(x, z, m)
	local ok, _, v = inDesert(x, z)
	return ok and v >= Desert.DUNES_V - m and Desert.near(x, z, m)
end
-- Anywhere in the Sundown Badlands: down the canyon past the world's edge, or out on the desert.
TESTS.sundown = function(x: number, z: number, m: number): boolean
	return Desert.near(x, z, m)
end
-- Snowcrest Peaks' places (shared/Snowcrest): on the village's pad, out on the lake's ice, along
-- the pass's gorge, anywhere in the resort.
for id, key in { hollowmere = "lodge", steamvale = "steamvale", oldline = "oldline", rescuehut = "hut", snowcatdepot = "depot", halfway = "halfway", mounthalvard = "summit" } do
	local pad = Snowcrest.PADS[key]
	TESTS[id] = function(x: number, z: number, m: number): boolean
		if not Snowcrest.inside(x, z) then
			return false
		end
		local u, v = Snowcrest.frame(x, z)
		return math.abs(u - pad.u) <= pad.hu + m and math.abs(v - pad.v) <= pad.hv + m
	end
end
-- On Eagle Leap's hill, from the start gate to the run-out and its car lift.
TESTS.eagleleap = function(x: number, z: number, m: number): boolean
	if not Snowcrest.inside(x, z) then
		return false
	end
	local s, o = SnowLeap.lane(x, z)
	return s > -60 - m and s < SnowLeap.END + m and math.abs(o) < SnowLeap.LAND + 50 + m
end
-- On a ski run's groomed snow.
for id, key in { bunnyslope = "bunny", edelweissglide = "edelweiss", devilsdrop = "devil" } do
	TESTS[id] = function(x: number, z: number, m: number): boolean
		if not Snowcrest.inside(x, z) then
			return false
		end
		local past, _, on = SnowRuns.near(Snowcrest.frame(x, z))
		return past ~= nil and past <= m and on == key
	end
end
-- (Round the Coast to Coast's arch and its grid.)
TESTS.coastrace = function(x: number, z: number, m: number): boolean
	local A = Places.COAST
	local ox, oz = x - A.x, z - A.z
	return math.abs(ox * A.dx + oz * A.dz + 40) <= 75 + m and math.abs(oz * A.dx - ox * A.dz) <= 26 + m
end
TESTS.alpenglow = function(x: number, z: number, m: number): boolean
	return Snowcrest.inside(x, z) and Snowcrest.village(x, z) <= m
end
TESTS.glassmere = function(x: number, z: number, m: number): boolean
	if not Snowcrest.inside(x, z) then
		return false
	end
	local u, v = Snowcrest.frame(x, z)
	return Snowcrest.lake(x, z, u, v) > -m / Snowcrest.LAKE.rv
end
TESTS.whitepine = function(x: number, z: number, m: number): boolean
	if not Snowcrest.near(x, z, m) then
		return false
	end
	local u, v = Snowcrest.frame(x, z)
	return v < Snowcrest.V_TOP + 120 + m and math.abs(u) < Landscape.WHITEPINE_GORGE + 60 + m
end
TESTS.snowcrest = function(x: number, z: number, m: number): boolean
	return Snowcrest.near(x, z, m)
end
TESTS.craterrim = function(x: number, z: number, m: number): boolean
	local P, V = Island.EMBER_PARK, Island.VOLCANO
	local u, v = Island.parkLocal(x, z)
	if math.abs(u) <= P.wide / 2 + 16 + m and math.abs(v) <= P.len / 2 + m then
		return true
	end
	return math.sqrt((x - V.x) ^ 2 + (z - V.z) ^ 2) <= V.crater + m
end
TESTS.emeraldfalls = function(x: number, z: number, m: number): boolean
	local W = Island.FALLS
	local a, b = Island.fallsLocal(x, z)
	if math.sqrt(a * a + b * b) <= W.R + 8 + m then
		return true
	end
	return math.abs(a) <= 12 + m and b < 0 and b > -W.R - W.stream - m
end
TESTS.airstrip = function(x: number, z: number, m: number): boolean
	if Island.airstrip(x, z) <= 12 + m then
		return true
	end
	local J = shared("IslandSites").JETTY
	local u, v = Island.frameLocal(Island.AIRSTRIP_FRAME, x, z)
	return math.abs(u - J.u) <= 26 + m and v >= J.v0 - 14 - m and v <= J.v1 + 20 + m
end
TESTS.plantation = function(x: number, z: number, m: number): boolean
	return Island.plantation(x, z) <= 12 + m
end
TESTS.buggydunes = function(x: number, z: number, m: number): boolean
	return Island.inDunes(x, z, 4 + m)
end
TESTS.mangroves = function(x: number, z: number, m: number): boolean
	return Island.inMangroves(x, z, 4 + m)
end
TESTS.coralreef = function(x: number, z: number, m: number): boolean
	return Island.onReef(x, z, 10 + m)
end
TESTS.jungleruins = function(x: number, z: number, m: number): boolean
	local R = shared("IslandJungle").RUINS
	return math.sqrt((x - R.x) ^ 2 + (z - R.z) ^ 2) <= R.half + 10 + m
end
TESTS.treehouse = function(x: number, z: number, m: number): boolean
	local T = shared("IslandJungle").TREE
	return math.sqrt((x - T.x) ^ 2 + (z - T.z) ^ 2) <= 22 + m
end
TESTS.jungletrail = function(x: number, z: number, m: number): boolean
	return shared("IslandJungle").onTrail(x, z, 2 + m)
end
TESTS.mountember = function(x: number, z: number, m: number): boolean
	local V = Island.VOLCANO
	if math.sqrt((x - V.x) ^ 2 + (z - V.z) ^ 2) <= V.r * 0.8 + m then
		return true
	end
	return #Island.ember(x, z, Island.EMBER.half + 4 + m) > 0
end
for _, d in IslandSpots.LIST do
	local id = d.id
	TESTS[id] = function(x: number, z: number, m: number): boolean
		return IslandSpots.inside(id, x, z, m)
	end
end
for id, t in farmTests do
	TESTS[id] = t
end

local BY_ID: { [string]: Place } = {}
for _, p in Places.LIST do
	BY_ID[p.id] = p
end

function Places.get(id: string): Place?
	return BY_ID[id]
end

-- Is (x, z) in this place? margin: studs further out (a banner's "still here" test is looser than
-- its "just arrived" one, so driving along an edge doesn't flicker it).
function Places.inside(id: string, x: number, z: number, margin: number?): boolean
	local t = TESTS[id]
	return t ~= nil and t(x, z, margin or 0)
end

-- The place (x, z) is in, if any.
function Places.at(x: number, z: number, margin: number?): Place?
	for _, p in Places.LIST do
		if Places.inside(p.id, x, z, margin) then
			return p
		end
	end
	return nil
end

-- ---- Getting there (the Warp menu) ---------------------------------------------------------------

local CAMP_RUN = 40 -- studs short of a camp's pad that its Warp spot stands (on its track)

-- Where the Warp menu's Go! puts you, in your car facing the way in: { x, y (the road's top), z,
-- dx, dz }. The Raceway has its own (server/Raceway: a free pit-lane spot).
function Places.spot(id: string): { x: number, y: number, z: number, dx: number, dz: number }?
	if id == "motorrow" then
		-- On its road, in the lane by its car park, heading for the way in (the drive nearer the
		-- hub), 90 studs short of it.
		local H, d = MotorRow.HALF, MotorRow.lotDepth()
		local inX = MotorRow.DRIVES[if MotorRow.WALK_DIR < 0 then 1 else #MotorRow.DRIVES]
		local back = -H - d - 25 + 8 -- the road's middle is 25 past the car park's edge
		local x, z = MotorRow.worldXZ(inX + MotorRow.WALK_DIR * 90, back)
		local x2, z2 = MotorRow.worldXZ(inX + MotorRow.WALK_DIR * 80, back)
		return { x = x, y = -0.5, z = z, dx = (x2 - x) / 10, dz = (z2 - z) / 10 }
	elseif id == "dragway" then
		-- In lane 1 at the start of the staging lanes, under the arch, facing up the strip: drive
		-- on into the yellow box and stop.
		local x, z = Dragway.toWorld(Dragway.LANE, Dragway.STAGE.s0 + 4)
		local x2, z2 = Dragway.toWorld(Dragway.LANE, Dragway.STAGE.s0 + 14)
		return { x = x, y = Dragway.TOP, z = z, dx = (x2 - x) / 10, dz = (z2 - z) / 10 }
	elseif id == "derby" then
		-- On the drive in from the ring road, facing the pits: drive on onto the glowing pad.
		return Derby.warpSpot()
	elseif id == "sparkplug" then
		-- On the apron, facing the middle bay: drive on onto its lift.
		return Sparkplug.warpSpot()
	elseif id == "tracklab" then
		-- On the paddock in front of its forecourt, nose to the door: park and walk in.
		return TrackLab.arrive()
	elseif id == "hubcircuit" then
		-- On its way in off the ring road, short of the arch, facing in: drive on under it onto
		-- the main straight behind the grid.
		local W = HubCircuit.WAY
		return { x = W.x + 6, y = HubCircuit.TOP, z = HubCircuit.ARCH_Z - 34, dx = 0, dz = 1 }
	elseif id == "meridian" then
		-- On the highway just short of the first street, in the right-hand lane, heading in.
		local v = Metro.V0 - 90
		local u = -8 -- the right of the way in (u runs left to right across it, looking out of the city)
		local x, z = Metro.toWorld(u, v)
		local x2, z2 = Metro.toWorld(u, v + 10)
		return { x = x, y = Metro.highwayY(v), z = z, dx = (x2 - x) / 10, dz = (z2 - z) / 10 }
	elseif id == "stuntpark" then
		-- (Daily/Weekly Goals' stunt goal: Go puts you here.) On the pad at the hub's corner, at the
		-- head of the Kicker's lane (z = 240), facing down it: straight on under the arch and up the ramp.
		local S = shared("StuntPark")
		return { x = S.CX + S.HALF - 20, y = S.TOP, z = 240, dx = -1, dz = 0 }
	elseif id == "soccer" then
		-- (The Car Soccer goal.) On the drive in off the hub's +x road, heading into the car park
		-- and the pitch's gates.
		local F = shared("SoccerField")
		local d = F.DRIVE
		return { x = d.x, y = F.PARK.top, z = (d.z0 + d.z1) / 2, dx = 0, dz = -1 }
	elseif id == "trial" or id == "streetrace" then
		-- (The time trial goal, and the Warp menu's row.) On Park Street 30 studs short of the
		-- street race's start box, in the right-hand lane, facing the start arch: drive on into the
		-- box and stop.
		local T = shared("TrialRoutes")
		local route = T.LIST[1]
		if route then
			local g = T.start(route)
			local back = T.BOX_BACK + 30
			return { x = g.x - g.dx * back - g.dz * 7, y = route.y, z = g.z - g.dz * back + g.dx * 7, dx = g.dx, dz = g.dz }
		end
	elseif id == "seaport" then
		-- On the avenue up its west side, short of its first crossing, right-hand lane, heading in
		-- toward the harbour.
		local U, V = Metro.U_LINES, Metro.V_LINES
		local u, v = U[SP[1] + 1] - 8, V[SP[3]] - 60
		local x, z = Metro.toWorld(u, v)
		local x2, z2 = Metro.toWorld(u, v + 10)
		return { x = x, y = Metro.Y, z = z, dx = (x2 - x) / 10, dz = (z2 - z) / 10 }
	elseif id == "financial" then
		-- On the avenue up its west side's middle (clear of the Raceway and the Half Mile's
		-- boulevard), short of its first crossing, right-hand lane, heading in among the towers.
		local U, V = Metro.U_LINES, Metro.V_LINES
		local u, v = U[FD[1] + 1] - 8, V[FD[3]] - 60
		local x, z = Metro.toWorld(u, v)
		local x2, z2 = Metro.toWorld(u, v + 10)
		return { x = x, y = Metro.Y, z = z, dx = (x2 - x) / 10, dz = (z2 - z) / 10 }
	elseif id == "arena" then
		-- On Velora Ave in front of its plaza, right-hand lane, heading along it.
		return Arena.spot()
	elseif id == "chinatown" then
		-- On the street through its east gate (between rows 5 and 6), past the crossing outside it,
		-- right-hand lane, heading in under the gate.
		local U, V = Metro.U_LINES, Metro.V_LINES
		local u, v = U[CT[2] + 1] + 60, V[CT[3] + 2] - 8
		local x, z = Metro.toWorld(u, v)
		local x2, z2 = Metro.toWorld(u - 10, v)
		return { x = x, y = Metro.Y, z = z, dx = (x2 - x) / 10, dz = (z2 - z) / 10 }
	elseif id == "hideout" then
		-- On the street behind the Reserve (Hill Street), in the lane by the bank's yard, 70 studs
		-- short of The Hideout's roll-up door, heading for it (the garage on the right).
		local GD = Reserve.GARAGE_DOOR
		local a, l = (GD.a0 + GD.a1) / 2 + 70, -Reserve.LOT - 20
		local x, z = Reserve.toWorld(a, l)
		local x2, z2 = Reserve.toWorld(a - 10, l)
		return { x = x, y = Metro.Y, z = z, dx = (x2 - x) / 10, dz = (z2 - z) / 10 }
	elseif id == "crewrow" then
		-- On the street before its first three doors, in the lane beside them, heading along them.
		local x, z = CrewRow.toWorld(100, 182)
		local x2, z2 = CrewRow.toWorld(90, 182)
		return { x = x, y = CrewRow.STREET_Y, z = z, dx = (x2 - x) / 10, dz = (z2 - z) / 10 }
	elseif id == "motormuseum" then
		-- On the front street, in the lane by the forecourt, 70 studs short of the red carpet, heading
		-- for it (the museum on the right).
		local x, z = MotorMuseum.toWorld(70, 182)
		local x2, z2 = MotorMuseum.toWorld(60, 182)
		return { x = x, y = Metro.Y, z = z, dx = (x2 - x) / 10, dz = (z2 - z) / 10 }
	elseif id == "taxi" then
		-- On the street outside Sal's Cabs, in the lane by the rank, 70 studs short of its kerb
		-- spot, heading for it (the rank on the right).
		local r = shared("Jobs").ranks()[1]
		if r then
			local ox, oz = math.sin(r.yaw), math.cos(r.yaw)
			local dx, dz = -oz, ox
			return { x = r.cx - dx * 70, y = r.cy, z = r.cz - dz * 70, dx = dx, dz = dz }
		end
	elseif id == "parcel" then
		-- On the avenue outside Velora Parcel Co., 70 studs short of its kerb spot, heading for it
		-- (the depot on the right).
		local d = shared("Courier").depots()[1]
		if d then
			local ox, oz = math.sin(d.yaw), math.cos(d.yaw)
			local dx, dz = -oz, ox
			return { x = d.cx - dx * 70, y = d.cy, z = d.cz - dz * 70, dx = dx, dz = dz }
		end
	elseif id == "mangokey" then
		-- On Port Sol's pier, where the ferry lets you off, facing the town (shared/Ferry).
		local a = shared("Ferry").islandArrive()
		return { x = a.x, y = a.y, z = a.z, dx = a.dx, dz = a.dz }
	elseif id == "mountember" then
		-- In the car park at the road's top (out of the lava's way), facing the road down and the Lava
		-- Run's start gate on it (shared/Eruption).
		local E, P = shared("Eruption"), Island.EMBER_PARK
		local x, _, z = E.at(-66)
		local dx, dz = x - P.x, z - P.z
		local m = math.sqrt(dx * dx + dz * dz)
		return { x = P.x, y = P.y, z = P.z, dx = dx / m, dz = dz / m }
	elseif id == "sundown" then
		-- On the Sundown Gap's road out of the canyon, 60 studs short of Cactus Junction's arch,
		-- right-hand lane, heading in (the desert's +v).
		local x, z = Desert.toWorld(-7, shared("DesertTown").ARCH_V - 60)
		local R2 = math.sqrt(0.5)
		return { x = x, y = Desert.sample(x, z).h, z = z, dx = R2, dz = R2 }
	elseif id == "coastrace" then
		-- On the lake road behind the grid, right-hand lane, heading for the arch.
		local A = Places.COAST
		return { x = A.x - A.dx * 104 - A.dz * 3.5, y = A.y, z = A.z - A.dz * 104 + A.dx * 3.5, dx = A.dx, dz = A.dz }
	elseif id == "snowcrest" then
		-- On Whitepine Pass, 60 studs short of Alpenglow Village's arch, right-hand lane, heading in.
		local road = Landscape.WHITEPINE_ROAD
		local ax, az = shared("SnowTown").archAt()
		local best, bestD = #road, math.huge
		for i, q in road do
			local d = (q[1] - ax) ^ 2 + (q[2] - az) ^ 2
			if d < bestD then
				best, bestD = i, d
			end
		end
		local i = math.max(2, best - 6)
		local p, n = road[i], road[i + 1]
		local dx, dz = n[1] - p[1], n[2] - p[2]
		local l = math.sqrt(dx * dx + dz * dz)
		dx, dz = dx / l, dz / l
		-- (Right of the way you face: -dz, dx.)
		local x, z = p[1] - dz * 7, p[2] + dx * 7
		return { x = x, y = p[3], z = z, dx = dx, dz = dz }
	elseif id == "seaportfish" then
		-- The Seaport's own way in: the quay is a short walk west of its avenue.
		return Places.spot("seaport")
	elseif id == "fishing" then
		-- On the bridge, in the lane by the deck, 80 studs short of it, heading for it.
		return { x = Landscape.BRIDGE.x - 7, y = FD_.top, z = FD_.z - 80, dx = 0, dz = 1 }
	elseif id == "stormcenter" then
		-- On the Farm Loop, in the lane by the Storm Center, 90 studs short of its drive, heading
		-- for it (the lot on the right).
		local C = Storms.CENTER
		local x, z = C.roadX - C.ax * 90 - C.az * 7, C.roadZ - C.az * 90 + C.ax * 7
		local _, top = Landscape.road(x, z)
		return { x = x, y = top or Landscape.sample(x, z).h, z = z, dx = C.ax, dz = C.az }
	elseif id == "highvale" then
		-- On the avenue in from the Farm Loop (x = the grid's inner line), just short of the first
		-- crossing, right-hand lane, heading in (-z).
		local inner = hv[1]
		return { x = inner + 7, y = Landscape.CITY_Y, z = inner + 70, dx = 0, dz = -1 }
	elseif string.sub(id, 1, 5) == "camp_" then
		-- The cliff camps (their map pins): on the camp's dirt track, CAMP_RUN short of its pad,
		-- facing the camp. Read from Landscape.CAMPS, so a camp that moves takes its spot along.
		local kind = string.sub(id, 6)
		for _, c in Landscape.CAMPS do
			local t = c.track
			if c.kind == kind and t then
				local tx, tz = t[3] - t[1], t[4] - t[2]
				local len = math.sqrt(tx * tx + tz * tz)
				if len < 1 then
					break
				end
				local dx, dz = tx / len, tz / len
				local back = math.min(CAMP_RUN, len)
				local x, z = t[3] - dx * back, t[4] - dz * back
				return { x = x, y = Landscape.sample(x, z).h, z = z, dx = dx, dz = dz }
			end
		end
	end
	return nil
end

-- ---- Secrets -------------------------------------------------------------------------------------

-- Hints only: no pin, no row, no sign. The banner says "SECRET FOUND" when its own thread's code
-- calls client/PlaceBanner.show(..., true) as someone gets in.
Places.RUMOURS = {
	{ id = "sewer", icon = "🐀", text = "Locals swear something lives in the drains under Velora's city square" },
	{ id = "icecave", icon = "🧊", text = "Drivers swear a waterfall at the top of the mountain pass never thaws" },
	{ id = "skyframe", icon = "🏗️", text = "Dockers say a crane by the Seaport still has its cab light on" },
	{ id = "rooftop", icon = "🏙", text = "Couriers say a fire escape by Velora's tallest tower keeps going up" },
	-- (The Old Velora Road out of the ring road's -x/-z corner, under the mountains to Highvale:
	-- shared/Landscape.OLD_ROAD, shared/OldRoad.)
	{ id = "tunnel", icon = "🚇", text = "Truckers say the ring road's dead end by the city towers once hosted midnight races" },
	{ id = "funland", icon = "🎡", text = "Campers in the southern pine hills hear an old fairground organ playing at night" },
	{ id = "cove", icon = "🏴‍☠️", text = "Fishermen on the lake bridge see a lantern at night in an old wreck's crow's nest" },
	-- (The Velora Museum in the old town, shared/Museum: its famous painting is missing.)
	{ id = "museum", icon = "🖼️", text = "The old town museum's famous painting vanished, and its lights come on after dark" },
	-- (The Phantom of the Highway, shared/Phantom: a pale car on the Highvale highway at night.)
	{ id = "phantom", icon = "👻", text = "Late-night drivers swear a pale car races past them on the Highvale highway" },
	-- (The Breakaway, shared/Breakaway: always out somewhere; the map marks where it was last seen.)
	{ id = "breakaway", icon = "🔗", text = "A red car with no driver snapped its tow chain, and nobody has ever caught it" },
	-- (Bunker 9 under Gull Island, shared/Bunker: its masts read out codes at their hours.)
	{ id = "bunker", icon = "📻", text = "Hikers hear numbers read out over the old radio masts on the hills" },
	-- (Gus's pipes behind the vent in the sewer maze's far corner, shared/GusPipes.)
	{ id = "gus", icon = "🔧", text = "Water Works men say a warm draft blows from a vent at the sewer maze's far corner" },
	-- (Mango Key's Temple of the Sun, shared/IslandTemple: Old Kimo on Port Sol's pier starts it.)
	{ id = "temple", icon = "☀️", text = "An old fisherman on Port Sol's pier mumbles about a temple in the volcano" },
	-- (Grimsworth Manor on its hill in the west, shared/Mansion: Old Mortimer at the gates starts it.)
	{ id = "manor", icon = "🕯️", text = "Country folk say a candle burns at midnight in the old manor on the western hills" },
	-- (Sandglass City under the Dune Sea, shared/Sandglass: Dusty Mae at the Rusty Spur starts it.)
	{ id = "sandglass", icon = "⏳", text = "A prospector at the Rusty Spur talks of a city that sank in a single night" },
	-- (Hollowmere Lodge's Comet Vault, shared/Vale: Old Bertil at the front desk starts it.)
	{ id = "cometvault", icon = "☄️", text = "The old clock in Hollowmere Lodge is missing five pins, and one wing is chained shut" },
	-- (Halloran's Lab in the south cliffs, shared/CliffLab: tail the slate truck after dark.)
	{ id = "clifflab", icon = "🚚", text = "A slate-grey truck goes down the southern farm road at night, straight into the cliffs" },
	-- (The Lost Valley's Temple of the Stone Serpent, shared/LostValley and Serpent: behind the Vine Gate.)
	{ id = "stoneserpent", icon = "🐍", text = "Farmers say warm mist and parrots come over the south-west cliffs" },
}
-- (The Ember Forge under Mount Ember, shared/Forge: its rock splits once you've outrun the lava.)
if shared("Forge").OPEN then
	table.insert(Places.RUMOURS, { id = "emberforge", icon = "🌋", text = "Hammering has been heard inside Mount Ember when the lava runs" })
end
-- (Velora in 1955, shared/Past: Nana June by the empty base in Old Town starts it.)
if shared("Past").OPEN then
	table.insert(Places.RUMOURS, { id = "past55", icon = "🕰️", text = "Someone scratched the name off an empty statue base in Velora's old town" })
end
-- (Fathom, on the sea floor, shared/Fathom: the toll machine by the Seaport's shuttered tunnel.)
if shared("Fathom").OPEN then
	table.insert(Places.RUMOURS, { id = "fathom", icon = "🐠", text = "Dockers hear dance music coming up through the Seaport's harbour floor" })
end
-- (Blackgull Prison out at sea, shared/Blackgull: the chained gate behind the north farms.)
if shared("Blackgull").OPEN then
	table.insert(Places.RUMOURS, { id = "blackgull", icon = "🔦", text = "Ironcrag's rangers hear a foghorn behind their cliffs, where no map shows any sea" })
end

-- (Canary Deep, the abandoned mine, shared/Mine: the boards at the Old Granite Quarry.)
if shared("Mine").OPEN then
	table.insert(Places.RUMOURS, { id = "canarydeep", icon = "🐤", text = "Something still sings behind the boards at the old quarry" })
end

-- (Night at the Velora Motor Museum, shared/MotorNight: be inside when Marge locks up.)
if MotorMuseum.NIGHT_OPEN then
	table.insert(Places.RUMOURS, { id = "nightmuseum", icon = "🌙", text = "The cars in the Velora Motor Museum are never parked quite the same way in the morning" })
end

-- ---- Secrets you've found (Warp menu) -----------------------------------------------------------
-- Once a player has been inside a secret (server/Prefs.watchFound, Places.entered), the Warp menu
-- offers a way back to its entrance, on foot (Kegan, 2026-12-14: "when they find the sewers and
-- enter it, or the ice cave and enter it they can teleport back to it"). Hidden until then.
Places.SECRETS = {
	{ id = "sewer", name = "Under Velora", sub = "The drain in Velora Square", icon = "🐀" },
	{ id = "icecave", name = "Frostfall Cavern", sub = "The frozen falls on the Mountain Pass", icon = "🧊" },
	{ id = "skyframe", name = "The Skyframe", sub = "The half-built tower by the Seaport", icon = "🏗️" },
	{ id = "rooftop", name = "The Rooftop Run", sub = "A fire escape in downtown Velora", icon = "🏙" },
	{ id = "tunnel", name = "Hollow Peak Tunnel", sub = "The old road under the mountains to Highvale", icon = "🚇" },
	{ id = "funland", name = "Hollow Pines Funland", sub = "The old fairground in the southern pines", icon = "🎡" },
	{ id = "cove", name = "Shipwreck Cove", sub = "The Saltwind's beach on the lake's east shore", icon = "🏴‍☠️" },
	{ id = "museum", name = "The Midnight Museum", sub = "The Velora Museum's plaza in the old town", icon = "🖼️" },
	{ id = "bunker", name = "Bunker 9", sub = "The boathouse on Gull Island, out in the lake", icon = "📻" },
	{ id = "temple", name = "Temple of the Sun", sub = "The Sun Altar on Mount Ember's rim", icon = "☀️" },
	{ id = "manor", name = "Grimsworth Manor", sub = "The chained gates on the western hills", icon = "🕯️" },
	{ id = "sandglass", name = "Sandglass City", sub = "Under the desert's Dune Sea", icon = "⏳" },
	{ id = "cometvault", name = "The Comet Vault", sub = "The east wing of Hollowmere Lodge", icon = "☄️" },
	{ id = "clifflab", name = "Halloran's Lab", sub = "The rock at the end of the worn track", icon = "🧲" },
	{ id = "stoneserpent", name = "Temple of the Stone Serpent", sub = "Pilar's Camp in the Lost Valley", icon = "🐍" },
	-- (Opens with the Catacombs conquered: server/Depths pins it. deep: far underground, so the
	-- client takes you there, client/Catacombs' move.)
	{ id = "depths", name = "The Endless Depths", sub = "The seal in the Hell Gate's vault", icon = "🔥", deep = true },
}
if shared("Past").OPEN then
	table.insert(Places.SECRETS, { id = "past55", name = "Velora, 1955", sub = "Route 55, behind the city's back yards", icon = "🕰️" })
end
if shared("Fathom").OPEN then
	table.insert(Places.SECRETS, { id = "fathom", name = "Fathom", sub = "The road tunnel in the Seaport's harbour", icon = "🐠" })
end
if shared("Blackgull").OPEN then
	table.insert(Places.SECRETS, { id = "blackgull", name = "Blackgull Prison", sub = "The landing behind Ironcrag's cliffs", icon = "🔦" })
end
if shared("Mine").OPEN then
	table.insert(Places.SECRETS, { id = "canarydeep", name = "Canary Deep", sub = "The boards at the Old Granite Quarry", icon = "🐤", plain = true })
end
if shared("Forge").OPEN then
	table.insert(Places.SECRETS, { id = "emberforge", name = "The Ember Forge", sub = "The lowest lava tube on Mount Ember", icon = "🌋" })
end
if MotorMuseum.NIGHT_OPEN then
	-- (Found once the night's begun for them: server/MotorNight says so.)
	table.insert(Places.SECRETS, { id = "nightmuseum", name = "Night at the Museum", sub = "The Motor Museum's side door, after dark", icon = "🌙" })
end

-- Everything a player can find: the cities (by driving in) and the secrets (by getting inside).
Places.FINDABLE = { meridian = true, chinatown = true, financial = true, seaport = true, highvale = true, sewer = true, icecave = true, rooftop = true, skyframe = true, funland = true, tunnel = true, cove = true, museum = true, bunker = true, mangokey = true, depths = true, temple = true, sundown = true, mountember = true, manor = true, snowcrest = true, sandglass = true, cometvault = true, stoneserpent = true, clifflab = true, past55 = shared("Past").OPEN or nil, fathom = shared("Fathom").OPEN or nil, emberforge = shared("Forge").OPEN or nil, blackgull = shared("Blackgull").OPEN or nil, canarydeep = shared("Mine").OPEN or nil, nightmuseum = MotorMuseum.NIGHT_OPEN or nil }

-- Whether (x, y, z) is inside findable place `id` (the cities by ground, the secrets underground).
function Places.entered(id: string, x: number, y: number, z: number): boolean
	if id == "sewer" then
		return shared("Sewer").inside(x, y, z)
	elseif id == "icecave" then
		return shared("IceCave").inside(x, y, z)
	elseif id == "skyframe" then
		return shared("Skyframe").inside(x, y, z)
	elseif id == "rooftop" then
		-- (Up the fire escape onto the run itself, not just by the dumpster in the alley.)
		local si = shared("SkyRun").onRun(x, y, z)
		return si ~= nil and si >= 3
	elseif id == "tunnel" then
		-- (Well inside the Hollow Peak Tunnel, past its portals.)
		return Places.inTunnel(x, y, z)
	elseif id == "funland" then
		return shared("ThemePark").inside(x, z)
	elseif id == "museum" then
		-- (Found once you're in its heist wing, past the night guard's door.)
		return shared("Museum").inWing(x, y, z)
	elseif id == "bunker" then
		-- (Found once you're down the hatch, in the bunker itself.)
		return shared("Bunker").inside(x, y, z)
	elseif id == "depths" then
		return shared("Depths").inside(x, y, z)
	elseif id == "temple" then
		-- (Found once you're down the Sun Door, in the Ember Shaft or the Sun Vault.)
		local T = shared("IslandTemple")
		return T.inShaft(x, y, z) or T.inVault(x, y, z)
	elseif id == "sandglass" then
		return shared("SandglassCity").inside(x, y, z)
	elseif id == "past55" then
		return shared("Past").near(x, z)
	elseif id == "fathom" then
		return shared("Fathom").near(x, z)
	elseif id == "blackgull" then
		-- (Found once you set out along the low tide road, not from the landing.)
		local Gull = shared("Blackgull")
		return Gull.OPEN and ((z < Gull.LANDING.z - 60 and Gull.near(x, z)) or (y < -80 and Gull.onIsland(x, z)))
	elseif id == "canarydeep" then
		-- (Found once you're through the boards and down in the mine, not from the quarry.)
		return shared("Mine").OPEN and shared("Mine").where(x, y, z) ~= nil
	elseif id == "nightmuseum" then
		-- (By day it's anyone's: server/MotorNight marks it, once they've been shut in.)
		return false
	elseif id == "manor" then
		-- (Found once you're inside the house, its cellar or its garage, not from the grounds.)
		return shared("MansionRooms").indoors(x, y, z)
	elseif id == "cometvault" then
		-- (Found once you're past the east wing's doors; Steamvale's cave is open to anyone.)
		local at = if y > 66 then nil else shared("ValeCaves").where(x, y, z)
		return at ~= nil and at ~= "steam"
	elseif id == "clifflab" then
		-- (Found once the rock has let you in, not from the track outside.)
		return shared("CliffLab").inside(x, y, z)
	elseif id == "emberforge" then
		return shared("ForgeRooms").where(x, y, z) ~= nil
	elseif id == "stoneserpent" then
		-- (Found once you're through the serpent's mouth, not from the valley.)
		return shared("SerpentRooms").where(x, y, z) ~= nil
	elseif id == "cove" then
		-- (Found once you're on the wreck or down in the grotto, not from the beach.)
		local Cove = shared("Cove")
		return Cove.inGrotto(x, y, z) or Cove.onWreck(x, y, z)
	end
	return Places.FINDABLE[id] == true and Places.inside(id, x, z)
end

-- Whether (x, y, z) is below ground: the sewer maze and Rat Joe's arena, the Catacombs under them,
-- Frostfall Cavern, Bunker 9, the cove's grotto, the Hollow Peak Tunnel, or anywhere under
-- Velora's streets. The city arrival banners stay quiet down there (Kegan, 2026-12-21: city names
-- only above ground, whatever border you cross underneath).
function Places.underground(x: number, y: number, z: number): boolean
	if y < Metro.Y - 10 and Places.inside("meridian", x, z) then
		return true
	end
	return shared("Sewer").inside(x, y, z)
		or shared("Catacombs").inside(x, y, z)
		or shared("Depths").inside(x, y, z)
		or shared("IceCave").inside(x, y, z)
		or shared("Bunker").inside(x, y, z)
		or shared("Cove").inGrotto(x, y, z)
		or shared("IslandTemple").inside(x, y, z)
		or shared("SandglassCity").inside(x, y, z)
		or shared("Sandglass").inDeep(x, y, z)
		or shared("ValeCaves").inside(x, y, z)
		or shared("CliffLab").inside(x, y, z)
		or shared("SerpentRooms").where(x, y, z) ~= nil
		or shared("ForgeRooms").where(x, y, z) ~= nil
		or shared("StationRooms").where(x, y, z) ~= nil
		or (y < -60 and shared("Blackgull").OPEN and shared("PrisonDeep").where(x, y, z) ~= nil)
		or (shared("Mine").OPEN and shared("Mine").where(x, y, z) ~= nil)
		or Landscape.inTunnel(x, y, z)
end

-- Whether (x, y, z) is well inside the Hollow Peak Tunnel (its banner and "found": past the
-- portals' headwalls, not just at the mouth).
function Places.inTunnel(x: number, y: number, z: number): boolean
	local s = Landscape.tunnelFrame(x, z)
	return s > 25 and s < Landscape.TUNNEL.len - 25 and Landscape.inTunnel(x, y, z)
end

-- Where the Warp menu puts you by a secret's entrance, on foot, facing it: { x, y (feet), z, lx, lz
-- (a point to face) }. The Hollow Peak Tunnel's (a road) puts you in your car instead: drive = 1,
-- dx, dz its way.
function Places.secretSpot(id: string): { [string]: number }?
	if id == "sewer" then
		local Sewer = shared("Sewer")
		-- On the square's lawn, a few steps from the grate (E there climbs down).
		local x, z = Metro.toWorld(Sewer.GRATE_U - 8, Sewer.GRATE_V)
		return { x = x, y = Sewer.LAWN_Y, z = z, lx = Sewer.GRATE.x, lz = Sewer.GRATE.z }
	elseif id == "icecave" then
		local e = shared("IceCave").ENTRANCE
		-- On the snow in front of the frozen falls, facing them (they face the road, +z).
		local z = e.z + 16
		return { x = e.x, y = Landscape.sample(e.x, z).h, z = z, lx = e.x, lz = e.z }
	elseif id == "skyframe" then
		return shared("Skyframe").warpSpot()
	elseif id == "rooftop" then
		-- In the alley, a few steps from the dumpster under the fire escape, facing it.
		local w = shared("SkyRun").stands() and shared("SkyRun").WARP
		return { x = w.x, y = w.y, z = w.z, lx = w.lx, lz = w.lz }
	elseif id == "tunnel" then
		-- On the old road, short of the west portal, facing it.
		local spot = shared("OldRoad").spot()
		return { x = spot.x, y = spot.y, z = spot.z, lx = spot.x + spot.dx * 20, lz = spot.z + spot.dz * 20, drive = 1, dx = spot.dx, dz = spot.dz }
	elseif id == "funland" then
		-- On the dirt track just outside the chained gate, facing it.
		local s = shared("ThemePark").GATE_SPOT
		return { x = s.x, y = s.y, z = s.z, lx = s.lx, lz = s.lz }
	elseif id == "bunker" then
		-- On Gull Island, by the boathouse's door, facing it.
		return shared("Bunker").warpSpot()
	elseif id == "depths" then
		-- In the Hell Gate's vault, a few steps from the seal, facing it.
		local D = shared("Depths")
		return { x = D.VAULT_BACK.x, y = D.SEAL.y, z = D.VAULT_BACK.z, lx = D.SEAL.x, lz = D.SEAL.z, deep = 1 }
	elseif id == "museum" then
		-- On the plaza, by the fountain, facing the museum's steps.
		local M = shared("Museum")
		local s = M.spot(18, 128, M.PLAZA)
		local lx, lz = M.toWorld(6, 116)
		return { x = s.x, y = s.y, z = s.z, lx = lx, lz = lz }
	elseif id == "temple" then
		-- On Mount Ember's rim in front of the Sun Altar, facing it.
		local T = shared("IslandTemple")
		local o = T.RIM_OUT
		return { x = o.x, y = o.y - 3, z = o.z, lx = T.ALTAR.x, lz = T.ALTAR.z }
	elseif id == "sandglass" then
		-- On the Dune Sea in front of the gate (it stays uncovered once you've been in), facing it.
		local S = shared("Sandglass")
		return { x = S.GATE_OUT.x, y = S.GATE_OUT.y, z = S.GATE_OUT.z, lx = S.GATE.x, lz = S.GATE.z }
	elseif id == "fathom" then
		-- In the harbour yard in front of the tunnel's shutter, facing it.
		local G = shared("FathomGate")
		local x, z = G.toWorld(0, -20)
		local lx, lz = G.toWorld(0, 0)
		return { x = x, y = G.Y, z = z, lx = lx, lz = lz }
	elseif id == "past55" then
		-- On Route 55 just through the broken fence, in your car, the straight ahead.
		local R = shared("Route55")
		local u, v = R.point(R.HOUSE_WALL + 30)
		local u2, v2 = R.point(R.HOUSE_WALL + 40)
		local x, z = Metro.toWorld(u, v)
		local x2, z2 = Metro.toWorld(u2, v2)
		local d = math.sqrt((x2 - x) ^ 2 + (z2 - z) ^ 2)
		local dx, dz = (x2 - x) / d, (z2 - z) / d
		return { x = x, y = R.Y, z = z, lx = x + dx * 20, lz = z + dz * 20, drive = 1, dx = dx, dz = dz }
	elseif id == "blackgull" then
		-- On the landing, by the tide clock, facing the island.
		local L = shared("Blackgull").LANDING
		return { x = L.x, y = shared("Blackgull").LAND_Y, z = L.z, lx = L.x, lz = L.z - 20 }
	elseif id == "canarydeep" then
		-- In the quarry, beside the rails, facing the boards.
		local M = shared("Mine")
		local x, _, z = M.camp(9, 0, 43)
		local lx, _, lz = M.camp(M.MOUTH.u, 0, M.MOUTH.v)
		return { x = x, y = M.CAMP.y, z = z, lx = lx, lz = lz }
	elseif id == "nightmuseum" then
		-- On the forecourt, by Marge's side door, facing it.
		local q = shared("MotorNight").DOOR
		local x, z = MotorMuseum.toWorld(q.a - 8, q.l)
		local lx, lz = MotorMuseum.toWorld(q.a + 8, q.l)
		return { x = x, y = MotorMuseum.worldY(MotorMuseum.PLAZA), z = z, lx = lx, lz = lz }
	elseif id == "manor" then
		-- Outside the chained gates, by Old Mortimer, facing the house.
		local g = shared("Mansion").GATE_SPOT
		return { x = g.x, y = g.y, z = g.z, lx = g.lx, lz = g.lz }
	elseif id == "cometvault" then
		-- On the snow before the east wing's doors, facing them.
		local V = shared("ValePlaces")
		local o, d = V.EAST_OUT, V.EAST_DOOR
		return { x = o.x, y = o.y - 3.2, z = o.z, lx = d.x, lz = d.z }
	elseif id == "clifflab" then
		-- On the track in front of the rock, facing it.
		local L = shared("CliffLab")
		return { x = L.SPOT.x, y = L.SPOT.y, z = L.SPOT.z, lx = L.SPOT.x, lz = L.SPOT.z + 20 }
	elseif id == "emberforge" then
		-- On Mount Ember's road, facing its door.
		return shared("ForgePlaces").warpSpot()
	elseif id == "stoneserpent" then
		-- At Pilar's Camp, a few steps from Pilar, facing them.
		return shared("ValleyPlaces").warpSpot()
	elseif id == "cove" then
		-- On the beach by the wreck's warning sign, facing the bow.
		local s = shared("Cove").BEACH_SPOT
		return { x = s.x, y = s.y, z = s.z, lx = s.lx, lz = s.lz }
	end
	return nil
end

-- ---- The map (Warp menu) -------------------------------------------------------------------------

-- The map is turned so Velora is to the right: "right" is the world's (-1, -1) diagonal (the
-- highway's way out of Highvale), "up" a quarter turn anticlockwise from it.
-- mapXY(x, z) -> across (right +), up (up +), in studs.
local R2 = math.sqrt(0.5)
local RIGHTX, RIGHTZ = -R2, -R2
local UPX, UPZ = RIGHTZ, -RIGHTX
function Places.mapXY(x: number, z: number): (number, number)
	return x * RIGHTX + z * RIGHTZ, x * UPX + z * UPZ
end

-- ---- The routes (road signs) ---------------------------------------------------------------------

-- Every place you drive to goes out along one of the four roads in from the ring road, round the
-- Farm Loop, then in at its own way off it. { id, name, icon, entry = { x, z } (where its way in
-- leaves the Farm Loop), out = { dx, dz } (the way that road leaves it), via = "highvale" (reached
-- through Highvale's streets and the highway) }
-- A camp's route (camp = true) also names road: the road in from the ring road (ROADS[2..5])
-- whose gorge meets the Farm Loop nearest its track, so only that road's signs carry it.
function Places.routes(): { { id: string, name: string, icon: string, entry: { number }, out: { number }, via: string?, camp: boolean?, road: number?, far: boolean? } }
	local loop = Landscape.ROADS[Landscape.FARM_ROAD]
	-- Highvale's way in: its avenue off the Farm Loop along x = the inner line (the loop's point
	-- nearest it, on the city's side).
	local inner = hv[1]
	local best, bestD = loop[1], math.huge
	for _, q in loop do
		if q[2] < 0 and math.abs(q[1] - inner) < bestD then
			best, bestD = q, math.abs(q[1] - inner)
		end
	end
	local hvEntry = { best[1], best[2] }
	local function unit(x: number, z: number): { number }
		local l = math.max(1e-6, math.sqrt(x * x + z * z))
		return { x / l, z / l }
	end
	-- The avenue runs from there to the grid's first crossing (inner, inner).
	local hvOut = unit(inner - best[1], inner - best[2])
	local out = {
		{ id = "highvale", name = "Downtown Highvale", icon = "🏬", entry = hvEntry, out = hvOut },
		{ id = "meridian", name = "Velora City", icon = "🏙️", entry = hvEntry, out = hvOut, via = "highvale" },
	}
	-- The Raceway: in Velora once it's moved downtown, else its own road off the Farm Loop.
	local sx, sz = Raceway.WORLD_START.x, Raceway.WORLD_START.z
	if inMeridian(sx, sz, 400) then
		table.insert(out, { id = "raceway", name = Raceway.NAME, icon = "🏁", entry = hvEntry, out = hvOut, via = "highvale" })
	elseif Raceway.ROAD_IN and Raceway.ROAD_IN[1] then
		local r = Raceway.ROAD_IN[1]
		-- The Farm Loop's point nearest its road's start.
		local e, ed = loop[1], math.huge
		for _, q in loop do
			local d = (q[1] - r[1]) ^ 2 + (q[2] - r[2]) ^ 2
			if d < ed then
				e, ed = q, d
			end
		end
		local r2 = Raceway.ROAD_IN[2] or r
		table.insert(out, { id = "raceway", name = Raceway.NAME, icon = "🏁", entry = { e[1], e[2] }, out = unit(r2[1] - e[1], r2[2] - e[2]) })
	end
	-- The Sundown Badlands: down the Sundown Gap's canyon road, off the Farm Loop's south-east
	-- corner (Landscape.SUNDOWN_ROAD's start), straight out along the diagonal.
	do
		local g = Landscape.SUNDOWN_ROAD
		-- (far: only on the Farm Loop's signs for its own turn; the signs further back are full.)
		table.insert(out, { id = "sundown", name = "Sundown Badlands", icon = "🌵", entry = { g[1][1], g[1][2] }, out = unit(g[3][1] - g[1][1], g[3][2] - g[1][2]), far = true })
	end
	-- Snowcrest Peaks: up Whitepine Pass, off the Farm Loop's north-east corner
	-- (Landscape.WHITEPINE_ROAD's start), straight out along the diagonal.
	do
		local g = Landscape.WHITEPINE_ROAD
		table.insert(out, { id = "snowcrest", name = "Snowcrest Peaks", icon = "⛷️", entry = { g[1][1], g[1][2] }, out = unit(g[3][1] - g[1][1], g[3][2] - g[1][2]), far = true })
		-- (The Coast to Coast's start is up there too.)
		table.insert(out, { id = "coastrace", name = "Coast to Coast", icon = "🏁", entry = { g[1][1], g[1][2] }, out = unit(g[3][1] - g[1][1], g[3][2] - g[1][2]), far = true })
	end
	-- The camps: up their tracks off the Farm Loop.
	for _, c in Landscape.CAMPS do
		local look = CAMP_LOOK[c.kind]
		local t = c.track
		if look and t then
			local road, bestD = 2, math.huge
			for k = 2, 5 do
				local g = Landscape.ROADS[Landscape.FARM_ROAD + k - 1]
				local last = g[#g]
				local d = (last[1] - t[1]) ^ 2 + (last[2] - t[2]) ^ 2
				if d < bestD then
					road, bestD = k, d
				end
			end
			table.insert(out, { id = `camp_{c.kind}`, name = look[4], icon = look[3], entry = { t[1], t[2] }, out = unit(t[3] - t[1], t[4] - t[2]), camp = true, road = road })
		end
	end
	return out
end

return Places
