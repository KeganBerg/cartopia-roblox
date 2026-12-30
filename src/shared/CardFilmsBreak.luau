--!nocheck
-- The Breakaway's prize film (shared/CardFilms.MORE; shared/Breakaway): flat out over the Sundown
-- Badlands late in the day, sliding through the bends, its broken chain behind it.
return function(Films: any): { [string]: () -> any }
	local shared = Films.shared
	local CardDrive = shared("CardDrive")
	local Kit = shared("IslandKit")
	local Cover = shared("DesertCover")
	local Places = shared("DesertPlaces")
	local box, post, span, hash = Kit.box, Kit.post, Kit.span, Kit.hash
	local near = { lod = "near" }
	local OUT = {} :: { [string]: () -> any }
	local function section(p)
		return { x = 0, y = 0, z = 0, yaw = 0, tilt = 0, pieces = p }
	end
	local pts = {}
	for s = 0, 1300, 20 do
		table.insert(pts, { math.sin(s / 150) * 60, 0, s })
	end
	local PATH = CardDrive.path(pts)
	local HALF = 20
	local ROCK = { "#b25d3a", "#c5744a", "#a04f30", "#cf8a5c" }
	local function road(out, asphalt)
		for s = 0, PATH.len - 14, 10 do
			local a, ta = CardDrive.on(PATH, s)
			local b, tb = CardDrive.on(PATH, s + 10.8)
			local la, lb = CardDrive.left(ta), CardDrive.left(tb)
			local function rail(o, y, w, h, n, c, m)
				span(out, n, "Block", { a.x + la.x * o, y, a.z + la.z * o }, { b.x + lb.x * o, y, b.z + lb.z * o }, w, h, c, m, near)
			end
			rail(0, -1, HALF * 2, 2, "Deck", asphalt, "Asphalt")
			for _, e in { -1, 1 } do
				rail((HALF + 2.4) * e, -1.12, 5.4, 2, "Shoulder", "#c08a58", "Sand")
				rail((HALF - 1.4) * e, 0.03, 0.6, 0.06, "EdgeLine", "#f4f4f4", "SmoothPlastic")
			end
			if math.floor(s / 10) % 3 < 1 then
				rail(0, 0.03, 0.7, 0.06, "MiddleLine", "#f0b92e", "SmoothPlastic")
			end
		end
	end
	local function desert(list)
		local out = {}
		box(out, "Ground", "Block", 0, -2.35, 600, 5200, 4, 5200, "#cd9460", "Sand", { lod = "near", whole = 99 })
		road(out, "#57525a")
		table.insert(list, section(out))
		-- Plants, rocks and red spires along it.
		for k = 1, 130 do
			local s = hash(k, 3) * (PATH.len - 20)
			local p, t = CardDrive.on(PATH, s)
			local l = CardDrive.left(t)
			local e = if k % 2 == 0 then 1 else -1
			local d = (HALF + 9 + hash(k, 5) ^ 2 * 110) * e
			local x, z = p.x + l.x * d, p.z + l.z * d
			local clear = true
			for q = 0, PATH.len - 1, 10 do
				local c = CardDrive.on(PATH, q)
				if (c.x - x) ^ 2 + (c.z - z) ^ 2 < (HALF + 7) ^ 2 then
					clear = false
					break
				end
			end
			if not clear then
				continue
			end
			local q = {}
			local w = hash(k, 7)
			if w < 0.36 then
				Cover.sage(q, 0, -0.4, 0, k)
			elseif w < 0.6 then
				Cover.tuft(q, 0, -0.4, 0, k)
			elseif w < 0.7 then
				Cover.yucca(q, 0, -0.4, 0, k)
			elseif w < 0.78 then
				Cover.joshua(q, 0, -0.4, 0, k)
			else
				Cover.rocks(q, 0, -0.4, 0, k)
			end
			for _, pc in q do
				pc.lod, pc.whole = "near", 4
			end
			table.insert(list, { x = x, y = 0, z = z, yaw = hash(k, 9) * 6, tilt = 0, pieces = q })
		end
		for k = 1, 18 do
			local s = hash(k, 13) * (PATH.len - 20)
			local e = if k % 2 == 0 then 1 else -1
			local q = {}
			Places.hoodoo(q, k, 0.8 + hash(k, 15) * 0.7)
			table.insert(list, { x = e * (150 + hash(k, 17) * 230), y = -1, z = s, yaw = 0, tilt = 0, pieces = q })
		end
		-- Mesas far off: banded, stepped.
		local far = {}
		for k = 0, 21 do
			local an = k / 22 * math.pi * 2 + hash(k, 21) * 0.2
			local R = 1000 + 380 * hash(k, 23)
			local x, z = math.cos(an) * R, 640 + math.sin(an) * R
			local w = 210 + 230 * hash(k, 25)
			local H = 90 + 150 * hash(k, 27)
			local y = -2
			for b = 0, 5 do
				local h = H / 6
				local n = w * (1.2 - 0.075 * b - (if b % 2 == 1 then 0.03 else 0))
				post(far, "Mesa", x, y, z, h + 1, n, ROCK[(k + b) % #ROCK + 1], "Sandstone", { lod = "near", whole = 60 })
				post(far, "Mesa", x + n * 0.38, y, z + n * 0.12, h * 0.96, n * 0.62, ROCK[(k + b + 1) % #ROCK + 1], "Sandstone", { lod = "near", whole = 60 })
				y += h
			end
			box(far, "Scree", "Egg", x, -8, z, w * 1.9, H * 0.55, w * 1.9, "#bd7a4e", "Sand", { lod = "near", whole = 60 })
		end
		table.insert(list, section(far))
	end
	function OUT.breakaway()
		return {
			id = "breakaway",
			car = "breakaway",
			smoke = "#f3e2cf",
			drive = { kind = "road", path = PATH, drift = { { 0, 0 }, { 170, 0 }, { 240, 0.6 }, { 420, 0.55 }, { 500, -0.1 }, { 640, -0.65 }, { 860, -0.55 }, { 960, 0.1 }, { 1090, 0.6 }, { 1300, 0.5 } }, from = 60, time = 11, speed = { { 0, 88 } }, grip = 1.7, power = 60 },
			shots = {
				{ kind = "orbit", time = 2.6, from = 150, till = 118, at = { 25, 8, 0 }, to = { 24, 6, 0 }, look = { 0, 1.6, 0 }, fov = 38, shake = 0.4 },
				{ kind = "orbit", time = 3, from = 96, till = 70, at = { 21, 2.6, 0 }, to = { 20.5, 3, 0 }, look = { 0, 2, 0 }, fov = 42, shake = 0.7 },
				{ kind = "orbit", time = 2.8, from = 128, till = 96, at = { 26, 11, 0 }, to = { 24, 7, 0 }, look = { 0, 1.4, 0 }, fov = 38, shake = 0.4 },
				{ kind = "orbit", time = 2.6, from = 52, till = 26, at = { 24, 3.6, 0 }, to = { 22, 4, 0 }, look = { 0, 2.2, 0 }, fov = 36, shake = 0.5 },
			},
			set = function()
				local list = {}
				desert(list)
				return list
			end,
			look = { ambient = "#e9c3a6", ground = "#c98f63", hemi = 2.1, sun = "#ffe0b4", sunPower = 3, sunDir = { 0.25, 0.72, 0.5 }, sky = "#ffd9ae", skyTop = "#3f8fd6", fog = "#f0c49a", fogStart = 380, fogEnd = 2100, exposure = -0.1, lift = 0, bloom = 0.5, threshold = 1.2, saturation = -0.12, contrast = 0.1, early = 0, lamps = 0.5, brightness = 2, moon = 1 },
		}
	end
	return OUT
end
