--!strict
-- Island Rentals in Port Sol (Mango Key step 3, Kegan's approved plan): borrow a beach buggy, an
-- island jeep or a tuk-tuk for free while you're on the island. They never go into the garage:
-- a rental is handed back when you sail home, drive off the island or get in a car of your own.
--
-- Where: the rental desk inside Island Rentals (shared/Interiors' "rentals" room, its key board and
-- BUGGIES JEEPS TUK-TUKS board over it) and a little striped rental stand on the sidewalk outside
-- its door, so drivers can rent without getting out. Either opens the picture menu (client/
-- IslandRentals); server/IslandRentals builds the ride and puts you in it on the road out front.
--
-- The buggy and the jeep are the game's own cars (Dune Skipper Buggy, Kodiak Tusker Scout) in
-- island paint. The tuk-tuk is the island traffic's (shared/IslandTraffic.tuktuk) built big enough
-- to drive: its tyres become wheel parts "1", "2", "3" (Catalog.WHEELS.tuktuk, so client/CarDrive
-- turns them) and it gets a driver's seat on its saddle (Catalog.CABINS.tuktuk, server/Driver).
--
-- Plain arithmetic (Rentals.register aside), so the tests and preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Island = shared("Island")
local Kit = shared("IslandKit")
local Town = shared("IslandTown")
local Traffic = shared("IslandTraffic")
local Interiors = shared("Interiors")

local Rentals = {}

type Piece = { [string]: any }

local HALF_PI = math.pi / 2

-- The rides, in the menu's order. model: the car it's built as; pi: its PI where the game has no
-- car of that name (shared/CarFeel sets its top speed from it).
export type Ride = { id: string, model: string, name: string, color: string, pi: number? }
Rentals.RIDES = {
	{ id = "buggy", model = "buggy", name = "BEACH BUGGY", color = "#ff8f1f" },
	{ id = "jeep", model = "tusker", name = "ISLAND JEEP", color = "#1fa59a" },
	{ id = "tuktuk", model = "tuktuk", name = "TUK-TUK", color = "#ff5c8a", pi = 42 },
} :: { Ride }

function Rentals.get(id: any): Ride?
	for _, r in Rentals.RIDES do
		if r.id == id then
			return r
		end
	end
	return nil
end

Rentals.REACH = 22 -- how close to the stand or the desk the menu can be opened (studs)
Rentals.COOLDOWN = 3 -- seconds between two rentals
Rentals.ISLAND_MARGIN = 260 -- past the island's box by this much, a rental is handed back

-- ---- Where ---------------------------------------------------------------------------------------

local SHOP: any = nil
for _, s in Town.SHOPS do
	if s.kind == "rentals" then
		SHOP = s
	end
end
Rentals.SHOP = SHOP

-- (a, b) in a frame at (x, z) turned yaw (its +z along b) to world.
local function frameWorld(x: number, z: number, yaw: number, a: number, b: number): (number, number)
	local c, s = math.cos(yaw), math.sin(yaw)
	return x + a * c + b * s, z - a * s + b * c
end

-- The stand: on the sidewalk to the side of the shop's door, its counter facing the road.
-- Returns its middle on the sidewalk (y = the floor) and the yaw whose +z faces the road.
Rentals.STAND_S = 8 -- along the road from the shop's middle (clear of the door, the lamp, the planter)
Rentals.STAND_N = 21 -- in from the road's middle line (the sidewalk runs 14.9 to 25)
function Rentals.stand(): (number, number, number, number)
	local side = SHOP.side
	local x, z, _, _, nx, nz = Town.at(SHOP.s + Rentals.STAND_S, side * Rentals.STAND_N)
	-- (Its front faces the road: toward -n on the inland side.)
	return x, Town.FLOOR, z, math.atan2(-nx * side, -nz * side)
end

-- The rental desk inside: in front of its counter (shared/Interiors FIT.rentals puts it D - 7 in).
function Rentals.desk(): (number, number, number)
	local x, z, yaw = Town.shopFrame(SHOP)
	local dx, dz = frameWorld(x, z, yaw, 0, Interiors.DEPTH - 10)
	return dx, Town.FLOOR, dz
end

-- Whether (x, z) is close enough to the stand or the desk to rent.
function Rentals.near(x: number, z: number): boolean
	local sx, _, sz = Rentals.stand()
	local dx, _, dz = Rentals.desk()
	local r2 = Rentals.REACH * Rentals.REACH
	return (x - sx) ^ 2 + (z - sz) ^ 2 <= r2 or (x - dx) ^ 2 + (z - dz) ^ 2 <= r2
end

-- Where a new ride waits: in the near lane in front of the shop, nose along the road (+s, the way
-- the Coast Road Lap runs). Returns its pivot on the road and the way it faces.
function Rentals.spawn(): (number, number, number, number, number)
	local x, z, y, tx, tz = Island.alongRoad(SHOP.s + 22, SHOP.side * 6.5)
	return x, y, z, tx, tz
end

-- Whether a rental at (x, z) is still on (or near) the island.
function Rentals.onIsland(x: number, z: number): boolean
	return Island.inBox(x, z, Rentals.ISLAND_MARGIN)
end

-- ---- The tuk-tuk, built to drive -----------------------------------------------------------------

-- Cars are built at full size and drawn at server/Drive.SCALE (0.8): the tuk-tuk's pieces are the
-- traffic's own size, so they're built this much bigger to come out the same.
Rentals.TUK_SCALE = 1 / 0.8
-- Its tyres, in the order they're named "1", "2", "3" (front, rear left, rear right).
Rentals.TUK_TYRES = { "TukFrontTyre", "TukRearLTyre", "TukRearRTyre" }

-- The tuk-tuk's pieces at the size it's built (+z its nose, y up from the ground under it), the
-- tyres renamed to their wheel numbers.
function Rentals.tuktukPieces(color: string): { Piece }
	local k = Rentals.TUK_SCALE
	local out: { Piece } = {}
	for _, p in Traffic.tuktuk(color) do
		local q = table.clone(p)
		q.u, q.y, q.v = p.u * k, p.y * k, p.v * k
		q.w, q.h, q.d = p.w * k, p.h * k, p.d * k
		if q.su then
			q.su *= k
		end
		if q.sy then
			q.sy *= k
		end
		local i = table.find(Rentals.TUK_TYRES, p.n)
		if i then
			q.n = tostring(i)
		end
		table.insert(out, q)
	end
	return out
end

-- Its driver's seat, as server/Driver's cabins are measured (studs at the car's scale 1, +z
-- forward, from its middle on the ground): sat on the saddle, hands on the handlebar, feet on the
-- floor pan in the cowl. (Traffic sizes x TUK_SCALE: saddle top 2.91, bar 3.9 at z 1.65.)
Rentals.TUK_CABIN = {
	hip = { 0, 2.95 * 1.25, 0.95 * 1.25 },
	back = 0.08,
	wheel = { 0, 3.9 * 1.25, 1.0 * 1.25 },
	tilt = HALF_PI,
	rim = 1.25 * 1.25,
	pedals = { 0, 1.64 * 1.25, 2.05 * 1.25 },
	roof = 3.0,
}

-- Puts the tuk-tuk's wheels and seat into the game's car tables (Roblox only: shared/Models/
-- Catalog), once, on both sides: client/CarDrive turns its wheels, server/Driver seats its driver.
local registered = false
function Rentals.register(Catalog: any)
	if registered or type(Catalog) ~= "table" then
		return
	end
	registered = true
	if type(Catalog.WHEELS) == "table" then
		Catalog.WHEELS.tuktuk = { 1, 2, 3 }
	end
	if type(Catalog.CABINS) == "table" then
		local c = Rentals.TUK_CABIN
		local V = (getfenv(1) :: any).Vector3
		if V then
			Catalog.CABINS.tuktuk = {
				hip = V.new(c.hip[1], c.hip[2], c.hip[3]),
				back = c.back,
				wheel = V.new(c.wheel[1], c.wheel[2], c.wheel[3]),
				tilt = c.tilt,
				rim = c.rim,
				pedals = V.new(c.pedals[1], c.pedals[2], c.pedals[3]),
				roof = c.roof,
			}
		end
	end
end

-- ---- The stand -----------------------------------------------------------------------------------

local ORANGE, CREAM, NAVY = "#ef6c00", "#fff3e0", "#1d3346"
local WOOD, WOOD_DARK = "#b98a5a", "#6b4a2a"
local KEYS = { "#ff8f1f", "#1fa59a", "#ff5c8a", "#ffd54f" }

-- The rental stand in its own frame (+z toward the road, y up from the sidewalk): a timber
-- counter on a plinth, two posts holding a striped canopy with a scalloped edge, the FREE RIDES
-- board across its front, key tags on a rail, a stack of brochures, a little bell and a helmet.
function Rentals.standPieces(): { Piece }
	local out: { Piece } = {}
	local box, post = Kit.box, Kit.post
	local W, D = 5.4, 2.6
	-- The counter: plinth, planked body, a top that overhangs at the front, a kick rail.
	box(out, "StandPlinth", "Block", 0, 0.25, 0, W + 0.4, 0.5, D + 0.4, "#8d8a83", "Concrete", { lod = "both", solid = true })
	box(out, "StandBody", "Block", 0, 2.0, 0, W, 3.0, D, ORANGE, "WoodPlanks", { lod = "both", solid = true })
	for _, a in { -W / 2 + 0.25, W / 2 - 0.25 } do
		box(out, "StandCorner", "Block", a, 2.0, D / 2 + 0.06, 0.5, 3.0, 0.14, CREAM, "Wood", { lod = "near" })
	end
	box(out, "StandStripe", "Block", 0, 2.4, D / 2 + 0.05, W - 1.0, 0.55, 0.1, CREAM, "Wood", { lod = "near" })
	box(out, "StandTop", "Block", 0, 3.62, 0.15, W + 0.5, 0.24, D + 0.7, "#e6d3b0", "Wood", { lod = "both" })
	box(out, "StandKick", "Block", 0, 0.75, D / 2 + 0.1, W - 0.2, 0.2, 0.12, WOOD_DARK, "Wood", { lod = "fine" })
	-- Posts up the back corners to the canopy.
	for _, a in { -W / 2 + 0.3, W / 2 - 0.3 } do
		post(out, "StandPost", a, 0.5, -D / 2 + 0.3, 7.4, 0.32, WOOD_DARK, "Wood", { lod = "both" })
	end
	box(out, "StandHeader", "Block", 0, 7.7, -D / 2 + 0.3, W + 0.2, 0.4, 0.4, WOOD_DARK, "Wood", { lod = "near" })
	-- The canopy: stripes sloping down toward the road, a scalloped valance along its front.
	local n = 6
	local cw = (W + 1.2) / n
	for i = 0, n - 1 do
		local a = -(W + 1.2) / 2 + (i + 0.5) * cw
		box(out, "Canopy", "Block", a, 7.55, 0.55, cw, 0.14, D + 2.4, if i % 2 == 0 then ORANGE else CREAM, "Fabric", { lod = if i == 0 then "both" else "near", rx = 0.32 })
		box(out, "CanopyScallop", "Cylinder", a, 6.95, 2.38, 0.12, cw * 0.98, cw * 0.98, if i % 2 == 0 then ORANGE else CREAM, "Fabric", { lod = "fine", rz = 0, ry = HALF_PI })
	end
	-- The board across the front under the canopy (both faces), dressed with outlined words.
	box(out, "StandSign", "Block", 0, 5.55, 1.55, W - 0.6, 1.25, 0.2, NAVY, "Wood", {
		lod = "near",
		text = "FREE RIDES",
		font = "LuckiestGuy",
		tc = "#ffb74d",
		both = true,
		ry = math.pi,
	})
	box(out, "StandSignHang", "Block", -W / 2 + 0.8, 6.7, 1.55, 0.08, 1.1, 0.08, "#3a3f44", "Metal", { lod = "fine" })
	box(out, "StandSignHang", "Block", W / 2 - 0.8, 6.7, 1.55, 0.08, 1.1, 0.08, "#3a3f44", "Metal", { lod = "fine" })
	-- On the counter: the key rail with its tags, brochures in a rack, the bell, a helmet.
	box(out, "KeyRail", "Cylinder", -0.6, 4.55, -0.55, 2.6, 0.1, 0.1, "#c9a227", "Metal", { lod = "fine" })
	for k = 0, 3 do
		post(out, "KeyRailPost", -1.85 + k * 0.83, 3.74, -0.55, 0.82, 0.08, "#c9a227", "Metal", { lod = "fine" })
		box(out, "KeyTag", "Block", -1.5 + k * 0.6, 4.15, -0.5, 0.36, 0.55, 0.06, KEYS[k + 1], "SmoothPlastic", { lod = "fine" })
	end
	box(out, "BrochureRack", "Block", 1.6, 4.15, 0.3, 1.2, 0.9, 0.5, WOOD, "Wood", { lod = "near", rx = -0.2 })
	for k = 0, 2 do
		box(out, "Brochure", "Block", 1.25 + k * 0.35, 4.45, 0.42, 0.3, 0.8, 0.05, KEYS[k + 1], "SmoothPlastic", { lod = "fine", rx = -0.2 })
	end
	post(out, "BellBase", 0.3, 3.74, 0.9, 0.08, 0.55, "#5d4037", "Wood", { lod = "fine" })
	box(out, "Bell", "Ball", 0.3, 3.98, 0.9, 0.42, 0.42, 0.42, "#e0b84a", "Metal", { lod = "fine" })
	box(out, "Helmet", "Ball", -2.05, 4.15, 0.75, 0.9, 0.8, 1.0, "#ff5c8a", "SmoothPlastic", { lod = "fine" })
	box(out, "HelmetVisor", "Block", -2.05, 4.1, 1.18, 0.7, 0.22, 0.1, "#2b2f33", "Glass", { lod = "fine" })
	-- A tyre propped by its end, and a palm in a pot beside it.
	box(out, "StandTyre", "Cylinder", W / 2 + 0.95, 1.15, 0.2, 0.75, 2.1, 2.1, "#1d1f22", "Fabric", { lod = "near", ry = 0.2 })
	box(out, "StandTyreRim", "Cylinder", W / 2 + 0.95, 1.15, 0.2, 0.8, 1.0, 1.0, "#c9ced3", "Metal", { lod = "fine", ry = 0.2 })
	return Kit.dressSigns(out)
end

-- The stand as a spot for client/Farmland (and the asset checks, which take every Island module's
-- spots).
function Rentals.spots(_season: string?): { { [string]: any } }
	local x, y, z, yaw = Rentals.stand()
	return {
		{ x = x, y = y + 0.6, z = z, yaw = yaw, kind = "rentalstand", city = true, make = Rentals.standPieces },
	}
end

return Rentals
