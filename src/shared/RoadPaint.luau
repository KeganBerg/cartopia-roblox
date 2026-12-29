--!strict
-- The countryside roads' painted lines: white along both edges and yellow dashes down the middle,
-- as on Whitepine Pass and the Sundown Gap road (shared/SnowTown, shared/DesertTown). Along the
-- mountain loop, the Farm Loop, and the roads that join them to each other and to the towns.
-- Terrain is written in 4-stud voxels, so bare asphalt ended in a ragged, torn-looking edge along
-- the snow or the grass (Studio, 2026-12-26: Kegan wants the land seamless as he drives); the white
-- line gives the road its edge, the wear past it reads as a verge.
--
-- RoadPaint.spots() lists stretches of road for client/Farmland, which builds each one as it comes
-- near and drops it behind you: { x, y, z, yaw, make() -> pieces }.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Landscape = shared("Landscape")

type Points = { { number } }
type Piece = { [string]: any }

local RoadPaint = {}

RoadPaint.EDGE = Landscape.ROAD_HALF - 1.4 -- the white lines' middles, off the road's middle
RoadPaint.UP = 0.25 -- the lines' top over the asphalt (as the other roads' paint)
RoadPaint.COUNT = 10 -- Landscape.ROADS past these are Highvale's streets, with their own look
-- ... and up close. The Terrain under a line is within 0.02 of it (tests/roadpaint);
-- at 0.1 the lines still showed a side, a strip laid on the road (Studio, 2026-12-29).
RoadPaint.LOW = 0.05
local RUN = 12 -- points of road to a spot (they lie 10 studs apart)
local SINK = 0.6 -- (client/Farmland sets each spot this far into the ground: FarmProps.SINK)
local TALL = 0.4
local WHITE, YELLOW = "#f2eee4", "#f2c230"

-- Every road the painted ones can meet.
local function allRoads(): { Points }
	local list: { Points } = {}
	for _, r in Landscape.ROADS do
		table.insert(list, r)
	end
	for _, r in { Landscape.OLD_ROAD, Landscape.SUNDOWN_ROAD, Landscape.WHITEPINE_ROAD } do
		table.insert(list, r)
	end
	return list
end

-- The other roads' stretches near (x, z), as { x0, z0, x1, z1 }.
local function near(roads: { Points }, own: Points, x: number, z: number, reach: number): { { number } }
	local out = {}
	for _, r in roads do
		if r ~= own then
			for i = 1, #r - 1 do
				local a, b = r[i], r[i + 1]
				if math.abs((a[1] + b[1]) / 2 - x) < reach + math.abs(a[1] - b[1]) and math.abs((a[2] + b[2]) / 2 - z) < reach + math.abs(a[2] - b[2]) then
					table.insert(out, { a[1], a[2], b[1], b[2] })
				end
			end
		end
	end
	return out
end

local function distance(segments: { { number } }, x: number, z: number): number
	local best = math.huge
	for _, s in segments do
		local dx, dz = s[3] - s[1], s[4] - s[2]
		local len2 = dx * dx + dz * dz
		local t = if len2 > 0 then math.clamp(((x - s[1]) * dx + (z - s[2]) * dz) / len2, 0, 1) else 0
		best = math.min(best, math.sqrt((s[1] + dx * t - x) ^ 2 + (s[2] + dz * t - z) ^ 2))
	end
	return best
end

