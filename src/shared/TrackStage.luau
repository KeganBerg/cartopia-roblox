--!strict
-- Draws a player's track (shared/TrackKit) on its stage: every piece in 3D in one of the four
-- looks (TrackKit.THEMES), the ground and backdrop round it, and (while building) the grid.
--
--   TrackStage.build(pieces, walk, opts): Model   the whole stage at opts.origin (the grid's corner)
--   TrackStage.preview(kindId, theme): Model       one piece on a patch of its ground, for the
--                                                   builder's tray pictures (a ViewportFrame)
--
-- The road: dark race asphalt with white edge lines, red and white kerbs on bends, armco along the
-- straights and tyre walls round the bends at ground level; raised roads get a thicker deck,
-- concrete parapets and pillars down to the ground. Pieces that aren't on the lap yet are drawn
-- where they'd be at ground level. Roblox only (Parts).

local TrackKit = require(script.Parent:WaitForChild("TrackKit")) :: any
local SignText = require(script.Parent:WaitForChild("SignText")) :: any

local TrackStage = {}

local M = Enum.Material
local T = TrackKit.TILE
local HALF = TrackKit.HALF
local LEVEL = TrackKit.LEVEL

local function hex(h: string): Color3
	return Color3.fromHex(h)
end

export type Look = {
	ground: Color3,
	ground2: Color3, -- the run-off round the grid, a shade off the ground
	groundMat: Enum.Material,
	asphalt: Color3,
	line: Color3,
	kerbA: Color3,
	kerbB: Color3,
	rail: Color3,
	post: Color3,
	pillar: Color3,
	trim: Color3, -- the gantry, the loop's legs, stand roofs
	accent: Color3,
	accent2: Color3,
	glow: boolean, -- neon edges
	backdrop: string, -- "hills" | "mountains" | "mesas" | "city"
	tree: string, -- "oak" | "pine" | "cactus" | "crystal"
}

TrackStage.LOOKS = {
	raceway = {
		ground = hex("#86a660"),
		ground2 = hex("#7b9b57"),
		groundMat = M.Grass,
		asphalt = hex("#43474e"),
		line = hex("#f4f4ef"),
		kerbA = hex("#e0262f"),
		kerbB = hex("#f4f4ef"),
		rail = hex("#8e98a3"),
		post = hex("#4b555f"),
		pillar = hex("#d3cfc6"),
		trim = hex("#1f3f74"),
		accent = hex("#ffc531"),
		accent2 = hex("#1e63c6"),
		glow = false,
		backdrop = "hills",
		tree = "oak",
	},
	snow = {
		ground = hex("#eef3f8"),
		ground2 = hex("#e2eaf2"),
		groundMat = M.Snow,
		asphalt = hex("#4a4f58"),
		line = hex("#ffffff"),
		kerbA = hex("#2f7fe0"),
		kerbB = hex("#ffffff"),
		rail = hex("#9aa5b1"),
		post = hex("#4b555f"),
		pillar = hex("#c9d3de"),
		trim = hex("#1d3d6b"),
		accent = hex("#7fd3ff"),
		accent2 = hex("#e2453c"),
		glow = false,
		backdrop = "mountains",
		tree = "pine",
	},
	desert = {
		ground = hex("#e2c48c"),
		ground2 = hex("#d6b57a"),
		groundMat = M.Sand,
		asphalt = hex("#4b4640"),
		line = hex("#fbf3e4"),
		kerbA = hex("#ff8a00"),
		kerbB = hex("#fbf3e4"),
		rail = hex("#a59a8b"),
		post = hex("#5d5246"),
		pillar = hex("#d9b98c"),
		trim = hex("#7a3b1d"),
		accent = hex("#ffb52e"),
		accent2 = hex("#18a39a"),
		glow = false,
		backdrop = "mesas",
		tree = "cactus",
	},
	neon = {
		ground = hex("#17142b"),
		ground2 = hex("#120f22"),
		groundMat = M.SmoothPlastic,
		asphalt = hex("#23253a"),
		line = hex("#4ff0ff"),
		kerbA = hex("#ff3fd4"),
		kerbB = hex("#4ff0ff"),
		rail = hex("#2b2f4a"),
		post = hex("#1a1c2e"),
		pillar = hex("#2a2742"),
		trim = hex("#2a2742"),
		accent = hex("#ff3fd4"),
		accent2 = hex("#4ff0ff"),
		glow = true,
		backdrop = "city",
		tree = "crystal",
	},
} :: { [string]: Look }

-- The neon look's air (client/DayNight.setIndoor): a dark violet night with strong bloom.
TrackStage.NEON_AIR = {
	ambient = hex("#3b3560"),
	brightness = 0.6,
	exposure = -0.2,
	bloom = 1.1,
	threshold = 0.85,
	saturation = 0.15,
	contrast = 0.12,
	fog = hex("#1a1433"),
	fogStart = 600,
	fogEnd = 2600,
}

local WHITE = hex("#f4f4ef")
local BLACK = hex("#16181c")
local TYRE = hex("#1c1c1c")
local GRAVEL = hex("#d8c48e")

-- ── Little builders ─────────────────────────────────────────────────────────────────────────

type Ctx = { into: Instance, origin: Vector3, look: Look, parts: number }

local function part(c: Ctx, into: Instance?, name: string, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?): BasePart
	local p: BasePart = if opts and opts.wedge then Instance.new("WedgePart") elseif opts and opts.corner then Instance.new("CornerWedgePart") else Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.CanCollide = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = M.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if opts then
		for k, v in opts do
			if k ~= "wedge" and k ~= "corner" then
				(p :: any)[k] = v
			end
		end
	end
	p.Parent = into or c.into
	c.parts += 1
	return p
end

local function model(name: string, into: Instance): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = into
	return m
end

-- A world point from grid studs (x, z) and height y over the stage's ground.
local function W(c: Ctx, x: number, y: number, z: number): Vector3
	return c.origin + Vector3.new(x, y, z)
end

-- A slab from a to b (grid points with heights: { x, y, z }), `wid` across, `thick` deep under its
-- top, rolled `bank` radians round its length (+ lifts the right-hand edge, seen driving a to b).
local function slab(c: Ctx, into: Instance, name: string, a: Vector3, b: Vector3, wid: number, thick: number, color: Color3, opts: { [string]: any }?, bank: number?, extra: number?): BasePart?
	local d = b - a
	local len = d.Magnitude
	if len < 0.05 then
		return nil
	end
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid, b)
	if bank and bank ~= 0 then
		cf *= CFrame.Angles(0, 0, bank)
	end
	return part(c, into, name, Vector3.new(wid, thick, len + (extra or 0)), cf * CFrame.new(0, -thick / 2, 0), color, opts)
end

-- ── A pass's road ───────────────────────────────────────────────────────────────────────────

-- The pass's middle line as chunks: { a, b (grid studs with height, Vector3 offsets), right
-- (unit, flat), arc radius or nil, turn (+1 the bend goes right, -1 left) }.
type Chunk = { a: Vector3, b: Vector3, right: Vector3, r: number?, turn: number, along0: number, along1: number }

