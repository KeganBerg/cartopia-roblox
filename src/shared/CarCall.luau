--!strict
-- Calling one of your own cars to you on foot (server/GetIn "spawn", client/GetIn.spawn): the
-- rules both sides share, kept plain so tests/carcall.luau can run them outside Roblox.
--
-- Out in the world on foot, CARS > Drive (or V, or the car tile above RACE) brings the car to the
-- nearest clear road beside the player and sits them in it. A car they got out of is recalled the
-- same way. One car out at a time: calling another sends the last one back to the town's traffic.

local CarCall = {}

-- Seconds between calls, so it can't be spammed.
CarCall.COOLDOWN = 10
-- How far from the player a spot may be (studs): the nearest road, or right beside them.
CarCall.RANGE = 60
-- How far above or below the player's feet a spot may be (studs): kerbs and slopes, not roofs.
CarCall.STEP = 6
-- The room a car needs (studs, at the world's car scale 0.8): wide, high, long. Checked from just
-- above the ground, so the road itself never counts.
CarCall.ROOM = { 9, 5, 18 }
-- At most this many spots are tried, nearest road first.
CarCall.MAX_SPOTS = 8

-- Seconds still to wait after a call at `last` (0 when ready). `last` nil: never called.
function CarCall.wait(last: number?, now: number): number
	if last == nil then
		return 0
	end
	return math.max(0, CarCall.COOLDOWN - (now - last))
end

-- The first of the spots a client sent (nearest road first) that's a real spot (`ok`: a CFrame
-- within RANGE of the player) and has room (`clear`). Only the first MAX_SPOTS are looked at.
-- nil: nowhere to put the car.
function CarCall.pick<T>(spots: any, ok: (any) -> boolean, clear: (T) -> boolean): T?
	if type(spots) ~= "table" then
		return nil
	end
	for i = 1, CarCall.MAX_SPOTS do
		local spot = spots[i]
		if spot == nil then
			break
		end
		if ok(spot) and clear(spot) then
			return spot
		end
	end
	return nil
end

-- What the player sees when a call doesn't work.
function CarCall.why(reason: string?, left: number?): string
	if reason == "wait" then
		return `Wait {math.ceil(left or CarCall.COOLDOWN)}s`
	elseif reason == "no room" then
		return "Move to an open road"
	elseif reason == "not your car" then
		return "That car isn't yours"
	elseif reason == "racing" then
		return "Finish the race first"
	end
	return "Can't bring your car here"
end

return CarCall
