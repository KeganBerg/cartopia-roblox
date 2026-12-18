--!strict
-- The Town League's game of the day in Meridian Arena (shared/HoopsLeague, shared/HoopsSim),
-- played out on the court client/Arena draws:
--   - the players and the refs: townspeople figures (client/TownLife) in their team's kit (the
--     numbers on their backs), sized to their heights, posed from what the game says each is doing
--     (running, dribbling, a defensive stance, a jump shot, a layup, a dunk and hanging on the rim,
--     boxing out, a block, the huddle, the bench) and the ball in their hands, bounced, or in the
--     air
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
local A = require(Shared:WaitForChild("Arena")) :: any
local Sim = require(Shared:WaitForChild("HoopsSim")) :: any
local League = require(Shared:WaitForChild("HoopsLeague")) :: any
local Arena = require(script.Parent:WaitForChild("Arena")) :: any
local TownLife = require(script.Parent:WaitForChild("TownLife")) :: any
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
local LEG = TownLife.LEG :: number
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
	l.Parent = g
	g.Parent = p
	table.insert(fig.bits, { part = p, bone = 2, off = CFrame.new(0, 0.2 * K, (if back then -0.09 else 0.09) * K), near = true })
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
		rider(fig, bone, Vector3.new(0.04, 0.066, 0.066), CFrame.new(0, -0.072, 0), socks, true)
	end
	for _, bone in { 4, 5 } do
		for _, e in { -1, 1 } do
			rider(fig, bone, Vector3.new(0.008, 0.08, 0.03), CFrame.new(e * 0.034, -0.06, 0), trim, false)
		end
	end
	if h01(a, 13) < 0.45 then
		local band = if h01(a, 17) < 0.5 then white else trim
		for _, bone in { 8, 9 } do
			rider(fig, bone, Vector3.new(0.03, 0.044, 0.044), CFrame.new(0, -0.168, 0), band, true)
		end
	end
	if hair ~= "curly" and h01(a, 19) < 0.3 then
		rider(fig, 3, Vector3.new(0.024, 0.154, 0.154), CFrame.new(0, 0.038, 0), if h01(a, 23) < 0.5 then white else trim, true)
	end
end

local HAIRDOS = { "buzz", "short", "curly", "buzz", "short" }
local function makeActor(td: Today, a: number, parent: Instance): Actor
	local t = teamOf(a)
	local pl = playerOf(td, a)
	local p = TownLife.person(`hoops{a}`, "", { 0, 0 })
	p.type = "walker"
	local look, c = p.look, p.colors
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
end

local function unbuild()
	if folder then
		folder:Destroy()
		folder = nil
	end
	actors = {}
	ball = nil
end

-- ---- Poses -------------------------------------------------------------------------------------

local function arm(roll: number, pitch: number): CFrame
	return CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, roll)
end
local function legsStill(): { { number } }
	return { { 0, 0 }, { 0, 0 } }
end

