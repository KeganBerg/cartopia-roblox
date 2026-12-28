--!strict
-- The Glass Roads (shared/Fathom): five glass tunnels back and forth over the crack, north of the
-- bridge, each with its middle gone, and walled courts at their ends with a stream of bubbles in
-- each. The current runs one way through the crack and then the other: with it, a car is carried
-- over the gap; without it, it drops, and the bubbles lift it back to where that tunnel starts.
-- client/FathomGlass runs it. Town frame (a east, b south); plain arithmetic.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Fathom = shared("Fathom")
local F = shared("FathomKit")
local Kit = shared("IslandKit")
local Places = shared("FathomPlaces")

local Glass = {}

type Out = { { [string]: any } }
local PI, HALF_PI = math.pi, math.pi / 2
local box, rod, post, hash = Kit.box, Kit.rod, Kit.post, Kit.hash

-- ---- The layout ---------------------------------------------------------------------------------

local C = Fathom.CRACK
Glass.MID = (C.a0 + C.a1) / 2
Glass.HALF = 9 -- half a tunnel's road
Glass.R = 13 -- its radius
Glass.EDGE = (C.a1 - C.a0) / 2 + 9 -- from the middle to where a tunnel starts
Glass.GAP = 34 -- how much of its middle is gone
Glass.LIP, Glass.LAND = 5, 2 -- how high the road is where it breaks off, and where it picks up again
-- The tunnels in the order they're driven: b, and which way (1 east, -1 west).
Glass.CROSS = { { b = -80, s = 1 }, { b = -150, s = -1 }, { b = -220, s = 1 }, { b = -290, s = -1 }, { b = -360, s = 1 } }
-- The courts between them: out from the tunnels' ends to `out`, from b0 (north) to b1. The first is
-- open to a lane up from the road (south); the last one has the gear.
export type Court = { side: number, b0: number, b1: number, out: number }
Glass.COURTS = {
	{ side = -1, b0 = -98, b1 = -62, out = 46 },
	{ side = 1, b0 = -168, b1 = -62, out = 46 },
	{ side = -1, b0 = -238, b1 = -132, out = 46 },
	{ side = 1, b0 = -308, b1 = -202, out = 46 },
	{ side = -1, b0 = -378, b1 = -272, out = 46 },
	{ side = 1, b0 = -390, b1 = -334, out = 58 },
} :: { Court }
Glass.LANE = { a = -447, half = 9 } -- up from the road to the first court
Glass.GEAR = { a = Glass.MID + Glass.EDGE + 40, b = -360, y = 6.4 }
Glass.REACH = 9 -- how near the gear's picked up from
-- A brass lever in each court on the way: back to the road.
function Glass.lever(k: number): (number, number)
	local q = Glass.COURTS[k]
	return Glass.MID + q.side * (Glass.EDGE + q.out - 5), (q.b0 + q.b1) / 2
end
Glass.HOME = { a = Glass.LANE.a, b = -30, yaw = 0 } -- set down on the lane, nose to the first court

-- The court (a, b) is in, if it is.
function Glass.court(a: number, b: number): number?
	for k, q in Glass.COURTS do
		local d = (a - Glass.MID) * q.side
		if d > Glass.EDGE - 1 and d < Glass.EDGE + q.out and b > q.b0 and b < q.b1 then
			return k
		end
	end
	return nil
end
-- The tunnel (a, b) is over the crack in: its number.
function Glass.over(a: number, b: number): number?
	if math.abs(a - Glass.MID) > Glass.EDGE then
		return nil
	end
	for k, q in Glass.CROSS do
		if math.abs(b - q.b) < 20 then
			return k
		end
	end
	return nil
end
-- The road's height in tunnel k at a (over the gap: nil).
function Glass.roadY(k: number, a: number): number?
	local d = (a - Glass.MID) * Glass.CROSS[k].s
	local half = Glass.GAP / 2
	if math.abs(d) < half or math.abs(d) > Glass.EDGE then
		return nil
	end
	local up = (Glass.EDGE - math.abs(d)) / (Glass.EDGE - half)
	return up * (if d < 0 then Glass.LIP else Glass.LAND)
