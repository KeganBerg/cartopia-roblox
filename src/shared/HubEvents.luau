--!strict
-- Hub events: three things that happen in and round the hub at set times every hour, the same
-- in every server (the clock is UTC, so players can meet up):
--   :00  Car Meet      park your car in a bay round the Meet Lot's stage, walk round and vote
--                      for the best car; the most-voted car is Best in Show.
--   :20  Grand Prix    at the Cartopia Raceway (shared/Raceway) or the Hub Circuit
--                      (shared/HubCircuit): both grids open, tap the pill to pick one and go to
--                      its grid, or drive there; the first car stopped on a grid starts a short
--                      countdown, everyone on it starts together under the start lights, three
--                      laps. A new race as soon as one's over.
--   :40  Snowball Fight  on foot in the hub's square: throw snowballs (click, tap or F), a hit
--                      is a point. Snow forts go up on the lawn. Out of winter it's a Water
--                      Balloon Fight with the same rules.
-- Each winner gets a title over their head until the same event comes round again. Nothing here
-- pays money, gems or XP (ask Kegan before adding prizes).
--
-- server/HubEvents runs them (server/HubRace keeps the race), client/HubEvents shows the next
-- event, the throwing and the splats; client/Trials draws the race's rings, timer and result.
--
-- The layout and the timetable are plain numbers, so plain Luau can load this (the tests,
-- client/WorldLife keeping trees off the lot). Colours and parts are made only in the build
-- functions (Roblox only). Preview: tools/emulate/hub.luau (the event-* cameras).

local HubEvents = {}

-- ---------- The timetable ----------

export type Kind = { id: string, name: string, emoji: string, at: number, len: number, blurb: string }

-- at: minutes past each hour; len: minutes it runs.
HubEvents.LIST = {
	{ id = "meet", name = "Car Meet", emoji = "🚗", at = 0, len = 10, blurb = "Park in a bay at the Meet Lot, then vote for the best car!" },
	{ id = "race", name = "Grand Prix", emoji = "🏁", at = 20, len = 10, blurb = "3 laps at the Cartopia Raceway or the Hub Circuit. Tap to pick a track!" },
	{ id = "snow", name = "Snowball Fight", emoji = "❄️", at = 40, len = 8, blurb = "On foot in the Hub: click, tap or press F to throw!" },
} :: { Kind }
-- "Starting soon" shows this many seconds before.
HubEvents.SOON = 120

function HubEvents.get(id: string): Kind?
	for _, k in HubEvents.LIST do
		if k.id == id then
			return k
		end
	end
	return nil
end

-- The fight's name and what's thrown, by season (Catalog.SEASON): snowballs in winter.
function HubEvents.fight(season: string?): (string, string)
	if season == "winter" then
		return "Snowball Fight", "❄️"
	end
	return "Water Balloon Fight", "🎈"
end

export type State = {
	id: string?, -- the event running or starting soon
	phase: string?, -- "live" or "soon"
	from: number, -- when it starts (s, UTC)
	to: number, -- when it ends
	nextId: string, -- the next one to start after now
	nextAt: number,
}

-- One more event now, outside the timetable: the owner started it from the admin panel
-- (server/LiveEvents kind "hubevent", handed over by shared/HostEvents). It wins over the timetable
-- while it's on, and the timetable's own run of the same event sits out if they overlap.
local extra: { id: string, from: number, to: number }? = nil
function HubEvents.setExtra(id: string?, from: number?, to: number?)
	extra = if id and from and to and HubEvents.get(id) then { id = id, from = from, to = to } else nil
end

-- What's on at t (seconds, UTC): the event running, else the one starting within SOON, and the
-- next to start.
function HubEvents.state(t: number): State
	local hour = math.floor(t / 3600) * 3600
	local runs: { { id: string, from: number, to: number } } = {}
	for h = -1, 1 do
		for _, k in HubEvents.LIST do
			local from = hour + h * 3600 + k.at * 60
			local to = from + k.len * 60
			if not (extra and extra.id == k.id and from < extra.to and to > extra.from) then
				table.insert(runs, { id = k.id, from = from, to = to })
			end
		end
	end
	table.sort(runs, function(a, b)
		return a.from < b.from
	end)
	local out: State = { id = nil, phase = nil, from = 0, to = 0, nextId = "meet", nextAt = 0 }
	local found = false
	if extra and t >= extra.from and t < extra.to then
		out.id, out.phase, out.from, out.to = extra.id, "live", extra.from, extra.to
		found = true
	end
	for _, r in runs do
		if r.from > t and out.nextAt == 0 then
			out.nextId, out.nextAt = r.id, r.from
		end
		if not found and t >= r.from and t < r.to then
			out.id, out.phase, out.from, out.to = r.id, "live", r.from, r.to
			found = true
		end
	end
	if not found and out.nextAt - t <= HubEvents.SOON then
		local k = HubEvents.get(out.nextId) :: Kind
		out.id, out.phase, out.from, out.to = out.nextId, "soon", out.nextAt, out.nextAt + k.len * 60
	end
	return out
end

-- Seconds as "4:05".
function HubEvents.clock(s: number): string
	s = math.max(0, math.floor(s + 0.5))
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

-- When the event id next starts after t (s, UTC): this hour's start, else next hour's.
function HubEvents.nextStart(id: string, t: number): number
	local k = HubEvents.get(id)
	if not k then
		return 0
	end
	local from = math.floor(t / 3600) * 3600 + k.at * 60
	if from <= t then
		from += 3600
	end
	return from
end

-- A clock time as "2:20 PM" (hour 0-23, minute 0-59).
function HubEvents.ampm(hour: number, minute: number): string
	local h = hour % 12
	if h == 0 then
		h = 12
	end
	return string.format("%d:%02d %s", h, minute, if hour < 12 then "AM" else "PM")
end

