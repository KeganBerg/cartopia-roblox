--!strict
-- Inside Station 13 (shared/StationThirteen has the rules): each room a hollow of its own far under
-- Velora, stepped into behind a fade (client/StationThirteen builds a room as you're about to go in
-- and clears it once you've gone). A room is a frame { x, y, z } whose z runs from the way in to the
-- way out; everything's a list of pieces in shared/IslandKit's shape (u = x, v = z).
--
--   hall      Ashgate's ticket hall, shut since 1978: green tiles and cream vaults, six wooden ticket
--             booths down the left, six posters down the right, lockers and a key rack either side of
--             the gate. What each player's own numbers are goes on top (Rooms.hallNumbers).

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Kit = shared("IslandKit")
local Station = shared("StationThirteen")

local Rooms = {}

type Piece = { [string]: any }
type Out = { Piece }
export type Room = { x: number, y: number, z: number, half: number, z0: number, z1: number, low: number, high: number }

local box, post, rod, hash = Kit.box, Kit.post, Kit.rod, Kit.hash
local HALF_PI = math.pi / 2
local near = { lod = "near" }

-- Line Zero's colours, dulled by fifty years.
local GREEN, GREEN_D, GREEN_L = "#3f7d5e", "#2a5743", "#5f9a7b"
local CREAM, CREAM_D = "#d9d0b8", "#b9ae93"
local WOOD, WOOD_D, WOOD_L = "#7a5434", "#573a24", "#96693f"
local BRASS, BRASS_D = "#b18b45", "#7f6230"
local IRON, DARK = "#3a4143", "#23282a"
local PAPER, INK = "#e9dfc3", "#2b2a26"
local WARM = "#ffd9a0"

Rooms.ROOMS = {} :: { [string]: Room }
do
	local function room(id: string, x: number, y: number, z: number, half: number, z0: number, z1: number, low: number, high: number)
		Rooms.ROOMS[id] = { x = x, y = y, z = z, half = half, z0 = z0, z1 = z1, low = low, high = high }
	end
	room("hall", -7000, -110, 6400, 40, -16, 112, -8, 40)
end
function Rooms.where(x: number, y: number, z: number): string?
	if y > -40 then
		return nil
	end
	for id, r in Rooms.ROOMS do
		if math.abs(x - r.x) <= r.half and z >= r.z + r.z0 and z <= r.z + r.z1 and y >= r.y + r.low and y <= r.y + r.high then
			return id
		end
	end
	return nil
end
function Rooms.at(id: string, u: number, y: number, v: number): { x: number, y: number, z: number }
	local r = Rooms.ROOMS[id]
	return { x = r.x + u, y = r.y + y, z = r.z + v }
end

-- A face to hang things on: at (u, v), looking out toward `ry` (0 faces -v, pi +v, -pi/2 +u, pi/2 -u).
-- put(r, y, o, ...): r studs right of its middle as you look at it, o out from it.
type Put = (n: string, s: string, r: number, y: number, o: number, w: number, h: number, d: number, c: string, m: string?, extra: { [string]: any }?) -> Piece
local function on(out: Out, u: number, v: number, ry: number): Put
	local c, s = math.cos(ry), math.sin(ry)
	return function(n, shape, r, y, o, w, h, d, colour, m, extra)
		local e: { [string]: any } = { lod = "near" }
		if extra then
			for k, x in extra do
				e[k] = x
			end
		end
		local lx, lz = -r, -o
		local p = box(out, n, shape, u + lx * c + lz * s, y, v - lx * s + lz * c, w, h, d, colour, m, e)
		p.ry = ry + (p.ry or 0)
		return p
	end
end
local FACE = { left = -HALF_PI, right = HALF_PI, far = 0, back = math.pi }

-- ---- The hall --------------------------------------------------------------------------------------------

local HW, LEN, EAVES, TOP = 34, 96, 19, 31 -- half its width, its length, the walls' and the vault's height
Rooms.HALL = { half = HW, len = LEN }
local BOOTH0, BOOTH = 15, 13 -- the first booth's middle and the step to the next
local function spot(k: number): number
	return BOOTH0 + (k - 1) * BOOTH
end
local LETTERS = { "A", "B", "C", "D", "E", "F" }
Rooms.LETTERS = LETTERS
local ON_LOCKER, ON_HOOK = 4.4, 4.2 -- a locker's width, the step between hooks

-- Six posters, each a flat picture in a few shapes, W by H about its middle.
local PW, PH = 7.2, 10
local POSTER: { (Put, number) -> () } = {
	-- The Lighthouse
	function(put, r)
		put("PosterSky", "Block", r, 11, 0.62, PW, PH, 0.1, "#2f5d73")
		put("PosterSea", "Block", r, 7.2, 0.66, PW, 2.4, 0.1, "#1d3f52")
		put("PosterRock", "Block", r - 0.6, 7.9, 0.7, 3.4, 1.2, 0.1, "#50483d")
		for k = 0, 3 do
			put("PosterTower", "Block", r - 0.6, 9.1 + k * 1.1, 0.74, 1.9 - k * 0.2, 1.1, 0.1, if k % 2 == 0 then "#e8e0cc" else "#b5493a")
		end
		put("PosterLamp", "Block", r - 0.6, 13.6, 0.74, 1, 0.9, 0.1, "#f2c14e")
		put("PosterBeam", "Block", r + 1.6, 13.9, 0.7, 3.2, 0.9, 0.1, "#e8d391", nil, { rz = -0.16 })
	end,
	-- The Circus
	function(put, r)
		put("PosterSky", "Block", r, 11, 0.62, PW, PH, 0.1, "#d9a441")
		for k = -2, 2 do
			put("PosterTent", "Block", r + k * 1.1, 8.4, 0.68, 1.1, 3.6, 0.1, if k % 2 == 0 then "#b23b33" else "#efe5cb")
			put("PosterRoof", "Block", r + k * 0.72, 11.5, 0.7, 0.75, 3.2, 0.1, if k % 2 == 0 then "#b23b33" else "#efe5cb", nil, { rz = k * -0.3 })
		end
		put("PosterPole", "Block", r, 13.6, 0.72, 0.16, 1.8, 0.1, "#4a3527")
		put("PosterFlag", "Block", r + 0.7, 14.1, 0.72, 1.3, 0.7, 0.1, "#2f6b72")
	end,
	-- The Racing Car
	function(put, r)
		put("PosterSky", "Block", r, 11, 0.62, PW, PH, 0.1, "#efe0bd")
		put("PosterSun", "Cylinder", r + 1.4, 13.2, 0.64, 0.1, 3, 3, "#d9703a", nil, { ry = HALF_PI })
		put("PosterRoad", "Block", r, 7.1, 0.66, PW, 2.2, 0.1, "#5a5348")
		put("PosterCar", "Block", r, 9.1, 0.72, 5.2, 1.3, 0.1, "#2f7a55")
		put("PosterCab", "Block", r - 0.5, 10.1, 0.7, 2, 0.9, 0.1, "#224f3a")
		for _, s in { -1, 1 } do
			put("PosterWheel", "Cylinder", r + s * 1.7, 8.4, 0.78, 0.1, 1.5, 1.5, "#26221e", nil, { ry = HALF_PI })
			put("PosterHub", "Cylinder", r + s * 1.7, 8.4, 0.84, 0.1, 0.6, 0.6, "#efe0bd", nil, { ry = HALF_PI })
		end
	end,
	-- The Mountain
	function(put, r)
		put("PosterSky", "Block", r, 11, 0.62, PW, PH, 0.1, "#b9563f")
		put("PosterMoon", "Cylinder", r - 1.8, 14, 0.64, 0.1, 1.6, 1.6, "#f0dfb6", nil, { ry = HALF_PI })
		for _, q in { { -1.05, 8.6, 3.5, "#47606f" }, { 1, 9.2, 3.6, "#2f3f4e" } } do
			local dr, y, size = q[1] :: number, q[2] :: number, q[3] :: number
			local o = if dr > 0 then 0.72 else 0.66
			put("PosterPeak", "Block", r + dr, y, o, size, size, 0.1, q[4] :: string, nil, { rz = math.pi / 4 })
			put("PosterSnow", "Block", r + dr, y + size * 0.47, o + 0.03, size * 0.33, size * 0.33, 0.1, "#efe8d8", nil, { rz = math.pi / 4 })
		end
		put("PosterTrees", "Block", r, 7.4, 0.82, PW, 2.8, 0.1, "#23382e")
	end,
	-- The Orchestra
	function(put, r)
		put("PosterSky", "Block", r, 11, 0.62, PW, PH, 0.1, "#3b3357")
		put("PosterCello", "Cylinder", r, 8.4, 0.68, 0.1, 3.6, 3.6, "#a9622f", nil, { ry = HALF_PI })
		put("PosterCello", "Cylinder", r, 10.8, 0.68, 0.1, 2.7, 2.7, "#a9622f", nil, { ry = HALF_PI })
		put("PosterNeck", "Block", r, 13.1, 0.74, 0.55, 3.8, 0.1, "#4b2a18")
		for _, s in { -1, 1 } do
			put("PosterString", "Block", r + s * 0.13, 11, 0.8, 0.06, 6.4, 0.06, "#efe0bd")
		end
		put("PosterBow", "Block", r + 0.4, 9.7, 0.84, 6, 0.22, 0.1, "#efe0bd", nil, { rz = 0.35 })
	end,
	-- The Balloon
	function(put, r)
		put("PosterSky", "Block", r, 11, 0.62, PW, PH, 0.1, "#7fb0ad")
		put("PosterHill", "Block", r, 6.9, 0.66, PW, 1.8, 0.1, "#4d6f45")
		put("PosterBalloon", "Cylinder", r, 12.6, 0.68, 0.1, 5, 5, "#c8553d", nil, { ry = HALF_PI })
		put("PosterStripe", "Block", r, 12.6, 0.76, 1.3, 4.7, 0.08, "#ecd9a8")
		for _, s in { -1, 1 } do
			put("PosterRope", "Block", r + s * 0.55, 9.6, 0.7, 0.08, 1.7, 0.06, "#3b2d20")
		end
		put("PosterBasket", "Block", r, 8.5, 0.74, 1.4, 0.9, 0.1, "#7a5434")
	end,
}

-- A shape for each hook's brass tag, in a few pieces round (r, y).
local function emblem(put: Put, id: string, r: number, y: number, o: number, c: string)
	local function disc(dr: number, dy: number, d: number, colour: string, oo: number)
		put("TagShape", "Cylinder", r + dr, y + dy, o + oo, 0.1, d, d, colour, "Metal", { ry = HALF_PI })
	end
	local function bar(dr: number, dy: number, w: number, h: number, rz: number?)
		put("TagShape", "Block", r + dr, y + dy, o, w, h, 0.1, c, "Metal", { rz = rz })
	end
	if id == "star" then
		for k = 0, 2 do
			bar(0, 0, 1.5, 0.42, k * math.pi / 3)
		end
	elseif id == "moon" then
		disc(0, 0, 1.4, c, 0)
		disc(0.38, 0.15, 1.15, GREEN_D, 0.06)
	elseif id == "sun" then
		for k = 0, 3 do
			bar(0, 0, 1.7, 0.2, k * math.pi / 4)
		end
		disc(0, 0, 0.95, c, 0.05)
	elseif id == "bell" then
		disc(0, 0.22, 0.95, c, 0)
		bar(0, -0.1, 0.95, 0.7)
		bar(0, -0.45, 1.35, 0.22)
		disc(0, -0.68, 0.34, c, 0)
	elseif id == "crown" then
		bar(0, -0.4, 1.4, 0.45)
		for k = -1, 1 do
			bar(k * 0.52, 0.1, 0.32, 0.8)
			disc(k * 0.52, 0.58, 0.36, c, 0)
		end
	else
		bar(0, 0, 0.22, 1.35)
		bar(0, 0.4, 0.9, 0.2)
		bar(-0.38, -0.5, 0.75, 0.22, 0.6)
		bar(0.38, -0.5, 0.75, 0.22, -0.6)
	end
end

local function hall(): Out
	local out: Out = {}
	-- The floor: worn terrazzo in big squares, a green border.
	box(out, "FloorBed", "Block", 0, -2.1, LEN / 2, HW * 2 + 6, 4, LEN + 6, "#6d675a", "Concrete", { lod = "near", solid = true })
	local S = 8
	for i = -4, 3 do
		for j = 0, 11 do
			local edge = i == -4 or i == 3
			local r = hash(i + 9, j + 3)
			local c = if edge then (if r < 0.5 then GREEN_D else "#2f604a") elseif (i + j) % 2 == 0 then (if r < 0.5 then "#cfc5ab" else "#c8bda2") else (if r < 0.5 then "#a79d86" else "#a0957d")
			box(out, "FloorTile", "Block", (i + 0.5) * S, -0.05, (j + 0.5) * S, S - 0.12, 0.3, S - 0.12, c, "Marble", { lod = "near", solid = true })
		end
	end
	-- Walls: a black skirting, glazed green tiles to over head height, a rail, cream plaster over it.
	for _, f in { { -HW, LEN / 2, FACE.left, LEN }, { HW, LEN / 2, FACE.right, LEN }, { 0, 0, FACE.back, HW * 2 }, { 0, LEN, FACE.far, HW * 2 } } do
		local put, long = on(out, f[1], f[2], f[3]), f[4]
		local gate = f[3] == FACE.far or f[3] == FACE.back
		-- (Both ends have an arch in the middle: the way in, and the gate.)
		local spans = if gate then { { -HW, -8 }, { 8, HW } } else { { -long / 2, long / 2 } }
		for _, s in spans do
			local a, b = s[1], s[2]
			local mid, w = (a + b) / 2, b - a
			put("Wall", "Block", mid, EAVES / 2, -1.5, w, EAVES + 1, 3, CREAM, "Plaster", { solid = true })
			put("Skirting", "Block", mid, 0.6, 0.3, w, 1.2, 0.6, DARK, "Marble")
			put("TileRail", "Block", mid, 5, 0.32, w, 0.4, 0.64, GREEN_L, "Marble")
			local n = math.max(1, math.floor(w / 4 + 0.5))
			for k = 0, n - 1 do
				for q = 0, 1 do
					local r = hash(k + math.floor(mid) + 50, q + math.floor(f[2]) + 7)
					put("WallTile", "Block", a + (k + 0.5) * w / n, 2.05 + q * 1.8, 0.2, w / n - 0.1, 1.7, 0.4, if r < 0.3 then GREEN_D elseif r < 0.85 then GREEN else GREEN_L, "Marble")
				end
			end
			put("Cornice", "Block", mid, EAVES - 0.6, 0.5, w, 1.2, 1, GREEN_D, "Marble")
		end
		if gate then
			put("OverArch", "Block", 0, 16.5, -1.5, 16, 6, 3, CREAM, "Plaster", { solid = true })
			put("Cornice", "Block", 0, EAVES - 0.6, 0.5, 16, 1.2, 1, GREEN_D, "Marble")
			-- (The end of the vault above it.)
			put("Gable", "Block", 0, EAVES + 6, -1.5, HW * 2, 13, 3, CREAM_D, "Plaster")
			for _, s in { -1, 1 } do
				put("ArchPier", "Block", s * 8.6, 6.8, 0.5, 1.8, 13.6, 1.6, GREEN_D, "Marble", { solid = true })
			end
			put("ArchHead", "Block", 0, 14.2, 0.6, 19, 1.4, 1.8, GREEN_D, "Marble")
		end
	end
	-- The vault: flat panels leaning in from each side to a strip along the crown, on green iron ribs.
	local LEAN = { { HW, EAVES }, { 26, 25.5 }, { 14, 29.6 }, { 0, TOP } }
	for _, s in { -1, 1 } do
		for k = 1, 3 do
			local a, b = LEAN[k], LEAN[k + 1]
			local du, dy = b[1] - a[1], b[2] - a[2]
			local w = math.sqrt(du * du + dy * dy)
			local rz = math.atan2(dy, du * s)
			box(out, "Vault", "Block", s * (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 + 0.6, LEN / 2, w + 0.6, 1, LEN + 2, if k == 3 then CREAM else CREAM_D, "Plaster", { lod = "near", rz = rz })
			for j = 0, 7 do
				box(out, "VaultRib", "Block", s * (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 - 0.2, 6 + j * 12, w + 0.5, 0.9, 1, GREEN_D, "Metal", { lod = "near", rz = rz })
			end
		end
	end
	-- Globe lamps down the middle in pairs: some have given up.
	for j = 0, 3 do
		for _, s in { -1, 1 } do
			local v, u = 12 + j * 24, s * 13
			local lit = not (j == 1 and s == 1) and not (j == 2 and s == -1)
			rod(out, "LampStem", { u, 29.4, v }, { u, 21.4, v }, 0.3, BRASS_D, "Metal", near)
			post(out, "LampCap", u, 20.9, v, 0.6, 1.8, BRASS, "Metal", near)
			box(out, "LampGlobe", "Ball", u, 19.6, v, 2.8, 2.8, 2.8, if lit then "#fff0cf" else "#8d8877", if lit then "Neon" else "SmoothPlastic", { lod = "near", light = if lit then { range = 46, brightness = 1.1, colour = WARM } else nil })
		end
	end
	-- Six ticket booths down the left.
	for k = 1, Station.EACH do
		local put = on(out, -HW, spot(k), FACE.left)
		put("BoothBase", "Block", 0, 2.4, 2, 11.2, 4.8, 4, WOOD, "Wood", { solid = true })
		put("BoothPlinth", "Block", 0, 0.4, 2.1, 11.5, 0.8, 4.4, WOOD_D, "Wood")
		for q = -1, 1 do
			put("BoothPanel", "Block", q * 3.5, 2.6, 4.05, 2.9, 2.8, 0.2, WOOD_L, "Wood")
			put("BoothInset", "Block", q * 3.5, 2.6, 4.17, 2.2, 2.1, 0.1, WOOD, "Wood")
		end
		put("BoothCounter", "Block", 0, 5, 2.4, 11.6, 0.5, 5.2, WOOD_D, "Wood", { solid = true })
		for _, s in { -1, 1 } do
			put("BoothPost", "Block", s * 5.1, 9, 3.4, 1, 7.6, 1, WOOD, "Wood")
			put("BoothSide", "Block", s * 5.3, 9, 1.6, 0.5, 7.6, 3, WOOD_D, "Wood")
		end
		put("BoothBack", "Block", 0, 9, 0.55, 10.4, 7.6, 0.2, "#2f2a22", "Wood")
		put("BoothHead", "Block", 0, 13.6, 2.1, 11.8, 2.2, 4.4, WOOD, "Wood")
		put("BoothCrown", "Block", 0, 14.9, 2.2, 12.4, 0.5, 5, WOOD_D, "Wood")
		put("BoothLetter", "Block", -3.8, 13.6, 4.4, 2, 1.7, 0.2, GREEN_D, "SmoothPlastic", { text = LETTERS[k], font = "Oswald", tc = "#f3ead2", ts = "none", pad = 0.08 })
		put("BoothTickets", "Block", 1.2, 13.6, 4.4, 6.6, 1.4, 0.2, WOOD_D, "SmoothPlastic", { text = "TICKETS", font = "Oswald", tc = "#e3c886", ts = "none", pad = 0.1 })
		-- Its brass bars, and the little arch to pass a ticket through.
		for q = -4, 4 do
			local low = if math.abs(q) <= 1 then 7 else 5.25
			put("BoothBar", "Cylinder", q * 1.04, (low + 12.5) / 2, 3.5, 12.5 - low, 0.22, 0.22, BRASS, "Metal", { rz = HALF_PI })
		end
		put("BoothRail", "Block", 0, 9.6, 3.5, 9.2, 0.3, 0.3, BRASS, "Metal")
		put("BoothSill", "Block", 0, 7, 3.5, 3.4, 0.25, 0.4, BRASS, "Metal")
		-- (Inside: a stool's back, a ledger, a lamp.)
		put("BoothLedger", "Block", 1.8, 5.5, 2, 1.9, 0.4, 1.4, if k % 2 == 0 then "#7c3b33" else "#31506a", "SmoothPlastic", { ry = 0.3 })
		put("BoothStamp", "Block", -2.3, 5.7, 2.6, 0.7, 0.9, 0.7, BRASS_D, "Metal")
		if k % 2 == 1 then
			put("BoothLamp", "Block", 0, 12.1, 2, 3, 0.3, 0.8, "#ffe2a8", "Neon", { light = { range = 13, brightness = 0.8, colour = WARM } })
		end
		put("BoothCobweb", "Block", 4.2, 12, 3.3, 1.8, 0.05, 1.2, "#d8d6cc", "SmoothPlastic", { lod = "fine", rz = 0.8, t = 0.55 })
	end
	-- Six posters down the right, in oak frames, a picture light over each; benches between.
	for k = 1, Station.EACH do
		local put = on(out, HW, spot(Station.EACH + 1 - k), FACE.right)
		put("PosterFrame", "Block", 0, 11, 0.3, PW + 1.3, PH + 1.3, 0.6, WOOD_D, "Wood")
		POSTER[k](put, 0)
		put("PosterName", "Block", 0, 15.3, 0.92, PW, 1.4, 0.1, PAPER, "SmoothPlastic", { text = string.upper(Station.POSTERS[k]), font = "Oswald", tc = INK, ts = "none", pad = 0.1 })
		put("PosterLight", "Block", 0, 17, 1.4, 4, 0.4, 0.6, BRASS, "Metal")
		if k % 2 == 0 then
			put("PosterGlow", "Block", 0, 16.75, 1.4, 3.6, 0.12, 0.4, "#ffe7b5", "Neon", { light = { range = 15, brightness = 0.7, colour = WARM } })
		end
		if k < Station.EACH then
			-- (A slatted bench under each gap.)
			local r = BOOTH / 2
			for q = 0, 2 do
				put("BenchSlat", "Block", r, 2.2, 1.5 + q * 0.95, 7, 0.3, 0.8, WOOD_L, "Wood", { solid = true })
			end
			put("BenchBack", "Block", r, 3.8, 0.95, 7, 1.3, 0.25, WOOD_L, "Wood")
			for _, s in { -1, 1 } do
				put("BenchLeg", "Block", r + s * 2.9, 1.1, 2.3, 0.35, 2.2, 2.6, IRON, "Metal")
			end
		end
	end
	-- The far wall: the lockers left of the gate, the key rack right of it.
	local far = on(out, 0, LEN, FACE.far)
	far("LockerTop", "Block", -21, 10.6, 1.8, 26.4 + 0.8, 0.6, 3.8, GREEN_D, "Metal")
	for k = 1, Station.EACH do
		local r = -21 + (k - 3.5) * ON_LOCKER
		far("Locker", "Block", r, 5.2, 1.7, ON_LOCKER - 0.1, 10.3, 3.4, if k % 2 == 0 then "#58786a" else "#4f6f61", "Metal", { solid = true })
		far("LockerDoor", "Block", r, 5.3, 3.45, ON_LOCKER - 0.6, 9.4, 0.2, "#6a8c7c", "Metal")
		for q = 0, 2 do
			far("LockerVent", "Block", r, 1.6 + q * 0.5, 3.58, 2.2, 0.2, 0.1, DARK, "Metal")
		end
		far("LockerHandle", "Block", r + 1.3, 5, 3.75, 0.3, 1.3, 0.4, BRASS, "Metal")
		far("LockerName", "Block", r, 9, 3.6, 3.3, 1, 0.1, PAPER, "SmoothPlastic", { text = Station.LOCKERS[k], font = "Oswald", tc = INK, ts = "none", pad = 0.1 })
	end
	far("LockerSign", "Block", -21, 12.4, 0.8, 13, 1.7, 0.4, GREEN_D, "SmoothPlastic", { text = "STAFF LOCKERS", font = "Oswald", tc = "#f3ead2", ts = "none", pad = 0.12 })
	far("RackBoard", "Block", 21, 7.4, 0.6, 26.4, 7, 0.8, WOOD_D, "Wood")
	far("RackFelt", "Block", 21, 7.4, 1.05, 25.4, 6, 0.1, GREEN_D, "Fabric")
	for k, id in Station.HOOKS do
		local r = 21 + (k - 3.5) * ON_HOOK
		far("HookPlate", "Block", r, 9.7, 1.15, 2.6, 0.35, 0.12, BRASS_D, "Metal")
		emblem(far, id, r, 8.4, 1.2, BRASS)
		far("Hook", "Block", r, 7.1, 1.4, 0.25, 0.7, 0.6, BRASS, "Metal")
	end
	far("RackSign", "Block", 21, 12.4, 0.8, 13, 1.7, 0.4, GREEN_D, "SmoothPlastic", { text = "STATION KEYS", font = "Oswald", tc = "#f3ead2", ts = "none", pad = 0.12 })
	far("GateSign", "Block", 0, 16.6, 1, 15, 2.4, 0.5, GREEN_D, "SmoothPlastic", { text = "LINE ZERO", font = "Oswald", tc = "#ffffff", ts = "none", glow = true, pad = 0.12 })
	far("GateSignLine", "Block", 0, 15.2, 1.1, 15, 0.3, 0.5, "#4dffa0", "Neon")
	-- The near end: the stairs you came down, bricked up past the first landing, and the station's name.
	local back = on(out, 0, 0, FACE.back)
	back("StationName", "Block", 0, 16.6, 1, 15, 2.4, 0.5, "#f3ead2", "SmoothPlastic", { text = "ASHGATE", font = "Oswald", tc = GREEN_D, ts = "none", pad = 0.12 })
	-- Either side of them: the last night's departures, and the city's notice.
	back("DepartFrame", "Block", -21, 11, 0.4, 19, 9.6, 0.8, WOOD_D, "Wood")
	back("DepartBoard", "Block", -21, 11, 0.8, 18, 8.6, 0.2, DARK, "SmoothPlastic")
	for k, t in { { "DEPARTURES", "#f2c14e" }, { "11:20  VELORA SQUARE", CREAM }, { "11:40  VELORA SQUARE", CREAM }, { "12:00  LAST TRAIN  DELAYED", "#ff8a6b" } } do
		back("DepartRow", "Block", -21, 14.1 - (k - 1) * 2.05, 0.95, 16.8, 1.7, 0.1, "#1a1e20", "SmoothPlastic", { text = t[1], font = "Oswald", tc = t[2], ts = "none", pad = 0.12 })
	end
	back("NoticeFrame", "Block", 21, 11, 0.4, 13, 9.6, 0.8, WOOD_D, "Wood")
	back("NoticePaper", "Block", 21, 11, 0.8, 12, 8.6, 0.2, PAPER, "SmoothPlastic")
	for k, t in { "NOTICE", "LINE ZERO IS CLOSED", "THIS STATION WILL BE", "TAKEN OFF ALL MAPS", "1978" } do
		back("NoticeLine", "Block", 21, 14.2 - (k - 1) * 1.6, 0.95, 10.8, if k == 1 then 1.7 else 1.35, 0.1, PAPER, "SmoothPlastic", { text = t, font = "Oswald", tc = if k == 1 then "#a5402f" else INK, ts = "none", pad = 0.1 })
	end
	for k = 0, 7 do
		box(out, "Stair", "Block", 0, k * 0.55 + 0.27, -1 - k * 1.5, 15.4, 0.55 + k * 0.001, 1.6, "#8f8875", "Concrete", { lod = "near", solid = true })
		if k > 0 then
			box(out, "StairFill", "Block", 0, k * 0.275, -1 - k * 1.5, 15.4, k * 0.55, 1.5, "#7d7665", "Concrete", { lod = "near", solid = true })
		end
		box(out, "StairNose", "Block", 0, k * 0.55 + 0.5, -0.28 - k * 1.5, 15.4, 0.14, 0.2, BRASS, "Metal", near)
	end
	for _, s in { -1, 1 } do
		box(out, "StairWall", "Block", s * 8.6, 8, -8, 1.8, 18, 14, GREEN, "Marble", { lod = "near", solid = true })
		rod(out, "StairRail", { s * 7.2, 3.4, -1 }, { s * 7.2, 7.4, -12 }, 0.3, BRASS, "Metal", near)
	end
	box(out, "StairRoof", "Block", 0, 15, -8, 17, 1.6, 14, CREAM_D, "Plaster", near)
	local brick = on(out, 0, -13.4, FACE.back)
	for q = 0, 8 do
		for k = 0, 4 do
			local r = hash(q, k + 40)
			brick("Brick", "Block", -6.6 + k * 3.3 + (if q % 2 == 0 then 0 else 1.2) - 0.6, 4.9 + q * 1.15, 0.2 * r, 3.15, 1.02, 1.2, if r < 0.4 then "#8c4a38" elseif r < 0.8 then "#9c5642" else "#7b3f30", "Brick")
		end
	end
	brick("BrickCore", "Block", 0, 9, -1, 17, 12, 1.4, "#cfc5b2", "Concrete", { solid = true })
	-- The middle: the great clock on its post, stopped at midnight, seats round it, cases left behind.
	local CV = 48
	post(out, "ClockFoot", 0, 0, CV, 1.2, 6.4, GREEN_D, "Marble", { lod = "near", solid = true })
	post(out, "ClockPost", 0, 1.2, CV, 10.4, 1.3, IRON, "Metal", { lod = "near", solid = true })
	post(out, "ClockCollar", 0, 10.4, CV, 0.7, 2.2, BRASS, "Metal", near)
	box(out, "ClockCase", "Block", 0, 13.7, CV, 5.4, 5.4, 5.4, GREEN_D, "Metal", near)
	box(out, "ClockCap", "Block", 0, 16.7, CV, 6.2, 0.7, 6.2, BRASS_D, "Metal", near)
	box(out, "ClockBall", "Ball", 0, 17.7, CV, 1.5, 1.5, 1.5, BRASS, "Metal", near)
	for q = 0, 3 do
		local a = q * HALF_PI
		local put = on(out, -math.sin(a) * 2.7, CV - math.cos(a) * 2.7, a)
		put("ClockFace", "Cylinder", 0, 13.7, 0.05, 0.2, 4.7, 4.7, "#f3e9cc", "Neon", { ry = HALF_PI, t = 0.12 })
		for h = 0, 11 do
			local t = h * math.pi / 6
			put("ClockMark", "Block", math.sin(t) * 1.95, 13.7 + math.cos(t) * 1.95, 0.2, 0.16, if h % 3 == 0 then 0.6 else 0.35, 0.08, INK, nil, { rz = t })
		end
		put("ClockHand", "Block", 0, 14.3, 0.24, 0.26, 1.4, 0.08, INK)
		put("ClockHand", "Block", 0, 14.6, 0.3, 0.14, 1.9, 0.08, INK)
		put("ClockBoss", "Cylinder", 0, 13.7, 0.34, 0.1, 0.45, 0.45, BRASS, "Metal", { ry = HALF_PI })
		-- (A curved seat's worth of slats each side of the post.)
		local seat = on(out, -math.sin(a) * 4.2, CV - math.cos(a) * 4.2, a)
		for k = 0, 1 do
			seat("RoundSeat", "Block", 0, 2.2, 0.4 + k * 1, 7 + k * 1.6, 0.3, 0.9, WOOD_L, "Wood", { solid = true })
		end
		for _, s in { -1, 1 } do
			seat("RoundLeg", "Block", s * 2.8, 1.1, 0.9, 0.35, 2.2, 1.6, IRON, "Metal")
		end
	end
	for k, c in { { -13, 30, "#8b3f34" }, { -15.2, 31.5, "#3f5f7a" }, { 14, 66, "#6d5a3a" }, { 15.4, 68.4, "#4c7056" }, { 12.6, 68.6, "#8a6a3c" } } do
		local ry = hash(k, 8) * 3
		local tall = k % 2 == 0
		local w, h = if tall then 1.9 else 3.2, if tall then 2.9 else 2
		box(out, "Suitcase", "Block", c[1] :: number, h / 2 + 0.1, c[2] :: number, w, h, 1, c[3] :: string, "Leather", { lod = "near", solid = true, ry = ry })
		for _, s in { -1, 1 } do
			local dx = s * w * 0.3
			box(out, "SuitcaseStrap", "Block", (c[1] :: number) + dx * math.cos(ry), h / 2 + 0.1, (c[2] :: number) - dx * math.sin(ry), 0.25, h + 0.08, 1.08, "#3f2d1f", "Leather", { lod = "near", ry = ry })
		end
		box(out, "SuitcaseGrip", "Block", c[1] :: number, h + 0.28, c[2] :: number, 0.9, 0.3, 0.3, "#3f2d1f", "Leather", { lod = "fine", ry = ry })
	end
	-- Paper blown about, and dust gathered at the walls.
	for k = 1, 22 do
		local u, v = (hash(k, 1) - 0.5) * 50, 4 + hash(k, 2) * 88
		if math.abs(u) > 6 or math.abs(v - CV) > 8 then
			box(out, "LoosePaper", "Block", u, 0.13, v, 1.1, 0.04, 0.8, if k % 3 == 0 then "#cbbf9c" else PAPER, "SmoothPlastic", { lod = "fine", ry = hash(k, 3) * 6 })
		end
	end
	return out
end

-- What the four items point at, with this player's numbers (shared/StationThirteen.hall's digits): a
-- brass plate on each booth, a tag on each locker, a corner of each poster and a tag under each hook.
function Rooms.hallNumbers(digits: { { number } }): Out
	local out: Out = {}
	local function plate(put: Put, d: number, r: number, y: number, o: number, size: number)
		put("NumberRim", "Block", r, y, o, size + 0.25, size + 0.25, 0.12, BRASS_D, "Metal")
		put("NumberPlate", "Block", r, y, o + 0.1, size, size, 0.12, "#e0bd6c", "SmoothPlastic", { text = tostring(d), font = "Oswald", tc = "#2a2115", ts = "none", pad = 0.05 })
	end
	local far = on(out, 0, LEN, FACE.far)
	for k = 1, Station.EACH do
		plate(on(out, -HW, spot(k), FACE.left), digits[1][k], 0, 11.2, 3.75, 1.7)
		plate(far, digits[2][k], -21 + (k - 3.5) * ON_LOCKER, 7.2, 3.6, 1.5)
		plate(on(out, HW, spot(Station.EACH + 1 - k), FACE.right), digits[3][k], PW / 2 - 1.1, 7.1, 0.95, 1.6)
		plate(far, digits[4][k], 21 + (k - 3.5) * ON_HOOK, 5.6, 1.5, 1.6)
	end
	return out
end

-- The gate: two leaves of brass bars under the far arch, each round the middle of its foot (s: -1 the
-- left one as you face it, 1 the right), and the wheels' box beside it (client/StationThirteen's prompt).
Rooms.GATE = { u = 0, v = LEN + 1, w = 7.6, h = 13 }
Rooms.WHEELS = { u = 0, y = 6, v = LEN - 0.6 }
function Rooms.leaf(s: number): Out
	local out: Out = {}
	local w, h = Rooms.GATE.w, Rooms.GATE.h
	for _, y in { 0.6, 4.4, h - 0.5 } do
		box(out, "GateRail", "Block", 0, y, 0, w, 0.7, 0.6, BRASS_D, "Metal", { lod = "near", solid = true })
	end
	for k = 0, 6 do
		post(out, "GateBar", (k - 3) * w / 7, 0.2, 0, h - 0.4, 0.36, BRASS, "Metal", { lod = "near", solid = true })
	end
	for k = 0, 5 do
		box(out, "GateScroll", "Ball", (k - 2.5) * w / 7, 5.4, 0, 0.6, 0.6, 0.6, BRASS, "Metal", near)
	end
	box(out, "GateLock", "Block", s * -(w / 2 - 0.6), 6, -0.2, 1.4, 3.4, 0.9, IRON, "Metal", near)
	return out
end

Rooms.IN = { hall = { u = 0, y = 3.4, v = 5 } } :: { [string]: { u: number, y: number, v: number } }

function Rooms.pieces(id: string): Out
	return hall()
end

return Rooms
