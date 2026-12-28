--!strict
-- The Sleeper (shared/Fathom): an anglerfish the size of a ship, asleep in the cavern the switch for
-- the Sea Gate is in. How much noise a car makes, how wide its eyes are, what it can see round the
-- boulders, where everything stands, and what it's built from. client/FathomSleeper runs it. The
-- town's own frame (a east, b south; y over the cavern's floor); plain arithmetic.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Kit = shared("IslandKit")
local F = shared("FathomKit")
local Places = shared("FathomPlaces")

local Sleeper = {}

type Out = { any }
local PI, HALF_PI = math.pi, math.pi / 2
local box, post, rod, hash = Kit.box, Kit.post, Kit.rod, Kit.hash

-- ---- Where it is --------------------------------------------------------------------------------

Sleeper.FLOOR, Sleeper.HIGH = -190, 88 -- the cavern's floor, against the town's, and its roof
Sleeper.A0, Sleeper.A1, Sleeper.B0, Sleeper.B1 = 60, 556, -440, -204
Sleeper.START = { a = 92, b = -300, yaw = -HALF_PI }
Sleeper.SWITCH = { a = 524, b = -326 }
Sleeper.AT = { a = 300, b = -398 } -- the middle of it, its face to the south
Sleeper.VENTS = {
	{ id = "sleeper1", a = 92, b = -300 },
	{ id = "sleeper2", a = 252, b = -234 },
	{ id = "sleeper3", a = 430, b = -254 },
}
-- The boulders to hide behind { a, b, how big round }.
Sleeper.ROCKS = {
	{ 152, -317, 13 },
	{ 210, -284, 13 },
	{ 262, -262, 12 },
	{ 336, -258, 12 },
	{ 398, -282, 13 },
	{ 452, -306, 13 },
	{ 496, -331, 14 },
}
-- Beds of old shells that crunch under a wheel { a, b, r }.
Sleeper.SHELLS = { { 181, -262, 9 }, { 236, -260, 8 }, { 300, -244, 9 }, { 368, -258, 9 }, { 426, -272, 10 }, { 474, -300, 8 } }
-- Its lure, hung out over the shortest way through: a light like the one over a stream of bubbles.
Sleeper.LURE = { a = 300, b = -290, y = 17, r = 17 }
Sleeper.EYES = { { u = -25, y = 52, z = 31 }, { u = 25, y = 52, z = 31 } } -- (z: out in front of its middle)
Sleeper.EYE = 15 -- across

-- The light in there.
Sleeper.LOOK = { ambient = "#8fb4c2", exposure = 0.1, fog = "#0a3441", from = 50, to = 460 }

-- ---- Asleep, stirring, awake --------------------------------------------------------------------

Sleeper.QUIET = 18 -- studs a second it sleeps through
-- Every so often it half wakes by itself: groans, opens its eyes, has a look, goes back to sleep.
Sleeper.EVERY = 16
local GROAN, OPEN, SHUT = 9.6, 11.4, 15 -- (seconds into each turn)
Sleeper.GROAN = GROAN
-- How open its eyes are by themselves, 0 to 1, `t` seconds in.
function Sleeper.stir(t: number): number
	local k = t % Sleeper.EVERY
	if k < GROAN then
		return 0
	elseif k < OPEN then
		local e = (k - GROAN) / (OPEN - GROAN)
		return e * e * (3 - 2 * e)
	elseif k < SHUT then
		return 1
	end
	return 1 - (k - SHUT) / (Sleeper.EVERY - SHUT)
end
-- Whether it's looking.
function Sleeper.looking(t: number): boolean
	local k = t % Sleeper.EVERY
	return k > OPEN - 0.3 and k < SHUT
end
-- Whether there's nothing between it and (a, b).
function Sleeper.seen(a: number, b: number): boolean
	local ea, eb = Sleeper.AT.a, Sleeper.AT.b + Sleeper.EYES[1].z
	local da, db = a - ea, b - eb
	local dd = da * da + db * db
	for _, r in Sleeper.ROCKS do
		local t = ((r[1] - ea) * da + (r[2] - eb) * db) / dd
		if t > 0 and t < 1 and (ea + da * t - r[1]) ^ 2 + (eb + db * t - r[2]) ^ 2 < (r[3] - 1.5) ^ 2 then
			return false
		end
	end
	return true
