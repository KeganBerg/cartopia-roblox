--!strict
-- Every business on the city streets, Meridian City's (shared/Metro) and Downtown Highvale's
-- (shared/Downtown), each its own: its own name (shared/ShopNames, never another's), sign and
-- front (shared/Storefront), inside (shared/Interiors) and, on Meridian's low streets, its own
-- building over it with flats (Metro's row buildings). Plain arithmetic, the same on the server
-- and every client, so a business's key names the same shop everywhere.
--
--   Businesses.all()    { key ("m:<seed>" Meridian, "h:<seed>" Highvale), name, kind, district,
--                         x, y (its floor), z, yaw, w, storeys (flats over it, Meridian's low
--                         streets), flat (its flat's record, Businesses.flats) }
--   Businesses.flats()  the flats over shops you can rent or buy (Metro.flats: id, key, tier,
--                       storeys, ring, door, room, shop)
--   Businesses.get(key) one business by its key

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Metro = shared("Metro")
local Downtown = shared("Downtown")
local Landscape = shared("Landscape")

local Businesses = {}

local ALL: { { [string]: any } }? = nil
local BY_KEY: { [string]: { [string]: any } } = {}

function Businesses.all(): { { [string]: any } }
	if ALL then
		return ALL
	end
	local out: { { [string]: any } } = {}
	local flats = {}
	for _, f in Metro.flats() do
		flats[f.key] = f
	end
	-- (Each shop's storeys over it, by its seed: Metro's row lots.)
	local storeys: { [number]: number } = {}
	local Storefront = shared("Storefront")
	for _, b in Metro.blocks() do
		for _, l in b.lots do
			if l.storeys then
				for k, u in Storefront.units(l) do
					storeys[u.seed] = l.storeys[k]
				end
			end
		end
	end
	for _, u in Metro.units() do
		local key = `m:{u.seed}`
		table.insert(out, { key = key, name = u.name, kind = u.kind, district = u.district, x = u.x, y = u.y, z = u.z, yaw = u.yaw, w = u.w, storeys = storeys[u.seed], flat = flats[key] })
	end
	for _, u in Downtown.units(Landscape) do
		table.insert(out, { key = `h:{u.seed}`, name = u.name, kind = u.kind, district = u.district, x = u.x, y = u.y, z = u.z, yaw = u.yaw, w = u.w })
	end
	for _, r in out do
		BY_KEY[r.key] = r
	end
	ALL = out
	return out
end

function Businesses.flats(): { { [string]: any } }
	return Metro.flats()
end

function Businesses.get(key: string): { [string]: any }?
	Businesses.all()
	return BY_KEY[key]
end

return Businesses
