--!strict
-- The homes over shops (Kegan's 10-home ladder, 2026-12-15): about one shop in six on Meridian's
-- low streets has a flat over it you can rent or buy (shared/Businesses.flats, by its front's
-- style): Shop Lofts, Cafe Studios, Market Warehouses, Neon Studios, Boutique Duplexes and Old Town
-- Townhouses. Each is in the shop's own building, its glass in the building's street face on the
-- first storey over the shop, so from the street you look up into a lit room (client/HomeStreetView)
-- and from inside you look out over the street. A gold ring floats at its window and a pad by the
-- shop's door lets you in (client/HomeRings).
--
-- Plain data, the same on the server (which flat is whose) and every client (what's drawn where).
-- A street flat's id is its record's ("m:<shop seed>:F") and never changes.
--
-- Frames. Each flat is a one-flat "storey" { x, y, z, yaw, seed, label } whose frame has the flat's
-- glass line at its origin: x along the street face, z in from the glass (shared/HomeTowers' flat
-- frame, so a layout moves from flat to flat of a tier), y up from the flat's floor. Its flat is
-- { id, slot, tier, w, d, oa = 0, ob = 0, yaw = 0 }: shared/HomeRooms draws it like a tower's.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Homes = shared("Homes")
local Businesses = shared("Businesses")
local Metro = shared("Metro")

local HomeStreet = {}

HomeStreet.WALL = 1 -- the building's outer wall (the glass sits this far in from its face)
HomeStreet.STOREY = Metro.STOREY -- floor to floor in the shops' buildings

export type Entry = {
	id: string,
	key: string, -- its shop's (shared/Businesses)
	seed: number, -- its shop's seed (the building part's FacadeSeed)
	tier: string,
	floors: number, -- storeys it takes (shared/Homes.TIERS[tier].floors)
	storeys: number, -- storeys over the shop in its building
	area: string, -- what its rent goes by (shared/Homes.AREAS): its district
	shop: { name: string, kind: string },
	f: { [string]: any }, -- its storey: x, y, z (the glass line's middle at floor level), yaw, seed, label
	flat: { [string]: any }, -- its flat (shared/HomeTowers.Flat shape)
	ring: { x: number, y: number, z: number },
	door: { x: number, y: number, z: number },
	room: { [string]: any }, -- the shop record's room (its building's first storey over the shop)
}

local LIST: { Entry }? = nil
local BY_ID: { [string]: Entry } = {}

-- Every street flat whose building has room for its tier's flat, in a fixed order.
function HomeStreet.list(): { Entry }
	if LIST then
		return LIST
	end
	local out: { Entry } = {}
	for _, r in Businesses.flats() do
		local t = Homes.TIERS[r.tier]
		if not t or t.w <= 0 then
			continue
		end
		local floors = t.floors or 1
		local room = r.room
		-- (Its walls inside the building's; deep enough for the flat behind its glass.)
		if room.w < t.w + 2 or room.d < t.d + 2 or (r.storeys or 1) < floors then
			continue
		end
		local seed = tonumber(string.match(r.key, "^m:(%-?%d+)$") or "") or 0
		-- The glass line: the building's street face (the room's -z end), in by the wall.
		local back = room.d / 2 + 1 - HomeStreet.WALL
		local c, s = math.cos(room.yaw), math.sin(room.yaw)
		-- (CFrame.Angles(0, yaw, 0) turns local (0, 0, -back) to (-back * sin, 0, -back * cos).)
		local gx, gz = room.x - back * s, room.z - back * c
		local biz = Businesses.get(r.key)
		local district = biz and biz.district or "mixed"
		local e: Entry = {
			id = r.id,
			key = r.key,
			seed = seed,
			tier = r.tier,
			floors = floors,
			storeys = r.storeys or 1,
			area = if Homes.AREAS[district] then district else "mixed",
			shop = r.shop,
			f = { x = gx, y = room.y, z = gz, yaw = room.yaw, seed = seed, label = "F", street = r.id },
			flat = { id = r.id, slot = "F", tier = r.tier, side = 1, u = 0, w = t.w, d = t.d, oa = 0, ob = 0, yaw = 0, street = true },
			ring = r.ring,
			door = r.door,
			room = room,
		}
		table.insert(out, e)
		BY_ID[e.id] = e
	end
	LIST = out
	return out
end

-- A street flat by id (nil for a tower flat's id or an unknown one).
function HomeStreet.find(id: any): Entry?
	if type(id) ~= "string" or string.sub(id, 1, 2) ~= "m:" then
		return nil
	end
	HomeStreet.list()
	return BY_ID[id]
end

-- The street flats of a tier.
function HomeStreet.flats(tier: string): { Entry }
	local out = {}
	for _, e in HomeStreet.list() do
		if e.tier == tier then
			table.insert(out, e)
		end
	end
	return out
end

-- A point in a street flat's frame (x across, y up from its floor, z in from the glass) in the world.
function HomeStreet.toWorld(e: Entry, x: number, y: number, z: number): (number, number, number)
	local c, s = math.cos(e.f.yaw), math.sin(e.f.yaw)
	-- (CFrame.Angles(0, yaw, 0): local x -> (c, 0, -s), local z -> (s, 0, c).)
	return e.f.x + x * c + z * s, e.f.y + y, e.f.z - x * s + z * c
end

-- Where you stand when you go in (just inside, by the stairs up from the shop's door) and where
-- you come out on the street.
function HomeStreet.inside(e: Entry): (number, number, number)
	return HomeStreet.toWorld(e, 0, 3, e.flat.d - 5)
end

return HomeStreet
