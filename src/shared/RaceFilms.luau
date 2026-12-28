--!strict
-- The moving pictures on the Race menu's front page (client/RaceFilm plays them): for each card, the
-- road its cars take, how they're driven down it, the cameras that film them and the place round
-- them. Cars and cameras are shared/CardDrive's (the secrets' prize films): tyres, springs and
-- weight, worked out sixty times a second.
--
--   career    two street racers sideways through Highvale's old streets at dusk
--   tracks    two race cars through the raceway's double left, past the grandstand
--   week      this week's venue (its own strip and scenery): one car swinging side to side
--   free      three cars round the kart track, close together
--   next      your car against the rival you race next, away from the line on that race's strip
--   garage    your car in its garage bay
--
-- Sets are lists of pieces in shared/IslandKit's shape. A ViewportFrame draws no shadows, lamps or
-- writing, so there are none here. Plain arithmetic, so the tests and preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local CardDrive = shared("CardDrive")
local CardFilms = shared("CardFilms")
local Kit = shared("IslandKit")

local RaceFilms = {}

export type Look = {
	top: string, -- the sky overhead, and down at the horizon
	low: string,
	ambient: string,
	light: string,
	dir: { number }, -- which way the sun shines
	fog: string, -- far things melt toward this, from `near` studs off to `far`
	near: number,
	far: number,
	mark: string?, -- rubber on its road
}
export type Racer = {
	who: string?, -- "mine" or "rival": that car; else
	car: string?, -- one of the game's, in this colour
	color: string?,
	drives: { any }, -- CardDrive.Drive, one for each leg of the film
}
export type Film = {
	racers: { Racer }, -- the first is the one the cameras follow
	legs: { { any } }, -- each leg's shots
	set: ((film: any) -> { any })?, -- sections of pieces
	venue: boolean?, -- on the race strip of the venue it's asked for
	smoke: string,
	look: Look?, -- (a venue's film takes the venue's)
	small: number?, -- how small a piece can be in the picture before it's left out
	least: number?, -- and on a phone
	shape: number?, -- the narrowest picture its shots fit in, across by down (client/RaceFilm SHAPE)
}

local box, post, hash = Kit.box, Kit.post, Kit.hash
local HALF_PI = math.pi / 2
local ID = { x = 0, y = 0, z = 0, yaw = 0, tilt = 0 }

local function section(pieces: { any }): any
	return { x = ID.x, y = ID.y, z = ID.z, yaw = 0, tilt = 0, pieces = pieces }
end

-- ---- Things sets are made of ---------------------------------------------------------------------

-- A strip `wide` across laid along a road from `a` to `b`, its middle `off` to the left of the
-- road's, its top at `top`.
local function ribbon(out: { any }, path: any, a: number, b: number, off: number, wide: number, top: number, color: string | (number) -> string?, mat: string?, step: number?, thick: number?)
	local h = thick or 0.3
	local s, k = a, 0
	while s < b - 0.01 do
		local _, _, bend = CardDrive.on(path, s + 4)
		local e = math.min(b, s + (step or (if math.abs(bend) > 0.002 then 9 else 40)))
		local p0, t0 = CardDrive.on(path, s)
		local p1, t1 = CardDrive.on(path, e)
		local q0, q1 = p0 + CardDrive.left(t0) * off, p1 + CardDrive.left(t1) * off
		local d = q1 - q0
		local len = vector.magnitude(d)
		-- (Long enough to meet the next one on the outside of a bend.)
		local more = wide * math.abs(bend) * (e - s) * 0.75 + 0.3
		local mid = (q0 + q1) / 2
		-- (Striped ones a hair up and down by turns, so where two colours lap neither flickers.)
		local c, up = color, 0
		if type(color) == "function" then
			c, up = color(k) :: any, k % 2 * 0.02
		end
		if c then
			box(out, "Strip", "Block", mid.x, top + up - h / 2, mid.z, wide, h, len + more, c, mat or "SmoothPlastic", { ry = math.atan2(d.x, d.z) })
		end
		s, k = e, k + 1
	end
end

-- Something put beside the road every `gap` studs: fn(x, z, yaw, k), yaw facing the road.
local function beside(path: any, a: number, b: number, off: number, gap: number, fn: (number, number, number, number) -> ())
	local k = 0
	for s = a, b, gap do
		local p, t = CardDrive.on(path, s)
		local l = CardDrive.left(t)
		local q = p + l * off
		local face = if off > 0 then -l else l
		fn(q.x, q.z, math.atan2(face.x, face.z), k)
		k += 1
	end
end

-- Puts a thing drawn about its own (0, 0, 0), facing +v, at (x, z) turned `yaw`.
local function put(list: { any }, x: number, z: number, yaw: number, draw: ({ any }) -> ())
	local q = { x = x, y = 0, z = z, yaw = yaw, tilt = 0, pieces = {} }
	draw(q.pieces)
	table.insert(list, q)
end

