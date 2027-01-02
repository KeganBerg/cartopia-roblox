--!strict
-- The prize cards' films (shared/CardFilms) of the secrets of the night: the Midnight Museum, the
-- Hollow Peak Tunnel, the Phantom's highway, the crop circles, the lantern lane, Blackgull's yard, the
-- Old Town's square, the glacier's tunnel, the Temple of the Sun. Each gives its film when it's asked
-- for.

local HALF_PI = math.pi / 2

return function(Films: any): { [string]: () -> any }
	local shared = Films.shared
	local CardDrive = shared("CardDrive")
	local Kit = shared("IslandKit")
	local worth, box, post, span, hash = Films.worth, Kit.box, Kit.post, Kit.span, Kit.hash
	local near = { lod = "near" }
	local OUT = {} :: { [string]: () -> any }

	local function mix(l: { [string]: any }, more: { [string]: any }?): any
		for k, v in more or {} do
			l[k] = v
		end
		return l
	end
	local function indoor(ambient: string, fog: string, from: number, to: number, more: { [string]: any }?): any
		return mix({ ambient = ambient, brightness = 0, exposure = 0, bloom = 0.5, threshold = 1.25, saturation = 0.12, contrast = 0.12, fog = fog, fogStart = from, fogEnd = to }, more)
	end
	local function night(more: { [string]: any }?): any
		return mix({
			phase = 0.5,
			ambient = "#5f6892",
			ground = "#343a58",
			hemi = 3,
			sun = "#a9bcf0",
			sunPower = 2.3,
			sunDir = { 0.6, 0.6, 0.4 },
			sky = "#2a3158",
			skyTop = "#0c1230",
			fog = "#232a4c",
			fogStart = 160,
			fogEnd = 900,
			exposure = 0.1,
			saturation = 0.12,
			contrast = 0.12,
		}, more)
	end
	local function section(pieces: { any }): any
		return { x = 0, y = 0, z = 0, yaw = 0, tilt = 0, pieces = pieces }
	end
	local function hills(out: { any }, r: number, y: number, hex: string, mat: string)
		for k = 0, 13 do
			local an = k / 14 * math.pi * 2
			local w = r * (0.7 + 0.4 * hash(k, 35))
			box(out, "Hill", "Egg", math.cos(an) * r * 1.05, y - 12, math.sin(an) * r * 1.05, w, r * (0.16 + 0.16 * hash(k, 37)), w * 0.7, hex, mat, { lod = "near", ry = an })
		end
	end
	-- A lit block of a city: a tower with its windows on.
	local function tower(out: { any }, k: number, x: number, z: number, w: number, h: number, d: number, yaw: number, hex: string)
		box(out, "Tower", "Block", x, h / 2, z, w, h, d, hex, "Concrete", { lod = "near", ry = yaw })
		for j = 1, math.floor(h / 13) - 1 do
			if hash(k, j) > 0.3 then
				local c = if hash(k, j + 50) < 0.65 then "#ffd58f" else "#bfe0ff"
				box(out, "Lit", "Block", x, j * 13 + 3, z, w * 0.84, 4.4, d + 0.5, c, "Neon", { lod = "near", ry = yaw })
				box(out, "Lit", "Block", x, j * 13 + 3, z, w + 0.5, 4.4, d * 0.84, c, "Neon", { lod = "near", ry = yaw })
			end
		end
	end

	-- The Nightglass: once round the Grand Hall in the dark, out of the front doors, down the steps and
	-- away round the fountain.
	function OUT.museum()
		local Museum = shared("Museum")
		local P = Museum.P + 0.35
		local ring: { { number } } = {}
		Films.arc(ring, 0, -5, 14.5, 95, 480, P)
		local HALL = CardDrive.path(ring)
		local pts: { { number } } = {}
		for v = -30, 80, 10 do
			table.insert(pts, { 0, P, v })
		end
		for _, q in { { 0, 4, 85 }, { 0, 2.8, 91 }, { 0, 1.6, 97 }, { -2, 0.5, 103 }, { -9, 0.4, 112 }, { -18, 0.4, 122 }, { -25, 0.4, 135 }, { -27, 0.4, 150 }, { -21, 0.4, 168 }, { -10, 0.4, 186 }, { 6, 0.4, 202 }, { 28, 0.4, 212 }, { 60, 0.4, 216 }, { 100, 0.4, 216 }, { 150, 0.4, 216 } } do
			table.insert(pts, q)
		end
		local AWAY = CardDrive.path(pts)
		return {
			id = "museum",
			car = "nightglass",
			key = 0.9,
			beam = "#dfeaff",
			smoke = "#c8d0e6",
			drive = { kind = "road", path = HALL, drift = CardDrive.drifts(HALL, 0.6), from = 6, time = 4.2, speed = { { 0, 18 } }, grip = 1.35, power = 40 },
			shots = {
				{ kind = "orbit", time = 4, from = -106, till = -82, at = { 13.5, 2.1, 0 }, to = { 12.82, 2.21, 0 }, look = { 0, 2, 0 }, fov = 46, shake = 0.8 },
			},
			more = {
				{
					drive = { kind = "road", path = AWAY, drift = CardDrive.drifts(AWAY, 0.6), from = 10, time = 8.2, speed = CardDrive.pace(AWAY, 50, 1.3), grip = 1.45, power = 44 },
					shots = {
						{ kind = "orbit", time = 2, from = -130, till = -172, at = { 19, 12.5, 0 }, to = { 18.05, 10.62, 0 }, look = { 0, 1, -1 }, fov = 36, shake = 0.4 },
						{ kind = "orbit", time = 3, from = -118, till = -82, at = { 19, 5.5, 0 }, to = { 18.05, 4.67, 0 }, look = { 0, 2, -1 }, fov = 34, shake = 0.6 },
						{ kind = "orbit", time = 3, from = -28, till = -58, at = { 16.5, 3.2, 0 }, to = { 14.19, 3.52, 0 }, look = { 0, 2.2, 0 }, fov = 41, shake = 0.5 },
					},
				},
			},
			set = function()
				local list = {}
				local q = Films.real(list, Museum.pieces(), nil, function(p: any): boolean
					-- (Four busts stand where it goes round.)
					if math.abs(math.abs(p.u) - 22) < 3.5 and (math.abs(p.v - 12) < 3.5 or math.abs(p.v + 22) < 3.5) and p.y > 4.2 and p.y < 24 then
						return false
					end
					local door = math.abs(p.u) < 9 and p.v > 24 and p.v < 72 and p.h > 4 and p.h < 16
					return worth(p) and not door and not string.find(p.n, "Rope") and p.n ~= "Tape" and p.n ~= "TapePost" and p.n ~= "Desk" and p.tier ~= "faronly"
				end)
				Films.sweep(q, HALL, 6)
				Films.sweep(q, AWAY, 6)
				local out: { any } = {}
				box(out, "Street", "Block", 0, -2, 0, 1400, 4, 1400, "#3a3f4d", "Asphalt", near)
				box(out, "Plaza", "Block", 0, -1.6, 60, 330, 4, 226, "#a39c90", "Concrete", near)
				for k = -6, 6 do
					box(out, "Dash", "Block", k * 24, 0.04, 218, 12, 0.08, 0.7, "#e9e3d0", "SmoothPlastic", near)
				end
				for k = 0, 21 do
					local e = if k < 11 then 1 else -1
					local a = (k % 11 - 5) * 74
					if e > 0 then
						tower(out, k, a, 300 + 20 * hash(k, 3), 62, 70 + 130 * hash(k, 5), 60, 0, ({ "#6b7590", "#7d6f77", "#5d6a80" })[k % 3 + 1])
					elseif math.abs(a) > 150 then
						tower(out, k, a, 30 * hash(k, 3), 62, 70 + 130 * hash(k, 5), 60, 0, ({ "#6b7590", "#7d6f77", "#5d6a80" })[k % 3 + 1])
					end
				end
				for k = -4, 4 do
					for _, v in { 178, 246 } do
						if k ~= 0 then
							post(out, "StreetLamp", k * 36, 0, v, 15, 0.6, "#2c3440", "Metal", near)
							box(out, "StreetGlobe", "Ball", k * 36, 15.6, v, 2, 2, 2, "#ffe2b0", "Neon", { lod = "near", light = { range = 44, brightness = 1.3, colour = "#ffd59a" } })
						end
					end
				end
				-- (Moonlight down through the dome over the hall.)
				box(out, "MoonShaft", "Ball", 0, 26, -6, 1, 1, 1, "#cfe0ff", "Neon", { lod = "near", t = 1, light = { range = 60, brightness = 1.6, colour = "#a9c4ff" } })
				box(out, "PorchLamp", "Ball", 0, 26, 70, 1, 1, 1, "#ffe2b0", "Neon", { lod = "near", t = 1, light = { range = 60, brightness = 1.4, colour = "#ffd59a" } })
				table.insert(list, section(out))
				return list
			end,
			look = night({ ambient = "#727ba8", sunDir = { 0.35, 0.6, 0.7 }, fogStart = 220, fogEnd = 1100 }),
		}
	end

	-- The Nightrunner: in at the Hollow Peak Tunnel's west mouth and flat out under its sodium lamps.
	function OUT.midnight()
		local Road, Land = shared("OldRoad"), shared("Landscape")
		local T = Land.TUNNEL
		local X, Z = T.x0, T.z0
		local Y, FALL = 0, 0
		do
			-- (Its deck's top where the car comes in, and how it falls away from there.)
			for _, p in Road.pieces("summer") do
				if p.n == "Deck" then
					FALL = math.abs(p.r[6] / p.r[5])
					Y = p.y + 1.5 + FALL * T.len / 2
					break
				end
			end
		end
		local pts: { { number } } = {}
		for s = -170, 640, 16 do
			table.insert(pts, { T.ax * s, -FALL * math.max(0, s), T.az * s })
		end
		local PATH = CardDrive.path(pts)
		return {
			id = "midnight",
			car = "nightrunner",
			key = 1.2,
			beam = "#fff0cc",
			drive = { kind = "road", path = PATH, from = 30, time = 11.6, speed = { { 0, 55 } }, drift = { { 200, 0 }, { 250, 0.42 }, { 315, -0.42 }, { 390, 0.45 }, { 475, -0.42 }, { 560, 0.3 }, { 620, 0 } }, line = { { 0, 0 }, { 220, 0 }, { 280, 4 }, { 350, -4 }, { 430, 4.5 }, { 520, -3 }, { 600, 0 } }, grip = 1.5, power = 50, bumps = 0.02 },
			shots = {
				{ kind = "orbit", time = 2.7, from = -118, till = -142, at = { 16.5, 5.5, 0 }, to = { 15.67, 4.67, 0 }, look = { 0, 2, -1 }, fov = 40, shake = 0.6 },
				{ kind = "orbit", time = 2.8, from = -154, till = -130, at = { 16.5, 12.5, 0 }, to = { 15.67, 10.62, 0 }, look = { 0, 1, -1 }, fov = 41, shake = 0.4 },
				{ kind = "orbit", time = 3, from = -28, till = -70, at = { 13.5, 3.2, 0 }, to = { 12.82, 3.36, 0 }, look = { 0, 2, 0 }, fov = 49, shake = 0.8 },
				{ kind = "orbit", time = 2.9, from = -22, till = -46, at = { 16.5, 3.2, 0 }, to = { 14.19, 3.52, 0 }, look = { 0, 2.2, 0 }, fov = 41, shake = 0.5 },
			},
			set = function()
				local list = {}
				local q = Films.real(list, Road.pieces("summer"), nil, worth, X, Y, Z)
				Films.sweep(q, PATH, 9)
				local out: { any } = {}
				local yaw = math.atan2(T.ax, T.az)
				local lx, lz = T.az, -T.ax
				local function at(s: number, o: number): (number, number)
					return T.ax * s + lx * o, T.az * s + lz * o
				end
				local function slab(n: string, s: number, o: number, y: number, w: number, h: number, d: number, c: string, m: string)
					local x, z = at(s, o)
					box(out, n, "Block", x, y, z, w, h, d, c, m, { lod = "near", ry = yaw })
				end
				-- The road up to it, and the mountain it runs into.
				slab("Road", -130, 0, -0.62, 24, 1.2, 262, "#5b5e66", "Asphalt")
				slab("Verge", -130, 0, -2.75, 700, 4, 262, "#3f4d3a", "Grass")
				for k = 0, 11 do
					slab("Dash", -12 - k * 20, 0, 0.02, 0.6, 0.06, 9, "#e8bd3a", "SmoothPlastic")
				end
				for _, e in { -11.2, 11.2 } do
					slab("EdgeLine", -130, e, 0.02, 0.5, 0.06, 260, "#e9e3d0", "SmoothPlastic")
				end
				for k = 0, 27 do
					local o = (k - 13.5) * 26
					o += if math.abs(o) < 34 then 0 elseif o > 0 then 26 else -26
					local side = math.abs(o) < 34
					local x, z = at((if side then 70 else 40) + 30 * hash(k, 3), o)
					box(out, "Mountain", "Block", x, if side then 92 else 34, z, 48, if side then 90 else 90 + 70 * hash(k, 5), 80, if k % 2 == 0 then "#4d525c" else "#565b66", "Rock", { lod = "near", ry = yaw + (hash(k, 7) - 0.5) * (if side then 0.2 else 0.9) })
				end
				for k = 0, 33 do
					local e = if k % 2 == 0 then 1 else -1
					local x, z = at(-20 - hash(k, 13) * 210, e * (30 + hash(k, 15) * 110))
					box(out, "Tree", "Model", x, -0.8, z, 1, 1, 1, "#3c5a3a", nil, { tree = "pine", sc = 1.3 + 0.9 * hash(k, 9), ry = k, lod = "both", season = "summer" })
				end
				-- (Its own sodium lamps, closer than the road's old ones, so the car's never lost.)
				for s = 14, 566, 34 do
					local x, z = at(s, 0)
					box(out, "Sodium", "Block", x, 17.4, z, 2.2, 0.5, 5, "#ffc46b", "Neon", { lod = "near", ry = yaw, light = { range = 46, brightness = 0.7, colour = "#ffa53e" } })
				end
				table.insert(list, section(out))
				return list
			end,
			look = indoor("#7f7a8c", "#14141f", 110, 460, { exposure = -0.1, early = 1.4 }),
		}
	end

	-- The Highway Phantom: midnight, flat out down the highway to the city past Danny's cross.
	function OUT.phantom()
		local pts: { { number } } = {}
		for s = -40, 1500, 40 do
			table.insert(pts, { math.sin(s / 190) * 46, 0, s })
		end
		local PATH = CardDrive.path(pts)
		return {
			id = "phantom",
			car = "hwyphantom",
			beam = "#d6f4ff",
			smoke = "#bfe9ff",
			spray = true,
			drive = { kind = "road", path = PATH, from = 40, time = 11.8, speed = { { 0, 104 } }, drift = { { 230, 0 }, { 340, 0.5 }, { 440, -0.35 }, { 520, 0 }, { 690, 0 }, { 780, -0.5 }, { 880, 0.35 }, { 960, 0 } }, line = { { 0, -7 }, { 260, -7 }, { 420, 7 }, { 700, 7 }, { 860, -7 }, { 1200, 0 } }, grip = 1.7, power = 60 },
			shots = {
				{ kind = "orbit", time = 2.6, from = -88, till = -46, at = { 13.5, 2.1, 0 }, to = { 12.82, 2.21, 0 }, look = { 0, 2, 0 }, fov = 48, shake = 0.8 },
				{ kind = "orbit", time = 3.2, from = -118, till = -88, at = { 16.5, 3.2, 0 }, to = { 15.67, 2.72, 0 }, look = { 0, 2, -1 }, fov = 40, shake = 0.6 },
				{ kind = "orbit", time = 2.9, from = -148, till = -112, at = { 19, 12.5, 0 }, to = { 18.05, 10.62, 0 }, look = { 0, 1, -1 }, fov = 37, shake = 0.4 },
				{ kind = "orbit", time = 2.9, from = -28, till = -58, at = { 16.5, 3.2, 0 }, to = { 14.19, 3.52, 0 }, look = { 0, 2.2, 0 }, fov = 41, shake = 0.5 },
			},
			set = function()
				local list = {}
				local out: { any } = {}
				local HALF = 26
				for s = 0, PATH.len - 14, 12 do
					local a, ta = CardDrive.on(PATH, s)
					local b, tb = CardDrive.on(PATH, s + 12)
					local la, lb = CardDrive.left(ta), CardDrive.left(tb)
					span(out, "Deck", "Block", { a.x, -1, a.z }, { b.x, -1, b.z }, HALF * 2, 2, "#4b4f5a", "Asphalt", near)
					local k = math.floor(s / 12 + 0.5)
					for _, e in { -1, 1 } do
						local function rail(o: number, y: number, w: number, h: number, n: string, c: string, m: string, x: any?)
							span(out, n, "Block", { a.x + la.x * o * e, y, a.z + la.z * o * e }, { b.x + lb.x * o * e, y, b.z + lb.z * o * e }, w, h, c, m, x or near)
						end
						rail(HALF - 0.6, 0.8, 1.6, 1.7, "Parapet", "#8d929c", "Concrete")
						rail(HALF - 0.6, 2.3, 0.4, 0.5, "Rail", "#b7bec8", "Metal")
						rail(HALF - 3.4, 0.03, 0.6, 0.06, "EdgeLine", "#f0ece0", "SmoothPlastic")
						if k % 2 == 0 then
							rail(HALF / 2 + 0.6, 0.03, 0.6, 0.06, "LaneDash", "#f0ece0", "SmoothPlastic")
						end
						rail(0.7, 0.03, 0.45, 0.06, "MiddleLine", "#e8bd3a", "SmoothPlastic")
						if k % 7 == 3 and (k // 7) % 2 == (if e > 0 then 0 else 1) then
							local x, z = a.x + la.x * (HALF + 0.4) * e, a.z + la.z * (HALF + 0.4) * e
							local ix, iz = a.x + la.x * (HALF - 9) * e, a.z + la.z * (HALF - 9) * e
							post(out, "LampPost", x, 0, z, 26, 0.9, "#4d5563", "Metal", near)
							span(out, "LampArm", "Block", { x, 26, z }, { ix, 27, iz }, 0.6, 0.6, "#4d5563", "Metal", near)
							box(out, "LampHead", "Block", ix, 26.6, iz, 3.4, 0.7, 3.4, "#dff2ff", "Neon", { lod = "near", ry = math.atan2(ta.x, ta.z), light = { range = 60, brightness = 1.6, colour = "#cfe6ff" } })
						end
					end
					if k % 9 == 0 then
						box(out, "Pier", "Block", a.x, -26, a.z, 34, 48, 6, "#6d727d", "Concrete", { lod = "near", ry = math.atan2(ta.x, ta.z) })
					end
				end
				-- Danny's memorial against the parapet, its candles lit.
				local Props = shared("QuestProps")
				for _, g in Props.build("summer") do
					if (g.key or g.id or g.name) == "memorial:danny" then
						local p, t = CardDrive.on(PATH, 282)
						local l = CardDrive.left(t)
						Films.real(list, g.pieces, { x = p.x + l.x * 21, y = 0, z = p.z + l.z * 21, yaw = math.atan2(-l.x, -l.z) }, nil)
						box(out, "Candle", "Ball", p.x + l.x * 19.6, 1.2, p.z + l.z * 19.6, 0.5, 0.5, 0.5, "#ffc46b", "Neon", { lod = "near", light = { range = 18, brightness = 1.6, colour = "#ffb35a" } })
					end
				end
				-- The valley under it, and Velora's lights ahead.
				box(out, "Valley", "Block", 0, -52, 700, 5000, 4, 5000, "#26324a", "Grass", near)
				for k = 0, 79 do
					local e = if k % 2 == 0 then 1 else -1
					local z = 60 + hash(k, 3) * 2300
					local x = e * (130 + hash(k, 5) * 620)
					local big = if z > 1300 then 1.7 else 1
					local w = 50 + 30 * hash(k, 7)
					tower(out, k, x, z, w, (90 + 170 * hash(k, 9)) * big, 50 + 30 * hash(k, 11), hash(k, 13) * 1.5, ({ "#4d5878", "#5b5170", "#44546e" })[k % 3 + 1])
				end
				table.insert(list, section(out))
				return list
			end,
			look = night({ moon = 0.8, sunDir = { -0.5, 0.6, -0.6 }, fogStart = 300, fogEnd = 1900, ambient = "#66719c" }),
		}
	end

	-- The Starseeker: round a crop circle that's still glowing, and up off the field into the stars.
	function OUT.circle()
		local lap: { { number } } = { { 70, 0, -190 }, { 66, 0, -150 }, { 60, 0, -110 }, { 54, 0, -74 } }
		Films.arc(lap, 0, 0, 58, -38, 190)
		local LAP = CardDrive.path(lap)
		local up: { { number } } = {}
		for k = 0, 16 do
			local an = math.rad(-60 + k * 11)
			local r = 140 + k * 6
			table.insert(up, { math.cos(an) * r, 9 + k * 2.6 + k * k * 0.3, math.sin(an) * r })
		end
		local FLY = CardDrive.path(up)
		return {
			id = "circle",
			car = "starseeker",
			key = 3,
			beam = "#bff6ff",
			smoke = "#e6d49a",
			trail = "#9ff2ff",
			drive = { kind = "road", path = LAP, drift = CardDrive.drifts(LAP, 0.8), from = 14, time = 6.2, speed = CardDrive.pace(LAP, 60, 1.3), grip = 1.4, power = 40, bumps = 0.08 },
			shots = {
				{ kind = "orbit", time = 2.8, from = -88, till = -46, at = { 13.5, 2.1, 0 }, to = { 12.82, 2.21, 0 }, look = { 0, 2, 0 }, fov = 49, shake = 0.8 },
				{ kind = "orbit", time = 3.2, from = -130, till = -154, at = { 16.5, 3.2, 0 }, to = { 15.67, 2.72, 0 }, look = { 0, 2, -1 }, fov = 40, shake = 0.6 },
			},
			more = {
				{
					drive = { kind = "air", path = FLY, from = 20, time = 6.2, speed = { { 0, 54 }, { 200, 62 }, { 400, 76 } }, power = 60 },
					shots = {
						{ kind = "orbit", time = 2.9, from = -148, till = -112, at = { 19, 12.5, 0 }, to = { 18.05, 10.62, 0 }, look = { 0, 1, -1 }, fov = 42, shake = 0.4 },
						{ kind = "orbit", time = 3.1, from = -28, till = -58, at = { 16.5, 3.2, 0 }, to = { 14.19, 3.52, 0 }, look = { 0, 2.2, 0 }, fov = 44, shake = 0.5 },
					},
				},
			},
			set = function()
				local out: { any } = {}
				local function clear(x: number, z: number): boolean
					local r = math.sqrt(x * x + z * z)
					if r < 78 and r > 40 or r < 26 then
						return true
					end
					for k = 0, 5 do
						local an = k / 6 * math.pi * 2 + 0.3
						if (x - math.cos(an) * 104) ^ 2 + (z - math.sin(an) * 104) ^ 2 < 15 * 15 then
							return true
						end
					end
					local _, s = nil, CardDrive.near(LAP, x, z)
					local p = CardDrive.on(LAP, s)
					return (p.x - x) ^ 2 + (p.z - z) ^ 2 < 21 * 21
				end
				box(out, "Field", "Block", 0, -2, 0, 1400, 4, 1400, "#8a7038", "Grass", near)
				-- The wheat, standing in its drills all round what's been pressed flat.
				for x = -230, 230, 7 do
					local from: number? = nil
					for z = -240, 240, 5 do
						local free = z < 240 and not clear(x, z) and x * x + z * z < 236 * 236
						if free and not from then
							from = z
						elseif (not free or z - (from or z) >= 60) and from then
							local n = math.floor(x + (from :: number))
							box(out, "Wheat", "Block", x, 1.5, ((from :: number) + z) / 2, 6.7, 3.2 + 0.5 * hash(n, 3), z - (from :: number), if n % 3 == 0 then "#c9a24a" elseif n % 3 == 1 then "#d6b05a" else "#bd9540", "Grass", near)
							from = if free then z else nil
						end
					end
				end
				-- The rings, still aglow.
				local function ring(cx: number, cz: number, r: number, w: number, c: string, neon: boolean)
					local n = math.max(12, math.floor(r * 0.9))
					for k = 0, n - 1 do
						local a = (k + 0.5) / n * math.pi * 2
						box(out, if neon then "Glow" else "Flat", "Block", cx + math.cos(a) * r, if neon then 0.12 else 0.05, cz + math.sin(a) * r, w, 0.16, 2 * r * math.tan(math.pi / n) + 0.2, c, if neon then "Neon" else "Grass", { lod = "near", ry = -a })
					end
				end
				ring(0, 0, 42, 1, "#8ff0ff", true)
				ring(0, 0, 74, 1, "#8ff0ff", true)
				ring(0, 0, 22, 1.2, "#8ff0ff", true)
				for k = 0, 5 do
					local an = k / 6 * math.pi * 2 + 0.3
					ring(math.cos(an) * 104, math.sin(an) * 104, 11, 1, "#8ff0ff", true)
				end
				for k = 0, 7 do
					local an = k / 8 * math.pi * 2
					box(out, "GlowLamp", "Ball", math.cos(an) * 42, 0.6, math.sin(an) * 42, 0.6, 0.6, 0.6, "#8ff0ff", "Neon", { lod = "near", t = 1, light = { range = 40, brightness = 1.2, colour = "#7fe6ff" } })
				end
				-- A farm's lit windows, trees and hills round the field, a big sky over it.
				for k = 0, 44 do
					local an, d = hash(k, 3) * 6.283, 262 + 120 * hash(k, 5)
					box(out, "Tree", "Model", math.cos(an) * d, -0.3, math.sin(an) * d, 1, 1, 1, "#3c5a3a", nil, { tree = if k % 3 == 0 then "pine" else "oak", sc = 1.3 + 0.8 * hash(k, 9), ry = k, lod = "both", season = "summer" })
				end
				hills(out, 620, 0, "#34463a", "Grass")
				for k = 0, 129 do
					local an, e = hash(k, 21) * 6.283, 0.08 + 1.2 * hash(k, 23)
					local sz = 3 + 5 * hash(k, 25)
					box(out, "Star", "Ball", math.cos(an) * math.cos(e) * 1500, math.sin(e) * 1500, math.sin(an) * math.cos(e) * 1500, sz, sz, sz, "#e6f0ff", "Neon", near)
				end
				return { section(out) }
			end,
			look = night({ moon = 2, lift = 0.7, ambient = "#6c7cab", fogStart = 400, fogEnd = 5000, sunDir = { -0.6, 0.6, 0.45 } }),
		}
	end

	-- The Wisp: down the old mill's lane from lantern to lantern.
	function OUT.lantern()
		local Farm = shared("FarmProps")
		local pts: { { number } } = {}
		for s = 0, 640, 26 do
			table.insert(pts, { math.sin(s / 62) * 26, 0, s })
		end
		local PATH = CardDrive.path(pts)
		return {
			id = "lantern",
			car = "wisp",
			beam = "#c9ffe9",
			smoke = "#c4b48e",
			spray = true,
			drive = { kind = "road", path = PATH, drift = CardDrive.drifts(PATH, 0.7), from = 14, time = 11.8, speed = CardDrive.pace(PATH, 52, 1.15), grip = 1.35, power = 40, bumps = 0.12 },
			shots = {
				{ kind = "orbit", time = 2.8, from = 148, till = 112, at = { 19, 12.5, 0 }, to = { 18.05, 10.62, 0 }, look = { 0, 1, -1 }, fov = 34, shake = 0.4 },
				{ kind = "orbit", time = 3, from = 92, till = 120, at = { 16.5, 9, 0 }, to = { 15.67, 8.1, 0 }, look = { 0, 1.6, 0 }, fov = 41, shake = 0.6 },
				{ kind = "orbit", time = 3, from = 40, till = 16, at = { 13.5, 2.1, 0 }, to = { 12.82, 2.21, 0 }, look = { 0, 2, 0 }, fov = 46, shake = 0.8 },
				{ kind = "orbit", time = 2.9, from = 16, till = 40, at = { 16.5, 3.2, 0 }, to = { 14.19, 3.52, 0 }, look = { 0, 2.2, 0 }, fov = 40, shake = 0.5 },
			},
			set = function()
				local list = {}
				local out: { any } = {}
				box(out, "Land", "Block", 0, -2.4, 300, 1500, 4, 1500, "#4b5f3c", "Grass", near)
				for s = 0, PATH.len - 8, 6 do
					local a, t = CardDrive.on(PATH, s)
					local b, u = CardDrive.on(PATH, s + 6)
					local la, lb = CardDrive.left(t), CardDrive.left(u)
					span(out, "Lane", "Block", { a.x, -0.4, a.z }, { b.x, -0.4, b.z }, 17, 0.8, "#8c7550", "Ground", near)
					for _, e in { -4, 4 } do
						span(out, "Rut", "Block", { a.x + la.x * e, -0.36, a.z + la.z * e }, { b.x + lb.x * e, -0.36, b.z + lb.z * e }, 2.6, 0.8, "#75603f", "Ground", near)
					end
					local k = math.floor(s / 6 + 0.5)
					for _, e in { -1, 1 } do
						local o = 13.5 * e
						if k % 2 == 0 then
							post(out, "FencePost", a.x + la.x * o, -0.4, a.z + la.z * o, 4.4, 0.8, "#6d5336", "Wood", near)
						end
						for _, y in { 1.5, 3.1 } do
							span(out, "FenceRail", "Block", { a.x + la.x * o, y, a.z + la.z * o }, { b.x + lb.x * o, y, b.z + lb.z * o }, 0.3, 0.6, "#7d6142", "Wood", near)
						end
					end
				end
				-- The five lamp sites' own lantern, lit, on alternate sides all down the lane.
				local site: any, lit: any = nil, nil
				for _, g in shared("QuestProps").build("summer") do
					local id = g.key or g.id or g.name
					if id == "lampSite:gate" then
						site = g
					elseif id == "lampLit:gate" then
						lit = g
					end
				end
				for k = 0, 10 do
					local s = 34 + k * 58
					if s < PATH.len then
						local p, t = CardDrive.on(PATH, s)
						local l = CardDrive.left(t)
						local e = if k % 2 == 0 then 1 else -1
						local x, z = p.x + l.x * 11.6 * e, p.z + l.z * 11.6 * e
						if site and lit then
							for _, g in { site, lit } do
								Films.real(list, g.pieces, { x = x, y = -0.5, z = z, yaw = math.atan2(-l.x * e, -l.z * e) }, function(q: any): boolean
									return string.find(q.n, "^Lamp") ~= nil or string.find(q.n, "^Lantern") ~= nil
								end)
							end
						end
						box(out, "LanternLight", "Ball", x, 3.4, z, 0.8, 0.8, 0.8, "#aaffe0", "Neon", { lod = "near", light = { range = 40, brightness = 1.8, colour = "#8ff5cf" } })
					end
				end
				-- The farms it goes by.
				for i, q in { { "windmill", -72, 170, 1.2 }, { "farm", 82, 330, -1.4 }, { "orchard", -84, 460, 1.5 }, { "dairy", 88, 80, -1.6 } } do
					local kind, x, z, yaw = q[1] :: string, q[2] :: number, q[3] :: number, q[4] :: number
					Films.sweep(Films.real(list, Farm.pieces(kind, i + 2, "summer"), { x = x, y = -0.9, z = z, yaw = yaw }, worth), PATH, 14)
				end
				for k = 0, 69 do
					local e = if k % 2 == 0 then 1 else -1
					local s = hash(k, 3) * PATH.len
					local p = CardDrive.on(PATH, s)
					local d = 60 + 190 * hash(k, 5)
					if hash(k, 7) > 0.2 then
						box(out, "Tree", "Model", p.x + d * e * (if hash(k, 11) < 0.3 then 0.52 else 1.4), -0.6, p.z, 1, 1, 1, "#3c5a3a", nil, { tree = if k % 3 == 0 then "pine" else "oak", sc = 1 + 0.7 * hash(k, 9), ry = k, lod = "both", season = "summer" })
					end
				end
				for k = 0, 59 do
					-- (Fireflies.)
					local p, t = CardDrive.on(PATH, hash(k, 31) * PATH.len)
					local l = CardDrive.left(t)
					local o = (hash(k, 33) - 0.5) * 60
					box(out, "Firefly", "Ball", p.x + l.x * (o + (if o > 0 then 9 else -9)), 2 + 6 * hash(k, 35), p.z + l.z * (o + (if o > 0 then 9 else -9)), 0.7, 0.7, 0.7, "#d8ff8a", "Neon", near)
				end
				table.insert(list, section(out))
				local far: { any } = {}
				hills(far, 640, 0, "#33473a", "Grass")
				table.insert(list, { x = 0, y = 0, z = 300, yaw = 0, tilt = 0, pieces = far })
				return list
			end,
			look = night({ sunDir = { 0.7, 0.55, -0.35 } }),
		}
	end

	-- The Contraband: lights and all, round Blackgull's yard between the searchlights and out of the gate.
	function OUT.blackgull()
		local Gull, Run, Places = shared("Blackgull"), shared("PrisonRun"), shared("PrisonPlaces")
		local pts: { { number } } = {}
		for s = 560, Run.LEN, 14 do
			local u, v = Run.at(s)
			table.insert(pts, { u, 0.1, v })
		end
		for v = 246, 330, 14 do
			table.insert(pts, { 0, 0.1, v })
		end
		local PATH = CardDrive.path(pts)
		return {
			id = "blackgull",
			car = "contraband",
			key = 0.5,
			beam = "#fff0cc",
			smoke = "#c9ccd6",
			drive = { kind = "road", path = PATH, drift = CardDrive.drifts(PATH, 0.7), from = 10, time = 11.8, speed = CardDrive.pace(PATH, 58, 1.35), grip = 1.45, power = 44 },
			shots = {
				{ kind = "orbit", time = 2.9, from = -94, till = -136, at = { 16.5, 3.2, 0 }, to = { 15.67, 2.72, 0 }, look = { 0, 2, -1 }, fov = 45, shake = 0.6 },
				{ kind = "orbit", time = 3, from = -148, till = -112, at = { 19, 12.5, 0 }, to = { 18.05, 10.62, 0 }, look = { 0, 1, -1 }, fov = 41, shake = 0.4 },
				{ kind = "orbit", time = 3, from = -88, till = -46, at = { 13.5, 2.1, 0 }, to = { 12.82, 2.21, 0 }, look = { 0, 2, 0 }, fov = 54, shake = 0.8 },
				{ kind = "orbit", time = 2.7, from = -34, till = -10, at = { 16.5, 3.2, 0 }, to = { 14.19, 3.52, 0 }, look = { 0, 2.2, 0 }, fov = 45, shake = 0.5 },
			},
			set = function()
				local list = {}
				Films.spots(list, Places.spots(), Gull.X, Gull.TOP, Gull.Z, function(x: number, z: number): boolean
					return math.abs(x) < 330 and math.abs(z) < 330
				end, function(p: any): boolean
					return worth(p) and not string.find(p.n, "Gate[LR]eaf") and p.tag ~= "gate"
				end)
				for _, q in list do
					Films.sweep(q, PATH, 7)
					for i = #q.pieces, 1, -1 do
						if q.pieces[i].n == "RoadDeck" then
							table.remove(q.pieces, i)
						end
					end
				end
				local out: { any } = {}
				box(out, "Yard", "Block", 0, -2.05, 0, 470, 4, 424, "#7d7f80", "Concrete", near)
				box(out, "Bluff", "Block", 0, -14, 60, 640, 23, 700, "#4c5a48", "Grass", near)
				box(out, "Causeway", "Block", 0, -2.05, 290, 30, 4, 160, "#6c6f72", "Asphalt", near)
				box(out, "Sea", "Block", 0, -42, 0, 4000, 4, 4000, "#1d3350", "SmoothPlastic", near)
				-- The searchlights: a pool of light on the ground and the shaft down to it from its tower.
				for i, b in Run.BEAMS do
					if b.s > 540 then
						local u, v, yaw = Run.at(b.s)
						local o = 15 * (if i % 2 == 0 then 1 else -1)
						local x, z = u + math.cos(yaw) * o, v - math.sin(yaw) * o
						box(out, "BeamPool", "Cylinder", x, 0.07, z, 0.08, b.r * 2, b.r * 2, "#fff6d8", "Neon", { lod = "near", rz = HALF_PI, t = 0.72 })
						box(out, "BeamLight", "Ball", x, 10, z, 0.4, 0.4, 0.4, "#fff6d8", "Neon", { lod = "near", t = 1, light = { range = 36, brightness = 2.4, colour = "#fff2cc" } })
					end
				end
				table.insert(list, section(out))
				return list
			end,
			look = night({ lift = 0.3, sunDir = { 0.5, 0.6, 0.62 }, fogStart = 220, fogEnd = 1200 }),
		}
	end

	-- The Skeleton Key: down Highvale's old streets at dusk, sideways round the square.
	function OUT.cityKey()
		local Land, Town = shared("Landscape"), shared("Downtown")
		local L = Land.CITY_LINES
		local X, Y, Z = L[3], Land.CITY_Y, L[4] -- two crossings in the thick of it
		local W = L[3] - L[4]
		local R = 24
		local pts: { { number } } = {}
		for x = -250, -R - 12, 22 do
			table.insert(pts, { x, 0, 0 })
		end
		for k = 0, 5 do
			local an = k / 5 * HALF_PI
			table.insert(pts, { -R + math.sin(an) * R, 0, R - math.cos(an) * R })
		end
		for z = R + 14, W - R - 12, 22 do
			table.insert(pts, { 0, 0, z })
		end
		for k = 0, 5 do
			local an = k / 5 * HALF_PI
			table.insert(pts, { R - math.cos(an) * R, 0, W - R + math.sin(an) * R })
		end
		for x = R + 14, 200, 22 do
			table.insert(pts, { x, 0, W })
		end
		local PATH = CardDrive.path(pts)
		return {
			id = "cityKey",
			car = "skeletonkey",
			key = 0.7,
			beam = "#ffe6b8",
			smoke = "#dcd6d0",
			drive = { kind = "road", path = PATH, drift = CardDrive.drifts(PATH, 0.75), from = 14, time = 11.8, speed = CardDrive.pace(PATH, 60, 1.45, 60), grip = 1.5, power = 50, brake = 60 },
			shots = {
				{ kind = "orbit", time = 2.7, from = 118, till = 88, at = { 16.5, 3.2, 0 }, to = { 15.67, 2.72, 0 }, look = { 0, 2, -1 }, fov = 38, shake = 0.6 },
				{ kind = "orbit", time = 3.1, from = 172, till = 130, at = { 19, 12.5, 0 }, to = { 18.05, 10.62, 0 }, look = { 0, 1, -1 }, fov = 37, shake = 0.4 },
				{ kind = "orbit", time = 3, from = 64, till = 106, at = { 13.5, 2.1, 0 }, to = { 12.82, 2.21, 0 }, look = { 0, 2, 0 }, fov = 49, shake = 0.8 },
				{ kind = "orbit", time = 2.9, from = 28, till = 58, at = { 16.5, 3.2, 0 }, to = { 14.19, 3.52, 0 }, look = { 0, 2.2, 0 }, fov = 42, shake = 0.5 },
			},
			set = function()
				local list = {}
				local out: { any } = {}
				for i, s in Town.spots(Land, "summer") do
					local x, z = s.x - X, s.z - Z
					if x > -330 and x < 330 and z > -230 and z < 430 then
						Films.sweep(Films.real(list, s.pieces, { x = x, y = s.y - Y, z = z, yaw = s.yaw or 0 }, function(p: any): boolean
							-- (The street names hang just where the second shot's camera rides.)
							local named = p.n == "StreetSign" or p.n == "SignFrame" or p.n == "SignBracket" or p.n == "SignClamp"
							return worth(p) and p.n ~= "Centre" and not named and not string.find(p.n, "Zebra")
						end), PATH, 5.6)
					end
				end
				box(out, "Streets", "Block", 0, -2, 60, 1200, 4, 1200, "#4a4c55", "Asphalt", near)
				for k = 0, 39 do
					for _, line in { 0, W } do
						box(out, "Dash", "Block", -240 + k * 12, 0.03, line, 6, 0.06, 0.6, "#e8bd3a", "SmoothPlastic", near)
					end
				end
				for k = 0, 16 do
					box(out, "Dash", "Block", 0, 0.03, 8 + k * 12, 0.6, 0.06, 6, "#e8bd3a", "SmoothPlastic", near)
				end
				table.insert(list, section(out))
				return list
			end,
			look = {
				phase = 0.27,
				moon = 1.35,
				ambient = "#a390b8",
				ground = "#55485c",
				hemi = 3,
				sun = "#ff9c66",
				sunPower = 2.4,
				sunDir = { 0.7, 0.34, 0.62 },
				sky = "#d98a7a",
				skyTop = "#34386e",
				fog = "#a5748a",
				fogStart = 200,
				fogEnd = 1100,
				exposure = 0.2,
				saturation = 0.1,
				contrast = 0.1,
			},
		}
	end

	-- The Silver Comet: up out of the glacier through the tunnel it was frozen in for ninety years.
	function OUT.cometvault()
		local Caves = shared("ValeCaves")
		local r = Caves.ROOMS.tunnel
		local pts: { { number } } = {}
		for i = 1, #Caves.PATH, 2 do
			local p = Caves.PATH[i]
			table.insert(pts, { p.x - r.x, p.y - r.y + 0.1, p.z - r.z })
		end
		local PATH = CardDrive.path(pts)
		local half = math.floor(PATH.len * 0.52)
		return {
			id = "cometvault",
			car = "silvercomet",
			beam = "#e6f6ff",
			smoke = "#eaf6ff",
			spray = true,
			drive = { kind = "road", path = PATH, drift = CardDrive.drifts(PATH, 0.6), from = 60, time = 6, speed = CardDrive.pace(PATH, 72, 1.3), grip = 1.5, power = 50 },
			shots = {
				{ kind = "orbit", time = 2.8, from = -28, till = -58, at = { 13.5, 2.1, 0 }, to = { 12.82, 2.21, 0 }, look = { 0, 2, 0 }, fov = 54, shake = 0.8 },
				{ kind = "orbit", time = 3, from = -148, till = -172, at = { 16.5, 9, 0 }, to = { 15.67, 7.65, 0 }, look = { 0, 1, -1 }, fov = 45, shake = 0.4 },
			},
			more = {
				{
					drive = { kind = "road", path = PATH, drift = CardDrive.drifts(PATH, 0.6), from = half, time = 6, speed = CardDrive.pace(PATH, 72, 1.3), grip = 1.5, power = 50 },
					shots = {
						{ kind = "orbit", time = 3, from = -130, till = -166, at = { 16.5, 3.2, 0 }, to = { 15.67, 2.72, 0 }, look = { 0, 2, -1 }, fov = 45, shake = 0.6 },
						{ kind = "orbit", time = 2.9, from = -10, till = -52, at = { 16.5, 3.2, 0 }, to = { 14.19, 3.52, 0 }, look = { 0, 2.2, 0 }, fov = 45, shake = 0.5 },
					},
				},
			},
			set = function()
				local list = {}
				local q = Films.real(list, Caves.pieces("tunnel"), nil, worth)
				Films.sweep(q, PATH, 7)
				return list
			end,
			look = indoor("#6f93bb", "#15304c", 80, 340, { exposure = -0.3, bloom = 0.2, early = 0, sunPower = 1.4 }),
		}
	end

	-- The Sunscale: down the Ember Shaft, round and round its wall to the lava at the bottom.
	function OUT.temple()
		local Temple = shared("IslandTemple")
		local S = Temple.SHAFT
		local START = math.atan2(Temple.DOOR.dx, Temple.DOOR.dz)
		local R, TURNS = 28, 2.5
		local TOP, LOW = S.top - 4 - S.lava, 9
		local N = 70
		local function spot(k: number): (number, number, number)
			local a = START - k / N * TURNS * math.pi * 2
			return math.sin(a) * R, TOP + (LOW - TOP) * k / N, math.cos(a) * R
		end
		local pts: { { number } } = {}
		for k = 0, N do
			local x, y, z = spot(k)
			table.insert(pts, { x, y, z })
		end
		local PATH = CardDrive.path(pts)
		return {
			id = "temple",
			car = "sunscale",
			beam = "#ffe2a0",
			smoke = "#d8b98a",
			drive = { kind = "road", path = PATH, drift = CardDrive.drifts(PATH, 0.7), from = 16, time = 11.8, speed = { { 0, 34 } }, grip = 1.7, power = 50 },
			shots = {
				{ kind = "orbit", time = 3, from = -148, till = -118, at = { 19, 12.5, 0 }, to = { 18.05, 10.62, 0 }, look = { 0, 1, -1 }, fov = 36, shake = 0.4 },
				{ kind = "orbit", time = 3, from = -88, till = -112, at = { 13.5, 2.1, 0 }, to = { 12.82, 2.21, 0 }, look = { 0, 2, 0 }, fov = 54, shake = 0.8 },
				{ kind = "orbit", time = 2.9, from = -112, till = -136, at = { 16.5, 5.5, 0 }, to = { 15.67, 4.67, 0 }, look = { 0, 2, -1 }, fov = 41, shake = 0.6 },
				{ kind = "orbit", time = 2.8, from = -64, till = -88, at = { 16.5, 3.2, 0 }, to = { 14.19, 3.52, 0 }, look = { 0, 2.2, 0 }, fov = 45, shake = 0.5 },
			},
			set = function()
				local list = {}
				for _, s in Temple.spots() do
					if s.kind == "templeshaft" then
						local q = Films.real(list, if s.make then s.make() else s.pieces, { x = 0, y = s.y - S.lava, z = 0, yaw = s.yaw or 0 }, worth)
						Films.sweep(q, PATH, 6)
					end
				end
				-- (Its broken ledges mended into one road down the wall, for this.)
				local out: { any } = {}
				for k = 0, N * 2 - 1 do
					local x0, y0, z0 = spot(k / 2)
					local x1, y1, z1 = spot(k / 2 + 0.5)
					span(out, "LedgeRoad", "Block", { x0, y0 - 1.3, z0 }, { x1, y1 - 1.3, z1 }, 15, 2.6, if k % 2 == 0 then "#8a6f52" else "#7c6248", "Slate", near)
					local i = 1 - 7.2 / R
					span(out, "LedgeTrim", "Block", { x0 * i, y0 + 0.15, z0 * i }, { x1 * i, y1 + 0.15, z1 * i }, 0.9, 0.7, "#e2b34a", "Metal", near)
					if k % 6 == 3 then
						local f = 1 + 5.6 / R
						box(out, "TorchCup", "Cylinder", x0 * f, y0 + 6.8, z0 * f, 1.4, 1.3, 1.3, "#6b4a24", "Metal", { lod = "near", rz = HALF_PI })
						box(out, "TorchFlame", "Egg", x0 * f, y0 + 8.4, z0 * f, 1.2, 2.2, 1.2, "#ffb04a", "Neon", { lod = "near", light = { range = 34, brightness = 1.5, colour = "#ffb060" } })
					end
				end
				box(out, "LavaGlow", "Ball", 0, 8, 0, 1, 1, 1, "#ff7a30", "Neon", { lod = "near", t = 1, light = { range = 60, brightness = 3, colour = "#ff7a30" } })
				box(out, "SunShaft", "Ball", 0, 108, 0, 1, 1, 1, "#fff0c0", "Neon", { lod = "near", t = 1, light = { range = 60, brightness = 2.4, colour = "#ffe6b0" } })
				table.insert(list, section(out))
				return list
			end,
			look = indoor("#7f8296", "#241a22", 90, 360, { exposure = -0.12, saturation = 0.04 }),
		}
	end

	return OUT
end
