-- Client entry point: sets the clock, starts the town's day and night (DayNight), connects to the server (Remote), draws the countryside round the town (Countryside), the far land and sky past it (Horizon) and the sky's extras (SkyExtras: moon, northern lights, shooting stars, fly-overs, the season's falling leaves, petals or snow), its traffic and townspeople, with a thought bubble over anyone tapped (TownLife, Thought), the traffic and verges on the roads between plots (WorldLife), the Crate Carousel on every town square (TownSquare), getting in any car on foot (GetIn), the race and crowd at a Speedway (SpeedwayLife), the nightclub's dancers, bouncer and searchlights (ClubLife), the schools', university's and driving academy's kids, runners, students and learner cars (CampusLife) and the funfair's visitors (FairCrowd), the lake's fisherman, gulls and ducks (LakeLife), the shoppers and guests at a merged Fresh Mart or motel (StoreDoorLife), the merged gas stations' and car washes' Big Bison travel stop and Bubble Car Spa (CentreLife), sets car skins moving (SkinMotion), starts the music and sounds (Sounds), and starts the HUD, which
-- owns the screens, job bubbles and building placement, and the badge over Rusty's (RescueBadge).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- How long each module below takes to load and start (os.clock), so a slow join can be traced
-- to the module that held it up: the slowest are printed once the last one has started, and the
-- loading screen's corner line for the owner shows them too (ReplicatedFirst/Loading, StartInfo).
local startedAt = os.clock()
local stepAt = startedAt
local stepTimes: { { name: string, s: number } } = {}
local function step(name: string)
	local now = os.clock()
	table.insert(stepTimes, { name = name, s = now - stepAt })
	stepAt = now
end

local Js = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game"):WaitForChild("__js"))
Js.setClock(function()
	return DateTime.now().UnixTimestampMillis
end)
step("Js")
do
	local id = game:GetService("Players").LocalPlayer.UserId
	_G.QUIET = id == -2 or id == -4
	_G.HELD = {}
	print("[ZTEST] quiet", _G.QUIET, "sky", id == -3 or id == -4)
end
-- One season for everything on this server: the build's (shared/SeasonAlign).
require(ReplicatedStorage.Shared:WaitForChild("SeasonAlign")).align()
step("SeasonAlign")
-- Roblox-only boosts to the web game's odds and gifts (shared/Generous), so the odds shown match the server's.
require(ReplicatedStorage.Shared:WaitForChild("Generous")).apply()
step("Generous")
-- The same town fuel rebalance as the server (shared/TownFuel): refill rate and tank size on screen.
require(ReplicatedStorage.Shared:WaitForChild("TownFuel")).apply(require(ReplicatedStorage.Shared:WaitForChild("Game"):WaitForChild("data")))
step("TownFuel")
-- Sparkplug Customs builds (shared/CustomCars): each "cw:<n>" car's data and drawing, as they come.
do
	local CustomCars = require(ReplicatedStorage.Shared:WaitForChild("CustomCars")) :: any
	CustomCars.install(require(ReplicatedStorage.Shared:WaitForChild("Game"):WaitForChild("data")), require(ReplicatedStorage.Shared:WaitForChild("Models"):WaitForChild("Catalog")))
	task.spawn(CustomCars.watch)
end
step("CustomCars")

-- The player's settings first (graphics, reduce motion and flashing), so everything after starts with them.
require(script.Prefs)
step("Prefs")
-- The language (English, Spanish or Portuguese): every text on screen from here on.
require(script.Lang).start()
step("Lang")
require(script.DayNight).start()
step("DayNight")
require(script.WindowLights).start()
step("WindowLights")
-- Rooms behind the windows of buildings players can't enter, near the camera (client/WindowRooms).
require(script.WindowRooms).start()
step("WindowRooms")
require(script.TownCamera).start()
step("TownCamera")
require(script.Remote)
step("Remote")
-- The town's lawn and greenery in the real date's season (the models are built for one).
require(script.SeasonLook).start()
step("SeasonLook")
require(script.Countryside).start()
step("Countryside")
if _G.QUIET then table.insert(_G.HELD, "Horizon") else require(script.Horizon).start() end
step("Horizon")
require(script.SkyExtras).start()
step("SkyExtras")
require(script.TownLife).start()
step("TownLife")
-- Other players' towns: their cars drive round their roads too (AwayLife).
if _G.QUIET then table.insert(_G.HELD, "AwayLife") else require(script.AwayLife).start() end
step("AwayLife")
-- Far towns stand on the skyline: each building's far copy shows until the real one streams in.
require(script.TownFar).start()
step("TownFar")
-- Words on signs the server builds (the Hub's) sit in the sign's middle (shared/SignText).
require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SignText")).watch()
step("SignText")
-- Benches, fences, snowmen, sleds and rocks on the open meadow round the player (client/MeadowProps).
if _G.QUIET then table.insert(_G.HELD, "MeadowProps") else require(script.MeadowProps).start() end
step("MeadowProps")
-- The meadow's fun spots: sled rides, sliding on the frozen ponds, campfires (client/FunSpots).
require(script.FunSpots).start()
step("FunSpots")
-- City windows up close: real glazing on the towers round the camera (client/Facades).
require(script.Facades).start()
step("Facades")
-- Nobody drops through the countryside's ground before it has streamed in (client/LandCatch).
require(script.LandCatch).start()
step("LandCatch")
-- A "Loading" pill while the land round the player is still being built on a new server.
require(script.LandHint).start()
step("LandHint")
-- Meridian City's ground and highway past the world's corner (client/Metro).
if _G.QUIET then table.insert(_G.HELD, "Metro") else require(script.Metro).start() end
step("Metro")
-- The insides of its shops, furnished only as the player comes to their doors (client/Interiors).
if _G.QUIET then table.insert(_G.HELD, "Interiors") else require(script.Interiors).start() end
step("Interiors")
-- The people inside the shops and on the towers' floors (client/InsidePeople).
if _G.QUIET then table.insert(_G.HELD, "InsidePeople") else require(script.InsidePeople).start() end
step("InsidePeople")
-- The lifts in the tall towers' lobbies: pick a floor, ride up to it, built only while you're there (client/Lifts).
require(script.Lifts).start()
step("Lifts")
-- Players' homes in the city's home towers: their storeys drawn up close, see-through, with
-- everyone's flats (client/HomeView), and the HOMES desks and signs (client/HomeDesk).
require(script.HomeView).start()
step("HomeView")
require(script.HomeDesk).start()
step("HomeDesk")
-- The Cartopia Raceway in its walled arena in downtown Meridian, drawn by distance (client/Raceway).
if _G.QUIET then table.insert(_G.HELD, "Raceway") else require(script.Raceway).start() end
step("Raceway")
-- The Hub square's and Motor Row's trees, as the towns' own pine and oak (client/HubTrees).
if _G.QUIET then table.insert(_G.HELD, "HubTrees") else require(script.HubTrees).start() end
step("HubTrees")
-- The fans in the stunt park's and Car Soccer's stands, and the trees behind them (client/HubCrowds).
if _G.QUIET then table.insert(_G.HELD, "HubCrowds") else require(script.HubCrowds).start() end
step("HubCrowds")
-- Lap timer, lap results and the Grand Prix GO card (client/RacewayHud).
require(script.RacewayHud).start()
step("RacewayHud")
-- Racing licence tests at the raceway: the test card, track marks and result (client/LicenceRun).
require(script.LicenceRun).start()
step("LicenceRun")
-- Meridian Arena downtown and the Town League's game of the day in it (client/Arena,
-- client/ArenaGame: the players, the ball, the jumbotron, the score card).
require(script.Arena).start()
step("Arena")
require(script.ArenaGame).start()
step("ArenaGame")
-- The big title as you arrive somewhere new: Meridian City, Downtown Highvale, the Raceway (client/PlaceBanner).
require(script.PlaceBanner).start()
step("PlaceBanner")
-- The Financial District's stock tickers run along their canopies (client/Tickers).
require(script.Tickers).start()
step("Tickers")
-- The Globe Tower's globe turns slowly on its tilted axis, as on the web (client/GlobeSpin).
require(script.GlobeSpin).start()
step("GlobeSpin")
-- Street clocks in the old town, Financial District and Highvale tell the game's time (client/StreetClocks).
require(script.StreetClocks).start()
step("StreetClocks")
-- Phones and low graphics draw the softer flakes in gloss car paint (client/PaintFlake).
require(script.PaintFlake).start()
step("PaintFlake")
-- Side Quests out there: quest givers, markers, clues, banner and tracker (client/SideQuests).
require(script.SideQuests).start()
step("SideQuests")
-- The secret sewer maze under Meridian's city square and Rat Joe's cistern (client/Sewer, client/RatJoe).
require(script.Sewer).start()
step("Sewer")
-- Frostfall Cavern, the secret ice cave in the mountain pass: built only near it (client/IceCave).
require(script.IceCave).start()
step("IceCave")
-- The Old Meridian Road's secret tunnel: its "SECRET FOUND!" title (client/OldRoad).
require(script.OldRoad).start()
step("OldRoad")
-- Hollow Pines Funland, the abandoned fairground in the southern pines: built only near it (client/ThemePark).
require(script.ThemePark).start()
step("ThemePark")
-- Shipwreck Cove, the secret on the lake's east shore: built only near it (client/Cove).
require(script.Cove).start()
step("Cove")
-- The Catacombs: Old Silas, the shack in the woods, the gate in the sewer and the four levels
-- under it (client/Catacombs); the Inferno town theme they unlock (shared/Inferno).
-- (The Neon theme, free for everyone, goes in before it: shared/NeonTown.)
do
	local Shared = ReplicatedStorage:WaitForChild("Shared");
	(require(Shared:WaitForChild("NeonTown")) :: any).add(require(Shared:WaitForChild("Game"):WaitForChild("cityLook")))
end
require(ReplicatedStorage.Shared:WaitForChild("Inferno"))
step("Inferno")
require(script.Catacombs).start()
step("Catacombs")
-- The Endless Depths under the Hell Gate (client/Depths, shared/Depths).
require(script.Depths).start()
step("Depths")
-- The Skyframe: the half-built skyscraper by the Seaport, the secret climb to the crane's cab
-- (client/Skyframe, shared/Skyframe).
require(script.Skyframe).start()
step("Skyframe")
-- The Meridian Museum in the old town and its secret, the Midnight Museum heist (client/Museum,
-- shared/Museum).
require(script.Museum).start()
step("Museum")
-- The Meridian Reserve bank and The Hideout garage behind it, where heists are planned (client/Reserve,
-- shared/Reserve; the heists themselves: client/Heist, Popups/Heist, server/Heists).
require(script.Reserve).start()
step("Reserve")
require(script.ReserveHeist).start()
step("ReserveHeist")
require(script.Exchange).start()
step("Exchange")
require(script.ExchangeHeist).start()
step("ExchangeHeist")
-- Build-your-own race tracks: the Track Lab's builder screen and test drives (client/TrackLab,
-- shared/TrackKit, shared/TrackStage; the store and lap timing in server/TrackLab).
task.spawn(function()
	require(script.TrackLab).start()
end)
-- The Phantom of the Highway: the pale car at night, its midnight races and its car (client/Phantom,
-- shared/Phantom).
require(script.Phantom).start()
step("Phantom")
-- After Dark, the night street meet: tonight's spot dressed for the Night Owls' meet while the
-- game's clock says night (client/AfterDark, shared/AfterDark; its card: Popups/AfterDark).
require(script.AfterDark).start()
step("AfterDark")
-- Its drift battles: the drift box, the Night Owl on your tail, the score (client/AfterDarkBattle).
require(script.AfterDarkBattle).start()
step("AfterDarkBattle")
-- And its rival races: the Night Owls and Nova from the drift box (client/AfterDarkRace).
require(script.AfterDarkRace).start()
step("AfterDarkRace")
-- And its dawn raid: sirens in the meet's last minute, the cops at dawn (client/AfterDarkRaid).
require(script.AfterDarkRaid).start()
step("AfterDarkRaid")
-- And its flyers on the walls by each spot (client/AfterDarkFlyers).
require(script.AfterDarkFlyers).start()
step("AfterDarkFlyers")
-- And Car of the Night: the turntable, a car on show, the crowd cheering (client/CarOfTheNight).
require(script.CarOfTheNight).start()
step("CarOfTheNight")
-- Storm chasing: the tornado every 15 minutes in the farmland ring, its cloud, lightning and rain,
-- and the Storm Center with Dr. Rae (client/Storms, shared/Storms); the farms it tears apart and
-- puts back 15 minutes after (client/StormWreck); probes, photos and the wind (client/StormChase).
-- Its cards: Popups/Storms.
require(script.Storms).start()
step("Storms")
require(script.StormWreck).start()
step("StormWreck")
require(script.StormChase).start()
step("StormChase")
-- Mango Key, the tropical island out past Meridian: the Sunbird ferry from the Seaport and back,
-- the moored ship at Port Sol, and the island's always-summer look while you're there (client/Island).
require(script.Island).start()
step("Island")
-- The Sundown Badlands past the farms' south-east corner: the desert's always-summer look, its
-- warm sand and light while you're there (client/Desert).
require(script.Desert).start()
step("Desert")
-- Its wildlife and soft wind (client/DesertLife).
require(script.DesertLife).start()
step("DesertLife")
-- Snowcrest Peaks past the farms' north-east corner: the resort's always-winter look and gentle
-- snowfall while you're there (client/Snowcrest).
require(script.Snowcrest).start()
step("Snowcrest")
-- Its people, chimney smoke, pool steam and soft wind (client/SnowLife).
require(script.SnowLife).start()
step("SnowLife")
-- Mango Key's island life: the Coast Road's traffic (client/IslandLife).
require(script.IslandLife).start()
step("IslandLife")
-- Island Rentals in Port Sol: a free buggy, jeep or tuk-tuk while you're there (client/IslandRentals).
require(script.IslandRentals).start()
step("IslandRentals")
require(script.IslandRaces).start()
step("IslandRaces")
require(script.DesertRally).start()
step("DesertRally")
require(script.DesertSpeed).start()
step("DesertSpeed")
require(script.DesertHQ).start()
step("DesertHQ")
-- The jungle treehouse's zipline down to the beach on Mango Key (client/Zipline).
require(script.Zipline).start()
step("Zipline")
-- Turtle Night's hatchlings that follow you down Turtle Beach (client/IslandQuests).
require(script.IslandQuests).start()
step("IslandQuests")
-- Mango Key's 30 seashells and the 🐚 counter while on the island (client/IslandShells).
require(script.IslandShells).start()
step("IslandShells")

