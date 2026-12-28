--!strict
-- Lantern Street (shared/Fathom): three shoals of glowing fish hide in its alleys, a colour and a
-- shape each, and three great lamps stand dark round the turning circle at its top. A shoal follows
-- a slow car's lights; led to the lamp with its shape, it swims in and lights it for good. A moray
-- eel swims down the street and home over the rooftops: a shoal it meets in the open scatters.
-- client/FathomStreet runs it. Town frame (a east, b south, y over the roads); plain arithmetic.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Fathom = shared("Fathom")
local F = shared("FathomKit")
local Kit = shared("IslandKit")
local Places = shared("FathomPlaces")

local Street = {}

type Out = { { [string]: any } }
local PI, HALF_PI = math.pi, math.pi / 2
local box, rod, post, hash = Kit.box, Kit.rod, Kit.post, Kit.hash

-- ---- The shoals and their lamps -----------------------------------------------------------------

-- Each shoal's colour and shape, and its lamp's place round the turning circle.
export type Kind = { id: string, shape: string, c: string, pale: string, a: number, b: number }
local C = Fathom.CIRCLE
local OUT = 41
local function round(an: number): (number, number)
	return C.a + math.sin(an) * OUT, C.b - math.cos(an) * OUT
end
local a1, b1 = round(-HALF_PI)
local a2, b2 = round(-PI / 6)
local a3, b3 = round(PI / 6)
Street.KINDS = {
	{ id = "teal", shape = "round", c = "#3fe0cf", pale = "#d6fff8", a = a1, b = b1 },
	{ id = "pink", shape = "star", c = "#ff7fc4", pale = "#ffe3f3", a = a2, b = b2 },
	{ id = "gold", shape = "diamond", c = "#ffc23d", pale = "#fff1c4", a = a3, b = b3 },
} :: { Kind }
Street.N = 9 -- fish in a shoal
Street.LAMP_Y = 17 -- the middle of a lamp's glass

-- The alleys they can hide in, a stud or two from the back.
Street.HOLES = {}
for _, b in { -153, -267 } do
	for s = -1, 1, 2 do
		table.insert(Street.HOLES, { a = s * 40, b = b })
	end
