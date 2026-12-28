--!strict
-- The maps the Warp menu and M can show (client/Popups/Warp): Cartopia itself (the towns, the
-- countryside, Highvale and Velora), and the three lands past its edges, which never fitted on it:
-- the Sundown Badlands, Snowcrest Peaks and Mango Key (2026-12-28: their quests, clues and your own
-- dot fell off the side of the one map there was).
--
-- All drawn turned the same way (shared/Places.mapXY: "across" and "up"), each with its own middle
-- and scale. tools/worldmap draws each one's picture from these same numbers, so the pins line up.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)("./" .. name)
end

local Desert = shared("Desert")
local Snowcrest = shared("Snowcrest")
local Island = shared("Island")

local Regions = {}

Regions.ASPECT = 1.25 -- every map's width over its height

export type Region = {
	id: string,
	name: string,
	icon: string,
	place: string?, -- the place (shared/Places) that opens it: found, or you're there
	cx: number, -- the across and up at its middle
	cy: number,
	ext: number, -- studs across it
	zoom: number, -- how far in it goes
	card: { string }, -- the card behind it: top and bottom colours
}

local R2 = math.sqrt(0.5)
local function across(x: number, z: number): (number, number)
	return -R2 * x - R2 * z, -R2 * x + R2 * z
end
local IA, IU = across(Island.X, Island.Z)

Regions.LIST = {
	{ id = "main", name = "Cartopia", icon = "🏙️", cx = 2550, cy = 0, ext = 23400, zoom = 3.2, card = { "#eaf3de", "#d6e6c6" } },
	{ id = "desert", name = "Sundown Badlands", icon = "🌵", place = "sundown", cx = -(Desert.V_TOP + Desert.V_END) / 2, cy = 0, ext = 5600, zoom = 2.6, card = { "#ffd08a", "#f0b063" } },
	{ id = "snow", name = "Snowcrest Peaks", icon = "⛷️", place = "snowcrest", cx = 0, cy = -(Snowcrest.V_TOP + Snowcrest.V_END) / 2, ext = 5400, zoom = 2.6, card = { "#eef6fd", "#cfe2f3" } },
	{ id = "island", name = "Mango Key", icon = "🏝️", place = "mangokey", cx = IA, cy = IU, ext = 3000, zoom = 2.4, card = { "#2e8ecd", "#2e8ecd" } },
} :: { Region }
Regions.byId = {} :: { [string]: Region }
for _, r in Regions.LIST do
	Regions.byId[r.id] = r
end

-- Which map (x, z) is on.
function Regions.at(x: number, z: number): Region
	if Desert.inside(x, z) then
		return Regions.byId.desert
	elseif Snowcrest.inside(x, z) then
		return Regions.byId.snow
	elseif Island.inBox(x, z, 300) then
		return Regions.byId.island
	end
	return Regions.byId.main
end

-- (x, z) on a region's map: 0-1 across from the left, 0-1 down from the top (past that: off it).
function Regions.point(r: Region, x: number, z: number): (number, number)
	local a, u = across(x, z)
	return 0.5 + (a - r.cx) / r.ext, 0.5 - (u - r.cy) / (r.ext / Regions.ASPECT)
end

return Regions