-- t (s, UTC) as the player's own clock time, "2:20 PM". On a client Roblox's DateTime gives the
-- player's time zone; elsewhere (server, plain Luau) it falls back to UTC.
function HubEvents.localTime(t: number): string
	local DT = (DateTime :: any)
	if DT and DT.fromUnixTimestamp then
		local ok, parts = pcall(function()
			return DT.fromUnixTimestamp(math.floor(t)):ToLocalTime()
		end)
		if ok and type(parts) == "table" then
			return HubEvents.ampm(parts.Hour, parts.Minute)
		end
	end
	local s = math.floor(t) % 86400
	return HubEvents.ampm(s // 3600, (s // 60) % 60)
end

-- World signs that show an event's next start: tagged here, and client/HubEvents writes each
-- player's own clock time on them (the server can't know the player's time zone).
HubEvents.TIME_TAG = "HubEventTime"
-- The sign's text with the time in it ("NEXT AT 2:20 PM"), and before a client fills it in.
function HubEvents.signText(t: number): string
	return `NEXT AT {HubEvents.localTime(t)}`
end
HubEvents.SIGN_DEFAULT = "EVERY HOUR"

-- Rows of a score table ({ [userId] = score }) best first, ties by who got there first
-- (order: { [userId] = when }). Returns { { id, score, place } }.
function HubEvents.rank(scores: { [number]: number }, order: { [number]: number }?): { { id: number, score: number, place: number } }
	local rows = {}
	for id, s in scores do
		table.insert(rows, { id = id, score = s, place = 0 })
	end
	table.sort(rows, function(a, b)
		if a.score ~= b.score then
			return a.score > b.score
		end
		local oa, ob = order and order[a.id] or 0, order and order[b.id] or 0
		if oa ~= ob then
			return oa < ob
		end
		return a.id < b.id
	end)
	for i, r in rows do
		r.place = i
	end
	return rows
end

-- ---------- The Meet Lot ----------
-- A round paved lot in the meadow off the hub's +x, +z corner (the Hall of Fame's), reached by
-- a path from the square's corner. Ten bays face a round stage in its middle.

HubEvents.LOT = { x = 380, z = 380, r = 112, top = 0.1 }
HubEvents.LOT_BACK = 24 -- the furniture round its far side reaches this far past r
HubEvents.LOT_PATH = { w = 30 } -- the brick path along the diagonal, this wide
-- The hub square's +x, +z corner, where the path leaves it (the square reaches 160 each way,
-- server/World HUB).
HubEvents.HUB_CORNER = 160
-- The road in from the hub's +z spoke road (whose kerb is at x 22 to 25, server/World): along x
-- at z, from the spoke's edge to the lot's -x edge, two lanes half each side of its yellow line,
-- kerbs kerb wide. It climbs gently from the world road's top to the lot's.
HubEvents.SPUR = { z = 380, x0 = 22, x1 = 380 - 112, half = 10, kerb = 3 }
HubEvents.BAYS = 10
HubEvents.BAY_IN = 46 -- a bay's inner end (by the stage), from the lot's middle
HubEvents.BAY_OUT = 86 -- its outer end, where cars drive in
HubEvents.BAY_W = 24
HubEvents.STAGE_R = 26

local R2 = math.sqrt(0.5)

-- Bay i's middle (x, z) and the way into it (dx, dz: from its outer end toward the stage).
function HubEvents.bay(i: number): (number, number, number, number)
	local L = HubEvents.LOT
	-- Bay 1 faces the hub's corner, then round.
	local a = math.atan2(-1, -1) + (i - 1) * 2 * math.pi / HubEvents.BAYS + math.pi / HubEvents.BAYS
	local r = (HubEvents.BAY_IN + HubEvents.BAY_OUT) / 2
	local ox, oz = math.cos(a), math.sin(a)
	return L.x + ox * r, L.z + oz * r, -ox, -oz
end

-- Which bay (x, z) is in, or nil.
function HubEvents.bayAt(x: number, z: number): number?
	for i = 1, HubEvents.BAYS do
		local bx, bz, dx, dz = HubEvents.bay(i)
		local rx, rz = x - bx, z - bz
		local along = rx * dx + rz * dz
		local across = rx * -dz + rz * dx
		if math.abs(along) <= (HubEvents.BAY_OUT - HubEvents.BAY_IN) / 2 + 2 and math.abs(across) <= HubEvents.BAY_W / 2 then
			return i
		end
	end
	return nil
end

-- Whether (x, z) is on the lot or its path, or within margin studs of them.
function HubEvents.onLot(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	local L = HubEvents.LOT
	local dx, dz = x - L.x, z - L.z
	if dx * dx + dz * dz <= (L.r + m) ^ 2 then
		return true
	end
	-- The far side, away from the hub: the truck, the stand and the tent (shared/MeetLot.dress).
	if dx + dz > -30 and dx * dx + dz * dz <= (L.r + HubEvents.LOT_BACK + m) ^ 2 then
		return true
	end
	-- The road in from the spoke.
	local S = HubEvents.SPUR
	if x >= S.x0 - m and x <= S.x1 + m and math.abs(z - S.z) <= S.half + S.kerb + m then
		return true
	end
	-- Along the diagonal toward the hub (-1, -1)/sqrt2, and across it.
	local toward = -(dx + dz) * R2
	local across = (dx - dz) * R2
	return math.abs(across) <= HubEvents.LOT_PATH.w / 2 + m and toward >= 0 and toward <= HubEvents.pathFrom() + m
end

-- How far from the lot's middle the path reaches toward the hub: to the square's corner.
function HubEvents.pathFrom(): number
	local L = HubEvents.LOT
	return (L.x + L.z - 2 * HubEvents.HUB_CORNER) * R2
end

-- The meadow cut away under the road in (x0, x1, z0, z1 each), so it lies beside the meadow
-- rather than on it (server/World).
function HubEvents.holes(): { { number } }
	local S = HubEvents.SPUR
	local w = S.half + S.kerb
	return { { S.x0, S.x1, S.z - w, S.z + w } }
end

-- ---------- The Grand Prix ----------
-- Held at the Cartopia Raceway (shared/Raceway), downtown in Velora City: three laps
-- from a standing start on its grid, under its start lights. Tapping the event's pill (or GO on
-- the banner) while it's on puts your car on a free grid slot; the Hub's RACEWAY gate (where the
-- START arch stood, on its -z road) and the Race menu take you there any time.

