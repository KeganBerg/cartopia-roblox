--!strict
-- Auras from Lucky Roll (server/Rolls, odds in shared/RollOdds): the one a player wears is drawn
-- around them, behind their car while they drive, with its name over their head. Every player's
-- worn aura is their "Aura" attribute, so everyone sees everyone's.
--
-- Kept light for phones: a handful of particles each (a dozen or two alive at once), other
-- players' auras only when they're near, and Saver graphics (or a slow frame rate) thins them
-- and drops other players' trails. Each aura throws pictures of what it's named for (maple
-- leaves, cherry petals, snowflakes, bubbles, stars, embers...), drawn by tools/auratex and
-- uploaded with the game's other pictures (Shared.AuraTextures); until they're up, Roblox's own
-- sparkle and glow stand in.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Prefs = require(script.Parent.Prefs)
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: { [string]: { id: number, grid: number? } }
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local HeadTitles = require(Shared:WaitForChild("HeadTitles"))
local RoundCar = require(Shared:WaitForChild("RoundCar"))

local Auras = {}


-- How near another player must be for their aura to be drawn (studs; Saver: NEAR_SAVER).
local NEAR = 140
local NEAR_SAVER = 60

-- One emitter: where on the body (from the root, studs), what it throws and how. flat: lies flat
-- (a disc on the ground or a shockwave), facing up.
export type Emit = {
	at: Vector3,
	tex: string,
	rate: number,
	life: { number },
	speed: { number },
	spread: number?,
	size: { number },
	accel: Vector3?,
	light: number?,
	spin: number?,
	drag: number?,
	turn: number?, -- starts upright and turns at just this many degrees a second (a clock's hand). For
	-- one to take over from the last without a jump, turn / rate is a whole number of turns
	colors: { string }?,
	locked: boolean?,
	flat: boolean?,
	fade: { number }?, -- its own transparency over life (at 0, 0.15, 0.75, 1) instead of the usual
	fadeKeys: { { number } }?, -- or its own { time, transparency } keys
	sizeKeys: { { number } }?, -- size over life as { time, share of size[1] } keys
	flip: number?, -- frames a second, for a flipbook picture (a leaf or petal tumbling)
	along: boolean?, -- its top points the way it flies (a wing's feathers)
	behind: boolean?, -- drawn behind what is level with it (the name over the head)
}
-- A glowing ring (y from the root, radius) as two curved beams. tilt: degrees off flat; spin:
-- turns a second (a tilted ring spinning wobbles like a gyroscope). tex: a picture of its own in place
-- of the ribbon of light, as wide as `width`; speed: how fast it runs round (pictures a second).
export type Ring = { y: number, r: number, width: number, colors: { string }, tilt: number?, spin: number?, tex: string?, speed: number? }
-- Sparks circling the body: n of them, radius r at height y, `speed` turns a second, their path
-- tilted `tilt` degrees; each throws `emit` (a comet's head and tail).
-- start: how far round (turns) the first one sets off. lamp: a picture of its own at its head, one
-- crisp disc turned to the camera (particles smear along a moving point), `size` studs across.
export type Orbit = { n: number, r: number, y: number, speed: number, tilt: number?, start: number?, emit: { Emit }, lamp: { tex: string, size: number, color: string }?, toys: { Toy }? }
-- A little car of light at the head of orbiter i (the museum's exhibits as toys, shared/MotorShapes), driving
-- the way it goes with a ribbon of its light behind it: its bodywork's colour, and its glass and tyres'.
export type Toy = { model: string, color: string, deep: string }
-- Beams of light from the feet up into the sky. lean: a searchlight instead: its top circles this
-- many studs out, `spin` turns a second, setting off `start` turns round and opening to `wide`.
-- fall: a thread of lava pouring down out of the sky instead, in its picture's own colours.
export type Pillar = { x: number, z: number, height: number, width: number, colors: { string }, lean: number?, spin: number?, start: number?, wide: number?, fall: boolean? }
-- Lightning: n zigzag bolts round the body (radius r), flashing at random.
export type Bolts = { n: number, r: number, top: number?, colors: { string } }
-- A crown of n glowing points on the head.
export type Crown = { n: number, r: number, colors: { string } }
export type Look = {
	colors: { string }, -- for the menu's swatch and the name tag (first, last)
	blurb: string,
	emit: { Emit },
	rings: { Ring }?,
	orbits: { Orbit }?,
	pillars: { Pillar }?,
	bolts: Bolts?,
	crown: Crown?,
	trail: { width: number, life: number, colors: { string } }?,
	floor: string?, -- the picture of its ring on the ground (default: FLOORS, then "ringstar")
	icon: string?, -- its picture (an AuraTextures key) for the Lucky Roll menu's orb
}

local V = Vector3.new
local FEET = -2.9
-- Joints in a lightning bolt (so BOLT_POINTS - 1 beams).
local BOLT_POINTS = 6
-- The auras' own pictures (tools/auratex, see Shared.AuraTextures), named by key.
local LEAF, PETAL, SNOW, BUBBLE, STAR, EMBER = "leaf", "petal", "snowflake", "bubble", "star", "ember"
local WISP, ARC, RING, NEBULA = "wisp", "arc", "ring", "nebula"
local DROP, FEATHER, SHARD = "drop", "feather", "shard"
local SPARK, FIRE, SMOKE, GLOW, SHOCK = "spark", "flame", "puff", "glow", "shock"
local COIN, CONFETTI = "coin", "confetti"
local BOLT, PEBBLE = "bolt", "pebble"
local MOON = "moon"
local DIAL, HOUR, MINUTE = "clockdial", "clockhour", "clockminute"
local LENS, RAILS = "lens", "rails"
local SWEEP = "lampsweep"
local CRACKS, GEM = "gemcracks", "cutgem"
local TOYCAR = "toycar"
local CRUST = "lavacrust"

-- A soft disc of light on the ground under the player.
local function disc(colors: { string }, size: number, light: number?): Emit
	return { at = V(0, FEET, 0), tex = GLOW, rate = 2, life = { 1.6, 2 }, speed = { 0.01, 0.01 }, size = { size, size * 1.1 }, light = light or 0.5, colors = colors, locked = true, flat = true, spin = 20 }
end
-- A flat glowing ring lying at height y, sized to radius r (the picture's ring sits at 0.74 of its
-- half-width).
local function flatRing(y: number, r: number, colors: { string }, light: number?): Emit
	local s = r * 2 / 0.74
	return { at = V(0, y, 0), tex = RING, rate = 1.5, life = { 1.2, 1.4 }, speed = { 0.01, 0.01 }, size = { s, s * 1.04 }, light = light or 0.8, colors = colors, locked = true, flat = true, spin = 10 }
end
-- A comet's head (a bright point) and its tail (little stars left behind).
local function comet(colors: { string }, size: number, light: number?): { Emit }
	return {
		{ at = V(0, 0, 0), tex = GLOW, rate = 24, life = { 0.12, 0.16 }, speed = { 0, 0 }, size = { size * 0.4, size * 0.3 }, light = light or 0.8, colors = { colors[2] or colors[1] } },
		{ at = V(0, 0, 0), tex = STAR, rate = 12, life = { 0.4, 0.6 }, speed = { 0, 0.3 }, spread = 180, size = { size * 0.35, 0 }, light = light or 0.8, colors = colors, spin = 90 },
	}
end
-- A leaf (or petal) let go to tumble down: the picture is a 4x4 flipbook of it turning over.
local function falling(tex: string, color: string, rate: number, at: Vector3?): Emit
	return { at = at or V(0, 0, 0), tex = tex, rate = rate, life = { 3, 3.6 }, speed = { 0.2, 0.8 }, spread = 60, size = { 0.5, 0.45 }, accel = V(0, -2.2, 0), drag = 0.8, spin = 70, flip = 9, colors = { color } }
end
-- A cloud over the head, high enough to leave the name clear: a crown of lit puffs on a wider ring of
-- shaded ones, turning slowly. (More orbits can follow it.)
local function cloud(top: string, topShade: string, base: string, baseShade: string, more: any?): { any }
	local function puffs(a: string, b: string, size: number): { Emit }
		return { { at = V(0, 0, 0), tex = SMOKE, rate = 2, life = { 2, 2.6 }, speed = { 0.05, 0.2 }, spread = 180, behind = true, size = { size, size * 1.12 }, spin = 8, light = 0.1, colors = { a, b }, locked = true, fade = { 1, 0.1, 0.2, 1 } } }
	end
	return {
		{ n = 5, r = 1.5, y = 6.1, speed = 0.04, emit = puffs(base, baseShade, 2.5) },
		{ n = 3, r = 0.7, y = 6.8, speed = -0.05, emit = puffs(top, topShade, 2.7) },
		more,
	}
end
-- Where one of Firefall's threads of lava lands: drops thrown up and falling back, and its hot spot.
local function splash(x: number, z: number): Emit
	return { at = V(x, FEET + 0.15, z), tex = DROP, rate = 26, life = { 0.4, 0.7 }, speed = { 5, 10 }, spread = 42, size = { 0.24, 0.08 }, accel = V(0, -26, 0), light = 0.1, colors = { "#ffb52e", "#ff4d0a", "#b81f00" }, along = true, fade = { 0, 0, 0.1, 1 } }
end
local function hotspot(x: number, z: number): Emit
	return { at = V(x, FEET + 0.14, z), tex = GLOW, rate = 3, life = { 0.8, 1 }, speed = { 0.01, 0.01 }, size = { 2.3, 2.6 }, light = 0.3, colors = { "#ffb52e", "#ff5a14" }, locked = true, flat = true }
end
-- A star that twinkles: grows in, then shrinks away.
local TWINKLE = { { 0, 0 }, { 0.3, 1 }, { 1, 0 } }
-- One of Night Signal's lamps: a round lens, its glow, and a short streak of light behind it.
-- start: where on the track it sets off (turns).
local function signalLamp(pale: string, deep: string, start: number): Orbit
	return {
		n = 1,
		r = 2.7,
		y = 0.1,
		speed = 0.22,
		tilt = 7,
		start = start,
		emit = {
			{ at = V(0, 0, 0), tex = GLOW, rate = 14, life = { 0.1, 0.14 }, speed = { 0, 0 }, size = { 0.85, 0.75 }, light = 1, colors = { deep } },
			{ at = V(0, 0, 0), tex = GLOW, rate = 20, life = { 0.55, 0.7 }, speed = { 0, 0 }, size = { 0.75, 0.15 }, light = 0.9, colors = { deep } },
		},
		lamp = { tex = LENS, size = 1.05, color = pale },
	}
end

Auras.LOOKS = {
	glow = {
		colors = { "#fff6c8", "#ffe082" },
		blurb = "A soft warm glow",
		icon = STAR,
		emit = {
			{ at = V(0, 0, 0), tex = GLOW, rate = 3, life = { 1.4, 1.8 }, speed = { 0, 0 }, size = { 5, 6.5 }, light = 0.4, colors = { "#fff3c4" }, locked = true },
			disc({ "#fff3c4" }, 5, 0.4),
		},
	},
	breeze = {
		colors = { "#d9fbff", "#7fd8ff" },
		blurb = "Curls of wind swirling round you",
		icon = WISP,
		emit = {
			-- Curls of wind rolling up round the body, and one turning on the ground.
			{ at = V(0, -1.5, 0), tex = WISP, rate = 6, life = { 0.9, 1.3 }, speed = { 2, 3 }, spread = 180, size = { 0.9, 1.3 }, accel = V(0, 2, 0), spin = 220, drag = 2, light = 0.4, colors = { "#ffffff", "#9fe6ff" } },
			{ at = V(0, FEET + 0.1, 0), tex = WISP, rate = 1.5, life = { 1.2, 1.6 }, speed = { 0.01, 0.01 }, size = { 4, 5.5 }, light = 0.2, colors = { "#f2fdff" }, locked = true, flat = true, spin = 240 },
		},
		orbits = { { n = 2, r = 2.3, y = -0.5, speed = 0.7, tilt = 10, emit = { { at = V(0, 0, 0), tex = WISP, rate = 5, life = { 0.5, 0.7 }, speed = { 0, 0.4 }, spread = 180, size = { 0.6, 0.35 }, spin = 260, light = 0.4, colors = { "#ffffff", "#9fe6ff" } } } } },
		trail = { width = 2, life = 0.5, colors = { "#e9fcff", "#7fd8ff" } },
	},
	leaves = {
		colors = { "#ffb347", "#c0392b" },
		blurb = "Autumn leaves drifting down round you",
		icon = LEAF,
		emit = { disc({ "#ffb347" }, 4.5, 0.2) },
		-- Maple leaves in three autumn colours, let go from above the head as the points circle,
		-- tumbling and turning on their way to the ground.
		orbits = {
			{
				n = 3,
				r = 2.2,
				y = 3.3,
				speed = 0.18,
				emit = { falling(LEAF, "#ff7a12", 1.3), falling(LEAF, "#d93a1e", 1.2), falling(LEAF, "#f2b632", 1.2) },
			},
		},
		trail = { width = 2, life = 0.6, colors = { "#ffb347", "#c0392b" } },
	},
	ember = {
		colors = { "#ffd166", "#ff4d00" },
		blurb = "Glowing embers rising off you",
		icon = EMBER,
		emit = {
			{ at = V(0, -2.4, 0), tex = EMBER, rate = 14, life = { 1.2, 1.8 }, speed = { 2, 3.5 }, spread = 40, size = { 0.45, 0.15 }, accel = V(0, 3, 0), drag = 0.6, light = 0.8, colors = { "#fff1a8", "#ffb02e", "#ff4d00" } },
			{ at = V(0, -2.4, 0), tex = FIRE, rate = 5, life = { 0.4, 0.6 }, speed = { 1, 2 }, spread = 30, size = { 0.9, 0.2 }, light = 0.6, colors = { "#ffb347", "#ff3d00" } },
			disc({ "#ff7a1a" }, 5, 0.6),
		},
		orbits = { { n = 2, r = 1.9, y = -1.5, speed = 0.5, emit = { { at = V(0, 0, 0), tex = EMBER, rate = 6, life = { 0.8, 1.2 }, speed = { 0.5, 1 }, spread = 60, size = { 0.4, 0.1 }, accel = V(0, 2.5, 0), light = 0.8, colors = { "#ffe08a", "#ff5a00" } } } } },
		trail = { width = 2.4, life = 0.6, colors = { "#ffd166", "#ff4d00" } },
	},
	frost = {
		colors = { "#ffffff", "#7ec8ff" },
		blurb = "Snowflakes, ice glints and frosty breath",
		icon = SNOW,
		emit = {
			-- Glints of ice twinkling round the body.
			{ at = V(0, 0, 0), tex = STAR, rate = 6, life = { 0.5, 0.8 }, speed = { 1, 2 }, spread = 180, size = { 0.4, 0.4 }, sizeKeys = TWINKLE, drag = 3, light = 0.9, colors = { "#ffffff", "#9fdcff" } },
			{ at = V(0, -2.6, 0), tex = SMOKE, rate = 3, life = { 1.4, 1.8 }, speed = { 1, 1.5 }, spread = 180, size = { 1, 2.2 }, colors = { "#dff3ff" }, drag = 2 },
			flatRing(FEET + 0.08, 2.2, { "#cfeeff" }, 0.6),
			disc({ "#9fdcff" }, 5.5, 0.5),
		},
		orbits = {
			-- Snowflakes let go above the head as the points circle, drifting down, turning slowly.
			{ n = 3, r = 2.3, y = 4, speed = 0.15, emit = { { at = V(0, 0, 0), behind = true, tex = SNOW, rate = 1.5, life = { 3, 3.6 }, speed = { 0.2, 0.8 }, spread = 70, size = { 0.35, 0.32 }, accel = V(0, -1.8, 0), drag = 0.8, spin = 60, light = 0.3, colors = { "#ffffff", "#d6f0ff" } } } },
			{ n = 3, r = 2.1, y = 0.5, speed = 0.5, tilt = 20, emit = comet({ "#e8f7ff", "#7ec8ff" }, 0.7, 0.6) },
		},
		trail = { width = 2.4, life = 0.7, colors = { "#ffffff", "#7ec8ff" } },
	},
	bubbles = {
		colors = { "#bdf3ff", "#ff9de6" },
		blurb = "Soap bubbles floating up and popping",
		icon = BUBBLE,
		emit = {
			-- Big and small soap bubbles (the picture has its own rainbow sheen), each swelling a
			-- little at the end as it pops.
			{ at = V(0, -1.8, 0), tex = BUBBLE, rate = 3, life = { 2.2, 3 }, speed = { 1, 2 }, spread = 55, size = { 0.5, 0.5 }, sizeKeys = { { 0, 0.5 }, { 0.88, 1 }, { 1, 1.35 } }, fadeKeys = { { 0, 1 }, { 0.1, 0.05 }, { 0.88, 0.05 }, { 1, 1 } }, accel = V(0, 1.1, 0), drag = 0.5, light = 0.15, colors = { "#ffffff" } },
			{ at = V(0, -1, 0), tex = BUBBLE, rate = 5, life = { 1.4, 2 }, speed = { 1.5, 2.5 }, spread = 80, size = { 0.25, 0.25 }, sizeKeys = { { 0, 0.5 }, { 0.88, 1 }, { 1, 1.35 } }, fadeKeys = { { 0, 1 }, { 0.1, 0.05 }, { 0.88, 0.05 }, { 1, 1 } }, accel = V(0, 1.4, 0), drag = 0.6, light = 0.15, colors = { "#ffffff" } },
			disc({ "#d8b8ff" }, 5, 0.3),
		},
		trail = { width = 2.4, life = 0.7, colors = { "#bdf3ff", "#ff9de6" } },
	},
	thunder = {
		colors = { "#fff59d", "#5c6bff" },
		blurb = "A storm cloud with lightning striking round you",
		icon = ARC,
		emit = {
			-- Crackles of electricity jumping over the body.
			{ at = V(0, 0, 0), tex = ARC, rate = 7, life = { 0.12, 0.2 }, speed = { 0, 0 }, size = { 3, 3.4 }, light = 1, spin = 1, colors = { "#ffffff", "#a9b8ff" }, locked = true },
			{ at = V(0, 0, 0), tex = GLOW, rate = 3, life = { 0.6, 0.9 }, speed = { 0, 0 }, size = { 5, 6 }, light = 0.5, colors = { "#7d8cff" }, locked = true },
			disc({ "#6f7dff" }, 6, 0.7),
		},
		rings = { { y = FEET + 0.1, r = 2.4, width = 0.2, colors = { "#fff59d", "#5c6bff" } } },
		bolts = { n = 2, r = 2.4, top = 6, colors = { "#ffffff", "#9fb0ff" } },
		-- A little storm cloud churning over the head, clear of the name: lit tops on a dark base.
		orbits = cloud("#b4bace", "#868da8", "#7d849e", "#5a6080"),
		trail = { width = 2.8, life = 0.5, colors = { "#fff59d", "#5c6bff" } },
	},
	flamering = {
		colors = { "#ffe066", "#ff2d00" },
		blurb = "A ring of fire round your feet",
		icon = RING,
		emit = {
			flatRing(FEET + 0.06, 2.3, { "#ffb020" }, 0.9),
			{ at = V(0, -2, 0), tex = EMBER, rate = 8, life = { 1, 1.5 }, speed = { 2, 4 }, spread = 40, size = { 0.25, 0.06 }, accel = V(0, 3, 0), light = 0.8, colors = { "#ffd166", "#ff4d00" } },
			disc({ "#ff6a00" }, 7, 0.7),
		},
		rings = { { y = FEET + 0.05, r = 2.3, width = 0.45, colors = { "#ffe066", "#ff2d00" } } },
		-- Flames standing all the way round the ring (added below, eight of them).
		trail = { width = 3, life = 0.8, colors = { "#ffe066", "#ff2d00" } },
	},
	halo = {
		colors = { "#fffbe6", "#ffd54f" },
		blurb = "A golden halo and a beam of light",
		icon = RING,
		emit = {
			-- The halo's glow, lying flat round the ring over the head.
			flatRing(2.9, 1.1, { "#ffe9a0" }, 0.9),
			{ at = V(0, 2.9, 0), tex = STAR, rate = 6, life = { 0.8, 1.2 }, speed = { 0.5, 1 }, spread = 180, size = { 0.35, 0.35 }, sizeKeys = TWINKLE, light = 0.8, colors = { "#fff3b0" } },
			{ at = V(0, 0, 0), tex = GLOW, rate = 3, life = { 1.4, 1.8 }, speed = { 0, 0 }, size = { 5, 6.5 }, light = 0.5, colors = { "#ffe9a8" }, locked = true },
			-- Golden glitter falling softly round them.
			{ at = V(0, 3, 0), tex = STAR, rate = 5, life = { 2, 2.6 }, speed = { 0.5, 1 }, spread = 60, size = { 0.3, 0.2 }, accel = V(0, -0.8, 0), spin = 90, light = 0.6, colors = { "#ffffff", "#ffe082" } },
			disc({ "#ffe082" }, 6, 0.6),
		},
		rings = { { y = 2.9, r = 1.1, width = 0.22, colors = { "#fffbe6", "#ffd54f" } } },
		pillars = { { x = 0, z = 0, height = 40, width = 1.1, colors = { "#ffe9a0", "#ffd54f" } } },
		trail = { width = 3, life = 0.9, colors = { "#fffbe6", "#ffd54f" } },
	},
	blossom = {
		colors = { "#ffd1e8", "#ff5fa2" },
		blurb = "A swirling storm of cherry petals",
		icon = PETAL,
		emit = {
			-- Cherry petals thrown out all round, tumbling as they float down.
			{ at = V(0, 1, 0), tex = PETAL, rate = 2, life = { 1.8, 2.4 }, speed = { 3, 4 }, spread = 180, size = { 0.4, 0.35 }, accel = V(0, -0.8, 0), spin = 160, drag = 1.5, flip = 12, colors = { "#ffb7d5" } },
			{ at = V(0, 1, 0), tex = PETAL, rate = 2, life = { 1.8, 2.4 }, speed = { 3, 4 }, spread = 180, size = { 0.4, 0.35 }, accel = V(0, -0.8, 0), spin = 160, drag = 1.5, flip = 12, colors = { "#ff7eb6" } },
			{ at = V(0, 1, 0), tex = PETAL, rate = 2, life = { 1.8, 2.4 }, speed = { 3, 4 }, spread = 180, size = { 0.4, 0.35 }, accel = V(0, -0.8, 0), spin = 160, drag = 1.5, flip = 12, colors = { "#fff0f6" } },
			disc({ "#ff8cc6" }, 6.5, 0.4),
		},
		rings = { { y = FEET + 0.3, r = 2.6, width = 0.2, colors = { "#ffd1e8", "#ff5fa2" } } },
		-- Two swirls of petals blowing round them in opposite directions.
		orbits = {
			{ n = 2, r = 2.4, y = 0.5, speed = 0.6, tilt = 30, emit = { { at = V(0, 0, 0), tex = PETAL, rate = 2, life = { 0.9, 1.2 }, speed = { 0, 0.6 }, spread = 180, size = { 0.35, 0.3 }, spin = 200, flip = 12, colors = { "#ffd1e8" } } } },
			{ n = 2, r = 2.8, y = -0.8, speed = -0.45, tilt = -20, emit = { { at = V(0, 0, 0), tex = PETAL, rate = 2, life = { 0.9, 1.2 }, speed = { 0, 0.6 }, spread = 180, size = { 0.35, 0.3 }, spin = 200, flip = 12, colors = { "#ff5fa2" } } } },
		},
		trail = { width = 3.2, life = 1, colors = { "#ffd1e8", "#ff5fa2" } },
	},
	galaxy = {
		colors = { "#b388ff", "#1a237e" },
		blurb = "A swirling nebula, stars and orbiting planets",
		icon = NEBULA,
		emit = {
			{ at = V(0, 0, 0), tex = STAR, rate = 10, life = { 1, 1.6 }, speed = { 0.5, 1.5 }, spread = 180, size = { 0.4, 0.4 }, sizeKeys = TWINKLE, light = 0.9, colors = { "#ffffff", "#b3e5fc" } },
			-- Clouds of nebula turning round the body, and a pool of it on the ground.
			{ at = V(0, 0, 0), tex = NEBULA, rate = 2, life = { 2.4, 3 }, speed = { 0.2, 0.4 }, spread = 180, size = { 6, 7.5 }, spin = 30, light = 0.7, colors = { "#b388ff", "#536dfe" }, locked = true },
			{ at = V(0, FEET, 0), tex = NEBULA, rate = 2, life = { 2.4, 3 }, speed = { 0.01, 0.01 }, size = { 7, 9 }, spin = 40, light = 0.8, colors = { "#7c4dff", "#304ffe" }, locked = true, flat = true },
		},
		rings = {
			{ y = 0, r = 3, width = 0.18, colors = { "#e1bee7", "#536dfe" }, tilt = 22, spin = 0.25 },
			{ y = 0.4, r = 3.5, width = 0.12, colors = { "#b3e5fc", "#b388ff" }, tilt = -30, spin = -0.18 },
		},
		orbits = {
			{ n = 3, r = 3, y = 0, speed = 0.35, tilt = 22, emit = comet({ "#e1bee7", "#7c4dff" }, 0.9, 0.8) },
			{ n = 2, r = 3.5, y = 0.4, speed = -0.25, tilt = -30, emit = comet({ "#b3e5fc", "#536dfe" }, 0.7, 0.8) },
		},
		trail = { width = 3.4, life = 1.1, colors = { "#b388ff", "#1a237e" } },
	},
	supernova = {
		colors = { "#ffffff", "#ff6d00" },
		blurb = "A blazing star, bursting with light",
		icon = STAR,
		emit = {
			-- The star itself: a big flare turning at the middle, and its glow.
			{ at = V(0, 0, 0), tex = STAR, rate = 2, life = { 0.6, 0.8 }, speed = { 0, 0 }, size = { 6, 7 }, spin = 40, light = 1, colors = { "#ffffff", "#ffcc80" }, locked = true },
			{ at = V(0, 0, 0), tex = GLOW, rate = 3, life = { 0.8, 1.1 }, speed = { 0, 0 }, size = { 5, 9 }, light = 0.5, colors = { "#fff3e0", "#ff6d00" }, locked = true },
			{ at = V(0, 0, 0), tex = STAR, rate = 14, life = { 0.6, 1 }, speed = { 8, 12 }, spread = 180, size = { 0.6, 0.05 }, light = 0.8, drag = 3, spin = 120, colors = { "#ffffff", "#ffab40" } },
			-- A shockwave rolling out across the ground, again and again.
			{ at = V(0, FEET + 0.1, 0), tex = SHOCK, rate = 1.2, life = { 1.1, 1.1 }, speed = { 0.01, 0.01 }, size = { 1, 14 }, light = 0.9, colors = { "#ffffff", "#ff6d00" }, locked = true, flat = true, fade = { 0.1, 0.1, 0.5, 1 } },
			disc({ "#ff9100" }, 7, 0.7),
		},
		rings = { { y = -0.5, r = 3.2, width = 0.3, colors = { "#ffffff", "#ff6d00" }, tilt = 12, spin = 0.4 } },
		orbits = { { n = 3, r = 3.2, y = -0.5, speed = 0.6, tilt = 12, emit = comet({ "#ffffff", "#ff9100" }, 1.1, 0.9) } },
		pillars = { { x = -0.8, z = 0, height = 50, width = 0.35, colors = { "#ffffff", "#ff9100" } }, { x = 0.8, z = 0, height = 50, width = 0.35, colors = { "#ffffff", "#ff6d00" } } },
		trail = { width = 3.6, life = 1.2, colors = { "#ffffff", "#ff6d00" } },
	},
	crown = {
		colors = { "#ff5252", "#7c4dff" },
		blurb = "A rainbow crown, rainbow comets and light to the sky",
		icon = STAR,
		emit = {
			{ at = V(0, 2.7, 0), tex = STAR, rate = 10, life = { 1, 1.4 }, speed = { 1, 2 }, spread = 180, size = { 0.4, 0.4 }, sizeKeys = TWINKLE, light = 0.7, spin = 90, colors = { "#ff5252", "#ffd740", "#69f0ae", "#40c4ff", "#e040fb" } },
			{ at = V(0, -1, 0), tex = STAR, rate = 12, life = { 1.4, 1.8 }, speed = { 2, 3 }, spread = 180, size = { 0.4, 0.05 }, accel = V(0, 2, 0), light = 0.7, spin = 90, colors = { "#ff5252", "#ffd740", "#69f0ae", "#40c4ff", "#e040fb" } },
			{ at = V(0, FEET, 0), tex = GLOW, rate = 3, life = { 1.6, 2 }, speed = { 0.01, 0.01 }, size = { 7, 7.5 }, light = 0.6, colors = { "#ff5252", "#ffd740", "#69f0ae", "#40c4ff", "#e040fb" }, locked = true, flat = true, spin = 40 },
		},
		rings = {
			{ y = 2.55, r = 0.8, width = 0.3, colors = { "#ff5252", "#ffd740", "#69f0ae", "#40c4ff", "#e040fb" } },
			{ y = FEET + 0.1, r = 2.8, width = 0.22, colors = { "#ff5252", "#ffd740", "#69f0ae", "#40c4ff", "#e040fb" }, tilt = 8, spin = 0.3 },
		},
		crown = { n = 6, r = 0.75, colors = { "#ff5252", "#ffd740", "#69f0ae", "#40c4ff", "#7c4dff", "#e040fb" } },
		orbits = {
			{ n = 3, r = 2.6, y = 0.5, speed = 0.5, tilt = 25, emit = comet({ "#ffffff", "#40c4ff" }, 0.9, 0.8) },
			{ n = 3, r = 2.9, y = -0.5, speed = -0.4, tilt = -25, emit = comet({ "#ffffff", "#ff5252" }, 0.9, 0.8) },
		},
		pillars = { { x = -0.9, z = 0, height = 60, width = 0.35, colors = { "#ff5252", "#ffd740", "#69f0ae" } }, { x = 0.9, z = 0, height = 60, width = 0.35, colors = { "#40c4ff", "#7c4dff", "#e040fb" } } },
		trail = { width = 4, life = 1.4, colors = { "#ff5252", "#ffd740", "#69f0ae", "#40c4ff", "#e040fb" } },
	},
	-- ── Kegan's twelve new auras (2026-12-11), each its own shape and colours ──────────────
	sparkle = {
		colors = { "#ffffff", "#ff9ce6" },
		blurb = "Diamond dust glinting all round you",
		icon = SHARD,
		emit = {
			-- Tiny gems hanging in the air round the body, flashing as they turn.
			{ at = V(0, 0, 0), tex = SHARD, rate = 16, life = { 1.2, 1.8 }, speed = { 1.5, 2.5 }, spread = 180, size = { 0.45, 0.45 }, sizeKeys = TWINKLE, drag = 2.5, spin = 120, light = 0.7, colors = { "#ffffff", "#ff9ce6", "#9fe8ff" } },
			{ at = V(0, 2.4, 0), tex = SHARD, rate = 6, life = { 2, 2.6 }, speed = { 0.5, 1 }, spread = 80, size = { 0.35, 0.25 }, accel = V(0, -0.6, 0), spin = 80, light = 0.6, colors = { "#ffffff", "#ff9ce6" } },
			disc({ "#ffc8f0" }, 4.5, 0.3),
		},
		trail = { width = 1.8, life = 0.5, colors = { "#ffffff", "#ff9ce6" } },
	},
	raincloud = {
		colors = { "#cfd8e3", "#3d7bd9" },
		blurb = "Your own little rain cloud",
		icon = DROP,
		emit = {
			-- Splashes at their feet.
			{ at = V(0, FEET + 0.05, 0), tex = RING, rate = 5, life = { 0.35, 0.45 }, speed = { 0.01, 0.01 }, size = { 0.3, 2.2 }, light = 0.2, colors = { "#cfe3ff" }, locked = true, flat = true, fade = { 0.2, 0.3, 0.6, 1 } },
		},
		-- Rain from all under the cloud: five points slowly circling, each letting drops fall.
		-- The cloud itself, over the head and clear of the name: white tops on a soft grey base.
		orbits = cloud("#ffffff", "#dde6ef", "#c9d3df", "#9aa7b8", {
			n = 5, r = 1.8, y = 5.6, speed = 0.12, emit = { { at = V(0, 0, 0), behind = true, tex = DROP, rate = 7, life = { 0.8, 0.84 }, speed = { 0.2, 0.5 }, spread = 180, size = { 0.26, 0.26 }, accel = V(0, -24, 0), light = 0.3, colors = { "#bfe0ff", "#4f95ff" } } },
		}),
		trail = { width = 2, life = 0.5, colors = { "#cfd8e3", "#3d7bd9" } },
	},
	neon = {
		colors = { "#00f0ff", "#ff2bd6" },
		blurb = "Neon rings pulsing out like a dance floor",
		icon = RING,
		emit = {
			-- Rings of light rolling out from the feet on the beat, cyan and pink in turn.
			{ at = V(0, FEET + 0.08, 0), tex = RING, rate = 1.5, life = { 0.9, 0.9 }, speed = { 0.01, 0.01 }, size = { 1, 9 }, light = 1, colors = { "#00f0ff" }, locked = true, flat = true, fade = { 0, 0, 0.4, 1 } },
			{ at = V(0, FEET + 0.1, 0), tex = RING, rate = 1.5, life = { 0.9, 0.9 }, speed = { 0.01, 0.01 }, size = { 0.5, 7 }, light = 1, colors = { "#ff2bd6" }, locked = true, flat = true, fade = { 0, 0, 0.4, 1 } },
			disc({ "#9b5cff" }, 5, 0.8),
		},
		rings = {
			{ y = 0.8, r = 2.6, width = 0.12, colors = { "#00f0ff", "#ff2bd6" }, tilt = 55, spin = 0.8 },
			{ y = 0.8, r = 2.6, width = 0.12, colors = { "#ff2bd6", "#00f0ff" }, tilt = -55, spin = -0.8 },
		},
		trail = { width = 2.4, life = 0.6, colors = { "#00f0ff", "#ff2bd6" } },
	},
	sandstorm = {
		colors = { "#f3d9a4", "#b5793a" },
		blurb = "A whirling column of desert sand",
		icon = WISP,
		emit = {
			-- Dust churning round the legs, and grit whipped up the column.
			{ at = V(0, -2, 0), tex = SMOKE, rate = 6, life = { 1, 1.4 }, speed = { 2, 3 }, spread = 180, size = { 1.2, 2.6 }, accel = V(0, 1.5, 0), drag = 1.5, colors = { "#e8cc94", "#c99a5b" } },
			{ at = V(0, -2.5, 0), tex = EMBER, rate = 14, life = { 0.8, 1.2 }, speed = { 3, 5 }, spread = 70, size = { 0.12, 0.06 }, accel = V(0, 2, 0), drag = 1, colors = { "#f7e2b5", "#a8702f" } },
		},
		orbits = {
			{ n = 3, r = 1.6, y = -1.6, speed = 1.4, tilt = 5, emit = { { at = V(0, 0, 0), tex = WISP, rate = 6, life = { 0.5, 0.7 }, speed = { 0, 0.5 }, spread = 180, size = { 0.9, 0.5 }, spin = 300, colors = { "#f3d9a4", "#c48b48" } } } },
			{ n = 3, r = 2.3, y = 0.6, speed = 1.1, tilt = -5, emit = { { at = V(0, 0, 0), tex = WISP, rate = 6, life = { 0.5, 0.7 }, speed = { 0, 0.5 }, spread = 180, size = { 1.1, 0.6 }, spin = 300, colors = { "#f3d9a4", "#b5793a" } } } },
			{ n = 2, r = 2.9, y = 2.6, speed = 0.9, emit = { { at = V(0, 0, 0), tex = WISP, rate = 5, life = { 0.5, 0.7 }, speed = { 0, 0.5 }, spread = 180, size = { 1.3, 0.7 }, spin = 300, colors = { "#efd29a", "#b5793a" } } } },
		},
		trail = { width = 3, life = 0.8, colors = { "#f3d9a4", "#b5793a" } },
	},
	aurora = {
		colors = { "#5effa8", "#9b5cff" },
		blurb = "Northern lights rippling over you",
		icon = NEBULA,
		emit = {
			-- Soft green and violet light drifting over the head like the sky up north.
			{ at = V(0, 4.2, 0), tex = NEBULA, rate = 2, life = { 2.4, 3 }, speed = { 0.2, 0.4 }, spread = 180, size = { 4.5, 5.5 }, spin = 10, light = 0.25, colors = { "#2bff8a", "#19c9b5", "#8a3dff" }, locked = true },
			{ at = V(0, 3.5, 0), tex = STAR, rate = 4, life = { 1, 1.6 }, speed = { 0.2, 0.6 }, spread = 180, size = { 0.25, 0.25 }, sizeKeys = TWINKLE, light = 0.9, colors = { "#e8fff4" } },
			disc({ "#5effa8" }, 5, 0.5),
		},
		-- Curtains of light hanging round them: thin bands of colour, swaying.
		pillars = {
			{ x = -1.8, z = 0.6, height = 9, width = 0.9, colors = { "#2bff8a", "#19c9b5", "#8a3dff" } },
			{ x = 0, z = 1.9, height = 11, width = 1.1, colors = { "#19c9b5", "#2bff8a", "#8a3dff" } },
			{ x = 1.8, z = 0.6, height = 9, width = 0.9, colors = { "#8a3dff", "#2bff8a", "#19c9b5" } },
		},
		trail = { width = 3, life = 1, colors = { "#5effa8", "#9b5cff" } },
	},
	comet = {
		colors = { "#ffffff", "#4fc3ff" },
		blurb = "A blazing comet looping round you",
		icon = STAR,
		emit = {
			{ at = V(0, 0, 0), tex = STAR, rate = 4, life = { 1, 1.6 }, speed = { 0.2, 0.6 }, spread = 180, size = { 0.25, 0.25 }, sizeKeys = TWINKLE, light = 0.8, colors = { "#ffffff", "#bfe8ff" } },
			disc({ "#4fc3ff" }, 5, 0.6),
		},
		-- One big comet with a long icy tail, flying a wide tilted loop.
		orbits = {
			{
				n = 1,
				r = 3.2,
				y = 0.5,
				speed = 0.6,
				tilt = 35,
				emit = {
					{ at = V(0, 0, 0), tex = GLOW, rate = 30, life = { 0.14, 0.18 }, speed = { 0, 0 }, size = { 0.9, 0.6 }, light = 1, colors = { "#d8f3ff", "#7fd2ff" } },
					{ at = V(0, 0, 0), tex = STAR, rate = 30, life = { 0.9, 1.3 }, speed = { 0, 0.2 }, spread = 180, size = { 0.5, 0 }, light = 0.9, spin = 90, colors = { "#ffffff", "#4fc3ff", "#1e5bd9" } },
					{ at = V(0, 0, 0), tex = SMOKE, rate = 10, life = { 0.8, 1 }, speed = { 0, 0.1 }, size = { 0.5, 1.2 }, spin = 40, light = 0.3, fade = { 1, 0.75, 0.85, 1 }, colors = { "#bfe8ff", "#4fc3ff" } },
				},
			},
		},
		trail = { width = 3, life = 1.4, colors = { "#ffffff", "#4fc3ff" } },
	},
	blackhole = {
		colors = { "#1a0026", "#ff8a1f" },
		blurb = "A black hole with a burning ring of matter",
		icon = RING,
		emit = {
			-- The dark heart behind them, and a burning disc of matter swirling round it.
			{ at = V(0, 1.2, 1.2), tex = GLOW, rate = 3, life = { 1, 1.2 }, speed = { 0, 0 }, size = { 3.2, 3.4 }, colors = { "#000000" }, locked = true },
			{ at = V(0, 1.2, 1.2), tex = NEBULA, rate = 2, life = { 2, 2.4 }, speed = { 0, 0 }, size = { 5.5, 6 }, spin = 120, light = 0.8, colors = { "#ff8a1f", "#b51fff" }, locked = true },
			{ at = V(0, 0, 0), tex = EMBER, rate = 10, life = { 1, 1.4 }, speed = { 0.5, 1 }, spread = 180, size = { 0.15, 0.03 }, light = 0.9, colors = { "#ffcf6e", "#ff5a1f" } },
			disc({ "#5a1f8a" }, 6, 0.4),
		},
		rings = {
			{ y = 1.2, r = 2.6, width = 0.5, colors = { "#ffcf6e", "#ff5a1f", "#7a1fff" }, tilt = 75, spin = 1.2 },
			{ y = 1.2, r = 3.2, width = 0.15, colors = { "#ff8a1f", "#7a1fff" }, tilt = 70, spin = -0.7 },
		},
		orbits = { { n = 4, r = 2.6, y = 1.2, speed = 1.2, tilt = 75, emit = comet({ "#ffcf6e", "#ff5a1f" }, 0.6, 0.9) } },
		trail = { width = 3.2, life = 1, colors = { "#ff8a1f", "#1a0026" } },
	},
	phoenix = {
		colors = { "#ffe14d", "#ff2d1a" },
		blurb = "Fire wings and burning feathers",
		icon = FEATHER,
		emit = {
			-- Flames licking up the body and glowing feathers drifting down.
			{ at = V(0, -2, 0), tex = FIRE, rate = 10, life = { 0.6, 0.9 }, speed = { 2, 3 }, spread = 25, size = { 1.6, 0.3 }, light = 0.8, colors = { "#ffe14d", "#ff6a00", "#ff2d1a" } },
			{ at = V(0, 3, 0), tex = FEATHER, rate = 3, life = { 2.4, 3 }, speed = { 0.5, 1.2 }, spread = 70, size = { 0.7, 0.6 }, accel = V(0, -1.2, 0), drag = 0.8, spin = 60, light = 0.35, colors = { "#fff3a0", "#ff8a1f", "#ff2d1a" } },
			disc({ "#ff6a00" }, 6, 0.8),
			-- Two wings of fire: feathers thrown up off the shoulders and swept out to the sides.
			{ at = V(-0.8, 1.6, 0.6), tex = FEATHER, rate = 7, life = { 0.7, 0.9 }, speed = { 3, 4.6 }, spread = 30, size = { 0.9, 0.4 }, accel = V(-9, -2, 0), along = true, light = 0.35, colors = { "#ffe14d", "#ff6a00", "#ff2d1a" } },
			{ at = V(0.8, 1.6, 0.6), tex = FEATHER, rate = 7, life = { 0.7, 0.9 }, speed = { 3, 4.6 }, spread = 30, size = { 0.9, 0.4 }, accel = V(9, -2, 0), along = true, light = 0.35, colors = { "#ffe14d", "#ff6a00", "#ff2d1a" } },
		},
		rings = { { y = 2.9, r = 0.9, width = 0.25, colors = { "#ffe14d", "#ff2d1a" } } },
		trail = { width = 3.6, life = 1.2, colors = { "#ffe14d", "#ff2d1a" } },
	},
	eclipse = {
		colors = { "#ffb347", "#2b0010" },
		blurb = "A total eclipse burning over you",
		icon = RING,
		emit = {
			-- The dark moon over the sun, its fiery corona, and the sky dimmed round them.
			{ at = V(0, 7.6, 0.2), tex = MOON, rate = 3, life = { 1.2, 1.4 }, speed = { 0, 0 }, size = { 2.9, 2.9 }, fade = { 1, 0, 0, 1 }, colors = { "#000000" }, locked = true },
			{ at = V(0, 7.6, 0), tex = RING, rate = 2, life = { 1.2, 1.4 }, speed = { 0, 0 }, size = { 3.6, 3.75 }, light = 1, colors = { "#fff2c0", "#ff8a1f" }, locked = true },
			{ at = V(0, 7.6, -0.2), behind = true, tex = STAR, rate = 1.5, life = { 1.4, 1.8 }, speed = { 0, 0 }, size = { 5.4, 6 }, spin = 10, light = 1, colors = { "#ffcf6e", "#ff3d00" }, locked = true },
			{ at = V(0, 0, 0), tex = SMOKE, rate = 3, life = { 2, 2.6 }, speed = { 0.3, 0.6 }, spread = 180, size = { 2, 3.4 }, spin = 20, fade = { 1, 0.72, 0.8, 1 }, colors = { "#2b0010", "#000000" } },
			disc({ "#ff3d00" }, 7, 0.6),
		},
		trail = { width = 3.6, life = 1.2, colors = { "#ffb347", "#2b0010" } },
	},
	quasar = {
		colors = { "#e0fbff", "#00b8ff" },
		blurb = "A spinning core shooting light up and down",
		icon = STAR,
		emit = {
			-- A white-hot core at the chest, light bursting off it in all directions.
			{ at = V(0, 0.6, 0), tex = STAR, rate = 3, life = { 0.4, 0.6 }, speed = { 0, 0 }, size = { 5, 6 }, spin = 200, light = 1, colors = { "#ffffff", "#9ff0ff" }, locked = true },
			{ at = V(0, 0.6, 0), tex = STAR, rate = 18, life = { 0.5, 0.8 }, speed = { 10, 14 }, spread = 180, size = { 0.5, 0.05 }, drag = 4, light = 1, colors = { "#ffffff", "#00b8ff" } },
			{ at = V(0, FEET + 0.1, 0), tex = SHOCK, rate = 1, life = { 0.8, 0.8 }, speed = { 0.01, 0.01 }, size = { 1, 10 }, light = 1, colors = { "#e0fbff", "#00b8ff" }, locked = true, flat = true, fade = { 0.1, 0.1, 0.5, 1 } },
			disc({ "#00b8ff" }, 7, 0.9),
		},
		rings = {
			{ y = 0.6, r = 2.4, width = 0.25, colors = { "#ffffff", "#00b8ff" }, tilt = 80, spin = 1.6 },
			{ y = 0.6, r = 2.4, width = 0.25, colors = { "#00b8ff", "#ffffff" }, tilt = 10, spin = -1.6 },
			{ y = 0.6, r = 3.4, width = 0.12, colors = { "#9ff0ff", "#00b8ff" }, tilt = 45, spin = 0.9 },
		},
		-- The jet straight up into the sky.
		pillars = { { x = 0, z = 0, height = 90, width = 1.4, colors = { "#ffffff", "#00b8ff" } } },
		trail = { width = 4, life = 1.4, colors = { "#e0fbff", "#00b8ff" } },
	},
	bigbang = {
		colors = { "#fff6c8", "#ff3df2" },
		blurb = "The start of everything, going off again and again",
		icon = STAR,
		emit = {
			-- The blast: shockwaves on the ground and in the air, and every colour flying out.
			{ at = V(0, FEET + 0.1, 0), tex = SHOCK, rate = 1.6, life = { 1.2, 1.2 }, speed = { 0.01, 0.01 }, size = { 1, 20 }, light = 1, colors = { "#ffffff", "#ffe14d", "#ff3df2" }, locked = true, flat = true, fade = { 0.05, 0.05, 0.5, 1 } },
			{ at = V(0, 0.5, 0), tex = GLOW, rate = 2, life = { 0.5, 0.6 }, speed = { 0, 0 }, size = { 2, 14 }, light = 0.4, colors = { "#fff3b0", "#ffd23a" }, locked = true, fade = { 0.55, 0.65, 0.88, 1 } },
			{ at = V(0, 0.5, 0), tex = STAR, rate = 24, life = { 0.8, 1.2 }, speed = { 14, 20 }, spread = 180, size = { 0.5, 0.05 }, drag = 3, light = 1, spin = 200, colors = { "#ffffff", "#ffe14d", "#ff5252", "#40c4ff", "#ff3df2" } },
			{ at = V(0, 0.5, 0), tex = NEBULA, rate = 2, life = { 2.4, 3 }, speed = { 0.5, 1 }, spread = 180, size = { 6, 10 }, spin = 40, light = 0.9, colors = { "#ff3df2", "#7c4dff", "#ffb347" }, locked = true },
		},
		rings = { { y = 0.5, r = 3.6, width = 0.35, colors = { "#ffffff", "#ffe14d", "#ff3df2" }, tilt = 20, spin = 0.5 } },
		orbits = {
			{ n = 4, r = 3.6, y = 0.5, speed = 0.7, tilt = 20, emit = comet({ "#ffffff", "#ffe14d" }, 1, 1) },
			{ n = 4, r = 4.4, y = 0, speed = -0.5, tilt = -35, emit = comet({ "#ffffff", "#ff3df2" }, 1, 1) },
		},
		pillars = { { x = 0, z = 0, height = 100, width = 2, colors = { "#ffffff", "#ffe14d", "#ff3df2" } } },
		trail = { width = 4.4, life = 1.6, colors = { "#fff6c8", "#ff3df2" } },
	},
	genesis = {
		colors = { "#ffffff", "#ff4dff" },
		blurb = "Wings of light, a crown of stars and a world being born",
		icon = FEATHER,
		emit = {
			-- Light pouring off them, white feathers and stars drifting round.
			{ at = V(0, 0, 0), tex = GLOW, rate = 3, life = { 1.2, 1.6 }, speed = { 0, 0 }, size = { 6, 9 }, light = 0.4, colors = { "#ffd6ff", "#ff9dff" }, locked = true },
			{ at = V(0, 3.4, 0), tex = FEATHER, rate = 4, life = { 2.4, 3 }, speed = { 0.5, 1 }, spread = 80, size = { 0.6, 0.5 }, accel = V(0, -0.8, 0), drag = 0.8, spin = 50, light = 0.35, colors = { "#ffffff", "#ffd6ff" } },
			{ at = V(0, 0, 0), tex = STAR, rate = 14, life = { 1.2, 1.8 }, speed = { 1, 2 }, spread = 180, size = { 0.45, 0.45 }, sizeKeys = TWINKLE, light = 1, colors = { "#ffffff", "#ff4dff", "#4dd9ff", "#ffe14d" } },
			flatRing(FEET + 0.1, 3.4, { "#ffffff", "#ff4dff" }, 1),
			disc({ "#ff4dff" }, 9, 1),
			-- Wings: white feathers thrown up off the shoulders and swept wide.
			{ at = V(-0.8, 1.8, 0.6), tex = FEATHER, rate = 16, life = { 0.7, 0.9 }, speed = { 4, 5 }, spread = 25, size = { 1.3, 0.5 }, accel = V(-11, -2, 0), along = true, light = 0.1, colors = { "#ffffff", "#ffc8ff" } },
			{ at = V(0.8, 1.8, 0.6), tex = FEATHER, rate = 16, life = { 0.7, 0.9 }, speed = { 4, 5 }, spread = 25, size = { 1.3, 0.5 }, accel = V(11, -2, 0), along = true, light = 0.1, colors = { "#ffffff", "#ffc8ff" } },
		},
		rings = {
			{ y = 2.9, r = 1, width = 0.3, colors = { "#ffffff", "#ff4dff" } },
			{ y = 0.4, r = 3.2, width = 0.2, colors = { "#ffffff", "#ff4dff" }, tilt = 60, spin = 0.6 },
			{ y = 0.4, r = 3.2, width = 0.2, colors = { "#4dd9ff", "#ffffff" }, tilt = -60, spin = -0.6 },
			{ y = 0.4, r = 3.8, width = 0.14, colors = { "#ffe14d", "#ff4dff" }, tilt = 5, spin = 0.3 },
		},
		crown = { n = 8, r = 0.85, colors = { "#ffffff", "#ff4dff", "#4dd9ff", "#ffe14d" } },
		orbits = {
			{ n = 4, r = 3.2, y = 0.4, speed = 0.6, tilt = 60, emit = comet({ "#ffffff", "#ff4dff" }, 1, 1) },
		},
		pillars = {
			{ x = 0, z = 0, height = 120, width = 2.2, colors = { "#ffffff", "#ff4dff" } },
			{ x = -2.6, z = 0, height = 60, width = 0.4, colors = { "#ffffff", "#4dd9ff" } },
			{ x = 2.6, z = 0, height = 60, width = 0.4, colors = { "#ffffff", "#ffe14d" } },
		},
		trail = { width = 5, life = 2, colors = { "#ffffff", "#ff4dff", "#4dd9ff" } },
	},
	-- The secret places' auras (RollOdds.SECRET_AURAS, shared/SideQuests prize.aura). Never rolled.
	-- The Sky Climb's Stratosphere: a cloud underfoot, white wisps and gold feathers rising off you
	-- into a sky-blue halo, a gold ring turning round you like the Summit's rim, sunbeams up.
	stratosphere = {
		colors = { "#ffffff", "#9fd3ff", "#ffd54f" },
		blurb = "The Sky Climb's prize: a cloud underfoot, gold feathers rising into the blue",
		icon = FEATHER,
		emit = {
			{ at = V(0, FEET + 0.3, 0), tex = SMOKE, rate = 5, life = { 1.6, 2.2 }, speed = { 0.5, 1 }, spread = 85, size = { 1.6, 2.6 }, light = 0.2, spin = 30, fade = { 1, 0.4, 0.5, 1 }, colors = { "#ffffff", "#e3f2ff" } },
			{ at = V(0, FEET + 0.2, 0), tex = WISP, rate = 1.5, life = { 1.8, 2.4 }, speed = { 0.01, 0.01 }, size = { 6, 7.5 }, light = 0.35, colors = { "#ffffff", "#cfe8ff" }, locked = true, flat = true, spin = 25 },
			{ at = V(0, -1, 0), tex = FEATHER, rate = 5, life = { 1.8, 2.4 }, speed = { 1.5, 2.5 }, spread = 35, size = { 0.55, 0.4 }, accel = V(0, 1.2, 0), drag = 0.7, spin = 60, light = 0.35, colors = { "#fff3c4", "#ffd54f" } },
			{ at = V(0, 0, 0), tex = STAR, rate = 6, life = { 1, 1.4 }, speed = { 0.5, 1.2 }, spread = 180, size = { 0.35, 0.35 }, sizeKeys = TWINKLE, light = 1, colors = { "#ffffff", "#ffe082" } },
			{ at = V(0, 0, 0), tex = GLOW, rate = 2, life = { 1.2, 1.6 }, speed = { 0, 0 }, size = { 5, 6.5 }, light = 0.6, colors = { "#bfe3ff", "#ffffff" }, locked = true },
			flatRing(FEET + 0.08, 2.8, { "#ffffff", "#ffd54f" }, 0.9),
		},
		rings = {
			{ y = 0.3, r = 2.9, width = 0.22, colors = { "#ffb81f", "#ffd54f" }, tilt = 14, spin = 0.25 },
			{ y = 0.3, r = 3.3, width = 0.2, colors = { "#3f9dff", "#8fcaff" }, tilt = -18, spin = -0.18 },
		},
		orbits = { { n = 2, r = 2.6, y = 0.6, speed = 0.5, tilt = 14, emit = comet({ "#fff8e1", "#ffd54f" }, 0.8, 0.9) } },
		pillars = {
			{ x = 0, z = 0, height = 70, width = 1.2, colors = { "#ffffff", "#9fd3ff" } },
		},
		trail = { width = 3.4, life = 1.2, colors = { "#ffffff", "#9fd3ff", "#ffd54f" } },
	},
	-- The Explorer's Book's (shared/ExplorerBook BOOK, Kegan's OK 2026-12-23: x2 luck while worn):
	-- Wayfinder. A brass compass rose turning slowly at your feet, its four points glowing on your
	-- head, gold map-dust twinkling round you and two teal routes looping round like lines drawn
	-- on a chart.
	wayfinder = {
		colors = { "#fff3c4", "#3fd0c9", "#7a5a1e" },
		blurb = "Wayfinder: a brass compass rose turning at your feet, gold map-dust and teal routes round you",
		icon = STAR,
		emit = {
			{ at = V(0, 0.3, 0), tex = GLOW, rate = 2, life = { 1.6, 2 }, speed = { 0, 0 }, size = { 5.5, 7 }, light = 0.5, colors = { "#ffe082", "#3fd0c9" }, locked = true },
			-- The rose itself: a slow-turning star of light lying flat under you.
			{ at = V(0, FEET + 0.12, 0), tex = STAR, rate = 1.2, life = { 1.8, 2.2 }, speed = { 0.01, 0.01 }, size = { 5.2, 5.6 }, light = 0.75, colors = { "#fff3c4", "#e3b54a" }, locked = true, flat = true, spin = 12 },
			-- Gold map-dust, drifting up and twinkling.
			{ at = V(0, -0.6, 0), tex = STAR, rate = 6, life = { 1.2, 1.8 }, speed = { 0.4, 1 }, spread = 180, size = { 0.35, 0.35 }, sizeKeys = TWINKLE, light = 1, colors = { "#ffffff", "#ffd54f" } },
			flatRing(FEET + 0.06, 2.8, { "#fff3c4", "#c9962e" }, 0.9),
			disc({ "#3fd0c9" }, 8, 0.45),
		},
		rings = {
			{ y = FEET + 0.05, r = 3.1, width = 0.22, colors = { "#fff3c4", "#7a5a1e" }, spin = 0.2 },
			{ y = FEET + 0.05, r = 1.9, width = 0.12, colors = { "#3fd0c9", "#e3b54a" }, spin = -0.35 },
		},
		crown = { n = 4, r = 0.8, colors = { "#fff3c4", "#3fd0c9" } },
		orbits = {
			{ n = 2, r = 2.6, y = 0.4, speed = 0.55, tilt = 16, emit = comet({ "#e6fffd", "#3fd0c9" }, 0.8, 0.9) },
			{ n = 1, r = 2.1, y = -0.8, speed = -0.7, tilt = -12, emit = comet({ "#fff3c4", "#ffd54f" }, 0.7, 0.9) },
		},
		pillars = { { x = 0, z = 0, height = 70, width = 1.2, colors = { "#fff3c4", "#3fd0c9" } } },
		trail = { width = 3.4, life = 1.3, colors = { "#fff3c4", "#3fd0c9", "#7a5a1e" } },
	},
	-- The weekly events' auras (shared/EventDefs, server/Events): each week's theme gives its own
	-- at 1,500 points. Never rolled.
	-- Hollow Pines Funland's prize (shared/RollOdds.SECRET_AURAS: x2 luck while worn): a ring of
	-- warm marquee bulbs turning round you like a carousel's, a second ring the other way, and
	-- confetti in the park's colours tumbling down.
	carnival = {
		colors = { "#fff1b8", "#ff3b4e" },
		blurb = "Carnival Lights: marquee bulbs turning round you, confetti falling",
		icon = STAR,
		emit = {
			{ at = V(0, 2.6, 0), tex = CONFETTI, rate = 2, life = { 2.2, 2.8 }, speed = { 1.5, 2.5 }, spread = 70, size = { 0.3, 0.26 }, accel = V(0, -1.6, 0), spin = 160, drag = 1.2, flip = 12, colors = { "#ff3b4e" } },
			{ at = V(0, 2.6, 0), tex = CONFETTI, rate = 2, life = { 2.2, 2.8 }, speed = { 1.5, 2.5 }, spread = 70, size = { 0.3, 0.26 }, accel = V(0, -1.6, 0), spin = 160, drag = 1.2, flip = 12, colors = { "#ffd23a" } },
			{ at = V(0, 2.6, 0), tex = CONFETTI, rate = 2, life = { 2.2, 2.8 }, speed = { 1.5, 2.5 }, spread = 70, size = { 0.3, 0.26 }, accel = V(0, -1.6, 0), spin = 160, drag = 1.2, flip = 12, colors = { "#3ac6d1" } },
			{ at = V(0, 2.6, 0), tex = CONFETTI, rate = 1.5, life = { 2.2, 2.8 }, speed = { 1.5, 2.5 }, spread = 70, size = { 0.3, 0.26 }, accel = V(0, -1.6, 0), spin = 160, drag = 1.2, flip = 12, colors = { "#8a4fd8" } },
			{ at = V(0, 0, 0), tex = GLOW, rate = 3, life = { 1.4, 1.8 }, speed = { 0, 0 }, size = { 5, 6.2 }, light = 0.45, colors = { "#ffcf6a" }, locked = true },
			disc({ "#ffb03a" }, 6.5, 0.5),
		},
		rings = {
			{ y = FEET + 0.08, r = 2.5, width = 0.24, colors = { "#fff1b8", "#ff3b4e" }, spin = 0.3 },
		},
		-- The bulbs: warm points, little twinkles left behind like a marquee's chase.
		orbits = {
			{ n = 6, r = 2.3, y = 1.6, speed = 0.35, tilt = 0, emit = comet({ "#fff1b8", "#ffc24a" }, 0.75, 1) },
			{ n = 4, r = 2.6, y = -1.4, speed = -0.28, tilt = 0, emit = comet({ "#ffe7a0", "#ff6a4a" }, 0.7, 1) },
		},
		trail = { width = 3, life = 0.9, colors = { "#fff1b8", "#ff3b4e" } },
	},
	ev_inferno = {
		colors = { "#ffe066", "#ff3d00" },
		blurb = "Inferno Rush: a whirl of fire and rising embers",
		icon = EMBER,
		emit = {
			{ at = V(0, -2.4, 0), tex = FIRE, rate = 9, life = { 0.5, 0.8 }, speed = { 1.5, 2.5 }, spread = 25, size = { 1.3, 0.3 }, light = 0.8, colors = { "#ffd166", "#ff3d00" } },
			{ at = V(0, -2.4, 0), tex = EMBER, rate = 16, life = { 1.2, 1.8 }, speed = { 2, 4 }, spread = 45, size = { 0.45, 0.12 }, accel = V(0, 3.5, 0), drag = 0.6, light = 0.9, colors = { "#fff1a8", "#ffb02e", "#ff4d00" } },
			flatRing(FEET + 0.06, 2.4, { "#ff8a1a" }, 0.9),
			disc({ "#ff5a00" }, 7, 0.7),
		},
		rings = { { y = FEET + 0.05, r = 2.4, width = 0.35, colors = { "#ffe066", "#ff2d00" } } },
		orbits = {
			{ n = 2, r = 2.2, y = -1.8, speed = 0.9, tilt = 8, emit = comet({ "#ffe08a", "#ff5a00" }, 1, 0.9) },
			{ n = 2, r = 1.7, y = 1.2, speed = -0.7, tilt = -8, emit = comet({ "#fff1a8", "#ff7a1a" }, 0.8, 0.9) },
		},
		trail = { width = 3, life = 0.9, colors = { "#ffe066", "#ff2d00" } },
	},
	ev_storm = {
		colors = { "#e3f2ff", "#2f6bff" },
		blurb = "Storm Surge: lightning crackling all round you",
		icon = ARC,
		emit = {
			{ at = V(0, 0, 0), tex = ARC, rate = 9, life = { 0.1, 0.18 }, speed = { 0, 0 }, size = { 3.4, 3.8 }, light = 1, spin = 1, colors = { "#ffffff", "#8fc8ff" }, locked = true },
			{ at = V(0, 0, 0), tex = GLOW, rate = 3, life = { 0.5, 0.8 }, speed = { 0, 0 }, size = { 5.5, 6.5 }, light = 0.6, colors = { "#5c8dff" }, locked = true },
			{ at = V(0, 0, 0), tex = STAR, rate = 10, life = { 0.4, 0.7 }, speed = { 3, 6 }, spread = 180, size = { 0.35, 0.05 }, drag = 2, light = 0.9, colors = { "#ffffff", "#9fd4ff" } },
			disc({ "#3f8cff" }, 7, 0.7),
		},
		rings = { { y = FEET + 0.1, r = 2.5, width = 0.22, colors = { "#e3f2ff", "#2f6bff" }, spin = 0.6 } },
		bolts = { n = 3, r = 2.5, colors = { "#ffffff", "#7fb4ff" } },
		orbits = { { n = 3, r = 2.4, y = 0, speed = 1.1, tilt = 18, emit = comet({ "#e3f2ff", "#4aa8ff" }, 0.8, 1) } },
		trail = { width = 3, life = 0.7, colors = { "#e3f2ff", "#2f6bff" } },
	},
	ev_frost = {
		colors = { "#ffffff", "#3aa0ff" },
		blurb = "Frostbite Frenzy: a blizzard of snowflakes and ice",
		icon = SNOW,
		emit = {
			{ at = V(0, 3.4, 0), tex = SNOW, rate = 6, life = { 2.4, 3 }, speed = { 1.4, 2.8 }, drag = 1, spread = 75, size = { 0.5, 0.4 }, accel = V(0, -1.4, 0), spin = 60, light = 0.5, colors = { "#ffffff", "#c8ecff" } },
			{ at = V(0, FEET + 0.2, 0), tex = SHARD, rate = 5, life = { 0.8, 1.2 }, speed = { 1, 2 }, spread = 30, size = { 0.6, 0.2 }, light = 0.7, colors = { "#e8f8ff", "#7fd8ff" } },
			{ at = V(0, FEET + 0.1, 0), tex = WISP, rate = 1.5, life = { 1.4, 1.8 }, speed = { 0.01, 0.01 }, size = { 5, 6.5 }, light = 0.3, colors = { "#e8f8ff" }, locked = true, flat = true, spin = 200 },
			disc({ "#7fd8ff" }, 7, 0.6),
		},
		rings = { { y = FEET + 0.1, r = 2.4, width = 0.25, colors = { "#ffffff", "#3aa0ff" } } },
		orbits = { { n = 3, r = 2.3, y = 0.5, speed = 0.45, tilt = 12, emit = { { at = V(0, 0, 0), tex = SNOW, rate = 5, life = { 0.8, 1.1 }, speed = { 0, 0.3 }, spread = 180, size = { 0.45, 0.2 }, spin = 90, light = 0.6, colors = { "#ffffff", "#bfe9ff" } } } } },
		trail = { width = 3, life = 0.9, colors = { "#ffffff", "#3aa0ff" } },
	},
	ev_starfall = {
		colors = { "#ffe6a0", "#a64dff" },
		blurb = "Starfall Fortune: shooting stars round a ring of light",
		icon = STAR,
		emit = {
			{ at = V(0, 0, 0), tex = STAR, rate = 10, life = { 1, 1.5 }, speed = { 0.5, 1.2 }, spread = 180, size = { 0.45, 0.45 }, sizeKeys = TWINKLE, light = 0.9, colors = { "#ffffff", "#ffe6a0" } },
			{ at = V(0, 4, 0), tex = STAR, rate = 4, life = { 1.2, 1.6 }, speed = { 4, 6 }, spread = 25, size = { 0.5, 0.1 }, accel = V(0, -6, 0), light = 1, colors = { "#ffffff", "#d7a6ff" } },
			{ at = V(0, FEET, 0), tex = NEBULA, rate = 2, life = { 2.2, 2.8 }, speed = { 0.01, 0.01 }, size = { 6, 8 }, spin = 40, light = 0.7, colors = { "#a64dff", "#ff4ab0" }, locked = true, flat = true },
		},
		rings = {
			{ y = 0.2, r = 2.8, width = 0.16, colors = { "#ffe6a0", "#a64dff" }, tilt = 24, spin = 0.3 },
			{ y = 0.5, r = 3.2, width = 0.12, colors = { "#ffb8f0", "#7c4dff" }, tilt = -28, spin = -0.22 },
		},
		orbits = { { n = 2, r = 2.8, y = 0.2, speed = 0.4, tilt = 24, emit = comet({ "#ffe6a0", "#a64dff" }, 0.9, 0.9) } },
		trail = { width = 3.2, life = 1, colors = { "#ffe6a0", "#a64dff" } },
	},
	-- New Year's Eve (shared/Fireworks): watching a fireworks show. Little rockets climb from the
	-- feet and burst over the head in every colour, gold glitter drifting down.
	ev_fireworks = {
		colors = { "#ffd54a", "#ff4d9a", "#4dc3ff" },
		blurb = "New Year 2027: rockets bursting over your head",
		icon = STAR,
		emit = {
			{ at = V(0, FEET + 0.3, 0), tex = STAR, rate = 4, life = { 0.55, 0.7 }, speed = { 9, 11 }, spread = 10, size = { 0.35, 0.15 }, accel = V(0, -8, 0), light = 1, colors = { "#fff4c2", "#ffb02e" } },
			{ at = V(0, 4.6, 0), tex = STAR, rate = 18, life = { 0.8, 1.2 }, speed = { 2.5, 4 }, spread = 180, size = { 0.45, 0.45 }, sizeKeys = TWINKLE, drag = 1.6, light = 1, colors = { "#ff4d6d", "#ffd54a", "#4dc3ff", "#b388ff", "#7cff9a" } },
			{ at = V(0, 4.2, 0), tex = SPARK, rate = 8, life = { 1.6, 2.2 }, speed = { 0.4, 1.2 }, spread = 180, size = { 0.3, 0.1 }, accel = V(0, -2.5, 0), drag = 0.8, light = 0.9, colors = { "#fff1b8", "#ffc24a" } },
			flatRing(FEET + 0.06, 2.4, { "#ffd54a", "#ff4d9a" }, 0.8),
			disc({ "#7c4dff" }, 7, 0.6),
		},
		rings = {
			{ y = FEET + 0.05, r = 2.4, width = 0.3, colors = { "#ffd54a", "#ff4d9a" }, spin = 0.3 },
			{ y = 0.4, r = 2.7, width = 0.14, colors = { "#4dc3ff", "#b388ff" }, tilt = 26, spin = 0.5 },
		},
		crown = { n = 5, r = 0.8, colors = { "#ff4d6d", "#ffd54a", "#7cff9a", "#4dc3ff", "#b388ff" } },
		orbits = {
			{ n = 3, r = 2.5, y = 0.4, speed = 0.6, tilt = 26, emit = comet({ "#fff1b8", "#ff4d9a" }, 0.8, 1) },
		},
		trail = { width = 3, life = 0.9, colors = { "#ffd54a", "#ff4d9a", "#4dc3ff" } },
	},
	-- The Daily Treasure Hunt's (shared/TreasureHunt: 25 chests found; RollOdds.SECRET_AURAS x1.5):
	-- a treasure hunter's gold. Gold dust swirls up round the body and drifts down glinting, a
	-- ring of coins turns at the feet and little gold stars circle like a compass.
	golddust = {
		colors = { "#fff3b0", "#ffcf4a", "#b8860b" },
		blurb = "The treasure hunter's gold: swirling gold dust and glinting coins",
		icon = STAR,
		emit = {
			{ at = V(0, FEET + 0.3, 0), tex = SPARK, rate = 16, life = { 1.4, 2 }, speed = { 1.5, 3 }, spread = 40, size = { 0.35, 0.1 }, accel = V(0, 1.6, 0), drag = 0.5, light = 1, colors = { "#fff6c8", "#ffcf4a" } },
			{ at = V(0, 3.4, 0), tex = STAR, rate = 6, life = { 1.6, 2.2 }, speed = { 0.3, 0.9 }, spread = 180, size = { 0.4, 0.4 }, sizeKeys = TWINKLE, accel = V(0, -1.4, 0), light = 1, colors = { "#ffffff", "#ffd54a" } },
			{ at = V(0, FEET + 0.1, 0), tex = GLOW, rate = 2, life = { 1.6, 2 }, speed = { 0, 0.2 }, spread = 0, size = { 2.4, 3.6 }, light = 0.6, colors = { "#ffcf4a" }, fade = { 0.6, 0.8, 0.9, 1 } },
			{ at = V(0, 3.4, 0), tex = COIN, rate = 2, life = { 1.6, 2 }, speed = { 0.4, 1 }, spread = 90, size = { 0.3, 0.28 }, accel = V(0, -3.5, 0), drag = 0.4, spin = 60, flip = 14, light = 0.2, colors = { "#ffe07a", "#ffc02e" } },
			flatRing(FEET + 0.06, 2.5, { "#fff3b0", "#ffb300" }, 0.9),
			disc({ "#ffcf4a" }, 7, 0.6),
		},
		rings = {
			{ y = FEET + 0.05, r = 2.5, width = 0.32, colors = { "#fff3b0", "#d79a12" }, spin = 0.25 },
			{ y = 0.2, r = 2.6, width = 0.14, colors = { "#ffe27a", "#b8860b" }, tilt = 20, spin = -0.4 },
		},
		crown = { n = 4, r = 0.75, colors = { "#fff3b0", "#ffcf4a" } },
		orbits = {
			{ n = 4, r = 2.4, y = 0.6, speed = 0.45, tilt = 14, emit = comet({ "#fff6c8", "#ffb300" }, 0.7, 1) },
		},
		trail = { width = 2.8, life = 1, colors = { "#fff3b0", "#ffcf4a", "#b8860b" } },
	},
	-- Barn finds' (shared/BarnFinds: 15 finds towed home; RollOdds.SECRET_AURAS x1.3): an old
	-- barn's warm dust. Motes drift up through a shaft of low sun round the body, flakes of rust
	-- and hay spin down, and a ring of copper turns slowly at the feet.
	rustdust = {
		colors = { "#ffd9a8", "#d9783a", "#6e3418" },
		blurb = "An old barn's dust: drifting motes, rust flakes and a copper ring",
		icon = EMBER,
		emit = {
			{ at = V(0, FEET + 0.3, 0), tex = SPARK, rate = 12, life = { 1.6, 2.4 }, speed = { 0.8, 1.8 }, spread = 35, size = { 0.3, 0.1 }, accel = V(0, 1.1, 0), drag = 0.6, light = 0.8, colors = { "#ffe3b8", "#e08a4a" } },
			{ at = V(0, 3.6, 0), tex = EMBER, rate = 5, life = { 1.8, 2.6 }, speed = { 0.2, 0.7 }, spread = 180, size = { 0.28, 0.22 }, accel = V(0, -1.2, 0), drag = 0.4, light = 0.4, colors = { "#b5582a", "#e6b35a" } },
			{ at = V(0, FEET + 0.1, 0), tex = GLOW, rate = 2, life = { 1.6, 2 }, speed = { 0, 0.2 }, spread = 0, size = { 2.2, 3.4 }, light = 0.5, colors = { "#e8925a" }, fade = { 0.65, 0.82, 0.92, 1 } },
			flatRing(FEET + 0.06, 2.4, { "#ffd9a8", "#b8602e" }, 0.85),
			disc({ "#d9783a" }, 7, 0.55),
		},
		rings = {
			{ y = FEET + 0.05, r = 2.4, width = 0.3, colors = { "#ffd9a8", "#a8501f" }, spin = 0.2 },
			{ y = 0.3, r = 2.6, width = 0.12, colors = { "#e6b35a", "#6e3418" }, tilt = 18, spin = -0.35 },
		},
		crown = { n = 4, r = 0.75, colors = { "#ffd9a8", "#d9783a" } },
		orbits = {
			{ n = 3, r = 2.4, y = 0.5, speed = 0.4, tilt = 12, emit = comet({ "#ffe3b8", "#d9783a" }, 0.6, 0.9) },
		},
		trail = { width = 2.6, life = 0.9, colors = { "#ffd9a8", "#d9783a", "#6e3418" } },
	},
	-- The story's Chapter 3, Under the City (shared/Story): Sewer Glow. The tunnels' glowing
	-- moss and water: soft green drips, bubbles rising off a pool of light, a slow moss ring.
	sewerglow = {
		colors = { "#d8ffb0", "#5ce07a", "#0f4a2a" },
		blurb = "The tunnels' glow: green drips, rising bubbles and a pool of moss light",
		icon = DROP,
		emit = {
			{ at = V(0, 3.2, 0), tex = DROP, rate = 5, life = { 0.7, 1 }, speed = { 0.1, 0.4 }, spread = 60, size = { 0.32, 0.28 }, accel = V(0, -14, 0), light = 0.6, colors = { "#e6ffc2", "#5ce07a" } },
			{ at = V(0, FEET + 0.2, 0), tex = BUBBLE, rate = 7, life = { 1.6, 2.4 }, speed = { 0.6, 1.4 }, spread = 30, size = { 0.3, 0.45 }, accel = V(0, 1.2, 0), drag = 0.5, light = 0.5, colors = { "#d8ffb0", "#7ff0a0" } },
			{ at = V(0, FEET + 0.3, 0), tex = SPARK, rate = 8, life = { 1.4, 2 }, speed = { 0.4, 1 }, spread = 40, size = { 0.22, 0.08 }, accel = V(0, 0.8, 0), drag = 0.6, light = 0.8, colors = { "#f2ffd8", "#6ee88a" } },
			flatRing(FEET + 0.06, 2.3, { "#d8ffb0", "#2f9c55" }, 0.85),
			disc({ "#3fcf6a" }, 7, 0.6),
		},
		rings = {
			{ y = FEET + 0.05, r = 2.3, width = 0.3, colors = { "#d8ffb0", "#1f7a43" }, spin = 0.15 },
		},
		orbits = {
			{ n = 3, r = 2.2, y = 0.2, speed = 0.3, tilt = 10, emit = comet({ "#e6ffc2", "#5ce07a" }, 0.5, 0.8) },
		},
		trail = { width = 2.4, life = 0.9, colors = { "#d8ffb0", "#5ce07a", "#0f4a2a" } },
	},
	-- The story's Chapter 5, King of Velora (shared/Story): the Kings' Crown. Steele's gold and
	-- plum: a floating gold crown, gold sparks falling like confetti, a slow plum ring and two
	-- soft gold pillars.
	kingscrown = {
		colors = { "#fff3c4", "#ffcf4a", "#2a1238" },
		blurb = "The Kings' crown: a gold crown, falling gold sparks and a plum ring",
		icon = STAR,
		emit = {
			{ at = V(0, 3.4, 0), tex = SPARK, rate = 9, life = { 1.2, 1.6 }, speed = { 0.4, 1 }, spread = 70, size = { 0.3, 0.1 }, accel = V(0, -3, 0), light = 0.8, colors = { "#fff3c4", "#ffcf4a" } },
			{ at = V(0, -1, 0), tex = STAR, rate = 6, life = { 1.4, 1.8 }, speed = { 1, 2 }, spread = 180, size = { 0.35, 0.05 }, sizeKeys = TWINKLE, accel = V(0, 1.6, 0), light = 0.7, spin = 60, colors = { "#ffe082", "#c9a0ff" } },
			flatRing(FEET + 0.06, 2.6, { "#ffcf4a", "#5b2a86" }, 0.85),
			disc({ "#7b3fb0" }, 7.5, 0.6),
		},
		rings = {
			{ y = FEET + 0.05, r = 2.6, width = 0.28, colors = { "#ffcf4a", "#5b2a86" }, spin = 0.2 },
		},
		orbits = {
			{ n = 2, r = 2.4, y = 0.3, speed = 0.35, tilt = 12, emit = comet({ "#fff3c4", "#ffcf4a" }, 0.6, 0.85) },
		},
		crown = { n = 5, r = 0.8, colors = { "#fff3c4", "#ffcf4a", "#ffb300" } },
		pillars = { { x = -0.8, z = 0, height = 30, width = 0.25, colors = { "#fff3c4", "#ffcf4a" } }, { x = 0.8, z = 0, height = 30, width = 0.25, colors = { "#fff3c4", "#ffcf4a" } } },
		trail = { width = 2.8, life = 1, colors = { "#fff3c4", "#ffcf4a", "#2a1238" } },
	},
	-- After Dark's Feared rank (shared/AfterDark): Owl Eyes. The Night Owls' night: a pair of
	-- amber eyes blinking round you, soft feathers drifting down, a cyan neon ring and night stars.
	owleyes = {
		colors = { "#ffe2a0", "#ffb020", "#0f1424" },
		blurb = "The Night Owls' eyes: amber eyes circling, drifting feathers and a neon ring",
		icon = FEATHER,
		emit = {
			{ at = V(0, 3.6, 0), tex = FEATHER, rate = 3, life = { 2.6, 3.2 }, speed = { 0.2, 0.6 }, spread = 60, size = { 0.45, 0.4 }, accel = V(0, -1.4, 0), drag = 0.8, spin = 50, light = 0.3, colors = { "#f4ecdf", "#c9b79a" } },
			{ at = V(0, 1, 0), tex = STAR, rate = 5, life = { 1.4, 1.8 }, speed = { 0.4, 1 }, spread = 180, size = { 0.3, 0.05 }, sizeKeys = TWINKLE, accel = V(0, 0.6, 0), light = 0.8, spin = 40, colors = { "#e6fbff", "#29d8ff" } },
			flatRing(FEET + 0.06, 2.4, { "#29d8ff", "#ff4fd8" }, 0.85),
			disc({ "#1a3a6a" }, 7, 0.55),
		},
		rings = {
			{ y = FEET + 0.05, r = 2.4, width = 0.28, colors = { "#7fe9ff", "#1565c0" }, spin = 0.2 },
		},
		orbits = {
			-- (The eyes: two warm points side by side, circling slowly at head height.)
			{ n = 2, r = 0.5, y = 2.6, speed = 0.25, tilt = 0, emit = comet({ "#fff1c4", "#ffb020" }, 0.7, 1) },
			{ n = 2, r = 2.3, y = 0.4, speed = -0.35, tilt = 10, emit = comet({ "#e6fbff", "#29d8ff" }, 0.5, 0.8) },
		},
		trail = { width = 2.6, life = 0.9, colors = { "#ffe2a0", "#29d8ff", "#0f1424" } },
	},
	-- The Scrapyard Bowl's 50 derby wins (shared/DerbyRules.MILESTONES): Scrap Sparks. A welder's
	-- shower round you: hot orange sparks spitting off at the knees and falling, a white-hot glow at
	-- the feet, scraps of steel turning round you and a molten ring on the ground.
	scrapsparks = {
		colors = { "#fff3c4", "#ff8a1a", "#2b2f36" },
		blurb = "Scrap Sparks: a welder's shower of hot sparks, scraps of steel turning round you and a molten ring",
		icon = SPARK,
		emit = {
			-- The shower: bright sparks thrown out and falling.
			{ at = V(0, 0.4, 0), tex = SPARK, rate = 18, life = { 0.5, 0.8 }, speed = { 4, 7 }, spread = 70, size = { 0.28, 0.04 }, accel = V(0, -18, 0), drag = 0.4, light = 1, colors = { "#fffbe6", "#ffc04d", "#ff6a00" } },
			-- Embers drifting up off the hot ring.
			{ at = V(0, FEET + 0.2, 0), tex = SPARK, rate = 6, life = { 1, 1.4 }, speed = { 0.6, 1.4 }, spread = 40, size = { 0.18, 0.05 }, sizeKeys = TWINKLE, accel = V(0, 2, 0), light = 1, colors = { "#ffe08a", "#ff8a1a" } },
			-- A little grey smoke off the metal.
			{ at = V(0, FEET + 0.3, 0), tex = SMOKE, rate = 2, life = { 1.6, 2.2 }, speed = { 0.4, 0.8 }, spread = 30, size = { 1.2, 2.4 }, accel = V(0, 1, 0), light = 0.3, colors = { "#8a8f96", "#3a3f47" } },
			flatRing(FEET + 0.06, 2.6, { "#ffb347", "#ff4a00" }, 1),
			disc({ "#ff8a1a" }, 5, 0.7),
		},
		rings = {
			{ y = FEET + 0.05, r = 2.6, width = 0.3, colors = { "#fff1c4", "#ff6a00" }, spin = 0.6 },
			{ y = 0.6, r = 2.4, width = 0.4, colors = { "#ff8a1a", "#ff6a00" }, tilt = 14, spin = -1 },
		},
		orbits = {
			-- Scraps of steel turning round you, glinting.
			{ n = 3, r = 2.3, y = -0.8, speed = 0.9, tilt = 12, emit = comet({ "#e6e9ee", "#7a808a" }, 0.6, 0.6) },
			{ n = 2, r = 2.8, y = 1.2, speed = -1.2, tilt = -10, emit = comet({ "#fff1c4", "#ff8a1a" }, 0.5, 1) },
		},
		trail = { width = 2.6, life = 0.8, colors = { "#fff1c4", "#ff8a1a", "#2b2f36" } },
	},
	-- Storm chasing's 25 core punches (shared/Storms.MILESTONES): Eye of the Storm. A storm wall
	-- turning round you: grey cloud wisps spiralling up, rain swept round, small blue lightning
	-- flickering in the wall, and calm golden light at its heart.
	stormeye = {
		colors = { "#fff1c4", "#7f9bb8", "#1b2433" },
		blurb = "Eye of the Storm: a storm wall turning round you, lightning in it and calm light at its heart",
		icon = WISP,
		emit = {
			-- The wall: dark cloud wisps lifting off the ground and turning.
			{ at = V(0, FEET + 0.4, 0), tex = WISP, rate = 6, life = { 1.6, 2.2 }, speed = { 0.6, 1.2 }, spread = 25, size = { 2.2, 3.6 }, accel = V(0, 1.2, 0), spin = 160, light = 0.25, colors = { "#9fb2c8", "#4a5a70", "#1b2433" } },
			-- Rain swept round in the wind.
			{ at = V(0, 2.4, 0), tex = DROP, rate = 10, life = { 0.6, 0.9 }, speed = { 1, 2 }, spread = 70, size = { 0.18, 0.12 }, accel = V(0, -9, 0), light = 0.4, colors = { "#e6f2ff", "#8fb3d9" } },
			-- The calm light at its heart.
			{ at = V(0, 0.4, 0), tex = STAR, rate = 3, life = { 1.2, 1.6 }, speed = { 0.1, 0.3 }, spread = 180, size = { 0.35, 0.05 }, sizeKeys = TWINKLE, light = 1, colors = { "#fff6d8", "#ffd27a" } },
			flatRing(FEET + 0.06, 2.8, { "#c9d8ea", "#4a5a70" }, 0.7),
			disc({ "#ffe7a6" }, 4.5, 0.5),
		},
		rings = {
			{ y = FEET + 0.05, r = 2.8, width = 0.32, colors = { "#c9d8ea", "#1b2433" }, spin = 1.2 },
			{ y = -0.6, r = 2.5, width = 0.16, colors = { "#9fb2c8", "#4a5a70" }, tilt = 10, spin = 1.6 },
			{ y = 1.2, r = 2.9, width = 0.14, colors = { "#c9d8ea", "#4a5a70" }, tilt = -10, spin = 2 },
		},
		orbits = {
			-- Debris and cloud swept up round you, faster near the top (a funnel's wall).
			{ n = 3, r = 2.4, y = -1.6, speed = 1.2, tilt = 8, emit = comet({ "#dfe8f2", "#7f9bb8" }, 0.7, 0.7) },
			{ n = 3, r = 3, y = 1.4, speed = 1.8, tilt = -8, emit = comet({ "#ffffff", "#9fb2c8" }, 0.6, 0.8) },
		},
		bolts = { n = 2, r = 2.7, colors = { "#e6f6ff", "#6fb8ff" } },
		trail = { width = 2.8, life = 1, colors = { "#c9d8ea", "#7f9bb8", "#1b2433" } },
	},
	-- Owning all six businesses (shared/Business.MILESTONES): Midas. Everything round you turns to
	-- gold: gold coins tumbling down round you, a gold sheen lifting off the ground in glints, a
	-- polished gold ring at your feet and a band of coins turning round your waist.
	midas = {
		colors = { "#fff6d0", "#ffc94a", "#8a5a00" },
		blurb = "Midas: gold coins tumbling round you, a gold sheen lifting off the ground and a ring of polished gold",
		icon = COIN,
		emit = {
			-- Coins: gold coins turning over as they fall.
			{ at = V(0, 3.6, 0), tex = COIN, rate = 7, life = { 1.4, 1.8 }, speed = { 0.4, 1 }, spread = 70, size = { 0.42, 0.38 }, accel = V(0, -5, 0), drag = 0.3, spin = 60, flip = 16, light = 0.2, colors = { "#ffe07a", "#ffc02e" } },
			-- The sheen: gold glints lifting off the ground.
			{ at = V(0, FEET + 0.2, 0), tex = SHARD, rate = 8, life = { 1, 1.4 }, speed = { 1, 2 }, spread = 30, size = { 0.3, 0.05 }, accel = V(0, 1.5, 0), light = 1, colors = { "#fffbe6", "#ffd54f" } },
			{ at = V(0, 0.6, 0), tex = STAR, rate = 3, life = { 1, 1.4 }, speed = { 0.1, 0.3 }, spread = 180, size = { 0.3, 0.05 }, sizeKeys = TWINKLE, light = 1, colors = { "#ffffff", "#ffe08a" } },
			flatRing(FEET + 0.06, 2.6, { "#fff1b0", "#e0a800" }, 1),
			disc({ "#ffc94a" }, 6, 0.7),
		},
		rings = {
			{ y = FEET + 0.05, r = 2.6, width = 0.38, colors = { "#fff6d0", "#b07800" }, spin = 0.3 },
			{ y = 0.1, r = 2.3, width = 0.12, colors = { "#ffe08a", "#8a5a00" }, tilt = 8, spin = 0.8 },
		},
		orbits = {
			-- A band of coins turning round the waist.
			{ n = 5, r = 2.3, y = 0.1, speed = 0.7, tilt = 8, emit = comet({ "#fff6d0", "#ffc94a" }, 0.55, 1) },
		},
		trail = { width = 2.6, life = 0.9, colors = { "#fff6d0", "#ffc94a", "#8a5a00" } },
	},
	-- The secrets' auras (RollOdds.SECRET_AURAS, Kegan's OP secret prizes 2026-12-18): one each
	-- for the secret that gives it, big and showy (the luck is huge). Never rolled.
	hellfire = {
		colors = { "#ffd166", "#ff3d00", "#2a0000" },
		blurb = "The Hell Gate's fire: flames, burning skulls of smoke and a pillar of fire",
		icon = EMBER,
		emit = {
			{ at = V(0, -2.4, 0), tex = FIRE, rate = 14, life = { 0.6, 0.9 }, speed = { 2, 3.5 }, spread = 25, size = { 1.8, 0.3 }, light = 0.9, colors = { "#ffd166", "#ff3d00", "#8a0000" } },
			{ at = V(0, -2.4, 0), tex = EMBER, rate = 22, life = { 1.4, 2 }, speed = { 2, 5 }, spread = 50, size = { 0.5, 0.1 }, accel = V(0, 4, 0), drag = 0.6, light = 1, colors = { "#fff1a8", "#ff8a1a", "#ff2d00" } },
			{ at = V(0, -1, 0), tex = SMOKE, rate = 4, life = { 1.8, 2.4 }, speed = { 1, 2 }, spread = 30, size = { 2, 4 }, accel = V(0, 1.5, 0), spin = 20, fade = { 1, 0.45, 0.6, 1 }, colors = { "#3a0a06", "#0a0000" } },
			flatRing(FEET + 0.06, 3, { "#ff8a1a", "#ff2d00" }, 1),
			disc({ "#ff3d00" }, 9, 0.9),
		},
		rings = {
			{ y = FEET + 0.05, r = 3, width = 0.45, colors = { "#ffe066", "#ff2d00" }, spin = 0.4 },
			{ y = 0.4, r = 2.8, width = 0.2, colors = { "#ffb347", "#8a0000" }, tilt = 55, spin = 0.8 },
			{ y = 0.4, r = 2.8, width = 0.2, colors = { "#ff3d00", "#2a0000" }, tilt = -55, spin = -0.8 },
		},
		crown = { n = 6, r = 0.85, colors = { "#ffd166", "#ff3d00" } },
		orbits = {
			{ n = 3, r = 2.8, y = 0.4, speed = 0.9, tilt = 55, emit = comet({ "#ffe08a", "#ff3d00" }, 1, 1) },
			{ n = 3, r = 2.4, y = -1.6, speed = -1.1, tilt = -10, emit = comet({ "#fff1a8", "#ff5a00" }, 0.8, 1) },
		},
		pillars = { { x = 0, z = 0, height = 110, width = 1.8, colors = { "#ffd166", "#ff3d00", "#8a0000" } } },
		trail = { width = 4.4, life = 1.6, colors = { "#ffd166", "#ff3d00", "#2a0000" } },
	},
	toxic = {
		colors = { "#d4ff3a", "#2bd94a", "#0d3b1a" },
		blurb = "Under Velora's ooze: bubbling slime, green fumes and dripping goo",
		icon = BUBBLE,
		emit = {
			{ at = V(0, FEET + 0.2, 0), tex = BUBBLE, rate = 12, life = { 1.2, 1.8 }, speed = { 1, 2.5 }, spread = 35, size = { 0.5, 0.2 }, accel = V(0, 1.5, 0), light = 0.6, colors = { "#d4ff3a", "#7cff3a" } },
			{ at = V(0, -1.5, 0), tex = SMOKE, rate = 5, life = { 1.6, 2.2 }, speed = { 0.6, 1.4 }, spread = 60, size = { 1.6, 3.4 }, accel = V(0, 1, 0), light = 0.3, colors = { "#7cff3a", "#1f6b2a" } },
			{ at = V(0, 2.8, 0), tex = DROP, rate = 6, life = { 0.7, 1 }, speed = { 0.2, 0.6 }, spread = 70, size = { 0.35, 0.3 }, accel = V(0, -14, 0), light = 0.7, colors = { "#d4ff3a", "#2bd94a" } },
			flatRing(FEET + 0.06, 2.8, { "#7cff3a", "#2bd94a" }, 0.9),
			disc({ "#2bd94a" }, 8, 0.8),
		},
		rings = {
			{ y = FEET + 0.05, r = 2.8, width = 0.4, colors = { "#d4ff3a", "#2bd94a" }, spin = 0.5 },
			{ y = 0.3, r = 2.6, width = 0.16, colors = { "#7cff3a", "#0d3b1a" }, tilt = 30, spin = 0.7 },
		},
		orbits = {
			{ n = 4, r = 2.4, y = -0.5, speed = 0.6, tilt = 12, emit = { { at = V(0, 0, 0), tex = BUBBLE, rate = 6, life = { 0.6, 0.9 }, speed = { 0, 0.4 }, spread = 180, size = { 0.45, 0.15 }, light = 0.7, colors = { "#d4ff3a", "#7cff3a" } } } },
		},
		pillars = { { x = 0, z = 0, height = 80, width = 1.2, colors = { "#d4ff3a", "#2bd94a" } } },
		trail = { width = 4, life = 1.4, colors = { "#d4ff3a", "#2bd94a", "#0d3b1a" } },
	},
	permafrost = {
		colors = { "#ffffff", "#7fe3ff", "#2a6bff" },
		blurb = "Frostfall Cavern's cold: ice crystals, a blizzard and a frozen pillar",
		icon = SHARD,
		emit = {
			{ at = V(0, 3.6, 0), tex = SNOW, rate = 2.5, life = { 2.4, 3 }, speed = { 1.6, 3.2 }, drag = 1, spread = 80, size = { 0.55, 0.4 }, accel = V(0, -1.4, 0), spin = 60, light = 0.6, colors = { "#ffffff", "#c8ecff" } },
			{ at = V(0, FEET + 0.2, 0), tex = SHARD, rate = 6, life = { 0.8, 1.1 }, speed = { 1.2, 2.4 }, spread = 50, size = { 0.5, 0.12 }, light = 0.5, colors = { "#c4efff", "#4fc0ff" } },
			{ at = V(0, FEET + 0.1, 0), tex = WISP, rate = 2, life = { 1.6, 2 }, speed = { 0.01, 0.01 }, size = { 6, 8 }, light = 0.4, colors = { "#e8f8ff" }, locked = true, flat = true, spin = 200 },
			flatRing(FEET + 0.06, 3, { "#ffffff", "#7fe3ff" }, 1),
			disc({ "#7fe3ff" }, 9, 0.8),
		},
		rings = {
			{ y = FEET + 0.05, r = 3, width = 0.35, colors = { "#ffffff", "#2a6bff" } },
			{ y = 0.5, r = 3, width = 0.18, colors = { "#e8f8ff", "#7fe3ff" }, tilt = 38, spin = 0.5 },
			{ y = 0.5, r = 3, width = 0.18, colors = { "#7fe3ff", "#2a6bff" }, tilt = -38, spin = -0.5 },
		},
		crown = { n = 6, r = 0.85, colors = { "#7fd4ff", "#2f9bff" } },
		orbits = {
			{ n = 4, r = 3, y = 0.5, speed = 0.45, tilt = 38, emit = { { at = V(0, 0, 0), tex = SHARD, rate = 4, life = { 0.6, 0.9 }, speed = { 0, 0.3 }, spread = 180, size = { 0.5, 0.15 }, spin = 90, light = 0.4, colors = { "#c4efff", "#4fc0ff" } } } },
		},
		pillars = { { x = 0, z = 0, height = 80, width = 1.4, colors = { "#a8e6ff", "#5cc4ff" } } },
		trail = { width = 4, life = 1.4, colors = { "#ffffff", "#7fe3ff", "#2a6bff" } },
	},
	shootingstar = {
		colors = { "#fff6c8", "#c9a6ff", "#3a1a7a" },
		blurb = "The Star Circle's sky: falling stars, a night nebula and star signs turning",
		icon = STAR,
		emit = {
			{ at = V(0, 0, 0), tex = STAR, rate = 14, life = { 1, 1.6 }, speed = { 0.5, 1.4 }, spread = 180, size = { 0.5, 0.5 }, sizeKeys = TWINKLE, light = 1, colors = { "#ffffff", "#fff6c8", "#c9a6ff" } },
			{ at = V(0, 5, 0), tex = STAR, rate = 5, life = { 1, 1.4 }, speed = { 6, 9 }, spread = 25, size = { 0.6, 0.1 }, accel = V(2, -8, 0), light = 1, colors = { "#ffffff", "#d7a6ff" } },
			{ at = V(0, FEET, 0), tex = NEBULA, rate = 2, life = { 2.4, 3 }, speed = { 0.01, 0.01 }, size = { 7, 9 }, spin = 40, light = 0.8, colors = { "#7c4dff", "#ff4ab0", "#3a1a7a" }, locked = true, flat = true },
			flatRing(FEET + 0.06, 3, { "#fff6c8", "#c9a6ff" }, 0.9),
		},
		rings = {
			{ y = 0.3, r = 3, width = 0.18, colors = { "#fff6c8", "#c9a6ff" }, tilt = 24, spin = 0.3 },
			{ y = 0.6, r = 3.4, width = 0.12, colors = { "#ffb8f0", "#7c4dff" }, tilt = -28, spin = -0.22 },
		},
		orbits = {
			{ n = 4, r = 3, y = 0.3, speed = 0.4, tilt = 24, emit = comet({ "#fff6c8", "#c9a6ff" }, 1, 1) },
		},
		pillars = { { x = 0, z = 0, height = 70, width = 1, colors = { "#fff6c8", "#c9a6ff" } } },
		trail = { width = 3.8, life = 1.4, colors = { "#fff6c8", "#c9a6ff", "#3a1a7a" } },
	},
	brass = {
		colors = { "#fff1c2", "#e0a83a", "#7a4a12" },
		blurb = "The City Key's brass: turning gears of light and golden keys",
		icon = RING,
		emit = {
			{ at = V(0, 0, 0), tex = STAR, rate = 10, life = { 1, 1.4 }, speed = { 0.5, 1.2 }, spread = 180, size = { 0.4, 0.4 }, sizeKeys = TWINKLE, light = 0.9, colors = { "#fff1c2", "#e0a83a" } },
			{ at = V(0, 0.4, 0), tex = RING, rate = 1.2, life = { 1.6, 1.8 }, speed = { 0, 0 }, size = { 4.6, 4.8 }, spin = 60, light = 0.9, colors = { "#fff1c2", "#e0a83a" }, locked = true },
			disc({ "#e0a83a" }, 8, 0.7),
			flatRing(FEET + 0.06, 2.8, { "#fff1c2", "#e0a83a" }, 0.9),
		},
		rings = {
			{ y = FEET + 0.05, r = 2.8, width = 0.4, colors = { "#fff1c2", "#e0a83a" }, spin = 0.25 },
			{ y = 0.4, r = 2.6, width = 0.22, colors = { "#e0a83a", "#7a4a12" }, tilt = 90, spin = 0.6 },
			{ y = 0.4, r = 2.2, width = 0.22, colors = { "#fff1c2", "#e0a83a" }, tilt = 90, spin = -0.6 },
		},
		orbits = {
			{ n = 3, r = 2.6, y = 0.4, speed = 0.5, tilt = 90, emit = comet({ "#fff1c2", "#e0a83a" }, 0.9, 1) },
		},
		pillars = { { x = 0, z = 0, height = 60, width = 0.9, colors = { "#fff1c2", "#e0a83a" } } },
		trail = { width = 3.6, life = 1.2, colors = { "#fff1c2", "#e0a83a", "#7a4a12" } },
	},
	wisp = {
		colors = { "#e8fffb", "#9ffff0", "#2a8a8a" },
		blurb = "The miller's lantern light: ghost lights drifting round you in the dark",
		icon = WISP,
		emit = {
			{ at = V(0, 0, 0), tex = GLOW, rate = 3, life = { 1.4, 1.8 }, speed = { 0, 0 }, size = { 4.6, 5.6 }, light = 0.3, colors = { "#5fe0d0" }, locked = true },
			{ at = V(0, -1, 0), tex = WISP, rate = 4, life = { 2, 2.8 }, speed = { 0.4, 1 }, spread = 60, size = { 1.6, 2.6 }, accel = V(0, 0.8, 0), spin = 40, light = 0.35, colors = { "#e8fffb", "#9ffff0" } },
			{ at = V(0, 0, 0), tex = STAR, rate = 8, life = { 1.4, 2 }, speed = { 0.3, 0.8 }, spread = 180, size = { 0.35, 0.35 }, sizeKeys = TWINKLE, light = 1, colors = { "#ffffff", "#9ffff0" } },
			disc({ "#9ffff0" }, 8, 0.6),
		},
		rings = { { y = FEET + 0.05, r = 2.6, width = 0.3, colors = { "#e8fffb", "#2a8a8a" }, spin = 0.3 } },
		orbits = {
			{ n = 3, r = 2.4, y = 0.8, speed = 0.35, tilt = 18, emit = { { at = V(0, 0, 0), tex = GLOW, rate = 20, life = { 0.4, 0.6 }, speed = { 0, 0.2 }, size = { 1.2, 0.2 }, light = 1, colors = { "#ffffff", "#9ffff0" } } } },
			{ n = 2, r = 1.8, y = -1.4, speed = -0.5, tilt = -12, emit = { { at = V(0, 0, 0), tex = GLOW, rate = 20, life = { 0.4, 0.6 }, speed = { 0, 0.2 }, size = { 1, 0.2 }, light = 1, colors = { "#e8fffb", "#2a8a8a" } } } },
		},
		trail = { width = 3.4, life = 1.4, colors = { "#e8fffb", "#9ffff0", "#2a8a8a" } },
	},
	-- The Skyframe's (the crane cab's strongbox): a welder's storm. Hot sparks spraying off and
	-- bouncing down, golden rivets wheeling round you, a hazard-yellow ring at your feet and the
	-- blue-white crackle of a welding arc.
	steelstorm = {
		colors = { "#fff3b0", "#ffc61a", "#3a4a5c" },
		blurb = "Steelstorm: a welder's storm of sparks and rivets",
		icon = SHARD,
		emit = {
			-- The spray of sparks: fast, small, falling and gone.
			{ at = V(0, 0.4, 0), tex = STAR, rate = 26, life = { 0.5, 0.8 }, speed = { 6, 11 }, spread = 75, size = { 0.22, 0.04 }, accel = V(0, -26, 0), drag = 0.4, light = 1, colors = { "#ffffff", "#ffd95a", "#ff8a1a" } },
			-- A few bigger ones bouncing round the feet.
			{ at = V(0, FEET + 0.3, 0), tex = STAR, rate = 6, life = { 0.4, 0.7 }, speed = { 2, 4 }, spread = 80, size = { 0.3, 0.06 }, accel = V(0, -12, 0), light = 1, colors = { "#fff3b0", "#ff9a1a" } },
			{ at = V(0, 0, 0), tex = GLOW, rate = 2, life = { 0.6, 0.9 }, speed = { 0, 0 }, size = { 4.2, 5 }, light = 0.5, colors = { "#9fd0ff" }, locked = true },
			flatRing(FEET + 0.06, 2.5, { "#ffc61a" }, 0.8),
			disc({ "#ffb000" }, 6.5, 0.6),
		},
		rings = {
			{ y = FEET + 0.05, r = 2.5, width = 0.4, colors = { "#ffd21f", "#ffc61a" } },
			{ y = FEET + 0.06, r = 2.95, width = 0.14, colors = { "#2b2f36", "#4a5563" }, spin = 0.25 },
		},
		bolts = { n = 2, r = 2.3, colors = { "#ffffff", "#8fd0ff" } },
		orbits = {
			{ n = 3, r = 2.3, y = -1.2, speed = 0.8, tilt = 12, emit = comet({ "#fff3b0", "#ffb000" }, 0.8, 0.9) },
			{ n = 2, r = 1.9, y = 1.4, speed = -0.6, tilt = -10, emit = comet({ "#e8eef5", "#7a8a9c" }, 0.7, 0.6) },
		},
		trail = { width = 3, life = 0.8, colors = { "#fff3b0", "#ffc61a", "#3a4a5c" } },
	},
	-- Last week's #1 in Top Towns (RollOdds.SECRET_AURAS "towncrown"): a champion's welcome. A gold
	-- crown on your head, gold and royal-blue confetti falling round you, two spotlights sweeping up
	-- into the sky, a gold ring at your feet with a royal-blue one turning over it.
	towncrown = {
		colors = { "#fff2a8", "#ffc93a", "#1f3fae" },
		blurb = "Town Crown: last week's #1 town, in the spotlight with gold confetti",
		icon = STAR,
		emit = {
			-- Confetti: gold and royal blue, tumbling down round you.
			{ at = V(0, 4.2, 0), tex = CONFETTI, rate = 9, life = { 1.8, 2.4 }, speed = { 1, 2.5 }, spread = 70, size = { 0.32, 0.28 }, accel = V(0, -3, 0), drag = 0.7, spin = 90, flip = 16, light = 0.1, colors = { "#ffe066", "#ffc93a" } },
			{ at = V(0, 4.2, 0), tex = CONFETTI, rate = 5, life = { 1.8, 2.4 }, speed = { 1, 2.5 }, spread = 70, size = { 0.3, 0.26 }, accel = V(0, -3, 0), drag = 0.7, spin = 90, flip = 16, light = 0.1, colors = { "#6f8cff", "#1f3fae" } },
			-- Twinkles in the light round you.
			{ at = V(0, 0.4, 0), tex = STAR, rate = 7, life = { 0.8, 1.2 }, speed = { 0.3, 0.9 }, spread = 180, size = { 0.4, 0.4 }, sizeKeys = TWINKLE, light = 1, colors = { "#ffffff", "#fff2a8" } },
			{ at = V(0, 0, 0), tex = GLOW, rate = 2, life = { 1.4, 1.8 }, speed = { 0, 0 }, size = { 5, 6 }, light = 0.45, colors = { "#ffd95a" }, locked = true },
			flatRing(FEET + 0.06, 2.8, { "#fff2a8", "#ffc93a" }, 0.9),
			disc({ "#ffc93a" }, 8, 0.7),
		},
		rings = {
			{ y = FEET + 0.05, r = 2.8, width = 0.42, colors = { "#fff2a8", "#ffc93a" }, spin = 0.3 },
			{ y = 0.6, r = 2.7, width = 0.16, colors = { "#6f8cff", "#1f3fae" }, tilt = 20, spin = -0.4 },
		},
		crown = { n = 5, r = 0.85, colors = { "#fff2a8", "#ffc93a" } },
		orbits = {
			{ n = 3, r = 2.7, y = 0.6, speed = 0.5, tilt = 20, emit = comet({ "#fff2a8", "#ffc93a" }, 0.9, 0.9) },
		},
		pillars = {
			{ x = -1.4, z = 0, height = 90, width = 1.2, colors = { "#fff8d8", "#ffe08a" } },
			{ x = 1.4, z = 0, height = 90, width = 1.2, colors = { "#fff8d8", "#ffe08a" } },
		},
		trail = { width = 3.4, life = 1.2, colors = { "#fff2a8", "#ffc93a", "#1f3fae" } },
	},
	-- The Midnight Museum's (the vault's turning stand): moonlight. A cool silver glow round you,
	-- moon dust drifting up through a tall beam from the sky, a pool of night-blue at your feet
	-- with stars winking in it, pale lights circling slowly.
	moonlight = {
		colors = { "#f4f7ff", "#b7c9ff", "#1b2350" },
		blurb = "Moonlight: the vault's silver beam, moon dust and a pool of night sky",
		icon = STAR,
		emit = {
			-- Moon dust drifting slowly up.
			{ at = V(0, FEET + 0.4, 0), tex = STAR, rate = 10, life = { 1.6, 2.4 }, speed = { 0.6, 1.4 }, spread = 30, size = { 0.35, 0.35 }, sizeKeys = TWINKLE, accel = V(0, 0.6, 0), light = 1, colors = { "#ffffff", "#d6e0ff" } },
			{ at = V(0, 0, 0), tex = GLOW, rate = 2, life = { 1.4, 1.8 }, speed = { 0, 0 }, size = { 5.5, 6.5 }, light = 0.45, colors = { "#b7c9ff" }, locked = true },
			-- A night-blue pool at your feet, with stars winking in it.
			{ at = V(0, FEET + 0.08, 0), tex = NEBULA, rate = 1.5, life = { 2.2, 2.8 }, speed = { 0.01, 0.01 }, size = { 6, 7.5 }, spin = 30, light = 0.6, colors = { "#3a4aa0", "#1b2350" }, locked = true, flat = true },
			{ at = V(0, FEET + 0.15, 0), tex = STAR, rate = 6, life = { 0.8, 1.2 }, speed = { 0.2, 0.6 }, spread = 90, size = { 0.3, 0.3 }, sizeKeys = TWINKLE, light = 1, colors = { "#ffffff", "#b7c9ff" } },
			flatRing(FEET + 0.06, 2.8, { "#f4f7ff", "#b7c9ff" }, 0.9),
		},
		rings = {
			{ y = FEET + 0.05, r = 2.8, width = 0.3, colors = { "#f4f7ff", "#b7c9ff" }, spin = 0.2 },
			{ y = 0.2, r = 2.4, width = 0.12, colors = { "#d6e0ff", "#7f93e0" }, tilt = 20, spin = -0.25 },
		},
		orbits = {
			{ n = 3, r = 2.5, y = 0.4, speed = 0.3, tilt = 18, emit = comet({ "#ffffff", "#b7c9ff" }, 0.8, 1) },
		},
		pillars = { { x = 0, z = 0, height = 90, width = 1.6, colors = { "#ffffff", "#b7c9ff", "#1b2350" } } },
		trail = { width = 3.6, life = 1.4, colors = { "#f4f7ff", "#b7c9ff", "#1b2350" } },
	},
	-- The Phantom of the Highway's (Danny Vale's car, left by his memorial): spectre. A pale ghost
	-- light: wisps streaming off you as if at speed, a cold mist at your feet, headlight streaks
	-- circling, a faint pale pillar.
	spectre = {
		colors = { "#f2fdff", "#9fe8ff", "#16324a" },
		blurb = "Spectre: the Phantom's pale glow, ghost wisps streaming off you and a cold highway mist",
		icon = WISP,
		emit = {
			-- Ghost wisps peeling off and streaming back and up, as if you're doing 150.
			{ at = V(0, -0.6, 0), tex = WISP, rate = 7, life = { 1.1, 1.5 }, speed = { 1.4, 2.4 }, spread = 70, size = { 1.2, 2.2 }, accel = V(0, 1.4, 0), spin = 180, drag = 1.5, light = 0.55, colors = { "#ffffff", "#9fe8ff" } },
			{ at = V(0, 0, 0), tex = GLOW, rate = 2, life = { 1.4, 1.8 }, speed = { 0, 0 }, size = { 5.5, 6.5 }, light = 0.4, colors = { "#9fe8ff" }, locked = true },
			-- A cold mist pooling at your feet, turning slowly.
			{ at = V(0, FEET + 0.1, 0), tex = WISP, rate = 1.8, life = { 1.8, 2.4 }, speed = { 0.01, 0.01 }, size = { 6, 7.5 }, light = 0.35, colors = { "#e8fbff", "#6fb8d6" }, locked = true, flat = true, spin = 160 },
			{ at = V(0, FEET + 0.3, 0), tex = SMOKE, rate = 3, life = { 1.6, 2.2 }, speed = { 0.3, 0.7 }, spread = 80, size = { 2.2, 3.4 }, light = 0.15, colors = { "#cfeefa", "#9fe8ff" } },
			flatRing(FEET + 0.06, 2.8, { "#f2fdff", "#9fe8ff" }, 0.85),
		},
		rings = {
			{ y = FEET + 0.05, r = 2.8, width = 0.28, colors = { "#f2fdff", "#9fe8ff" }, spin = -0.5 },
			{ y = -0.4, r = 2.4, width = 0.12, colors = { "#e8fbff", "#4f9fc4" }, tilt = 16, spin = 0.8 },
		},
		orbits = {
			-- Headlight streaks racing round you.
			{ n = 2, r = 2.6, y = -1.2, speed = 1.6, tilt = 8, emit = comet({ "#ffffff", "#9fe8ff" }, 0.9, 1.1) },
			{ n = 2, r = 2.1, y = 0.7, speed = -1.3, tilt = -12, emit = comet({ "#e8fbff", "#9fe8ff" }, 0.7, 0.9) },
		},
		pillars = { { x = 0, z = 0, height = 80, width = 1.4, colors = { "#ffffff", "#9fe8ff", "#16324a" } } },
		trail = { width = 3.8, life = 1.6, colors = { "#f2fdff", "#9fe8ff", "#16324a" } },
	},
	-- Bunker 9's (the Iron Curtain, in the missile silo): Static (its id staticfield, since "static"
	-- is a car skin's). Radio static crackling round you in phosphor green, arcs jumping, a radar
	-- sweep turning at your feet, a number station's glow.
	staticfield = {
		colors = { "#e6ffe9", "#4dff88", "#10301c" },
		blurb = "Static: the bunker's radio crackle, phosphor-green arcs and a radar sweep at your feet",
		icon = ARC,
		emit = {
			-- Static crackling off you: little sparks and arcs, flickering.
			{ at = V(0, 0, 0), tex = ARC, rate = 14, life = { 0.16, 0.28 }, speed = { 0, 0.3 }, spread = 180, size = { 1.5, 2.4 }, spin = 360, light = 1, colors = { "#ffffff", "#4dff88" } },
			{ at = V(0, -0.4, 0), tex = SPARK, rate = 14, life = { 0.3, 0.5 }, speed = { 1.5, 3.5 }, spread = 180, size = { 0.25, 0.25 }, light = 1, colors = { "#e6ffe9", "#4dff88" } },
			{ at = V(0, 0, 0), tex = GLOW, rate = 2, life = { 1.4, 1.8 }, speed = { 0, 0 }, size = { 5.5, 6.5 }, light = 0.45, colors = { "#4dff88" }, locked = true },
			-- The radar's sweep on the ground, and its blips.
			{ at = V(0, FEET + 0.1, 0), tex = NEBULA, rate = 1.5, life = { 2.2, 2.8 }, speed = { 0.01, 0.01 }, size = { 6, 7.5 }, spin = 90, light = 0.55, colors = { "#2bd46a", "#10301c" }, locked = true, flat = true },
			{ at = V(0, FEET + 0.15, 0), tex = STAR, rate = 4, life = { 0.6, 1 }, speed = { 0.4, 1 }, spread = 90, size = { 0.3, 0.3 }, sizeKeys = TWINKLE, light = 1, colors = { "#ffffff", "#7dffb0" } },
			flatRing(FEET + 0.06, 2.8, { "#e6ffe9", "#4dff88" }, 0.9),
		},
		rings = {
			{ y = FEET + 0.05, r = 2.8, width = 0.3, colors = { "#e6ffe9", "#4dff88" }, spin = 1.2 },
			{ y = FEET + 0.05, r = 1.6, width = 0.14, colors = { "#7dffb0", "#2bd46a" }, spin = -0.8 },
		},
		bolts = { n = 3, r = 2.4, colors = { "#ffffff", "#4dff88" } },
		pillars = { { x = 0, z = 0, height = 80, width = 1.4, colors = { "#ffffff", "#4dff88", "#10301c" } } },
		trail = { width = 3.6, life = 1.2, colors = { "#e6ffe9", "#4dff88", "#10301c" } },
	},
	tidecaller = {
		colors = { "#e8fbff", "#2ec4c4", "#0b3a5a" },
		blurb = "The Saltwind's sea: a whirlpool at your feet, spray and foam, a waterspout and the captain's gold",
		icon = DROP,
		emit = {
			-- Spray thrown up and falling back, sea foam rising, a whirlpool turning under you.
			{ at = V(0, FEET + 0.2, 0), tex = DROP, rate = 16, life = { 0.8, 1.2 }, speed = { 4, 6.5 }, spread = 28, size = { 0.45, 0.3 }, accel = V(0, -16, 0), light = 0.7, colors = { "#ffffff", "#7fe8e8" } },
			{ at = V(0, FEET + 0.3, 0), tex = BUBBLE, rate = 9, life = { 1.4, 2 }, speed = { 0.8, 1.8 }, spread = 40, size = { 0.45, 0.2 }, accel = V(0, 1.2, 0), light = 0.6, colors = { "#e8fbff", "#2ec4c4" } },
			{ at = V(0, FEET + 0.08, 0), tex = WISP, rate = 2, life = { 1.6, 2 }, speed = { 0.01, 0.01 }, size = { 6.5, 8 }, light = 0.5, colors = { "#7fe8e8", "#0b3a5a" }, locked = true, flat = true, spin = 220 },
			-- Glints of gold in the spray now and then (the hoard's doubloons).
			{ at = V(0, 0.5, 0), tex = STAR, rate = 4, life = { 0.8, 1.2 }, speed = { 0.4, 1 }, spread = 180, size = { 0.4, 0.4 }, sizeKeys = TWINKLE, light = 1, colors = { "#fff2b0", "#ffcf3a" } },
			flatRing(FEET + 0.06, 3, { "#e8fbff", "#2ec4c4" }, 0.9),
			disc({ "#2ec4c4" }, 9, 0.8),
		},
		rings = {
			{ y = FEET + 0.05, r = 3, width = 0.4, colors = { "#e8fbff", "#0b3a5a" }, spin = 0.6 },
			{ y = -1.2, r = 2.6, width = 0.18, colors = { "#7fe8e8", "#2ec4c4" }, tilt = 12, spin = 0.9 },
			{ y = 0.6, r = 2.2, width = 0.14, colors = { "#e8fbff", "#2ec4c4" }, tilt = -12, spin = -1.1 },
		},
		crown = { n = 5, r = 0.85, colors = { "#fff2b0", "#2ec4c4" } },
		orbits = {
			-- Spray spiralling up round you like a waterspout.
			{ n = 3, r = 2.8, y = -1.6, speed = 0.9, tilt = 10, emit = comet({ "#e8fbff", "#2ec4c4" }, 0.9, 0.9) },
			{ n = 3, r = 2.2, y = 0.8, speed = 1.2, tilt = -10, emit = comet({ "#ffffff", "#7fe8e8" }, 0.8, 0.9) },
		},
		pillars = { { x = 0, z = 0, height = 80, width = 1.4, colors = { "#e8fbff", "#2ec4c4", "#0b3a5a" } } },
		trail = { width = 4.2, life = 1.5, colors = { "#e8fbff", "#2ec4c4", "#0b3a5a" } },
	},
	-- The Temple of the Sun's (Mango Key's Sun Vault): Solar Flare. A blazing sun disc rising behind
	-- you with its rays turning, flares looping up off it and falling back, embers and heat rising
	-- off a ring of fire at your feet, a crown of sun rays, a column of sunlight.
	solarflare = {
		colors = { "#fff6c2", "#ffb21a", "#c2410c" },
		blurb = "Solar Flare: the temple's sun blazing behind you, flares looping off it and embers rising",
		icon = STAR,
		emit = {
			-- The sun behind you: a white-hot core, its glow and its turning rays.
			{ at = V(0, 3, 1.6), tex = GLOW, rate = 2, life = { 1.2, 1.4 }, speed = { 0, 0 }, size = { 3, 3.2 }, light = 0.55, colors = { "#ffd34d", "#ff8a1f" }, locked = true },
			{ at = V(0, 3, 1.7), tex = STAR, rate = 1.5, life = { 1.6, 2 }, speed = { 0, 0 }, size = { 7, 7.6 }, spin = 14, light = 0.7, colors = { "#ffb21a", "#c2410c" }, locked = true },
			{ at = V(0, 3, 1.65), tex = RING, rate = 1.5, life = { 1.2, 1.4 }, speed = { 0, 0 }, size = { 4.4, 4.6 }, light = 0.9, colors = { "#fff6c2", "#ff9a1f" }, locked = true },
			-- Embers rising off you and heat shimmering up.
			{ at = V(0, FEET + 0.3, 0), tex = EMBER, rate = 12, life = { 1.2, 1.8 }, speed = { 1.5, 3 }, spread = 30, size = { 0.35, 0.1 }, accel = V(0, 1.5, 0), light = 1, colors = { "#fff6c2", "#ffb21a", "#c2410c" } },
			{ at = V(0, -1.6, 0), tex = FIRE, rate = 11, life = { 0.5, 0.8 }, speed = { 1.5, 2.5 }, spread = 20, size = { 1.2, 0.2 }, light = 0.7, colors = { "#ffe680", "#ffb02a", "#ff7a1a" } },
			flatRing(FEET + 0.06, 3, { "#fff6c2", "#ff9a1f" }, 1),
			disc({ "#ff9a1f" }, 8, 0.6),
		},
		rings = {
			{ y = FEET + 0.05, r = 3, width = 0.4, colors = { "#fff6c2", "#c2410c" }, spin = 0.8 },
			{ y = -0.6, r = 2.5, width = 0.16, colors = { "#ffe27a", "#ff7a1a" }, tilt = 70, spin = 1.6 },
			{ y = -0.6, r = 2.5, width = 0.16, colors = { "#ffe27a", "#ff7a1a" }, tilt = -70, spin = -1.6 },
		},
		crown = { n = 7, r = 0.9, colors = { "#fff6c2", "#ffb21a" } },
		orbits = {
			-- Solar flares: bright loops thrown up round you on steep, crossing paths.
			{ n = 2, r = 2.6, y = 0.4, speed = 1.3, tilt = 60, emit = comet({ "#fff6c2", "#ff9a1f" }, 1.1, 1) },
			{ n = 2, r = 2.6, y = 0.4, speed = -1.1, tilt = -60, emit = comet({ "#ffe27a", "#ff5a1a" }, 1, 1) },
		},
		pillars = { { x = 0, z = 0, height = 80, width = 1.4, colors = { "#ffe27a", "#ffb21a", "#c2410c" } } },
		trail = { width = 4.2, life = 1.4, colors = { "#fff6c2", "#ffb21a", "#c2410c" } },
	},
	-- Sandglass City's (under the Dune Sea): Sand Veil. A soft whirl of golden sand turning round you
	-- in long ribbons, grains pouring down past you like an hourglass and gathering in a bright drift
	-- at your feet, shards of sun-glass catching the light, a thin column of falling sand.
	sandveil = {
		colors = { "#fff1cf", "#e9b96a", "#8a5a2b" },
		blurb = "Sand Veil: golden sand whirling round you in ribbons, pouring down like an hourglass",
		icon = WISP,
		emit = {
			-- The veil: long soft wisps of sand turning round you.
			{ at = V(0, 0.2, 0), tex = WISP, rate = 4, life = { 1.4, 2 }, speed = { 0.3, 0.8 }, spread = 180, size = { 1.6, 2.6 }, spin = 160, drag = 1, light = 0.15, colors = { "#e9c58a", "#c98b45" } },
			-- Grains pouring down past you, slowing as they land.
			{ at = V(0, 4.6, 0), tex = EMBER, rate = 16, life = { 1.3, 1.7 }, speed = { 0.1, 0.4 }, spread = 40, size = { 0.26, 0.12 }, accel = V(0, -4.5, 0), light = 0.8, colors = { "#fff1cf", "#e9b96a", "#b87a35" } },
			-- Sun-glass glints blinking on and off.
			{ at = V(0, 0.4, 0), tex = STAR, rate = 4, life = { 0.8, 1.2 }, speed = { 0.3, 0.8 }, spread = 180, size = { 0.5, 0.5 }, sizeKeys = TWINKLE, light = 1, colors = { "#ffffff", "#ffd98a" } },
			{ at = V(0, 0, 0), tex = GLOW, rate = 1, life = { 1.4, 1.8 }, speed = { 0, 0 }, size = { 4, 4.6 }, light = 0.15, colors = { "#c98b45" }, locked = true },
			-- The drift at your feet, turning slowly.
			{ at = V(0, FEET + 0.1, 0), tex = WISP, rate = 1.6, life = { 2, 2.6 }, speed = { 0.01, 0.01 }, size = { 6, 7.4 }, light = 0.35, colors = { "#fff1cf", "#c98b45" }, locked = true, flat = true, spin = 110 },
			flatRing(FEET + 0.06, 3, { "#fff1cf", "#e9b96a" }, 0.9),
			disc({ "#d89a4e" }, 8, 0.5),
		},
		rings = {
			{ y = FEET + 0.05, r = 3, width = 0.34, colors = { "#fff1cf", "#8a5a2b" }, spin = 0.7 },
			{ y = -0.8, r = 2.5, width = 0.2, colors = { "#fff1cf", "#d89a4e" }, tilt = 16, spin = 1.3 },
			{ y = 0.9, r = 2.1, width = 0.16, colors = { "#fff1cf", "#d89a4e" }, tilt = -16, spin = 1.6 },
		},
		orbits = {
			-- Ribbons of sand winding round you, one low, one high.
			{ n = 2, r = 2.7, y = -0.6, speed = 1.1, tilt = 14, emit = comet({ "#fff1cf", "#d89a4e" }, 1, 1.1) },
			{ n = 2, r = 2.2, y = 1.2, speed = 1.4, tilt = -14, emit = comet({ "#ffe6b0", "#b87a35" }, 0.8, 1) },
		},
		pillars = { { x = 0, z = 0, height = 80, width = 1.1, colors = { "#fff1cf", "#e9b96a", "#8a5a2b" } } },
		trail = { width = 4.2, life = 1.5, colors = { "#fff1cf", "#e9b96a", "#8a5a2b" } },
	},
	-- Velora 1955's (shared/PastCase): Time Slip. A great clock of light at your feet, its hands
	-- running backwards; two rings of time crossing round you, one of 1955's gold and one of today's
	-- neon teal; sparks falling up; moments of the past winking in and out.
	timeslip = {
		colors = { "#fff3d0", "#ffb84d", "#2fd6c8" },
		blurb = "Time Slip: a clock of light at your feet running backwards, 1955's gold and today's neon crossing round you",
		icon = DIAL,
		emit = {
			-- The clock: its dial still, the hands sweeping back over it.
			{ at = V(0, FEET + 0.1, 0), tex = DIAL, rate = 0.5, life = { 2.6, 2.6 }, speed = { 0.01, 0.01 }, size = { 8, 8 }, light = 0.9, colors = { "#ffe2a0", "#ffc870" }, locked = true, flat = true, turn = 0, fade = { 1, 0.05, 0.05, 1 } },
			{ at = V(0, FEET + 0.14, 0), tex = HOUR, rate = 0.125, life = { 8.6, 8.6 }, speed = { 0.01, 0.01 }, size = { 8, 8 }, light = 0.9, colors = { "#2f8fff", "#2f8fff" }, locked = true, flat = true, turn = -45, fadeKeys = { { 0, 1 }, { 0.07, 0.05 }, { 0.93, 0.05 }, { 1, 1 } } },
			{ at = V(0, FEET + 0.18, 0), tex = MINUTE, rate = 0.5, life = { 2.3, 2.3 }, speed = { 0.01, 0.01 }, size = { 8, 8 }, light = 0.9, colors = { "#8ffff2", "#8ffff2" }, locked = true, flat = true, turn = -180, fadeKeys = { { 0, 1 }, { 0.13, 0.05 }, { 0.87, 0.05 }, { 1, 1 } } },
			-- Sparks falling up, gathering speed.
			{ at = V(0, FEET + 0.3, 0), tex = EMBER, rate = 11, life = { 1.4, 2 }, speed = { 0.2, 0.6 }, spread = 55, size = { 0.3, 0.12 }, accel = V(0, 3.2, 0), light = 0.9, colors = { "#ffc870", "#fff3d0", "#2fd6c8" } },
			-- Moments winking in and out round you.
			{ at = V(0, 0.4, 0), tex = STAR, rate = 4, life = { 0.8, 1.3 }, speed = { 0.2, 0.7 }, spread = 180, size = { 0.45, 0.45 }, sizeKeys = TWINKLE, light = 1, colors = { "#ffffff", "#8ffff2" } },
			{ at = V(0, 0, 0), tex = GLOW, rate = 1.5, life = { 1.6, 2 }, speed = { 0, 0 }, size = { 4.4, 5 }, light = 0.15, colors = { "#ffb84d" }, locked = true },
			disc({ "#d98a2e" }, 9, 0.35),
		},
		rings = {
			-- Then and now, turning against each other.
			{ y = 0, r = 2.7, width = 0.24, colors = { "#ffb84d", "#ff9420" }, tilt = 28, spin = 0.55 },
			{ y = 0, r = 2.45, width = 0.24, colors = { "#5cf0e2", "#14b8ac" }, tilt = -32, spin = -0.55 },
		},
		orbits = {
			{ n = 1, r = 2.7, y = 0, speed = 0.8, tilt = 28, emit = comet({ "#fff3d0", "#ffb84d" }, 1.1, 1) },
			{ n = 1, r = 2.45, y = 0, speed = -0.8, tilt = -32, emit = comet({ "#d8fffa", "#2fd6c8" }, 1.1, 1) },
		},
		pillars = { { x = 0, z = 0, height = 80, width = 1.1, colors = { "#fff3d0", "#ffb84d", "#2fd6c8" } } },
		trail = { width = 4.2, life = 1.5, colors = { "#ffb84d", "#fff3d0", "#2fd6c8" } },
	},
	-- Fathom's (shared/Fathom): Lantern Tide. Two shoals of little lantern fish circling you through a
	-- slow rise of bubbles, the lamps they carry warm on the deep blue; a lantern's light at your feet.
	lanterntide = {
		colors = { "#fff0c9", "#ffb23a", "#128a9c" },
		blurb = "Lantern Tide: little glowing fish circling you through rising bubbles, their lanterns lit",
		icon = "lanternfishone",
		emit = {
			-- Bubbles, big slow ones and strings of small.
			{ at = V(0, FEET + 0.3, 0), tex = BUBBLE, rate = 5, life = { 2.2, 3 }, speed = { 0.8, 1.6 }, spread = 42, size = { 0.3, 0.42 }, accel = V(0, 0.9, 0), light = 0.35, colors = { "#eafffc", "#9fe9ff" } },
			{ at = V(0, FEET + 0.3, 0), tex = BUBBLE, rate = 11, life = { 1.4, 2.2 }, speed = { 1.2, 2.4 }, spread = 28, size = { 0.13, 0.17 }, accel = V(0, 1.4, 0), light = 0.5, colors = { "#ffffff", "#9fe9ff" } },
			-- What drifts in deep water, catching the lamps.
			{ at = V(0, 0.4, 0), tex = STAR, rate = 5, life = { 1.1, 1.7 }, speed = { 0.15, 0.5 }, spread = 180, size = { 0.3, 0.3 }, sizeKeys = TWINKLE, light = 1, colors = { "#fff0c9", "#7ff5ea" } },
			{ at = V(0, 0, 0), tex = GLOW, rate = 1.5, life = { 1.8, 2.2 }, speed = { 0, 0 }, size = { 5, 5.6 }, light = 0.2, colors = { "#2fb6c6" }, locked = true },
			disc({ "#ffb23a" }, 9, 0.45),
		},
		rings = {
			{ y = FEET + 0.05, r = 2.9, width = 0.3, colors = { "#7ff5ea", "#128a9c" }, spin = 0.2 },
			-- The shoals, one over the other, each the other's way round (over on its back it swims back).
			{ y = 0.75, r = 2.8, width = 1.5, colors = { "#ffffff", "#ffffff" }, tilt = 13, spin = 0.06, tex = "lanternfish", speed = 0.24 },
			{ y = -1.15, r = 2.45, width = 1.25, colors = { "#ffffff", "#ffffff" }, tilt = 194, spin = 0.05, tex = "lanternfish", speed = 0.3 },
		},
		pillars = { { x = 0, z = 0, height = 80, width = 1.3, colors = { "#fff0c9", "#ffb23a", "#128a9c" } } },
		trail = { width = 4.2, life = 1.5, colors = { "#fff0c9", "#ffb23a", "#128a9c" } },
	},
	-- Grimsworth Manor's (the secret garage under the hill): Poltergeist. Candles floating round you
	-- on their own, their little flames bobbing; a violet haunting mist curling up off you; debris
	-- tossed round on crossing, tilted paths; a cold ring of ghost light at your feet that flickers.
	poltergeist = {
		colors = { "#f6eeff", "#b99cff", "#2a1640" },
		blurb = "Poltergeist: candles floating round you on their own, a violet mist curling up and things flung about",
		icon = WISP,
		emit = {
			-- The haunting mist: violet wisps curling up and away, and a pale glow round you.
			{ at = V(0, -0.8, 0), tex = WISP, rate = 6, life = { 1.4, 1.9 }, speed = { 0.8, 1.6 }, spread = 60, size = { 1.4, 2.6 }, accel = V(0, 1.2, 0), spin = 140, drag = 1.2, light = 0.5, colors = { "#f6eeff", "#b99cff" } },
			{ at = V(0, 0, 0), tex = GLOW, rate = 2, life = { 1.4, 1.8 }, speed = { 0, 0 }, size = { 5, 6 }, light = 0.35, colors = { "#b99cff" }, locked = true },
			-- Cold mist pooling at your feet, turning against the wisps.
			{ at = V(0, FEET + 0.1, 0), tex = WISP, rate = 1.6, life = { 2, 2.6 }, speed = { 0.01, 0.01 }, size = { 6.5, 8 }, light = 0.3, colors = { "#e8dcff", "#7a5ad6" }, locked = true, flat = true, spin = -140 },
			-- Ghost lights blinking on and off round you.
			{ at = V(0, 0.2, 0), tex = STAR, rate = 4, life = { 0.8, 1.2 }, speed = { 0.3, 0.9 }, spread = 180, size = { 0.4, 0.4 }, sizeKeys = TWINKLE, light = 1, colors = { "#ffffff", "#d8c4ff" } },
			flatRing(FEET + 0.06, 3, { "#f6eeff", "#b99cff" }, 0.85),
			disc({ "#7a5ad6" }, 8, 0.5),
		},
		rings = {
			{ y = FEET + 0.05, r = 3, width = 0.32, colors = { "#f6eeff", "#2a1640" }, spin = -0.7 },
			{ y = -0.5, r = 2.5, width = 0.12, colors = { "#e8dcff", "#7a5ad6" }, tilt = 24, spin = 1.2 },
			{ y = 0.6, r = 2.2, width = 0.1, colors = { "#e8dcff", "#7a5ad6" }, tilt = -30, spin = -1.5 },
		},
		orbits = {
			-- The floating candles: warm little flames over a halo, drifting round you slowly.
			{
				n = 3,
				r = 2.3,
				y = 0.9,
				speed = 0.6,
				tilt = 6,
				emit = {
					{ at = V(0, 0.15, 0), tex = FIRE, rate = 14, life = { 0.25, 0.35 }, speed = { 0.4, 0.7 }, spread = 8, size = { 0.5, 0.08 }, light = 1, colors = { "#fff2b8", "#ff9a3a" } },
					{ at = V(0, 0.1, 0), tex = GLOW, rate = 8, life = { 0.2, 0.25 }, speed = { 0, 0 }, size = { 1.1, 0.9 }, light = 0.6, colors = { "#ffcf7a" } },
				},
			},
			-- Things flung round the room on crossing, tilted paths.
			{ n = 2, r = 2.8, y = 0, speed = 1.7, tilt = 55, emit = comet({ "#f6eeff", "#b99cff" }, 0.8, 0.9) },
			{ n = 1, r = 2.6, y = 0.3, speed = -1.4, tilt = -50, emit = comet({ "#e8dcff", "#9a7aff" }, 0.7, 0.9) },
		},
		pillars = { { x = 0, z = 0, height = 80, width = 1.4, colors = { "#f6eeff", "#b99cff", "#2a1640" } } },
		trail = { width = 4, life = 1.6, colors = { "#f6eeff", "#b99cff", "#2a1640" } },
	},
	-- Station 13's (shared/LineZero): Night Signal. Line Zero's signals, red, amber and green, run
	-- round you one behind another over a ring of steel rail laid at your feet.
	nightsignal = {
		colors = { "#ff4b3e", "#ffc02e", "#1fd873" },
		blurb = "Night Signal: red, amber and green signal lamps run round you over a ring of railway track",
		icon = LENS,
		emit = {
			-- The track (no spin: each copy lies exactly on the last) and its green glow on the ground.
			{ at = V(0, FEET + 0.1, 0), tex = RAILS, rate = 1.5, life = { 1.3, 1.5 }, speed = { 0.01, 0.01 }, size = { 7.4, 7.4 }, light = 0, colors = { "#eef4f6" }, locked = true, flat = true },
			disc({ "#1fd873" }, 7.5, 0.55),
			-- Sparks off the rail, a glint at a time, and a wisp of tunnel steam.
			{ at = V(0, FEET + 0.3, 0), tex = STAR, rate = 7, life = { 0.7, 1.1 }, speed = { 1.2, 2.6 }, spread = 70, size = { 0.28, 0.28 }, sizeKeys = TWINKLE, accel = V(0, -1.4, 0), light = 1, colors = { "#ffffff", "#ffe2a0" } },
			{ at = V(0, FEET + 0.4, 0), tex = SMOKE, rate = 2.5, life = { 1.6, 2.2 }, speed = { 0.7, 1.2 }, spread = 60, size = { 1, 2.2 }, drag = 1.2, fade = { 1, 0.86, 0.9, 1 }, colors = { "#cfe6dc" } },
		},
		orbits = {
			signalLamp("#ff5a48", "#ff2a1c", 0),
			signalLamp("#ffc93f", "#ffa800", 1 / 3),
			signalLamp("#45f29a", "#10d867", 2 / 3),
		},
		pillars = { { x = 0, z = 0, height = 80, width = 1.3, colors = { "#eafff3", "#1fd873", "#0a3a22" } } },
		trail = { width = 4, life = 1.6, colors = { "#ff4b3e", "#ffc02e", "#1fd873" } },
	},
	-- The cliff lab's (shared/CliffLab): Free Fall. Gravity's let go of the ground round you: bolts
	-- and chips of rock lift off it, turn over slowly and drift up, inside a violet field whose
	-- rings climb past you, tilted like a gyroscope.
	freefall = {
		colors = { "#f4ecff", "#a970ff", "#ff8a3a" },
		blurb = "Free Fall: bolts and pebbles lift off the ground round you and drift up through violet rings",
		icon = BOLT,
		emit = {
			-- The loose things: slow, solid (no glow), each tumbling its own way. They stay a little
			-- out from the body, so they float round you and never cover you.
			{ at = V(-2.1, FEET + 0.2, 0.5), tex = BOLT, rate = 1.4, life = { 4.2, 5 }, speed = { 0.5, 0.9 }, spread = 26, size = { 0.62, 0.52 }, accel = V(0, 0.22, 0), spin = 55, light = 0, colors = { "#eceef4", "#cfd3de" } },
			{ at = V(2.1, FEET + 0.2, -0.4), tex = BOLT, rate = 1.2, life = { 4.2, 5 }, speed = { 0.5, 0.9 }, spread = 26, size = { 0.5, 0.44 }, accel = V(0, 0.24, 0), spin = 75, light = 0, colors = { "#ffb27a", "#e0813f" } },
			{ at = V(1.6, FEET + 0.2, 1.5), tex = PEBBLE, rate = 1.2, life = { 3.8, 4.8 }, speed = { 0.4, 0.9 }, spread = 30, size = { 0.55, 0.45 }, accel = V(0, 0.2, 0), spin = 40, light = 0, colors = { "#c9bfd6", "#a79cba" } },
			{ at = V(-1.6, FEET + 0.2, -1.5), tex = PEBBLE, rate = 1.2, life = { 3.8, 4.8 }, speed = { 0.4, 0.9 }, spread = 30, size = { 0.4, 0.34 }, accel = V(0, 0.26, 0), spin = 60, light = 0, colors = { "#d8d0e2", "#b3a8c6" } },
			-- Dust let go with them, a glint at a time.
			{ at = V(0, FEET + 0.2, 0), tex = STAR, rate = 6, life = { 1.6, 2.2 }, speed = { 0.6, 1.3 }, spread = 50, size = { 0.26, 0.26 }, sizeKeys = TWINKLE, accel = V(0, 0.5, 0), light = 1, colors = { "#ffffff", "#c79bff" } },
			-- The field: a ring lit into the ground and a faint swirl inside it.
			{ at = V(0, FEET + 0.1, 0), tex = WISP, rate = 1.4, life = { 2.2, 2.8 }, speed = { 0.01, 0.01 }, size = { 5.5, 6.5 }, light = 0.4, colors = { "#d9c2ff", "#8b45ff" }, locked = true, flat = true, spin = 90 },
			flatRing(FEET + 0.06, 3, { "#e9dcff", "#8b45ff" }, 1),
			disc({ "#8b45ff" }, 8, 0.6),
		},
		rings = {
			{ y = FEET + 0.05, r = 3, width = 0.34, colors = { "#f4ecff", "#8b45ff" }, spin = 0.4 },
			{ y = -0.4, r = 2.7, width = 0.2, colors = { "#f4ecff", "#a970ff" }, tilt = 24, spin = 0.35 },
			{ y = -0.1, r = 2.45, width = 0.16, colors = { "#ffd2ad", "#ff8a3a" }, tilt = -28, spin = -0.28 },
		},
		orbits = {
			-- Two bolts caught in the field, sparking as they go round.
			{ n = 2, r = 2.6, y = 0.4, speed = 0.45, tilt = 24, emit = comet({ "#f4ecff", "#a970ff" }, 0.8, 0.9) },
		},
		pillars = { { x = 0, z = 0, height = 80, width = 1.4, colors = { "#f4ecff", "#a970ff", "#3a1470" } } },
		trail = { width = 4, life = 1.6, colors = { "#f4ecff", "#a970ff", "#ff8a3a" } },
	},
	-- Snowcrest Peaks' (the Comet Vault under Hollowmere Lodge): Frost Halo. A ring of ice light
	-- floating over your head, snowflakes drifting down out of it, soft aurora light rising either
	-- side of you, frost in a ring at your feet and ice crystals circling on tilted paths.
	frosthalo = {
		colors = { "#ffffff", "#a8f0ff", "#3d7cff" },
		blurb = "Frost Halo: a ring of ice light over your head, snow drifting out of it and an aurora rising beside you",
		icon = SHARD,
		emit = {
			-- The halo's glow and the snow sifting down out of it.
			{ at = V(0, 2.55, 0), tex = GLOW, rate = 2, life = { 1.4, 1.8 }, speed = { 0, 0 }, size = { 1.4, 1.7 }, light = 0.5, colors = { "#c8f4ff" }, locked = true },
			{ at = V(0, 2.6, 0), tex = SNOW, rate = 7, life = { 2.2, 2.8 }, speed = { 1.4, 2.6 }, spread = 75, size = { 0.45, 0.3 }, accel = V(0, -1.1, 0), spin = 50, drag = 1, light = 0.7, colors = { "#ffffff", "#d8f6ff" } },
			-- The halo itself: a crisp ring of light level over your head, bright enough for noon.
			flatRing(2.55, 1.25, { "#ffffff", "#d8f8ff" }, 1),
			flatRing(2.7, 0.95, { "#a8f0ff", "#3d7cff" }, 0.9),
			-- The aurora either side of you: soft green, blue and violet light drifting up, clear of
			-- your body so it never washes you out.
			{ at = V(-2.7, -0.6, 0.6), tex = GLOW, rate = 1.3, life = { 2, 2.6 }, speed = { 0.4, 0.7 }, spread = 12, size = { 1.4, 2 }, accel = V(0, 0.7, 0), light = 0.6, colors = { "#6dffcf", "#3d7cff" } },
			{ at = V(2.7, -0.6, 0.6), tex = GLOW, rate = 1.3, life = { 2, 2.6 }, speed = { 0.4, 0.7 }, spread = 12, size = { 1.4, 2 }, accel = V(0, 0.7, 0), light = 0.6, colors = { "#7fc8ff", "#6a5cff" } },
			-- Frost breath at your feet and ice glints rising.
			{ at = V(0, FEET + 0.1, 0), tex = WISP, rate = 1.6, life = { 2, 2.6 }, speed = { 0.01, 0.01 }, size = { 6, 7.5 }, light = 0.35, colors = { "#eefbff", "#9fe6ff" }, locked = true, flat = true, spin = 120 },
			{ at = V(0, FEET + 0.3, 0), tex = STAR, rate = 5, life = { 0.8, 1.2 }, speed = { 0.6, 1.4 }, spread = 40, size = { 0.35, 0.35 }, sizeKeys = TWINKLE, light = 1, colors = { "#ffffff", "#bff2ff" } },
			flatRing(FEET + 0.06, 3, { "#ffffff", "#a8f0ff" }, 1),
			disc({ "#7fd8ff" }, 8, 0.6),
		},
		rings = {
			-- The halo itself, level over your head, and a fainter one turning the other way.
			{ y = 2.5, r = 1.25, width = 0.42, colors = { "#ffffff", "#a8f0ff" }, spin = 0.9 },
			{ y = 2.6, r = 0.95, width = 0.14, colors = { "#e8fbff", "#3d7cff" }, spin = -1.4 },
			{ y = FEET + 0.05, r = 3, width = 0.34, colors = { "#ffffff", "#3d7cff" }, spin = 0.5 },
		},
		orbits = {
			-- Ice crystals circling slowly on crossing, tilted paths.
			{ n = 3, r = 2.6, y = 0.3, speed = 0.7, tilt = 35, emit = { { at = V(0, 0, 0), tex = SHARD, rate = 6, life = { 0.6, 0.9 }, speed = { 0, 0.3 }, spread = 180, size = { 0.55, 0.15 }, spin = 90, light = 0.9, colors = { "#ffffff", "#a8f0ff" } } } },
			{ n = 2, r = 2.3, y = 0.6, speed = -0.9, tilt = -40, emit = comet({ "#ffffff", "#7fd8ff" }, 0.8, 0.9) },
		},
		pillars = { { x = 0, z = 0, height = 80, width = 1.4, colors = { "#ffffff", "#a8f0ff", "#3d7cff" } } },
		trail = { width = 4, life = 1.5, colors = { "#ffffff", "#a8f0ff", "#3d7cff" } },
	},

	-- The Lost Valley's (the Temple of the Stone Serpent): Emerald Coil. A serpent of green light
	-- wound round you from the ground to your shoulders, its scales sliding along the coils, a
	-- bright head with an amber eye leading them, jungle leaves turning down through it.
	emeraldcoil = {
		colors = { "#eafff2", "#23d98a", "#0b5a3c" },
		blurb = "Emerald Coil: a serpent of green light wound round you, its scales sliding along and jungle leaves turning down",
		icon = SHARD,
		emit = {
			-- Warm valley mist at your feet and a soft green glow behind it all.
			{ at = V(0, FEET + 0.1, 0), tex = WISP, rate = 1.6, life = { 2, 2.6 }, speed = { 0.01, 0.01 }, size = { 6, 7.5 }, light = 0.2, colors = { "#8fe8bd", "#0f8a58" }, locked = true, flat = true, spin = 130 },
			{ at = V(0, 0, 0), tex = GLOW, rate = 1.5, life = { 1.6, 2 }, speed = { 0, 0 }, size = { 5, 5.6 }, light = 0.25, colors = { "#23d98a" }, locked = true },
			-- Leaves drifting down, and gold dust off the old stones rising.
			falling(LEAF, "#4fd08a", 1.4, V(0, 2.4, 0)),
			{ at = V(0, FEET + 0.3, 0), tex = STAR, rate = 5, life = { 0.9, 1.3 }, speed = { 0.8, 1.8 }, spread = 40, size = { 0.34, 0.34 }, sizeKeys = TWINKLE, light = 1, colors = { "#fff3c4", "#e0b24a" } },
			flatRing(FEET + 0.06, 3, { "#e0b24a", "#23d98a" }, 0.6),
			disc({ "#0f8a58" }, 7.5, 0.35),
		},
		rings = {
			-- The coils: all leaning the same way and narrowing as they climb, so they read as one
			-- long body wound round you.
			{ y = -2.35, r = 2.75, width = 0.5, colors = { "#0a6b43", "#3df0a0", "#0a6b43" }, tilt = 11, spin = 0.55 },
			{ y = -1.35, r = 2.5, width = 0.44, colors = { "#0a6b43", "#3df0a0", "#0a6b43" }, tilt = 11, spin = 0.55 },
			{ y = -0.35, r = 2.25, width = 0.38, colors = { "#0c7a4d", "#4df5ac", "#0c7a4d" }, tilt = 11, spin = 0.55 },
			{ y = 0.65, r = 2, width = 0.3, colors = { "#109a62", "#6cffc0", "#109a62" }, tilt = 11, spin = 0.55 },
		},
		orbits = {
			-- Scales sliding along the coils.
			{ n = 3, r = 2.5, y = -1.35, speed = 0.55, tilt = 11, emit = { { at = V(0, 0, 0), tex = SHARD, rate = 7, life = { 0.5, 0.8 }, speed = { 0, 0.15 }, spread = 180, size = { 0.5, 0.12 }, spin = 60, light = 0.9, colors = { "#eafff2", "#23d98a" } } } },
			-- The head, up by your shoulders: a bright green glow round an amber eye.
			{
				n = 1,
				r = 2.05,
				y = 1.15,
				speed = 0.55,
				tilt = 11,
				emit = {
					{ at = V(0, 0, 0), tex = GLOW, rate = 24, life = { 0.3, 0.42 }, speed = { 0, 0 }, size = { 1.15, 0.35 }, light = 0.7, colors = { "#5cffb4", "#149c66" } },
					{ at = V(0, 0.08, 0), tex = GLOW, rate = 20, life = { 0.1, 0.12 }, speed = { 0, 0 }, size = { 0.5, 0.45 }, light = 1, colors = { "#ffc23a" } },
				},
			},
		},
		pillars = { { x = 0, z = 0, height = 80, width = 0.9, colors = { "#23d98a", "#149c66", "#0b5a3c" } } },
		trail = { width = 4, life = 1.6, colors = { "#eafff2", "#23d98a", "#0b5a3c" } },
	},

	-- Blackgull Prison's (the Contraband driven home, shared/SideQuests "blackgull"): Searchlight. Two
	-- watchtower beams standing up off you and crossing the sky, a third sweeping round the ground
	-- through a barred window, sea fog at your feet and a gull's feathers turning down.
	searchlight = {
		colors = { "#fffaf0", "#ffe08a", "#3d5a73" },
		blurb = "Searchlight: two watchtower beams crossing the sky over you, a third sweeping the ground through cell bars, and sea fog at your feet",
		icon = SWEEP,
		emit = {
			-- The sweep on the ground: once round every eight seconds.
			{ at = V(0, FEET + 0.12, 0), tex = SWEEP, rate = 0.125, life = { 8.6, 8.6 }, speed = { 0.01, 0.01 }, size = { 12, 12 }, light = 0.75, colors = { "#ffeeb8", "#ffeeb8" }, locked = true, flat = true, turn = 45, fadeKeys = { { 0, 1 }, { 0.07, 0.3 }, { 0.93, 0.3 }, { 1, 1 } } },
			-- Fog off the sea, cool and low.
			{ at = V(0, FEET + 0.08, 0), tex = WISP, rate = 1.8, life = { 2.2, 2.8 }, speed = { 0.01, 0.01 }, size = { 6.5, 8.5 }, light = 0.15, colors = { "#b9cedd", "#5f7d94" }, locked = true, flat = true, spin = 35 },
			{ at = V(0, 0, 0), tex = GLOW, rate = 1.5, life = { 1.6, 2 }, speed = { 0, 0 }, size = { 4.6, 5.2 }, light = 0.3, colors = { "#ffe9ad" }, locked = true },
			-- Dust hanging in the light, and feathers.
			{ at = V(0, 0.4, 0), tex = STAR, rate = 6, life = { 0.8, 1.3 }, speed = { 0.2, 0.8 }, spread = 180, size = { 0.38, 0.38 }, sizeKeys = TWINKLE, light = 1, colors = { "#ffffff", "#ffe08a" } },
			{ at = V(0, 2.6, 0), tex = FEATHER, rate = 1.1, life = { 2.6, 3.2 }, speed = { 0.3, 0.9 }, spread = 70, size = { 0.6, 0.55 }, accel = V(0, -1.9, 0), drag = 0.9, spin = 80, light = 0.2, colors = { "#ffffff", "#dfe8ee" } },
		},
		rings = {
			-- An iron cuff, broken loose.
			{ y = 0.1, r = 2.6, width = 0.2, colors = { "#8fa6b8", "#f4f8fb", "#8fa6b8" }, tilt = 24, spin = 0.35 },
			{ y = FEET + 0.05, r = 3, width = 0.24, colors = { "#fff3c8", "#ffd873" }, spin = -0.25 },
		},
		orbits = {
			{ n = 2, r = 2.6, y = 0.1, speed = 0.35, tilt = 24, emit = comet({ "#fffaf0", "#ffe08a" }, 1, 1) },
		},
		pillars = {
			{ x = 0, z = 0, height = 46, width = 0.2, wide = 7, lean = 24, spin = 0.09, colors = { "#fffaf0", "#ffeeb8", "#cfe0ee" } },
			{ x = 0, z = 0, height = 46, width = 0.2, wide = 7, lean = 24, spin = -0.075, start = 0.5, colors = { "#fffaf0", "#ffeeb8", "#cfe0ee" } },
		},
		trail = { width = 4.2, life = 1.5, colors = { "#fffaf0", "#ffe08a", "#3d5a73" } },
		floor = "ring",
	},

	-- The Velora Motor Museum after dark (shared/MotorNight): Night Parade. Six little cars of light, the
	-- museum's own exhibits, drive round and round you over hill and dale, each with a ribbon of its light
	-- behind it, under a slow fall of glitter.
	nightparade = {
		colors = { "#ffe3a3", "#c58bff", "#4a1a8a" },
		blurb = "Night Parade: six tiny museum cars, made of light, drive circles round you and leave glowing trails",
		icon = TOYCAR,
		emit = {
			disc({ "#5a2aa0" }, 8.5, 0.15),
			{ at = V(0, 0, 0), tex = GLOW, rate = 1.5, life = { 1.6, 2 }, speed = { 0, 0 }, size = { 4.6, 5.2 }, light = 0.3, colors = { "#b98aff" }, locked = true },
			{ at = V(0, 0.6, 0), tex = STAR, rate = 7, life = { 0.9, 1.4 }, speed = { 0.2, 0.9 }, spread = 180, size = { 0.4, 0.4 }, sizeKeys = TWINKLE, light = 1, colors = { "#ffffff", "#ffe3a3" } },
			{ at = V(0, 2.6, 0), tex = CONFETTI, rate = 1.6, life = { 2.6, 3.2 }, speed = { 0.3, 0.9 }, spread = 70, size = { 0.2, 0.17 }, accel = V(0, -1.7, 0), drag = 0.9, spin = 90, flip = 10, light = 0.5, colors = { "#ffd98a", "#c58bff" } },
		},
		rings = {
			{ y = FEET + 0.05, r = 3.1, width = 0.24, colors = { "#8a4fd8", "#c58bff" }, spin = 0.2 },
		},
		orbits = {
			{
				n = 6,
				r = 3.15,
				y = -0.7,
				speed = 0.13,
				tilt = 21,
				emit = {
					{ at = V(0, 0, 0), tex = STAR, rate = 5, life = { 0.6, 1 }, speed = { 0.1, 0.5 }, spread = 180, size = { 0.3, 0 }, light = 1, colors = { "#ffffff", "#ffe9bf" }, spin = 90 },
				},
				toys = {
					{ model = "toy1", color = "#3fce78", deep = "#1f8a55" },
					{ model = "toy2", color = "#f0a52e", deep = "#b5661a" },
					{ model = "toy3", color = "#9a55f0", deep = "#6a2fc4" },
					{ model = "toy2", color = "#2fb4e8", deep = "#1f78b8" },
					{ model = "toy1", color = "#f0559c", deep = "#b52a72" },
					{ model = "toy3", color = "#e8cf4a", deep = "#a8842a" },
				},
			},
		},
		trail = { width = 4.2, life = 1.5, colors = { "#ffe3a3", "#c58bff", "#4a1a8a" } },
		floor = "ring",
	},

	-- Canary Deep (the abandoned mine under the Old Granite Quarry): Gem Vein. The ground cracks open
	-- in glowing seams that spread out from your feet and heal again; cut gems lift out of them and
	-- turn slowly round you, with rock dust, glints and two leaning rings of light.
	gemvein = {
		colors = { "#ffd9f6", "#d86bff", "#6a2bd9" },
		blurb = "Gem Vein: glowing seams crack open under your feet, and cut gems rise out of them and circle you",
		icon = GEM,
		emit = {
			-- The seams: each opens from nothing to its full reach, holds, and fades as the next one
			-- opens turned another way. A wide soft one under them for the light they throw.
			{ at = V(0, FEET + 0.12, 0), tex = CRACKS, rate = 0.55, life = { 3.6, 3.6 }, speed = { 0.01, 0.01 }, size = { 11, 11 }, sizeKeys = { { 0, 0.14 }, { 0.12, 0.6 }, { 0.3, 0.93 }, { 1, 1.03 } }, light = 0.55, colors = { "#ff7fe6", "#8b3dff" }, locked = true, flat = true, fadeKeys = { { 0, 0.6 }, { 0.08, 0.05 }, { 0.6, 0.12 }, { 1, 1 } } },
			disc({ "#4a1a9e" }, 8, 0.1),
			-- Cut gems lifting out of the ground, turning over as they go.
			{ at = V(0, FEET + 0.2, 0), tex = GEM, rate = 5, life = { 1.9, 2.6 }, speed = { 1.8, 2.8 }, spread = 28, size = { 0.62, 0.3 }, sizeKeys = { { 0, 0.1 }, { 0.15, 1.1 }, { 0.75, 0.9 }, { 1, 0 } }, drag = 0.4, spin = 60, light = 0.45, colors = { "#ff9ceb", "#b06bff" } },
			{ at = V(0, FEET + 0.2, 0), tex = GEM, rate = 2.2, life = { 2, 2.8 }, speed = { 1.4, 2.2 }, spread = 40, size = { 0.42, 0.2 }, sizeKeys = { { 0, 0.1 }, { 0.15, 1.1 }, { 0.75, 0.9 }, { 1, 0 } }, drag = 0.4, spin = -70, light = 0.45, colors = { "#ffffff", "#8fe3ff" } },
			-- Crumbs of rock kicked up as the seams open, and a little dust.
			{ at = V(0, FEET + 0.15, 0), tex = PEBBLE, rate = 5, life = { 0.6, 0.9 }, speed = { 3, 5 }, spread = 42, size = { 0.2, 0.12 }, accel = V(0, -11, 0), spin = 200, light = 0.05, colors = { "#8d7aa3", "#5a4b6e" } },
			-- Light off the facets.
			{ at = V(0, 0.2, 0), tex = STAR, rate = 9, life = { 0.6, 1.1 }, speed = { 0.4, 1.4 }, spread = 180, size = { 0.45, 0.45 }, sizeKeys = TWINKLE, light = 1, colors = { "#ffffff", "#f3a8ff" } },
			{ at = V(0, 0, 0), tex = GLOW, rate = 1.5, life = { 1.6, 2 }, speed = { 0, 0 }, size = { 4.8, 5.4 }, light = 0.4, colors = { "#c678ff" }, locked = true },
		},
		rings = {
			{ y = 0.1, r = 2.6, width = 0.2, colors = { "#ffd9f6", "#b45bff", "#ffd9f6" }, tilt = 22, spin = 0.4 },
			{ y = FEET + 0.05, r = 3, width = 0.2, colors = { "#c25bff", "#6a2bd9" }, spin = -0.3 },
		},
		orbits = {
			-- Six stones circling on two crossing paths, each with its own trail of glints.
			{ n = 3, r = 2.7, y = 0.4, speed = 0.4, tilt = 20, emit = { { at = V(0, 0, 0), tex = STAR, rate = 7, life = { 0.5, 0.8 }, speed = { 0, 0.2 }, spread = 180, size = { 0.3, 0.05 }, light = 1, colors = { "#ffffff", "#e08bff" } } }, lamp = { tex = GEM, size = 0.85, color = "#ff9ceb" } },
			{ n = 3, r = 2.2, y = -0.9, speed = -0.5, tilt = -16, emit = { { at = V(0, 0, 0), tex = STAR, rate = 5, life = { 0.4, 0.7 }, speed = { 0, 0.2 }, spread = 180, size = { 0.26, 0.05 }, light = 1, colors = { "#ffffff", "#a8c8ff" } } }, lamp = { tex = GEM, size = 0.62, color = "#a77bff" } },
		},
		trail = { width = 4.2, life = 1.5, colors = { "#ffd9f6", "#c25bff", "#4b1a9e" } },
	},

	-- Mount Ember's hidden forge (the Caldera poured, driven out and cooled in the sea). Threads of lava
	-- falling out of the sky round you, splashing on a pool of cracked black crust.
	firefall = {
		colors = { "#ffe08a", "#ff6a14", "#5c1712" },
		blurb = "Firefall: lava pours down round you and splashes on glowing black crust",
		icon = DROP,
		emit = {
			-- The crust: two copies out at a time, one easing in as the other goes, so the seams smoulder.
			{ at = V(0, FEET + 0.1, 0), tex = CRUST, rate = 0.5, life = { 4, 4 }, speed = { 0.01, 0.01 }, size = { 10.5, 10.5 }, light = 0, colors = { "#ffffff" }, locked = true, flat = true, fadeKeys = { { 0, 1 }, { 0.25, 0 }, { 0.75, 0 }, { 1, 1 } } },
			disc({ "#ff5a14" }, 13, 0.4),
			-- Each fall's splash: drops thrown up and pulled back down, and the hot spot it lands on.
			splash(-2.7, 0.8),
			splash(2.6, 1.1),
			splash(1.3, -2.8),
			hotspot(-2.7, 0.8),
			hotspot(2.6, 1.1),
			hotspot(1.3, -2.8),
			-- Embers off the crust.
			{ at = V(0, FEET + 0.2, 0), tex = EMBER, rate = 16, life = { 1.6, 2.6 }, speed = { 1.5, 3.4 }, spread = 48, size = { 0.42, 0.1 }, accel = V(0, 1.6, 0), drag = 0.5, light = 0.35, colors = { "#ffb52e", "#ff5a14", "#d92a00" }, fade = { 0.2, 0, 0.1, 1 } },
			{ at = V(0, FEET + 0.4, 0), tex = SMOKE, rate = 2, life = { 1.8, 2.6 }, speed = { 0.8, 1.6 }, spread = 50, size = { 1, 2 }, accel = V(0, 0.8, 0), spin = 16, fade = { 1, 0.7, 0.8, 1 }, colors = { "#4a2a22", "#15100f" } },
		},
		pillars = {
			{ x = -2.7, z = 0.8, height = 34, width = 0.95, colors = { "#ffffff" }, fall = true },
			{ x = 2.6, z = 1.1, height = 34, width = 0.8, colors = { "#ffffff" }, fall = true },
			{ x = 1.3, z = -2.8, height = 34, width = 1.1, colors = { "#ffffff" }, fall = true },
		},
		trail = { width = 4.2, life = 1.5, colors = { "#ffe08a", "#ff5a14", "#3a0f0a" } },
	},

	-- The Breakaway (the car nobody can catch, shared/Breakaway): Flying Sparks. Its chain still drags
	-- behind you: hot sparks spray off the ground, arc up and fall back, two smoking tyre tracks burn
	-- in at your heels, and embers of it blow past. No rings: it's all going somewhere, fast.
	flyingsparks = {
		colors = { "#fff3c9", "#ffb020", "#e0301e" },
		blurb = "Flying Sparks: a snapped chain drags behind you, spraying hot sparks and leaving smoking tyre tracks",
		icon = SPARK,
		emit = {
			-- The spray: long hot sparks thrown up off the ground, falling back as they cool.
			{ at = V(-0.9, FEET + 0.15, 1.1), tex = SPARK, rate = 26, life = { 0.35, 0.75 }, speed = { 9, 17 }, spread = 34, size = { 0.5, 0.08 }, accel = V(0, -30, 0), along = true, light = 1, colors = { "#ffffff", "#ffd873", "#ff6a1a" } },
			{ at = V(0.9, FEET + 0.15, 1.1), tex = SPARK, rate = 26, life = { 0.35, 0.75 }, speed = { 9, 17 }, spread = 34, size = { 0.5, 0.08 }, accel = V(0, -30, 0), along = true, light = 1, colors = { "#ffffff", "#ffd873", "#ff6a1a" } },
			-- The fine ones that hang and drift.
			{ at = V(0, FEET + 0.6, 0.6), tex = EMBER, rate = 14, life = { 1, 1.8 }, speed = { 1.5, 4 }, spread = 60, size = { 0.26, 0.06 }, accel = V(0, 1.4, 0), drag = 1.2, light = 1, colors = { "#fff3c9", "#ffb020", "#e0301e" } },
			-- Tyre smoke rolling off your heels.
			{ at = V(-1.2, FEET + 0.35, 1.2), tex = SMOKE, rate = 5, life = { 0.9, 1.5 }, speed = { 0.8, 2 }, spread = 40, size = { 0.7, 2.3 }, accel = V(0, 1.2, 0), drag = 1, spin = 50, light = 0.1, colors = { "#d8d2d0", "#8d8686" } },
			{ at = V(1.2, FEET + 0.35, 1.2), tex = SMOKE, rate = 5, life = { 0.9, 1.5 }, speed = { 0.8, 2 }, spread = 40, size = { 0.7, 2.3 }, accel = V(0, 1.2, 0), drag = 1, spin = -50, light = 0.1, colors = { "#d8d2d0", "#8d8686" } },
			-- The ground lit by it, flickering hot.
			disc({ "#ff8a1e", "#e0301e" }, 7, 0.5),
			{ at = V(0, -0.4, 0), tex = GLOW, rate = 3, life = { 0.5, 0.8 }, speed = { 0, 0 }, size = { 4.2, 4.8 }, light = 0.45, colors = { "#ffb020" }, locked = true },
		},
		orbits = {
			-- Bright ends of the chain whipping round low, throwing sparks as they go.
			{ n = 2, r = 2.4, y = -2.1, speed = 1.1, tilt = 9, emit = {
				{ at = V(0, 0, 0), tex = GLOW, rate = 24, life = { 0.12, 0.16 }, speed = { 0, 0 }, size = { 0.8, 0.5 }, light = 1, colors = { "#ffd873" } },
				{ at = V(0, 0, 0), tex = SPARK, rate = 22, life = { 0.25, 0.5 }, speed = { 3, 8 }, spread = 70, size = { 0.34, 0.06 }, accel = V(0, -24, 0), along = true, light = 1, colors = { "#ffffff", "#ffb020", "#ff5a14" } },
			} },
		},
		trail = { width = 4.2, life = 1.5, colors = { "#fff3c9", "#ffb020", "#8a1410" } },
	},

	-- Fishing's MASTER ANGLER (every one of the 24 fish): Undertow. A deep current turning round
	-- you: a dark whirl at your feet, bubbles spiralling up, silver glints of fish swept round,
	-- tilted rings of current, a column of sea light.
	undertow = {
		colors = { "#dff6ff", "#1f8fd6", "#06223d" },
		blurb = "Undertow: a deep current turning round you, bubbles and silver fish swept up in it",
		icon = DROP,
		emit = {
			-- Bubbles rising off the whirl, slow and wobbly.
			{ at = V(0, FEET + 0.3, 0), tex = BUBBLE, rate = 12, life = { 1.6, 2.4 }, speed = { 1, 2.2 }, spread = 30, size = { 0.4, 0.18 }, accel = V(0, 1.6, 0), light = 0.6, colors = { "#ffffff", "#7fc8f0" } },
			-- The whirl itself: a dark turning pool under you.
			{ at = V(0, FEET + 0.08, 0), tex = WISP, rate = 2, life = { 1.4, 1.8 }, speed = { 0.01, 0.01 }, size = { 7, 9 }, light = 0.35, colors = { "#1f8fd6", "#06223d" }, locked = true, flat = true, spin = 300 },
			-- Silver glints (small fish caught in the current).
			{ at = V(0, 0, 0), tex = STAR, rate = 5, life = { 0.7, 1.1 }, speed = { 0.4, 1.2 }, spread = 180, size = { 0.35, 0.35 }, sizeKeys = TWINKLE, light = 1, colors = { "#ffffff", "#bfe6ff" } },
			flatRing(FEET + 0.06, 3.2, { "#dff6ff", "#1f8fd6" }, 0.8),
			disc({ "#1f8fd6" }, 9, 0.75),
		},
		rings = {
			{ y = FEET + 0.05, r = 3.2, width = 0.4, colors = { "#dff6ff", "#06223d" }, spin = 1.4 },
			{ y = -0.8, r = 2.7, width = 0.18, colors = { "#7fc8f0", "#1f8fd6" }, tilt = 18, spin = 1.8 },
			{ y = 0.9, r = 2.3, width = 0.14, colors = { "#dff6ff", "#1f8fd6" }, tilt = -18, spin = -2.1 },
		},
		orbits = {
			-- The current sweeping up round you.
			{ n = 4, r = 2.9, y = -1.8, speed = 1.6, tilt = 14, emit = comet({ "#dff6ff", "#1f8fd6" }, 0.8, 0.9) },
			{ n = 3, r = 2.1, y = 1, speed = 2, tilt = -14, emit = comet({ "#ffffff", "#7fc8f0" }, 0.7, 0.9) },
		},
		pillars = { { x = 0, z = 0, height = 80, width = 1.4, colors = { "#dff6ff", "#1f8fd6", "#06223d" } } },
		trail = { width = 4, life = 1.4, colors = { "#dff6ff", "#1f8fd6", "#06223d" } },
	},
	-- The Keeper's Pipes' (Gus's lamp, shared/SideQuests "gus"): Lamplight. A warm keeper's lamp
	-- glowing round you, embers drifting up off its wick, steam curling at your feet from the old
	-- mains, moths of light circling, a brass ring underfoot.
	lamplight = {
		colors = { "#fff4d6", "#ffc070", "#6e4a1e" },
		blurb = "Lamplight: Gus's keeper's lamp glowing round you, steam curling at your feet",
		icon = EMBER,
		emit = {
			{ at = V(0, 0.3, 0), tex = GLOW, rate = 2, life = { 1.6, 2 }, speed = { 0, 0 }, size = { 6, 7.5 }, light = 0.55, colors = { "#ffc070" }, locked = true },
			-- Embers off the wick, rising slow and going out.
			{ at = V(0, -0.6, 0), tex = EMBER, rate = 7, life = { 1.4, 2.2 }, speed = { 0.6, 1.4 }, spread = 35, size = { 0.35, 0.1 }, accel = V(0, 1.2, 0), light = 1, colors = { "#fff4d6", "#ffb04a", "#c2571a" } },
			-- Soft steam curling up round the feet.
			{ at = V(0, FEET + 0.3, 0), tex = WISP, rate = 3, life = { 2, 2.8 }, speed = { 0.3, 0.8 }, spread = 70, size = { 1.6, 3.2 }, accel = V(0, 0.6, 0), spin = 30, light = 0.3, colors = { "#fff4d6", "#d9c7a8" } },
			{ at = V(0, 0.4, 0), tex = STAR, rate = 3, life = { 0.9, 1.3 }, speed = { 0.3, 0.8 }, spread = 180, size = { 0.35, 0.35 }, sizeKeys = TWINKLE, light = 1, colors = { "#ffffff", "#ffd28a" } },
			flatRing(FEET + 0.06, 2.6, { "#ffe2a8", "#c98a2e" }, 0.8),
			disc({ "#ffc070" }, 8, 0.6),
		},
		rings = { { y = FEET + 0.05, r = 2.9, width = 0.26, colors = { "#fff4d6", "#6e4a1e" }, spin = 0.25 } },
		orbits = {
			-- Moths of light round the lamp.
			{ n = 3, r = 2.2, y = 0.9, speed = 0.6, tilt = 20, emit = { { at = V(0, 0, 0), tex = GLOW, rate = 20, life = { 0.4, 0.6 }, speed = { 0, 0.2 }, size = { 1.1, 0.2 }, light = 1, colors = { "#ffffff", "#ffc070" } } } },
			{ n = 2, r = 1.7, y = -0.9, speed = -0.8, tilt = -15, emit = { { at = V(0, 0, 0), tex = GLOW, rate = 20, life = { 0.4, 0.6 }, speed = { 0, 0.2 }, size = { 0.9, 0.2 }, light = 1, colors = { "#fff4d6", "#ffb04a" } } } },
		},
		trail = { width = 3.4, life = 1.3, colors = { "#fff4d6", "#ffc070", "#6e4a1e" } },
	},
	-- The Midnight Run's (shared/SideQuests "midnight"): Tail Lights. Red tail-light streaks
	-- circling you like cars round a night track, a warm headlight glow, sparks off the tarmac and
	-- a white dashed road line turning underfoot.
	taillights = {
		colors = { "#fff1e6", "#ff2a3a", "#1a0f24" },
		blurb = "Tail Lights: red streaks circling you like a night race, a headlight glow and sparks off the road",
		emit = {
			{ at = V(0, 0.3, 0), tex = GLOW, rate = 2, life = { 1.6, 2 }, speed = { 0, 0 }, size = { 6, 7.5 }, light = 0.5, colors = { "#ff5a4a" }, locked = true },
			-- Sparks thrown off the road surface.
			{ at = V(0, FEET + 0.2, 0), tex = SPARK, rate = 8, life = { 0.4, 0.7 }, speed = { 3, 6 }, spread = 60, size = { 0.3, 0.05 }, accel = V(0, -14, 0), light = 1, colors = { "#fff4d6", "#ffb04a" } },
			{ at = V(0, 0.4, 0), tex = STAR, rate = 3, life = { 0.9, 1.3 }, speed = { 0.3, 0.8 }, spread = 180, size = { 0.35, 0.35 }, sizeKeys = TWINKLE, light = 1, colors = { "#ffffff", "#ff8a8a" } },
			flatRing(FEET + 0.06, 2.8, { "#ffffff", "#ff2a3a" }, 0.8),
			disc({ "#ff2a3a" }, 8, 0.55),
		},
		rings = {
			{ y = FEET + 0.05, r = 3.1, width = 0.22, colors = { "#ffffff", "#ffffff" }, spin = 1.2 },
			{ y = -0.4, r = 2.5, width = 0.14, colors = { "#ff2a3a", "#7a0f1c" }, tilt = 10, spin = 1.8 },
		},
		orbits = {
			-- Tail lights lapping you, the fast pair and a slower one higher up.
			{ n = 2, r = 2.6, y = -1.4, speed = 2.2, tilt = 6, emit = comet({ "#ffd0d0", "#ff2a3a" }, 1, 1) },
			{ n = 1, r = 2.1, y = 0.7, speed = -1.5, tilt = -12, emit = comet({ "#fff1e6", "#ff5a4a" }, 0.8, 1) },
		},
		trail = { width = 3.4, life = 1.4, colors = { "#fff1e6", "#ff2a3a", "#1a0f24" } },
	},
	-- The Endless Depths' Abyss Chest's (shared/Depths.AURA): Abyssal. A deep violet dark pooling
	-- round you like the bottom of the pit, motes rising out of it, a slow void ring underfoot and
	-- two pale embers circling like the lanterns of the lost.
	abyssal = {
		colors = { "#efe0ff", "#b45bff", "#14061f" },
		blurb = "Abyssal: the Endless Depths' dark pooling round you, violet motes rising and lost lanterns circling",
		icon = NEBULA,
		emit = {
			{ at = V(0, 0, 0), tex = GLOW, rate = 2, life = { 1.6, 2 }, speed = { 0, 0 }, size = { 5.5, 7 }, light = 0.35, colors = { "#7a2fc4" }, locked = true },
			-- Motes drifting up out of the dark at your feet.
			{ at = V(0, FEET + 0.3, 0), tex = STAR, rate = 6, life = { 1.4, 2 }, speed = { 0.6, 1.4 }, spread = 40, size = { 0.3, 0.3 }, sizeKeys = TWINKLE, accel = V(0, 1.2, 0), light = 1, colors = { "#efe0ff", "#b45bff" } },
			{ at = V(0, FEET + 0.08, 0), tex = NEBULA, rate = 2, life = { 1.8, 2.4 }, speed = { 0.01, 0.01 }, size = { 6, 7.5 }, spin = 40, light = 0.1, colors = { "#3a1060", "#14061f" }, locked = true, flat = true },
			flatRing(FEET + 0.06, 2.8, { "#efe0ff", "#b45bff" }, 0.8),
			disc({ "#3a1060" }, 8, 0.5),
		},
		rings = {
			{ y = FEET + 0.05, r = 2.9, width = 0.24, colors = { "#efe0ff", "#b45bff" }, spin = -0.4 },
			{ y = -0.2, r = 2.3, width = 0.12, colors = { "#b45bff", "#3a1060" }, tilt = 14, spin = 0.7 },
		},
		orbits = {
			{ n = 2, r = 2.4, y = -0.6, speed = 1.1, tilt = 10, emit = comet({ "#efe0ff", "#b45bff" }, 0.8, 1) },
		},
		trail = { width = 3.4, life = 1.5, colors = { "#efe0ff", "#b45bff", "#14061f" } },
	},
	-- The Endless Depths' floor 25 (shared/Depths.MILESTONES): Deep Glow. The light things make
	-- where no sun has been: a sea-green glow breathing round you, glowing spores drifting up and
	-- winking out, little jellyfish lights pulsing round you and a ring of phosphor underfoot.
	deepglow = {
		colors = { "#d8fff0", "#2fe6b0", "#0a3a4a" },
		blurb = "Deep Glow: cave spores drifting up round you, sea-green light breathing and jellyfish lights circling",
		icon = STAR,
		emit = {
			{ at = V(0, 0.2, 0), tex = GLOW, rate = 1.6, life = { 2, 2.6 }, speed = { 0, 0 }, size = { 5, 7.4 }, light = 0.4, colors = { "#2fe6b0", "#1a8fa8" }, locked = true },
			-- Spores: slow, rising, winking.
			{ at = V(0, -1.4, 0), tex = GLOW, rate = 9, life = { 2, 3 }, speed = { 0.3, 0.8 }, spread = 180, size = { 0.34, 0.34 }, sizeKeys = TWINKLE, accel = V(0, 0.7, 0), drag = 0.6, light = 1, colors = { "#d8fff0", "#2fe6b0" } },
			{ at = V(0, FEET + 0.2, 0), tex = STAR, rate = 3, life = { 1.4, 2 }, speed = { 0.4, 0.9 }, spread = 60, size = { 0.3, 0.3 }, sizeKeys = TWINKLE, accel = V(0, 0.9, 0), light = 1, colors = { "#ffffff", "#8affd6" } },
			flatRing(FEET + 0.06, 2.7, { "#d8fff0", "#2fe6b0" }, 0.8),
			disc({ "#1a8fa8" }, 7.5, 0.45),
		},
		rings = {
			{ y = FEET + 0.05, r = 2.8, width = 0.22, colors = { "#d8fff0", "#1a8fa8" }, spin = 0.25 },
		},
		orbits = {
			{ n = 3, r = 2.4, y = 0.2, speed = 0.45, tilt = 12, emit = comet({ "#d8fff0", "#2fe6b0" }, 1, 1.2) },
		},
		trail = { width = 3.2, life = 1.4, colors = { "#d8fff0", "#2fe6b0", "#0a3a4a" } },
	},
	-- The Endless Depths' floor 100: Event Horizon. You at the middle of a black hole's ring: a
	-- bright golden disc of light tilted round you, a second thinner one across it, sparks pulled in
	-- from all sides toward your feet, a dark pool under you and two comets falling round and round.
	eventhorizon = {
		colors = { "#fff4dc", "#ffb457", "#1a0a2a" },
		blurb = "Event Horizon: a black hole's burning ring tilted round you, sparks pulled in from the dark on every side",
		icon = GLOW,
		emit = {
			{ at = V(0, 0, 0), tex = GLOW, rate = 2, life = { 1.6, 2 }, speed = { 0, 0 }, size = { 6, 7.6 }, light = 0.45, colors = { "#ff9a3c", "#5a2a9a" }, locked = true },
			-- The dark at its heart, pooling at your feet.
			{ at = V(0, FEET + 0.08, 0), tex = NEBULA, rate = 2, life = { 1.8, 2.4 }, speed = { 0.01, 0.01 }, size = { 6, 7.5 }, spin = 40, light = 0.1, colors = { "#2a1040", "#0a0414" }, locked = true, flat = true },
			-- Sparks falling in.
			{ at = V(0, 3, 0), tex = STAR, rate = 7, life = { 1.1, 1.6 }, speed = { 0.4, 1.2 }, spread = 180, size = { 0.36, 0.36 }, sizeKeys = TWINKLE, accel = V(0, -4, 0), light = 1, colors = { "#ffffff", "#ffd08a" } },
			{ at = V(0, 0, 0), tex = STAR, rate = 5, life = { 0.8, 1.2 }, speed = { 0.6, 1.6 }, spread = 180, size = { 0.3, 0.3 }, sizeKeys = TWINKLE, light = 1, colors = { "#fff4dc", "#b98aff" } },
			flatRing(FEET + 0.06, 3, { "#fff4dc", "#ffb457" }, 0.9),
			disc({ "#2a1040" }, 8.5, 0.55),
		},
		rings = {
			{ y = 0, r = 3, width = 0.42, colors = { "#fff4dc", "#ff9a3c" }, tilt = 18, spin = 1.1 },
			{ y = 0, r = 2.5, width = 0.16, colors = { "#ffd08a", "#b98aff" }, tilt = 22, spin = -1.5 },
			{ y = FEET + 0.05, r = 3.1, width = 0.2, colors = { "#ffb457", "#5a2a9a" }, spin = 0.4 },
		},
		orbits = {
			{ n = 2, r = 2.8, y = 0, speed = 1.7, tilt = 18, emit = comet({ "#ffffff", "#ffb457" }, 1, 1.1) },
			{ n = 1, r = 2, y = -0.7, speed = -1.3, tilt = -14, emit = comet({ "#efe0ff", "#b98aff" }, 0.8, 1) },
		},
		pillars = { { x = 0, z = 0, height = 80, width = 1.3, colors = { "#fff4dc", "#ffb457" } } },
		trail = { width = 3.6, life = 1.6, colors = { "#fff4dc", "#ffb457", "#3a1460" } },
	},
	-- The Daily Rewards streak's (shared/LoginRewards, 14 days in a row): Streak Flame. A hot
	-- white-gold core with flames turning pink at the tips, flame tongues spiralling up round you
	-- like a streak counter climbing, sparks rising, and a two-tone ring underfoot. Pink-tipped so
	-- it never reads as Inferno or Flame Ring.
	streakflame = {
		colors = { "#fff6c2", "#ff7a1a", "#ff2e7e" },
		blurb = "Streak Flame: 14 days in a row, flames turning pink at the tips spiralling up round you",
		icon = EMBER,
		emit = {
			{ at = V(0, 0.2, 0), tex = GLOW, rate = 2, life = { 1.4, 1.8 }, speed = { 0, 0 }, size = { 5.5, 7 }, light = 0.55, colors = { "#ff7a3a" }, locked = true },
			-- The core: a column of flame from the feet, gold to pink.
			{ at = V(0, FEET + 0.3, 0), tex = FIRE, rate = 10, life = { 0.5, 0.8 }, speed = { 2, 3.2 }, spread = 18, size = { 1.4, 0.3 }, light = 0.85, colors = { "#fff1a8", "#ff8a1a", "#ff2e7e" } },
			-- Sparks rising and going out.
			{ at = V(0, -1.6, 0), tex = EMBER, rate = 14, life = { 1.2, 1.8 }, speed = { 2, 3.5 }, spread = 40, size = { 0.4, 0.1 }, accel = V(0, 3, 0), drag = 0.6, light = 1, colors = { "#fff6c2", "#ffb02e", "#ff2e7e" } },
			{ at = V(0, 0.4, 0), tex = STAR, rate = 3, life = { 0.8, 1.2 }, speed = { 0.3, 0.8 }, spread = 180, size = { 0.35, 0.35 }, sizeKeys = TWINKLE, light = 1, colors = { "#ffffff", "#ff9ac0" } },
			flatRing(FEET + 0.06, 2.5, { "#ffd166", "#ff2e7e" }, 0.85),
			disc({ "#ff5a3a" }, 7.5, 0.6),
		},
		rings = {
			{ y = FEET + 0.05, r = 2.6, width = 0.3, colors = { "#fff1a8", "#ff2e7e" }, spin = 0.4 },
			{ y = 1.2, r = 1.9, width = 0.12, colors = { "#ffd166", "#ff2e7e" }, tilt = 14, spin = -0.9 },
		},
		orbits = {
			-- Flame tongues climbing round you, the low pair fast, the high one slower.
			{ n = 2, r = 2.3, y = -1.6, speed = 1.1, tilt = 14, emit = comet({ "#fff1a8", "#ff7a1a" }, 1, 1) },
			{ n = 1, r = 1.8, y = 1, speed = -0.8, tilt = -10, emit = comet({ "#ffd0e0", "#ff2e7e" }, 0.85, 1) },
		},
		trail = { width = 3.4, life = 1.2, colors = { "#fff6c2", "#ff7a1a", "#ff2e7e" } },
	},
} :: { [string]: Look }

-- Flame Ring's flames: eight standing evenly round the ring.
for k = 0, 7 do
	local a = k / 8 * math.pi * 2
	table.insert(Auras.LOOKS.flamering.emit, { at = V(math.cos(a) * 2.3, FEET, math.sin(a) * 2.3), tex = FIRE, rate = 3, life = { 0.6, 0.9 }, speed = { 2, 3 }, spread = 10, size = { 1.05, 0.25 }, light = 0.7, colors = { "#ffa726", "#ff3d00" } })
end

-- The ring on the ground round the feet: a picture lying flat, its marks saying what the aura is
-- made of. (A beam always faces the camera, so one down there stood on edge, half in the ground.)
local FLOORS: { [string]: string } = {
	flamering = "ringfire",
	hellfire = "ringfire",
	ev_inferno = "ringfire",
	streakflame = "ringfire",
	solarflare = "ringfire",
	scrapsparks = "ringfire",
	ev_frost = "ringfrost",
	permafrost = "ringfrost",
	frosthalo = "ringfrost",
	brass = "ringgear",
	steelstorm = "ringgear",
	sewerglow = "ringwave",
	toxic = "ringwave",
	tidecaller = "ringwave",
	undertow = "ringwave",
	lanterntide = "ringwave",
	deepglow = "ringwave",
	thunder = "ringbolt",
	ev_storm = "ringbolt",
	staticfield = "ringbolt",
	stormeye = "ringbolt",
	blossom = "ringpetal",
	taillights = "ringroad",
}
-- Two copies are out at a time, one fading in as the other fades out. The picture repeats every 30
-- degrees and turns 30 degrees a second, so the new copy lands exactly on the old one.
local function floorRing(tex: string, r: Ring): Emit
	local s = r.r * 2 / 0.74
	return { at = V(0, FEET + 0.1, 0), tex = tex, rate = 1, life = { 2, 2 }, speed = { 0.01, 0.01 }, size = { s, s }, light = 0.5, colors = r.colors, locked = true, flat = true, turn = if (r.spin or 0) < 0 then -30 else 30, fadeKeys = { { 0, 1 }, { 0.5, 0 }, { 1, 1 } } }
end
local function onFloor(y: number): boolean
	return y < FEET + 0.35
end
for id, look in Auras.LOOKS do
	local kept: { Ring } = {}
	local floors: { Emit } = {}
	for _, r in (look.rings or {}) :: { Ring } do
		if onFloor(r.y) and math.abs(r.tilt or 0) <= 10 then
			-- (A second ring down there is a plain fine one, so the two don't fight.)
			table.insert(floors, floorRing(if #floors == 0 then look.floor or FLOORS[id] or "ringstar" else RING, r))
		else
			table.insert(kept, r)
		end
	end
	-- Lights left behind by something flying round: many at once in one spot, each only a part of the
	-- light, or they add up to a flat white blob.
	for _, o in (look.orbits or {}) :: { Orbit } do
		for _, e in o.emit do
			local over = e.rate * (e.life[1] + e.life[2]) / 2
			if e.tex == GLOW and over > 1.5 and not e.fade then
				local a = 1.1 / over
				e.fade = { 1, 1 - a, 1 - a * 0.8, 1 }
				e.light = math.min(e.light or 0, 0.5)
				-- (Its own colour from the start: white ones pile up to a white blob in the day.)
				if #(e.colors or {}) > 1 and string.lower(e.colors[1]) == "#ffffff" then
					e.colors = { table.unpack(e.colors, 2) }
				end
			elseif e.tex == SNOW then
				e.light = 0.2
			end
		end
	end
	local emit: { Emit } = {}
	for _, e in look.emit do
		if e.tex == FIRE then
			-- Flames keep their orange by day (lit from within they wash out to pale yellow).
			e.light = math.min(e.light or 0, 0.5)
			e.fade = e.fade or { 1, 0.1, 0.3, 1 }
		elseif e.tex == EMBER then
			-- Points of fire, not blobs.
			e.size = { e.size[1] * 0.65, e.size[2] * 0.65 }
			e.light = math.min(e.light or 0, 0.7)
		elseif e.tex == FEATHER then
			e.light = math.min(e.light or 0, 0.1)
		end
		if e.tex == SNOW then
			-- (Snow is white already: lit from within, a flurry of it is one white patch.)
			e.light = 0.2
		end
		local lying = e.flat == true and e.locked == true
		-- The drawn ring takes the place of the plain glowing one under it.
		local plain = lying and e.tex == RING and onFloor(e.at.Y) and e.size[2] < e.size[1] * 1.1
		if not (plain and #floors > 0) then
			if e.tex == GLOW and e.locked and not e.flat then
				-- The body shows through its own glow, and the glow keeps its colour.
				e.light = math.min(e.light or 0, 0.4)
				if e.at.Y < 2 then
					e.fade = e.fade or { 1, 0.5, 0.6, 1 }
				end
			end
			if lying then
				-- Light on the ground keeps its colour (full light bleaches it white in the day).
				e.light = math.min(e.light or 0, if e.turn then 0.7 else 0.5)
				if e.tex == GLOW and not e.fade then
					e.fade = { 1, 0.5, 0.6, 1 }
				end
			end
			table.insert(emit, e)
		end
	end
	for _, e in floors do
		table.insert(emit, e)
	end
	-- What falls from over the head comes down all round it, and behind the name, never over it.
	local over: { Emit }, rest: { Emit } = {}, {}
	for _, e in emit do
		local falls = not e.locked and not e.flat and e.at.Y >= 2.4 and e.at.X == 0 and e.at.Z == 0
		table.insert(if falls then over else rest, e)
	end
	if #over > 0 then
		local orbits = look.orbits or {}
		for _, e in over do
			e.rate = e.rate / 3
			e.behind = true
			table.insert(orbits, { n = 3, r = 1.9, y = e.at.Y, speed = 0.15, emit = { e } })
			e.at = V(0, 0, 0)
		end
		look.orbits = orbits
	end
	look.emit = rest
	look.rings = if #kept > 0 then kept else nil
end

local function seq(colors: { string }): ColorSequence
	if #colors == 1 then
		return ColorSequence.new(Color3.fromHex(colors[1]))
	end
	local keys = {}
	for i, c in colors do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), Color3.fromHex(c)))
	end
	return ColorSequence.new(keys)
end
Auras.seq = seq

local function reversed(colors: { string }): { string }
	local out = {}
	for i = #colors, 1, -1 do
		table.insert(out, colors[i])
	end
	return out
end

local FADE = { 1, 0.2, 0.35, 1 }
local function fade(f: { number }?): NumberSequence
	local k = f or FADE
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, k[1]), NumberSequenceKeypoint.new(0.15, k[2]), NumberSequenceKeypoint.new(0.75, k[3]), NumberSequenceKeypoint.new(1, k[4]) })
end

local function attach(root: BasePart, name: string, at: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = at
	a.Parent = root
	return a
end

-- Roblox's own pictures standing in for the auras' until those are uploaded.
local OLD_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local OLD_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local OLD_GLOW = "rbxasset://textures/particles/forcefield_glow_main.dds"
local OLD_SHOCK = "rbxasset://textures/particles/explosion01_shockwave_main.dds"
Auras.STAND_IN = {
	leaf = OLD_SPARK,
	petal = OLD_SPARK,
	snowflake = OLD_SPARK,
	bubble = OLD_GLOW,
	star = OLD_SPARK,
	spark = OLD_SPARK,
	ember = OLD_SPARK,
	flame = "rbxasset://textures/particles/fire_main.dds",
	wisp = OLD_SMOKE,
	puff = OLD_SMOKE,
	arc = OLD_SPARK,
	ring = OLD_SHOCK,
	shock = OLD_SHOCK,
	glow = OLD_GLOW,
	moon = OLD_GLOW,
	nebula = OLD_SMOKE,
	drop = OLD_SPARK,
	feather = OLD_SPARK,
	shard = OLD_SPARK,
	coin = OLD_SPARK,
	bolt = OLD_SPARK,
	pebble = OLD_SPARK,
	confetti = OLD_SPARK,
	lampsweep = "",
	gemcracks = "",
	cutgem = OLD_SPARK,
	toycar = OLD_SPARK,
	clockdial = OLD_GLOW,
	clockhour = "",
	clockminute = "",
	lens = OLD_GLOW,
	rails = OLD_GLOW,
} :: { [string]: string }
-- (Every ring on the ground: ringstar, ringfire, ...)
local function standIn(tex: string): string
	return Auras.STAND_IN[tex] or (if string.sub(tex, 1, 4) == "ring" then OLD_SHOCK else tex)
end
-- A beam's own picture (laid down it, top at Attachment0), or false until it's uploaded.
local function dress(b: Beam, key: string, speed: number, length: number): boolean
	b.LightInfluence = 0
	local pic = AuraTextures[key]
	if not pic or pic.id == 0 then
		return false
	end
	Pictures.set(b, "Texture", pic.id)
	b.TextureMode = Enum.TextureMode.Stretch
	b.TextureLength = length
	b.TextureSpeed = speed
	return true
end
Auras.TEXTURES = AuraTextures

-- Sparks and embers are drawn a little bigger than listed so they read on a phone screen.
Auras.SPARK_SCALE = 2.2
local function emitter(id: string, i: number | string, e: Emit, look: Look, thin: number, parent: Attachment): ParticleEmitter
	local p = Instance.new("ParticleEmitter")
	p.Name = `Aura_{id}_{i}`
	local pic = AuraTextures[e.tex]
	if pic and pic.id ~= 0 then
		Pictures.set(p, "Texture", pic.id)
		if pic.grid == 4 then
			-- A 4x4 flipbook: each particle starts at its own frame and plays on.
			p.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			p.FlipbookMode = Enum.ParticleFlipbookMode.Loop
			if e.tex == SMOKE then
				-- A puff ages once over its life: dense, rolling open, thinning to wisps.
				p.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
			else
				local fps = e.flip or (if e.tex == FIRE then 18 else 10)
				p.FlipbookFramerate = NumberRange.new(fps * 0.7, fps * 1.3)
				p.FlipbookStartRandom = true
			end
		end
	else
		p.Texture = standIn(e.tex)
	end
	p.Rate = if e.turn then e.rate else math.max(1, e.rate * thin)
	p.Lifetime = NumberRange.new(e.life[1], e.life[2])
	p.Speed = NumberRange.new(e.speed[1], e.speed[2])
	p.SpreadAngle = Vector2.new(e.spread or 0, e.spread or 0)
	local k = if e.locked then 1 else Auras.SPARK_SCALE
	if e.sizeKeys then
		local keys = {}
		for _, kv in e.sizeKeys do
			table.insert(keys, NumberSequenceKeypoint.new(kv[1], kv[2] * e.size[1] * k))
		end
		p.Size = NumberSequence.new(keys)
	else
		p.Size = NumberSequence.new(e.size[1] * k, e.size[2] * k)
	end
	if e.fadeKeys then
		local keys = {}
		for _, kv in e.fadeKeys do
			table.insert(keys, NumberSequenceKeypoint.new(kv[1], kv[2]))
		end
		p.Transparency = NumberSequence.new(keys)
	else
		p.Transparency = fade(e.fade)
	end
	p.Color = seq(e.colors or look.colors)
	p.LightEmission = e.light or 0
	p.Acceleration = e.accel or Vector3.zero
	p.Drag = e.drag or 0
	p.LockedToPart = e.locked == true
	p.EmissionDirection = Enum.NormalId.Top
	if e.flat then
		-- Facing along its (upward) motion: flat on the ground.
		p.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	end
	if e.tex == FIRE then
		-- Flames lick up over the body, not inside it.
		p.ZOffset = 1.4
	end
	if e.behind then
		p.ZOffset = -2
	end
	if e.along then
		p.Orientation = Enum.ParticleOrientation.VelocityParallel
	end
	if e.spin then
		-- (Either way at random. Never backwards: NumberRange refuses that, the aura was left half built,
		-- and built again on top of itself every tick.)
		local spin = math.abs(e.spin)
		p.RotSpeed = NumberRange.new(-spin, spin)
		p.Rotation = NumberRange.new(0, 360)
	end
	if e.turn then
		p.RotSpeed = NumberRange.new(e.turn)
		p.Rotation = NumberRange.new(0)
	end
	p.Parent = parent
	if e.turn then
		-- (Not a whole interval's wait for the first.)
		task.defer(function()
			if p:IsDescendantOf(workspace) then
				-- (The preview harness has no Emit.)
				pcall(function()
					p:Emit(1)
				end)
			end
		end)
	end
	return p
end

-- Where a circle's attachments sit: its centre turned by tilt (about X) and spin (about Y).
local TURN = CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, Vector3.yAxis)
-- (eye: where the camera is, seen from the root. The ring's two halves meet on the near and far side
-- of it, never at its left and right edges, where a beam's square end shows.)
local function ringFrame(r: Ring, t: number, eye: Vector3?): CFrame
	local f = CFrame.new(0, r.y, 0) * CFrame.Angles(0, (r.spin or 0) * t * math.pi * 2, 0) * CFrame.Angles(math.rad(r.tilt or 0), 0, 0)
	if eye then
		local v = f:PointToObjectSpace(eye)
		f *= CFrame.Angles(0, -math.atan2(v.Z, v.X), 0)
	end
	return f
end
-- At the wheel of a car, the little cars leave the ring and drive round the car instead, on the road,
-- as if it were a block of houses: x, z are half that block (studs from its middle, seen from the root),
-- k how far they've gone over to it (0 on foot, 1 there), out: on their way back.
export type Round = { middle: Vector3, x: number, z: number, k: number, out: boolean }
Auras.ROUND_SIZE = 1.6 -- bigger next to a car than next to a person
local ROUND_TIME = 0.7 -- seconds to go over, or back
local ROUND_TRAILS = 14 -- studs a second: any faster and their ribbons would be left lying across the car

-- That block for this car, from its parts as they sit on the root.
function Auras.roundCar(root: BasePart, car: Instance): Round?
	local lo, hi = Vector3.new(math.huge, 0, math.huge), Vector3.new(-math.huge, 0, -math.huge)
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local c, h = root.CFrame:ToObjectSpace(d.CFrame), d.Size / 2
			local rx, ry, rz = c.RightVector, c.UpVector, c.LookVector
			local x = math.abs(rx.X) * h.X + math.abs(ry.X) * h.Y + math.abs(rz.X) * h.Z
			local z = math.abs(rx.Z) * h.X + math.abs(ry.Z) * h.Y + math.abs(rz.Z) * h.Z
			lo = Vector3.new(math.min(lo.X, c.X - x), 0, math.min(lo.Z, c.Z - z))
			hi = Vector3.new(math.max(hi.X, c.X + x), 0, math.max(hi.Z, c.Z + z))
		end
	end
	if hi.X < lo.X then
		return nil
	end
	local m = (lo + hi) / 2
	return {
		middle = Vector3.new(m.X, FEET + 1.1, m.Z),
		x = (hi.X - lo.X) / 2 + RoundCar.GAP,
		z = (hi.Z - lo.Z) / 2 + RoundCar.GAP,
		k = 0,
		out = false,
	}
end

local function smooth(k: number): number
	return k * k * (3 - 2 * k)
end

-- Where orbiter i of n is at time t.
function Auras.orbitAt(o: Orbit, i: number, t: number, round: Round?): Vector3
	local u = o.speed * t + (o.start or 0) + (i - 1) / o.n
	local a = u * math.pi * 2
	local p = CFrame.Angles(math.rad(o.tilt or 0), 0, 0) * Vector3.new(math.cos(a) * o.r, 0, math.sin(a) * o.r) + Vector3.new(0, o.y, 0)
	if round then
		local x, z = RoundCar.at(round.x, round.z, u)
		return p:Lerp(round.middle + Vector3.new(x, 0, z), smooth(round.k))
	end
	return p
end

-- And how it's turned, for one that drives round: nose the way it's going, leaning into the bend.
function Auras.driveAt(o: Orbit, i: number, t: number, round: Round?): CFrame
	local at = Auras.orbitAt(o, i, t, round)
	local ahead = Auras.orbitAt(o, i, t + 0.02, round)
	return CFrame.lookAt(at, ahead) * CFrame.Angles(0, 0, if o.speed > 0 then -0.16 else 0.16)
end

-- One of its cars: its two meshes, welded to the body and moved by Auras.animate, and the ribbon of
-- light behind it.
-- (grown: how much bigger than on foot it's drawn just now.)
type ToyPiece = { weld: Weld, off: CFrame, grown: number }
local function toyCar(root: BasePart, a: Attachment, o: Orbit, i: number, made: { Instance }): { ToyPiece }
	local AnimalMeshes = require(script.Parent.AnimalMeshes) :: any
	local MotorShapes = require(Shared:WaitForChild("MotorShapes")) :: any
	local toy = (o.toys :: { Toy })[(i - 1) % #(o.toys :: { Toy }) + 1]
	local welds: { ToyPiece } = {}
	for _, s in MotorShapes[toy.model] do
		local piece = {
			n = "AuraToy",
			mesh = `motor:{toy.model}:{s[1]}:{s[2]}`,
			w = s[6],
			h = s[7],
			d = s[8],
			c = if s[9] == "ffffff" then toy.color else toy.deep,
			m = "Neon",
		}
		local w = Instance.new("Weld")
		local own: ToyPiece = { weld = w, off = CFrame.new(s[3], s[4] - 0.35, s[5]), grown = 1 }
		local part, turn = AnimalMeshes.part(piece, function(_: BasePart, turn: CFrame)
			-- (Its mesh came later.)
			own.off = CFrame.new(own.off.Position) * turn
			own.grown = 1
		end)
		own.off *= turn
		part.Anchored = false
		part.Massless = true
		w.Part0, w.Part1 = root, part
		w.C0 = Auras.driveAt(o, i, 0) * own.off
		w.Parent = part
		part.Parent = root
		table.insert(made, part)
		table.insert(welds, own)
	end
	local top, foot = attach(root, `{a.Name}_t`, a.Position + Vector3.new(0, 0.5, 0)), attach(root, `{a.Name}_f`, a.Position - Vector3.new(0, 0.5, 0))
	local tr = Instance.new("Trail")
	tr.Name = "AuraToyTrail"
	tr.Attachment0, tr.Attachment1 = top, foot
	tr.Lifetime = 0.85 -- (Gone before the car behind drives into it.)
	tr.MinLength = 0.05
	tr.FaceCamera = true
	tr.Color = seq({ toy.color, toy.deep })
	tr.LightEmission = 0.5
	tr.LightInfluence = 0
	tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 1) })
	tr.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.15) })
	local soft = AuraTextures.beam
	if soft and soft.id ~= 0 then
		Pictures.set(tr, "Texture", soft.id)
		tr.TextureMode = Enum.TextureMode.Stretch
	end
	tr.Parent = top
	table.insert(made, top)
	table.insert(made, foot)
	return welds
