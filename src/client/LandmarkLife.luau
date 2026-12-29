--!strict
-- The late game's landmarks moving (tools/townbuildings, levels 35 to 50), in every town in sight:
--   Space Center   the rocket launches every ten minutes and lands back on its pad (the board by the
--                  gate counts down to it), the gantry's arms swing clear, the dishes turn;
--   Aquarium       dolphins leap over their pool, the penguins waddle and hop, fish circle the tanks;
--   Planetarium    the orrery's planets go round, the telescope follows a star, moons ride the ring;
--   Symphony Hall  notes drift up from the clef, and a quartet plays softly by the doors;
--   Grand Hotel    the fountains play and the clock tells the town's time.
--
-- The pieces are the building's own (server/TownView draws them): those that move carry a "Live"
-- attribute saying what they belong to and where that stands (tools/models liveOf), so they're in
-- the right place at every level and in merged blocks. shared/LandmarkShow says when and how far;
-- it goes by the server's clock, so everyone sees the same launch.
--
-- It runs on this player's client only and never changes the game. Nothing off the screen or
-- further than FAR moves (client/InView), and all of it goes in one BulkMoveTo a frame.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local Show = require(Shared:WaitForChild("LandmarkShow")) :: any
local InView = require(script.Parent:WaitForChild("InView"))
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local ClockShift = require(script.Parent:WaitForChild("ClockShift"))

local LandmarkLife = {}

-- The town's time in hours, for the Grand Hotel's clock (Lighting.ClockTime only stands the sun).
local function townHour(): number
	return clock.townHour(ClockShift.now())
end

local S = Catalog.SCALE -- studs per web unit
local LANDMARKS = { grandhotel = true, aquarium = true, planetarium = true, symphony = true, spacecenter = true }
local FAR = 1600 -- studs: the launch is watched from all over town
local NEAR = 420 -- ... the small things (fish, penguins, hands, drops of water) from nearer
local LOT_R = 60 + InView.SHADOW
local AWAY = CFrame.new(0, -10000, 0)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
-- The rocket's rumble (Pro Sound Effects, in Roblox's licensed library): soft and far off. (Measured
-- in Studio 2026-12-28: its peaks are about -22 dBFS, so -31 at this volume right by the pad.)
local ROAR = { id = 9125975455, volume = 0.35 }

-- The ring's tilt round the dome (GrandBuildings.tsx).
local RING = CFrame.Angles(0.24, 0, 0.2)
local LEAP_R = 0.26 -- web units: how wide a dolphin's leap is, from the water's level to its top
local ARM = math.rad(105)
local WAKE = 16 -- studs under the engines the smoke starts

type Piece = { part: BasePart, at: CFrame } -- at: from the thing's middle
type Thing = { kind: string, pivot: CFrame, size: number, n: number, pieces: { Piece }, shown: boolean, put: CFrame? }
type Life = {
	model: Model,
	frame: CFrame,
	things: { Thing },
	made: { Instance },
	board: TextLabel?,
	said: string?,
	flame: { ParticleEmitter },
	smoke: ParticleEmitter?,
	light: SpotLight?,
	wake: Part?,
	trail: ParticleEmitter?,
	rider: Part?,
	roar: Sound?,
	roared: boolean,
	spray: { ParticleEmitter },
	splash: { { thing: Thing, part: Part, drops: ParticleEmitter } },
	notes: { { label: TextLabel, gui: BillboardGui, n: number } },
}

-- Where each piece stood when it was first seen, so a building looked at again starts from there.
local rests: { [BasePart]: CFrame } = setmetatable({}, { __mode = "k" }) :: any