local function chunks(segs: { { any } }, y0: number, rise: number, heightAt: ((along: number) -> number)?, breaks: { number }?, stepDeg: number?): ({ Chunk }, number)
	local total = 0
	for _, seg in segs do
		total += if seg[1] == "line" then math.sqrt((seg[4] - seg[2]) ^ 2 + (seg[5] - seg[3]) ^ 2) else math.abs(seg[6]) * seg[4]
	end
	local out: { Chunk } = {}
	local done = 0
	for _, seg in segs do
		local len = if seg[1] == "line" then math.sqrt((seg[4] - seg[2]) ^ 2 + (seg[5] - seg[3]) ^ 2) else math.abs(seg[6]) * seg[4]
		local n = if seg[1] == "line" then (if rise ~= 0 or heightAt then 4 else 1) else math.max(2, math.ceil(math.abs(seg[6]) / math.rad(stepDeg or 7.5)))
		local fs: { number } = {}
		if breaks and seg[1] == "line" then
			-- (A jump: chunks end exactly where its slopes change.)
			for _, b in breaks do
				local f = (b - done) / math.max(len, 1e-6)
				if f >= -1e-6 and f <= 1 + 1e-6 then
					table.insert(fs, math.clamp(f, 0, 1))
				end
			end
		else
			for i = 0, n do
				table.insert(fs, i / n)
			end
		end
		for i = 1, #fs - 1 do
			local f0, f1 = fs[i], fs[i + 1]
			if f1 - f0 < 1e-6 then
				continue
			end
			local x0, z0 = TrackKit.segAt(seg, f0)
			local x1, z1 = TrackKit.segAt(seg, f1)
			local al0, al1 = done + len * f0, done + len * f1
			local function y(al: number): number
				local base = y0 + rise * LEVEL * (al / math.max(total, 1e-6))
				return base + (if heightAt then heightAt(al) else 0)
			end
			local dx, dz = x1 - x0, z1 - z0
			local m = math.max(math.sqrt(dx * dx + dz * dz), 1e-6)
			-- (Right of the way it's driven, seen from above with y up: (-dz, dx) turned.)
			local right = Vector3.new(-dz / m, 0, dx / m)
			local turn = 0
			if seg[1] == "arc" then
				turn = if seg[6] > 0 then 1 else -1
			end
			table.insert(out, { a = Vector3.new(x0, y(al0), z0), b = Vector3.new(x1, y(al1), z1), right = right, r = if seg[1] == "arc" then seg[4] else nil, turn = turn, along0 = al0, along1 = al1 })
		end
		done += len
	end
	return out, total
end

-- The pillars under a raised stretch: from the ground to just under the deck.
local function pillar(c: Ctx, into: Instance, at: Vector3, deckBottom: number)
	if deckBottom < 2 then
		return
	end
	local look = c.look
	part(c, into, "Pillar", Vector3.new(5, deckBottom, 5), CFrame.new(W(c, at.X, deckBottom / 2, at.Z)), look.pillar, { Material = M.Concrete, CanCollide = true, CastShadow = true })
	part(c, into, "PillarCap", Vector3.new(7, 1.2, 9), CFrame.new(W(c, at.X, deckBottom - 0.6, at.Z)), look.pillar:Lerp(BLACK, 0.15), { Material = M.Concrete })
	part(c, into, "PillarFoot", Vector3.new(8, 0.8, 8), CFrame.new(W(c, at.X, 0.4, at.Z)), look.pillar:Lerp(BLACK, 0.2), { Material = M.Concrete })
end

type RoadOpts = { kerbs: boolean?, barriers: boolean?, lines: boolean?, bank: number?, deckOnly: boolean?, heightAt: ((number) -> number)?, gap: { number }?, breaks: { number }?, noPillars: boolean? }

-- Draws one pass: asphalt, edge lines, kerbs on bends, the barriers and, raised, the deck's
-- parapets and pillars. y0: the height going in (studs), rise: levels it climbs.
local function road(c: Ctx, into: Instance, segs: { { any } }, y0: number, rise: number, o: RoadOpts)
	local look = c.look
	local list, total = chunks(segs, y0, rise, o.heightAt, o.breaks, if o.bank then 3 else nil)
	local raised = y0 > 0.5 or y0 + rise * LEVEL > 0.5
	local thick = if raised then 2.6 else 1
	local nextPillar = 20
	for k, ch in list do
		-- A banked bend leans in smoothly: flat where it meets the next piece, steepest halfway,
		-- its inside edge kept on the ground and its outside lifted.
		local bank = 0
		local lift = 0
		if o.bank and o.bank ~= 0 then
			local f = ((ch.along0 + ch.along1) / 2) / math.max(total, 1e-6)
			bank = o.bank * math.sin(math.pi * f)
			lift = HALF * math.abs(math.sin(bank))
		end
		local inGap = o.gap and ch.along0 >= o.gap[1] - 0.01 and ch.along1 <= o.gap[2] + 0.01
		-- A jump's gap is a gravel pit down on the floor: the car flies over it from the lip to the
		-- landing (a sloped deck there let it roll down and stop dead at the landing's foot).
		local ay = if inGap then 0 else ch.a.Y + lift
		local by = if inGap then 0 else ch.b.Y + lift
		local A = W(c, ch.a.X, ay + 0.4, ch.a.Z)
		local B = W(c, ch.b.X, by + 0.4, ch.b.Z)
		-- (Chords round a bend a hair long, so the outer edge closes up; same colour, no seam.)
		local extra = if ch.r then (HALF + 6) * math.abs(math.rad(if o.bank then 3 else 7.5)) + 0.4 else 0.02
		local asphalt = if inGap then GRAVEL else look.asphalt
		local deckW = HALF * 2 + (if raised then 7 elseif bank ~= 0 then 12 else 0)
		slab(c, into, if inGap then "Gap" else "Asphalt", A, B, deckW, thick + (if bank ~= 0 then 2 else 0), asphalt, { CanCollide = true, Material = if inGap then M.Pebble else M.SmoothPlastic }, bank, extra)
		if o.deckOnly then
			continue
		end
		local right = ch.right
		local function side(s: number, off: number): (Vector3, Vector3)
			local lift = Vector3.new(0, math.sin(bank) * off * s, 0)
			return A + right * (s * off) + lift, B + right * (s * off) + lift
		end
		-- White edge lines just inside the asphalt's edges (raised: just inside the parapets).
		if o.lines ~= false and not inGap then
			for _, s in { -1, 1 } do
				local la, lb = side(s, HALF - 1.2)
				slab(c, into, "EdgeLine", la + Vector3.new(0, 0.06, 0), lb + Vector3.new(0, 0.06, 0), 1, 0.1, look.line, { Material = if look.glow then M.Neon else M.SmoothPlastic }, bank, extra * 0.9)
			end
		end
		-- Kerbs on bends, both sides, red and white in turns.
		if ch.r and o.kerbs ~= false then
			for _, s in { -1, 1 } do
				local off = HALF + 1.75
				local ka, kb = side(s, off)
				local col = if k % 2 == 0 then look.kerbA else look.kerbB
				slab(c, into, "Kerb", ka + Vector3.new(0, 0.18, 0), kb + Vector3.new(0, 0.18, 0), 3.5, 0.5, col, { Material = if look.glow then M.Neon else M.SmoothPlastic, CanCollide = true }, bank, extra * 1.05)
			end
		end
		if bank ~= 0 and not raised then
			-- The banked bend's lifted outside: a wall down to the ground under its edge, and the
			-- tyre wall riding on top of it.
			local s = if bank > 0 then 1 else -1
			local ea, eb = side(s, HALF + 6)
			local hgt = math.max((ea.Y + eb.Y) / 2 - c.origin.Y, 0.5)
			local mid = (ea + eb) / 2
			local len = (eb - ea).Magnitude
			local cf = CFrame.lookAt(Vector3.new(mid.X, c.origin.Y + hgt / 2, mid.Z), Vector3.new(eb.X, c.origin.Y + hgt / 2, eb.Z))
			part(c, into, "BankWall", Vector3.new(1.2, hgt, len + 0.6), cf, look.ground2, { Material = look.groundMat, CanCollide = true })
			local ta, tb = side(s, HALF + 4.5)
			local tmid = (ta + tb) / 2
			local tcf = CFrame.lookAt(tmid, tb)
			part(c, into, "TyreBelt", Vector3.new(0.5, 3.8, len + 0.6), tcf * CFrame.new(-s * 0.2, 1.9, 0), if k % 2 == 0 then look.kerbA else look.kerbB, { CanCollide = true, Material = if look.glow then M.Neon else M.SmoothPlastic })
			part(c, into, "TyreStack", Vector3.new(2.4, 3.4, len + 0.6), tcf * CFrame.new(s * 1.2, 1.7, 0), TYRE, { CanCollide = true, Material = M.Rubber })
		elseif raised then
			-- Parapets along both edges of the deck, and pillars down to the ground.
			for _, s in { -1, 1 } do
				local pa, pb = side(s, HALF + 3)
				slab(c, into, "Parapet", pa + Vector3.new(0, 3, 0), pb + Vector3.new(0, 3, 0), 1.4, 3.2, look.pillar, { Material = M.Concrete, CanCollide = true }, bank, extra)
				if look.glow then
					slab(c, into, "ParapetGlow", pa + Vector3.new(0, 3.15, 0), pb + Vector3.new(0, 3.15, 0), 1.5, 0.3, look.accent2, { Material = M.Neon }, bank, extra)
				else
					slab(c, into, "ParapetCap", pa + Vector3.new(0, 3.15, 0), pb + Vector3.new(0, 3.15, 0), 1.8, 0.3, look.pillar:Lerp(WHITE, 0.3), { Material = M.Concrete }, bank, extra)
				end
			end
			local bottom = math.min(ch.a.Y, ch.b.Y) + 0.4 - thick
			if bottom < 10 and bottom > 0.2 and not o.noPillars then
				-- Low (a ramp's foot): filled in under the deck, so it never floats.
				local mid = (ch.a + ch.b) / 2
				local len = Vector2.new(ch.b.X - ch.a.X, ch.b.Z - ch.a.Z).Magnitude
				local cf = CFrame.lookAt(W(c, mid.X, bottom / 2, mid.Z), W(c, ch.b.X, bottom / 2, ch.b.Z))
				part(c, into, "Embankment", Vector3.new(deckW - 0.4, bottom, len + 0.05), cf, look.pillar:Lerp(BLACK, 0.08), { Material = M.Concrete, CanCollide = true })
			elseif ch.along1 >= nextPillar and not o.noPillars then
				local mid = (ch.a + ch.b) / 2
				if bottom > 3 and not inGap then
					pillar(c, into, mid, bottom)
				end
				nextPillar += 40
			end
		elseif o.barriers ~= false and bank == 0 and not o.bank then
			if not ch.r then
				-- Armco along straights, both sides.
				for _, s in { -1, 1 } do
					local ra, rb = side(s, HALF + 8)
					local len = (rb - ra).Magnitude
					local mid = (ra + rb) / 2
					local cf = CFrame.lookAt(mid, rb)
					local base = cf * CFrame.new(0, -0.4, 0)
					part(c, into, "Armco", Vector3.new(0.5, 1.6, len + 0.3), base * CFrame.new(0, 2.1, 0), look.rail, { Material = M.Metal, CanCollide = true })
					part(c, into, "ArmcoLow", Vector3.new(0.5, 1.2, len + 0.3), base * CFrame.new(0, 0.9, 0), look.rail, { Material = M.Metal, CanCollide = true })
					local posts = math.max(1, math.floor(len / 10))
					for q = 0, posts - 1 do
						local f = (q + 0.5) / posts - 0.5
						part(c, into, "ArmcoPost", Vector3.new(0.6, 3.2, 0.6), base * CFrame.new(s * 0.5, 1.6, f * len), look.post, { Material = M.Metal })
					end
					if look.glow then
						part(c, into, "ArmcoGlow", Vector3.new(0.55, 0.3, len + 0.3), base * CFrame.new(0, 2.95, 0), look.accent2, { Material = M.Neon })
					end
				end
			else
				-- A tyre wall round the outside of the bend.
				local s = -ch.turn
				local off = HALF + 10
				local ra, rb = side(s, off)
				local len = (rb - ra).Magnitude
				local mid = (ra + rb) / 2
				local cf = CFrame.lookAt(mid, rb) * CFrame.new(0, -0.4, 0)
				local e = if k % 2 == 0 then 0.06 else 0
				part(c, into, "TyreBelt", Vector3.new(0.5 + e, 3.8 + e, len + 0.6), cf * CFrame.new(0, 1.9, 0), if k % 2 == 0 then look.kerbA else look.kerbB, { CanCollide = true, Material = if look.glow then M.Neon else M.SmoothPlastic })
				part(c, into, "TyreStack", Vector3.new(3.6 + e, 3.4 + e, len + 0.6), cf * CFrame.new(s * 2.05, 1.7, 0), TYRE, { CanCollide = true, Material = M.Rubber })
				local tyres = math.max(1, math.floor(len / 3.6))
				for q = 0, tyres - 1 do
					local f = (q + 0.5) / tyres - 0.5
					part(c, into, "Tyre", Vector3.new(1.4, 3.4, 3.4), cf * CFrame.new(s * 2, 4.1, f * len) * CFrame.Angles(0, 0, math.pi / 2), hex("#222222"), { Shape = Enum.PartType.Cylinder, Material = M.Rubber })
				end
			end
		end
	end
	return list, total
end

-- ── Pieces ──────────────────────────────────────────────────────────────────────────────────

-- A piece's frame: its square's middle at height y, turned to the way it's laid out (local +z =
-- the way it points, +x = turnPoint(1, 0)).
local function frame(c: Ctx, p: any, y: number): CFrame
	local mx, mz = TrackKit.middle(p.x, p.z)
	local fx, fz = TrackKit.turnPoint(0, 1, p.r)
	local at = W(c, mx, y, mz)
	return CFrame.lookAt(at, at + Vector3.new(fx, 0, fz)) * CFrame.Angles(0, math.pi, 0)
end

-- Words on a board's face, big and centred (the track's name on the gantry).
local function words(board: BasePart, face: Enum.NormalId, text: string, color: Color3, canvas: Vector2)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.CanvasSize = canvas
	gui.LightInfluence = 0
	gui.Parent = board
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
	t.TextColor3 = color
	local s = Instance.new("UIStroke")
	s.Thickness = math.max(2, canvas.Y * 0.05)
	s.Color = BLACK
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Parent = t
	SignText.pad(t, canvas.X, canvas.Y, nil, s.Thickness)
	t.Parent = gui
	SignText.centre(t, "LuckiestGuy")
end

-- The start: a gantry over the line with five lights and the track's name, the chequered line,
-- and the grid's six boxes behind it.
local function startDress(c: Ctx, into: Instance, p: any, y: number, name: string?)
	local look = c.look
	local f = frame(c, p, y + 0.4)
	-- The line, a little short of the square's far edge, chequered.
	local lineZ = T / 2 - 10
	for col = 0, 17 do
		for row = 0, 1 do
			local x = -HALF + (col + 0.5) * (HALF * 2 / 18)
			local dark = (col + row) % 2 == 0
			part(c, into, "StartLine", Vector3.new(HALF * 2 / 18, 0.1, 2), f * CFrame.new(x, 0.07, lineZ - 1 - row * 2 + 2), if dark then BLACK else WHITE)
		end
	end
	-- The grid's boxes (two by two, staggered), each a white bracket.
	for row = 0, 2 do
		for colI = 0, 1 do
			local back = 12 + row * 20 + colI * 8
			local side = if colI == 0 then -8 else 8
			local z = lineZ - back
			if z > -T / 2 + 2 then
				part(c, into, "GridBox", Vector3.new(8, 0.1, 0.8), f * CFrame.new(side, 0.07, z + 4), look.line)
				for _, e in { -4, 4 } do
					part(c, into, "GridBox", Vector3.new(0.8, 0.1, 4), f * CFrame.new(side + e, 0.07, z + 2), look.line)
				end
			end
		end
	end
	-- The gantry: two lattice towers and the beam, lights and name board.
	local g = model("Gantry", into)
	local gz = lineZ + 2
	for _, s in { -1, 1 } do
		local x = s * (HALF + 5)
		part(c, g, "GantryLeg", Vector3.new(3.4, 22, 3.4), f * CFrame.new(x, 11, gz), look.pillar:Lerp(WHITE, 0.45), { Material = M.Metal, CanCollide = true, CastShadow = true })
		for q = 0, 3 do
			part(c, g, "GantryBand", Vector3.new(3.6, 1.2, 3.6), f * CFrame.new(x, 3 + q * 5, gz), if q % 2 == 0 then look.kerbA else look.kerbB, { Material = M.Metal })
		end
		part(c, g, "GantryFoot", Vector3.new(6, 1, 6), f * CFrame.new(x, 0.5, gz), look.pillar, { Material = M.Concrete })
	end
	local beamW = (HALF + 7) * 2
	part(c, g, "GantryBeam", Vector3.new(beamW, 3.6, 3.6), f * CFrame.new(0, 20, gz), look.trim, { Material = M.Metal })
	local board = part(c, g, "GantryBoard", Vector3.new(HALF * 2 - 8, 4.6, 0.6), f * CFrame.new(0, 24.6, gz), look.trim)
	words(board, Enum.NormalId.Front, string.upper(name or "START"), look.accent, Vector2.new(900, 150))
	words(board, Enum.NormalId.Back, string.upper(name or "START"), look.accent, Vector2.new(900, 150))
	part(c, g, "GantryBoardTrim", Vector3.new(HALF * 2 - 7.4, 0.5, 0.9), f * CFrame.new(0, 27.1, gz), look.accent, { Material = M.Metal })
	part(c, g, "GantryBoardTrim", Vector3.new(HALF * 2 - 7.4, 0.5, 0.9), f * CFrame.new(0, 22.1, gz), look.accent, { Material = M.Metal })
	-- Five start lights each side of the beam, in housings.
	for i = -2, 2 do
		for _, face in { -1, 1 } do
			part(c, g, "LightHousing", Vector3.new(3, 3, 0.8), f * CFrame.new(i * 4.2, 20, gz + face * 2.3), BLACK)
			part(c, g, "StartLight", Vector3.new(0.3, 1.9, 1.9), f * CFrame.new(i * 4.2, 20, gz + face * 2.75) * CFrame.Angles(0, math.pi / 2, 0), hex("#ff2b2b"), { Shape = Enum.PartType.Cylinder, Material = M.Neon })
		end
	end
end

-- Chevrons on a board facing the way in (jumps, the loop): a sign of white arrows on a colour.
local function chevronBoard(c: Ctx, into: Instance, cf: CFrame, color: Color3)
	part(c, into, "BoardPost", Vector3.new(0.6, 6, 0.6), cf * CFrame.new(-2.6, 3, 0), c.look.post, { Material = M.Metal })
	part(c, into, "BoardPost", Vector3.new(0.6, 6, 0.6), cf * CFrame.new(2.6, 3, 0), c.look.post, { Material = M.Metal })
	part(c, into, "Board", Vector3.new(7, 3.6, 0.4), cf * CFrame.new(0, 6.6, 0), color)
	for i = -1, 1 do
		for _, s in { -1, 1 } do
			part(c, into, "Chevron", Vector3.new(0.7, 2.2, 0.1), cf * CFrame.new(i * 2 + s * 0.45, 6.6, -0.25) * CFrame.Angles(0, 0, s * math.rad(-35)), WHITE, { Material = if c.look.glow then M.Neon else M.SmoothPlastic })
		end
	end
end

-- The jump's kicker and landing, on the jump's road (y: its level's height).
local function jumpDress(c: Ctx, into: Instance, p: any, y: number)
	local look = c.look
	local J = TrackKit.JUMP
	local f = frame(c, p, y + 0.4)
	-- Along runs from -T/2 (the way in) to 1.5 T; a point `al` along is local z = al - T/2.
	local function z(al: number): number
		return al - T / 2
	end
	-- Red and white chevrons painted up the kicker and down the landing, and boards each side.
	local stripes = 6
	for i = 0, stripes - 1 do
		local al = J.lip0 + (i + 0.5) / stripes * (J.lip - J.lip0)
		local hgt = TrackKit.jumpHeight(al)
		local slope = math.atan2(J.top, J.lip - J.lip0)
		part(c, into, "KickerStripe", Vector3.new(HALF * 2 - 2, 0.12, (J.lip - J.lip0) / stripes * 0.5), f * CFrame.new(0, hgt + 0.08, z(al)) * CFrame.Angles(-slope, 0, 0), if i % 2 == 0 then look.kerbA else look.kerbB, { Material = if look.glow then M.Neon else M.SmoothPlastic })
	end
	-- The kicker's sides (so it reads as a solid ramp, not a floating slab).
	for _, s in { -1, 1 } do
		part(c, into, "KickerSide", Vector3.new(1, J.top, J.lip - J.lip0), f * CFrame.lookAt(Vector3.new(s * (HALF + 0.5), J.top / 2, z((J.lip0 + J.lip) / 2)), Vector3.new(s * (HALF + 0.5), J.top / 2, z((J.lip0 + J.lip) / 2)) + Vector3.new(0, 0, -1)), look.trim, { wedge = true, CanCollide = true })
		part(c, into, "LandSide", Vector3.new(1, J.top, J.crest - J.gap), f * CFrame.lookAt(Vector3.new(s * (HALF + 0.5), J.top / 2, z((J.gap + J.crest) / 2)), Vector3.new(s * (HALF + 0.5), J.top / 2, z((J.gap + J.crest) / 2)) + Vector3.new(0, 0, -1)), look.trim, { wedge = true, CanCollide = true })
		part(c, into, "LandSide", Vector3.new(1, J.top, J.land - J.crest), f * CFrame.lookAt(Vector3.new(s * (HALF + 0.5), J.top / 2, z((J.crest + J.land) / 2)), Vector3.new(s * (HALF + 0.5), J.top / 2, z((J.crest + J.land) / 2)) + Vector3.new(0, 0, 1)), look.trim, { wedge = true, CanCollide = true })
		-- Boards with chevrons before the kicker, each side.
		chevronBoard(c, into, f * CFrame.new(s * (HALF + 12), 0, z(J.lip0 - 12)), look.kerbA)
		-- Flags at the lip.
		part(c, into, "LipPole", Vector3.new(0.5, 10, 0.5), f * CFrame.new(s * (HALF + 3), 5, z(J.lip)), WHITE, { Material = M.Metal })
		part(c, into, "LipFlag", Vector3.new(0.15, 2.6, 4), f * CFrame.new(s * (HALF + 3), 8.6, z(J.lip) + 2), look.accent, { Material = if look.glow then M.Neon else M.Fabric })
	end
	-- The kicker's face under its lip.
	part(c, into, "KickerFace", Vector3.new(HALF * 2, J.top, 1), f * CFrame.new(0, J.top / 2, z(J.lip) + 0.5), look.trim, { CanCollide = true })
	-- Under the lip, a gravel pit with a lip of tyres, so the gap reads as a gap.
	part(c, into, "GapTyres", Vector3.new(HALF * 2, 2.6, 2.6), f * CFrame.new(0, 1.3, z(J.gap) - 1.3), TYRE, { Material = M.Rubber, CanCollide = true })
end

-- The loop: a corkscrew of panels round the wheels' path on two tall legs.
local function loopDress(c: Ctx, into: Instance, p: any, level: number)
	local look = c.look
	local x, y, z, fx, fz, sx, sz = TrackKit.loopFoot(p, level)
	local N = 34
	local r = TrackKit.LOOP_R
	local piece = 2 * math.pi * (r + 0.8) / N * 1.12
	local colA = if look.glow then look.accent else look.accent2
	local colB = if look.glow then look.accent2 else look.accent
	for k = 0, N - 1 do
		local t = (k + 0.5) / N * 2 * math.pi
		if t > 0.3 and t < 2 * math.pi - 0.3 then
			local feet, tg, inw = TrackKit.loopPoint(x, y + 0.4, z, fx, fz, sx, sz, t)
			local tangent = Vector3.new(tg[1], tg[2], tg[3])
			local inward = Vector3.new(inw[1], inw[2], inw[3])
			local at = W(c, feet[1], feet[2], feet[3]) - inward * 0.8
			part(c, into, "LoopTrack", Vector3.new(16, 1.6, piece), CFrame.lookAt(at, at + tangent, inward), if k % 2 == 0 then colA else colB, { Material = if look.glow then M.Neon else M.SmoothPlastic })
			local across = tangent:Cross(inward).Unit
			for _, s in { -1, 1 } do
				local rr = at + across * (s * 8.6) + inward * 0.9
				part(c, into, "LoopRail", Vector3.new(1.2, 2.6, piece), CFrame.lookAt(rr, rr + tangent, inward), look.rail:Lerp(WHITE, 0.2), { Material = M.Metal })
			end
		end
	end
	local mid = W(c, x + sx * TrackKit.LOOP_SHIFT / 2, y, z + sz * TrackKit.LOOP_SHIFT / 2)
	local side = Vector3.new(sx, 0, sz)
	local top = 2 * r + 4
	for _, s in { -1, 1 } do
		local leg = mid + side * (s * (HALF + 6))
		part(c, into, "LoopLeg", Vector3.new(3, top, 3), CFrame.new(leg + Vector3.new(0, top / 2, 0)), look.accent:Lerp(BLACK, 0.25), { Material = M.Metal, CanCollide = true, CastShadow = true })
		part(c, into, "LoopFoot", Vector3.new(7, 2, 7), CFrame.new(leg + Vector3.new(0, 1, 0)), look.pillar, { Material = M.Concrete })
	end
	part(c, into, "LoopBeam", Vector3.new(4, 4, (HALF + 6) * 2 + 4), CFrame.lookAt(mid + Vector3.new(0, top + 1, 0), mid + Vector3.new(0, top + 1, 0) + side), look.accent, { Material = M.Metal })
	local fwd = Vector3.new(fx, 0, fz)
	for _, s in { -1, 1 } do
		chevronBoard(c, into, CFrame.lookAt(W(c, x, y, z) - fwd * 36 + side * (s * (HALF + 12) + TrackKit.LOOP_SHIFT / 2), W(c, x, y, z) - fwd * 80 + side * (s * (HALF + 12) + TrackKit.LOOP_SHIFT / 2)), colA)
	end
end

-- The boost pad: glowing arrows on the road and a lit post each side.
local function boostDress(c: Ctx, into: Instance, p: any, y: number)
	local look = c.look
	local f = frame(c, p, y + 0.4)
	part(c, into, "BoostPad", Vector3.new(HALF * 2 - 6, 0.1, T - 16), f * CFrame.new(0, 0.06, 0), hex("#1a2340"))
	for i = 0, 3 do
		local zz = -T / 2 + 14 + i * 16
		for _, s in { -1, 1 } do
			part(c, into, "BoostArrow", Vector3.new(1.6, 0.12, 13), f * CFrame.new(s * 5, 0.13, zz) * CFrame.Angles(0, s * math.rad(-40), 0), hex("#38f2ff"), { Material = M.Neon })
		end
	end
	for _, s in { -1, 1 } do
		part(c, into, "BoostPost", Vector3.new(1.4, 7, 1.4), f * CFrame.new(s * (HALF + 2.5), 3.5, 0), look.post, { Material = M.Metal })
		part(c, into, "BoostLamp", Vector3.new(2.2, 2.2, 2.2), f * CFrame.new(s * (HALF + 2.5), 7.6, 0), hex("#38f2ff"), { Shape = Enum.PartType.Ball, Material = M.Neon })
	end
end

-- ── Scenery ─────────────────────────────────────────────────────────────────────────────────

local function rng(seed: number): () -> number
	local s = seed
	return function()
		s = (s * 1103515245 + 12345) % 2147483648
		return s / 2147483648
	end
end

local SKINS = { hex("#f1c9a5"), hex("#e0ac7e"), hex("#b97f52"), hex("#8a5636"), hex("#5d3a26") }
local HAIRS = { hex("#2a1d16"), hex("#5a3a22"), hex("#1c1c22"), hex("#c79a4b"), hex("#8b2f1f") }

-- A fan in their seat (`at`: the seat's top, facing -z): lap and legs, shirt, head under hair or a
-- cap, and arms, up in the air for one in three.
local function fan(c: Ctx, into: Instance, at: CFrame, rand: () -> number)
	local shirt = Color3.fromHSV(rand(), 0.6, 0.88)
	local skin = SKINS[1 + math.floor(rand() * #SKINS * 0.999)]
	local jeans = if rand() < 0.5 then hex("#2f4468") else hex("#33363d")
	local lean = at * CFrame.Angles(math.rad(-4 + rand() * 8), math.rad(-14 + rand() * 28), 0)
	part(c, into, "FanLegs", Vector3.new(1.5, 0.7, 1.9), at * CFrame.new(0, 0.35, -0.55), jeans)
	part(c, into, "Fan", Vector3.new(1.6, 1.9, 0.9), lean * CFrame.new(0, 1.55, 0.1), shirt)
	part(c, into, "FanHead", Vector3.new(1.05, 1.1, 1.05), lean * CFrame.new(0, 3.1, 0.1), skin, { Shape = Enum.PartType.Ball })
	if rand() < 0.35 then
		part(c, into, "FanCap", Vector3.new(1.1, 0.42, 1.55), lean * CFrame.new(0, 3.52, -0.12), if rand() < 0.5 then c.look.accent else c.look.kerbA)
	else
		part(c, into, "FanHair", Vector3.new(1.18, 0.75, 1.18), lean * CFrame.new(0, 3.4, 0.24), HAIRS[1 + math.floor(rand() * #HAIRS * 0.999)], { Shape = Enum.PartType.Ball })
	end
	local cheer = rand() < 0.34
	for _, s in { -1, 1 } do
		if cheer then
			part(c, into, "FanArm", Vector3.new(0.45, 1.8, 0.45), lean * CFrame.new(s * 1.05, 3.1, 0) * CFrame.Angles(0, 0, s * math.rad(-14)), skin)
		else
			part(c, into, "FanArm", Vector3.new(0.45, 0.5, 1.5), lean * CFrame.new(s * 0.98, 1.35, -0.45), skin)
		end
	end
end

-- A grandstand on its square, facing the way the piece points.
local function standDress(c: Ctx, into: Instance, p: any)
	local look = c.look
	local f = frame(c, p, 0) * CFrame.Angles(0, math.pi, 0)
	local rand = rng(p.x * 31 + p.z * 17 + 5)
	local m = model("Stand", into)
	local W0 = T - 8
	local rows = 7
	for row = 0, rows - 1 do
		local zz = -T / 2 + 14 + row * 5
		local yy = 1.2 + row * 2.4
		part(c, m, "Step", Vector3.new(W0, yy, 5), f * CFrame.new(0, yy / 2, zz), look.pillar, { Material = M.Concrete, CanCollide = true })
		local seats = 16
		for s = 0, seats - 1 do
			local xx = -W0 / 2 + (s + 0.5) * W0 / seats
			local seatCol = if (row + math.floor(s / 4)) % 2 == 0 then look.accent2 else look.kerbA
			part(c, m, "Seat", Vector3.new(W0 / seats - 0.8, 1, 2), f * CFrame.new(xx, yy + 0.5, zz + 0.8), seatCol)
			if rand() < 0.55 then
				fan(c, m, f * CFrame.new(xx, yy + 1, zz + 0.6), rand)
			end
		end
	end
	local backZ = -T / 2 + 14 + rows * 5 - 2
	local roofY = 1.2 + rows * 2.4 + 9
	part(c, m, "BackWall", Vector3.new(W0, roofY, 1.2), f * CFrame.new(0, roofY / 2, backZ + 0.6), look.trim, { Material = M.Metal, CanCollide = true })
	-- Its back, seen from the road behind it: ribbed panels, a band in the track's colour, two
	-- doors to the stairs.
	for q = 1, math.floor(W0 / 6) - 1 do
		part(c, m, "BackRib", Vector3.new(0.5, roofY - 2, 0.4), f * CFrame.new(-W0 / 2 + q * 6, roofY / 2, backZ + 1.4), look.trim:Lerp(BLACK, 0.25), { Material = M.Metal })
	end
	part(c, m, "BackBand", Vector3.new(W0, 1.6, 0.5), f * CFrame.new(0, roofY - 3, backZ + 1.5), look.accent, { Material = if look.glow then M.Neon else M.SmoothPlastic })
	for _, sx in { -1, 1 } do
		part(c, m, "BackDoor", Vector3.new(4, 7, 0.4), f * CFrame.new(sx * W0 * 0.3, 3.5, backZ + 1.45), look.post, { Material = M.Metal })
		part(c, m, "BackDoorLamp", Vector3.new(1.2, 0.6, 0.6), f * CFrame.new(sx * W0 * 0.3, 7.8, backZ + 1.6), hex("#fff1c8"), { Material = M.Neon })
	end
	for _, s in { -1, 1 } do
		part(c, m, "SideWall", Vector3.new(1.2, roofY, rows * 5 + 2), f * CFrame.new(s * (W0 / 2 + 0.6), roofY / 2, backZ - (rows * 5) / 2 + 1), look.trim, { Material = M.Metal, CanCollide = true })
	end
	part(c, m, "Roof", Vector3.new(W0 + 4, 1.2, rows * 5 + 8), f * CFrame.new(0, roofY, backZ - (rows * 5) / 2 - 2) * CFrame.Angles(math.rad(-6), 0, 0), look.trim:Lerp(WHITE, 0.15), { Material = M.Metal })
	part(c, m, "RoofEdge", Vector3.new(W0 + 4, 2.2, 0.8), f * CFrame.new(0, roofY - 1.6, backZ - rows * 5 - 5.6), look.accent, { Material = if look.glow then M.Neon else M.Metal })
	for q = 0, 5 do
		part(c, m, "RoofLamp", Vector3.new(4, 1, 0.5), f * CFrame.new(-W0 / 2 + 6 + q * (W0 - 12) / 5, roofY - 1, backZ - rows * 5 - 4.6) * CFrame.Angles(math.rad(-30), 0, 0), hex("#fff6d8"), { Material = M.Neon })
	end
	part(c, m, "FrontFence", Vector3.new(W0, 2.4, 0.4), f * CFrame.new(0, 1.2 + 1.2, -T / 2 + 11), look.rail, { Material = M.Metal, CanCollide = true })
end

local function cactus(c: Ctx, into: Instance, at: Vector3, h: number, rand: () -> number)
	local green = hex("#4f8a3c"):Lerp(hex("#6aa84f"), rand())
	part(c, into, "Cactus", Vector3.new(h, 3, 3), CFrame.new(at + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), green, { Shape = Enum.PartType.Cylinder, Material = M.Grass, CanCollide = true })
	part(c, into, "CactusTop", Vector3.new(3, 3, 3), CFrame.new(at + Vector3.new(0, h, 0)), green, { Shape = Enum.PartType.Ball, Material = M.Grass })
	for _, s in { -1, 1 } do
		if rand() < 0.8 then
			local ay = h * (0.35 + rand() * 0.3)
			local arm = 2 + rand() * 2
			local up = 2 + rand() * 3
			part(c, into, "CactusArm", Vector3.new(arm, 2.2, 2.2), CFrame.new(at + Vector3.new(s * (arm / 2 + 1), ay, 0)), green, { Material = M.Grass })
			part(c, into, "CactusArm", Vector3.new(up, 2.2, 2.2), CFrame.new(at + Vector3.new(s * (arm + 1), ay + up / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), green, { Shape = Enum.PartType.Cylinder, Material = M.Grass })
			part(c, into, "CactusArmTop", Vector3.new(2.2, 2.2, 2.2), CFrame.new(at + Vector3.new(s * (arm + 1), ay + up, 0)), green, { Shape = Enum.PartType.Ball, Material = M.Grass })
		end
	end
end

local function crystal(c: Ctx, into: Instance, at: Vector3, h: number, rand: () -> number)
	local col = if rand() < 0.5 then c.look.accent else c.look.accent2
	part(c, into, "CrystalBase", Vector3.new(5, 1.2, 5), CFrame.new(at + Vector3.new(0, 0.6, 0)), hex("#2a2742"), { Material = M.Slate })
	for k = 0, 2 do
		local hh = h * (0.5 + 0.25 * k)
		local tilt = math.rad(-12 + 12 * k)
		part(c, into, "Crystal", Vector3.new(2.2, hh, 2.2), CFrame.new(at + Vector3.new((k - 1) * 1.6, hh / 2, 0)) * CFrame.Angles(0, k * 1.1, tilt), col, { Material = M.Neon, CanCollide = k == 1 })
	end
end

-- Trees (the towns' own pine and oak when they're loaded), cacti or neon crystals, with rocks and
-- bushes round them.
local function treeDress(c: Ctx, into: Instance, p: any, trees: any?)
	local look = c.look
	local rand = rng(p.x * 13 + p.z * 7 + 1)
	local mx, mz = TrackKit.middle(p.x, p.z)
	local m = model("Trees", into)
	local spots = { { -18, -16 }, { 16, -20 }, { -6, 14 }, { 20, 16 }, { -24, 22 } }
	for i, s in spots do
		local at = W(c, mx + s[1] + (rand() - 0.5) * 6, 0, mz + s[2] + (rand() - 0.5) * 6)
		if look.tree == "cactus" then
			cactus(c, m, at, 9 + rand() * 7, rand)
		elseif look.tree == "crystal" then
			crystal(c, m, at, 8 + rand() * 8, rand)
		else
			local kind = if look.tree == "pine" or (i % 2 == 0) then "pine" else "oak"
			local tree = trees and trees.build(kind, 1.5 + rand() * 0.7, { solid = true, shadow = true })
			if tree then
				tree:PivotTo(CFrame.new(at) * CFrame.Angles(0, rand() * 6.28, 0))
				tree.Parent = m
				c.parts += 6
			else
				-- (Meshes still on their way: a layered pine of its own.)
				local green = if look.tree == "pine" then hex("#2f6b45") else hex("#4f8a3c")
				part(c, m, "Trunk", Vector3.new(2, 8, 2), CFrame.new(at + Vector3.new(0, 4, 0)), hex("#6b4a2e"), { Material = M.Wood, CanCollide = true })
				for k = 0, 2 do
					part(c, m, "Bough", Vector3.new(7 - k * 1.6, 9 - k * 2, 7 - k * 1.6), CFrame.new(at + Vector3.new(0, 9 + k * 4.5, 0)) * CFrame.Angles(0, k * 0.7, 0), green, { Material = M.Grass })
				end
			end
		end
	end
	-- Rocks and bushes round them.
	for _ = 1, 6 do
		local at = W(c, mx + (rand() - 0.5) * 60, 0, mz + (rand() - 0.5) * 60)
		local sz = 1.5 + rand() * 2.5
		if look.tree == "oak" or look.tree == "pine" then
			part(c, m, "Bush", Vector3.new(sz * 2, sz * 1.4, sz * 2), CFrame.new(at + Vector3.new(0, sz * 0.5, 0)), (if look.tree == "pine" then hex("#3d7a52") else hex("#5d9a45")):Lerp(WHITE, if look.groundMat == M.Snow then 0.5 else 0), { Shape = Enum.PartType.Ball, Material = M.Grass })
		else
			part(c, m, "Rock", Vector3.new(sz * 2, sz * 1.2, sz * 1.6), CFrame.new(at + Vector3.new(0, sz * 0.4, 0)) * CFrame.Angles(rand(), rand() * 6, rand() * 0.4), if look.tree == "cactus" then hex("#b98a5a") else hex("#3a3556"), { Material = M.Slate })
		end
	end
end

-- Tyre stacks, cones and a hay-bale wall: a pit corner.
local function tyresDress(c: Ctx, into: Instance, p: any)
	local look = c.look
	local f = frame(c, p, 0)
	local m = model("TyrePile", into)
	-- A pyramid of tyres in the middle.
	local rows = { { 4, 0 }, { 3, 1 }, { 2, 2 }, { 1, 3 } }
	for _, rw in rows do
		for i = 0, rw[1] - 1 do
			local x = (i - (rw[1] - 1) / 2) * 3.6
			local y = 1.7 + rw[2] * 3.2
			part(c, m, "Tyre", Vector3.new(1.6, 3.4, 3.4), f * CFrame.new(x, y, -8) * CFrame.Angles(0, math.pi / 2, math.pi / 2), TYRE, { Shape = Enum.PartType.Cylinder, Material = M.Rubber, CanCollide = true })
			part(c, m, "TyreHub", Vector3.new(1.7, 1.6, 1.6), f * CFrame.new(x, y, -8) * CFrame.Angles(0, math.pi / 2, math.pi / 2), look.kerbA, { Shape = Enum.PartType.Cylinder })
		end
	end
	-- Stacks of tyres round it, each a different colour band.
	local stacks = { { -24, -22 }, { 24, -22 }, { -26, 14 }, { 22, 18 }, { 0, 24 } }
	for k, s in stacks do
		for q = 0, 3 do
			part(c, m, "StackTyre", Vector3.new(1.4, 3.4, 3.4), f * CFrame.new(s[1], 0.75 + q * 1.45, s[2]) * CFrame.Angles(0, 0, math.pi / 2), if q == 3 then (if k % 2 == 0 then look.kerbA else look.kerbB) else TYRE, { Shape = Enum.PartType.Cylinder, Material = M.Rubber, CanCollide = true })
		end
	end
	-- Cones in a row.
	for k = 0, 6 do
		local x = -20 + k * 6.6
		part(c, m, "Cone", Vector3.new(2.4, 3, 2.4), f * CFrame.new(x, 1.5, 6), hex("#ff8a00"), { CanCollide = true })
		part(c, m, "ConeBand", Vector3.new(2.6, 0.6, 2.6), f * CFrame.new(x, 2, 6), WHITE)
		part(c, m, "ConeFoot", Vector3.new(3.2, 0.4, 3.2), f * CFrame.new(x, 0.2, 6), hex("#2b2b2b"))
	end
	-- Hay bales (sand bags in the desert, ice blocks in the snow).
	local bale = if look.groundMat == M.Snow then hex("#cfe8f6") elseif look.groundMat == M.Sand then hex("#b98a5a") elseif look.glow then look.accent2 else hex("#e0c062")
	for k = 0, 4 do
		part(c, m, "Bale", Vector3.new(6, 3, 3.4), f * CFrame.new(-14 + k * 7, 1.5, 16), bale, { Material = if look.glow then M.Neon else M.Fabric, CanCollide = true })
	end
end

-- Flagpoles in team colours round a little podium.
local function flagsDress(c: Ctx, into: Instance, p: any)
	local look = c.look
	local f = frame(c, p, 0)
	local m = model("Flags", into)
	local cols = { look.kerbA, look.accent, look.accent2, WHITE, look.kerbA, look.accent2 }
	for k = 0, 5 do
		local ang = k / 6 * math.pi * 2
		local x, z = math.cos(ang) * 24, math.sin(ang) * 24
		part(c, m, "FlagBase", Vector3.new(3, 1, 3), f * CFrame.new(x, 0.5, z), look.pillar, { Material = M.Concrete })
		part(c, m, "Flagpole", Vector3.new(0.6, 22, 0.6), f * CFrame.new(x, 11, z), WHITE, { Material = M.Metal, CanCollide = true })
		part(c, m, "FlagTop", Vector3.new(1.2, 1.2, 1.2), f * CFrame.new(x, 22.4, z), look.accent, { Shape = Enum.PartType.Ball, Material = M.Metal })
		local flag = part(c, m, "Flag", Vector3.new(0.15, 5, 8), f * CFrame.new(x, 18.5, z) * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, 4.3), cols[k + 1], { Material = if look.glow then M.Neon else M.Fabric })
		-- A white stripe across it.
		part(c, m, "FlagStripe", Vector3.new(0.2, 1, 8), flag.CFrame, if cols[k + 1] == WHITE then look.trim else WHITE, { Material = M.Fabric })
	end
	-- The little podium in the middle (1, 2, 3).
	part(c, m, "Podium1", Vector3.new(6, 4, 6), f * CFrame.new(0, 2, 0), look.accent, { CanCollide = true })
	part(c, m, "Podium2", Vector3.new(6, 2.8, 6), f * CFrame.new(-6, 1.4, 0), look.rail:Lerp(WHITE, 0.4), { CanCollide = true })
	part(c, m, "Podium3", Vector3.new(6, 1.8, 6), f * CFrame.new(6, 0.9, 0), hex("#c98a4a"), { CanCollide = true })
	part(c, m, "PodiumStep", Vector3.new(20, 0.4, 9), f * CFrame.new(0, 0.2, 0), look.trim)
end

-- A floodlight tower (lit at night and in the neon look).
local function lightsDress(c: Ctx, into: Instance, p: any)
	local look = c.look
	local f = frame(c, p, 0)
	local m = model("Floodlight", into)
	local H = 44
	for _, s in { { -2.2, -2.2 }, { 2.2, -2.2 }, { -2.2, 2.2 }, { 2.2, 2.2 } } do
		part(c, m, "TowerLeg", Vector3.new(0.9, H, 0.9), f * CFrame.new(s[1], H / 2, s[2]), look.rail, { Material = M.Metal, CanCollide = true })
	end
	for q = 1, 10 do
		part(c, m, "TowerRing", Vector3.new(5.3, 0.4, 5.3), f * CFrame.new(0, q * H / 11, 0), look.rail:Lerp(BLACK, 0.2), { Material = M.Metal })
		part(c, m, "TowerBrace", Vector3.new(0.4, H / 11 * 1.35, 0.4), f * CFrame.new(0, (q - 0.5) * H / 11, -2.2) * CFrame.Angles(0, 0, if q % 2 == 0 then 0.75 else -0.75), look.rail, { Material = M.Metal })
		part(c, m, "TowerBrace", Vector3.new(0.4, H / 11 * 1.35, 0.4), f * CFrame.new(0, (q - 0.5) * H / 11, 2.2) * CFrame.Angles(0, 0, if q % 2 == 0 then -0.75 else 0.75), look.rail, { Material = M.Metal })
	end
	part(c, m, "TowerFoot", Vector3.new(8, 1, 8), f * CFrame.new(0, 0.5, 0), look.pillar, { Material = M.Concrete })
	local head = part(c, m, "LampFrame", Vector3.new(14, 7, 1.6), f * CFrame.new(0, H + 3, -1) * CFrame.Angles(math.rad(-20), 0, 0), look.trim, { Material = M.Metal })
	for row = 0, 1 do
		for col = 0, 3 do
			part(c, m, "Lamp", Vector3.new(2.8, 2.6, 0.4), head.CFrame * CFrame.new(-4.8 + col * 3.2, -1.5 + row * 3, -0.9), hex("#fff6d8"), { Material = M.Neon })
		end
	end
	if look.glow then
		local light = Instance.new("SpotLight")
		light.Brightness = 2.5
		light.Range = 60
		light.Angle = 70
		light.Face = Enum.NormalId.Front
		light.Color = hex("#fff2d6")
		light.Parent = head
	end
end

-- ── The ground and backdrop ─────────────────────────────────────────────────────────────────

local SIZE = TrackKit.GRID * T
local MARGIN = 240

-- A four-sided peak (four corner wedges meeting at the top), w across the base, h high, its
-- base centred on cf.
local function peak(c: Ctx, into: Instance, name: string, w: number, h: number, cf: CFrame, color: Color3, mat: Enum.Material)
	local a = w / 4
	for q = 0, 3 do
		local yaw = q * math.pi / 2
		-- Each wedge's point (its +X, -Z corner) turned to face the middle.
		local dx, dz = math.cos(yaw) - math.sin(yaw), -math.sin(yaw) - math.cos(yaw)
		part(c, into, name, Vector3.new(w / 2, h, w / 2), cf * CFrame.new(-dx * a, h / 2, -dz * a) * CFrame.Angles(0, yaw, 0), color, { corner = true, Material = mat })
	end
end

local function ground(c: Ctx, into: Instance, building: boolean)
	local look = c.look
	local g = model("Ground", into)
	-- The grid's own ground and the run-off round it (one slab each, never under one another).
	part(c, g, "Field", Vector3.new(SIZE, 4, SIZE), CFrame.new(W(c, SIZE / 2, -2, SIZE / 2)), look.ground, { Material = look.groundMat, CanCollide = true })
	for _, b in { { -MARGIN, 0, 0, SIZE }, { SIZE, SIZE + MARGIN, 0, SIZE }, { -MARGIN, SIZE + MARGIN, -MARGIN, 0 }, { -MARGIN, SIZE + MARGIN, SIZE, SIZE + MARGIN } } do
		local w, d = b[2] - b[1], b[4] - b[3]
		part(c, g, "Runoff", Vector3.new(w, 4, d), CFrame.new(W(c, (b[1] + b[2]) / 2, -2.05, (b[3] + b[4]) / 2)), look.ground2, { Material = look.groundMat, CanCollide = true })
	end
	-- Far land under the backdrop ring, just below the run-off so the two never fight.
	local FAR = SIZE + MARGIN * 2 + 1400
	part(c, g, "FarLand", Vector3.new(FAR, 4, FAR), CFrame.new(W(c, SIZE / 2, -2.6, SIZE / 2)), look.ground2, { Material = look.groundMat })
	-- A fence round the grid's edge, and walls past it nothing gets over.
	local E = 12
	for _, side in { { -E, -E, SIZE + E, -E }, { SIZE + E, -E, SIZE + E, SIZE + E }, { SIZE + E, SIZE + E, -E, SIZE + E }, { -E, SIZE + E, -E, -E } } do
		local a = W(c, side[1], 0, side[2])
		local b = W(c, side[3], 0, side[4])
		local len = (b - a).Magnitude
		local mid = (a + b) / 2
		local cf = CFrame.lookAt(mid, b)
		part(c, g, "Fence", Vector3.new(0.4, 6, len), cf * CFrame.new(0, 3, 0), look.rail, { Material = M.DiamondPlate, Transparency = 0.35, CanCollide = true })
		part(c, g, "FenceTop", Vector3.new(0.6, 0.5, len), cf * CFrame.new(0, 6.2, 0), look.post, { Material = M.Metal })
		local posts = math.floor(len / 20)
		for q = 0, posts do
			part(c, g, "FencePost", Vector3.new(0.8, 6.6, 0.8), cf * CFrame.new(0, 3.3, -len / 2 + q * len / posts), look.post, { Material = M.Metal })
		end
		part(c, g, "Wall", Vector3.new(2, 120, len + 8), cf * CFrame.new(0, 60, 0), look.rail, { Transparency = 1, CanCollide = true, CanQuery = false })
	end
	-- Neon: a glowing grid on the ground.
	if look.glow then
		for i = 0, TrackKit.GRID do
			part(c, g, "NeonGrid", Vector3.new(0.6, 0.1, SIZE), CFrame.new(W(c, i * T, 0.06, SIZE / 2)), if i % 4 == 0 then look.accent else look.accent2, { Material = M.Neon, Transparency = 0.45 })
			part(c, g, "NeonGrid", Vector3.new(SIZE, 0.1, 0.6), CFrame.new(W(c, SIZE / 2, 0.06, i * T)), if i % 4 == 0 then look.accent else look.accent2, { Material = M.Neon, Transparency = 0.45 })
		end
	elseif building then
		-- The builder's grid: faint lines on the ground between the squares.
		for i = 0, TrackKit.GRID do
			part(c, g, "GridLine", Vector3.new(0.5, 0.1, SIZE), CFrame.new(W(c, i * T, 0.06, SIZE / 2)), WHITE, { Transparency = 0.55 })
			part(c, g, "GridLine", Vector3.new(SIZE, 0.1, 0.5), CFrame.new(W(c, SIZE / 2, 0.06, i * T)), WHITE, { Transparency = 0.55 })
		end
	end
	-- The backdrop: a ring of hills, mountains, mesas or towers well out past the fence.
	local rand = rng(77)
	local cx, cz = SIZE / 2, SIZE / 2
	local n = 26
	for k = 0, n - 1 do
		local ang = (k + rand() * 0.6) / n * math.pi * 2
		local dist = SIZE / 2 + MARGIN + 160 + rand() * 120
		local x, z = cx + math.cos(ang) * dist, cz + math.sin(ang) * dist
		if look.backdrop == "hills" then
			local r = 120 + rand() * 90
			part(c, g, "Hill", Vector3.new(r * 2.4, r * 0.9, r * 2), CFrame.new(W(c, x, -r * 0.12, z)) * CFrame.Angles(0, ang, 0), look.ground:Lerp(hex("#4f7a3a"), rand() * 0.5), { Shape = Enum.PartType.Ball, Material = M.Grass })
		elseif look.backdrop == "mountains" then
			-- A main peak with a lower shoulder beside it, rock below a snow cap.
			local hh = 200 + rand() * 180
			local base = CFrame.new(W(c, x, -6, z)) * CFrame.Angles(0, ang + rand() * 0.6, 0)
			for s = 0, 1 do
				local h = if s == 0 then hh else hh * (0.55 + rand() * 0.2)
				local w = h * 1.5
				local at = base * CFrame.new((s * 2 - 1) * hh * 0.35 * s, 0, s * hh * 0.25)
				peak(c, g, "Mountain", w, h, at, hex("#7d8da1"):Lerp(hex("#5e6d80"), rand()), M.Rock)
				peak(c, g, "MountainSnow", w * 0.42, h * 0.42, at * CFrame.new(0, h * 0.58 + 0.6, 0), hex("#f4f8fc"), M.Snow)
			end
		elseif look.backdrop == "mesas" then
			-- Layered rock: a wide scree foot, banded walls, a darker cap.
			local hh = 80 + rand() * 100
			local w = 120 + rand() * 120
			local cf = CFrame.new(W(c, x, 0, z)) * CFrame.Angles(0, ang, 0)
			local rock = hex("#c9875a"):Lerp(hex("#a8623d"), rand())
			part(c, g, "MesaFoot", Vector3.new(w * 1.25, hh * 0.3, w * 0.9), cf * CFrame.new(0, hh * 0.15 - 2, 0), rock:Lerp(hex("#d9a878"), 0.4), { Material = M.Sand })
			part(c, g, "Mesa", Vector3.new(w, hh, w * 0.7), cf * CFrame.new(0, hh / 2 - 2, 0), rock, { Material = M.Sandstone })
			for q = 1, 3 do
				part(c, g, "MesaBand", Vector3.new(w + 0.8, hh * 0.06, w * 0.7 + 0.8), cf * CFrame.new(0, q * hh * 0.24, 0), rock:Lerp(hex("#7a3f24"), 0.35), { Material = M.Sandstone })
			end
			part(c, g, "MesaCap", Vector3.new(w + 6, 8, w * 0.7 + 6), cf * CFrame.new(0, hh, 0), hex("#94573a"), { Material = M.Sandstone })
		else
			local hh = 120 + rand() * 260
			local w = 40 + rand() * 40
			local tower = part(c, g, "Tower", Vector3.new(w, hh, w), CFrame.new(W(c, x, hh / 2, z)) * CFrame.Angles(0, ang, 0), hex("#1d1a33"), { Material = M.Glass })
			part(c, g, "TowerEdge", Vector3.new(w + 1, 2, w + 1), tower.CFrame * CFrame.new(0, hh / 2, 0), if k % 2 == 0 then look.accent else look.accent2, { Material = M.Neon })
			for q = 1, 3 do
				part(c, g, "TowerBand", Vector3.new(w + 0.4, 1, w + 0.4), tower.CFrame * CFrame.new(0, -hh / 2 + q * hh / 4, 0), if (k + q) % 2 == 0 then look.accent2 else look.accent, { Material = M.Neon, Transparency = 0.3 })
			end
		end
	end
end

-- ── The whole stage ─────────────────────────────────────────────────────────────────────────

export type Opts = {
	origin: Vector3, -- the grid's (0, 0) corner in the world
	theme: string?,
	name: string?, -- on the start gantry
	building: boolean?, -- draw the builder's grid
	trees: any?, -- client/TownTrees (the towns' trees), if this side has them
	parent: Instance?,
}

local function onLapOf(walk: any): { [string]: any }
	local onLap: { [string]: any } = {}
	for _, st in walk.steps do
		onLap[`{st.piece}:{st.pass}`] = st
	end
	return onLap
end

-- What piece i's model depends on: the piece, how the lap drives each of its passes, the bridge
-- over it, the name (on the start) and the look. The builder keeps a piece's model while this
-- stays the same.
function TrackStage.pieceKey(i: number, pieces: { any }, walk: any, o: Opts, onLap: { [string]: any }?): string
	local p = pieces[i]
	local kind = TrackKit.BY_ID[p.k]
	local laps = onLap or onLapOf(walk)
	local out = { p.k, p.x, p.z, p.r, o.theme or "raceway", walk.levels[i] or 0, walk.upper[i] or "-" }
	if kind and not kind.scenery then
		for pi in kind.passes do
			local st = laps[`{i}:{pi}`]
			table.insert(out, if st then `{st.level}/{st.rise}/{st.back}` else "x")
		end
		if p.k == "start" then
			table.insert(out, o.name or "")
		end
	end
	return table.concat(out, ",")
end

-- The land round a stage (ground, fence, backdrop; the builder's grid lines when building).
function TrackStage.land(o: Opts): Model
	local look = TrackStage.LOOKS[o.theme or "raceway"] or TrackStage.LOOKS.raceway
	local root = Instance.new("Model")
	root.Name = "Land"
	local c: Ctx = { into = root, origin = o.origin, look = look, parts = 0 }
	ground(c, root, o.building == true)
	root:SetAttribute("Parts", c.parts)
	root.Parent = o.parent
	return root
end

-- Piece i of a track, road and dressing, in a Model of its own (nil for an unknown kind).
function TrackStage.piece(i: number, pieces: { any }, walk: any, o: Opts, onLap: { [string]: any }?): Model?
	local p = pieces[i]
	local kind = TrackKit.BY_ID[p.k]
	if not kind then
		return nil
	end
	onLap = onLap or onLapOf(walk)
	local look = TrackStage.LOOKS[o.theme or "raceway"] or TrackStage.LOOKS.raceway
	local pm = Instance.new("Model")
	pm.Name = `Piece{i}`
	local c: Ctx = { into = pm, origin = o.origin, look = look, parts = 0 }
	local dress = pm
	local level = walk.levels[i] or 0
	if kind.scenery then
		if p.k == "stand" then
			standDress(c, dress, p)
		elseif p.k == "trees" then
			treeDress(c, dress, p, o.trees)
		elseif p.k == "tyres" then
			tyresDress(c, dress, p)
		elseif p.k == "flags" then
			flagsDress(c, dress, p)
		else
			lightsDress(c, dress, p)
		end
		pm:SetAttribute("Parts", c.parts)
		pm.Parent = o.parent
		return pm
	end
	for pi, pass in kind.passes do
		local st = onLap[`{i}:{pi}`]
		local back = st and st.back or false
		local y0 = if st then st.level * LEVEL else 0
		local rise = if st then st.rise else (if pass.rise ~= 0 then pass.rise else 0)
		if not st and kind.id == "cross" and pi == 2 and walk.upper[i] then
			y0 = walk.upper[i] * LEVEL
		end
		local segs = TrackKit.placedPath(p, pass, back)
		local ro: RoadOpts = {}
		if kind.id == "cross" then
			ro.barriers = false
			ro.lines = false
		end
		if kind.id == "bank" then
			-- Banked: the outside of the bend lifted.
			-- (An arc turning with da > 0 bends right: its outside, the left, is lifted.)
			local turn = if segs[1][1] == "arc" and segs[1][6] > 0 then 1 else -1
			ro.bank = -turn * math.rad(13)
		end
		if kind.id == "jump" then
			-- Along the jump's own way (it's one-way, so never driven back).
			ro.heightAt = TrackKit.jumpHeight
			ro.gap = { TrackKit.JUMP.lip, TrackKit.JUMP.gap }
			local J = TrackKit.JUMP
			ro.breaks = { 0, J.lip0, J.lip0 + (J.lip - J.lip0) / 2, J.lip, J.gap, J.crest, J.crest + (J.land - J.crest) / 2, J.land, 2 * T }
		end
		if kind.id == "cross" and walk.upper[i] and st and st.level == walk.upper[i] then
			-- The bridge over the crossing: held up from its corners, clear of the road under it.
			ro.noPillars = true
		end
		road(c, pm, segs, y0, rise, ro)
		-- A bridge's lower road under a raised cross: the lower pass drawn at its own level.
	end
	-- Dressing per kind.
	if kind.id == "start" then
		startDress(c, dress, p, level * LEVEL, o.name)
	elseif kind.id == "jump" then
		jumpDress(c, dress, p, level * LEVEL)
	elseif kind.id == "loop" then
		loopDress(c, dress, p, level)
	elseif kind.id == "boost" then
		boostDress(c, dress, p, level * LEVEL)
	elseif kind.id == "cross" then
		-- The crossing's own markings: a yellow box on the asphalt (only when both are level).
		local f = frame(c, p, level * LEVEL + 0.4)
		if walk.upper[i] then
			-- The bridge's four legs at the square's corners, off both roads.
			local top = walk.upper[i] * LEVEL + 0.4 - 2.6
			for _, cx in { -1, 1 } do
				for _, cz in { -1, 1 } do
					local cf = frame(c, p, 0) * CFrame.new(cx * (HALF + 8), 0, cz * (HALF + 8))
					pillar(c, dress, cf.Position - c.origin, top)
				end
			end
			-- Beams joining the legs under the deck, alongside the road below it.
			local upperAlongX = onLap[`{i}:2`] ~= nil and onLap[`{i}:2`].level == walk.upper[i]
			for _, e in { -1, 1 } do
				local cf = frame(c, p, top - 1)
				if upperAlongX then
					part(c, dress, "BridgeBeam", Vector3.new(3, 2, (HALF + 8) * 2 + 5), cf * CFrame.new(e * (HALF + 8), 0, 0), look.pillar, { Material = M.Concrete })
				else
					part(c, dress, "BridgeBeam", Vector3.new((HALF + 8) * 2 + 5, 2, 3), cf * CFrame.new(0, 0, e * (HALF + 8)), look.pillar, { Material = M.Concrete })
				end
			end
		end
		if not walk.upper[i] then
			part(c, dress, "CrossBox", Vector3.new(HALF * 2 - 4, 0.1, HALF * 2 - 4), f * CFrame.new(0, 0.07, 0), look.accent, { Transparency = 0.55, Material = if look.glow then M.Neon else M.SmoothPlastic })
		end
	end
	pm:SetAttribute("Parts", c.parts)
	pm.Parent = o.parent
	return pm
end

-- Draws every piece of a track (walk: TrackKit.walk of the same pieces) into a new Model.
function TrackStage.build(pieces: { any }, walk: any, o: Opts): Model
	local root = Instance.new("Model")
	root.Name = "TrackStage"
	local sub = table.clone(o)
	sub.parent = root
	local land = TrackStage.land(sub)
	local count = land:GetAttribute("Parts") :: number
	local onLap = onLapOf(walk)
	for i in pieces do
		local m = TrackStage.piece(i, pieces, walk, sub, onLap)
		if m then
			count += m:GetAttribute("Parts") :: number
		end
	end
	root:SetAttribute("Parts", count)
	root.Parent = o.parent
	return root
end

-- One piece alone on a patch of its look's ground, for the builder's tray (the model's pivot is
-- the piece's middle at ground level).
function TrackStage.preview(kindId: string, theme: string?, trees: any?): Model
	local look = TrackStage.LOOKS[theme or "raceway"] or TrackStage.LOOKS.raceway
	local kind = TrackKit.BY_ID[kindId]
	local root = Instance.new("Model")
	root.Name = `Preview_{kindId}`
	-- Laid on square (2, 2) of a little patch so a 2 x 2 piece fits; the pivot at the middle of its
	-- squares.
	local p = { k = kindId, x = 2, z = 2, r = 0 }
	if kindId == "sbendL" then
		p.x = 3
	end
	local c: Ctx = { into = root, origin = Vector3.zero, look = look, parts = 0 }
	local cells = TrackKit.cells(p)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, cc in cells do
		x0, x1 = math.min(x0, cc[1]), math.max(x1, cc[1])
		z0, z1 = math.min(z0, cc[2]), math.max(z1, cc[2])
	end
	local w, d = (x1 - x0 + 1) * T, (z1 - z0 + 1) * T
	local mx, mz = (x0 + x1 + 1) / 2 * T, (z0 + z1 + 1) / 2 * T
	part(c, root, "Patch", Vector3.new(w + 24, 2, d + 24), CFrame.new(mx, -1, mz), look.ground, { Material = look.groundMat })
	local pieces = { p }
	local walk = { steps = {}, levels = {}, upper = {}, loose = {} }
	if kind and kind.passes[1] then
		for pi, pass in kind.passes do
			table.insert(walk.steps, { piece = 1, pass = pi, back = false, level = 0, rise = pass.rise })
		end
	end
	if kind and kind.scenery then
		if kindId == "stand" then
			standDress(c, root, p)
		elseif kindId == "trees" then
			treeDress(c, root, p, trees)
		elseif kindId == "tyres" then
			tyresDress(c, root, p)
		elseif kindId == "flags" then
			flagsDress(c, root, p)
		else
			lightsDress(c, root, p)
		end
	elseif kind then
		local pm = model("Piece", root)
		for pi, pass in kind.passes do
			local segs = TrackKit.placedPath(p, pass, false)
			local ro: RoadOpts = {}
			if kindId == "cross" then
				ro.barriers, ro.lines = false, false
			elseif kindId == "bank" then
				ro.bank = -(if segs[1][6] > 0 then 1 else -1) * math.rad(13)
			elseif kindId == "jump" then
				ro.heightAt = TrackKit.jumpHeight
				ro.gap = { TrackKit.JUMP.lip, TrackKit.JUMP.gap }
				local J = TrackKit.JUMP
				ro.breaks = { 0, J.lip0, J.lip0 + (J.lip - J.lip0) / 2, J.lip, J.gap, J.crest, J.crest + (J.land - J.crest) / 2, J.land, 2 * T }
			end
			road(c, pm, segs, 0, pass.rise, ro)
		end
		if kindId == "start" then
			startDress(c, root, p, 0, nil)
		elseif kindId == "jump" then
			jumpDress(c, root, p, 0)
		elseif kindId == "loop" then
			loopDress(c, root, p, 0)
		elseif kindId == "boost" then
			boostDress(c, root, p, 0)
		end
	end
	local _ = pieces
	root.WorldPivot = CFrame.new(mx, 0, mz)
	return root
end

-- How big a piece's patch is (studs across its widest side), for framing its tray picture.
function TrackStage.previewSize(kindId: string): number
	local kind = TrackKit.BY_ID[kindId]
	if not kind then
		return T
	end
	local x0, x1, z0, z1 = 0, 0, 0, 0
	for _, cc in kind.cells do
		x0, x1 = math.min(x0, cc[1]), math.max(x1, cc[1])
		z0, z1 = math.min(z0, cc[2]), math.max(z1, cc[2])
	end
	return math.max(x1 - x0 + 1, z1 - z0 + 1) * T + 24
end

return TrackStage
