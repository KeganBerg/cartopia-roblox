--!strict
-- A car going into lava (client/CarMelt draws it): the hit worked out from its weight and speed, how its
-- steel folds and sags (shared/MeltMoves, baked in Blender), and how each part of it heats from paint to soot
-- to glowing metal. Plain arithmetic, for the tests and previews. Its own frame: x across, y up from under
-- its wheels, z toward its front; in studs.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Moves = shared("MeltMoves")

local Melt = {}

Melt.TIME = 8.2 -- seconds from the hit till it's gone under
local M = 0.28 -- metres in a stud
local LAVA = 2600 -- kilograms in a cubic metre of it: a car floats till it melts
local SOFT = 1.5 -- seconds before the steel starts to sag
local SAG = 5.9

-- ---- The hit ------------------------------------------------------------------------------------------------

-- A car's weight from its size (studs): about 100 kilos to a cubic metre of it.
function Melt.weight(x: number, y: number, z: number): number
	return math.clamp(x * y * z * M * M * M * 100, 450, 9000)
end

export type Hit = { way: { { number } }, crush: number, big: number, weight: number, long: number, wide: number }

-- Nose down into it at `ahead` studs a second and falling at `down`: how it ploughs on, rocks back and settles
-- (ahead, up and pitch, 60 a second), how far its nose folds in (studs) and how big a splash (1: a quick one).
function Melt.hit(weight: number, wide: number, long: number, ahead: number, down: number): Hit
	local w, l = wide * M, long * M
	local area, inertia = w * l, weight * l * l / 12
	local dt = 1 / 480
	local p, turn = 0.3, 0
	local y, z = l / 2 * math.sin(p) * 0.9, 0
	local vz, vy = ahead * M, -down * M
	local way = {}
	for n = 0, 480 * 5 do
		local fy, fz, moment = -weight * 9.81, 0, 0
		for _, k in { 0.5, -0.5 } do
			local deep = math.clamp(-(y - k * l * math.sin(p) * 0.9), 0, 1.2)
			local hv = vy - k * l * turn * 0.9 * math.cos(p)
			if deep > 0 then
				local a = area / 2
				local f = LAVA * 9.81 * a * deep - hv * a * 2900 * math.min(1, deep / 0.15) - 0.5 * LAVA * 0.32 * a * math.min(1, deep / 0.25) * hv * math.abs(hv)
				f = if hv < 0 then math.max(f, 0) else math.max(0, f * 0.6)
				fy += f
				moment -= k * l * 0.9 * f * math.cos(p)
				fz -= 0.5 * LAVA * 0.8 * w * deep * vz * math.abs(vz) + 700 * a * vz
			end
		end
		vy += fy / weight * dt
		vz += fz / weight * dt
		turn += (moment / inertia - turn * 2.2) * dt
		y += vy * dt
		z += vz * dt
		p += turn * dt
		if n % 8 == 0 then
			table.insert(way, { z / M, y / M, p })
		end
	end
	local v = math.sqrt((ahead * math.cos(0.3)) ^ 2 + (down * math.sin(0.3)) ^ 2) * M
	local energy = 0.5 * weight * (ahead * ahead + down * down) * M * M
	return { way = way, crush = math.min(long * 0.17, 0.5 * weight * v * v / 125000 / M), big = math.clamp(math.sqrt(energy / 110000), 0.25, 1.9), weight = weight, long = long, wide = wide }
end

local function smooth(a: number, b: number, x: number): number
	local k = math.clamp((x - a) / (b - a), 0, 1)
	return k * k * (3 - 2 * k)
end
Melt.smooth = smooth

