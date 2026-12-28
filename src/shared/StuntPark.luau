--!strict
-- The stunt park beside the hub (server/World builds it; client/StuntPark scores the tricks;
-- server/Stunts keeps the top-runs board). It fills the meadow corner between the hub's west and
-- north roads, just off the hub square's corner, on one big asphalt pad:
--   - the Kicker: a yellow ramp over a row of buses, onto a landing ramp (lane along -x);
--   - the Mega Ramp: a tall red ramp over stacked crates onto a long landing (lane along +z);
--   - the Loop: a corkscrew loop-the-loop (needs speed: client/StuntPark carries the car round);
--   - the Drift Ring: a tyre-stack island ringed with cones to slide round;
--   - two little kickers on the far side, and the board by the corner, facing the hub.
-- Ramps carry a Kick attribute (how hard they throw the car up, against its speed).
--
-- Plain chunky parts in the hub plaza's style (shared/HubPlaza): big readable shapes, saturated
-- colours, thick trims, no lights or meshes, shadows only on the big pieces. About 260 parts.
-- The layout (rect, loop, drift ring) is plain numbers so plain Luau can read it; colours are made
-- only in build. Preview: tools/emulate/hub.luau (the stunt-* cameras).

local StuntPark = {}

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local PropDetail = shared("PropDetail")
local FlatPaint = shared("FlatPaint")

-- The pad: its middle (x, z), half its width, and its top (1 stud over the meadow, -0.9).
StuntPark.CX = -380
StuntPark.CZ = 380
StuntPark.HALF = 190
StuntPark.TOP = 0.1

-- The pad's extent (x0, x1, z0, z1).
function StuntPark.rectXZ(): (number, number, number, number)
	return StuntPark.CX - StuntPark.HALF, StuntPark.CX + StuntPark.HALF, StuntPark.CZ - StuntPark.HALF, StuntPark.CZ + StuntPark.HALF
end

