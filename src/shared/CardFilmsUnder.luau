--!strict
-- The prize cards' films (shared/CardFilms) of the secrets under the city and the sand: the sewer and
-- Rat Joe's cistern, the Water Works' tunnels, the Inferno Gate, Sandglass City. Each gives its film
-- when it's asked for.

local HALF_PI = math.pi / 2

return function(Films: any): { [string]: () -> any }
	local shared = Films.shared
	local CardDrive = shared("CardDrive")
	local Kit = shared("IslandKit")
	local worth, box = Films.worth, Kit.box
	local near = { lod = "near" }
	local OUT = {} :: { [string]: () -> any }

	local function indoor(ambient: string, fog: string, from: number, to: number, more: { [string]: any }?): any
		local l: { [string]: any } = { ambient = ambient, brightness = 0, exposure = 0, bloom = 0.5, threshold = 1.25, saturation = 0.12, contrast = 0.12, fog = fog, fogStart = from, fogEnd = to }
		for k, v in more or {} do
			l[k] = v
		end
		return l
	end

	-- The Sludge Cat: out of the dark into Joe's Cistern and round its yellow ring, sideways.
	function OUT.sewer()
		local Sewer, Joe = shared("Sewer"), shared("RatJoe")
		local R, H, RING = Sewer.ARENA_R, Sewer.ARENA_H, Sewer.RING
		local pts: { { number } } = { { 78, 0, -62 }, { 70, 0, -46 }, { 64, 0, -28 } }
		Films.arc(pts, 0, 0, RING, -9, 460)
		local PATH = CardDrive.path(pts)
		return {
			id = "sewer",
			car = "sludgecat",
			key = 0.4,
			beam = "#d9ffb0",
			smoke = "#b9c79a",
			drive = { kind = "road", path = PATH, drift = CardDrive.drifts(PATH, 0.6), from = 8, time = 11.8, speed = { { 0, 34 }, { 60, 48 }, { 130, 50 } }, grip = 1.35, power = 50, bumps = 0.02 },
			shots = {
				{ kind = "orbit", time = 2.8, from = -142, till = -112, at = { 19, 12.5, 0 }, to = { 18.05, 10.62, 0 }, look = { 0, 1, -1 }, fov = 37, shake = 0.4 },
				{ kind = "orbit", time = 3.2, from = -106, till = -82, at = { 13.5, 2.1, 0 }, to = { 12.82, 2.21, 0 }, look = { 0, 2, 0 }, fov = 49, shake = 0.8 },
				{ kind = "orbit", time = 2.9, from = -124, till = -148, at = { 16.5, 3.2, 0 }, to = { 15.67, 2.72, 0 }, look = { 0, 2, -1 }, fov = 41, shake = 0.6 },
				{ kind = "orbit", time = 2.9, from = -70, till = -28, at = { 16.5, 3.2, 0 }, to = { 14.19, 3.52, 0 }, look = { 0, 2.2, 0 }, fov = 42, shake = 0.5 },
			},
			set = function()
				-- (Joe's Cistern as client/RatJoe builds it.)
				local out: { any } = {}
				local function put(n: string, s: string, x: number, y: number, z: number, w: number, h: number, d: number, c: string, m: string, ry: number?, rz: number?, more: { [string]: any }?): any
					local p = box(out, n, s, x, y, z, w, h, d, c, m, near)
					p.ry, p.rz = ry, rz
					for k, v in more or {} do
						p[k] = v
					end
					return p
				end
				put("Floor", "Cylinder", 0, -1.2, 0, 2.4, R * 2 + 4, R * 2 + 4, "#4a5250", "Cobblestone", 0, HALF_PI)
				put("Ceiling", "Cylinder", 0, H + 1, 0, 2, R * 2 + 4, R * 2 + 4, "#3e332b", "Brick", 0, HALF_PI)
				local panel = 2 * (R + 0.8) * math.tan(math.pi / 48) + 0.3
				for k = 0, 47 do
					local a = (k + 0.5) / 48 * math.pi * 2
					local dx, dz = math.cos(a), math.sin(a)
					put("Wall", "Block", dx * (R + 0.8), H / 2 - 1.2, dz * (R + 0.8), 1.6, H + 2.4, panel, if k % 2 == 0 then "#6e5a48" else "#67533f", "Brick", -a)
					put("Tide", "Block", dx * R, 5.5, dz * R, 0.2, 2.2, panel, "#3b4a3c", "Brick", -a)
					put("Moss", "Block", dx * (R - 0.02), 6.9, dz * (R - 0.02), 0.2, 0.8, panel, "#4f6a3a", "Grass", -a)
					put("Gutter", "Block", dx * (R - 3), 0.06, dz * (R - 3), 4.4, 0.12, panel, "#2a6a5a", "Glass", -a)
				end
				for k = 0, 11 do
					local a = k / 12 * math.pi * 2 + math.pi / 12
					local dx, dz = math.cos(a), math.sin(a)
					put("Pillar", "Cylinder", dx * 96, H / 2, dz * 96, H, 6, 6, "#59615f", "Slate", 0, HALF_PI)
					put("Plinth", "Block", dx * 96, 1.2, dz * 96, 8.4, 2.4, 8.4, "#4b5557", "Slate", -a)
					put("Capital", "Block", dx * 96, H - 1, dz * 96, 8, 2, 8, "#4b5557", "Slate", -a)
					put("Rib", "Block", dx * 48, H - 0.4, dz * 48, 96, 2.4, 2.6, "#4b5557", "Slate", -a)
					local warm = if k % 2 == 0 then "#ffc070" else "#9cf5d0"
					put("LampArm", "Block", dx * 92.4, 16.2, dz * 92.4, 2.6, 0.4, 0.4, "#2f3436", "Metal", -a)
					put("Lamp", "Ball", dx * 91.4, 15, dz * 91.4, 1.8, 1.8, 1.8, warm, "Neon", nil, nil, { light = { range = 60, brightness = 2, colour = warm } })
				end
				put("BigShade", "Cylinder", 0, H - 4.6, 0, 1.2, 7, 7, "#2f3436", "Metal", 0, HALF_PI)
				put("BigLamp", "Ball", 0, H - 6, 0, 2, 2, 2, "#fff1c8", "Neon", nil, nil, { light = { range = 60, brightness = 2.2, colour = "#ffe2b0" } })
				for _, a in { 0.5, 2.0, 3.6, 5.6 } do
					local x, z = math.cos(a), math.sin(a)
					put("Outflow", "Cylinder", x * (R - 4), 30, z * (R - 4), 12, 9, 9, "#7a4a2a", "CorrodedMetal", -a)
					put("OutflowLip", "Cylinder", x * (R - 10), 30, z * (R - 10), 1.2, 10.4, 10.4, "#5a3328", "Metal", -a)
					put("Fall", "Cylinder", x * (R - 11.5), 15.5, z * (R - 11.5), 26, 5.8, 5.8, "#58a08c", "Glass", -a, HALF_PI, { t = 0.3 })
					put("Foam", "Cylinder", x * (R - 11.5), 0.2, z * (R - 11.5), 0.6, 9, 9, "#d8f5ea", "SmoothPlastic", 0, HALF_PI, { t = 0.35 })
				end
				for k = 0, 63 do
					local a = (k + 0.5) / 64 * math.pi * 2
					local x, z = math.cos(a), math.sin(a)
					for _, e in { -6, 6 } do
						put("Ring", "Block", x * (RING + e), 0.04, z * (RING + e), 1.6, 0.08, 2 * (RING + e) * math.tan(math.pi / 64) + 0.15, "#ffd23f", "SmoothPlastic", -a)
					end
					if k % 2 == 0 then
						put("Dash", "Block", x * RING, 0.04, z * RING, 0.6, 0.08, 4.6, "#f5f1e6", "SmoothPlastic", -a)
					end
				end
				for _, p in Joe.heap(Sewer.HEAP) do
					local q = put("Junk", p.s or "Block", p.x, p.y, p.z, p.w, p.h, p.d, p.c, p.m or "SmoothPlastic", p.ry, p.rz)
					q.rx = p.rx
				end
				return { { x = 0, y = 0, z = 0, yaw = 0, tilt = 0, pieces = out } }
			end,
			look = indoor("#8c9c8c", "#13211b", 100, 360),
		}
	end

	-- The Gusher: down the old brick main, round into the Pipe Works, a wheel on each walkway and the
	-- water rushing under it.
	function OUT.gus()
		local Sewer = shared("Sewer")
		local X, Z = Sewer.cellWorld(0, 0)
		local C, R = Sewer.CELL, 12
		-- (In the maze's own frame, cells along each way, then out into the world.)
		local ax, az = Sewer.cellWorld(1, 0)
		local bx, bz = Sewer.cellWorld(0, 1)
		ax, az, bx, bz = (ax - X) / C, (az - Z) / C, (bx - X) / C, (bz - Z) / C
		local function run(from: { number }, to: { number }): any
			local pts, n = {}, 12
			for k = 0, n do
				local a, b = from[1] + (to[1] - from[1]) * k / n, from[2] + (to[2] - from[2]) * k / n
				table.insert(pts, { a * ax + b * bx, 0.2, a * az + b * bz })
			end
			return CardDrive.path(pts)
		end
		local MAIN, WORKS = run({ 20, 0 }, { 10 * C, 0 }), run({ 10 * C, 0 }, { 10 * C, 5 * C })
		return {
			id = "gus",
			car = "gusher",
			beam = "#ffe9bd",
			smoke = "#cfe6de",
			spray = true,
			drive = { kind = "road", path = MAIN, from = 12, time = 5.8, speed = { { 0, 42 } }, grip = 1.5, power = 40, bumps = 0.07 },
			shots = {
				{ kind = "arm", time = 2.7, at = { 3.2, 3.2, 19 }, to = { 3.8, 3, 13 }, look = { 0, 3, 0 }, fov = 50, shake = 1.1 },
				{ kind = "arm", time = 2.9, at = { -2, 7, -23 }, to = { 2, 6, -19 }, look = { 0, 3, 6 }, fov = 52, shake = 1.1 },
			},
			more = {
				{
					drive = { kind = "road", path = WORKS, from = 10, time = 5, speed = { { 0, 19 }, { 60, 21 } }, grip = 1.5, power = 40, bumps = 0.07 },
					shots = {
						{ kind = "arm", time = 4.6, at = { -2.6, 3.6, 20 }, to = { -3.2, 4, 13 }, look = { 0, 3, 0 }, fov = 52, shake = 0.8 },
					},
				},
			},
			set = function()
				local list: { any } = {}
				local function keep(p: any): boolean
					return worth(p) and p.n ~= "Rubble" and p.n ~= "Ooze" and not string.find(p.n, "^Rat")
				end
				local function cell(i: number, j: number, path: any)
					local q = Films.real(list, Sewer.cell(i, j), nil, keep, X, Sewer.FLOOR, Z)
					Films.sweep(q, path, 5)
					-- (Its lamps, lit as client/Sewer lights them.)
					local x, z = Sewer.cellWorld(i, j)
					local warm = i < 7 and "#ffc070" or "#a8f0d0"
					box(q.pieces, "CellLamp", "Ball", x - X, Sewer.CROWN - 1.1, z - Z, 1.3, 1.3, 1.3, warm, "Neon", { lod = "near", light = { range = 34, brightness = 1.6, colour = warm } })
				end
				for i = 0, 10 do
					cell(i, 0, MAIN)
				end
				for j = 1, 6 do
					cell(10, j, WORKS)
				end
				return list
			end,
			look = indoor("#9c9880", "#1b1f16", 70, 280),
		}
	end

	-- The Hellhound: flat out round a causeway of black rock over the lava, jumping where it's broken.
	function OUT.cata4()
		local Cata = shared("Catacombs")
		local X, Y, Z = -6621, -323, -6680
		-- (Two straights and two round ends; the rock has fallen in half way along each straight.)
		local CX, L, R = -22, 64, 80
		local ROUND = L * 4 + math.pi * R * 2
		local function spot(s: number): (number, number, number)
			s = s % ROUND
			if s < L * 2 then
				return CX + L - s, R, s - L
			elseif s < L * 2 + math.pi * R then
				local an = (s - L * 2) / R + math.pi / 2
				return CX - L + math.cos(an) * R, math.sin(an) * R, -999
			elseif s < L * 4 + math.pi * R then
				return CX - L + (s - L * 2 - math.pi * R), -R, s - L * 3 - math.pi * R
			end
			local an = (s - L * 4 - math.pi * R) / R - math.pi / 2
			return CX + L + math.cos(an) * R, math.sin(an) * R, -999
		end
		-- How high the rock is there: a lip up to the gap, then nothing, then level again.
		local function height(s: number): number
			local _, _, d = spot(s)
			if d < -34 or d > 14 then
				return 0
			end
			if d < -8 then
				local f = (d + 34) / 26
				return 2.4 * f * f
			end
			return -12
		end
		local pts: { { number } } = {}
		for s = 0, ROUND * 1.6, 4 do
			local x, z = spot(s)
			table.insert(pts, { x, height(s), z })
		end
		local PATH = CardDrive.path(pts)
		return {
			id = "cata4",
			car = "hellhound",
			key = 0.7,
			beam = "#ffb070",
			smoke = "#5a4038",
			drive = { kind = "road", path = PATH, from = 122, time = 11.8, speed = { { 0, 62 } }, grip = 1.8, power = 60 },
			shots = {
				{ kind = "orbit", time = 2.9, from = -122, till = -94, at = { 17, 8.5, 0 }, to = { 16, 7.4, 0 }, look = { 0, 1.8, 0 }, fov = 42, shake = 0.6 },
				{ kind = "orbit", time = 3.1, from = -46, till = -82, at = { 13.5, 3.2, 0 }, to = { 12.82, 3.36, 0 }, look = { 0, 2, 0 }, fov = 52, shake = 0.8 },
				{ kind = "orbit", time = 2.8, from = -148, till = -112, at = { 19, 12.5, 0 }, to = { 18.05, 10.62, 0 }, look = { 0, 1, -1 }, fov = 37, shake = 0.4 },
				{ kind = "orbit", time = 3, from = -28, till = -52, at = { 16.5, 3.2, 0 }, to = { 14.19, 3.52, 0 }, look = { 0, 2.2, 0 }, fov = 42, shake = 0.5 },
			},
			set = function()
				local list: { any } = {}
				local q = Films.real(list, Cata.pieces(4), nil, function(p: any): boolean
					return worth(p) and p.n ~= "FogWall" and not string.find(p.n, "^Spire")
				end, X, Y, Z)
				Films.sweep(q, PATH, 9)
				local out: { any } = {}
				local M = math.floor(ROUND / 8)
				for k = 0, M - 1 do
					local s0, s1 = k / M * ROUND, (k + 1) / M * ROUND
					local h0, h1 = height(s0), height(s1 - 0.01)
					if h0 > -1 and h1 > -1 then
						local x0, z0 = spot(s0)
						local x1, z1 = spot(s1)
						local dx, dz = x1 - x0, z1 - z0
						local len = math.sqrt(dx * dx + dz * dz)
						local lx, lz = dz / len, -dx / len
						Kit.span(out, "Causeway", "Block", { x0, h0 - 1.6, z0 }, { x1, h1 - 1.6, z1 }, 18, 3.2, if k % 2 == 0 then "#5a484c" else "#514045", "Basalt", near)
						Kit.span(out, "CausewayFoot", "Block", { x0, h0 - 5, z0 }, { x1, h1 - 5, z1 }, 13, 3.8, "#3a2d32", "Basalt", near)
						for _, e in { -9.4, 9.4 } do
							Kit.span(out, "CausewayKerb", "Block", { x0 + lx * e, h0 + 0.3, z0 + lz * e }, { x1 + lx * e, h1 + 0.3, z1 + lz * e }, 1.8, if k % 3 == 0 then 1.9 else 1.1, "#6d555a", "Basalt", near)
						end
						if k % 4 == 0 then
							box(out, "CausewayPier", "Cylinder", x0, -11, z0, 14, 9, 9, "#3a2d32", "Basalt", { lod = "near", rz = HALF_PI })
						end
						if k % 5 == 2 then
							for _, e in { -11.4, 11.4 } do
								local x, z = x0 + lx * e, z0 + lz * e
								box(out, "EmberStand", "Cylinder", x, h0 - 1.4, z, 5, 1.1, 1.1, "#2b2124", "Metal", { lod = "near", rz = HALF_PI })
								box(out, "EmberBowl", "Cylinder", x, h0 + 1.2, z, 0.8, 2.2, 2.2, "#2b2124", "Metal", { lod = "near", rz = HALF_PI })
								box(out, "Ember", "Ball", x, h0 + 1.9, z, 1.3, 1.3, 1.3, "#ff8a3a", "Neon", { lod = "near", light = { range = 40, brightness = 1.6, colour = "#ff9a55" } })
							end
						end
					end
				end
				table.insert(list, { x = 0, y = 0, z = 0, yaw = 0, tilt = 0, pieces = out })
				return list
			end,
			look = indoor("#d08a6a", "#5a1d0e", 130, 560, { exposure = 0.15 }),
		}
	end

	-- The Dune Wraith: down the Sunken Street, up the way out with the sand behind it, and round the
	-- great hourglass's vault.
	function OUT.sandglass()
		local City = shared("SandglassCity")
		local street: { { number } } = {}
		for v = 2, 138, 17 do
			table.insert(street, { 0, 0.4, v })
		end
		local STREET = CardDrive.path(street)
		local WAY = CardDrive.path({ { 56, 0.2, 480 }, { 56, 0.3, 442 }, { 56, 2.5, 430 }, { 56, 4.6, 420 }, { 56, 7.6, 410 }, { 56, 8.7, 402 }, { 56, 8.3, 385 }, { 56, 8.1, 350 }, { 56, 8.3, 312 }, { 56, 8.6, 299 }, { 56, 7.2, 291 }, { 56, 4.6, 281 }, { 56, 2.5, 271 }, { 56, 0.4, 260 }, { 56, 0.4, 216 }, { 56, 0.4, 172 } })
		local ring: { { number } } = {}
		Films.arc(ring, 0, 491, 19, -100, 420)
		local VAULT = CardDrive.path(ring)
		return {
			id = "sandglass",
			key = 0.6,
			car = "dunewraith",
			beam = "#ffe2a8",
			smoke = "#d9b98a",
			spray = true,
			drive = { kind = "road", path = STREET, from = 4, time = 2.8, speed = { { 0, 41 } }, grip = 1.4 },
			shots = {
				{ kind = "orbit", time = 2.7, from = -118, till = -88, at = { 16.5, 5.5, 0 }, to = { 15.67, 4.67, 0 }, look = { 0, 2, -1 }, fov = 42, shake = 0.6 },
			},
			more = {
				{
					drive = { kind = "road", path = WAY, from = 6, time = 5.4, speed = { { 0, 52 } }, grip = 1.4, power = 50 },
					shots = {
						{ kind = "arm", time = 2.6, at = { -3, 3.2, 18 }, to = { -4, 2.6, 11.5 }, look = { 0, 2.4, 0 }, fov = 44, shake = 1.1 },
						{ kind = "arm", time = 2.7, at = { 1, 5.6, -20 }, to = { -1, 4.6, -17 }, look = { 0, 2.6, 6 }, fov = 46, shake = 1.1 },
					},
				},
				{
					drive = { kind = "road", path = VAULT, drift = CardDrive.drifts(VAULT, 0.6), from = 6, time = 4.5, speed = { { 0, 24 } }, grip = 1.35, power = 40 },
					shots = {
						{ kind = "orbit", time = 4.4, from = -40, till = -64, at = { 16.5, 5.5, 0 }, to = { 14.19, 6.05, 0 }, look = { 0, 2.2, 0 }, fov = 45, shake = 0.5 },
					},
				},
			},
			set = function()
				local list: { any } = {}
				for _, id in { "street", "run", "vault" } do
					local q = Films.real(list, City.PIECES[id](), nil, function(p: any): boolean
						-- (The street's middle swept for it.)
						return worth(p) and not (id == "street" and (string.find(p.n, "^Monument") or p.n == "Drift" and math.abs(p.u) < 15)) and not (p.n == "GoldHeap" and math.abs(p.u) < 28 and math.abs(p.v - 494) < 26)
					end)
					for _, w in { STREET, WAY, VAULT } do
						Films.sweep(q, w, 6)
					end
				end
				-- (Oil lamps down the way out, so the car's never lost in it.)
				local out: { any } = {}
				for v = 190, 470, 28 do
					local y = CardDrive.on(WAY, CardDrive.near(WAY, 56, v)).y + 11.4
					box(out, "WayLamp", "Ball", 61, y, v, 1.1, 1.1, 1.1, "#ffd08a", "Neon", { lod = "near", light = { range = 34, brightness = 0.9, colour = "#ffb45e" } })
				end
				table.insert(list, { x = 0, y = 0, z = 0, yaw = 0, tilt = 0, pieces = out })
				return list
			end,
			look = indoor("#84839a", "#231c1c", 80, 330, { exposure = -0.12, saturation = 0.04 }),
		}
	end

	return OUT
end
