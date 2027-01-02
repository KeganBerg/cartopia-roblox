--!strict
-- The city's emergency calls, on this player's screen (Kegan, 2026-12-14): knock someone over in
-- Velora City or Downtown Highvale (a walker, or a motorcyclist off their bike) and an ambulance
-- drives out from the hospital to them; ram a city car hard and the police and the fire engine
-- come to the wreck. Crashes between players' own cars bring nobody: they're plain physics.
--
-- This is only the list of calls and their rules, shared by the modules that act them out:
--   client/CityLife   reports people knocked down (Emergency.hurt), and when the ambulance has
--                     parked by them, sends its paramedic to help them up and into it.
--   client/Crashes    reports the player ramming a city car hard (Emergency.crash), and keeps
--                     that wreck where it lies until the call's over.
--   client/WorldLife  sends the vehicles (shared/ServiceFleet's ambulance, police and fire engine)
--                     from their stations (shared/CityServices) to the call, and away again.
--
-- One ambulance call and one crash call at a time, with a short wait after each, so a player can't
-- fill the city with sirens. Someone knocked down while the ambulance is busy gets back up on their
-- own after a little while.

local Emergency = {}

Emergency.HURT_COOLDOWN = 6 -- seconds after an ambulance call ends before the next
Emergency.CRASH_COOLDOWN = 90 -- and after a crash call: they don't come to every one (Kegan, 2026-12-28)
Emergency.CRASH_HIT = 60 -- studs a second the player's car must close on a city car to call it in
Emergency.TOO_FAR = 900 -- the camera this far from a call: it's dropped
Emergency.GIVE_UP = 75 -- seconds: someone down that nobody's reached by then gets up alone...
Emergency.CRASH_GIVE_UP = 30 -- ...and a wreck drives on sooner: it's blocking the street

export type Call = {
	id: number,
	kind: "hurt" | "crash",
	pos: Vector3, -- where it is (the person lying, the wreck)
	-- waiting: nobody's got there yet; there: the ambulance is parked by the person (rear is where
	-- its back doors are, for the paramedic), or the police and fire engine are at the wreck;
	-- done: it's over, the vehicles drive off.
	state: "waiting" | "there" | "done",
	age: number,
	rear: Vector3?,
	car: Model?, -- the ambulance parked there (its back doors open: client/CityLife)
	units: { [string]: boolean }, -- the vehicles sent (car uid -> arrived)
	wreck: string?, -- a crash: the knocked car's key (client/Crashes)
	-- Set by whoever takes it on (WorldLife), so it's sent only once; and at a wreck, when the
	-- scene's cleared.
	sent: boolean,
	clearAt: number?,
}

local calls: { Call } = {}
local nextId = 0
local quietTill = { hurt = 0, crash = 0 }

local function active(kind: string): Call?
	for _, c in calls do
		if c.kind == kind and c.state ~= "done" then
			return c
		end
	end
	return nil
end

-- Someone knocked down at `pos`: the ambulance's call, or nil if it's busy (they get up alone).
function Emergency.hurt(pos: Vector3, now: number): Call?
	if active("hurt") or now < quietTill.hurt then
		return nil
	end
	nextId += 1
	local c: Call = { id = nextId, kind = "hurt", pos = pos, state = "waiting", age = 0, units = {}, sent = false }
	table.insert(calls, c)
	return c
end

-- The player's car rammed a city car (key: the car's own id, client/Crashes) at `pos`, closing at
-- `closing` studs a second: the police and fire engine's call, or nil.
function Emergency.crash(key: string, pos: Vector3, closing: number, now: number): Call?
	if closing < Emergency.CRASH_HIT or active("crash") or now < quietTill.crash then
		return nil
	end
	nextId += 1
	local c: Call = { id = nextId, kind = "crash", pos = pos, state = "waiting", age = 0, units = {}, wreck = key, sent = false }
	table.insert(calls, c)
	return c
end

-- Ends a call (the vehicles drive off; the next can come after the cooldown).
function Emergency.finish(c: Call, now: number)
	if c.state == "done" then
		return
	end
	c.state = "done"
	quietTill[c.kind] = now + (if c.kind == "hurt" then Emergency.HURT_COOLDOWN else Emergency.CRASH_COOLDOWN)
end

-- The calls still going.
function Emergency.calls(): { Call }
	return calls
end

-- Whether a city car (by key) is a wreck the police and fire engine are coming to: it stays put.
function Emergency.holding(key: string): boolean
	for _, c in calls do
		if c.wreck == key and c.state ~= "done" then
			return true
		end
	end
	return false
end

-- Once a frame: ages the calls, drops those too far from the camera or that nobody reached, and
-- forgets finished ones once nothing needs them.
function Emergency.step(dt: number, eye: Vector3, now: number)
	for i = #calls, 1, -1 do
		local c = calls[i]
		c.age += dt
		if c.state ~= "done" and ((c.pos - eye).Magnitude > Emergency.TOO_FAR or (c.state == "waiting" and c.age > (if c.kind == "crash" then Emergency.CRASH_GIVE_UP else Emergency.GIVE_UP))) then
			Emergency.finish(c, now)
		end
		if c.state == "done" and next(c.units) == nil then
			table.remove(calls, i)
		end
	end
end

-- A vehicle's done with a call (driven off): once all have, the call's forgotten.
function Emergency.release(c: Call, uid: string)
	c.units[uid] = nil
end

-- For tests.
function Emergency._reset()
	table.clear(calls)
	quietTill.hurt, quietTill.crash = 0, 0
end

return Emergency
