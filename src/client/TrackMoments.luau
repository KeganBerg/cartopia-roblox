--!strict
-- The track's own moments in a lap race on this screen (client/LapRun calls these; Kegan's "make
-- race tracks feel alive" plan, 2026-12-22). Everything here is drawn on the racer's screen only,
-- on the Hub Circuit or the Cartopia Raceway (shared/LapRace's tracks):
--   - The start: the gantry's start lights (Light1..5, LightB1..5) come on red one by one over the
--     last five seconds, then all green on GO (as server/HubEvents does for the Grand Prix, now
--     every race). Two crew in each car's colours stand beside it on the grid and fade away a
--     moment before GO. The starter stands on the pit wall by the gantry, green flag up. On the
--     Hub Circuit the main crowd gets to its feet (client/HubCircuit.setCheer).
--   - The finish: a marshal on a stand over the pit wall just past the line waves the chequered
--     flag from when the first car crosses. Finishing in the top 3: confetti cannons on the gantry
--     go off (gold for a win), the lights go green, a soft cheer (client/PlaceSounds "cheer").
--     A win: a few of your crew, in your car's colour, cheer behind the pit wall.
--   - During the race: on the Hub Circuit the main crowd stays on its feet. A marshal stands at
--     each corner's marshal post and waves a yellow flag while you run wide there. The big Best
--     Laps board shows the race order live. On the last lap's run to the line a marshal on the pit
--     wall, short of the gantry, holds up a FINAL LAP board.
-- Lights and the board put back as they were when the race ends.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SignText = require(Shared:WaitForChild("SignText")) :: any
local HC = require(Shared:WaitForChild("HubCircuit")) :: any
local R = require(Shared:WaitForChild("Raceway")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local FadeIn = require(script.Parent:WaitForChild("FadeIn")) :: any

local TrackMoments = {}

local RED = Color3.fromHex("#ff2a2a")
local GREEN = Color3.fromHex("#2bff6a")
local STEEL = Color3.fromHex("#4b555f")
local MARSHAL = Color3.fromHex("#ff6d00") -- the marshals' orange
local FLAG_GREEN = Color3.fromHex("#00c853")
local CONFETTI = {
	ColorSequenceKeypoint.new(0, Color3.fromHex("#ff5252")),
	ColorSequenceKeypoint.new(0.2, Color3.fromHex("#ffd400")),
	ColorSequenceKeypoint.new(0.4, Color3.fromHex("#40c4ff")),
	ColorSequenceKeypoint.new(0.6, Color3.fromHex("#69f0ae")),
	ColorSequenceKeypoint.new(0.8, Color3.fromHex("#ff6fa8")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("#b388ff")),
}
local GOLD_CONFETTI = {
	ColorSequenceKeypoint.new(0, Color3.fromHex("#ffd23f")),
	ColorSequenceKeypoint.new(0.5, Color3.fromHex("#fff3c4")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("#ffb300")),
}
TrackMoments.CREW_GONE = 1.6 -- seconds before GO the grid crews have faded away
TrackMoments.CHEER_AT = 3 -- seconds before GO the crowd stands
TrackMoments.CONFETTI = 100 -- pieces a cannon fires (phone: CONFETTI_PHONE)
TrackMoments.CONFETTI_PHONE = 40
TrackMoments.WIDE = 2 -- studs past the track's edge that count as running wide
TrackMoments.YELLOW_FOR = 3 -- seconds a marshal keeps the yellow flag out after you're back on
TrackMoments.FINAL_FROM = 600 -- studs before the line the FINAL LAP board goes up
local YELLOW = Color3.fromHex("#ffd400")
local BOARD_RED = Color3.fromHex("#d32f2f")
local LUCKY = Font.new("rbxasset://fonts/families/LuckiestGuy.json")

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Puts a flag built at the origin (pole foot at 0) with its foot at cf: every part placed from
-- where it was built (kept on the part as attributes the first time), so the flag swings about
-- the hand that holds it.
local function hold(flag: Model, cf: CFrame)
	for _, p in flag:GetChildren() do
		if p:IsA("BasePart") then
			local at = p:GetAttribute("Built") :: CFrame?
			if at == nil then
				at = p.CFrame
				p:SetAttribute("Built", at)
			end
			p.CFrame = cf * (at :: CFrame)
		end
	end
end

-- Nothing in a figure gets in the way of a car or a click.
local function ghostly(root: Instance)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		end
	end
end

-- Where the pit wall is across the track at the line (studs, + right of the way cars go, as
-- shared/LapRace's lanes).
local function pitLane(track: any): number
	local x, z, dx, dz = track.at(0)
	local px, pz
	if track.id == "raceway" then
		px, pz = R.toWorld((R.PIT.laneX1 + R.PIT.x1) / 2, R.START.z)
	else
		px, pz = HC.START.x, HC.PIT.wall
	end
	return (px - x) * -dz + (pz - z) * dx
end

-- A point s studs on from the line, lane studs across, h up.
local function spot(track: any, s: number, lane: number, h: number?): (Vector3, Vector3)
	local x, z, dx, dz = track.at(s)
	return Vector3.new(x - dz * lane, track.y + (h or 0), z + dx * lane), Vector3.new(dx, 0, dz)
end

-- The track's start gantry (server-built: world.Raceway.Gantry, or the Hub Circuit's). (The client's
-- own drawing of the raceway is a folder called Raceway too, with no gantry in it.)
local function gantryOf(track: any): Instance?
	if track.id ~= "raceway" then
		local folder = workspace:FindFirstChild("HubCircuit", true)
		return folder and folder:FindFirstChild("Gantry", true)
	end
	for _, c in workspace:GetChildren() do
		local r = if c.Name == "Raceway" then c else c:FindFirstChild("Raceway")
		local g = r and r:FindFirstChild("Gantry")
		if g then
			return g
		end
	end
	return nil
end

-- The chequered flag: a pole and 6 x 4 squares, built at the origin (pole foot at 0, cloth out
-- along +X), so it can be swung about the hand.
local function chequered(parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = "ChequeredFlag"
	local pole = part(m, Vector3.new(0.22, 5.6, 0.22), CFrame.new(0, 2.8, 0), Color3.fromHex("#cfd8dc"), Enum.Material.Metal)
	m.PrimaryPart = pole
	for a = 0, 5 do
		for b = 0, 3 do
			local c = if (a + b) % 2 == 0 then Color3.fromHex("#151515") else Color3.fromHex("#fafafa")
			part(m, Vector3.new(0.62, 0.62, 0.06), CFrame.new(0.2 + a * 0.62 + 0.31, 5.4 - b * 0.62 - 0.31, 0), c, Enum.Material.Fabric)
		end
	end
	m.Parent = parent
	return m
end

-- A plain flag (the marshals' yellow): a pole and one cloth, built like the chequered one.
local function plainFlag(parent: Instance, color: Color3): Model
	local m = Instance.new("Model")
	m.Name = "YellowFlag"
	local pole = part(m, Vector3.new(0.2, 5, 0.2), CFrame.new(0, 2.5, 0), Color3.fromHex("#cfd8dc"), Enum.Material.Metal)
	m.PrimaryPart = pole
	part(m, Vector3.new(3.2, 2.2, 0.06), CFrame.new(0.1 + 1.6, 3.8, 0), color, Enum.Material.Fabric)
	m.Parent = parent
	return m
end

-- The marshal posts round the lap (each one's base on the ground, facing the track; s: how far
-- round the lap it stands). The Hub Circuit's are server-built (PostHut parts in
-- HubCircuitDetail, shared/HubCircuit), and stream in and out, so this is asked again now and then
-- (seen: the ones already found); the raceway's client/Raceway draws, from the same rule as here.
local function postsOf(track: any, seen: { [string]: boolean }): { { cf: CFrame, s: number } }
	local list = {}
	local function add(cf: CFrame)
		local p = cf.Position
		local key = `{math.floor(p.X + 0.5)},{math.floor(p.Z + 0.5)}`
		if seen[key] then
			return
		end
		local d, s = track.nearest(p.X, p.Z)
		if s and d < 140 then
			seen[key] = true
			table.insert(list, { cf = cf, s = s })
		end
	end
	if track.id ~= "raceway" then
		local folder = workspace:FindFirstChild("HubCircuitDetail", true)
		if folder then
			for _, d in folder:GetDescendants() do
				if d.Name == "PostHut" and d:IsA("BasePart") then
					add(d.CFrame * CFrame.new(0, -4, -0.5))
				end
			end
		end
	else
		local P = R.PLACE
		local place = CFrame.new(P.x, P.y, P.z) * CFrame.Angles(0, P.yaw, 0)
		local ground = R.TOP - 0.2
		for _, p in R.PIECES do
			if p.kind == "arc" then
				local a = p.a0 + p.da * 0.5
				local r = p.r + R.BARRIER + 14
				local x, z = p.cx + math.cos(a) * r, p.cz + math.sin(a) * r
				if R.nearest(x, z) > R.BARRIER + 6 and R.inArena(x, z, 8) then
					local at = Vector3.new(x, ground, z)
					add(place * CFrame.lookAt(at, at + Vector3.new(-math.cos(a), 0, -math.sin(a))))
				end
			end
		end
	end
	return list
end

-- What the race's live order looks like on the board: { name, time (the right column), me }.
export type BoardRow = { name: string, time: string, me: boolean? }

export type Moments = {
	step: (t: number, leaderDone: boolean, me: { prog: number?, lane: number }?) -> (),
	board: (rows: { BoardRow }) -> (),
	finish: (place: number) -> (),
	stop: () -> (),
}

-- Starts the moments for a race: track (shared/LapRace.track), the grid (each car's slot spot and
-- colour: { at: Vector3, look: Vector3, lane: number, color: Color3 }), my car's colour,
-- laps: how many the race runs (the FINAL LAP board needs 2 or more).
function TrackMoments.start(track: any, grid: { { at: Vector3, look: Vector3, lane: number, color: Color3 } }, mine: Color3, laps: number?): Moments
	local Raceway = require(script.Parent:WaitForChild("Raceway")) :: any
	local folk = Raceway.folk
	local hub = track.id ~= "raceway"
	local phone = Detail.phone() or Detail.low()
	local rng = Random.new(os.time())
	local folder = Instance.new("Folder")
	folder.Name = "TrackMoments"
	folder.Parent = workspace
	local pit = pitLane(track)
	local out = if pit < 0 then -1 else 1 -- the pit side, as a sign
	local stopped = false

	local function figure(at: Vector3, look: Vector3, kind: string, shirt: Color3, cap: Color3?, flag: Color3?): Model
		local p = folk.personOf(rng, CFrame.lookAt(at, at + look), shirt)
		p.cap = cap
		p.flag = flag
		local m = Instance.new("Model")
		m.Name = "Person"
		folk.build(m, { { p = p, kind = kind, dressed = true } })
		ghostly(m)
		m.Parent = folder
		FadeIn.show(m)
		return m
	end

	-- ── The lights ──
	local gantry = gantryOf(track)
	local lights: { { part: BasePart, i: number, was: Color3 } } = {}
	if gantry then
		for _, l in gantry:GetChildren() do
			local i = tonumber(string.match(l.Name, "^LightB?(%d)$"))
			if i and l:IsA("BasePart") then
				table.insert(lights, { part = l, i = i, was = l.Color })
			end
		end
	end
	local lit = -1 -- how many are red (6: green)
	local function setLights(n: number)
		if n == lit then
			return
		end
		lit = n
		for _, l in lights do
			l.part.Color = if n >= 6 then GREEN elseif l.i <= n then RED else l.was
		end
	end
	local function restoreLights()
		for _, l in lights do
			if l.part.Parent then
				l.part.Color = l.was
			end
		end
	end

	-- ── The grid crews: two by each car, between it and the track's edge ──
	local crews: { Model } = {}
	for k, g in grid do
		-- (Phones: one each.)
		local edge = if g.lane >= 0 then 1 else -1
		local across = g.lane + edge * 5.6
		for j = 1, if phone then 1 else 2 do
			local s = if j == 1 then -2.5 else 4
			local x, z = g.at.X, g.at.Z
			local f = g.look
			local at = Vector3.new(x + f.X * s - f.Z * (across - g.lane), track.y, z + f.Z * s + f.X * (across - g.lane))
			-- Facing the car, the one at the back on a tablet.
			local toCar = Vector3.new(f.Z * edge, 0, -f.X * edge)
			local c2 = g.color:Lerp(Color3.new(1, 1, 1), 0.55)
			table.insert(crews, figure(at, toCar, if j == 1 then "stand" else "phone", g.color, c2))
			local _ = k
		end
	end

	-- ── The starter, by the gantry on the grid's side, on a plate on the pit wall, facing the grid ──
	local wallTop = if hub then 4.6 else 4.1
	local starter: Model? = nil
	do
		local at, f = spot(track, -7, pit, wallTop + 0.5)
		part(folder, Vector3.new(4, 0.5, 4), CFrame.lookAt(at, at - f) * CFrame.new(0, -0.25, 0), STEEL, Enum.Material.DiamondPlate)
		starter = figure(at, -f, "wave", MARSHAL, Color3.new(1, 1, 1), FLAG_GREEN)
	end

	-- ── The flag marshal on a stand over the pit wall, just past the line ──
	local standAt, standF = spot(track, 9, pit, wallTop + 1.4)
	local standCf = CFrame.lookAt(standAt, standAt + Vector3.new(-standF.Z, 0, standF.X) * -out) -- facing the track
	part(folder, Vector3.new(6, 0.5, 5), standCf * CFrame.new(0, -0.25, 0), STEEL, Enum.Material.DiamondPlate)
	for _, e in { -1, 1 } do
		part(folder, Vector3.new(0.4, 1.4, 0.4), standCf * CFrame.new(e * 2.6, -0.95, 0), STEEL, Enum.Material.Metal)
		part(folder, Vector3.new(0.2, 1.2, 5), standCf * CFrame.new(e * 2.9, 0.6, 0), STEEL, Enum.Material.Metal)
	end
	local marshal = figure(standAt, standCf.LookVector, "cheer", MARSHAL, Color3.new(1, 1, 1))
	local _ = marshal
	local flag = chequered(folder)
	local hand = standCf * CFrame.new(-0.9, 4.2, -0.4)
	hold(flag, hand * CFrame.Angles(0, math.pi / 2 * out, 0))
	FadeIn.show(flag)

	-- ── The confetti cannons: one on each gantry tower's top, aimed over the track ──
	local cannons: { ParticleEmitter } = {}
	local function cannon(at: Vector3)
		-- Aimed up and in over the track's middle at the line.
		local mid = spot(track, 0, 0, 0)
		local inward = Vector3.new(mid.X - at.X, 0, mid.Z - at.Z)
		inward = if inward.Magnitude > 0.1 then inward.Unit else Vector3.new(1, 0, 0)
		local aim = (inward + Vector3.new(0, 0.55, 0)).Unit
		local cf = CFrame.lookAt(at, at + aim)
		local barrel = part(folder, Vector3.new(1.6, 1.6, 3), cf, Color3.fromHex("#2b2f36"), Enum.Material.Metal)
		part(folder, Vector3.new(1.9, 1.9, 0.5), cf * CFrame.new(0, 0, -1.4), Color3.fromHex("#ffd400"), Enum.Material.Metal)
		part(folder, Vector3.new(2.6, 0.5, 2.6), CFrame.new(at - Vector3.new(0, 1.1, 0)), Color3.fromHex("#2b2f36"), Enum.Material.Metal)
		local mouth = Instance.new("Attachment")
		mouth.CFrame = CFrame.new(0, 0, -1.6)
		mouth.Parent = barrel
		local e = Instance.new("ParticleEmitter")
		e.Enabled = false
		e.Color = ColorSequence.new(CONFETTI)
		e.Size = NumberSequence.new(0.45)
		e.Lifetime = NumberRange.new(3, 3.8)
		e.Speed = NumberRange.new(22, 34)
		e.SpreadAngle = Vector2.new(30, 30)
		e.Acceleration = Vector3.new(0, -9, 0)
		e.Drag = 1.3
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-260, 260)
		e.EmissionDirection = Enum.NormalId.Front
		e.Parent = mouth
		table.insert(cannons, e)
	end
	-- (On the gantry's two towers' caps.)
	local towers = 0
	if gantry then
		for _, d in gantry:GetChildren() do
			if d.Name == "Tower" and d:IsA("BasePart") then
				towers += 1
				cannon(d.CFrame.Position + Vector3.new(0, d.Size.Y / 2 + 2.2, 0))
			end
		end
	end
	if towers == 0 then
		cannon((spot(track, 0, track.half + 6, 33)))
		cannon((spot(track, 0, -track.half - 6, 33)))
	end

	-- ── A marshal at each corner's post, stepping out with the yellow flag when you run wide ──
	type Post = { cf: CFrame, s: number, who: Model?, flag: Model?, until_: number, hand: CFrame, wave: number }
	local posts: { Post } = {}
	local seenPosts: { [string]: boolean } = {}
	-- Stands on the post's base in front of the hut's window, facing the track (on the raceway
	-- between its own marshal and the extinguisher, client/Raceway marshal()).
	local function postSpot(q: Post): CFrame
		return q.cf * CFrame.new(if hub then 1.2 else 0.5, 1, -3.3)
	end
	local function calm(q: Post)
		if q.flag then
			q.flag:Destroy()
			q.flag = nil
		end
		if q.who then
			q.who:Destroy()
		end
		local cf = postSpot(q)
		q.who = figure(cf.Position, cf.LookVector, "stand", MARSHAL, Color3.new(1, 1, 1))
	end
	local function yellow(q: Post)
		if q.who then
			q.who:Destroy()
		end
		local cf = postSpot(q)
		q.who = figure(cf.Position, cf.LookVector, "cheer", MARSHAL, Color3.new(1, 1, 1))
		q.flag = plainFlag(folder, YELLOW)
		q.hand = cf * CFrame.new(-0.9, 4.2, -0.4)
		q.wave = 0
		hold(q.flag, q.hand * CFrame.Angles(0, math.pi / 2, 0))
	end
	local lastLook = -math.huge
	local function findPosts()
		lastLook = os.clock()
		for _, p in postsOf(track, seenPosts) do
			local q: Post = { cf = p.cf, s = p.s, who = nil, flag = nil, until_ = -math.huge, hand = CFrame.new(), wave = 0 }
			table.insert(posts, q)
			calm(q)
		end
	end
	findPosts()

	-- ── The big board (Best Laps) shows the race order while it runs ──
	local container = gantry and gantry.Parent
	local screen = container and container:FindFirstChild("BestLaps")
	local rowsFrame = screen and screen:FindFirstChildOfClass("SurfaceGui") and (screen :: any):FindFirstChildOfClass("SurfaceGui"):FindFirstChild("Rows")
	local saved: { { l: TextLabel, text: string, color: Color3, visible: boolean } } = {}
	local function keep(l: Instance?)
		if l and l:IsA("TextLabel") then
			for _, k in saved do
				if k.l == l then
					return
				end
			end
			table.insert(saved, { l = l, text = l.Text, color = l.TextColor3, visible = l.Visible })
		end
	end
	local titles: { TextLabel } = {}
	if screen and container then
		-- The board's name: on its screen (the raceway) or the header bar over it (the Hub Circuit).
		local header = container:FindFirstChild("BestLapsHeader", true)
		for _, root in { screen, header } do
			if root then
				for _, d in root:GetDescendants() do
					if d:IsA("TextLabel") and string.find(d.Text, "BEST LAPS", 1, true) then
						keep(d)
						table.insert(titles, d)
					end
				end
			end
		end
	end
	local function restoreBoard()
		for _, k in saved do
			if k.l.Parent then
				k.l.Text = k.text
				k.l.TextColor3 = k.color
				k.l.Visible = k.visible
			end
		end
	end

	-- ── FINAL LAP: a marshal on the starter's plate holds the board up as you come to the line ──
	local final: Model? = nil
	local finalDone = (laps or 1) < 2
	local function finalBoard()
		-- (Well short of the gantry, so its legs never hide the board from the cars coming.)
		local at, f = spot(track, -45, pit, wallTop + 0.5)
		local m = Instance.new("Model")
		m.Name = "FinalLap"
		m.Parent = folder
		local cf = CFrame.lookAt(at, at - f)
		part(m, Vector3.new(4, 0.5, 4), cf * CFrame.new(0, -0.25, 0), STEEL, Enum.Material.DiamondPlate)
		local p = folk.personOf(rng, cf, MARSHAL)
		p.cap = Color3.new(1, 1, 1)
		folk.build(m, { { p = p, kind = "cheer", dressed = true } })
		-- Held up on two poles, high enough to clear the catch fence along the wall.
		for _, e in { -1, 1 } do
			part(m, Vector3.new(0.2, 5.6, 0.2), cf * CFrame.new(e * 0.9, 7.1, -0.4), STEEL, Enum.Material.Metal)
		end
		part(m, Vector3.new(8.4, 3.4, 0.2), cf * CFrame.new(0, 11.2, -0.25), Color3.new(1, 1, 1))
		local board = part(m, Vector3.new(8, 3, 0.3), cf * CFrame.new(0, 11.2, -0.45), BOARD_RED)
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front
		g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		g.CanvasSize = Vector2.new(450, 160)
		g.LightInfluence = 0
		g.MaxDistance = 1500
		g.Parent = board
		local l = Instance.new("TextLabel")
		l.Name = "Words"
		l.BackgroundTransparency = 1
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.fromScale(0.5, 0.5)
		l.Size = UDim2.fromScale(0.88, 0.72)
		l.Text = "FINAL LAP"
		l.FontFace = LUCKY
		l.TextScaled = true
		l.TextColor3 = Color3.new(1, 1, 1)
		l.TextStrokeColor3 = Color3.fromHex("#4a0610")
		l.TextStrokeTransparency = 0
		SignText.mark(l)
		l.Parent = g
		ghostly(m)
		FadeIn.show(m)
		return m
	end

	-- ── Your crew behind the pit wall (a win) ──
	local function myCrew()
		for k = 0, if phone then 2 else 4 do
			local at = spot(track, -14 - k * 4.2, pit + out * 3.2, 0)
			local _, f = spot(track, -14 - k * 4.2, 0, 0)
			local face = Vector3.new(-f.Z, 0, f.X) * -out
			figure(at, face, if k % 2 == 0 then "cheer" else "fist", mine, Color3.new(1, 1, 1))
		end
	end

	local Life = if hub then (require(script.Parent:WaitForChild("HubCircuit")) :: any) else nil
	local crewGone = false
	local cheering = false
	local waving = false
	local wave = 0
	local greenUntil = 2.5 -- (a win keeps them green: math.huge)
	local function cheer(on: boolean)
		if cheering ~= on then
			cheering = on
			if Life and Life.setCheer then
				Life.setCheer(on)
			end
		end
	end
	local conn = RunService.Heartbeat:Connect(function(dt: number)
		if waving and flag.Parent then
			wave += dt
			-- A figure-of-eight sweep over the marshal's head.
			local a = math.sin(wave * 7) * 0.9
			local b = math.sin(wave * 14) * 0.25
			hold(flag, hand * CFrame.Angles(0, math.pi / 2 * out, 0) * CFrame.Angles(b, 0, a))
		end
		for _, q in posts do
			local f = q.flag
			if f then
				q.wave += dt
				-- Side to side over the head, the cloth toward the track.
				hold(f, q.hand * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, math.sin(q.wave * 8) * 0.8))
			end
		end
	end)

	local moments: Moments = {} :: any
	-- Every frame from client/LapRun: t seconds from GO; whether the first car is over the line.
	-- me: how far round I am (the line is 0, a lap is track.length) and how far across.
	function moments.step(t: number, leaderDone: boolean, me: { prog: number?, lane: number }?)
		if stopped then
			return
		end
		local prog = me and me.prog
		if hub and os.clock() - lastLook > 2 then
			findPosts()
		end
		if t > 0 and prog and me then
			-- Running wide: the yellow flag at the post nearest ahead (or just past).
			local now = os.clock()
			local wide = math.abs(me.lane) > track.half + TrackMoments.WIDE
			local at = prog % track.length
			for _, q in posts do
				local ds = (q.s - at + track.length / 2) % track.length - track.length / 2
				if wide and ds > -60 and ds < 160 then
					if q.flag == nil then
						yellow(q)
					end
					q.until_ = now + TrackMoments.YELLOW_FOR
				elseif q.flag and now > q.until_ then
					calm(q)
				end
			end
			-- The FINAL LAP board, from FINAL_FROM short of the last lap's line to just past it.
			if not finalDone and laps then
				local line = track.length * (laps - 1)
				if final == nil and prog > line - TrackMoments.FINAL_FROM and prog < line then
					final = finalBoard()
				elseif final and prog > line + 40 then
					FadeIn.out(final)
					final = nil
					finalDone = true
				end
			end
		end
		if t < 0 then
			-- Red one by one over the last five seconds.
			setLights(math.clamp(math.floor(t + 6), 0, 5))
			if t > -TrackMoments.CREW_GONE and not crewGone then
				crewGone = true
				for _, m in crews do
					FadeIn.out(m)
				end
			end
			if t > -TrackMoments.CHEER_AT then
				cheer(true)
			end
		else
			if lit < 6 and lit >= 0 and t < 2.5 then
				setLights(6)
				greenUntil = 2.5
			elseif lit ~= -1 and t > greenUntil then
				-- (Also if a long frame skipped straight past GO's green.)
				lit = -1
				restoreLights()
			end
			if not crewGone then
				crewGone = true
				for _, m in crews do
					FadeIn.out(m)
				end
			end
			if starter and t > 4 then
				FadeIn.out(starter)
				starter = nil
			end
			-- (The Hub Circuit's crowd stays up for the whole race.)
		end
		if leaderDone and not waving then
			waving = true
		end
	end
	-- My race is over: place 1..6.
	function moments.finish(place: number)
		if stopped then
			return
		end
		waving = true
		if place <= 3 then
			local n = if phone then TrackMoments.CONFETTI_PHONE else TrackMoments.CONFETTI
			for _, e in cannons do
				e.Color = ColorSequence.new(if place == 1 then GOLD_CONFETTI else CONFETTI)
				pcall(function()
					e:Emit(n)
				end)
			end
			lit = -1
			setLights(6)
			greenUntil = math.huge
			cheer(true)
			local ok, PlaceSounds = pcall(function()
				return require(script.Parent:WaitForChild("PlaceSounds")) :: any
			end)
			if ok and PlaceSounds and PlaceSounds.call then
				pcall(PlaceSounds.call, "cheer", nil, if place == 1 then 0.9 else 0.6)
			end
		end
		if place == 1 then
			myCrew()
		end
	end
	-- The race order on the big board (from client/LapRun, ten times a second).
	function moments.board(rows: { BoardRow })
		if stopped or not rowsFrame then
			return
		end
		for _, l in titles do
			if string.find(l.Text, "BEST LAPS", 1, true) then
				l.Text = (string.gsub(l.Text, "BEST LAPS", "RACE ORDER"))
			end
		end
		local empty = rowsFrame:FindFirstChild("Empty")
		if empty and empty:IsA("TextLabel") then
			keep(empty)
			empty.Visible = false
		end
		local i = 1
		while true do
			local n = rowsFrame:FindFirstChild(`Name{i}`)
			local tm = rowsFrame:FindFirstChild(`Time{i}`)
			if not (n and tm and n:IsA("TextLabel") and tm:IsA("TextLabel")) then
				break
			end
			keep(n)
			keep(tm)
			local r = rows[i]
			n.Text = if r then `{i}. {r.name}` else ""
			tm.Text = if r then r.time else ""
			local c = if r and r.me then Color3.fromHex("#ffd23f") else Color3.new(1, 1, 1)
			n.TextColor3 = c
			tm.TextColor3 = c
			i += 1
		end
	end
	function moments.stop()
		if stopped then
			return
		end
		stopped = true
		conn:Disconnect()
		cheer(false)
		restoreLights()
		restoreBoard()
		folder:Destroy()
	end
	return moments
end

TrackMoments._pitLane = pitLane
TrackMoments._spot = spot

return TrackMoments