-- How an actor stands for `act`, `tau` seconds into it, moving at `speed` (studs/s), its stride at
-- `phase`; and how high off the floor (studs) it is.
local CROUCH = { guard = true, def = true, slide = true, box = true, post = true, scoop = true, screen = true, tipset = true, ftset = true }
local function poseOf(act: string, tau: number, speed: number, phase: number, k: number, clock: number): (any, number)
	local legs = legsStill()
	local arms = { arm(-0.1, 0.05), arm(0.1, 0.05) }
	local hip, lean, twist, nod, look = LEG, 0, 0, 0, 0
	local lift = 0
	-- Feet first: running, jogging, walking (the stride from the speed), else standing.
	local amp = math.clamp(speed / 9, 0, 1)
	if amp > 0.05 then
		local sw = math.sin(phase) * (0.25 + 0.75 * amp)
		for i, s in { -1, 1 } do
			legs[i] = { sw * s, math.max(0, math.cos(phase) * s) * (0.4 + 0.9 * amp) }
		end
		arms = { arm(-0.12, sw * 0.9), arm(0.12, -sw * 0.9) }
		lean = 0.04 + 0.14 * amp
		hip = LEG + math.abs(math.cos(phase)) * 0.02 * amp
	end
	local stride = { { legs[1][1], legs[1][2] }, { legs[2][1], legs[2][2] } }
	local J = Sim.ACTS[act]
	if J and J.up > 0 and tau < J.dur then
		local f = tau / J.dur
		lift = J.up * math.sin(math.pi * f)
		-- Knees tucked a little in the air.
		legs = { { -0.25, 0.5 }, { -0.1, 0.35 } }
	end
	if act == "dribble" then
		-- Low, the ball hand pumping with the bounce, the other arm out to shield it.
		local b = math.abs(math.sin(clock * math.pi / 0.42))
		arms[2] = arm(0.2, -0.55 - 0.35 * b)
		arms[1] = arm(-0.55, -0.6)
		lean += 0.12
		hip -= 0.01
	elseif act == "guard" or act == "def" or act == "slide" or act == "box" then
		-- The defensive stance: knees bent, low, arms wide and active.
		hip = LEG - 0.03
		for i, s in { -1, 1 } do
			legs[i] = { -0.45, 0.85 }
			if act == "slide" and amp > 0.05 then
				legs[i] = { -0.45 + math.sin(phase + i) * 0.2, 0.85 }
			end
		end
		lean = 0.3
		local wave = math.sin(clock * 3 + k) * 0.25
		arms = if act == "box" then { arm(-1.1, -0.3), arm(1.1, -0.3) } else { arm(-0.95 - wave, -0.5), arm(0.95 + wave, -0.9 + wave) }
	elseif act == "pass" then
		arms = { arm(0.25, -1.45), arm(-0.25, -1.45) }
	elseif act == "inbound" then
		arms = { arm(0.2, -2.75), arm(-0.2, -2.75) }
	elseif act == "screen" then
		arms = { arm(0.75, -1.25), arm(-0.75, -1.25) }
		legs = { { 0, 0 }, { 0, 0 } }
		hip = LEG - 0.01
	elseif act == "post" then
		hip = LEG - 0.025
		legs = { { -0.35, 0.65 }, { -0.35, 0.65 } }
		arms = { arm(-0.9, -0.5), arm(0.4, -0.7) }
		lean = 0.2
	elseif act == "scoop" then
		lean = 0.7
		arms = { arm(0.2, -1.1), arm(-0.2, -1.1) }
		legs = { { -0.4, 0.7 }, { -0.4, 0.7 } }
		hip = LEG - 0.03
	elseif act == "rebound" or act == "block" or act == "tip" or act == "putback" then
		arms = { arm(-0.25, -2.95), arm(0.25, -2.95) }
	elseif act == "contest" then
		arms = { arm(-0.15, -2.6), arm(0.4, -3.0) }
	elseif act == "tipset" or act == "ftset" then
		-- Crouched, hands on knees, ready.
		hip = LEG - 0.03
		legs = { { -0.5, 0.9 }, { -0.5, 0.9 } }
		lean = 0.45
		arms = { arm(0.15, -0.6), arm(-0.15, -0.6) }
	elseif act == "toss" then
		arms = { arm(-0.1, 0.05), arm(0.1, -2.7) }
	elseif act == "shoot" or act == "three" or act == "floater" or act == "hook" or act == "heave" or act == "ft" then
		local rel = if J then J.rel else 0.5
		local dur = if J then J.dur else 0.9
		local f = tau / dur
		if act == "ft" then
			-- A dip, then up and the follow-through.
			local dip = math.max(0, math.sin(math.pi * math.clamp(f / rel, 0, 1)))
			hip = LEG - 0.03 * dip
			legs = { { -0.3 * dip, 0.6 * dip }, { -0.3 * dip, 0.6 * dip } }
		end
		if act == "hook" then
			arms = if f < rel then { arm(-0.6, -1.4), arm(1.6, -1.8) } else { arm(-0.6, -1.2), arm(2.7, -0.4) }
		elseif f < rel then
			-- The ball up by the forehead in both hands.
			arms = { arm(0.35, -2.55), arm(-0.15, -2.7) }
		else
			-- The follow-through: the shooting arm up, wrist dropped (held a moment).
			arms = { arm(0.1, -2.2), arm(0.05, -2.95) }
		end
	elseif act == "layup" then
		local f = tau / (if J then J.dur else 0.85)
		legs = { { -1.0, 1.4 }, { 0.15, 0.2 } } -- one knee up
		arms = { arm(-0.3, -1.2), arm(0.05, if f < 0.55 then -2.6 else -3.0) }
	elseif act == "dunk" then
		local f = tau / (if J then J.dur else 0.75)
		arms = if f < 0.6 then { arm(-0.1, -2.9), arm(0.1, -3.0) } else { arm(-0.2, -2.2), arm(0.2, -2.3) }
		legs = { { -0.6, 1.1 }, { -0.3, 0.8 } }
	elseif act == "hang" then
		-- Hanging on the rim a moment after a dunk.
		lift = 1.9
		arms = { arm(-0.1, -3.05), arm(0.1, -3.05) }
		legs = { { -0.3, 0.8 }, { -0.1, 0.6 } }
	elseif act == "celebrate" then
		local pump = math.sin(clock * 8 + k) * 0.25
		arms = { arm(-2.6 - pump, -0.2), arm(2.6 + pump, -0.2) }
		nod = -0.2
	elseif act == "hi5" then
		arms = { arm(-0.1, 0.05), arm(0.2, -2.2) }
	elseif act == "huddle" then
		lean = 0.35
		arms = { arm(-1.1, -0.9), arm(1.1, -0.9) }
		nod = 0.25
	elseif act == "clap" then
		local c = 0.32 + math.sin(clock * 9 + k) * 0.14
		arms = { arm(c, -1.15), arm(-c, -1.15) }
	elseif act == "sit" then
		hip = SIT
		legs = { { -math.pi / 2, math.pi / 2 }, { -math.pi / 2, math.pi / 2 } }
		arms = { arm(0.15, -0.75), arm(-0.15, -0.75) }
		look = math.sin(clock * 0.3 + k) * 0.3
	elseif act == "ref" then
		-- A ref's hands behind the back now and then.
		if speed < 0.5 then
			arms = { arm(0.25, 0.35), arm(-0.25, 0.35) }
		end
	end
	-- Crouched moves (a defender's stance, boxing out, a screen) on the move: the legs still stride,
	-- bent, so nobody glides across the floor on frozen knees.
	if amp > 0.08 and lift == 0 and CROUCH[act] then
		local c = 1 - 0.6 * amp
		for i = 1, 2 do
			legs[i] = { stride[i][1] + legs[i][1] * c, stride[i][2] + legs[i][2] * c }
		end
	end
	return { hip = hip, lean = lean, twist = twist, nod = nod, look = look, legs = legs, arms = arms }, lift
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
local GAP = 1.6
local TIGHT = { guard = true, block = true, contest = true, rebound = true, tip = true }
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
				local gap = if TIGHT[p[3]] or TIGHT[q[3]] then 1.2 else GAP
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

-- A pose part way from `a` to `b` (w 0..1): when an actor changes what it's doing, its arms and
-- legs swing over to the new pose rather than snapping.
local function blendPose(a: any, b: any, w: number): any
	local function n(k: string): number
		return a[k] + (b[k] - a[k]) * w
	end
	local legs = {}
	for i = 1, 2 do
		legs[i] = { a.legs[i][1] + (b.legs[i][1] - a.legs[i][1]) * w, a.legs[i][2] + (b.legs[i][2] - a.legs[i][2]) * w }
	end
	return {
		hip = n("hip"),
		lean = n("lean"),
		twist = n("twist"),
		nod = n("nod"),
		look = n("look"),
		legs = legs,
		arms = { a.arms[1]:Lerp(b.arms[1], w), a.arms[2]:Lerp(b.arms[2], w) },
	}
end
local BLEND = 0.18 -- seconds to swing from one pose to the next
local VMAX = 26 -- studs/s: the fastest anyone's drawn running (a sprint, 9 m/s)

-- Where the ball was drawn last frame, and how far that's off where the game has it now.
local ballLast: Vector3? = nil
local ballShown: Vector3? = nil
local ballOff = Vector3.zero
local ballSrc = ""

-- (The emulator steps its own clock: ArenaGame._clock.)
local clockOf = os.clock
function ArenaGame._clock(fn: () -> number)
	clockOf = fn
end
local lastClock = os.clock()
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
			local f, i
			x, z, act, f, face, i = Sim.at(tr, t, ac.hint)
			ac.hint = i
			tau = t - (tr.t[i] or t)
			local _ = f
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
	for a = 1, 19 do
		local ac = actors[a]
		local sp = spots[a]
		if not ac or not sp then
			continue
		end
		local x, z, act, face, tau = sp[1], sp[2], sp[3], sp[4], sp[5]
		if act == "gone" then
			if ac.shown then
				TownLife.hideFigure(ac.fig, list, cfs)
				ac.shown = false
			end
			continue
		end
		-- How fast they're going, the stride's phase, which way they face.
		local dx, dz = x - ac.x, z - ac.z
		local moved = math.sqrt(dx * dx + dz * dz)

		local speed = if ac.shown and dt > 0 then math.min(moved / math.max(dt, 1 / 60), 32) else 0
		if moved > 8 then
			speed = 0 -- (a jump in time: no sprint pose)
		end
		-- (Half a stride a step, the steps longer the faster they go, so the feet keep up with the
		-- floor at a sprint as at a jog: no sliding.)
		ac.phase += speed * dt * math.pi / (1.5 + speed * 0.16) * (ac.k / 7.68) ^ -0.5
		local want = ac.yaw
		if face == 0 then
			if speed > 0.8 then
				want = math.atan2(dx, dz)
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
		ac.yaw = if ac.shown then angleTo(ac.yaw, want, dt * 9) else want
		ac.x, ac.z = x, z
		local pose, lift = poseOf(act, tau, speed, ac.phase, a, clock)
		local acx = ac :: any
		local base
		if act == "sit" then
			-- On their bench chair (client/Arena: its seat SEAT_TOP high, its middle 0.6 behind
			-- BENCH_X), facing the court: the hips on the cushion, the thighs sloping down just
			-- enough that the shoes rest on the floor (taller players' legs are longer).
			local K = ac.k
			local hipY = BENCH_SEAT + 0.039 * K -- (the thigh's half thickness, TownLife)
			local drop = hipY - 0.133 * K - FLOOR_Y -- the shoes' height with level thighs
			local tilt = math.asin(math.clamp(drop / (0.115 * K), 0, 0.75))
			pose.legs = { { -math.pi / 2 + tilt, math.pi / 2 - tilt }, { -math.pi / 2 + tilt, math.pi / 2 - tilt } }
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
				pose = blendPose(acx.from, pose, w)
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
		local bones = TownLife.pose(ac.fig, base, pose, eye, list, cfs)
		ac.shown = true
		positions[a] = Vector3.new(x, lift, z)
		local K = ac.k
		hands[a] = { (bones[8] * CFrame.new(0, -0.205 * K, 0.004 * K)).Position, (bones[9] * CFrame.new(0, -0.205 * K, 0.004 * K)).Position }
		;(ac :: any).act = act
	end
	-- The ball.
	local b = ball
	if b then
		local cf = HIDDEN
		if warm then
			-- Each team's shoot-around ball (only the home team's: one ball in the air at a time
			-- reads best; the away team's shooter mimes).
			if into >= 25 and (League.TIP - Sim.INTRO) - into > 5 then
				local wx, wy, wz = warmBall(1, into)
				cf = PLACE * CFrame.new(wx, CT + wy, wz)
			end
		elseif holder and hands[holder] then
			local h = hands[holder]
			if dribbling then
				-- Bounced beside the right hand: down to the floor and back up.
				local r = h[2]
				local fl = (PLACE * CFrame.new(0, CT + Sim.BALL / 2, 0)).Position.Y
				local q = math.abs(math.sin(clock * math.pi / 0.42))
				cf = CFrame.new(r.X, fl + (r.Y - Sim.BALL * 0.6 - fl) * q, r.Z)
			else
				local mid = (h[1] + h[2]) / 2
				local ac = actors[holder]
				local fwd = Vector3.new(math.sin(ac.yaw), 0, math.cos(ac.yaw))
				-- (PLACE only turns: the facing into the world.)
				local wf = (PLACE.Rotation * CFrame.new(fwd)).Position
				cf = CFrame.new(mid + wf * Sim.BALL * 0.55)
			end
		elseif by > -50 then
			cf = PLACE * CFrame.new(bx, CT + by, bz)
		end
		-- Caught, let go, or its holder's hands moving to a new pose: where the ball's drawn
		-- glides from where it was (a flight's end is never quite where the hands are).
		if cf ~= HIDDEN then
			local at = cf.Position
			local src = `{holder}:{dribbling}:{bi}`
			if ballLast and ballShown then
				local jump = (at - ballLast).Magnitude
				if jump < 12 and (src ~= ballSrc or (holder ~= nil and not dribbling and jump > 0.6)) then
					ballOff = ballShown - at
				end
			else
				ballOff = Vector3.zero
			end
			ballOff *= math.exp(-dt / 0.06)
			ballLast = at
			ballSrc = src
			ballShown = at + ballOff
			cf = CFrame.new(ballShown)
		else
			ballLast, ballShown = nil, nil
		end
		table.insert(list, b)
		table.insert(cfs, cf)
	end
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
-- The league table the server keeps (workspace HoopsTable): "1 MER 5-2   2 PIN 4-3   3 HBR 3-2" (top three).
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
			crowd(td, into)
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
			if acc < (if low then 1 / 20 else 1 / 30) then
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
