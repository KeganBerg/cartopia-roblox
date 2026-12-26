--!strict
-- Snowcrest Peaks' timed ski runs: their medals and prizes (the runs themselves: shared/SnowRuns).
-- server/SkiRuns keeps the time, client/SkiRuns shows it. Shaped as shared/IslandRaces' races, so
-- its cards and boards draw these too.
--
-- Prizes (Kegan's approved plan, 2026-12-26): each run's first Gold pays 5,000 coins; Gold on all
-- three pays 25,000 coins and the title Powder Pro.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Snow = shared("Snowcrest")
local Runs = shared("SnowRuns")
local Slopes = shared("SnowSlopes")
local Island = shared("IslandRaces")

local Races = {}

Races.FIRST_GOLD = 5000
Races.ALL_GOLD = { coins = 25000, title = "Powder Pro" }
Races.ALL_HEAD = "Gold on all 3 runs!"
Races.RANK = Island.RANK
Races.MEDAL_COLOR = Island.MEDAL_COLOR
Races.MEDAL_NAME = Island.MEDAL_NAME
Races.clock = Island.clock
Races.COUNT = 3 -- seconds of countdown
Races.MISS = 2 -- seconds added for each gate missed
Races.LOST = 45 -- seconds without the next gate: the run is called off
Races.JUMP = 120 -- studs in one look: a warp, not skiing
Races.REACH = 34 -- how close to the start gate a run can be started
Races.WIDE = 90 -- a gate counts as passed (made or missed) this far to its sides
Races.FASTEST = 75 -- studs a second nobody averages down a whole run

export type Race = { id: string, name: string, color: string, glow: string, times: { gold: number, silver: number, bronze: number }, level: string }
Races.LIST = {} :: { Race }
for _, r in Runs.LIST do
	-- (glow: its colour where that has to show up on something dark; Devil's Drop is black.)
	table.insert(Races.LIST, { glow = if r.key == "devil" then "#ff5a4f" else r.color, id = r.key, name = r.name, color = r.color, level = r.level, times = { gold = r.gold, silver = r.silver, bronze = r.bronze } })
end
function Races.get(id: any): Race?
	for _, r in Races.LIST do
		if r.id == id then
			return r
		end
	end
	return nil
end
function Races.medal(race: Race, secs: number): string?
	return if secs <= race.times.gold then "gold" elseif secs <= race.times.silver then "silver" elseif secs <= race.times.bronze then "bronze" else nil
end
-- (Saved with the side quests, which keep a key's highest value: best times as -ms.)
function Races.medalKey(id: string): string
	return `skiRun.{id}`
end
function Races.bestKey(id: string): string
	return `skiBest.{id}`
end
Races.ALL_KEY = "skiRun.all"

-- A player's SkiMedals attribute ("bunny=3:24100,..."): each run's best medal rank and time (ms).
function Races.decode(s: any): { [string]: { rank: number, best: number? } }
	local out = {}
	for _, r in Races.LIST do
		out[r.id] = { rank = 0 }
	end
	if type(s) == "string" then
		for id, rank, best in string.gmatch(s, "(%w+)=(%d+):(%d+)") do
			if out[id] then
				local b = tonumber(best) or 0
				out[id] = { rank = tonumber(rank) or 0, best = if b > 0 then b else nil }
			end
		end
	end
	return out
end

-- Everything you go through from the start line to the finish: the gates, then the finish line.
-- half: how far to its sides it counts as made.
export type Mark = { u: number, v: number, du: number, dv: number, half: number, x: number, y: number, z: number }
local marks: { [string]: { Mark } } = {}
function Races.marks(id: string): { Mark }
	local have = marks[id]
	if have then
		return have
	end
	local out: { Mark } = {}
	local function add(u: number, v: number, du: number, dv: number, half: number)
		local x, z = Snow.toWorld(u, v)
		table.insert(out, { u = u, v = v, du = du, dv = dv, half = half, x = x, y = Snow.sample(x, z).h, z = z })
	end
	for _, g in Runs.gates(id) do
		-- (A little over the poles: a ski over the line is through.)
		add(g.u, g.v, g.du, g.dv, Runs.GATE_HALF + 1.5)
	end
	local u, v, _, du, dv = Runs.at(id, Runs.line(id).len - Slopes.FINISH)
	add(u, v, du, dv, Races.WIDE)
	marks[id] = out
	return out
end

-- The start line's middle in the world, and the way the run heads there.
function Races.start(id: string): (number, number, number, number, number)
	local u, v, _, du, dv = Runs.at(id, Slopes.START - 3)
	local x, z = Snow.toWorld(u, v)
	local x2, z2 = Snow.toWorld(u + du, v + dv)
	return x, Snow.sample(x, z).h, z, x2 - x, z2 - z
end

return Races
