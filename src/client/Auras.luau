--!strict
-- Auras from Lucky Roll (server/Rolls, odds in shared/RollOdds): the one a player wears is drawn
-- around them, behind their car while they drive, with its name over their head. Every player's
-- worn aura is their "Aura" attribute, so everyone sees everyone's.
--
-- Kept light for phones: a handful of particles each (a dozen or two alive at once), other
-- players' auras only when they're near, and Saver graphics (or a slow frame rate) thins them
-- and drops other players' trails. Roblox's own textures only, nothing to upload.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Auras = {}

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local GLOW = "rbxasset://textures/particles/forcefield_glow_main.dds"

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
	colors: { string }?,
	locked: boolean?,
	flat: boolean?,
	fade: { number }?, -- its own transparency over life (at 0, 0.15, 0.75, 1) instead of the usual
}
-- A glowing ring (y from the root, radius) as two curved beams. tilt: degrees off flat; spin:
-- turns a second (a tilted ring spinning wobbles like a gyroscope).
export type Ring = { y: number, r: number, width: number, colors: { string }, tilt: number?, spin: number? }
-- Sparks circling the body: n of them, radius r at height y, `speed` turns a second, their path
-- tilted `tilt` degrees; each throws `emit` (a comet's head and tail).
export type Orbit = { n: number, r: number, y: number, speed: number, tilt: number?, emit: { Emit } }
-- Beams of light from the feet up into the sky.
export type Pillar = { x: number, z: number, height: number, width: number, colors: { string } }
-- Lightning: n zigzag bolts round the body (radius r), flashing at random.
export type Bolts = { n: number, r: number, colors: { string } }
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
}

local V = Vector3.new
local FEET = -2.9
local SHOCK = "rbxasset://textures/particles/explosion01_shockwave_main.dds"
-- A soft disc of light on the ground under the player.
local function disc(colors: { string }, size: number, light: number?): Emit
	return { at = V(0, FEET, 0), tex = GLOW, rate = 2, life = { 1.6, 2 }, speed = { 0.01, 0.01 }, size = { size, size * 1.1 }, light = light or 0.5, colors = colors, locked = true, flat = true, spin = 20 }
end
-- A comet's head (a bright point) and its tail (sparkles left behind).
local function comet(colors: { string }, size: number, light: number?): { Emit }
	return {
		{ at = V(0, 0, 0), tex = GLOW, rate = 24, life = { 0.12, 0.16 }, speed = { 0, 0 }, size = { size * 0.4, size * 0.3 }, light = light or 0.8, colors = { colors[2] or colors[1] } },
		{ at = V(0, 0, 0), tex = SPARK, rate = 14, life = { 0.4, 0.6 }, speed = { 0, 0.3 }, spread = 180, size = { size * 0.35, 0 }, light = light or 0.8, colors = colors },
	}
end