local Raceway = (if (getfenv(1) :: any).game
	then require((game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Raceway"))
	else (require :: any)("./Raceway")) :: any
local HubCircuit = (if (getfenv(1) :: any).game
	then require((game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("HubCircuit"))
	else (require :: any)("./HubCircuit")) :: any

HubEvents.RACE = {
	id = "hubgp",
	name = "Grand Prix",
	blurb = "3 laps of the Cartopia Raceway. Everyone starts together!",
	loop = true,
	color = "#ff3b5c",
	race = true,
	raceway = true,
	laps = Raceway.LAPS,
	points = Raceway.checkpointsWorld(Raceway.LAPS),
	length = Raceway.LENGTH * Raceway.LAPS,
	radius = Raceway.RADIUS,
	run = 330, -- three laps in the slowest car, and some
	fastest = Raceway.FASTEST * 1.05,
}
-- The same race at the Hub Circuit (shared/HubCircuit), the Grand Prix's second track (Kegan,
-- 2026-12-18): both grids open each hour and players pick one. Same title for the winner.
HubEvents.RACE2 = {
	id = "hubgp2",
	name = "Grand Prix",
	blurb = "3 laps of the Hub Circuit. Everyone starts together!",
	loop = true,
	color = "#ff3b5c",
	race = true,
	circuit = "hub",
	laps = HubCircuit.LAPS,
	points = HubCircuit.checkpoints(HubCircuit.LAPS),
	length = HubCircuit.LENGTH * HubCircuit.LAPS,
	radius = HubCircuit.RADIUS,
	run = 400, -- three laps in the slowest car, and some
	fastest = HubCircuit.FASTEST * 1.05,
}
-- The two tracks a player picks between (client/GpPick), in the order shown: the route, whether
-- (x, z) is on its grid, how far (x, z) is from it, and the words on its card and banner.
HubEvents.VENUES = {
	{ key = "raceway", name = "Cartopia Raceway", where = "Downtown Velora", route = HubEvents.RACE, onGrid = Raceway.onGrid, gridDistance = Raceway.gridDistance, about = "3 laps of the Cartopia Raceway. The winner gets the Grand Prix Winner title!" },
	{ key = "hub", name = "Hub Circuit", where = "Next to the Hub", route = HubEvents.RACE2, onGrid = HubCircuit.onGrid, gridDistance = HubCircuit.gridDistance, about = "3 laps of the Hub Circuit. The winner gets the Grand Prix Winner title!" },
}
function HubEvents.venue(key: string?): any
	for _, v in HubEvents.VENUES do
		if v.key == key then
			return v
		end
	end
	return HubEvents.VENUES[1]
end
-- The venue whose grid (x, z) is nearest, and how far.
function HubEvents.nearestVenue(x: number, z: number): (any, number)
	local best, bestD = HubEvents.VENUES[1], math.huge
	for _, v in HubEvents.VENUES do
		local d = v.gridDistance(x, z)
		if d < bestD then
			best, bestD = v, d
		end
	end
	return best, bestD
end
-- A venue's heat in the HubEvent info (heats.<key>; the raceway's is also info.heat).
function HubEvents.heatOf(i: any, key: string): any
	if type(i) ~= "table" then
		return nil
	end
	if type(i.heats) == "table" and type(i.heats[key]) == "table" then
		return i.heats[key]
	end
	return if key == "raceway" and type(i.heat) == "table" then i.heat else nil
end

-- The Hub's RACEWAY gate over its -z road: drive through and you're at the raceway.
HubEvents.ARCH = { x = 0, z = -322 }
HubEvents.GATE_SPAN = 72 -- between its towers
-- (No fixed heats: the grid waits for a car, the first one on it starts a countdown, and the
-- grid opens again as soon as a race is over. server/HubRace.)

function HubEvents.onGrid(x: number, z: number): boolean
	return Raceway.onGrid(x, z)
end
function HubEvents.onGrid2(x: number, z: number): boolean
	return HubCircuit.onGrid(x, z)
end

-- Whether (x, z) is by the Hub's RACEWAY gate (client/WorldLife keeps its lamps off it).
function HubEvents.nearArch(x: number, z: number): boolean
	return math.abs(x - HubEvents.ARCH.x) < 50 and math.abs(z - HubEvents.ARCH.z) < 24
end

-- Whether a car at (x, z) is driving through the gate's portal (server/Raceway warps it).
function HubEvents.inGate(x: number, z: number): boolean
	return math.abs(x - HubEvents.ARCH.x) < HubEvents.GATE_SPAN / 2 - 4 and math.abs(z - HubEvents.ARCH.z) < 7
end

-- The Grand Prix banner (client/HubEvents) for a player this close to the grid.
HubEvents.NEAR = 420 -- studs from the grid, in a car
HubEvents.NEAR_FOOT = 150 -- on foot: at the grid, not at the Track Lab or on the arena's street

-- Its words for a player at (x, z) given the HubEvent info, or nil to hide it: what to do, then
-- where the race goes and what the winner gets.
HubEvents.RACE_WHERE = "3 laps of the Cartopia Raceway. The winner gets the Grand Prix Winner title!"
function HubEvents.raceHint(i: any, x: number, z: number, driving: boolean, racing: boolean, t: number): (string?, string?)
	if racing or type(i) ~= "table" or i.id ~= "race" or i.phase ~= "live" then
		return nil, nil
	end
	-- (The grid they're by: the raceway's or the Hub Circuit's.)
	local v, d = HubEvents.nearestVenue(x, z)
	local heat = HubEvents.heatOf(i, v.key)
	if d > (if driving then HubEvents.NEAR else HubEvents.NEAR_FOOT) or type(heat) ~= "table" then
		return nil, nil
	end
	local where = v.about
	local goAt = heat.goAt
	if type(goAt) == "number" and goAt <= t then
		return "🏁 Race on! The next one starts right after", where
	end
	if heat.open == false then
		return nil, nil
	end
	local how = if driving then "Stop on the grid to join!" else "Call your car and stop on the grid!"
	if type(goAt) == "number" then
		return `🏁 GO in {math.ceil(goAt - t)}! {how}`, where
	end
	return if driving then "🏁 Stop on the grid to start a race!" else "🏁 Call your car and stop on the grid!", where
end

-- ---------- The snowball fight ----------

HubEvents.ARENA = 146 -- the hub's square (half its side, less the border): |x| and |z| under this
HubEvents.THROW = { speed = 120, lift = 14, gravity = 70, life = 2.5, every = 0.45 }
-- Snow forts on the lawn, between its paths and the flower beds: (angle in degrees, radius).
HubEvents.FORTS = { { 22.5, 64 }, { 67.5, 64 }, { 112.5, 64 }, { 157.5, 64 }, { 202.5, 64 }, { 247.5, 64 }, { 292.5, 64 }, { 337.5, 64 } }

function HubEvents.inArena(x: number, z: number): boolean
	return math.abs(x) < HubEvents.ARENA and math.abs(z) < HubEvents.ARENA
end

-- Where a ball thrown from p0 with velocity v is t seconds later ({ x, y, z } tables).
function HubEvents.ballAt(p0: { number }, v: { number }, t: number): (number, number, number)
	local g = HubEvents.THROW.gravity
	return p0[1] + v[1] * t, p0[2] + v[2] * t - 0.5 * g * t * t, p0[3] + v[3] * t
end

-- The velocity for a throw along (dx, dy, dz) (any length): THROW.speed along it, plus a lift.
function HubEvents.throwVelocity(dx: number, dy: number, dz: number): (number, number, number)
	local m = math.sqrt(dx * dx + dy * dy + dz * dz)
	if m < 1e-6 or m ~= m then
		return 0, HubEvents.THROW.lift, 0
	end
	local s = HubEvents.THROW.speed / m
	-- Don't throw straight up or down.
	local y = math.clamp(dy * s, -40, 60)
	return dx * s, y + HubEvents.THROW.lift, dz * s
end

-- ---------- Roblox only: the parts ----------

local INK = "#14213d"

local function newPart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: string, opts: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(color)
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if opts then
		for k, v in opts do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

-- Words on a part's Back (+Z) face (the face the previews draw).
local function words(p: BasePart, text: string, color: string, pps: number?): TextLabel
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Back
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pps or 20
	g.LightInfluence = 0
	g.MaxDistance = 900
	g.Parent = p
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.Size = UDim2.fromScale(0.94, 0.84)
	t.Position = UDim2.fromScale(0.03, 0.08)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.Font = Enum.Font.LuckiestGuy
	t.TextColor3 = Color3.fromHex(color)
	t.TextStrokeColor3 = Color3.fromHex(INK)
	t.TextStrokeTransparency = 0
	local SignText = require(script.Parent:WaitForChild("SignText")) :: any
	SignText.mark(t, "LuckiestGuy")
	t.Parent = g
	return t
end

-- Mark a sign's TextLabel as showing event id's next start (client/HubEvents fills it in).
local function timeSign(label: Instance?, id: string)
	if label then
		label:SetAttribute("EventId", id)
		pcall(function()
			game:GetService("CollectionService"):AddTag(label, HubEvents.TIME_TAG)
		end)
	end
end

local function cyl(parent: Instance, name: string, d: number, h: number, at: Vector3, color: string, opts: { [string]: any }?): Part
	local p = newPart(parent, name, Vector3.new(h, d, d), CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2), color, opts)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- A flat right-angled triangle of ground with its top at `top`: corner a is the right angle, b and
-- c the other two (only their x and z count). A WedgePart turned on its side.
local function flatWedge(parent: Instance, name: string, a: Vector3, b: Vector3, c: Vector3, top: number, color: string, material: Enum.Material)
	a, b, c = Vector3.new(a.X, 0, a.Z), Vector3.new(b.X, 0, b.Z), Vector3.new(c.X, 0, c.Z)
	local y, z = (b - a).Unit, -(c - a).Unit
	if y:Cross(z).Y < 0 then
		b, c = c, b
		y, z = (b - a).Unit, -(c - a).Unit
	end
	local h = 1
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Anchored = true
	w.CanTouch = false
	w.CastShadow = false
	w.Size = Vector3.new(h, (b - a).Magnitude, (c - a).Magnitude)
	w.CFrame = CFrame.fromMatrix(a + (b - a) / 2 + (c - a) / 2 + Vector3.new(0, top - h / 2, 0), y:Cross(z), y, z)
	w.Color = Color3.fromHex(color)
	w.Material = material
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Parent = parent
	return w
end

-- (The lot's furniture is made of the same parts: shared/MeetLot.)
local LOT_KIT = { part = newPart, cyl = cyl, words = words }
local function lotFurniture(): any
	return require((game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MeetLot"))
end

-- A CAR MEET gate across a way in: at `at` on the ground, facing out along `out`, its posts
-- `span` apart.
local function gate(m: Instance, at: Vector3, out: Vector3, span: number)
	local L = HubEvents.LOT
	local M = Enum.Material
	local MeetLot = lotFurniture()
	local gface = CFrame.lookAt(at + Vector3.new(0, L.top, 0), at + Vector3.new(0, L.top, 0) + out)
	for _, s in { -1, 1 } do
		MeetLot.gatePost(LOT_KIT, m, gface * CFrame.new(s * span / 2, 0, 0), 26)
	end
	local beamAt = gface * CFrame.new(0, 22, 0) * CFrame.Angles(0, math.pi, 0)
	for _, back in { 0, math.pi } do
		words(newPart(m, "GateBeam", Vector3.new(span - 3.6, 6.4, 1), beamAt * CFrame.Angles(0, back, 0) * CFrame.new(0, 0, 0.5), "#e53950"), "CAR MEET", "#ffffff", 16)
	end
	MeetLot.marquee(LOT_KIT, m, beamAt, span - 3.6, 6.4)
end

-- The Meet Lot: round paving, ten bays split by glowing kerbs, a post at each bay's head (its
-- name and votes, and the vote prompt: server/HubEvents), a round stage with a turntable and a
-- tall CAR MEET sign, and a gate where the path comes in.
function HubEvents.buildLot(parent: Instance, season: string?): Model
	local L = HubEvents.LOT
	local M = Enum.Material
	local winter = season == "winter"
	local m = Instance.new("Model")
	m.Name = "MeetLot"
	local MeetLot = lotFurniture()
	local centre = Vector3.new(L.x, 0, L.z)
	local toHub = Vector3.new(-1, 0, -1).Unit

	-- The paving, a darker ring at its edge (laid beside it at the same top), and the path.
	cyl(m, "Lot", (L.r - 6) * 2, 1, centre + Vector3.new(0, L.top - 0.5, 0), "#4a4f5c", { Material = M.Asphalt })
	for k = 0, 35 do
		local a = k * math.pi / 18
		local at = centre + Vector3.new(math.cos(a), 0, math.sin(a)) * (L.r - 3) + Vector3.new(0, L.top - 0.5, 0)
		newPart(m, "Edge", Vector3.new(6, 1, 2 * math.pi * L.r / 36 + 1.5), CFrame.lookAt(at, Vector3.new(L.x, at.Y, L.z)) * CFrame.Angles(0, math.pi / 2, 0), if k % 2 == 0 then "#ffc531" else "#2b3238", { Material = M.Concrete })
	end
	-- The brick path to the hub (the hub's border brick), laid beside everything at the lot's top:
	-- from the corner of the lot's edge ring (36 blocks, so a corner lies on the diagonal) out to
	-- the hub square's corner, with a wedge each side at both ends to meet the ring's slanted
	-- blocks and the square's two edges (a small step down onto it). On the meadow, a stud under.
	local BRICK = "#d2c3a3"
	local w2 = HubEvents.LOT_PATH.w / 2
	local side = Vector3.new(1, 0, -1).Unit
	local tIn = L.r / math.cos(math.rad(5))
	local tOut = HubEvents.pathFrom()
	local function onPath(t: number, a: number): Vector3
		return centre + toHub * t + side * a
	end
	local pathLen = tOut - tIn
	local pathMid = onPath((tIn + tOut) / 2, 0) + Vector3.new(0, L.top - 0.5, 0)
	newPart(m, "Path", Vector3.new(HubEvents.LOT_PATH.w, 1, pathLen), CFrame.lookAt(pathMid, pathMid + toHub), BRICK, { Material = M.Brick })
	local tEdge = (L.r - w2 * math.sin(math.rad(5))) / math.cos(math.rad(5))
	for _, s in { -1, 1 } do
		flatWedge(m, "PathEnd", onPath(tIn, s * w2), onPath(tIn, 0), onPath(tEdge, s * w2), L.top, BRICK, M.Brick)
		flatWedge(m, "PathEnd", onPath(tOut, s * w2), onPath(tOut, 0), onPath(tOut + w2, s * w2), L.top, BRICK, M.Brick)
	end

	-- Bays: kerbs between them (raised, not painted, so nothing lies flat on the paving), a stop
	-- block at the head and a post with the bay's number.
	local function along(a: number, r: number, y: number): Vector3
		return centre + Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
	end
	local base = math.atan2(-1, -1)
	for i = 1, HubEvents.BAYS do
		local a0 = base + (i - 1) * 2 * math.pi / HubEvents.BAYS
		local mid = (HubEvents.BAY_IN + HubEvents.BAY_OUT) / 2
		local kerbAt = along(a0, mid, L.top)
		local out = Vector3.new(math.cos(a0), 0, math.sin(a0))
		MeetLot.kerb(LOT_KIT, m, CFrame.lookAt(kerbAt, kerbAt - out), HubEvents.BAY_OUT - HubEvents.BAY_IN, if i % 2 == 0 then "#ff3b8d" else "#2fd4ff")
		local bx, bz = HubEvents.bay(i)
		local head = Vector3.new(bx, 0, bz) + (centre - Vector3.new(bx, 0, bz)).Unit * ((HubEvents.BAY_OUT - HubEvents.BAY_IN) / 2 + 2)
		local face = CFrame.lookAt(head + Vector3.new(0, L.top, 0), Vector3.new(bx, L.top, bz))
		MeetLot.bay(LOT_KIT, m, i, face, HubEvents.BAY_OUT - HubEvents.BAY_IN, HubEvents.BAY_W)
	end

	-- The stage: a raised drum with a gold rim, a turntable, and the sign pylon behind.
	local stageTop = L.top + 3
	cyl(m, "Stage", HubEvents.STAGE_R * 2, 3, centre + Vector3.new(0, L.top + 1.5, 0), "#1c3f94", { Material = M.Metal, CastShadow = true })
	cyl(m, "StageRim", HubEvents.STAGE_R * 2 + 1.2, 0.8, centre + Vector3.new(0, stageTop - 0.2, 0), "#ffc531", { Material = M.Metal })
	cyl(m, "StageGlow", HubEvents.STAGE_R * 2 + 0.5, 0.35, centre + Vector3.new(0, L.top + 0.9, 0), "#2fd4ff", { Material = M.Neon, CanCollide = false })
	for k = 0, 31 do
		local a = k * math.pi / 16
		local bulb = newPart(m, "Bulb", Vector3.new(1, 1, 1), CFrame.new(centre + Vector3.new(math.cos(a) * (HubEvents.STAGE_R + 0.6), stageTop - 1.2, math.sin(a) * (HubEvents.STAGE_R + 0.6))), "#fff3c4", { Material = M.Neon, CanCollide = false })
		bulb.Shape = Enum.PartType.Ball
	end
	cyl(m, "Turntable", HubEvents.STAGE_R * 2 - 12, 0.6, centre + Vector3.new(0, stageTop + 0.5, 0), if winter then "#e9f0f4" else "#f6ecd6", { Material = M.Marble })
	local away = -toHub
	local pylonAt = centre + away * (HubEvents.STAGE_R - 6)
	local face = CFrame.lookAt(pylonAt + Vector3.new(0, stageTop, 0), Vector3.new(L.x, stageTop, L.z) + toHub * 200)
	-- Two pylons behind the sign (away from the hub), gold caps with a glowing ball.
	for _, sx in { -18, 18 } do
		newPart(m, "Pylon", Vector3.new(6, 48, 6), face * CFrame.new(sx, 24, 3), "#1c3f94", { Material = M.Metal, CastShadow = true })
		newPart(m, "PylonBand", Vector3.new(6.6, 2, 6.6), face * CFrame.new(sx, 12, 3), "#ffc531", { Material = M.Metal })
		newPart(m, "PylonCap", Vector3.new(7.4, 2, 7.4), face * CFrame.new(sx, 49, 3), "#ffc531", { Material = M.Metal })
		local orb = newPart(m, "PylonOrb", Vector3.new(4, 4, 4), face * CFrame.new(sx, 52, 3), "#ffd98a", { Material = M.Neon, CanCollide = false })
		orb.Shape = Enum.PartType.Ball
	end
	local board = newPart(m, "MeetSign", Vector3.new(46, 14, 1.5), face * CFrame.new(0, 38, 0) * CFrame.Angles(0, math.pi, 0), "#e53950", { Material = M.SmoothPlastic })
	words(board, "CAR MEET", "#ffffff", 16)
	-- The same sign from behind, for whoever comes in off the ring road.
	words(newPart(m, "MeetSignBack", Vector3.new(29, 13, 0.5), face * CFrame.new(0, 38, 1), "#e53950", { Material = M.SmoothPlastic }), "CAR MEET", "#ffffff", 16)
	newPart(m, "SignTrim", Vector3.new(48, 1.4, 2), face * CFrame.new(0, 45.6, 0), "#ffd98a", { Material = M.Neon })
	newPart(m, "SignTrim", Vector3.new(48, 1.4, 2), face * CFrame.new(0, 30.4, 0), "#ffd98a", { Material = M.Neon })
	local sub = newPart(m, "MeetTimes", Vector3.new(40, 5, 1), face * CFrame.new(0, 26, 0) * CFrame.Angles(0, math.pi, 0), "#14213d")
	timeSign(words(sub, HubEvents.SIGN_DEFAULT, "#ffd23f", 16), "meet")
	-- The BEST IN SHOW plinth, in front of the trophy (its name: server/HubEvents).
	local plinth = newPart(m, "BestPlinth", Vector3.new(24, 3.4, 4), face * CFrame.new(0, 1.9, -34) * CFrame.Angles(0, math.pi, 0), INK, { Material = M.Metal })
	words(plinth, "BEST IN SHOW", "#ffd23f", 16)
	newPart(m, "PlinthTrim", Vector3.new(24.8, 0.6, 4.8), face * CFrame.new(0, 3.8, -34), "#ffc531", { Material = M.Metal })
	-- A giant gold trophy in the middle of the turntable.
	local cup = centre + Vector3.new(0, stageTop + 0.8, 0)
	MeetLot.trophy(LOT_KIT, m, CFrame.lookAt(cup, cup + toHub))

	-- A gate where the path meets the lot, and one over the road in.
	gate(m, centre + toHub * (L.r + 4), toHub, HubEvents.LOT_PATH.w + 8)
	local S = HubEvents.SPUR
	gate(m, Vector3.new(S.x1 - 4, 0, S.z), Vector3.new(-1, 0, 0), (S.half + S.kerb + 3) * 2)

	-- The burger truck, the pit crew's tent, the stand and the rest round the far side.
	MeetLot.dress(LOT_KIT, m, centre + Vector3.new(0, L.top, 0), L.r, toHub, winter)

	-- Lamps round the edge, string-light colours.
	local bulbs = { "#ffd98a", "#ff7aa8", "#7fd8ff", "#b8ff7a" }
	local tops: { Vector3 } = {}
	for k = 0, 7 do
		local a = base + (k + 0.5) * math.pi / 4
		local at = along(a, L.r - 10, L.top)
		if (Vector3.new(at.X, 0, at.Z) - (centre + toHub * L.r)).Magnitude > 30 then
			local b = MeetLot.lamp(LOT_KIT, m, CFrame.lookAt(at, Vector3.new(L.x, at.Y, L.z)), bulbs[k % 4 + 1])
			local l = Instance.new("PointLight")
			l.Range = 30
			l.Brightness = 1.2
			l.Color = b.Color
			l.Parent = b
			table.insert(tops, at + Vector3.new(0, 22.6, 0))
		end
	end
	-- String lights from lamp to lamp round the edge, sagging, bulbs along them; none over
	-- the way in. (They ran up to the trophy's star, across the CAR MEET sign and its times.)
	for k, a in tops do
		local b = tops[k % #tops + 1]
		local mid = (a + b) / 2 - centre
		if (Vector3.new(mid.X, 0, mid.Z).Unit - toHub).Magnitude < 0.5 then
			continue
		end
		local n = 6
		local prev = a
		for i = 1, n do
			local f = i / n
			local pt = a:Lerp(b, f) - Vector3.new(0, math.sin(f * math.pi) * 5, 0)
			newPart(m, "Wire", Vector3.new(0.25, 0.25, (pt - prev).Magnitude), CFrame.lookAt((pt + prev) / 2, pt), "#2b3238", { CanCollide = false, CanQuery = false })
			if i < n then
				local bulb = newPart(m, "Bulb", Vector3.new(1.1, 1.1, 1.1), CFrame.new(pt - Vector3.new(0, 0.6, 0)), bulbs[(k + i) % 4 + 1], { Material = M.Neon, CanCollide = false, CanQuery = false })
				bulb.Shape = Enum.PartType.Ball
			end
			prev = pt
		end
	end
	m.Parent = parent
	return m
end

-- The Hub's RACEWAY gate over its -z road (where the START arch stood): two chequered towers, a
-- red beam with the raceway's name, and a glowing portal between them. Drive through it and
-- you're at the raceway (server/Raceway); the sign says when the next Grand Prix is.
function HubEvents.buildGate(parent: Instance, roadTop: number): Model
	local M = Enum.Material
	local m = Instance.new("Model")
	m.Name = "RacewayGate"
	local A = HubEvents.ARCH
	-- Facing the way out of the hub (-z): unturned, so its Back faces the hub (and the emulator,
	-- whose lookAt toward exactly -z turns round, draws it the same).
	local face = CFrame.new(A.x, roadTop, A.z)
	local span, high = HubEvents.GATE_SPAN, 40
	local function p(name: string, size: Vector3, cf: CFrame, color: string, opts: { [string]: any }?): Part
		local q = newPart(m, name, size, cf, color, opts)
		q.CanCollide = false
		q.CanQuery = false
		return q
	end
	for _, s in { -1, 1 } do
		p("Foot", Vector3.new(10, 3, 10), face * CFrame.new(s * span / 2, 1.5, 0), INK, { Material = M.Metal })
		for k = 0, 8 do
			for c = 0, 1 do
				local white = (k + c) % 2 == 0
				p("Check", Vector3.new(3.5, 4, 7), face * CFrame.new(s * span / 2 + (c - 0.5) * 3.5, 3 + 2 + k * 4, 0), if white then "#ffffff" else "#14213d")
			end
		end
		p("TowerCap", Vector3.new(9, 3, 9), face * CFrame.new(s * span / 2, high + 1.5, 0), "#ff3b5c", { Material = M.Metal })
		p("FlagPole", Vector3.new(0.8, 14, 0.8), face * CFrame.new(s * span / 2, high + 8, 0), "#2b3238", { Material = M.Metal })
		p("Flag", Vector3.new(0.6, 8, 12), face * CFrame.new(s * span / 2, high + 10, 6), "#ffc531", { Material = M.Fabric })
	end
	-- The beam: the raceway's name on the hub's side, where it goes on the far side.
	local beam = p("Beam", Vector3.new(span + 10, 12, 4), face * CFrame.new(0, high - 4, 0), "#ff3b5c")
	words(beam, "🏁 TO THE RACEWAY", "#ffffff", 12)
	local back = p("BeamBack", Vector3.new(span + 10, 12, 0.2), face * CFrame.new(0, high - 4, -2.2) * CFrame.Angles(0, math.pi, 0), "#ff3b5c")
	words(back, "CARTOPIA RACEWAY", "#ffffff", 12)
	p("Glow", Vector3.new(span + 10, 1.2, 4.4), face * CFrame.new(0, high - 10.6, 0), "#ffd98a", { Material = M.Neon })
	-- The portal: a sheet of glowing light between the towers, under the beam.
	local portal = p("Portal", Vector3.new(span - 10, high - 14, 0.6), face * CFrame.new(0, (high - 14) / 2 + 0.5, 0), "#40c4ff", { Material = M.Neon, Transparency = 0.55 })
	local light = Instance.new("PointLight")
	light.Color = Color3.fromHex("#80d8ff")
	light.Range = 40
	light.Brightness = 2
	light.Parent = portal
	-- A sign over it, seen from the hub: where it goes, and when the next Grand Prix is.
	local sign = Instance.new("BillboardGui")
	sign.Name = "Sign"
	sign.Size = UDim2.fromOffset(300, 74)
	sign.StudsOffsetWorldSpace = Vector3.new(0, 26, 0)
	sign.MaxDistance = 900
	sign.LightInfluence = 0
	sign.Adornee = beam
	local function line(text: string, size: number, color: string, y: number): TextLabel
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, 0, 0, size + 8)
		t.Position = UDim2.fromOffset(0, y)
		t.Text = text
		t.TextSize = size
		t.Font = Enum.Font.LuckiestGuy
		t.TextColor3 = Color3.fromHex(color)
		t.TextStrokeColor3 = Color3.fromHex(INK)
		t.TextStrokeTransparency = 0
		local SignText = require(script.Parent:WaitForChild("SignText")) :: any
		SignText.mark(t, "LuckiestGuy")
		t.Parent = sign
		return t
	end
	line("🏁 DRIVE IN: RACEWAY", 28, "#ff3b5c", 0)
	timeSign(line(HubEvents.SIGN_DEFAULT, 18, "#ffffff", 40), "race")
	sign.Parent = beam
	m.Parent = parent
	return m
end

-- Snow forts on the hub's lawn for the fight (server/HubEvents puts them up and takes them down):
-- chunky walls with battlements, a pile of snowballs behind. Water balloon season: hay bales.
function HubEvents.buildForts(parent: Instance, lawnTop: number, season: string?): Model
	local M = Enum.Material
	local winter = season == "winter"
	local m = Instance.new("Model")
	m.Name = "Forts"
	for _, f in HubEvents.FORTS do
		local a = math.rad(f[1])
		local at = Vector3.new(math.cos(a) * f[2], lawnTop, math.sin(a) * f[2])
		local face = CFrame.lookAt(at, Vector3.new(0, lawnTop, 0))
		local col = if winter then "#f4f8fb" else "#e2b84a"
		local mat = if winter then M.Snow else M.Fabric
		-- The solid middle, a little inside the blocks laid over it, so the joints between them read as
		-- grooves in the packed snow (or the gaps between bales).
		local core = if winter then "#b9cbd9" else "#a87f2c"
		newPart(m, "Wall", Vector3.new(21.4, 5.8, 3.4), face * CFrame.new(0, 2.9, 0), core, { Material = mat, CastShadow = true })
		for _, sd in { -1, 1 } do
			newPart(m, "Side", Vector3.new(3.4, 1.8, 6.6), face * CFrame.new(sd * 11, 0.9, 5.4), core, { Material = mat })
		end
		local shades = if winter then { "#f7fafc", "#e9f0f5", "#f1f6f9", "#dfe9f0" } else { "#e6bd52", "#d9ab3f", "#e2b84a", "#cf9f38" }
		local n = 0
		-- One block: `along` studs of wall with its middle at (x, y, z) from the fort's, `turn`ed 90 on a side.
		local function block(x: number, y: number, z: number, long: number, tall: number, deep: number, side: boolean?)
			n += 1
			-- (The sides' are solid themselves, as they step down. No two are quite level or as deep as each other, as snow packed by hand.)
			local off = ((n * 37) % 11 / 11 - 0.5) * 0.28
			local cf = face * CFrame.new(x, y, z) * CFrame.Angles(0, if side then math.pi / 2 else 0, 0)
			newPart(m, "Block", Vector3.new(long - 0.18, tall - 0.14, deep + off), cf, shades[(n * 5) % #shades + 1], { Material = mat, CanCollide = side == true })
			if not winter then
				for _, d in { -0.28, 0.28 } do
					newPart(m, "Twine", Vector3.new(0.12, tall - 0.08, deep + off + 0.06), cf * CFrame.new(d * long, 0, 0), "#8a5a2b", { CanCollide = false })
				end
			end
		end
		for row = 0, 2 do
			-- Courses laid like bricks: every other one starts with a half block.
			local x, half = -11, row % 2 == 1
			while x < 10.9 do
				local long = if half then 2.2 else math.min(4.4, 11 - x)
				half = false
				block(x + long / 2, 1 + row * 2, 0, long, 2, 4)
				x += long
			end
			for _, sd in { -1, 1 } do
				if row < 2 or winter then
					local back = 9 - row * 1.6 -- the sides step down to the back
					local z = 2.1
					while z < back - 0.4 do
						local long = math.min(if row % 2 == 1 then 2.6 else 3.6, back - z)
						block(sd * 11, 1 + row * 2, z + long / 2, long, 2, 4, true)
						z += long
					end
				end
			end
		end
		for c = -2, 2 do
			if c ~= 0 then
				newPart(m, "Battlement", Vector3.new(3.4, 1.9, 4), face * CFrame.new(c * 4.6, 6.95, 0), shades[c % 2 + 1], { Material = mat })
				-- A rounded cap of fresh snow on each (a bale laid across it in summer).
				local cap = newPart(m, "Cap", Vector3.new(4.3, 3.1, 3.1), face * CFrame.new(c * 4.6, 7.5, 0) * CFrame.Angles(0, math.pi / 2, 0), shades[1], { Material = mat, CanCollide = false })
				cap.Shape = Enum.PartType.Cylinder
			end
		end
		if winter then
			-- Drifts blown up against the foot of the wall: low, long mounds (a Ball is always round, so a
			-- block with a sphere's mesh).
			for _, d in { { -7.5, -2.3, 6 }, { 1.5, -2.5, 8 }, { 8.6, -2.2, 5 }, { -13, 5, 5 }, { 13, 4, 5 } } do
				local drift = newPart(m, "Drift", Vector3.new(d[3] * 1.3, 2.6, 4), face * CFrame.new(d[1], 0, d[2]) * CFrame.Angles(0, if math.abs(d[1]) > 12 then math.pi / 2 else 0, 0), "#f7fafc", { Material = mat, CanCollide = false })
				local round = Instance.new("SpecialMesh")
				round.MeshType = Enum.MeshType.Sphere
				round.Parent = drift
			end
		end
		-- A flag on its pole: a ball on top and a swallow-tailed pennant with a stripe.
		local red, trim = if winter then "#e53950" else "#2f6fe4", "#ffffff"
		newPart(m, "FlagPole", Vector3.new(0.4, 8.4, 0.4), face * CFrame.new(-11, 9.2, 4.5), "#7a4b2c")
		local knob = newPart(m, "Knob", Vector3.new(0.9, 0.9, 0.9), face * CFrame.new(-11, 13.7, 4.5), "#ffd54f", { Material = M.Metal, CanCollide = false })
		knob.Shape = Enum.PartType.Ball
		newPart(m, "Flag", Vector3.new(0.16, 2.6, 3.4), face * CFrame.new(-11, 11.9, 6.4), red, { Material = M.Fabric, CanCollide = false })
		newPart(m, "Flag", Vector3.new(0.2, 0.6, 3.4), face * CFrame.new(-11, 11.9, 6.4), trim, { Material = M.Fabric, CanCollide = false })
		for _, up in { -1, 1 } do
			newPart(m, "Flag", Vector3.new(0.16, 0.9, 1.5), face * CFrame.new(-11, 11.9 + up * 0.85, 8.7), red, { Material = M.Fabric, CanCollide = false })
		end
		-- The ammunition: snowballs (water balloons) piled up in a pyramid on a plank pallet.
		local balls = if winter then { "#ffffff", "#f1f6f9" } else { "#4fc3f7", "#ff7043", "#ffd54f", "#81c784" }
		for k = -1, 1 do
			newPart(m, "Plank", Vector3.new(6.6, 0.3, 1.5), face * CFrame.new(0, 0.35, 5.2 + k * 1.75), "#9c6b3f", { Material = M.WoodPlanks, CanCollide = false })
		end
		for _, x in { -2.6, 2.6 } do
			newPart(m, "Skid", Vector3.new(0.5, 0.25, 5), face * CFrame.new(x, 0.12, 5.2), "#7a4b2c", { Material = M.Wood, CanCollide = false })
		end
		for layer = 0, 2 do
			for i = 0, 2 - layer do
				for j = 0, 2 - layer do
					local b = newPart(m, "Ammo", Vector3.new(1.6, 1.6, 1.6), face * CFrame.new((i - (2 - layer) / 2) * 1.62, 1.25 + layer * 1.14, 5.2 + (j - (2 - layer) / 2) * 1.62), balls[(i + j * 2 + layer) % #balls + 1], { Material = if winter then M.Snow else M.SmoothPlastic, CanCollide = false })
					b.Shape = Enum.PartType.Ball
				end
			end
		end
	end
	m.Parent = parent
	return m
end

return HubEvents
