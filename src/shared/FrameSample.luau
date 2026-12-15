--!strict
-- One frame-rate sample (client/FrameStats measures it, server/FrameStats logs it): checking what a
-- client sent, and the 95th-percentile frame time. Plain Luau, so tests/framestats can run it.

local FrameSample = {}

local DEVICES = { phone = true, tablet = true, pc = true, console = true }

-- A sample from a client, checked: (fps, slowMs, device, place, graphics) or nil. places: the
-- place names a sample may give (anything else counts as "world").
function FrameSample.check(payload: any, places: { [string]: boolean }): (number?, number?, string?, string?, string?)
	if type(payload) ~= "table" then
		return nil
	end
	local fps, slow = payload.fps, payload.slow
	if type(fps) ~= "number" or type(slow) ~= "number" or fps ~= fps or slow ~= slow then
		return nil
	end
	local device = if type(payload.device) == "string" and DEVICES[payload.device] then payload.device else "pc"
	local place = if type(payload.place) == "string" and places[payload.place] then payload.place else "world"
	local graphics = payload.graphics
	if graphics ~= "auto" then
		local n = tonumber(graphics)
		graphics = if n and n >= 1 and n <= 10 then tostring(math.floor(n)) else "auto"
	end
	return math.clamp(math.floor(fps + 0.5), 0, 240), math.clamp(math.floor(slow + 0.5), 0, 2000), device, place, graphics
end

-- The 95th-percentile of a list of frame times (seconds), in milliseconds.
function FrameSample.slow(times: { number }): number
	if #times == 0 then
		return 0
	end
	local sorted = table.clone(times)
	table.sort(sorted)
	return sorted[math.max(1, math.ceil(#sorted * 0.95))] * 1000
end

return FrameSample