Auras.LOOKS = {
	glow = {
		colors = { "#fff6c8", "#ffe082" },
		blurb = "A soft warm glow",
		emit = {
			{ at = V(0, 0, 0), tex = GLOW, rate = 3, life = { 1.4, 1.8 }, speed = { 0, 0 }, size = { 5, 6.5 }, light = 0.4, colors = { "#fff3c4" }, locked = true },
			disc({ "#fff3c4" }, 5, 0.4),
		},
	},
	breeze = {
		colors = { "#d9fbff", "#7fd8ff" },
		blurb = "Wisps of wind swirling round you",
		emit = {
			{ at = V(0, -1.5, 0), tex = SMOKE, rate = 8, life = { 1, 1.4 }, speed = { 3, 5 }, spread = 180, size = { 0.8, 1.8 }, accel = V(0, 3, 0), spin = 160, colors = { "#e9fcff" }, drag = 2 },
			{ at = V(0, FEET, 0), tex = SMOKE, rate = 3, life = { 1.4, 1.8 }, speed = { 0.01, 0.01 }, size = { 3, 5.5 }, light = 0.2, colors = { "#e9fcff" }, locked = true, flat = true, spin = 120 },
		},
		orbits = { { n = 2, r = 2.3, y = -0.5, speed = 0.7, tilt = 10, emit = { { at = V(0, 0, 0), tex = SMOKE, rate = 16, life = { 0.5, 0.7 }, speed = { 0, 0.4 }, spread = 180, size = { 0.5, 0.15 }, light = 0.2, colors = { "#ffffff", "#bff0ff" } } } } },
		trail = { width = 2, life = 0.5, colors = { "#e9fcff", "#7fd8ff" } },
	},
	leaves = {
		colors = { "#ffb347", "#c0392b" },
		blurb = "Autumn leaves drifting down",
		emit = {
			{ at = V(0, 4, 0), tex = SPARK, rate = 8, life = { 2, 2.6 }, speed = { 1, 2 }, spread = 70, size = { 0.6, 0.5 }, accel = V(0, -3, 0), spin = 120, colors = { "#ff9f1c", "#e85d04", "#c0392b" } },
			disc({ "#ffb347" }, 4.5, 0.2),
		},
		orbits = { { n = 3, r = 2.2, y = 0, speed = 0.4, tilt = 15, emit = { { at = V(0, 0, 0), tex = SPARK, rate = 6, life = { 0.8, 1.1 }, speed = { 0, 0.5 }, spread = 180, size = { 0.45, 0.3 }, spin = 200, accel = V(0, -1, 0), colors = { "#ffb347", "#e85d04" } } } } },
		trail = { width = 2, life = 0.6, colors = { "#ffb347", "#c0392b" } },
	},
	ember = {
		colors = { "#ffd166", "#ff4d00" },
		blurb = "Glowing embers rising off you",
		emit = {
			{ at = V(0, -2, 0), tex = SPARK, rate = 14, life = { 1, 1.6 }, speed = { 2, 4 }, spread = 35, size = { 0.45, 0.15 }, accel = V(0, 4, 0), light = 0.6, colors = { "#ffd166", "#ff4d00" } },
			{ at = V(0, -2.4, 0), tex = FIRE, rate = 5, life = { 0.4, 0.6 }, speed = { 1, 2 }, spread = 30, size = { 0.9, 0.2 }, light = 0.6, colors = { "#ffb347", "#ff3d00" } },
			disc({ "#ff7a1a" }, 5, 0.6),
		},
		trail = { width = 2.4, life = 0.6, colors = { "#ffd166", "#ff4d00" } },
	},
	frost = {
		colors = { "#ffffff", "#7ec8ff" },
		blurb = "Snowflakes and a frosty breath",
		emit = {
			{ at = V(0, 3, 0), tex = SPARK, rate = 10, life = { 1.6, 2.2 }, speed = { 1, 2 }, spread = 90, size = { 0.5, 0.35 }, accel = V(0, -2, 0), spin = 90, light = 0.3, colors = { "#ffffff", "#bfe6ff" } },
			{ at = V(0, -2.6, 0), tex = SMOKE, rate = 3, life = { 1.4, 1.8 }, speed = { 1, 1.5 }, spread = 180, size = { 1, 2.2 }, colors = { "#dff3ff" }, drag = 2 },
			disc({ "#9fdcff" }, 5.5, 0.5),
		},
		orbits = { { n = 3, r = 2.1, y = 0.5, speed = 0.5, tilt = 20, emit = comet({ "#e8f7ff", "#7ec8ff" }, 0.7, 0.6) } },
		trail = { width = 2.4, life = 0.7, colors = { "#ffffff", "#7ec8ff" } },
	},
	bubbles = {
		colors = { "#bdf3ff", "#ff9de6" },
		blurb = "Bubbles floating up and popping",
		emit = {
			{ at = V(0, -1, 0), tex = GLOW, rate = 8, life = { 1.6, 2.2 }, speed = { 1.5, 2.5 }, spread = 60, size = { 0.6, 1 }, accel = V(0, 1.5, 0), light = 0.2, colors = { "#bdf3ff", "#ff9de6", "#b9ffcc" } },
			disc({ "#d8b8ff" }, 5, 0.3),
		},
		orbits = { { n = 3, r = 2.2, y = 0, speed = 0.35, tilt = 25, emit = { { at = V(0, 0, 0), tex = GLOW, rate = 10, life = { 0.3, 0.4 }, speed = { 0, 0 }, size = { 0.9, 1 }, light = 0.3, colors = { "#e6fbff", "#ffc4f0" } } } } },
		trail = { width = 2.4, life = 0.7, colors = { "#bdf3ff", "#ff9de6" } },
	},
	thunder = {
		colors = { "#fff59d", "#5c6bff" },
		blurb = "Crackling sparks of lightning",
		emit = {
			{ at = V(0, 0, 0), tex = SPARK, rate = 16, life = { 0.3, 0.5 }, speed = { 5, 9 }, spread = 180, size = { 0.9, 0.1 }, light = 0.8, colors = { "#fffbe0", "#8fa8ff" } },
			{ at = V(0, 0, 0), tex = GLOW, rate = 3, life = { 0.6, 0.9 }, speed = { 0, 0 }, size = { 5, 6 }, light = 0.5, colors = { "#7d8cff" }, locked = true },
			disc({ "#6f7dff" }, 6, 0.7),
		},
		rings = { { y = FEET + 0.1, r = 2.4, width = 0.2, colors = { "#fff59d", "#5c6bff" } } },
		bolts = { n = 2, r = 2.6, colors = { "#ffffff", "#9fb0ff" } },
		trail = { width = 2.8, life = 0.5, colors = { "#fff59d", "#5c6bff" } },
	},
	flamering = {
		colors = { "#ffe066", "#ff2d00" },
		blurb = "A ring of fire at your feet",
		emit = {
			{ at = V(2.2, FEET, 0), tex = FIRE, rate = 6, life = { 0.6, 0.9 }, speed = { 2, 3 }, spread = 10, size = { 1.4, 0.3 }, light = 0.7, colors = { "#ffcf40", "#ff3d00" } },
			{ at = V(-2.2, FEET, 0), tex = FIRE, rate = 6, life = { 0.6, 0.9 }, speed = { 2, 3 }, spread = 10, size = { 1.4, 0.3 }, light = 0.7, colors = { "#ffcf40", "#ff3d00" } },
			{ at = V(0, FEET, 2.2), tex = FIRE, rate = 6, life = { 0.6, 0.9 }, speed = { 2, 3 }, spread = 10, size = { 1.4, 0.3 }, light = 0.7, colors = { "#ffcf40", "#ff3d00" } },
			{ at = V(0, FEET, -2.2), tex = FIRE, rate = 6, life = { 0.6, 0.9 }, speed = { 2, 3 }, spread = 10, size = { 1.4, 0.3 }, light = 0.7, colors = { "#ffcf40", "#ff3d00" } },
			{ at = V(0, -2, 0), tex = SPARK, rate = 10, life = { 1, 1.5 }, speed = { 2, 4 }, spread = 40, size = { 0.35, 0.1 }, accel = V(0, 3, 0), light = 0.8, colors = { "#ffd166", "#ff4d00" } },
			disc({ "#ff6a00" }, 7, 0.7),
		},
		rings = { { y = FEET + 0.05, r = 2.2, width = 0.45, colors = { "#ffe066", "#ff2d00" } } },
		orbits = { { n = 2, r = 2.2, y = FEET + 0.2, speed = 0.8, emit = comet({ "#ffe066", "#ff4d00" }, 1, 0.8) } },
		trail = { width = 3, life = 0.8, colors = { "#ffe066", "#ff2d00" } },
	},
	halo = {
		colors = { "#fffbe6", "#ffd54f" },
		blurb = "A golden halo and a beam of light",
		emit = {
			{ at = V(0, 2.9, 0), tex = SPARK, rate = 8, life = { 1, 1.4 }, speed = { 0.5, 1 }, spread = 180, size = { 0.4, 0.05 }, light = 0.6, colors = { "#fff3b0" } },
			{ at = V(0, 0, 0), tex = GLOW, rate = 3, life = { 1.4, 1.8 }, speed = { 0, 0 }, size = { 5, 6.5 }, light = 0.5, colors = { "#ffe9a8" }, locked = true },
			{ at = V(0, 3, 0), tex = SPARK, rate = 5, life = { 2, 2.6 }, speed = { 0.5, 1 }, spread = 60, size = { 0.35, 0.2 }, accel = V(0, -0.8, 0), spin = 90, light = 0.4, colors = { "#ffffff", "#ffe082" } },
			disc({ "#ffe082" }, 6, 0.6),
		},
		rings = { { y = 2.9, r = 1.1, width = 0.22, colors = { "#fffbe6", "#ffd54f" } } },
		pillars = { { x = 0, z = 0, height = 40, width = 1.1, colors = { "#ffe9a0", "#ffd54f" } } },
		trail = { width = 3, life = 0.9, colors = { "#fffbe6", "#ffd54f" } },
	},
	blossom = {
		colors = { "#ffd1e8", "#ff5fa2" },
		blurb = "A swirling storm of petals",
		emit = {
			{ at = V(0, 1, 0), tex = SPARK, rate = 16, life = { 1.6, 2.2 }, speed = { 3, 5 }, spread = 180, size = { 0.5, 0.4 }, accel = V(0, -1.5, 0), spin = 200, drag = 1.5, colors = { "#ffd1e8", "#ff8cc6", "#ffffff" } },
			disc({ "#ff8cc6" }, 6.5, 0.4),
		},
		rings = { { y = FEET + 0.3, r = 2.6, width = 0.2, colors = { "#ffd1e8", "#ff5fa2" } } },
		orbits = {
			{ n = 2, r = 2.4, y = 0.5, speed = 0.6, tilt = 30, emit = comet({ "#fff0f7", "#ff8cc6" }, 0.8, 0.5) },
			{ n = 2, r = 2.8, y = -0.8, speed = -0.45, tilt = -20, emit = comet({ "#ffd1e8", "#ff5fa2" }, 0.7, 0.5) },
		},
		trail = { width = 3.2, life = 1, colors = { "#ffd1e8", "#ff5fa2" } },
	},
	galaxy = {
		colors = { "#b388ff", "#1a237e" },
		blurb = "Stars, planets and rings orbiting you",
		emit = {
			{ at = V(0, 0, 0), tex = SPARK, rate = 18, life = { 1.4, 2 }, speed = { 0.5, 1.5 }, spread = 180, size = { 0.45, 0.05 }, light = 0.8, colors = { "#ffffff", "#b3e5fc" } },
			{ at = V(0, 0, 0), tex = SMOKE, rate = 3, life = { 2, 2.6 }, speed = { 0.4, 0.8 }, spread = 180, size = { 3, 5 }, light = 0.8, colors = { "#b388ff", "#536dfe" }, locked = true },
			{ at = V(0, FEET, 0), tex = SMOKE, rate = 3, life = { 2, 2.4 }, speed = { 0.01, 0.01 }, size = { 5, 8 }, light = 0.8, colors = { "#7c4dff", "#304ffe" }, locked = true, flat = true, spin = 60 },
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
		emit = {
			{ at = V(0, 0, 0), tex = GLOW, rate = 3, life = { 0.8, 1.1 }, speed = { 0, 0 }, size = { 5, 9 }, light = 0.5, colors = { "#fff3e0", "#ff6d00" }, locked = true },
			{ at = V(0, 0, 0), tex = SPARK, rate = 16, life = { 0.6, 1 }, speed = { 8, 12 }, spread = 180, size = { 0.7, 0.05 }, light = 0.8, drag = 3, colors = { "#ffffff", "#ffab40" } },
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
		emit = {
			{ at = V(0, 2.7, 0), tex = SPARK, rate = 10, life = { 1, 1.4 }, speed = { 1, 2 }, spread = 180, size = { 0.45, 0.05 }, light = 0.6, colors = { "#ff5252", "#ffd740", "#69f0ae", "#40c4ff", "#e040fb" } },
			{ at = V(0, -1, 0), tex = SPARK, rate = 12, life = { 1.4, 1.8 }, speed = { 2, 3 }, spread = 180, size = { 0.45, 0.05 }, accel = V(0, 2, 0), light = 0.6, colors = { "#ff5252", "#ffd740", "#69f0ae", "#40c4ff", "#e040fb" } },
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
} :: { [string]: Look }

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

-- Sparks and embers are drawn a little bigger than listed so they read on a phone screen.
Auras.SPARK_SCALE = 2.2
local function emitter(id: string, i: number | string, e: Emit, look: Look, thin: number, parent: Attachment): ParticleEmitter
	local p = Instance.new("ParticleEmitter")
	p.Name = `Aura_{id}_{i}`
	p.Texture = e.tex
	p.Rate = math.max(1, e.rate * thin)
	p.Lifetime = NumberRange.new(e.life[1], e.life[2])
	p.Speed = NumberRange.new(e.speed[1], e.speed[2])
	p.SpreadAngle = Vector2.new(e.spread or 0, e.spread or 0)
	local k = if e.locked then 1 else Auras.SPARK_SCALE
	p.Size = NumberSequence.new(e.size[1] * k, e.size[2] * k)
	p.Transparency = fade(e.fade)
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
	if e.spin then
		p.RotSpeed = NumberRange.new(-e.spin, e.spin)
		p.Rotation = NumberRange.new(0, 360)
	end
	p.Parent = parent
	return p
end

-- Where a circle's attachments sit: its centre turned by tilt (about X) and spin (about Y).
local TURN = CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, Vector3.yAxis)
local function ringFrame(r: Ring, t: number): CFrame
	return CFrame.new(0, r.y, 0) * CFrame.Angles(0, (r.spin or 0) * t * math.pi * 2, 0) * CFrame.Angles(math.rad(r.tilt or 0), 0, 0)
end
-- Where orbiter i of n is at time t.
function Auras.orbitAt(o: Orbit, i: number, t: number): Vector3
	local a = o.speed * t * math.pi * 2 + (i - 1) * math.pi * 2 / o.n
	local p = CFrame.Angles(math.rad(o.tilt or 0), 0, 0) * Vector3.new(math.cos(a) * o.r, 0, math.sin(a) * o.r)
	return p + Vector3.new(0, o.y, 0)
end

-- What moves each frame: rings that tilt and spin, orbiting attachments, lightning.
export type Anim = {
	rings: { { ring: Ring, a0: Attachment, a1: Attachment } },
	orbits: { { orbit: Orbit, i: number, a: Attachment } },
	bolts: { { points: { Attachment }, beams: { Beam }, nextAt: number, offAt: number } },
	boltR: number,
	t0: number,
}

-- Builds an aura on a body's root part. `thin` (0..1] scales the particle rates (Saver graphics
-- also leaves out the lightning). Returns everything made, for clearing, and what moves (see
-- Auras.animate).
function Auras.build(id: string, root: BasePart, head: BasePart?, thin: number, name: string?, tierColor: string?): ({ Instance }, Anim)
	local look = Auras.LOOKS[id]
	local made: { Instance } = {}
	local anim: Anim = { rings = {}, orbits = {}, bolts = {}, boltR = 2, t0 = os.clock() }
	if not look then
		return made, anim
	end
	for i, e in look.emit do
		local a = attach(root, `Aura{i}`, e.at)
		table.insert(made, a)
		emitter(id, i, e, look, thin, a)
	end
	-- Rings: each a circle of two half-circle beams, which bend out along the attachments' X axis
	-- (turned to point along Z) by 4/3 of the radius, the cubic curve's nearest match. Each half
	-- twice: a solid core and a wide faint glow round it.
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
			local s = if half == 0 then 1 else -1
			for layer = 0, 1 do
				local b = Instance.new("Beam")
				b.Name = if layer == 0 then `AuraRing{ri}_{half}` else `AuraRingGlow{ri}_{half}`
				b.Attachment0, b.Attachment1 = a0, a1
				b.CurveSize0, b.CurveSize1 = k * s, -k * s
				local w = if layer == 0 then ring.width else ring.width * 2.2
				b.Width0, b.Width1 = w, w
				b.Segments = 16
				b.FaceCamera = true
				b.Color = seq(ring.colors)
				-- A little light on the core keeps its colour (full light turns it white in daylight).
				b.LightEmission = if layer == 0 then 0.3 else 1
				b.Transparency = NumberSequence.new(if layer == 0 then 0 else 0.8)
				b.Parent = a0
			end
		end
		if (ring.spin or 0) ~= 0 then
			table.insert(anim.rings, { ring = ring, a0 = a0, a1 = a1 })
		end
	end
	for oi, o in (look.orbits or {}) :: { Orbit } do
		for i = 1, o.n do
			local a = attach(root, `AuraOrbit{oi}_{i}`, Auras.orbitAt(o, i, 0))
			table.insert(made, a)
			for ei, e in o.emit do
				emitter(id, `o{oi}_{i}_{ei}`, e, look, thin, a)
			end
			table.insert(anim.orbits, { orbit = o, i = i, a = a })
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
		b.Width0, b.Width1 = pl.width, pl.width * 0.4
		b.FaceCamera = true
		b.Segments = 1
		b.Color = seq(pl.colors)
		b.LightEmission = 1
		b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.5, 0.75), NumberSequenceKeypoint.new(1, 1) })
		b.Parent = a0
	end
	-- Lightning: each bolt a zigzag of three short beams, moved and flashed by Auras.animate.
	local bolts = look.bolts
	if bolts and thin >= 1 then
		anim.boltR = bolts.r
		for bi = 1, bolts.n do
			local pts, beams = {}, {}
			for j = 1, 4 do
				local a = attach(root, `AuraBolt{bi}_{j}`, Vector3.zero)
				table.insert(made, a)
				table.insert(pts, a)
			end
			for j = 1, 3 do
				local b = Instance.new("Beam")
				b.Name = `AuraBolt{bi}_{j}`
				b.Attachment0, b.Attachment1 = pts[j], pts[j + 1]
				b.Width0, b.Width1 = 0.22, 0.12
				b.FaceCamera = true
				b.Segments = 1
				b.Color = seq(bolts.colors)
				b.LightEmission = 1
				b.Transparency = NumberSequence.new(0)
				b.Enabled = false
				b.Parent = pts[j]
				table.insert(beams, b)
			end
			table.insert(anim.bolts, { points = pts, beams = beams, nextAt = 0, offAt = 0 })
		end
	end
	-- A crown: glowing points standing round the top of the head.
	local crown = look.crown
	if crown and head then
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
		g.Size = UDim2.fromOffset(160, 22)
		g.StudsOffset = Vector3.new(0, 3.4, 0)
		g.MaxDistance = 70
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
	for _, r in anim.rings do
		local f = ringFrame(r.ring, t)
		r.a0.CFrame = f * CFrame.new(-r.ring.r, 0, 0) * TURN
		r.a1.CFrame = f * CFrame.new(r.ring.r, 0, 0) * TURN
	end
	for _, o in anim.orbits do
		o.a.Position = Auras.orbitAt(o.orbit, o.i, t)
	end
	for _, b in anim.bolts do
		if now >= b.nextAt then
			-- A new bolt: from high on one side down to the ground, kinking twice.
			local a = math.random() * math.pi * 2
			local r = anim.boltR
			for j, p in b.points do
				local f = (j - 1) / 3
				local jitter = if j == 1 or j == 4 then 0 else (math.random() - 0.5) * 1.6
				p.Position = Vector3.new(math.cos(a + jitter * 0.3) * (r + jitter), 2.5 - f * 5.3, math.sin(a + jitter * 0.3) * (r + jitter))
			end
			for _, beam in b.beams do
				beam.Enabled = true
			end
			b.offAt = now + 0.12
			b.nextAt = now + 0.35 + math.random() * 0.8
		elseif now >= b.offAt and b.beams[1].Enabled then
			for _, beam in b.beams do
				beam.Enabled = false
			end
		end
	end
