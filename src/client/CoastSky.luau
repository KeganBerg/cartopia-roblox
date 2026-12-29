--!strict
-- Coast to Coast's sky (shared/CoastRace): the race runs from sunset to sunrise through six stages of
-- weather, and only its racers see it. The time of day is client/ClockShift's frozen moment, moved on as
-- they drive; the weather goes in front of the town's schedule (client/TownWeather.race,
-- its rain and snow drawn by client/CoastFall); in Storm
-- Country a tornado stands off the road (client/Storms.race). stop() puts it all back.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("CoastRace")) :: any
local Rules = require(Shared:WaitForChild("Storms")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local ClockShift = require(script.Parent.ClockShift)
local TownWeather = require(script.Parent.TownWeather) :: any
local CoastFall = require(script.Parent.CoastFall) :: any
local Storms = require(script.Parent.Storms) :: any

local CoastSky = {}

local EVERY = 0.1 -- seconds between looks
local TWISTER_AT = 51300 -- where along the way the tornado stands, and how far off the road (right: the
local TWISTER_SIDE = 430 -- open plain), wandering a little
local TWISTER_WIDE = 85

-- The moment (ms) whose time of day is `phase`: always in the same day, so it never jumps.
function CoastSky.moment(phase: number): number
	local day = DateTime.now().UnixTimestampMillis // clock.DAY_MS * clock.DAY_MS
	return clock.nextPhaseAt(phase, day)
end

local on = false
local kept: number? = nil
local f: any = nil
local last = -math.huge
local kinds: { [string]: any } = {}
local calm: any = nil
local twister: any = nil

local function of(kind: string): any
	kinds[kind] = kinds[kind] or TownWeather.of(kind)
	return kinds[kind]
end

-- forecast: shared/CoastRace.FORECASTS' own.
function CoastSky.start(forecast: any)
	if not on then
		kept = ClockShift.frozen
	end
	CoastFall.start()
	on, f, last = true, forecast, -math.huge
	local st = Rules.at(workspace:GetServerTimeNow())
	calm = table.clone(st)
	calm.phase, calm.cloud, calm.width = "calm", 0, 0
	local x, _, z, dx, dz = C.at(TWISTER_AT, TWISTER_SIDE)
	local storm = table.clone(st.storm)
	storm.dx, storm.dz, storm.width = dx, dz, TWISTER_WIDE
	twister = table.clone(st)
	twister.storm, twister.phase, twister.k, twister.x, twister.z, twister.width, twister.cloud = storm, "tornado", 0.5, x, z, TWISTER_WIDE, 1
end

-- s: studs along the way.
function CoastSky.step(s: number)
	CoastFall.at(s)
	if not on or os.clock() - last < EVERY then
		return
	end
	last = os.clock()
	local a, b, k, phase = C.sky(f, s)
	ClockShift.frozen = CoastSky.moment(phase)
	TownWeather.race = if k <= 0 then of(a.kind) elseif k >= 1 then of(b.kind) else TownWeather.blend(of(a.kind), of(b.kind), k)
	-- The tornado: there as Storm Country's sky comes in, gone once the Badlands' has.
	if (a.tornado and k < 0.85) or (b.tornado and k > 0.35) then
		local t = os.clock()
		local x, _, z = C.at(TWISTER_AT + math.sin(t * 0.05) * 60, TWISTER_SIDE + math.sin(t * 0.083) * 40)
		twister.x, twister.z = x, z
		Storms.race = twister
	else
		Storms.race = calm
	end
end

function CoastSky.stop()
	if not on then
		return
	end
	on = false
	ClockShift.frozen = kept
	TownWeather.race = nil
	Storms.race = nil
	CoastFall.stop()
end

function CoastSky.active(): boolean
	return on
end

return CoastSky