end
function Sleeper.crunching(a: number, b: number): boolean
	for _, s in Sleeper.SHELLS do
		if (a - s[1]) ^ 2 + (b - s[2]) ^ 2 < s[3] ^ 2 then
			return true
		end
	end
	return false
end
function Sleeper.lured(a: number, b: number): boolean
	local L = Sleeper.LURE
	return (a - L.a) ^ 2 + (b - L.b) ^ 2 < L.r ^ 2
end
-- How near waking it is (0 to 1), dt later, with a car at (a, b) doing `speed`; at 1 it's awake.
function Sleeper.noise(n: number, a: number, b: number, speed: number, t: number, dt: number): number
	local up = 0
	if speed > Sleeper.QUIET + 1 then
		up += 0.12 + (speed - Sleeper.QUIET) / 22 * 0.36
	end
	if speed > 3 and Sleeper.crunching(a, b) then
		up += 0.5
	end
	if Sleeper.looking(t) and Sleeper.seen(a, b) then
		up += if speed > 3 then 0.75 else 0.3
	end
	return math.clamp(n + (if up > 0 then up else -0.2) * dt, 0, 1)
end

-- ---- What it's built from -----------------------------------------------------------------------

local SKIN, SKIN_DARK, SKIN_PALE, GUM = "#4a4560", "#38344b", "#6d6480", "#7a3b52"
local TOOTH = "#e6dfc6"
Sleeper.AMBER = "#ffc04a"