end

-- Where a searchlight's far end is at time t.
function Auras.lampAt(pl: Pillar, t: number): Vector3
	local a = ((pl.spin or 0) * t + (pl.start or 0)) * math.pi * 2
	return Vector3.new(pl.x + math.cos(a) * (pl.lean or 0), FEET + pl.height, pl.z + math.sin(a) * (pl.lean or 0))
end

-- What moves each frame: searchlights, rings that tilt and spin, orbiting attachments, lightning.
export type Anim = {
	rings: { { ring: Ring, a0: Attachment, a1: Attachment } },
	orbits: { { orbit: Orbit, i: number, a: Attachment, toy: { ToyPiece }? } },
	bolts: { { beams: { Beam }, nextAt: number, offAt: number } },
	lamps: { { pillar: Pillar, a: Attachment } },
	boltR: number,
	boltTop: number,
	t0: number,
	round: Round?, -- (at the wheel: see Auras.roundCar)
	last: number?, -- (when it was last moved)
}

-- Builds an aura on a body's root part. `thin` (0..1] scales the particle rates (Saver graphics
-- also leaves out the lightning). Returns everything made, for clearing, and what moves (see
-- Auras.animate).
function Auras.build(id: string, root: BasePart, head: BasePart?, thin: number, name: string?, tierColor: string?): ({ Instance }, Anim)
	local look = Auras.LOOKS[id]
	local made: { Instance } = {}
	local anim: Anim = { rings = {}, orbits = {}, bolts = {}, lamps = {}, boltR = 2, boltTop = 4.4, t0 = os.clock() }
	if not look then
		return made, anim
	end
	for i, e in look.emit do
		local a = attach(root, `Aura{i}`, e.at)
		table.insert(made, a)
		emitter(id, i, e, look, thin, a)
	end
	-- Rings: each a circle of two half-circle beams, which bend out along the attachments' X axis
	-- (turned to point along Z) by 4/3 of the radius, the cubic curve's nearest match. The
	-- second half runs back from the far side, so the light in the picture flows all the way round.
	for ri, ring in (look.rings or {}) :: { Ring } do
		local k = ring.r * 4 / 3
		local f = ringFrame(ring, 0)
		local a0 = attach(root, `AuraRing{ri}a`, Vector3.zero)
		local a1 = attach(root, `AuraRing{ri}b`, Vector3.zero)
		a0.CFrame = f * CFrame.new(-ring.r, 0, 0) * TURN
		a1.CFrame = f * CFrame.new(ring.r, 0, 0) * TURN
		table.insert(made, a0)
		table.insert(made, a1)
		for half = 0, 1 do
			local b = Instance.new("Beam")
			b.Name = `AuraRing{ri}_{half}`
			if half == 0 then
				b.Attachment0, b.Attachment1 = a0, a1
			else
				b.Attachment0, b.Attachment1 = a1, a0
			end
			b.CurveSize0, b.CurveSize1 = if half == 0 then k else -k, if half == 0 then -k else k
			-- (The picture's bright thread is a tenth of its width; the rest is glow.)
			local worn = dress(b, ring.tex or "ribbon", (ring.speed or 0.35) * (if (ring.spin or 0) < 0 then -1 else 1), 1)
			local w = if ring.tex then (if worn then ring.width else 0.12) elseif worn then ring.width * 3 + 0.5 else ring.width
			b.Width0, b.Width1 = w, w
			b.Segments = 24
			b.FaceCamera = true
			b.Color = seq(if half == 0 then ring.colors else reversed(ring.colors))
			-- A little light keeps its colour (full light turns it white in daylight).
			b.LightEmission = 0.3
			b.Transparency = NumberSequence.new(0)
			b.Parent = a0
		end
		table.insert(anim.rings, { ring = ring, a0 = a0, a1 = a1 })
	end
	for oi, o in (look.orbits or {}) :: { Orbit } do
		for i = 1, o.n do
			local a = attach(root, `AuraOrbit{oi}_{i}`, Auras.orbitAt(o, i, 0))
			table.insert(made, a)
			for ei, e in o.emit do
				emitter(id, `o{oi}_{i}_{ei}`, e, look, thin, a)
			end
			local lamp = o.lamp
			local pic = lamp and AuraTextures[lamp.tex]
			if lamp and pic and pic.id ~= 0 then
				local g = Instance.new("BillboardGui")
				g.Name = "AuraLamp"
				g.Size = UDim2.fromScale(lamp.size, lamp.size)
				g.LightInfluence = 0
				g.AlwaysOnTop = false
				local face = Instance.new("ImageLabel")
				face.BackgroundTransparency = 1
				face.Size = UDim2.fromScale(1, 1)
				face.ImageColor3 = Color3.fromHex(lamp.color)
				Pictures.set(face, "Image", pic.id)
				face.Parent = g
				g.Parent = a
			end
			-- (Saver graphics: every other car.)
			local toy = if o.toys and (thin >= 1 or i % 2 == 1) then toyCar(root, a, o, i, made) else nil
			table.insert(anim.orbits, { orbit = o, i = i, a = a, toy = toy })
		end
	end
	-- Pillars: a beam from the feet into the sky, fading as it climbs.
	for pi, pl in (look.pillars or {}) :: { Pillar } do
		local a0 = attach(root, `AuraPillar{pi}a`, Vector3.new(pl.x, FEET, pl.z))
		local a1 = attach(root, `AuraPillar{pi}b`, Vector3.new(pl.x, FEET + pl.height, pl.z))
		table.insert(made, a0)
		table.insert(made, a1)
		local b = Instance.new("Beam")
		b.Name = `AuraPillar{pi}`
		b.Attachment0, b.Attachment1 = a0, a1
		local w = if dress(b, if pl.lean then "towerbeam" else "pillar", if pl.lean then 0 else 0.12, math.max(1, math.round(pl.height / 25))) then pl.width * 2 + 0.3 else pl.width
		b.Width0, b.Width1 = w, pl.wide or w * 0.5
		if pl.fall then
			-- (About 14 studs a second, its picture repeating every 7.)
			local worn = dress(b, "lavafall", 2, math.max(1, math.round(pl.height / 7)))
			b.Width0, b.Width1 = if worn then pl.width else pl.width * 0.3, if worn then pl.width * 0.7 else pl.width * 0.2
			if worn then
				-- (Not before its picture's in: a beam with none yet is a plain white bar.)
				b.Enabled = false
				task.spawn(function()
					pcall(function()
						game:GetService("ContentProvider"):PreloadAsync({ b })
					end)
					b.Enabled = true
				end)
			end
		end
		if pl.lean then
			table.insert(anim.lamps, { pillar = pl, a = a1 })
			a1.Position = Auras.lampAt(pl, 0)
		end
		b.FaceCamera = true
		b.Segments = 1
		b.Color = seq(pl.colors)
		b.LightEmission = 0.45
		b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.95), NumberSequenceKeypoint.new(0.05, 0.6), NumberSequenceKeypoint.new(0.5, 0.8), NumberSequenceKeypoint.new(1, 1) })
		if pl.fall then
			b.LightEmission = 0.15
			b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.1), NumberSequenceKeypoint.new(1, 1) })
		end
		b.Parent = a0
	end
	-- Lightning: each bolt a zigzag of short beams from the storm cloud to the ground, moved and
	-- flashed by Auras.animate; the beam picture gives it a white-hot core and a glow.
	local bolts = look.bolts
	if bolts and thin >= 1 then
		anim.boltR = bolts.r
		anim.boltTop = bolts.top or 4.4
		for bi = 1, bolts.n do
			local beams = {}
			for j = 1, BOLT_POINTS - 1 do
				local a0 = attach(root, `AuraBolt{bi}_{j}a`, Vector3.zero)
				local a1 = attach(root, `AuraBolt{bi}_{j}b`, Vector3.zero)
				table.insert(made, a0)
				table.insert(made, a1)
				local b = Instance.new("Beam")
				b.Name = `AuraBolt{bi}_{j}`
				b.Attachment0, b.Attachment1 = a0, a1
				if dress(b, "beam", 0, 1) then
					b.Width0, b.Width1 = 0.75, 0.75
				else
					b.Width0, b.Width1 = 0.26, 0.16
				end
				b.FaceCamera = true
				b.Segments = 10
				b.Color = seq(bolts.colors)
				b.LightEmission = 0.7
				-- (Out of nothing at the top: no square end up there. At the kinks one piece fades out as
				-- the next fades in, over the tenth where they overlap.)
				b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(if j == 1 then 0.9 else 0.1, 0), NumberSequenceKeypoint.new(0.9001, 0), NumberSequenceKeypoint.new(1, 1) })
				b.Enabled = false
				b.Parent = a0
				table.insert(beams, b)
			end
			table.insert(anim.bolts, { beams = beams, nextAt = 0, offAt = 0 })
		end
	end
	-- A crown: glowing points standing round the top of the head.
	local crown = look.crown
	local spikes = AuraTextures.spike
	if crown and head and spikes and spikes.id ~= 0 then
		-- Points of light, tall and short in turn, on a thin band of the same light.
		for i = 1, crown.n do
			local a = (i - 1) / crown.n * math.pi * 2
			local tall = if i % 2 == 1 then 1.1 else 0.8
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			local foot = Vector3.new(0, 0.42, 0) + out * crown.r
			local top = attach(head, `AuraCrownTop{i}`, foot + Vector3.new(0, tall, 0) + out * tall * 0.22)
			local base = attach(head, `AuraCrownBase{i}`, foot)
			local b = Instance.new("Beam")
			b.Name = `AuraCrown{i}`
			b.Attachment0, b.Attachment1 = top, base
			dress(b, "spike", 0, 1)
			b.Width0, b.Width1 = 0.95, 0.95
			b.Segments = 1
			b.FaceCamera = true
			b.Color = ColorSequence.new(Color3.fromHex(crown.colors[(i - 1) % #crown.colors + 1]))
			b.LightEmission = 0.45
			b.Transparency = NumberSequence.new(0)
			b.Parent = top
			table.insert(made, top)
			table.insert(made, base)
		end
		local k = 4 / 3 * crown.r
		local ends = {}
		for e = 0, 1 do
			local at = attach(head, `AuraCrownBand{e}`, Vector3.new(if e == 0 then crown.r else -crown.r, 0.45, 0))
			at.CFrame = CFrame.new(at.Position) * CFrame.Angles(0, -math.pi / 2, 0)
			ends[e] = at
			table.insert(made, at)
		end
		for half = 0, 1 do
			local b = Instance.new("Beam")
			b.Name = `AuraCrownBand_{half}`
			b.Attachment0, b.Attachment1 = ends[half], ends[1 - half]
			b.CurveSize0, b.CurveSize1 = if half == 0 then k else -k, if half == 0 then -k else k
			dress(b, "ribbon", 0.25, 1)
			b.Width0, b.Width1 = 0.5, 0.5
			b.Segments = 20
			b.FaceCamera = true
			b.Color = ColorSequence.new(Color3.fromHex(crown.colors[1]))
			b.LightEmission = 0.45
			b.Transparency = NumberSequence.new(0)
			b.Parent = ends[half]
		end
	elseif crown and head then
		for i = 1, crown.n do
			local a = (i - 1) / crown.n * math.pi * 2
			local p = Instance.new("Part")
			p.Name = "AuraCrown"
			p.Size = Vector3.new(0.26, 0.7, 0.26)
			p.Material = Enum.Material.Neon
			p.Color = Color3.fromHex(crown.colors[(i - 1) % #crown.colors + 1])
			p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Massless = false, false, false, false, true
			p.CFrame = head.CFrame * CFrame.new(math.cos(a) * crown.r, 0.75, math.sin(a) * crown.r) * CFrame.Angles(0, -a, math.rad(-12))
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = head, p
			weld.Parent = p
			p.Parent = head
			table.insert(made, p)
		end
	end
	-- The name over their head, in the tier's colour, close up only.
	if head and name then
		local g = Instance.new("BillboardGui")
		g.Name = "AuraName"
		-- Sized and placed in studs just over the head, stacked under any other titles.
		g.Size = UDim2.fromScale(HeadTitles.WIDTH, HeadTitles.HEIGHT)
		g.StudsOffsetWorldSpace = Vector3.new(0, HeadTitles.FIRST, 0)
		g.MaxDistance = HeadTitles.MAX_DISTANCE
		g.LightInfluence = 0
		g.AlwaysOnTop = false
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Enum.Font.LuckiestGuy
		t.TextScaled = true
		t.Text = "✨ " .. name
		t.TextColor3 = Color3.fromHex(tierColor or look.colors[1])
		t.TextStrokeTransparency = 0.3
		t.Parent = g
		g.Parent = head
		table.insert(made, g)
	end
	return made, anim
end

-- Moves what an aura animates, `now` being os.clock(): tilted rings spinning, orbiting sparks
-- and lightning flashing on and off at new spots.
function Auras.animate(anim: Anim, now: number)
	local t = now - anim.t0
	local cam = workspace.CurrentCamera
	local eye: Vector3? = nil
	-- Where the camera is, as the body sees it.
	local function look(root: Instance?)
		if not eye and cam and root and root:IsA("BasePart") then
			eye = root.CFrame:PointToObjectSpace(cam.CFrame.Position)
		end
	end
	for _, r in anim.rings do
		look(r.a0.Parent)
		local f = ringFrame(r.ring, t, eye)
		r.a0.CFrame = f * CFrame.new(-r.ring.r, 0, 0) * TURN
		r.a1.CFrame = f * CFrame.new(r.ring.r, 0, 0) * TURN
	end
	local dt = math.clamp(now - (anim.last or now), 0, 0.1)
	anim.last = now
	local round = anim.round
	if round then
		round.k = math.clamp(round.k + (if round.out then -dt else dt) / ROUND_TIME, 0, 1)
		if round.out and round.k == 0 then
			anim.round, round = nil, nil
		end
	end
	for _, o in anim.orbits do
		local way = if o.toy then round else nil
		o.a.Position = Auras.orbitAt(o.orbit, o.i, t, way)
		local root = o.a.Parent
		if o.toy and root and root:IsA("BasePart") then
			local at = Auras.driveAt(o.orbit, o.i, t, way)
			local grown = 1 + (Auras.ROUND_SIZE - 1) * (if way then smooth(way.k) else 0)
			-- (Your own car is drawn on its title mount, a hair off the root at speed: they go with it.)
			local base = if way then HeadTitles.mountOf(root.Parent) or root else root
			for _, w in o.toy do
				if w.weld.Part0 ~= base then
					w.weld.Part0 = base
				end
				local part = w.weld.Part1
				if part and math.abs(w.grown - grown) > 1e-3 then
					part.Size *= grown / w.grown
					w.grown = grown
				end
				w.weld.C0 = at * (w.off.Rotation + w.off.Position * grown)
			end
			local tail = at.Position - at.LookVector * 0.7 * grown
			for k, name in { "_t", "_f" } do
				local e = root:FindFirstChild(o.a.Name .. name)
				if e and e:IsA("Attachment") then
					e.Position = tail + at.UpVector * (if k == 1 then 0.5 else -0.5) * grown
					local ribbon = e:FindFirstChild("AuraToyTrail")
					if ribbon and ribbon:IsA("Trail") then
						ribbon.Enabled = way == nil or root.AssemblyLinearVelocity.Magnitude < ROUND_TRAILS
					end
				end
			end
		end
	end
	for _, l in anim.lamps do
		l.a.Position = Auras.lampAt(l.pillar, t)
	end
	for _, b in anim.bolts do
		if now >= b.nextAt then
			-- A new bolt: from the storm cloud over the head down to the ground on one side,
			-- kinking at every joint.
			local a = math.random() * math.pi * 2
			local first = b.beams[1].Attachment0
			look(first and first.Parent)
			if eye then
				-- On the far side from the camera, so it never flashes over the name,
				-- and to one side, so the body doesn't hide it. (Moved back in
				-- depth with ZOffset instead, a beam also slides across the screen and breaks at the joints.)
				a = math.atan2(-eye.Z, -eye.X) + (if math.random() < 0.5 then -1 else 1) * (0.75 + math.random() * 0.65)
			end
			local r = anim.boltR
			-- Out of the cloud's middle, or with no cloud, from out beside the name.
			local start = if anim.boltTop > 5 then 0.25 else 0.95
			local n = #b.beams
			local points: { Vector3 } = {}
			for j = 0, n do
				local f = j / n
				local jitter = if j == 0 or j == n then 0 else (math.random() - 0.5) * 1.2
				local rr = r * math.min(1, start + f * 1.5) + jitter
				points[j] = Vector3.new(math.cos(a + jitter * 0.25) * rr, anim.boltTop - f * (anim.boltTop + 2.85), math.sin(a + jitter * 0.25) * rr)
			end
			for j, beam in b.beams do
				-- Each piece runs a little past the kink at either end: that tenth is where they crossfade.
				local from, to = points[j - 1], points[j]
				local past = (to - from) * 0.0556
				;(beam.Attachment0 :: Attachment).Position = from - past
				;(beam.Attachment1 :: Attachment).Position = to + past
			end
			for _, beam in b.beams do
				beam.Enabled = true
			end
			b.offAt = now + 0.2
			b.nextAt = now + 0.3 + math.random() * 0.6
		elseif now >= b.offAt and b.beams[1].Enabled then
			for _, beam in b.beams do
				beam.Enabled = false
			end
		end
	end
end

-- (The studio test place tries others.)
Auras.TRAIL_PIC = "beam"
-- Its colours along it: the first only where it leaves the car, the next soon after, so it's the aura's
-- own colour you see behind the car, not the pale start (which was lost on a pale road).
function Auras.trailColors(colors: { string }): ColorSequence
	local n = #colors
	if n == 1 then
		return seq(colors)
	end
	local keys = { ColorSequenceKeypoint.new(0, Color3.fromHex(colors[1])) }
	for i = 2, n do
		table.insert(keys, ColorSequenceKeypoint.new(0.16 + 0.44 * (i - 2) / math.max(1, n - 2), Color3.fromHex(colors[i])))
	end
	table.insert(keys, ColorSequenceKeypoint.new(1, Color3.fromHex(colors[n])))
	return ColorSequence.new(keys)
end
-- No longer than this behind the car, however fast it's going (studs).
local TRAIL_LONG = 110
-- Moved further than this in a frame, they didn't drive there (a warp, a respawn).
local TRAIL_LEAP = 60
-- Where a car's trail starts: just over the road, under its tail. nil until the car's there to measure.
function Auras.tailOf(root: BasePart, car: Instance): Vector3?
	local r = Auras.roundCar(root, car)
	return if r then Vector3.new(r.middle.X, FEET + 0.35, r.middle.Z + r.z - RoundCar.GAP - 0.6) else nil
end
-- The trail behind a car, removed with the rest. ride: the part that goes where the car's drawn; at:
-- where on it the trail starts.
function Auras.trail(id: string, ride: BasePart, at: Vector3?): { Instance }
	local look = Auras.LOOKS[id]
	local made: { Instance } = {}
	if not look or not look.trail then
		return made
	end
	local tr = look.trail
	local from = at or Vector3.new(0, -1.2, 1)
	-- A wide soft glow with a brighter one down its middle, wearing the soft beam picture, so the
	-- sides fade away to nothing. (Until that picture is up: three plain strips, each see-through.)
	local soft = AuraTextures[Auras.TRAIL_PIC]
	local drawn = soft ~= nil and soft.id ~= 0
	for layer, share in if drawn then { 2.4, 1 } else { 1, 0.68, 0.36 } do
		local w = tr.width * share / 2
		local a0 = attach(ride, `AuraTrail0_{layer}`, from + Vector3.new(-w, layer * 0.02, 0))
		local a1 = attach(ride, `AuraTrail1_{layer}`, from + Vector3.new(w, layer * 0.02, 0))
		local t = Instance.new("Trail")
		t.Name = "AuraTrail"
		t.Attachment0, t.Attachment1 = a0, a1
		t.Lifetime = tr.life
		t.MinLength = 0.5
		t.MaxLength = TRAIL_LONG
		t.Color = Auras.trailColors(tr.colors)
		t.LightEmission = 0.1
		t.LightInfluence = 0
		if drawn then
			Pictures.set(t, "Texture", soft.id)
			t.TextureMode = Enum.TextureMode.Stretch
		end
		local seen = if drawn then 0.15 else 0.62
		t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, seen), NumberSequenceKeypoint.new(0.55, 1 - (1 - seen) * 0.7), NumberSequenceKeypoint.new(1, 1) })
		t.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.2) })
		t.FaceCamera = false
		t.Parent = a0
		table.insert(made, a0)
		table.insert(made, a1)
	end
	return made
