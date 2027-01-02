--!strict
-- Plays a secret's film on its prize card (Popups/SecretPrize): its car driven or flown for real
-- through the secret's own place (shared/CardFilms), by the tyres, springs and wings of
-- shared/CardDrive, and filmed by moving cameras.
--
-- The drive is worked out once when the card comes up, at 60 steps a second, and then only played
-- back, so a slow phone sees the same film as a fast one and it stays smooth between the steps. The
-- set is built out of the way high over the map, only the pieces the cameras ever see, a slice a
-- frame. The game's own camera then films it, turned so the car lands in the card's window (as
-- client/CrateScene does), and its light is that place's own (client/DayNight).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Wheels = require(Shared:WaitForChild("Models"):WaitForChild("Wheels")) :: any
local Builder = require(Shared.Models:WaitForChild("Builder")) :: any
local Paint = require(Shared.Models:WaitForChild("Paint")) :: any
local TownTrees = require(script.Parent:WaitForChild("TownTrees")) :: any
local CardDrive = require(Shared:WaitForChild("CardDrive")) :: any

local CardFilms = require(Shared:WaitForChild("CardFilms")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local data = require(Shared.Game:WaitForChild("data")) :: any
local ClockShift = require(script.Parent:WaitForChild("ClockShift")) :: any
local DayNight = require(script.Parent:WaitForChild("DayNight")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local Farmland = require(script.Parent:WaitForChild("Farmland")) :: any
local BoneMeshes = require(script.Parent.BoneMeshes) :: any
local Thumb = require(script.Parent:WaitForChild("Thumb")) :: any
local TownCamera = require(script.Parent:WaitForChild("TownCamera")) :: any
local WorldLife = require(script.Parent:WaitForChild("WorldLife")) :: any

local CardFilm = {}

-- A moment of the film (seconds) to stand still at: tools/studio/cardfilm's pictures.
CardFilm.hold = nil :: number?

-- ---- The car -------------------------------------------------------------------------------------

export type Rig = {
	model: Model,
	parts: { BasePart },
	rel: { CFrame }, -- each part in the car's own frame
	wheel: { number }, -- which wheel each part turns with (0: the body)
	hub: { CFrame }, -- each wheel's middle: front left, front right, back left, back right
	inner: { CFrame }, -- each part in its wheel's frame
	spots: { { number } },
	car: any, -- its measures, for CardDrive
}

function CardFilm.rig(model: Model, id: string): Rig
	local base = model:GetPivot()
	local parts: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	local rel, wheel, inner = {}, {}, {}
	local lo, hi = Vector3.one * 1e9, Vector3.one * -1e9
	for i, p in parts do
		rel[i] = base:ToObjectSpace(p.CFrame)
		wheel[i] = 0
		inner[i] = rel[i]
		local at = rel[i].Position
		lo = Vector3.new(math.min(lo.X, at.X - p.Size.X / 2), 0, math.min(lo.Z, at.Z - p.Size.Z / 2))
		hi = Vector3.new(math.max(hi.X, at.X + p.Size.X / 2), 0, math.max(hi.Z, at.Z + p.Size.Z / 2))
	end
	local hub = { CFrame.new(4, 1.5, 5), CFrame.new(-4, 1.5, 5), CFrame.new(4, 1.5, -5), CFrame.new(-4, 1.5, -5) }
	local r = 1.5
	local w = Wheels.rig(model, id, base, parts)
	if w then
		r = w.radius
		for _, c in w.corners do
			local k = (if c.front then 1 else 3) + (if c.centre.X > 0 then 0 else 1)
			hub[k] = CFrame.new(c.centre)
			for _, i in c.index do
				wheel[i] = k
				inner[i] = hub[k]:ToObjectSpace(rel[i])
			end
		end
	end
	local spots = {}
	for k, h in hub do
		spots[k] = { h.X, h.Y, h.Z }
	end
	return {
		model = model,
		parts = parts,
		rel = rel,
		wheel = wheel,
		hub = hub,
		inner = inner,
		spots = spots,
		car = { r = r, front = hub[1].Z, back = hub[3].Z, half = math.abs(hub[1].X), width = hi.X - lo.X, length = hi.Z - lo.Z },
	}
end

local function mix(a: any, b: any, f: number): any
	return a + (b - a) * f
end
local function v3(v: any): Vector3
	return Vector3.new(v.x, v.y, v.z)
end

-- Where everything on the car is between frames i and j of the film (f of the way).
function CardFilm.frame(film: any, i: number, j: number, f: number): CFrame
	local a, b = film.car[i], film.car[j]
	return CFrame.fromMatrix(v3(mix(a.p, b.p, f)), v3(mix(a.x, b.x, f)), v3(mix(a.y, b.y, f)), v3(mix(a.z, b.z, f))):Orthonormalize()
end
function CardFilm.pose(rig: Rig, film: any, i: number, j: number, f: number): { CFrame }
	local a, b = film.car[i], film.car[j]
	local body = CardFilm.frame(film, i, j, f)
	local roll = mix(a.turn, b.turn, f)
	local back = mix(a.spin or a.turn, b.spin or b.turn, f)
	local lock = math.clamp(mix(a.steer, b.steer, f), -Wheels.MAX_LOCK, Wheels.MAX_LOCK)
	local at = table.create(4)
	for k = 1, 4 do
		local drop = mix(a.drop[k], b.drop[k], f)
		at[k] = body * CFrame.new(0, -drop, 0) * rig.hub[k] * CFrame.Angles(0, if k <= 2 then lock else 0, 0) * CFrame.Angles(if k <= 2 then roll else back, 0, 0)
	end
	local out = table.create(#rig.parts)
	for n, k in rig.wheel do
		out[n] = if k == 0 then body * rig.rel[n] else at[k] * rig.inner[n]
	end
	return out
end

-- One of a set's models: a tree, or one of the game's own things (nil till its shapes have come).
function CardFilm.prop(p: any, frame: CFrame): Model?
	local m: Model? = nil
	if p.tree then
		m = TownTrees.build(p.tree, p.sc, { season = p.season })
	elseif p.model and Builder.complete(p.model) then
		m = Builder.build(p.model)
		if m and Builder.boxed(m) then
			m:Destroy()
			return nil
		end
		if m then
			if p.paint then
				Paint.apply(m, Paint.jobOf({ color = p.paint }))
			end
			if math.abs(p.sc - 1) > 1e-3 then
				m:ScaleTo(m:GetScale() * p.sc)
			end
		end
	end
	if m then
		m:PivotTo(frame * CFrame.new(p.u, p.y, p.v) * CFrame.Angles(0, p.ry or 0, 0))
	end
	return m
end

-- ---- Playing it ----------------------------------------------------------------------------------

local ORIGIN = Vector3.new(0, 6200, 0) -- over everything there is
local SUMMER = 200 * 86400000 -- a day in July: no snow on a film
-- How long the camera waits on the set before the film rolls: Roblox lights lamps up to a second
-- late round a camera that has just got there. The card shows its still picture until then.
local SETTLE = 1.25
-- The first time Roblox draws a thing it stops for a moment, and a film's first showing stuttered at
-- its start and after its cuts. So behind the still picture the camera first runs through the whole film,
-- stopping WARM frames at each of CardDrive.looks, and the film rolls once CALM frames in a row have come on time (or after LATEST
-- seconds, whatever the frames do).
local WARM, CALM, LATEST = 2, 8, 2.5
-- Round a camera that's jumped to another place they take up to three seconds, and come on all at
-- once. So they're down till then, and swell up slowly (what lights the car is the sun or moon).
local DARK, SWELL = 3, 1.6
-- (Down, not out: a lamp's first light is one more thing Roblox stops for, so they're lit too faintly
-- to see from the start, behind the still picture.)
local FAINT = 0.02
-- (Roblox's lamps burn far whiter than the previews', most of all on a pale car.)
local LAMP = 0.45
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

-- Where on the screen the picture is, in pixels.
export type Window = { x: number, y: number, w: number, h: number }
export type Player = {
	start: () -> (), -- takes the camera and rolls the film
	close: () -> (), -- gives it all back
	playing: () -> boolean,
	rolling: () -> boolean, -- it's drawn everything once and runs: the still picture can go
}

function CardFilm.has(id: string?): boolean
	return id ~= nil and CardFilms.has(id)
end

local function hex(c: string): Color3
	return Color3.fromHex(c)
end
local function fade(from: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, from), NumberSequenceKeypoint.new(1, 1) })
end

local function anchor(parent: Instance, name: string): Part
	local a = Instance.new("Part")
	a.Name = name
	a.Size = Vector3.one * 0.4
	a.Transparency = 1
	a.Anchored = true
	a.CanCollide, a.CanTouch, a.CanQuery, a.CastShadow = false, false, false, false
	a.Parent = parent
	return a
end

-- What comes off the car: smoke from sliding tyres, sparks off the rails, a trail in the air, its
-- headlamps in the dark.
type Effects = { step: (f: any, body: CFrame, eye: Vector3) -> (), cut: (far: boolean) -> (), clear: () -> () }
local function effects(folder: Instance, film: any, rig: Rig, low: boolean, turned: CFrame): Effects
	local wheels: { Part } = {}
	local emitters: { ParticleEmitter } = {}
	local trails: { Trail } = {}
	if film.smoke or film.sparks then
		for k = 1, 4 do
			if film.sparks or k > 2 then
				local a = anchor(folder, "Wheel")
				local e = Instance.new("ParticleEmitter")
				e.Enabled = false
				e.EmissionDirection = Enum.NormalId.Front
				if film.sparks then
					e.Texture = SPARK
					e.Color = ColorSequence.new(hex("#ffe2a0"), hex("#ff8a2a"))
					e.LightEmission = 1
					e.Size = NumberSequence.new(0.34, 0.05)
					e.Transparency = NumberSequence.new(0, 1)
					e.Speed = NumberRange.new(30, 62)
					e.SpreadAngle = Vector2.new(16, 16)
					e.Acceleration = Vector3.new(0, -60, 0)
					e.Lifetime = NumberRange.new(0.25, 0.55)
					e.Orientation = Enum.ParticleOrientation.VelocityParallel
					e.Squash = NumberSequence.new(-1.6)
					e.Rate = if low then 16 else 34
				else
					e.Texture = SMOKE
					-- (Thinner and greyer by night, or the lamps turn it into a white wall.)
					local night = film.look.night
					e.Color = ColorSequence.new(if night then hex(film.smoke):Lerp(Color3.new(0, 0, 0), 0.5) else hex(film.smoke))
					e.LightInfluence = 1
					e.Size = NumberSequence.new(2, 11)
					e.Transparency = fade(if night then 0.7 else 0.55)
					e.Speed = NumberRange.new(4, 10)
					e.SpreadAngle = Vector2.new(24, 24)
					e.Rotation = NumberRange.new(0, 360)
					e.RotSpeed = NumberRange.new(-30, 30)
					e.Drag = 1.5
					e.Lifetime = NumberRange.new(0.9, 1.7)
					e.Rate = if low then 24 else 46
				end
				e.Parent = a
				wheels[k] = a
				emitters[k] = e
			end
		end
	end
	-- Rubber left on the road behind sliding back wheels.
	local marks: { Part } = {}
	local rubber: { Trail } = {}
	if film.smoke and not film.spray then
		for n = 1, 2 do
			local a = anchor(folder, "Rubber")
			local t0, t1 = Instance.new("Attachment"), Instance.new("Attachment")
			t0.Position, t1.Position = Vector3.new(-0.6, 0, 0), Vector3.new(0.6, 0, 0)
			t0.Parent, t1.Parent = a, a
			local t = Instance.new("Trail")
			t.Attachment0, t.Attachment1 = t0, t1
			t.Color = ColorSequence.new(hex("#17151a"))
			t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.8, 0.5), NumberSequenceKeypoint.new(1, 1) })
			t.Lifetime = if low then 3 else 6
			t.MinLength = 0.6
			t.LightInfluence = 1
			t.FaceCamera = false
			t.Enabled = false
			t.Parent = a
			marks[n], rubber[n] = a, t
		end
	end
	local tail: Part? = nil
	if film.trail then
		local a = anchor(folder, "Tail")
		tail = a
		for _, s in { -1, 1 } do
			local t0, t1 = Instance.new("Attachment"), Instance.new("Attachment")
			t0.Position, t1.Position = Vector3.new(s * 4.4, 0.16, 0), Vector3.new(s * 4.4, -0.16, 0)
			t0.Parent, t1.Parent = a, a
			local t = Instance.new("Trail")
			t.Attachment0, t.Attachment1 = t0, t1
			t.Color = ColorSequence.new(hex(film.trail))
			t.Transparency = NumberSequence.new(0.35, 1)
			t.WidthScale = NumberSequence.new(1, 4)
			t.Lifetime = 1.1
			t.LightInfluence = 0
			t.FaceCamera = true
			t.Parent = a
			table.insert(trails, t)
		end
	end
	local nose: Part? = nil
	if film.beam then
		local a = anchor(folder, "Nose")
		nose = a
		local b = Instance.new("SpotLight")
		b.Color = hex(film.beam)
		b.Brightness = 2.5
		b.Range = 60
		b.Angle = 62
		b.Face = Enum.NormalId.Front
		b.Shadows = not low
		b.Parent = a
	end
	-- A film crew's lamp for the dark places: off the car's side that the camera's on, up out of the
	-- picture, so the car reads whatever it's passing.
	local lamp: Part? = nil
	if film.key then
		local a = anchor(folder, "Key")
		lamp = a
		local b = Instance.new("PointLight")
		b.Color = Color3.fromRGB(255, 244, 230)
		b.Brightness = film.key * film.look.lamps * LAMP
		b.Range = 26
		b.Shadows = false
		b.Parent = a
	end
	return {
		step = function(f: any, body: CFrame, eye: Vector3)
			for k, a in wheels do
				local r = rig.spots[k]
				-- (Thrown back and up, off the tread.)
				a.CFrame = body * CFrame.new(r[1], 0.3, r[3]) * CFrame.Angles(math.rad(if film.sparks then 24 else 14), 0, 0)
				local e = emitters[k]
				e.TimeScale = f.rate or 1
				if film.sparks then
					-- (A shower of them under the brakes, none standing still.)
					e.Enabled = f.speed > 6
					e.Rate = (if low then 16 else 34) * (if f.push < -12 then 2.6 else 1)
				else
					e.Enabled = not f.air and (f.slip > 9 or f.hit > 0.5 or film.spray == true and f.speed > 16)
				end
			end
			for n, a in marks do
				local r = rig.spots[n + 2]
				local on = not f.air and f.slip > 9 and f.speed > 3
				-- (Laid across the way it's going, not the way it points.)
				local at = (body * CFrame.new(r[1], 0.07, r[3])).Position
				local way = v3(f.v)
				if vector.magnitude(way) > 1 then
					a.CFrame = CFrame.lookAlong(at, turned:VectorToWorldSpace(way))
				end
				rubber[n].Enabled = on
			end
			if tail then
				tail.CFrame = body * CFrame.new(0, 2.6, -7)
			end
			if lamp then
				local side = if body:PointToObjectSpace(eye).X < 0 then -1 else 1
				lamp.CFrame = body * CFrame.new(side * 10, 9, 5)
			end
			if nose then
				nose.CFrame = body * CFrame.new(0, 2.3, 9.2) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.rad(-5), 0, 0)
			end
		end,
		cut = function(far: boolean)
			for _, t in trails do
				t:Clear()
			end
			if far then
				for _, t in rubber do
					t:Clear()
				end
			end
		end,
		clear = function()
			for _, e in emitters do
				e.Enabled = false
				e:Clear()
			end
			for _, t in rubber do
				t:Clear()
			end
			for _, t in trails do
				t:Clear()
			end
		end,
	}
