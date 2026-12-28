--!strict
-- Car Soccer beside the hub: a walled pitch in the meadow off the hub's +x, -z corner (the stunt
-- park, shared/StuntPark, has the -x, +z one), with a giant ball that players shove about with
-- their cars into the other side's goal. server/World builds the pitch (build), server/Soccer runs
-- the ball, the goals and the scoreboard. Just for fun: no rewards, no economy.
--
-- The pitch runs along x: the Blue goal at its west end (x0), the Orange goal at its east end.
-- A ball in the Blue goal scores for Orange and the other way round. First to WIN takes the match.
--
-- Plain chunky parts in the hub plaza's style (shared/HubPlaza). The layout and the rules are
-- plain numbers so plain Luau (tests/soccer.luau) can read them; colours are made only in build.
-- Preview: tools/emulate/hub.luau (the soccer cameras).

-- (Roblox's `game`, looked up so plain Luau (the tests) can load this too.)
local FlatPaint = (function(): any
	local env = (getfenv(1) :: any)
	return if env.game
		then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FlatPaint")) :: any
		else (require :: any)("./FlatPaint")
end)()

local SoccerField = {}

SoccerField.CX = 380
SoccerField.CZ = -380
SoccerField.LEN = 340 -- along x, goal line to goal line
SoccerField.WID = 220 -- along z
SoccerField.TOP = 0.1 -- the pitch's top (a stud over the meadow, as the stunt pad)
SoccerField.GOAL_W = 60 -- the goal mouth, across
SoccerField.GOAL_H = 24
SoccerField.GOAL_D = 18 -- how deep the goals reach past the goal line
SoccerField.BALL = 18 -- the ball, across
SoccerField.WIN = 5
SoccerField.GATE = 44 -- the two gaps to drive in by, in the +z wall (the side facing the hub)
SoccerField.GATE_AT = 90 -- how far either side of the halfway line they are

-- 1 v 1 matches (2026-12-11, Kegan): two players, each in their car, stop on a side's pad just
-- inside its gate to take that side. When both are in, the gates close (GateBar parts) and any
-- other car or player on the pitch is moved out (cars to the car park, people on foot to the home
-- stand). The rules are shared/SoccerMatch; server/Soccer runs them.
SoccerField.PAD = 30 -- a side's join pad, across (square)
SoccerField.PAD_IN = 30 -- how far inside the +z wall the pads' middles are
SoccerField.KICKOFF = 110 -- how far from the middle each side's car starts a match

-- The car park and home stand on the +z side, between the pitch and the hub's +x spoke road (its
-- kerb is at z -22 to -25, server/World): paved at the world roads' top, laid in a hole in the
-- meadow (holes) beside it rather than on it. From the +z wall out: the home stand between the
-- two gates, a walk, the front aisle (to the gates), bay row A, the middle aisle, bay row B and a
-- verge; the drive in comes off the spoke road down the middle.
SoccerField.PARK = { x0 = 214, x1 = 546, z0 = -268.5, z1 = -60, top = -0.5 }
SoccerField.DRIVE = { x = 380, half = 18, z0 = -60, z1 = -22 }
SoccerField.STAND = { x0 = 318, x1 = 442, z0 = -266, tiers = 4, depth = 8, rise = 3 } -- the home stand
SoccerField.AISLE = { z0 = -222, z1 = -184 } -- the front aisle, by the stand and the gates
SoccerField.ROWS = { { z0 = -184, z1 = -148, face = -1 }, { z0 = -112, z1 = -76, face = 1 } } -- bay rows (face: the way a parked car's nose points along z)
SoccerField.BAY_W = 18
SoccerField.BAYS_FROM = 236 -- the bays run from here to the drive, and from the drive's mirror out
SoccerField.AWAY = { tiers = 5, width = 220 } -- the big stand behind the -z wall

-- The pitch's extent (x0, x1, z0, z1).
function SoccerField.rectXZ(): (number, number, number, number)
	return SoccerField.CX - SoccerField.LEN / 2, SoccerField.CX + SoccerField.LEN / 2, SoccerField.CZ - SoccerField.WID / 2, SoccerField.CZ + SoccerField.WID / 2
end

-- Whether (x, z) is on the pitch (goals included), or within margin studs of it.
function SoccerField.inside(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	local x0, x1, z0, z1 = SoccerField.rectXZ()
	return x >= x0 - SoccerField.GOAL_D - m and x <= x1 + SoccerField.GOAL_D + m and z >= z0 - m and z <= z1 + m
end

-- Whether (x, z) is on the pitch itself, inside its walls (the goals' mouths included).
function SoccerField.onPitch(x: number, z: number): boolean
	local x0, x1, z0, z1 = SoccerField.rectXZ()
	return x >= x0 - SoccerField.GOAL_D and x <= x1 + SoccerField.GOAL_D and z >= z0 and z <= z1
end

-- The big -z stand's extent, scoreboard and ramps included (x0, x1, z0, z1).
function SoccerField.awayXZ(): (number, number, number, number)
	local _, _, z0 = SoccerField.rectXZ()
	local half = SoccerField.AWAY.width / 2 + 12
	return SoccerField.CX - half, SoccerField.CX + half, z0 - 16 - 52, z0
end

-- Whether (x, z) is anywhere the stadium uses (the pitch, its stands, the car park and its drive
-- in), or within margin studs of it: world scenery keeps off (client/WorldLife, TrialScenery).
function SoccerField.covers(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	if SoccerField.inside(x, z, m) then
		return true
	end
	local P, D = SoccerField.PARK, SoccerField.DRIVE
	if x >= P.x0 - m and x <= P.x1 + m and z >= P.z0 - m and z <= P.z1 + m then
		return true
	end
	if math.abs(x - D.x) <= D.half + m and z >= D.z0 - m and z <= D.z1 + m then
		return true
	end
	local a0, a1, b0, b1 = SoccerField.awayXZ()
	return x >= a0 - m and x <= a1 + m and z >= b0 - m and z <= b1 + m
end

-- The meadow cut away under the car park and its drive in (x0, x1, z0, z1 each): they're laid
-- beside the meadow at the roads' top, not on it (server/World).
function SoccerField.holes(): { { number } }
	local P, D = SoccerField.PARK, SoccerField.DRIVE
	return { { P.x0, P.x1, P.z0, P.z1 }, { D.x - D.half, D.x + D.half, D.z0, D.z1 } }
end

-- A side's join pad: its middle (x, z). Blue's is inside the west gate, Orange's the east one.
function SoccerField.pad(side: "blue" | "orange"): (number, number)
	local _, _, _, z1 = SoccerField.rectXZ()
	local s = if side == "blue" then -1 else 1
	return SoccerField.CX + s * SoccerField.GATE_AT, z1 - SoccerField.PAD_IN
end

-- Which side's pad (x, z) is on, or nil.
function SoccerField.padAt(x: number, z: number): ("blue" | "orange")?
	local bx, bz = SoccerField.pad("blue")
	local ox, oz = SoccerField.pad("orange")
	local h = SoccerField.PAD / 2
	if math.abs(x - bx) <= h and math.abs(z - bz) <= h then
		return "blue"
	elseif math.abs(x - ox) <= h and math.abs(z - oz) <= h then
		return "orange"
	end
	return nil
end

-- Where a side's car starts a match (x, z) and the way it faces along x (toward the ball).
function SoccerField.kickoff(side: "blue" | "orange"): (number, number, number)
	local s = if side == "blue" then -1 else 1
	return SoccerField.CX + s * SoccerField.KICKOFF, SoccerField.CZ, -s
end

-- Where the i-th car moved off the pitch during a match is put (x, z): along the front aisle,
-- facing the car park. Spread out so no two land on each other.
function SoccerField.parkOut(i: number): (number, number)
	local A = SoccerField.AISLE
	local k = (i - 1) % 12
	local x = SoccerField.CX + (if k % 2 == 0 then -1 else 1) * (40 + math.floor(k / 2) * 24)
	return x, (A.z0 + A.z1) / 2
end

-- Where the i-th person on foot moved off the pitch is put: on the home stand's top tier (x, y, z).
function SoccerField.seatOut(i: number): (number, number, number)
	local S, P = SoccerField.STAND, SoccerField.PARK
	local k = (i - 1) % 10
	local x = SoccerField.CX + (k - 4.5) * 10
	local top = P.top + S.tiers * S.rise
	return x, top + 3, S.z0 + (S.tiers - 0.5) * S.depth
end

-- Every seat of the big -z stand (client/HubCrowds fills some with fans; the home stand's are left
-- for players): { x, y (the seat's top), z, face x, face z, row }. As stand() places them.
function SoccerField.awaySeats(): { { number } }
	local A = SoccerField.AWAY
	local _, _, z0 = SoccerField.rectXZ()
	local n = math.floor((A.width - 16 - 4) / 9)
	local out = {}
	for i = 0, A.tiers - 1 do
		for k = 0, n - 1 do
			table.insert(out, { SoccerField.CX + (k - (n - 1) / 2) * 9, SoccerField.TOP - 1 + (i + 1) * 3 + 1.2, z0 - 12 - i * 8 - 2.6, 0, 1, i })
		end
	end
	return out
end

-- Which side a ball at (x, y, z) has just scored for: "orange" (in the Blue goal, at the west
-- end), "blue" (in the Orange goal), or nil. The whole ball has to be over the line.
function SoccerField.goalAt(x: number, y: number, z: number): ("blue" | "orange")?
	local x0, x1 = SoccerField.rectXZ()
	local r = SoccerField.BALL / 2
	if math.abs(z - SoccerField.CZ) > SoccerField.GOAL_W / 2 - r * 0.5 or y > SoccerField.TOP + SoccerField.GOAL_H then
		return nil
	end
	if x < x0 - r then
		return "orange"
	elseif x > x1 + r then
		return "blue"
	end
	return nil
end

-- How a car (or a player on foot) at `at`, moving at `vel` (studs a second, { x, y, z }), sends
-- the ball at `ball` flying: the new velocity { x, y, z }, or nil if it isn't touching the ball or
-- isn't moving into it. reach: how far from its middle the car's nose is.
type V = { x: number, y: number, z: number }
function SoccerField.kick(at: V, vel: V, ball: V, reach: number): V?
	local dx, dz = ball.x - at.x, ball.z - at.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d > reach + SoccerField.BALL / 2 or math.abs(ball.y - at.y) > SoccerField.BALL + 6 then
		return nil
	end
	if d < 0.01 then
		dx, dz, d = vel.x, vel.z, math.max(math.sqrt(vel.x * vel.x + vel.z * vel.z), 0.01)
	end
	local ux, uz = dx / d, dz / d
	local into = vel.x * ux + vel.z * uz -- the car's speed towards the ball
	if into < 6 then
		return nil
	end
	local push = into * 1.35 + 22
	return { x = ux * push, y = 12 + into * 0.35, z = uz * push }
end

-- The pitch: turf in stripes, white lines (raised a little, not laid on the turf, so nothing
-- flickers), walls of kerb, glass and posts round it with two gates in the +z side to drive in by,
-- two goals with nets, a big stand on the -z side with the scoreboard behind it, a floodlight on
-- each corner, the join pads and gate bars for 1 v 1 matches, and on the +z side the home stand
-- and the car park with its drive in from the hub's +x spoke road. About 650 parts.
function SoccerField.build(parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = "Soccer"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	m.Parent = parent
	local M = Enum.Material
	local TURF = Color3.fromHex("#4caf50")
	local TURF_DARK = Color3.fromHex("#3f9944")
	local LINE = Color3.fromHex("#f7f7f2")
	local KERB = Color3.fromHex("#e9e4d8")
	local POST = Color3.fromHex("#2b3238")
	local GLASS = Color3.fromHex("#cfefff")
	local BLUE = Color3.fromHex("#2f6fe4")
	local ORANGE = Color3.fromHex("#ff8a1f")
	local GOLD = Color3.fromHex("#ffc531")
	local GLOW = Color3.fromHex("#fff3c4")
	local function part(name: string, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanTouch = false
		p.CastShadow = false
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = M.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if opts then
			for k, v in opts do
				(p :: any)[k] = v
			end
		end
		p.Parent = m
		return p
	end
	-- A painted line lying on the ground, h thick (flush with it up close: shared/FlatPaint).
	local function painted(name: string, size: Vector3, cf: CFrame, color: Color3)
		FlatPaint.mark(part(name, size, cf, color, { CanCollide = false, CanQuery = false }), size.Y)
	end
	local cx, cz, top = SoccerField.CX, SoccerField.CZ, SoccerField.TOP
	local x0, x1, z0, z1 = SoccerField.rectXZ()
	local L, W = SoccerField.LEN, SoccerField.WID
	-- Turf in ten stripes across the pitch, side by side at the same top, on a 1-stud slab.
	local SLAB = 1
	local n = 10
	for i = 0, n - 1 do
		local w = L / n
		part("Turf", Vector3.new(w, SLAB, W), CFrame.new(x0 + (i + 0.5) * w, top - SLAB / 2, cz), if i % 2 == 0 then TURF else TURF_DARK, { Material = M.Grass })
	end
	-- Aprons under the goals, and a paved band round the pitch outside the walls.
	for _, s in { -1, 1 } do
		local gx = if s < 0 then x0 - SoccerField.GOAL_D / 2 - 6 else x1 + SoccerField.GOAL_D / 2 + 6
		part("Apron", Vector3.new(SoccerField.GOAL_D + 12, SLAB, W), CFrame.new(gx, top - SLAB / 2, cz), KERB, { Material = M.Pavement })
	end
	-- The lines: halfway, the centre circle, each goal's box and the touchlines.
	local LH, LW = 0.5, 1.6
	local function line(a: Vector3, b: Vector3)
		local mid = (a + b) / 2
		painted("Line", Vector3.new(LW, LH, (b - a).Magnitude + LW), CFrame.lookAt(mid, b) + Vector3.new(0, top + LH / 2, 0), LINE)
	end
	local function at(x: number, z: number): Vector3
		return Vector3.new(x, 0, z)
	end
	line(at(cx, z0 + 3), at(cx, z1 - 3))
	line(at(x0 + 3, z0 + 3), at(x1 - 3, z0 + 3))
	line(at(x0 + 3, z1 - 3), at(x1 - 3, z1 - 3))
	line(at(x0 + 3, z0 + 3), at(x0 + 3, z1 - 3))
	line(at(x1 - 3, z0 + 3), at(x1 - 3, z1 - 3))
	local R = 34
	for k = 0, 19 do
		local a, b = k * math.pi / 10, (k + 1) * math.pi / 10
		line(at(cx + math.cos(a) * R, cz + math.sin(a) * R), at(cx + math.cos(b) * R, cz + math.sin(b) * R))
	end
	part("Spot", Vector3.new(LH, 6, 6), CFrame.new(cx, top + LH / 2, cz) * CFrame.Angles(0, 0, math.pi / 2), LINE, { Shape = Enum.PartType.Cylinder, CanCollide = false })
	for _, s in { -1, 1 } do
		local gx = if s < 0 then x0 + 3 else x1 - 3
		local bx = gx - s * 44
		line(at(gx, cz - 54), at(bx, cz - 54))
		line(at(gx, cz + 54), at(bx, cz + 54))
		line(at(bx, cz - 54), at(bx, cz + 54))
	end
	-- The walls: a kerb, a glass panel and a post every 20 studs, with two gates in the +z side.
	local WALL_H = 8
	local function wall(a: Vector3, b: Vector3)
		local len = (b - a).Magnitude
		if len < 1 then
			return
		end
		local face = CFrame.lookAt((a + b) / 2, b)
		part("WallKerb", Vector3.new(3, 2.4, len), face + Vector3.new(0, top + 1.2, 0), KERB, { Material = M.Concrete })
		part("WallGlass", Vector3.new(0.8, WALL_H - 2.4, len), face + Vector3.new(0, top + 2.4 + (WALL_H - 2.4) / 2, 0), GLASS, { Material = M.Glass, Transparency = 0.6 })
		part("WallRail", Vector3.new(1.4, 1, len), face + Vector3.new(0, top + WALL_H, 0), POST, { Material = M.Metal })
		local posts = math.max(1, math.floor(len / 20))
		for i = 0, posts do
			local p = a:Lerp(b, i / posts)
			part("WallPost", Vector3.new(1.8, WALL_H + 1, 1.8), CFrame.new(p + Vector3.new(0, top + (WALL_H + 1) / 2, 0)), POST, { Material = M.Metal })
		end
	end
	local gate, ga = SoccerField.GATE / 2, SoccerField.GATE_AT
	wall(at(x0, z0), at(x1, z0))
	wall(at(x0, z1), at(cx - ga - gate, z1))
	wall(at(cx - ga + gate, z1), at(cx + ga - gate, z1))
	wall(at(cx + ga + gate, z1), at(x1, z1))
	-- The ends, beside each goal's mouth, and round the goals' backs (so the ball can't go
	-- through the net).
	local gw = SoccerField.GOAL_W / 2
	for _, s in { -1, 1 } do
		local gx = if s < 0 then x0 else x1
		wall(at(gx, z0), at(gx, cz - gw))
		wall(at(gx, cz + gw), at(gx, z1))
	end
	-- The goals: a frame in the side's colour, a white net (see-through) behind it.
	for _, s in { -1, 1 } do
		local colour = if s < 0 then BLUE else ORANGE
		local gx = if s < 0 then x0 else x1
		local back = gx + s * SoccerField.GOAL_D
		local H = SoccerField.GOAL_H
		for _, z in { cz - gw, cz + gw } do
			part("GoalPost", Vector3.new(3, H, 3), CFrame.new(gx, top + H / 2, z), colour, { Material = M.Metal })
			part("GoalSide", Vector3.new(SoccerField.GOAL_D, H, 0.6), CFrame.new((gx + back) / 2, top + H / 2, z), Color3.new(1, 1, 1), { Material = M.ForceField, Transparency = 0.3 })
			part("GoalStay", Vector3.new(SoccerField.GOAL_D, 1.6, 1.6), CFrame.new((gx + back) / 2, top + H, z), colour, { Material = M.Metal })
		end
		part("Crossbar", Vector3.new(3, 3, SoccerField.GOAL_W + 3), CFrame.new(gx, top + H, cz), colour, { Material = M.Metal })
		part("GoalBack", Vector3.new(0.6, H, SoccerField.GOAL_W), CFrame.new(back, top + H / 2, cz), Color3.new(1, 1, 1), { Material = M.ForceField, Transparency = 0.3 })
		part("GoalRoof", Vector3.new(SoccerField.GOAL_D, 0.6, SoccerField.GOAL_W), CFrame.new((gx + back) / 2, top + H, cz), Color3.new(1, 1, 1), { Material = M.ForceField, Transparency = 0.45, CanCollide = false })
		painted("GoalLine", Vector3.new(LW, LH, SoccerField.GOAL_W), CFrame.new(gx - s * 0.5, top + LH / 2, cz), colour)
		-- Confetti for a goal (server/Soccer turns it on for a moment).
		local confetti = part("Confetti", Vector3.new(1, 1, 1), CFrame.new((gx + back) / 2, top + H + 4, cz), colour, { Transparency = 1, CanCollide = false, CanQuery = false })
		local e = Instance.new("ParticleEmitter")
		e.Name = "Confetti"
		e.Enabled = false
		e.Rate = 160
		e.Lifetime = NumberRange.new(1.4, 2.2)
		e.Speed = NumberRange.new(40, 60)
		e.SpreadAngle = Vector2.new(50, 50)
		e.Acceleration = Vector3.new(0, -45, 0)
		e.Drag = 1.2
		e.RotSpeed = NumberRange.new(-300, 300)
		e.Rotation = NumberRange.new(0, 360)
		e.Size = NumberSequence.new(1.4)
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, colour), ColorSequenceKeypoint.new(0.5, GOLD), ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)) })
		e.LightEmission = 0.6
		e.Parent = confetti
		-- The side's name on a flag over its goal.
		local flag = part("GoalFlag", Vector3.new(0.6, 8, 30), CFrame.new(back, top + H + 6, cz), colour, { Material = M.Fabric })
		local gui = Instance.new("SurfaceGui")
		gui.Face = if s < 0 then Enum.NormalId.Right else Enum.NormalId.Left
		gui.CanvasSize = Vector2.new(300, 80)
		gui.LightInfluence = 0
		gui.Parent = flag
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Text = if s < 0 then "BLUE" else "ORANGE"
		t.TextScaled = true
		t.Font = Enum.Font.LuckiestGuy
		t.TextColor3 = Color3.new(1, 1, 1)
		local SignText = require(script.Parent:WaitForChild("SignText")) :: any
		SignText.sides(t)
		SignText.mark(t, "LuckiestGuy")
		t.Parent = gui
	end
	-- Seats are real Seats, so anyone on foot can sit and watch. Each faces `look` (along z).
	local function seat(x: number, y: number, z: number, look: number, colour: Color3)
		local st = Instance.new("Seat")
		st.Name = "Seat"
		st.Anchored = true
		st.CanTouch = true -- (a Seat seats whoever touches it)
		st.CastShadow = false
		st.Size = Vector3.new(6, 1.2, 4)
		st.CFrame = CFrame.lookAt(Vector3.new(x, y + 0.6, z), Vector3.new(x, y + 0.6, z + look))
		st.Color = colour
		st.Material = M.SmoothPlastic
		st.TopSurface = Enum.SurfaceType.Smooth
		st.BottomSurface = Enum.SurfaceType.Smooth
		st.Parent = m
		-- Its backrest along the back edge (a shade darker), and an armrest at each end.
		part("SeatBack", Vector3.new(6, 2, 0.4), st.CFrame * CFrame.new(0, 1.6, 1.7), colour:Lerp(Color3.new(0, 0, 0), 0.18), {})
		for _, e in { -1, 1 } do
			part("SeatArm", Vector3.new(0.3, 0.9, 3), st.CFrame * CFrame.new(e * 2.8, 1.05, 0.2), Color3.fromHex("#3a3f45"), { Material = M.Metal })
		end
	end
	local RAMP_D = 8 -- the home stand's back ramps, deep
	-- A stand: tiers stepping up away from the pitch (each reaching down into the ground, so no
	-- slit shows under it), a row of seats on each in the two sides' colours, and a ramp up each
	-- end for people on foot. front: the front tier's pitch-side edge (z); dir: the way the tiers
	-- climb along z (away from the pitch); base: the ground's top under it.
	local function stand(name: string, sx0: number, sx1: number, front: number, dir: number, tiers: number, depth: number, rise: number, base: number, backRamps: boolean?)
		local width = sx1 - sx0
		local mid = (sx0 + sx1) / 2
		local RAMP = if backRamps then 0 else 8
		for i = 0, tiers - 1 do
			local h = (i + 1) * rise
			local zc = front + dir * (i + 0.5) * depth
			part(name .. "Tier", Vector3.new(width - RAMP * 2, h + 2, depth), CFrame.new(mid, base + h / 2 - 1, zc), KERB, { Material = M.Concrete, CastShadow = i == tiers - 1 })
			local seats = math.floor((width - RAMP * 2 - 4) / 9)
			for k = 0, seats - 1 do
				local x = mid + (k - (seats - 1) / 2) * 9
				seat(x, base + h, front + dir * (i * depth + 2.6), -dir, if x < mid then BLUE else ORANGE)
			end
		end
		-- The ramps (a wedge rises toward its +Z). backRamps: two ramps along the back climbing
		-- toward the middle, meeting on a landing level with the top tier (the way up from the car
		-- park); otherwise a rail along the back and a ramp up each end.
		local back = front + dir * tiers * depth
		local high = tiers * rise
		if backRamps then
			local landing = 36
			local len = (width - landing) / 2
			local zc = back + dir * RAMP_D / 2
			part(name .. "Landing", Vector3.new(landing, high + 2, RAMP_D), CFrame.new(mid, base + high / 2 - 1, zc), KERB, { Material = M.Concrete })
			for _, s in { -1, 1 } do
				local w = Instance.new("WedgePart")
				w.Name = name .. "Ramp"
				w.Anchored = true
				w.CanTouch = false
				w.CastShadow = false
				w.Size = Vector3.new(RAMP_D, high, len)
				-- Its +Z (the high end) toward the middle.
				w.CFrame = CFrame.new(mid + s * (landing / 2 + len / 2), base + high / 2, zc) * CFrame.Angles(0, -s * math.pi / 2, 0)
				w.Color = KERB
				w.Material = M.Concrete
				w.Parent = m
			end
			return
		end
		part(name .. "Rail", Vector3.new(width - RAMP * 2, 3, 1), CFrame.new(mid, base + tiers * rise + 1.5, back - dir * 0.5), POST, { Material = M.Metal })
		for _, s in { -1, 1 } do
			local x = mid + s * (width / 2 - RAMP / 2)
			local len = tiers * depth
			local w = Instance.new("WedgePart")
			w.Name = name .. "Ramp"
			w.Anchored = true
			w.CanTouch = false
			w.CastShadow = false
			w.Size = Vector3.new(RAMP, tiers * rise, len)
			w.CFrame = CFrame.new(x, base + tiers * rise / 2, front + dir * len / 2) * (if dir > 0 then CFrame.identity else CFrame.Angles(0, math.pi, 0))
			w.Color = KERB
			w.Material = M.Concrete
			w.Parent = m
		end
	end
	-- The big stand behind the -z wall: five tiers, 220 across, under a striped canopy, with the
	-- scoreboard over its back.
	local standZ = z0 - 12 -- its front edge
	local AW = SoccerField.AWAY
	local awayBack = standZ - AW.tiers * 8
	stand("Away", cx - AW.width / 2, cx + AW.width / 2, standZ, -1, AW.tiers, 8, 3, top - 1)
	-- The scoreboard on two legs behind the stand, facing the pitch (its Back face, +Z, carries the
	-- score: server/Soccer writes it).
	local boardZ = awayBack - 8
	for _, s in { -1, 1 } do
		-- (Behind the board: level with it, they stood out through its face, over the score.)
		part("BoardLeg", Vector3.new(3, 58, 3), CFrame.new(cx + s * 40, top + 29, boardZ - 2.4), POST, { Material = M.Metal })
	end
	part("BoardFrame", Vector3.new(96, 30, 2), CFrame.new(cx, top + 58, boardZ - 0.6), GOLD, { Material = M.Metal, CastShadow = true })
	-- Its back, seen from the road: a navy panel in the gold frame, steel ribs and rails over it,
	-- and a walkway along its foot.
	do
		local bz = boardZ - 1.6
		part("BoardBack", Vector3.new(93, 27, 0.3), CFrame.new(cx, top + 58, bz - 0.1), Color3.fromHex("#16234a"), { Material = M.Metal, CanCollide = false })
		for k = -3, 3 do
			part("BoardRib", Vector3.new(0.7, 27, 0.7), CFrame.new(cx + k * 13.3, top + 58, bz - 0.5), POST, { Material = M.Metal, CanCollide = false })
		end
		for _, y in { -8, 0, 8 } do
			part("BoardRail", Vector3.new(93, 0.6, 0.5), CFrame.new(cx, top + 58 + y, bz - 0.4), POST, { Material = M.Metal, CanCollide = false })
		end
		part("BoardWalk", Vector3.new(94, 0.4, 3.6), CFrame.new(cx, top + 43.4, bz - 2), POST, { Material = M.DiamondPlate, CanCollide = false })
		for _, y in { 1.6, 3.2 } do
			part("BoardWalkRail", Vector3.new(94, 0.25, 0.25), CFrame.new(cx, top + 43.4 + y, bz - 3.7), POST, { Material = M.Metal, CanCollide = false })
		end
		for k = -4, 4 do
			part("BoardWalkPost", Vector3.new(0.25, 3.3, 0.25), CFrame.new(cx + k * 11.7, top + 45.1, bz - 3.7), POST, { Material = M.Metal, CanCollide = false })
		end
	end
	local board = part("Scoreboard", Vector3.new(92, 26, 2), CFrame.new(cx, top + 58, boardZ), Color3.fromHex("#101826"))
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Score"
	gui.Face = Enum.NormalId.Back
	gui.CanvasSize = Vector2.new(460, 130)
	gui.LightInfluence = 0
	gui.Parent = board
	local function label(name: string, text: string, size: UDim2, pos: UDim2, colour: Color3)
		local t = Instance.new("TextLabel")
		t.Name = name
		t.Size = size
		t.Position = pos
		t.BackgroundTransparency = 1
		t.Text = text
		t.TextScaled = true
		t.Font = Enum.Font.LuckiestGuy
		t.TextColor3 = colour
		local SignText = require(script.Parent:WaitForChild("SignText")) :: any
		SignText.mark(t, "LuckiestGuy")
		t.Parent = gui
		return t
	end
	label("Title", "⚽ CAR SOCCER", UDim2.fromScale(1, 0.28), UDim2.fromScale(0, 0.03), GOLD)
	label("Blue", "0", UDim2.fromScale(0.3, 0.44), UDim2.fromScale(0.08, 0.3), BLUE)
	label("Dash", "-", UDim2.fromScale(0.12, 0.44), UDim2.fromScale(0.44, 0.3), Color3.new(1, 1, 1))
	label("Orange", "0", UDim2.fromScale(0.3, 0.44), UDim2.fromScale(0.62, 0.3), ORANGE)
	label("Line", "Drive into the ball! First to 5 wins", UDim2.fromScale(0.94, 0.2), UDim2.fromScale(0.03, 0.75), Color3.new(1, 1, 1))
	-- Polish pass (2026-12-08): a striped canopy over the grandstand, an arch over each gate in the
	-- +z wall, and side banners along both ends' walls.
	local CREAM = Color3.fromHex("#fff4cc")
	local NAVY = Color3.fromHex("#10204a")
	local function words(p: BasePart, face: Enum.NormalId, text: string, canvas: Vector2)
		local g = Instance.new("SurfaceGui")
		g.Face = face
		g.CanvasSize = canvas
		g.LightInfluence = 0
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(0.92, 0.84)
		l.Position = UDim2.fromScale(0.04, 0.08)
		l.Font = Enum.Font.LuckiestGuy
		l.TextScaled = true
		l.TextColor3 = CREAM
		l.Text = text
		local st = Instance.new("UIStroke")
		st.Thickness = 3
		st.Color = NAVY
		st.Parent = l
		local SignText = require(script.Parent:WaitForChild("SignText")) :: any
		SignText.mark(l, "LuckiestGuy")
		l.Parent = g
		g.Parent = p
	end
	-- The big stand's outside, toward the road.
	do
		local StandBack = require(script.Parent:WaitForChild("StandBack")) :: any
		StandBack.dress(m, CFrame.new(cx, top - 1, awayBack) * CFrame.Angles(0, math.pi, 0), AW.width - 16, AW.tiers * 3, {
			colour = NAVY,
			trim = GOLD,
			wall = KERB,
			names = { { a = -71, w = 42, text = "CAR SOCCER" }, { a = 71, w = 42, text = "CAR SOCCER" } },
		})
	end
	local roofFront, roofBack = standZ + 5, awayBack - 1
	local roofLen, roofZ = roofFront - roofBack, (roofFront + roofBack) / 2
	local roofW = AW.width + 8
	for _, s in { -1, 0, 1 } do
		part("RoofPost", Vector3.new(1.8, 29, 1.8), CFrame.new(cx + s * (roofW / 2 - 4), top + 14.5, roofBack - 0.5), POST, { Material = M.Metal })
	end
	local STRIPES = 14
	for k = 0, STRIPES - 1 do
		local w = roofW / STRIPES
		local x = cx - roofW / 2 + (k + 0.5) * w
		local roof = part("Roof", Vector3.new(w, 1.2, roofLen), CFrame.new(x, top + 30, roofZ) * CFrame.Angles(math.rad(-5), 0, 0), if k % 2 == 0 then (if x < cx then BLUE else ORANGE) else Color3.new(1, 1, 1), { CastShadow = true })
		roof.CanCollide = false
	end
	part("RoofEdge", Vector3.new(roofW + 2, 1.6, 1), CFrame.new(cx, top + 30 + roofLen / 2 * math.sin(math.rad(5)) - 1.2, roofFront + 0.2), GOLD, { Material = M.Metal, CanCollide = false })
	-- The gate arches: blue and orange posts, a navy beam reading KICK OFF to drivers coming in.
	for _, gs in { -1, 1 } do
		local gx = cx + gs * ga
		local colour = if gs < 0 then BLUE else ORANGE
		for _, ps in { -1, 1 } do
			part("GatePost", Vector3.new(3.4, 30, 3.4), CFrame.new(gx + ps * (gate + 2), top + 15, z1), colour, { Material = M.Metal, CastShadow = true })
			part("GateCap", Vector3.new(4.6, 2, 4.6), CFrame.new(gx + ps * (gate + 2), top + 31, z1), GOLD, { Material = M.Metal })
		end
		local beam = part("GateBeam", Vector3.new(gate * 2 + 8, 6, 2.4), CFrame.new(gx, top + 27, z1), NAVY, { CanCollide = false })
		words(beam, Enum.NormalId.Back, "KICK OFF", Vector2.new(500, 60))
		part("GateTrim", Vector3.new(gate * 2 + 9, 1, 2.8), CFrame.new(gx, top + 30.4, z1), GOLD, { Material = M.Metal, CanCollide = false })
		part("GateTrim", Vector3.new(gate * 2 + 9, 1, 2.8), CFrame.new(gx, top + 23.6, z1), GOLD, { Material = M.Metal, CanCollide = false })
	end
	-- Banners on the long +z wall's posts between the gates and the corners, facing the hub (the
	-- home stand fills the middle, between the gates).
	for _, bx in { cx - 150, cx + 150 } do
		local b = part("WallBanner", Vector3.new(36, 5, 0.6), CFrame.new(bx, top + WALL_H + 4, z1 + 1.2), if bx < cx then BLUE elseif bx > cx then ORANGE else NAVY, { CanCollide = false })
		words(b, Enum.NormalId.Back, if bx == cx then "CAR SOCCER" else "GOAL!", Vector2.new(400, 56))
		for _, ls in { -1, 1 } do
			part("BannerLeg", Vector3.new(0.8, 5, 0.8), CFrame.new(bx + ls * 15, top + WALL_H + 0.5, z1 + 1.2), POST, { Material = M.Metal, CanCollide = false })
		end
	end
	-- The goals' nets: white cords over the see-through sheets, up and across the back and sides
	-- and along the roof.
	local CORD = Color3.fromHex("#f4f6f8")
	local function cord(size: Vector3, x: number, y: number, z: number)
		part("NetCord", size, CFrame.new(x, y, z), CORD, { CanCollide = false, CanQuery = false })
	end
	for _, s in { -1, 1 } do
		local gx = if s < 0 then x0 else x1
		local D, H = SoccerField.GOAL_D, SoccerField.GOAL_H
		local back, gmid = gx + s * D, gx + s * D / 2
		for k = 1, 9 do
			local z = cz - gw + k * SoccerField.GOAL_W / 10
			cord(Vector3.new(0.3, H, 0.3), back - s * 0.4, top + H / 2, z)
			cord(Vector3.new(D, 0.3, 0.3), gmid, top + H - 0.4, z)
		end
		for k = 1, 3 do
			local y = top + k * H / 4
			cord(Vector3.new(0.3, 0.3, SoccerField.GOAL_W), back - s * 0.3, y, cz)
			for _, z in { cz - gw + 0.3, cz + gw - 0.3 } do
				cord(Vector3.new(D, 0.3, 0.3), gmid, y, z)
			end
		end
		for k = 1, 2 do
			for _, z in { cz - gw + 0.4, cz + gw - 0.4 } do
				cord(Vector3.new(0.3, H, 0.3), gx + s * k * D / 3, top + H / 2, z)
			end
		end
		-- The frame round the net's back, in the side's colour.
		for _, z in { cz - gw, cz + gw } do
			part("NetPost", Vector3.new(1.2, H, 1.2), CFrame.new(back, top + H / 2, z), if s < 0 then BLUE else ORANGE, { Material = M.Metal })
		end
		part("NetBar", Vector3.new(1.4, 1.4, SoccerField.GOAL_W + 1.2), CFrame.new(back, top + H, cz), if s < 0 then BLUE else ORANGE, { Material = M.Metal })
	end
	-- Boards on the walls facing the pitch, for Cartopia's own shops, and a flag at each corner.
	local BOARDS = { { "STARLINE MOTORS", NAVY }, { "BUBBLE BAY", Color3.fromHex("#0d6f69") }, { "SPARKPLUG CUSTOMS", Color3.fromHex("#8d2b1f") }, { "CAR SOCCER", Color3.fromHex("#12161f") } }
	local function advert(x: number, z: number, face: Enum.NormalId, long: number, along: string, i: number)
		local b = BOARDS[(i - 1) % #BOARDS + 1]
		local size = if along == "x" then Vector3.new(long, 3.8, 0.4) else Vector3.new(0.4, 3.8, long)
		local p = part("Advert", size, CFrame.new(x, top + 4.6, z), b[2] :: Color3, { CanCollide = false, CanQuery = false })
		words(p, face, b[1] :: string, Vector2.new(math.floor(long * 14), 53))
	end
	for k = 0, 9 do
		advert(x0 + 18 + k * (L - 36) / 9, z0 + 1.8, Enum.NormalId.Back, 30, "x", k + 1)
	end
	for i, dz in { -88, -52, 52, 88 } do
		advert(x0 + 1.8, cz + dz, Enum.NormalId.Right, 30, "z", i)
		advert(x1 - 1.8, cz + dz, Enum.NormalId.Left, 30, "z", i + 1)
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local x, z = cx + sx * (L / 2 - 5), cz + sz * (W / 2 - 5)
			part("CornerPole", Vector3.new(8, 0.5, 0.5), CFrame.new(x, top + 4, z) * CFrame.Angles(0, 0, math.pi / 2), Color3.new(1, 1, 1), { Shape = Enum.PartType.Cylinder, CanCollide = false, CanQuery = false })
			part("CornerFlag", Vector3.new(3.2, 2.2, 0.2), CFrame.new(x - sx * 1.7, top + 6.9, z), if sx < 0 then BLUE else ORANGE, { Material = M.Fabric, CanCollide = false, CanQuery = false })
		end
	end
	-- Floodlights on the corners.
	for _, c in { { x0 - 10, z0 - 10 }, { x1 + 10, z0 - 10 }, { x0 - 10, z1 + 10 }, { x1 + 10, z1 + 10 } } do
		local foot = Vector3.new(c[1], top, c[2])
		part("LightMast", Vector3.new(2.4, 60, 2.4), CFrame.new(foot + Vector3.new(0, 30, 0)), POST, { Material = M.Metal })
		local face = CFrame.lookAt(foot + Vector3.new(0, 60, 0), Vector3.new(cx, top, cz))
		part("LightHead", Vector3.new(12, 6, 2), face, POST, { Material = M.Metal })
		part("LightLamps", Vector3.new(10.4, 4.4, 0.6), face * CFrame.new(0, 0, -1.2), GLOW, { Material = M.Neon })
	end

	-- ---------- 1 v 1 matches ----------
	-- Each side's join pad just inside its gate: a raised outline in the side's colour (not laid on
	-- the turf), and a sign over it that server/Soccer keeps up to date.
	for _, side in { "blue", "orange" } :: { "blue" | "orange" } do
		local px, pz = SoccerField.pad(side)
		local colour = if side == "blue" then BLUE else ORANGE
		local P2 = SoccerField.PAD / 2
		for _, e in { { 0, -P2, SoccerField.PAD + 2, 2 }, { 0, P2, SoccerField.PAD + 2, 2 }, { -P2, 0, 2, SoccerField.PAD }, { P2, 0, 2, SoccerField.PAD } } do
			part("PadEdge", Vector3.new(e[3], 0.6, e[4]), CFrame.new(px + e[1], top + 0.3, pz + e[2]), colour, { Material = M.Neon, CanCollide = false })
		end
		local anchor = part(if side == "blue" then "PadBlue" else "PadOrange", Vector3.new(1, 1, 1), CFrame.new(px, top + 16, pz), colour, { Transparency = 1, CanCollide = false, CanQuery = false })
		local bb = Instance.new("BillboardGui")
		bb.Name = "Sign"
		bb.Size = UDim2.fromOffset(260, 70)
		bb.MaxDistance = 260
		bb.LightInfluence = 0
		bb.AlwaysOnTop = false
		bb.Parent = anchor
		local t = Instance.new("TextLabel") -- signtext: floats (no board to sit in)
		t.Name = "Text"
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.LuckiestGuy
		t.TextScaled = true
		t.TextColor3 = Color3.new(1, 1, 1)
		t.Text = if side == "blue" then "STOP HERE TO PLAY BLUE" else "STOP HERE TO PLAY ORANGE"
		local st = Instance.new("UIStroke")
		st.Thickness = 3
		st.Color = colour
		st.Parent = t
		t.Parent = bb
	end
	-- A bar across each gate, shut while a match is on (server/Soccer shows it and makes it solid).
	for _, gs in { -1, 1 } do
		part("GateBar", Vector3.new(gate * 2, 10, 1.2), CFrame.new(cx + gs * ga, top + 5, z1), Color3.fromHex("#ff3b5c"), { Material = M.Neon, Transparency = 1, CanCollide = false, CanQuery = false })
	end

	-- ---------- The car park and the home stand ----------
	local P, D, A = SoccerField.PARK, SoccerField.DRIVE, SoccerField.AISLE
	local ptop = P.top
	local ASPHALT = Color3.fromHex("#4a4f5c")
	local WALK = Color3.fromHex("#d9d2c3")
	-- A slab with its top at the car park's, over x0..x1, z0..z1.
	local function slab(name: string, ax0: number, ax1: number, az0: number, az1: number, colour: Color3, mat: Enum.Material)
		if ax1 - ax0 < 0.01 or az1 - az0 < 0.01 then
			return
		end
		part(name, Vector3.new(ax1 - ax0, 1, az1 - az0), CFrame.new((ax0 + ax1) / 2, ptop - 0.5, (az0 + az1) / 2), colour, { Material = mat })
	end
	local S = SoccerField.STAND
	local standBack = S.z0 + S.tiers * S.depth
	-- Under the home stand and the walk behind it: paving; the gate aprons and both ends: asphalt.
	-- All side by side at one top.
	slab("Walk", S.x0, S.x1, P.z0, A.z0, WALK, M.Pavement)
	slab("Park", P.x0, S.x0, P.z0, A.z0, ASPHALT, M.Asphalt)
	slab("Park", S.x1, P.x1, P.z0, A.z0, ASPHALT, M.Asphalt)
	slab("Park", P.x0, P.x1, A.z0, P.z1, ASPHALT, M.Asphalt)
	-- The drive in from the spoke road, with a kerb each side.
	slab("Drive", D.x - D.half + 2, D.x + D.half - 2, D.z0, D.z1, ASPHALT, M.Asphalt)
	for _, s in { -1, 1 } do
		slab("DriveKerb", math.min(D.x + s * D.half, D.x + s * (D.half - 2)), math.max(D.x + s * D.half, D.x + s * (D.half - 2)), D.z0, D.z1, KERB, M.Concrete)
	end
	-- Kerbs round the car park's edge (raised, beside the paving), open where the drive comes in.
	local function rim(ax0: number, ax1: number, az0: number, az1: number)
		if ax1 - ax0 < 0.01 or az1 - az0 < 0.01 then
			return
		end
		part("ParkRim", Vector3.new(ax1 - ax0, 1.4, az1 - az0), CFrame.new((ax0 + ax1) / 2, ptop + 0.2, (az0 + az1) / 2), KERB, { Material = M.Concrete })
	end
	rim(P.x0 - 2, P.x0, P.z0, P.z1 + 2)
	rim(P.x1, P.x1 + 2, P.z0, P.z1 + 2)
	rim(P.x0, D.x - D.half, P.z1, P.z1 + 2)
	rim(D.x + D.half, P.x1, P.z1, P.z1 + 2)
	-- The bays: white lines between them and a yellow wheel stop at each nose, in two
	-- rows either side of the drive's line (left open so cars drive straight through).
	local LINE_W = Color3.fromHex("#f7f7f2")
	local STOP = Color3.fromHex("#ffc531")
	local W = SoccerField.BAY_W
	local count = math.floor((D.x - D.half - SoccerField.BAYS_FROM) / W)
	for _, row in SoccerField.ROWS do
		local zm, len = (row.z0 + row.z1) / 2, row.z1 - row.z0
		local nose = if row.face > 0 then row.z1 - 3 else row.z0 + 3
		for _, s in { -1, 1 } do
			local inner = D.x + s * D.half -- the bays' end by the drive's line
			for k = 0, count do
				local x = inner + s * k * W
				painted("BayLine", Vector3.new(1, 0.5, len - 4), CFrame.new(x, ptop + 0.25, zm), LINE_W)
				if k < count then
					part("WheelStop", Vector3.new(W - 7, 0.8, 1.4), CFrame.new(x + s * W / 2, ptop + 0.4, nose), STOP, { Material = M.Concrete })
				end
			end
		end
	end
	-- Lamps along the verge at the back, and at the two ends of the front aisle.
	for _, at in { { P.x0 + 8, P.z1 - 8 }, { P.x1 - 8, P.z1 - 8 }, { D.x - D.half - 10, P.z1 - 8 }, { D.x + D.half + 10, P.z1 - 8 }, { P.x0 + 3, (A.z0 + A.z1) / 2 }, { P.x1 - 3, (A.z0 + A.z1) / 2 } } do
		part("ParkLamp", Vector3.new(1.4, 22, 1.4), CFrame.new(at[1], ptop + 11, at[2]), POST, { Material = M.Metal })
		part("ParkLampHead", Vector3.new(6, 1.2, 3), CFrame.new(at[1], ptop + 22, at[2]), POST, { Material = M.Metal })
		part("ParkLampGlow", Vector3.new(5, 0.4, 2.2), CFrame.new(at[1], ptop + 21.3, at[2]), GLOW, { Material = M.Neon, CanCollide = false })
	end
	-- The home stand: between the two gates, its front against the wall, climbing toward the car park.
	stand("Home", S.x0, S.x1, S.z0, 1, S.tiers, S.depth, S.rise, ptop, true)
	-- The stadium's name over the stand's back, facing the car park, on two posts at its ends.
	local signZ = standBack + RAMP_D - 0.5
	local sign = part("HomeSign", Vector3.new(S.x1 - S.x0 - 30, 7, 1), CFrame.new(cx, ptop + S.tiers * S.rise + 12, signZ), NAVY, { CanCollide = false })
	words(sign, Enum.NormalId.Back, "CAR SOCCER", Vector2.new(600, 70))
	for _, s in { -1, 1 } do
		part("HomeSignLeg", Vector3.new(1.4, S.tiers * S.rise + 15.5, 1.4), CFrame.new(cx + s * ((S.x1 - S.x0) / 2 - 16), ptop + (S.tiers * S.rise + 15.5) / 2, signZ), POST, { Material = M.Metal })
	end
	-- An arch over the drive in, reading STADIUM PARKING to drivers on the spoke road.
	local archZ = D.z1 - 10
	for _, s in { -1, 1 } do
		local x = D.x + s * (D.half + 2.5)
		part("ParkArchPost", Vector3.new(3, 24, 3), CFrame.new(x, ptop + 12, archZ), BLUE, { Material = M.Metal, CastShadow = true })
		part("ParkArchCap", Vector3.new(4.2, 1.6, 4.2), CFrame.new(x, ptop + 24.8, archZ), GOLD, { Material = M.Metal })
	end
	local beam = part("ParkArchBeam", Vector3.new(D.half * 2 + 8.6, 6, 2), CFrame.new(D.x, ptop + 21, archZ), NAVY, { CanCollide = false })
	words(beam, Enum.NormalId.Back, "STADIUM PARKING", Vector2.new(560, 60))
	words(beam, Enum.NormalId.Front, "STADIUM PARKING", Vector2.new(560, 60))
	return m
end

-- The ball, in its own model so it's always on every player's screen (server/Soccer moves it).
function SoccerField.ball(parent: Instance): Part
	local ball = Instance.new("Part")
	ball.Name = "SoccerBall"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.one * SoccerField.BALL
	ball.Color = Color3.new(1, 1, 1)
	ball.Material = Enum.Material.SmoothPlastic
	-- Light and bouncy. (Checked, as the preview tools have no PhysicalProperties.)
	local physical = (PhysicalProperties :: any)
	if physical then
		ball.CustomPhysicalProperties = physical.new(0.25, 0.35, 0.55, 1, 1)
	end
	ball.CastShadow = true
	ball.CFrame = CFrame.new(SoccerField.CX, SoccerField.TOP + SoccerField.BALL / 2 + 1, SoccerField.CZ)
	ball.Parent = parent
	-- Panels: two coloured bands round it, so it reads as rolling.
	for i, c in { "#2f6fe4", "#ff8a1f" } do
		local band = Instance.new("Part")
		band.Name = "Band"
		band.Shape = Enum.PartType.Cylinder
		band.Size = Vector3.new(SoccerField.BALL * 0.18, SoccerField.BALL + 0.15, SoccerField.BALL + 0.15)
		band.Color = Color3.fromHex(c)
		band.Material = Enum.Material.SmoothPlastic
		band.Massless = true
		band.CanCollide = false
		band.CanTouch = false
		band.CanQuery = false
		band.CFrame = ball.CFrame * (if i == 1 then CFrame.identity else CFrame.Angles(0, math.pi / 2, 0))
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = ball
		weld.Part1 = band
		weld.Parent = band
		band.Parent = ball
	end
	-- A trail behind it.
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position = Vector3.new(0, 2, 0)
	a1.Position = Vector3.new(0, -2, 0)
	a0.Parent, a1.Parent = ball, ball
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Lifetime = 0.35
	trail.MinLength = 1
	trail.Color = ColorSequence.new(Color3.new(1, 1, 1))
	trail.Transparency = NumberSequence.new(0.4, 1)
	trail.FaceCamera = true
	trail.Parent = ball
	return ball
end

return SoccerField
