--!strict
-- The bottom of Canary Deep (shared/Mine has the rules): the Deep Line's chamber and how each of its
-- forks is dressed, Birdie's workshop with her car under the beams, and the long climb out, drawn a
-- stretch at a time as the car gets there. Pieces as in shared/MineRooms. Plain arithmetic.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Kit = shared("MineKit")
local Mine = shared("Mine")
local Track = shared("MineTrack")

local Deep = {}

type Piece = { [string]: any }
type Out = { Piece }

local box, rod, span, hash = Kit.box, Kit.rod, Kit.span, Kit.hash
local HALF_PI = math.pi / 2

-- ---- The Deep Line ------------------------------------------------------------------------------------------------

local ROCK = { "#6f5f5c", "#63544f", "#7a6966", "#695a57" }
local D = Track.DEEP
Deep.DULL = "#6a7076"
Deep.STOP = 24 -- how far along the way in the cart waits
local function deepPoints(): { { number } }
	local out = {}
	for _, e in { D.stem, D[1], D[2], D[3] } do
		for s = 0, e.len, 5 do
			local u, y, v = Track.at(e, s)
			table.insert(out, { u, y, v })
		end
	end
	return out
end
local builders: { [string]: () -> Out } = {}
builders.deep = function()
	local out: Out = {}
	local R = Mine.ROOMS.deep
	local points = deepPoints()
	local mouths = { { 0, 0, 48 }, { -38, 0, -44 }, { 0, 0, -46 }, { 38, 0, -44 } }
	Kit.cave(out, { hu = R.hu, hv = R.hv, low = 0, high = R.high, rock = ROCK, cell = 19, seed = 13, floor = "#5d4e48", flat = true }, points, mouths)
	Kit.mouth(out, 0, 0, 48, math.pi, ROCK, 91)
	for i = 1, 3 do
		local u, y, v, yaw = Track.at(D[i], D[i].len)
		Kit.mouth(out, u, y, v, yaw, ROCK, 91 + i, 30, true)
		-- (Number boards over them.)
		local su, sv = u + math.sin(yaw) * 5.6, v + math.cos(yaw) * 5.6
		Kit.board(out, tostring(i), su, 20.5, sv, 4.6, 4.6, yaw, "#5a3a28", "#ffd35c")
		for _, a in { -1, 1 } do
			Kit.lantern(out, su + a * 5.4, 23, sv, true, if a > 0 then { range = 34, brightness = 1.7, colour = Kit.FLAME } else nil, 1.2)
		end
		box(out, "LanternBar", "Block", su, 23.1, sv - 0.4, 14, 0.7, 0.7, Kit.WOOD2, "Wood", { lod = "near", ry = yaw })
	end
	local H = Kit.HUES
	for i = 0, 13 do
		local a = i / 14 + 0.03
		local u, y, v = Kit.skin({ hu = R.hu, hv = R.hv, low = 0, high = R.high }, a, 0.25 + 0.5 * hash(i, 5))
		local d = Kit.norm({ -u / R.hu, if y > 30 then -1.2 else 0.3, -v / R.hv })
		if Kit.clear(points, u + d[1] * 9, y + d[2] * 9, v + d[3] * 9) > 14 and (v > -26) then
			Kit.crystals(out, u + d[1] * 2, y + d[2] * 2, v + d[3] * 2, d, 9 + 5 * hash(i, 6), if i % 2 == 0 then H.pink else H.violet, 210 + i, 5, if i % 3 == 0 then 40 else nil, ROCK[2])
		end
	end
	for i = 0, 9 do
		local a = (if i % 2 == 0 then -1 else 1) * (40 + 22 * hash(i, 9))
		Kit.boulder(out, a, 1, 34 - i * 6, 3 + 4 * hash(i, 10), ROCK[i % 4 + 1], 230 + i)
	end
	-- (Nothing by the tracks themselves: what lies there is a sign, Deep.fork.)
	Kit.strew(out, { hu = 62, hv = 42, seed = 63, floor = "#5d4e48", rock = ROCK, patches = 26, stones = 34, boards = 5, free = function(u, v)
		-- (Nor under the boulders along its sides, above.)
		local best = Kit.clear(points, u, 5, v) - 9
		for i = 0, 9 do
			local a = (if i % 2 == 0 then -1 else 1) * (40 + 22 * hash(i, 9))
			best = math.min(best, math.sqrt((u - a) ^ 2 + (v - 34 + i * 6) ^ 2) - 5)
		end
		return best
	end })
	-- (The way in's rails: dull, so they say nothing.)
	Kit.rails(out, D.stem, { from = -22, seed = 41, plain = true, colour = Deep.DULL })
	return out
end

-- How a fork is dressed: every track's rails, props and stream say what they say there. A sign that
-- isn't shown isn't there at all: plain dull rails, a bare rock mouth, no stream bed.
function Deep.fork(f: any): Out
	local out: Out = {}
	for i = 1, 3 do
		local e = D[i]
		local t = f.tracks[i]
		local colour = if not f.shown.rails then Deep.DULL elseif t.rails then "#eef4f8" else "#9a4a22"
		Kit.rails(out, e, { from = if i == 2 then 0 else 7, tieFrom = if i == 2 then 0 else 19, to = e.len + 22, seed = 42 + i, plain = true, colour = colour, sink = (i % 3) * 0.04 })
		if f.shown.rails then
			-- (Up close: a shine, or flakes of rust on the ground.)
			for k = 0, 4 do
				local u, y, v, yaw = Track.at(e, 22 + k * 9)
				local a = if k % 2 == 0 then -1 else 1
				local x, z = u + math.cos(yaw) * a * 2, v - math.sin(yaw) * a * 2
				if t.rails then
					box(out, "RailShine", "Block", x, y + 1.02, z, 0.2, 0.05, 6, "#ffffff", "Neon", { lod = "near", ry = yaw })
				else
					box(out, "RustFlake", "Block", x + math.cos(yaw) * a * 0.8, y + 0.1, z - math.sin(yaw) * a * 0.8, 1.6, 0.2, 2.6, "#7a3a1a", "Slate", { lod = "near", ry = yaw + k })
				end
			end
		end
		local u, _, v, yaw = Track.at(e, e.len)
		local list: Out = {}
		if f.shown.props then
			-- The first set of timber at the mouth: a fresh notch cut in each post, or split right through.
			for _, a in { -1, 1 } do
				local good = t.props
				box(list, "ForkPost", "Block", a * 6.9, 7.4, 1.6, 2.1, 15.6, 2.1, if good then Kit.WOOD else Kit.shade(Kit.WOOD2, 0.92), "Wood", { lod = "both", rz = if good then nil else a * 0.09 })
				box(list, "ForkBrace", "Block", a * 4.9, 13.4, 1.6, 1.1, 5, 1.1, Kit.WOOD2, "Wood", { lod = "near", rz = -a * 0.78 })
				if good then
					for k = 0, 1 do
						box(list, "Notch", "Block", a * 6.9, 7 + k * 1.7, 2.66, 2.16, 0.75, 0.16, "#ffe3a6", "Neon", { lod = "both" })
						box(list, "NotchCut", "Block", a * 6.9, 6.5 + k * 1.7, 2.66, 2.14, 0.2, 0.18, "#4a2c17", "Wood", { lod = "near" })
					end
				else
					for k = 0, 4 do
						box(list, "Crack", "Block", a * 6.9 + (k % 2 - 0.5) * 0.5 + a * (k - 2) * -0.13, 3.6 + k * 1.9, 2.7, 0.42, 2.3, 0.14, "#120a06", "SmoothPlastic", { lod = "both", rz = (if k % 2 == 0 then 0.32 else -0.32) + a * 0.09 })
					end
					Kit.boulder(list, a * 9.6, 0.7, 4.6, 1.9, ROCK[2], 260 + i * 5 + a)
				end
			end
			box(list, "ForkCap", "Block", 0, 16.1, 1.6, 18.4, 2, 2.2, if t.props then Kit.shade(Kit.WOOD, 1.06) else Kit.shade(Kit.WOOD2, 1), "Wood", { lod = "both", rz = if t.props then nil else 0.07 })
			if not t.props then
				box(list, "CapSplit", "Block", 1, 16, 2.75, 7, 0.4, 0.14, "#120a06", "SmoothPlastic", { lod = "near", rz = 0.2 })
				for k = 0, 3 do
					Kit.boulder(list, -5 + k * 3.4, 0.5, 6 + hash(k, i) * 4, 1.1 + hash(k, i + 3), ROCK[k % 4 + 1], 280 + k + i * 7)
				end
			end
		end
		Kit.place(out, list, u, 0, v, yaw)
		if f.shown.water then
			-- A stream bed along its left: running, or bone dry.
			local prev: { number }? = nil
			for s = 12, e.len + 6, 9 do
				local q = math.min(s, e.len)
				local x, _, z, w = Track.at(e, q)
				local d = s - q
				local here = { x - math.cos(w) * 5 - math.sin(w) * d, z + math.sin(w) * 5 - math.cos(w) * d }
				if prev then
					local p1, p2 = { prev[1], 0.12, prev[2] }, { here[1], 0.12, here[2] }
					if t.water then
						span(out, "Stream", "Block", p1, p2, 3, 0.3, "#2f9fc4", "Glass", { lod = "both", tag = "stream" }).d += 1.2
						span(out, "StreamGlint", "Block", { p1[1], 0.3, p1[3] }, { p2[1], 0.3, p2[3] }, 0.5, 0.1, "#c9f3ff", "Neon", { lod = "near", tag = "glint" }).d -= 3
					else
						span(out, "DryBed", "Block", p1, p2, 3, 0.16, "#b39a7e", "Sand", { lod = "both" }).d += 1.2
						span(out, "DryCrack", "Block", { p1[1], 0.17, p1[3] }, { p2[1], 0.17, p2[3] }, 0.24, 0.1, "#5d4b3b", "Slate", { lod = "near" }).d -= 2.5
					end
					for _, a in { -1, 1 } do
						local mx, mz = (p1[1] + p2[1]) / 2, (p1[3] + p2[3]) / 2
						Kit.boulder(out, mx + math.cos(w) * a * 2.1, 0.3, mz - math.sin(w) * a * 2.1, 0.75 + 0.5 * hash(s, i + a), ROCK[(s + a) % 4 + 1], s * 5 + i + a)
					end
				end
				prev = here
			end
		end
	end
	return out
end

-- ---- Birdie's workshop: the car under the beams ------------------------------------------------------------------------

local PINK = { "#7a4f6c", "#6b4460", "#875a78", "#734a66" }
Deep.CAR = { u = 4, y = 0, v = -6, yaw = HALF_PI } -- its nose toward -u, where the cart comes in
Deep.CAR_TOP = 9.2 -- the lowest beam's middle, clear of the car's crystals
Deep.CAR_HALF = { 9.4, 5.6 } -- the car's room on the floor, each side of its middle: no rock in it
Deep.CART = { s = 0, u = -34, v = 24 }
Deep.STEP_OUT = { u = -27, y = 0, v = 9, yaw = -HALF_PI + 0.45 } -- looking at the car, the cart clear of the camera behind
Deep.LINE_IN = { id = "in", len = 40, line = { { -62, 0, 24 }, { -22, 0, 24 } }, step = 40, things = {} }
Deep.LINE_OUT = { id = "out", len = 56, line = { { 4, 0, -6 }, { 60, 0, -6 } }, step = 56, things = {} }
builders.car = function()
	local out: Out = {}
	local R = Mine.ROOMS.car
	local points = {}
	for u = -60, 60, 8 do
		table.insert(points, { u, 0, if u < -18 then 24 else -6 })
	end
	Kit.cave(out, { hu = R.hu, hv = R.hv, low = 0, high = R.high, rock = PINK, cell = 18, seed = 17, floor = "#5c4152", flat = true }, points, { { -58, 0, 24 }, { 58, 0, -6 } })
	Kit.mouth(out, -58, 0, 24, HALF_PI, PINK, 95)
	Kit.mouth(out, 58, 0, -6, -HALF_PI, PINK, 96)
	Kit.rails(out, Deep.LINE_IN, { from = -18, seed = 51, plain = true })
	Kit.rails(out, Deep.LINE_OUT, { from = 12, to = 78, seed = 52, plain = true })
	for k = 0, 1 do
		box(out, "BufferTie", "Block", -20.6 + k * 0.4, 0.8 + k * 1.05, 24, 1.3, 1, 6.6, Kit.WOOD2, "Wood", { lod = "near", solid = true })
	end
	for _, a in { -1, 1 } do
		box(out, "ShopWall", "Block", 0, 12, a * 54, 124, 24, 2, PINK[1], "Slate", { lod = "both", solid = true, t = 1 })
		box(out, "ShopWall", "Block", a * 58, 12, 0, 2, 24, 116, PINK[1], "Slate", { lod = "both", solid = true, t = 1 })
	end
	local H = Kit.HUES
	-- The crystal that grew through it all: great stands round the car, one hanging over it.
	local stands = { { 30, -34, 26 }, { -24, -36, 22 }, { 4, -44, 30 }, { 42, 22, 20 }, { 14, 40, 24 }, { -44, -14, 18 }, { -8, 44, 15 } }
	for i, q in stands do
		Kit.crystals(out, q[1], 0, q[2], { -q[1] / 160, 1, -q[2] / 160 }, q[3], if i % 2 == 0 then H.violet else H.pink, 310 + i, 7, if i % 2 == 1 then 54 else 44, PINK[2])
	end
	Kit.crystals(out, 2, R.high - 4, -4, { 0.05, -1, 0.03 }, 18, H.pink, 330, 7, 50, PINK[2])
	for i = 0, 9 do
		local u, y, v = Kit.skin({ hu = R.hu, hv = R.hv, low = 0, high = R.high }, i / 10 + 0.05, 0.3 + 0.4 * hash(i, 8))
		local d = Kit.norm({ -u / R.hu, 0.1, -v / R.hv })
		if Kit.clear(points, u + d[1] * 8, y, v + d[3] * 8) > 15 then
			Kit.crystals(out, u + d[1] * 2, y, v + d[3] * 2, d, 9 + 4 * hash(i, 9), if i % 2 == 0 then H.pink else H.violet, 340 + i, 5, nil, PINK[3])
		end
	end
	-- What fell with the beams, heaped round the car (they rest on it), the way out left clear.
	for i = 0, 19 do
		local a = i / 20 * math.pi * 2
		local ru, rv = math.cos(a), math.sin(a)
		if not (ru > 0.86) and not (-ru * 0.6 + rv * 0.8 > 0.86) then -- (nor the way in to its door)
			-- (Low toward the way in, so the car's seen; high behind it.)
			local low = math.clamp(0.5 - 0.6 * (-ru * 0.6 + rv * 0.8), 0, 1)
			local k = 13.8 + 2.4 * hash(i, 11)
			local x, z = Deep.CAR.u + ru * k, Deep.CAR.v + rv * k * 0.95
			Kit.boulder(out, x, 0.4 + 2.4 * low, z, math.min(2.1 + 2.6 * low + 1.2 * hash(i, 12), Deep.carRoom(x, z) / 1.35), PINK[i % 4 + 1], 360 + i, true)
		end
	end
	-- Crystal chips and stones all over its floor.
	local function free(u: number, v: number): number
		local best = math.min(Deep.carRoom(u, v) - 9, Kit.clear(points, u, 5, v) - 5, if v > 41 and u > -40 and u < -4 then 0 else 9)
		for _, q in stands do
			best = math.min(best, math.sqrt((u - q[1]) ^ 2 + (v - q[2]) ^ 2) - q[3] * 0.5)
		end
		return best
	end
	Kit.strew(out, { hu = 50, hv = 46, seed = 64, floor = "#5c4152", rock = PINK, patches = 24, stones = 30, boards = 4, free = free })
	for i = 0, 25 do
		local u, v = (hash(i, 71) - 0.5) * 96, (hash(i, 72) - 0.5) * 84
		if free(u, v) > 3 then
			Kit.crystals(out, u, 0, v, { hash(i, 73) - 0.5, 1, hash(i, 74) - 0.5 }, 1.6 + 1.8 * hash(i, 75), if i % 2 == 0 then H.pink else H.violet, 380 + i, 3)
		end
	end
	-- Her workshop, as she left it.
	box(out, "ShopBench", "Block", -20, 3.6, 46, 16, 0.8, 4.4, Kit.WOOD3, "WoodPlanks", { lod = "both", solid = true })
	for _, a in { -1, 1 } do
		box(out, "ShopBenchSide", "Block", -20 + a * 7.2, 1.6, 46, 0.8, 3.3, 3.8, Kit.WOOD2, "WoodPlanks", { lod = "near", solid = true })
	end
	Kit.lantern(out, -25, 4, 46, false, Kit.LIGHT)
	box(out, "Vise", "Block", -16.5, 4.7, 44.8, 1.4, 1.3, 1.8, "#4d6b62", "Metal", { lod = "near" })
	rod(out, "ViseBar", { -17.6, 4.5, 43.8 }, { -15.4, 4.5, 43.8 }, 0.2, Kit.STEEL, "Metal", { lod = "near" })
	rod(out, "SpareWheel", { -8.6, 2.4, 47.4 }, { -8.6, 2.4, 48.6 }, 4.8, "#1b1d22", "SmoothPlastic", { lod = "near" })
	rod(out, "SpareRim", { -8.6, 2.4, 47.2 }, { -8.6, 2.4, 48.4 }, 3.3, "#b5562b", "Metal", { lod = "near" })
	rod(out, "SpareHub", { -8.6, 2.4, 47 }, { -8.6, 2.4, 48.2 }, 1, Kit.BRASS, "Metal", { lod = "near" })
	Kit.board(out, "NO SPITTING, NO SPEEDING\n(ONLY I GET TO SPEED)", -20, 11, 49.5, 15, 4, math.pi, "#4a2c1c", "#ffe7b0")
	Kit.barrel(out, -31.5, 0, 46, 1.1)
	Kit.crate(out, -35.6, 0, 45, 3.6, 0.3, "GEARS")
	Kit.crate(out, 22, 0, 34, 4, -0.2, "RIVETS")
	Kit.pick(out, -44, 0, 9, HALF_PI)
	for _, u in { -40, -14 } do
		Kit.lampPost(out, u, 0, 32, math.pi / 2, Kit.LIGHT)
	end
	return out
end

-- One of the beams over the car, about its own middle, along u: squared timber, iron-shod.
function Deep.beam(i: number): Out
	local out: Out = {}
	local L = Mine.BEAMS[i].len
	local T = Mine.BEAM
	box(out, "Beam", "Block", 0, 0, 0, L, T, T, if i % 3 == 0 then Kit.WOOD2 elseif i % 3 == 1 then Kit.WOOD3 else Kit.WOOD, "Wood", { lod = "both", solid = true })
	for _, a in { -1, 1 } do
		box(out, "BeamBand", "Block", a * (L / 2 - 2), 0, 0, 1, T + 0.22, T + 0.22, Kit.IRON, "Metal", { lod = "near" })
		box(out, "BeamBolt", "Ball", a * (L / 2 - 2), T / 2 + 0.12, 0, 0.5, 0.5, 0.5, Kit.STEEL, "Metal", { lod = "near" })
	end
	return out
end
-- Where it lies: { u, y, v, turn }, level up in the pile.
function Deep.beamAt(i: number, level: number): (number, number, number, number)
	local b = Mine.BEAMS[i]
	return Deep.CAR.u + b.u, Deep.CAR_TOP + level * Mine.BEAM, Deep.CAR.v + b.v, b.turn
end

-- What the lowest ones lie on: rock heaped under their ends.
-- How far (u, v) is from the room the car stands in (0 inside it).
function Deep.carRoom(u: number, v: number): number
	local H = Deep.CAR_HALF
	return math.sqrt(math.max(0, math.abs(u - Deep.CAR.u) - H[1]) ^ 2 + math.max(0, math.abs(v - Deep.CAR.v) - H[2]) ^ 2)
end
function Deep.rests(order: { number }, level: { number }): Out
	local out: Out = {}
	for _, i in order do
		if level[i] == 0 then
			local u, y, v, turn = Deep.beamAt(i, 0)
			for _, a in { -1, 1 } do
				-- (Under the end wherever there's most room beside the car, and no bigger than that room.)
				local x, z, room = 0, 0, -math.huge
				for back = 1, 7, 0.5 do
					local d = a * (Mine.BEAMS[i].len / 2 - back)
					local px, pz = u + math.cos(turn) * d, v - math.sin(turn) * d
					local free = Deep.carRoom(px, pz)
					if free > room and (room < 5 or back <= 3) then
						x, z, room = px, pz, free
					end
				end
				local top = y - Mine.BEAM / 2
				local size = math.clamp(room / 6.6, 0, 1)
				if size > 0.3 then
					Kit.boulder(out, x, top * 0.32, z, 4.6 * size, PINK[(i + a) % 4 + 1], 380 + i * 3 + a, true)
					box(out, "RestStone", "Block", x, top * 0.55, z, 4 * size, top * 0.9, 3.8 * size, Kit.shade(PINK[i % 4 + 1], 1.08), "Slate", { lod = "both", ry = i + a, solid = true })
				end
			end
		end
	end
	return out
end

-- ---- The ride out ----------------------------------------------------------------------------------------------------------

Deep.CHUNK = 28 -- studs of tunnel drawn at a time
Deep.WIDE, Deep.TALL = 15, 21
local C = Track.CLIMB.edges.up
Deep.CHUNKS = math.ceil(C.len / Deep.CHUNK)
local SEAMS = {
	{ rock = PINK, hue = "pink" },
	{ rock = { "#7a5844", "#6a4b3a", "#866350", "#735342" }, hue = "amber" },
	{ rock = { "#466a63", "#3b5b55", "#527a71", "#41635d" }, hue = "green" },
	{ rock = { "#4a5670", "#3f4a62", "#55627e", "#465169" }, hue = "blue" },
	{ rock = { "#6b4a94", "#5a3d80", "#7a57a6", "#634589" }, hue = "violet" },
	{ rock = { "#857262", "#786556", "#917d6c", "#7f6b5b" }, hue = "amber" },
}
-- A stretch of the climb, in the room's frame: the tunnel round it, its rails, what's on them. It runs
-- up through every gallery's rock on the way.
function Deep.chunk(k: number): Out
	local out: Out = {}
	local s0, s1 = (k - 1) * Deep.CHUNK, math.min(C.len, k * Deep.CHUNK)
	local seam = SEAMS[math.clamp(math.floor((s0 + s1) / 2 / C.len * #SEAMS) + 1, 1, #SEAMS)]
	local rock = seam.rock
	local W, T = Deep.WIDE, Deep.TALL
	local forks = nil
	for _, q in C.things do
		if q.k == "split" and q.s + Track.FORK.from < s1 + 24 and q.s + Track.FORK.to > s0 - 24 then
			forks = q
		end
	end
	-- The tunnel: two rings of rough blocks a stretch.
	for ring = 0, 1 do
		local s = s0 + (ring + 0.5) * Deep.CHUNK / 2
		local u, y, v, yaw, climb = Track.at(C, s)
		local list: Out = {}
		-- (Wider about a fork, by steps: one ring twice as wide as the next left a hole between them.)
		local past = if forks then math.max(forks.s + Track.FORK.from - s, s - forks.s - Track.FORK.to) else math.huge
		local wide = W + 10 * (1 - math.clamp((past + 6) / 30, 0, 1))
		for j = 0, 7 do
			local a = -0.32 + j / 7 * (math.pi + 0.64)
			local seed = k * 53 + ring * 17 + j
			local r = 1.05 + 0.12 * hash(seed, 1)
			local x, h = math.cos(a) * wide * r, 6 + math.sin(a) * (T - 6) * r
			local p = box(list, "Rock", "Block", x * 1.18, h + math.sin(a) * 3, (hash(seed, 2) - 0.5) * 3, 9.5, 13.5 + 3.5 * math.min(1, (wide - W) / 5), 18 + 7 * math.min(1, (wide - W) / 5), Kit.shade(rock[seed % 4 + 1], 0.88 + 0.2 * hash(seed, 3)), "Slate", { lod = "both" })
			p.rz = a + (hash(seed, 4) - 0.5) * 0.35
			p.rx = (hash(seed, 5) - 0.5) * 0.25
			p.ry = (hash(seed, 6) - 0.5) * 0.25
		end
		box(list, "TunnelFloor", "Block", 0, -2.4, 0, wide * 2.3, 3.6, 16.4, Kit.shade(rock[2], 0.75), "Slate", { lod = "both", rx = climb })
		for _, p in list do
			-- (Tipped with the climb.)
			p.y += -p.v * math.tan(climb)
		end
		Kit.place(out, list, u, y, v, yaw)
	end
	-- (Not where they part at a fork: Deep.split lays those.)
	local r0, r1 = s0, s1
	if forks then
		local f0, f1 = forks.s + Track.FORK.from, forks.s + Track.FORK.to
		if s0 < f0 then
			Kit.rails(out, C, { from = s0, to = math.min(s1, f0), seed = 70 + k, plain = true })
		end
		r0 = math.max(s0, f1)
	end
	if r0 < r1 then
		Kit.rails(out, C, { from = r0, to = r1, seed = 70 + k, plain = true })
	end
	local mid = (s0 + s1) / 2
	local u, y, v, yaw = Track.at(C, mid)
	if not forks then
		if k % 2 == 0 then
			Kit.timber(out, u, y - 0.6, v, yaw, 10.4, 15.5, { crack = k % 4 == 0 })
		end
		if k % 3 == 0 then
			local a = if k % 2 == 0 then 1 else -1
			local x, z = u + math.cos(yaw) * a * 11.5, v - math.sin(yaw) * a * 11.5
			Kit.crystals(out, x, y + 5, z, { -math.cos(yaw) * a, 0.5, math.sin(yaw) * a }, 7, Kit.HUES[seam.hue], 500 + k, 4, 40, rock[2])
		elseif k % 3 == 1 then
			local list: Out = {}
			Kit.lantern(list, -9.2, 13.6, 0, true, { range = 38, brightness = 1.5, colour = Kit.FLAME }, 1.2)
			box(list, "LanternArm", "Block", -10.6, 13.7, 0, 3.6, 0.5, 0.5, Kit.WOOD2, "Wood", { lod = "near" })
			Kit.place(out, list, u, y, v, yaw)
		end
	end
	for i, q in C.things do
		if q.s >= s0 and q.s < s1 then
			local x, h, z, w = Track.at(C, q.s)
			if q.k == "hammer" then
				Kit.stamp(out, x, h + 0.3, z, w, `up{i}`, 0)
			elseif q.k == "gap" then
				-- (The floor gone under it, and light coming up.)
				local gx, gh, gz, gw = Track.at(C, (q.s + q.e) / 2)
				box(out, "Chasm", "Block", gx, gh - 0.5, gz, Deep.WIDE * 1.9, 0.4, q.e - q.s - 1, "#0a0608", "SmoothPlastic", { lod = "both", ry = gw })
			elseif q.k == "split" then
				-- Two mouths: the client marks which way is sound (Deep.split).
				-- (The rock between them bends with the line.)
				for i, r in { { 4, 6, 18, 6 }, { 10, 8, 24, 9 }, { 17, 7, 24, 8 }, { 22, 5, 20, 6 } } do
					local ru, ry, rv, rw = Track.at(C, q.s + r[1])
					box(out, "SplitRock", "Block", ru, ry + 7, rv, r[2], r[3], r[4], rock[i % 4 + 1], "Slate", { lod = "both", ry = rw + (i % 2 - 0.5) * 0.16 })
				end
			end
		end
	end
	if k == Deep.CHUNKS then
		Deep.exit(out, rock)
	end
	return out
end
-- The dark behind the whole climb's rock (Kit.backing), there from its first stretch to its last.
function Deep.behind(): Out
	local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for s = 0, C.len, 6 do
		local u, y, v = Track.at(C, s)
		for i, q in { u, y, v } do
			lo[i], hi[i] = math.min(lo[i], q - 60), math.max(hi[i], q + 60)
		end
	end
	local out: Out = {}
	Kit.backing(out, lo, hi)
	return out
end
-- The top of the climb: the air shaft's boards from inside, the daylight blazing between them.
function Deep.exit(out: Out, rock: { string })
	local list: Out = {}
	local B = -13 -- the boards, past the end of the ride
	box(list, "Daylight", "Block", 0, 8, B - 3, 19, 19, 0.6, "#fff4d0", "Neon", { lod = "both", light = { range = 48, brightness = 2.6, colour = "#ffe9b8" } })
	box(list, "ExitFloor", "Block", 0, -2.4, -9, 34, 3.6, 18, Kit.shade(rock[2], 0.75), "Slate", { lod = "both" })
	for _, a in { -1, 1 } do
		span(list, "ExitRail", "Block", { a * 2, 0.62, 2 }, { a * 2, 0.62, B - 1 }, 0.42, 0.5, Kit.STEEL, "Metal", { lod = "both" })
		-- (Rock all round the frame, from the sides and over the top.)
		for i = 0, 3 do
			box(list, "ExitRock", "Block", a * (13.8 + hash(i, 201) * 1.6), 0.5 + i * 7, B - 0.6 - hash(i, 202) * 1.4, 11.5, 8.4, 7, Kit.shade(rock[(i + a) % 4 + 1], 0.95 + 0.15 * hash(i, 203)), "Slate", { lod = "both", ry = a * (0.1 + 0.2 * hash(i, 204)), rz = (hash(i, 205) - 0.5) * 0.16 })
			box(list, "ExitRock", "Block", a * (22 + hash(i, 206) * 2), 1 + i * 7.4, B + 2.5, 12, 9, 9, Kit.shade(rock[(i + 2) % 4 + 1], 0.85), "Slate", { lod = "both", ry = -a * 0.35 })
		end
		box(list, "ExitRock", "Block", a * 5.2, 19.6, B - 0.4, 12, 9.4, 7.4, Kit.shade(rock[a + 2], 1.02), "Slate", { lod = "both", rz = a * 0.1, ry = a * 0.12 })
		box(list, "ExitRock", "Block", a * 7, 27.5, B, 17, 9, 9, rock[2], "Slate", { lod = "both", rz = -a * 0.08 })
	end
	Kit.timber(list, 0, -0.6, B + 3.2, 0, 7.6, 14.4)
	for i = 0, 4 do
		box(list, "ExitBoard", "Block", (i % 2 - 0.5) * 0.8, 1.9 + i * 2.75, B + i % 2 * 0.2, 15.4, 1.75, 0.5, if i % 2 == 0 then "#8d6748" else "#a1764a", "WoodPlanks", { lod = "both", rz = (hash(i, 207) - 0.5) * 0.2 })
	end
	local u, y, v, yaw = Track.at(C, C.len)
	Kit.place(out, list, u, y, v, yaw)
end
-- A rock out of the roof, about its own middle.
function Deep.stone(i: number): Out
	local out: Out = {}
	Kit.boulder(out, 0, 1, 0, 2.2 + hash(i, 211) * 1.4, if i % 2 == 0 then "#6a5950" else "#7a675b", 720 + i)
	for _, p in out do
		p.n = "FallStone"
	end
	return out
end
-- A fork on the climb, dressed, in the room's frame: `good` "L" or "R". The good way's props are notched,
-- its rails bright, and it runs on round the rock to meet the line again; the other's are cracked and
-- rusty, and it's come down.
function Deep.split(q: any, good: string): Out
	local out: Out = {}
	local F = Track.FORK
	local bad = if good == "L" then "R" else "L"
	Kit.rails(out, C, { from = q.s + F.from, to = q.s + F.to, seed = 90, plain = true, pick = good, colour = "#eef4f8" })
	-- (The rusty pair starts where it's clear of the bright one, its sleepers where theirs are.)
	Kit.rails(out, C, { from = q.s + F.from + 5, to = q.s + 1, tieFrom = q.s + F.from + 14, seed = 91, plain = true, pick = bad, colour = "#9a4a22", sink = 0.04 })
	for _, pick in { "L", "R" } do
		local ok = pick == good
		local a = if pick == "L" then -1 else 1
		local list: Out = {}
		for _, b in { -1, 1 } do
			box(list, "SplitPost", "Block", b * 7, 7, 0, 1.7, 15, 1.7, if ok then Kit.WOOD else Kit.shade(Kit.WOOD2, 0.9), "Wood", { lod = "both", rz = if ok then nil else b * 0.1 })
			for k = 0, if ok then 1 else 3 do
				if ok then
					box(list, "Notch", "Block", b * 7, 6.4 + k * 1.7, 0.86, 1.76, 0.8, 0.16, "#ffe3a6", "Neon", { lod = "both" })
				else
					box(list, "Crack", "Block", b * 7 + (k % 2 - 0.5) * 0.4, 3.8 + k * 2, 0.92, 0.4, 2.3, 0.14, "#120a06", "SmoothPlastic", { lod = "both", rz = if k % 2 == 0 then 0.35 else -0.35 })
				end
			end
		end
		box(list, "SplitCap", "Block", 0, 15.2, 0, 17.4, 1.7, 1.8, if ok then Kit.shade(Kit.WOOD, 1.06) else Kit.WOOD2, "Wood", { lod = "both", rz = if ok then nil else a * 0.08, light = if ok then nil else { range = 26, brightness = 0.9, colour = "#d9b08a" } })
		if ok then
			Kit.lantern(list, a * 5, 13.4, -1.6, true, { range = 26, brightness = 1.4, colour = Kit.FLAME }, 1)
		else
			box(list, "SplitGlow", "Block", 0, 8, -15, 12.6, 15, 0.6, "#050304", "SmoothPlastic", { lod = "both" })
			for k = 0, 5 do
				Kit.boulder(list, -4 + k * 1.7, 1 + (k % 3) * 1.6, -11 - k % 2 * 2, 2.8, "#6b5b52", 640 + k)
			end
			-- (Solid behind, for whoever's going by on the other side.)
			box(list, "SplitFill", "Block", a * 0.6, 8, -20.6, 12.4, 24, 10, "#5d4f48", "Slate", { lod = "both", ry = a * 0.04 })
		end
		local u, y, v = Track.on(C, q.s, pick)
		local _, _, _, yaw = Track.at(C, q.s)
		Kit.place(out, list, u, y, v, yaw)
	end
	return out
end
-- What's coming down behind: a wall of tumbling rock, about the rails, facing up the line (-v).
function Deep.fall(): Out
	local out: Out = {}
	for i = 0, 21 do
		local a, h = (hash(i, 1) - 0.5) * 27, hash(i, 2) * 19
		Kit.boulder(out, a, h, hash(i, 3) * 10, 5 + 4 * hash(i, 4), if i % 3 == 0 then "#6a5950" else "#594a43", 670 + i)
	end
	for i = 0, 4 do
		span(out, "FallBeam", "Block", { -10 + i * 5, 2 + i, 2 }, { -6 + i * 4, 12 - i, -3 }, 1.3, 1.3, Kit.WOOD2, "Wood", { lod = "near" })
	end
	box(out, "FallDark", "Block", 0, 9, 12, 34, 28, 1, "#0a0706", "SmoothPlastic", { lod = "both" })
	return out
end
builders.climb = function()
	return {}
end

function Deep.pieces(id: string): Out
	return builders[id]()
end

return Deep
