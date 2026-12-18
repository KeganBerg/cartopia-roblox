--!strict
-- The Lantern Trail's long chain (Kegan's approved plan, 2026-12-18): the lantern in the hedgerow
-- and the note behind the barn (as before), then, by night, a pale ghost light that leads down the
-- west farms, one torn page of the old miller's diary where it hangs at each, and at midnight the
-- miller's ghost by his windmill: relight his five field lamps in the diary's order before dawn. A
-- wrong lamp puts them all out till the next night. Plain arithmetic, so the tests, the server
-- (server/Lantern checks each lamp) and the client (client/Popups/Lantern: the light, the ghost,
-- the lamps' flames and the diary) share it. The steps themselves are shared/SideQuests'.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	return if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name))
		else (require :: any)("./" .. name)
end
local Landscape = shared("Landscape")
local RoadClear = shared("RoadClear")

local Lantern = {}

-- The miller's five field lamps, in the diary's order (the order his wife lit them), each by its
-- own landmark out in the windmill farm's field: (u, v) from the farm's gate, u along, v back.
export type Lamp = { id: string, name: string, icon: string, u: number, v: number }
Lantern.LAMPS = {
	{ id = "well", name = "the well", icon = "🪣", u = -46, v = 150 },
	{ id = "scarecrow", name = "the scarecrow", icon = "🎃", u = 4, v = 205 },
	{ id = "gate", name = "the field gate", icon = "🚪", u = 52, v = 150 },
	{ id = "pond", name = "the millpond", icon = "🐸", u = 58, v = 235 },
	{ id = "oak", name = "the old oak", icon = "🌳", u = -50, v = 245 },
} :: { Lamp }

-- The diary's pages, by number (page n tells lamp n).
Lantern.PAGES = {
	"Each night my Martha lit our field lamps. First, always, the one by the well.",
	"Second, the scarecrow's lamp, so the old fellow wasn't lonely.",
	"Third, the lamp on the field gate, to see the late carts home.",
	"Fourth, the lamp by the millpond, for the frogs, she said.",
	"Last of all, the old oak's. Then she'd walk back to me at the mill.",
}
-- Which page the ghost light leaves at each farm it leads to, in turn (never in order).
Lantern.FOUND = { 3, 1, 5, 2, 4 }

-- The miller walks from midnight (town clock phase 0.45, game/clock dayPhase: a little before the
-- middle of the night) till dawn (0.7, where game/clock's night ends): about six minutes.
Lantern.MID_FROM = 0.45
Lantern.MID_TO = 0.7
function Lantern.midnight(phase: number): boolean
	return phase >= Lantern.MID_FROM and phase < Lantern.MID_TO
end

Lantern.LIT_KEY = "lantern.lit" -- the quest state the server marks once all five burn in order
Lantern.OUT_KEY = "lantern.out" -- the night a wrong lamp put them out (no more tries that night)
Lantern.NEAR = 10 -- studs from a lamp to light it

-- Whether lamp `id` is the next to light after `lit` lamps.
function Lantern.next(lit: number, id: string): boolean
	local lamp = Lantern.LAMPS[lit + 1]
	return lamp ~= nil and lamp.id == id
end

function Lantern.lampIndex(id: string): number?
	for i, l in Lantern.LAMPS do
		if l.id == id then
			return i
		end
	end
	return nil
end

-- What lighting lamp `id` does for a player with `lit` burning tonight: "lit" (the right one),
-- "out" (a wrong one: all out) or nil (all five burn already, put out tonight, or no such lamp).
function Lantern.decide(lit: number, id: string): string?
	if lit < 0 or lit >= #Lantern.LAMPS or not Lantern.lampIndex(id) then
		return nil
	end
	return if Lantern.next(lit, id) then "lit" else "out"
end

local function farmAt(f: any, u: number, v: number): (number, number)
	return f.x + f.ax * u + f.ox * v, f.z + f.az * u + f.oz * v
end
local function ground(x: number, z: number): number
	return Landscape.sample(x, z).h
end

-- Where everything is, given the barn note's farm (the trail's start), the windmill's farm (its
-- end) and spots the light must keep away from (other quests' fields): the five farms the light
-- leads to (the farms along the road between, nearest the start first), its spot over each farm's
-- field, and the lamps round the windmill.
export type Spot = { x: number, y: number, z: number }
export type Layout = { farms: { any }, lights: { Spot }, lamps: { Spot }, mill: any }
local cache: Layout? = nil
function Lantern.layout(start: any, mill: any, avoid: { Spot }): Layout
	if cache then
		return cache
	end
	local ex, ez = mill.x - start.x, mill.z - start.z
	local len = math.sqrt(ex * ex + ez * ez)
	local list = {}
	for _, f in Landscape.FARMS do
		if f == start or f == mill then
			continue
		end
		local t = ((f.x - start.x) * ex + (f.z - start.z) * ez) / (len * len)
		local px, pz = start.x + ex * t, start.z + ez * t
		local off = math.sqrt((f.x - px) ^ 2 + (f.z - pz) ^ 2)
		local clear = true
		for _, a in avoid do
			if (f.x - a.x) ^ 2 + (f.z - a.z) ^ 2 < 350 ^ 2 then
				clear = false
			end
		end
		if t > 0.02 and t < 0.98 and off < 400 and clear then
			table.insert(list, { f = f, t = t })
		end
	end
	table.sort(list, function(a, b)
		return a.t < b.t
	end)
	local farms, lights = {}, {}
	for k = 1, math.min(5, #list) do
		local f = list[k].f
		table.insert(farms, f)
		-- (Out over the field beyond the yard; brought in off the rim's rock and any road.)
		local v = 150
		local x, z = farmAt(f, 30, v)
		while v > 60 and (Landscape.inRock(x, z, 30) or RoadClear.blocked(x, z, 12)) do
			v -= 10
			x, z = farmAt(f, 30, v)
		end
		table.insert(lights, { x = x, y = ground(x, z), z = z })
	end
	local lamps = {}
	for _, l in Lantern.LAMPS do
		local x, z = farmAt(mill, l.u, l.v)
		table.insert(lamps, { x = x, y = ground(x, z), z = z })
	end
	cache = { farms = farms, lights = lights, lamps = lamps, mill = mill }
	return cache :: Layout
end

-- The last layout worked out (shared/SideQuests works it out as it loads).
function Lantern.current(): Layout?
	return cache
end

return Lantern
