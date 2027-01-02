--!nocheck
-- Runs every test file: `luau tests/run.luau` from the project root (see README). With `-a 2 4`, only
-- the second of every four: `node tests/run.mjs` runs all four shares at once, which is sooner done.
-- A tiny runner so the shared modules can be tested outside Studio, with plain Luau.

local files = {
	"./gemrush",
	"./speedfeel", "./suspension", "./lowbench", "./doorswing", "./driverpose", "./peoplemoves",
	"./baked",
	"./nature", "./wildair", "./plantlean",
	"./racemusic",
	"./suburbs",
	"./pictureids",
	"./onequeue",
	"./avatars",
	"./maphints", "./mapsearch",
	"./foundareas",
	"./worldroute",
	"./routeline",
	"./finishfilm",
	"./racecourse", "./coastrace",
	"./fathom", "./fathomend", "./past", "./pastcase", "./pastmarks", "./pastcards",
	"./flatpaint", "./townfinish", "./shapeswait", "./sandglass", "./joinsample", "./desertquests",
	"./parity", "./autoplot", "./store", "./server", "./race", "./races", "./crates", "./cratemotion", "./policy", "./rescue", "./townlife", "./kit", "./arcade", "./speedway", "./purchases", "./ladders", "./sounds", "./social", "./world", "./townlink", "./rave", "./karts", "./models", "./kartparty", "./visitors", "./drive", "./drift", "./driftsparks", "./weblink", "./leaders", "./centres", "./admin", "./meet", "./mail", "./duels", "./invites", "./crews", "./crewgoals", "./crewparts", "./crewchat", "./crewbattles", "./live", "./seasonlook", "./lang", "./awaytowns", "./ratings", "./codes", "./generous", "./gemcrates", "./worldquests", "./stunts", "./landscape", "./snowruns", "./skifeel", "./snowlifts", "./skiruns", "./snowskiers", "./snowplaces", "./pinetiers", "./snowfolk", "./snowcrest", "./iceraces", "./snowleap", "./snowglobes", "./snowquests", "./vale", "./valeplaces", "./valecaves", "./valeprops", "./valeserver", "./trials", "./soccer", "./topcars", "./rolls", "./goldenkeys", "./motorrow", "./hubevents", "./advent", "./loginrewards", "./trades", "./bosses", "./headtitles", "./carcall", "./wheels", "./boosts", "./gemshop", "./birdsongs", "./sky", "./roadclear", "./sidequests", "./skyrun", "./landcatch", "./wheelpicks", "./groundcover", "./metro", "./interiors", "./raceway", "./citystreets", "./crash", "./facades", "./shopsigns", "./windowrooms", "./neontown", "./metroedge", "./events", "./floors", "./sewer", "./placesounds", "./places", "./dragway", "./derby", "./labdrive", "./labrooms", "./labprops", "./clifflab",
	"./citymap", "./cityroute", "./icecave", "./icecaverun", "./sewerlore", "./enginenote", "./exhaustpops", "./licence", "./prophits", "./bubbles", "./businesses", "./townbuildings", "./landmarkshow", "./paysample", "./licences", "./rim", "./framestats", "./speedcheck", "./hoops", "./catacombs", "./themepark", "./vendors", "./roadworks", "./guard", "./clubhear", "./cityservices", "./questprops", "./secretprizes", "./cardfilms", "./racefilms", "./citykey", "./lantern", "./starcircle", "./skyframe", "./skyframerun", "./oldroad", "./cove", "./cityquests", "./campquests", "./museum", "./motormuseum", "./motornight", "./breakaway", "./motorring", "./roundcar", "./phantom", "./bunker", "./walkthrough", "./homes", "./globecrown", "./meadowland", "./hubcircuit", "./lapcount", "./lappasses", "./guspipes", "./midnightrun", "./chase", "./fireworks", "./townfuel", "./explorerbook", "./treasurehunt", "./barnfinds", "./depths", "./island", "./jobs", "./kitdetail", "./raceunlocks", "./citykit", "./courier", "./heists", "./story", "./racepasses", "./afterdark", "./carofthenight", "./fishing", "./storms", "./business", "./trackkit", "./tracklab", "./temple", "./desert", "./mansion", "./desertsites", "./desertfolk", "./desertrally", "./desertcover", "./desertspeed", "./deserthq", "./workshop", "./groundblend", "./inview", "./roadpaint", "./foglook", "./venuedress", "./dogs", "./townneeds", "./lostvalley", "./serpent", "./linezero", "./stationthirteen", "./blackgull", "./prison", "./mine", "./prisonstashes", "./sunpath", "./suncloth", "./eruption", "./craterjump", "./forge", "./wetlook", "./towndetail" }
	"./citymap", "./cityroute", "./icecave", "./icecaverun", "./sewerlore", "./enginenote", "./exhaustpops", "./licence", "./prophits", "./bubbles", "./businesses", "./townbuildings", "./landmarkshow", "./paysample", "./licences", "./rim", "./framestats", "./speedcheck", "./hoops", "./catacombs", "./themepark", "./vendors", "./roadworks", "./guard", "./clubhear", "./cityservices", "./questprops", "./secretprizes", "./cardfilms", "./racefilms", "./citykey", "./lantern", "./starcircle", "./skyframe", "./skyframerun", "./oldroad", "./cove", "./cityquests", "./campquests", "./museum", "./motormuseum", "./motornight", "./breakaway", "./motorring", "./roundcar", "./phantom", "./bunker", "./walkthrough", "./homes", "./globecrown", "./meadowland", "./hubcircuit", "./lapcount", "./lappasses", "./guspipes", "./midnightrun", "./chase", "./fireworks", "./townfuel", "./townranks", "./explorerbook", "./treasurehunt", "./barnfinds", "./depths", "./island", "./jobs", "./kitdetail", "./raceunlocks", "./citykit", "./courier", "./heists", "./story", "./racepasses", "./afterdark", "./carofthenight", "./fishing", "./storms", "./business", "./trackkit", "./tracklab", "./temple", "./desert", "./mansion", "./desertsites", "./desertfolk", "./desertrally", "./desertcover", "./desertspeed", "./deserthq", "./workshop", "./groundblend", "./inview", "./roadpaint", "./foglook", "./venuedress", "./dogs", "./townneeds", "./lostvalley", "./serpent", "./linezero", "./stationthirteen", "./blackgull", "./prison", "./mine", "./prisonstashes", "./sunpath", "./suncloth", "./eruption", "./forge", "./wetlook", "./towndetail" }
local passed, failed = 0, 0
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("  ok   " .. name)
	else
		failed += 1
		print("  FAIL " .. name .. "\n       " .. tostring(err))
	end
end

local share, shares = ...
local mine, of = tonumber(share) or 1, tonumber(shares) or 1
for i, f in files do
	if i % of ~= mine % of then
		continue
	end
	print(f)
	require(f)(test)
end
print(`\n{passed} passed, {failed} failed`)
if failed > 0 then
	error("tests failed", 0)
end
