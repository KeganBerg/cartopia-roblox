-- Client entry point: sets the clock, starts the town's day and night (DayNight), connects to the server (Remote), draws the countryside round the town (Countryside), the far land and sky past it (Horizon) and the sky's extras (SkyExtras: moon, northern lights, shooting stars, fly-overs, the season's falling leaves, petals or snow), its traffic and townspeople, with a thought bubble over anyone tapped (TownLife, Thought), the traffic and verges on the roads between plots (WorldLife), the Crate Carousel on every town square (TownSquare), getting in any car on foot (GetIn), the race and crowd at a Speedway (SpeedwayLife), the nightclub's dancers, bouncer and searchlights (ClubLife), the schools', university's and driving academy's kids, runners, students and learner cars (CampusLife) and the funfair's visitors (FairCrowd), the lake's fisherman, gulls and ducks (LakeLife), the shoppers and guests at a merged Fresh Mart or motel (StoreDoorLife), the merged gas stations' and car washes' Big Bison travel stop and Bubble Car Spa (CentreLife), sets car skins moving (SkinMotion), starts the music and sounds (Sounds), and starts the HUD, which
-- owns the screens, job bubbles and building placement, and the badge over Rusty's (RescueBadge).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Js = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game"):WaitForChild("__js"))
Js.setClock(function()
	return DateTime.now().UnixTimestampMillis
end)
-- One season for everything on this server: the build's (shared/SeasonAlign).
require(ReplicatedStorage.Shared:WaitForChild("SeasonAlign")).align()
-- Roblox-only boosts to the web game's odds and gifts (shared/Generous), so the odds shown match the server's.
require(ReplicatedStorage.Shared:WaitForChild("Generous")).apply()
-- The same town fuel rebalance as the server (shared/TownFuel): refill rate and tank size on screen.
require(ReplicatedStorage.Shared:WaitForChild("TownFuel")).apply(require(ReplicatedStorage.Shared:WaitForChild("Game"):WaitForChild("data")))
-- Sparkplug Customs builds (shared/CustomCars): each "cw:<n>" car's data and drawing, as they come.
do
	local CustomCars = require(ReplicatedStorage.Shared:WaitForChild("CustomCars")) :: any
	CustomCars.install(require(ReplicatedStorage.Shared:WaitForChild("Game"):WaitForChild("data")), require(ReplicatedStorage.Shared:WaitForChild("Models"):WaitForChild("Catalog")))
	task.spawn(CustomCars.watch)
end

-- The player's settings first (graphics, reduce motion and flashing), so everything after starts with them.
require(script.Prefs)
-- The language (English, Spanish or Portuguese): every text on screen from here on.
require(script.Lang).start()
require(script.DayNight).start()
require(script.WindowLights).start()
require(script.TownCamera).start()
require(script.Remote)
-- The town's lawn and greenery in the real date's season (the models are built for one).
require(script.SeasonLook).start()
require(script.Countryside).start()
require(script.Horizon).start()
require(script.SkyExtras).start()
require(script.TownLife).start()
-- Other players' towns: their cars drive round their roads too (AwayLife).
require(script.AwayLife).start()
-- Far towns stand on the skyline: each building's far copy shows until the real one streams in.
require(script.TownFar).start()
require(script.WorldLife).start()
-- People on the sidewalks of Meridian City and Downtown Highvale, and their traffic lights (CityLife).
require(script.CityLife).start()
-- Words on signs the server builds (the Hub's) sit in the sign's middle (shared/SignText).
require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SignText")).watch()
-- The farmsteads out in the farmland past the mountains, drawn by distance (client/Farmland).
require(script.Farmland).start()
-- Benches, fences, snowmen, sleds and rocks on the open meadow round the player (client/MeadowProps).
require(script.MeadowProps).start()
-- The meadow's fun spots: sled rides, sliding on the frozen ponds, campfires (client/FunSpots).
require(script.FunSpots).start()
-- City windows up close: real glazing on the towers round the camera (client/Facades).
require(script.Facades).start()
-- Nobody drops through the countryside's ground before it has streamed in (client/LandCatch).
require(script.LandCatch).start()
-- A "Loading" pill while the land round the player is still being built on a new server.
require(script.LandHint).start()
-- Meridian City's ground and highway past the world's corner (client/Metro).
require(script.Metro).start()
-- The insides of its shops, furnished only as the player comes to their doors (client/Interiors).
require(script.Interiors).start()
-- The people inside the shops and on the towers' floors (client/InsidePeople).
require(script.InsidePeople).start()
-- The lifts in the tall towers' lobbies: pick a floor, ride up to it, built only while you're there (client/Lifts).
require(script.Lifts).start()
-- Players' homes in the city's home towers: their storeys drawn up close, see-through, with
-- everyone's flats (client/HomeView), and the HOMES desks and signs (client/HomeDesk).
require(script.HomeView).start()
require(script.HomeDesk).start()
-- Buy rings outside the home towers' doors: step in to rent the flat above (client/HomeRings).
require(script.HomeRings).start()
-- The lived-in flats over shops, built up close (client/HomeStreetView).
require(script.HomeStreetView).start()
-- Its parked cars, trees, lamps and street furniture: the game's own models, built near (client/CityProps).
require(script.CityProps).start()
-- The Cartopia Raceway in its walled arena in downtown Meridian, drawn by distance (client/Raceway).
require(script.Raceway).start()
-- The Hub Circuit's trees and the crowd in its stands, drawn by distance (client/HubCircuit).
require(script.HubCircuit).start()
-- The Dragway's woods, the crowd on its grandstand, the fans' cars and the teams' trucks (client/DragwayLife).
require(script.DragwayLife).start()
-- Lap timer, lap results and the Grand Prix GO card (client/RacewayHud).
require(script.RacewayHud).start()
-- Racing licence tests at the raceway: the test card, track marks and result (client/LicenceRun).
require(script.LicenceRun).start()
-- Meridian Arena downtown and the Town League's game of the day in it (client/Arena,
-- client/ArenaGame: the players, the ball, the jumbotron, the score card).
require(script.Arena).start()
require(script.ArenaGame).start()
-- The big title as you arrive somewhere new: Meridian City, Downtown Highvale, the Raceway (client/PlaceBanner).
require(script.PlaceBanner).start()
-- The Financial District's stock tickers run along their canopies (client/Tickers).
require(script.Tickers).start()
-- The Globe Tower's globe turns slowly on its tilted axis, as on the web (client/GlobeSpin).
require(script.GlobeSpin).start()
-- Street clocks in the old town, Financial District and Highvale tell the game's time (client/StreetClocks).
require(script.StreetClocks).start()
-- Phones and low graphics draw the softer flakes in gloss car paint (client/PaintFlake).
require(script.PaintFlake).start()
-- Side Quests out there: quest givers, markers, clues, banner and tracker (client/SideQuests).
require(script.SideQuests).start()
-- The secret sewer maze under Meridian's city square and Rat Joe's cistern (client/Sewer, client/RatJoe).
require(script.Sewer).start()
-- Frostfall Cavern, the secret ice cave in the mountain pass: built only near it (client/IceCave).
require(script.IceCave).start()
-- The Rooftop Run up Meridian's tallest tower and the Sky Climb over it: built only near it
-- (client/SkyRun).
require(script.SkyRun).start()
-- The Old Meridian Road's secret tunnel: its "SECRET FOUND!" title (client/OldRoad).
require(script.OldRoad).start()
-- Hollow Pines Funland, the abandoned fairground in the southern pines: built only near it (client/ThemePark).
require(script.ThemePark).start()
-- Shipwreck Cove, the secret on the lake's east shore: built only near it (client/Cove).
require(script.Cove).start()
-- The Catacombs: Old Silas, the shack in the woods, the gate in the sewer and the four levels
-- under it (client/Catacombs); the Inferno town theme they unlock (shared/Inferno).
require(ReplicatedStorage.Shared:WaitForChild("Inferno"))
require(script.Catacombs).start()
-- The Endless Depths under the Hell Gate (client/Depths, shared/Depths).
require(script.Depths).start()
-- The Skyframe: the half-built skyscraper by the Seaport, the secret climb to the crane's cab
-- (client/Skyframe, shared/Skyframe).
require(script.Skyframe).start()
-- The Meridian Museum in the old town and its secret, the Midnight Museum heist (client/Museum,
-- shared/Museum).
require(script.Museum).start()
-- The Meridian Reserve bank and The Hideout garage behind it, where heists are planned (client/Reserve,
-- shared/Reserve; the heists themselves: client/Heist, Popups/Heist, server/Heists).
require(script.Reserve).start()
require(script.ReserveHeist).start()
require(script.Exchange).start()
require(script.ExchangeHeist).start()
-- Build-your-own race tracks: the Track Lab's builder screen and test drives (client/TrackLab,
-- shared/TrackKit, shared/TrackStage; the store and lap timing in server/TrackLab).
task.spawn(function()
	require(script.TrackLab).start()
end)
-- The Phantom of the Highway: the pale car at night, its midnight races and its car (client/Phantom,
-- shared/Phantom).
require(script.Phantom).start()
-- The story, "Meridian Nights": its cast, the GPS to each mission and the Kings on your tail
-- (client/Story); its street races (client/StoryRace).
require(script.Story).start()
require(script.StoryRace).start()
-- After Dark, the night street meet: tonight's spot dressed for the Night Owls' meet while the
-- game's clock says night (client/AfterDark, shared/AfterDark; its card: Popups/AfterDark).
require(script.AfterDark).start()
-- Its drift battles: the drift box, the Night Owl on your tail, the score (client/AfterDarkBattle).
require(script.AfterDarkBattle).start()
-- And its rival races: the Night Owls and Nova from the drift box (client/AfterDarkRace).
require(script.AfterDarkRace).start()
-- And its dawn raid: sirens in the meet's last minute, the cops at dawn (client/AfterDarkRaid).
require(script.AfterDarkRaid).start()
-- And its flyers on the walls by each spot (client/AfterDarkFlyers).
require(script.AfterDarkFlyers).start()
-- And Car of the Night: the turntable, a car on show, the crowd cheering (client/CarOfTheNight).
require(script.CarOfTheNight).start()
-- Bunker 9: the radio masts, Gull Island's boathouse and the bunker under it (client/Bunker,
-- shared/Bunker; its code dials and wiring board are client/Popups/Bunker's cards).
require(script.Bunker).start()
-- Storm chasing: the tornado every 15 minutes in the farmland ring, its cloud, lightning and rain,
-- and the Storm Center with Dr. Rae (client/Storms, shared/Storms); the farms it tears apart and
-- puts back 15 minutes after (client/StormWreck); probes, photos and the wind (client/StormChase).
-- Its cards: Popups/Storms.
require(script.Storms).start()
require(script.StormWreck).start()
require(script.StormChase).start()
-- Mango Key, the tropical island out past Meridian: the Sunbird ferry from the Seaport and back,
-- the moored ship at Port Sol, and the island's always-summer look while you're there (client/Island).
require(script.Island).start()
-- The Sundown Badlands past the farms' south-east corner: the desert's always-summer look, its
-- warm sand and light while you're there (client/Desert).
require(script.Desert).start()
-- Snowcrest Peaks past the farms' north-east corner: the resort's always-winter look and gentle
-- snowfall while you're there (client/Snowcrest).
require(script.Snowcrest).start()
-- Mango Key's island life: the Coast Road's traffic (client/IslandLife).
require(script.IslandLife).start()
-- Island Rentals in Port Sol: a free buggy, jeep or tuk-tuk while you're there (client/IslandRentals).
require(script.IslandRentals).start()
require(script.IslandRaces).start()
-- The jungle treehouse's zipline down to the beach on Mango Key (client/Zipline).
require(script.Zipline).start()
-- Turtle Night's hatchlings that follow you down Turtle Beach (client/IslandQuests).
require(script.IslandQuests).start()
-- Mango Key's 30 seashells and the 🐚 counter while on the island (client/IslandShells).
require(script.IslandShells).start()

