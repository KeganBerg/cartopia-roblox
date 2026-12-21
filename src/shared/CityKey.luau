--!strict
-- The Founder's Key, the City Key secret's long chain (Kegan's approved plan, 2026-12-18): the
-- scratched HIGHVALE sign, the chalk arrow and the brass key under the square's bench (as before),
-- then seven clues across Highvale and Meridian City, four of them hiding a number (the weather
-- vane, the bus stop's map, the jeweller's board and the stone pigeon), and the founder's vault
-- under Highvale Square's fountain, whose four dials take those numbers. Plain arithmetic, so the
-- tests, the server (server/CityKey checks the dials) and the client (client/Popups/CityKey draws
-- them) share it. The steps themselves are shared/SideQuests'.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	return if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name))
		else (require :: any)("./" .. name)
end
local Landscape = shared("Landscape")
local Businesses = shared("Businesses")
local Metro = shared("Metro")

local CityKey = {}

-- The vault's four dials, left to right, and the number each wants. The dials are plain (no
-- pictures, Kegan's "real challenge" pick 2026-12-21): the bench plaque's riddle gives their
-- order, and no note writes a number down; the player reads each off its clue's object (the
-- vane's tail, the pin on the bus stop's map, the jeweller's board, the pigeon's plinth).
-- (clue: the clue's order in the chain; word: the riddle's word for it.)
export type Dial = { id: string, name: string, word: string, number: number, clue: number }
CityKey.DIALS = {
	{ id = "pigeon", name = "Pigeon", word = "the bird", number = 7, clue = 4 },
	{ id = "vane", name = "Vane", word = "the wind", number = 9, clue = 1 },
	{ id = "ring", name = "Jeweller", word = "the gold", number = 5, clue = 3 },
	{ id = "bus", name = "Bus stop", word = "the wheels", number = 3, clue = 2 },
} :: { Dial }
CityKey.VAULT_KEY = "key.vault" -- the quest state the server marks once the dials are right
CityKey.NEAR = 12 -- studs from the hatch to turn its dials
CityKey.JAM = 120 -- seconds the hatch stays jammed after a wrong code

-- The plaque's riddle: the dials' order, left to right.
CityKey.RIDDLE = (function(): string
	local w = {}
	for _, d in CityKey.DIALS do
		table.insert(w, d.word)
	end
	return `First {w[1]}, then {w[2]}, then {w[3]}, then {w[4]}.`
end)()

function CityKey.opens(code: { number }): boolean
	if type(code) ~= "table" then
		return false
	end
	for i, d in CityKey.DIALS do
		if code[i] ~= d.number then
			return false
		end
	end
	return true
end

-- Highvale Square's middle (shared/Downtown: between the city's first two lines).
local function square(): (number, number, number)
	local lines = Landscape.CITY_LINES
	local mid = (lines[1] + lines[2]) / 2
	return mid, mid, Landscape.CITY_Y
end

-- Where everything is: { x, y, z, yaw?, name? } for each clue, in the chain's order.
export type Spot = { x: number, y: number, z: number, yaw: number, name: string?, street: string? }
local cache: { [string]: Spot }? = nil
function CityKey.spots(): { [string]: Spot }
	if cache then
		return cache
	end
	local mx, mz, y = square()
	local out: { [string]: Spot } = {}
	-- In the square (offsets from its middle: the paths cross it, benches at 22 along them, the
	-- fountain in the middle, the lawn in the four quarters).
	out.vane = { x = mx + 40, y = y, z = mz - 40, yaw = 0 }
	out.pigeon = { x = mx - 40, y = y, z = mz + 40, yaw = math.pi / 4 }
	out.plaque = { x = mx - 22, y = y, z = mz, yaw = 0 }
	out.hatch = { x = mx + 17, y = y, z = mz - 17, yaw = -math.pi / 4 }
	-- Highvale's first bookshop (by key, so it's the same one everywhere): its book return box
	-- beside its door.
	local books: any = nil
	for _, b in Businesses.all() do
		if b.kind == "books" and string.sub(b.key, 1, 2) == "h:" and (books == nil or b.key < books.key) then
			books = b
		end
	end
	local ox, oz = math.sin(books.yaw), math.cos(books.yaw)
	out.books = { x = books.x + ox * 5 - oz * 7, y = books.y, z = books.z + oz * 5 + ox * 7, yaw = books.yaw, name = books.name }
	-- Meridian City's bus stop nearest Highvale, and the street corner just along from it.
	local stop: any, best = nil, math.huge
	for _, s in Metro.shelters() do
		local d = (s.x - mx) ^ 2 + (s.z - mz) ^ 2
		if d < best then
			stop, best = s, d
		end
	end
	out.bus = { x = stop.x, y = stop.y, z = stop.z, yaw = stop.yaw, street = stop.street }
	local su, sv = Metro.toCity(stop.x, stop.z)
	local cu, cv, cd = 0, 0, math.huge
	for _, lu in Metro.U_LINES do
		for _, lv in Metro.V_LINES do
			local d = (lu - su) ^ 2 + (lv - sv) ^ 2
			if d < cd then
				cu, cv, cd = lu, lv, d
			end
		end
	end
	local cx, cz = Metro.toWorld(cu, cv)
	out.manhole = { x = cx, y = Metro.Y, z = cz, yaw = 0 }
	-- The jeweller nearest that corner.
	local jw: any, jd = nil, math.huge
	for _, b in Businesses.all() do
		if b.kind == "jeweler" and string.sub(b.key, 1, 2) == "m:" then
			local d = (b.x - cx) ^ 2 + (b.z - cz) ^ 2
			if d < jd then
				jw, jd = b, d
			end
		end
	end
	-- (Meridian's shop yaw faces into the shop: its doormat is at -(sin, cos), so the board stands
	-- out on the sidewalk that way, beside the door.)
	local jx, jz = math.sin(jw.yaw), math.cos(jw.yaw)
	out.jeweller = { x = jw.x - jx * 6 + jz * 6, y = jw.y, z = jw.z - jz * 6 - jx * 6, yaw = jw.yaw, name = jw.name }
	cache = out
	return out
end

return CityKey