local function curve(out: Out, name: string, pts: { { number } }, d0: number, d1: number, c: string)
	for i = 1, #pts - 1 do
		local w = d0 + (d1 - d0) * (i - 1) / (#pts - 2)
		rod(out, name, pts[i], pts[i + 1], w, c, "SmoothPlastic", { lod = "both" })
		box(out, name, "Ball", pts[i + 1][1], pts[i + 1][2], pts[i + 1][3], w, w, w, c, "SmoothPlastic", { lod = "near" })
	end
end

-- The Sleeper without its eyelids and its lure: its middle at (0, 0), its face to +v.
function Sleeper.body(): Out
	local out: Out = {}
	local function egg(n: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, m: string?)
		return box(out, n, "Egg", u, y, v, w, h, d, c, m or "Slate", { lod = "both" })
	end
	egg("SleeperBody", 0, 38, -8, 88, 72, 92, SKIN)
	egg("SleeperBrow", 0, 55, 10, 74, 34, 52, SKIN)
	egg("SleeperLip", 0, 37, 24, 72, 15, 48, SKIN_PALE)
	egg("SleeperMouth", 0, 27, 24, 66, 24, 46, "#140d18", "SmoothPlastic")
	egg("SleeperGum", 0, 19.4, 25, 67, 9, 47, GUM, "SmoothPlastic")
	egg("SleeperJaw", 0, 10, 24, 76, 24, 54, SKIN_DARK)
	egg("SleeperTongue", 0, 21, 20, 28, 6, 40, "#8f4660", "SmoothPlastic")
	-- (Something solid inside, so nothing drives through it.)
	box(out, "SleeperSolid", "Block", 0, 22, -6, 66, 44, 84, SKIN, "Slate", { lod = "both", solid = true, t = 1 })
	-- Teeth, long and uneven, along both lips.
	for i = 0, 12 do
		local an = -1.25 + i * 2.5 / 12
		local s, c = math.sin(an), math.cos(an)
		local lu, lv = s * 32.5, 25 + c * 22
		local tall = 9 + 7 * hash(i, 3)
		local p = box(out, "SleeperTooth", "Egg", lu, 18.8 + tall * 0.54, lv - 0.4, 3, tall * 1.08, 2.6, TOOTH, "SmoothPlastic", { lod = "both" })
		p.ry, p.rz = an, (hash(i, 5) - 0.5) * 0.24
		if i % 2 == 1 and i < 12 then
			local down = 7 + 5 * hash(i, 9)
			local q = box(out, "SleeperTooth", "Egg", math.sin(an + 0.1) * 31, 37 - down * 0.5, 25 + math.cos(an + 0.1) * 20.4, 2.6, down * 1.25, 2.3, TOOTH, "SmoothPlastic", { lod = "both" })
			q.ry, q.rz = an, (hash(i, 7) - 0.5) * 0.24
		end
	end
	-- Eyes: sockets, then the eye and its slit (the lids are Sleeper.lid).
	for _, e in Sleeper.EYES do
		local R = Sleeper.EYE
		egg("SleeperSocket", e.u, e.y, e.z - 3.4, R + 7, R + 6, R, SKIN_DARK)
		box(out, "SleeperEye", "Ball", e.u, e.y, e.z, R, R, R, Sleeper.AMBER, "SmoothPlastic", { lod = "both", tag = "eye" })
		local p = box(out, "SleeperSlit", "Egg", e.u * 0.98, e.y - 0.6, e.z + R / 2 - 0.9, 2.8, R * 0.66, 2.4, "#0c0a10", "SmoothPlastic", { lod = "both", tag = "eye" })
		p.ry = 0
	end
	-- Fins: a fan each side, a ragged sail along the back, a tail into the dark.
	for s = -1, 1, 2 do
		for k = 0, 6 do
			local an = -0.75 + k * 0.27
			rod(out, "SleeperFinRay", { s * 38, 20, -4 }, { s * (38 + 25 * math.cos(an)), 20 + 25 * math.sin(an), -8 - k }, 1.6, SKIN_PALE, "SmoothPlastic", { lod = "both" })
			if k < 6 then
				local am = an + 0.135
				local p = box(out, "SleeperFinWeb", "Block", s * (38 + 13 * math.cos(am)), 20 + 13 * math.sin(am), -6.5 - k, 21, 5.6, 0.5, SKIN, "SmoothPlastic", { lod = "both", t = 0.12 })
				p.rz = s * am
			end
		end
		-- (Gills, and folds of skin along its flank.)
		-- (On the skin: half in, half out of SleeperBody.)
		local function skin(y: number, v: number): number
			return 44 * math.sqrt(1 - ((y - 38) / 36) ^ 2 - ((v + 8) / 46) ^ 2)
		end
		for k = 0, 3 do
			local v = 10 - k * 5
			rod(out, "SleeperGill", { s * skin(28, v), 28, v }, { s * skin(46, v - 4), 46, v - 4 }, 1.6, "#2a2638", "SmoothPlastic", { lod = "near" })
		end
	end
	for k = 0, 8 do
		local v = -40 + k * 6
		local y = 38 + 36 * math.sqrt(math.max(0, 1 - ((v + 8) / 46) ^ 2))
		rod(out, "SleeperSpine", { 0, y - 2, v }, { (hash(k, 41) - 0.5) * 3, y + 7 + 6 * hash(k, 42), v - 6 }, 1.5, SKIN_PALE, "SmoothPlastic", { lod = "both" })
	end
	-- Warts and spots of light down its brow and jaw.
	for k = 0, 33 do
		local an, up = (hash(k, 51) - 0.5) * 2.6, hash(k, 52)
		local jaw = k % 3 == 0
		local r = if jaw then 0.98 else 1
		local y = if jaw then 4 + 9 * up else 46 + 22 * up
		local cy, ch, cw, cd, cv = if jaw then 10 else 55, if jaw then 12 else 17, if jaw then 38 else 37, if jaw then 27 else 26, if jaw then 24 else 10
		local k2 = math.sqrt(math.max(0.05, 1 - ((y - cy) / ch) ^ 2)) * r
		local d = 1.4 + 2.4 * hash(k, 53)
		local lit = k % 4 == 1
		box(out, if lit then "SleeperGlow" else "SleeperWart", "Ball", math.sin(an) * cw * k2, y, cv + math.cos(an) * cd * k2, d, d, d, if lit then "#4fd8d0" else SKIN_PALE, if lit then "Neon" else "Slate", { lod = if lit then "both" else "near", t = if lit then 0.25 else 0 })
	end
	return out
end
-- An eyelid (upper or lower), its eye's middle at (0, 0, 0): client/FathomSleeper slides it off.
function Sleeper.lid(upper: boolean): Out
	local out: Out = {}
	local R = Sleeper.EYE
	box(out, "SleeperLid", "Egg", 0, if upper then 1.6 else -2.6, 0.5, R + 2.4, if upper then R + 0.4 else R - 2, R + 1.6, if upper then SKIN else SKIN_DARK, "Slate", { lod = "both" })
	if upper then
		for k = -3, 3 do
			rod(out, "SleeperLash", { k * 2, -3.4, R / 2 - 0.2 - math.abs(k) * 0.55 }, { k * 2.3, -5.6, R / 2 + 0.7 - math.abs(k) * 0.5 }, 0.5, SKIN_PALE, "SmoothPlastic", { lod = "near" })
		end
	end
	return out
end
-- How far a lid's slid off its eye, `open` 0 to 1: up (down for the lower), and back.
function Sleeper.lidAt(upper: boolean, open: number): (number, number)
	return (if upper then 8.6 else -5.4) * open, -6.4 * open
end
-- The rod off its brow, and what hangs from the end (its middle at the light).
function Sleeper.rod(): Out
	local out: Out = {}
	local reach = Sleeper.LURE.b - Sleeper.AT.b
	curve(out, "LureRod", { { 0, 68, 22 }, { 0, 82, 38 }, { 0, 88, 58 }, { 0, 82, 80 }, { 0, 66, 96 }, { 0, 44, reach - 1 }, { 0, Sleeper.LURE.y + 5, reach } }, 4.4, 1, SKIN_PALE)
	return out
end
function Sleeper.lure(): Out
	local out: Out = {}
	box(out, "LureLight", "Ball", 0, 0, 0, 7.6, 7.6, 7.6, "#8ff4ff", "Neon", { lod = "both", light = { range = 60, brightness = 1.7, colour = "#7ff0ff" } })
	box(out, "LureCap", "Egg", 0, 3.6, 0, 6, 3, 6, SKIN_PALE, "SmoothPlastic", { lod = "near" })
	for k = 0, 5 do
		local an = k * PI / 3
		rod(out, "LureThread", { math.sin(an) * 2.6, -2, math.cos(an) * 2.6 }, { math.sin(an) * 4, -8 - 2 * hash(k, 61), math.cos(an) * 4 }, 0.36, "#5fd8e4", "Neon", { lod = "near", t = 0.3 })
	end
	return out
end

-- The cavern: floor, walls and roof of rock, boulders, shells, and small lights along the quiet way.
local WALLS = { "#2c3f49", "#34474f", "#263841", "#3b4e56" }
function Sleeper.cavern(): Out
	local out: Out = {}
	local A0, A1, B0, B1, H = Sleeper.A0, Sleeper.A1, Sleeper.B0, Sleeper.B1, Sleeper.HIGH
	local ma, mb, w, d = (A0 + A1) / 2, (B0 + B1) / 2, A1 - A0, B1 - B0
	box(out, "CavernFloor", "Block", ma, -2, mb, w + 40, 4, d + 40, "#3b4d50", "Sand", { lod = "both", solid = true })
	box(out, "CavernRoof", "Block", ma, H + 4, mb, w + 40, 8, d + 40, "#16242c", "Slate", { lod = "both", solid = true })
	for e = -1, 1, 2 do
		box(out, "CavernWall", "Block", ma, H / 2, if e < 0 then B0 - 6 else B1 + 6, w + 40, H, 12, WALLS[1], "Slate", { lod = "both", solid = true })
		box(out, "CavernWall", "Block", if e < 0 then A0 - 6 else A1 + 6, H / 2, mb, 12, H, d + 12, WALLS[3], "Slate", { lod = "both", solid = true })
	end
	-- (Its walls stepped and leaning, no two lumps alike.)
	local n = 0
	local function lump(a: number, b: number, along: boolean)
		n += 1
		for q = 0, 2 do
			local s = 26 + 14 * hash(n, q)
			local p = box(out, "CavernRock", "Block", a + (hash(n, q + 4) - 0.5) * 10, 12 + q * 28 + 8 * hash(n, q + 7), b + (hash(n, q + 10) - 0.5) * 8, if along then s else 14 + 8 * q, 30 + 8 * hash(n, q + 13), if along then 14 + 8 * q else s, WALLS[(n + q) % 4 + 1], "Slate", { lod = "both", solid = q == 0 })
			p.ry, p.rz = (hash(n, q + 16) - 0.5) * 0.4, (hash(n, q + 19) - 0.5) * 0.26
		end
	end
	for a = A0 + 10, A1 - 10, 30 do
		lump(a, B1, true)
		if math.abs(a - Sleeper.AT.a) > 60 then
			lump(a, B0, true)
		end
	end
	for b = B0 + 24, B1 - 20, 30 do
		lump(A0, b, false)
		lump(A1, b, false)
	end
	for k = 0, 33 do
		local a, b = A0 + 20 + (w - 40) * hash(k, 71), B0 + 20 + (d - 40) * hash(k, 72)
		local long = 10 + 24 * hash(k, 73)
		if (a - Sleeper.AT.a) ^ 2 + (b - Sleeper.AT.b) ^ 2 > 100 ^ 2 or b > -260 then
			for q = 0, 2 do
				local s = (5 + 5 * hash(k, 74)) * (1 - q * 0.3)
				box(out, "CavernIcicle", "Block", a, H - long * (q + 0.5) / 3, b, s, long / 3 + 0.4, s, WALLS[k % 4 + 1], "Slate", { lod = if q == 0 then "both" else "near" }).ry = k + q * 0.5
			end
		end
	end
	for i, r in Sleeper.ROCKS do
		-- (Round, so a car slides off it, with a lamp of glowing weed on the side away from the eyes.)
		local s = r[3]
		post(out, "HideRockCore", r[1], 0, r[2], 10, s * 1.7, F.pick(F.ROCKS, i, 80), "Slate", { lod = "both", solid = true, t = 1 })
		for q = 0, 5 do
			local an = q * 2 * PI / 5 + i
			local k = if q == 5 then 0 else s * 0.42
			local h = if q == 5 then 25 else 13 + 7 * hash(i, q + 85)
			local p = box(out, "HideRock", "Egg", r[1] + math.sin(an) * k, h * 0.2, r[2] + math.cos(an) * k, s * (if q == 5 then 1.5 else 1.25), h, s * 1.15, F.pick(F.ROCKS, i, q + 88), "Slate", { lod = "both" })
			p.ry, p.rz = an, (hash(i, q + 91) - 0.5) * 0.5
		end
		F.star(out, r[1] + s * 0.5, 9.4, r[2] + s * 0.4, 1950 + i, 1.4)
		local da, db = r[1] - Sleeper.AT.a, r[2] - Sleeper.AT.b
		local len = math.sqrt(da * da + db * db)
		local ga, gb = r[1] + da / len * (s + 1), r[2] + db / len * (s + 1)
		F.tubes(out, ga, 0, gb, 1900 + i, 1.3)
		box(out, "HideGlow", "Egg", ga, 0.2, gb, 4, 0.6, 4, F.GLOW, "Neon", { lod = "both", t = 0.2, light = { range = 26, brightness = 0.9, colour = F.GLOW } })
	end
	for i, s in Sleeper.SHELLS do
		for k = 0, 21 do
			local an, r = hash(k, i * 5) * 2 * PI, s[3] * math.sqrt(hash(k, i * 5 + 1))
			local z = 1.1 + 1.6 * hash(k, i * 5 + 2)
			local p = box(out, "OldShell", "Egg", s[1] + math.sin(an) * r, 0.16, s[2] + math.cos(an) * r, z * 1.5, 0.7, z, if k % 3 == 0 then "#e9d7c0" elseif k % 3 == 1 then "#f1eadb" else "#d9b9a8", "SmoothPlastic", { lod = "both" })
			p.ry = an * 3
		end
	end
	return out
end
-- The landing by the way in, and the switch for the Sea Gate, its lever apart.
function Sleeper.landing(): Out
	local out: Out = {}
	F.vent(out, 0, 0, 0)
	F.lantern(out, -14, 0, 14, 0, true)
	for s = -1, 1, 2 do
		post(out, "LandingPost", 20, 0, 24 + s * 6, 12.6, 0.6, F.VERDIGRIS, "Metal", { lod = "both", solid = true })
	end
	Places.board(out, 19.6, 10.4, 24, 14, 3, "KEEP QUIET", HALF_PI)
	Places.board(out, 19.6, 6.9, 24, 14, 2.4, "HIDE IF IT LOOKS", HALF_PI, "#1f5a63")
	return out
end
function Sleeper.switch(): Out
	local out: Out = {}
	post(out, "SwitchStep", 0, 0, 0, 0.8, 12, "#33474e", "Slate", { lod = "both", solid = true })
	box(out, "SwitchPlinth", "Block", 0, 2.6, 0, 5, 3.8, 4, "#8b9ea0", "Limestone", { lod = "both", solid = true })
	box(out, "SwitchCase", "Block", 0, 5.6, 0, 4.4, 2.4, 3.4, F.BRASS, "Metal", { lod = "both" })
	box(out, "SwitchSlot", "Block", 0, 6.86, 0, 0.8, 0.16, 2.6, "#102a30", "SmoothPlastic", { lod = "near" })
	for s = -1, 1, 2 do
		box(out, "SwitchBand", "Block", s * 1.9, 5.6, 0, 0.5, 2.7, 3.7, F.BRASS_DARK, "Metal", { lod = "near" })
		rod(out, "SwitchPipe", { s * 2.2, 5, 1 }, { s * 5, 5, 1 }, 0.8, F.VERDIGRIS, "Metal", { lod = "near" })
		rod(out, "SwitchPipe", { s * 5, 5, 1 }, { s * 5, 0, 1 }, 0.8, F.VERDIGRIS, "Metal", { lod = "near" })
		post(out, "SwitchPost", s * 6.4, 0, 2.6, 17, 0.7, F.VERDIGRIS, "Metal", { lod = "both", solid = true })
		box(out, "SwitchLamp", "Ball", s * 6.4, 17.8, 2.6, 1.8, 1.8, 1.8, F.WARM, "Neon", { lod = "both", light = { range = 34, brightness = 1.2, colour = F.WARM } })
	end
	Places.board(out, 0, 14.6, 2.2, 12.4, 3.4, "SEA GATE", 0)
	return out
end
-- The lever, its pivot at (0, 0, 0), standing up.
function Sleeper.lever(): Out
	local out: Out = {}
	rod(out, "SwitchLever", { 0, 0, 0 }, { 0, 4, 0 }, 0.5, "#c9d6d2", "Metal", { lod = "both" })
	box(out, "SwitchKnob", "Ball", 0, 4.3, 0, 1.4, 1.4, 1.4, "#e5654b", "SmoothPlastic", { lod = "both" })
	return out
end
-- The bars across the cave until all four gears are in, in the cave's own frame.
function Sleeper.grille(): Out
	local out: Out = {}
	for i = -4, 4 do
		post(out, "CaveBar", i * 4, -1, 4, 25 - math.abs(i) * 1.4, 0.9, F.VERDIGRIS, "Metal", { lod = "both", solid = true })
	end
	for _, y in { 4, 13 } do
		box(out, "CaveRail", "Block", 0, y, 4, 35, 1, 1.2, F.BRASS, "Metal", { lod = "both", solid = true })
	end
	return out
end
-- (And a lamp on it for each gear.)
function Sleeper.lampAt(i: number): (number, number, number)
	return (i - 2.5) * 5, 13, 3.1
end

return Sleeper
