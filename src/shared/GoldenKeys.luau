--!strict
-- Golden Keys: 20 spinning gold keys hidden round the shared world (Roblox only; the web game has
-- none). Most sit in the countryside past the last ring road (shared/Landscape): on the tallest
-- peaks, at the top of the mountain pass, on the lake bed under the bridge, deep in the forest.
-- A few hide round the hub: behind the fountain's waterfall, in a hedge, in a soccer goal, and two
-- float in the air over the stunt park, so they're only caught mid-jump or at the top of the loop
-- (they never touch the park's ramps: the keys are drawn on each player's own screen and nothing
-- collides with them).
--
-- server/GoldenKeys decides when a player has reached one (it checks where their character is)
-- and keeps what each player has found; client/GoldenKeys draws the keys they haven't found yet;
-- client/Panels/Keys is the 🔑 tracker. Finding all of them earns the gold "Key Master" title
-- over the player's head. Cosmetic only: keys give no coins, gems or XP.
--
-- Plain numbers (no Roblox calls), so the tests can check every spot.

local roblox: any = (getfenv(1) :: any).game
local Landscape = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Landscape"))
		else (require :: any)("./Landscape")
) :: any

local GoldenKeys = {}

GoldenKeys.TITLE = "Key Master"
-- How close (studs, from the character's middle) counts as reaching a key on the ground, and one
-- floating in the air (caught from a car mid-jump, so a little more forgiving).
GoldenKeys.REACH = 9
GoldenKeys.REACH_AIR = 15
-- How high a key on the ground floats over it (its middle).
local UP = 4

export type Key = {
	id: string, -- saved by this: never change one
	area: string,
	hint: string,
	x: number,
	z: number,
	y: number?, -- a fixed height; nil: UP over the countryside's ground at (x, z)
	air: boolean?, -- floating, only reached by jumping a car through it
}

-- The areas, in the tracker's order.
GoldenKeys.AREAS = { "Hub", "Stunt Park", "Mountain Pass", "Lake", "Forest", "Hills" }

GoldenKeys.LIST = {
	-- The hub (its fountain's plinth top is 7.5 over the square: shared/HubPlaza).
	{ id = "fountain", area = "Hub", hint = "Behind the fountain's waterfall", x = 0, z = -9.5, y = 10.5 },
	{ id = "hedge", area = "Hub", hint = "Tucked in a hedge round the hub lawn", x = 120.8, z = 39.2, y = 3.6 },
	{ id = "goal", area = "Hub", hint = "At the back of a Car Soccer goal", x = 662, z = -500, y = 3.6 },
	-- The stunt park (shared/StuntPark): over the Mega Ramp's landing lane, and the loop's top.
	{ id = "mega", area = "Stunt Park", hint = "High in the air off the Mega Ramp", x = -340, z = 482, y = 34, air = true },
	{ id = "loop", area = "Stunt Park", hint = "At the very top of the loop", x = -500, z = 621, y = 46, air = true },
	-- The north: the mountain pass and its peaks.
	{ id = "pass", area = "Mountain Pass", hint = "Beside the road at the top of the pass", x = -900, z = -3990 },
	{ id = "summit", area = "Mountain Pass", hint = "On the tallest snowy peak of all", x = 1300, z = -4350 },
	{ id = "passwest", area = "Mountain Pass", hint = "On a peak west of the pass", x = -2300, z = -4400 },
	{ id = "northeast", area = "Mountain Pass", hint = "On the mountains in the far north-east corner", x = 4225, z = -3875 },
	-- The east: the lake and its mountains.
	{ id = "lakebed", area = "Lake", hint = "On the lake bed, under the bridge", x = 3960, z = -650 },
	{ id = "lakepeak", area = "Lake", hint = "On the peak above the lake", x = 4275, z = -2175 },
	{ id = "eastridge", area = "Lake", hint = "On the ridge south of the lake", x = 4425, z = 1225 },
	-- The south: the pine forest on its hills.
	{ id = "pines", area = "Forest", hint = "Deep among the tall pines", x = -1090, z = 4515 },
	{ id = "forestpeak", area = "Forest", hint = "On the highest hill behind the forest", x = -2600, z = 4300 },
	{ id = "foresteast", area = "Forest", hint = "On a hill at the forest's east end", x = 1150, z = 4475 },
	{ id = "southeast", area = "Forest", hint = "In the far south-east corner, up high", x = 4400, z = 4100 },
	-- The west: rolling hills.
	{ id = "westhill", area = "Hills", hint = "On the big western hill", x = -4425, z = -775 },
	{ id = "northwest", area = "Hills", hint = "On the mountain in the far north-west corner", x = -4425, z = -4200 },
	{ id = "southwest", area = "Hills", hint = "On a hill in the far south-west corner", x = -4175, z = 4300 },
	{ id = "westroad", area = "Hills", hint = "Where the west road meets the Country Loop", x = -3960, z = -2130 },
} :: { Key }

GoldenKeys.TOTAL = #GoldenKeys.LIST

local byId: { [string]: Key } = {}
for _, k in GoldenKeys.LIST do
	byId[k.id] = k
end
GoldenKeys.byId = byId

-- Where a key's middle is: (x, y, z). (Worked out once each: the ground's height takes a while.)
local heights: { [string]: number } = {}
function GoldenKeys.at(k: Key): (number, number, number)
	if k.y then
		return k.x, k.y, k.z
	end
	local y = heights[k.id]
	if not y then
		y = Landscape.sample(k.x, k.z).h + UP
		heights[k.id] = y
	end
	return k.x, y :: number, k.z
end

-- How close counts as reaching key k.
function GoldenKeys.reach(k: Key): number
	return if k.air then GoldenKeys.REACH_AIR else GoldenKeys.REACH
end

-- The found keys as the text kept in the player's "GoldenKeys" attribute ("pass,summit"), and back.
-- Unknown ids (a key since taken out) are left out of the set.
function GoldenKeys.encode(found: { [string]: any }): string
	local ids = {}
	for _, k in GoldenKeys.LIST do
		if found[k.id] then
			table.insert(ids, k.id)
		end
	end
	return table.concat(ids, ",")
end

function GoldenKeys.decode(text: string?): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if type(text) ~= "string" then
		return out
	end
	for id in string.gmatch(text, "[^,]+") do
		if byId[id] then
			out[id] = true
		end
	end
	return out
end

-- How many of the keys in `found` are real ones.
function GoldenKeys.count(found: { [string]: any }): number
	local n = 0
	for _, k in GoldenKeys.LIST do
		if found[k.id] then
			n += 1
		end
	end
	return n
end

-- The keys at (px, py, pz) reach, of those not in `found`.
function GoldenKeys.near(px: number, py: number, pz: number, found: { [string]: any }): { Key }
	local out = {}
	for _, k in GoldenKeys.LIST do
		if not found[k.id] then
			local x, y, z = GoldenKeys.at(k)
			local dx, dy, dz = px - x, py - y, pz - z
			local r = GoldenKeys.reach(k)
			if dx * dx + dy * dy + dz * dz <= r * r then
				table.insert(out, k)
			end
		end
	end
	return out
end

return GoldenKeys