-- Mango Key's secret Temple of the Sun: Old Kimo, the masks, the altar, the Ember Shaft, the Sun Vault
-- (client/IslandTemple).
require(script.IslandTemple).start()
step("IslandTemple")
-- Grimsworth Manor in the west hills: Old Mortimer, the graveyard, the house's puzzles, the cellar, the
-- secret garage (client/Mansion).
require(script.Mansion).start()
step("Mansion")
require(script.TownSquare).start()
step("TownSquare")
require(script.GetIn).start()
step("GetIn")
-- Roblox's touch thumbstick and jump button step aside while any menu is open (MenuTouch).
require(script.MenuTouch).start()
step("MenuTouch")
require(script.StuntPark).start()
step("StuntPark")
require(script.DriftFx).start()
step("DriftFx")
require(script.DustFx).start()
step("DustFx")
-- Other players' cars: wheels roll and steer, drifts leave smoke and skid marks.
require(script.OtherCars).start()
step("OtherCars")
-- Motion blur on cars: spinning wheels blur, fast cars passing across the screen leave a soft smear (MotionBlur).
require(script.MotionBlur).start()
step("MotionBlur")
-- The hub's top-car stages: best car in the game and in this server (client/HubShow).
require(script.HubShow).start()
step("HubShow")
-- Motor Row's walk-in shops by the hub: desk prompts, show cars, the wash's brushes (client/MotorRow).
require(script.MotorRow).start()
step("MotorRow")
-- The sounds of using the hub's benches, fountain, bins, big tree and stalls (client/HubProps).
require(script.HubProps).start()
step("HubProps")
if _G.QUIET then table.insert(_G.HELD, "SpeedwayLife") else require(script.SpeedwayLife).start() end
step("SpeedwayLife")
require(script.ClubLife).start()
step("ClubLife")
if _G.QUIET then table.insert(_G.HELD, "CampusLife") else require(script.CampusLife).start() end
step("CampusLife")
if _G.QUIET then table.insert(_G.HELD, "FairCrowd") else require(script.FairCrowd).start() end
step("FairCrowd")
if _G.QUIET then table.insert(_G.HELD, "LakeLife") else require(script.LakeLife).start() end
step("LakeLife")
require(script.StoreDoorLife).start()
step("StoreDoorLife")
require(script.CentreLife).start()
step("CentreLife")
require(script.SkinMotion).start()
step("SkinMotion")
-- Tap-to-explain bubbles and Settings' FPS counter, over every screen.
require(script.TapTip).start()
step("TapTip")
require(script.Fps).start()
step("Fps")
-- One frame-rate sample a minute to the server's analytics (client/FrameStats).
require(script.FrameStats).start()
step("FrameStats")
require(script.Hud).start()
step("Hud")
-- Flying for admins and the players they let fly (client/Flight; the server sets CanFly).
require(script.Flight).run()
step("Flight")
-- The street race downtown: waiting card, countdown, checkpoint rings, timer and results (server/Trials).
require(script.Trials).start()
step("Trials")
-- The hub's hourly events: the next-event pill, the snowball fight's throwing (server/HubEvents).
require(script.HubEvents).start()
step("HubEvents")
-- New Year's Eve fireworks over the Hub: the show, the countdown, the tower's board (client/Fireworks).
if _G.QUIET then table.insert(_G.HELD, "Fireworks") else require(script.Fireworks).start() end
step("Fireworks")
-- The Hub's crowd and Car Soccer's ball and goals (client/HubSounds).
require(script.HubSounds).start()
step("HubSounds")
-- The city's streets, the Raceway's stands, the farm animals and the places under the world (client/PlaceSounds).
require(script.PlaceSounds).start()
step("PlaceSounds")
-- Your car's engine, gears, tyres and drift while you drive (client/EngineSound).
require(script.EngineSound).start()
step("EngineSound")
-- Golden Keys hidden round the world (server/GoldenKeys decides when one is found).
require(script.GoldenKeys).start()
step("GoldenKeys")
require(script.Auras).start()
step("Auras")
-- Event trophies and titles over players' heads (server/Events).
require(script.EventBadges).start()
step("EventBadges")
require(script.EventDrift).start()
step("EventDrift")
-- The town's weather and Rave Mode, over what DayNight and the HUD draw.
require(script.TownWeather).start()
step("TownWeather")
-- Lamp light gliding over cars, your headlights, and lamp and neon streaks on wet roads at night.
if _G.QUIET then table.insert(_G.HELD, "Reflections") else require(script.Reflections).start() end
step("Reflections")
require(script.Rave).start()
step("Rave")
-- Live events from the owner's admin panel: night, day, weather and rave for everyone, and the banner.
require(script.LiveBanner).start()
step("LiveBanner")
-- The owner's extra tornadoes and Hub events, confetti for everyone, and being brought to the owner.
require(script.Host).start()
step("Host")
require(script.RescueBadge).start()
step("RescueBadge")
require(script.Sounds).start()
step("Sounds")
-- The cars and buildings for the shop's, garage's and menus' pictures, built once you're in.
if _G.QUIET then table.insert(_G.HELD, "ModelShelf") else require(script.ModelShelf).start() end
step("ModelShelf")

