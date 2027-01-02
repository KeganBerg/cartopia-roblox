--!strict
-- Lucky Roll (Roblox only; Kegan's numbers, approved 2026-12-08): a FREE car roll machine in the
-- style of popular Roblox RNG games. Rolls are earned by playing and potions only drop from play,
-- so nothing here is ever sold for Robux or gems.
--
-- Every car has a true base chance of exactly "1 in X" (the number on the machine); luck divides
-- X. The Commons share whatever is left. `chances` gives the exact odds a roll uses, so the
-- "your odds now" numbers on the machine are the real ones too.
--
-- Shared: the server rolls with it and the client's menu shows the same table.

local RollOdds = {}

export type Tier = { id: string, name: string, x: number, color: string, cars: { string }, rank: string? }

-- Which of the eight base rarities a tier looks and sounds like (reveal shake, sting): its own id,
-- or `rank` for the extra tiers (an Uncommon at 1 in 45 hits like an Uncommon).
function RollOdds.rankOf(t: any): string
	return t.rank or t.id
end

-- Rarest first. x: each car's base "1 in X" (the Commons have none: they're what's left). The
-- five gem cars (salon, lambo, sovereign, orafo, fulmine) left on 2026-12-10: they only come from
-- the Gold and Diamond Crates or a gem buy now (shared/GemCrates, Kegan's call). The three secret
-- resto-mods (sprint, revenant, pontone: the fastest cars in the game) left on 2026-12-15 so a
-- new player can't roll past every Mythic in their first hour; as on the web, they're built from
-- crate pieces only.
RollOdds.TIERS = {
	-- The Lucky Roll's own cars (Kegan's pick, 2026-12-11; drawn in tools/rollcars): each in a
	-- tier of its own at its own uneven "1 in X", looking and sounding like its rank. Ethereal is
	-- a new car rarity above Divine.
	-- Past the Paradox (Kegan, 2027-01-02: "make one in like QI the max", "Yes, with closer odds"):
	-- the Seraph is the rarest thing in the game, a car to dream of; the other four can be chased.
	-- And six between them (Kegan, 2027-01-02: "more cars more animations"): the Fossil, Ronin, Pharaoh,
	-- Kraken, Kintsugi and Dragon.
	{ id = "ethereal7", name = "Ethereal", x = 1e18, color = "#d7a6ff", rank = "divine", cars = { "seraph" } },
	{ id = "ethereal10", name = "Ethereal", x = 640e12, color = "#d7a6ff", rank = "divine", cars = { "dragon" } },
	{ id = "ethereal9", name = "Ethereal", x = 9.9e12, color = "#d7a6ff", rank = "divine", cars = { "kintsugi" } },
	{ id = "ethereal6", name = "Ethereal", x = 77e9, color = "#d7a6ff", rank = "divine", cars = { "orrery" } },
	{ id = "ethereal5", name = "Ethereal", x = 24e9, color = "#d7a6ff", rank = "divine", cars = { "phoenix" } },
	{ id = "ethereal4", name = "Ethereal", x = 8.8e9, color = "#d7a6ff", rank = "divine", cars = { "cathedral" } },
	{ id = "ethereal3", name = "Ethereal", x = 3.7e9, color = "#d7a6ff", rank = "divine", cars = { "clockwork" } },
	{ id = "ethereal2", name = "Ethereal", x = 1.2e9, color = "#d7a6ff", rank = "divine", cars = { "paradox" } },
	{ id = "ethereal8", name = "Ethereal", x = 520e6, color = "#d7a6ff", rank = "divine", cars = { "kraken" } },
	{ id = "ethereal", name = "Ethereal", x = 180e6, color = "#d7a6ff", rank = "divine", cars = { "singularity" } },
	{ id = "divine2", name = "Divine", x = 37e6, color = "#ffffff", rank = "divine", cars = { "prism" } },
	{ id = "divine", name = "Divine", x = 25000000, color = "#ffffff", cars = { "eclat" } },
	{ id = "celestial3", name = "Celestial", x = 11e6, color = "#7df9ff", rank = "celestial", cars = { "pharaoh" } },
	{ id = "celestial2", name = "Celestial", x = 4.1e6, color = "#7df9ff", rank = "celestial", cars = { "orbita" } },
	{ id = "celestial", name = "Celestial", x = 2500000, color = "#7df9ff", cars = { "wraith", "zenith" } },
	{ id = "mythic4", name = "Mythic", x = 1.4e6, color = "#ff3d7f", rank = "mythic", cars = { "ronin" } },
	{ id = "mythic3", name = "Mythic", x = 620000, color = "#ff3d7f", rank = "mythic", cars = { "lancer" } },
	{ id = "mythic2", name = "Mythic", x = 380000, color = "#ff3d7f", rank = "mythic", cars = { "hover" } },
	{ id = "mythic", name = "Mythic", x = 250000, color = "#ff3d7f", cars = { "monoposto", "raiden", "hyper", "tomahawk" } },
	{ id = "legendary4", name = "Legendary", x = 130000, color = "#ffb300", rank = "legendary", cars = { "fossil" } },
	{ id = "legendary3", name = "Legendary", x = 48000, color = "#ffb300", rank = "legendary", cars = { "jetsetter" } },
	{ id = "legendary2", name = "Legendary", x = 31000, color = "#ffb300", rank = "legendary", cars = { "nightwing" } },
	{
		id = "legendary",
		name = "Legendary",
		x = 25000,
		color = "#ffb300",
		cars = { "tusker", "rattler", "gtr", "shinden", "cottonmouth", "ringmeister" },
	},
	{ id = "epic3", name = "Epic", x = 5300, color = "#a64dff", rank = "epic", cars = { "sunskate" } },
	{ id = "epic2", name = "Epic", x = 3700, color = "#a64dff", rank = "epic", cars = { "fireline" } },
	{ id = "epic", name = "Epic", x = 2500, color = "#a64dff", cars = { "gullwing", "stomper", "charger", "kreis", "vette", "current", "bergmeister", "hellcat" } },
	{ id = "rare3", name = "Rare", x = 430, color = "#2f8bff", rank = "rare", cars = { "stretch" } },
	{ id = "rare2", name = "Rare", x = 310, color = "#2f8bff", rank = "rare", cars = { "paddle" } },
	{ id = "rare", name = "Rare", x = 250, color = "#2f8bff", cars = { "ridgeback", "speedster", "baron", "stallion", "crusher", "lemans", "kitsune", "rally" } },
	{ id = "uncommon3", name = "Uncommon", x = 70, color = "#3cc85a", rank = "uncommon", cars = { "lowrider" } },
	{ id = "uncommon2", name = "Uncommon", x = 55, color = "#3cc85a", rank = "uncommon", cars = { "keibox" } },
	{ id = "uncommon", name = "Uncommon", x = 40, color = "#3cc85a", cars = { "cruiser", "schoolbus", "scoops", "buggy", "bandit", "hotshot", "miata", "shaggy" } },
	{ id = "common", name = "Common", x = 0, color = "#b8c2cc", cars = { "pip", "bug", "civic", "camper", "zippy", "woodie", "hauler", "courier", "trail" } },
} :: { Tier }

-- Skins (Kegan's third round, 2026-12-09): the car skins that aren't sold for gems or given by
-- the Star Pass or live events. Every skin roll gives a skin; the Rares share what's left.
RollOdds.SKIN_TIERS = {
	{ id = "legendary", name = "Legendary", x = 8000, color = "#ffc94d", cars = { "wyrmscale", "kaleido" } },
	{ id = "epic", name = "Epic", x = 400, color = "#c77dff", cars = { "faultline", "thunderhead", "biolume", "petalstorm", "starlight", "toxic", "stormcell", "biobloom" } },
	{
		id = "rare",
		name = "Rare",
		x = 0,
		color = "#4fc3f7",
		cars = { "hexcore", "riptide", "overclock", "contour", "cascade", "ghostcamo", "ember", "hexplate", "neonpulse", "tracer", "checkered" },
	},
} :: { Tier }
-- What a duplicate skin pays (coins), by tier.
RollOdds.SKIN_DUPE = { rare = 100, epic = 500, legendary = 2500 }

-- Auras: an animated effect round the player (and a trail behind their car), one worn at a time,
-- each tier adding a little luck while worn (client/Auras draws them).
-- Kegan, 2026-12-11: more auras, odds up into the septillions, uneven numbers ("like 1.2 billion
-- or 16 septillion"). The four rarest tiers are past anything a player is likely to pull: goals
-- to brag about, as in the big RNG games. Rarest first.
RollOdds.AURA_TIERS = {
	{ id = "transcendent", name = "Transcendent", x = 16e9, color = "#ff4dff", luck = 100, rank = "divine", cars = { "genesis" } },
	{ id = "eternal", name = "Eternal", x = 3.3e9, color = "#ffe14d", luck = 60, rank = "divine", cars = { "bigbang" } },
	{ id = "cosmic", name = "Cosmic", x = 1.2e9, color = "#4dd9ff", luck = 35, rank = "divine", cars = { "quasar" } },
	{ id = "exotic", name = "Exotic", x = 125e6, color = "#ff7043", luck = 20, rank = "divine", cars = { "eclipse" } },
	{ id = "divine", name = "Divine", x = 10000000, color = "#ffffff", luck = 10, cars = { "crown" } },
	{ id = "celestial", name = "Celestial", x = 1000000, color = "#7df9ff", luck = 6, cars = { "supernova" } },
	{ id = "mythic", name = "Mythic", x = 100000, color = "#ff3d7f", luck = 4, cars = { "galaxy" } },
	{ id = "legendary3", name = "Legendary", x = 77700, color = "#ffb300", luck = 3, rank = "legendary", cars = { "phoenix" } },
	{ id = "legendary2", name = "Legendary", x = 44000, color = "#ffb300", luck = 2.5, rank = "legendary", cars = { "blackhole" } },
	{ id = "legendary", name = "Legendary", x = 10000, color = "#ffb300", luck = 2, cars = { "halo", "blossom" } },
	{ id = "epic3", name = "Epic", x = 8200, color = "#a64dff", luck = 1.5, rank = "epic", cars = { "comet" } },
	{ id = "epic2", name = "Epic", x = 3700, color = "#a64dff", luck = 1.5, rank = "epic", cars = { "aurora" } },
	{ id = "epic", name = "Epic", x = 1000, color = "#a64dff", luck = 1.5, cars = { "thunder", "flamering" } },
	{ id = "rare3", name = "Rare", x = 650, color = "#2f8bff", luck = 1.25, rank = "rare", cars = { "sandstorm" } },
	{ id = "rare2", name = "Rare", x = 480, color = "#2f8bff", luck = 1.25, rank = "rare", cars = { "neon" } },
	{ id = "rare", name = "Rare", x = 100, color = "#2f8bff", luck = 1.25, cars = { "ember", "frost", "bubbles" } },
	{ id = "uncommon3", name = "Uncommon", x = 72, color = "#3cc85a", luck = 1.1, rank = "uncommon", cars = { "raincloud" } },
	{ id = "uncommon2", name = "Uncommon", x = 45, color = "#3cc85a", luck = 1.1, rank = "uncommon", cars = { "sparkle" } },
	{ id = "uncommon", name = "Uncommon", x = 10, color = "#3cc85a", luck = 1.1, cars = { "breeze", "leaves" } },
	{ id = "common", name = "Common", x = 0, color = "#b8c2cc", luck = 1, cars = { "glow" } },
} :: { any }
RollOdds.AURA_NAMES = {
	glow = "Glow",
	breeze = "Breeze",
	leaves = "Falling Leaves",
	ember = "Ember",
	frost = "Frost",
	bubbles = "Bubbles",
	thunder = "Thunder",
	flamering = "Flame Ring",
	halo = "Halo",
	blossom = "Blossom Storm",
	galaxy = "Galaxy",
	supernova = "Supernova",
	crown = "Rainbow Crown",
	sparkle = "Sparkle Dust",
	raincloud = "Rain Cloud",
	neon = "Neon Pulse",
	sandstorm = "Sandstorm",
	aurora = "Aurora",
	comet = "Comet Tail",
	blackhole = "Black Hole",
	phoenix = "Phoenix",
	eclipse = "Eclipse",
	quasar = "Quasar",
	bigbang = "Big Bang",
	genesis = "Genesis",
	ev_inferno = "Inferno",
	ev_storm = "Storm",
	ev_frost = "Frostbite",
	ev_starfall = "Starfall",
	ev_fireworks = "Fireworks 2027",
	golddust = "Gold Dust",
	rustdust = "Rust Dust",
	sewerglow = "Sewer Glow",
	kingscrown = "Crown",
	owleyes = "Owl Eyes",
	scrapsparks = "Scrap Sparks",
	stormeye = "Eye of the Storm",
	midas = "Midas",
	streakflame = "Streak Flame",
	hellfire = "Hellfire",
	toxic = "Toxic",
	permafrost = "Permafrost",
	shootingstar = "Shooting Star",
	brass = "Brass",
	wisp = "Wisp",
	steelstorm = "Steelstorm",
	stratosphere = "Stratosphere",
	towncrown = "Town Crown",
	carnival = "Carnival Lights",
	tidecaller = "Tidecaller",
	solarflare = "Solar Flare",
	poltergeist = "Poltergeist",
	sandveil = "Sand Veil",
	timeslip = "Time Slip",
	lanterntide = "Lantern Tide",
	frosthalo = "Frost Halo",
	nightsignal = "Night Signal",
	freefall = "Free Fall",
	emeraldcoil = "Emerald Coil",
	searchlight = "Searchlight",
	gemvein = "Gem Vein",
	firefall = "Firefall",
	nightparade = "Night Parade",
	flyingsparks = "Flying Sparks",
	undertow = "Undertow",
	moonlight = "Moonlight",
	spectre = "Spectre",
	abyssal = "Abyssal",
	deepglow = "Deep Glow",
	eventhorizon = "Event Horizon",
	staticfield = "Static",
	lamplight = "Lamplight",
	taillights = "Tail Lights",
	wayfinder = "Wayfinder",
}

-- The machine's three kinds of roll.
RollOdds.POOLS = { cars = RollOdds.TIERS, skins = RollOdds.SKIN_TIERS, auras = RollOdds.AURA_TIERS } :: { [string]: { Tier } }
local function tiersOf(pool: string?): { Tier }
	return RollOdds.POOLS[pool or "cars"] or RollOdds.TIERS
end
RollOdds.tiersOf = tiersOf

-- Luck (all multiply together, then capped).
RollOdds.MAX_LUCK = 100 -- with no Lucky Dice (see capOf)
RollOdds.LEVEL_LUCK = 0.02 -- per level: level 10 = x1.2, level 40 = x1.8
RollOdds.BONUS_EVERY = 10 -- every 10th roll...
RollOdds.BONUS_LUCK = 2 -- ...is x2
RollOdds.SERVER_LUCK = 2 -- the whole server, after anyone pulls Legendary or better
RollOdds.SERVER_SECONDS = 180
RollOdds.SERVER_FROM = 25000 -- base 1 in X that sets it off (Legendary)

-- Rolls: one every 30 seconds in the game, up to 200 saved.
RollOdds.ROLL_EVERY = 30
RollOdds.MAX_ROLLS = 200
-- The fastest one player can roll (the reel needs a moment; Auto Roll waits this long too).
RollOdds.ROLL_GAP = 1.2

-- Lucky Dice and Roll Speed (Kegan's luck audit, 2026-12-25: "Build it as shown"). Popular roll
-- games grow luck in big steps as you progress; a flat x100 cap left the Divine and Ethereal cars
-- out of reach (100,000+ hours for the Paradox). Bought in order with coins at the machine, each
-- opening at a level:
--   * Lucky Dice multiply all other luck, and lift the luck cap to MAX_LUCK x the dice.
--   * Roll Speed shortens the wait for each free roll.
-- Every 1 in X stays the same; a player under level 10 rolls exactly as before.
RollOdds.DICE = {
	{ id = "bronze", name = "Bronze Dice", level = 10, luck = 2, price = 50000, color = "#d9873a" },
	{ id = "silver", name = "Silver Dice", level = 20, luck = 4, price = 250000, color = "#9fb3c8" },
	{ id = "gold", name = "Gold Dice", level = 30, luck = 8, price = 1000000, color = "#ffb300" },
	{ id = "diamond", name = "Diamond Dice", level = 40, luck = 15, price = 4000000, color = "#3fc7ef" },
	{ id = "rainbow", name = "Rainbow Dice", level = 50, luck = 30, price = 12000000, color = "#ff4dff" },
	-- Kegan, 2026-12-25: the best luck items in roll games reach about x100 ("Three more dice up to
	-- x100"): the endgame dice, cap x10,000 with the last.
	{ id = "cosmic", name = "Cosmic Dice", level = 60, luck = 50, price = 25000000, color = "#4d7bff" },
	{ id = "void", name = "Void Dice", level = 70, luck = 75, price = 60000000, color = "#7a35d6" },
	{ id = "godly", name = "Godly Dice", level = 80, luck = 100, price = 150000000, color = "#ffd23a" },
} :: { { id: string, name: string, level: number, luck: number, price: number, color: string } }
RollOdds.SPEEDS = {
	{ level = 10, every = 25, price = 25000 },
	{ level = 20, every = 20, price = 100000 },
	{ level = 30, every = 15, price = 400000 },
	{ level = 50, every = 12, price = 1500000 },
} :: { { level: number, every: number, price: number } }

-- The luck from the dice owned (0 = none: x1).
function RollOdds.diceLuck(n: number?): number
	local d = RollOdds.DICE[math.clamp(math.floor(n or 0), 0, #RollOdds.DICE)]
	return if d then d.luck else 1
end

-- The luck cap with these dice (x100 with none, x10,000 with the Godly Dice).
function RollOdds.capOf(n: number?): number
	return RollOdds.MAX_LUCK * RollOdds.diceLuck(n)
end

-- Seconds between free rolls with this many Roll Speed upgrades.
function RollOdds.rollEvery(n: number?): number
	local s = RollOdds.SPEEDS[math.clamp(math.floor(n or 0), 0, #RollOdds.SPEEDS)]
	return if s then s.every else RollOdds.ROLL_EVERY
end

-- Potions. luck: the multiplier; seconds: how long one lasts (more of the same adds time);
-- rolls: lasts this many rolls instead. drop: the chance a roll drops one (1 in drop).
RollOdds.POTIONS = {
	{ id = "lucky", name = "Lucky Potion", icon = "🧪", luck = 2, seconds = 300, drop = 50, color = "#3cc85a" },
	{ id = "super", name = "Super Lucky Potion", icon = "⚗️", luck = 5, seconds = 180, drop = 500, color = "#2f8bff" },
	{ id = "mega", name = "Mega Lucky Potion", icon = "🔮", luck = 10, seconds = 120, drop = 2000, color = "#a64dff" },
	{ id = "miracle", name = "Miracle Potion", icon = "🌟", luck = 25, rolls = 1, drop = 5000, color = "#ffb300" },
	-- Kegan, 2026-12-25 ("Go"): the roll games' big moment, crafted at the machine from five
	-- Miracle Potions, x1,000 for one roll (still under the luck cap: the Lucky Dice lift it).
	-- Never drops (drop 0).
	{ id = "heavenly", name = "Heavenly Potion", icon = "👼", luck = 1000, rolls = 1, drop = 0, craft = { from = "miracle", n = 5 }, color = "#ff7ad9" },
} :: { { id: string, name: string, icon: string, luck: number, seconds: number?, rolls: number?, drop: number, color: string, craft: { from: string, n: number }? } }

-- More luck (Kegan's second round, 2026-12-08; kept small so the rare tiers stay rare):
RollOdds.STREAK_LUCK = 0.01 -- per roll in a row (each within STREAK_GAP of the last)...
RollOdds.STREAK_MAX = 1.25 -- ...up to this
RollOdds.STREAK_GAP = 60 -- seconds without a roll ends the streak
RollOdds.KEY_LUCK = 0.01 -- per Golden Key found...
RollOdds.KEY_MAX = 1.2
RollOdds.KEY_MASTER = 1.1 -- the Key Master title, on top
RollOdds.FRIEND_LUCK = 0.05 -- per friend or crewmate in the server...
RollOdds.FRIEND_MAX = 1.2
RollOdds.EVENT_LUCK = 1.5 -- while an hourly hub event is on
RollOdds.LOGIN_LUCK = 0.02 -- per day in a row played...
RollOdds.LOGIN_MAX = 1.2
-- The Lucky Meter: this many rolls in a row with nothing Epic or rarer, and the next roll is one.
RollOdds.PITY = 200
RollOdds.PITY_TIER = "epic"
-- More ways to earn luck (Kegan's fourth round, 2026-12-11: "Build all 6 as shown"):
RollOdds.ROOKIE_LUCK = 2 -- Rookie Luck: a new player's first...
RollOdds.ROOKIE_SECONDS = 7200 -- ...2 hours played
RollOdds.SESSION_LUCK = 0.1 -- Stay Lucky: per SESSION_STEP seconds in the game this visit...
RollOdds.SESSION_STEP = 600
RollOdds.SESSION_MAX = 1.5 -- ...up to this (starts again on the next visit)
RollOdds.RANK_LUCK = 0.01 -- Luck Rank: per RANK_STEP rolls ever (kept for good)...
RollOdds.RANK_STEP = 100
RollOdds.RANK_MAX = 1.5 -- ...up to this (rank 50, 5,000 rolls)
RollOdds.COLLECT_LUCK = 0.005 -- Collector: per different car, skin or aura owned from the roll...
RollOdds.COLLECT_MAX = 1.5
-- The Gold Meter: this many rolls in a row with no Legendary-or-rarer car, and the next one is.
RollOdds.GOLD_PITY = 2000
RollOdds.GOLD_TIER = "legendary"
-- The Jackpot Meter (Kegan's pick, 2026-12-28): this many rolls in a row with no Divine or Ethereal
-- car, and the next one is, each as likely against the others as ever. The machine shows the count.
RollOdds.JACKPOT_PITY = 5000
RollOdds.JACKPOT_TIER = "divine"
-- A race won gives a Lucky Potion, this many a day.
RollOdds.RACE_POTIONS = 3

-- Shiny versions: a pulled car comes in one of these finishes (already painted) this often, luck
-- or not, so a Gold car is exactly 10 times rarer than the car itself. Rarest first.
-- Void and Cosmic (Kegan, 2026-12-11): uneven, far rarer finishes, so a car can be 1 in trillions.
RollOdds.SHINY = {
	{ id = "cosmic", name = "Cosmic", icon = "🌠", times = 2400000000, color = "#ff4fd8" },
	{ id = "void", name = "Void", icon = "🕳️", times = 1500000, color = "#6a1b9a" },
	{ id = "galaxy", name = "Galaxy", icon = "🌌", times = 1000, color = "#7b5cff" },
	{ id = "diamond", name = "Diamond", icon = "💎", times = 100, color = "#7fe3ff" },
	{ id = "gold", name = "Gold", icon = "✨", times = 10, color = "#ffc531" },
} :: { { id: string, name: string, icon: string, times: number, color: string } }

function RollOdds.shiny(id: string?): any
	for _, v in RollOdds.SHINY do
		if v.id == id then
			return v
		end
	end
	return nil
end

-- Which shiny version a pull comes in (nil: the plain car).
function RollOdds.variant(rand: () -> number): string?
	local u = rand()
	for _, v in RollOdds.SHINY do
		local p = 1 / v.times
		if u < p then
			return v.id
		end
		u -= p
	end
	return nil
end

-- The weekly events' auras (shared/EventDefs: 1,500 points in a theme's week). Not in AURA_TIERS,
-- so the machine never rolls them; tierOf still knows them, so they can be owned and worn.
-- ev_fireworks: watching a New Year's Eve fireworks show (shared/Fireworks, Kegan's pick
-- 2026-12-23: cosmetic only, no extra luck).
RollOdds.EVENT_AURAS = { id = "event", name = "Event", x = 0, color = "#ff8a3a", luck = 1, cars = { "ev_inferno", "ev_storm", "ev_frost", "ev_starfall", "ev_fireworks" } } :: Tier
-- The Daily Rewards streak's aura (shared/LoginRewards.MILESTONES: 14 days in a row). Like the
-- events' auras: never rolled, owned and worn like the others, no extra luck.
RollOdds.STREAK_AURAS = { id = "streak", name = "Streak", x = 0, color = "#ff6a2a", luck = 1, cars = { "streakflame" } } :: Tier
-- The secrets' auras (Kegan's OP secret prizes, 2026-12-18): each secret's prize bundle
-- (shared/SideQuests prize.aura) gives its own, with big luck while worn. One tier each (its own
-- luck); never rolled, owned and worn like the others. Harder secrets, more luck.
RollOdds.SECRET_AURAS = {
	{ id = "hellfire", name = "Hellfire", x = 0, color = "#ff3d00", luck = 1.9, secret = true, cars = { "hellfire" } },
	{ id = "toxic", name = "Toxic", x = 0, color = "#7cff3a", luck = 1.65, secret = true, cars = { "toxic" } },
	{ id = "permafrost", name = "Permafrost", x = 0, color = "#7fe3ff", luck = 1.65, secret = true, cars = { "permafrost" } },
	{ id = "shootingstar", name = "Shooting Star", x = 0, color = "#c9a6ff", luck = 1.55, secret = true, cars = { "shootingstar" } },
	{ id = "brass", name = "Brass", x = 0, color = "#e0a83a", luck = 1.5, secret = true, cars = { "brass" } },
	{ id = "wisp", name = "Wisp", x = 0, color = "#9ffff0", luck = 1.5, secret = true, cars = { "wisp" } },
	-- The Skyframe (shared/SideQuests "skyframe"): the crane cab's strongbox. Kegan's pick: x2.
	{ id = "steelstorm", name = "Steelstorm", x = 0, color = "#ffc61a", luck = 2, secret = true, cars = { "steelstorm" } },
	-- The Sky Climb's (the hardest secret): x2.
	{ id = "stratosphere", name = "Stratosphere", x = 0, color = "#9fd3ff", luck = 2, secret = true, cars = { "stratosphere" } },
	-- Last week's #1 in Top Towns (server/Ratings PRIZES[1].aura, Kegan 2026-12-21: x50, "needs to be
	-- OP for incentive"; all luck together still stops at MAX_LUCK): kept for good.
	{ id = "towncrown", name = "Town Crown", x = 0, color = "#ffc93a", luck = 50, secret = true, cars = { "towncrown" } },
	{ id = "carnival", name = "Carnival Lights", x = 0, color = "#ffcf3a", luck = 2, secret = true, cars = { "carnival" } }, -- Hollow Pines Funland
	-- The Shipwreck Cove's (Kegan approved 2026-12-18: x1.4).
	{ id = "tidecaller", name = "Tidecaller", x = 0, color = "#2ec4c4", luck = 1.4, secret = true, cars = { "tidecaller" } },
	{ id = "solarflare", name = "Solar Flare", x = 0, color = "#ffb21a", luck = 1.7, secret = true, cars = { "solarflare" } },
	-- Sandglass City's, under the Sundown Badlands (Kegan approved the plan 2026-12-25: x1.8).
	{ id = "sandveil", name = "Sand Veil", x = 0, color = "#e9b96a", luck = 1.8, secret = true, cars = { "sandveil" } },
	-- Velora 1955's (Kegan approved the plan 2026-12-27, "Build it as planned": x2).
	{ id = "timeslip", name = "Time Slip", x = 0, color = "#ffb84d", luck = 2, secret = true, cars = { "timeslip" } },
	-- Fathom's (Kegan approved the plan 2026-12-27, "Build it as planned": x2).
	{ id = "lanterntide", name = "Lantern Tide", x = 0, color = "#ffb23a", luck = 2, secret = true, cars = { "lanterntide" } },
	-- Grimsworth Manor's (Kegan approved the plan 2026-12-25, "Build it as planned": x2).
	{ id = "poltergeist", name = "Poltergeist", x = 0, color = "#b99cff", luck = 2, secret = true, cars = { "poltergeist" } },
	-- Snowcrest Peaks' Comet Vault (Kegan approved the plan 2026-12-26, "Build it as planned": x1.8).
	{ id = "frosthalo", name = "Frost Halo", x = 0, color = "#a8f0ff", luck = 1.8, secret = true, cars = { "frosthalo" } },
	-- Station 13's, the Citywide Mystery (Kegan approved the plan 2026-12-27, "Build it as planned": x1.8).
	{ id = "nightsignal", name = "Night Signal", x = 0, color = "#1fd873", luck = 1.8, secret = true, cars = { "nightsignal" } },
	-- The cliff lab's (Kegan approved the plan 2026-12-27, "Build it as planned": x1.9).
	{ id = "freefall", name = "Free Fall", x = 0, color = "#a970ff", luck = 1.9, secret = true, cars = { "freefall" } },
	-- The Temple of the Stone Serpent's (Kegan approved the plan 2026-12-27, "Build it as planned": x2).
	{ id = "emeraldcoil", name = "Emerald Coil", x = 0, color = "#23d98a", luck = 2, secret = true, cars = { "emeraldcoil" } },
	-- Blackgull Prison's (shared/SideQuests "blackgull"): the Contraband driven home.
	{ id = "searchlight", name = "Searchlight", x = 0, color = "#ffe08a", luck = 2, secret = true, cars = { "searchlight" } },
	-- Canary Deep's, the abandoned mine (shared/SideQuests "canarydeep"): The Motherlode ridden out.
	{ id = "gemvein", name = "Gem Vein", x = 0, color = "#d86bff", luck = 1.9, secret = true, cars = { "gemvein" } },
	-- Mount Ember's hidden forge (Kegan approved the plan 2026-12-29, "Build it as planned": x1.9).
	{ id = "firefall", name = "Firefall", x = 0, color = "#ff6a14", luck = 1.9, secret = true, cars = { "firefall" } },
	-- The Velora Motor Museum's after dark (shared/MotorNight): the Masquerade driven out into the sunrise.
	{ id = "nightparade", name = "Night Parade", x = 0, color = "#c58bff", luck = 2, secret = true, cars = { "nightparade" } },
	-- The Breakaway's (shared/Breakaway): the car nobody can catch, caught. (Kegan approved x2 with the
	-- plan, 2026-12-29.)
	{ id = "flyingsparks", name = "Flying Sparks", x = 0, color = "#ffb020", luck = 2, secret = true, cars = { "flyingsparks" } },
	-- Fishing's MASTER ANGLER prize, every one of the 24 fish (shared/Fishing.MILESTONES; Kegan
	-- approved x1.5 with the fishing plan, 2026-12-24).
	{ id = "undertow", name = "Undertow", x = 0, color = "#1f8fd6", luck = 1.5, secret = true, cars = { "undertow" } },
	-- The Midnight Museum's (Kegan approved 2026-12-18, "Build it as proposed": x1.85).
	{ id = "moonlight", name = "Moonlight", x = 0, color = "#b7c9ff", luck = 1.85, secret = true, cars = { "moonlight" } },
	-- The Phantom of the Highway's (Kegan approved 2026-12-18, "Build it as proposed": x1.75).
	{ id = "spectre", name = "Spectre", x = 0, color = "#9fe8ff", luck = 1.75, secret = true, cars = { "spectre" } },
	-- Bunker 9's (Kegan approved 2026-12-18, "Build it as proposed": x1.8).
	{ id = "staticfield", name = "Static", x = 0, color = "#4dff88", luck = 1.8, secret = true, cars = { "staticfield" } },
	-- The Keeper's Pipes' (Kegan picked the full prize 2026-12-21: x1.5).
	{ id = "lamplight", name = "Lamplight", x = 0, color = "#ffc070", luck = 1.5, secret = true, cars = { "lamplight" } },
	-- The Midnight Run's (Kegan picked the small secret bundle 2026-12-21: x1.5).
	{ id = "taillights", name = "Tail Lights", x = 0, color = "#ff2a3a", luck = 1.5, secret = true, cars = { "taillights" } },
	-- The Endless Depths' Abyss Chest (shared/Depths.AURA, from floor 30, very rare): x1.3.
	{ id = "abyssal", name = "Abyssal", x = 0, color = "#b45bff", luck = 1.3, secret = true, cars = { "abyssal" } },
	-- The Endless Depths' milestones (shared/Depths.MILESTONES; Kegan approved 2026-12-23): floor 25
	-- (x1.5) and floor 100 (x2).
	{ id = "deepglow", name = "Deep Glow", x = 0, color = "#2fe6b0", luck = 1.5, secret = true, cars = { "deepglow" } },
	{ id = "eventhorizon", name = "Event Horizon", x = 0, color = "#ffb457", luck = 2, secret = true, cars = { "eventhorizon" } },
	-- The Daily Treasure Hunt's (shared/TreasureHunt.MILESTONES: 25 chests found; Kegan approved
	-- 2026-12-23, "Build it as planned": x1.5).
	{ id = "golddust", name = "Gold Dust", x = 0, color = "#ffcf4a", luck = 1.5, secret = true, cars = { "golddust" } },
	-- Barn finds' (shared/BarnFinds.MILESTONES: 15 finds towed home; Kegan approved the aura
	-- 2026-12-24, "Build it as planned": x1.3).
	{ id = "rustdust", name = "Rust Dust", x = 0, color = "#d9783a", luck = 1, secret = true, cars = { "rustdust" } },
	-- The story's Chapter 3, Under the City (shared/Story; Kegan approved 2026-12-24, "Build it as
	-- shown": x1.3).
	{ id = "sewerglow", name = "Sewer Glow", x = 0, color = "#5ce07a", luck = 1.3, secret = true, cars = { "sewerglow" } },
	-- The story's Chapter 5, King of Velora (shared/Story; Kegan approved 2026-12-24, "Build it
	-- as shown": the Crown aura, x1.7; id "kingscrown": "crown" is the Divine roll's).
	{ id = "kingscrown", name = "Crown", x = 0, color = "#ffcf4a", luck = 1.7, secret = true, cars = { "kingscrown" } },
	-- After Dark's Feared rank (shared/AfterDark.RANKS; Kegan approved 2026-12-24, "Build it as
	-- shown": x1.3).
	{ id = "owleyes", name = "Owl Eyes", x = 0, color = "#ffb020", luck = 1.3, secret = true, cars = { "owleyes" } },
	-- The Scrapyard Bowl's 50 derby wins (shared/DerbyRules.MILESTONES; Kegan approved 2026-12-25,
	-- "Build it as shown": x1.3).
	{ id = "scrapsparks", name = "Scrap Sparks", x = 0, color = "#ff8a1a", luck = 1.3, secret = true, cars = { "scrapsparks" } },
	-- Storm chasing's 25 core punches (shared/Storms.MILESTONES; Kegan approved 2026-12-25, "Build
	-- it as planned": x1.3).
	{ id = "stormeye", name = "Eye of the Storm", x = 0, color = "#7f9bb8", luck = 1.3, secret = true, cars = { "stormeye" } },
	-- Owning all six businesses (shared/Business.MILESTONES; Kegan approved 2026-12-25, "Build it as
	-- planned": x1.3).
	{ id = "midas", name = "Midas", x = 0, color = "#ffc94a", luck = 1.3, secret = true, cars = { "midas" } },
	-- The Explorer's Book's, for every page (shared/ExplorerBook BOOK; Kegan's OK 2026-12-23: x2).
	{ id = "wayfinder", name = "Wayfinder", x = 0, color = "#3fd0c9", luck = 2, secret = true, cars = { "wayfinder" } },
} :: { any }

-- A duplicate pays back this share of the car's price (coins; gems for a car sold for gems).
-- 5% until 2026-12-15: duplicates paid several times a new town's income (Kegan picked 2%).
RollOdds.DUPE_SHARE = 0.02

function RollOdds.potion(id: string): any
	for _, p in RollOdds.POTIONS do
		if p.id == id then
			return p
		end
	end
	return nil
end

-- The tier a car is in, or nil if it isn't in the machine.
function RollOdds.tierOf(model: string, pool: string?): Tier?
	for _, t in tiersOf(pool) do
		if table.find(t.cars, model) then
			return t
		end
	end
	-- The weekly events' auras: owned and worn like the others, never rolled.
	if pool == "auras" and table.find(RollOdds.EVENT_AURAS.cars, model) then
		return RollOdds.EVENT_AURAS
	end
	if pool == "auras" and table.find(RollOdds.STREAK_AURAS.cars, model) then
		return RollOdds.STREAK_AURAS
	end
	if pool == "auras" then
		for _, t in RollOdds.SECRET_AURAS do
			if table.find(t.cars, model) then
				return t
			end
		end
	end
	return nil
end

-- The permanent luck from a player's level.
function RollOdds.levelLuck(level: number): number
	return 1 + RollOdds.LEVEL_LUCK * math.max(0, level)
end

-- Every multiplier that applies to a roll, and the total (capped). bits: "level", "lucky",
-- "super", "miracle", "bonus", "server" (only the ones that are on).
export type Luck = { total: number, raw: number, cap: number, bits: { { id: string, luck: number } } }
-- extra: { streak = rolls in a row so far, keys = Golden Keys found, keyMaster, friends = friends
-- or crewmates in the server, event = a hub event is on, login = days in a row played }.
export type Extra = { streak: number?, keys: number?, keyMaster: boolean?, friends: number?, event: boolean?, login: number?, aura: string?, rookie: boolean?, session: number?, rolled: number?, collected: number?, dice: number? }

-- Stay Lucky's luck after `seconds` in the game this visit (+10% every 10 minutes, to x1.5).
function RollOdds.sessionLuck(seconds: number): number
	return math.min(RollOdds.SESSION_MAX, 1 + RollOdds.SESSION_LUCK * math.floor(math.max(0, seconds) / RollOdds.SESSION_STEP))
end

-- The Luck Rank after `rolls` rolls ever (rank 0 up), and its luck (+1% a rank, to x1.5).
function RollOdds.rankOfRolls(rolls: number): number
	local top = math.floor((RollOdds.RANK_MAX - 1) / RollOdds.RANK_LUCK + 0.5)
	return math.min(top, math.floor(math.max(0, rolls) / RollOdds.RANK_STEP))
end
function RollOdds.rankLuck(rolls: number): number
	return 1 + RollOdds.RANK_LUCK * RollOdds.rankOfRolls(rolls)
end

function RollOdds.luck(level: number, potions: { [string]: boolean }, bonus: boolean, server: boolean, extra: Extra?): Luck
	local bits = { { id = "level", luck = RollOdds.levelLuck(level) } }
	local e: Extra = extra or {}
	local function add(id: string, v: number)
		if v > 1 then
			table.insert(bits, { id = id, luck = v })
		end
	end
	add("streak", math.min(RollOdds.STREAK_MAX, 1 + RollOdds.STREAK_LUCK * (e.streak or 0)))
	add("keys", math.min(RollOdds.KEY_MAX, 1 + RollOdds.KEY_LUCK * (e.keys or 0)))
	add("keyMaster", if e.keyMaster then RollOdds.KEY_MASTER else 1)
	add("friends", math.min(RollOdds.FRIEND_MAX, 1 + RollOdds.FRIEND_LUCK * (e.friends or 0)))
	add("event", if e.event then RollOdds.EVENT_LUCK else 1)
	add("login", math.min(RollOdds.LOGIN_MAX, 1 + RollOdds.LOGIN_LUCK * (e.login or 0)))
	add("rookie", if e.rookie then RollOdds.ROOKIE_LUCK else 1)
	add("session", RollOdds.sessionLuck(e.session or 0))
	add("rank", RollOdds.rankLuck(e.rolled or 0))
	add("collector", math.min(RollOdds.COLLECT_MAX, 1 + RollOdds.COLLECT_LUCK * (e.collected or 0)))
	add("dice", RollOdds.diceLuck(e.dice))
	local aura = if e.aura then RollOdds.tierOf(e.aura, "auras") else nil
	add("aura", if aura then (aura :: any).luck or 1 else 1)
	for _, p in RollOdds.POTIONS do
		if potions[p.id] then
			table.insert(bits, { id = p.id, luck = p.luck })
		end
	end
	if bonus then
		table.insert(bits, { id = "bonus", luck = RollOdds.BONUS_LUCK })
	end
	if server then
		table.insert(bits, { id = "server", luck = RollOdds.SERVER_LUCK })
	end
	local raw = 1
	for _, b in bits do
		raw *= b.luck
	end
	local cap = RollOdds.capOf(e.dice)
	return { total = math.min(raw, cap), raw = raw, cap = cap, bits = bits }
end

-- The exact chance of each tier and of each single car in it, at this luck:
-- { [tierId] = { tier = p, car = p } }. Rarest first, each car takes luck / X of the roll; once
-- those add up to the whole roll the commoner cars get what's left (often nothing at huge luck).
function RollOdds.chances(luck: number, pool: string?): { [string]: { tier: number, car: number } }
	local out = {}
	local left = 1
	for _, t in tiersOf(pool) do
		local n = #t.cars
		local pTier = if t.x > 0 then math.min(left, n * luck / t.x) else left
		out[t.id] = { tier = pTier, car = pTier / n }
		left -= pTier
	end
	return out
end

-- A chance as "1 in X" (X rounded: 1 in 9.6 -> 10, 1 in 24,987 -> 24,987).
function RollOdds.oneIn(p: number): number
	if p <= 0 then
		return math.huge
	end
	return math.max(1, math.floor(1 / p + 0.5))
end

-- A car's shown base number: its tier's X, or the Commons' real 1 in X at no luck.
function RollOdds.baseX(t: Tier, pool: string?): number
	if t.x > 0 then
		return t.x
	end
	return RollOdds.oneIn(RollOdds.chances(1, pool)[t.id].car)
end

-- 25000000 -> "25,000,000".
function RollOdds.commas(n: number): string
	local s = tostring(math.floor(n))
	while true do
		local nxt, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
		s = nxt
		if k == 0 then
			return s
		end
	end
end

-- 25000000 -> "25M", 2500 -> "2.5K", 1e9 -> "1B", 250 -> "250" (Kegan: K/M/B wherever odds show).
function RollOdds.short(n: number): string
	local units: { { size: number, mark: string } } = {
		{ size = 1e27, mark = "Oc" },
		{ size = 1e24, mark = "Sp" },
		{ size = 1e21, mark = "Sx" },
		{ size = 1e18, mark = "Qi" },
		{ size = 1e15, mark = "Qa" },
		{ size = 1e12, mark = "T" },
		{ size = 1e9, mark = "B" },
		{ size = 1e6, mark = "M" },
		{ size = 1e3, mark = "K" },
	}
	for _, u in units do
		if n >= u.size then
			local v = math.floor(n / u.size * 10 + 0.5) / 10
			-- (999,950 rounds up to "1000K": say "1M".)
			if v >= 1000 and u.mark ~= "Oc" then
				return RollOdds.short(v * u.size)
			end
			return (if v == math.floor(v) then tostring(math.floor(v)) else string.format("%.1f", v)) .. u.mark
		end
	end
	return RollOdds.commas(n)
end

-- The exact chances of the roll a full meter gives (RollOdds.roll with atLeast): a car of that tier
-- or rarer for sure, in the same proportions as a normal roll. Same shape as chancesAll.
function RollOdds.chancesFull(luck: number, atLeast: string): { [string]: { [string]: { tier: number, car: number } } }
	local out: { [string]: { [string]: { tier: number, car: number } } } = { cars = {}, skins = {}, auras = {} }
	for _, kind in RollOdds.KINDS do
		for _, t in tiersOf(kind) do
			out[kind][t.id] = { tier = 0, car = 0 }
		end
	end
	local c = RollOdds.chances(luck, "cars")
	local total, last = 0, 0
	for i, t in RollOdds.TIERS do
		total += c[t.id].tier
		if t.id == atLeast then
			last = i
			break
		end
	end
	for i = 1, last do
		local id = RollOdds.TIERS[i].id
		out.cars[id] = { tier = c[id].tier / total, car = c[id].car / total }
	end
	return out
end

-- Which full meter the next roll of the machine uses, if any: the tier it gives (or rarer).
function RollOdds.fullMeter(jackpot: number, gold: number, dry: number): string?
	if jackpot >= RollOdds.JACKPOT_PITY then
		return RollOdds.JACKPOT_TIER
	elseif gold >= RollOdds.GOLD_PITY then
		return RollOdds.GOLD_TIER
	elseif dry >= RollOdds.PITY then
		return RollOdds.PITY_TIER
	end
	return nil
end

-- A random number in [0, 1) fine enough for a 1 in a quintillion: one number's steps are too coarse
-- that close to 0, so a very low one is drawn again, evenly, inside its own small range. Every
-- chance stays exactly the one shown.
local LOW = 2 ^ -20
function RollOdds.fine(rand: () -> number): number
	local u = rand()
	return if u < LOW then LOW * rand() else u
end

-- One roll at this luck. rand() returns [0, 1). Returns the car and its tier.
-- atLeast: a tier id; the roll is then one of that tier or rarer (the Lucky Meter), in the same
-- proportions as a normal roll.
function RollOdds.roll(luck: number, rand: () -> number, atLeast: string?, pool: string?): (string, Tier)
	local tiers = tiersOf(pool)
	local c = RollOdds.chances(luck, pool)
	local u = RollOdds.fine(rand)
	if atLeast then
		local total = 0
		for _, t in tiers do
			total += c[t.id].tier
			if t.id == atLeast then
				break
			end
		end
		u *= total
	end
	local pick = tiers[#tiers]
	if atLeast then
		for _, t in tiers do
			if t.id == atLeast then
				pick = t
			end
		end
	end
	for _, t in tiers do
		local p = c[t.id].tier
		if u < p then
			pick = t
			break
		end
		u -= p
	end
	return pick.cars[math.floor(rand() * #pick.cars) + 1], pick
end

-- ── One roll for everything (Kegan, 2026-12-09: "Keep every 1 in X the same") ─────────────
-- Each roll checks every car, skin and aura above the commonest tier of its kind at its own
-- "1 in X" (luck divides X), rarest first; if none hits, the rest of the roll is a Common car, a
-- Rare skin or a Glow aura, shared out by FILL.
RollOdds.KINDS = { "cars", "skins", "auras" }
RollOdds.FILL = { cars = 0.6, skins = 0.25, auras = 0.15 } :: { [string]: number }

-- The exact chance of each tier of each kind on one roll at this luck:
-- { [kind] = { [tierId] = { tier = p, car = p } } }.
function RollOdds.chancesAll(luck: number): { [string]: { [string]: { tier: number, car: number } } }
	local rare = {}
	for _, kind in RollOdds.KINDS do
		for _, t in tiersOf(kind) do
			if t.x > 0 then
				table.insert(rare, { kind = kind, t = t })
			end
		end
	end
	-- Rarest first (a steady order for ties).
	table.sort(rare, function(a, b)
		if a.t.x ~= b.t.x then
			return a.t.x > b.t.x
		end
		return a.kind < b.kind
	end)
	local out: { [string]: { [string]: { tier: number, car: number } } } = { cars = {}, skins = {}, auras = {} }
	local left = 1
	for _, r in rare do
		local n = #r.t.cars
		local p = math.min(left, n * luck / r.t.x)
		out[r.kind][r.t.id] = { tier = p, car = p / n }
		left -= p
	end
	for _, kind in RollOdds.KINDS do
		local tiers = tiersOf(kind)
		local t = tiers[#tiers]
		local p = left * RollOdds.FILL[kind]
		out[kind][t.id] = { tier = p, car = p / #t.cars }
	end
	return out
end

-- The shown base "1 in X" of an item on the one roll: its tier's X, or the fill's real share.
function RollOdds.baseXAll(t: Tier, kind: string): number
	if t.x > 0 then
		return t.x
	end
	return RollOdds.oneIn(RollOdds.chancesAll(1)[kind][t.id].car)
end

-- One roll for everything. Returns the kind, the item and its tier.
function RollOdds.rollAll(luck: number, rand: () -> number): (string, string, Tier)
	local c = RollOdds.chancesAll(luck)
	local u = RollOdds.fine(rand)
	local all = {}
	for _, kind in RollOdds.KINDS do
		for _, t in tiersOf(kind) do
			table.insert(all, { kind = kind, t = t, p = c[kind][t.id].tier })
		end
	end
	local pick = all[#all]
	for _, e in all do
		if u < e.p then
			pick = e
			break
		end
		u -= e.p
	end
	return pick.kind, pick.t.cars[math.floor(rand() * #pick.t.cars) + 1], pick.t
end

-- Whether a roll drops a potion (each checked on its own, rarest first; at most one).
function RollOdds.drop(rand: () -> number): string?
	for i = #RollOdds.POTIONS, 1, -1 do
		local p = RollOdds.POTIONS[i]
		if p.drop > 0 and rand() < 1 / p.drop then
			return p.id
		end
	end
	return nil
end

-- What a level up from `from` to `to` gives: a Super Lucky Potion on every 5th level, a Miracle
-- Potion on levels 10, 20, 30 and 40.
function RollOdds.levelPotions(from: number, to: number): { string }
	local out = {}
	for lv = from + 1, to do
		if lv % 5 == 0 then
			table.insert(out, "super")
		end
		if lv % 10 == 0 and lv <= 40 then
			table.insert(out, "miracle")
		end
	end
	return out
end

return RollOdds
