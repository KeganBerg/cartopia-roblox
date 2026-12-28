--!strict
-- Small checks that keep exploiters from faking things the server can't see for itself
-- (security pass, 2026-12-17). Plain Luau, no Roblox calls, so tests/guard.luau runs them.
--
-- - ownsPass: Roblox's PromptGamePassPurchaseFinished can be fired by an exploiter with
--   bought = true for a pass they never paid for, so a pass bought in game is only paid out once
--   Roblox itself (UserOwnsGamePassAsync) says the player owns it.
-- - bucket: a per-player token bucket for remotes that do real work on the server (building a
--   car model on every get in), so a script can't spam them and lag everyone.
-- - drift: the drift seconds a client reports are held to the real time that went by, however
--   often it reports (sending a report every frame used to count a second each time).
-- - typed: names players type that others can see change once a minute each, as Roblox asks
--   (create.roblox.com/docs/ui/temporary-limits: typed text used as a chat slows all of it).

local Guard = {}

-- Asks `check` (pcall-style: ok, owns) up to `tries` times, waiting `waits[i]` seconds between
-- asks, since Roblox can take a moment to see a pass that was just bought. True once it owns it.
Guard.PASS_WAITS = { 1, 2, 4, 8, 15 }
function Guard.ownsPass(check: () -> (boolean, any), pause: (number) -> (), waits: { number }?): boolean
	local function owned(): boolean
		local ok, has = check()
		return ok and has == true
	end
	if owned() then
		return true
	end
	local list: { number } = waits or Guard.PASS_WAITS
	for _, secs in list do
		pause(secs)
		if owned() then
			return true
		end
	end
	return false
end

-- A token bucket: up to `burst` calls at once, then `rate` a second. allow(key, now) -> boolean.
export type Bucket = { allow: (any, number) -> boolean, forget: (any) -> () }
function Guard.bucket(rate: number, burst: number): Bucket
	local tokens: { [any]: { n: number, at: number } } = {}
	return {
		allow = function(key: any, now: number): boolean
			local b = tokens[key]
			if not b then
				b = { n = burst, at = now }
				tokens[key] = b
			end
			b.n = math.min(burst, b.n + math.max(0, now - b.at) * rate)
			b.at = now
			if b.n < 1 then
				return false
			end
			b.n -= 1
			return true
		end,
		forget = function(key: any)
			tokens[key] = nil
		end,
	}
end

-- Drift seconds: each player has a pot of real seconds (it fills with the time between reports,
-- up to DRIFT_POT, starting at DRIFT_START), and a report counts no more than the pot holds.
-- state: the player's { pot, at } (nil the first time). Returns the whole seconds to count and the
-- state to keep.
Guard.DRIFT_POT = 30
Guard.DRIFT_START = 12
export type DriftState = { pot: number, at: number }
function Guard.drift(state: DriftState?, secs: any, now: number): (number, DriftState)
	local s: DriftState = state or { pot = Guard.DRIFT_START, at = now }
	s.pot = math.min(Guard.DRIFT_POT, s.pot + math.max(0, now - s.at))
	s.at = now
	if type(secs) ~= "number" or secs ~= secs or secs <= 0 then
		return 0, s
	end
	local ok = math.floor(math.min(secs, s.pot))
	s.pot -= ok
	return ok, s
end

-- One new text per player per TYPED_WAIT seconds, for each thing they can name (`what`: "town",
-- "plate", "car", "sign", "crew"). Ask just before Roblox's filter: 0 lets it through (and starts
-- the wait), else the whole seconds left. The same text again always goes through, so a name that
-- fell at a later step (no coins, the filter not answering) can be sent again straight away.
-- Leaving and coming back doesn't clear it; old waits are dropped as new ones start.
Guard.TYPED_WAIT = 60
export type Typed = { take: (number, string, string, number) -> number }
function Guard.typed(): Typed
	local last: { [string]: { text: string, at: number } } = {}
	return {
		take = function(userId: number, what: string, text: string, now: number): number
			local key = `{userId}:{what}`
			local l = last[key]
			if l and now - l.at < Guard.TYPED_WAIT then
				return if l.text == text then 0 else math.max(1, math.ceil(Guard.TYPED_WAIT - (now - l.at)))
			end
			for k, old in last do
				if now - old.at >= Guard.TYPED_WAIT then
					last[k] = nil
				end
			end
			last[key] = { text = text, at = now }
			return 0
		end,
	}
end

return Guard