-- The rest start just after Roblox's game.Loaded, the loading screen's first step, which waits for
-- this script: they work out a lot as they start (every fan's seat, every flat over a shop, every
-- climb and farm), all of it out past the towns or driving by them. It happens while the town's
-- shapes download with the screen still up, one a frame, the ones seen from a town first. (On a
-- device that's quick to download, the screen still waits for them: workspace's WorldStarted.)
-- Each module's own notes say what it is.
local LATE = {
	"WorldLife", -- the traffic and verges on the roads between plots
	"CityLife", -- the people on the cities' sidewalks, their traffic lights
	"Farmland", -- the farmsteads past the mountains, drawn by distance
	"HubCircuit", -- the Hub Circuit's trees and crowd
	"DragwayLife", -- the Dragway's woods, crowd, fans' cars and teams' trucks
	"CityProps", -- the cities' parked cars, trees, lamps and street furniture
	"HomeRings", -- the buy rings outside the home towers' doors
	"HomeStreetView", -- the lived-in flats over shops
	"SkyRun", -- the Rooftop Run and the Sky Climb over it
	"Bunker", -- Bunker 9: the radio masts and Gull Island
	"Story", -- "Meridian Nights": its cast, the GPS to each mission, the Kings on your tail
	"StoryRace", -- and its street races
}
task.spawn(function()
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	local late = {}
	if _G.QUIET then
		local me = game:GetService("Players").LocalPlayer
		while not me:GetAttribute("CoverLifted") do
			task.wait()
		end
		for _, name in _G.HELD do
			table.insert(LATE, name)
		end
	end
	for _, name in LATE do
		task.wait()
		local t = os.clock()
		-- (One that fails doesn't keep the others from starting.)
		local ok, err = pcall(function()
			(require(script:WaitForChild(name)) :: any).start()
		end)
		if not ok then
			warn(`[Cartopia] {name} didn't start: {err}`)
		end
		table.insert(late, string.format("%s %d", name, (os.clock() - t) * 1000))
	end
	workspace:SetAttribute("WorldStarted", true)
	print("[Cartopia] Client late start: " .. table.concat(late, ", "))
end)

-- Every module is in and started: the total and the slowest few (over 0.05 s each).
do
	table.sort(stepTimes, function(a, b)
		return a.s > b.s
	end)
	local slow = {}
	for i = 1, math.min(8, #stepTimes) do
		local t = stepTimes[i]
		if t.s >= 0.05 then
			table.insert(slow, string.format("%s %.1fs", t.name, t.s))
		end
	end
	local took = os.clock() - startedAt
	local info = string.format("start %.1fs%s", took, if #slow > 0 then ": " .. table.concat(slow, ", ") else "")
	game:GetService("Players").LocalPlayer:SetAttribute("StartInfo", info)
	-- (The log has the slowest 25, in milliseconds.)
	local all = {}
	for i = 1, math.min(25, #stepTimes) do
		table.insert(all, string.format("%s %d", stepTimes[i].name, stepTimes[i].s * 1000))
	end
	print(string.format("[Cartopia] Client start %d ms: %s", took * 1000, table.concat(all, ", ")))
end
