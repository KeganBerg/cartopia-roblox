--!strict
-- The Midnight Run: the Hollow Peak Tunnel's secret (shared/SideQuests "midnight"). Kegan's "real
-- challenge" pick (2026-12-21): before, the tunnel had nothing to do and no prize. Now an old
-- night-racing crew's timing board stands dark by the road short of the west portal, its three
-- fuses gone: one in a fuse box by the tunnel's first SOS cabinet, one in the crew's broken-down
-- timing truck on the city side of the peak, one in a fallen lamp post past the east end. With
-- all three back in, the board lights up and the run is on: start under the gantry at the ring
-- road's end, through the gate at the tunnel's mouth inside GATE_PAR seconds, then the finish arch
-- at the Farm Loop end inside FINISH_PAR more (SideQuests' timed steps: the server keeps the clock).
--
-- The pars need a quick car driven well: boosting the whole way on a clean line, a PI 60 car
-- makes each leg by about half a second and a PI 75 one by a second or so; the starter cars
-- can't (tests/midnightrun checks it with CarFeel).
--
-- Plain arithmetic: spots along the Old Meridian Road (shared/OldRoad.roadAt, off its middle: +
-- right going along, from the ring road to the Farm Loop) and the things standing at them as
-- shared/QuestProps groups' pieces (u across, y up, v ahead; a piece's lettered front is its -v
-- side).

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Landscape = shared("Landscape")
local OldRoad = shared("OldRoad")

local MidnightRun = {}

