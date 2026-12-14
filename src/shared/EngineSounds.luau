--!strict
-- The recordings behind your car's sound (client/EngineSound, revs from shared/EngineNote). Real
-- engines from Roblox's licensed Pro Sound Effects library, played by id (nothing to upload).
--
-- Kegan (2026-12-14) heard the first version click: it played 2-9 second loops on repeat, and a
-- short loop clicks where its end meets its start, worse pitched down near idle where each firing
-- stands apart. So now:
--   - only LONG recordings (half a minute or more), never looped: two voices take turns, the next
--     one starting a few seconds before the last runs out and the two cross-fading over a couple of
--     seconds (client/EngineSound bed), so there is no seam to click;
--   - each engine is an off-throttle recording (cruising) and an on-throttle one (pulling), faded
--     across by the throttle, both pitched together with the revs over a gentle range (never far
--     under the speed they were recorded at, which is what turned the low revs into ticks);
--   - no gear-change clunk: a shift is the revs easing down into the next gear and back up.
-- Tyres on tarmac and on gravel, the wind and a drift's squeal are Pro Sound Effects beds too.
--
-- rms: measured in Studio (PlaybackLoudness mean, 2026-12-14; dBFS ~ 20 log10(mean) - 59, as
-- shared/PlaceSounds). Kegan: a vibey game, every sound soft and warm, so the engine sits well under
-- the music (about -37 dBFS), the tyres and wind under that.

local EngineSounds = {}

export type Clip = { id: number, rms: number, name: string, length: number?, target: number?, from: number?, to: number? }
export type Engine = {
	target: number, -- dBFS
	rise: number, -- dB louder at the redline than at idle
	low: Clip, -- off the throttle
	high: Clip?, -- on it
	pitch: { number }, -- playback speed at idle, at the redline
}

EngineSounds.MAX_VOLUME = 10
-- The shortest recording the engine may use (seconds): long enough that a voice plays for a good
-- while between hand-overs.
EngineSounds.MIN_LENGTH = 30
-- The gentlest pitch range: the engine never plays slower than this, or faster.
EngineSounds.PITCH_MIN = 0.8
EngineSounds.PITCH_MAX = 1.75
-- How the pitch follows the revs (rev ^ BEND): a little under a straight line, so the top of the
-- range isn't a scream.
EngineSounds.BEND = 0.85

function EngineSounds.gain(clip: Clip, target: number): number
	return math.min(EngineSounds.MAX_VOLUME, 10 ^ ((target - clip.rms) / 20))
end

-- The playback speed for revs rev (0 idle .. 1 redline).
function EngineSounds.pitch(e: Engine, rev: number): number
	local lo, hi = e.pitch[1], e.pitch[2]
	local p = lo + (hi - lo) * math.clamp(rev, 0, 1) ^ EngineSounds.BEND
	return math.clamp(p, EngineSounds.PITCH_MIN, EngineSounds.PITCH_MAX)
end

-- How much of the on-throttle recording plays (the rest is the off-throttle one), by load 0..1.
function EngineSounds.blend(load: number): number
	return math.clamp(load, 0, 1)
end

-- A '69 Chevelle V8 recorded twice: cruising (92 s, the steadiest recording in the library) and
-- pulling (56 s). Every petrol class uses it, over its own pitch range: muscle cars low and
-- lazy, compacts a little higher, sports cars and supercars highest.
local CRUISE: Clip = { id = 9112734424, rms = -19.6, name = "1969 Chevrolet Chevelle Convertible 3", length = 92 }
local PULL: Clip = { id = 9112734734, rms = -17.6, name = "1969 Chevrolet Chevelle Convertible 1", length = 56 }
-- A dump truck's diesel (112 s) for the trucks and 4x4s.
local DIESEL: Clip = { id = 9112735376, rms = -19.0, name = "Dump Truck 2", length = 112 }

EngineSounds.ENGINES = {
	compact = { target = -38, rise = 4, low = CRUISE, high = PULL, pitch = { 0.92, 1.55 } },
	oddball = { target = -38, rise = 4, low = CRUISE, high = PULL, pitch = { 0.9, 1.5 } },
	muscle = { target = -37, rise = 5, low = CRUISE, high = PULL, pitch = { 0.82, 1.35 } },
	sport = { target = -37, rise = 5, low = CRUISE, high = PULL, pitch = { 0.95, 1.65 } },
	super = { target = -37, rise = 5, low = CRUISE, high = PULL, pitch = { 1.0, 1.75 } },
	offroad = { target = -38, rise = 3, low = DIESEL, pitch = { 0.85, 1.3 } },
	-- A soft electric hum (Pro Sound Effects pod cruising), rising with speed.
	electric = {
		target = -41,
		rise = 3,
		low = { id = 9125767783, rms = -24.4, name = "Pod Cruising Medium Speed Constant" },
		pitch = { 0.8, 1.35 },
	},
} :: { [string]: Engine }

local ELECTRIC_BODIES = { ev = true, hover = true }
function EngineSounds.engineFor(class: string?, body: string?): Engine
	if body and ELECTRIC_BODIES[body] then
		return EngineSounds.ENGINES.electric
	end
	return EngineSounds.ENGINES[class or ""] or EngineSounds.ENGINES.compact
end

EngineSounds.ROLL = { id = 9112886237, rms = -15.8, name = "Tire Constant 1", length = 27, target = -43 }
EngineSounds.GRAVEL = { id = 9126157444, rms = -24.0, name = "Vehicle Gravel Tires Crunch Constant", target = -44 }
EngineSounds.WIND = { id = 9114057104, rms = -47.0, name = "Desert Wind Whistley Light Gusts 1", target = -45 }
-- (Its first squeal to its tail: the voices take turns inside that stretch while the drift lasts.)
EngineSounds.SKID = { id = 9120399191, rms = -29.5, name = "Vehicle Skids Long Heavy Tire Squeal 4", target = -43, from = 0.6, to = 6.0 }

-- Seconds two voices of a bed overlap at a hand-over: a few seconds, or a quarter of a short
-- stretch (the skid's).
EngineSounds.SEAM = 2.5
function EngineSounds.seam(span: number): number
	return math.clamp(span / 4, 0.4, EngineSounds.SEAM)
end

-- Seconds a voice takes, at the quickest, to go from silent to full: a volume that steps from one
-- frame to the next clicks.
EngineSounds.RAMP = 0.3

-- The equal-power cross-fade: the outgoing and incoming volumes at t (0..1) through a hand-over,
-- so the level never dips or bumps.
function EngineSounds.crossfade(t: number): (number, number)
	local x = math.clamp(t, 0, 1) * math.pi / 2
	return math.cos(x), math.sin(x)
end

return EngineSounds