end
-- Where they're lifted back to having missed at tunnel k: its start, nose to it.
function Glass.back(k: number): any
	local q = Glass.CROSS[k]
	return { a = Glass.MID - q.s * (Glass.EDGE + 18), b = q.b, yaw = -q.s * HALF_PI }
end

-- ---- The current --------------------------------------------------------------------------------

Glass.PERIOD = 20 -- seconds one way, then as long the other
local RISE, FADE = 1.5, 4.5 -- it gets going fast, and dies away slowly (the bubbles show it)
-- The current at server time t: -1 (west) to 1 (east), 0 still.
function Glass.flow(t: number): number
	local k = t % (Glass.PERIOD * 2)
	local dir = if k < Glass.PERIOD then 1 else -1
	local at = k % Glass.PERIOD
	return dir * math.min(1, at / RISE, (Glass.PERIOD - at) / FADE)
end
Glass.PUSH = 30 -- studs a second it carries a car
Glass.HELD = 0.35 -- running with them at least this hard, it holds a car up as well
Glass.SINK = 4 -- and this fast is all it falls then

-- What the current does to a car at (a, b), y over the roads: how fast it's pushed along a, and
-- whether it's held up. Only over the gaps; the tunnels and the courts are sheltered.
function Glass.push(a: number, b: number, t: number): (number, boolean)
	local k = Glass.over(a, b)
	if not k or math.abs(a - Glass.MID) > Glass.GAP / 2 + 3 then
		return 0, false
	end
	local f = Glass.flow(t)
	return f * Glass.PUSH, f * Glass.CROSS[k].s > Glass.HELD
end
-- Whether they've missed: under the roads, between the crack's edges.
function Glass.fell(a: number, y: number, b: number): number?
	return if y < -7 then Glass.over(a, b) else nil
end

-- ---- What it's built from -----------------------------------------------------------------------

type Spot = { [string]: any }