local SHIRTS = { "#ff5a4f", "#ffc531", "#3f8cff", "#ffffff", "#35c27a", "#ff7ac0", "#7b5cff", "#ff8f3a" }
local SKINS = { "#f1c39b", "#c98c5f", "#8a5a3c", "#e0a878", "#5f3d29" }
-- A grandstand `wide` across, `rows` high, full of people.
local function grandstand(out: { any }, wide: number, rows: number, roof: string, seed: number)
	for r = 0, rows - 1 do
		box(out, "Step", "Block", 0, 1.4 + r * 1.25, -r * 3.4, wide, 2.8 + r * 2.5, 3.5, if r % 2 == 0 then "#b9c0cb" else "#a7afbc", "Concrete")
		for i = 0, math.floor(wide / 3.5) - 1 do
			local h = hash(seed + i, r * 7 + 3)
			if h > 0.16 then
				local u = -wide / 2 + 1.8 + i * 3.5 + (h - 0.5) * 0.8
				local y, v = 2.8 + r * 2.5, -r * 3.4 + 0.3
				box(out, "Fan", "Block", u, y + 1.25, v, 2.1, 2.5, 1, SHIRTS[math.floor(h * 997) % #SHIRTS + 1])
				box(out, "FanHead", "Ball", u, y + 3.25, v, 1.5, 1.5, 1.5, SKINS[math.floor(h * 499) % #SKINS + 1])
			end
		end
	end
	local back, top = -rows * 3.4, 2.8 + rows * 2.5
	box(out, "Rail", "Block", 0, 3.4, 2.4, wide, 0.4, 0.4, "#f4f6fa", "Metal")
	box(out, "Front", "Block", 0, 1.3, 2.4, wide, 2.6, 0.5, "#1f3f74")
	box(out, "Stripe", "Block", 0, 2, 2.7, wide, 0.5, 0.2, "#ffc531")
	box(out, "Back", "Block", 0, (top + 9) / 2, back, wide, top + 9, 0.8, "#2a4a80")
	box(out, "Roof", "Block", 0, top + 9.4, back / 2 - 0.5, wide + 3, 0.7, rows * 3.4 + 8, roof, nil, { rx = -0.1 })
	box(out, "RoofEdge", "Block", 0, top + 10.2, 3.2, wide + 3, 1.5, 0.6, "#ffffff")
	for _, u in { -wide / 2 + 1, 0, wide / 2 - 1 } do
		box(out, "RoofPost", "Block", u, (top + 9) / 2, back + 2, 0.9, top + 9, 0.9, "#e6eaf1", "Metal")
	end
end
local function floodlight(out: { any }, h: number)
	post(out, "Mast", 0, 0, 0, h, 1.3, "#59636f", "Metal")
	box(out, "Head", "Block", 0, h + 2, 0.4, 11, 6, 0.9, "#39424d", "Metal", { rx = 0.25 })
	for i = 0, 7 do
		box(out, "Lamp", "Block", -3.9 + (i % 4) * 2.6, h + 3.4 - (i // 4) * 2.8, 0.9 + (i // 4) * -0.7, 2, 2.1, 0.5, "#fffbe6", "Neon", { rx = 0.25 })
	end
end
local function tyres(out: { any }, x: number, z: number, yaw: number, k: number)
	local c = if k % 2 == 0 then "#e33b3b" else "#f5f6f8"
	for j = 0, 2 do
		post(out, "Tyre", x, j * 1.35, z, 1.3, 3.9, if j == 2 then c else "#23262c", "SmoothPlastic", { ry = yaw })
	end
end
local function armco(out: { any }, path: any, a: number, b: number, off: number)
	ribbon(out, path, a, b, off, 0.5, 3.4, "#dfe4ea", "Metal", nil, 1)
	ribbon(out, path, a, b, off, 0.5, 1.9, "#c3cad3", "Metal", nil, 1)
	beside(path, a, b, off + (if off > 0 then 0.5 else -0.5), 16, function(x, z, yaw)
		box(out, "Post", "Block", x, 1.7, z, 0.6, 3.4, 0.6, "#6a7480", "Metal", { ry = yaw })
	end)
end
local function tree(list: { any }, x: number, z: number, scale: number, kind: string?)
	table.insert(list, { x = x, y = 0, z = z, yaw = hash(x // 1, z // 1) * 6, tilt = 0, pieces = { { n = "Tree", s = "Model", tree = kind or "oak", season = "summer", u = 0, y = 0, v = 0, sc = scale, w = 10 * scale, h = 17 * scale, d = 10 * scale } } })
end
-- Hills all round, `r` out.
local function hills(out: { any }, x: number, z: number, r: number, colors: { string }, high: number)
	for k = 0, 21 do
		local an = k / 22 * math.pi * 2
		local h = high * (0.55 + hash(k, 7) * 0.9)
		local w = r * 0.55
		box(out, "Hill", "Egg", x + math.cos(an) * r, 0, z + math.sin(an) * r, w, h * 2, w * 0.7, colors[k % #colors + 1], "Grass", { ry = -an + HALF_PI })
	end
end
local function clouds(out: { any }, x: number, z: number, color: string)
	for k = 0, 8 do
		local an = k / 9 * math.pi * 2 + 0.3
		local y = 190 + hash(k, 2) * 130
		for j = 0, 3 do
			local s = 46 + hash(k, j + 5) * 40
			box(out, "Cloud", "Egg", x + math.cos(an) * 780 + (j - 1.5) * 36 * -math.sin(an), y + (if j == 1 or j == 2 then 10 else 0), z + math.sin(an) * 780 + (j - 1.5) * 36 * math.cos(an), s * 1.6, s * 0.62, s, color)
		end
	end
end
-- Red and white kerbs along the bends of a road between `a` and `b`, on side `side`.
local function kerbs(out: { any }, path: any, a: number, b: number, off: number, c1: string, c2: string)
	ribbon(out, path, a, b, off, 3.4, 0.22, function(k: number): string
		return if k % 2 == 0 then c1 else c2
	end, "SmoothPlastic", 5.5, 0.4)
end
-- The rubber a film's cars leave where they slide: dark lines on the road behind each back wheel.
local function rubber(into: { any }, film: any, car: any, y: number, color: string?)
	for _, side in { -1, 1 } do
		local last: vector? = nil
		local out: { any } = {} -- the line it's on: a slide too short to leave a proper one is dropped
		local function done()
			if #out > 4 then
				table.move(out, 1, #out, #into + 1, into)
			end
			out = {}
		end
		for i = 1, #film.car, 2 do
			local f = film.car[i]
			local on = f.slip > 7 and not f.air
			local at = f.p + f.x * (side * car.half) + f.z * car.back
			if not on then
				last = nil
				done()
			elseif not last then
				last = at
			elseif vector.magnitude(at - last) > 7 then
				local d = at - last
				if vector.magnitude(d) < 16 then
					local mid = (at + last) / 2
					box(out, "Rubber", "Block", mid.x, y, mid.z, 1.15, 0.04, vector.magnitude(d) + 0.4, color or "#2f3138", "SmoothPlastic", { ry = math.atan2(d.x, d.z), at = i })
				end
				last = at
			end
		end
		done()
	end
end
RaceFilms.rubber = rubber

-- Sideways all the way: thrown right round in the bends (CardDrive.drifts), and swung from side to
-- side down the straights between them, once every `long` studs.
local function swung(path: any, most: number, flick: number, long: number): { any }
	local out = CardDrive.drifts(path, most)
	for _, k in out do
		k[2] += (1 - math.min(1, math.abs(k[2]) / most)) * flick * math.sin(k[1] / long * math.pi * 2)
	end
	return out
end

local FILMS: { [string]: () -> Film } = {}

-- ---- Career: Highvale's old streets --------------------------------------------------------------

function FILMS.career(): Film
	local key = CardFilms.get("cityKey")
	local d = key.drive
	local function racer(from: number, most: number): any
		local n = table.clone(d)
		n.from = from
		n.drift = swung(d.path, most, 0.5, 170)
		n.time = 11
		return n
	end
	return {
		racers = {
			{ car = "hayate", color = "#ff3b30", drives = { racer(44, 0.75) } },
			{ car = "stallion", color = "#ffc400", drives = { racer(14, 0.6) } },
		},
		legs = { {
			{ kind = "orbit", time = 2.7, from = 60, till = 34, at = { 24, 5, 0 }, to = { 22, 4, 0 }, look = { 0, 2, -6 }, fov = 38, shake = 0.5 },
			{ kind = "orbit", time = 2.8, from = 0, till = 22, at = { 25, 9.5, 0 }, to = { 25, 8, 0 }, look = { 0, 1, -4 }, fov = 38, shake = 0.4 },
			{ kind = "orbit", time = 2.7, from = 52, till = 82, at = { 20, 3, 0 }, to = { 19, 3, 0 }, look = { 0, 2, -5 }, fov = 44, shake = 0.7 },
			{ kind = "orbit", time = 2.6, from = 20, till = 44, at = { 24, 4, 0 }, to = { 21, 4, 0 }, look = { 0, 2.2, -4 }, fov = 40, shake = 0.5 },
		} },
		set = key.set,
		small = 0.035,
		smoke = "#f0dcd2",
		look = { top = "#4a4590", low = "#ffae7a", ambient = "#f0dde8", light = "#ffd2a8", dir = { -0.7, -0.6, -0.62 }, fog = "#d98f86", near = 140, far = 620 },
	}
end

-- ---- Tracks: the raceway -------------------------------------------------------------------------

function FILMS.tracks(): Film
	-- Three long lefts, one after another, then away to the right.
	local pts: { { number } } = {}
	for z = -400, -8, 28 do
		table.insert(pts, { 0, 0, z })
	end
	CardFilms.arc(pts, 88, 0, 88, 180, 90)
	table.insert(pts, { 106, 0, 88 })
	CardFilms.arc(pts, 124, 0, 88, 90, 0)
	table.insert(pts, { 212, 0, -18 })
	CardFilms.arc(pts, 124, -36, 88, 0, -58)
	table.insert(pts, { 149, 0, -124 })
	CardFilms.arc(pts, 170.6, -204.9, 80, 122, 180)
	for z = -233, -520, -28 do
		table.insert(pts, { 90.6, 0, z })
	end
	local PATH = CardDrive.path(pts)
	local ROAD = 21
	local s0, s1 = CardDrive.near(PATH, 0, -30), CardDrive.near(PATH, 172, -112)
	local function racer(from: number, line: number, most: number): any
		return { kind = "road", path = PATH, from = from, time = 11, speed = CardDrive.pace(PATH, 66, 1.6, 60), drift = CardDrive.drifts(PATH, most), line = { { 0, line }, { 100, line } }, grip = 1.9, power = 60, brake = 60 }
	end
	return {
		racers = {
			{ car = "ringmeister", color = "#ff7a00", drives = { racer(s0 - 24, 3, 0.8) } },
			{ car = "gtr", color = "#1e88ff", drives = { racer(s0 - 54, -4, 0.65) } },
		},
		legs = { {
			{ kind = "orbit", time = 2.8, from = 24, till = 52, at = { 26, 4.2, 0 }, to = { 23, 3.4, 0 }, look = { 0, 2, -8 }, fov = 40, shake = 0.5 },
			{ kind = "orbit", time = 2.7, from = 84, till = 58, at = { 27, 12, 0 }, to = { 24, 9, 0 }, look = { 0, 1, -8 }, fov = 40, shake = 0.4 },
			{ kind = "orbit", time = 2.7, from = 70, till = 38, at = { 19, 2.4, 0 }, to = { 20, 2.8, 0 }, look = { 0, 2, -5 }, fov = 46, shake = 0.8 },
			{ kind = "orbit", time = 2.6, from = 16, till = 40, at = { 25, 5, 0 }, to = { 22, 4, 0 }, look = { 0, 2, -7 }, fov = 40, shake = 0.5 },
		} },
		set = function(film: any): { any }
			local list, out: { any } = {}, {}
			for i = -2, 2 do
				for j = -2, 2 do
					box(out, "Grass", "Block", 104 + i * 408, -0.75, -100 + j * 408, 408, 1, 408, "#6fae4e", "Grass")
				end
			end
			-- The mown stripes, the gravel, the asphalt with its white edges, the kerbs.
			for k = 0, 9 do
				box(out, "Mown", "Block", 104, -0.24, -330 + k * 36, 164, 0.06, 18, "#83c05c", "Grass")
			end
			ribbon(out, PATH, s0 + 10, s1 + 20, -ROAD - 13, 24, -0.08, "#d8c394", "Sand", 10)
			ribbon(out, PATH, 0, PATH.len, 0, ROAD * 2, 0, "#4b4f58", "Asphalt")
			for _, e in { -1, 1 } do
				ribbon(out, PATH, 0, PATH.len, e * (ROAD - 1), 0.9, 0.05, "#f6f6f2", nil, nil, 0.1)
			end
			kerbs(out, PATH, s0 + 16, s1 - 16, ROAD + 1.4, "#e5322d", "#f7f7f4")
			kerbs(out, PATH, s0 - 40, s1 + 24, -ROAD - 1.4, "#e5322d", "#f7f7f4")
			beside(PATH, s0 + 6, s1 + 24, -ROAD - 28, 4.1, function(x, z, yaw, k)
				tyres(out, x, z, yaw, k // 3)
			end)
			armco(out, PATH, 0, s0, -ROAD - 14)
			-- The start straight's chequered line under its gantry.
			for i = 0, 13 do
				for j = 0, 1 do
					box(out, "Check", "Block", -ROAD + 1.5 + i * 3, 0.03, -150 + j * 3, 3, 0.1, 3, if (i + j) % 2 == 0 then "#f7f7f4" else "#17191e")
				end
			end
			for _, e in { -1, 1 } do
				box(out, "GantryLeg", "Block", e * (ROAD + 5), 11, -150, 2.4, 22, 2.4, "#e8ecf2", "Metal")
			end
			box(out, "Gantry", "Block", 0, 22, -150, ROAD * 2 + 13, 5, 3, "#1f3f74")
			for i = 0, 17 do
				box(out, "GantryCheck", "Block", -25.5 + i * 3, 20.7 + (i % 2) * 2.6, -148.4, 3, 2.6, 0.2, "#f7f7f4")
			end
			table.insert(list, section(out))
			-- The stands: outside the double left, and down the straight.
			for k, s in { s0 + 26, s0 + 116, s0 + 206, s0 + 296, s0 + 386, s1 - 4 } do
				local p, t = CardDrive.on(PATH, s)
				local q = p - CardDrive.left(t) * (ROAD + 44)
				put(list, q.x, q.z, math.atan2(p.x - q.x, p.z - q.z), function(o)
					grandstand(o, 66, 5, if k % 2 == 0 then "#e5322d" else "#ffc531", k * 40)
				end)
			end
			for k = 0, 1 do
				put(list, -ROAD - 26, -96 - k * 84, HALF_PI, function(o)
					grandstand(o, 78, 5, if k % 2 == 0 then "#1e63c6" else "#e5322d", 300 + k * 40)
				end)
			end
			for _, s in { s0 - 56, s0 + 71, s0 + 161, s0 + 251, s0 + 341 } do
				local p, t = CardDrive.on(PATH, s)
				local q = p - CardDrive.left(t) * (ROAD + 36)
				put(list, q.x, q.z, math.atan2(p.x - q.x, p.z - q.z), function(o)
					floodlight(o, 46)
				end)
			end
			-- Flags along the infield, trees and hills behind it all.
			local more: { any } = {}
			beside(PATH, s0 - 200, s1 - 30, ROAD + 34, 40, function(x, z, yaw, k)
				post(more, "Pole", x, 0, z, 15, 0.45, "#f1f3f6", "Metal")
				local c = SHIRTS[k % #SHIRTS + 1]
				box(more, "Flag", "Block", x + math.sin(yaw + HALF_PI) * 2.6, 11.6, z + math.cos(yaw + HALF_PI) * 2.6, 5, 6.4, 0.2, c, nil, { ry = yaw })
			end)
			hills(more, 104, -60, 640, { "#5f9c55", "#6faa5c", "#568f5a" }, 74)
			clouds(more, 104, -60, "#ffffff")
			table.insert(list, section(more))
			for k = 0, 34 do
				local an = k / 35 * math.pi * 2
				local r = 330 + hash(k, 3) * 120
				tree(list, 104 + math.cos(an) * r, -90 + math.sin(an) * r, 1.8 + hash(k, 9) * 1.1, if hash(k, 4) > 0.6 then "pine" else "oak")
			end
			return list
		end,
		smoke = "#f4f6fa",
		small = 0.02,
		least = 0.026,
		look = { top = "#2f86ea", low = "#cdeaff", ambient = "#aab4c6", light = "#fff1d6", dir = { 0.5, -1, 0.55 }, fog = "#cfe6f5", near = 240, far = 1300 },
	}
end

-- ---- This Week: its venue ------------------------------------------------------------------------

function FILMS.week(): Film
	local pts: { { number } } = {}
	for z = -80, 760, 12 do
		-- (From side to side of the strip, easing in from its middle.)
		local a = 7.6 * math.clamp((z + 20) / 90, 0, 1)
		table.insert(pts, { math.sin((z + 20) / 150 * math.pi * 2) * a, 0, z })
	end
	local PATH = CardDrive.path(pts)
	return {
		venue = true,
		racers = { { car = "kaze", color = "#ffd21f", drives = { { kind = "road", path = PATH, from = 60, time = 11, speed = { { 0, 60 }, { 700, 60 } }, drift = CardDrive.drifts(PATH, 0.95), grip = 1.9, power = 60, brake = 60 } } } },
		legs = { {
			{ kind = "arm", time = 2.8, at = { 7, 3.4, 27 }, to = { -5, 3, 22 }, look = { 0, 2, 0 }, fov = 38, shake = 0.6 },
			{ kind = "arm", time = 2.7, at = { 6.7, 9.5, 22 }, to = { 5.2, 8, 22.5 }, look = { 0, 1.4, 0 }, fov = 42, shake = 0.4 },
			{ kind = "arm", time = 2.7, at = { 7.4, 2.2, 14.5 }, to = { 6, 2.2, 18 }, look = { 0, 2, 0 }, fov = 52, shake = 0.9 },
			{ kind = "arm", time = 2.6, at = { 9, 5, 24 }, to = { 5, 3, 19.5 }, look = { 0, 2, 0 }, fov = 42, shake = 0.5 },
		} },
		smoke = "#f4f1ec",
		small = 0.03,
	}
end

-- ---- Free Play: the kart track -------------------------------------------------------------------

function FILMS.free(): Film
	local pts: { { number } } = {}
	local R, L = 50, 56
	for lap = 0, 2 do
		CardFilms.arc(pts, 0, L, R, 0, 180)
		table.insert(pts, { -R, 0, L * 0.4 })
		table.insert(pts, { -R, 0, -L * 0.4 })
		CardFilms.arc(pts, 0, -L, R, 180, 360)
		table.insert(pts, { R, 0, -L * 0.4 })
		table.insert(pts, { R, 0, L * 0.4 })
	end
	-- (Round the other way, so every bend is a left.)
	for _, p in pts do
		p[1] = -p[1]
	end
	local PATH = CardDrive.path(pts)
	local LAP = 2 * math.pi * R + 4 * L
	local ROAD = 18
	local function racer(from: number, line: number, most: number): any
		return { kind = "road", path = PATH, from = from, time = 11, speed = CardDrive.pace(PATH, 62, 1.35, 60), drift = CardDrive.drifts(PATH, most), line = { { 0, line }, { 100, line } }, grip = 1.7, power = 60, brake = 60 }
	end
	return {
		racers = {
			{ car = "bug", color = "#ff4fa3", drives = { racer(96, 4, 0.75) } },
			{ car = "keibox", color = "#22c3ff", drives = { racer(70, -5, 0.62) } },
			{ car = "miata", color = "#ffd21f", drives = { racer(18, 3, 0.66) } },
		},
		legs = { {
			{ kind = "orbit", time = 2.8, from = 30, till = 56, at = { 26, 6, 0 }, to = { 23, 5, 0 }, look = { 0, 1.6, -9 }, fov = 42, shake = 0.5 },
			{ kind = "orbit", time = 2.7, from = 96, till = 66, at = { 30, 15, 0 }, to = { 27, 12, 0 }, look = { 0, 1, -11 }, fov = 42, shake = 0.4 },
			{ kind = "orbit", time = 2.7, from = 66, till = 40, at = { 18.5, 2.6, 0 }, to = { 20, 3, 0 }, look = { 0, 1.8, -5 }, fov = 47, shake = 0.8 },
			{ kind = "orbit", time = 2.6, from = 20, till = 44, at = { 25, 6, 0 }, to = { 22, 4.6, 0 }, look = { 0, 1.8, -9 }, fov = 42, shake = 0.5 },
		} },
		set = function(film: any): { any }
			local list, out: { any } = {}, {}
			local a, b = LAP, LAP * 2
			for i = -2, 2 do
				for j = -2, 2 do
					box(out, "Grass", "Block", i * 408, -0.75, j * 408, 408, 1, 408, "#74c365", "Grass")
				end
			end
			box(out, "Infield", "Block", 0, -0.24, 0, 46, 0.1, L * 2, "#8bd676", "Grass")
			ribbon(out, PATH, a, b, 0, ROAD * 2, 0, "#5a5f6b", "Asphalt")
			ribbon(out, PATH, a, b, 0, 0.8, 0.05, function(k: number): string?
				return if k % 2 == 0 then "#ffe27a" else nil
			end, nil, 7, 0.1)
			kerbs(out, PATH, a, b, ROAD + 1.4, "#ff4f6a", "#ffffff")
			kerbs(out, PATH, a, b, -ROAD - 1.4, "#2f8dff", "#ffffff")
			-- A soft wall of coloured blocks round the outside.
			beside(PATH, a, b, -ROAD - 6, 6.1, function(x, z, yaw, k)
				local c = ({ "#ff4f6a", "#ffffff", "#2f8dff", "#ffffff", "#ffc531", "#ffffff" })[k % 6 + 1]
				box(out, "Wall", "Block", x, 1.5, z, 7, 3, 2.4, c, nil, { ry = yaw })
			end)
			-- Boost chevrons on the road, prize boxes over it, arches across it.
			for _, s in { LAP * 0.42, LAP * 0.92 } do
				for k = 0, 2 do
					local p, t = CardDrive.on(PATH, a + s + k * 6)
					local yaw = math.atan2(t.x, t.z)
					for _, e in { -1, 1 } do
						local q = p + CardDrive.left(t) * (e * 3)
						box(out, "Boost", "Block", q.x, 0.06, q.z, 8, 0.12, 2, "#ffb300", "Neon", { ry = yaw + e * 0.6 })
					end
				end
			end
			for _, s in { LAP * 0.3, LAP * 0.8 } do
				local p, t = CardDrive.on(PATH, a + s)
				local yaw = math.atan2(t.x, t.z)
				local q = { x = p.x, y = 0, z = p.z, yaw = yaw, tilt = 0, pieces = {} }
				local o = q.pieces
				for _, e in { -1, 1 } do
					post(o, "ArchLeg", e * (ROAD + 6), 0, 0, 17, 3, "#ffffff")
					for j = 0, 2 do
						post(o, "ArchBand", e * (ROAD + 6), 2 + j * 5, 0, 2.4, 3.1, "#ff4f6a")
					end
				end
				for i = 0, 11 do
					box(o, "ArchBar", "Block", -22 + i * 4, 18.4, 0, 4, 4.4, 3, if i % 2 == 0 then "#2f8dff" else "#ffc531")
				end
				table.insert(list, q)
			end
			local function shop(o: { any }, k: number)
				local c = SHIRTS[(k * 3) % #SHIRTS + 1]
				local w = 24 + (k % 3) * 4
				local h = 15 + (k % 4) * 4
				box(o, "Shop", "Block", 0, h / 2, -9, w, h, 18, ({ "#ffe9c9", "#ffd1c2", "#d3ecff", "#e2dcff", "#d8f3d4" })[k % 5 + 1])
				box(o, "Roof", "Block", 0, h + 0.7, -9, w + 1.6, 1.5, 19.6, c)
				box(o, "Glass", "Block", 0, 4.2, 0.1, w - 5, 6, 0.4, "#8fd2f2", "Glass")
				box(o, "GlassFrame", "Block", 0, 7.5, 0.2, w - 4, 0.6, 0.6, "#ffffff")
				box(o, "Sill", "Block", 0, 0.8, 0.2, w - 4, 1.2, 0.8, "#ffffff")
				for i = 0, 5 do
					box(o, "Awning", "Block", (i - 2.5) * (w - 3) / 6, 9, 1.9, (w - 3) / 6, 0.5, 4.6, if i % 2 == 0 then c else "#ffffff", nil, { rx = 0.35 })
				end
				for i = 0, 1 do
					box(o, "Window", "Block", (i - 0.5) * w * 0.45, h - 3, 0.1, 5, 3.6, 0.4, "#8fd2f2", "Glass")
					box(o, "WindowSill", "Block", (i - 0.5) * w * 0.45, h - 5.1, 0.4, 6, 0.6, 1, "#ffffff")
				end
			end
			beside(PATH, a, b, -ROAD - 32, 33, function(x, z, yaw, k)
				put(list, x, z, yaw, function(o)
					shop(o, k)
				end)
			end)
			beside(PATH, a + 16, b, -ROAD - 13, 33, function(x, z)
				tree(list, x, z, 0.95)
			end)
			for k = 0, 4 do
				tree(list, (hash(k, 1) - 0.5) * 22, -52 + k * 26, 1.1 + hash(k, 2) * 0.4)
			end
			-- The fountain of balloons in the middle of the infield.
			for k = 0, 8 do
				local h = 13 + hash(k, 8) * 11
				local x, z = (hash(k, 5) - 0.5) * 20, (hash(k, 6) - 0.5) * 60
				post(out, "String", x, 0, z, h, 0.16, "#ffffff")
				box(out, "Balloon", "Egg", x, h + 2.2, z, 4, 4.9, 4, SHIRTS[k % #SHIRTS + 1])
			end
			hills(out, 0, 0, 560, { "#5fb06a", "#74c07a", "#67b88a" }, 70)
			clouds(out, 0, 0, "#ffffff")
			table.insert(list, section(out))
			return list
		end,
		smoke = "#ffffff",
		look = { top = "#26a5f0", low = "#d6f5ff", ambient = "#b4bfcc", light = "#fff3dc", dir = { -0.5, -1, -0.5 }, fog = "#d3efff", near = 200, far = 1100 },
	}
end

-- ---- Race Now: you and the next rival ------------------------------------------------------------

function FILMS.next(): Film
	local LANE = 7.5
	local function straight(x: number): any
		local pts = {}
		for z = -60, 900, 60 do
			table.insert(pts, { x, 0, z })
		end
		return CardDrive.path(pts)
	end
	-- (Path 60 is the start line.)
	local function launch(x: number, quick: number): any
		return { kind = "road", path = straight(x), from = 48, time = 5.6, speed = { { 0, 5 }, { 49, 5 }, { 62, 34 }, { 130, 62 * quick }, { 320, 104 * quick } }, power = 62, grip = 1.5, brake = 50, stiff = 0.75, launch = true }
	end
	local function weave(side: number, from: number): any
		local pts = {}
		for z = 180, 900, 12 do
			local a = 3.4 * math.clamp((z - 200) / 60, 0, 1)
			table.insert(pts, { side * LANE + math.sin((z - 200) / 130 * math.pi * 2) * a, 0, z })
		end
		local PATH = CardDrive.path(pts)
		return { kind = "road", path = PATH, from = from, time = 6, speed = { { 0, 64 }, { 700, 64 } }, drift = swung(PATH, 0.8, 0.62, 130), grip = 1.9, power = 60, brake = 60 }
	end
	return {
		venue = true,
		racers = {
			{ who = "mine", drives = { launch(LANE, 1), weave(1, 58) } },
			{ who = "rival", drives = { launch(-LANE, 0.985), weave(-1, 50) } },
		},
		legs = {
			{
				{ kind = "arm", time = 2.8, at = { 5, 3, 25 }, to = { -1, 3.4, 27 }, look = { -7, 2, 0 }, fov = 38, shake = 0.4 },
				{ kind = "arm", time = 2.8, at = { 7.5, 3, 16.5 }, to = { 8, 3, 21 }, look = { -5, 1.8, 0 }, fov = 44, shake = 0.7 },
			},
			{
				{ kind = "arm", time = 2.9, at = { 4, 8, 25 }, to = { -1, 6.4, 26 }, look = { -6, 1.4, -1 }, fov = 40, shake = 0.4 },
				{ kind = "arm", time = 2.7, at = { 3, 2.6, 24 }, to = { -1.5, 3, 25 }, look = { -6, 2, 0 }, fov = 42, shake = 0.7 },
			},
		},
		smoke = "#f4f1ec",
		small = 0.03,
	}
end

-- ---- Your Car: its garage bay --------------------------------------------------------------------

function FILMS.garage(): Film
	local PATH = CardDrive.path({ { 0, 0, -40 }, { 0, 0, 0 }, { 0, 0, 40 } })
	return {
		racers = { { who = "mine", drives = { { kind = "road", path = PATH, from = 40, time = 14.4, speed = { { 0, 0 }, { 80, 0 } } } } } },
		legs = { {
			{ kind = "orbit", time = 4.8, from = 40, till = 20, at = { 29, 7, 0 }, to = { 27, 4.4, 0 }, look = { 0, 2.4, 0 }, fov = 40, shake = 0 },
			{ kind = "orbit", time = 4.8, from = -52, till = -26, at = { 26, 2.8, 0 }, to = { 27, 4.4, 0 }, look = { 0, 2.2, 0 }, fov = 40, shake = 0 },
			{ kind = "orbit", time = 4.8, from = 152, till = 138, at = { 27.5, 6.6, 0 }, to = { 25.5, 5, 0 }, look = { 0, 2.2, 0 }, fov = 40, shake = 0 },
		} },
		set = function(): { any }
			local list, out: { any } = {}, {}
			local W, D, H = 27, 35, 25
			-- The floor: pale polished squares, a painted bay round the car.
			box(out, "Slab", "Block", 0, -0.6, 0, W * 2, 1, D * 2, "#5f6b80")
			for i = 0, 5 do
				for j = 0, 7 do
					box(out, "Tile", "Block", -22.5 + i * 9, -0.05, -31.5 + j * 9, 8.85, 0.1, 8.85, if (i + j) % 2 == 0 then "#aab6c9" else "#8f9cb3")
				end
			end
			for _, e in { -1, 1 } do
				box(out, "Bay", "Block", e * 8.6, 0.03, 0, 0.8, 0.08, 27, "#ffc531")
				box(out, "BayEnd", "Block", 0, 0.03, e * 13.1, 18, 0.08, 0.8, "#ffc531")
			end
			-- Walls: navy below, blue above, a white band between; the roller door at the front.
			local function wall(yaw: number, off: number, wide: number, dress: ({ any }) -> ())
				local q = { x = -math.sin(yaw) * off, y = 0, z = -math.cos(yaw) * off, yaw = yaw, tilt = 0, pieces = {} }
				local o = q.pieces
				box(o, "WallLow", "Block", 0, 4.5, -0.5, wide, 9, 1, "#22407c")
				box(o, "WallHigh", "Block", 0, 17, -0.5, wide, 16, 1, "#4f7fd0")
				box(o, "Band", "Block", 0, 9.2, 0.1, wide, 0.7, 0.4, "#ffffff")
				box(o, "Skirting", "Block", 0, 0.6, 0.1, wide, 1.2, 0.4, "#182c58")
				dress(o)
				table.insert(list, q)
			end
			local function chest(o: { any }, u: number, c: string)
				box(o, "Chest", "Block", u, 4, 2.4, 9, 7, 4.4, c)
				box(o, "ChestTop", "Block", u, 7.7, 2.4, 9.4, 0.5, 4.8, "#20242c", "Metal")
				for j = 0, 4 do
					box(o, "Drawer", "Block", u, 1.5 + j * 1.3, 4.7, 8.2, 1.05, 0.2, c)
					box(o, "Gap", "Block", u, 2.15 + j * 1.3, 4.65, 8.6, 0.25, 0.2, "#182338")
					box(o, "Handle", "Block", u, 1.8 + j * 1.3, 4.95, 6, 0.24, 0.3, "#e9edf3", "Metal")
				end
				for _, e in { -1, 1 } do
					box(o, "Wheel", "Cylinder", u + e * 3.4, 0.45, 4, 0.8, 0.9, 0.9, "#20242c")
				end
			end
			local function rack(o: { any }, u: number)
				for j = 0, 2 do
					box(o, "Shelf", "Block", u, 1 + j * 5.2, 2.2, 13, 0.4, 3.6, "#c9d2de", "Metal")
					for i = 0, 2 do
						box(o, "Tyre", "Cylinder", u - 4.2 + i * 4.2, 3.3 + j * 5.2, 2.2, 2.2, 4, 4, "#22252b", nil, { ry = HALF_PI * 0.12 })
						box(o, "Rim", "Cylinder", u - 4.2 + i * 4.2, 3.3 + j * 5.2, 2.2, 2.3, 2.3, 2.3, if j == 1 then "#ffc531" else "#dfe5ec", "Metal", { ry = HALF_PI * 0.12 })
					end
				end
				for _, e in { -1, 1 } do
					box(o, "Upright", "Block", u + e * 6.6, 7.6, 2.2, 0.5, 15.2, 3.6, "#e5322d", "Metal")
				end
			end
			local function board(o: { any }, u: number)
				box(o, "Pegboard", "Block", u, 14.6, 0.3, 13, 8, 0.4, "#f3f6fa")
				box(o, "PegEdge", "Block", u, 18.8, 0.4, 13.6, 0.5, 0.6, "#ffc531")
				box(o, "PegEdge", "Block", u, 10.4, 0.4, 13.6, 0.5, 0.6, "#ffc531")
				for i = 0, 6 do
					local h = 2.4 + hash(i, 3) * 3
					box(o, "Tool", "Block", u - 5.1 + i * 1.7, 17.6 - h / 2, 0.7, 0.8, h, 0.3, if i % 3 == 0 then "#e5322d" else "#7f8b9b", "Metal")
					box(o, "ToolHead", "Block", u - 5.1 + i * 1.7, 17.6 - h, 0.7, 1.4, 1.1, 0.4, "#3a4350", "Metal")
				end
			end
			wall(0, D, W * 2, function(o)
				-- (Behind the car: the winner's shelf and a chequered stripe.)
				for i = 0, 17 do
					for j = 0, 1 do
						box(o, "Check", "Block", -W + 1.5 + i * 3, 11 + j * 1.5, 0.15, 3, 1.5, 0.3, if (i + j) % 2 == 0 then "#ffffff" else "#17213a")
					end
				end
				chest(o, -13, "#e5322d")
				chest(o, -3, "#e5322d")
				rack(o, 14)
				for i = 0, 2 do
					post(o, "Cup", -15 + i * 5, 14.9, 1.4, 1.2, 1.4, "#ffc531", "Metal")
					box(o, "CupBowl", "Egg", -15 + i * 5, 17.2, 1.4, 2.6, 3, 2.6, "#ffd75e", "Metal")
				end
				box(o, "CupShelf", "Block", -10, 14.6, 1.4, 15, 0.5, 2.6, "#ffffff")
			end)
			wall(math.pi, D, W * 2, function(o)
				for j = 0, 9 do
					box(o, "Door", "Block", 0, 1 + j * 1.9, 0.2, 34, 1.8, 0.7, if j == 6 or j == 7 then "#9fe0ff" else "#e8edf4", if j == 6 or j == 7 then "Glass" else "Metal")
				end
				for _, e in { -1, 1 } do
					box(o, "DoorSide", "Block", e * 17.8, 10, 0.4, 1.4, 20, 1.2, "#ffc531")
				end
				box(o, "DoorTop", "Block", 0, 20.6, 0.6, 37, 1.8, 1.8, "#ffc531")
			end)
			for _, e in { -1, 1 } do
				wall(e * HALF_PI, W, D * 2, function(o)
					board(o, -16)
					chest(o, -16, "#1e63c6")
					rack(o, 6)
					board(o, 24)
					chest(o, 24, "#e5322d")
				end)
			end
			-- The ceiling and its long lamps.
			box(out, "Ceiling", "Block", 0, H + 0.5, 0, W * 2, 1, D * 2, "#2a4684")
			for _, u in { -14, 0, 14 } do
				box(out, "LampHood", "Block", u, H - 1, 0, 3.4, 0.8, 52, "#dfe6f0", "Metal")
				box(out, "Lamp", "Block", u, H - 1.5, 0, 2.2, 0.4, 50, "#ffffff", "Neon")
			end
			table.insert(list, section(out))
			return list
		end,
		small = 0.008,
		least = 0.012,
		shape = 0.86,
		smoke = "#ffffff",
		look = { top = "#2a4684", low = "#4f7fd0", ambient = "#b4bccb", light = "#fff6e6", dir = { -0.45, -1, -0.6 }, fog = "#4f7fd0", near = 400, far = 900 },
	}
end

-- What the six venues look like (as the race's own sky there).
local SUN = { -0.5, -1, -0.45 }
RaceFilms.VENUES = {
	main = { mark = "#707177", top = "#3d9bff", low = "#d4ecff", ambient = "#aab3c4", light = "#fff2da", dir = SUN, fog = "#cfe6f7", near = 220, far = 1000 },
	beach = { mark = "#6c6963", top = "#1f9bf5", low = "#c9f3ff", ambient = "#b0bac6", light = "#fff1d0", dir = SUN, fog = "#cdefff", near = 260, far = 1300 },
	desert = { mark = "#6d5a45", top = "#3f8fe0", low = "#ffd9a8", ambient = "#b8a99e", light = "#ffe2b4", dir = SUN, fog = "#f5cfa4", near = 260, far = 1300 },
	snow = { mark = "#697079", top = "#6fa9de", low = "#eef6fd", ambient = "#b2bccb", light = "#fff6ea", dir = SUN, fog = "#e6f0f8", near = 200, far = 1000 },
	farm = { mark = "#74746f", top = "#45a2f2", low = "#dff2ff", ambient = "#adb6bd", light = "#fff0cc", dir = SUN, fog = "#d6ebf5", near = 240, far = 1200 },
	docks = { mark = "#707177", top = "#4f92d4", low = "#dbe9f3", ambient = "#aab3c0", light = "#fff0dc", dir = SUN, fog = "#cfdfeb", near = 220, far = 1100 },
} :: { [string]: Look }
-- What slides best at each: the car on This Week's card, its paint and what its tyres throw up.
RaceFilms.WEEK = {
	main = { car = "kaze", color = "#ffd21f", smoke = "#f4f1ec" },
	beach = { car = "stallion", color = "#ff3b4e", smoke = "#f7ecd2" },
	desert = { car = "buggy", color = "#ff7a1a", smoke = "#e6b98a" },
	snow = { car = "rally", color = "#1e88ff", smoke = "#ffffff" },
	farm = { car = "bandit", color = "#e5322d", smoke = "#e3cfa6" },
	docks = { car = "hayate", color = "#ff7a00", smoke = "#eef1f4" },
} :: { [string]: { car: string, color: string, smoke: string } }

local made: { [string]: Film } = {}
RaceFilms.IDS = { "career", "tracks", "week", "free", "next", "garage" }
function RaceFilms.get(id: string): Film
	if not made[id] then
		made[id] = FILMS[id]()
	end
	return made[id]
end

-- The whole film: the first car's own (with its cameras), and the others beside it, frame for
-- frame. `cars` are the racers' measures (CardDrive.Car), in their order.
function RaceFilms.shoot(def: Film, cars: { any }, rest: (() -> ())?): { any }
	local all = {}
	for n, r in def.racers do
		local legs = {}
		for k, shots in def.legs do
			table.insert(legs, { drive = r.drives[k], shots = shots })
		end
		table.insert(all, CardDrive.film(cars[n], legs, rest))
	end
	return all
end

-- ---- Smoke ---------------------------------------------------------------------------------------
-- A ViewportFrame draws no particles, so the smoke is flat pictures turned to the camera. Where each
-- puff is at any moment follows from where and when it was made, so a film's smoke is worked out once.

export type Puff = { at: number, p: vector, v: vector, life: number, size: number, turn: number }
RaceFilms.PUFFS = 44 -- the most there ever are at once
local LIFE = 1.15
-- Puffs off the sliding (or spinning) back tyres of a film's cars, in the order they're made.
function RaceFilms.puffs(films: { any }, cars: { any }, drives: { { any } }): { Puff }
	local out: { Puff } = {}
	local most = math.floor(RaceFilms.PUFFS / LIFE / #films) -- a second, from each car
	local every = 60 / most
	for n, film in films do
		local owed = n * 0.37
		local shot = 0
		for i, f in film.car do
			if film.shot[i] == nil then
				break
			end
			if film.shot[i] ~= shot then
				shot = film.shot[i]
			end
			local spin = f.push > 24 and f.speed > 4 and f.speed < 46
			if (f.slip > 8 or spin) and not f.air then
				owed += 1 / every
				if owed >= 1 then
					owed -= 1
					local k = #out
					local side = if k % 2 == 0 then 1 else -1
					local r1, r2 = hash(k, 1) - 0.5, hash(k, 2) - 0.5
					table.insert(out, {
						at = i,
						p = f.p + f.x * (side * cars[n].half) + f.z * (cars[n].back - 0.6) + f.y * 0.9,
						v = f.v * 0.16 + vector.create(r1 * 7, 2.6 + r2 * 1.6, r2 * 7),
						life = LIFE * (0.8 + hash(k, 3) * 0.2),
						size = 3.4 * (0.85 + hash(k, 4) * 0.4),
						turn = hash(k, 5) * 6.28,
					})
				end
			end
		end
	end
	table.sort(out, function(a, b)
		return a.at < b.at
	end)
	return out
end
-- Where a puff is `age` seconds after it was made, how big, and how clear (1 = not there).
function RaceFilms.puff(q: Puff, age: number): (vector, number, number)
	local u = age / q.life
	local p = q.p + q.v * ((1 - math.exp(-1.7 * age)) / 1.7)
	local size = q.size + 11 * (1 - (1 - u) * (1 - u))
	return vector.create(p.x, math.max(p.y, size * 0.3), p.z), size, 1 - 0.78 * math.min(1, u * 9) * (1 - u) ^ 1.3
end

-- A colour `d` studs off, melted into the distance (as three numbers 0 to 1, in and out).
function RaceFilms.haze(look: Look, d: number): number
	return math.clamp((d - look.near) / (look.far - look.near), 0, 1) * 0.72
end

return RaceFilms
