--!strict
-- The crater jump's timber track (shared/CraterJump has its line): the run-up on trestles from the car
-- park's far end to the kicker, and the landing track through the gap in the far rim down to the road.
-- As spots for client/Farmland, their pieces carrying their real heights (the spots sit at y = SINK).

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Island = shared("Island")
local Kit = shared("IslandKit")
local Ember = shared("IslandEmber")
local Jump = shared("CraterJump")

local Track = {}

type Piece = { [string]: any }
type Out = { Piece }
type Point = { x: number, y: number, z: number, tx: number, tz: number, s: number }

local SINK = 0.6
local PLANKS = { "#a87a4c", "#9a6e43", "#b08353" }
local BEAM = "#5a4330"
local LEG = "#6b4f36"
local WHITE, ORANGE, DARK = "#f4f4f0", "#ff6a1c", "#22242a"
local THICK = 0.7

-- The point o studs to the left of the track at p, by up over its boards.
local function at(p: Point, o: number, up: number): { number }
	return { p.x + p.tz * o, p.y + up, p.z - p.tx * o }
end
-- The track d studs along, between its points.
local function pointAt(line: { Point }, d: number): Point
	for k = 1, #line - 1 do
		local a, b = line[k], line[k + 1]
		if d <= b.s or k == #line - 1 then
			local t = math.clamp((d - a.s) / (b.s - a.s), 0, 1)
			local tx, tz = a.tx + (b.tx - a.tx) * t, a.tz + (b.tz - a.tz) * t
			local m = math.sqrt(tx * tx + tz * tz)
			return { x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t, z = a.z + (b.z - a.z) * t, tx = tx / m, tz = tz / m, s = d }
		end
	end
	return line[#line]
end

-- Half its width there: the run-up starts as wide as the far track, by the benches, and opens out.
local function wide(line: { Point }, p: Point): number
	return if line == Jump.UP then Jump.HALF + (Jump.WIDE - Jump.HALF) * math.clamp((p.s - 4) / 22, 0, 1) else Jump.HALF
end

-- The boards: one skin with its corners shared (Ember.slab3), a shade lighter or darker every few studs.
local function deck(out: Out, line: { Point }, lands: boolean)
	local H = Jump.HALF
	if lands then
		-- (On past where its middle meets the road, for the side that gets there last.)
		line = table.clone(line)
		local j = line[#line]
		for i = 1, 5 do
			table.insert(line, { x = j.x + j.tx * 3 * i, y = j.y, z = j.z + j.tz * 3 * i, tx = j.tx, tz = j.tz, s = j.s + 3 * i })
		end
	end
	local function quad(k: number, p: { number }, q: { number }, r: { number }, s: { number })
		local c = PLANKS[(k * 7) % 3 + 1]
		Ember.slab3(out, p, q, r, "both", "JumpDeck", c, "WoodPlanks")
		Ember.slab3(out, p, r, s, "both", "JumpDeck", c, "WoodPlanks")
	end
	local function onRoad(p: { number }): boolean
		local e = Island.ember(p[1], p[3], Island.EMBER.half - 0.4)
		return #e > 0 and math.abs(e[1].y - p[2]) < 4
	end
	local met: { [number]: number } = {} -- the length each line of the boards met the road in: none past it
	for k = 1, #line - 1 do
		local a, b = line[k], line[k + 1]
		if not lands then
			local h, j = wide(line, a), wide(line, b)
			quad(k, at(a, h, 0), at(a, -h, 0), at(b, -j, 0), at(b, j, 0))
		elseif next(met) == nil and not (onRoad(at(b, H, 0)) or onRoad(at(b, -H, 0)) or onRoad(at(b, 0, 0))) then
			quad(k, at(a, H, 0), at(a, -H, 0), at(b, -H, 0), at(b, H, 0))
		else
			-- Where it meets the road: lengths side by side, each cut at the road's edge.
			for i = -6, 5 do
				local o0, o1 = i * H / 6, (i + 1) * H / 6
				local function till(o: number): number
					local was = met[o]
					if was and was < k then
						return 0
					end
					local t = 0
					while t < 1 do
						local m = at({ x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t, z = a.z + (b.z - a.z) * t, tx = a.tx, tz = a.tz, s = 0 }, o, 0)
						if onRoad(m) then
							met[o] = k
							break
						end
						t += 0.05
					end
					return math.min(t, 1)
				end
				local t0, t1 = till(o0), till(o1)
				local function along(o: number, t: number): { number }
					local p, q = at(a, o, 0), at(b, o, 0)
					return { p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t, p[3] + (q[3] - p[3]) * t }
				end
				if t0 > 0.05 and t1 > 0.05 then
					quad(k, along(o1, 0), along(o0, 0), along(o0, t0), along(o1, t1))
				elseif t0 > 0.05 or t1 > 0.05 then
					local p = if t0 > t1 then along(o0, t0) else along(o1, t1)
					Ember.slab3(out, along(o1, 0), along(o0, 0), p, "both", "JumpDeck", PLANKS[(k * 7) % 3 + 1], "WoodPlanks")
				end
			end
		end
	end
end

-- Along both edges: the long beam under the boards, and a rail on posts that keeps a car on.
local function edges(out: Out, line: { Point }, from: number, till: number)
	for k = 1, #line - 1 do
		local a, b = line[k], line[k + 1]
		local H, J = wide(line, a), wide(line, b)
		for _, e in { -1, 1 } do
			if line == Jump.DOWN and b.s > line[#line].s - 17 then
				continue
			end
			Kit.span(out, "JumpBeam", "Block", at(a, e * (H - 0.5), -THICK - 0.7), at(b, e * (J - 0.5), -THICK - 0.7), 0.8, 1.4, BEAM, "Wood", { lod = "near" })
			if a.s >= from and b.s <= till then
				Kit.span(out, "JumpRail", "Block", at(a, e * (H - 0.35), 1.9), at(b, e * (J - 0.35), 1.9), 0.35, 0.8, WHITE, "Wood", { lod = "near", solid = true })
				Kit.span(out, "JumpKerb", "Block", at(a, e * (H - 0.35), 0.35), at(b, e * (J - 0.35), 0.35), 0.5, 0.7, ORANGE, "Wood", { lod = "near", solid = true })
				if k % 2 == 0 then
					local p = at(a, e * (H - 0.35), 0)
					Kit.box(out, "JumpPost", "Block", p[1], p[2] + 1.3, p[3], 0.6, 2.8, 0.6, BEAM, "Wood", { lod = "near", ry = math.atan2(a.tx, a.tz) })
				end
			end
		end
	end
end

type Bent = { p: Point, half: number, under: number, tall: number, feet: { [number]: { number } } }

-- Where what holds it up stands: a pair of raked legs every 12 or 16 studs, down into the slope.
local function bents(line: { Point }): { Bent }
	local out = {}
	local all = line[#line].s
	local gap = if line == Jump.UP then 16 else 12
	for i = 0, math.floor((all - 2) / gap) do
		local p = pointAt(line, math.min(1.5 + i * gap, all - 1))
		local H = wide(line, p)
		local under = -THICK - 1.4
		-- (None out on the road.)
		local near = false
		for _, o in { -H, 0, H } do
			local c = at(p, o, 0)
			for _, e in Island.ember(c[1], c[3], Island.EMBER.half + 1.5) do
				near = near or math.abs(e.y - p.y) < 6
			end
		end
		if near then
			continue
		end
		local feet = {}
		local tall = 0
		for _, e in { -1, 1 } do
			local foot = at(p, e * (H - 1), 0)
			for _ = 1, 3 do
				local drop = math.max(0, p.y + under - Island.sample(foot[1], foot[3]).h)
				foot = at(p, e * (H - 1 + drop * 0.14), 0)
			end
			local g = Island.sample(foot[1], foot[3]).h - 1
			foot[2] = g
			feet[e] = foot
			tall = math.max(tall, p.y + under - g)
		end
		table.insert(out, { p = p, half = H, under = under, tall = tall, feet = feet })
	end
	return out
end

-- Whether (x, z) is within `room` studs of one of the run-up's feet: nothing grows there (shared/IslandJungle).
local stood: { { number } }? = nil
function Track.foot(x: number, z: number, room: number): boolean
	local all = stood
	if not all then
		all = {}
		for _, b in bents(Jump.UP) do
			table.insert(all :: any, b.feet[-1])
			table.insert(all :: any, b.feet[1])
		end
		stood = all
	end
	for _, f in all :: any do
		if (f[1] - x) ^ 2 + (f[3] - z) ^ 2 < room * room then
			return true
		end
	end
	return false
end

-- The legs, tied and braced.
local function trestles(out: Out, line: { Point })
	for _, b in bents(line) do
		local p, H, under, tall, feet = b.p, b.half, b.under, b.tall, b.feet
		local l, r = at(p, 1 - H, under), at(p, H - 1, under)
		Kit.span(out, "JumpCap", "Block", at(p, -H, under - 0.5), at(p, H, under - 0.5), 1, 1, BEAM, "Wood", { lod = "near" })
		local girth = 1.1 + math.min(tall, 140) / 140 * 1.1 -- stouter the taller
		if tall > 1.6 then
			for e, top in { [-1] = l, [1] = r } do
				if top[2] - feet[e][2] > 1 then
					Kit.span(out, "JumpLeg", "Block", feet[e], top, girth, girth, LEG, "Wood", { lod = "both", solid = true })
				end
			end
			local function part(e: number, t: number): { number }
				local a, b = feet[e], if e < 0 then l else r
				return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
			end
			if tall > 7 then
				-- Crossed braces, in tiers with a tie between them where it's tall.
				local tiers = math.max(1, math.floor(tall / 34 + 0.5))
				for i = 1, tiers do
					local lo, hi = 0.94 * (i - 1) / tiers, 0.94 * i / tiers
					lo = if i == 1 then 0.12 else lo
					Kit.span(out, "JumpBrace", "Block", part(-1, lo), part(1, hi), 0.5, 0.8, LEG, "Wood", { lod = "near" })
					Kit.span(out, "JumpBrace", "Block", part(1, lo), part(-1, hi), 0.55, 0.75, LEG, "Wood", { lod = "near" })
					if i < tiers then
						Kit.span(out, "JumpTie", "Block", part(-1, hi), part(1, hi), 0.9, 1.2, BEAM, "Wood", { lod = "both" })
					end
				end
			end
		end
	end
end

-- An arrow painted on the boards, pointing the way it goes.
local function arrow(out: Out, line: { Point }, d: number, size: number, c: string)
	local thick = size * 0.5
	local tip, notch, tail, back = pointAt(line, d + size), pointAt(line, d + size - thick), pointAt(line, d), pointAt(line, d - thick)
	for _, e in { -1, 1 } do
		-- (Its two arms share the line down the middle.)
		local p, q = at(tip, 0, 0.1), at(notch, 0, 0.1)
		local r, t = at(back, e * size * 1.05, 0.1), at(tail, e * size * 1.05, 0.1)
		Ember.slab3(out, p, q, r, "both", "JumpArrow", c, "SmoothPlastic")
		Ember.slab3(out, p, r, t, "both", "JumpArrow", c, "SmoothPlastic")
	end
end

local function upPieces(): Out
	local out: Out = {}
	local line = Jump.UP
	local all = line[#line].s
	deck(out, line, false)
	edges(out, line, 8, all)
	trestles(out, line)
	for d = 16, all - 100, 22 do
		arrow(out, line, d, 3.2, WHITE)
	end
	for d = all - 86, all - 9, 11 do
		arrow(out, line, d, 4.6, ORANGE)
	end
	-- The lip: a steel plate striped black and orange.
	local a, b = pointAt(line, all - 1.6), line[#line]
	for i = 0, 10 do
		local o = (i - 5) * 2.06
		Kit.span(out, "JumpLip", "Block", at(a, o, 0.05), at(b, o, 0.05), 2.06, 0.12, if i % 2 == 0 then ORANGE else DARK, "Metal", { lod = "near" })
	end
	-- Flags either side of it, seen from the car park.
	for _, e in { -1, 1 } do
		local f = at(b, e * (Jump.WIDE + 0.5), -1.5)
		Kit.post(out, "JumpPole", f[1], f[2], f[3], 15, 0.4, WHITE, "Metal", { lod = "both" })
		Kit.box(out, "JumpFlag", "Block", f[1] - b.tx * 2.6, f[2] + 13, f[3] - b.tz * 2.6, 0.12, 3.4, 5, ORANGE, "Fabric", { lod = "both", ry = math.atan2(b.tx, b.tz) })
	end
	-- The gateway from the car park.
	do
		local g = pointAt(line, 7)
		local H = wide(line, g)
		local yaw = math.atan2(g.tx, g.tz)
		for _, e in { -1, 1 } do
			local f = at(g, e * (H + 0.4), 0)
			Kit.box(out, "JumpGate", "Block", f[1], f[2] + 6.5, f[3], 1.2, 15, 1.2, BEAM, "Wood", { lod = "both", solid = true, ry = yaw })
		end
		local m = at(g, 0, 0)
		Kit.box(out, "JumpGateBeam", "Block", m[1], m[2] + 14.4, m[3], H * 2 + 4, 0.9, 1.5, BEAM, "Wood", { lod = "both", ry = yaw })
		local b = Kit.box(out, "JumpSign", "Block", m[1], m[2] + 11.9, m[3], 17, 4, 0.5, DARK, "Wood", { lod = "both", ry = yaw })
		b.text, b.tc, b.ts, b.font, b.both = "CRATER JUMP", "#ffb02e", "none", "LuckiestGuy", true
	end
	return out
end

local function downPieces(): Out
	local out: Out = {}
	local line = Jump.DOWN
	deck(out, line, true)
	edges(out, line, 0, line[#line].s - 15)
	trestles(out, line)
	for d = 14, line[#line].s - 21, 12 do
		arrow(out, line, d, 3.2, WHITE)
	end
	return out
end

-- The run-up's long, so it's three spots, each with its own middle: what's near one end isn't held for the other.
local PARTS = 3
local function part(make: () -> Out, line: { Point }, kind: string, from: number, till: number): { [string]: any }
	local mid = pointAt(line, (from + till) / 2)
	return {
		x = mid.x,
		y = SINK,
		z = mid.z,
		yaw = 0,
		kind = kind,
		make = function()
			local out = {}
			for _, p in make() do
				-- (A piece goes with the stretch of track it's nearest.)
				local near, s = math.huge, 0
				for _, q in line do
					local d = (q.x - p.u) ^ 2 + (q.z - p.v) ^ 2
					if d < near then
						near, s = d, q.s
					end
				end
				if s >= from and s < till then
					p.u -= mid.x
					p.v -= mid.z
					table.insert(out, p)
				end
			end
			return out
		end,
	}
end

function Track.spots(): { { [string]: any } }
	local out = {}
	local all = Jump.LIP.s
	for i = 1, PARTS do
		table.insert(out, part(upPieces, Jump.UP, "jumpup", all * (i - 1) / PARTS, if i == PARTS then math.huge else all * i / PARTS))
	end
	local far = Jump.DOWN[#Jump.DOWN].s
	table.insert(out, part(downPieces, Jump.DOWN, "jumpdown", 0, far + 1))
	return Kit.dressSpots(out)
end

return Track
