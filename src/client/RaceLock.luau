--!strict
-- Whether the player is in a race out in the world, and how to leave it. While one is on, client/GetIn
-- hides EXIT (and E does nothing) and shows LEAVE RACE in its place, which asks first (client/Confirm)
-- and then ends the race the race's own way. The races tell it when they start and stop:
--   - client/Trials: a time trial, or the Raceway Grand Prix (from the grid's countdown to the end);
--   - client/RacewayHud: free laps at the Cartopia Raceway (while a lap's clock runs).
-- No requires, so any module can use it.

local RaceLock = {}

-- What's on (by the race's key), each with what leaving it does.
local on: { [string]: () -> () } = {}
local listeners: { () -> () } = {}
-- Races that end with nothing lost (a Track Lab test drive): LEAVE RACE leaves straight away.
local quiet: { [string]: boolean } = {}

local function changed()
	for _, fn in listeners do
		task.spawn(fn)
	end
end

-- What the button says, for one that isn't a race (the cliff lab's experiments: LEAVE).
local words: { [string]: string } = {}
function RaceLock.word(): string
	for key in on do
		if words[key] then
			return words[key]
		end
	end
	return "LEAVE RACE"
end

-- The race `key` is on (leave: what LEAVE RACE does), or over (leave = nil).
-- quiet: leaving it loses nothing, so LEAVE RACE doesn't ask first. word: what its button says.
function RaceLock.set(key: string, leave: (() -> ())?, quietLeave: boolean?, word: string?)
	words[key] = if leave then word :: any else nil
	quiet[key] = if leave then quietLeave == true else nil
	if on[key] == leave then
		return
	end
	on[key] = leave
	changed()
end

-- Whether LEAVE RACE should ask first: any race on that isn't a quiet one.
function RaceLock.asks(): boolean
	for key in on do
		if not quiet[key] then
			return true
		end
	end
	return false
end

function RaceLock.active(): boolean
	return next(on) ~= nil
end

-- Whether one is on whose key `is` says yes to (client/Sounds/Race: which of them get the racing music).
function RaceLock.any(is: (string) -> boolean): boolean
	for key in on do
		if is(key) then
			return true
		end
	end
	return false
end

-- Leaves every race that's on.
function RaceLock.leave()
	for _, fn in on do
		task.spawn(fn)
	end
end

function RaceLock.onChange(fn: () -> ())
	table.insert(listeners, fn)
end

return RaceLock
