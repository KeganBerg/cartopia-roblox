--!strict
-- The Dark Drive (Kegan's approved plan, 2026-12-27): out of Vane's garage in the finished car with its
-- lights off, round Blackgull's yard between seven sweeping searchlights, and through the main gate.
-- The way it goes, its checkpoints and where each light is at any time, in the island's own frame
-- (shared/Blackgull). A light on the car for long enough puts it back at the last checkpoint.
-- server/Prison counts the checkpoints; client/PrisonDrive draws it. Plain arithmetic.

local Run = {}

-- The way round, corner by corner, and the smooth line through it (a point every few studs).
Run.CORNERS = {
	{ -190, 168 }, { -212, 166 }, { -219, 146 }, { -219, 116 }, { -213, 70 }, { -212, -10 }, { -208, -48 }, { -180, -57 }, { -120, -57 }, { -78, -54 }, { -65, -36 }, { -64, 10 }, { -58, 48 }, { -30, 56 }, { 40, 53 }, { 110, 53 }, { 170, 48 }, { 200, 58 }, { 207, 100 }, { 206, 150 }, { 196, 180 }, { 160, 190 }, { 100, 188 }, { 40, 184 }, { 10, 190 }, { 0, 206 }, { 0, 236 },
} :: { { number } }
export type Point = { u: number, v: number, s: number }
Run.LINE = {} :: { Point }
do
	local C = Run.CORNERS
	local s = 0
	local pu, pv = C[1][1], C[1][2]
	for i = 1, #C - 1 do
		local a, b, c, d = C[math.max(1, i - 1)], C[i], C[i + 1], C[math.min(#C, i + 2)]
		local n = math.max(2, math.ceil(math.sqrt((c[1] - b[1]) ^ 2 + (c[2] - b[2]) ^ 2) / 5))
		for k = 0, n - 1 do
			local t = k / n
			local function at(q: number): number
				return 0.5 * (2 * b[q] + (c[q] - a[q]) * t + (2 * a[q] - 5 * b[q] + 4 * c[q] - d[q]) * t * t + (3 * b[q] - a[q] - 3 * c[q] + d[q]) * t * t * t)
			end
			local u, v = at(1), at(2)
			s += math.sqrt((u - pu) ^ 2 + (v - pv) ^ 2)
			pu, pv = u, v
			table.insert(Run.LINE, { u = u, v = v, s = s })
		end
	end
	local e = C[#C]
	s += math.sqrt((e[1] - pu) ^ 2 + (e[2] - pv) ^ 2)
	table.insert(Run.LINE, { u = e[1], v = e[2], s = s })
end
Run.LEN = Run.LINE[#Run.LINE].s

-- Where `s` along it is, and which way it's going there (a character's yaw: they face -z).
function Run.at(s: number): (number, number, number)
	local L = Run.LINE
	for i = 2, #L do
		if L[i].s >= s or i == #L then
			local a, b = L[i - 1], L[i]
			local t = math.clamp((s - a.s) / math.max(0.01, b.s - a.s), 0, 1)
			return a.u + (b.u - a.u) * t, a.v + (b.v - a.v) * t, math.atan2(-(b.u - a.u), -(b.v - a.v))
		end
	end
	return L[1].u, L[1].v, 0
end
-- How far off it (u, v) is, and how far along the nearest point.
function Run.near(u: number, v: number): (number, number)
	local best, s = math.huge, 0
	for _, p in Run.LINE do
		local d = (p.u - u) ^ 2 + (p.v - v) ^ 2
		if d < best then
			best, s = d, p.s
		end
	end
	return math.sqrt(best), s
end

-- The lights: each swings over the way at `s` along it, `reach` to either side, once every `every`
-- seconds; between two of them there's always room to wait in the dark.
export type Beam = { s: number, r: number, reach: number, every: number, phase: number, tower: number }
Run.BEAMS = {
	{ s = 112, r = 14, reach = 32, every = 6.4, phase = 0, tower = 1 },
	{ s = 226, r = 14, reach = 32, every = 5.8, phase = 2, tower = 3 },
	{ s = 326, r = 14, reach = 33, every = 5.6, phase = 1, tower = 3 },
	{ s = 446, r = 14, reach = 33, every = 5.4, phase = 3, tower = 1 },
	{ s = 570, r = 14.5, reach = 33, every = 5.2, phase = 0.6, tower = 2 },
	{ s = 746, r = 14.5, reach = 34, every = 5, phase = 2.4, tower = 4 },
	{ s = 884, r = 14.5, reach = 34, every = 4.8, phase = 1.2, tower = 2 },
} :: { Beam }
function Run.beamAt(i: number, t: number): (number, number)
	local B = Run.BEAMS[i]
	local u, v, yaw = Run.at(B.s)
	-- (Across the way: to its right and back.)
	local k = math.sin((t + B.phase) / B.every * math.pi * 2) * B.reach
	return u + math.cos(yaw) * k, v - math.sin(yaw) * k
end
Run.LIT = 0.35 -- seconds in a light before you're seen (at 0.5 nobody driving straight through ever was)
-- Which light, if any, is on something at (u, v) at time t.
function Run.lit(u: number, v: number, t: number): number?
	for i, B in Run.BEAMS do
		local a, b = Run.beamAt(i, t)
		if (u - a) ^ 2 + (v - b) ^ 2 < (B.r - 1.5) ^ 2 then
			return i
		end
	end
	return nil
end

-- The checkpoints: a dark spot after each light, then the gate.
Run.CHECKS = { 0, 168, 276, 386, 508, 660, 816, 940, 0 } :: { number }
Run.CHECKS[#Run.CHECKS] = Run.LEN - 4
Run.REACH = 30 -- how near one counts

return Run
