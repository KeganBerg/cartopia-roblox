--!strict
-- Snowcrest Peaks' three everyday Side Quests (step 5 of the resort plan, Kegan's approved list):
-- where their givers stand and where each step is, and Snowcat 4, the snowcat the last one lends
-- you. shared/SideQuests makes the quests from these, shared/QuestProps draws their people and
-- things, client/SnowQuests the flare, the cocoa tray, the drifts and the snowcat; server/SnowQuests
-- hands the snowcat over and counts the drifts.
--
-- - Lost Skier: Ranger Kari at Rescue Hut 7. A ski pole, then a glove down the slope, then after dark
--   a red flare glows in the pines: drive the skier back up to the hut.
-- - Cocoa Run: Greta at Fondue & Fireside. Three hot cocoas for the ski patrol up at Halfway
--   Station, within 3 minutes: the chairlift's the quick way. The mugs' steam thins as they cool.
-- - Plough the Pass: Moe at the Snowcat Depot. Drive Snowcat 4 down Whitepine Pass and through the
--   avalanche gallery, and clear its 12 snowdrifts.
--
-- Plain arithmetic, so the tests can check every spot.

local function shared(name: string): any
	local env = getfenv(1) :: any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Snow = shared("Snowcrest")
local Landscape = shared("Landscape")
local SnowTown = shared("SnowTown")
local SnowPlaces = shared("SnowPlaces")
local Kit = shared("IslandKit")

local SnowQuests = {}

type Piece = { [string]: any }
export type Stand = { x: number, y: number, z: number }
-- A giver: where they stand and their frame (o: away from the way they face; a: across it), as
-- shared/QuestProps turns givers to -o.
export type Giver = Stand & { ax: number, az: number, ox: number, oz: number }

local function stand(u: number, v: number, y: number?): Stand
	local x, z = Snow.toWorld(u, v)
	return { x = x, y = y or Snow.sample(x, z).h, z = z }
end
SnowQuests.stand = stand

-- A giver at (u, v) facing (fu, fv), all in the resort's frame.
local function giverAt(u: number, v: number, fu: number, fv: number, y: number?): Giver
	local s = stand(u, v, y)
	local fx, fz = Snow.toWorld(fu, fv)
	local l = math.sqrt(fx * fx + fz * fz)
	fx, fz = fx / l, fz / l
	return { x = s.x, y = s.y, z = s.z, ax = -fz, az = fx, ox = -fx, oz = -fz }
end

-- ---- Lost Skier ----------------------------------------------------------------------------------

-- How far the flare's glow rises over the pines, and how bright it burns at time t: a quick, uneven
-- flicker that never goes out.
SnowQuests.FLARE_UP = 130
function SnowQuests.flare(t: number): number
	return 0.8 + 0.12 * math.sin(t * 9.1) + 0.08 * math.sin(t * 23.7 + 1.3)
end

function SnowQuests.skier(): { giver: Giver, pole: Stand, glove: Stand, skier: Stand, yaw: number, hut: Stand, home: Giver }
	local H = Snow.PADS.hut
	-- (Kari out front of the hut, where its trail comes up; you drive in beside her.)
	local giver = giverAt(H.u + 9, H.v - 21, 0, -1, H.y)
	local hut = stand(H.u - 2, H.v - 34)
	return {
		giver = giver,
		pole = stand(1440, 10560),
		glove = stand(1345, 10400),
		skier = stand(1180, 10270),
		yaw = Snow.yawOf(0, -1),
		hut = hut,
		home = giverAt(H.u + 4, H.v - 22, 0, -1, H.y),
	}
end

-- ---- Cocoa Run -----------------------------------------------------------------------------------

