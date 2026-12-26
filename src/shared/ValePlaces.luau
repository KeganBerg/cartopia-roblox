--!strict
-- What the Comet Vault secret (shared/Vale) puts out on the mountain, and where each part of it is:
--   the summit ridge, a knife-edge of rock off Mount Halvard's top with the wind across it;
--   the Old Line's inspection ladder and footboards, out to the cabin still hanging on its cable;
--   the cave mouth behind Steamvale's pools;
--   the twelve gold flags down Devil's Drop, and the mark under Lake Glassmere's ice;
--   the glacier's snout behind the lodge, where the tunnel from the vault comes out.
--
-- Spots are for client/Farmland; the flags, the mark, the pins and the moving things are
-- client/Vale's. Plain arithmetic, so the tests and preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Snow = shared("Snowcrest")
local Runs = shared("SnowRuns")
local Kit = shared("IslandKit")
local Places = shared("SnowPlaces")

local ValePlaces = {}

type Piece = { [string]: any }
type Out = { Piece }
type Frame = { x: number, z: number, yaw: number, y: number }
export type At = { x: number, y: number, z: number }

local box, post, span, rod = Kit.box, Kit.post, Kit.span, Kit.rod
local hash = Kit.hash
local frameAt, toWorld, spotIn = Places.frameAt, Places.toWorld, Places.spotIn
local HALF_PI = math.pi / 2

local SNOW, ICICLE = "#f4f7fa", "#cfeaf7"
local ROCK, ROCK_DARK, ROCK_PALE = "#6f747b", "#565b62", "#8a8f96"
local RUST, RUST_DARK, PLANK, ROPE = "#8a4f33", "#63382a", "#8d6b48", "#c9b38a"
local GOLD = "#ffc62e"

local function world(f: Frame, x: number, y: number, z: number): At
	local wx, wz = toWorld(f, x, z)
	return { x = wx, y = f.y + y, z = wz }
end

-- ---- The summit ridge ------------------------------------------------------------------------------

