--!strict
-- The Town League's game of the day in Velora Arena (shared/HoopsLeague, shared/HoopsSim),
-- played out on the court client/Arena draws:
--   - the players and the refs: townspeople figures (client/TownLife) in their team's kit (the
--     numbers on their backs), sized to their heights, moving and posed the way players do
--     (client/HoopsMotion: real gaits between the game's spots, elbows, jump shots, layups, dunks
--     and hanging on the rim, boxing out, blocks, the huddle, the bench) and the ball in their
--     hands, bounced, or in the air (spinning, off the glass, through a net that swishes)
--   - before the game a shoot-around at each basket, then the starters called out; after it the
--     handshakes and off to the tunnels
--   - the jumbotron, the TVs round the concourse and in the snack bar, the shot clocks and the
--     marquee out on the plaza: the score, the period and its clock, what just happened, the
--     leaders, before the game the matchup and the time to tip-off, after it the final and the
--     next game
--   - the crowd on its feet for a basket (client/Arena.cheer), the wave in the breaks; its sound
--     (client/PlaceSounds) while you're inside
--   - a small score card at the top of the screen (client/RacewayHud's stack) while you're there
--
-- Every server and screen plays the same game: it comes from the day's seed, so nothing is sent.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SignText = require(Shared:WaitForChild("SignText")) :: any
local A = require(Shared:WaitForChild("Arena")) :: any
local Sim = require(Shared:WaitForChild("HoopsSim")) :: any
local League = require(Shared:WaitForChild("HoopsLeague")) :: any
local Arena = require(script.Parent:WaitForChild("Arena")) :: any
local TownLife = require(script.Parent:WaitForChild("TownLife")) :: any
local Motion = require(script.Parent:WaitForChild("HoopsMotion")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any

local ArenaGame = {}

local PLACE: CFrame = Arena.PLACE
local CT = A.COURT_TOP
-- The floor under a spot: the court's boards (and their apron) or the event floor round them
-- (client/Arena's floor job), and the bench chairs' seats.
local FLOOR_Y = 0.12
local BENCH_SEAT = 1.4
local function floorAt(x: number, z: number): number
	if math.abs(x) <= Sim.HALF_W + 4.5 and math.abs(z) <= Sim.HALF_L + 4.5 then
		return CT
	end
	return FLOOR_Y
end
local HIDDEN = CFrame.new(0, -10000, 0)
local K0 = TownLife._K :: number
local SIT = TownLife.SIT_HIP :: number
local FONT = Font.new("rbxasset://fonts/families/LuckiestGuy.json")
local BODY = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local WHITE = Color3.fromHex("#f4f4f1")
local ORANGE = Color3.fromHex("#ff8a00")
local NAVY = Color3.fromHex("#14213d")
local DARK = Color3.fromHex("#05070a")
-- How near (studs, from the court's middle) the players are drawn: they're only seen from
-- inside, or through the doors' glass from the plaza.
local SHOW = 150
local SHOW_KEEP = 175

local function now(): number
	return workspace:GetServerTimeNow()
end

-- ---- The day's game -----------------------------------------------------------------------------

type Today = {
	day: number,
	g: any, -- shared/HoopsLeague's Game
	home: any,
	away: any,
	sim: any, -- shared/HoopsSim's Game, with tracks
	tipAt: number, -- server time of the tip-off
	intros: { { t: number, a: number } }, -- the starters as they're called out
	points: { [number]: number }, -- running points per actor (filled as events pass)
	seen: number, -- events counted so far
}
local today: Today? = nil

local function load(day: number): Today
	local g = League.featured(day)
	local home, away = League.TEAMS[g.home], League.TEAMS[g.away]
	local sim = Sim.play(home, away, g.seed, true)
	-- The starters' run-outs: each one's first jog in the intro.
	local intros = {}
	for a = 1, 16 do
		local tr = sim.tracks[a]
		for i, t in tr.t do
			if t >= 0 then
				break
			end
			if tr.act[i] == "jog" and t > -Sim.INTRO + 0.5 then
				table.insert(intros, { t = t, a = a })
				break
			end
		end
	end
	table.sort(intros, function(x, y)
		return x.t < y.t
	end)
	Arena.setGameEnd(League.TIP + sim.length)
	return { day = day, g = g, home = home, away = away, sim = sim, tipAt = day * League.DAY + League.TIP, intros = intros, points = {}, seen = 0 }
end

local function teamOf(a: number): number
	return if a <= 8 then 1 elseif a <= 16 then 2 else 0
end
local function playerOf(td: Today, a: number): any
	if a <= 8 then
		return td.home.roster[a]
	elseif a <= 16 then
		return td.away.roster[a - 8]
	end
	return nil
end
-- Which way team t attacks in period n (+1 toward +z), as shared/HoopsSim plays it.
local function dirOf(n: number, t: number): number
	local d = if n <= 2 then 1 elseif n <= 4 then -1 elseif n % 2 == 1 then 1 else -1
	return if t == 1 then d else -d
end

-- ---- The players' figures -----------------------------------------------------------------------

type Actor = {
	fig: any,
	k: number, -- studs per figure unit
	yaw: number,
	phase: number,
	x: number,
	z: number,
	hint: number,
	shown: boolean,
}
local actors: { [number]: Actor } = {}
local ball: BasePart? = nil
local seams: { BasePart } = {}
local folder: Folder? = nil

local function h01(k: number, salt: number): number
	local n = bit32.bxor(k * 73856093 % 4294967296, salt * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

-- A number on a plate that rides the torso (front and back).
local function numberPlate(fig: any, num: string, color: Color3, back: boolean)
	local K = fig.k
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(0.13 * K, 0.11 * K, 0.01)
	p.Parent = fig.model
	local g = Instance.new("SurfaceGui")
	g.Face = if back then Enum.NormalId.Front else Enum.NormalId.Back -- (the figure faces +z)
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 60
	g.LightInfluence = 0.6
	g.MaxDistance = 140
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Text = num
	l.TextScaled = true
	l.FontFace = FONT
	l.TextColor3 = color
	SignText.mark(l)
	l.Parent = g
	g.Parent = p
	table.insert(fig.bits, { part = p, bone = 2, off = CFrame.new(0, 0.2 * K, (if back then -1 else 1) * (TownLife.CHEST_D / 2 + 0.004) * K), near = true })
end

-- A small part riding one of the figure's bones (figure units; a cylinder stands up its bone).
local UP = CFrame.Angles(0, 0, math.pi / 2)
local function rider(fig: any, bone: number, size: Vector3, off: CFrame, color: Color3, round: boolean)
	local K = fig.k
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	if round then
		p.Shape = Enum.PartType.Cylinder
	end
	p.Size = size * K
	p.Parent = fig.model
	table.insert(fig.bits, { part = p, bone = bone, off = CFrame.new(off.Position * K) * (off - off.Position) * (if round then UP else CFrame.identity), near = true })
end

-- The kit up close: socks, a stripe down each side of the shorts, and on some players wristbands
-- and a headband (each player always the same).
local function kit(fig: any, a: number, trim: Color3, hair: string)
	local white = Color3.fromHex("#f4f4f1")
	local socks = if h01(a, 11) < 0.7 then white else trim
	for _, bone in { 6, 7 } do
		rider(fig, bone, Vector3.new(TownLife.LIMB + 0.004, 0.034, TownLife.LIMB + 0.004), CFrame.new(0, -0.066, 0), socks, false)
	end
	for _, bone in { 4, 5 } do
		for _, e in { -1, 1 } do
			rider(fig, bone, Vector3.new(0.006, 0.09, 0.03), CFrame.new(e * TownLife.LIMB / 2, -0.055, 0), trim, false)
		end
	end
	if h01(a, 13) < 0.45 then
		local band = if h01(a, 17) < 0.5 then white else trim
		for _, bone in { 8, 9 } do
			rider(fig, bone, Vector3.new(TownLife.ARM + 0.004, 0.026, TownLife.ARM + 0.004), CFrame.new(0, -0.16, 0), band, false)
		end
	end
	if hair ~= "curly" and h01(a, 19) < 0.3 then
		rider(fig, 3, Vector3.new(0.022, 0.184, 0.184), CFrame.new(0, 0.038, 0), if h01(a, 23) < 0.5 then white else trim, true)
	end
end

local HAIRDOS = { "buzz", "short", "curly", "buzz", "short" }
local function makeActor(td: Today, a: number, parent: Instance): Actor
	local t = teamOf(a)
	local pl = playerOf(td, a)
	local p = TownLife.person(`hoops{a}`, "", { 0, 0 })
	p.type = "walker"
	local look, c = p.look, p.colors
	-- (The kit below is cut for the blocky body.)
	look.body, look.keep, look.plain, look.skirt = "blocky", true, true, nil
	local height = td.sim.heights[a] or 5.3
	if t == 0 then
		-- A referee: grey and black stripes, black trousers.
		c.shirt = "#ececec"
		look.top = "stripe"
		look.trim = "#1a1a1a"
		c.pants = "#1a1a1a"
		look.shorts = false
		look.shoes = "#1a1a1a"
		look.hair = "short"
		c.skin = ({ "#c68863", "#f1c27d", "#8d5a3b" })[a - 16]
		c.hair = "#2b1d14"
	else
		local team = if t == 1 then td.home else td.away
		c.shirt = team.colour
		look.top = "tee"
		c.pants = team.colour
		look.shorts = true
		look.shoes = if h01(a, 3) < 0.5 then "#fafafa" else team.trim
		c.skin = pl.skin
		c.hair = pl.hair
		look.hair = HAIRDOS[math.floor(h01(a + td.g.seed % 97, 5) * #HAIRDOS) + 1]
	end
	local fig = TownLife.figure(p, parent, height / 5.3)
	local K = fig.k
	if t ~= 0 then
		local team = if t == 1 then td.home else td.away
		local trim = Color3.fromHex(team.trim)
		local shirt = Color3.fromHex(team.colour)
		local skin = Color3.fromHex(pl.skin)
		for _, b in fig.bits do
			-- Bare shoulders (a vest, not a tee), the waistband in the trim colour.
			if (b.bone == 8 or b.bone == 9) and b.part.Color == shirt then
				b.part.Color = skin
			elseif b.bone == 2 and b.part.Color == Color3.fromHex("#3a3a3a") then
				b.part.Color = trim
			end
		end
		numberPlate(fig, tostring(pl.num), trim, true)
		numberPlate(fig, tostring(pl.num), trim, false)
		kit(fig, a, trim, look.hair)
	end
	-- (Elbows: the forearms and hands on bones of their own, client/HoopsMotion.)
	Motion.rig(fig)
	return { fig = fig, k = K, yaw = 0, phase = h01(a, 7) * 6, x = 0, z = 0, hint = 1, shown = false }
end

local function build(td: Today)
	if folder then
		folder:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "ArenaGame"
	f.Parent = workspace
	folder = f
	actors = {}
	for a = 1, 19 do
		actors[a] = makeActor(td, a, f)
	end
	local b = Instance.new("Part")
	b.Name = "Basketball"
	b.Shape = Enum.PartType.Ball
	b.Size = Vector3.one * Sim.BALL
	b.Color = Color3.fromHex("#e0661b")
	b.Material = Enum.Material.SmoothPlastic
	b.Anchored = true
	b.CanCollide = false
	b.CanQuery = false
	b.CanTouch = false
	b.CastShadow = false
	b.Parent = f
	ball = b
	-- Its black seams (two thin discs through it, crossed), so its spin shows.
	seams = {}
	for _ = 1, 2 do
		local s = Instance.new("Part")
		s.Name = "BallSeam"
		s.Shape = Enum.PartType.Cylinder
		s.Size = Vector3.new(0.035, Sim.BALL * 1.02, Sim.BALL * 1.02)
		s.Color = Color3.fromHex("#1b1410")
		s.Material = Enum.Material.SmoothPlastic
		s.Anchored = true
		s.CanCollide = false
		s.CanQuery = false
		s.CanTouch = false
		s.CastShadow = false
		s.Parent = f
		table.insert(seams, s)
	end
end

local function unbuild()
	if folder then
		folder:Destroy()
		folder = nil
	end
	actors = {}
	ball = nil
	seams = {}
end

-- ---- The rims and nets ------------------------------------------------------------------------

-- Each basket's rim (client/Arena names its parts "Rim") and net cords ("Net"), in arena space:
-- the net swishes as a make drops through it, the rim rattles when a shot hits iron and bends
-- down under a dunker hanging on it, then springs back.
type Cord = { part: BasePart, a: Vector3, b: Vector3, w: number, round: boolean }
type Hoop = {
	side: number,
	mid: Vector3, -- the rim's middle
	hinge: Vector3, -- where its bracket meets the glass
	rim: { { part: BasePart, cf: CFrame } },
	net: { Cord },
	swish: number?, -- (game time a make dropped through)
	droop: number, -- how far the rim's front is bent down (radians)
	vel: number,
	hang: boolean,
	moved: boolean,
}
local hoops: { [number]: Hoop } = {}
local PLACE_INV = PLACE:Inverse()

local function watchHoops(m: Instance)
	local found: { [number]: Hoop } = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and (d.Name == "Rim" or d.Name == "Net") then
			local cf = PLACE_INV * d.CFrame
			local side = if cf.Position.Z > 0 then 1 else -1
			local h = found[side]
			if not h then
				h = { side = side, mid = Vector3.zero, hinge = Vector3.zero, rim = {}, net = {}, swish = nil, droop = 0, vel = 0, hang = false, moved = false }
				found[side] = h
			end
			if d.Name == "Rim" then
				table.insert(h.rim, { part = d, cf = cf })
			else
				local L = d.Size.Z
				local round = d.Shape == Enum.PartType.Cylinder
				local dir = if round then cf.RightVector else cf.LookVector
				if round then
					L = d.Size.X
				end
				table.insert(h.net, { part = d, a = cf.Position - dir * L / 2, b = cf.Position + dir * L / 2, w = d.Size.Y, round = round })
			end
		end
	end
	for side, h in found do
		h.mid = Vector3.new(0, A.COURT_TOP + Sim.RIM_Y, side * Sim.RIM_Z)
		h.hinge = Vector3.new(0, A.COURT_TOP + Sim.RIM_Y, side * Sim.BOARD_Z)
		hoops[side] = h
	end
end

-- A make through basket `side` at game time t.
local function swish(side: number, t: number)
	local h = hoops[side]
	if h then
		h.swish = t
	end
end
-- The ball hits iron (a kick to the rim, `hard` 0..1).
local function rattle(side: number, hard: number)
	local h = hoops[side]
	if h then
		h.vel += 1.6 * hard
	end
end

-- A net point (arena space, relative to the rim's middle) `tau` seconds after a make.
local function netAt(p: Vector3, tau: number?, side: number): Vector3
	if not tau or tau < 0 or tau > 1.6 then
		return p
	end
	local h = math.clamp(-p.Y / 1.3, 0, 1)
	-- Flared out as the ball passes, stretched down, then swinging back toward the baseline.
	local flare = 0.45 * h * math.sin(math.pi * math.clamp(tau / 0.2, 0, 1))
	local dy = -0.38 * h * math.sin(math.pi * math.clamp(tau / 0.32, 0, 1)) - 0.1 * h * math.exp(-tau / 0.4) * math.sin(tau * 11)
	local sway = side * 0.22 * h * math.exp(-tau / 0.45) * math.sin(tau * 12)
	return Vector3.new(p.X * (1 + flare), p.Y + dy, p.Z * (1 + flare) + sway)
end

local function stepHoops(t: number, dt: number, list: { BasePart }, cfs: { CFrame })
	for side, h in hoops do
		if not h.rim[1] or not h.rim[1].part.Parent then
			hoops[side] = nil
			continue
		end
		-- The rim: a stiff spring (bent down while someone hangs on it).
		local want = if h.hang then 0.1 else 0
		local acc = 900 * (want - h.droop) - 22 * h.vel
		h.vel += acc * math.min(dt, 1 / 30)
		h.droop += h.vel * math.min(dt, 1 / 30)
		local tau = if h.swish then t - h.swish else nil
		local active = math.abs(h.droop) > 0.002 or math.abs(h.vel) > 0.02 or (tau ~= nil and tau >= 0 and tau < 1.6)
		if not active then
			if h.moved then
				-- Back exactly as built.
				h.moved = false
				h.droop, h.vel = 0, 0
				for _, r in h.rim do
					table.insert(list, r.part)
					table.insert(cfs, PLACE * r.cf)
				end
				for _, c in h.net do
					local len = (c.b - c.a).Magnitude
					local mid = (c.a + c.b) / 2
					local cf = CFrame.lookAt(mid, c.b)
					if c.round then
						cf *= CFrame.Angles(0, math.pi / 2, 0)
					end
					c.part.Size = if c.round then Vector3.new(len, c.w, c.w) else Vector3.new(c.w, c.w, len)
					table.insert(list, c.part)
					table.insert(cfs, PLACE * cf)
				end
			end
			continue
		end
		h.moved = true
		local bend = CFrame.new(h.hinge) * CFrame.Angles(-side * h.droop, 0, 0) * CFrame.new(-h.hinge)
		for _, r in h.rim do
			table.insert(list, r.part)
			table.insert(cfs, PLACE * bend * r.cf)
		end
		for _, c in h.net do
			local a = bend * (h.mid + netAt(c.a - h.mid, tau, side))
			local b = bend * (h.mid + netAt(c.b - h.mid, tau, side))
			local len = math.max(0.05, (b - a).Magnitude)
			local cf = CFrame.lookAt((a + b) / 2, b)
			if c.round then
				cf *= CFrame.Angles(0, math.pi / 2, 0)
				c.part.Size = Vector3.new(len, c.w, c.w)
			else
				c.part.Size = Vector3.new(c.w, c.w, len)
			end
			table.insert(list, c.part)
			table.insert(cfs, PLACE * cf)
		end
	end
end

-- ---- Warm-ups (before the intro): a shoot-around at each team's basket -----------------------------

-- Each team's eight spread round their basket (the one they attack first), a ball going round
-- them: catch, shoot, swish, the rebound passed out to the next.
local WARM_SHOT = 2.4
local function warmSpot(t: number, r: number): (number, number)
	local rim = dirOf(1, t) * Sim.RIM_Z
	local s = if rim > 0 then -1 else 1
	local ang = -1.25 + (r - 1) * (2.5 / 7)
	local d = if r % 2 == 0 then 14 else 19
	return math.sin(ang) * d, rim + s * math.cos(ang) * d
end

-- Where actor a is during the warm-ups at time `into` (seconds into the day): x, z, act, face
-- (an actor or 0), tau, and the ball for that team (x, y, z) once per team.
local function warmup(td: Today, a: number, into: number): (number, number, string, number, number)
	local t = teamOf(a)
	local r = if t == 1 then a else a - 8
	local x, z = warmSpot(t, r)
	local rim = dirOf(1, t) * Sim.RIM_Z
	local cyc = into / WARM_SHOT + (if t == 2 then 0.5 else 0)
	local n = math.floor(cyc)
	local f = cyc - n
	local shooter = n % 8 + 1
	-- A little wander round their spot, toward the rim and back.
	local w = math.sin(into * 0.6 + a * 1.3)
	x += w * 1.2
	z += math.cos(into * 0.5 + a) * 1.2
	if r == shooter then
		return x, z, "shoot", 0, f * WARM_SHOT
	end
	local _ = rim
	return x, z, if math.abs(w) > 0.85 then "jog" else "idle", 0, 0
end
local CATCH = 4.6 -- (a warm-up pass's end: the next shooter's chest)
local function warmBall(t: number, into: number): (number, number, number)
	local rim = dirOf(1, t) * Sim.RIM_Z
	local cyc = into / WARM_SHOT + (if t == 2 then 0.5 else 0)
	local n = math.floor(cyc)
	local f = (cyc - n) * WARM_SHOT
	local s1 = n % 8 + 1
	local s2 = (n + 1) % 8 + 1
	local x1, z1 = warmSpot(t, s1)
	local x2, z2 = warmSpot(t, s2)
	local rel = Sim.ACTS.shoot.dur * Sim.ACTS.shoot.rel
	local hand = 7.4
	if f < rel then
		-- Caught at the chest, up into the shot.
		local top = hand + rel * 1.4
		return x1, CATCH + (top - CATCH) * (f / rel), z1
	elseif f < rel + 1.0 then
		-- Up and through the hoop.
		local q = (f - rel) / 1.0
		return x1 + (0 - x1) * q, hand + (Sim.RIM_Y + 0.2 - hand) * q + 4 * 5 * q * (1 - q), z1 + (rim - z1) * q
	elseif f < rel + 1.3 then
		local q = (f - rel - 1.0) / 0.3
		return 0, Sim.RIM_Y - q * (Sim.RIM_Y - Sim.FLOOR_BALL), rim
	end
	-- Passed out to the next shooter.
	local q = math.clamp((f - rel - 1.3) / (WARM_SHOT - rel - 1.3), 0, 1)
	return x2 * q, Sim.FLOOR_BALL + (CATCH - Sim.FLOOR_BALL) * q + 2 * q * (1 - q), rim + (z2 - rim) * q
end

-- ---- Each frame: everyone into place ----------------------------------------------------------------

local function angleTo(cur: number, want: number, maxStep: number): number
	local d = (want - cur + math.pi) % (2 * math.pi) - math.pi
	return cur + math.clamp(d, -maxStep, maxStep)
end

-- Two players' paths cross between the game's keyframes (each actor's track is straight lines
-- between them): pushed apart each frame so nobody runs through anybody. The ball's holder and
-- anyone sitting stay put; the others share the push.
-- (Shoulder to shoulder: two figures' bodies are ~1.6 studs across; tighter on the ball.)
local GAP = 2.0
local TIGHT = { guard = true, block = true, contest = true, rebound = true, tip = true, box = true }
local function separate(spots: { [number]: { any } }, holder: number?)
	for _ = 1, 2 do
		for a = 1, 19 do
			local p = spots[a]
			if not p or p[3] == "gone" or p[3] == "sit" then
				continue
			end
			for b = a + 1, 19 do
				local q = spots[b]
				if not q or q[3] == "gone" or q[3] == "sit" then
					continue
				end
				local dx, dz = q[1] - p[1], q[2] - p[2]
				local d = math.sqrt(dx * dx + dz * dz)
				-- (Closer on the ball: a defender up against the dribbler, a box out, HoopsSim's.)
				local gap = if TIGHT[p[3]] or TIGHT[q[3]] then 1.75 else GAP
				if d < gap then
					if d < 1e-3 then
						dx, dz, d = (if a < b then 1 else -1), 0, 1
					end
					local push = gap - d
					local wa = if a == holder then 0 elseif b == holder then 1 else 0.5
					local nx, nz = dx / d, dz / d
					p[1] -= nx * push * wa
					p[2] -= nz * push * wa
					q[1] += nx * push * (1 - wa)
					q[2] += nz * push * (1 - wa)
				end
			end
		end
	end
end

local BLEND = 0.18 -- seconds to swing from one pose to the next
local VMAX = 26 -- studs/s: the fastest anyone's drawn running (a sprint, 9 m/s)

-- The ball as drawn: where it was last frame, the flight it's on and how far its start (the hands
-- that let it go) is off the game's, its spin.
local ballShown: Vector3? = nil
local ballOff = Vector3.zero
local ballSrc = ""
local ballSeg = 0
local hoopSeg = 0
local warmMake = -1
local ballStart = Vector3.zero
local ballRot = CFrame.new()

-- (The emulator steps its own clock: ArenaGame._clock.)
local clockOf = os.clock
function ArenaGame._clock(fn: () -> number)
	clockOf = fn
end
local lastClock = os.clock()

-- A flight's point at f (0..1) in court space: HoopsSim's arc, or for a layup from the side the
-- ball kissed off the glass on its way in.
local function flightAt(seg: any, f: number): Vector3
	local p0, p1, h = seg.p0, seg.p1, seg.h or 0
	local toRim = math.abs(math.abs(p1[3]) - Sim.RIM_Z) < Sim.RIM_R * 1.6 and math.abs(p1[1]) < Sim.RIM_R * 1.6 and math.abs(p1[2] - Sim.RIM_Y) < 0.5
	local reach = math.sqrt((p0[1] - p1[1]) ^ 2 + (p0[3] - p1[3]) ^ 2)
	if toRim and h <= 1.5 and reach < 9 and math.abs(p0[1]) > 1.4 then
		-- Up to a spot on the board just above the square, then off it down into the rim.
		local s = if p1[3] > 0 then 1 else -1
		local bx = math.clamp(p0[1] * 0.22, -1.1, 1.1)
		local bp = Vector3.new(bx, Sim.RIM_Y + 1.25, s * (Sim.BOARD_Z - Sim.BALL / 2 - 0.12))
		local K = 0.64
		if f < K then
			local q = f / K
			local a = Vector3.new(p0[1], p0[2], p0[3])
			return a:Lerp(bp, q) + Vector3.new(0, 4 * 0.5 * q * (1 - q), 0)
		end
		local q = (f - K) / (1 - K)
		local b = Vector3.new(p1[1], p1[2], p1[3])
		return bp:Lerp(b, q) + Vector3.new(0, 0.25 * q * (1 - q), 0)
	end
	return Vector3.new(p0[1] + (p1[1] - p0[1]) * f, p0[2] + (p1[2] - p0[2]) * f + 4 * h * f * (1 - f), p0[3] + (p1[3] - p0[3]) * f)
end

-- One-handed acts carry the ball in the right hand; the rest in both.
local ONE_HAND = { layup = true, putback = true, floater = true, hook = true }

local function stepPlayers(td: Today, into: number, eye: Vector3?)
	local list: { BasePart } = {}
	local cfs: { CFrame } = {}
	local clock = clockOf()
	local dt = math.clamp(clock - lastClock, 0, 0.25)
	lastClock = clock
	local sim = td.sim
	local t = into - League.TIP
	local period = Sim.clockAt(sim, t)
	local pn = if period then period.n else 1
	local warm = t < -Sim.INTRO
	local gone = t > sim.length + 2
	-- The ball first (its holder's hands are known once they're posed).
	local bx, by, bz, holder, dribbling, bi = 0, -100, 0, nil :: number?, false, 1
	if not warm and not gone then
		bx, by, bz, holder, dribbling, bi = Sim.ballAt(sim.ball, t, (actors[1] and (actors[1] :: any).ballHint) or 1)
		if actors[1] then
			(actors[1] :: any).ballHint = bi
		end
	end
	ArenaGame._ballState = { holder = holder, dribbling = dribbling, seg = bi }
	-- A ball on its way to somebody's hands: they reach for it as it comes.
	local seg = if not warm and not gone then sim.ball[bi] else nil
	local catcher: number? = nil
	local catchW = 0
	if seg and seg.k == "arc" and seg.t1 and t <= seg.t1 then
		local nx = sim.ball[bi + 1]
		if nx and nx.k == "hold" and nx.a and math.abs(nx.t - seg.t1) < 0.05 then
			catcher = nx.a
			catchW = math.clamp(1 - (seg.t1 - t) / 0.4, 0, 1)
			catchW = catchW * catchW * (3 - 2 * catchW)
		end
	end
	-- The rim and net: a make dropping through, a miss off the iron (as each flight starts).
	if seg and bi ~= hoopSeg then
		hoopSeg = bi
		if seg.k == "arc" and seg.p0 and seg.p1 then
			local p0, p1 = seg.p0, seg.p1
			local side = if p0[3] > 0 then 1 else -1
			local off = math.sqrt(p0[1] ^ 2 + (math.abs(p0[3]) - Sim.RIM_Z) ^ 2)
			if math.abs(p0[2] - Sim.RIM_Y) < 0.45 then
				if off < 0.3 and p1[2] < p0[2] - 2 then
					swish(side, seg.t)
				elseif off < Sim.RIM_R * 1.8 then
					rattle(side, 1)
				end
			end
		end
	end
	if warm and into >= 25 then
		local cyc = into / WARM_SHOT
		local n = math.floor(cyc)
		if (cyc - n) * WARM_SHOT >= Sim.ACTS.shoot.dur * Sim.ACTS.shoot.rel + 1.0 and warmMake ~= n then
			warmMake = n
			swish(if dirOf(1, 1) * Sim.RIM_Z > 0 then 1 else -1, t)
		end
	end
	local hangs: { [number]: boolean } = {}
	local positions: { [number]: Vector3 } = {}
	local hands: { [number]: { Vector3 } } = {}
	-- Where everyone is this frame (the game's tracks, or the warm-ups), then nudged apart where
	-- two paths cross between the tracks' keyframes, then posed.
	local spots: { [number]: { any } } = {}
	for a = 1, 19 do
		local ac = actors[a]
		if not ac then
			continue
		end
		local x, z, act, face, tau = 0, 0, "gone", 0, 0
		if gone then
			act = "gone"
		elseif warm then
			if a > 16 then
				-- The refs talk by the scorer's table.
				x, z, act = -Sim.HALF_W - 2, (a - 18) * 3, "ref"
			elseif into < 25 then
				act = "gone" -- (still in the locker rooms)
			else
				x, z, act, face, tau = warmup(td, a, into)
				-- The last few seconds: off to their bench seats for the intro.
				local toBench = (League.TIP - Sim.INTRO) - into
				if toBench < 5 then
					local tr = sim.tracks[a]
					local q = 1 - math.clamp(toBench / 5, 0, 1)
					x += (tr.x[1] - x) * q
					z += (tr.z[1] - z) * q
					act = "jog"
				end
			end
		else
			local tr = sim.tracks[a]
			local i
			x, z, act, face, tau, i = Motion.at(tr, t, ac.hint, a)
			ac.hint = i
		end
		-- Nobody's drawn faster than a sprint: where the game's track runs ahead of that, they fall
		-- a little behind and catch up (a jump in time still jumps).
		local acx = ac :: any
		local tx, tz = x, z
		if ac.shown and act ~= "gone" and dt > 0 and acx.tx then
			local jumped = math.sqrt((tx - acx.tx) ^ 2 + (tz - acx.tz) ^ 2) > 8
			local dx, dz = x - ac.x, z - ac.z
			local lag = math.sqrt(dx * dx + dz * dz)
			-- (Well behind, a burst to catch up.)
			local vmax = VMAX + math.clamp(lag - 4, 0, 6) * 1.5
			if not jumped and lag > vmax * dt then
				local f = vmax * dt / lag
				x, z = ac.x + dx * f, ac.z + dz * f
			end
		end
		acx.tx, acx.tz = tx, tz
		spots[a] = { x, z, act, face, tau }
	end
	separate(spots, holder)
	-- The time jumps are measured on (the warm-ups run on the day's clock).
	local jt = if warm then into else t
	for a = 1, 19 do
		local ac = actors[a]
		local sp = spots[a]
		if not ac or not sp then
			continue
		end
		local x, z, act, face, tau = sp[1], sp[2], sp[3], sp[4], sp[5]
		local acx = ac :: any
		-- (Never into the courtside seats along the +x sideline: the handshakes line up by them.)
		if math.abs(z) < 34 then
			x = math.min(x, Sim.HALF_W + 4.6)
		end
		-- (Nor through the bench chairs on foot: past them, in front.)
		if act ~= "sit" and math.abs(z) > 4 and math.abs(z) < 17 then
			x = math.max(x, Sim.BENCH_X + 0.6)
		end
		if act == "gone" then
			if ac.shown then
				TownLife.hideFigure(ac.fig, list, cfs)
				ac.shown = false
			end
			acx.vx, acx.vz, acx.jump = 0, 0, nil
			continue
		end
		-- How fast they're going (smoothed over a few frames), which way they face, the stride.
		local dx, dz = x - ac.x, z - ac.z
		local moved = math.sqrt(dx * dx + dz * dz)
		local vx, vz = 0, 0
		if ac.shown and dt > 0 and moved < 8 then
			vx, vz = dx / math.max(dt, 1 / 120), dz / math.max(dt, 1 / 120)
		end
		local sm = if ac.shown then 1 - math.exp(-dt / 0.09) else 1
		acx.vx = (acx.vx or 0) + (vx - (acx.vx or 0)) * sm
		acx.vz = (acx.vz or 0) + (vz - (acx.vz or 0)) * sm
		local speed = math.min(math.sqrt(acx.vx * acx.vx + acx.vz * acx.vz), 30)
		local want = ac.yaw
		if face == 0 then
			if speed > 0.8 then
				want = math.atan2(acx.vx, acx.vz)
			end
		elseif face == -1 then
			local tm = teamOf(a)
			if tm ~= 0 then
				local rz = dirOf(pn, tm) * Sim.RIM_Z
				want = math.atan2(-x, rz - z)
			end
		elseif face == -2 then
			if by > -50 then
				local hx, hz = bx, bz
				if holder and positions[holder] then
					hx, hz = positions[holder].X, positions[holder].Z
				end
				want = math.atan2(hx - x, hz - z)
			end
		elseif face > 0 and face <= 19 then
			local o = actors[face]
			if o then
				want = math.atan2(o.x - x, o.z - z)
			end
		end
		if warm and act == "shoot" then
			local rz = dirOf(1, teamOf(a)) * Sim.RIM_Z
			want = math.atan2(-x, rz - z)
		end
		-- Running flat out, they turn the way they run (nobody sprints sideways); otherwise to
		-- where they look, quicker when standing.
		local runWay = math.atan2(acx.vx, acx.vz)
		if speed > 16 and face ~= 0 and not (act == "guard" or act == "def" or act == "slide") then
			local d = (runWay - want + math.pi) % (2 * math.pi) - math.pi
			want = runWay - d * 0.25
		end
		ac.yaw = if ac.shown then angleTo(ac.yaw, want, dt * (if speed < 2 then 6.5 else 8.5)) else want
		ac.x, ac.z = x, z
		local fy, ry = math.sin(ac.yaw), math.cos(ac.yaw)
		local fwd = acx.vx * fy + acx.vz * ry
		local side = acx.vx * ry - acx.vz * fy
		ac.phase += Motion.cadence(speed, ac.k) * dt
		acx.wait = if speed < 0.6 then (acx.wait or 0) + dt else 0
		-- The dribble's bounce (quicker on the move).
		if a == holder and dribbling then
			acx.dq = ((acx.dq or 0) + dt / (if speed > 3 then 0.44 else 0.54)) % 1
		end
		-- Jumps: one starts with its act and runs its course (up, the top, down, the landing)
		-- whatever the act does next.
		local J = Motion.JUMPS[act]
		local A = Sim.ACTS[act]
		local dur = if A then A.dur else 0.9
		local start = jt - tau
		if J and A and A.up > 0 and (not acx.jump or math.abs(acx.jump.at - start) > 1e-3) then
			acx.jump = { at = start, up = A.up, go = J.go, top = A.rel, kind = act, dur = A.dur }
		elseif act == "hang" and acx.lastAct ~= "hang" then
			acx.jump = nil
		elseif acx.lastAct == "hang" and act ~= "hang" then
			-- Let go of the rim: dropped to the floor.
			acx.jump = { at = jt, up = 1.9, go = -0.5, top = 0, kind = "drop", dur = 0.6 }
		end
		local lift, part, prog = 0, nil :: string?, 0
		if act == "hang" then
			lift, part, prog = 1.9 + (acx.hangFix or 0), "air", 0.5
			hangs[if z > 0 then 1 else -1] = true
		elseif acx.jump then
			local j = acx.jump
			lift, part, prog = Motion.jumpAt(j, jt, j.dur)
			if part == nil then
				acx.jump = nil
			end
		end
		-- A jumping act's arms keep time with its jump; a new act mid-air keeps the legs in the air.
		local jumpAct = if acx.jump and part then acx.jump.kind else act
		local poseAct = if Motion.JUMPS[jumpAct] and act == "idle" and part == "air" then jumpAct else act
		local poseTau = if poseAct ~= act and acx.jump then jt - acx.jump.at else tau
		local pdur = if Sim.ACTS[poseAct] then Sim.ACTS[poseAct].dur else dur
		if warm and act == "shoot" then
			poseTau, pdur = tau, Sim.ACTS.shoot.dur
		end
		local pose = Motion.body(poseAct, poseTau, pdur, fwd, side, ac.phase, a, clock, part, prog, {
			dq = acx.dq,
			catch = if a == catcher then catchW else 0,
			wait = acx.wait,
		})
		-- A dunk goes up at the rim and hangs off it (the game puts the dunker a stride or two out
		-- and to the side; the jump carries them in under it).
		if poseAct == "dunk" or act == "hang" then
			local tm = teamOf(a)
			local rz = (if z > 0 then 1 else -1) * Sim.RIM_Z
			local ox, oz = x - 0, z - rz
			local L = math.max(0.01, math.sqrt(ox * ox + oz * oz))
			local w = if act == "hang" then 1 else math.clamp(poseTau / (pdur * 0.6), 0, 1)
			w = w * w * (3 - 2 * w)
			local reach = 1.15
			if L > reach then
				x += (ox / L * reach - ox) * w
				z += (rz + oz / L * reach - z) * w
			end
			local _ = tm
		end
		local base
		if act == "sit" then
			-- On their bench chair (client/Arena: its seat SEAT_TOP high, its middle 0.6 behind
			-- BENCH_X), facing the court: the hips on the cushion, the thighs sloping down just
			-- enough that the shoes rest on the floor (taller players' legs are longer).
			local K = ac.k
			local hipY = BENCH_SEAT + 0.039 * K -- (the thigh's half thickness, TownLife)
			local drop = hipY - 0.133 * K - FLOOR_Y -- the shoes' height with level thighs
			local tilt = math.asin(math.clamp(drop / (0.115 * K), 0, 0.75))
			pose.legs = { { -math.pi / 2 + tilt, math.pi / 2 - tilt, 0.05 }, { -math.pi / 2 + tilt, math.pi / 2 - tilt, 0.05 } }
			pose.hip = SIT
			pose.lean = 0
			ac.yaw = if ac.shown then angleTo(ac.yaw, math.pi / 2, dt * 9) else math.pi / 2
			base = CFrame.new(Sim.BENCH_X - 0.75, hipY - SIT * K, z)
		else
			base = CFrame.new(x, floorAt(x, z) + lift, z)
		end
		-- Smoothly from what it was doing: a new act's pose blends in; a jump in where its body is
		-- (onto a chair, a nudge) glides over rather than snapping.
		if acx.lastAct ~= act then
			acx.from = acx.shownPose
			acx.bt = 0
			acx.lastAct = act
		end
		if acx.from and ac.shown then
			acx.bt += dt / BLEND
			if acx.bt >= 1 then
				acx.from = nil
			else
				local w = acx.bt * acx.bt * (3 - 2 * acx.bt)
				pose = Motion.blend(acx.from, pose, w)
			end
		end
		acx.shownPose = pose
		local at = base.Position
		if acx.lastAt and ac.shown then
			-- (The target's own jump this frame, past what its running and jumping explain.)
			local jump = (at - acx.lastAt).Magnitude
			local step = speed * dt + 0.35 + math.abs(lift - (acx.lastLift or 0))
			if jump > step and jump < 6 then
				acx.off = acx.shownAt - at
			end
		else
			acx.off = nil
		end
		if acx.off then
			acx.off *= math.exp(-dt / 0.07)
			if acx.off.Magnitude < 0.01 then
				acx.off = nil
			end
		end
		local shownAt = at + (acx.off or Vector3.zero)
		acx.shownAt = shownAt
		acx.lastAt = at
		acx.lastLift = lift
		base = PLACE * CFrame.new(shownAt) * CFrame.Angles(0, ac.yaw, 0)
		local bones = Motion.pose(ac.fig, base, pose, eye, list, cfs)
		if act == "hang" then
			-- Hands on the rim, wherever they hang (taller players' arms are longer): next frame
			-- hangs them that much higher or lower.
			local hy = (PLACE:PointToObjectSpace(Motion.hand(ac.fig, bones, 2))).Y
			local fix = (acx.hangFix or 0) + ((CT + Sim.RIM_Y + 0.05) - hy) * (1 - math.exp(-dt / 0.05))
			acx.hangFix = math.clamp(fix, -1.5, 1.5)
		else
			acx.hangFix = 0
		end
		ac.shown = true
		positions[a] = Vector3.new(x, lift, z)
		hands[a] = { Motion.hand(ac.fig, bones, 1), Motion.hand(ac.fig, bones, 2) }
		;(ac :: any).act = act
		;(ac :: any).poseAct = poseAct
	end
	-- Where a holder carries the ball (world): in both hands in front of the chest, or palmed in
	-- the right hand.
	local function carried(a: number): Vector3?
		local h = hands[a]
		local ac = actors[a]
		if not h or not ac then
			return nil
		end
		local fwd = (PLACE.Rotation * CFrame.new(math.sin(ac.yaw), 0, math.cos(ac.yaw))).Position
		if ONE_HAND[(ac :: any).poseAct or ""] then
			return h[2] + fwd * Sim.BALL * 0.35 + Vector3.new(0, Sim.BALL * 0.3, 0)
		end
		return (h[1] + h[2]) / 2 + fwd * Sim.BALL * 0.5
	end
	-- The ball.
	local b = ball
	if b then
		local cf = HIDDEN
		local spin = 0
		local axis = Vector3.xAxis
		if warm then
			-- Each team's shoot-around ball (only the home team's: one ball in the air at a time
			-- reads best; the away team's shooter mimes).
			if into >= 25 and (League.TIP - Sim.INTRO) - into > 5 then
				local wx, wy, wz = warmBall(1, into)
				cf = PLACE * CFrame.new(wx, CT + wy, wz)
				spin = 10
			end
		elseif holder and hands[holder] then
			local h = hands[holder]
			local ac = actors[holder]
			if dribbling then
				-- Pushed down from the right hand to a spot on the floor beside (ahead of, on the
				-- move) the foot, and back up into the palm.
				local r = h[2]
				local fl = (PLACE * CFrame.new(0, CT + Sim.BALL / 2, 0)).Position.Y
				local dq = (ac :: any).dq or 0
				local q = math.abs(2 * dq - 1) -- (1 in the hand, 0 on the floor)
				q = q ^ 0.75
				local acx = ac :: any
				local lead = (PLACE.Rotation * CFrame.new(acx.vx or 0, 0, acx.vz or 0)).Position * 0.1
				local top = r - Vector3.new(0, Sim.BALL * 0.55, 0)
				local floorP = Vector3.new(top.X + lead.X, fl, top.Z + lead.Z)
				cf = CFrame.new(floorP:Lerp(top, q))
				spin = 6
				local fwd = (PLACE.Rotation * CFrame.new(math.sin(ac.yaw), 0, math.cos(ac.yaw))).Position
				axis = fwd:Cross(Vector3.yAxis)
			else
				cf = CFrame.new(carried(holder) :: Vector3)
			end
		elseif seg and seg.k == "arc" and seg.p0 and seg.p1 then
			local t1 = seg.t1 or seg.t
			local f = if t1 > seg.t then math.clamp((t - seg.t) / (t1 - seg.t), 0, 1) else 1
			local p = flightAt(seg, f)
			local world = (PLACE * CFrame.new(p.X, CT + p.Y, p.Z)).Position
			-- Out of whoever's hands let it go (the game starts it at the body's middle), and into
			-- the catcher's: the gap shrinks away along the flight.
			if ballSeg ~= bi then
				ballSeg = bi
				ballStart = if ballShown and (ballShown - world).Magnitude < 12 then ballShown - world else Vector3.zero
			end
			local endOff = Vector3.zero
			if catcher then
				local c = carried(catcher)
				local p1 = seg.p1
				if c then
					endOff = c - (PLACE * CFrame.new(p1[1], CT + p1[2], p1[3])).Position
					if endOff.Magnitude > 12 then
						endOff = Vector3.zero
					end
				end
			end
			cf = CFrame.new(world + ballStart * (1 - f) ^ 2 + endOff * f * f)
			-- Backspin off a shot (a spin either way on a pass), rolling on the floor.
			local d = (PLACE.Rotation * CFrame.new(seg.p1[1] - seg.p0[1], 0, seg.p1[3] - seg.p0[3])).Position
			if d.Magnitude > 0.1 then
				axis = d.Unit:Cross(Vector3.yAxis)
			end
			spin = if t > t1 then 0 else -13
		elseif by > -50 then
			cf = PLACE * CFrame.new(bx, CT + by, bz)
		end
		if cf ~= HIDDEN then
			-- Anything else that moves it all at once (a steal out of the hands, a pick-up) glides
			-- over a few frames rather than jumping.
			local at = cf.Position
			local src = `{holder}:{dribbling}`
			if ballShown and src ~= ballSrc and not (seg and seg.k == "arc") then
				local jump = (at - ballShown).Magnitude
				if jump < 12 and jump > 0.3 then
					ballOff = ballShown - at
				end
			end
			ballOff *= math.exp(-dt / 0.06)
			ballSrc = src
			ballShown = at + ballOff
			ballRot = CFrame.fromAxisAngle(axis, spin * dt) * ballRot
			cf = CFrame.new(ballShown :: Vector3) * ballRot
		else
			ballShown = nil
		end
		table.insert(list, b)
		table.insert(cfs, cf)
		-- The black seams: two thin discs through it, crossed.
		for k, s in seams do
			table.insert(list, s)
			table.insert(cfs, if cf == HIDDEN then HIDDEN else cf * (if k == 1 then CFrame.identity else CFrame.Angles(0, math.pi / 2, 0)))
		end
	end
	for side, h in hoops do
		if hangs[side] and not h.hang then
			h.vel += 1.2 -- (the slam)
		end
		h.hang = hangs[side] == true
	end
	stepHoops(t, dt, list, cfs)
	if #list > 0 then
		workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	ArenaGame._hands = hands
end

-- ---- What the screens show ---------------------------------------------------------------------

type Board = { part: BasePart, kind: string, labels: { [string]: TextLabel }, frames: { [string]: Frame }, last: { [string]: string } }
local boards: { Board } = {}

local function label(parent: Instance, name: string, pos: UDim2, size: UDim2, font: Font?, color: Color3?, align: Enum.TextXAlignment?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Text = ""
	l.TextScaled = true
	l.FontFace = font or FONT
	l.TextColor3 = color or WHITE
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	SignText.mark(l)
	l.Parent = parent
	return l
end
local function frame(parent: Instance, name: string, pos: UDim2, size: UDim2, color: Color3, round: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Position = pos
	f.Size = size
	f.Parent = parent
	if round then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(round, 0)
		c.Parent = f
	end
	return f
end

-- A screen's face: home on the left, away on the right, the clock between, a line of news under.
local function makeBoard(p: BasePart, kind: string, face: Enum.NormalId)
	local g = Instance.new("SurfaceGui")
	g.Name = "Board"
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = if kind == "clock" then 40 elseif kind == "marquee" then 18 else 24
	g.LightInfluence = 0
	g.Brightness = 1.6
	g.MaxDistance = if kind == "marquee" then 700 else 260
	g.ClipsDescendants = true
	local root = frame(g, "Root", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), DARK)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.fromHex("#14213d"), Color3.fromHex("#05070a"))
	grad.Parent = root
	local L: { [string]: TextLabel } = {}
	local F: { [string]: Frame } = {}
	if kind == "clock" then
		-- The shot clock: the shot clock's seconds big in red, the game clock under it.
		L.shot = label(root, "Shot", UDim2.fromScale(0.05, 0.02), UDim2.fromScale(0.9, 0.62), FONT, Color3.fromHex("#ff3b30"))
		L.game = label(root, "Game", UDim2.fromScale(0.05, 0.64), UDim2.fromScale(0.9, 0.34), FONT, Color3.fromHex("#ffd23f"))
	else
		local tall = kind == "marquee"
		-- Header: the day's label (GAME 5 OF 14), or TONIGHT / FINAL.
		L.head = label(root, "Head", UDim2.fromScale(0.04, if tall then 0.03 else 0.03), UDim2.fromScale(0.92, if tall then 0.11 else 0.13), FONT, ORANGE)
		-- Team chips with names, scores under them.
		for i, side in { "home", "away" } do
			local x = if i == 1 then 0.04 else 0.56
			F[side] = frame(root, side, UDim2.fromScale(x, if tall then 0.17 else 0.19), UDim2.fromScale(0.4, if tall then 0.12 else 0.16), NAVY, 0.25)
			local edge = Instance.new("UIStroke")
			edge.Thickness = 2
			edge.Color = WHITE
			edge.Transparency = 0.35
			edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			edge.Parent = F[side]
			L[side .. "Name"] = label(F[side], "Name", UDim2.fromScale(0.05, 0.1), UDim2.fromScale(0.9, 0.8), FONT, WHITE)
			L[side .. "Score"] = label(root, side .. "Score", UDim2.fromScale(x, if tall then 0.3 else 0.36), UDim2.fromScale(0.4, if tall then 0.3 else 0.36), FONT, WHITE)
			local st = Instance.new("UIStroke")
			st.Thickness = 2
			st.Color = Color3.fromHex("#000000")
			st.Parent = L[side .. "Score"]
		end
		L.clock = label(root, "Clock", UDim2.fromScale(0.36, if tall then 0.6 else 0.36), UDim2.fromScale(0.28, if tall then 0.1 else 0.16), FONT, Color3.fromHex("#ffd23f"))
		L.period = label(root, "Period", UDim2.fromScale(0.36, if tall then 0.7 else 0.53), UDim2.fromScale(0.28, if tall then 0.06 else 0.1), BODY, WHITE)
		-- The news line.
		F.news = frame(root, "NewsBar", UDim2.fromScale(0, if tall then 0.8 else 0.75), UDim2.fromScale(1, if tall then 0.2 else 0.25), ORANGE)
		L.news = label(F.news, "News", UDim2.fromScale(0.04, 0.12), UDim2.fromScale(0.92, 0.76), FONT, WHITE)
		local st = Instance.new("UIStroke")
		st.Thickness = 1.5
		st.Color = Color3.fromHex("#7a3d00")
		st.Parent = L.news
	end
	g.Parent = p
	table.insert(boards, { part = p, kind = kind, labels = L, frames = F, last = {} })
end

local function setText(b: Board, key: string, text: string)
	if b.last[key] ~= text then
		b.last[key] = text
		local l = b.labels[key]
		if l then
			l.Text = text
		end
	end
end

local function watch(m: Instance)
	watchHoops(m)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local face = d:GetAttribute("Face")
			local n = d.Name
			if string.sub(n, 1, 6) == "Screen" and face then
				makeBoard(d, "jumbo", (Enum.NormalId :: any)[face])
			elseif (n == "ConcourseTV" or n == "BarTV") and face then
				makeBoard(d, "tv", (Enum.NormalId :: any)[face])
			elseif n == "Marquee" then
				makeBoard(d, "marquee", Enum.NormalId.Right)
				makeBoard(d, "marquee", Enum.NormalId.Left)
			elseif n == "ShotClockN" then
				makeBoard(d, "clock", Enum.NormalId.Front)
			elseif n == "ShotClockS" then
				makeBoard(d, "clock", Enum.NormalId.Back)
			end
		end
	end
end

local function mmss(s: number): string
	s = math.max(0, math.ceil(s))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- What every screen should say at `into` seconds into the day.
type Show = { head: string, home: string, away: string, homeFull: string, awayFull: string, hs: string, as: string, clock: string, period: string, news: string, shot: string, homeColour: Color3, awayColour: Color3 }
-- The league table the server keeps (workspace HoopsTable): "1 VEL 5-2   2 PIN 4-3   3 HBR 3-2" (top three).
local function tableLine(): string?
	local raw = workspace:GetAttribute("HoopsTable")
	if type(raw) ~= "string" then
		return nil
	end
	local ok, t = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or type(t) ~= "table" or type(t.rows) ~= "table" or (t.played or 0) < 1 then
		return nil
	end
	local bits = {}
	for i, r in t.rows do
		local team = League.TEAMS[r[1]]
		if i > 3 or not team then
			break
		end
		table.insert(bits, `{i} {team.abbr} {r[2]}-{r[3]}`)
	end
	return if #bits > 0 then table.concat(bits, "    ") else nil
end

-- Every other 6 s outside the game, the news line shows the table instead.
local function orTable(line: string, into: number): string
	if math.floor(into / 6) % 2 == 1 then
		return tableLine() or line
	end
	return line
end

local function show(td: Today, into: number): Show
	local sim = td.sim
	local t = into - League.TIP
	local hc, ac = Color3.fromHex(td.home.colour), Color3.fromHex(td.away.colour)
	local out: Show = { head = League.label(td.g), home = td.home.abbr, away = td.away.abbr, homeFull = string.upper(td.home.name), awayFull = string.upper(td.away.name), hs = "0", as = "0", clock = "", period = "", news = "", shot = "", homeColour = hc, awayColour = ac }
	if t < -Sim.INTRO then
		out.head = "TONIGHT " .. League.label(td.g)
		out.clock = mmss(-t)
		out.period = "TIP-OFF"
		out.news = orTable(`{string.upper(td.home.name)} VS {string.upper(td.away.name)}`, into)
		out.hs, out.as = "", ""
		return out
	end
	local score, last = Sim.scoreAt(sim, t)
	out.hs, out.as = tostring(score[1]), tostring(score[2])
	if t < 0 then
		out.clock = mmss(-t)
		out.period = "TIP-OFF"
		-- The starters, as they're called.
		local called = nil
		for _, c in td.intros do
			if c.t <= t then
				called = c
			end
		end
		if called then
			local pl = playerOf(td, called.a)
			local team = if called.a <= 8 then td.home else td.away
			out.news = `#{pl.num} {string.upper(pl.short)} {string.upper(team.name)}`
		else
			out.news = "STARTING LINEUPS"
		end
		return out
	end
	local p, left, brk = Sim.clockAt(sim, t)
	local final = t > sim.length - Sim.OUTRO or (last ~= nil and last.kind == "final")
	if final then
		out.head = "FINAL"
		out.clock = ""
		out.period = ""
		local winner = if score[1] > score[2] then td.home else td.away
		local nextTip = League.DAY - into + League.TIP
		out.news = orTable(`{string.upper(winner.name)} WIN    NEXT GAME {mmss(nextTip)}`, into)
		return out
	end
	if p then
		out.period = if brk then (if p.n == 2 then "HALFTIME" else `END {p.name}`) else p.name
		out.clock = mmss(left)
	end
	-- The news: the last thing that happened (for a few seconds), else the leaders.
	if last and t - last.t < 6 and last.kind ~= "period" then
		local pl = if last.a > 0 then playerOf(td, last.a) else nil
		local who = if pl then string.upper(pl.short) else ""
		if last.kind == "score" then
			local what = string.upper(last.text)
			out.news = if who ~= "" then `{who} {what}` else what
		elseif last.kind == "block" or last.kind == "steal" then
			out.news = `{string.upper(last.kind)}! {who}`
		elseif last.kind == "tip" then
			out.news = "TIP-OFF!"
		else
			out.news = if who ~= "" then `{who} {string.upper(last.text)}` else string.upper(last.text)
		end
	else
		-- Leading scorers so far.
		local pts: { [number]: number } = {}
		for _, e in sim.events do
			if e.t > t then
				break
			end
			if e.kind == "score" and e.a > 0 then
				pts[e.a] = (pts[e.a] or 0) + e.pts
			end
		end
		local best, bestA = 0, 0
		local best2, bestB = 0, 0
		for a, n in pts do
			if a <= 8 and n > best then
				best, bestA = n, a
			elseif a > 8 and a <= 16 and n > best2 then
				best2, bestB = n, a
			end
		end
		if bestA > 0 and (math.floor(t / 8) % 2 == 0 or bestB == 0) then
			out.news = `{string.upper(playerOf(td, bestA).short)} {best} PTS`
		elseif bestB > 0 then
			out.news = `{string.upper(playerOf(td, bestB).short)} {best2} PTS`
		else
			out.news = `{string.upper(td.home.name)} VS {string.upper(td.away.name)}`
		end
	end
	-- The shot clock: 24 from the last change of hands (a basket, a steal, the tip, a period).
	if p and not brk then
		local from = p.start
		for _, e in sim.events do
			if e.t > t then
				break
			end
			if e.t >= p.start and (e.kind == "score" or e.kind == "steal" or e.kind == "tip" or e.kind == "block" or e.kind == "miss") then
				from = e.t
			end
		end
		out.shot = tostring(math.clamp(math.ceil(24 - (t - from)), 0, 24))
		if left < 24 and tonumber(out.shot) :: number > left then
			out.shot = ""
		end
	end
	return out
end

local function paint(s: Show)
	for _, b in boards do
		if not b.part.Parent then
			continue
		end
		if b.kind == "clock" then
			setText(b, "shot", s.shot)
			setText(b, "game", s.clock)
		else
			setText(b, "head", s.head)
			setText(b, "homeName", if b.kind == "marquee" then s.homeFull else s.home)
			setText(b, "awayName", if b.kind == "marquee" then s.awayFull else s.away)
			setText(b, "homeScore", s.hs)
			setText(b, "awayScore", s.as)
			setText(b, "clock", s.clock)
			setText(b, "period", s.period)
			setText(b, "news", s.news)
			if b.frames.home then
				b.frames.home.BackgroundColor3 = s.homeColour
				b.frames.away.BackgroundColor3 = s.awayColour
			end
		end
	end
	-- (Screens whose part has gone with its tier.)
	for i = #boards, 1, -1 do
		if not boards[i].part.Parent then
			table.remove(boards, i)
		end
	end
end
ArenaGame._show = show
ArenaGame._boards = boards
ArenaGame._paint = paint
-- (For tools/emulate/arena.luau's FILM: who's where, each frame.)
ArenaGame._actors = function(): { [number]: any }
	return actors
end
ArenaGame._ball = function(): BasePart?
	return ball
end

-- ---- The crowd and its sound --------------------------------------------------------------------

local function crowd(td: Today, into: number)
	local sim = td.sim
	local t = into - League.TIP
	-- Every new basket or big play since last time: that side's fans on their feet.
	local events = sim.events
	local seen = td.seen
	while seen < #events and events[seen + 1].t <= t do
		seen += 1
		local e = events[seen]
		if t - e.t < 4 then
			if e.kind == "score" then
				Arena.cheer(e.team == 1, if e.pts >= 3 or string.find(e.text, "Dunk") then 4.5 else 3)
				ArenaGame.onCheer(e.team == 1, e.pts)
			elseif e.kind == "block" or e.kind == "steal" then
				Arena.cheer(e.team == 1, 2.5)
			elseif e.kind == "final" then
				Arena.cheer(e.team == 1, 12)
				ArenaGame.onCheer(e.team == 1, 3)
			end
		end
	end
	td.seen = seen
	local _, _, brk = Sim.clockAt(sim, t)
	local live = t > 0 and t < sim.length - Sim.OUTRO
	Arena.setWave(live and brk)
	-- Louder as the game goes on and the closer it is.
	local score = Sim.scoreAt(sim, t)
	local close = 1 - math.clamp(math.abs(score[1] - score[2]) / 20, 0, 1)
	local late = math.clamp(t / sim.length, 0, 1)
	Arena.setHype(if live then 0.3 + 0.35 * close * late + 0.15 * late else 0.25)
end

-- Sounds: the crowd's bed while you're inside, a cheer for a basket (client/PlaceSounds).
local Sounds: any = nil
function ArenaGame.onCheer(home: boolean, pts: number)
	if Sounds and Sounds.call then
		local inside = false
		local cam = workspace.CurrentCamera
		if cam then
			inside = A.inside(cam.CFrame.Position.X, cam.CFrame.Position.Y, cam.CFrame.Position.Z)
		end
		if inside then
			pcall(Sounds.call, "cheer", (PLACE * CFrame.new(0, 12, 0)).Position, if home then 0.9 else 0.5)
		end
	end
	local _ = pts
end

-- ---- The score card at the top of the screen -----------------------------------------------------

local Card: any = nil

-- ---- Running it ---------------------------------------------------------------------------------

local lastPaint = -1
local lastCrowd = -1
-- For the emulator and the live game alike: one step at server time `at`, the camera at `eye`.
function ArenaGame.attach(): (at: number, eye: Vector3) -> ()
	Arena.onBuilt(watch)
	return function(at: number, eye: Vector3)
		local day = League.dayOf(at)
		if not today or today.day ~= day then
			today = load(day)
			if folder then
				build(today :: Today)
			end
		end
		local td = today :: Today
		local into = League.into(at)
		local ex, ez = A.toLocal(eye.X, eye.Z)
		local d = math.sqrt(ex * ex + ez * ez)
		local near = d < SHOW and math.abs(eye.Y - A.FLOOR) < 120
		if near and not folder then
			build(td)
		elseif folder and (d > SHOW_KEEP or math.abs(eye.Y - A.FLOOR) > 140) then
			unbuild()
		end
		if folder then
			stepPlayers(td, into, eye)
			-- (The crowd's reactions don't need every frame.)
			local c = os.clock()
			if c - lastCrowd > 1 / 30 then
				lastCrowd = c
				crowd(td, into)
			end
		end
		local c = os.clock()
		if #boards > 0 and c - lastPaint > 0.25 then
			lastPaint = c
			paint(show(td, into))
		end
		if Card then
			Card.update(td, into, eye)
		end
	end
end

function ArenaGame.start()
	local ok, ps = pcall(function()
		return require(script.Parent:WaitForChild("PlaceSounds", 5) :: any) :: any
	end)
	if ok and ps and ps.place then
		Sounds = ps
		-- The crowd while you're inside (louder down by the court).
		ps.place("arena", function(p: Vector3): number
			if not A.inside(p.X, p.Y, p.Z) then
				return 0
			end
			local x, z = A.toLocal(p.X, p.Z)
			return if A.depth(x, z) < A.CONCOURSE_D then 1 else 0.55
		end, "raceCrowd", {})
	end
	local okCard, c = pcall(function()
		return require(script.Parent:WaitForChild("ArenaCard", 5) :: any) :: any
	end)
	if okCard then
		Card = c
	end
	task.spawn(function()
		local step = ArenaGame.attach()
		local acc = 0
		local low = Detail.low()
		RunService.Heartbeat:Connect(function(dt: number)
			acc += dt
			-- (Every frame on a computer, so the strides and the ball are smooth; phones every
			-- other one or so.)
			if acc < (if low then 1 / 30 else 1 / 90) then
				return
			end
			acc = 0
			local cam = workspace.CurrentCamera
			if cam then
				step(now(), cam.CFrame.Position)
			end
		end)
	end)
	local _ = Players
end

ArenaGame._load = load
return ArenaGame
