--!strict
-- One join's timings (ReplicatedFirst/Loading measures them, server/JoinStats keeps them): checking
-- what a client sent, and adding it to a day's totals for its device. Plain Luau, so tests/joinsample
-- can run it. No names or ids: only the device and seconds.

local JoinSample = {}

JoinSample.DEVICES = { phone = true, tablet = true, pc = true, console = true }
-- What a day's totals are kept under: the devices, and "gone" for players who left before their
-- cover lifted (total: how long they waited; the server counts them, no client can).
JoinSample.KEYS = { "phone", "tablet", "pc", "console", "gone" }
-- The steps kept, in seconds: the whole wait from the game's first script to the cover lifting,
-- then its parts ("view" is within "download"). "partly" is 1 for a join whose cover lifted before
-- the whole town was drawn, so its average is the share of them. "shapes" is within
-- "town"; "fresh" is 1 on a server under a minute old. (Totals from before a step was
-- kept count it as 0.) "save", "mods" and "claim" come from the server (JoinSample.server), also
-- within "town": reading their save, their cars' mod meshes, and drawing their town (with the wait
-- for a new server's shapes in it).
JoinSample.STEPS = { "total", "place", "town", "stream", "download", "start", "view", "partly", "shapes", "fresh", "save", "mods", "claim" }
JoinSample.MAX = 300 -- seconds: anything longer is clamped
JoinSample.BIN = 5 -- seconds per bar of the totals' histogram
JoinSample.BINS = 13 -- 0-5, 5-10 ... 55-60, 60+

export type Sample = { device: string, steps: { [string]: number } }
export type Totals = { n: number, sum: { [string]: number }, hist: { number } }

-- A sample from a client, checked, or nil. Every step is optional except total.
function JoinSample.check(payload: any): Sample?
	if type(payload) ~= "table" then
		return nil
	end
	local total = payload.total
	if type(total) ~= "number" or total ~= total or total <= 0 then
		return nil
	end
	local steps: { [string]: number } = {}
	for _, k in JoinSample.STEPS do
		local v = payload[k]
		if type(v) == "number" and v == v and v >= 0 then
			steps[k] = math.min(v, JoinSample.MAX)
		end
	end
	local device = if type(payload.device) == "string" and JoinSample.DEVICES[payload.device] then payload.device else "pc"
	return { device = device, steps = steps }
end

-- The server's own part of a join, in seconds, from what it noted as it went (the player's LoadInfo
-- attribute: "server 71s old · save 0.4s (1 tries) · open 0.4s · car mods 0.3s · town 1.9s (claim
-- 1.2s)"). A step it didn't note is left out.
function JoinSample.server(info: any): { [string]: number }
	local out: { [string]: number } = {}
	if type(info) == "string" then
		out.save = tonumber(string.match(info, "save ([%d%.]+)s")) :: number
		out.mods = tonumber(string.match(info, "car mods ([%d%.]+)s")) :: number
		out.claim = tonumber(string.match(info, "claim ([%d%.]+)s")) :: number
	end
	return out
end

-- The day's totals for a device with one more sample added (old may be nil or malformed).
function JoinSample.add(old: any, sample: Sample): Totals
	local t: Totals = { n = 0, sum = {}, hist = {} }
	if type(old) == "table" and type(old.n) == "number" and type(old.sum) == "table" and type(old.hist) == "table" then
		t.n = old.n
		for _, k in JoinSample.STEPS do
			t.sum[k] = if type(old.sum[k]) == "number" then old.sum[k] else 0
		end
		for i = 1, JoinSample.BINS do
			t.hist[i] = if type(old.hist[i]) == "number" then old.hist[i] else 0
		end
	else
		for _, k in JoinSample.STEPS do
			t.sum[k] = 0
		end
		for i = 1, JoinSample.BINS do
			t.hist[i] = 0
		end
	end
	t.n += 1
	for k, v in sample.steps do
		t.sum[k] = (t.sum[k] or 0) + math.floor(v * 10 + 0.5) / 10
	end
	local bin = math.min(JoinSample.BINS, math.floor((sample.steps.total or 0) / JoinSample.BIN) + 1)
	t.hist[bin] += 1
	return t
end

-- The DataStore key for a device's day ("phone:2026-12-26", UTC).
function JoinSample.key(device: string, unix: number): string
	return `{device}:{os.date("!%Y-%m-%d", unix)}`
end

return JoinSample