SnowQuests.COCOA_TIME = 180 -- seconds (the plan's: "within 3 min")
SnowQuests.MUGS = 3

function SnowQuests.cocoa(): { giver: Giver, patrol: Giver }
	-- Greta by the cafe's door, facing the plaza; the patrol's lookout outside Halfway Station, by
	-- where the chairs come in.
	local cafe: any = nil
	for _, s in SnowTown.SHOPS do
		if s.key == "cafe" then
			cafe = s
		end
	end
	local V, H = Snow.VILLAGE, Snow.PADS.halfway
	return {
		giver = giverAt(V.u + cafe.a + 3, V.v + cafe.b - 5.5, 0, -1, SnowTown.FLOOR),
		patrol = giverAt(H.u - 14, H.v - 9, 0.7, -0.7, H.y),
	}
end

-- How strongly the mugs steam with `left` seconds to go: 1 fresh from the pot, 0 gone cold.
function SnowQuests.steam(left: number): number
	return math.clamp(left / SnowQuests.COCOA_TIME, 0, 1) ^ 0.8
end

-- ---- Plough the Pass -------------------------------------------------------------------------------

export type Drift = Stand & { yaw: number, s: number, side: number }

SnowQuests.DRIFTS = 12
SnowQuests.CLEAR = 13 -- how close (studs) the snowcat's middle comes to clear a drift
SnowQuests.BLADE = { ahead = 9.7, reach = 6, half = 12 } -- or its blade: this far ahead of the middle, reaching into a drift this far along the way and to each side
SnowQuests.DRIFTS_KEY = "ploughpass.drifts" -- the saved key: a bit for each drift cleared
SnowQuests.DONE_KEY = "ploughpass.done" -- and all of them (the quest's step needs it)
SnowQuests.ALL = 2 ^ SnowQuests.DRIFTS - 1

-- Whitepine Pass from the village's end down: the first drift below the welcome arch, the last just
-- past the avalanche gallery, one to a side in turn so you have to steer for each.
local FIRST, LAST = 150, 1995 -- studs down the road from its village end
local drifts: { Drift }? = nil
function SnowQuests.drifts(): { Drift }
	if drifts then
		return drifts
	end
	local out: { Drift } = {}
	local road = Landscape.WHITEPINE_ROAD
	local want = FIRST
	local gone = 0
	for i = #road, 2, -1 do
		local a, b = road[i], road[i - 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local l = math.sqrt(dx * dx + dz * dz)
		while want <= gone + l and #out < SnowQuests.DRIFTS do
			local k = (want - gone) / l
			local side = if #out % 2 == 0 then 1 else -1
			local off = Landscape.ROAD_HALF * 0.44 * side
			local x, z = a[1] + dx * k - dz / l * off, a[2] + dz * k + dx / l * off
			table.insert(out, { x = x, y = Snow.sample(x, z).h, z = z, yaw = math.atan2(dx, dz), s = want, side = side })
			want += (LAST - FIRST) / (SnowQuests.DRIFTS - 1)
		end
		gone += l
	end
	drifts = out
	return out
end

-- Drifts cleared by a snowcat at (x, z), facing (fx, fz) if it's known, with those in `mask` gone
-- already: the new mask.
function SnowQuests.clear(mask: number, x: number, z: number, fx: number?, fz: number?): number
	for i, d in SnowQuests.drifts() do
		local bit = 2 ^ (i - 1)
		if bit32.band(mask, bit) == 0 and SnowQuests.under(d.x - x, d.z - z, fx, fz) then
			mask += bit
		end
	end
	return mask
end

-- Whether a drift (dx, dz) off the snowcat's middle is under it or its blade.
function SnowQuests.under(dx: number, dz: number, fx: number?, fz: number?): boolean
	local B = SnowQuests.BLADE
	if dx * dx + dz * dz <= SnowQuests.CLEAR * SnowQuests.CLEAR then
		return true
	elseif fx and fz then
		return math.abs(dx * fx + dz * fz - B.ahead) <= B.reach and math.abs(dx * fz - dz * fx) <= B.half
	end
	return false
end

function SnowQuests.count(mask: number): number
	local n = 0
	for i = 0, SnowQuests.DRIFTS - 1 do
		if bit32.btest(mask, 2 ^ i) then
			n += 1
		end
	end
	return n
end

function SnowQuests.plough(): { giver: Giver, cat: Stand, yaw: number }
	local D = SnowPlaces.FRAMES.depot
	-- Snowcat 4 out on the apron beside Snowcat 2, its nose to the lake road; Moe by its track.
	local cx, cz = SnowPlaces.toWorld(D, 25, -10)
	local mx, mz = SnowPlaces.toWorld(D, 14.5, -20)
	local mu, mv = Snow.frame(mx, mz)
	return {
		giver = giverAt(mu, mv, -0.25, -1, D.y - 0.1),
		cat = { x = cx, y = D.y - 0.1, z = cz },
		yaw = D.yaw + math.pi,
	}
end

-- The snowcat built to drive (server/SnowQuests): shared/SnowPlaces' own snowcat turned nose to +z,
-- at the size cars are built (server/Drive draws them at 0.8), its cab's glass clearer so its driver
-- shows, and without the snow lying on it.
SnowQuests.CAT_SCALE = 1 / 0.8
SnowQuests.CAT_COLOR = "#f2a516"
-- Its driver's seat, as server/Driver's cabins are measured (studs at the car's scale 1, +z forward,
-- from its middle on the ground): on the cushion, high in the cab behind the wheel. (tall: a cab with
-- room to sit up in, not a car's.)
SnowQuests.CAT_CABIN = {
	hip = { 0, 6.95 * 1.25, 1.3 * 1.25 },
	back = 0.06,
	wheel = { 0, 7.75 * 1.25, 2.35 * 1.25 },
	tilt = 0.9,
	rim = 0.62 * 1.25,
	pedals = { 0, 6.05 * 1.25, 2.95 * 1.25 },
	roof = 2.65 * 1.25,
	tall = true,
}
function SnowQuests.catPieces(): { Piece }
	local k = SnowQuests.CAT_SCALE
	local raw: { Piece } = {}
	SnowPlaces.snowcat(raw, 0, 0, 0, SnowQuests.CAT_COLOR, "4")
	local out: { Piece } = {}
	for _, p in raw do
		if p.n == "CatFenderSnow" or p.n == "CatRoofSnow" or (p.n == "Grouser" and p.y < 1) then
			continue
		end
		local q = table.clone(p)
		q.u, q.y, q.v = -p.u * k, p.y * k, -p.v * k
		q.w, q.h, q.d = p.w * k, p.h * k, p.d * k
		q.su, q.sy = p.su and p.su * k, p.sy and p.sy * k
		q.ry = (p.ry or 0) + math.pi
		if p.n == "CatGlass" then
			q.t = 0.6
		end
		-- (The seat's back rises behind the driver's.)
		if p.n == "CatSeat" then
			q.y, q.h = 7.9 * k, 2.6 * k
		end
		table.insert(out, q)
	end
	-- The seat's cushion on its pedestal, and the wheel on its column before it.
	local C = SnowQuests.CAT_CABIN
	Kit.box(out, "CatSeatPost", "Block", 0, 6.15 * k, C.hip[3], 1.2 * k, 0.5 * k, 1.2 * k, "#33383e", "Metal", { lod = "near" })
	Kit.box(out, "CatCushion", "Block", 0, C.hip[2] - 0.17 * k, C.hip[3] + 0.05 * k, 2.1 * k, 0.36 * k, 1.9 * k, "#1d2023", "Fabric", { lod = "near" })
	local w, n = C.wheel, 10
	local function rim(a: number): { number }
		return { w[1] + math.cos(a) * C.rim, w[2] + math.sin(a) * C.rim * math.cos(C.tilt), w[3] + math.sin(a) * C.rim * math.sin(C.tilt) }
	end
	for i = 0, n - 1 do
		Kit.rod(out, "CatWheelRim", rim(i / n * 2 * math.pi), rim((i + 1) / n * 2 * math.pi), 0.2 * k, "#15171a", "SmoothPlastic", { lod = "near" })
	end
	for i = 0, 2 do
		Kit.rod(out, "CatWheelSpoke", w, rim(math.pi / 2 + i / 3 * 2 * math.pi), 0.12 * k, "#8d9399", "Metal", { lod = "near" })
	end
	Kit.rod(out, "CatColumn", w, { 0, 5.9 * k, w[3] + 0.9 * k }, 0.24 * k, "#33383e", "Metal", { lod = "near" })
	return out
end

-- What server/IslandRentals builds and marks it as (its nose power: a steady, strong crawl).
SnowQuests.RIDE = { id = "snowcat", model = "snowcat", name = "SNOWCAT 4", color = SnowQuests.CAT_COLOR, pi = 46 }
SnowQuests.CAT_REACH = 16 -- how close you get in from

local registered = false
function SnowQuests.register(Catalog: any)
	if registered or type(Catalog) ~= "table" then
		return
	end
	registered = true
	local V = (getfenv(1) :: any).Vector3
	if V and type(Catalog.CABINS) == "table" then
		local c = SnowQuests.CAT_CABIN
		Catalog.CABINS.snowcat = {
			hip = V.new(c.hip[1], c.hip[2], c.hip[3]),
			back = c.back,
			wheel = V.new(c.wheel[1], c.wheel[2], c.wheel[3]),
			tilt = c.tilt,
			rim = c.rim,
			pedals = V.new(c.pedals[1], c.pedals[2], c.pedals[3]),
			roof = c.roof,
			tall = c.tall,
		}
	end
end

return SnowQuests