-- Off the summit's west corner, out along the mountain's shoulder: +z out along it, x across (the
-- wind blows toward -x), y from the summit's level.
local TOP = Snow.PADS.summit
local RX, RZ = -0.99, 0.14
local RIDGE = frameAt(TOP.u - TOP.hu - 3, TOP.v + 1, RX, RZ, TOP.y + 0.8)
ValePlaces.RIDGE = RIDGE
-- Its rocks, one after another: { z, top, half width }. The way narrows, opens behind each
-- shelter, narrows more, and ends on a broad brow.
export type Slab = { z: number, y: number, half: number, x: number }
ValePlaces.SLABS = {} :: { Slab }
local STEP = 9
local COUNT = 17
-- (Slabs with a rock to stand behind on the wind's side.)
local SHELTERS = { [5] = true, [9] = true, [13] = true }
for k = 0, COUNT - 1 do
	local half = if k == 0 then 6 elseif SHELTERS[k] then 5.2 elseif k >= COUNT - 2 then 9 else 3.1 - 0.05 * k + 0.25 * hash(k, 3)
	table.insert(ValePlaces.SLABS, {
		z = 2 + k * STEP,
		y = math.min(k, 6) * 0.55 + 1.1 * math.sin(k * 0.8) * (if k < 2 or k > COUNT - 3 then 0 else 1),
		half = half,
		x = if k < 2 then 0 else 2.6 * math.sin(k * 0.62),
	})
end
for i = 2, #ValePlaces.SLABS do
	-- (Never more than a step up: 1.6 studs.)
	local a, b = ValePlaces.SLABS[i - 1], ValePlaces.SLABS[i]
	b.y = math.clamp(b.y, a.y - 1.6, a.y + 1.6)
end
ValePlaces.SHELTERS = {} :: { { x: number, y: number, z: number } }
for k in SHELTERS do
	local s = ValePlaces.SLABS[k + 1]
	table.insert(ValePlaces.SHELTERS, { x = s.x + 3.4, y = s.y, z = s.z })
end
table.sort(ValePlaces.SHELTERS, function(a, b)
	return a.z < b.z
end)

-- The wind on the ridge at server time t: 0 calm .. 1 a full gust. Each gust is warned by its flags,
-- `whip`, a second and a half before it blows.
ValePlaces.GUST_EVERY = 8.5
ValePlaces.GUST_FOR = 2.6
ValePlaces.GUST_WARN = 1.5
function ValePlaces.wind(t: number): (number, number)
	local E, F, W = ValePlaces.GUST_EVERY, ValePlaces.GUST_FOR, ValePlaces.GUST_WARN
	local p = t % E
	local from = E - F
	local wind = if p < from then 0 else math.sin(math.clamp((p - from) / F, 0, 1) * math.pi) ^ 0.5
	local whip = math.clamp((p - from + W) / 0.4, 0, 1)
	return wind, whip
end
ValePlaces.PUSH = 17 -- studs a second a full gust shoves you sideways (nobody walks against it)
-- Whether someone at (x, y, z) is out of the wind behind a rock.
function ValePlaces.toRidge(x: number, z: number): (number, number)
	local dx, dz = x - RIDGE.x, z - RIDGE.z
	local c, s = math.cos(RIDGE.yaw), math.sin(RIDGE.yaw)
	return dx * c - dz * s, dx * s + dz * c
end
function ValePlaces.sheltered(lx: number, lz: number): boolean
	for _, q in ValePlaces.SHELTERS do
		if math.abs(lz - q.z) < 3.4 and lx < q.x and lx > q.x - 8 then
			return true
		end
	end
	return false
end
-- Whether (x, y, z) is on the ridge itself (its wind blows on you), and whether they've gone off it.
function ValePlaces.onRidge(x: number, y: number, z: number): boolean
	local lx, lz = ValePlaces.toRidge(x, z)
	return lz > 8 and lz < 2 + COUNT * STEP and math.abs(lx) < 16 and y > RIDGE.y - 8 and y < RIDGE.y + 24
end
function ValePlaces.offRidge(x: number, y: number, z: number): boolean
	local lx, lz = ValePlaces.toRidge(x, z)
	return lz > 6 and lz < 14 + COUNT * STEP and math.abs(lx) < 45 and y < RIDGE.y - 9 and y > RIDGE.y - 75
end
do
	local last = ValePlaces.SLABS[COUNT]
	ValePlaces.RIDGE_START = world(RIDGE, 0, ValePlaces.SLABS[1].y + 3, 1)
	ValePlaces.RIDGE_YAW = RIDGE.yaw + math.pi -- (a character faces -z)
	ValePlaces.RIDGE_PIN = world(RIDGE, last.x, last.y + 5.4, last.z + 1)
end

local function snowCap(out: Out, x: number, y: number, z: number, w: number, d: number, ry: number)
	box(out, "RidgeSnow", "Block", x, y - 0.2, z, w, 0.5, d, SNOW, "Snow", { lod = "both", ry = ry, solid = true })
end

-- A piece's own point (x, y, z from its middle) in its frame, and whether a point lies inside it.
local function turned(p: Piece, x: number, y: number, z: number): (number, number, number)
	local a, b, c = p.rx or 0, p.rz or 0, p.ry or 0
	y, z = y * math.cos(a) - z * math.sin(a), y * math.sin(a) + z * math.cos(a)
	x, y = x * math.cos(b) - y * math.sin(b), x * math.sin(b) + y * math.cos(b)
	x, z = x * math.cos(c) + z * math.sin(c), -x * math.sin(c) + z * math.cos(c)
	return p.u + x, p.y + y, p.v + z
end
local function holds(p: Piece, x: number, y: number, z: number): boolean
	local a, b, c = p.rx or 0, p.rz or 0, p.ry or 0
	x, y, z = x - p.u, y - p.y, z - p.v
	x, z = x * math.cos(c) - z * math.sin(c), x * math.sin(c) + z * math.cos(c)
	x, y = x * math.cos(b) + y * math.sin(b), -x * math.sin(b) + y * math.cos(b)
	y, z = y * math.cos(a) + z * math.sin(a), -y * math.sin(a) + z * math.cos(a)
	return math.abs(x) < p.w / 2 and math.abs(y) < p.h / 2 and math.abs(z) < p.d / 2
end

local function ridge(): { Piece }
	local out: Out = {}
	local crags: Out, trim: Out = {}, {}
	for k, s in ValePlaces.SLABS do
		local wx, wz = toWorld(RIDGE, s.x, s.z)
		local down = RIDGE.y + s.y - Snow.sample(wx, wz).h
		local ry = (hash(k, 7) - 0.5) * 0.14
		-- The top you walk on: a snow cap over grey rock, its body stepping out as it goes down.
		snowCap(out, s.x, s.y, s.z, s.half * 2, STEP + 1.2, ry)
		local top = box(out, "RidgeRock", "Block", s.x, s.y - 2.95, s.z, s.half * 2 + 0.5, 5, STEP + 1.4, if k % 2 == 0 then ROCK else ROCK_PALE, "Slate", { lod = "both", ry = ry, solid = true })
		table.insert(crags, top)
		-- (Crags under it, each leaning its own way and wider than the last, down into the slope.)
		local y0, grow = s.y - 4.6, 0
		for tier = 1, 5 do
			if y0 < s.y - down - 4 then
				break
			end
			local t = ({ 10, 16, 26, 40, 60 })[tier] * (0.8 + 0.45 * hash(k, tier + 60))
			grow += 2 + tier * 2.6
			for q = 0, 1 do
				local e = if q == 0 then -1 else 1
				local seed = k * 7 + tier * 3 + q
				local w = (s.half * 2 + grow) * (0.55 + 0.25 * hash(seed, 11))
				box(out, "RidgeCrag", "Block", s.x + e * (s.half * 2 + grow - w) / 2, y0 - t / 2 + 2 * hash(seed, 12), s.z + (hash(seed, 13) - 0.5) * 5, w, t + 5, STEP * (0.9 + 0.2 * tier + 0.5 * hash(seed, 14)), ({ ROCK, ROCK_DARK, ROCK_PALE, "#646970" })[math.floor(hash(seed, 15) * 4) + 1], "Slate", { lod = "both", ry = (hash(seed, 16) - 0.5) * 1.1, rz = e * (0.1 + 0.16 * hash(seed, 17)), rx = (hash(seed, 18) - 0.5) * 0.24, solid = true })
				local crag = out[#out]
				table.insert(crags, crag)
				if tier <= 3 then
					-- (Snow lying on the crag's own top, leaning with it.)
					local sx, sy, sz = turned(crag, 0, crag.h / 2 - 0.1, 0)
					table.insert(trim, box({}, "CragSnow", "Ball", sx, sy, sz, w * 0.92, 1.8, crag.d * (0.6 + 0.3 * hash(seed, 21)), SNOW, "Snow", { lod = "near", ry = crag.ry, rz = crag.rz, rx = crag.rx }))
				end
			end
			y0 -= t
		end
		-- Loose stones and ice along its edges.
		for q = 0, (if SHELTERS[k - 1] then -1 else 1) do
			local e = if q == 0 then -1 else 1
			local r = 0.7 + 0.7 * hash(k, 31 + q)
			table.insert(trim, box({}, "EdgeStone", "Ball", s.x + e * (s.half + 0.1), s.y - 0.1, s.z - 2.5 + 5 * hash(k, 41 + q), r * 1.5, r, r * 1.2, ROCK_DARK, "Slate", { lod = "near", ry = k }))
			for j = 0, 2 do
				local h = 1 + 1.6 * hash(k * 5 + j, 51 + q)
				table.insert(trim, box({}, "Icicle", "Wedge", s.x + e * (s.half + 0.5), s.y - 0.5 - h / 2, s.z - 3 + j * 3, 0.4, h, 0.4, ICICLE, "Ice", { lod = "fine", rx = math.pi, t = 0.2 }))
			end
		end
	end
	-- (Only the snow and ice that shows: none buried in the next crag.)
	for _, t in trim do
		local x, y, z = turned(t, 0, if t.n == "Icicle" then 0 else t.h / 2, 0)
		local shows = true
		for _, c in crags do
			if holds(c, x, y, z) then
				shows = false
				break
			end
		end
		if shows then
			table.insert(out, t)
		end
	end
	-- The rocks to shelter behind, taller than you, snow plastered up their windward side.
	for i, q in ValePlaces.SHELTERS do
		box(out, "ShelterRock", "Block", q.x + 0.4, q.y + 2.6, q.z, 2.6, 8, 5.8, ROCK, "Slate", { lod = "both", ry = 0.12 * (if i % 2 == 0 then 1 else -1), rz = 0.06, solid = true })
		box(out, "ShelterRock", "Block", q.x + 0.9, q.y + 1.2, q.z + 1.6, 2.8, 5.4, 4.4, ROCK_DARK, "Slate", { lod = "both", ry = 0.5, solid = true })
		box(out, "ShelterRock", "Wedge", q.x + 0.3, q.y + 7.4, q.z - 0.6, 2.4, 2, 4, ROCK_PALE, "Slate", { lod = "both", ry = 0.1 })
		box(out, "ShelterSnow", "Wedge", q.x + 3, q.y + 1.9, q.z + 0.2, 5.2, 4.6, 3.2, SNOW, "Snow", { lod = "near", ry = -math.pi / 2 + 0.12 })
		box(out, "ShelterSnow", "Ball", q.x + 2.6, q.y - 0.1, q.z + 0.3, 5.2, 1.6, 7, SNOW, "Snow", { lod = "near", ry = 0.2 })
		box(out, "ShelterSnow", "Ball", q.x + 0.4, q.y + 6.7, q.z + 0.8, 2.4, 1.1, 3.2, SNOW, "Snow", { lod = "near" })
	end
	-- A rope strung along the first stretch from an iron stake, frayed off where it's needed most.
	local a, b = ValePlaces.SLABS[1], ValePlaces.SLABS[4]
	post(out, "RidgeStake", a.x - 3.4, a.y - 0.4, a.z, 4.4, 0.35, "#2a3036", "Metal", { lod = "near" })
	post(out, "RidgeStake", b.x - 2.6, b.y - 0.4, b.z, 4, 0.35, "#2a3036", "Metal", { lod = "near" })
	rod(out, "RidgeRope", { a.x - 3.4, a.y + 3.6, a.z }, { (a.x + b.x) / 2 - 3.1, (a.y + b.y) / 2 + 2.7, (a.z + b.z) / 2 }, 0.2, ROPE, "Fabric", { lod = "near" })
	rod(out, "RidgeRope", { (a.x + b.x) / 2 - 3.1, (a.y + b.y) / 2 + 2.7, (a.z + b.z) / 2 }, { b.x - 2.6, b.y + 3.3, b.z }, 0.2, ROPE, "Fabric", { lod = "near" })
	rod(out, "RidgeRope", { b.x - 2.6, b.y + 3.3, b.z }, { b.x - 3.2, b.y - 1.5, b.z + 1.2 }, 0.2, ROPE, "Fabric", { lod = "fine" })
	-- The sign at its foot, words both sides, square to the hall's long wall: read from the gondola's
	-- gable and from the far end alike, clear of the hall's posts (they hid it: audit, 2026-12-26).
	do
		local x, z, ry = 5.6, 3.2, 1.184
		post(out, "RidgeSignPost", x, -0.6, z, 3.5, 0.6, "#4d3221", "Wood", { lod = "near", solid = true })
		box(out, "RidgeSign", "Block", x, 3.3, z, 6.6, 0.95, 0.4, "#4d3221", "Wood", { lod = "near", ry = ry, text = "SHELTER BEHIND ROCKS", tc = "#ffe9b0", font = "LuckiestGuy", both = true })
		box(out, "RidgeSign", "Block", x, 4.92, z, 6.6, 2.2, 0.4, "#6e2323", "Wood", { lod = "near", ry = ry, text = "WINDY RIDGE", tc = "#ffe9b0", font = "LuckiestGuy", both = true })
		box(out, "RidgeSignSnow", "Block", x, 6.2, z, 6.8, 0.3, 0.7, SNOW, "Snow", { lod = "fine", ry = ry })
	end
	-- The brow at its end: a cairn, Vale's ice axe leant on it.
	local e = ValePlaces.SLABS[COUNT]
	for k, c in { { 5.2, 1.5, 0 }, { 4.2, 1.3, 1.4 }, { 3, 0.7, 2.4 } } do
		box(out, "Cairn", "Ball", e.x, e.y + c[3] + 0.4, e.z + 1, c[1], 1.6, c[1] * 0.85, ({ ROCK, ROCK_PALE, ROCK_DARK })[k], "Slate", { lod = "both", ry = k, solid = k < 3 })
	end
	rod(out, "AxeShaft", { e.x + 3.2, e.y + 0.1, e.z - 0.6 }, { e.x + 1.6, e.y + 4.2, e.z + 0.4 }, 0.22, "#8d6b48", "Wood", { lod = "near" })
	rod(out, "AxeHead", { e.x + 1.05, e.y + 4.1, e.z - 0.4 }, { e.x + 2.15, e.y + 4.35, e.z + 1.2 }, 0.2, "#aab4bd", "Metal", { lod = "near" })
	return out
end

-- ---- The Old Line's last cabin ----------------------------------------------------------------------

local OLD = Places.FRAMES.oldline
local CABLE_X = -7.2 -- the whole cable's, in the station's frame
-- A point on the whole cable between the first two pylons, t = 0 at the first (nearest the station).
local function pylonHead(i: number): (number, number)
	local p = Places.PYLONS[i]
	local x, z = Snow.toWorld(p[1], p[2])
	return Snow.sample(x, z).h + p[3] + 2.1 - OLD.y, p[2] - Snow.PADS.oldline.v
end
local AY, AZ = pylonHead(1)
local BY, BZ = pylonHead(2)
local function cable(t: number): (number, number)
	return AY + (BY - AY) * t - 36 * t * (1 - t), AZ + (BZ - AZ) * t
end
ValePlaces.CABIN_T = 0.62
do
	local y, z = cable(ValePlaces.CABIN_T)
	ValePlaces.LINE_PIN = world(OLD, CABLE_X, y - 3.2, z - 3.4)
	-- The ladder's foot, on the station's side of the pylon.
	local lx, lz = toWorld(OLD, CABLE_X - 2.4, AZ + 4.6)
	ValePlaces.LADDER = { x = lx, y = Snow.sample(lx, lz).h, z = lz }
end
local DECK = 3.5 -- the footboards hang this far under the cable, which makes a handrail
ValePlaces.BOARDS = {} :: { { y: number, z: number, d: number } }
do
	-- (Boards all the way but for three gaps, each an easy jump.)
	local len = math.abs(BZ - AZ)
	local n = math.floor((len * ValePlaces.CABIN_T - 9) / 4.4)
	for k = 0, n - 1 do
		if k == 5 or k == 10 or k == 15 then
			continue
		end
		local t = (3.4 + k * 4.4) / len
		local y, z = cable(t)
		table.insert(ValePlaces.BOARDS, { y = y - DECK, z = z, d = 4.2 })
	end
end

local function lastCabin(): { Piece }
	local out: Out = {}
	-- The ladder up beside the first pylon, to a small landing by its head.
	local lx, lz = CABLE_X - 2.4, AZ + 4.6
	local y0 = ValePlaces.LADDER.y - OLD.y
	local landing = AY - DECK - 0.1
	local len = landing - y0
	box(out, "LadderTruss", "Truss", lx, y0 + len / 2, lz, 2, len, 2, RUST, "SmoothPlastic", { lod = "near", solid = true, t = 1 })
	for _, e in { -1, 1 } do
		box(out, "LadderRail", "Block", lx + e * 0.95, y0 + (len + 3) / 2, lz, 0.24, len + 3, 0.34, RUST, "CorrodedMetal", { lod = "both" })
	end
	-- (A rusted back plate on the pylon's side: climbed from there you'd come up under the landing.)
	box(out, "LadderBack", "Block", lx, y0 + len / 2 - 0.4, lz - 1.12, 2, len - 0.8, 0.16, RUST_DARK, "CorrodedMetal", { lod = "both", solid = true })
	for k = 1, math.floor(len / 1.4) do
		box(out, "LadderRung", "Block", lx, y0 + k * 1.4, lz, 1.7, 0.18, 0.26, RUST_DARK, "CorrodedMetal", { lod = "near" })
	end
	for k = 1, 4 do
		local y = y0 + len * k / 4.4
		rod(out, "LadderStay", { lx, y, lz - 0.3 }, { CABLE_X + 5, y, AZ + 1.8 }, 0.3, RUST_DARK, "CorrodedMetal", { lod = "near" })
	end
	box(out, "Landing", "Block", CABLE_X - 1, landing - 0.2, AZ + 1.4, 6, 0.4, 4.6, PLANK, "WoodPlanks", { lod = "both", solid = true })
	for _, e in { -1, 1 } do
		box(out, "LandingBeam", "Block", CABLE_X - 1 + e * 2.4, landing - 0.7, AZ + 1.4, 0.5, 0.6, 5, RUST, "CorrodedMetal", { lod = "near" })
	end
	box(out, "LadderSign", "Block", lx, y0 + 5.6, lz + 0.6, 3.6, 1.3, 0.16, "#6e2323", "Metal", { lod = "near", ry = math.pi, text = "NO CLIMBING", tc = "#ffe9b0", font = "LuckiestGuy" })
	-- The inspection boards slung under the cable, frost on them, some long gone.
	for k, b in ValePlaces.BOARDS do
		box(out, "FootBoard", "Block", CABLE_X - 0.95, b.y - 0.15, b.z, 2.7, 0.3, b.d, if k % 3 == 0 then "#7f5f3f" else PLANK, "WoodPlanks", { lod = "both", solid = true, rz = (hash(k, 61) - 0.5) * 0.1 })
		box(out, "BoardFrost", "Block", CABLE_X - 0.95 + (hash(k, 62) - 0.5), b.y + 0.02, b.z, 1.3, 0.06, b.d * 0.7, SNOW, "Snow", { lod = "fine" })
		for _, e in { -1, 1 } do
			rod(out, "BoardHanger", { CABLE_X, b.y + DECK, b.z + e * 1.7 }, { CABLE_X - 0.95 + (if (k + e) % 2 == 0 then 1.25 else -1.25), b.y, b.z + e * 1.7 }, 0.14, RUST_DARK, "CorrodedMetal", { lod = "near" })
		end
	end
	-- The cabin: CABIN 1, its carriage seized on the cable, tilted a little, rust and old red paint.
	local cy, cz = cable(ValePlaces.CABIN_T)
	local cabin: Out = {}
	Places.oldCabin(cabin)
	for _, p in cabin do
		p.u += CABLE_X
		p.y += cy
		p.v += cz
		p.lod = if p.lod == "fine" then "near" else p.lod
		if p.text then
			p.text = "CABIN 1"
		end
		if p.n == "CabinRoof" or p.n == "CabinFloor" or p.n == "CabinSide" or p.n == "CabinEnd" then
			p.solid = true
		end
		table.insert(out, p)
	end
	-- (A plank from the last board down onto its roof.)
	local lastBoard = ValePlaces.BOARDS[#ValePlaces.BOARDS]
	span(out, "RoofPlank", "Block", { CABLE_X - 0.95, lastBoard.y - 0.2, lastBoard.z - 1.5 }, { CABLE_X - 0.95, cy - 5.6, cz + 4.8 }, 1.8, 0.3, PLANK, "WoodPlanks", { lod = "both", solid = true })
	return out
end

-- ---- Steamvale's cave ---------------------------------------------------------------------------------

-- In the slope past the big pool: a mouth of rock, warm light and steam inside, facing the pools.
ValePlaces.CAVE = frameAt(-1361, 9850, -1, 0, Snow.PADS.steamvale.y)
ValePlaces.CAVE_DOOR = world(ValePlaces.CAVE, 0, 3.4, 1.5)
ValePlaces.CAVE_OUT = world(ValePlaces.CAVE, 0, 3, -9)
ValePlaces.CAVE_OUT_YAW = ValePlaces.CAVE.yaw
local function caveMouth(): { Piece }
	local out: Out = {}
	-- An arch of boulders over a dark hollow.
	box(out, "CaveDark", "Block", 0, 4.4, 4.6, 9, 10, 0.6, "#0d0b0c", "SmoothPlastic", { lod = "both", solid = true })
	box(out, "CaveFloor", "Block", 0, -0.35, 1, 10, 0.8, 8, "#6b5b4d", "Slate", { lod = "both", solid = true })
	local arch = { { -6.4, 2, 6, 7 }, { -6, 7, 5.4, 6 }, { -3.4, 10.4, 5.6, 5 }, { 0.6, 11.4, 6, 4.6 }, { 4.2, 10, 5.4, 5.2 }, { 6.3, 6.4, 5.6, 6.2 }, { 6.7, 1.8, 6.2, 7 } }
	for k, a in arch do
		box(out, "CaveRock", "Ball", a[1], a[2], 2.6 + hash(k, 71), a[3], a[4], 8, ({ "#7d736a", "#6b625a", "#8a8178" })[k % 3 + 1], "Slate", { lod = "both", ry = 0.3 * k, solid = true })
		if a[2] > 6 then
			box(out, "CaveRockSnow", "Ball", a[1], a[2] + a[4] * 0.36, 3.4, a[3] * 0.86, a[4] * 0.4, 6.4, SNOW, "Snow", { lod = "near", ry = 0.3 * k })
		end
	end
	for k = 0, 4 do
		local h = 1.2 + 1.5 * hash(k, 73)
		box(out, "CaveIcicle", "Wedge", -3.2 + k * 1.6, 8.6 - h / 2 - math.abs(k - 2) * 0.5, 0.3, 0.5, h, 0.5, ICICLE, "Ice", { lod = "near", rx = math.pi, t = 0.2 })
	end
	-- The minerals the steam leaves, and an old lantern somebody hung there.
	for k, c in { "#c9763a", "#d9a35f", "#7fc7b8" } do
		box(out, "CaveMineral", "Ball", -3.4 + k * 0.9, 0.05, -1.6 - k * 0.7, 3.4 - k * 0.6, 0.5, 2.4, c, "Slate", { lod = "near" })
	end
	rod(out, "LanternHook", { 4.2, 6.4, -0.6 }, { 3.3, 6.6, -1.6 }, 0.16, "#22262b", "Metal", { lod = "near" })
	box(out, "CaveLantern", "Block", 3.3, 5.6, -1.6, 0.8, 1.1, 0.8, "#ffd98a", "Glass", { lod = "near", t = 0.2, lamp = "#ffcf8a" })
	box(out, "LanternCap", "Block", 3.3, 6.25, -1.6, 1, 0.2, 1, "#22262b", "Metal", { lod = "near" })
	box(out, "LanternFoot", "Block", 3.3, 4.97, -1.6, 1, 0.18, 1, "#22262b", "Metal", { lod = "near" })
	return out
end

-- ---- Devil's Drop's flags, and the lake's mark ---------------------------------------------------------

ValePlaces.FLAG_COUNT = 12
ValePlaces.FLAG_REACH = 8 -- studs from a flag's pole that count, skiing past
export type Flag = { x: number, y: number, z: number, s: number }
ValePlaces.FLAGS = {} :: { Flag }
do
	local line = Runs.line("devil")
	local half = Runs.BY_KEY.devil.half
	for k = 1, ValePlaces.FLAG_COUNT do
		-- (Off the middle, one side then the other, some two to a side.)
		local s = line.len * (0.05 + 0.9 * (k - 1) / (ValePlaces.FLAG_COUNT - 1))
		local u, v, _, du, dv = Runs.at("devil", s)
		local side = if k % 4 < 2 then 1 else -1
		local off = side * half * (0.45 + 0.25 * hash(k, 81))
		local x, z = Snow.toWorld(u - dv * off, v + du * off)
		table.insert(ValePlaces.FLAGS, { x = x, y = Snow.sample(x, z).h, z = z, s = s })
	end
end

do
	local x, z = Snow.toWorld(1210, 9870)
	ValePlaces.LAKE_MARK = { x = x, y = Snow.LAKE.y, z = z }
end

-- ---- The glacier's snout -------------------------------------------------------------------------------

-- Where the tunnel from the vault comes out: a blue ice arch in the slope behind the lodge's shut wing.
ValePlaces.SNOUT = frameAt(-604, 10992, 0, 1, Snow.PADS.lodge.y + 0.1)
ValePlaces.SNOUT_OUT = world(ValePlaces.SNOUT, 0, 0, -16) -- the Comet lands here, facing away
ValePlaces.SNOUT_YAW = ValePlaces.SNOUT.yaw -- (a character faces -z: out of the arch)
-- The ice that's fallen across it: client/Vale draws it until the Comet's come out.
function ValePlaces.snoutFalls(): { Piece }
	local out: Out = {}
	for k, q in { { -7, 2.2, 6, 6 }, { 0, 2.8, 7.4, 6.8 }, { 7, 2, 5.6, 5.4 }, { -3.6, 7, 8.4, 5 }, { 4, 7.4, 8, 5.2 }, { 0.4, 11, 9, 4 } } do
		box(out, "SnoutFall", "Block", q[1], q[2], q[3], q[4], q[4] * 0.86, q[4] * 0.9, if k % 2 == 0 then "#c9ecfa" else "#a8dcf4", "Glacier", { lod = "both", rz = (hash(k, 96) - 0.5) * 0.8, ry = hash(k, 97) * 1.2, solid = true })
	end
	return out
end
local function snout(): { Piece }
	local out: Out = {}
	box(out, "SnoutDark", "Block", 0, 8, 11, 24, 18, 1, "#0a1c2c", "SmoothPlastic", { lod = "both", solid = true })
	for k = 0, 10 do
		local t = math.pi * k / 10
		local x, y = -math.cos(t) * 14.5, math.sin(t) * 15.5
		local r = 7.5 + 2.4 * hash(k, 91)
		box(out, "SnoutIce", "Block", x, y, 6 + 1.6 * hash(k, 92), r, r * 0.95, 14, ({ "#9fd8f3", "#b9e6f8", "#7fc4ea" })[k % 3 + 1], "Glacier", { lod = "both", rz = -t + 0.16 * (hash(k, 93) - 0.5), ry = (hash(k, 94) - 0.5) * 0.24, solid = true })
		if y > 7 then
			box(out, "SnoutSnow", "Ball", x * 1.12, y + r * 0.42, 7, r * 1.3, r * 0.6, 14, SNOW, "Snow", { lod = "both" })
		end
	end
	for k = 0, 8 do
		local x = -8.8 + k * 2.2
		local h = 1.6 + 3 * hash(k, 95)
		local top = math.sqrt(math.max(0, 1 - (x / 14.5) ^ 2)) * 15.5 - 3.6
		box(out, "SnoutIcicle", "Wedge", x, top - h / 2, 0.4, 0.8, h, 0.8, ICICLE, "Ice", { lod = "near", rx = math.pi, t = 0.15 })
	end
	return out
end

-- ---- The lodge ------------------------------------------------------------------------------------------

-- Old Bertil behind the front desk, and the altitude clock with its five sockets, in the lobby
-- (shared/Interiors "lodgelobby", laid out mirrored there: tests/valeplaces checks they agree).
local LODGE = Places.FRAMES.lodge
ValePlaces.BERTIL = { x = 0, y = 0, z = 0, yaw = LODGE.yaw + math.pi } -- (TownLife's people face +z: this turns him to the hall)
do
	local at = world(LODGE, -18, 0.12, 25)
	ValePlaces.BERTIL.x, ValePlaces.BERTIL.y, ValePlaces.BERTIL.z = at.x, at.y, at.z
end
ValePlaces.DESK = world(LODGE, -18, 3, 19.5)
ValePlaces.CLOCK = world(LODGE, 3, 5, 27)
ValePlaces.CLOCK_FRAME = { x = LODGE.x, y = LODGE.y, z = LODGE.z, yaw = LODGE.yaw }
-- Socket k's middle in the lodge's frame (1 the left one as you face the clock).
function ValePlaces.socket(k: number): (number, number, number)
	return 6.4 - (k - 1) * 1.7, 3.9, 28.9
end
-- The east wing's doors: where you go in, and where you come back out.
local EAST = Places.FRAMES.eastwing
ValePlaces.EAST_FRAME = EAST
ValePlaces.EAST_DOOR = world(EAST, 0, 4, -1.6)
ValePlaces.EAST_OUT = world(EAST, 0, 3.2, -6)
ValePlaces.EAST_OUT_YAW = EAST.yaw

-- ---------------------------------------------------------------------------------------------------------

function ValePlaces.spots(): { any }
	local out = {}
	table.insert(out, spotIn(RIDGE, "windyridge", ridge, true))
	table.insert(out, spotIn(OLD, "lastcabin", lastCabin, true))
	table.insert(out, spotIn(ValePlaces.CAVE, "steamcave", caveMouth, true))
	table.insert(out, spotIn(ValePlaces.SNOUT, "snout", snout, true))
	return out
end

ValePlaces.GOLD = GOLD
ValePlaces.world = world
return ValePlaces
