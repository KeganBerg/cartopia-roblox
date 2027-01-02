--!strict
-- What stands on Mount Ember for its eruptions (shared/Eruption): the run's start gate and grid at the
-- top, the boards at the foot where the lava stops, the old lava flows that cut past three bends with a warning light
-- at the head of each, the boards that count down to the next eruption, and Tavi's desk outside the
-- Observatory with the needle that draws every shake. As spots for client/Farmland, the way
-- shared/IslandEmber's are. client/EruptionShow lights and moves them, client/Eruption writes on them.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Island = shared("Island")
local Kit = shared("IslandKit")
local Eruption = shared("Eruption")

local EK = {}

type Out = { { [string]: any } }
export type Frame = { x: number, y: number, z: number, yaw: number }

local SINK = 0.6
local HALF_PI = math.pi / 2
local HALF = Eruption.HALF
local ROCK = { "#3d3734", "#2f2a28", "#4a4440", "#352f2d" }
local STEEL, DARK, HOT = "#5f676e", "#23201f", "#ff7a2f"
local hash = Kit.hash

-- The road's frame at d: +v on down it, +u to the left going down.
function EK.road(d: number): Frame
	local x, y, z, dx, dz = Eruption.at(d)
	return { x = x, y = y, z = z, yaw = math.atan2(dx, dz) }
end
function EK.world(f: Frame, u: number, v: number): (number, number)
	local s, c = math.sin(f.yaw), math.cos(f.yaw)
	return f.x + c * u + s * v, f.z - s * u + c * v
end
local function ground(f: Frame, u: number, v: number): number
	local x, z = EK.world(f, u, v)
	return Island.sample(x, z).h
end