local function invisible(parent: Instance, name: string, cf: CFrame, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function emitter(parent: Instance, name: string, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Enabled = false
	e.Parent = parent
	return e
end

local function fade(points: { { number } }): NumberSequence
	local keys = {}
	for _, p in points do
		table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(keys)
end

-- The rocket's flame, light, trail and rumble ride on an unseen part under its engines.
local function dressRocket(life: Life, t: Thing, holder: Instance)
	local low = Detail.low()
	local rider = invisible(holder, "RocketRider", t.pivot, Vector3.new(1, 0.6, 1))
	life.rider = rider
	table.insert(life.made, rider)
	-- (Soft puffs lit from within, small enough to run together: a fire picture showed as speckles. As
	-- wide as the engines and some 20 studs long, or it can't be made out from the town view.)
	for _, f in {
		{ "Flame", 4.6, 0.6, Color3.fromHex("#ff9a2e"), Color3.fromHex("#f0480f"), 0.2 },
		{ "Core", 2.3, 0.34, Color3.fromHex("#fff0b8"), Color3.fromHex("#ffb640"), 0.15 },
	} :: { { any } } do
		table.insert(life.flame, emitter(rider, f[1], {
			Texture = SMOKE,
			EmissionDirection = Enum.NormalId.Bottom,
			Speed = NumberRange.new(32, 37),
			Lifetime = NumberRange.new(f[3] * 0.85, f[3]),
			Rate = if low then 40 else 80,
			Size = fade({ { 0, f[2] }, { 0.4, f[2] * 0.8 }, { 1, f[2] * 0.25 } }),
			ZOffset = if f[1] == "Core" then 3 else 2, -- (in front of its own smoke)
			Transparency = fade({ { 0, f[6] }, { 0.6, f[6] + 0.2 }, { 1, 1 } }),
			Color = ColorSequence.new(f[4], f[5]),
			LightEmission = 0.25, -- (more adds up to white where they overlap)
			LightInfluence = 0,
			LockedToPart = true,
			Rotation = NumberRange.new(0, 360),
			SpreadAngle = Vector2.new(3, 3),
		}))
	end
	-- (The smoke comes off the flame's end, not over it.)
	local wake = invisible(holder, "RocketWake", t.pivot, Vector3.new(2, 1, 2))
	life.wake = wake
	table.insert(life.made, wake)
	life.trail = emitter(wake, "Trail", {
		Texture = SMOKE,
		EmissionDirection = Enum.NormalId.Bottom,
		Speed = NumberRange.new(6, 12),
		Lifetime = NumberRange.new(3, 4.5),
		Rate = if low then 18 else 40,
		Size = fade({ { 0, 3 }, { 0.3, 8 }, { 1, 16 } }),
		Transparency = fade({ { 0, 1 }, { 0.08, 0.45 }, { 0.6, 0.75 }, { 1, 1 } }),
		Color = ColorSequence.new(Color3.fromHex("#ffffff"), Color3.fromHex("#dfe5ea")),
		RotSpeed = NumberRange.new(-20, 20),
		Rotation = NumberRange.new(0, 360),
		SpreadAngle = Vector2.new(12, 12),
	})
	-- (Shining down: one all round washed the rocket itself out to white.)
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Bottom
	light.Angle = 130
	light.Color = Color3.fromHex("#ffb46b")
	light.Range = 40
	light.Brightness = 0
	light.Shadows = false
	light.Parent = rider
	life.light = light
	local pad = invisible(holder, "PadSmoke", t.pivot, Vector3.new(14, 1, 14))
	table.insert(life.made, pad)
	life.smoke = emitter(pad, "Smoke", {
		Texture = SMOKE,
		EmissionDirection = Enum.NormalId.Top,
		Speed = NumberRange.new(5, 11),
		Lifetime = NumberRange.new(2.4, 3.8),
		Rate = if low then 26 else 60,
		Size = fade({ { 0, 3 }, { 0.4, 9 }, { 1, 15 } }),
		Transparency = fade({ { 0, 1 }, { 0.12, 0.35 }, { 0.6, 0.7 }, { 1, 1 } }),
		Color = ColorSequence.new(Color3.fromHex("#ffffff"), Color3.fromHex("#d5dce1")),
		RotSpeed = NumberRange.new(-25, 25),
		Rotation = NumberRange.new(0, 360),
		SpreadAngle = Vector2.new(75, 75),
		Drag = 1.6,
	})
	local ok, Mixer = pcall(function()
		return require(script.Parent:WaitForChild("Sounds"):WaitForChild("Mixer")) :: any
	end)
	local s: Sound? = if ok then Mixer.sound(ROAR.id, Mixer.town, "Rocket") else nil
	if s then
		s.Volume = 0
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 60
		s.RollOffMaxDistance = 900
		s.Parent = pad
		life.roar = s
	end
end

local function dressFountain(life: Life, t: Thing, holder: Instance)
	local top = invisible(holder, "Spray", t.pivot * CFrame.new(0, 0.5 * t.size, 0), Vector3.new(0.4, 0.4, 0.4))
	table.insert(life.made, top)
	table.insert(life.spray, emitter(top, "Water", {
		Texture = SMOKE,
		EmissionDirection = Enum.NormalId.Top,
		-- (Drops that keep small and fall back past the bowl's edge: growing ones looked like steam.)
		Speed = NumberRange.new(11, 12),
		Lifetime = NumberRange.new(1.25, 1.45),
		Rate = if Detail.low() then 45 else 100,
		Size = fade({ { 0, 0.4 }, { 1, 0.34 } }),
		Transparency = fade({ { 0, 0.15 }, { 0.85, 0.3 }, { 1, 1 } }),
		Color = ColorSequence.new(Color3.fromHex("#c4ebfb"), Color3.fromHex("#6fc6ea")),
		Acceleration = Vector3.new(0, -20, 0),
		SpreadAngle = Vector2.new(11, 11),
		LightEmission = 0.1,
	}))
end

-- Where a dolphin goes in and comes out, a little water thrown up.
local function dressDolphin(life: Life, t: Thing, holder: Instance)
	local at = invisible(holder, "Splash", t.pivot, Vector3.new(0.6, 0.2, 0.6))
	table.insert(life.made, at)
	local e = emitter(at, "Drops", {
		Texture = SMOKE,
		EmissionDirection = Enum.NormalId.Top,
		Speed = NumberRange.new(7, 12),
		Lifetime = NumberRange.new(0.6, 0.95),
		Rate = if Detail.low() then 70 else 150,
		Size = fade({ { 0, 0.7 }, { 0.5, 1.1 }, { 1, 1.3 } }),
		Transparency = fade({ { 0, 0.15 }, { 0.6, 0.45 }, { 1, 1 } }),
		Color = ColorSequence.new(Color3.fromHex("#ffffff"), Color3.fromHex("#bfe9f8")),
		Acceleration = Vector3.new(0, -22, 0),
		SpreadAngle = Vector2.new(38, 38),
		LightEmission = 0.3,
	})
	table.insert(life.splash, { thing = t, part = at, drops = e })
end

-- Gold notes drifting up from the clef, one after another.
local NOTES = { "♪", "♫", "♩" }
local function dressClef(life: Life, t: Thing, holder: Instance)
	for i = 1, 3 do
		local p = invisible(holder, "Note", t.pivot, Vector3.new(0.2, 0.2, 0.2))
		table.insert(life.made, p)
		local gui = Instance.new("BillboardGui")
		gui.Name = "NoteGui"
		gui.Size = UDim2.fromScale(2.6, 2.6)
		gui.LightInfluence = 0
		gui.MaxDistance = NEAR
		gui.Adornee = p
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.GothamBold
		label.Text = NOTES[i]
		label.TextScaled = true
		label.TextColor3 = Color3.fromHex("#ffd76a")
		label.TextTransparency = 1
		label.Parent = gui
		gui.Parent = p
		table.insert(life.notes, { label = label, gui = gui, n = i })
	end
end

-- The way a building's own web units lie in the world (as client/SpeedwayLife finds it).
local function frameOf(model: Model): CFrame?
	local hit = model:FindFirstChild("Hit") :: BasePart?
	local turn = model:GetAttribute("Turn")
	if not hit or type(turn) ~= "number" then
		return nil
	end
	local p = hit.CFrame.Position
	return CFrame.new(p.X, p.Y - hit.Size.Y / 2, p.Z) * CFrame.Angles(0, turn * math.pi / 2, 0)
end

function LandmarkLife.new(holder: Instance, model: Model, frame: CFrame): Life
	local life: Life = {
		model = model, frame = frame, things = {}, made = {}, board = nil, said = nil,
		flame = {}, smoke = nil, light = nil, wake = nil, trail = nil, rider = nil, roar = nil, roared = false, spray = {}, splash = {}, notes = {},
	}
	local by: { [string]: Thing } = {}
	local count: { [string]: number } = {}
	for _, p in model:GetDescendants() do
		local live = if p:IsA("BasePart") then p:GetAttribute("Live") else nil
		if type(live) ~= "string" then
			continue
		end
		local part = p :: BasePart
		local rest = rests[part]
		if not rest then
			rest = part.CFrame
			rests[part] = rest
		end
		local at = Show.read(live)
		if not at then
			continue
		end
		if at.kind == "board" then
			local label = part:FindFirstChildWhichIsA("TextLabel", true)
			if label then
				life.board = label :: TextLabel
			end
			continue
		end
		local t = by[live]
		if not t then
			local n = count[at.kind] or 0
			count[at.kind] = n + 1
			t = {
				kind = at.kind,
				pivot = frame * CFrame.new(at.x * S, at.y * S, at.z * S) * CFrame.Angles(0, at.turn, 0),
				size = at.size, n = n, pieces = {}, shown = true, put = nil,
			}
			by[live] = t
			table.insert(life.things, t)
		end
		table.insert(t.pieces, { part = part, at = t.pivot:ToObjectSpace(rest) })
	end
	for _, t in life.things do
		if t.kind == "rocket" then
			dressRocket(life, t, holder)
		elseif t.kind == "fountain" then
			dressFountain(life, t, holder)
		elseif t.kind == "dolphin" then
			dressDolphin(life, t, holder)
		elseif t.kind == "clef" then
			dressClef(life, t, holder)
		end
	end
	return life
end

function LandmarkLife.destroy(life: Life)
	for _, i in life.made do
		i:Destroy()
	end
	for _, t in life.things do
		for _, p in t.pieces do
			local rest = rests[p.part]
			if rest and p.part.Parent then
				p.part.CFrame = rest
			end
		end
	end
end

-- Where a thing's middle is now, from its pivot at rest; nil: out of sight.
function LandmarkLife.pose(t: Thing, now: number): CFrame?
	local k = t.kind
	if k == "stand" then
		return nil -- (what holds the dolphins up while nothing moves them)
	elseif k == "rocket" then
		local h = Show.height(now)
		return if h then CFrame.new(0, h, 0) else nil
	elseif k == "arm" then
		return CFrame.Angles(0, Show.arms(now) * ARM, 0)
	elseif k == "dolphin" then
		local a = Show.leap(now, t.n)
		if not a then
			return nil
		end
		local r = LEAP_R * S * t.size
		-- (Deeper past the water's edge, so no fin shows while it's upside down.)
		local sink = 0.35 * S * t.size * Show.smooth(1.9, math.pi, math.abs(a))
		return CFrame.new(0, -r - sink, 0) * CFrame.Angles(a, 0, 0) * CFrame.new(0, r, 0)
	elseif k == "penguin" then
		local lean, turn, hop = Show.penguin(now, t.n)
		return CFrame.new(0, hop * 0.5 * t.size, 0) * CFrame.Angles(0, turn, 0) * CFrame.Angles(0, 0, lean)
	elseif string.sub(k, 1, 8) == "fishback" then
		return CFrame.Angles(0, -Show.swim(now, tonumber(string.sub(k, 9)) or 0), 0)
	elseif string.sub(k, 1, 4) == "fish" then
		return CFrame.Angles(0, Show.swim(now, tonumber(string.sub(k, 5)) or 0), 0)
	elseif k == "moons" then
		-- (Round the ring's own tilted middle.)
		return RING * CFrame.Angles(0, Show.moons(now), 0) * RING:Inverse()
	elseif string.sub(k, 1, 5) == "orbit" then
		return CFrame.Angles(0, Show.orbit(now, tonumber(string.sub(k, 6)) or 1), 0)
	elseif k == "scope" then
		return CFrame.Angles(0, Show.scope(now), 0)
	elseif k == "dish" then
		return CFrame.Angles(0, Show.dish(now, t.n), 0)
	elseif k == "hour" then
		return CFrame.Angles(0, 0, -(townHour() % 12) / 12 * 2 * math.pi)
	elseif k == "minute" then
		return CFrame.Angles(0, 0, -(townHour() % 1) * 2 * math.pi)
	end
	return CFrame.identity
end

local function move(t: Thing, now: number, list: { BasePart }, cfs: { CFrame })
	local pose = LandmarkLife.pose(t, now)
	if not pose then
		if t.shown then
			t.shown = false
			t.put = nil
			for _, p in t.pieces do
				table.insert(list, p.part)
				table.insert(cfs, AWAY)
			end
		end
		return
	end
	t.shown = true
	-- (Standing still, like the rocket on its pad: placed once.)
	if t.put == pose then
		return
	end
	t.put = pose
	local at = t.pivot * pose
	for _, p in t.pieces do
		table.insert(list, p.part)
		table.insert(cfs, at * p.at)
	end
end

local function effects(life: Life, now: number, dt: number, near: boolean)
	local flame, smoke = Show.flame(now), Show.smoke(now)
	local h = Show.height(now)
	if life.rider then
		for _, t in life.things do
			if t.kind == "rocket" and h then
				life.rider.CFrame = t.pivot * CFrame.new(0, h - 0.5, 0)
			end
		end
	end
	for _, e in life.flame do
		e.Enabled = flame > 0.05 and h ~= nil
	end
	if life.trail and life.wake then
		-- (Down by the pad its own smoke does.)
		life.trail.Enabled = flame > 0.05 and h ~= nil and h > WAKE
		if h and life.rider then
			life.wake.CFrame = life.rider.CFrame * CFrame.new(0, -WAKE, 0)
		end
	end
	if life.light then
		life.light.Brightness = flame * 1.6
	end
	if life.smoke then
		life.smoke.Enabled = smoke > 0
		life.smoke.Rate = (if Detail.low() then 26 else 60) * smoke
	end
	local roar = life.roar
	if roar then
		-- (Eased in and out, never cut: it fades with the rocket's height.)
		local want = if h then flame * ROAR.volume * (1 - Show.smooth(300, Show.TOP, h)) else 0
		-- (Once a flight up and once down: the clip is a second shorter than the landing.)
		if want > 0 and not life.roared then
			life.roared = true
			roar.TimePosition = 0
			roar:Play()
		elseif want == 0 then
			life.roared = false
		end
		roar.Volume += (want - roar.Volume) * (1 - math.exp(-dt / 0.5))
		if want == 0 and roar.Volume < 0.002 and roar.IsPlaying then
			roar:Stop()
		end
	end
	if life.board then
		local says = Show.board(now)
		if says ~= life.said then
			life.said = says
			life.board.Text = says
		end
	end
	for _, e in life.spray do
		e.Enabled = near
	end
	for _, s in life.splash do
		local a = Show.leap(now, s.thing.n)
		local on = near and a ~= nil and math.abs(math.abs(a) - 1.5) < 0.9
		if on then
			local r = LEAP_R * S * s.thing.size
			s.part.CFrame = s.thing.pivot * CFrame.new(0, -r + 0.5, r * math.sign(a :: number))
		end
		s.drops.Enabled = on
	end
	for _, note in life.notes do
		local u = (now / 4.5 + note.n / 3) % 1
		note.gui.Enabled = near
		note.gui.StudsOffsetWorldSpace = Vector3.new(math.sin(u * 5 + note.n * 2) * 1.6, 9 + u * 9, 0)
		note.label.TextTransparency = 1 - Show.smooth(0, 0.2, u) * (1 - Show.smooth(0.6, 1, u))
	end
end

-- Everything off (nobody can see it).
local function rest(life: Life)
	for _, e in life.flame do
		e.Enabled = false
	end
	if life.trail then
		life.trail.Enabled = false
	end
	if life.smoke then
		life.smoke.Enabled = false
	end
	for _, e in life.spray do
		e.Enabled = false
	end
	for _, s in life.splash do
		s.drops.Enabled = false
	end
end

-- Keeps a Life for every landmark in the towns' Buildings folders under `towns`; returns a function
-- that looks for new, moved or upgraded ones, one that moves them on (each frame), and the list.
function LandmarkLife.attach(towns: Instance, parent: Instance?): (() -> (), (now: number, dt: number) -> (), { [Model]: { life: Life, key: string } })
	local holder = Instance.new("Folder")
	holder.Name = "Landmarks"
	holder.Parent = parent or workspace
	local lives: { [Model]: { life: Life, key: string } } = {}

	local function scan()
		local seen: { [Model]: boolean } = {}
		for _, town in towns:GetChildren() do
			local buildings = town:FindFirstChild("Buildings")
			for _, m in if buildings then buildings:GetChildren() else {} do
				if not m:IsA("Model") or not LANDMARKS[m:GetAttribute("Def") :: any] then
					continue
				end
				local frame = frameOf(m)
				if not frame then
					continue
				end
				seen[m] = true
				local key = tostring(frame)
				local have = lives[m]
				if have and have.key ~= key then
					LandmarkLife.destroy(have.life)
					have = nil :: any
				end
				if not have then
					lives[m] = { life = LandmarkLife.new(holder, m, frame), key = key }
				end
			end
		end
		for m, have in lives do
			if not seen[m] then
				LandmarkLife.destroy(have.life)
				lives[m] = nil
			end
		end
	end

	local function step(now: number, dt: number)
		local list: { BasePart } = {}
		local cfs: { CFrame } = {}
		local cam = workspace.CurrentCamera
		local see = InView.now()
		local flying = Show.flame(now) > 0
		for _, have in lives do
			local life = have.life
			local at = life.frame.Position
			local d = if cam then (cam.CFrame.Position - at).Magnitude else 0
			-- (A rocket on its way is seen over a town whose Space Center isn't.)
			local up = flying and life.rider ~= nil
			if d > FAR or not (up or see(at, LOT_R)) then
				rest(life)
				if life.roar and life.roar.Volume > 0 then
					life.roar.Volume = math.max(0, life.roar.Volume - dt)
				end
				continue
			end
			local near = d < NEAR
			for _, t in life.things do
				if near or t.kind == "rocket" or t.kind == "arm" then
					move(t, now, list, cfs)
				end
			end
			effects(life, now, dt, near)
		end
		if #list > 0 then
			workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
	return scan, step, lives
end

function LandmarkLife.start()
	local Town = require(script.Parent.Town) :: any
	local Notices = require(script.Parent.Notices) :: any
	local PlaceSounds = require(script.Parent:WaitForChild("PlaceSounds")) :: any
	task.spawn(function()
		local scan, step, lives = LandmarkLife.attach(workspace:WaitForChild("Towns", math.huge) :: Instance)
		PlaceSounds.place("symphony", function(p: Vector3): number
			local best = math.huge
			for m, have in lives do
				if m:GetAttribute("Def") == "symphony" then
					-- (From the doors, on the front of the hall.)
					best = math.min(best, (have.life.frame * Vector3.new(0, 0, 8) - p).Magnitude)
				end
			end
			return Show.hear(best)
		end)
		local told = false
		local wait = 0
		RunService.RenderStepped:Connect(function(dt)
			local now = workspace:GetServerTimeNow()
			wait -= dt
			if wait <= 0 then
				wait = 1
				scan()
				-- Once a visit: the first launch from your own town.
				local _, left = Show.clock(now)
				if not told and left < Show.LEAD and left > 6 then
					local mine = Town.folder()
					for m in lives do
						if mine and m:GetAttribute("Def") == "spacecenter" and m:IsDescendantOf(mine) then
							told = true
							Notices.toast("🚀 Your rocket is about to launch!", "news", "rocket")
						end
					end
				end
			end
			step(now, math.min(dt, 0.1))
		end)
	end)
end

return LandmarkLife
