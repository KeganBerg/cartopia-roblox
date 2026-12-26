--!strict
-- How cars take ice (client/CarDrive on Lake Glassmere and the Glacier Rally's track, shared/IceRaces'
-- rivals and medal times): grip is a share of a dry road's, 1 the road and ICE the bare lake.
--
--   pull and brakes   fade with it: an early foot off is worth more than a late stamp on the brake
--   steering          the nose turns in more gently, and the car runs on the way it was going for a
--                     moment before it follows (shared/Drift's slide, built by every turn, not only a
--                     held drift), about twice as long as on a road
--
-- Plain maths, so the tests and the rivals' driving bot can use it.

local Ice = {}

Ice.ICE = 0.45 -- the lake (Kegan's approved plan: grip drops to about 45%)
Ice.TRACK = 0.65 -- the Glacier Rally's track: hard-packed snow and ice
Ice.EASE = 5 -- how fast grip comes and goes as the tyres run on and off it (each second)

-- What a grip leaves of the car's pull, its brakes and its steering.
function Ice.pull(grip: number): number
	return 0.45 + 0.55 * grip
end
function Ice.brake(grip: number): number
	return 0.15 + 0.85 * grip
end
function Ice.turn(grip: number): number
	return 0.55 + 0.45 * grip
end
-- ... and how fast a slide lines up again (each second), of the road's `rate`.
function Ice.line(grip: number, rate: number): number
	return rate * (0.1 + 0.9 * grip)
end

return Ice