end

-- Builds `id`'s set and works out its drive, a slice a frame. `window` says where the card's picture
-- is on the screen (asked every frame: a phone turns round), `ready` is called once it can start and
-- `failed` if it can't be shown.
function CardFilm.load(id: string, window: () -> Window, hud: Instance?, keep: Instance?, ready: () -> (), failed: () -> ()): Player
	local def = CardFilms.get(id) :: any
	local low = Detail.low()
	local open, playing, rolling = true, false, false
	local folder = Instance.new("Folder")
	folder.Name = "PrizeFilm"
	-- (Turned so its sun is on the arc the game's sun can stand on: east to west.)
	local dir = def.look.sunDir
	local frame = CFrame.new(ORIGIN) * CFrame.Angles(0, if dir then math.atan2(dir[3], dir[1]) else 0, 0)
	local budget = if low then 0.004 else 0.006
	local from = os.clock()
	local function rest()
		if os.clock() - from > budget then
			task.wait()
			from = os.clock()
			if not open then
				error("closed", 0)
			end
		end
	end

	local film: any, rig: Rig, fx: Effects
	-- Roblox's fog hides everything but the sky, so indoors (and under the sea) walls lost in the
	-- fog stand all round the camera, wherever it goes, in front of it.
	local walls: { Part } = {}
	local function shut(at: Vector3)
		local d = math.min(def.look.fogEnd * 1.1, 1000)
		for k, p in walls do
			local out = if k <= 4 then CFrame.Angles(0, k * math.pi / 2, 0) else CFrame.Angles((k * 2 - 11) * math.pi / 2, 0, 0)
			p.CFrame = CFrame.new(at) * out * CFrame.new(0, 0, -d)
		end
	end
	local lamps: { { light: any, full: number } } = {}
	local shown = -1
	-- The set's lamps, `since` seconds after the camera got here.
	local function swell(since: number)
		local u = math.clamp((since - DARK) / SWELL, 0, 1)
		local k = math.max(FAINT, math.floor(u * u * (3 - 2 * u) * 40 + 0.5) / 40)
		if k ~= shown then
			shown = k
			for _, l in lamps do
				l.light.Brightness = l.full * k
			end
		end
	end
	local hidden: { [GuiObject]: boolean } = {}
	local kept: { fov: number, kind: Enum.CameraType, frozen: any, tropic: any, indoor: any, paused: boolean }? = nil
	local step = `PrizeFilm{math.floor(os.clock() * 1000)}`

	task.spawn(function()
		local ok, err = pcall(function()
			local car = data.carDef(def.car)
			local model = car and Thumb.carModel(def.car, { color = (car.colors or { "#ffffff" })[1] })
			if not model or Builder.boxed(model) then
				error("no car", 0)
			end
			rig = CardFilm.rig(model, def.car)
			for _, p in rig.parts do
				p.Anchored = true
				p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
				p.CastShadow = true
			end
			film = CardDrive.film(rig.car, CardFilms.legs(def), rest)
			local all, parked = def.set()
			rest()
			local w = window()
			local sections, cars = CardFilms.seen(film, all, parked, w.w / math.max(1, w.h), if low then 0.016 else 0.01, rest)
			local count = 0
			for _, q in sections do
				local at = frame * CFrame.new(q.x, q.y, q.z) * CFrame.Angles(0, q.yaw, 0) * CFrame.Angles(0, 0, q.tilt)
				for _, p in q.pieces do
					if p.s == "Model" then
						local m = CardFilm.prop(p, at)
						if m then
							for _, d in m:GetDescendants() do
								if d:IsA("BasePart") then
									d.Anchored = true
									d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
									d.CastShadow = p.tree ~= nil and not low and not def.look.open
								end
							end
							m.Parent = folder
						end
					elseif p.s == "Mesh" then
						-- (Rock faces, crystals, brickwork: client/BoneMeshes; not there yet, nothing.)
						local m = BoneMeshes.make({ n = p.n, mesh = p.mesh, x = p.u, y = p.y, z = p.v, w = p.w, h = p.h, d = p.d, c = p.c, t = p.t, r = p.turn, ry = p.ry, rz = p.rz }) :: BasePart?
						if m then
							for _, d in m:GetDescendants() do
								if d:IsA("BasePart") then
									d.CFrame = at * d.CFrame
								end
							end
							m.CFrame = at * m.CFrame
							local ok, mat = pcall(function()
								return (Enum.Material :: any)[p.m or "SmoothPlastic"]
							end)
							m.Material = if ok then mat else Enum.Material.SmoothPlastic
							m.Parent = folder
						end
					else
						local part = Farmland.make(p, at) :: BasePart
						part.CanCollide, part.CanQuery = false, false
						-- (Only what's big enough to throw a shadow that shows.)
						part.CastShadow = not def.look.open and def.beam == nil and p.t == nil and not low and math.max(p.w, p.h, p.d) > 4
						if p.light then
							count += 1
							if low and count % 2 == 0 then
								local l = part:FindFirstChildOfClass("PointLight")
								if l then
									l:Destroy()
								end
							end
						end
						part.Parent = folder
					end
					rest()
				end
			end
			for _, c in cars do
				local m = WorldLife.trafficCar(c.model, c.color)
				if m then
					m:PivotTo(frame * CFrame.new(c.x, c.y, c.z) * CFrame.Angles(0, c.yaw, 0))
					for _, d in m:GetDescendants() do
						if d:IsA("BasePart") then
							d.Anchored = true
							d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
							d.CastShadow = not low
						end
					end
					m.Parent = folder
				end
				rest()
			end
			for _, d in folder:GetDescendants() do
				if d:IsA("Light") then
					table.insert(lamps, { light = d, full = d.Brightness * def.look.lamps * LAMP })
					d.Brightness *= def.look.lamps * LAMP * FAINT
				end
				rest()
			end
			fx = effects(folder, def, rig, low, frame)
			if def.look.open then
				local d = math.min(def.look.fogEnd * 1.1, 1000)
				for k = 1, 6 do
					local p = anchor(folder, "FogWall")
					p.Size = Vector3.new(d * 2 + 4, d * 2 + 4, 2)
					p.Color = hex(def.look.fog)
					p.Material = Enum.Material.SmoothPlastic
					p.Transparency = 0
					walls[k] = p
				end
				shut(ORIGIN)
			end
			model.Parent = folder
			folder.Parent = workspace
		end)
		if not open then
			folder:Destroy()
		elseif not ok then
			open = false
			folder:Destroy()
			warn(`PrizeFilm {id}: {err}`)
			failed()
		else
			ready()
		end
	end)

	local function light()
		local look = def.look
		-- (Opened up a little while its lamps are still down, so it's as bright then as after.)
		Lighting.ExposureCompensation += look.lift + look.early * (1 - math.max(shown, 0))
		if look.phase then
			-- Its own hour, with the sun where the film wants it.
			local d = look.sunDir
			local flat = math.sqrt(d[1] * d[1] + d[3] * d[3])
			local low = math.deg(math.atan2(flat, d[2])) / 15
			-- (By night too: the game's moonlight comes from there, and once Roblox's own sun has set
			-- the sky and everything under it go black: see DayNight.)
			Lighting.ClockTime, Lighting.GeographicLatitude = 12 - low, 0
			Lighting.Brightness *= look.moon
			if look.night then
				-- (And a softer glow than the town's by night, or a white car's a blur.)
				Lighting.Ambient = Lighting.Ambient:Lerp(Color3.new(1, 1, 1), 0.12)
				Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(Color3.new(1, 1, 1), 0.12)
				local glow = Lighting:FindFirstChild("Glow") :: BloomEffect?
				if glow then
					glow.Intensity, glow.Threshold = 0.3, 1.5
				end
			end
			local air = Lighting:FindFirstChildOfClass("Atmosphere")
			if air and look.air then
				air.Density = look.air
			end
		else
			local d = look.sunDir
			Lighting.ClockTime = 12 - math.deg(math.atan2(math.sqrt(d[1] * d[1] + d[3] * d[3]), d[2])) / 15
			Lighting.GeographicLatitude = 0
			Lighting.ColorShift_Top = hex(look.sun)
		end
	end

	local function start()
		if playing or not open then
			return
		end
		playing = true
		local cam = workspace.CurrentCamera
		kept = { fov = cam.FieldOfView, kind = cam.CameraType, frozen = ClockShift.frozen, tropic = DayNight.tropic, indoor = DayNight.indoor, paused = TownCamera.isPaused() }
		TownCamera.setPaused(true, true)
		cam.CameraType = Enum.CameraType.Scriptable
		local look = def.look
		DayNight.film = true
		if look.phase then
			ClockShift.frozen = clock.nextPhaseAt(look.phase, SUMMER)
			DayNight.tropic = true
			DayNight.setIndoor(nil)
		else
			DayNight.setIndoor({
				ambient = hex(look.ambient),
				brightness = look.brightness,
				exposure = look.exposure,
				bloom = look.bloom,
				threshold = look.threshold,
				saturation = look.saturation,
				contrast = look.contrast,
				fog = hex(look.fog),
				fogStart = look.fogStart,
				fogEnd = look.fogEnd,
			})
		end
		local t, shot, since = -SETTLE, 0, 0
		local looks = CardDrive.looks(film)
		local warm, calm, held = 0, 0, 0
		local spot = vector.zero
		local cfs = table.create(#rig.parts)
		RunService:BindToRenderStep(step, Enum.RenderPriority.Camera.Value + 2, function(dt: number)
			-- (The HUD shows its own again as it updates, so it's put away every frame.)
			if hud then
				for _, c in hud:GetChildren() do
					if c:IsA("GuiObject") and c ~= keep and c.Name ~= "Toasts" and c.Visible then
						c.Visible = false
						hidden[c] = true
					end
				end
			end
			-- (All of it once, behind the still picture.)
			local peek = looks[warm // WARM + 1]
			if peek then
				warm += 1
			else
				if warm > 0 then
					warm, shot, spot = 0, 0, vector.zero
					looks = {}
					fx.clear()
				end
				-- (A stall holds the film rather than skipping it on.)
				t += math.min(dt, 0.1)
				since += dt
				if not rolling then
					calm = if dt < 0.045 then calm + 1 else 0
					held += dt
					rolling = t >= -0.1 and (calm >= CALM or held > SETTLE + LATEST)
					if not rolling then
						t = math.min(t, -0.1)
					end
				end
				if t >= film.time then
					t %= film.time
				end
			end
			-- (Held on its first frame until the set's lamps have come on.)
			local i, j, f = CardDrive.at(film, CardFilm.hold or if peek then (peek - 1) / CardDrive.FPS else math.max(t, 0))
			if film.shot[i] ~= shot then
				shot = film.shot[i]
				local far = vector.magnitude(film.car[i].p - spot)
				fx.cut(far > 30)
				if far > 120 and spot ~= vector.zero and not peek then
					since = 0
				end
			end
			swell(since)
			spot = film.car[i].p
			local body = frame * CardFilm.frame(film, i, j, f)
			for k, cf in CardFilm.pose(rig, film, i, j, f) do
				cfs[k] = frame * cf
			end
			workspace:BulkMoveTo(rig.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			fx.step(film.car[i], body, frame * v3(film.view[i].p))
			-- The camera, opened up so the card's window shows the film's own picture, and turned so
			-- what it aims at is in the window's middle.
			local a, b = film.view[i], film.view[j]
			local w = window()
			local view = cam.ViewportSize
			local th = math.tan(math.rad(mix(a.fov, b.fov, f)) / 2) * view.Y / math.max(1, w.h)
			cam.FieldOfView = math.clamp(math.deg(math.atan(th)) * 2, 1, 120)
			local focal = view.Y / 2 / math.tan(math.rad(cam.FieldOfView / 2))
			local at = CFrame.lookAt(v3(mix(a.p, b.p, f)), v3(mix(a.a, b.a, f)))
			local yaw = CFrame.Angles(0, math.atan((w.x + w.w / 2 - view.X / 2) / focal), 0)
			local pitch = CFrame.Angles(math.atan((w.y + w.h / 2 - view.Y / 2) / focal), 0, 0)
			cam.CFrame = frame * CFrame.new(at.Position) * yaw * at.Rotation * pitch * CFrame.Angles(0, 0, mix(a.tilt, b.tilt, f))
			cam.Focus = body
			shut(cam.CFrame.Position)
			light()
		end)
	end

	local function close()
		if not open then
			return
		end
		open = false
		if playing then
			playing = false
			RunService:UnbindFromRenderStep(step)
			for g in hidden do
				g.Visible = true
			end
			local cam = workspace.CurrentCamera
			local k = kept :: any
			cam.FieldOfView = k.fov
			cam.CameraType = k.kind
			ClockShift.frozen = k.frozen
			DayNight.tropic = k.tropic
			DayNight.film = false
			DayNight.setIndoor(k.indoor)
			if not k.paused then
				TownCamera.setPaused(false)
			end
		end
		folder:Destroy()
	end
	return {
		start = start,
		close = close,
		playing = function()
			return playing
		end,
		rolling = function()
			return rolling
		end,
	}
end

return CardFilm
