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
		if not lands or next(met) == nil and not (onRoad(at(b, H, 0)) or onRoad(at(b, -H, 0)) or onRoad(at(b, 0, 0))) then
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
	local H = Jump.HALF
	for k = 1, #line - 1 do
		local a, b = line[k], line[k + 1]
		for _, e in { -1, 1 } do
			if line == Jump.DOWN and b.s > line[#line].s - 17 then
				continue
			end
			Kit.span(out, "JumpBeam", "Block", at(a, e * (H - 0.5), -THICK - 0.7), at(b, e * (H - 0.5), -THICK - 0.7), 0.8, 1.4, BEAM, "Wood", { lod = "near" })
			if a.s >= from and b.s <= till then
				Kit.span(out, "JumpRail", "Block", at(a, e * (H - 0.35), 1.9), at(b, e * (H - 0.35), 1.9), 0.35, 0.8, WHITE, "Wood", { lod = "near", solid = true })
				Kit.span(out, "JumpKerb", "Block", at(a, e * (H - 0.35), 0.35), at(b, e * (H - 0.35), 0.35), 0.5, 0.7, ORANGE, "Wood", { lod = "near", solid = true })
				if k % 2 == 0 then
					local p = at(a, e * (H - 0.35), 0)
					Kit.box(out, "JumpPost", "Block", p[1], p[2] + 1.3, p[3], 0.6, 2.8, 0.6, BEAM, "Wood", { lod = "near", ry = math.atan2(a.tx, a.tz) })
				end
			end
		end
	end
end

-- What holds it up: a pair of raked legs every 12 studs down into the slope, tied and braced.
local function trestles(out: Out, line: { Point })
	local H = Jump.HALF
	local all = line[#line].s
	local n = math.floor((all - 2) / 12)
	for i = 0, n do
		local p = pointAt(line, math.min(1.5 + i * 12, all - 1))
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
		local l, r = at(p, 1 - H, under), at(p, H - 1, under)
		Kit.span(out, "JumpCap", "Block", at(p, -H, under - 0.5), at(p, H, under - 0.5), 1, 1, BEAM, "Wood", { lod = "near" })
		if tall > 1.6 then
			for e, top in { [-1] = l, [1] = r } do
				if top[2] - feet[e][2] > 1 then
					Kit.span(out, "JumpLeg", "Block", feet[e], top, 1.1, 1.1, LEG, "Wood", { lod = "both", solid = true })
				end
			end
			local function part(e: number, t: number): { number }
				local a, b = feet[e], if e < 0 then l else r
				return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
			end
			if tall > 7 then
				Kit.span(out, "JumpBrace", "Block", part(-1, 0.18), part(1, 0.94), 0.45, 0.7, LEG, "Wood", { lod = "near" })
				Kit.span(out, "JumpBrace", "Block", part(1, 0.18), part(-1, 0.94), 0.5, 0.65, LEG, "Wood", { lod = "near" })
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
	for d = 14, all - 52, 16 do
		arrow(out, line, d, 3.2, WHITE)
	end
	for d = all - 44, all - 9, 7 do
		arrow(out, line, d, 4.6, ORANGE)
	end
	-- The lip: a steel plate striped black and orange.
	local a, b = pointAt(line, all - 1.6), line[#line]
	for i = 0, 8 do
		local o = (i - 4) * 2
		Kit.span(out, "JumpLip", "Block", at(a, o, 0.05), at(b, o, 0.05), 2, 0.12, if i % 2 == 0 then ORANGE else DARK, "Metal", { lod = "near" })
	end
	-- Flags either side of it, seen from the car park.
	for _, e in { -1, 1 } do
		local f = at(b, e * (Jump.HALF + 0.5), -1.5)
		Kit.post(out, "JumpPole", f[1], f[2], f[3], 15, 0.4, WHITE, "Metal", { lod = "both" })
		Kit.box(out, "JumpFlag", "Block", f[1] - b.tx * 2.6, f[2] + 13, f[3] - b.tz * 2.6, 0.12, 3.4, 5, ORANGE, "Fabric", { lod = "both", ry = math.atan2(b.tx, b.tz) })
	end
	-- The gateway from the car park.
	do
		local g = pointAt(line, 7)
		local yaw = math.atan2(g.tx, g.tz)
		for _, e in { -1, 1 } do
			local f = at(g, e * (Jump.HALF + 0.4), 0)
			Kit.box(out, "JumpGate", "Block", f[1], f[2] + 6.5, f[3], 1.2, 15, 1.2, BEAM, "Wood", { lod = "both", solid = true, ry = yaw })
		end
		local m = at(g, 0, 0)
		Kit.box(out, "JumpGateBeam", "Block", m[1], m[2] + 14.4, m[3], Jump.HALF * 2 + 4, 0.9, 1.5, BEAM, "Wood", { lod = "both", ry = yaw })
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

function Track.spots(): { { [string]: any } }
	local out = {}
	for _, w in { { line = Jump.UP, make = upPieces, kind = "jumpup" }, { line = Jump.DOWN, make = downPieces, kind = "jumpdown" } } do
		local mid = w.line[math.floor(#w.line / 2)]
		table.insert(out, {
			x = mid.x,
			y = SINK,
			z = mid.z,
			yaw = 0,
			kind = w.kind,
			make = function()
				local pieces = w.make()
				for _, p in pieces do
					p.u -= mid.x
					p.v -= mid.z
				end
				return pieces
			end,
		})
	end
	return Kit.dressSpots(out)
end

return Track