-- Mango Key's secret Temple of the Sun: Old Kimo, the masks, the altar, the Ember Shaft, the Sun Vault
-- (client/IslandTemple).
require(script.IslandTemple).start()
-- Grimsworth Manor in the west hills: Old Mortimer, the graveyard, the house's puzzles, the cellar, the
-- secret garage (client/Mansion).
require(script.Mansion).start()
require(script.TownSquare).start()
require(script.GetIn).start()
-- Roblox's touch thumbstick and jump button step aside while any menu is open (MenuTouch).
require(script.MenuTouch).start()
require(script.StuntPark).start()
require(script.DriftFx).start()
-- Other players' cars: wheels roll and steer, drifts leave smoke and skid marks.
require(script.OtherCars).start()
-- The hub's top-car stages: best car in the game and in this server (client/HubShow).
require(script.HubShow).start()
-- Motor Row's walk-in shops by the hub: desk prompts, show cars, the wash's brushes (client/MotorRow).
require(script.MotorRow).start()
-- The sounds of using the hub's benches, fountain, bins, big tree and stalls (client/HubProps).
require(script.HubProps).start()
require(script.SpeedwayLife).start()
require(script.ClubLife).start()
require(script.CampusLife).start()
require(script.FairCrowd).start()
require(script.LakeLife).start()
require(script.StoreDoorLife).start()
require(script.CentreLife).start()
require(script.SkinMotion).start()
-- Tap-to-explain bubbles and Settings' FPS counter, over every screen.
require(script.TapTip).start()
require(script.Fps).start()
-- One frame-rate sample a minute to the server's analytics (client/FrameStats).
require(script.FrameStats).start()
require(script.Hud).start()
-- Flying for admins and the players they let fly (client/Flight; the server sets CanFly).
require(script.Flight).run()
-- The street race downtown: waiting card, countdown, checkpoint rings, timer and results (server/Trials).
require(script.Trials).start()
-- The hub's hourly events: the next-event pill, the snowball fight's throwing (server/HubEvents).
require(script.HubEvents).start()
-- New Year's Eve fireworks over the Hub: the show, the countdown, the tower's board (client/Fireworks).
require(script.Fireworks).start()
-- The Hub's crowd and Car Soccer's ball and goals (client/HubSounds).
require(script.HubSounds).start()
-- The city's streets, the Raceway's stands, the farm animals and the places under the world (client/PlaceSounds).
require(script.PlaceSounds).start()
-- Your car's engine, gears, tyres and drift while you drive (client/EngineSound).
require(script.EngineSound).start()
-- Golden Keys hidden round the world (server/GoldenKeys decides when one is found).
require(script.GoldenKeys).start()
require(script.Auras).start()
-- Event trophies and titles over players' heads (server/Events).
require(script.EventBadges).start()
require(script.EventDrift).start()
-- The town's weather and Rave Mode, over what DayNight and the HUD draw.
require(script.TownWeather).start()
require(script.Rave).start()
-- Live events from the owner's admin panel: night, day, weather and rave for everyone, and the banner.
require(script.LiveBanner).start()
require(script.RescueBadge).start()
require(script.Sounds).start()
