--!strict
-- Inside Station 13 (shared/StationThirteen has the rules): each room a hollow of its own far under
-- Velora, stepped into behind a fade (client/StationThirteen builds a room as you're about to go in
-- and clears it once you've gone). A room is a frame { x, y, z } whose z runs from the way in to the
-- way out; everything's a list of pieces in shared/IslandKit's shape (u = x, v = z).
--
--   hall      Ashgate's ticket hall, shut since 1978: green tiles and cream vaults, six wooden ticket
--             booths down the left, six posters down the right, lockers and a key rack either side of
--             the gate. What each player's own numbers are goes on top (Rooms.hallNumbers).
--   tunnel    the old running tunnel: seven stretches of live rail with safe ground between, the last
--             train's red tail lamps at the end of it
--   train     six ribbed steel carriages in a row, roofs and aisles by turns (Station.CAR). It stands
--             still: the tunnel goes by (Rooms.passing, which client/StationThirteen moves)
--   cab       the front of the first carriage, the tunnel coming at its windows
--   depot     the hall where the train was hidden: Leroy's camp, his workbench, and a flat wagon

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
	room("hall", -7000, -110, 200, 40, -16, 112, -8, 40)
	room("tunnel", -7120, -110, 100, 20, -6, 216, -8, 30)
	room("train", -7220, -110, 0, 24, -20, 330, -12, 34)
	room("cab", -7320, -110, 200, 24, -14, 30, -10, 30)
	room("depot", -7440, -110, 200, 50, -8, 124, -8, 50)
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
local SIDE = 22 -- the middle of the lockers and of the key board, each side of the gate
local ON_LOCKER, ON_HOOK = 3.85, 3.75 -- a locker's width, the step between hooks

-- Six posters, each a flat picture in a few shapes, W by H about its middle.
local PW, PH = 7.2, 10
local POSTER: { (Put, number) -> () } = {
	-- The Lighthouse
	function(put, r)
		put("PosterSky", "Block", r, 11, 0.62, PW, PH, 0.1, "#2f5d73")
		put("PosterSea", "Block", r, 7.2, 0.66, PW - 0.04, 2.4, 0.1, "#1d3f52")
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
		-- (A band, three points leaning out from it, a ball on each.)
		bar(0, -0.46, 1.6, 0.4)
		bar(0, -0.18, 1.5, 0.3)
		for k = -1, 1 do
			bar(k * 0.6, 0.14, 0.42, 0.62, -k * 0.35)
			disc(k * 0.74, 0.56 + (if k == 0 then 0.1 else 0), 0.36, c, 0)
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
			put("Gable", "Block", 0, EAVES + 6, -1.5, HW * 2, 13, 2.9, CREAM_D, "Plaster")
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
	far("LockerTop", "Block", -SIDE, 10.6, 1.8, ON_LOCKER * 6 + 0.4, 0.6, 3.8, GREEN_D, "Metal")
	for k = 1, Station.EACH do
		local r = -SIDE + (k - 3.5) * ON_LOCKER
		far("Locker", "Block", r, 5.2, 1.7, ON_LOCKER - 0.1, 10.3, 3.4, if k % 2 == 0 then "#58786a" else "#4f6f61", "Metal", { solid = true })
		far("LockerDoor", "Block", r, 5.3, 3.45, ON_LOCKER - 0.6, 9.4, 0.2, "#6a8c7c", "Metal")
		for q = 0, 2 do
			far("LockerVent", "Block", r, 1.6 + q * 0.5, 3.58, 2.2, 0.2, 0.1, DARK, "Metal")
		end
		far("LockerHandle", "Block", r + 1.15, 5, 3.75, 0.3, 1.3, 0.4, BRASS, "Metal")
		far("LockerName", "Block", r, 9, 3.6, 3, 1, 0.1, "#cbb98d", "SmoothPlastic", { text = Station.LOCKERS[k], font = "Oswald", tc = INK, ts = "none", pad = 0.1 })
	end
	far("LockerSign", "Block", -SIDE, 12.4, 0.8, 13, 1.7, 0.4, GREEN_D, "SmoothPlastic", { text = "STAFF LOCKERS", font = "Oswald", tc = "#f3ead2", ts = "none", pad = 0.12 })
	far("RackBoard", "Block", SIDE, 7.4, 0.6, 23.5, 7, 0.8, WOOD_D, "Wood")
	far("RackFelt", "Block", SIDE, 7.4, 1.05, 22.6, 6, 0.1, GREEN_D, "Fabric")
	for k, id in Station.HOOKS do
		local r = SIDE + (k - 3.5) * ON_HOOK
		far("HookPlate", "Block", r, 9.7, 1.15, 2.6, 0.35, 0.12, BRASS_D, "Metal")
		emblem(far, id, r, 8.4, 1.2, BRASS)
		far("Hook", "Block", r, 7.1, 1.4, 0.25, 0.7, 0.6, BRASS, "Metal")
	end
	far("RackSign", "Block", SIDE, 12.4, 0.8, 13, 1.7, 0.4, GREEN_D, "SmoothPlastic", { text = "STATION KEYS", font = "Oswald", tc = "#f3ead2", ts = "none", pad = 0.12 })
	far("GateSign", "Block", 0, 16.6, 1, 15, 2.4, 0.5, GREEN_D, "SmoothPlastic", { text = "LINE ZERO", font = "Oswald", tc = "#ffffff", ts = "none", glow = true, pad = 0.12 })
	-- (Behind the gate: the top of the way down, dark.)
	box(out, "GateWayFloor", "Block", 0, -0.3, LEN + 8, 18, 0.6, 14, "#1d1f1e", "Concrete", { lod = "near", solid = true })
	box(out, "GateWayEnd", "Block", 0, 7, LEN + 15, 19, 16, 0.6, "#050606", "SmoothPlastic", near)
	box(out, "GateWayTop", "Block", 0, 14.6, LEN + 9, 18, 0.6, 12, "#0a0b0c", "SmoothPlastic", near)
	for _, s in { -1, 1 } do
		box(out, "GateWaySide", "Block", s * 9, 7, LEN + 9, 0.6, 15.6, 12, "#121413", "SmoothPlastic", { lod = "near", solid = true })
	end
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
	box(out, "StairRoof", "Block", 0, 15, -8, 17, 1.6, 13.9, CREAM_D, "Plaster", near)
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
		plate(far, digits[2][k], -SIDE + (k - 3.5) * ON_LOCKER, 7.2, 3.6, 1.5)
		plate(on(out, HW, spot(Station.EACH + 1 - k), FACE.right), digits[3][k], PW / 2 - 1.1, 7.1, 0.95, 1.6)
		plate(far, digits[4][k], SIDE + (k - 3.5) * ON_HOOK, 5.6, 1.5, 1.6)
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
	-- (The lock's two halves meet in the middle, two number wheels on each.)
	local at = s * -(w / 2 - 1.1)
	box(out, "GateLock", "Block", at, 6, -0.2, 2.3, 3, 0.9, IRON, "Metal", near)
	box(out, "GateLockFace", "Block", at, 6, -0.68, 2, 2.6, 0.1, BRASS_D, "Metal", near)
	for _, e in { -0.48, 0.48 } do
		box(out, "GateWheel", "Cylinder", at + e, 6, -0.72, 0.7, 1.7, 1.7, BRASS, "Metal", near)
		box(out, "GateWheelMark", "Block", at + e, 6, -1.56, 0.5, 0.75, 0.1, "#e9dfc3", "SmoothPlastic", near)
	end
	return out
end

-- ---- The tunnel ------------------------------------------------------------------------------------------

local SOOT, SOOT_D, SOOT_L = "#5d5a52", "#48463f", "#716d62"
local RAIL, SLEEPER, BALLAST = "#8d9396", "#4d3b2b", "#4a463f"
local HALF, SIDE_H, CROWN = 14, 11, 19 -- the tunnel's half width, its straight walls and its crown

-- A length of horseshoe tunnel from v0 to v1 (its brick lining, no floor).
local function bore(out: Out, v0: number, v1: number, half: number, side: number, crown: number, solid: boolean)
	local mid, len = (v0 + v1) / 2, v1 - v0
	for _, s in { -1, 1 } do
		box(out, "TunnelSide", "Block", s * (half + 1.5), side / 2 - 1, mid, 3, side + 3, len, SOOT, "Brick", { lod = "near", solid = solid })
		local pts = { { half, side }, { half * 0.8, side + (crown - side) * 0.58 }, { half * 0.42, side + (crown - side) * 0.9 }, { 0, crown } }
		for k = 1, 3 do
			local a, b = pts[k], pts[k + 1]
			local du, dy = b[1] - a[1], b[2] - a[2]
			box(out, "TunnelArch", "Block", s * (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 + 0.7, mid, math.sqrt(du * du + dy * dy) + 0.8, 1.4, len, if k == 2 then SOOT else SOOT_D, "Brick", { lod = "near", rz = math.atan2(dy, du * s) })
		end
	end
end
-- An iron ring round it at v.
local function ring(out: Out, v: number, half: number, side: number, crown: number, c: string, extra: { [string]: any }?)
	local e: { [string]: any } = extra or { lod = "near" }
	for _, s in { -1, 1 } do
		box(out, "TunnelRing", "Block", s * (half - 0.3), side / 2, v, 0.8, side, 1, c, "Metal", table.clone(e))
		local pts = { { half, side }, { half * 0.8, side + (crown - side) * 0.58 }, { half * 0.42, side + (crown - side) * 0.9 }, { 0, crown } }
		for k = 1, 3 do
			local a, b = pts[k], pts[k + 1]
			local du, dy = b[1] - a[1], b[2] - a[2]
			local q = table.clone(e)
			q.rz = math.atan2(dy, du * s)
			box(out, "TunnelRing", "Block", s * (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 - 0.25, v, math.sqrt(du * du + dy * dy) + 0.4, 0.8, 1, c, "Metal", q)
		end
	end
end
-- Track from v0 to v1: sleepers and two running rails at +-3.9 over y.
local function track(out: Out, v0: number, v1: number, y: number, u: number?)
	local c = u or 0
	for v = v0 + 1.6, v1 - 0.5, 3.2 do
		box(out, "Sleeper", "Block", c, y + 0.12, v, 11.4, 0.5, 1.2, SLEEPER, "Wood", { lod = "near", ry = (hash(math.floor(v * 7), 3) - 0.5) * 0.04 })
	end
	for _, s in { -1, 1 } do
		box(out, "Rail", "Block", c + s * 3.9, y + 0.62, (v0 + v1) / 2, 0.42, 0.55, v1 - v0, RAIL, "Metal", near)
		box(out, "RailFoot", "Block", c + s * 3.9, y + 0.4, (v0 + v1) / 2, 0.95, 0.14, v1 - v0, "#6b4a35", "CorrodedMetal", near)
	end
end

local FIRST, STEP, DEEP = 24, 24, 14 -- the first stretch's start, from one to the next, a stretch's length
Rooms.TUNNEL = { half = HALF, len = 210, deep = DEEP }
function Rooms.stretch(k: number): (number, number)
	local v0 = FIRST + (k - 1) * STEP
	return v0, v0 + DEEP
end

-- The back of the last train: a ribbed steel end with its tail lamps, its foot at y, facing `ry`.
local STEEL, STEEL_D, STEEL_P, FRAME, LINE = "#a9b1b4", "#7e878b", "#c3cacc", "#33393b", "#2f8f5b"
local CAR_W, CAR_L, GAP = 13, 44, 6
local DECK, ROOF = 4, 15.6 -- a carriage's floor and roof over the rails
local function carEnd(out: Out, v: number, s: number, opening: boolean, ladder: boolean, lamps: boolean)
	-- s: 1 its face looks toward +v, -1 toward -v.
	local face = v + s * 0.2
	local W = CAR_W
	for _, e in { -1, 1 } do
		box(out, "CarEnd", "Block", e * (W / 4 + 1), (DECK + ROOF) / 2 - 0.4, v, W / 2 - 2, ROOF - DECK + 0.2, 0.5, STEEL, "Metal", { lod = "near", solid = true })
		for k = 0, 4 do
			box(out, "CarEndRib", "Block", e * (W / 4 + 1), DECK + 0.5 + k * 0.62, face, W / 2 - 2.2, 0.24, 0.2, STEEL_P, "Metal", near)
		end
		box(out, "CarEndLine", "Block", e * (W / 4 + 1), DECK + 3.8, face + s * 0.05, W / 2 - 2, 0.8, 0.2, LINE, "SmoothPlastic", near)
		box(out, "CarEndGlass", "Block", e * (W / 4 + 1), DECK + 6.4, face, 2.9, 2.8, 0.2, "#d9a866", "Neon", { lod = "near", t = 0.25 })
		if lamps then
			box(out, "TailLamp", "Cylinder", e * 5, DECK + 2, face + s * 0.25, 0.5, 1.3, 1.3, "#ff3b30", "Neon", { lod = "near", ry = HALF_PI, light = { range = 20, brightness = 1.2, colour = "#ff5a48" } })
			box(out, "TailLampRim", "Cylinder", e * 5, DECK + 2, face + s * 0.12, 0.4, 1.7, 1.7, FRAME, "Metal", { lod = "near", ry = HALF_PI })
		end
	end
	box(out, "CarEndHead", "Block", 0, ROOF - 1.6, v, 4.2, 2.6, 0.5, STEEL, "Metal", { lod = "near", solid = true })
	for _, e in { -1, 1 } do
		box(out, "CarDoorPost", "Block", e * 2.15, DECK + 4.4, v, 0.4, 8.8, 0.8, FRAME, "Metal", { lod = "near", solid = true })
	end
	if not opening then
		box(out, "CarEndDoor", "Block", 0, DECK + 4.4, v, 4.1, 8.8, 0.4, STEEL_D, "Metal", { lod = "near", solid = true })
		if not ladder then
			box(out, "CarEndDoorGlass", "Block", 0, DECK + 6.3, face, 2.6, 3, 0.2, "#ffdf9f", "Neon", { lod = "near", t = 0.25 })
		end
	end
	if ladder then
		for _, e in { -1, 1 } do
			box(out, "LadderSide", "Block", e * 1.5, (DECK + ROOF) / 2 + 0.6, face + s * 0.7, 0.3, ROOF - DECK + 1.2, 0.4, "#c9a227", "Metal", near)
		end
		for k = 0, 9 do
			box(out, "LadderRung", "Block", 0, DECK + 1 + k * 1.2, face + s * 0.7, 2.8, 0.3, 0.5, "#c9a227", "Metal", { lod = "near", solid = true })
		end
	end
end

local function tunnel(): Out
	local out: Out = {}
	local len = Rooms.TUNNEL.len
	box(out, "TunnelBed", "Block", 0, -2, len / 2, HALF * 2 + 6, 4, len + 8, BALLAST, "Pebble", { lod = "near", solid = true })
	for v = 0, len - 1, 30 do
		bore(out, v, math.min(len, v + 30), HALF, SIDE_H, CROWN, true)
	end
	for v = 3, len, 24 do
		ring(out, v, HALF, SIDE_H, CROWN, "#3d4a45")
	end
	track(out, 0, len, 0)
	-- The live rail down the middle on its white pots, under a yellow guard where it's safe to step.
	box(out, "LiveRail", "Block", 0, 0.85, len / 2, 0.5, 0.4, len, "#b7793a", "Metal", near)
	for v = 4, len, 8 do
		post(out, "RailPot", 0, 0.3, v, 0.5, 0.8, "#d9d6cb", "Marble", near)
	end
	-- Behind you, the gate's arch; the ends closed off.
	box(out, "TunnelEnd", "Block", 0, 9, -1.5, HALF * 2 + 4, 24, 3, SOOT_D, "Brick", { lod = "near", solid = true })
	for k = 1, Station.STRETCHES do
		local v0, v1 = Rooms.stretch(k)
		local mid = (v0 + v1) / 2
		-- The stretch itself: scorched ballast between two striped boards.
		box(out, "Scorch", "Block", 0, 0.03, mid, HALF * 2, 0.12, DEEP, "#2f2c29", "Pebble", near)
		for _, v in { v0, v1 } do
			for q = -6, 6 do
				box(out, "StripeBoard", "Block", q * 2.15, 0.35, v, 2.15, 0.14, 0.9, if q % 2 == 0 then "#e6b422" else "#23211e", "SmoothPlastic", near)
			end
		end
		if Station.halves(k) then
			-- (Taken by halves: a board down the middle.)
			box(out, "HalfBoard", "Block", 0, 1.3, mid, 0.9, 0.24, DEEP, "#e6b422", "Metal", near)
		end
		-- Cable brackets, and a niche in each wall of the safe ground after it with a bulb over it.
		local safe = v1 + (STEP - DEEP) / 2
		for _, s in { -1, 1 } do
			box(out, "Niche", "Block", s * (HALF - 0.1), 4.4, safe, 0.4, 8, 5, "#2b2925", "SmoothPlastic", near)
			box(out, "NicheHead", "Block", s * (HALF - 0.3), 8.8, safe, 0.8, 0.8, 6.2, SOOT_L, "Concrete", near)
			box(out, "NicheBulb", "Ball", s * (HALF - 1), 9.9, safe, 0.9, 0.9, 0.9, "#ffe0a3", "Neon", { lod = "near", light = { range = 24, brightness = 0.9, colour = WARM } })
			box(out, "NicheCage", "Block", s * (HALF - 0.6), 10.5, safe, 1.2, 0.25, 1.2, IRON, "Metal", near)
		end
	end
	for _, s in { -1, 1 } do
		for q = 0, 2 do
			rod(out, "TunnelCable", { s * (HALF - 0.35), 6.2 + q * 0.7, 0 }, { s * (HALF - 0.35), 6.2 + q * 0.7, len }, 0.28, if q == 1 then "#7a3b2c" else "#2b2f30", "SmoothPlastic", near)
		end
	end
	-- The last train, waiting: its back end, tail lamps lit, steps up to its open door.
	local V = len - 3
	carEnd(out, V, -1, true, false, true)
	box(out, "CarGlow", "Block", 0, DECK + 4.4, V + 2.5, 5, 9, 0.4, "#c98f4e", "Neon", { lod = "near", light = { range = 30, brightness = 0.7, colour = WARM } })
	box(out, "CarName", "Block", 0, ROOF - 1.5, V - 0.35, 4, 1.3, 0.2, "#16342a", "SmoothPlastic", { lod = "near", text = "LINE ZERO", font = "Oswald", tc = "#f3e6c8", ts = "none", glow = true, pad = 0.08 })
	for _, e in { -1, 1 } do
		box(out, "CarRoofEdge", "Block", e * 3.2, ROOF + 0.3, V + 1, 6.7, 0.6, 3, STEEL_D, "Metal", { lod = "near", rz = -e * 0.12 })
	end
	for k = 0, 3 do
		box(out, "TrainStep", "Block", 0, 0.5 + k, V - 4.4 + k * 1.2, 4.4, 1 + k * 0.001, 1.3, IRON, "DiamondPlate", { lod = "near", solid = true })
	end
	-- (Dark past it, down the train's sides.)
	bore(out, len, len + 14, HALF, SIDE_H, CROWN, false)
	box(out, "TunnelDark", "Block", 0, 10, len + 14, HALF * 2 + 6, 28, 1, "#0a0b0c", "SmoothPlastic", near)
	box(out, "TunnelBed", "Block", 0, -2, len + 9, HALF * 2 + 6, 4, 10, BALLAST, "Pebble", near)
	for _, e in { -1, 1 } do
		box(out, "CarSide", "Block", e * (CAR_W / 2 - 0.26), (DECK + ROOF) / 2, V + 8, 0.4, ROOF - DECK, 16, STEEL_D, "Metal", { lod = "near", solid = true })
	end
	box(out, "CarRoof", "Block", 0, ROOF, V + 8, CAR_W - 1, 0.6, 16, STEEL_D, "Metal", near)
	box(out, "TrainUnder", "Block", 0, 2, V + 0.6, CAR_W - 1, 3.6, 1, FRAME, "Metal", { lod = "near", solid = true })
	return out
end
-- Where a stretch's four warning lamps go (client/StationThirteen lights them), and its half's middle.
function Rooms.arcLamps(k: number, side: number): Out
	local out: Out = {}
	local v0, v1 = Rooms.stretch(k)
	for _, v in { v0, v1 } do
		for _, s in (if side == 0 then { -1, 1 } else { side }) do
			post(out, "ArcPost", s * (HALF - 1.6), 0, v, 5, 0.35, IRON, "Metal", near)
			box(out, "ArcLamp", "Ball", s * (HALF - 1.6), 5.5, v, 1.3, 1.3, 1.3, "#4a1f1c", "SmoothPlastic", near)
		end
	end
	return out
end

-- ---- The last train --------------------------------------------------------------------------------------

Rooms.TRAIN = { car = CAR_L, gap = GAP, deck = DECK, roof = ROOF, half = CAR_W / 2 }
-- Carriage k's back and front ends (1 the rear one, where you start).
function Rooms.carAt(k: number): (number, number)
	local v0 = (k - 1) * (CAR_L + GAP)
	return v0, v0 + CAR_L
end
local WELL = 6 -- a roof's sunk hatch, halfway along: how long
Rooms.WELL = { len = WELL, deep = 3.6 }
-- Aisle door d of a carriage: how far along it, and which side it's hung on.
function Rooms.doorAt(d: number): (number, number)
	return CAR_L * (0.2 + 0.3 * (d - 1)), if d % 2 == 0 then 1 else -1
end
Rooms.DOORWAY = 6.4

local function carriage(out: Out, k: number)
	local v0, v1 = Rooms.carAt(k)
	local mid, W = (v0 + v1) / 2, CAR_W
	local roofed = Station.CAR[k] == "roof"
	-- Under it.
	box(out, "Solebar", "Block", 0, DECK - 0.6, mid, W - 0.6, 0.8, CAR_L, FRAME, "Metal", near)
	for _, e in { -1, 1 } do
		local bv = mid + e * 14
		box(out, "BogieFrame", "Block", 0, 2.2, bv, 8.4, 0.8, 9, "#3a3f42", "Metal", near)
		for _, s in { -1, 1 } do
			for _, w in { -2.9, 2.9 } do
				box(out, "CarWheel", "Cylinder", s * 3.95, 1.9, bv + w, 0.7, 2.4, 2.4, "#6d7072", "Metal", near)
			end
		end
	end
	-- Its sides: ribbed steel, the green line, lit windows.
	for _, s in { -1, 1 } do
		local u = s * (W / 2 - 0.2)
		box(out, "CarSide", "Block", u, DECK + 1.7, mid, 0.4, 4, CAR_L, STEEL, "Metal", { lod = "near", solid = true })
		box(out, "CarSide", "Block", u, ROOF - 2, mid, 0.4, 3, CAR_L, STEEL, "Metal", { lod = "near", solid = true })
		for q = 0, 3 do
			box(out, "CarRib", "Block", s * W / 2, DECK + 0.3 + q * 0.62, mid, 0.2, 0.26, CAR_L, STEEL_P, "Metal", near)
		end
		box(out, "CarLine", "Block", s * (W / 2 + 0.06), DECK + 3.1, mid, 0.2, 0.8, CAR_L, LINE, "SmoothPlastic", near)
		for q = 0, 5 do
			local v = v0 + 3.8 + q * 7.28
			box(out, "CarWindow", "Block", u, DECK + 5.5, v, 0.24, 3.6, 5.4, if roofed then "#ffdf9f" else "#1f2a30", if roofed then "Neon" else "Glass", { lod = "near", solid = true, t = if roofed then 0.2 else 0.45 })
			box(out, "CarPillar", "Block", u, DECK + 5.5, v + 3.64, 0.42, 3.8, 1.9, STEEL, "Metal", { lod = "near", solid = true })
		end
		box(out, "CarPillar", "Block", u, DECK + 5.5, v0 + 0.55, 0.42, 3.8, 1.1, STEEL, "Metal", { lod = "near", solid = true })
		box(out, "CarGutter", "Block", s * (W / 2 - 0.04), ROOF - 0.4, mid, 0.6, 0.4, CAR_L, FRAME, "Metal", near)
	end
	carEnd(out, v0, -1, not roofed, roofed and k > 1, k == 1)
	carEnd(out, v1, 1, not roofed, false, false)
	-- The roof: a flat walkway of tread plate between two sloping shoulders.
	local function deck(a: number, b: number)
		box(out, "CarRoof", "Block", 0, ROOF - 0.25, (a + b) / 2, 7, 0.5, b - a, STEEL_D, "DiamondPlate", { lod = "near", solid = true })
	end
	for _, s in { -1, 1 } do
		box(out, "CarShoulder", "Block", s * 5, ROOF - 0.55, mid, 3.2, 0.5, CAR_L, STEEL, "Metal", { lod = "near", solid = true, rz = -s * 0.22 })
		if roofed then
			box(out, "RoofEdge", "Block", s * 3.4, ROOF + 0.06, mid, 0.25, 0.2, CAR_L, "#e6b422", "SmoothPlastic", near)
		end
	end
	if roofed then
		local a, b = mid - WELL / 2, mid + WELL / 2
		deck(v0, a)
		deck(b, v1)
		-- The sunk hatch to duck into when a beam comes.
		local floor = ROOF - Rooms.WELL.deep
		box(out, "WellFloor", "Block", 0, floor - 0.2, mid, 7, 0.4, WELL, "#50575b", "DiamondPlate", { lod = "near", solid = true })
		for _, s in { -1, 1 } do
			box(out, "WellSide", "Block", s * 3.4, (floor + ROOF) / 2, mid, 0.3, Rooms.WELL.deep, WELL, "#e6b422", "Metal", { lod = "near", solid = true })
			box(out, "WellEnd", "Block", 0, (floor + ROOF) / 2 - 0.1, mid + s * WELL / 2, 7, Rooms.WELL.deep - 0.2, 0.3, "#3a3f42", "Metal", { lod = "near", solid = true })
			box(out, "WellLip", "Block", 0, ROOF + 0.05, mid + s * (WELL / 2 + 0.4), 7, 0.16, 0.7, "#e6b422", "SmoothPlastic", near)
		end
		box(out, "WellLamp", "Block", 0, floor + 0.05, mid, 3, 0.12, 0.8, "#8dffc0", "Neon", { lod = "near", light = { range = 14, brightness = 1, colour = "#8dffc0" } })
		for _, q in { -0.36, 0.36 } do
			box(out, "RoofVent", "Block", 4.9, ROOF + 0.3, mid + q * CAR_L, 1.6, 1, 3, STEEL_P, "Metal", near)
			box(out, "RoofVent", "Block", -4.9, ROOF + 0.3, mid + q * CAR_L, 1.6, 1, 3, STEEL_P, "Metal", near)
		end
	else
		deck(v0, v1)
		-- Inside: a slatted floor, green benches down both sides, straps, lamps, three partitions.
		box(out, "CarFloor", "Block", 0, DECK - 0.12, mid, W - 0.6, 0.24, CAR_L, "#6f5a43", "WoodPlanks", { lod = "near", solid = true })
		box(out, "CarCeiling", "Block", 0, ROOF - 0.7, mid, W - 0.8, 0.3, CAR_L - 0.6, "#e4dcc2", "SmoothPlastic", near)
		for _, s in { -1, 1 } do
			-- (Cream boards inside, over and under the windows.)
			box(out, "CarLining", "Block", s * (W / 2 - 0.48), ROOF - 2, mid, 0.16, 2.9, CAR_L - 0.6, "#e4dcc2", "SmoothPlastic", near)
			box(out, "CarLining", "Block", s * (W / 2 - 0.48), DECK + 1.8, mid, 0.16, 3.8, CAR_L - 0.6, "#e4dcc2", "SmoothPlastic", near)
			rod(out, "GrabRail", { s * 3.1, ROOF - 2.6, v0 + 1 }, { s * 3.1, ROOF - 2.6, v1 - 1 }, 0.22, "#c9ced1", "Metal", near)
			for q = 0, 8 do
				box(out, "Strap", "Block", s * 3.1, ROOF - 3.3, v0 + 4 + q * 4.6, 0.12, 1.3, 0.4, "#4a3527", "Leather", { lod = "fine" })
			end
		end
		for q = 0, 3 do
			post(out, "CeilingLamp", 0, ROOF - 1.1, v0 + 5.5 + q * 11, 0.3, 2, "#fff1cf", "Neon", { lod = "near", light = { range = 20, brightness = 0.9, colour = WARM } })
		end
		local edges = { 0 }
		for d = 1, Station.DOORS do
			table.insert(edges, (Rooms.doorAt(d)))
		end
		table.insert(edges, CAR_L)
		for q = 1, #edges - 1 do
			local a, b = v0 + edges[q] + 1.6, v0 + edges[q + 1] - 1.6
			for _, s in { -1, 1 } do
				box(out, "Seat", "Block", s * 5.1, DECK + 1.7, (a + b) / 2, 2.2, 0.6, b - a, "#4d7a5c", "Leather", { lod = "near", solid = true })
				box(out, "SeatBox", "Block", s * 5.2, DECK + 0.7, (a + b) / 2, 1.8, 1.4, b - a - 0.4, WOOD_D, "Wood", near)
				box(out, "SeatBack", "Block", s * 6, DECK + 2.9, (a + b) / 2, 0.5, 1.7, b - a, "#456f53", "Leather", near)
			end
		end
		for d = 1, Station.DOORS do
			local v = v0 + Rooms.doorAt(d)
			for _, s in { -1, 1 } do
				box(out, "Partition", "Block", s * (Rooms.DOORWAY / 2 + 1.5), DECK + 5, v, 3, 10, 0.5, WOOD, "Wood", { lod = "near", solid = true })
				box(out, "PartitionTrim", "Block", s * (Rooms.DOORWAY / 2 + 0.15), DECK + 4.6, v, 0.4, 9.2, 0.8, WOOD_L, "Wood", { lod = "near", solid = true })
			end
			box(out, "PartitionHead", "Block", 0, DECK + 9.8, v, Rooms.DOORWAY + 0.6, 1, 0.8, WOOD_L, "Wood", near)
		end
	end
	-- The plates between it and the next, rails either side.
	if k < Station.CARS then
		local g = v1 + GAP / 2
		box(out, "GapPlate", "Block", 0, DECK - 0.18, g, 7, 0.3, GAP + 0.6, "#50575b", "DiamondPlate", { lod = "near", solid = true })
		for _, s in { -1, 1 } do
			box(out, "GapRail", "Block", s * 3.3, DECK + 3, g, 0.3, 0.3, GAP, "#c9a227", "Metal", { lod = "near", solid = true })
			box(out, "GapGuard", "Block", s * 3.3, DECK + 1.5, g, 0.15, 3, GAP, "#2d3234", "Metal", { lod = "near", solid = true, t = 0.35 })
		end
		box(out, "GapLamp", "Ball", 0, DECK + 9.6, v1 + 0.7, 0.8, 0.8, 0.8, "#ffe0a3", "Neon", { lod = "near", light = { range = 18, brightness = 1, colour = WARM } })
	end
end
-- The hatch into the cab, at the front of the first carriage's roof.
Rooms.HATCH = { u = 0, y = ROOF, v = (Station.CARS - 1) * (CAR_L + GAP) + CAR_L - 4 }
local TRAIN_LEN = Station.CARS * (CAR_L + GAP) - GAP
local THALF, TSIDE, TCROWN = 18, 19, 28 -- the running tunnel is wider and higher: there's a roof to climb on

local function train(): Out
	local out: Out = {}
	for k = 1, Station.CARS do
		carriage(out, k)
	end
	local v0, v1 = -20, TRAIN_LEN + 20
	for v = v0, v1 - 1, 42 do
		bore(out, v, math.min(v1, v + 42), THALF, TSIDE, TCROWN, false)
	end
	box(out, "TunnelBed", "Block", 0, -2, (v0 + v1) / 2, THALF * 2 + 6, 4, v1 - v0 - 0.1, BALLAST, "Pebble", near)
	for _, s in { -1, 1 } do
		box(out, "Rail", "Block", s * 3.9, 0.62, (v0 + v1) / 2, 0.42, 0.55, v1 - v0, RAIL, "Metal", near)
	end
	for _, v in { v0, v1 } do
		box(out, "TunnelDark", "Block", 0, 13, v, THALF * 2 + 4, 34, 1, "#0a0b0c", "SmoothPlastic", near)
	end
	local H = Rooms.HATCH
	box(out, "HatchRing", "Block", 0, ROOF + 0.1, H.v, 4.6, 0.3, 4.6, "#e6b422", "Metal", near)
	box(out, "HatchLid", "Block", 0, ROOF + 0.2, H.v, 3.8, 0.4, 3.8, "#50575b", "DiamondPlate", near)
	box(out, "HatchWheel", "Cylinder", 0, ROOF + 0.6, H.v, 0.3, 2, 2, "#c9a227", "Metal", { lod = "near", rz = HALF_PI })
	return out
end
-- One length of what goes by the train: a ring, sleepers, a lamp on each wall. PASS studs, round v = 0.
Rooms.PASS = 28
function Rooms.passing(cab: boolean?): Out
	local out: Out = {}
	ring(out, 0, THALF, TSIDE, TCROWN, "#3d4a45")
	for q = 0, 3 do
		box(out, "Sleeper", "Block", 0, 0.12, -10.5 + q * 7, 11.4, 0.5, 1.6, SLEEPER, "Wood", near)
	end
	for _, s in { -1, 1 } do
		box(out, "WallLamp", "Block", s * (THALF - 0.6), 14, 12, 0.6, 0.8, 3, "#ffd9a0", "Neon", { lod = "near", light = if cab or s > 0 then { range = 30, brightness = 0.9, colour = WARM } else nil })
	end
	return out
end
-- A beam that comes over the roofs, its underside 2.6 studs above them, round the middle of its foot.
Rooms.BEAM_LOW = 2.6
function Rooms.beam(): Out
	local out: Out = {}
	box(out, "LowBeam", "Block", 0, ROOF + Rooms.BEAM_LOW + 0.9, 0, THALF * 2, 1.8, 1.6, "#5b5f61", "Metal", near)
	for q = -7, 7 do
		box(out, "BeamStripe", "Block", q * 1.6, ROOF + Rooms.BEAM_LOW + 0.9, 0, 0.8, 1.84, 1.7, if q % 2 == 0 then "#e6b422" else "#23211e", "SmoothPlastic", near)
	end
	for _, s in { -1, 1 } do
		box(out, "BeamLamp", "Ball", s * 5.2, ROOF + Rooms.BEAM_LOW - 0.4, -0.9, 1.1, 1.1, 1.1, "#ff3b30", "Neon", { lod = "near", light = { range = 22, brightness = 1.6, colour = "#ff5a48" } })
	end
	return out
end
-- An aisle door's leaf, hung at u = 0 and reaching to +u, round its hinge's foot.
function Rooms.aisleDoor(): Out
	local out: Out = {}
	local w = Rooms.DOORWAY - 0.3
	box(out, "AisleDoor", "Block", w / 2, 4.6, 0, w, 8.8, 0.35, WOOD_L, "Wood", near)
	box(out, "AisleDoorGlass", "Block", w / 2, 6.6, 0, w - 1.8, 3, 0.4, "#ffe3ad", "Glass", { lod = "near", t = 0.35 })
	box(out, "AisleDoorPanel", "Block", w / 2, 2.4, 0, w - 1.8, 2.8, 0.45, WOOD, "Wood", near)
	box(out, "AisleDoorHandle", "Block", w - 0.6, 4.4, 0, 0.25, 1.2, 0.8, "#c9a227", "Metal", near)
	return out
end

-- ---- The driver's cab ------------------------------------------------------------------------------------

Rooms.LADDER = -4.6 -- the cab's ladder, across from the middle
Rooms.LEVER = { u = 2.6, y = DECK + 3.6, v = 5.4 }
Rooms.DIAL = { u = -2.4, y = DECK + 4.5, v = 6.4, d = 2.6 }
local function cab(): Out
	local out: Out = {}
	local W = CAR_W
	box(out, "CabFloor", "Block", 0, DECK - 0.15, 1.5, W, 0.3, 15, "#50575b", "DiamondPlate", { lod = "near", solid = true })
	box(out, "CabRoof", "Block", 0, ROOF - 0.6, 1.5, W, 0.5, 15, "#e4dcc2", "SmoothPlastic", { lod = "near", solid = true })
	for _, s in { -1, 1 } do
		box(out, "CabSide", "Block", s * (W / 2 - 0.2), DECK + 2, 1.5, 0.5, 4.2, 15, GREEN_D, "Metal", { lod = "near", solid = true })
		box(out, "CabSide", "Block", s * (W / 2 - 0.2), ROOF - 2, 1.5, 0.5, 2.6, 15, GREEN_D, "Metal", { lod = "near", solid = true })
		box(out, "CabGlass", "Block", s * (W / 2 - 0.2), DECK + 6.3, 1.5, 0.2, 4.6, 14.6, "#9fc0c4", "Glass", { lod = "near", solid = true, t = 0.75 })
		for _, v in { -5.8, 1.5, 8.7 } do
			box(out, "CabPillar", "Block", s * (W / 2 - 0.2), DECK + 6.2, v, 0.6, 4.8, 0.6, FRAME, "Metal", near)
		end
	end
	-- The front: two windows, the desk under them.
	box(out, "CabFront", "Block", 0, DECK + 2, 9, W, 4.2, 0.5, GREEN_D, "Metal", { lod = "near", solid = true })
	box(out, "CabFront", "Block", 0, ROOF - 1.9, 9, W, 2.4, 0.5, GREEN_D, "Metal", { lod = "near", solid = true })
	box(out, "CabWindscreen", "Block", 0, DECK + 6.4, 9, W, 4.7, 0.2, "#9fc0c4", "Glass", { lod = "near", solid = true, t = 0.82 })
	box(out, "CabMullion", "Block", 0, DECK + 6.4, 9, 0.5, 4.7, 0.6, FRAME, "Metal", near)
	box(out, "CabDesk", "Block", 0, DECK + 2.6, 7.6, W - 0.8, 0.5, 2.8, WOOD_D, "Wood", { lod = "near", solid = true })
	box(out, "CabDeskFront", "Block", 0, DECK + 1.3, 6.5, W - 0.8, 2.6, 0.4, GREEN, "Metal", { lod = "near", solid = true })
	-- The dial's brass drum (its hand's the client's), the brake's stand, a lamp and Grandpa's things.
	local D = Rooms.DIAL
	box(out, "DialDrum", "Cylinder", D.u, D.y, D.v + 0.5, 0.9, D.d + 0.5, D.d + 0.5, BRASS, "Metal", { lod = "near", ry = HALF_PI })
	box(out, "DialFace", "Cylinder", D.u, D.y, D.v + 0.02, 0.1, D.d, D.d, "#d8cba4", "SmoothPlastic", { lod = "near", ry = HALF_PI })
	box(out, "DialFoot", "Block", D.u, DECK + 3.2, D.v + 0.6, 1, 0.9, 0.8, BRASS_D, "Metal", near)
	for q = 0, 8 do
		local a = math.rad(-120 + q * 30)
		box(out, "DialMark", "Block", D.u - math.sin(a) * 1.05, D.y + math.cos(a) * 1.05, D.v - 0.06, 0.1, 0.3, 0.06, if q >= 6 then "#c8402f" else INK, "SmoothPlastic", { lod = "near", rz = a })
	end
	box(out, "BrakeStand", "Block", Rooms.LEVER.u, DECK + 1.6, Rooms.LEVER.v, 1.6, 3.2, 1.4, GREEN, "Metal", { lod = "near", solid = true })
	box(out, "BrakeCap", "Block", Rooms.LEVER.u, DECK + 3.3, Rooms.LEVER.v, 1.9, 0.3, 1.7, BRASS, "Metal", near)
	box(out, "BrakePlate", "Block", Rooms.LEVER.u, DECK + 2, Rooms.LEVER.v - 0.74, 1.4, 0.7, 0.1, "#a5402f", "SmoothPlastic", { lod = "near", text = "BRAKE", font = "Oswald", tc = "#ffffff", ts = "none", pad = 0.08 })
	box(out, "CabLamp", "Block", 0, ROOF - 1, 1, 3, 0.3, 1.2, "#ffe2a8", "Neon", { lod = "near", light = { range = 20, brightness = 1, colour = WARM } })
	box(out, "DriverSeat", "Block", -2.4, DECK + 2.1, 2.6, 2.4, 0.5, 2.2, "#4a3527", "Leather", { lod = "near", solid = true })
	box(out, "DriverSeatPost", "Block", -2.4, DECK + 0.9, 2.6, 0.6, 1.8, 0.6, IRON, "Metal", near)
	box(out, "DriverSeatBack", "Block", -2.4, DECK + 3.9, 1.5, 2.4, 2.4, 0.4, "#4a3527", "Leather", near)
	box(out, "Photo", "Block", 5, DECK + 3.6, 8, 1.3, 1.5, 0.15, WOOD_L, "Wood", { lod = "near", rx = 0.2 })
	box(out, "PhotoFace", "Block", 5, DECK + 3.6, 7.9, 1, 1.2, 0.1, "#cdb98f", "SmoothPlastic", { lod = "near", rx = 0.2 })
	post(out, "Flask", 4, DECK + 2.85, 7.4, 1.2, 0.6, "#a5402f", "Metal", near)
	-- Behind you, the bulkhead with the ladder you came down (to one side: the camera sits in the middle).
	box(out, "CabBack", "Block", 0, DECK + 5.6, -6, W - 0.1, 11.6, 0.5, "#4f6f61", "Metal", { lod = "near", solid = true })
	for k = 0, 8 do
		box(out, "CabRung", "Block", Rooms.LADDER, DECK + 1 + k * 1.2, -5.4, 2.8, 0.3, 0.4, "#c9a227", "Metal", near)
	end
	-- The tunnel round it (what goes by is Rooms.passing).
	bore(out, -14, 230, THALF, TSIDE, TCROWN, false)
	box(out, "TunnelDark", "Block", 0, 13, -14.4, THALF * 2 + 4, 34, 1, "#0a0b0c", "SmoothPlastic", near)
	box(out, "TunnelBed", "Block", 0, -2, 108, THALF * 2 + 6, 4, 243.9, BALLAST, "Pebble", near)
	for _, s in { -1, 1 } do
		box(out, "Rail", "Block", s * 3.9, 0.62, 108, 0.42, 0.55, 244, RAIL, "Metal", near)
	end
	box(out, "TunnelDark", "Block", 0, 13, 230, THALF * 2 + 4, 34, 1, "#0a0b0c", "SmoothPlastic", near)
	return out
end

-- ---- The depot -------------------------------------------------------------------------------------------

local DHALF, DLEN, DH = 44, 116, 26
Rooms.LEROY = { u = -4, y = 0, v = 62, yaw = 0 }
Rooms.WAGON = { u = 24, y = 4.4, v = 66 } -- the flat wagon's bed, where the Express Zero stands
local function depot(): Out
	local out: Out = {}
	box(out, "DepotBed", "Block", 0, -2.05, DLEN / 2, DHALF * 2 + 6, 4, DLEN + 6, "#6b675e", "Concrete", { lod = "near", solid = true })
	for i = 0, 7 do
		for j = 0, 9 do
			local r = hash(i + 3, j + 21)
			box(out, "DepotSlab", "Block", -DHALF + 5.5 + i * 11, 0, 5.8 + j * 11.6, 10.85, 0.16, 11.45, if r < 0.4 then "#7c776c" elseif r < 0.8 then "#827d71" else "#746f64", "Concrete", { lod = "near", solid = true })
		end
	end
	for _, f in { { -DHALF, DLEN / 2, FACE.left, DLEN }, { DHALF, DLEN / 2, FACE.right, DLEN }, { 0, 0, FACE.back, DHALF * 2 }, { 0, DLEN, FACE.far, DHALF * 2 } } do
		local put, w = on(out, f[1], f[2], f[3]), f[4]
		put("DepotWall", "Block", 0, DH / 2, -1.5, w, DH + 2, 3, "#7d5140", "Brick", { solid = true })
		put("DepotSkirt", "Block", 0, 2.2, 0.2, w, 4.4, 0.4, GREEN_D, "Marble")
		put("DepotRail", "Block", 0, 4.6, 0.3, w, 0.4, 0.6, GREEN_L, "Marble")
		local n = math.floor(w / 14)
		for k = 0, n do
			local r = (k - n / 2) * w / n
			if math.abs(r) < w / 2 - 0.5 then
				put("DepotPier", "Block", r, DH / 2, 0.5, 2, DH, 1, "#6a4435", "Brick")
			end
			if k < n then
				-- (Tall arched windows with only earth behind them: painted-over panes.)
				local m = r + w / n / 2
				put("DepotPane", "Block", m, 14, 0.1, 7.6, 10, 0.2, "#33463f", "SmoothPlastic")
				for q = -1, 1 do
					put("DepotBar", "Block", m + q * 1.9, 14, 0.25, 0.25, 10, 0.2, IRON, "Metal")
				end
				for q = -1, 1 do
					put("DepotBar", "Block", m, 14 + q * 2.5, 0.25, 7.6, 0.25, 0.2, IRON, "Metal")
				end
				put("DepotSill", "Block", m, 8.8, 0.5, 8.4, 0.5, 1, "#8f8875", "Concrete")
			end
		end
	end
	-- A pitched roof on iron trusses.
	for _, s in { -1, 1 } do
		local rise = 11
		local w = math.sqrt(DHALF * DHALF + rise * rise)
		box(out, "DepotRoof", "Block", s * DHALF / 2, DH + rise / 2 + 0.8, DLEN / 2, w + 1, 0.8, DLEN + 4, "#4b5551", "Metal", { lod = "near", rz = -s * math.atan2(rise, DHALF) })
		for j = 0, 5 do
			local v = 8 + j * 20
			rod(out, "TrussRafter", { s * DHALF, DH - 0.4, v }, { 0, DH + rise - 0.6, v }, 0.9, GREEN_D, "Metal", near)
			rod(out, "TrussStrut", { s * DHALF * 0.5, DH + 0.2, v }, { s * DHALF * 0.5, DH + rise / 2 - 0.4, v }, 0.6, GREEN_D, "Metal", near)
			rod(out, "TrussStrut", { s * DHALF * 0.5, DH + 0.2, v }, { 0, DH + rise - 0.8, v }, 0.6, GREEN_D, "Metal", near)
		end
	end
	for _, g in { { 0, -1.5 }, { DLEN, 1.5 } } do
		for q = 0, 4 do
			box(out, "DepotGable", "Block", 0, DH + 1.1 + q * 2.2, g[1] + g[2], (DHALF * 2) * (1 - q * 0.2), 2.3, 2.6, "#7d5140", "Brick", near)
		end
	end
	for j = 0, 5 do
		local v = 8 + j * 20
		rod(out, "TrussTie", { -DHALF, DH, v }, { DHALF, DH, v }, 0.8, GREEN_D, "Metal", near)
		for _, u in { -22, 6, 26 } do
			if (j + (if u == 6 then 1 else 0)) % 2 == 0 then
				-- (The last one hangs high, clear of the depot's sign.)
				local y = if j == 5 then 23.6 else 18.3
				rod(out, "LampFlex", { u, DH, v }, { u, y + 1.1, v }, 0.2, DARK, "Metal", near)
				post(out, "LampShade", u, y, v, 1.1, 4.6, GREEN_D, "Metal", near)
				post(out, "LampBulb", u, y - 0.4, v, 0.5, 2.6, "#fff0cf", "Neon", { lod = "near", light = { range = 44, brightness = 1.2, colour = WARM } })
			end
		end
	end
	-- Two tracks set in the floor: the train you came on at the left one, the flat wagon on the right.
	for _, u in { -28, 24 } do
		for _, s in { -1, 1 } do
			box(out, "DepotTrack", "Block", u + s * 3.9, 0.12, DLEN / 2, 0.5, 0.3, DLEN - 6, RAIL, "Metal", near)
		end
		box(out, "BufferBeam", "Block", u, 3.4, DLEN - 6, 9, 1.4, 1.2, "#a5402f", "Metal", { lod = "near", solid = true })
		for _, s in { -1, 1 } do
			box(out, "BufferPost", "Block", u + s * 3.6, 1.8, DLEN - 5, 1, 3.6, 1, IRON, "Metal", near)
			box(out, "Buffer", "Cylinder", u + s * 2.6, 3.4, DLEN - 7.2, 1.4, 1.5, 1.5, "#4a5054", "Metal", { lod = "near", ry = HALF_PI })
		end
	end
	-- The train's nose: the great round headlamp and LINE ZERO on its blind.
	local N, T = -28, 52
	local W = CAR_W
	local function nose(n: string, s: string, du: number, y: number, v: number, w: number, h: number, d: number, c: string, m: string?, extra: { [string]: any }?)
		local e: { [string]: any } = { lod = "near" }
		for k, x in (extra or {}) :: { [string]: any } do
			e[k] = x
		end
		box(out, n, s, N + du, y, v, w, h, d, c, m, e)
	end
	nose("TrainBody", "Block", 0, (DECK + ROOF) / 2, T / 2 - 0.5, W, ROOF - DECK, T, STEEL, "Metal", { solid = true })
	nose("TrainUnder", "Block", 0, 2.2, T / 2 - 1, W - 2, 3.4, T - 2, FRAME, "Metal", { solid = true })
	nose("TrainRoof", "Block", 0, ROOF + 0.4, T / 2 - 0.5, W - 3, 1.2, T, STEEL_D, "Metal")
	for _, s in { -1, 1 } do
		for q = 0, 3 do
			nose("CarRib", "Block", s * W / 2, DECK + 0.4 + q * 0.62, T / 2 - 0.5, 0.24, 0.26, T, STEEL_P, "Metal")
		end
		nose("CarLine", "Block", s * (W / 2 + 0.06), DECK + 3.3, T / 2 - 0.5, 0.2, 0.8, T, LINE, "SmoothPlastic")
		for q = 0, 5 do
			nose("CarWindow", "Block", s * (W / 2 + 0.02), DECK + 6.2, 5 + q * 7.4, 0.2, 3.6, 5.2, "#ffdf9f", "Neon", { t = 0.2 })
			nose("CarWinFrame", "Block", s * (W / 2 + 0.04), DECK + 8.15, 5 + q * 7.4, 0.3, 0.3, 5.8, FRAME, "Metal")
			nose("CarWinFrame", "Block", s * (W / 2 + 0.04), DECK + 4.25, 5 + q * 7.4, 0.3, 0.3, 5.8, FRAME, "Metal")
		end
		for q = 0, 1 do
			for _, w in { -2.9, 2.9 } do
				nose("CarWheel", "Cylinder", s * 3.95, 1.4, 12 + q * 28 + w, 0.7, 2.4, 2.4, "#6d7072", "Metal")
			end
		end
	end
	nose("NoseWindow", "Block", 0, DECK + 7, T - 0.4, W - 2, 3.4, 0.3, "#ffdf9f", "Neon", { t = 0.25 })
	nose("NosePillar", "Block", 0, DECK + 7, T - 0.3, 0.5, 3.6, 0.3, FRAME, "Metal")
	nose("NoseLine", "Block", 0, DECK + 3.3, T - 0.3, W, 0.8, 0.3, LINE, "SmoothPlastic")
	for q = 0, 3 do
		nose("NoseRib", "Block", 0, DECK + 0.4 + q * 0.62, T - 0.35, W - 0.4, 0.26, 0.3, STEEL_P, "Metal")
	end
	nose("Headlamp", "Cylinder", 0, DECK + 2.4, T, 1, 3.4, 3.4, BRASS, "Metal", { ry = HALF_PI })
	nose("HeadlampGlass", "Cylinder", 0, DECK + 2.4, T + 0.5, 0.2, 2.8, 2.8, "#fff6dc", "Neon", { ry = HALF_PI, light = { range = 40, brightness = 1.4, colour = "#fff0cf" } })
	nose("NoseBlind", "Block", 0, ROOF - 1.4, T - 0.2, 7, 1.5, 0.3, "#121513", "SmoothPlastic", { ry = math.pi, text = "LINE ZERO", font = "Oswald", tc = "#ffe08a", ts = "none", glow = true, pad = 0.1 })
	-- The flat wagon, with a ramp down to the floor.
	local G = Rooms.WAGON
	box(out, "WagonBed", "Block", G.u, G.y - 0.35, G.v, 13, 0.7, 24, "#6f5a43", "WoodPlanks", { lod = "near", solid = true })
	box(out, "WagonFrame", "Block", G.u, G.y - 1.2, G.v, 11.6, 1, 23.4, FRAME, "Metal", near)
	box(out, "WagonLine", "Block", G.u, G.y - 0.95, G.v, 13.1, 0.4, 24.1, LINE, "SmoothPlastic", near)
	for _, e in { -1, 1 } do
		for _, s in { -1, 1 } do
			for _, w in { -2, 2 } do
				box(out, "WagonWheel", "Cylinder", G.u + s * 3.95, 1.5, G.v + e * 7 + w, 0.7, 2.5, 2.5, "#6d7072", "Metal", near)
			end
		end
		box(out, "WagonSide", "Block", G.u + e * 6.2, G.y + 0.35, G.v, 0.5, 0.7, 24, "#c9a227", "Metal", near)
	end
	-- Leroy's camp by it: a rug, a crate to sit on, an oil drum fire, his amp, a workbench of parts.
	local L = Rooms.LEROY
	box(out, "Rug", "Block", L.u, 0.12, L.v - 2, 16, 0.12, 12, "#7c3b33", "Fabric", near)
	box(out, "RugBorder", "Block", L.u, 0.14, L.v - 2, 14.6, 0.12, 10.6, "#d9b98a", "Fabric", near)
	box(out, "RugMiddle", "Block", L.u, 0.16, L.v - 2, 13.8, 0.12, 9.8, "#8f4a3c", "Fabric", near)
	Kit.crates(out, L.u + 9, 0, L.v + 5, 3, 13)
	box(out, "Amp", "Block", L.u - 5.6, 1.7, L.v + 1.4, 3, 3.2, 1.7, "#2a2420", "Leather", { lod = "near", solid = true, ry = 0.25 })
	box(out, "AmpGrille", "Block", L.u - 5.82, 1.4, L.v + 0.56, 2.5, 2, 0.12, "#a98f63", "Fabric", { lod = "near", ry = 0.25 })
	box(out, "AmpLamp", "Ball", L.u - 5, 2.85, L.v + 0.36, 0.28, 0.28, 0.28, "#ff5a48", "Neon", near)
	Kit.lights(out, { -16, 15, L.v + 14 }, { 12, 15, L.v + 14 }, 2.4, 5)
	local bench = on(out, 0, DLEN, FACE.far)
	bench("WorkBench", "Block", 0, 3.4, 3, 26, 0.6, 4.6, WOOD_L, "Wood", { solid = true })
	for _, r in { -11.6, 0, 11.6 } do
		bench("WorkBenchLeg", "Block", r, 1.6, 3, 1, 3.2, 4, WOOD_D, "Wood", { solid = true })
	end
	bench("PegBoard", "Block", 0, 7.6, 0.9, 26, 6.6, 0.3, "#b69a6c", "Wood")
	for k = 0, 7 do
		local r = -11 + k * 3.1
		bench("ToolGrip", "Block", r, 6.7, 1.2, 0.5, 1.6, 0.3, ({ "#a5402f", "#2f5d73", "#e6b422" })[k % 3 + 1], "SmoothPlastic")
		bench("ToolShaft", "Block", r, 8.3, 1.2, 0.28, 1.8, 0.2, STEEL_P, "Metal")
		if k % 2 == 0 then
			bench("ToolHead", "Block", r, 9.2, 1.2, 1.3, 0.6, 0.35, STEEL_D, "Metal")
		end
	end
	bench("SpareLamp", "Cylinder", -8, 4.9, 3, 1, 2.4, 2.4, BRASS, "Metal", { ry = HALF_PI })
	bench("SpareLampGlass", "Cylinder", -8, 4.9, 3.55, 0.15, 2, 2, "#fff6dc", "Glass", { ry = HALF_PI })
	bench("PaintTin", "Cylinder", 6, 4.4, 3.4, 1.4, 1.3, 1.3, LINE, "Metal", { rz = HALF_PI })
	bench("PaintTin", "Cylinder", 8, 4.4, 2.6, 1.4, 1.3, 1.3, STEEL_P, "Metal", { rz = HALF_PI })
	bench("Blueprint", "Block", 1, 3.75, 3.2, 5, 0.06, 3, "#2f5d8a", "SmoothPlastic")
	bench("DepotSign", "Block", 0, 21, 1.2, 26, 3.4, 0.5, GREEN_D, "SmoothPlastic", { text = "LINE ZERO DEPOT", font = "Oswald", tc = "#f3ead2", ts = "none", glow = true, pad = 0.12 })
	for k = 0, 3 do
		Kit.barrel(out, 38 - (k % 2) * 3.2, 0, 14 + math.floor(k / 2) * 3.4, if k == 1 then "#a5402f" else "#4f6f61")
	end
	return out
end

Rooms.IN = {
	hall = { u = 0, y = 3.4, v = 5 },
	tunnel = { u = 0, y = 3.4, v = 8 },
	train = { u = 0, y = ROOF + 3.2, v = 4 },
	cab = { u = 0, y = DECK + 3.2, v = 1.5 },
	depot = { u = -4, y = 3.4, v = 12 },
} :: { [string]: { u: number, y: number, v: number } }
-- Where the way back is asked for, by each way in.
Rooms.BACK = {
	hall = { u = 0, y = 4, v = 1.5 },
	tunnel = { u = 0, y = 4, v = 1.5 },
	train = { u = 0, y = ROOF + 3, v = 0.4 },
	cab = { u = Rooms.LADDER, y = DECK + 4, v = -5.4 },
	depot = { u = -4, y = 4, v = 5 },
} :: { [string]: { u: number, y: number, v: number } }
-- How near the end counts as having got through.
Rooms.OUT = {
	tunnel = { u = 0, y = 4, v = 205 },
	train = Rooms.HATCH,
	depot = Rooms.LEROY,
} :: { [string]: { u: number, y: number, v: number } }

local MAKE: { [string]: () -> Out } = { hall = hall, tunnel = tunnel, train = train, cab = cab, depot = depot }
function Rooms.pieces(id: string): Out
	return MAKE[id]()
end

-- Its walls, rings, track and posters, for the prize card's own stretch of the line
-- (shared/CardFilms).
Rooms.parts = { on = on, face = FACE, bore = bore, ring = ring, track = track, poster = POSTER }

return Rooms
