--!strict
-- The recordings behind your car's sound (client/EngineSound, revs from shared/EngineNote). Real
-- engines recorded holding steady revs, free in Roblox's Creator Store or its licensed Pro Sound
-- Effects library, played by id (nothing to upload):
--   - each engine is a ladder of loops, each recorded at its own rpm; the two either side of the
--     revs play, cross-faded, each pitched from its own rpm. A one-loop engine is pitched alone;
--   - petrol cars: a BMW straight-six cabin loop under, Roblox's own car engine loop over it;
--   - muscle cars: a '69 Chevelle V8 cruising under, a V8 on load over it;
--   - trucks and 4x4s: a diesel recorded at 800 / 1500 / 2000 / 3000 / 5000 rpm;
--   - electric: a smooth hum at three speeds.
-- Tyres on tarmac and on gravel, the wind and a drift's squeal are Pro Sound Effects beds.
--
-- rms: measured in Studio (PlaybackLoudness mean, 2026-12-14; dBFS ~ 20 log10(mean) - 59, as
-- shared/PlaceSounds). Kegan: a vibey game, every sound soft and warm, so the engine sits well under
-- the music (about -36 dBFS), the tyres and wind under that.

local EngineSounds = {}

export type Clip = { id: number, rms: number, name: string, rpm: number?, from: number?, to: number?, target: number? }
export type Engine = { target: number, rise: number, ladder: { Clip } }

EngineSounds.MAX_VOLUME = 10
EngineSounds.PITCH_MIN = 0.6
EngineSounds.PITCH_MAX = 2.0
-- A loop pitched further from its own rpm sounds less like the engine, so the pitch follows the
-- revs a little less than all the way (ratio ^ BEND).
EngineSounds.BEND = 0.8

function EngineSounds.gain(clip: Clip, target: number): number
	return math.min(EngineSounds.MAX_VOLUME, 10 ^ ((target - clip.rms) / 20))
end

-- The pitch a loop recorded at rec rpm plays at for these revs.
function EngineSounds.pitch(rpm: number, rec: number): number
	return math.clamp((math.max(rpm, 1) / rec) ^ EngineSounds.BEND, EngineSounds.PITCH_MIN, EngineSounds.PITCH_MAX)
end

local PETROL: Engine = {
	target = -37,
	rise = 4, -- dB louder at the redline than at idle
	ladder = {
		{ id = 70477102643950, rms = -23.8, name = "B58 Cabin On 1500 RPM", rpm = 1500 },
		{ id = 80317022777602, rms = -23.9, name = "Car-Engine-Loop (Roblox)", rpm = 4200 },
	},
}

EngineSounds.ENGINES = {
	compact = PETROL,
	sport = PETROL,
	super = PETROL,
	oddball = PETROL,
	muscle = {
		target = -36,
		rise = 5,
		ladder = {
			{ id = 9112734424, rms = -19.6, name = "1969 Chevrolet Chevelle Convertible 3", rpm = 1600 },
			{ id = 96696023596925, rms = -6.9, name = "V8 Engine loop load1", rpm = 3800 },
		},
	},
	offroad = {
		target = -37,
		rise = 3,
		ladder = {
			{ id = 100577176541951, rms = -23.5, name = "Looped Diesel Engine Rev at 800 RPM", rpm = 800 },
			{ id = 95808388291675, rms = -17.0, name = "Looped Diesel Engine Rev at 1500 RPM", rpm = 1500 },
			{ id = 103505661643065, rms = -16.2, name = "Looped Diesel Engine Rev at 2000 RPM", rpm = 2000 },
			{ id = 95384286583473, rms = -16.1, name = "Looped Diesel Engine Rev at 3000 RPM", rpm = 3000 },
			{ id = 105415983274029, rms = -10.9, name = "Looped Diesel Engine Rev at 5000 RPM", rpm = 5000 },
		},
	},
	electric = {
		target = -40,
		rise = 3,
		ladder = {
			{ id = 9125767616, rms = -22.3, name = "Pod Cruising Low Speed Constant", rpm = 2500 },
			{ id = 9125767783, rms = -24.4, name = "Pod Cruising Medium Speed Constant", rpm = 6500 },
			{ id = 9125767444, rms = -23.0, name = "Pod Cruising Fast Speed Constant", rpm = 10500 },
		},
	},
} :: { [string]: Engine }

local ELECTRIC_BODIES = { ev = true, hover = true }
function EngineSounds.engineFor(class: string?, body: string?): Engine
	if body and ELECTRIC_BODIES[body] then
		return EngineSounds.ENGINES.electric
	end
	return EngineSounds.ENGINES[class or ""] or PETROL
end

-- Which two rungs of the ladder play at these revs, and how far between them (0 = all the lower).
function EngineSounds.rungs(ladder: { Clip }, rpm: number): (number, number, number)
	if #ladder == 1 or rpm <= (ladder[1].rpm or 0) then
		return 1, math.min(2, #ladder), 0
	end
	for i = 1, #ladder - 1 do
		local a, b = ladder[i].rpm or 0, ladder[i + 1].rpm or 0
		if rpm <= b then
			return i, i + 1, math.clamp((rpm - a) / (b - a), 0, 1)
		end
	end
	return #ladder - 1, #ladder, 1
end

EngineSounds.ROLL = { id = 9112887004, rms = -28.3, name = "Tires Constant On Bridge 2", target = -42 }
EngineSounds.GRAVEL = { id = 9126157444, rms = -24.0, name = "Vehicle Gravel Tires Crunch Constant", target = -43 }
EngineSounds.WIND = { id = 9114057104, rms = -47.0, name = "Desert Wind Whistley Light Gusts 1", target = -44 }
-- (Looped between its first squeal and its tail, so it holds as long as the drift does.)
EngineSounds.SKID = { id = 9120399191, rms = -29.5, name = "Vehicle Skids Long Heavy Tire Squeal 4", target = -42, from = 0.6, to = 6.0 }
EngineSounds.SHIFT = { id = 9116498925, rms = -44.4, name = "Mercedes-Benz 280 SL Gear Shift Movement 9", target = -46 }

return EngineSounds
