--!strict
-- The prize cards' films (shared/CardFilms) of the secrets out on the land: Frostfall Cavern, the
-- Hollow Pines Funland, Grimsworth Manor, the Skyframe. Each gives its film when it's asked for.

return function(Films: any): { [string]: () -> any }
	local shared = Films.shared
	local CardDrive = shared("CardDrive")
	local Kit = shared("IslandKit")
	local worth, box, hash = Films.worth, Kit.box, Kit.hash
	local near = { lod = "near" }
	local OUT = {} :: { [string]: () -> any }

	-- Night out in the open: a big moon, and the place's own lamps.
	local function night(more: { [string]: any }): any
		local l: { [string]: any } = {
			phase = 0.5,
			ambient = "#5a628c",
			ground = "#2f3350",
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
		}
		for k, v in more do
			l[k] = v
		end
		return l
	end
	-- Ground under a place that stands on the world's own terrain, with trees and hills round it.
	local function land(list: { any }, y: number, r: number, hex: string, mat: string, hill: string, wood: { inner: number, trees: number, season: string }?)
		local q = { x = 0, y = y, z = 0, yaw = 0, tilt = 0, pieces = {} }
		box(q.pieces, "Land", "Block", 0, -2, 0, r * 2, 4, r * 2, hex, mat, near)
		for k = 0, 13 do
			local an = k / 14 * math.pi * 2
			local w = r * (0.7 + 0.4 * hash(k, 35))
			box(q.pieces, "Hill", "Egg", math.cos(an) * r * 1.05, -12, math.sin(an) * r * 1.05, w, r * (0.16 + 0.16 * hash(k, 37)), w * 0.7, hill, mat, { lod = "near", ry = an })
		end
		if wood then
			for k = 1, wood.trees do
				local an = hash(k, 3) * 6.283
				local d = wood.inner + (r * 0.75 - wood.inner) * hash(k, 5)
				box(q.pieces, "Tree", "Model", math.cos(an) * d, -0.3, math.sin(an) * d, 1, 1, 1, "#3c5a3a", nil, { tree = "pine", sc = 1.2 + 0.9 * hash(k, 9), ry = hash(k, 8) * 6, lod = "both", season = wood.season })
			end
		end
		table.insert(list, q)
	end

	-- The Glacier: out of the west tunnel onto the frozen lake, most of the way round it sideways, and
	-- off down the south one.
	function OUT.icecave()
		local Cave = shared("IceCave")
		local pts: { { number } } = { { -172, 0, 17 }, { -140, 0, 13 }, { -107, 0, 9 }, { -76, 0, 9 }, { -54, 0, 15 }, { -28, 0, 25 } }
		Films.arc(pts, 0, 0, 30, 78, -190)
		for _, q in { { -30, 0, 26 }, { -26, 0, 46 }, { -26, 0, 66 }, { -31, 0, 84 }, { -38, 0, 104 }, { -46, 0, 125 }, { -53, 0, 145 } } do
			table.insert(pts, q)
		end
		for i, q in pts do
			-- (The ice stands a step up from the hall's floor.)
			q[2] = if math.abs(q[1]) < 41 and math.abs(q[3]) < 41 then 1.2 else 0
		end
		local PATH = CardDrive.path(pts)
		return {
			id = "icecave",
			car = "glacier",
			smoke = "#e4f6ff",
			drive = { kind = "road", path = PATH, drift = CardDrive.drifts(PATH, 0.85), from = 14, time = 12.4, speed = CardDrive.pace(PATH, 60, 1.25), grip = 1.35, power = 40 },
			shots = {
				{ kind = "orbit", time = 2.6, from = 166, till = 142, at = { 16.5, 9, 0 }, to = { 15.67, 7.65, 0 }, look = { 0, 1, -1 }, fov = 44, shake = 0.4 },
				{ kind = "orbit", time = 3.4, from = 94, till = 118, at = { 13.5, 2.1, 0 }, to = { 12.82, 2.21, 0 }, look = { 0, 2, 0 }, fov = 48, shake = 0.8 },
				{ kind = "orbit", time = 3.4, from = 70, till = 28, at = { 16.5, 3.2, 0 }, to = { 14.19, 3.52, 0 }, look = { 0, 2.2, 0 }, fov = 42, shake = 0.5 },
			},
			set = function()
				local list = {}
				local q = Films.real(list, Cave.pieces(), nil, function(p: any): boolean
					return worth(p) and not ((p.n == "Icicle" or p.n == "Tip") and ((p.h or 0) > 9 or (p.v or 0) > 40))
				end, -893, -20, -4360)
				Films.sweep(q, PATH, 8.5)
				return list
			end,
			look = { ambient = "#93aed4", brightness = 0, exposure = 0, bloom = 0.5, threshold = 1.2, saturation = 0.12, contrast = 0.14, fog = "#12243c", fogStart = 90, fogEnd = 420 },
		}
	end

	-- The Phantom: in at the funfair's gate, down the midway, all the way round the carousel and off to
	-- the Big Wheel.
	function OUT.funland()
		local Park = shared("ThemePark")
		local Y = Park.CENTRE.y
		local pts: { { number } } = { { 0, 0, -230 }, { 0, 0, -190 }, { 0, 0, -150 }, { 0, 0, -115 }, { 1, 0, -90 }, { 7, 0, -62 }, { 18, 0, -40 } }
		Films.arc(pts, 0, 0, 36, -36, 360)
		for _, q in { { 34, 0, 20 }, { 26, 0, 42 }, { 12, 0, 62 }, { 3, 0, 82 }, { 0, 0, 106 }, { 0, 0, 125 } } do
			table.insert(pts, q)
		end
		local PATH = CardDrive.path(pts)
		return {
			id = "funland",
			car = "phantom",
			key = 0.8,
			beam = "#ffe6b0",
			smoke = "#d9cfe6",
			drive = { kind = "road", path = PATH, drift = CardDrive.drifts(PATH, 0.6, 400), from = 60, time = 10.6, speed = CardDrive.pace(PATH, 74, 1.4, 50), grip = 1.45, power = 44, brake = 50 },
			shots = {
				{ kind = "orbit", time = 1.6, from = -160, till = -130, at = { 16.5, 9, 0 }, to = { 15.67, 7.65, 0 }, look = { 0, 1, -1 }, fov = 45, shake = 0.4 },
				{ kind = "orbit", time = 4.4, from = -130, till = -166, at = { 16.5, 3.2, 0 }, to = { 15.67, 2.72, 0 }, look = { 0, 2, -1 }, fov = 45, shake = 0.6 },
				{ kind = "orbit", time = 2.7, from = -88, till = -52, at = { 13.5, 3.2, 0 }, to = { 12.82, 3.36, 0 }, look = { 0, 2, 0 }, fov = 54, shake = 0.8 },
				{ kind = "orbit", time = 3.1, from = -28, till = -58, at = { 16.5, 3.2, 0 }, to = { 14.19, 3.52, 0 }, look = { 0, 2.2, 0 }, fov = 44, shake = 0.5 },
			},
			set = function()
				local list = {}
				local q = Films.real(list, Park.pieces(), nil, function(p: any): boolean
					-- (Nor the snack cart that would stand between the camera and the car.)
					local x, z = (p.u or p.x) - 120, (p.v or p.z) - 4305
					if x > -25 and x < -10 and z > 8 and z < 23 and math.max(p.w or 0, p.d or 0) < 16 then
						return false
					end
					return worth(p) and p.n ~= "SnowCap" and p.n ~= "Weed" and p.n ~= "Puddle" and not string.find(p.n, "^Gate[BRT][ai][rip]") and p.n ~= "GateBlock" and not string.find(p.n, "Crate")
				end, 120, Y, 4305)
				Films.sweep(q, PATH, 6)
				land(list, -0.7, 620, "#3f4a38", "Grass", "#2e3a30", { inner = 185, trees = 80, season = "summer" })
				return list
			end,
			look = night({ moon = 1.7, sunDir = { -0.6, 0.55, -0.5 }, ambient = "#8f7cab", sky = "#46345f", skyTop = "#120f2e", fog = "#3a2c50" }),
		}
	end

	-- The Phantasm: in between the manor's gates, round on its lawn past the graves, and up to the door.
	function OUT.manor()
		local Mansion = shared("Mansion")
		local pts: { { number } } = { { 165, 0, 0 }, { 130, 0, 0 }, { 95, 0, 0 }, { 62, 0, 0 }, { 44, 0, -2 } }
		Films.arc(pts, 12, -40, 26, 95, 360)
		for _, q in { { 37, 0, -18 }, { 32, 0, 2 }, { 21, 0, 18 }, { 6, 0, 28 }, { -10, 0, 33 } } do
			table.insert(pts, q)
		end
		local PATH = CardDrive.path(pts)
		return {
			id = "manor",
			car = "phantasm",
			key = 0.6,
			beam = "#d6e6ff",
			smoke = "#cfd8ea",
			drive = { kind = "road", path = PATH, drift = CardDrive.drifts(PATH, 0.75), from = 14, time = 11.8, speed = CardDrive.pace(PATH, 62, 1.35, 50, PATH.len - 16), grip = 1.45, power = 40, brake = 50 },
			shots = {
				{ kind = "orbit", time = 2.4, from = -14, till = -44, at = { 16.5, 5.5, 0 }, to = { 15.67, 4.6, 0 }, look = { 0, 2, 0 }, fov = 42, shake = 0.4 },
				{ kind = "orbit", time = 3.4, from = -136, till = -160, at = { 16.5, 3.2, 0 }, to = { 15.67, 2.72, 0 }, look = { 0, 2, -1 }, fov = 45, shake = 0.6 },
				{ kind = "orbit", time = 3, from = -100, till = -64, at = { 13.5, 2.1, 0 }, to = { 12.82, 2.21, 0 }, look = { 0, 2, 0 }, fov = 54, shake = 0.8 },
				{ kind = "orbit", time = 3, from = -28, till = -58, at = { 16.5, 3.2, 0 }, to = { 14.19, 3.52, 0 }, look = { 0, 2.2, 0 }, fov = 45, shake = 0.5 },
			},
			set = function()
				local list = {}
				local drive = {}
				box(drive, "Drive", "Block", 122, -0.42, 0, 150, 1, 14, "#6b6670", "Pebble", near)
				table.insert(list, { x = 0, y = 0, z = 0, yaw = 0, tilt = 0, pieces = drive })
				local q = Films.real(list, Mansion.outside(), nil, function(p: any): boolean
					return worth(p) and not string.find(p.n, "Snow") and p.n ~= "Blocker" and p.n ~= "Chain" and p.n ~= "GateBar" and p.n ~= "GateRail" and p.n ~= "GateScroll" and p.n ~= "GateSpike"
				end, -4238, 150.1, 2420)
				Films.sweep(q, PATH, 6)
				land(list, -0.35, 640, "#39483c", "Grass", "#2b382f", { inner = 190, trees = 90, season = "summer" })
				return list
			end,
			look = night({ sunDir = { 0.7, 0.6, -0.4 } }),
		}
	end

	-- The Highrise: laps of the Skyframe's top poured floor, flat out between the columns, the city three
	-- hundred and fifty studs down past its edge.
	function OUT.skyframe()
		local Sky, Metro = shared("Skyframe"), shared("Metro")
		local X, Y, Z = -9617, 358.1, -7199
		local TURN = math.sqrt(0.5)
		local E, R = 36, 15 -- the lane between the two rows of columns, and how it takes a corner
		local flat: { { number } } = {}
		for lap = 0, 2 do
			for k = 0, 3 do
				local an = k * 90
				local cx, cz = math.cos(math.rad(an + 45)) * math.sqrt(2) * (E - R), math.sin(math.rad(an + 45)) * math.sqrt(2) * (E - R)
				Films.arc(flat, cx, cz, R, an, an + 90)
			end
		end
		local pts = {}
		for _, q in flat do
			table.insert(pts, { (q[1] + q[3]) * TURN, 0, (q[3] - q[1]) * TURN })
		end
		local PATH = CardDrive.path(pts)
		return {
			id = "skyframe",
			car = "highrise",
			key = 0.5,
			smoke = "#efe6da",
			drive = { kind = "road", path = PATH, drift = CardDrive.drifts(PATH, 0.7), from = 20, time = 12.2, speed = CardDrive.pace(PATH, 58, 1.5, 60), grip = 1.6, power = 60, brake = 60 },
			shots = {
				{ kind = "orbit", time = 3, from = -20, till = -44, at = { 13, 9, 0 }, to = { 12.35, 8.28, 0 }, look = { 0, 1, 0 }, fov = 50, shake = 0.4 },
				{ kind = "orbit", time = 3, from = -164, till = -146, at = { 12.5, 3.2, 0 }, to = { 11.5, 2.94, 0 }, look = { 0, 2, -1 }, fov = 52, shake = 0.6 },
				{ kind = "orbit", time = 3, from = -22, till = -46, at = { 16.5, 3.2, 0 }, to = { 15.67, 3.36, 0 }, look = { 0, 2, 0 }, fov = 41, shake = 0.8 },
				{ kind = "orbit", time = 3.2, from = -10, till = -34, at = { 16.5, 3.2, 0 }, to = { 14.19, 3.52, 0 }, look = { 0, 2.2, 0 }, fov = 44, shake = 0.5 },
			},
			set = function()
				local list = {}
				local q = Films.real(list, Sky.pieces(), nil, function(p: any): boolean
					return p.y > Y - 60 and worth(p)
				end, X, Y, Z)
				Films.sweep(q, PATH, 7)
				-- The city round it, its windows lit.
				local out: { any } = {}
				for k, t in Metro.towers(false) do
					local x, y, z, w, h, d, yaw = t[1] - X, t[2] - Y, t[3] - Z, t[4], t[5], t[6], t[7]
					local far = math.sqrt(x * x + z * z)
					if far > 90 and far < 1500 and h > 40 then
						box(out, "Tower", "Block", x, y, z, w, h, d, t[8], "Concrete", { lod = "near", ry = yaw })
						for j = 1, math.floor(h / 15) do
							if hash(k, j) > 0.25 and y - h / 2 + j * 15 > -300 then
								box(out, "Lit", "Block", x, y - h / 2 + j * 15 - 4, z, w * 0.86, 5, d + 0.5, if hash(k, j + 50) < 0.7 then "#ffd58f" else "#bfe0ff", "Neon", { lod = "near", ry = yaw })
								box(out, "Lit", "Block", x, y - h / 2 + j * 15 - 4, z, w + 0.5, 5, d * 0.86, if hash(k, j + 50) < 0.7 then "#ffd58f" else "#bfe0ff", "Neon", { lod = "near", ry = yaw })
							end
						end
					end
				end
				box(out, "Streets", "Block", 0, -339, 0, 6000, 4, 6000, "#3a3d4c", "Asphalt", near)
				table.insert(list, { x = 0, y = 0, z = 0, yaw = 0, tilt = 0, pieces = out })
				return list
			end,
			look = {
				phase = 0.25,
				ambient = "#8f7fa6",
				ground = "#6a5160",
				hemi = 2.8,
				sun = "#ffab6b",
				sunPower = 3.2,
				sunDir = { 0.8, 0.36, 0.45 },
				sky = "#f0a070",
				skyTop = "#4b4f92",
				fog = "#d9937c",
				fogStart = 300,
				fogEnd = 1700,
				exposure = 0,
				saturation = 0.1,
				contrast = 0.1,
			},
		}
	end

	-- The Tidebreaker: down the beach at the lowest tide of the year, clean through the broken ship.
	function OUT.cove()
		local Wreck = shared("CoveWreck")
		local X, Z = 4400, -655
		local FALL = { { -300, -22 }, { -140, -15 }, { -100, -13 }, { -60, -11 }, { -20, -9.2 }, { 0, -8 }, { 20, -6.4 }, { 40, -4 }, { 60, -2 }, { 80, -1 }, { 100, 0 }, { 140, 3 }, { 200, 8 } }
		local function sand(x: number): number
			return CardDrive.read(FALL, x) - 0.4
		end
		local pts: { { number } } = {}
		for _, q in { { 34, -190 }, { 36, -160 }, { 34, -128 }, { 26, -98 }, { 8, -72 }, { -12, -50 }, { -23, -26 }, { -25, 0 }, { -23, 26 }, { -12, 50 }, { 10, 72 }, { 36, 92 }, { 54, 116 }, { 60, 146 }, { 60, 180 }, { 60, 220 }, { 60, 270 } } do
			table.insert(pts, { q[1], sand(q[1]), q[2] })
		end
		local PATH = CardDrive.path(pts)
		return {
			id = "cove",
			car = "tidebreaker",
			smoke = "#e6f2f4",
			spray = true,
			drive = { kind = "road", path = PATH, drift = CardDrive.drifts(PATH, 0.75), from = 10, time = 11.6, speed = CardDrive.pace(PATH, 58, 1.3), grip = 1.35, power = 40, bumps = 0.12 },
			shots = {
				{ kind = "orbit", time = 2.6, from = -130, till = -88, at = { 16.5, 3.2, 0 }, to = { 15.67, 2.72, 0 }, look = { 0, 2, -1 }, fov = 45, shake = 0.6 },
				{ kind = "orbit", time = 3.2, from = -172, till = -130, at = { 19, 9, 0 }, to = { 18.05, 7.65, 0 }, look = { 0, 1, -1 }, fov = 40, shake = 0.4 },
				{ kind = "orbit", time = 3, from = -88, till = -46, at = { 13.5, 2.1, 0 }, to = { 12.82, 2.21, 0 }, look = { 0, 2, 0 }, fov = 54, shake = 0.8 },
				{ kind = "orbit", time = 2.7, from = -28, till = -58, at = { 16.5, 3.2, 0 }, to = { 14.19, 3.52, 0 }, look = { 0, 2.2, 0 }, fov = 45, shake = 0.5 },
			},
			set = function()
				local list = {}
				local q = Films.real(list, Wreck.pieces(), nil, function(p: any): boolean
					return worth(p) and p.n ~= "Hit" and p.n ~= "Boulder" and p.n ~= "Water" and p.n ~= "Sea"
				end, X, 0, Z)
				Films.sweep(q, PATH, 10)
				local out: { any } = {}
				for x = -300, 180, 10 do
					Kit.span(out, "Sand", "Block", { x, sand(x) - 1.5, 0 }, { x + 10.1, sand(x + 10.1) - 1.5, 0 }, 900, 3, if x < 30 then "#b89f76" else "#d9c090", "Sand", near)
				end
				box(out, "Tide", "Block", -330, -13.6, 0, 520, 0.4, 1600, "#3f8f9c", "Glass", { lod = "near", t = 0.12 })
				for k = 0, 23 do
					box(out, "TideFoam", "Egg", -76 + 8 * hash(k, 3), -13.3, -440 + k * 38, 14 + 8 * hash(k, 5), 0.5, 40, "#eef8f8", "SmoothPlastic", near)
				end
				-- The cliffs behind the beach.
				for k = 0, 17 do
					local z = -460 + k * 54
					local d = if math.abs(z - 50) < 30 then 26 else 0
					for j = 0, 3 do
						-- (Weathered ledges, each set back on the one under it.)
						local w = 78 - j * 7 + 10 * hash(k, j + 7)
						box(out, "Cliff", "Block", 146 + d + j * 7 + 9 * hash(k, j + 17), 4 + j * 15, z + 12 * (hash(k, j + 27) - 0.5), w, 16.5, 66 - j * 3, ({ "#8c7a66", "#7e6d5b", "#93826e", "#857361" })[(k + j) % 4 + 1], "Rock", { lod = "near", ry = (hash(k, j + 11) - 0.5) * 0.9 })
					end
					box(out, "CliffTop", "Egg", 172 + d, 60, z, 92, 14, 80, "#5f8a45", "Grass", near)
					for j = 0, 2 do
						box(out, "CliffFoot", "Egg", 110 + 10 * hash(k, j + 13), 1.5, z + j * 18, 12 + 14 * hash(k, j + 15), 6 + 8 * hash(k, j + 19), 14, if j % 2 == 0 then "#75665a" else "#85756a", "Rock", { lod = "near", ry = k + j })
					end
				end
				table.insert(list, { x = 0, y = 0, z = 0, yaw = 0, tilt = 0, pieces = out })
				return list
			end,
			look = {
				phase = 0.22,
				ambient = "#a598ae",
				ground = "#8a7460",
				hemi = 3.2,
				sun = "#ffc48a",
				sunPower = 3.2,
				sunDir = { -0.8, 0.42, 0.35 },
				sky = "#f6c79a",
				skyTop = "#5f86bd",
				fog = "#e9c4a2",
				fogStart = 260,
				fogEnd = 1300,
				exposure = 0,
				saturation = 0.1,
				contrast = 0.1,
			},
		}
	end

	-- The Iron Curtain: round Gull Island on the frozen lake at midnight, past the boathouse over
	-- Station 9, under the red lamps of the masts.
	function OUT.bunker()
		local Bunker = shared("Bunker")
		local ICE = -1.6
		local pts: { { number } } = { { 150, ICE, -190 }, { 122, ICE, -150 }, { 92, ICE, -108 }, { 64, ICE, -68 } }
		Films.arc(pts, 0, 0, 58, -18, 200, ICE)
		for _, q in { { -62, -52 }, { -80, -84 }, { -110, -120 } } do
			table.insert(pts, { q[1], ICE, q[2] })
		end
		local PATH = CardDrive.path(pts)
		return {
			id = "bunker",
			car = "ironcurtain",
			key = 0.7,
			beam = "#ffe9c8",
			smoke = "#dfeaf6",
			spray = true,
			drive = { kind = "road", path = PATH, drift = CardDrive.drifts(PATH, 0.9), from = 12, time = 11.8, speed = CardDrive.pace(PATH, 66, 1.1), grip = 1.2, power = 34 },
			shots = {
				{ kind = "orbit", time = 2.6, from = 148, till = 112, at = { 19, 12.5, 0 }, to = { 18.05, 10.62, 0 }, look = { 0, 1, -1 }, fov = 40, shake = 0.4 },
				{ kind = "orbit", time = 3.2, from = 52, till = 28, at = { 13.5, 2.1, 0 }, to = { 12.82, 2.21, 0 }, look = { 0, 2, 0 }, fov = 54, shake = 0.8 },
				{ kind = "orbit", time = 3, from = 76, till = 118, at = { 16.5, 3.2, 0 }, to = { 15.67, 2.72, 0 }, look = { 0, 2, -1 }, fov = 45, shake = 0.6 },
				{ kind = "orbit", time = 2.9, from = 64, till = 28, at = { 16.5, 3.2, 0 }, to = { 14.19, 3.52, 0 }, look = { 0, 2.2, 0 }, fov = 45, shake = 0.5 },
			},
			set = function()
				local list = {}
				local q = Films.real(list, Bunker.islandPieces(), nil, worth)
				Films.sweep(q, PATH, 7)
				local out: { any } = {}
				box(out, "Ice", "Block", 0, ICE - 2, 0, 1400, 4, 1400, "#a9c6dc", "Ice", near)
				for k = 0, 69 do
					-- (Wind-swept snow lying on it.)
					local an, d = hash(k, 3) * 6.283, 40 + 260 * hash(k, 5)
					box(out, "Swept", "Egg", math.cos(an) * d, ICE, math.sin(an) * d, 16 + 26 * hash(k, 7), 0.16, 8 + 10 * hash(k, 9), "#eef4fa", "Snow", { lod = "near", ry = 0.6 + hash(k, 11) * 0.6 })
				end
				box(out, "BoathouseLamp", "Ball", -4.6, 10.6, 0, 1.2, 1.2, 1.2, "#ffd9a0", "Neon", { lod = "near", light = { range = 44, brightness = 1.8, colour = "#ffc98a" } })
				box(out, "Island", "Egg", 0, -4, 0, 74, 11, 74, "#dfe7ee", "Snow", near)
				for k = 0, 17 do
					local an = k / 18 * 6.283
					box(out, "ShoreRock", "Egg", math.cos(an) * 34, ICE + 0.4, math.sin(an) * 34, 6 + 5 * hash(k, 3), 3.4, 6, "#6d7480", "Slate", { lod = "near", ry = k })
				end
				for k = 0, 5 do
					local an, d = -1.2 + hash(k, 21) * 2.2, 17 + 9 * hash(k, 23)
					box(out, "Tree", "Model", math.cos(an) * d, 0.2, math.sin(an) * d, 1, 1, 1, "#3c5a3a", nil, { tree = "pine", sc = 0.9 + 0.5 * hash(k, 9), ry = k, lod = "both", season = "winter" })
				end
				-- The far shore: snowy hills, their pines, and a mast on each of three.
				for k = 0, 15 do
					local an = k / 16 * 6.283
					local w = 230 + 90 * hash(k, 35)
					box(out, "Hill", "Egg", math.cos(an) * 430, -14, math.sin(an) * 430, w, 74 + 60 * hash(k, 37), w * 0.7, "#c7d5e4", "Snow", { lod = "near", ry = an })
				end
				for k = 0, 89 do
					local an, d = hash(k, 41) * 6.283, 285 + 40 * hash(k, 43)
					box(out, "Tree", "Model", math.cos(an) * d, ICE, math.sin(an) * d, 1, 1, 1, "#3c5a3a", nil, { tree = "pine", sc = 1.4 + 0.9 * hash(k, 45), ry = k, lod = "both", season = "winter" })
				end
				table.insert(list, { x = 0, y = 0, z = 0, yaw = 0, tilt = 0, pieces = out })
				for k = 1, 3 do
					local an = k * 2.1
					Films.real(list, Bunker.mastPieces(k), { x = math.cos(an) * 250, y = 6, z = math.sin(an) * 250, yaw = an }, worth)
					box(out, "MastHill", "Egg", math.cos(an) * 250, -2, math.sin(an) * 250, 70, 17, 70, "#d3deea", "Snow", near)
				end
				return list
			end,
			look = night({ ambient = "#6f80ac", ground = "#5a6788", sunDir = { -0.5, 0.6, 0.62 } }),
		}
	end

	return OUT
end
