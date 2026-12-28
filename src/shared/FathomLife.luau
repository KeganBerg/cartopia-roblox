--!strict
-- What swims in Fathom (shared/Fathom): small fish in shoals, jellyfish, two great rays over the
-- square and an old turtle on the promenade; what each is made of, and where each is at any moment,
-- so everyone down there sees the same ones. client/FathomLife draws them. Plain arithmetic.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Fathom = shared("Fathom")
local Kit = shared("IslandKit")

local Life = {}

type Piece = { [string]: any }
type Out = { Piece }
local box, rod, hash = Kit.box, Kit.rod, Kit.hash
local PI, HALF_PI = math.pi, math.pi / 2
local TAU = PI * 2

-- (Every creature faces -v in its own frame. bend: a piece that sways or flaps, how far; about: the
-- point it swings from.)

-- A shoal's way round: about (a, b) at y, ra by rb, a lap in `lap` seconds.
export type Shoal = { a: number, b: number, y: number, ra: number, rb: number, lap: number, n: number, c: string, fin: string, size: number, glow: boolean? }
Life.SHOALS = {
	{ a = 0, b = 0, y = 17, ra = 46, rb = 40, lap = 46, n = 12, c = "#ff9f43", fin = "#fff3e0", size = 1.5 },
	{ a = 0, b = -200, y = 16, ra = 9, rb = 120, lap = 74, n = 12, c = "#54c7ec", fin = "#f7e04b", size = 1.3 },
	{ a = -355, b = 0, y = 26, ra = 50, rb = 60, lap = 52, n = 12, c = "#f7d154", fin = "#3f7fc0", size = 1.6 },
	{ a = -760, b = 34, y = 38, ra = 90, rb = 14, lap = 60, n = 10, c = "#1fb2d6", fin = "#6fdcf2", size = 1.4, glow = true },
	{ a = 60, b = 176, y = 15, ra = 120, rb = 12, lap = 66, n = 12, c = "#ff86c2", fin = "#fff0f7", size = 1.4 },
	{ a = 430, b = 110, y = 19, ra = 60, rb = 34, lap = 54, n = 10, c = "#9b7bff", fin = "#ffd27a", size = 1.5 },
	{ a = 330, b = 0, y = 13, ra = 200, rb = 20, lap = 90, n = 12, c = "#3fd0c0", fin = "#e9fff8", size = 1.3 },
	{ a = 320, b = 345, y = 14, ra = 160, rb = 46, lap = 96, n = 10, c = "#f0a81c", fin = "#ffd56a", size = 1.4, glow = true },
	{ a = -590, b = 0, y = 82, ra = 74, rb = 74, lap = 58, n = 12, c = "#e9f4f6", fin = "#8fb8c8", size = 1.8 },
} :: { Shoal }

export type Place = { a: number, y: number, b: number, yaw: number, roll: number }
local function lap(s: Shoal, t: number): (number, number)
	local an = t / s.lap * TAU
	return s.a + math.cos(an) * s.ra, s.b + math.sin(an) * s.rb
end
-- Where the i-th fish of shoal k is at t.
function Life.fishAt(k: number, i: number, t: number): Place
	local s = Life.SHOALS[k]
	local behind = (i - 1) * 0.011 * s.lap + hash(k, i) * 0.012 * s.lap
	local u = t - behind + k * 11
	local a, b = lap(s, u)
	local a2, b2 = lap(s, u + 0.2)
	local da, db = a2 - a, b2 - b
	local l = math.max(1e-6, math.sqrt(da * da + db * db))
	local side = (hash(k, i + 20) - 0.5) * 6 + math.sin(u * 0.9 + i) * 0.8
	return {
		a = a - db / l * side,
		b = b + da / l * side,
		y = s.y + (hash(k, i + 40) - 0.5) * 5 + math.sin(u * 0.7 + i * 1.7) * 0.9,
		yaw = math.atan2(-da, -db),
		roll = 0,
	}
end

function Life.fish(k: number): Out
	local s = Life.SHOALS[k]
	local out: Out = {}
	local q = s.size
	local m = if s.glow then "Neon" else "SmoothPlastic"
	box(out, "FishBody", "Egg", 0, 0, 0, 0.62 * q, 1.15 * q, 2.3 * q, s.c, m, { lod = "both" })
	box(out, "FishBand", "Egg", 0, 0, -0.2 * q, 0.66 * q, 1.12 * q, 0.42 * q, s.fin, m, { lod = "near" })
	for e = -1, 1, 2 do
		-- (A forked tail: two lobes; and a fin on its back and its belly.)
		local tail = box(out, "FishTail", "Egg", 0, e * 0.34 * q, 1.42 * q, 0.14 * q, 0.42 * q, 1.05 * q, s.fin, m, { lod = "both", tag = "tail" })
		tail.rx = -e * 0.7
		local fin = box(out, "FishFin", "Egg", 0, e * 0.56 * q, 0.25 * q, 0.12 * q, 0.42 * q, 0.95 * q, s.fin, m, { lod = "near" })
		fin.rx = -e * 0.3
	end
	for e = -1, 1, 2 do
		box(out, "FishEye", "Ball", e * 0.24 * q, 0.16 * q, -0.78 * q, 0.2 * q, 0.2 * q, 0.2 * q, "#14181b", "SmoothPlastic", { lod = "near" })
	end
	return out