-- Whether (x, z) is on the pad, or within margin studs of it.
function StuntPark.inside(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	local x0, x1, z0, z1 = StuntPark.rectXZ()
	return x >= x0 - m and x <= x1 + m and z >= z0 - m and z <= z1 + m
end

-- The loop: where the wheels touch down to start it (x, z), the way in (along -x), its radius (to
-- the wheels) and how far it shifts sideways (+z) by the top, so the way out misses the way in.
StuntPark.LOOP = { x = -400, z = 512, dirX = -1, dirZ = 0, r = 24, shift = 18, minSpeed = 30 }
-- The drift ring: its middle and the band to drift in (inner island to the cones).
StuntPark.DRIFT = { x = -440, z = 372, inner = 14, outer = 74 }
-- The board, by the pad's corner nearest the hub, facing it.
StuntPark.BOARD = { x = -176, z = 176 }

-- The two grandstands: their front edge's middle (x, z), the way they face (toward the pad), how
-- long they are and the words on their banner. Four tiers of seats each.
StuntPark.STANDS = {
	-- South (outside the south edge, west of the Mega Ramp's way in), facing north.
	{ x = -430, z = 184, fx = 0, fz = 1, len = 220, title = "STUNT PARK" },
	-- East (outside the east edge, north of the Kicker's way in), facing west.
	{ x = -184, z = 440, fx = -1, fz = 0, len = 220, title = "AIR TIME!" },
}
StuntPark.TIERS, StuntPark.TIER, StuntPark.RISE = 4, 7, 3 -- how many, how deep, how much each rises
StuntPark.BENCH = 6 -- blocks of seats along a tier

-- Every spot on the stands' benches a fan may sit on (client/HubCrowds), row by row:
-- { x, y (the bench's top), z, face x, face z, row }.
function StuntPark.seats(every: number?): { { number } }
	local e = every or 2.8
	local out = {}
	local row = 0
	for _, S in StuntPark.STANDS do
		local ax, az = -S.fz, S.fx
		local block = S.len / StuntPark.BENCH
		for k = 0, StuntPark.TIERS - 1 do
			row += 1
			local back = StuntPark.TIER * k + 2.1
			local y = StuntPark.TOP + StuntPark.RISE * (k + 1) + 1.4
			for b = 0, StuntPark.BENCH - 1 do
				local n = math.floor((block - 3.4) / e)
				local mid = (b + 0.5) * block - S.len / 2
				for i = 0, n do
					local off = mid + (i - n / 2) * e
					table.insert(out, { S.x - S.fx * back + ax * off, y, S.z - S.fz * back + az * off, S.fx, S.fz, row })
				end
			end
		end
	end
	return out
end

-- Kick strengths (client/StuntPark: up speed = 12 + Kick * speed, capped).
StuntPark.KICK = 0.62
StuntPark.MEGA = 0.8
StuntPark.MINI = 0.5
-- The speed each ramp throws the car off at (studs a second, along the ground): at least min, so
-- any car that reaches the lip clears the gap, and at most max, so a boosted car still lands on
-- the landing ramp and not in the barrier. Fitted to the gaps (tests/stunts.luau flies them).
StuntPark.FLOAT = 0.55 -- of gravity taken off while flying off a ramp
StuntPark.MAX_UP = 80 -- the fastest a ramp throws the car up, studs a second
StuntPark.LIFT = 12 -- up speed = LIFT + Kick * speed
StuntPark.LAUNCH = {
	Kicker = { 65, 78 }, -- lip x -336, landing deck from x -410, ramp down to -452
	MegaRamp = { 60, 78 }, -- lip z 340, landing deck from z 420, ramp down to 480
	MiniKicker = { 40, 90 }, -- flat ground past them
}

-- The loop's maths in plain numbers (tests/stunts.luau): the car's feet round the loop at angle t
-- (0 to 2 pi), the way it faces and its up, each { x, y, z }.
type V = { x: number, y: number, z: number }
function StuntPark.loopPoint(t: number): (V, V, V)
	local L = StuntPark.LOOP
	local fx, fz = L.dirX, L.dirZ
	local sx, sz = fz, -fx -- sideways: +z for a loop heading -x
	-- Eased sideways shift, so the car runs straight in and straight out.
	local s = (1 - math.cos(t / 2)) / 2
	local ds = math.sin(t / 2) / 4 * L.shift
	local r = L.r
	local along, upBy = r * math.sin(t), r - r * math.cos(t)
	local feet = { x = L.x + fx * along + sx * L.shift * s, y = StuntPark.TOP + upBy, z = L.z + fz * along + sz * L.shift * s }
	local tx, ty, tz = fx * r * math.cos(t) + sx * ds, r * math.sin(t), fz * r * math.cos(t) + sz * ds
	local tl = math.sqrt(tx * tx + ty * ty + tz * tz)
	local tangent = { x = tx / tl, y = ty / tl, z = tz / tl }
	local inward = { x = -fx * math.sin(t), y = math.cos(t), z = -fz * math.sin(t) }
	return feet, tangent, inward
end

-- The same as Vector3s (Roblox).
function StuntPark.loopAt(t: number): (Vector3, Vector3, Vector3)
	local f, tg, i = StuntPark.loopPoint(t)
	return Vector3.new(f.x, f.y, f.z), Vector3.new(tg.x, tg.y, tg.z), Vector3.new(i.x, i.y, i.z)
end

-- Everything below is Roblox only (Color3, parts).

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?): BasePart
	local p: BasePart = if opts and opts.wedge then Instance.new("WedgePart") else Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if opts then
		for k, v in opts do
			if k ~= "wedge" then
				(p :: any)[k] = v
			end
		end
	end
	p.Parent = parent
	return p
end


-- A ramp rising along dir (unit, flat) from `low` (its low edge's middle, on the pad) over length
-- studs to height h, width w across. Wedge parts: their tall back (+Z) faces the way up.
local function ramp(m: Instance, name: string, low: Vector3, dir: Vector3, length: number, h: number, w: number, color: Color3, trim: Color3, kick: number?): BasePart
	local mid = low + dir * (length / 2) + Vector3.new(0, h / 2, 0)
	local r = part(m, name, Vector3.new(w, h, length), CFrame.lookAt(mid, mid - dir), color, { wedge = true, CastShadow = true })
	if kick then
		r:SetAttribute("Kick", kick)
		local launch = StuntPark.LAUNCH[name]
		if launch then
			r:SetAttribute("LaunchMin", launch[1])
			r:SetAttribute("LaunchMax", launch[2])
		end
		-- A glowing bar along the lip, so the take-off reads from far back. Drive-through (it
		-- doesn't bump the car or count as ground).
		local slope = (dir * length + Vector3.new(0, h, 0)).Unit
		local normal = slope:Cross(Vector3.new(-dir.Z, 0, dir.X)).Unit
		if normal.Y < 0 then
			normal = -normal
		end
		local lip = low + dir * length + Vector3.new(0, h, 0) - slope * 1
		part(m, name .. "Lip", Vector3.new(w, 0.5, 1.6), CFrame.lookAt(lip + normal * 0.3, lip + normal * 0.3 + slope, normal), Color3.fromHex("#fff1a8"), { Material = Enum.Material.Neon, CanCollide = false, CanQuery = false })
	end
	-- Thick side rails, a little taller than the slope, along both edges.
	local across = Vector3.new(-dir.Z, 0, dir.X)
	for _, s in { -1, 1 } do
		local at = mid + across * (s * (w / 2 + 1)) + Vector3.new(0, 0.6, 0)
		part(m, name .. "Rail", Vector3.new(2, h + 1.2, length), CFrame.lookAt(at, at - dir), trim, { wedge = true })
	end
	return r
end

-- A landing ramp: the same shape the other way round (high where the jump comes in), with a flat
-- deck at the top.
local function landing(m: Instance, top: Vector3, dir: Vector3, length: number, h: number, w: number, deck: number, color: Color3, trim: Color3)
	ramp(m, "Landing", top + dir * deck + dir * length, -dir, length, h, w, color, trim, nil)
	local d = top + dir * (deck / 2) + Vector3.new(0, h / 2, 0)
	part(m, "LandingDeck", Vector3.new(w, h, deck), CFrame.lookAt(d, d + dir), color, { CastShadow = true })
end

-- Sign text on a part's Back (+Z) face.
local function signText(p: BasePart, text: string, color: Color3, canvas: Vector2)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.CanvasSize = canvas
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(0.92, 0.84)
	label.Position = UDim2.fromScale(0.04, 0.08)
	label.Font = Enum.Font.LuckiestGuy
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = text
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromHex("#10204a")
	stroke.Parent = label
	local SignText = require(script.Parent:WaitForChild("SignText")) :: any
	SignText.mark(label, "LuckiestGuy")
	label.Parent = gui
	gui.Parent = p
end

-- The crowd's side of the park (polish pass, 2026-12-08): grandstands outside the two edges that
-- face the hub, floodlight towers, banner boards on the barriers, a start arch over the Kicker's
-- lane and a tyre wall at its run-out. All outside the lanes, ramps, loop and drift ring.
-- Plain parts, shadows only on the big pieces, about 150 parts.
function StuntPark.dress(m: Instance, o: { winter: boolean, flags: { Color3 } })
	local T = StuntPark.TOP
	local x0, x1, z0, z1 = StuntPark.rectXZ()
	local CONCRETE = Color3.fromHex("#c9ccd6")
	local CONCRETE_DARK = Color3.fromHex("#9aa0ad")
	local BLUE = Color3.fromHex("#2f6fe4")
	local BLUE_DARK = Color3.fromHex("#1c3f94")
	local GOLD = Color3.fromHex("#ffc531")
	local GOLD_DARK = Color3.fromHex("#d8901c")
	local WHITE = Color3.fromHex("#f7f3ea")
	local RED = Color3.fromHex("#e8323c")
	local STEEL = Color3.fromHex("#3a4150")
	local LIGHT = Color3.fromHex("#fff4cc")
	local TYRE = Color3.fromHex("#26282d")
	local CREAM = Color3.fromHex("#fff4cc")
	local SNOW = Color3.fromHex("#f4f8fb")
	local SEATS = { o.flags[1], BLUE, o.flags[3] or RED, GOLD }
	local UP = CFrame.Angles(0, 0, math.pi / 2)

	-- A block lying along `along` (unit, flat) at `at`, `len` long, `h` tall, `d` deep.
	local function block(name: string, at: Vector3, along: Vector3, len: number, h: number, d: number, color: Color3, opts: { [string]: any }?): BasePart
		local cf = CFrame.lookAt(at, at + along)
		return part(m, name, Vector3.new(d, h, len), cf, color, opts)
	end

	-- A grandstand: front edge's middle at `front` (on the ground), facing `face` (toward the pad),
	-- `len` studs long. Four stepped tiers of seats, a back wall, a roof on posts and a banner.
	local function grandstand(front: Vector3, face: Vector3, len: number, title: string)
		local along = Vector3.new(-face.Z, 0, face.X)
		local TIER, RISE = StuntPark.TIER, StuntPark.RISE
		for k = 0, StuntPark.TIERS - 1 do
			local h = RISE * (k + 1)
			local mid = front - face * (TIER * (k + 0.5)) + Vector3.new(0, T + h / 2, 0)
			block("StandTier", mid, along, len, h, TIER, if k % 2 == 0 then CONCRETE else CONCRETE_DARK, { CastShadow = k == 3 })
			-- A row of seats along the tier's front half, in blocks of colour.
			local SEG = StuntPark.BENCH
			for s = 0, SEG - 1 do
				local off = (s + 0.5) / SEG * len - len / 2
				local at = mid + along * off + face * (TIER / 2 - 2.2) + Vector3.new(0, h / 2 + 0.7, 0)
				local colour = SEATS[(s + k) % #SEATS + 1]
				block("Seats", at, along, len / SEG - 1.2, 1.4, 2.6, colour)
				-- Its backrest along the back edge, a shade darker.
				block("SeatBack", at - face * 1.05 + Vector3.new(0, 1.6, 0), along, len / SEG - 1.2, 1.8, 0.4, colour:Lerp(Color3.new(0, 0, 0), 0.18))
			end
		end
		local depth = TIER * 4
		local back = front - face * (depth + 0.75)
		block("StandWall", back + Vector3.new(0, T + 9, 0), along, len + 2, 18, 1.5, BLUE_DARK, { CastShadow = true })
		block("StandWallTrim", back + Vector3.new(0, T + 18.4, 0), along, len + 3, 1.2, 2.2, GOLD)
		-- Roof posts at the back (after the roof, below) and the roof leaning out over the seats.
		-- The roof: a striped canopy, leaning a little toward the pad.
		local roofMid = front - face * (depth / 2) + Vector3.new(0, T + 26.5, 0)
		local STRIPES = 10
		local roof: BasePart = nil :: any
		for k = 0, STRIPES - 1 do
			local off = ((k + 0.5) / STRIPES - 0.5) * (len + 4)
			local stripe = block("Roof", roofMid + along * off, along, (len + 4) / STRIPES, 1.2, depth + 6, if k % 2 == 0 then RED elseif o.winter then SNOW else WHITE, { CastShadow = true })
			-- (Whichever way round gets its low edge on the pad's side: the edge, banner and posts
			-- are fitted to that.)
			local flat = stripe.CFrame
			stripe.CFrame = flat * CFrame.Angles(0, 0, math.rad(4))
			if stripe.CFrame.UpVector:Dot(face) < 0 then
				stripe.CFrame = flat * CFrame.Angles(0, 0, math.rad(-4))
			end
			roof = stripe
		end
		-- Each post up into the roof's underside where it stands (the roof leans, so the height
		-- there isn't the roof's middle's: cut short, the roof floated over them on some stands).
		local up = roof.CFrame.UpVector
		local under = roof.CFrame.Position - up * 0.6
		for _, s in { -0.5, 0, 0.5 } do
			local p = back + along * (s * len) + face * 1.5
			local top = under.Y - (up.X * (p.X - under.X) + up.Z * (p.Z - under.Z)) / up.Y + 0.3
			part(m, "RoofPost", Vector3.new(1.6, top - T, 1.6), CFrame.new(p.X, (T + top) / 2, p.Z), STEEL)
		end
		-- The park's name on the back wall too, for everyone walking up from the hub.
		local backSign = back - face * 1 + Vector3.new(0, T + 11, 0)
		part(m, "BackSignTrim", Vector3.new(len * 0.42 + 1.6, 7.6, 0.4), CFrame.lookAt(backSign + face * 0.2, backSign + face * 1.2), GOLD)
		local bs = part(m, "BackSign", Vector3.new(len * 0.42, 6.2, 0.6), CFrame.lookAt(backSign - face * 0.2, backSign + face), RED)
		signText(bs, "STUNT PARK", CREAM, Vector2.new(560, 70))
		block("RoofEdge", front + face * 3 + Vector3.new(0, T + 25.6, 0), along, len + 4, 1.6, 1, RED)
		-- The banner hanging from the roof's front edge, text toward the pad.
		-- (Its front 0.2 behind the roof edge's and its top under it: flush, they flickered.)
		local bAt = front + face * 3 + Vector3.new(0, T + 22.3, 0)
		local banner = part(m, "StandBanner", Vector3.new(len * 0.5, 5, 0.6), CFrame.lookAt(bAt, bAt - face), BLUE)
		signText(banner, title, CREAM, Vector2.new(600, 60))
		part(m, "StandBannerTrim", Vector3.new(len * 0.5 + 1.6, 6.4, 0.4), CFrame.lookAt(bAt - face * 0.4, bAt - face * 1.4), GOLD)
	end
	for _, S in StuntPark.STANDS do
		grandstand(Vector3.new(S.x, 0, S.z), Vector3.new(S.fx, 0, S.fz), S.len, S.title)
	end

	-- Floodlight towers: a steel mast, a crossbar and four glowing lamp heads facing the middle.
	local centre = Vector3.new(StuntPark.CX, T, StuntPark.CZ)
	local function tower(x: number, z: number)
		local base = Vector3.new(x, T, z)
		part(m, "TowerFoot", Vector3.new(6, 2, 6), CFrame.new(base + Vector3.new(0, 1, 0)), CONCRETE_DARK)
		part(m, "TowerMast", Vector3.new(2.2, 62, 2.2), CFrame.new(base + Vector3.new(0, 32, 0)), STEEL, { CastShadow = true })
		local toMid = (centre - base) * Vector3.new(1, 0, 1)
		local headAt = base + Vector3.new(0, 62, 0)
		local head = CFrame.lookAt(headAt, headAt + toMid.Unit)
		part(m, "TowerFrame", Vector3.new(15, 8, 1.6), head, STEEL)
		for i = 0, 3 do
			local lx, ly = if i % 2 == 0 then -3.4 else 3.4, if i < 2 then 1.9 else -1.9
			part(m, "TowerLamp", Vector3.new(5.6, 3, 0.6), head * CFrame.new(lx, ly, -1), LIGHT, { Material = Enum.Material.Neon })
		end
		part(m, "TowerCap", Vector3.new(16, 0.8, 3), head * CFrame.new(0, 4.4, 0.2), GOLD)
	end
	tower(x0 + 20, z1 - 20)
	tower(x1 + 16, z1 - 8)
	tower(x0 + 8, z0 - 16)

	-- Banner boards on the barriers' inner sides (north and west), facing into the park.
	local BOARDS = { "FULL SEND", "BIG AIR", "LOOP IT!", "DRIFT ZONE", "NO BRAKES", "STUNT PARK" }
	local n = 0
	local function wallBoard(x: number, z: number, inward: Vector3)
		n += 1
		local at = Vector3.new(x, T + 7.5, z)
		local along = Vector3.new(-inward.Z, 0, inward.X)
		for _, s in { -1, 1 } do
			part(m, "BoardLeg", Vector3.new(1, 6, 1), CFrame.new(at + along * (s * 8) + Vector3.new(0, -4.5, 0)), STEEL)
		end
		part(m, "WallBoardTrim", Vector3.new(19, 6.6, 0.4), CFrame.lookAt(at - inward * 0.4, at - inward * 1.4), GOLD)
		local b = part(m, "WallBoard", Vector3.new(18, 5.6, 0.6), CFrame.lookAt(at, at - inward), if n % 2 == 0 then RED else BLUE_DARK)
		signText(b, BOARDS[(n - 1) % #BOARDS + 1], CREAM, Vector2.new(360, 110))
	end
	local south = Vector3.new(0, 0, -1)
	for _, x in { -525, -475, -325, -265 } do
		wallBoard(x, z1 - 5, south)
	end
	for _, z in { 370, 520 } do
		wallBoard(x0 + 5, z, Vector3.new(1, 0, 0))
	end

	-- A start arch over the Kicker's lane, like the Mega Ramp's.
	local archAt = Vector3.new(-292, T, 240)
	local across = Vector3.new(0, 0, 1)
	for _, s in { -1, 1 } do
		part(m, "KickArchPost", Vector3.new(4, 24, 4), CFrame.new(archAt + across * (s * 20) + Vector3.new(0, 12, 0)), BLUE)
		part(m, "KickArchFoot", Vector3.new(6, 2, 6), CFrame.new(archAt + across * (s * 20) + Vector3.new(0, 1, 0)), GOLD_DARK)
	end
	local beamAt = archAt + Vector3.new(0, 26, 0)
	local east = Vector3.new(1, 0, 0)
	local beam = part(m, "KickArchBeam", Vector3.new(46, 6, 4.6), CFrame.lookAt(beamAt, beamAt - east), BLUE_DARK)
	signText(beam, "THE KICKER", CREAM, Vector2.new(460, 60))
	part(m, "KickArchTrim", Vector3.new(4.4, 1.4, 48), CFrame.new(beamAt + Vector3.new(0, 3.7, 0)), GOLD)
	part(m, "KickArchTrim", Vector3.new(4.4, 1.4, 48), CFrame.new(beamAt + Vector3.new(0, -3.7, 0)), GOLD)

	-- A tyre wall at the Kicker's run-out, against the west barrier.
	for i = 0, 5 do
		for j = 0, 1 do
			local at = Vector3.new(x0 + 6, T + 1.5 + j * 3, 222 + i * 7.2)
			part(m, "TyreWall", Vector3.new(3, 6.6, 6.6), CFrame.new(at) * UP, if (i + j) % 2 == 0 then TYRE else RED, { Shape = Enum.PartType.Cylinder })
		end
	end
end

-- Arrows painted on the pad pointing the way into a feature: count of them from `from`, spacing
-- apart along dir. Drive-through, and not ground (CanQuery off), so they never bump the car.
local function arrows(m: Instance, from: Vector3, dir: Vector3, count: number, spacing: number, color: Color3)
	local side = Vector3.new(-dir.Z, 0, dir.X)
	local a = math.rad(40)
	for k = 0, count - 1 do
		local tip = from + dir * (k * spacing) + Vector3.new(0, 0.15, 0)
		for _, s in { -1, 1 } do
			local bar = (-dir * math.cos(a) + side * (s * math.sin(a))).Unit
			local c = tip + bar * 4.5
			local p = part(m, "Arrow", Vector3.new(1.6, 0.3, 9.5), CFrame.lookAt(c, c + bar), color, { CanCollide = false, CanQuery = false })
			FlatPaint.mark(p, 0.3)
		end
	end
end

-- A traffic cone on the pad at (x, z), 3.6 tall: a square rubber foot, a body in three tiers with a
-- white band, and a tip. The body stops the car; the rest is only looks.
local function cone(m: Instance, x: number, z: number, color: Color3, white: Color3, rubber: Color3)
	local T = StuntPark.TOP
	local up = CFrame.Angles(0, 0, math.pi / 2)
	local function tier(name: string, y: number, h: number, d: number, c: Color3, solid: boolean?)
		part(m, name, Vector3.new(h, d, d), CFrame.new(x, T + y + h / 2, z) * up, c, { Shape = Enum.PartType.Cylinder, CanCollide = solid == true, CanQuery = solid == true })
	end
	part(m, "ConeFoot", Vector3.new(2.8, 0.4, 2.8), CFrame.new(x, T + 0.2, z), rubber, { CanCollide = false, CanQuery = false })
	tier("Cone", 0.4, 1.1, 2, color, true)
	tier("ConeBand", 1.5, 0.8, 1.55, white)
	tier("ConeTop", 2.3, 0.8, 1.1, color)
	tier("ConeTip", 3.1, 0.5, 0.65, color)
end

-- Paint on the pad from (x0, z0) to (x1, z1), w across, its top h over the pad. Drive-through.
local function paint(m: Instance, name: string, x0: number, z0: number, x1: number, z1: number, w: number, h: number, color: Color3, opts: { [string]: any }?)
	local a, b = Vector3.new(x0, StuntPark.TOP + h - 0.15, z0), Vector3.new(x1, StuntPark.TOP + h - 0.15, z1)
	local p = part(m, name, Vector3.new(w, 0.3, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, opts)
	p.CanCollide = false
	p.CanQuery = false
	-- (Flush up close, the tyre marks still under the lines.)
	FlatPaint.mark(p, h, h / 5)
end

function StuntPark.build(parent: Instance, season: string?): Model
	local ASPHALT = Color3.fromHex("#4d5666")
	local KERB_A = Color3.fromHex("#e8412c")
	local KERB_B = Color3.fromHex("#f7f3ea")
	local YELLOW = Color3.fromHex("#ffc531")
	local ORANGE = Color3.fromHex("#ff7a1a")
	local RED = Color3.fromHex("#e8323c")
	local WHITE = Color3.fromHex("#f7f3ea")
	local BLUE = Color3.fromHex("#2f6fe4")
	local BLUE_DARK = Color3.fromHex("#1c3f94")
	local TEAL = Color3.fromHex("#19b5a5")
	local GOLD = Color3.fromHex("#ffc531")
	local GOLD_DARK = Color3.fromHex("#d8901c")
	local TYRE = Color3.fromHex("#26282d")
	local LIME = Color3.fromHex("#8fd14f")
	local GLASS = Color3.fromHex("#20304a")
	local CRATES = { Color3.fromHex("#2f6fe4"), Color3.fromHex("#e8323c"), Color3.fromHex("#16807f"), Color3.fromHex("#ff7a1a") }
	local FLAGS: { [string]: { Color3 } } = {
		winter = { Color3.fromHex("#4fc3f7"), Color3.fromHex("#f4f8fb"), Color3.fromHex("#e53935") },
		fall = { Color3.fromHex("#ff7a1a"), Color3.fromHex("#ffc531"), Color3.fromHex("#e8452c") },
		spring = { Color3.fromHex("#ff8fb8"), Color3.fromHex("#8fd14f"), Color3.fromHex("#fff176") },
		summer = { Color3.fromHex("#ffc531"), Color3.fromHex("#2f6fe4"), Color3.fromHex("#e8323c") },
	}
	local flags = FLAGS[season or "summer"] or FLAGS.summer
	local winter = season == "winter"
	local SNOW = Color3.fromHex("#f4f8fb")

	local UP = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder standing up
	local m = Instance.new("Model")
	m.Name = "StuntPark"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local T = StuntPark.TOP
	local cx, cz, half = StuntPark.CX, StuntPark.CZ, StuntPark.HALF
	local x0, x1, z0, z1 = StuntPark.rectXZ()

	-- The pad: one slab from the meadow's top up to T.
	part(m, "Pad", Vector3.new(half * 2, 1, half * 2), CFrame.new(cx, T - 0.5, cz), ASPHALT)

	-- Red and white barriers round the edge, with two ways in on the hub's side: the Kicker's lane
	-- on the east edge and the Mega Ramp's on the south.
	local SEG = 20
	local function barrierEdge(fromA: Vector3, toB: Vector3, gaps: { { number } })
		local d = toB - fromA
		local n = math.floor(d.Magnitude / SEG + 0.5)
		local dir = d.Unit
		for k = 0, n - 1 do
			local a = fromA + dir * (k * SEG)
			local mid = a + dir * (SEG / 2)
			local along = if math.abs(dir.X) > 0.5 then mid.X else mid.Z
			local skip = false
			for _, g in gaps do
				if along > g[1] and along < g[2] then
					skip = true
				end
			end
			if not skip then
				local at = mid + Vector3.new(0, T + 1.5, 0)
				part(m, "Barrier", Vector3.new(2.5, 3, SEG), CFrame.lookAt(at, at + dir), if k % 2 == 0 then KERB_A else KERB_B)
				if winter and k % 2 == 0 then
					local s = at + Vector3.new(0, 1.75, 0)
					part(m, "Snow", Vector3.new(2.7, 0.5, SEG - 2), CFrame.lookAt(s, s + dir), SNOW)
				end
			end
		end
	end
	local inset = 1.5
	barrierEdge(Vector3.new(x1 - inset, 0, z0), Vector3.new(x1 - inset, 0, z1), { { 200, 290 } }) -- east: Kicker lane
	barrierEdge(Vector3.new(x0, 0, z0 + inset), Vector3.new(x1, 0, z0 + inset), { { -290, -200 } }) -- south: Mega lane
	barrierEdge(Vector3.new(x0 + inset, 0, z0), Vector3.new(x0 + inset, 0, z1), {})
	barrierEdge(Vector3.new(x0, 0, z1 - inset), Vector3.new(x1, 0, z1 - inset), {})

	-- Flag poles at the corners and beside the ways in.
	local function flag(x: number, z: number, i: number)
		part(m, "FlagPole", Vector3.new(30, 1.4, 1.4), CFrame.new(x, T + 15, z) * UP, WHITE, { Shape = Enum.PartType.Cylinder })
		part(m, "FlagCap", Vector3.new(2.4, 2.4, 2.4), CFrame.new(x, T + 30.5, z), GOLD, { Shape = Enum.PartType.Ball })
		part(m, "Flag", Vector3.new(0.4, 6, 10), CFrame.new(x, T + 26, z + 5), flags[(i - 1) % #flags + 1], { Material = Enum.Material.Fabric })
	end
	flag(x0 + 6, z0 + 6, 1)
	flag(x0 + 6, z1 - 6, 2)
	flag(x1 - 6, z1 - 6, 3)
	flag(x1 - 6, z0 + 6, 1)
	flag(x1 - 6, 290 + 4, 3)
	flag(-290 - 4, z0 + 6, 2)

	-- The Kicker (lane along -x at z = 240): a yellow ramp, three buses, a landing ramp.
	local west = Vector3.new(-1, 0, 0)
	local kick = ramp(m, "Kicker", Vector3.new(-300, T, 240), west, 36, 8, 30, YELLOW, ORANGE, StuntPark.KICK)
	kick.CastShadow = true
	for i, x in { -362, -377, -392 } do
		local at = Vector3.new(x, T + 3.6, 240)
		part(m, "Bus", Vector3.new(11, 7.2, 28), CFrame.new(at), if i == 2 then YELLOW else LIME, { CastShadow = true })
		-- Windows down both sides and a white roof.
		for _, s in { -1, 1 } do
			part(m, "BusWindows", Vector3.new(0.4, 2.4, 22), CFrame.new(at + Vector3.new(s * 5.7, 1.2, 0)), GLASS)
		end
		part(m, "BusRoof", Vector3.new(11.6, 0.6, 28.6), CFrame.new(at + Vector3.new(0, 3.9, 0)), if winter then SNOW else WHITE)
		for _, s in { -1, 1 } do
			for _, w in { -9, 9 } do
				part(m, "BusWheel", Vector3.new(1.2, 4, 4), CFrame.new(at + Vector3.new(s * 5.8, -1.6, w)), TYRE, { Shape = Enum.PartType.Cylinder })
				part(m, "BusHub", Vector3.new(0.3, 1.8, 1.8), CFrame.new(at + Vector3.new(s * 6.5, -1.6, w)), WHITE, { Shape = Enum.PartType.Cylinder })
			end
			-- A stripe under the windows, and the posts between them.
			part(m, "BusStripe", Vector3.new(0.3, 0.7, 27), CFrame.new(at + Vector3.new(s * 5.6, -0.4, 0)), if i == 2 then RED else BLUE_DARK)
			for _, w in { -5.5, 0, 5.5 } do
				part(m, "BusPillar", Vector3.new(0.3, 2.6, 0.7), CFrame.new(at + Vector3.new(s * 5.9, 1.2, w)), if i == 2 then YELLOW else LIME)
			end
		end
		-- Its front and back: a windscreen, a bumper, and the lamps (white before, red behind).
		for _, e in { -1, 1 } do
			part(m, "BusScreen", Vector3.new(9.4, if e < 0 then 3 else 2.2, 0.4), CFrame.new(at + Vector3.new(0, 1.1, e * 14)), GLASS)
			part(m, "BusBumper", Vector3.new(11.2, 0.9, 0.9), CFrame.new(at + Vector3.new(0, -2.7, e * 14.2)), TYRE)
			for _, s in { -1, 1 } do
				part(m, "BusLamp", Vector3.new(1.5, 1, 0.4), CFrame.new(at + Vector3.new(s * 4.2, -1.4, e * 14)), if e < 0 then Color3.fromHex("#fff1c4") else RED, { Material = Enum.Material.Neon })
			end
		end
	end
	landing(m, Vector3.new(-410, T, 240), west, 36, 8, 30, 6, YELLOW, ORANGE)
	-- (One at the way in, then two at the ramp: clear of where the two lanes cross.)
	arrows(m, Vector3.new(-208.5, T, 240), west, 1, 20, YELLOW)
	arrows(m, Vector3.new(-268, T, 240), west, 2, 16, YELLOW)

	-- The Mega Ramp (lane along +z at x = -240): tall and red, over stacked crates.
	local north = Vector3.new(0, 0, 1)
	local mega = ramp(m, "MegaRamp", Vector3.new(-240, T, 290), north, 50, 16, 34, RED, WHITE, StuntPark.MEGA)
	mega.CastShadow = true
	-- A gold arch over the take-off, with the name on it.
	local archAt = Vector3.new(-240, T, 295)
	for _, s in { -1, 1 } do
		part(m, "ArchPost", Vector3.new(4, 26, 4), CFrame.new(archAt + Vector3.new(s * 22, 13, 0)), BLUE)
		part(m, "ArchFoot", Vector3.new(6, 2, 6), CFrame.new(archAt + Vector3.new(s * 22, 1, 0)), GOLD_DARK)
	end
	local beam = part(m, "ArchBeam", Vector3.new(50, 7, 4.6), CFrame.new(archAt + Vector3.new(0, 28, 0)) * CFrame.Angles(0, math.pi, 0), BLUE_DARK)
	part(m, "ArchTrim", Vector3.new(52, 1.4, 4.4), CFrame.new(archAt + Vector3.new(0, 32.2, 0)), GOLD)
	part(m, "ArchTrim", Vector3.new(52, 1.4, 4.4), CFrame.new(archAt + Vector3.new(0, 23.8, 0)), GOLD)
	local sign = Instance.new("SurfaceGui")
	sign.Face = Enum.NormalId.Back
	sign.CanvasSize = Vector2.new(500, 70)
	sign.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.LuckiestGuy
	label.TextScaled = true
	label.TextColor3 = Color3.fromHex("#fff4cc")
	label.Text = "MEGA RAMP"
	local SignText = require(script.Parent:WaitForChild("SignText")) :: any
	SignText.sides(label)
	SignText.mark(label, "LuckiestGuy")
	label.Parent = sign
	sign.Parent = beam
	for k = 0, 2 do
		for j = 0, 1 do
			local at = Vector3.new(-240 + (j - 0.5) * 16, T + 5, 378 + k * 16)
			local colour = CRATES[(k + j) % #CRATES + 1]
			part(m, "Crate", Vector3.new(14, 10, 14), CFrame.new(at), colour, { CastShadow = true })
			-- Corner posts and cross braces (shared/PropDetail), a darker shade of the crate.
			for _, t in PropDetail.crate(14, 10, 14) do
				part(m, t.n, Vector3.new(t.w, t.h, t.d), CFrame.new(at + Vector3.new(t.x, t.y, t.z)) * CFrame.Angles(0, 0, t.rz), colour:Lerp(Color3.new(0, 0, 0), 0.3))
			end
		end
	end
	landing(m, Vector3.new(-240, T, 420), north, 50, 16, 34, 10, RED, WHITE)
	arrows(m, Vector3.new(-240, T, 208.5), north, 1, 20, RED)
	arrows(m, Vector3.new(-240, T, 264), north, 2, 14, RED)

	-- The Loop: a corkscrew of blue and teal pieces round the wheels' path, on gold legs.
	local L = StuntPark.LOOP
	local N = 30
	local piece = 2 * math.pi * (L.r + 0.8) / N * 1.12
	for k = 0, N - 1 do
		local t = (k + 0.5) / N * 2 * math.pi
		if t > 0.35 and t < 2 * math.pi - 0.35 then
			local feet, tangent, inward = StuntPark.loopAt(t)
			local at = feet - inward * 0.8
			part(m, "LoopTrack", Vector3.new(16, 1.6, piece), CFrame.lookAt(at, at + tangent, inward), if k % 2 == 0 then BLUE else TEAL, { CanCollide = false, CanQuery = false })
			-- Gold rails along both edges.
			local across = tangent:Cross(inward).Unit
			for _, s in { -1, 1 } do
				local r = at + across * (s * 8.6) + inward * 0.9
				part(m, "LoopRail", Vector3.new(1.2, 2.6, piece), CFrame.lookAt(r, r + tangent, inward), GOLD, { CanCollide = false, CanQuery = false })
			end
		end
	end
	-- Two tall legs either side holding a beam over the top.
	local loopMid = Vector3.new(L.x, T, L.z + L.shift / 2)
	for _, s in { -1, 1 } do
		local leg = loopMid + Vector3.new(0, 0, s * 26)
		part(m, "LoopLeg", Vector3.new(3, 54, 3), CFrame.new(leg + Vector3.new(0, 27, 0)), GOLD_DARK, { CastShadow = true })
		part(m, "LoopFoot", Vector3.new(7, 2, 7), CFrame.new(leg + Vector3.new(0, 1, 0)), BLUE_DARK)
	end
	part(m, "LoopBeam", Vector3.new(4, 4, 56), CFrame.new(loopMid + Vector3.new(0, 55, 0)), GOLD)
	-- Chevrons on the pad before the way in: a row of cones each side.
	for k = 1, 6 do
		for _, s in { -1, 1 } do
			cone(m, L.x + 12 + k * 12, L.z + s * 11, ORANGE, WHITE, TYRE)
		end
	end
	arrows(m, Vector3.new(L.x + 70, T, L.z), Vector3.new(L.dirX, 0, L.dirZ), 3, 18, TEAL)

	-- The Drift Ring: a tyre-stack island in the middle and a ring of cones round the outside.
	local D = StuntPark.DRIFT
	local centre = Vector3.new(D.x, T, D.z)
	-- (What the car bumps into is one plain drum round the lot.)
	part(m, "Tyres", Vector3.new(6, D.inner * 2, D.inner * 2), CFrame.new(centre + Vector3.new(0, 3, 0)) * UP, TYRE, { Shape = Enum.PartType.Cylinder, Transparency = 1 })
	local STACKS = 16
	for k = 0, STACKS - 1 do
		local a = k / STACKS * 2 * math.pi
		local at = centre + Vector3.new(math.cos(a), 0, math.sin(a)) * (D.inner - 2.5)
		for j = 0, 2 do
			-- Stacked a little unevenly, the middle tyre painted red or white all the way round.
			local lean = Vector3.new(math.cos(a * 3 + j * 2), 0, math.sin(a * 5 + j)) * 0.18
			local colour = if j ~= 1 then TYRE elseif k % 2 == 0 then RED else WHITE
			part(m, "Tyre", Vector3.new(1.5, 4.5, 4.5), CFrame.new(at + lean + Vector3.new(0, 0.8 + j * 1.6, 0)) * UP, colour, { Shape = Enum.PartType.Cylinder, CanCollide = false, CanQuery = false, CastShadow = j == 2 })
		end
		part(m, "TyreHole", Vector3.new(0.2, 2.3, 2.3), CFrame.new(at + Vector3.new(0, 4.83, 0)) * UP, Color3.fromHex("#0e0f12"), { Shape = Enum.PartType.Cylinder, CanCollide = false, CanQuery = false })
	end
	-- Inside the ring: a gold-rimmed plinth with the park's sign on all four sides, and the flag.
	part(m, "DriftPlinth", Vector3.new(6.4, 17, 17), CFrame.new(centre + Vector3.new(0, 3.2, 0)) * UP, BLUE_DARK, { Shape = Enum.PartType.Cylinder, CastShadow = true })
	part(m, "DriftPlinthRim", Vector3.new(0.9, 18.2, 18.2), CFrame.new(centre + Vector3.new(0, 6.5, 0)) * UP, GOLD, { Shape = Enum.PartType.Cylinder })
	part(m, "DriftBox", Vector3.new(11, 4.6, 11), CFrame.new(centre + Vector3.new(0, 9.25, 0)), RED, { CastShadow = true })
	part(m, "DriftBoxCap", Vector3.new(12, 0.8, 12), CFrame.new(centre + Vector3.new(0, 11.95, 0)), GOLD)
	for k = 0, 3 do
		local out = CFrame.new(centre + Vector3.new(0, 9.25, 0)) * CFrame.Angles(0, k * math.pi / 2, 0) * CFrame.new(0, 0, 5.65)
		signText(part(m, "DriftSign", Vector3.new(10.4, 3.6, 0.3), out, BLUE_DARK), "DRIFT ZONE", Color3.fromHex("#fff4cc"), Vector2.new(360, 124))
	end
	part(m, "DriftPole", Vector3.new(22, 1.2, 1.2), CFrame.new(centre + Vector3.new(0, 23, 0)) * UP, WHITE, { Shape = Enum.PartType.Cylinder })
	-- (A chequered flag: one plain dark sheet read as a blank sign.)
	for r = 0, 3 do
		for c = 0, 5 do
			part(m, "DriftFlag", Vector3.new(0.4, 1.5, 1.5), CFrame.new(centre + Vector3.new(0, 28.75 + r * 1.5, 0.75 + c * 1.5)), if (r + c) % 2 == 0 then WHITE else Color3.fromHex("#1b1f2a"), { Material = Enum.Material.Fabric })
		end
	end
	local CONES = 24
	for k = 0, CONES - 1 do
		local a = k / CONES * 2 * math.pi
		local at = centre + Vector3.new(math.cos(a), 0, math.sin(a)) * D.outer
		cone(m, at.X, at.Z, if k % 2 == 0 then ORANGE else YELLOW, WHITE, TYRE)
	end

	-- Paint on the pad: the drift ring's lines, dark tyre marks round it, and the lanes' edges and
	-- start lines, so the bare asphalt reads as a track. (The marks lie lower than the lines, and
	-- none cross at the same height, so nothing flickers.)
	local MARK = Color3.fromHex("#363d4a")
	local LINE = Color3.fromHex("#e9e4d8")
	local function arc(name: string, r: number, from: number, to: number, n: number, w: number, h: number, color: Color3, dash: boolean?)
		for k = 0, n - 1 do
			if not (dash and k % 2 == 1) then
				local a, b = from + (to - from) * k / n, from + (to - from) * (k + 1) / n
				if not dash then
					-- (A little longer, so the pieces meet along the ring's outer edge too.)
					local more = math.atan((r + w / 2) / r * math.tan((b - a) / 2)) - (b - a) / 2
					a, b = a - more, b + more
				end
				paint(m, name, D.x + math.cos(a) * r, D.z + math.sin(a) * r, D.x + math.cos(b) * r, D.z + math.sin(b) * r, w, h, color)
			end
		end
	end
	arc("RingLine", D.outer - 5, 0, 2 * math.pi, 48, 1.4, 0.3, LINE, true)
	arc("RingLine", D.inner + 5, 0, 2 * math.pi, 48, 1.2, 0.3, YELLOW)
	for i, t in { { 34, 0.2, 2.1 }, { 41, 1.6, 3.9 }, { 48, 3.3, 5.2 }, { 38, 4.4, 6.3 }, { 56, 5.4, 7.2 }, { 53, 2.2, 3.3 } } do
		for _, s in { -1.7, 1.7 } do
			arc("TyreMark", t[1] + s, t[2], t[3], 12, 0.9, 0.1 + i * 0.012, MARK)
		end
	end
	for _, s in { -1, 1 } do
		paint(m, "LaneLine", -198, 240 + s * 19, -300, 240 + s * 19, 1, 0.3, LINE)
		paint(m, "LaneLine", -240 + s * 21, 198, -240 + s * 21, 288, 1, 0.3, LINE)
	end
	-- (Chequered start lines just inside each way in.)
	for k = 0, 9 do
		for j = 0, 1 do
			local c = if (k + j) % 2 == 0 then LINE else Color3.fromHex("#1b1f27")
			paint(m, "StartCheck", -193 - j * 3.4, 240 - 17 + k * 3.4, -193 - j * 3.4, 240 - 17 + (k + 1) * 3.4, 3.4, 0.3, c)
			paint(m, "StartCheck", -240 - 17 + k * 3.4, 193 + j * 3.4, -240 - 17 + (k + 1) * 3.4, 193 + j * 3.4, 3.4, 0.3, c)
		end
	end

	-- Two little kickers on the far side, heading north.
	ramp(m, "MiniKicker", Vector3.new(-540, T, 300), north, 20, 4, 18, ORANGE, YELLOW, StuntPark.MINI)
	ramp(m, "MiniKicker", Vector3.new(-540, T, 440), north, 20, 4, 18, TEAL, YELLOW, StuntPark.MINI)
	arrows(m, Vector3.new(-540, T, 260), north, 2, 16, ORANGE)
	arrows(m, Vector3.new(-540, T, 400), north, 2, 16, TEAL)

	-- The board (server/Stunts fills in the rows), on two blue posts by the corner, facing the hub.
	local B = StuntPark.BOARD
	local toHub = Vector3.new(1, 0, -1).Unit
	local across = Vector3.new(1, 0, 1).Unit
	local at = Vector3.new(B.x, T, B.z)
	for _, s in { -1, 1 } do
		local post = at + across * (s * 30)
		part(m, "BoardPost", Vector3.new(4, 44, 4), CFrame.new(post + Vector3.new(0, 22, 0)), BLUE_DARK, { CastShadow = true })
		part(m, "BoardCap", Vector3.new(6, 2.4, 6), CFrame.new(post + Vector3.new(0, 45, 0)), GOLD)
	end
	local mid = at + Vector3.new(0, 28, 0)
	-- Back (+Z) faces the hub: the SurfaceGui goes on that face.
	part(m, "BoardTrim", Vector3.new(60, 34, 1.6), CFrame.lookAt(mid - toHub * 0.4, mid - toHub * 1.4), GOLD)
	local board = part(m, "Board", Vector3.new(56, 30, 2), CFrame.lookAt(mid, mid - toHub), BLUE_DARK)
	board:SetAttribute("StuntBoard", true)

	StuntPark.dress(m, { winter = winter, flags = flags })
	m.Parent = parent
	return m
end

return StuntPark
