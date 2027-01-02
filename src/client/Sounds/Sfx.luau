--!strict
-- The game's sound effects: Kegan's recordings of the web game's own (lib/sound.ts, arcadeSound.ts,
-- wheelSfx.ts, crateOpenSfx.ts), all in one uploaded sprite (tools/audio/build.mjs), each played
-- from its part with a PlaybackRegion. The calls match the web's, so a screen ported from the web
-- plays the same sound at the same moment:
--
--   Sfx.click()  Sfx.coin()  Sfx.coins(n)  Sfx.buy()  Sfx.error()  Sfx.levelUp()  Sfx.win()  Sfx.lose()
--   Sfx.menuOpen()  Sfx.menuClose()  Sfx.tab()  Sfx.equip()  Sfx.countdown(go)  Sfx.shift(good)
--   Sfx.boost()  Sfx.horn(body)  Sfx.bulldoze(rock) ...
--   Sfx.rescue.reveal(tier)  Sfx.crate.open(crateId)  Sfx.wheel.win(tier)  Sfx.arcade.crash() ...
--
-- Sounds the store's actions make on the server (the web store's sfx.* calls) come back with the
-- town's snapshot and play here (Sfx.heard), so buying, collecting or levelling up sounds as on the web.
-- Everything goes through the Effects group (the Menu's Effects slider; the Sound switch mutes it).

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Assets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AudioAssets")) :: any
local Mixer = require(script.Parent.Mixer)

local Sfx = {}

-- Kegan (2026-12-14): the newer sounds sit soft and in the background, never the main focus. The
-- web game's own recordings (the sfx sprite: clicks, coins, level ups...) play as recorded; the
-- newer features' sounds (the features sprite) play at SOFT of that.
Sfx.SOFT = 0.55
-- The same sound started again this soon after itself is dropped: two copies a few milliseconds
-- apart phase into a harsh, doubled click.
Sfx.AGAIN = 0.06
-- A sound cut short (opts.length) fades out over this, so it never stops with a click.
Sfx.TAIL = 0.12
-- When (os.clock) a sound last played: a button whose handler made one doesn't click too (UIMotion).
Sfx.lastAt = -math.huge

local SPRITE = Assets.sprites.sfx
-- The newer features' own sounds (tools/audio/synth.mjs): Lucky Roll, keys, trades, events...
local FEATURES = Assets.sprites.features or { id = 0, regions = {} }
-- The tornado's (client/Storms).
local STORM = Assets.sprites.storm or { id = 0, regions = {} }
-- Blackgull Prison's (client/Prison).
local PRISON = Assets.sprites.prison or { id = 0, regions = {} }
-- Canary Deep's (client/Mine).
local MINE = Assets.sprites.mine or { id = 0, regions = {} }
-- The exhaust's crackles (client/Exhaust, tools/audio/exhaustfx.py).
local EXHAUST = Assets.sprites.exhaust or { id = 0, regions = {} }
-- Players' footsteps (client/Footsteps, tools/audio/stepfx.py).
local STEPS = Assets.sprites.steps or { id = 0, regions = {} }
-- Softer remakes of everyday sounds (tools/audio/softfx.py; Kegan picked them, 2026-12-28), under the
-- names of the ones they replace. The old ones stay as the fallback until this sprite is uploaded.
local SOFTER = Assets.sprites.soft or { id = 0, regions = {} }
local loaded = false

-- Loads the sprites once, so the first click isn't silent while they download.
function Sfx.preload()
	if loaded then
		return
	end
	loaded = true
	local list = {}
	for _, sp in { SOFTER, SPRITE, FEATURES, STEPS } do
		local s = if sp.id ~= 0 then Mixer.sound(sp.id, Mixer.effects, "SfxSprite") else nil
		if s then
			table.insert(list, s)
		end
	end
	if #list > 0 then
		task.spawn(function()
			pcall(ContentProvider.PreloadAsync, ContentProvider, list)
		end)
	end
end

local againAt: { [string]: number } = {}

-- Which sprite holds a sound, and where in it.
local function find(name: string): (any, any)
	local part = if SOFTER.id ~= 0 then SOFTER.regions[name] else nil
	if part then
		return SOFTER, part
	end
	part = SPRITE.regions[name]
	if part then
		return SPRITE, part
	end
	part = FEATURES.regions[name]
	if part then
		return FEATURES, part
	end
	part = STORM.regions[name]
	if part then
		return STORM, part
	end
	part = PRISON.regions[name]
	if part then
		return PRISON, part
	end
	part = MINE.regions[name]
	if part then
		return MINE, part
	end
	part = EXHAUST.regions[name]
	if part then
		return EXHAUST, part
	end
	part = STEPS.regions[name]
	if part then
		return STEPS, part
	end
	return nil, nil
end
Sfx.find = find

-- Plays one sound from the sprites: `name` is its recording's name ("coin", "crate-open-gold").
-- opts: volume (1 = as recorded), speed (pitch and pace), length (cut it short, s), group, and
-- at: a part or attachment to play it from (heard louder near it, as in the world).
-- Returns the Sound playing, or nil when it isn't uploaded yet or there's no such sound.
function Sfx.play(name: string, opts: { volume: number?, speed: number?, length: number?, group: SoundGroup?, at: Instance? }?): Sound?
	local sp, part = find(name)
	if not part then
		return nil
	end
	local o = opts or {}
	local now = os.clock()
	if againAt[name] and now - againAt[name] < Sfx.AGAIN then
		return nil
	end
	againAt[name] = now
	local s = Mixer.sound(sp.id, o.group or Mixer.effects, name)
	if not s then
		return nil
	end
	if o.at then
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 20
		s.RollOffMaxDistance = 260
		s.Parent = o.at
	end
	local length = if o.length then math.min(o.length, part.length) else part.length
	Mixer.region(s, part.start, length)
	local speed = o.speed or 1
	s.PlaybackSpeed = speed
	local volume = (o.volume or 1) * (if sp == FEATURES or (sp == SOFTER and FEATURES.regions[name]) then Sfx.SOFT else 1)
	s.Volume = volume
	s:Play()
	-- Cut short: fade its last moment out rather than stop it mid-wave.
	if length < part.length - 0.01 and length / speed > Sfx.TAIL * 2 then
		task.delay(length / speed - Sfx.TAIL, function()
			if s.Parent then
				TweenService:Create(s, TweenInfo.new(Sfx.TAIL, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Volume = 0 }):Play()
			end
		end)
	end
	-- (Not the exhaust's: those come by themselves, and a button pressed then still clicks.)
	if sp ~= EXHAUST then
		Sfx.lastAt = os.clock()
	end
	task.delay(length / speed + 0.5, function()
		s:Destroy()
	end)
	return s
end

-- The web keeps some sounds from piling up (menus flicking open and shut, a burst of messages).
local last: { [string]: number } = {}
local function throttled(key: string, ms: number): boolean
	local now = os.clock() * 1000
	if last[key] and now - last[key] < ms then
		return true
	end
	last[key] = now
	return false
end

local function plain(name: string, key: string?, ms: number?)
	return function()
		if key and ms and throttled(key, ms) then
			return
		end
		Sfx.play(name)
	end
end

-- lib/sound.ts sfx
Sfx.click = plain("click")
Sfx.coin = plain("coin")
-- Collect All: a cascade of coins (the recording is the long one).
Sfx.coins = function(_n: number?)
	Sfx.play("coins")
end
Sfx.start = plain("start")
-- Bulldozing wild land: a boulder's crunch or a tree's crack and fall.
Sfx.bulldoze = function(rock: boolean?)
	Sfx.play(if rock then "bulldoze-rock" else "bulldoze-tree")
end
Sfx.sweep = function(_collected: number?, _started: number?, _fixed: number?)
	Sfx.play("sweep")
end
Sfx.challenge = plain("challenge")
Sfx.menuOpen = plain("menu-open", "menu", 120)
Sfx.menuClose = plain("menu-close", "menu", 120)
Sfx.tab = plain("tab", "tab", 60)
Sfx.equip = plain("equip", "equip", 150)
Sfx.notify = plain("notify", "notify", 1500)
Sfx.message = plain("message", "message", 4000)
Sfx.send = plain("send", "send", 150)
Sfx.reward = plain("reward", "reward", 300)
Sfx.unlock = plain("unlock", "unlock", 600)
Sfx.step = plain("step")
Sfx.error = plain("error")
Sfx.levelUp = plain("level-up")
Sfx.dispatch = function(_n: number?)
	Sfx.play("dispatch")
end
Sfx.buy = plain("buy")
-- A car's horn; the ice cream truck plays its jingle instead.
Sfx.horn = function(body: string?)
	Sfx.play(if body == "icecream" then "horn-icecream" else "horn")
end
-- A soft chime on a clean shift (a missed one makes no sound).
Sfx.shift = function(good: boolean?)
	if good then
		Sfx.play("shift")
	end
end
Sfx.win = plain("win")
Sfx.lose = plain("lose")
Sfx.putt = plain("putt")
Sfx.jet = plain("jet")
Sfx.boost = plain("boost")
-- The race lights: a beep for each red, a higher one on GO.
Sfx.countdown = function(go: boolean?)
	Sfx.play(if go then "countdown-go" else "countdown")
end

-- Rusty's Rescue (rescueSfx). tier: "nothing" | "small" | "common" | "scarce" | "rare".
Sfx.rescue = {
	go = plain("rescue-go"),
	-- The ground rumbling as the magnet digs, for len seconds; rarer finds rumble harder.
	rumble = function(tier: string?, len: number?)
		Sfx.play(if tier == "rare" or tier == "scarce" then "rescue-rumble-rare" else "rescue-rumble", { length = len })
	end,
	reveal = function(tier: string?)
		Sfx.play(`rescue-reveal-{tier or "common"}`)
	end,
	clunk = plain("rescue-clunk"),
	land = function(car: boolean?)
		Sfx.play(if car then "rescue-land-car" else "rescue-land")
	end,
	-- A glockenspiel tick per step of the count, a semitone higher each time (up to an octave).
	tick = function(n: number?)
		Sfx.play("rescue-tick", { speed = 2 ^ (math.min(n or 0, 12) / 12) })
	end,
	home = plain("rescue-home"),
	fanfare = function(big: boolean?)
		Sfx.play(if big then "rescue-fanfare-big" else "rescue-fanfare")
	end,
}

-- The Crate Depot (crateSfx, crateOpenSfx.ts).
Sfx.crate = {
	-- The crate shaking before it opens, for len seconds.
	charge = function(len: number?)
		Sfx.play("crate-charge", { length = len })
	end,
	-- tier 0 (common) to 3 (the rarest); coins: a coin prize (tier 0 only).
	reveal = function(tier: number?, coins: boolean?)
		local t = math.clamp(tier or 0, 0, 3)
		Sfx.play(if t == 0 and coins then "crate-reveal-coins" else `crate-reveal-{t + 1}`)
	end,
	-- The crate bursting open: "street", "garage", "gold" or "diamond".
	open = function(crate: string?)
		Sfx.play(`crate-open-{crate or "street"}`)
	end,
}

-- The prize wheel (wheelSfx.ts). speed: 0 (crawling) to 1 (full spin): fast ticks are higher and
-- quieter. tier: "common" | "uncommon" | "rare" | "epic" | "legendary".
Sfx.wheel = {
	tick = function(speed: number?)
		local s = math.clamp(speed or 0, 0, 1)
		Sfx.play("wheel-tick", { speed = (1500 + s * 500) / 1500, volume = (0.05 + (1 - s) * 0.05) / 0.1 })
	end,
	win = function(tier: string?)
		Sfx.play(`wheel-win-{tier or "common"}`)
	end,
}

-- The arcade games' sounds (arcadeSound.ts).
Sfx.arcade = {
	crash = plain("arcade-crash"),
	bump = plain("arcade-bump"),
	siren = plain("arcade-siren"),
	wrench = plain("arcade-wrench"),
	buzz = plain("arcade-buzz"),
	-- pitch: 1 as recorded; higher for a run of pickups.
	ding = function(pitch: number?)
		Sfx.play("arcade-ding", { speed = pitch or 1 })
	end,
	-- Scrubbing and squealing vary a little each time on the web.
	scrub = function()
		Sfx.play("arcade-scrub", { speed = 0.9 + math.random() * 0.25 })
	end,
	splash = plain("arcade-splash"),
	fuel = plain("arcade-fuel"),
	land = plain("arcade-land"),
	squeal = function()
		Sfx.play("arcade-squeal", { speed = 0.95 + math.random() * 0.12 })
	end,
	air = plain("arcade-air"),
	gun = plain("arcade-gun"),
	-- An engine rev, secs long (cut short when less than the recording).
	rev = function(secs: number?)
		Sfx.play("arcade-rev", { length = secs })
	end,
}

-- ── The newer features (tools/audio/synth.mjs) ────────────────────────────────────────────

-- Lucky Roll. tier: a RollOdds tier id ("common" ... "divine").
Sfx.roll = {
	pull = plain("roll-pull"),
	-- One name flicking past on the reel; speed 0 (crawling) to 1 (full spin).
	tick = function(speed: number?)
		local s = math.clamp(speed or 0, 0, 1)
		Sfx.play("roll-tick", { speed = 0.9 + s * 0.35 })
	end,
	-- Tension under the reel's last stretch before a big pull (len: how long until the reveal).
	riser = function(len: number?)
		Sfx.play("roll-riser", { length = len })
	end,
	reveal = function(tier: string?)
		if not Sfx.play(`roll-reveal-{tier or "common"}`) then
			Sfx.play("roll-reveal-common")
		end
	end,
	shiny = plain("roll-shiny"),
	potion = plain("potion"),
	-- Luck going up for everyone here (a big pull's server boost).
	luckUp = plain("luck-up", "luck-up", 3000),
	aura = plain("aura", "aura", 400),
	-- Someone in the server pulled Legendary or better.
	shout = plain("shout", "shout", 2000),
}
-- A Golden Key picked up.
Sfx.key = plain("key-found")
-- A title earned: Key Master, Advent Champion, Boss Slayer.
Sfx.title = plain("title", "title", 3000)
-- The Trading Post.
Sfx.trade = {
	request = plain("trade-request", "trade-request", 1500),
	put = plain("trade-put", "trade-put", 60),
	ready = function(on: boolean?)
		Sfx.play(if on == false then "trade-unready" else "trade-ready")
	end,
	tick = plain("trade-tick"),
	done = plain("trade-done"),
	cancel = plain("trade-cancel", "trade-cancel", 800),
}
-- The hourly Hub events: the bell as one starts; the snowball fight.
Sfx.event = {
	bell = plain("event-bell", "event-bell", 5000),
	throw = plain("snow-throw", "snow-throw", 80),
	-- A snowball landing; at: where (heard from there), or on you.
	hit = function(at: Instance?)
		Sfx.play("snow-hit", { at = at, speed = 0.9 + math.random() * 0.2 })
	end,
}
-- The Advent Calendar's door opening.
Sfx.advent = plain("advent-open")
-- The stunt park: a flip or the loop, and a clean landing.
Sfx.stunt = {
	trick = function()
		Sfx.play("stunt-trick", { speed = 0.92 + math.random() * 0.16 })
	end,
	perfect = plain("stunt-perfect", "stunt-perfect", 400),
}
-- Car Soccer (played from the ball, so it's heard around the pitch).
Sfx.soccer = {
	kick = function(at: Instance?, hard: number?)
		local h = math.clamp(hard or 0.5, 0, 1)
		Sfx.play("ball-kick", { at = at, volume = 0.5 + 0.5 * h, speed = 1.1 - 0.2 * h })
	end,
	goal = function(at: Instance?)
		Sfx.play("goal", { at = at })
	end,
	whistle = function(at: Instance?)
		Sfx.play("whistle", { at = at })
	end,
}
-- Motor Row: a shop's door bell, the car wash, the paint shop's spray.
Sfx.shop = {
	bell = plain("shop-bell", "shop-bell", 1500),
	wash = plain("car-wash", "car-wash", 1500),
	spray = plain("paint-spray", "paint-spray", 600),
}
-- The weekly boss rolling up.
Sfx.boss = plain("boss", "boss", 2000)
-- Reward bursts (client/Juice): a party popper with the confetti, a twinkle with the sparkles.
Sfx.confetti = plain("confetti", "confetti", 500)
Sfx.sparkle = plain("sparkle", "sparkle", 350)

-- Thunder, louder and nearer as loud goes 0..1 (the weather's strikes, see Ambience).
function Sfx.thunder(loud: number?)
	local l = math.clamp(loud or 0.5, 0, 1)
	Sfx.play(if l > 0.6 then "thunder-near" else "thunder-far", { volume = 0.4 + 0.6 * l, group = Mixer.town })
end

-- The store's sfx.* calls from the server: { name, args... } each, as the web store made them.
function Sfx.heard(list: { any }?)
	for _, call in list or {} do
		local f = (Sfx :: any)[call[1]]
		if type(f) == "function" then
			f(table.unpack(call, 2))
		end
	end
end

return Sfx
