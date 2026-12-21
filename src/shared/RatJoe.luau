--!strict
-- Rat Joe: the boss of Joe's Cistern under Meridian (shared/Sewer; client/RatJoe runs the fight).
-- A fat sewer rat as tall as a house, standing on his junk heap in a tatty green waistcoat, a
-- crumpled top hat and a gold chain, one gold tooth, a scar over his eye. Kegan's idea
-- (2026-12-14): you beat him with your car: drift through a bomb and it flies at him.
--
-- The fight (Kegan picked these rules): six bombs on glowing pads round the drift ring; drift
-- through one (hold drift going fast) and it flies at Joe. HITS hits and he runs off down a drain
-- and his vault opens. He throws garbage bags at you; a red ring shows where each will land, and
-- one that lands on your car spins it out. He gets faster after every two hits.
--
-- Plain data and arithmetic, so the tests and previews can use it.

local RatJoe = {}

RatJoe.NAME = "RAT JOE"
RatJoe.HITS = 6
RatJoe.PAD_REACH = 7 -- studs from a pad's middle that a drifting car picks its bomb up
RatJoe.PAD_BACK = 5 -- seconds before a pad's bomb is back
RatJoe.BOMB_FLIGHT = 1.0 -- seconds a bomb flies to Joe
RatJoe.BAG_HIT = 7 -- studs from where a bag lands that it catches a car
RatJoe.HEIGHT = 25 -- about how tall he stands