-- One stretch: pts[from] .. pts[to], in a frame at (ox, oy, oz) turned by yaw.
local function stretch(pts: Points, from: number, to: number, roads: { Points }, ox: number, oy: number, oz: number, yaw: number): { Piece }
	local out: { Piece } = {}
	local cy, sy = math.cos(yaw), math.sin(yaw)
	local others = near(roads, pts, ox, oz, RUN * 10 + 40)
	local closed = pts[1][1] == pts[#pts][1] and pts[1][2] == pts[#pts][2]
	-- The road's side at one of its points, square to the way through it: consecutive pieces of a
	-- line meet there, round the outside of a bend too (and where a loop closes).
	local function sideAt(i: number): (number, number)
		local e = if i > 1 then pts[i - 1] elseif closed then pts[#pts - 1] else pts[i]
		local f = if i < #pts then pts[i + 1] elseif closed then pts[2] else pts[i]
		local ex, ez = f[1] - e[1], f[2] - e[2]
		local len = math.sqrt(ex * ex + ez * ez)
		return ez / len, -ex / len
	end
	for k = from, to - 1 do
		local p, q = pts[k], pts[k + 1]
		if (q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2 < 0.25 then
			continue
		end
		local sx0, sz0 = sideAt(k)
		local sx1, sz1 = sideAt(k + 1)
		local function line(name: string, off: number, w: number, c: string, clear: number)
			local x0, z0 = p[1] + sx0 * off, p[2] + sz0 * off
			local x1, z1 = q[1] + sx1 * off, q[2] + sz1 * off
			local gx, gz = (x0 + x1) / 2, (z0 + z1) / 2
			-- (Where another road joins or crosses, its mouth stays open.)
			if distance(others, gx, gz) < clear then
				return
			end
			local run = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
			-- Each end lies on the ground as it is: where two roads join they ease into each other, off
			-- their own lines' heights. (Over the lake the road is the bridge's deck: on it, not down
			-- on the lake's bed.)
			local g0, g1 = Landscape.sample(x0, z0).h, Landscape.sample(x1, z1).h
			if g0 < p[3] - 1 then
				g0 = p[3]
			end
			if g1 < q[3] - 1 then
				g1 = q[3]
			end
			local g = (g0 + g1) / 2
			local wx, wz = gx - ox, gz - oz
			table.insert(out, {
				n = name,
				s = "Block",
				u = wx * cy - wz * sy,
				y = g + RoadPaint.UP - TALL / 2 - oy,
				v = wx * sy + wz * cy,
				w = w,
				h = TALL,
				d = run + 0.3, -- (a touch longer than its stretch, so the joins close)
				c = c,
				m = "SmoothPlastic",
				lod = "near",
				proud = RoadPaint.UP, -- (sunk nearly flush up close: client/Farmland, shared/FlatPaint)
				low = RoadPaint.LOW,
				ry = math.atan2(x1 - x0, z1 - z0) - yaw,
				rx = -math.atan2(g1 - g0, run),
			})
		end
		line("RoadEdgeLine", RoadPaint.EDGE, 0.7, WHITE, Landscape.ROAD_HALF + 3)
		line("RoadEdgeLine", -RoadPaint.EDGE, 0.7, WHITE, Landscape.ROAD_HALF + 3)
		if k % 2 == 0 then
			line("RoadCentreLine", 0, 0.6, YELLOW, Landscape.ROAD_HALF)
		end
	end
	return out
end

function RoadPaint.spots(): { { [string]: any } }
	local out = {}
	local roads = allRoads()
	for index = 1, RoadPaint.COUNT do
		local pts = Landscape.ROADS[index]
		-- (The roads in from the towns start under the ring road's kerb.)
		local i = if math.max(math.abs(pts[1][1]), math.abs(pts[1][2])) < Landscape.INNER then 3 else 1
		while i < #pts do
			local from, to = i, math.min(i + RUN, #pts)
			local a, b = pts[from], pts[to]
			local ox, oy, oz = (a[1] + b[1]) / 2, math.min(a[3], b[3]), (a[2] + b[2]) / 2
			local yaw = math.atan2(b[1] - a[1], b[2] - a[2])
			table.insert(out, {
				x = ox,
				y = oy + SINK,
				z = oz,
				yaw = yaw,
				kind = "roadpaint",
				make = function()
					return stretch(pts, from, to, roads, ox, oy, oz, yaw)
				end,
			})
			i = to
		end
	end
	return out
end

return RoadPaint