local function rock(out: Out, u: number, y: number, v: number, s: number, seed: number, extra: any?)
	local p = Kit.box(out, "LavaRock", ({ "Block", "CornerWedge", "Wedge", "Block", "Wedge" })[seed // 1 % 5 + 1], u, y, v, s * (0.9 + 0.4 * hash(seed, 1)), s * (0.6 + 0.4 * hash(seed, 2)), s * (0.8 + 0.5 * hash(seed, 3)), ROCK[seed % 4 + 1], "Basalt", extra or { lod = "near" })
	p.ry, p.rz, p.rx = hash(seed, 4) * 6.28, (hash(seed, 5) - 0.5) * 0.7, (hash(seed, 6) - 0.5) * 0.7
	return p
end

-- ---- The gates ----------------------------------------------------------------------------------------------

EK.GATE_D = 4 -- the start gate, just past the line
-- The lamps on its beam, by how far across: client/EruptionShow lights them one by one.
EK.LAMPS = { -6, -3, 0, 3, 6 }
EK.BEAM = 15.4

local function gate(f: Frame, words: string): Out
	local out: Out = {}
	local w = Eruption.GRID_HALF + 2.6
	for _, side in { -1, 1 } do
		local u = side * w
		local g = math.min(ground(f, u, 0), f.y) - 1
		-- Two legs of steel in a foot of lava rock, braced.
		for _, v in { -0.9, 0.9 } do
			Kit.rod(out, "GateLeg", { u, g, v * 1.7 }, { u, f.y + EK.BEAM + 0.6, v }, 0.7, STEEL, "Metal", { lod = "both", solid = true })
		end
		for i = 0, 4 do
			local y = f.y + 1.8 + i * 2.7
			Kit.rod(out, "GateBrace", { u, y, -1.35 + i * 0.09 }, { u, y + 2.7, 1.3 - i * 0.09 }, 0.28, STEEL, "Metal", { lod = "near" })
			Kit.rod(out, "GateBrace", { u, y, 1.35 - i * 0.09 }, { u, y, -1.35 + i * 0.09 }, 0.28, STEEL, "Metal", { lod = "fine" })
		end
		for i = 1, 7 do
			local a = i * 0.9
			rock(out, u + math.cos(a) * (1.4 + 0.5 * hash(i, 3)) * 0.8 + side * 0.6, g + 1 + hash(i, 7) * 1.1, math.sin(a) * 2.2, 2 + hash(i, 9), i + side * 7 + 20)
		end
		Kit.torch(out, u + side * 2.4, math.max(g + 0.8, ground(f, u + side * 2.4, 0)), 0)
	end
	-- The beam: two chords and the web between them.
	for _, e in { 0, 2.1 } do
		for _, v in { -0.7, 0.7 } do
			Kit.rod(out, "GateChord", { -w, f.y + EK.BEAM - 1.6 + e, v }, { w, f.y + EK.BEAM - 1.6 + e, v }, 0.42, STEEL, "Metal", { lod = if e > 0 then "both" else "near" })
		end
	end
	local n = 12
	for i = 0, n - 1 do
		local a, b = -w + 2 * w * i / n, -w + 2 * w * (i + 1) / n
		local up = i % 2 == 0
		Kit.rod(out, "GateWeb", { a, f.y + EK.BEAM - (if up then 1.6 else -0.5), 0.7 }, { b, f.y + EK.BEAM - (if up then -0.5 else 1.6), 0.7 }, 0.2, STEEL, "Metal", { lod = "fine" })
	end
	-- The words, on a board of black rock with a hot edge, read both ways.
	local top = f.y + EK.BEAM + 2.9
	Kit.box(out, "GateBack", "Block", 0, top, 0, 18.6, 4.4, 0.7, HOT, "Neon", { lod = "near" })
	Kit.box(out, "GateBack", "Block", 0, top, 0, 18, 3.8, 1, DARK, "Basalt", { lod = "both" })
	local b = Kit.box(out, "GateSign", "Block", 0, top, 0, 17.4, 3.3, 1.1, DARK, "SmoothPlastic", { lod = "both" })
	b.text, b.tc, b.ts, b.tw, b.font, b.both, b.glow, b.px = words, "#ffb347", "#7a1d08", 4, "LuckiestGuy", true, true, 30
	do
		Kit.box(out, "LampRail", "Block", 0, f.y + EK.BEAM - 2.4, -0.7, 15.4, 1.9, 0.9, "#17191b", "Metal", { lod = "near" })
		for _, u in EK.LAMPS do
			Kit.box(out, "LampHood", "Cylinder", u, f.y + EK.BEAM - 2.4, -1.25, 0.5, 1.5, 1.5, "#0c0d0e", "Metal", { lod = "near", ry = HALF_PI })
		end
	end
	return out
end

-- The start: the gate, a chequered line and a painted box for each car behind it.
local function start(): Out
	local f = EK.road(EK.GATE_D)
	local out = gate(f, "LAVA RUN")
	local function paint(d: number, right: number, w: number, long: number, c: string)
		local q = EK.road(d)
		local x, z = EK.world(q, -right, 0)
		local s, co = math.sin(f.yaw), math.cos(f.yaw)
		local dx, dz = x - f.x, z - f.z
		local _, ya = Eruption.at(d - 2)
		local _, yb = Eruption.at(d + 2)
		Kit.box(out, "GridPaint", "Block", co * dx - s * dz, q.y + 0.05, s * dx + co * dz, w, 0.07, long, c, "SmoothPlastic", { lod = "near", ry = q.yaw - f.yaw, rx = -math.atan2(yb - ya, 4) })
	end
	for row = 0, 1 do
		for i = 0, 12 do
			if (i + row) % 2 == 0 then
				paint(0.75 + row * 1.5, (i - 6) * 1.96, 1.96, 1.5, "#f4f4f0")
			else
				paint(0.75 + row * 1.5, (i - 6) * 1.96, 1.96, 1.5, "#1a1a1a")
			end
		end
	end
	-- (Each box square to the car that waits in it, not to the road a little further round.)
	local function mark(d: number, u: number, a: number, b: number, w: number, long: number)
		local x, _, z = Eruption.beside(d, u)
		local _, _, _, dx, dz = Eruption.at(d)
		x, z = x - dz * a + dx * b, z + dx * a + dz * b
		local at = Eruption.where(x, f.y, z)
		local _, y = Eruption.at(at)
		local _, ya = Eruption.at(at - 2)
		local _, yb = Eruption.at(at + 2)
		local s, co = math.sin(f.yaw), math.cos(f.yaw)
		Kit.box(out, "GridPaint", "Block", co * (x - f.x) - s * (z - f.z), y + 0.05, s * (x - f.x) + co * (z - f.z), w, 0.08, long, "#ffb347", "SmoothPlastic", { lod = "near", ry = math.atan2(dx, dz) - f.yaw, rx = -math.atan2(yb - ya, 4) })
	end
	local B = Eruption.BOX
	for i = 1, Eruption.SLOTS do
		local d, u = Eruption.slot(i)
		mark(d, u, 0, B.nose + 0.4, B.wide, B.paint)
		for _, e in { -1, 1 } do
			for n = 0, 3 do
				mark(d, u, e * (B.wide - B.paint) / 2, B.nose - 1.2 - n * 2.8, B.paint, 2.84)
			end
		end
	end
	return out
end

-- Where the lava stops: a board either side of the road, over a bank of set lava.
local function stop(f: Frame): Out
	local out: Out = {}
	for _, side in { -1, 1 } do
		local u = side * (HALF + 5.2)
		local g = ground(f, u, 0)
		for _, e in { -3, 3 } do
			Kit.post(out, "StopPost", u + e, g - 1, 0.3, 6.6, 0.4, STEEL, "Metal", { lod = "near" })
		end
		Kit.box(out, "StopEdge", "Block", u, g + 4.6, 0.1, 7.8, 3.4, 0.3, HOT, "Neon", { lod = "near" })
		local b = Kit.box(out, "StopSign", "Block", u, g + 4.6, 0, 7.4, 3, 0.4, DARK, "SmoothPlastic", { lod = "both" })
		b.text, b.tc, b.ts, b.tw, b.font, b.both, b.px = "LAVA STOPS HERE", "#ffb347", "#7a1d08", 3, "LuckiestGuy", true, 40
		for i = 1, 7 do
			rock(out, u + (i - 4) * 1.4, g + 0.3, -1.2 + hash(i, 5) * 1.4, 1.8 + hash(i, 6), i + 90 + side)
		end
	end
	return out
end

-- ---- The old lava flows -----------------------------------------------------------------------------------------

EK.TONGUE = 8 -- slabs down each
-- A slab of tongue c: its middle's place, how it lies, how long it is. lift: studs over the rock.
function EK.slab(c: any, i: number, lift: number): (number, number, number, number, number, number)
	local ax, ay, az = Eruption.chuteAt(c, (i - 1) / EK.TONGUE)
	local bx, by, bz = Eruption.chuteAt(c, i / EK.TONGUE)
	local flat = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
	local rx = -math.atan2(by - ay, flat)
	return (ax + bx) / 2, (ay + by) / 2 + lift, (az + bz) / 2, math.atan2(bx - ax, bz - az), rx, math.sqrt(flat * flat + (by - ay) ^ 2)
end
-- How far slab i leans to its side: with the road it leaves at the top, with the one it comes down to at
-- the bottom (both run downhill across it: laid level it stood a step proud of them).
function EK.lean(c: any, i: number): number
	local _, _, _, yaw = EK.slab(c, EK.TONGUE / 2, 0)
	local function road(d: number): number
		local _, y0 = Eruption.at(d - 6)
		local _, y1 = Eruption.at(d + 6)
		local _, _, _, dx, dz = Eruption.at(d)
		return (y1 - y0) / 12 * (dx * math.cos(yaw) - dz * math.sin(yaw))
	end
	local f = (i - 1) / (EK.TONGUE - 1)
	return math.atan(road(c.d) * (1 - f) + road(c.to) * f)
end
function EK.chuteFrame(c: any): Frame
	local x, y, z, yaw = EK.slab(c, EK.TONGUE / 2, 0)
	return { x = x, y = y, z = z, yaw = yaw }
end
-- Where the light at a tongue's head stands (in its frame), and which side.
function EK.light(c: any): (number, number, number)
	local f = EK.chuteFrame(c)
	local x, y, z = Eruption.chuteAt(c, 0)
	local s, co = math.sin(f.yaw), math.cos(f.yaw)
	local v = s * (x - f.x) + co * (z - f.z) + 5
	-- (Beside it, on the side the run comes from last: past the way in.)
	local _, _, _, dx, dz = Eruption.at(c.d)
	local side = if co * dx - s * dz > 0 then 1 else -1
	return side * (Eruption.CHUTE_HALF + 2.4), y, v
end

local function tongue(c: any): Out
	local out: Out = {}
	local f = EK.chuteFrame(c)
	local s, co = math.sin(f.yaw), math.cos(f.yaw)
	local function put(n: string, i: number, u: number, lift: number, w: number, h: number, col: string, m: string, extra: any): any
		local x, y, z, _, rx, len = EK.slab(c, i, 0)
		-- (Down through the slab: its top face where the tongue's top is.)
		local cy = y + (lift - h / 2) * math.cos(rx)
		local cv = s * (x - f.x) + co * (z - f.z) + (lift - h / 2) * math.sin(rx)
		local p = Kit.box(out, n, "Block", u, cy, cv, w, h, len + 0.6, col, m, extra)
		-- (About the tongue's middle line: what's off to a side goes up or down with it.)
		local lean = EK.lean(c, i)
		p.y += math.tan(lean) * u
		p.rx, p.rz = rx, lean
		return p
	end
	local W = Eruption.CHUTE_HALF
	for i = 1, EK.TONGUE do
		local last = i == 1 or i == EK.TONGUE
		-- What a car drives on; all that shows of it is between the lobes.
		put("LavaTongue", i, 0, 0, W * 2 - 1, 2.2, ROCK[2], "Basalt", { lod = "both", solid = true })
		-- (Deep enough to stand on the bank wherever that falls away under it.)
		if not last then
			put("LavaCore", i, 0, -0.7, W * 2 - 2.5, 6.5, ROCK[2], "Basalt", { lod = "both" })
			for _, side in { -1, 1 } do
				for k = 0, 1 do
					local low = put("LavaRoll", i, side * (W - 0.6 + k * 0.5), -1.1 - k * 1.9, 3.4, 3.6, ROCK[(i + k * 2 + side) % 4 + 1], "Basalt", { lod = "near", s = "Egg" })
					low.d *= 1.6
				end
			end
		end
		-- Lobes of set lava down it, long and smooth, each run out over the last.
		for k = 0, 5 do
			local h = hash(i * 7 + k, c.d // 1)
			local lobe = put("LavaLobe", i, -W + 2 + k * (W * 2 - 4) / 5 + (h - 0.5) * 1.6, 0.2 + 0.1 * h, 3.8 + 1.6 * h, 1.1, ROCK[(i * 3 + k) % 4 + 1], "Basalt", { lod = "near", s = "Egg" })
			lobe.d *= 1.35 + 0.4 * h
			lobe.ry = (h - 0.5) * 0.5
		end
		-- Its banks: fat rolls along either side, and stones that broke off them.
		for _, side in { -1, 1 } do
			for k = 0, if last then 0 else 1 do
				local q = i * 11 + k * 5 + side + c.d // 1
				local h = hash(q, 8)
				local roll = put("LavaRoll", i, side * (W - 0.4 + k * 1.5), if last then 0.45 else 0.9 - k * 0.9, 3 + 1.4 * h, (if last then 1.3 else 2.2) + 0.8 * h, ROCK[(q + k) % 4 + 1], "Basalt", { lod = if k == 0 then "both" else "near", s = "Egg" })
				roll.d *= 1.4 + 0.3 * h
				roll.ry = (hash(q, 9) - 0.5) * 0.5
			end
			if i > 2 and i < EK.TONGUE - 1 then
				local stone = put("LavaStone", i, side * (W + 2.6 + hash(i, 13)), 0.2, 1, 1, ROCK[1], "Basalt", { lod = "fine" })
				local y, v = stone.y, stone.v
				table.remove(out)
				rock(out, side * (W + 2.6 + hash(i, 13)), y - 0.6, v, 1.3 + 0.7 * hash(i, 14), i * 3 + side)
			end
		end
	end
	-- The light at its head: a post in a cairn with a board, red while it burns, green once it's crusted.
	local lu, ly, lv = EK.light(c)
	local g = math.min(ground(f, lu, lv), ly)
	Kit.post(out, "FlowPost", lu, g - 0.6, lv, ly - g + 8.4, 0.5, STEEL, "Metal", { lod = "near" })
	for i = 1, 4 do
		rock(out, lu + math.cos(i * 1.6) * 0.9, g + 0.3, lv + math.sin(i * 1.6) * 0.9, 1.6, i + 40)
	end
	return out
end

-- ---- The countdown boards ------------------------------------------------------------------------------------------

EK.BOARD = { w = 13, h = 7, y = 8.2 } -- the board's face, its middle over the ground
-- Each board's frame, its face toward -v.
EK.boards = {} :: { Frame }
do
	-- At the foot, across the turn from the volcano's own sign.
	local p = Island.EMBER_ROAD[4]
	local x, z = p.x + p.nx * (HALF + 12), p.z + p.nz * (HALF + 12)
	table.insert(EK.boards, { x = x, y = Island.sample(x, z).h, z = z, yaw = math.atan2(p.tx, p.tz) })
	-- At the top, beside the grid.
	local f = EK.road(-19)
	local bx, bz = EK.world(f, -Eruption.GRID_HALF - 6.5, 0)
	table.insert(EK.boards, { x = bx, y = Island.sample(bx, bz).h, z = bz, yaw = f.yaw - 1 })
end

local function board(f: Frame): Out
	local out: Out = {}
	local B = EK.BOARD
	local low = math.huge
	for _, u in { -B.w / 2 - 0.6, 0, B.w / 2 + 0.6 } do
		low = math.min(low, ground(f, u, 0))
	end
	for _, side in { -1, 1 } do
		local u = side * (B.w / 2 + 0.7)
		Kit.box(out, "BoardPost", "Block", u, (low - 1 + f.y + B.y + B.h / 2 + 1.1) / 2, 0.1, 1.1, f.y + B.y + B.h / 2 + 2.1 - low, 1.1, "#4a3426", "Wood", { lod = "both", solid = true })
		-- (None up on the crater's slope.)
		for i = 1, if ground(f, u, 0) > f.y + 1 then 0 else 5 do
			rock(out, u + math.cos(i * 1.3) * 1.2, ground(f, u, 0) + 0.4 + hash(i, 4) * 0.6, math.sin(i * 1.3) * 1.2, 1.9, i * 3 + side + 60)
		end
	end
	local y = f.y + B.y
	Kit.box(out, "BoardEdge", "Block", 0, y, 0.2, B.w + 0.7, B.h + 0.7, 0.5, "#c0441c", "Wood", { lod = "near" })
	Kit.box(out, "BoardFace", "Block", 0, y, 0, B.w, B.h, 0.6, DARK, "SmoothPlastic", { lod = "both", solid = true })
	-- A roof of planks, and the volcano cut out on top of it.
	for _, side in { -1, 1 } do
		local r = Kit.box(out, "BoardRoof", "Block", 0, y + B.h / 2 + 1.5, side * 0.85, B.w + 3.4, 0.35, 2.1, "#7a2e12", "WoodPlanks", { lod = "both" })
		r.rx = side * 0.5
	end
	for i, q in { { 7.4, 0.9, 0 }, { 5.6, 0.9, 0.85 }, { 4, 0.9, 1.7 }, { 2.6, 0.8, 2.5 } } do
		Kit.box(out, "BoardPeak", "Block", 0, y + B.h / 2 + 2.3 + q[3], 0, q[1], q[2], 0.5, ROCK[i % 2 + 1], "Basalt", { lod = "near" })
	end
	Kit.box(out, "BoardLava", "Block", 0, y + B.h / 2 + 5.3, 0, 1.9, 0.4, 0.6, HOT, "Neon", { lod = "near", lamp = HOT })
	Kit.box(out, "BoardLava", "Block", 0.5, y + B.h / 2 + 4.4, -0.05, 0.5, 1.6, 0.55, HOT, "Neon", { lod = "near", lamp = HOT })
	return out
end

-- ---- Tavi's desk ------------------------------------------------------------------------------------------------------

-- Outside the Observatory's door, in the car park's frame (shared/IslandEmber.parkPieces).
local P = Island.EMBER_PARK
EK.PARK = { x = P.x, y = P.y, z = P.z, yaw = P.yaw }
EK.DESK = { u = -P.wide / 2 + 17.6, v = P.len / 2 - 17 }
EK.TAVI = { u = EK.DESK.u + 1.4, v = EK.DESK.v - 4.2, yaw = HALF_PI * 0.8 }
-- The paper the needle draws on: a sheet lying back on the desk, facing out over the car park.
EK.PAPER = { w = 3.7, h = 1.5, u = EK.DESK.u + 0.55, y = 4.62, v = EK.DESK.v, tilt = 0.62 }

local function desk(): Out
	local out: Out = {}
	local D, y = EK.DESK, P.y
	Kit.box(out, "DeskTop", "Block", D.u, y + 3.15, D.v, 2.8, 0.25, 5.6, "#8a5f3c", "WoodPlanks", { lod = "both", solid = true })
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			Kit.box(out, "DeskLeg", "Block", D.u + a * 1.15, y + 1.5, D.v + b * 2.5, 0.3, 3.05, 0.3, "#5a3d27", "Wood", { lod = "near" })
		end
	end
	Kit.box(out, "DeskShelf", "Block", D.u, y + 1, D.v, 2.3, 0.18, 5, "#8a5f3c", "WoodPlanks", { lod = "near" })
	for i, c in { "#1f4e79", "#c0441c", "#2f6b3a", "#8a6d2f" } do
		Kit.box(out, "LogBook", "Block", D.u - 0.2, y + 1.75, D.v - 1.9 + i * 0.36, 1.5, 1.25 + (i % 2) * 0.12, 0.3, c, "Fabric", { lod = "fine" })
	end
	-- The recorder: a brass-ended drum the paper comes off, the sheet's sloping bed, the needle's post.
	Kit.box(out, "NeedleBase", "Block", D.u, y + 3.42, D.v, 2.2, 0.3, 4.6, "#3a2a1f", "Wood", { lod = "near" })
	for _, b in { -1, 1 } do
		Kit.box(out, "DrumEnd", "Cylinder", D.u - 0.45, y + 4.75, D.v + b * 2.05, 0.14, 1.5, 1.5, "#c9973f", "Metal", { lod = "near", ry = HALF_PI })
		Kit.box(out, "DrumStand", "Block", D.u - 0.45, y + 4.1, D.v + b * 2.2, 0.35, 1.3, 0.16, "#c9973f", "Metal", { lod = "near" })
	end
	Kit.box(out, "Drum", "Cylinder", D.u - 0.45, y + 4.75, D.v, 4, 1.3, 1.3, "#eef2f4", "SmoothPlastic", { lod = "near", ry = HALF_PI })
	local pp = EK.PAPER
	local bed = Kit.box(out, "PaperBed", "Block", pp.u - 0.07, y + pp.y - 0.11, pp.v, pp.h + 0.24, 0.12, pp.w + 0.3, "#3a2a1f", "Wood", { lod = "near" })
	bed.rz = -pp.tilt
	-- An awning over it off the lab's wall.
	local roof = Kit.box(out, "DeskAwning", "Block", D.u + 0.3, y + 6.95, D.v, 4.4, 0.2, 7, "#c0441c", "Fabric", { lod = "both" })
	roof.rz = -0.18
	for k = 0, 3 do
		local st = Kit.box(out, "AwningStripe", "Block", D.u + 0.3, y + 6.97, D.v - 2.6 + k * 1.75, 4.42, 0.2, 0.85, "#f4f4f0", "Fabric", { lod = "near" })
		st.rz = -0.18
	end
	for _, b in { -1, 1 } do
		Kit.post(out, "AwningPole", D.u + 2.2, y, D.v + b * 3.2, 6.55, 0.22, "#e8e8e4", "Metal", { lod = "near" })
	end
	return out
end

-- ---- Spots ---------------------------------------------------------------------------------------------------------------

function EK.spots(): { { [string]: any } }
	local out = {}
	local function spot(f: Frame, kind: string, make: () -> Out)
		table.insert(out, { x = f.x, y = SINK, z = f.z, yaw = f.yaw, kind = kind, make = make })
	end
	spot(EK.road(EK.GATE_D), "embergate", start)
	local fin = EK.road(Eruption.FINISH - 6)
	spot(fin, "embergate", function()
		return stop(fin)
	end)
	for _, c in Eruption.CHUTES do
		spot(EK.chuteFrame(c), "embertongue", function()
			return tongue(c)
		end)
	end
	for _, f in EK.boards do
		spot(f, "emberboard", function()
			return board(f)
		end)
	end
	spot(EK.PARK, "emberdesk", desk)
	return Kit.dressSpots(out)
end

return EK