-- Where it is t seconds after the hit: ahead, up and pitch (nose down positive), sinking as it goes soft.
function Melt.at(h: Hit, t: number): (number, number, number)
	local i = math.clamp(t * 60, 0, #h.way - 1.01)
	local a = math.floor(i)
	local k = i - a
	local p, q = h.way[a + 1], h.way[a + 2]
	local heavy = math.sqrt(h.weight / 1900)
	return p[1] + (q[1] - p[1]) * k, p[2] + (q[2] - p[2]) * k - 0.5 * heavy * smooth(1, 4, t) - 5.8 * smooth(5.2, Melt.TIME, t), p[3] + (q[3] - p[3]) * k + 0.1 * smooth(2, 6, t)
end

-- ---- The steel --------------------------------------------------------------------------------------------------

local NX, NZ, NY = #Moves.across, #Moves.along, #Moves.up
local STEP = NX * NZ * NY * 3
local moves: { number }? = nil
local function grid(): { number }
	if not moves then
		local out = table.create(Moves.frames * STEP)
		local s: string = Moves.moves
		local function digit(i: number): number
			local c = string.byte(s, i)
			return if c > 92 then c - 36 else c - 35
		end
		for i = 1, #s, 2 do
			table.insert(out, (digit(i) * 91 + digit(i + 1) - 4000) / 1000)
		end
		moves = out
	end
	return moves :: any
end

-- One point of a car (x, y, z at rest) against the grid: which corners move it and by how much.
export type Held = { x: number, y: number, z: number, at: { number }, by: { number } }
local function cell(list: { number }, v: number): (number, number)
	for i = 1, #list - 1 do
		if v <= list[i + 1] or i == #list - 1 then
			return i - 1, math.clamp((v - list[i]) / (list[i + 1] - list[i]), 0, 1)
		end
	end
	return 0, 0
end
function Melt.hold(x: number, y: number, z: number, wide: number, tall: number, long: number): Held
	local i, a = cell(Moves.across, x / (wide / 2) * 0.97)
	local j, b = cell(Moves.along, z / (long / 2) * 0.97)
	local k, c = cell(Moves.up, y / tall)
	local at, by = {}, {}
	for n = 0, 7 do
		local dx, dz, dy = n % 2, n // 2 % 2, n // 4
		local w = (if dx == 1 then a else 1 - a) * (if dz == 1 then b else 1 - b) * (if dy == 1 then c else 1 - c)
		if w > 0.02 then
			table.insert(at, (((i + dx) * NZ + j + dz) * NY + k + dy) * 3)
			table.insert(by, w)
		end
	end
	return { x = x, y = y, z = z, at = at, by = by }
end

local function saw(x: number): number
	return math.abs(x % 2 - 1) * 2 - 1
end

-- The sag's whole grid t seconds on, in studs, for a car this size (one table for all its points).
local now: { number } = table.create(STEP, 0)
function Melt.sag(t: number, wide: number, tall: number, long: number): { number }
	local g = grid()
	local f = math.clamp((t - SOFT) / SAG, 0, 1) * (Moves.frames - 1)
	local a = math.min(math.floor(f), Moves.frames - 2)
	local k = f - a
	a *= STEP
	local sx, sz = wide / 2, long / 2
	for i = 1, STEP, 3 do
		local p, q = a + i, a + STEP + i
		now[i] = (g[p] + (g[q] - g[p]) * k) * sx
		now[i + 1] = (g[p + 1] + (g[q + 1] - g[p + 1]) * k) * sz
		now[i + 2] = (g[p + 2] + (g[q + 2] - g[p + 2]) * k) * tall
	end
	return now
end

-- Where a point of it is: folded in at the nose by `crush` studs (all at once as it hits), and sagged.
function Melt.move(h: Held, sag: { number }, crush: number, wide: number, tall: number, long: number): (number, number, number)
	local X, Y, Z = h.x, h.y, h.z
	local x, y, z = X, Y, Z
	local by = h.by
	for n, i in h.at do
		local w = by[n]
		x += sag[i + 1] * w
		z += sag[i + 2] * w
		y += sag[i + 3] * w
	end
	local nose = math.clamp((Z - long * 0.17) / (long * 0.33), 0, 1)
	if nose > 0 and crush > 0 then
		local c = crush * nose * (1.15 - 0.4 * math.min(1, Y / (tall * 0.8)))
		z -= c * (1 + 0.18 * saw(X * 0.9 + Y * 0.5 + 1))
		if Y > tall * 0.42 then
			local fold = saw((Z + X * 0.22 * math.sign(X + 0.01)) * 0.62 + 0.3) * 0.5 + 0.5
			y += c * 0.55 * fold * (1 - nose * 0.75) * (1 - math.abs(X) / wide)
		else
			y += c * 0.14
		end
		x += c * 0.16 * saw(Z * 0.8 + Y * 0.9) * (if math.abs(X) > wide * 0.3 then math.sign(X) * 1.3 else 0.4)
	end
	return x, y, z
end
function Melt.crush(h: Hit, t: number): number
	return if t <= 0 then 0 else h.crush * (1 - math.exp(-t * 16))
end

-- ---- The heat -----------------------------------------------------------------------------------------------------

-- How hot a point `up` (0 to 1) of the way up the car is, t seconds on: under 0 it's still paint, about 0 the
-- paint burns, then bare dark steel, glowing from 1 and near white hot by 4. n: -1 to 1, its own unevenness.
function Melt.heat(t: number, up: number, n: number): number
	local k = math.clamp((t - 0.12) / 5.4, 0, 1) ^ 0.72 * 1.1
	return k * 6.6 - up * 5 - 1.15 + n * 1.1
end
-- And what colour that makes paint r, g, b (0 to 1 each).
function Melt.colour(heat: number, r: number, g: number, b: number): (number, number, number)
	local burnt = smooth(-1.5, -0.1, heat)
	if burnt > 0 then
		local grey = (r + g + b) / 3
		local k = burnt * 0.85
		r, g, b = (r + (grey * 0.62 - r) * k) * (1 - 0.4 * burnt), (g + (grey * 0.5 - g) * k) * (1 - 0.4 * burnt), (b + (grey * 0.42 - b) * k) * (1 - 0.4 * burnt)
		local soot = smooth(-0.35, 0.25, heat)
		r, g, b = r + (0.1 - r) * soot, g + (0.085 - g) * soot, b + (0.08 - b) * soot
		-- (Steel as it heats: a dull red, cherry, orange, then yellow.)
		local T = math.clamp((heat - 0.5) * 0.27, 0, 1)
		r = math.min(1, r + 1.1 * T ^ 0.9)
		g = math.min(1, g + 0.62 * T ^ 1.9)
		b = math.min(1, b + 0.2 * T ^ 4)
	end
	return r, g, b
end

return Melt