end

-- Jellyfish, drifting up and down where they hang.
Life.JELLIES = {
	{ a = -330, b = 38, y = 24, c = "#ff9fd6" },
	{ a = -380, b = -46, y = 14, c = "#9fd8ff" },
	{ a = 34, b = -300, y = 34, c = "#c9a7ff" },
	{ a = -40, b = -150, y = 38, c = "#ff9fd6" },
	{ a = 120, b = 44, y = 22, c = "#9ffbe6" },
	{ a = 250, b = -40, y = 26, c = "#c9a7ff" },
	{ a = 470, b = 44, y = 24, c = "#9fd8ff" },
	{ a = 160, b = 300, y = 26, c = "#ff9fd6" },
	{ a = 420, b = 330, y = 30, c = "#9ffbe6" },
	{ a = -700, b = -44, y = 40, c = "#c9a7ff" },
}
function Life.jellyAt(k: number, t: number): (Place, number)
	local j = Life.JELLIES[k]
	local u = t * 0.35 + k * 1.9
	local beat = math.sin(t * 1.5 + k * 2.1)
	return { a = j.a + math.sin(u * 0.4) * 6, b = j.b + math.cos(u * 0.3) * 6, y = j.y + math.sin(u) * 5, yaw = u * 0.2, roll = math.sin(u * 0.7) * 0.12 }, beat
end
function Life.jelly(k: number): Out
	local out: Out = {}
	local c = Life.JELLIES[k].c
	box(out, "JellyBell", "Egg", 0, 0, 0, 6.4, 5, 6.4, c, "SmoothPlastic", { lod = "both", t = 0.45, tag = "bell" })
	box(out, "JellyHeart", "Egg", 0, 0.3, 0, 3.2, 2.6, 3.2, c, "Neon", { lod = "both", t = 0.15, light = { range = 18, brightness = 0.8, colour = c } })
	for i = 0, 5 do
		local an = i * TAU / 6
		local u, v = math.sin(an), math.cos(an)
		rod(out, "JellyArm", { u * 2, -1.6, v * 2 }, { u * 2.4, -5 - (i % 2), v * 2.4 }, 0.36, c, "SmoothPlastic", { lod = "both", t = 0.35 })
		rod(out, "JellyArm", { u * 2.4, -5 - (i % 2), v * 2.4 }, { u * 1.7, -8.4 - (i % 3), v * 1.7 }, 0.22, c, "SmoothPlastic", { lod = "near", t = 0.45 })
	end
	return out
end

-- The rays, one behind the other high over the square and the street, wings beating slowly.
Life.RAYS = 2
function Life.rayAt(k: number, t: number): (Place, number)
	local an = t / 70 * TAU + k * PI * 0.9
	local ra, rb = 150 + k * 30, 120
	local a, b = math.cos(an) * ra, -60 + math.sin(an) * rb
	local da, db = -math.sin(an) * ra, math.cos(an) * rb
	return { a = a, b = b, y = 58 + k * 13 + math.sin(t * 0.25 + k) * 6, yaw = math.atan2(-da, -db), roll = 0.16 }, math.sin(t * 1.25 + k * 1.3)
end
-- Its middle; and one wing, from the shoulder out along +u (e = 1) or -u.
function Life.rayBody(): Out
	local out: Out = {}
	box(out, "RayBody", "Egg", 0, 0, 0.4, 6.4, 2.5, 15, "#2f4a63", "SmoothPlastic", { lod = "both" })
	box(out, "RayBelly", "Egg", 0, -0.42, 0.2, 5.6, 2, 13.4, "#dfe9ec", "SmoothPlastic", { lod = "both" })
	for e = -1, 1, 2 do
		rod(out, "RayHorn", { e * 1.7, -0.1, -5.6 }, { e * 1.5, -0.5, -8.6 }, 0.7, "#2f4a63", "SmoothPlastic", { lod = "both" })
		box(out, "RayEye", "Ball", e * 2.2, 0.4, -4.6, 0.6, 0.6, 0.6, "#0e1418", "SmoothPlastic", { lod = "near" })
	end
	rod(out, "RayTail", { 0, 0, 7 }, { 0, 0.4, 20 }, 0.4, "#24394d", "SmoothPlastic", { lod = "both" })
	return out