end
-- Which alley each of a player's shoals hides in (their own order; one alley's always empty).
function Street.holes(userId: number): { number }
	local left, out = { 1, 2, 3, 4 }, {}
	for k = 1, 3 do
		out[k] = table.remove(left, 1 + math.floor(hash(userId % 99991, k * 7) * #left) % #left) :: number
	end
	return out
end

Street.SLOW = 22 -- a car's top speed with a shoal behind it (boosting is still faster, and loses them)
Street.SPOOK = 29 -- anything over this near a shoal scatters it
Street.CATCH = 21 -- how near a slow car has to come
Street.TRAIL = 11 -- how far behind the car they swim
Street.LIGHT = 32 -- how near its lamp a shoal goes in from
Street.SHY = 2.5 -- seconds before they come out again

-- ---- The eel -------------------------------------------------------------------------------------

-- Its way round: down the middle of the street, up at the square's end, home over the roofs.
local LOW, HIGH = 7, 47
local TOP, FOOT = -345, -92
local LONG, TURN = FOOT - TOP, PI * (HIGH - LOW) / 2
Street.LAP = 2 * LONG + 2 * TURN
Street.EEL = 24 -- studs a second, and a little more for each lamp that's lit
function Street.eelSpeed(lit: number): number
	return Street.EEL * (1 + 0.12 * lit)
end
export type At = { a: number, y: number, b: number }
-- Where the eel is `s` studs round.
function Street.eelAt(s: number): At
	s = s % Street.LAP
	local r, mid = (HIGH - LOW) / 2, (HIGH + LOW) / 2
	local sway = 3 * math.sin(s * 2 * PI * 9 / Street.LAP)
	if s < LONG then
		return { a = sway, y = LOW, b = TOP + s }
	elseif s < LONG + TURN then
		local an = (s - LONG) / r
		return { a = sway, y = mid - math.cos(an) * r, b = FOOT + math.sin(an) * r }
	elseif s < 2 * LONG + TURN then
		return { a = sway, y = HIGH, b = FOOT - (s - LONG - TURN) }
	end
	local an = (s - 2 * LONG - TURN) / r
	return { a = sway, y = mid + math.cos(an) * r, b = TOP - math.sin(an) * r }
end
Street.BITE = 25 -- how near in the open it scatters a shoal
-- Whether the eel, `s` round, scatters a shoal at (a, b): not from over the roofs, and not in an alley.
function Street.scares(s: number, a: number, b: number): boolean
	local e = Street.eelAt(s)
	return e.y < 20 and math.abs(a) < 21 and (a - e.a) ^ 2 + (b - e.b) ^ 2 < Street.BITE ^ 2
end

-- ---- The chase, a step at a time -----------------------------------------------------------------

-- One player's street: `lit` the lamps they've lit already ({ [k]: true }).
export type Shoal = { at: At, mode: string, wait: number, hole: { a: number, b: number }, wide: number }
export type Run = { shoals: { Shoal }, eel: number, lit: { [number]: boolean }, led: number? }
local REST = 4.5 -- how high they swim
function Street.run(userId: number, lit: { [number]: boolean }): Run
	local shoals = {}
	for k, h in Street.holes(userId) do
		local hole = Street.HOLES[h]
		local q = Street.KINDS[k]
		shoals[k] = if lit[k]
			then { at = { a = q.a, y = Street.LAMP_Y, b = q.b }, mode = "lit", wait = 0, hole = hole, wide = 0.42 }
			else { at = { a = hole.a, y = REST, b = hole.b }, mode = "home", wait = 0, hole = hole, wide = 1 }
	end
	return { shoals = shoals, eel = 0, lit = lit, led = nil }
end
local function count(lit: { [number]: boolean }): number
	local n = 0
	for k = 1, 3 do
		n += if lit[k] then 1 else 0
	end
	return n
end
Street.count = count
local function toward(at: At, a: number, y: number, b: number, far: number): boolean
	local da, dy, db = a - at.a, y - at.y, b - at.b
	local d = math.sqrt(da * da + dy * dy + db * db)
	if d <= far then
		at.a, at.y, at.b = a, y, b
		return true
	end
	at.a += da / d * far
	at.y += dy / d * far
	at.b += db / d * far
	return false
end
-- A car (or nobody: nil) at (a, b), its nose along (fa, fb), doing `speed`. What happened: "follow",
-- "spooked" (too fast), "eel", "lit" with which shoal.
export type Car = { a: number, b: number, fa: number, fb: number, speed: number }
function Street.step(run: Run, dt: number, car: Car?): (string?, number?)
	local eel = run.eel + Street.eelSpeed(count(run.lit)) * dt
	run.eel = eel % Street.LAP
	local what: string?, which: number? = nil, nil
	for k, s in run.shoals do
		local q = Street.KINDS[k]
		if s.mode == "home" then
			toward(s.at, s.hole.a, REST, s.hole.b, 30 * dt)
			s.wide += (1 - s.wide) * math.min(1, dt * 2)
			s.wait = math.max(0, s.wait - dt)
			if car and s.wait == 0 and (car.a - s.at.a) ^ 2 + (car.b - s.at.b) ^ 2 < Street.CATCH ^ 2 then
				if car.speed > Street.SPOOK then
					s.wait = Street.SHY
					s.wide = 2.4
					what, which = "spooked", k
				elseif not run.led then
					s.mode, run.led = "follow", k
					what, which = "follow", k
				end
			end
		elseif s.mode == "follow" then
			local lost = nil
			if not car then
				lost = "left"
			elseif car.speed > Street.SPOOK then
				lost = "spooked"
			elseif Street.scares(run.eel, s.at.a, s.at.b) then
				lost = "eel"
			elseif (car.a - s.at.a) ^ 2 + (car.b - s.at.b) ^ 2 > 60 ^ 2 then
				lost = "left"
			end
			if lost then
				s.mode, s.wait, s.wide, run.led = "flee", Street.SHY, 2.8, nil
				what, which = lost, k
			elseif car then
				s.wide += (1 - s.wide) * math.min(1, dt * 2)
				local ta, tb = car.a - car.fa * Street.TRAIL, car.b - car.fb * Street.TRAIL
				if math.abs(car.a) > 19 and car.b > TOP then
					-- (In an alley they tuck in past the car, whichever way it's nosed in.)
					ta, tb = car.a + (if car.a > 0 then 1 else -1) * 9, car.b
				end
				toward(s.at, ta, REST, tb, (Street.SLOW + 6) * dt)
				if (s.at.a - q.a) ^ 2 + (s.at.b - q.b) ^ 2 < Street.LIGHT ^ 2 then
					s.mode, run.led = "in", nil
				end
			end
		elseif s.mode == "flee" then
			-- (Over the shops, home.)
			s.wide += (1 - s.wide) * math.min(1, dt)
			local far = math.sqrt((s.at.a - s.hole.a) ^ 2 + (s.at.b - s.hole.b) ^ 2)
			if toward(s.at, s.hole.a, REST + math.min(34, far * 0.9), s.hole.b, 62 * dt) then
				s.mode = "home"
			end
		elseif s.mode == "in" then
			s.wide += (0.42 - s.wide) * math.min(1, dt * 1.6)
			if toward(s.at, q.a, Street.LAMP_Y, q.b, 24 * dt) then
				s.mode = "lit"
				run.lit[k] = true
				what, which = "lit", k
			end
		end
	end
	return what, which
end

-- ---- What it's built from -----------------------------------------------------------------------

-- A shoal's shape, `size` across, facing -v at (0, y, 0).
function Street.shape(out: Out, kind: Kind, y: number, size: number, thick: number, c: string, m: string, more: any)
	local function add(n: string, s: string, u: number, dy: number, w: number, h: number, d: number): any
		local extra = {}
		for k, v in more do
			extra[k] = v
		end
		return box(out, n, s, u, y + dy, 0, w, h, d, c, m, extra)
	end
	if kind.shape == "round" then
		add("ShapeRound", "Cylinder", 0, 0, thick, size, size).ry = HALF_PI
	elseif kind.shape == "diamond" then
		add("ShapeDiamond", "Block", 0, 0, size * 0.74, size * 0.74, thick).rz = PI / 4
	else
		-- (Five points round a middle, each a block on its corner drawn out long.)
		add("ShapeStar", "Cylinder", 0, 0, thick, size * 0.5, size * 0.5).ry = HALF_PI
		for i = 0, 4 do
			local an = i * 2 * PI / 5
			for e = -1, 1, 2 do
				local p = add("ShapePoint", "Block", math.sin(an) * size * 0.27 + math.cos(an) * e * size * 0.052, math.cos(an) * size * 0.27 - math.sin(an) * e * size * 0.052, size * 0.13, size * 0.4, thick * (if e > 0 then 0.98 else 0.96))
				p.rz = -an + e * 0.3
			end
		end
	end
end

-- A great lamp, unlit: a stepped base, a fluted post, a lantern with four faces of glass, and its
-- shape over each. (What lights up is Street.flame, client/FathomStreet's.)
function Street.lamp(k: number): Out
	local out: Out = {}
	local q = Street.KINDS[k]
	post(out, "LampStep", 0, 0, 0, 0.8, 9, "#8b9ea0", "Limestone", { lod = "both", solid = true })
	post(out, "LampStep", 0, 0.8, 0, 0.8, 7, "#a5b4b1", "Limestone", { lod = "near", solid = true })
	post(out, "LampFoot", 0, 1.6, 0, 1.2, 3.6, F.BRASS_DARK, "Metal", { lod = "near" })
	post(out, "LampPost", 0, 1.6, 0, 9.4, 2, F.VERDIGRIS, "Metal", { lod = "both", solid = true })
	for _, y in { 4.4, 8.2 } do
		post(out, "LampCollar", 0, y, 0, 0.5, 2.8, F.BRASS, "Metal", { lod = "near" })
	end
	for i = 0, 3 do
		local an = i * HALF_PI + PI / 4
		rod(out, "LampBrace", { math.sin(an) * 0.8, 8.8, math.cos(an) * 0.8 }, { math.sin(an) * 4.4, 11.6, math.cos(an) * 4.4 }, 0.5, F.VERDIGRIS, "Metal", { lod = "near" })
	end
	box(out, "LampSill", "Block", 0, 11.6, 0, 8, 0.8, 8, F.BRASS_DARK, "Metal", { lod = "both" })
	for i = 0, 3 do
		local an = i * HALF_PI + PI / 4
		box(out, "LampCorner", "Block", math.sin(an) * 5, 17, math.cos(an) * 5, 0.7, 10, 0.7, F.VERDIGRIS, "Metal", { lod = "both" })
		local a = i * HALF_PI
		local pane = box(out, "LampPane", "Block", math.sin(a) * 3.5, 17, math.cos(a) * 3.5, 6.6, 9.9, 0.14, q.c, "SmoothPlastic", { lod = "both", t = 0.78 })
		pane.ry = a
	end
	box(out, "LampEave", "Block", 0, 22.4, 0, 8.6, 0.9, 8.6, F.BRASS_DARK, "Metal", { lod = "both" })
	for i = 0, 2 do
		box(out, "LampRoof", "Block", 0, 23.4 + i * 1.1, 0, 7 - i * 2, 1.1, 7 - i * 2, F.VERDIGRIS, "Metal", { lod = if i == 0 then "both" else "near" })
	end
	box(out, "LampFinial", "Ball", 0, 27.2, 0, 1.6, 1.6, 1.6, F.BRASS, "Metal", { lod = "near" })
	-- (Its shape, on a brass plate at the foot of the lantern, to the circle.)
	local face: Out = {}
	box(face, "LampPlate", "Block", 0, 0, 0.16, 5.4, 5.4, 0.3, "#163a40", "Metal", { lod = "both" })
	for s = -1, 1, 2 do
		box(face, "LampPlateEdge", "Block", s * 2.7, 0, 0.1, 0.36, 5.76, 0.5, F.BRASS, "Metal", { lod = "near" })
		box(face, "LampPlateEdge", "Block", 0, s * 2.7, 0.1, 5.04, 0.36, 0.5, F.BRASS, "Metal", { lod = "near" })
	end
	Street.shape(face, q, 0, 4, 0.3, q.c, "Neon", { lod = "both" })
	for _, p in face do
		p.v -= 1.5
		p.y += 6.4
		table.insert(out, p)
	end
	return out
end
-- What burns in it once the shoal's in: a glow the shape of it.
function Street.flame(k: number): Out
	local out: Out = {}
	local q = Street.KINDS[k]
	box(out, "LampHeart", "Egg", 0, Street.LAMP_Y, 0, 4.4, 6.4, 4.4, q.pale, "Neon", { lod = "both", t = 0.15 })
	box(out, "LampHalo", "Egg", 0, Street.LAMP_Y, 0, 6, 8.6, 6, q.c, "Neon", { lod = "both", t = 0.62 })
	return out
end
-- Which way lamp k faces: its plate (-v) to the middle of the circle.
function Street.lampYaw(k: number): number
	local q = Street.KINDS[k]
	return math.atan2(q.a - C.a, q.b - C.b)
end

-- One fish of a shoal, facing -v: round, star-finned or diamond.
function Street.fish(k: number): Out
	local out: Out = {}
	local q = Street.KINDS[k]
	if q.shape == "round" then
		box(out, "GlowFish", "Ball", 0, 0, 0, 1.3, 1.3, 1.3, q.c, "Neon", { lod = "both" })
	elseif q.shape == "diamond" then
		local p = box(out, "GlowFish", "Block", 0, 0, 0, 0.5, 1.2, 1.2, q.c, "Neon", { lod = "both" })
		p.rx = PI / 4
	else
		box(out, "GlowFish", "Egg", 0, 0, 0, 0.7, 0.8, 1.7, q.c, "Neon", { lod = "both" })
		for e = -1, 1, 2 do
			local fin = box(out, "GlowFin", "Egg", e * 0.6, 0, -0.1, 1.2, 0.14, 0.6, q.pale, "Neon", { lod = "both" })
			fin.ry = e * 0.5
		end
		local fin = box(out, "GlowFin", "Egg", 0, 0.6, 0, 0.14, 1.1, 0.6, q.pale, "Neon", { lod = "both" })
		fin.rx = 0.4
	end
	for e = -1, 1, 2 do
		local tail = box(out, "GlowTail", "Egg", 0, e * 0.3, 1.15, 0.14, 0.4, 0.95, q.pale, "Neon", { lod = "both", tag = "tail" })
		tail.rx = -e * 0.7
		box(out, "GlowEye", "Ball", e * (if q.shape == "round" then 0.5 else 0.26), 0.16, -0.5, 0.26, 0.26, 0.26, "#14181b", "SmoothPlastic", { lod = "near" })
	end
	return out
end
-- The shape that floats over a shoal, so it can't be mistaken for another.
function Street.mark(k: number): Out
	local out: Out = {}
	Street.shape(out, Street.KINDS[k], 0, 2.6, 0.4, Street.KINDS[k].pale, "Neon", { lod = "both" })
	return out
end
-- Where the i-th fish swims, from the middle of its shoal; wide: how loose they are (1 as usual).
function Street.fishAt(k: number, i: number, t: number, wide: number): (number, number, number, number)
	local an = i * 2 * PI / Street.N + t * (0.9 + 0.35 * hash(k, i)) + k
	local r = (2.6 + 2.4 * hash(k * 3, i + 9)) * wide
	local y = (hash(k * 5, i + 3) - 0.5) * 3.6 * wide + math.sin(t * 1.7 + i) * 0.5
	-- (yaw: a tangent, nose to where it's going.)
	return math.cos(an) * r, y, math.sin(an) * r, math.atan2(math.sin(an), -math.cos(an))
end

-- The eel: a head, and lengths of body each a little thinner than the last. Facing -v.
Street.LENGTHS = 17
Street.APART = 1.9
local GREEN, BELLY, SPOT = "#4f8a4a", "#b7c46a", "#e8d65c"
function Street.eelHead(): Out
	local out: Out = {}
	box(out, "EelHead", "Egg", 0, 0.3, 0.2, 3.2, 3.4, 5.4, GREEN, "SmoothPlastic", { lod = "both" })
	box(out, "EelSnout", "Egg", 0, 0.5, -2, 2.2, 1.7, 3, GREEN, "SmoothPlastic", { lod = "both" })
	box(out, "EelJaw", "Egg", 0, -0.75, -1.6, 2, 1, 3.3, BELLY, "SmoothPlastic", { lod = "both", rx = -0.22 })
	box(out, "EelMouth", "Egg", 0, -0.2, -1.8, 1.8, 0.8, 2.9, "#5b1f2c", "SmoothPlastic", { lod = "near" })
	for e = -1, 1, 2 do
		box(out, "EelEye", "Ball", e * 1.05, 1.1, -1.1, 0.9, 0.9, 0.9, "#ffd23f", "Neon", { lod = "both" })
		box(out, "EelPupil", "Ball", e * 1.36, 1.16, -1.32, 0.46, 0.6, 0.46, "#14181b", "SmoothPlastic", { lod = "near" })
		for i = 0, 2 do
			box(out, "EelTooth", "Egg", e * (0.68 - i * 0.12), -0.02, -2.1 - i * 0.45, 0.2, 0.6, 0.2, "#f7f4e4", "SmoothPlastic", { lod = "near" })
		end
		box(out, "EelGill", "Ball", e * 1.5, -0.1, 1.4, 0.3, 0.5, 0.5, "#2f5a30", "SmoothPlastic", { lod = "near" })
		box(out, "EelNostril", "Egg", e * 0.45, 1.25, -3.1, 0.26, 0.6, 0.26, SPOT, "SmoothPlastic", { lod = "near" })
	end
	box(out, "EelCrest", "Egg", 0, 2.1, 1.2, 0.3, 1.5, 4, "#e59a3c", "SmoothPlastic", { lod = "both" })
	return out
end
function Street.eelBody(i: number): Out
	local out: Out = {}
	local k = 1 - (i / (Street.LENGTHS + 2)) ^ 1.7
	local w, h = 2.9 * k, 3.2 * k
	box(out, "EelBody", "Egg", 0, 0, 0, w, h, 3.7, if i % 2 == 0 then GREEN else "#467d43", "SmoothPlastic", { lod = "both" })
	box(out, "EelBelly", "Egg", 0, -h * 0.2, 0, w * 0.86, h * 0.72, 3.4, BELLY, "SmoothPlastic", { lod = "near" })
	box(out, "EelCrest", "Egg", 0, h * 0.5, 0, 0.26, h * 0.5, 3, "#e59a3c", "SmoothPlastic", { lod = "both" })
	for e = -1, 1, 2 do
		box(out, "EelSpot", "Egg", e * w * 0.42, h * 0.12 * (if i % 2 == 0 then 1 else -0.6), 0.3, w * 0.2, h * 0.26, 0.9, SPOT, "SmoothPlastic", { lod = "near" })
	end
	return out
end

-- Everything that stands still, for shared/FathomTown's list.
Street.GEAR = { a = 0, b = C.b + 17, y = 6 } -- brought down once all three are lit
function Street.spots(add: (kind: string, a: number, b: number, yaw: number, close: number?, make: () -> Out, y: number?) -> any)
	for k, q in Street.KINDS do
		add("greatlamp", q.a, q.b, Street.lampYaw(k), 240, function()
			return Street.lamp(k)
		end)
	end
	-- (What to do, from whoever minded the road: both sides at the square's end.)
	for s = -1, 1, 2 do
		add("fishsign", s * 14.6, -67, 0, 200, function()
			local out: Out = {}
			post(out, "FishSignPost", 0, 0, 0, 6.4, 0.5, F.VERDIGRIS, "Metal", { lod = "both", solid = true })
			Places.board(out, 0, 8.6, 0, 7.6, 2.4, "FISH CROSSING", PI)
			Places.board(out, 0, 6.3, 0, 6.4, 1.7, "DRIVE SLOWLY", PI, "#1f5a63")
			return out
		end, 0.4)
	end
end

return Street