end

-- The trail behind a car (on its seat), removed with the rest.
function Auras.trail(id: string, seat: BasePart): { Instance }
	local look = Auras.LOOKS[id]
	local made: { Instance } = {}
	if not look or not look.trail then
		return made
	end
	local tr = look.trail
	local a0 = attach(seat, "AuraTrail0", Vector3.new(-tr.width / 2, -1.2, 1))
	local a1 = attach(seat, "AuraTrail1", Vector3.new(tr.width / 2, -1.2, 1))
	local t = Instance.new("Trail")
	t.Name = "AuraTrail"
	t.Attachment0, t.Attachment1 = a0, a1
	t.Lifetime = tr.life
	t.MinLength = 0.5
	t.Color = seq(tr.colors)
	t.LightEmission = 0.8
	t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	t.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.2) })
	t.FaceCamera = false
	t.Parent = a0
	table.insert(made, a0)
	table.insert(made, a1)
	return made
end

-- ── Who wears what ─────────────────────────────────────────────────────────────────────────────

type Worn = { id: string, root: BasePart, seat: BasePart?, thin: number, made: { Instance }, anim: Anim, trail: { Instance } }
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
		or (root ~= nil and root:IsA("BasePart") and eye ~= nil and (root.Position - eye).Magnitude < (if low then NEAR_SAVER else NEAR))
	if type(id) ~= "string" or not Auras.LOOKS[id] or not root or not root:IsA("BasePart") or not near then
		drop(p)
		return
	end
	local thin = if low then 0.4 else 1
	local w = worn[p]
	if w and (w.id ~= id or w.root ~= root or w.thin ~= thin) then
		drop(p)
		w = nil
	end
	if not w then
		local head = char and char:FindFirstChild("Head")
		local tier = if tierOf then tierOf(id) else nil
		local made, anim = Auras.build(id, root, if head and head:IsA("BasePart") then head else nil, thin, names[id], tier and tier.color)
		w = {
			id = id,
			root = root,
			thin = thin,
			made = made,
			anim = anim,
			trail = {},
		}
		worn[p] = w
	end
	assert(w)
	-- The car trail: theirs on any graphics, others' only off Saver.
	local seat = hum and hum.SeatPart
	if seat ~= w.seat then
		clear(w.trail)
		w.seat = seat
		if seat and (me or not low) then
			w.trail = Auras.trail(id, seat)
		end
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
		end
	end)
	Players.PlayerRemoving:Connect(drop)
	local function watch(p: Player)
		p:GetAttributeChangedSignal("Aura"):Connect(function()
			local cam = workspace.CurrentCamera
			update(p, cam and cam.CFrame.Position)
		end)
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