end

-- ── Who wears what ─────────────────────────────────────────────────────────────────────────────

type Worn = { id: string, root: BasePart, ride: BasePart?, car: Instance?, last: Vector3?, thin: number, fx: boolean, made: { Instance }, anim: Anim, trail: { Instance } }
local worn: { [Player]: Worn } = {}

local function clear(list: { Instance })
	for _, i in list do
		i:Destroy()
	end
	table.clear(list)
end

local function drop(p: Player)
	local w = worn[p]
	if w then
		clear(w.made)
		clear(w.trail)
		worn[p] = nil
	end
end

local tierOf: ((string) -> any)? = nil
local names: { [string]: string } = {}

local function saver(): boolean
	local me = Players.LocalPlayer
	return me ~= nil and me:GetAttribute("Graphics") == "saver"
end

-- Brings one player's aura up to date: drawn, changed, or gone.
local slowFrames = false
local function update(p: Player, eye: Vector3?)
	local id = p:GetAttribute("Aura")
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local me = p == Players.LocalPlayer
	local low = saver() or slowFrames
	local near = me
		or (root ~= nil and root:IsA("BasePart") and eye ~= nil and (root.CFrame.Position - eye).Magnitude < (if low then NEAR_SAVER else NEAR))
	if type(id) ~= "string" or not Auras.LOOKS[id] or not root or not root:IsA("BasePart") or not near or (char and char:GetAttribute(HeadTitles.UNSEEN)) then
		drop(p)
		return
	end
	local thin = if low then 0.4 else 1
	-- Aura effect off (Menu > Settings, kept by server/Prefs as their AuraFx attribute): only the
	-- aura's name over their head, for everyone.
	-- (And other players' effects off on this player's screen: Menu > Settings, Other players' auras.)
	local fx = p:GetAttribute("AuraFx") ~= false and (me or Prefs.get().otherAuras)
	local w = worn[p]
	if w and (w.id ~= id or w.root ~= root or w.thin ~= thin or w.fx ~= fx) then
		drop(p)
		w = nil
	end
	if not w then
		local head = char and char:FindFirstChild("Head")
		local tier = if tierOf then tierOf(id) else nil
		local made, anim = Auras.build(id, root, if head and head:IsA("BasePart") then head else nil, thin, names[id], tier and tier.color)
		if not fx then
			local kept = {}
			for _, i in made do
				if i.Name == "AuraName" then
					table.insert(kept, i)
				else
					i:Destroy()
				end
			end
			made = kept
			anim = { rings = {}, orbits = {}, bolts = {}, lamps = {}, boltR = 2, boltTop = 4.4, t0 = os.clock() }
		end
		w = {
			id = id,
			root = root,
			thin = thin,
			fx = fx,
			made = made,
			anim = anim,
			trail = {},
		}
		worn[p] = w
	end
	assert(w)
	-- Little cars go round the outside of the car they drive, not through it.
	local toys = false
	for _, o in w.anim.orbits do
		toys = toys or o.toy ~= nil
	end
	if toys then
		local car = char and char:FindFirstChild("Car")
		local fresh = if car then Auras.roundCar(root, car) else nil
		local was = w.anim.round
		if fresh then
			fresh.k = if was then was.k else 0
			w.anim.round = fresh
		elseif was then
			was.out = true
		end
	end
	-- The car trail: theirs on any graphics, others' only off Saver. (A car being driven is a model on the
	-- hidden avatar, server/Drive. Your own is drawn where the mount is, a little off the root.)
	local car = char and char:FindFirstChild("Car")
	local ride = if car then HeadTitles.mountOf(char) or root else nil
	if ride ~= w.ride or car ~= w.car then
		clear(w.trail)
		w.ride, w.car, w.last = nil, nil, nil
		local tail = if car then Auras.tailOf(root, car) else nil
		if ride and tail then
			w.ride, w.car = ride, car
			if (me or not low) and fx then
				w.trail = Auras.trail(id, ride, tail)
			end
		end
	end
