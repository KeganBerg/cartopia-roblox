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
-- flickers), walls of kerb, glass and posts round it with a gap in each long side to drive in by,
-- two goals with nets, a little grandstand on the -z side with the scoreboard over it, and a
-- floodlight on each corner. About 250 parts.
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
		part("Line", Vector3.new(LW, LH, (b - a).Magnitude + LW), CFrame.lookAt(mid, b) + Vector3.new(0, top + LH / 2, 0), LINE, { CanCollide = false })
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
		part("GoalLine", Vector3.new(LW, LH, SoccerField.GOAL_W), CFrame.new(gx - s * 0.5, top + LH / 2, cz), colour, { CanCollide = false })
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
		t.Parent = gui
	end
	-- A little grandstand behind the -z wall: three tiers of seats in the two sides' colours.
	local standZ = z0 - 16
	for i = 0, 2 do
		local y = top + i * 3
		part("Tier", Vector3.new(150, 3 + i * 3, 8), CFrame.new(cx, top + (3 + i * 3) / 2, standZ - i * 8), KERB, { Material = M.Concrete, CastShadow = i == 2 })
		for k = 0, 13 do
			local sx = cx - 65 + k * 10
			part("Seat", Vector3.new(7, 1.6, 4), CFrame.new(sx, y + 3 + 0.8, standZ - i * 8 + 1), if sx < cx then BLUE else ORANGE)
		end
	end
	-- The scoreboard on two legs over the stand, facing the pitch (its Back face, +Z, carries the
	-- score: server/Soccer writes it).
	for _, s in { -1, 1 } do
		part("BoardLeg", Vector3.new(3, 46, 3), CFrame.new(cx + s * 40, top + 23, standZ - 30), POST, { Material = M.Metal })
	end
	part("BoardFrame", Vector3.new(96, 30, 2), CFrame.new(cx, top + 50, standZ - 30.6), GOLD, { Material = M.Metal, CastShadow = true })
	local board = part("Scoreboard", Vector3.new(92, 26, 2), CFrame.new(cx, top + 50, standZ - 30), Color3.fromHex("#101826"))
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
		t.Parent = gui
		return t
	end
	label("Title", "⚽ CAR SOCCER", UDim2.fromScale(1, 0.28), UDim2.fromScale(0, 0.03), GOLD)
	label("Blue", "0", UDim2.fromScale(0.3, 0.44), UDim2.fromScale(0.08, 0.3), BLUE)
	label("Dash", "-", UDim2.fromScale(0.12, 0.44), UDim2.fromScale(0.44, 0.3), Color3.new(1, 1, 1))
	label("Orange", "0", UDim2.fromScale(0.3, 0.44), UDim2.fromScale(0.62, 0.3), ORANGE)
	label("Line", "Drive into the ball! First to 5 wins", UDim2.fromScale(0.94, 0.2), UDim2.fromScale(0.03, 0.77), Color3.new(1, 1, 1))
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
		l.Parent = g
		g.Parent = p
	end
	local roofBack = standZ - 24
	for _, s in { -1, 0, 1 } do
		part("RoofPost", Vector3.new(1.6, 22, 1.6), CFrame.new(cx + s * 72, top + 11, roofBack), POST, { Material = M.Metal })
	end
	local STRIPES = 10
	for k = 0, STRIPES - 1 do
		local w = 156 / STRIPES
		local x = cx - 78 + (k + 0.5) * w
		local roof = part("Roof", Vector3.new(w, 1.2, 32), CFrame.new(x, top + 22.4, standZ - 9) * CFrame.Angles(math.rad(-5), 0, 0), if k % 2 == 0 then (if x < cx then BLUE else ORANGE) else Color3.new(1, 1, 1), { CastShadow = true })
		roof.CanCollide = false
	end
	part("RoofEdge", Vector3.new(158, 1.6, 1), CFrame.new(cx, top + 21.2, standZ + 7.2), GOLD, { Material = M.Metal, CanCollide = false })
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
	-- Banners on the long +z wall's posts between the gates and the corners, facing the hub.
	for _, bx in { cx - 150, cx, cx + 150 } do
		local b = part("WallBanner", Vector3.new(36, 5, 0.6), CFrame.new(bx, top + WALL_H + 4, z1 + 1.2), if bx < cx then BLUE elseif bx > cx then ORANGE else NAVY, { CanCollide = false })
		words(b, Enum.NormalId.Back, if bx == cx then "CAR SOCCER" else "GOAL!", Vector2.new(400, 56))
		for _, ls in { -1, 1 } do
			part("BannerLeg", Vector3.new(0.8, 5, 0.8), CFrame.new(bx + ls * 15, top + WALL_H + 0.5, z1 + 1.2), POST, { Material = M.Metal, CanCollide = false })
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