export type Piece = { [string]: any }
-- A spot: where its step is (x, y the ground or the road there, z), and the frame its things stand
-- in (yaw: shared/QuestProps' group yaw).
export type Spot = { x: number, y: number, z: number, yaw: number }

MidnightRun.GATE_PAR = 9 -- seconds from the start gantry to the tunnel gate
MidnightRun.FINISH_PAR = 14 -- ... and from the gate to the finish arch
MidnightRun.REACH = 32 -- the gate and the finish count from this far (a car flat out goes 30 a check)
MidnightRun.CREW = "Mack" -- the crew's timekeeper, whose notes lead to the fuses

-- Along the road (studs from the ring road's end).
local S_START = 70
local S_TRUCK = 520
local S_BOARD = 870
local S_LAMP = 1999
local SOS_S = Landscape.TUNNEL.len / 3 -- the first SOS cabinet, in the tunnel's own frame
local function gateS(): number
	local sW = OldRoad.portalsAlong()
	return sW - 45
end
local function finishS(): number
	return OldRoad.length() - 80
end

local HALF_PI = math.pi / 2

-- The point s along the road, off its middle (right +), on the ground there (or the road's top
-- when on = true), and the road's way.
local function along(s: number, off: number, on: boolean?): (number, number, number, number, number)
	local r = OldRoad.roadAt(s)
	local dx, dz = r[4], r[5]
	local x, z = r[1] - dz * off, r[2] + dx * off
	local y = if on then r[3] else Landscape.sample(x, z).h
	return x, y, z, dx, dz
end

-- A spot on the road (its things across it: +v along the road, +u to its left).
local function onRoad(s: number): Spot
	local x, y, z, dx, dz = along(s, 0, true)
	return { x = x, y = y, z = z, yaw = math.atan2(dx, dz) }
end
-- A spot on the left verge, its things' fronts (-v) facing the road.
local function facingRoad(s: number, off: number): Spot
	local x, y, z, dx, dz = along(s, off)
	-- (+v away from the road: the road's left, (dz, -dx).)
	return { x = x, y = y, z = z, yaw = math.atan2(dz, -dx) }
end
-- A spot on the left verge, its things along the road (+v the road's way, -u toward it).
local function besideRoad(s: number, off: number): Spot
	local x, y, z, dx, dz = along(s, off)
	return { x = x, y = y, z = z, yaw = math.atan2(dx, dz) }
end

-- Where each thing stands.
function MidnightRun.things(): { [string]: Spot }
	local T = Landscape.TUNNEL
	-- The fuse box on the right wall by the first SOS cabinet, a little short of it: its front
	-- toward the road (-c), +v into the wall.
	local fx, fz = Landscape.tunnelPoint(SOS_S - 3.4, T.HALF - 0.5)
	return {
		board = facingRoad(S_BOARD, -17),
		truck = besideRoad(S_TRUCK, -24),
		lamp = besideRoad(S_LAMP, -22),
		fuseBox = { x = fx, y = Landscape.tunnelTop(SOS_S - 3.4) + 1, z = fz, yaw = math.atan2(T.cx, T.cz) },
		start = onRoad(S_START),
		gate = onRoad(gateS()),
		finish = onRoad(finishS()),
	}
end

-- Where each step is: { x, y, z, reach, band? } in step order (board, the three fuses, the board
-- again, the start gantry, the gate, the finish).
function MidnightRun.spots(): { { [string]: any } }
	local t = MidnightRun.things()
	local T = Landscape.TUNNEL
	local bx, by, bz = along(S_BOARD, -12)
	local tx, ty, tz = along(S_TRUCK, -17.5)
	local lx, ly, lz = along(S_LAMP, -15.5)
	-- (On the walkway in front of the fuse box.)
	local sx, sz = Landscape.tunnelPoint(SOS_S - 3.4, T.HALF - 1.6)
	local top = Landscape.tunnelTop(SOS_S - 3.4)
	local board = { x = bx, y = by, z = bz, reach = 10 }
	return {
		board,
		{ x = sx, y = top + 1, z = sz, reach = 7, band = { top - 3, top + 12 } },
		{ x = tx, y = ty, z = tz, reach = 9 },
		{ x = lx, y = ly, z = lz, reach = 8 },
		board,
		{ x = t.start.x, y = t.start.y, z = t.start.z, reach = 16 },
		{ x = t.gate.x, y = t.gate.y, z = t.gate.z, reach = MidnightRun.REACH },
		{ x = t.finish.x, y = t.finish.y, z = t.finish.z, reach = MidnightRun.REACH },
	}
end

-- ---- The things --------------------------------------------------------------------------------

local function add(out: { Piece }, n: string, s: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, o: { [string]: any }?): Piece
	local p: Piece = { n = n, s = s, u = u, y = y, v = v, w = w, h = h, d = d, c = c, lod = "near" }
	if o then
		for k, x in o do
			p[k] = x
		end
	end
	table.insert(out, p)
	return p
end

local BLACK = "#1c1d21"
local CREAM = "#f2e6c9"
local BRASS = "#c9a24a"
local TIMBER = "#5b4632"
local RUSTRED = "#7d3324"
local STEEL = "#4b5157"
local CHROME = "#b9b8b0"
local BULB_OFF = "#6a6152"
local BULB_ON = "#ffd27a"

-- A fuse: a glass tube with brass caps, along u at (u, y, v). glow: lit inside (one to find).
local function fuse(out: { Piece }, u: number, y: number, v: number, glow: boolean, turn: number?)
	local o = { ry = turn or 0 }
	add(out, "FuseGlass", "Cylinder", u, y, v, 0.9, 0.36, 0.36, "#d8eef0", { m = "Glass", t = 0.35, ry = o.ry })
	add(out, "FuseWire", "Cylinder", u, y, v, 0.86, 0.08, 0.08, if glow then BULB_ON else "#8a8a8a", { m = if glow then "Neon" else "Metal", ry = o.ry })
	for _, e in { -1, 1 } do
		add(out, "FuseCap", "Cylinder", u + e * 0.5 * math.cos(o.ry), y, v - e * 0.5 * math.sin(o.ry), 0.2, 0.42, 0.42, BRASS, { m = "Metal", ry = o.ry })
	end
	if glow then
		-- (A little glow round it, so it's found in the dark.)
		out[#out - 2].light = { colour = BULB_ON, range = 6, brightness = 0.6 }
	end
end
MidnightRun.fuse = fuse

-- Where the board's three fuse sockets are (u, y, v in its frame).
local SOCKETS = { { -1.2, 2.55, -0.52 }, { 0, 2.55, -0.52 }, { 1.2, 2.55, -0.52 } }
MidnightRun.SOCKETS = SOCKETS

-- The timing board: two timber posts under a tin hood, a black board edged in brass with its
-- bulbs round it, MIDNIGHT RUN over the two legs' times, BEAT THE BOARD under them, and the fuse
-- box below with its three sockets. lit: the bulbs and the letters glowing (all three fuses in).
function MidnightRun.board(lit: boolean): { Piece }
	local out: { Piece } = {}
	local glow = if lit then true else nil
	local ink = if lit then "#fff3d6" else "#d9ccae"
	-- The gravel it stands on, and its posts (a stud down into the ground).
	add(out, "Gravel", "Block", 0, 0.05, 0.4, 13, 0.3, 5, "#8d8577", { m = "Pebble" })
	for _, u in { -5.5, 5.5 } do
		add(out, "Post", "Block", u, 4.6, 0.25, 0.8, 10.2, 0.8, TIMBER, { m = "Wood", solid = true })
		add(out, "PostCap", "Block", u, 9.8, 0.25, 1.0, 0.25, 1.0, "#3f3022", { m = "Wood" })
		add(out, "PostFoot", "Block", u, 0.35, 0.25, 1.2, 0.7, 1.2, "#7a7468", { m = "Concrete" })
	end
	-- The board and its brass edge.
	add(out, "Board", "Block", 0, 6.4, 0, 10.4, 5.6, 0.4, BLACK, { m = "WoodPlanks", solid = true })
	for _, e in { -1, 1 } do
		add(out, "Edge", "Block", 0, 6.4 + e * 2.9, -0.05, 10.8, 0.25, 0.5, BRASS, { m = "Metal" })
		add(out, "Edge", "Block", e * 5.3, 6.4, -0.05, 0.25, 6.05, 0.5, BRASS, { m = "Metal" })
	end
	-- The tin hood over it.
	add(out, "Hood", "Wedge", 0, 9.75, -0.35, 11.6, 0.8, 1.9, "#6f6a5f", { m = "CorrodedMetal", ry = math.pi })
	add(out, "HoodLip", "Block", 0, 9.3, -1.25, 11.6, 0.12, 0.12, "#5a554b", { m = "Metal", lod = "fine" })
	-- Bulbs round the edge: dark, or lit.
	local function bulb(u: number, y: number)
		add(out, "Bulb", "Ball", u, y, -0.38, 0.38, 0.38, 0.38, if lit then BULB_ON else BULB_OFF, { m = if lit then "Neon" else "Glass" })
	end
	for k = 0, 10 do
		bulb(-4.75 + k * 0.95, 8.95)
		bulb(-4.75 + k * 0.95, 3.85)
	end
	for k = 1, 3 do
		bulb(-5.3, 3.85 + k * 1.275)
		bulb(5.3, 3.85 + k * 1.275)
	end
	-- The lettering. (Seen from the road, +u is on the left.)
	local function words(n: string, u: number, y: number, w: number, h: number, text: string, colour: string, font: string?)
		add(out, n, "Block", u, y, -0.22, w, h, 0.04, BLACK, { text = text, tc = colour, ts = "none", font = font or "Oswald", pad = 0.04, glow = glow })
	end
	words("Title", 0, 8.05, 8.6, 1.25, "MIDNIGHT RUN", if lit then BULB_ON else "#cfae62", "LuckiestGuy")
	words("Leg", 1.55, 6.85, 5.2, 0.8, "TUNNEL GATE", ink)
	words("Leg", 1.55, 5.85, 5.2, 0.8, "FINISH", ink)
	-- The times on white enamel plates.
	for i, t in { MidnightRun.GATE_PAR, MidnightRun.FINISH_PAR } do
		local y = 6.85 - (i - 1)
		add(out, "Plate", "Block", -3.05, y, -0.24, 2.5, 0.82, 0.05, "#ece6d6", { m = "SmoothPlastic" })
		add(out, "Time", "Block", -3.05, y, -0.27, 2.4, 0.78, 0.02, "#ece6d6", { text = string.format("0:%02d", t), tc = "#1c1d21", ts = "none", font = "Oswald", pad = 0.05, glow = glow })
	end
	words("Beat", 0, 4.65, 6.4, 0.7, "BEAT THE BOARD", if lit then "#ffb04a" else "#a8865a")
	-- The fuse box under the board: a grey box, its lid propped open, three sockets.
	add(out, "FuseBox", "Block", 0, 2.4, -0.05, 4.2, 1.8, 0.7, "#5f6468", { m = "Metal" })
	add(out, "FuseLid", "Block", 0, 3.45, -0.75, 4.2, 0.08, 1.2, "#555a5e", { m = "Metal", rx = 0.5 })
	add(out, "FuseInside", "Block", 0, 2.55, -0.41, 3.8, 1.15, 0.04, "#26292c", { m = "SmoothPlastic" })
	for _, s in SOCKETS do
		for _, e in { -1, 1 } do
			add(out, "Clip", "Block", s[1] + e * 0.42, s[2], -0.46, 0.12, 0.5, 0.1, BRASS, { m = "Metal" })
		end
	end
	add(out, "Conduit", "Block", 0, 1.3, 0.25, 0.25, 1.3, 0.25, "#3c3f42", { m = "Metal" })
	-- (Big enough to read from the road: the box runs down to take it.)
	add(out, "FuseLabel", "Block", 0, 1.74, -0.42, 3.2, 0.42, 0.03, "#e8792b", { text = "FUSES", tc = "#1b1b1b", ts = "none", font = "Oswald", pad = 0.02 })
	if lit then
		-- The three fuses in, and the light it throws on the verge.
		for _, s in SOCKETS do
			fuse(out, s[1], s[2], s[3], true)
		end
		for _, p in out do
			if string.sub(p.n, 1, 4) == "Fuse" then
				p.light = nil
			end
		end
		add(out, "Glow", "Block", 0, 6.4, -1.2, 0.2, 0.2, 0.2, BULB_ON, { t = 1, light = { colour = "#ffcf8a", range = 18, brightness = 0.9 } })
	end
	return out
end

-- The fuse box on the tunnel wall by the SOS cabinet (its back on the wall: +v into it), its
-- door hanging open. With fuse: the spare still in its clips.
function MidnightRun.fuseBox(withFuse: boolean): { Piece }
	local out: { Piece } = {}
	add(out, "Box", "Block", 0, 3.4, 0.25, 1.8, 2.2, 0.5, "#e8792b", { m = "SmoothPlastic" })
	add(out, "Inside", "Block", 0, 3.4, -0.01, 1.5, 1.9, 0.04, "#2a2c2f", { m = "SmoothPlastic" })
	add(out, "Label", "Block", 0, 4.75, 0.02, 1.6, 0.4, 0.04, "#e8792b", { text = "FUSES", tc = "#1b1b1b", ts = "none", font = "Oswald", pad = 0.04, ry = math.pi, lod = "fine" })
	-- The door, hinged on its left edge and swung out (open about 110 degrees).
	local a = 1.9
	local hu, hv = -0.9, 0
	local du, dv = math.cos(a), -math.sin(a)
	add(out, "Door", "Block", hu + du * 0.9, 3.4, hv + dv * 0.9, 1.8, 2.2, 0.08, "#e06e22", { m = "SmoothPlastic", ry = math.atan2(-dv, du) })
	add(out, "Hinge", "Cylinder", hu, 3.4, -0.02, 2.2, 0.14, 0.14, "#3c3f42", { m = "Metal", rz = HALF_PI, lod = "fine" })
	add(out, "Conduit", "Block", 0, 6.8, 0.3, 0.25, 4.6, 0.25, "#3c3f42", { m = "Metal" })
	-- Two clips empty, one with the spare.
	for k = -1, 1 do
		for _, e in { -1, 1 } do
			add(out, "Clip", "Block", k * 0.45 + e * 0.0, 3.4 + e * 0.42, -0.06, 0.1, 0.12, 0.1, BRASS, { m = "Metal" })
		end
	end
	if withFuse then
		fuse(out, 0.45, 3.4, -0.16, true, HALF_PI)
		-- (Upright: the tube along y.)
		for i = #out - 3, #out do
			local p = out[i]
			p.ry = 0
			p.rz = HALF_PI
			p.u = 0.45
			p.y = 3.4 + (if p.n == "FuseCap" then (if i == #out - 1 then -0.5 else 0.5) else 0)
		end
	end
	return out
end

-- The crew's timing truck, broken down on the verge: a 1930s cab-over-hood truck in faded red,
-- its right side to the road (-u), a flat front tyre, the bonnet's right half propped open over
-- the engine, a lamp hanging off, HOLLOW PEAK RACING on the doors, a crate of timing gear and a
-- cable drum on the flatbed, and its fuse box open on the running board. With fuse: one left in it.
function MidnightRun.truck(withFuse: boolean): { Piece }
	local out: { Piece } = {}
	local y0 = 0.4 -- (sat a little into the soft verge)
	-- Chassis rails and the bumper.
	for _, e in { -1, 1 } do
		add(out, "Rail", "Block", e * 2.5, y0 + 2.1, 0, 0.5, 0.8, 19.5, "#1d1e20", { m = "Metal" })
	end
	add(out, "Bumper", "Block", 0, y0 + 2.3, 10.1, 7.4, 0.6, 0.5, CHROME, { m = "Metal" })
	add(out, "Bumper", "Block", 0, y0 + 2.3, -10.0, 7.4, 0.6, 0.5, "#2a2b2d", { m = "Metal" })
	-- Wheels: tyres, rims and hubcaps; the front right one flat on its rim.
	for _, w in { { 1, 7 }, { -1, 7 }, { 1, -6.6 }, { -1, -6.6 } } do
		local flat = w[1] == -1 and w[2] > 0
		local d = if flat then 3.3 else 4.2
		local yy = y0 + d / 2 - (if flat then 0.15 else 0)
		add(out, "Tyre", "Cylinder", w[1] * 3.55, yy, w[2], 1.3, d, d, "#1e1e1f", { m = "Rubber", solid = true })
		add(out, "Rim", "Cylinder", w[1] * 3.6, yy, w[2], 1.36, 2.4, 2.4, "#8f2c22", { m = "Metal" })
		add(out, "Hubcap", "Cylinder", w[1] * 3.65, yy, w[2], 1.4, 1.0, 1.0, CHROME, { m = "Metal" })
	end
	-- Pontoon fenders over the wheels, running boards between.
	for _, e in { -1, 1 } do
		add(out, "Fender", "Ball", e * 3.55, y0 + 4.0, 7.2, 1.9, 2.4, 6.0, RUSTRED, { s = "Egg", m = "CorrodedMetal" })
		add(out, "Fender", "Ball", e * 3.55, y0 + 4.0, -6.6, 1.9, 2.4, 5.8, RUSTRED, { s = "Egg", m = "CorrodedMetal" })
		add(out, "Board", "Block", e * 3.55, y0 + 2.85, 0.3, 1.6, 0.28, 7.6, "#2a2b2d", { m = "DiamondPlate" })
	end
	-- The bonnet: its left half shut, its right half propped open over the engine; the grille.
	add(out, "Bonnet", "Block", 1.05, y0 + 5.0, 6.4, 2.1, 2.9, 6.0, RUSTRED, { m = "CorrodedMetal" })
	add(out, "BonnetOpen", "Block", -1.6, y0 + 7.3, 6.4, 2.2, 0.14, 6.0, RUSTRED, { m = "CorrodedMetal", rz = -1.0 })
	add(out, "Prop", "Block", -1.35, y0 + 6.5, 7.0, 0.1, 1.9, 0.1, "#2b2b2b", { m = "Metal", lod = "fine", rz = 0.25 })
	add(out, "Engine", "Block", -0.9, y0 + 4.4, 6.4, 2.2, 1.9, 4.8, "#2f3134", { m = "Metal" })
	add(out, "Manifold", "Block", -1.9, y0 + 4.9, 6.4, 0.3, 0.6, 4.2, "#6a4a32", { m = "CorrodedMetal" })
	for k = 0, 3 do
		add(out, "Plug", "Cylinder", -0.9, y0 + 5.45, 4.7 + k * 1.15, 0.5, 0.35, 0.35, "#d8d2c2", { m = "SmoothPlastic", rz = HALF_PI, lod = "fine" })
	end
	add(out, "Grille", "Block", 0, y0 + 5.0, 9.45, 3.8, 3.4, 0.35, CHROME, { m = "Metal" })
	for k = -3, 3 do
		add(out, "GrilleBar", "Block", k * 0.5, y0 + 5.0, 9.66, 0.14, 3.0, 0.1, "#2a2b2d", { m = "Metal" })
	end
	add(out, "Cap", "Cylinder", 0, y0 + 6.85, 9.4, 0.6, 0.5, 0.5, CHROME, { m = "Metal", rz = HALF_PI })
	-- Lamps: the left one in its bucket on the fender, the right one hanging by its wire.
	add(out, "Lamp", "Cylinder", 2.9, y0 + 6.0, 9.2, 0.9, 1.5, 1.5, CHROME, { m = "Metal", ry = HALF_PI })
	add(out, "LampGlass", "Cylinder", 2.9, y0 + 6.0, 9.68, 0.08, 1.2, 1.2, "#cfc7a6", { m = "Glass", t = 0.2, ry = HALF_PI })
	add(out, "Lamp", "Cylinder", -2.95, y0 + 4.5, 9.55, 0.9, 1.5, 1.5, CHROME, { m = "Metal", ry = HALF_PI, rz = 0.9 })
	add(out, "LampGlass", "Cylinder", -2.95, y0 + 4.15, 9.85, 0.08, 1.2, 1.2, "#5b5747", { m = "Glass", t = 0.2, ry = HALF_PI, rz = 0.9 })
	add(out, "LampWire", "Block", -2.9, y0 + 5.4, 9.25, 0.08, 1.2, 0.08, "#1b1b1b", { lod = "fine" })
	-- The cab.
	add(out, "Cab", "Block", 0, y0 + 6.2, 1.1, 7.0, 5.6, 4.8, RUSTRED, { m = "CorrodedMetal", solid = true })
	add(out, "Roof", "Block", 0, y0 + 9.15, 1.0, 7.3, 0.4, 5.4, "#5e2519", { m = "CorrodedMetal" })
	add(out, "Cowl", "Wedge", 0, y0 + 6.7, 3.85, 7.0, 1.3, 0.7, RUSTRED, { m = "CorrodedMetal" })
	add(out, "Windscreen", "Block", 0, y0 + 7.85, 3.52, 6.2, 2.1, 0.1, "#3a4448", { m = "Glass", t = 0.3 })
	add(out, "Crack", "Block", 1.2, y0 + 7.9, 3.58, 2.4, 0.06, 0.04, "#c7cfd2", { rz = 0.5, lod = "fine" })
	add(out, "BackWindow", "Block", 0, y0 + 7.9, -1.32, 4.0, 1.4, 0.1, "#3a4448", { m = "Glass", t = 0.3 })
	for _, e in { -1, 1 } do
		add(out, "SideWindow", "Block", e * 3.52, y0 + 7.9, 1.6, 0.1, 1.9, 2.6, "#3a4448", { m = "Glass", t = 0.3 })
		add(out, "Handle", "Block", e * 3.56, y0 + 6.6, 0.0, 0.12, 0.18, 0.6, CHROME, { m = "Metal", lod = "fine" })
		-- The crew's name on each door (its front out to that side).
		add(out, "DoorName", "Block", e * 3.53, y0 + 5.4, 1.2, 3.6, 1.2, 0.04, RUSTRED, {
			ry = e * HALF_PI,
			text = "HOLLOW PEAK\nRACING",
			tc = "#e9d9a8",
			ts = "none",
			font = "Oswald",
			pad = 0.04,
		})
		add(out, "Step", "Block", e * 3.55, y0 + 3.4, 1.2, 1.2, 0.15, 1.2, "#2a2b2d", { m = "DiamondPlate", lod = "fine" })
	end
	add(out, "Stack", "Cylinder", 2.9, y0 + 9.8, -1.5, 3.6, 0.45, 0.45, "#2b2b2b", { m = "Metal", rz = HALF_PI })
	-- The flatbed: its deck, low sides, a crate of timing gear and a cable drum.
	add(out, "Bed", "Block", 0, y0 + 3.0, -5.6, 7.6, 0.5, 8.6, "#6b5440", { m = "WoodPlanks", solid = true })
	for _, e in { -1, 1 } do
		add(out, "BedSide", "Block", e * 3.7, y0 + 3.75, -5.6, 0.25, 1.0, 8.6, "#5a4636", { m = "WoodPlanks" })
	end
	add(out, "Tailboard", "Block", 0, y0 + 3.75, -9.85, 7.6, 1.0, 0.25, "#5a4636", { m = "WoodPlanks" })
	add(out, "Crate", "Block", 1.2, y0 + 4.7, -4.4, 3.4, 2.8, 2.8, "#9b7a4e", { m = "WoodPlanks" })
	add(out, "CrateWords", "Block", -0.52, y0 + 4.7, -4.4, 2.4, 1.2, 0.04, "#9b7a4e", { ry = HALF_PI, text = "TIMING\nGEAR", tc = "#3a2a1a", ts = "none", font = "PermanentMarker", pad = 0.06 })
	add(out, "Drum", "Cylinder", -0.6, y0 + 4.9, -7.9, 3.0, 3.2, 3.2, "#7a5a3a", { m = "Wood" })
	add(out, "DrumCable", "Cylinder", -0.6, y0 + 4.9, -7.9, 2.4, 2.6, 2.6, "#1c1c1c", { m = "Rubber" })
	add(out, "Flag", "Block", 2.6, y0 + 6.9, -8.6, 0.12, 2.2, 1.6, "#ececec", { m = "Fabric", lod = "fine" })
	for i = 0, 3 do
		for j = 0, 2 do
			if (i + j) % 2 == 0 then
				add(out, "Check", "Block", 2.53, y0 + 6.08 + j * 0.55, -9.2 + i * 0.4, 0.04, 0.55, 0.4, "#1b1b1b", { lod = "fine" })
			end
		end
	end
	add(out, "FlagPole", "Block", 2.6, y0 + 6.3, -9.45, 0.12, 4.0, 0.12, "#8a8a8a", { m = "Metal" })
	-- The fuse box on the cab's back corner, road side, its door hanging down.
	add(out, "FuseBox", "Block", -3.75, y0 + 4.5, -1.0, 0.5, 1.5, 1.3, "#3b3e41", { m = "Metal" })
	add(out, "FuseInside", "Block", -4.01, y0 + 4.5, -1.0, 0.04, 1.2, 1.0, "#1f2123", { m = "SmoothPlastic" })
	add(out, "FuseDoor", "Block", -4.25, y0 + 3.55, -1.0, 0.08, 1.3, 1.3, "#45494c", { m = "Metal", rz = -0.5 })
	if withFuse then
		fuse(out, -4.08, y0 + 4.5, -1.0, true, HALF_PI)
	end
	-- Rust streaks and grass grown up round it (left there for years).
	add(out, "Streak", "Block", -3.53, y0 + 4.6, 2.6, 0.03, 1.8, 0.35, "#5a3a22", { lod = "fine" })
	add(out, "Streak", "Block", 3.53, y0 + 4.2, -0.4, 0.03, 1.6, 0.3, "#5a3a22", { lod = "fine" })
	return out
end

-- The fallen lamp post: its fluted cast-iron stump standing broken on its plinth, the rest lying
-- in the grass toward the road, its lantern head on its side at the end, the panel at its foot
-- prised open. With fuse: the fuse still in the panel.
function MidnightRun.lamp(withFuse: boolean): { Piece }
	local out: { Piece } = {}
	local GREEN = "#2f3d35"
	add(out, "Plinth", "Block", 0, 0.7, 0, 2.2, 1.4, 2.2, "#7c766a", { m = "Concrete" })
	add(out, "Base", "Cylinder", 0, 2.0, 0, 1.4, 1.5, 1.5, GREEN, { m = "Metal", rz = HALF_PI })
	add(out, "Stump", "Cylinder", 0, 3.9, 0, 2.6, 0.8, 0.8, GREEN, { m = "Metal", rz = HALF_PI })
	add(out, "Break", "Cylinder", 0, 5.25, 0, 0.2, 0.62, 0.62, "#6b4a33", { m = "CorrodedMetal", rz = HALF_PI + 0.2 })
	-- The post down in the grass: from the stump's foot out toward the road (-u) and on along it.
	local a = -1.15 -- (its way: along the road, angled in toward it)
	local cu, cv = -math.cos(a), math.sin(a)
	local L = 13
	local function at(t: number): (number, number)
		return cu * (1.2 + t), cv * (1.2 + t)
	end
	local ry = math.atan2(-cv, cu)
	-- (Lying on the ground as it falls away: the height under a point, in the frame.)
	local sp = MidnightRun.things().lamp
	local function ground(u: number, v: number): number
		local c, sn = math.cos(sp.yaw), math.sin(sp.yaw)
		return Landscape.sample(sp.x + u * c + v * sn, sp.z - u * sn + v * c).h - sp.y
	end
	local u0, v0 = at(0)
	local u1, v1 = at(L)
	local g0, g1 = ground(u0, v0), ground(u1, v1)
	local pitch = math.atan2(g1 - g0, L)
	local function lift(t: number): number
		return g0 + (g1 - g0) * t / L
	end
	do
		local u, v = at(L / 2)
		add(out, "Post", "Cylinder", u, lift(L / 2) + 0.4, v, L + 0.3, 0.7, 0.7, GREEN, { m = "Metal", ry = ry, rz = pitch, solid = true })
		for k = 1, 4 do
			local ru, rv = at(k * L / 5)
			add(out, "Ring", "Cylinder", ru, lift(k * L / 5) + 0.4, rv, 0.3, 0.86, 0.86, "#26322b", { m = "Metal", ry = ry, rz = pitch, lod = "fine" })
		end
	end
	-- The lantern head on its side at the post's end: a dark iron frame round smashed glass, a
	-- domed cap and its finial, shards of glass in the grass.
	do
		local u, v = at(L + 1.4)
		local y = lift(L) + 1.0
		add(out, "Head", "Block", u, y, v, 2.6, 0.3, 1.9, GREEN, { m = "Metal", ry = ry, rz = pitch })
		add(out, "HeadGlass", "Block", u, y, v, 2.3, 1.6, 1.6, "#9fb2aa", { m = "Glass", t = 0.45, ry = ry, rz = pitch })
		for _, e in { -1, 1 } do
			add(out, "HeadBar", "Block", u, y + e * 0.8, v, 2.6, 0.16, 1.9, GREEN, { m = "Metal", ry = ry, rz = pitch })
		end
		local cu2, cv2 = at(L + 3.1)
		add(out, "HeadCap", "Ball", cu2, y, cv2, 1.0, 2.0, 2.0, GREEN, { s = "Egg", m = "Metal", ry = ry, rz = pitch })
		local fu, fv = at(L + 3.8)
		add(out, "Finial", "Ball", fu, y, fv, 0.5, 0.5, 0.5, GREEN, { m = "Metal", lod = "fine" })
		for k = 1, 4 do
			local su, sv = at(L + 0.6 + (k % 2) * 1.4)
			add(out, "Shard", "Wedge", su + (k - 2.5) * 0.9, lift(L) + 0.1, sv + (if k % 2 == 0 then 1.6 else -1.5), 0.5, 0.06, 0.4, "#b8c6c0", { m = "Glass", t = 0.3, ry = k * 1.3, lod = "fine" })
		end
	end
	-- The panel at the base, prised open: its door bent back, the fuse holder inside.
	add(out, "Panel", "Block", -0.78, 2.0, 0, 0.08, 1.0, 0.7, "#151a17", { m = "SmoothPlastic" })
	add(out, "PanelDoor", "Block", -0.95, 2.0, 0.65, 0.08, 1.0, 0.7, GREEN, { m = "Metal", ry = -1.1 })
	if withFuse then
		fuse(out, -0.84, 2.0, 0, true, HALF_PI)
		for i = #out - 3, #out do
			local p = out[i]
			p.ry = HALF_PI
			p.rz = 0
		end
	end
	return out
end

-- A steel lattice gantry over the road (+u to its left): two lattice towers on the verges, a
-- lattice beam across, a sign hung under it (its front to the cars coming: -v), and lamps on the
-- beam: "off", "red" or "go". ground(u): the ground's height under each tower (in the frame).
local function lattice(out: { Piece }, a: { number }, b: { number }, w: number, colour: string)
	local du, dy, dv = b[1] - a[1], b[2] - a[2], b[3] - a[3]
	local len = math.sqrt(du * du + dy * dy + dv * dv)
	-- (A block along its X: turned ry about up, then rz about its own Z, as Farmland's rest().)
	local ry = math.atan2(-dv, du)
	local flat = math.sqrt(du * du + dv * dv)
	local rz = math.atan2(dy, flat)
	add(out, "Steel", "Block", (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, (a[3] + b[3]) / 2, len, w, w, colour, { m = "Metal", ry = ry, rz = rz })
end

function MidnightRun.gantry(sign: string, lamps: string, groundL: number, groundR: number, chequer: boolean, low: boolean?): { Piece }
	local out: { Piece } = {}
	local SPAN = 16 -- each tower's middle off the road's middle
	-- The beam's underside over the road (the tunnel gate's lower: under the portal's name).
	local TOP = if low then 12.5 else 17
	local DEPTH = 1.6 -- the beam's (and towers') lattice depth along the road
	local COL = "#3d4a52"
	for _, e in { -1, 1 } do
		local u = e * SPAN
		local g = if e > 0 then groundL else groundR
		local h = TOP + 2.6 - g
		-- Four corner posts and a zigzag up each face.
		for _, cu in { -0.8, 0.8 } do
			for _, cv in { -DEPTH / 2, DEPTH / 2 } do
				add(out, "Post", "Block", u + cu, g + h / 2 - 0.5, cv, 0.3, h + 1, 0.3, COL, { m = "Metal", solid = cu * e < 0 and cv < 0 })
			end
		end
		local n = math.max(3, math.floor(h / 2.2))
		for k = 0, n - 1 do
			local y1, y2 = g + h * k / n, g + h * (k + 1) / n
			local s = if k % 2 == 0 then 1 else -1
			for _, cv in { -DEPTH / 2, DEPTH / 2 } do
				lattice(out, { u - 0.8 * s, y1, cv }, { u + 0.8 * s, y2, cv }, 0.16, COL)
			end
		end
		add(out, "Footing", "Block", u, g + 0.2, 0, 2.6, 0.8, 2.6, "#8a857a", { m = "Concrete" })
	end
	-- The beam: two chords top and bottom on each face, a zigzag between.
	for _, cv in { -DEPTH / 2, DEPTH / 2 } do
		for _, y in { TOP, TOP + 2.6 } do
			add(out, "Chord", "Block", 0, y, cv, SPAN * 2 + 1.6, 0.3, 0.3, COL, { m = "Metal" })
		end
		local n = 14
		for k = 0, n - 1 do
			local u1 = -SPAN + 2 * SPAN * k / n
			local u2 = -SPAN + 2 * SPAN * (k + 1) / n
			local up = k % 2 == 0
			lattice(out, { u1, if up then TOP else TOP + 2.6, cv }, { u2, if up then TOP + 2.6 else TOP, cv }, 0.16, COL)
		end
	end
	-- The sign under the beam (its front to the cars coming), and a chequered banner on it.
	add(out, "Sign", "Block", 0, TOP - 1.4, -0.4, 12, 2.4, 0.3, "#151619", { m = "Metal", text = sign, tc = CREAM, ts = "none", font = "LuckiestGuy", pad = 0.08, both = true })
	for _, e in { -1, 1 } do
		add(out, "Hanger", "Block", e * 5.4, TOP - 0.1, -0.4, 0.15, 0.4, 0.15, COL, { m = "Metal", lod = "fine" })
	end
	if chequer then
		-- (A white banner with its black squares on it, two rows.)
		local n = 16
		local sq = (2 * SPAN - 1) / n
		add(out, "Banner", "Block", 0, TOP + 3.5, -DEPTH / 2 - 0.1, 2 * SPAN - 1, sq * 2, 0.08, "#ecebe6", { m = "Fabric" })
		for i = 0, n - 1 do
			for j = 0, 1 do
				if (i + j) % 2 == 0 then
					add(out, "Check", "Block", -SPAN + 0.5 + (i + 0.5) * sq, TOP + 3.5 + (j - 0.5) * sq, -DEPTH / 2 - 0.16, sq, sq, 0.04, "#151619", { m = "Fabric" })
				end
			end
		end
	end
	-- Five lamps along the beam's front.
	for k = -2, 2 do
		local colour, mat, light = "#3a3532", "Glass", nil :: any
		if lamps == "red" then
			colour, mat = "#ff3b2f", "Neon"
		elseif lamps == "go" then
			colour, mat = "#4cff6a", "Neon"
		end
		if lamps ~= "off" and k == 0 then
			light = { colour = colour, range = 20, brightness = 1 }
		end
		add(out, "LampHood", "Cylinder", k * 2.2, TOP + 1.3, -DEPTH / 2 - 0.45, 0.6, 1.3, 1.3, "#1c1d1f", { m = "Metal", ry = HALF_PI })
		add(out, "Lamp", "Ball", k * 2.2, TOP + 1.3, -DEPTH / 2 - 0.7, 1.0, 1.0, 1.0, colour, { m = mat, light = light })
	end
	return out
end

-- The ground's height under the gantry's towers at a spot (in its frame: left +u, right -u).
function MidnightRun.towerGround(sp: Spot): (number, number)
	local c, s = math.cos(sp.yaw), math.sin(sp.yaw)
	local function under(u: number): number
		local x, z = sp.x + u * c, sp.z - u * s
		return Landscape.sample(x, z).h - sp.y
	end
	return math.min(under(16), 0), math.min(under(-16), 0)
end

return MidnightRun