end

-- After a warp the trail starts afresh, not with a streak across the map.
local function noStreak(w: Worn)
	local ride = w.ride
	if not ride or #w.trail == 0 then
		return
	end
	local now = ride.CFrame.Position
	if w.last and (now - w.last).Magnitude > TRAIL_LEAP then
		for _, a in w.trail do
			local t = a:FindFirstChildOfClass("Trail")
			if t then
				t:Clear()
			end
		end
	end
	w.last = now
end

-- One player's, by hand (tools/emulate/auratrail.luau).
Auras.update, Auras.noStreak = update, function(p: Player)
	local w = worn[p]
	if w then
		noStreak(w)
	end
end

function Auras.start()
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RollOdds = require(ReplicatedStorage.Shared:WaitForChild("RollOdds")) :: any
	names = RollOdds.AURA_NAMES
	tierOf = function(id: string): any
		return RollOdds.tierOf(id, "auras")
	end
	local frame = 1 / 60
	RunService.Heartbeat:Connect(function(dt: number)
		frame = frame * 0.95 + dt * 0.05
		-- Spinning rings, orbiting sparks and lightning, for the auras being drawn.
		local now = os.clock()
		for _, w in worn do
			Auras.animate(w.anim, now)
			noStreak(w)
		end
	end)
	Players.PlayerRemoving:Connect(drop)
	-- Every player's head titles (aura name, Key Master, Advent Champion...) kept in one stack.
	local function titles(char: Model)
		task.spawn(function()
			local head = char:WaitForChild("Head", 20)
			if head then
				HeadTitles.watch(head)
			end
		end)
	end
	local function watch(p: Player)
		if p.Character then
			titles(p.Character)
		end
		p.CharacterAdded:Connect(titles)
		for _, attr in { "Aura", "AuraFx" } do
			p:GetAttributeChangedSignal(attr):Connect(function()
				local cam = workspace.CurrentCamera
				update(p, cam and cam.CFrame.Position)
			end)
		end
		p.CharacterAdded:Connect(function()
			drop(p)
		end)
	end
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	task.spawn(function()
		while true do
			slowFrames = frame > 1 / 28
			local cam = workspace.CurrentCamera
			local eye = cam and cam.CFrame.Position
			for _, p in Players:GetPlayers() do
				local ok, err = pcall(update, p, eye)
				if not ok then
					warn(`[Cartopia] aura: {err}`)
				end
			end
			task.wait(0.5)
		end
	end)
end

return Auras
