--!nocheck
-- How hard the lap races are (shared/LapRace's paces): drivers of different skill put through the
-- car's real handling (shared/CarFeel) round the real tracks, against each chapter's rival. Run it
-- after changing the handling, a track or a pace:
--
--   luau -O2 tools/check/rivalpace.luau
--
-- Each column: how much longer than a perfect run that driver takes, and who wins.

local CF = require("../../src/shared/CarFeel")
local LR = require("../../src/shared/LapRace")

local DRIVERS = {
	-- look: seconds ahead they aim; line: how much of the racing line they use; corner: how near the
	-- bend's limit they dare; brake: how hard; wob: how unsteady the steering is; react: off the line.
	{ name = "newcomer", look = 0.75, line = 0.3, corner = 0.8, boost = false, brake = 30, react = 0.6, wob = 0.35 },
	{ name = "casual", look = 0.55, line = 0.4, corner = 0.88, boost = true, brake = 40, react = 0.4, wob = 0.2 },
	{ name = "tidy", look = 0.45, line = 0.85, corner = 0.97, boost = true, brake = 60, react = 0.25, wob = 0.06 },
}

local function drive(id: string, laps: number, pi: number, d: any): number
	local T = LR.track(id)
	local line = LR.line(T)
	local back = LR.back(T, LR.ME)
	local tune = CF.tune(pi)
	local x, z, dx, dz = T.at(-back)
	local side = LR.side(T, LR.ME)
	x -= dz * side
	z += dx * side
	local yaw, st, dt, t, s = math.atan2(dz, dx), CF.new(), 1 / 30, 0, -back
	local L = T.length
	while t < 900 do
		t += dt
		local _, near = T.nearest(x, z)
		if near then
			s += (near - s % L + L / 2) % L - L / 2
		end
		if s >= laps * L then
			return t
		end
		local ahead = s + math.max(18, st.speed * d.look)
		local ax, az, adx, adz = T.at(ahead)
		local lane = LR.laneAt(T, ahead) * d.line
		local want = math.atan2(az + adx * lane - z, ax - adz * lane - x) + d.wob * 0.25 * math.sin(t * 1.7 + math.sin(t * 0.6) * 2)
		local err = (want - yaw + math.pi) % (2 * math.pi) - math.pi
		local throttle = if t < d.react then 0 else 1
		for k = 0, 16 do
			local q = k * 15
			local lim = math.min(line.limit[math.floor((s + q) % L / L * line.n) % line.n + 1], 250) * (0.72 + 0.28 * d.line) * d.corner
			if st.speed ^ 2 > lim * lim + 2 * d.brake * q then
				throttle = if st.speed > lim + 4 then -1 else 0
			end
		end
		st = CF.step(st, dt, throttle, math.clamp(err * 4, -1, 1), d.boost and throttle > 0, tune)
		yaw += st.turn * dt
		x += math.cos(yaw) * st.speed * dt
		z += math.sin(yaw) * st.speed * dt
	end
	return t
end

-- A usual car for each chapter, and a race in the middle of it and its last.
local CARS = { 29, 38, 48, 58, 65, 74, 88 }
for chapter = 0, #CARS - 1 do
	local pi = CARS[chapter + 1]
	local id = LR.trackFor("campaign", chapter, 1)
	local T = LR.track(id)
	local ideal = LR.ideal(T, 2, LR.back(T, LR.ME), pi)
	local first = LR.rivalPace("campaign", { chapter = chapter, race = 0 })
	local last = LR.rivalPace("campaign", { chapter = chapter, race = 4 })
	local out = `chapter {chapter + 1}, PI {pi}, {id}: rival x{string.format("%.2f to %.2f", first, last)}`
	for _, d in DRIVERS do
		local took = drive(id, 2, pi, d) / ideal
		out ..= string.format("   %s x%.2f %s", d.name, took, if took < last then "wins all" elseif took < first then "wins some" else "loses")
	end
	print(out)
end