-- One side of tunnel k: e -1 its west half, 1 its east (in a frame turned so v runs east).
function Glass.half(k: number, e: number): Out
	local out: Out = {}
	local q = Glass.CROSS[k]
	local lip = if e * q.s < 0 then Glass.LIP else Glass.LAND
	local g, far = Glass.GAP / 2, Glass.EDGE
	if e < 0 then
		F.tube(out, -far, -g, 0, lip, Glass.R, Glass.HALF, 300 + k * 7, 0.12, 13)
	else
		F.tube(out, g, far, lip, 0, Glass.R, Glass.HALF, 330 + k * 7, 0.12, 13)
	end
	-- (Snapped off: the road's broken edge, bars bent out of it, teeth of glass round the rim.)
	local v = e * g
	for i = -3, 3 do
		local reach = 0.8 + 2.2 * hash(k * 9 + e, i + 5)
		box(out, "BrokenRoad", "Block", i * 2.3, lip - 0.5, v - e * reach / 2, 2.2, 0.9, reach + 0.4, "#4c636d", "Asphalt", { lod = "near" })
		if i % 2 == 0 then
			rod(out, "BentBar", { i * 2.3 + 0.6, lip - 0.6, v }, { i * 2.3 + 0.9, lip - 1.6 - hash(k, i + 9), v - e * (reach + 1.8) }, 0.18, "#7a4b32", "Metal", { lod = "near" })
		end
	end
	local low = math.acos(Glass.HALF / Glass.R)
	local rise = Glass.R * math.sin(low)
	for i = 0, 8 do
		local an = -low + (PI + 2 * low) * (i + 0.5) / 9
		local long = 1.6 + 2.8 * hash(k * 5 + e, i + 20)
		local p = box(out, "GlassTooth", "Block", math.cos(an) * (Glass.R - 0.4), lip + rise + math.sin(an) * (Glass.R - 0.4), v - e * long / 2, 0.2, 1.3 + hash(i, k), long, F.PANE, "SmoothPlastic", { lod = "near", t = 0.6 })
		p.rz = an
	end
	return out
end

-- A court's walls: glass panes in brass frames, open where a tunnel or the lane comes in. In a
-- frame at its middle, unturned.
function Glass.walls(k: number): Out
	local out: Out = {}
	local q = Glass.COURTS[k]
	local a0, a1 = Glass.MID + q.side * Glass.EDGE, Glass.MID + q.side * (Glass.EDGE + q.out)
	local ma, mb = (a0 + a1) / 2, (q.b0 + q.b1) / 2
	local wide, deep = math.abs(a1 - a0), q.b1 - q.b0
	F.slab(out, "CourtFloor", -wide / 2, wide / 2, -deep / 2, deep / 2, 0, 1.4, "#7d959a", "Cobblestone")
	-- (One side: from (u0, v0) to (u1, v1), with gaps { from, to } along it, in studs.)
	local function side(u0: number, v0: number, u1: number, v1: number, gaps: { { number } })
		local len = math.sqrt((u1 - u0) ^ 2 + (v1 - v0) ^ 2)
		local du, dv = (u1 - u0) / len, (v1 - v0) / len
		local function run(s0: number, s1: number)
			local n = math.max(1, math.floor((s1 - s0) / 12 + 0.5))
			for i = 0, n do
				local s = s0 + (s1 - s0) * i / n
				local u, v = u0 + du * s, v0 + dv * s
				post(out, "CourtPost", u, 0, v, 10.6, 0.8, F.VERDIGRIS, "Metal", { lod = "both", solid = true })
				box(out, "CourtBall", "Ball", u, 11, v, 1.3, 1.3, 1.3, F.BRASS, "Metal", { lod = "near" })
				if i < n then
					local s2 = s + (s1 - s0) / n / 2
					local w = (s1 - s0) / n
					local pane = box(out, "CourtPane", "Block", u0 + du * s2, 5.2, v0 + dv * s2, w - 0.6, 9.4, 0.2, F.PANE, "SmoothPlastic", { lod = "both", solid = true, t = 0.84 })
					pane.ry = math.atan2(-dv, du)
					for _, y in { 0.6, 10.1 } do
						local rail = box(out, "CourtRail", "Block", u0 + du * s2, y, v0 + dv * s2, w, 0.6, 0.6, if y > 5 then F.BRASS else F.VERDIGRIS, "Metal", { lod = "both" })
						rail.ry = math.atan2(-dv, du)
					end
				end
			end
		end
		local at = 0
		for _, g in gaps do
			if g[1] - at > 1 then
				run(at, g[1])
			end
			at = g[2]
		end
		if len - at > 1 then
			run(at, len)
		end
	end
	local u0, u1, v0, v1 = -wide / 2, wide / 2, -deep / 2, deep / 2
	-- (To the crack: the tunnels' mouths.)
	local mouths: { { number } } = {}
	for i = #Glass.CROSS, 1, -1 do
		local b = Glass.CROSS[i].b
		if b > q.b0 and b < q.b1 then
			table.insert(mouths, { b - q.b0 - Glass.HALF - 0.6, b - q.b0 + Glass.HALF + 0.6 })
		end
	end
	local near, far = if q.side > 0 then u0 else u1, if q.side > 0 then u1 else u0
	side(near, v0, near, v1, mouths)
	side(far, v0, far, v1, {})
	side(u0, v0, u1, v0, {})
	side(u0, v1, u1, v1, if k == 1 then { { Glass.LANE.a - Glass.LANE.half - ma - u0, Glass.LANE.a + Glass.LANE.half - ma - u0 } } else {})
	-- Coral in the corners, two lanterns, and the lever home.
	for i, e in { { far, v0 }, { far, v1 } } do
		local iu, iv = if e[1] > 0 then -5 else 5, if e[2] > 0 then -5 else 5
		F.reef(out, e[1] + iu, 0, e[2] + iv, 1520 + k * 4 + i, 3, 3, 1.1)
		F.lantern(out, e[1] + iu * 0.6, 0, e[2] + iv * 2.6, 0, i == 1)
	end
	if k > 1 and k < #Glass.COURTS then
		local la, lb = Glass.lever(k)
		local u, v = la - ma, lb - mb
		post(out, "LeverFoot", u, 0, v, 0.6, 2.6, F.BRASS_DARK, "Metal", { lod = "near", solid = true })
		post(out, "LeverPost", u, 0.6, v, 2.8, 1.3, F.VERDIGRIS, "Metal", { lod = "both", solid = true })
		rod(out, "LeverArm", { u, 3.4, v }, { u - q.side * 1.3, 5.6, v }, 0.3, F.BRASS, "Metal", { lod = "near" })
		box(out, "LeverKnob", "Ball", u - q.side * 1.3, 5.7, v, 0.9, 0.9, 0.9, "#e5654b", "SmoothPlastic", { lod = "near" })
		for e = -1, 1, 2 do
			post(out, "LeverSignPost", u + q.side * 3.7, 0, v + e * 3.4, 7.8, 0.4, F.VERDIGRIS, "Metal", { lod = "both", solid = true })
		end
		Places.board(out, u + q.side * 3.2, 6.4, v, 9.4, 2.2, "BACK TO THE ROAD", q.side * HALF_PI)
	end
	if k == #Glass.COURTS then
		-- The pump house's stand, where the gear washed up.
		local u, v = Glass.GEAR.a - ma, Glass.GEAR.b - mb
		post(out, "GearStep", u, 0, v, 0.7, 13, "#8b9ea0", "Limestone", { lod = "both", solid = true })
		post(out, "GearPlinth", u, 0.7, v, 2, 6.4, "#a5b4b1", "Limestone", { lod = "both", solid = true })
		post(out, "GearPlinthLip", u, 2.7, v, 0.4, 7, F.BRASS, "Metal", { lod = "near" })
		for i = 0, 5 do
			local an = i * PI / 3
			rod(out, "GearClaw", { u + math.sin(an) * 2.9, 3, v + math.cos(an) * 2.9 }, { u + math.sin(an) * 3.6, 5.4, v + math.cos(an) * 3.6 }, 0.34, F.VERDIGRIS, "Metal", { lod = "near" })
		end
	end
	return out
end

-- The brass fish on a pole that swings round with the current (client/FathomGlass turns it): its
-- middle at (0, 0), swimming to +u.
function Glass.vane(): Out
	local out: Out = {}
	box(out, "VaneFish", "Egg", 0, 0, 0, 4.6, 2, 0.7, "#ffd48a", "Neon", { lod = "both" })
	box(out, "VaneFin", "Egg", 0.2, 1.1, 0, 1.8, 1.1, 0.3, F.BRASS, "Metal", { lod = "both" })
	for e = -1, 1, 2 do
		local p = box(out, "VaneTail", "Block", -2.7, e * 0.6, 0, 1.9, 0.7, 0.3, F.BRASS, "Metal", { lod = "both" })
		p.rz = -e * 0.65
	end
	box(out, "VaneEye", "Ball", 1.5, 0.3, 0, 0.5, 0.5, 0.86, "#123039", "SmoothPlastic", { lod = "near" })
	return out
end
-- Where they stand: over each tunnel's mouth on the side it's driven from.
Glass.VANE_Y = Glass.R + 15.4
function Glass.vaneAt(k: number): (number, number)
	local q = Glass.CROSS[k]
	return Glass.MID - q.s * (Glass.EDGE - 1), q.b
end

-- Everything that stands still, for shared/FathomTown's list.
function Glass.spots(add: (kind: string, a: number, b: number, yaw: number, close: number?, make: () -> Out, y: number?) -> any)
	for k, q in Glass.CROSS do
		for e = -1, 1, 2 do
			add("glasstube", Glass.MID, q.b, HALF_PI, 230, function()
				return Glass.half(k, e)
			end, 0.06).wide = true
		end
		add("glasspole", Glass.MID - q.s * (Glass.EDGE - 1), q.b, 0, 230, function()
			local out: Out = {}
			local top = Glass.R * (1 + math.sin(math.acos(Glass.HALF / Glass.R)))
			post(out, "VanePole", 0, top - 0.4, 0, Glass.VANE_Y - top + 0.6, 0.4, F.BRASS, "Metal", { lod = "both" })
			box(out, "VaneBase", "Egg", 0, top + 0.2, 0, 2.4, 1.2, 2.4, F.BRASS_DARK, "Metal", { lod = "near" })
			return out
		end)
	end
	for k, q in Glass.COURTS do
		add("glasscourt", Glass.MID + q.side * (Glass.EDGE + q.out / 2), (q.b0 + q.b1) / 2, 0, 230, function()
			return Glass.walls(k)
		end, 0.05).wide = true
	end
	-- The lane up to it, and its name over the way in.
	local L = Glass.LANE
	local n0, n1 = -62, -Fathom.ROAD
	add("glasslane", L.a, (n0 + n1) / 2, 0, 230, function()
		local out: Out = {}
		local half = (n1 - n0) / 2
		F.slab(out, "Road", -L.half, L.half, -half, half, 0, 1.2, "#58717c", "Asphalt")
		for s = -1, 1, 2 do
			F.slab(out, "Kerb", s * L.half, s * (L.half + 0.9), -half, half - 1.4, 0.36, 1.4, "#8fa5a6", "Concrete")
			post(out, "GlassArchPost", s * (L.half + 2.4), 0, -half + 6, 15, 1.2, F.VERDIGRIS, "Metal", { lod = "both", solid = true })
			box(out, "GlassArchLamp", "Ball", s * (L.half + 2.4), 15.8, -half + 6, 2, 2, 2, F.WARM, "Neon", { lod = "both", light = { range = 26, brightness = 1.1, colour = F.WARM } })
		end
		Places.board(out, 0, 12.6, -half + 6, 21, 3.4, "GLASS ROADS", PI)
		Places.board(out, 0, 9.4, -half + 6, 19, 1.9, "GO WITH THE CURRENT", PI, "#1f5a63")
		for _, x in { -1, 1 } do
			rod(out, "GlassArchBar", { x * (L.half + 2.4), 12.6, -half + 6 }, { x * 10, 12.6, -half + 6 }, 0.5, F.VERDIGRIS, "Metal", { lod = "near" })
		end
		return out
	end, 0.02)
end

-- What nobody sees (shared/Fathom.bounds' shape): the tunnels' floors and sides, and the courts'
-- walls carried up, so nobody floats out.
function Glass.bounds(): { any }
	local list = {}
	local function put(a0: number, a1: number, b0: number, b1: number, y0: number, y1: number)
		table.insert(list, { a = (a0 + a1) / 2, b = (b0 + b1) / 2, y = (y0 + y1) / 2, w = math.abs(a1 - a0), h = y1 - y0, d = math.abs(b1 - b0), tilt = 0 })
	end
	local H, g, far = Glass.HALF, Glass.GAP / 2, Glass.EDGE
	for _, q in Glass.CROSS do
		for e = -1, 1, 2 do
			local lip = if e * q.s < 0 then Glass.LIP else Glass.LAND
			local len = far - g
			local tilt = math.atan2(lip, len) * e
			table.insert(list, { a = Glass.MID + e * (g + far) / 2, b = q.b, y = lip / 2 - 2 / math.cos(tilt), w = math.sqrt(len * len + lip * lip) + 0.4, h = 4, d = H * 2, tilt = tilt })
		end
		for e = -1, 1, 2 do
			-- (Over the gap too: a car goes down or across, not out of the side.)
			put(Glass.MID - far, Glass.MID + far, q.b + e * (H + 0.2), q.b + e * (H + 3), -40, 22)
		end
		put(Glass.MID - far, Glass.MID + far, q.b - H - 3, q.b + H + 3, 18, 22)
	end
	for k, q in Glass.COURTS do
		local a0, a1 = Glass.MID + q.side * far, Glass.MID + q.side * (far + q.out)
		put(a0, a1, q.b0, q.b1, -4, 0.04)
		put(a1, a1 + q.side * 2, q.b0 - 2, q.b1 + 2, 0, 60)
		put(a0, a1, q.b0 - 2, q.b0, 0, 60)
		if k > 1 then
			put(a0, a1, q.b1, q.b1 + 2, 0, 60)
		else
			local L = Glass.LANE
			put(math.min(a0, a1), L.a - L.half, q.b1, q.b1 + 2, 0, 60)
			put(L.a + L.half, math.max(a0, a1), q.b1, q.b1 + 2, 0, 60)
		end
		-- (To the crack, but for the tunnels' mouths.)
		local at = q.b0
		for i = #Glass.CROSS, 1, -1 do
			local b = Glass.CROSS[i].b
			if b > q.b0 and b < q.b1 then
				put(a0, a0 + q.side * 1, at, b - H, 0, 60)
				put(a0, a0 + q.side * 1, b - H, b + H, 18, 60)
				at = b + H
			end
		end
		put(a0, a0 + q.side * 1, at, q.b1, 0, 60)
	end
	return list
end

return Glass