end
-- A flat triangle lying at height y: its square corner at (u, v), its sides lu and lv long from there.
local function flat(out: Out, n: string, u: number, y: number, v: number, lu: number, lv: number, thick: number, c: string, lod: string)
	local p = box(out, n, "Wedge", u + lu / 2, y, v + lv / 2, thick, math.abs(lu), math.abs(lv), c, "SmoothPlastic", { lod = lod })
	local s = if lu > 0 then 1 else -1
	p.ry, p.rz = if lv > 0 then PI else 0, if lv > 0 then s * HALF_PI else -s * HALF_PI
end
function Life.rayWing(e: number, outer: boolean): Out
	local out: Out = {}
	-- (Swept back to a point: dark over, pale under.)
	for k = 0, 1 do
		local y, c, thick = -0.42 * k, if k == 0 then "#2f4a63" else "#dfe9ec", if k == 0 then 0.7 else 0.4
		local lod = if k == 0 then "both" else "near"
		if outer then
			flat(out, "RayTip", 0, y, 4.4, e * 7.6, -5.6 + k * 0.7, thick, c, lod)
		else
			box(out, "RayWing", "Block", e * 3.1, y, 1.6 + k * 0.3, 6.6, thick, 5.6 - k * 0.7, c, "SmoothPlastic", { lod = lod })
			flat(out, "RayWing", e * -0.2, y, -1.2 + k * 0.6, e * 6.6, -5, thick, c, lod)
		end
	end
	return out
end
Life.WING, Life.TIP = 2, 6.3 -- a wing's shoulder and its elbow, out from the middle

-- The turtle, up and down the promenade.
function Life.turtleAt(t: number): (Place, number)
	local an = t / 88 * TAU
	local P = Fathom.PROM
	local mid, half = (P.a0 + P.a1) / 2, (P.a1 - P.a0) / 2 - 20
	local a, b = mid + math.cos(an) * half, P.b - 24 + math.sin(an) * 9
	return { a = a, b = b, y = 13 + math.sin(t * 0.3) * 3, yaw = math.atan2(math.sin(an) * half, -math.cos(an) * 9), roll = math.sin(t * 0.3) * 0.08 }, math.sin(t * 1.6)
end
function Life.turtle(): Out
	local out: Out = {}
	box(out, "TurtleShell", "Egg", 0, 0.5, 0, 6.4, 3.4, 8, "#5d7a3e", "SmoothPlastic", { lod = "both" })
	box(out, "TurtleBelly", "Egg", 0, 0, 0, 5.8, 2, 7.4, "#e6d79a", "SmoothPlastic", { lod = "both" })
	for i = 0, 6 do
		local an = i * TAU / 6
		local r = if i == 6 then 0 else 1.9
		box(out, "ShellPlate", "Egg", math.sin(an) * r, 1.74 - r * 0.16, math.cos(an) * r * 1.2, 1.7, 0.9, 2, if i % 2 == 0 then "#a9bd62" else "#8fa552", "SmoothPlastic", { lod = "near" })
	end
	box(out, "TurtleHead", "Egg", 0, 0.5, -5, 1.9, 1.8, 2.6, "#8aa35a", "SmoothPlastic", { lod = "both" })
	for e = -1, 1, 2 do
		box(out, "TurtleEye", "Ball", e * 0.74, 0.8, -5.6, 0.42, 0.42, 0.42, "#101416", "SmoothPlastic", { lod = "near" })
		local back = box(out, "TurtleFoot", "Egg", e * 2.6, 0, 3.8, 1.6, 0.5, 2.6, "#8aa35a", "SmoothPlastic", { lod = "both" })
		back.ry = e * 0.6
	end
	return out
end
-- A front flipper, from the shoulder out along e.
function Life.flipper(e: number): Out
	local out: Out = {}
	local p = box(out, "TurtleFlipper", "Egg", e * 2.6, 0, 0.7, 5.6, 0.6, 1.9, "#8aa35a", "SmoothPlastic", { lod = "both" })
	p.ry = -e * 0.5
	return out
end

-- Shafts of light from the water's top: (a, b), how wide, how far they lean.
Life.SHAFTS = {}
for i = 0, 13 do
	local a = -640 + i * 96 + (hash(i, 1) - 0.5) * 50
	local b = (hash(i, 2) - 0.5) * 420
	table.insert(Life.SHAFTS, { a = a, b = b, w = 12 + 16 * hash(i, 3), lean = 0.1 + 0.14 * hash(i, 4), yaw = hash(i, 5) * 0.6 })
end

-- The big wheel and the carousel: how far round, at t.
function Life.wheel(t: number): number
	return (t * 0.07) % TAU
end
function Life.carousel(t: number): number
	return (t * 0.22) % TAU
end
Life.HALF_PI = HALF_PI

return Life