-- Each phase (by hits taken): seconds between throws, bags a throw, seconds a bag is in the air.
RatJoe.PHASES = {
	{ every = 3.2, bags = 1, flight = 1.7 },
	{ every = 2.4, bags = 2, flight = 1.45 },
	{ every = 1.7, bags = 3, flight = 1.2 },
}
function RatJoe.phase(hits: number): { every: number, bags: number, flight: number }
	return RatJoe.PHASES[math.clamp(math.floor(hits / 2) + 1, 1, #RatJoe.PHASES)]
end

-- The rematch (Kegan's approved plan, 2026-12-18: after Gus's eight pages Joe comes back to guard
-- the King's Crown room): more hits to beat him, more bags thrown faster from the start, and he's
-- opened the big pipes: the cistern floods, and if it fills before he's beaten he heals up, the
-- water drains and he comes again.
RatJoe.REMATCH = {
	hits = 8,
	flood = 150, -- seconds till the cistern's full
	floodH = 3.4, -- studs the water rises over the floor
	phases = {
		{ every = 2.6, bags = 2, flight = 1.5 },
		{ every = 2.0, bags = 3, flight = 1.3 },
		{ every = 1.5, bags = 4, flight = 1.15 },
		{ every = 1.2, bags = 5, flight = 1.0 },
	},
}
function RatJoe.rematchPhase(hits: number): { every: number, bags: number, flight: number }
	local list = RatJoe.REMATCH.phases
	return list[math.clamp(math.floor(hits / 2) + 1, 1, #list)]
end

-- Where a bag aims: where the car will be when it lands (its velocity times the flight, a bit
-- short so a car that keeps going gets away), spread round it for a throw of several.
function RatJoe.aim(px: number, pz: number, vx: number, vz: number, flight: number, k: number, n: number): (number, number)
	local lead = 0.8
	local x, z = px + vx * flight * lead, pz + vz * flight * lead
	if n > 1 then
		local a = (k - 1) / n * math.pi * 2
		x += math.cos(a) * 11
		z += math.sin(a) * 11
	end
	return x, z
end

-- Whether a car at (px, pz) is caught by a bag landing at (bx, bz).
function RatJoe.caught(px: number, pz: number, bx: number, bz: number): boolean
	return (px - bx) ^ 2 + (pz - bz) ^ 2 <= RatJoe.BAG_HIT * RatJoe.BAG_HIT
end

-- A bomb's height over the straight line from pad to Joe at t (0..1) of its flight: a lob.
function RatJoe.lob(t: number, span: number): number
	return 4 * t * (1 - t) * math.clamp(span * 0.35, 12, 40)
end

-- ---- The model ----------------------------------------------------------------------------------
-- Pieces in Joe's own frame: feet at y 0, facing +z, x to his left. Each has a group (the part of
-- him it moves with: body, head, armL, armR, legL, legR, tail, hat) and a pivot for that group.
-- s: "Egg" (a sphere stretched to the size), "Ball", "Block", "Cylinder" (axis along x), "Wedge".
-- rx/ry/rz: CFrame.Angles(rx, ry, rz).

type Piece = { [string]: any }

local FUR = "#6b5a52"
local FUR_DARK = "#4e403a"
local FUR_LIGHT = "#8a776c"
local BELLY = "#c9b39b"
local PINK = "#e39a9a"
local PINK_DARK = "#c77878"
local VEST = "#2e5e3a"
local VEST_DARK = "#1f3f27"
local GOLD = "#e8b33a"
local HAT = "#2a2828"
local BAND = "#b3262a"
local WHITE = "#f5f1e6"
local INK = "#141414"

RatJoe.PIVOTS = {
	body = { 0, 6, 0 },
	head = { 0, 16.8, 0.6 },
	hat = { 0, 16.8, 0.6 },
	armL = { 5.4, 14.6, 0.6 },
	armR = { -5.4, 14.6, 0.6 },
	legL = { 3.6, 6.5, 0.4 },
	legR = { -3.6, 6.5, 0.4 },
	tail = { 0, 4.6, -4.2 },
}

function RatJoe.model(): { Piece }
	local out: { Piece } = {}
	local function add(group: string, s: string, x: number, y: number, z: number, w: number, h: number, d: number, c: string, m: string?, extra: { [string]: any }?)
		local p: Piece = { g = group, s = s, x = x, y = y, z = z, w = w, h = h, d = d, c = c, m = m or "SmoothPlastic" }
		if extra then
			for k, v in extra do
				p[k] = v
			end
		end
		table.insert(out, p)
		return p
	end
	-- Body: a big round middle, a paler belly showing through the open waistcoat, broad hips.
	add("body", "Egg", 0, 6, -0.3, 10.4, 6.4, 8.4, FUR, "Fabric")
	add("body", "Egg", 0, 10.6, 0, 11, 13, 9, FUR, "Fabric")
	add("body", "Egg", 0, 9.4, 2.9, 8, 9.6, 4.2, BELLY, "Fabric")
	-- The waistcoat: over the back and sides, open down the front, with a dark hem and gold buttons.
	add("body", "Egg", 0, 11.2, -0.5, 11.5, 11, 8.8, VEST, "Fabric")
	add("body", "Egg", 0, 7.3, -0.5, 11.2, 2.2, 8.6, VEST_DARK, "Fabric")
	for _, side in { -1, 1 } do
		add("body", "Egg", side * 4.3, 11.6, 2.6, 2.8, 9.2, 3.2, VEST, "Fabric", { ry = side * 0.5 })
		add("body", "Egg", side * 3.1, 15.2, 2.6, 3.2, 2.0, 2.6, VEST_DARK, "Fabric", { rz = side * 0.6 })
	end
	for k = 0, 2 do
		add("body", "Ball", 4.0, 13 - k * 2.2, 3.85, 0.7, 0.7, 0.7, GOLD, "Metal")
	end
	-- A patch on the waistcoat's side.
	add("body", "Block", -5.3, 10, 0.6, 0.3, 2.2, 2.2, "#6b4a2b", "Fabric", { ry = -0.2 })
	-- The gold chain round his neck and its big medallion.
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		add("body", "Ball", math.cos(a) * 3.7, 15.6 - math.sin(a) * 0.5 + (if math.sin(a) > 0 then 0 else 0.3), 0.7 + math.sin(a) * 3.1, 0.85, 0.85, 0.85, GOLD, "Metal")
	end
	add("body", "Cylinder", 0, 13.6, 4.75, 0.35, 2.4, 2.4, GOLD, "Metal", { ry = math.pi / 2 })
	add("body", "Block", 0, 13.6, 4.95, 0.6, 1.3, 0.12, "#9a7420", "Metal")
	-- Fur tufts on the shoulders.
	for _, side in { -1, 1 } do
		for k = 0, 2 do
			add("body", "Wedge", side * (4.6 + k * 0.5), 16 - k * 0.7, -1.6 + k * 0.6, 0.8, 1.4, 1.2, FUR_DARK, "Fabric", { ry = side * 1.2, rx = -0.3 })
		end
	end

	-- Head: a round skull, a long snout with a pink nose, cheeks, buck teeth (one gold), angry
	-- eyes under heavy brows, a scar, big round ears, whiskers.
	add("head", "Egg", 0, 19.6, 1, 7.2, 6.6, 7.6, FUR, "Fabric")
	add("head", "Egg", 0, 18.6, 4.6, 4.8, 3.9, 6.2, FUR, "Fabric")
	add("head", "Egg", 0, 18.7, 7.4, 3.2, 2.7, 3.2, FUR_LIGHT, "Fabric")
	add("head", "Ball", 0, 19.15, 8.75, 1.35, 1.35, 1.35, PINK, "SmoothPlastic")
	for _, side in { -1, 1 } do
		add("head", "Egg", side * 2.2, 18.1, 4.4, 3.0, 2.6, 3.2, FUR_LIGHT, "Fabric")
		-- Eyes: whites, black pupils looking forward, a glint.
		add("head", "Egg", side * 1.95, 20.6, 4.15, 1.8, 2.1, 1.1, WHITE, "SmoothPlastic", { ry = side * 0.35 })
		add("head", "Ball", side * 1.9, 20.45, 4.62, 0.95, 0.95, 0.95, INK, "SmoothPlastic")
		add("head", "Ball", side * 1.72, 20.75, 5.0, 0.3, 0.3, 0.3, "#ffffff", "Neon")
		-- Brows, low at the middle: cross.
		add("head", "Block", side * 1.95, 21.85, 4.35, 2.3, 0.55, 0.7, FUR_DARK, "Fabric", { rz = side * 0.38 })
		-- Ears: a dark rim, a pink inside, turned a little out.
		add("head", "Cylinder", side * 3.7, 23.3, 0.1, 0.7, 5.2, 5.2, FUR_DARK, "Fabric", { ry = math.pi / 2 + side * 0.35, rz = 0 })
		add("head", "Cylinder", side * 3.82, 23.3, 0.45, 0.4, 3.8, 3.8, PINK, "SmoothPlastic", { ry = math.pi / 2 + side * 0.35 })
		-- Whiskers: three each side, fanned.
		for k = -1, 1 do
			add("head", "Block", side * 3.8, 18.9 + k * 0.45, 7.4, 5.2, 0.12, 0.12, "#e8e2d4", "SmoothPlastic", { ry = side * -0.28, rz = side * k * 0.16 })
		end
	end
	-- A notch bitten out of his left ear (a dark wedge on its rim).
	add("head", "Wedge", 4.25, 25.3, 0.0, 0.8, 1.1, 1.0, "#1b1514", "Fabric", { rx = math.pi })
	-- Buck teeth (his left one gold) and the line of his mouth.
	add("head", "Block", 0.48, 16.95, 7.15, 0.85, 1.5, 0.45, GOLD, "Metal")
	add("head", "Block", -0.48, 16.95, 7.15, 0.85, 1.5, 0.45, "#f4efe2", "SmoothPlastic")
	add("head", "Block", 0, 17.75, 7.35, 2.8, 0.28, 0.7, "#2a1d1a", "SmoothPlastic")
	add("head", "Egg", 0, 16.9, 5.9, 3.2, 1.6, 3.0, FUR_LIGHT, "Fabric")
	-- The scar over his right eye.
	add("head", "Block", -2.1, 21.0, 4.8, 0.32, 2.6, 0.2, PINK_DARK, "SmoothPlastic", { rz = 0.42 })
	-- A tuft on top, poking out under the hat.
	for k = -1, 1 do
		add("head", "Wedge", k * 0.8, 23.0, 3.2, 0.7, 1.4, 1.0, FUR_DARK, "Fabric", { rz = k * 0.3 })
	end

	-- His crumpled top hat, tipped back and to one side, with a red band and a patch.
	local tilt = { rz = -0.18, rx = -0.12 }
	add("hat", "Cylinder", 0.5, 23.3, 0, 0.45, 7, 7, HAT, "Fabric", { rz = math.pi / 2 + tilt.rz, rx = tilt.rx })
	add("hat", "Cylinder", 0.85, 26.0, -0.3, 5.0, 4.8, 4.8, HAT, "Fabric", { rz = math.pi / 2 + tilt.rz, rx = tilt.rx })
	add("hat", "Cylinder", 0.62, 24.1, -0.1, 1.0, 4.95, 4.95, BAND, "Fabric", { rz = math.pi / 2 + tilt.rz, rx = tilt.rx })
	add("hat", "Block", 1.5, 26.2, 2.2, 1.3, 1.3, 0.2, "#4a4040", "Fabric", { rz = 0.3, rx = tilt.rx })
	add("hat", "Wedge", 1.2, 28.5, -0.6, 4.6, 0.6, 2.0, HAT, "Fabric", { rz = tilt.rz, rx = 0.25 })

	-- Arms: a fat upper arm, a forearm bent forward, a pink paw with four claws.
	for _, side in { 1, -1 } do
		local g = if side > 0 then "armL" else "armR"
		add(g, "Egg", side * 6.6, 12.6, 1.0, 3.2, 6.2, 3.2, FUR, "Fabric", { rz = side * 0.35 })
		add(g, "Egg", side * 7.5, 12.6, 1.0, 3.4, 4.2, 3.4, VEST, "Fabric", { rz = side * 0.35 })
		add(g, "Egg", side * 7.7, 9.1, 2.7, 2.7, 5.6, 2.7, FUR, "Fabric", { rx = -0.6 })
		add(g, "Egg", side * 7.9, 7.0, 4.2, 2.5, 2.0, 2.7, PINK, "SmoothPlastic")
		for k = 0, 3 do
			add(g, "Egg", side * (7.9 + (k - 1.5) * 0.55), 6.4, 5.45, 0.45, 0.45, 1.2, "#f3e6dc", "SmoothPlastic", { rx = 0.5 })
		end
	end
	-- Legs: a thick thigh, a shin, a long pink foot with toes.
	for _, side in { 1, -1 } do
		local g = if side > 0 then "legL" else "legR"
		add(g, "Egg", side * 3.7, 4.3, 0.8, 4.8, 5.6, 6.2, FUR, "Fabric")
		add(g, "Egg", side * 3.9, 1.9, -0.4, 2.7, 4.0, 2.7, FUR, "Fabric")
		add(g, "Egg", side * 3.9, 0.7, 2.3, 3.1, 1.4, 6.6, PINK, "SmoothPlastic")
		for k = -1, 1 do
			add(g, "Ball", side * 3.9 + k * 0.9, 0.55, 5.4, 0.85, 0.85, 0.85, PINK, "SmoothPlastic")
		end
	end
	-- Tail: a long pink tail in tapering pieces, out behind him along the ground and curling up
	-- at the tip. Each piece runs from one point of the curve to the next.
	local pts = {}
	for k = 0, 13 do
		local t = k / 13
		local x = math.sin(t * math.pi * 1.3) * 5.5
		local z = -4.4 - t * 20
		local y = 4.4 - math.min(t, 0.45) * 8.6 + math.max(0, t - 0.6) ^ 2 * 22
		table.insert(pts, { x, y, z })
	end
	for k = 1, #pts - 1 do
		local p0, p1 = pts[k], pts[k + 1]
		local dx, dy, dz = p1[1] - p0[1], p1[2] - p0[2], p1[3] - p0[3]
		local len = math.sqrt(dx * dx + dy * dy + dz * dz)
		local r = 1.2 - k * 0.075
		add("tail", "Cylinder", (p0[1] + p1[1]) / 2, (p0[2] + p1[2]) / 2, (p0[3] + p1[3]) / 2, len + r * 0.9, r * 2, r * 2, if k % 4 == 0 then PINK_DARK else PINK, "SmoothPlastic", { ry = math.atan2(-dz, dx), rz = math.asin(dy / len) })
		-- A ball at each joint, so the bends stay round.
		add("tail", "Ball", p1[1], p1[2], p1[3], r * 1.95, r * 1.95, r * 1.95, PINK, "SmoothPlastic")
	end
	return out
end

-- The junk heap he stands on: in the arena's frame (y over its floor), seeded.
function RatJoe.heap(radius: number): { Piece }
	local out: { Piece } = {}
	local s = 11
	local function rnd(): number
		s = (s * 16807) % 2147483647
		return s / 2147483647
	end
	local colours = { "#8a5530", "#2f3436", "#3d6fb0", "#b03d3d", "#2e5e3a", "#d6a640", "#5b5b5b", "#e0e0e0" }
	local mats = { "CorrodedMetal", "Metal", "SmoothPlastic", "SmoothPlastic", "Metal", "Metal", "Rubber", "SmoothPlastic" }
	-- The mound itself: three stacked rough discs.
	for k = 0, 2 do
		table.insert(out, { s = "Cylinder", x = 0, y = 1.2 + k * 1.8, z = 0, w = 2.6, h = (radius - k * 4.5) * 2, d = (radius - k * 4.5) * 2, rz = math.pi / 2, c = if k == 0 then "#3a3530" else "#4a443c", m = "Slate", solid = true })
	end
	-- Junk on and round it: drums, crates, tyres, a fridge, a shopping trolley, a bathtub, signs.
	for i = 1, 46 do
		local a = rnd() * math.pi * 2
		local d = 8.5 + rnd() * (radius - 7.5)
		local y = math.max(0.6, 6.4 - d * 0.33) + rnd() * 1.4
		local kind = i % 6
		local c = colours[1 + (i * 3) % #colours]
		local m = mats[1 + (i * 3) % #mats]
		local p: Piece
		if kind == 0 then
			p = { s = "Cylinder", w = 3.2, h = 2.4, d = 2.4, c = c, m = m, detail = "drum" }
		elseif kind == 1 then
			p = { s = "Block", w = 2.4 + rnd() * 2, h = 1.8 + rnd() * 1.6, d = 2.4 + rnd() * 2, c = "#7a5a3a", m = "WoodPlanks" }
		elseif kind == 2 then
			p = { s = "Cylinder", w = 0.9, h = 2.8, d = 2.8, c = "#1b1b1b", m = "Rubber" }
		elseif kind == 3 then
			p = { s = "Block", w = 2.2, h = 4.2, d = 2.2, c = "#cfd3cf", m = "SmoothPlastic", detail = "fridge" }
		elseif kind == 4 then
			p = { s = "Block", w = 3.4, h = 0.25, d = 2.0, c = c, m = "Metal" }
		else
			p = { s = "Egg", w = 2.6, h = 2.0, d = 2.6, c = "#1f1f1f", m = "SmoothPlastic" }
		end
		p.x, p.y, p.z = math.cos(a) * d, y, math.sin(a) * d
		p.rx, p.ry, p.rz = rnd() * 0.8 - 0.4, rnd() * math.pi * 2, rnd() * 0.8 - 0.4
		p.solid = false
		table.insert(out, p)
	end
	return out
end

return RatJoe
