--!strict
-- Fire and crackle from the exhaust (shared/ExhaustPops says when and how big): lift off with the revs up
-- and the pipes crackle, change up flat out and they bang once. Out of each car's own pipes: every car's
-- real tips, and every exhaust mod's, are measured from its model (tools/models/exhausts.mjs,
-- Catalog.EXHAUSTS). A petrol car with no pipe to be seen only sounds; an electric one does nothing.
--
-- A pop is a tongue of flame down each pipe (two crossed-over beams: deep orange outside, a hot core), a
-- puff of fire you see from right behind, embers from the rarer cars and, for your own, a flicker of light
-- on the road. They hang on a piece of the car's body, so they ride its springs and lean by themselves; the
-- only work done while driving is while something burns. The sound is soft and round, one for each pop,
-- a little different every time (tools/audio/exhaustfx.py).
--
-- Your own car always; other players' near you, fewer on phones and low graphics (no embers, light or
-- cores there). Settings > Reduce flashing: one soft glow a lift, no light; Reduce motion: no embers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: { [string]: { id: number, grid: number? } }
local CarFeel = require(Shared:WaitForChild("CarFeel")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local EngineNote = require(Shared:WaitForChild("EngineNote")) :: any
local ExhaustPops = require(Shared:WaitForChild("ExhaustPops")) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local RollOdds = require(Shared:WaitForChild("RollOdds")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local EngineSound = require(script.Parent:WaitForChild("EngineSound")) :: any
local Motion = require(script.Parent:WaitForChild("Motion")) :: any
local Sfx = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Sfx")) :: any

local Exhaust = {}

local MOST = 4 -- pipes that burn at once on one car (a car with more takes turns)
local NEAR, NEAR_LOW = 130, 70 -- other players' cars: studs from the camera
local OTHERS, OTHERS_LOW = 5, 2 -- and how many of them at once
local STEP = 1 / 20 -- how often another car's engine is worked out
local POPS, SHIFTS = 6, 2 -- recordings of each

local rng = Random.new()
local function rand(): number
	return rng:NextNumber()
end

---------------------------------------------------------------------------------------------------
-- A car's pipes.

type Tip = {
	base: Attachment,
	far: Attachment,
	outer: Beam,
	core: Beam,
	puff: ParticleEmitter,
	sparks: ParticleEmitter?,
	r: number, -- the pipe's own radius, studs
	high: number, -- how far off the ground it is, studs
	slim: number, -- how much of its width it has room for, beside its neighbour
	born: number, -- when what's burning was lit (os.clock)
	life: number,
	force: number, -- 0: nothing burning
	wide: number, -- this flame's own share of the width and length
	long: number,
	calm: boolean,
}
export type Rig = {
	car: Instance,
	carId: string,
	level: number,
	look: any,
	tips: { Tip },
	at: BasePart?, -- the piece of the body they hang on
	scale: number,
	light: PointLight?,
	pitch: number,
	own: boolean,
	next: number, -- which pipe goes next (a car with more than MOST)
}

local burning: { [Tip]: Rig } = {}
local watching: RBXScriptConnection? = nil

-- What a car of this id has for an engine, as client/EngineSound hears it: its class and body ("ev" when it's
-- electric), and its level.
local function about(carId: string, hot: boolean): (any, number, string)
	local class, body, level = "compact", nil :: string?, 1
	pcall(function()
		local data = require(Shared:WaitForChild("Game"):WaitForChild("data")) :: any
		local def = data.carDef(carId)
		body = def and def.body
		local custom = (require(Shared:WaitForChild("CustomCars")) :: any).sound(carId)
		if custom then
			class, body = if custom == "electric" then "compact" else custom, if custom == "electric" then "ev" else nil
			level = ExhaustPops.customLevel(def and def.power, hot)
			return
		end
		class = (require(Shared:WaitForChild("Game"):WaitForChild("classes")) :: any).classOf(carId).id
		local tier = RollOdds.tierOf(carId)
		level = ExhaustPops.level(tier and RollOdds.rankOf(tier), def and def.power, hot)
	end)
	return EngineNote.profileOf(class, body), level, class
end

-- How low its pops sound: a big lazy V8 deep, a small quick engine higher.
local PITCH: { [string]: number } = { compact = 1.08, oddball = 1.04, muscle = 0.88, sport = 1.06, super = 1.12, offroad = 0.84 }

-- The exhaust mod this car wears, if any.
local function fitted(car: Instance, carId: string): (string?, boolean)
	local own = (Catalog.EXHAUSTS or {})[carId] or {}
	for _, d in car:GetChildren() do
		local mod = d.Name:match("^Mod (.+)$")
		if mod and own[mod] then
			return mod, mod == "flamepipes"
		end
	end
	return nil, false
end

-- A piece of the car's body to hang on (never a wheel or a brake, which turn), and where the car's middle on
-- the ground lies from it: worked out from where the piece stands in the model as drawn, so neither the
-- springs, the lean nor a lifted stance has to be known.
local function body(car: Instance, carId: string): (BasePart?, CFrame?, number)
	local parts = Catalog.MODELS[carId]
	if not parts then
		return nil, nil, 1
	end
	local skip: { [number]: boolean } = {}
	for _, list in { (Catalog.WHEELS or {})[carId] or {}, (Catalog.BRAKES or {})[carId] or {} } do
		for _, i in list do
			skip[i] = true
		end
	end
	local best: BasePart?, bestI, bestSize = nil, 0, 0
	for i, p in parts do
		local size = p[9] * p[10] * p[11]
		if not skip[i] and size > bestSize then
			local part = car:FindFirstChild(tostring(i))
			if part and part:IsA("BasePart") then
				best, bestI, bestSize = part, i, size
			end
		end
	end
	if not best then
		return nil, nil, 1
	end
	local p = parts[bestI]
	local rest = CFrame.new(p[2], p[3], p[4], p[5], p[6], p[7], p[8])
	if p[1] == "m" and best:IsA("MeshPart") then
		-- (Roblox's import turns every mesh half round: Models/Builder.)
		rest *= CFrame.Angles(0, math.pi, 0)
	end
	return best, rest:Inverse(), best.Size.X / p[9]
end

local function picture(inst: Instance, name: string): boolean
	local pic = AuraTextures[name]
	if not pic or pic.id == 0 then
		return false
	end
	Pictures.set(inst, "Texture", pic.id)
	return true
end

local function seq(...: any): NumberSequence
	local keys = {}
	for _, k in { ... } do
		table.insert(keys, NumberSequenceKeypoint.new(k[1], k[2], k[3] or 0))
	end
	return NumberSequence.new(keys)
end

local function beam(a: Attachment, b: Attachment, colors: ColorSequence, z: number): Beam
	local e = Instance.new("Beam")
	e.Attachment0, e.Attachment1 = a, b
	e.FaceCamera = true
	e.Segments = 1
	e.LightEmission, e.LightInfluence = 0.85, 0
	e.Brightness = 0.85
	e.TextureMode = Enum.TextureMode.Stretch
	e.TextureLength, e.TextureSpeed = 1, 0
	e.Color = colors
	e.Transparency = NumberSequence.new(0.05)
	e.ZOffset = z
	e.Width0, e.Width1 = 0, 0
	e.Enabled = false
	return e
end

local function drop(rig: Rig)
	for _, t in rig.tips do
		burning[t] = nil
		t.base:Destroy()
		t.far:Destroy()
	end
	rig.tips = {}
	if rig.light then
		local holder = rig.light.Parent
		if holder then
			holder:Destroy()
		end
		rig.light = nil
	end
end
Exhaust.drop = drop

-- Fits a car's pipes. own: your own car (all of it); others burn plainer.
function Exhaust.fit(car: Instance, carId: string, own: boolean): (Rig?, any)
	local mod, hot = fitted(car, carId)
	local profile, level, class = about(carId, hot)
	if profile.electric or ExhaustPops.SILENT[carId] then
		return nil, profile
	end
	local all = (Catalog.EXHAUSTS or {})[carId] or {}
	local list = ExhaustPops.tips(all[mod or "stock"], Vector3.new)
	local on, back, scale = body(car, carId)
	local look = ExhaustPops.LEVELS[level]
	local rig: Rig = { car = car, carId = carId, level = level, look = look, tips = {}, at = on, scale = scale, light = nil, pitch = PITCH[class] or 1, own = own, next = 1 }
	if not (on and back) or #list == 0 or not (AuraTextures.backfire and AuraTextures.backfire.id ~= 0) then
		return rig, profile
	end
	local low = Detail.low()
	local colors = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex(look.root)),
		ColorSequenceKeypoint.new(0.35, Color3.fromHex(look.mid)),
		ColorSequenceKeypoint.new(1, Color3.fromHex(look.tip)),
	})
	local hotColors = ColorSequence.new(Color3.fromHex(look.core), Color3.fromHex(look.mid))
	local middle = Vector3.zero
	for k, e in list do
		local at, out = e.at, e.out
		-- (Pipes side by side share the room, or their fire runs into one white blob.)
		local slim = 1
		for j, other in list do
			if j ~= k then
				slim = math.min(slim, math.max(0.62, (other.at - at).Magnitude * 0.8 / look.wide))
			end
		end
		local up = if math.abs(out.Y) > 0.95 then Vector3.zAxis else Vector3.yAxis
		local cf = (back :: CFrame) * CFrame.lookAt(at, at + out, up)
		cf = cf - cf.Position + cf.Position * scale
		-- (Lit just inside the pipe, so the fire fills its mouth.)
		cf *= CFrame.new(0, 0, ExhaustPops.INSIDE)
		local base, far = Instance.new("Attachment"), Instance.new("Attachment")
		base.Name, far.Name = "Exhaust", "ExhaustEnd"
		base.CFrame, far.CFrame = cf, cf
		base.Parent, far.Parent = on, on
		-- (Where its light goes: the middle of them all, part of the way down the flames and a little up.)
		middle += (cf * CFrame.new(0, 0, -0.5 * look.long)).Position + (back :: CFrame):VectorToWorldSpace(Vector3.yAxis)
		local outer = beam(base, far, colors, 0)
		picture(outer, "backfire")
		outer.Parent = base
		local core = beam(base, far, hotColors, 0.05)
		core.Brightness = 1
		picture(core, "backfire")
		core.Parent = base
		-- What you see from right behind, looking down the pipe.
		local puff = Instance.new("ParticleEmitter")
		puff.Name = "Puff"
		picture(puff, "backflare")
		puff.LockedToPart = true
		puff.ZOffset = 0.9 -- (in front of the pipe's own rim, which would show as a dark hole in it)
		puff.Rate = 0
		puff.Enabled = false
		puff.EmissionDirection = Enum.NormalId.Front
		puff.Speed = NumberRange.new(2 * look.long, 3 * look.long)
		puff.SpreadAngle = Vector2.zero
		puff.Rotation = NumberRange.new(0, 360)
		puff.LightEmission, puff.LightInfluence = 0.8, 0
		puff.Brightness = 0.75
		puff.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex(look.root)),
			ColorSequenceKeypoint.new(0.25, Color3.fromHex(look.mid)),
			ColorSequenceKeypoint.new(1, Color3.fromHex(look.tip)),
		})
		puff.Transparency = seq({ 0, 0.45 }, { 0.5, 0.6 }, { 1, 1 })
		puff.Parent = base
		local sparks: ParticleEmitter? = nil
		if own and not low and look.sparks > 0 then
			local s = Instance.new("ParticleEmitter")
			s.Name = "Embers"
			if picture(s, "spark") then
				s.Rate = 0
				s.Enabled = false
				s.EmissionDirection = Enum.NormalId.Front
				s.Speed = NumberRange.new(7, 20)
				s.SpreadAngle = Vector2.new(24, 24)
				s.Lifetime = NumberRange.new(0.25, 0.6)
				s.Acceleration = Vector3.new(0, -26, 0)
				s.Drag = 1.5
				s.VelocityInheritance = 0.75
				s.Size = seq({ 0, 0.16, 0.06 }, { 1, 0.03 })
				s.LightEmission, s.LightInfluence = 1, 0
				s.Brightness = 2.5
				s.Color = ColorSequence.new(Color3.fromHex("#fff0c8"), Color3.fromHex(look.tip))
				s.Transparency = seq({ 0, 0 }, { 0.7, 0.2 }, { 1, 1 })
				s.Parent = base
				sparks = s
			else
				s:Destroy()
			end
		end
		table.insert(rig.tips, { base = base, far = far, outer = outer, core = core, puff = puff, sparks = sparks, r = e.r * scale, high = at.Y * scale, slim = slim, born = 0, life = 0, force = 0, wide = 1, long = 1, calm = false })
	end
	if own and not low then
		-- One light for all its pipes, so it falls evenly on the road and the bumper.
		local holder = Instance.new("Attachment")
		holder.Name = "ExhaustLight"
		holder.Position = middle / #list
		holder.Parent = on
		local lamp = Instance.new("PointLight")
		lamp.Name = "ExhaustLight"
		lamp.Shadows = false
		lamp.Range = 7 + 1.5 * look.long
		lamp.Color = Color3.fromHex(look.mid)
		lamp.Brightness = 0
		lamp.Enabled = false
		lamp.Parent = holder
		rig.light = lamp
	end
	return rig, profile
end

---------------------------------------------------------------------------------------------------
-- Burning.

-- One frame of everything alight; stops itself once it's all out.
local function burn()
	local now = os.clock()
	local lights: { [Rig]: number } = {}
	for t, rig in burning do
		local k = (now - t.born) / t.life
		if k >= 1 or not t.base.Parent then
			t.force = 0
			t.outer.Enabled, t.core.Enabled = false, false
			burning[t] = nil
			lights[rig] = lights[rig] or 0
			continue
		end
		local a = (if t.calm then ExhaustPops.calmShape(k) else ExhaustPops.shape(k)) * t.force
		local look = rig.look
		-- It never starts wider than about the pipe it's coming out of.
		local long = look.long * rig.scale / 0.8 * t.long * (0.35 + 0.65 * a)
		local wide = look.wide * rig.scale / 0.8 * t.wide * (0.3 + 0.7 * a)
		t.far.CFrame = t.base.CFrame * CFrame.new(0, 0, -long)
		t.outer.Width0, t.outer.Width1 = wide, wide
		t.core.Width0, t.core.Width1 = wide * 0.45, wide * 0.36
		-- (It thins away at the end rather than going out in one frame.)
		local clear = 0.05 + 0.9 * math.max(0, 1 - a / math.max(0.01, t.force) * 1.8)
		if t.calm then
			clear = 1 - 0.75 * a
		end
		t.outer.Transparency = NumberSequence.new(clear)
		t.core.Transparency = NumberSequence.new(math.min(1, clear + 0.25))
		lights[rig] = math.max(lights[rig] or 0, if t.calm then 0 else a)
	end
	for rig, a in lights do
		local lamp = rig.light
		if lamp then
			lamp.Enabled = a > 0
			lamp.Brightness = rig.look.light * a
		end
	end
	if next(burning) == nil and watching then
		watching:Disconnect()
		watching = nil
	end
end
Exhaust.burn = burn

local function light(rig: Rig, t: Tip, force: number, calm: boolean)
	t.born = os.clock()
	t.calm = calm
	t.life = if calm then ExhaustPops.CALM_LIFE else ExhaustPops.LIFE * (0.75 + 0.4 * force) * (0.9 + 0.2 * rand())
	t.force = if calm then ExhaustPops.CALM_FORCE else force
	t.long, t.wide = 0.8 + 0.3 * rand(), (0.85 + 0.3 * rand()) * t.slim
	t.outer.Enabled = true
	t.core.Enabled = not calm and (rig.own or not Detail.low())
	burning[t] = rig
	local size = rig.look.wide * rig.scale / 0.8 * (0.55 + 0.45 * force) * (if calm then 0.8 else 1)
	-- (Roblox draws it twice as wide as this: never so big that the road cuts it off in a line.)
	size = math.min(size * 0.85 * t.slim, t.high * 1.15)
	t.puff.Lifetime = NumberRange.new(t.life * 0.85, t.life)
	t.puff.Size = seq({ 0, size * 0.45 }, { if calm then 0.5 else 0.2, size }, { 1, size * 0.55 })
	t.puff.Transparency = if calm then seq({ 0, 1 }, { 0.5, 0.45 }, { 1, 1 }) else seq({ 0, 0.45 }, { 0.5, 0.6 }, { 1, 1 })
	t.puff:Emit(1)
	if t.sparks and not calm and not Motion.reduced() then
		local n = math.floor(rig.look.sparks * force / math.min(MOST, #rig.tips) + rand())
		if n > 0 then
			t.sparks:Emit(n)
		end
	end
	if not watching then
		watching = RunService.PreRender:Connect(burn)
	end
end

local lastSound: { [string]: number } = {}
local lastCalm = -math.huge
-- A pop goes off: kind and force from ExhaustPops.step. loud: 0..1 more for a car further off.
function Exhaust.pop(rig: Rig, pop: any, loud: number?)
	if not rig.car.Parent then
		return
	end
	-- The sound: never the one just heard.
	local shift = pop.kind == "shift"
	local family = if shift then "exhaust-shift" else "exhaust-pop"
	local count = if shift then SHIFTS else POPS
	local n = rng:NextInteger(1, count)
	if lastSound[family] == n then
		n = n % count + 1
	end
	lastSound[family] = n
	local volume = (0.45 + 0.55 * pop.force) * (0.75 + 0.06 * rig.level) * (loud or 1)
	Sfx.play(`{family}-{n}`, {
		volume = volume,
		speed = rig.pitch * (0.93 + 0.14 * rand()) * (1.04 - 0.08 * pop.force),
		at = if rig.own then nil else rig.at,
	})
	if #rig.tips == 0 then
		return
	end
	local calm = Motion.calmFlash()
	if calm then
		-- One soft glow for the lot of them.
		local now = os.clock()
		if now - lastCalm < ExhaustPops.REST then
			return
		end
		lastCalm = now
	end
	-- A shift (or a strong one) lights every pipe; a crackle hops from one to another.
	local tips = rig.tips
	local many = if shift or calm or pop.force > 0.85 then math.min(MOST, #tips) else math.max(1, math.min(MOST, math.ceil(#tips / 2)))
	for k = 1, many do
		local t = tips[(rig.next + k - 2) % #tips + 1]
		light(rig, t, pop.force * (if k == 1 then 1 else 0.8 + 0.2 * rand()), calm)
	end
	rig.next = (rig.next + many - 1) % #tips + 1
end

---------------------------------------------------------------------------------------------------
-- Your own car: its revs, gears and throttle as client/EngineSound works them out.

local mine: Rig? = nil
local mineFrom: Instance? = nil
local mineId: string? = nil
local mineState = ExhaustPops.new()

local function own(model: string?, note: any, profile: any, throttle: number, speed: number, dt: number)
	if not model or profile.electric then
		return
	end
	local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
	-- (Its drawn copy is made afresh when parts of it arrive or change.)
	local car = CarDrive.drawn()
	if car ~= mineFrom or model ~= mineId then
		if mine then
			drop(mine)
		end
		mine, mineFrom, mineId = nil, car, model
		if car then
			mine = (Exhaust.fit(car, model, true))
		end
	end
	local rig = mine
	if not rig then
		return
	end
	local pop = ExhaustPops.step(mineState, dt, rig.level, EngineNote.rev(profile, note.rpm), throttle, note.shifted, speed, rand)
	if pop then
		Exhaust.pop(rig, pop)
	end
end
Exhaust.own = own

---------------------------------------------------------------------------------------------------
-- Other players' cars close by, their engines read off how they move.

type Other = { rig: Rig?, car: Instance, carId: string, profile: any, note: any, state: any, throttle: number, top: number, pos: Vector3, speed: number, accel: number }
local others: { [Player]: Other } = {}

local function forget(player: Player)
	local o = others[player]
	if o then
		if o.rig then
			drop(o.rig)
		end
		others[player] = nil
	end
end

function Exhaust.others(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local eye = cam.CFrame.Position
	local low = Detail.low()
	local near, most = if low then NEAR_LOW else NEAR, if low then OTHERS_LOW else OTHERS
	local count = 0
	for _, player in Players:GetPlayers() do
		if player == Players.LocalPlayer then
			continue
		end
		local character = player.Character
		local car = character and character:FindFirstChild("Car")
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local carId = car and car:GetAttribute("Model")
		local away = root and (root.CFrame.Position - eye).Magnitude or math.huge
		local o = others[player]
		if not (car and root) or type(carId) ~= "string" or away > near * (if o then 1.2 else 1) or count >= most then
			forget(player)
			continue
		end
		count += 1
		local pos = (root :: BasePart).CFrame.Position
		if not o or o.car ~= car or o.carId ~= carId or (o.rig and o.rig.at and not o.rig.at.Parent) then
			forget(player)
			local rig, profile = Exhaust.fit(car :: Instance, carId, false)
			o = { rig = rig, car = car :: Instance, carId = carId, profile = profile, note = EngineNote.new(profile), state = ExhaustPops.new(), throttle = 0, top = CarFeel.tune((car :: Instance):GetAttribute("PI")).top, pos = pos, speed = 0, accel = 0 }
			others[player] = o
			continue
		end
		local c = o :: Other
		if not c.rig then
			continue
		end
		-- (Smoothed: another player's car comes in network-sized steps.)
		local moved = pos - c.pos
		c.pos = pos
		local v = Vector3.new(moved.X, 0, moved.Z):Dot((root :: BasePart).CFrame.LookVector) / dt
		if math.abs(v) > c.top * 2.5 then
			c.speed, c.accel, c.throttle = 0, 0, 0 -- (put somewhere else)
			continue
		end
		local was = c.speed
		c.speed += (v - c.speed) * (1 - math.exp(-dt / 0.12))
		c.accel += ((c.speed - was) / dt - c.accel) * (1 - math.exp(-dt / 0.15))
		c.throttle = ExhaustPops.guess(c.throttle, c.accel, c.speed, c.top)
		c.note = EngineNote.step(c.note, c.profile, dt, c.speed, c.top, c.throttle)
		local pop = ExhaustPops.step(c.state, dt, c.rig.level, EngineNote.rev(c.profile, c.note.rpm), c.throttle, c.note.shifted, c.speed, rand)
		if pop then
			Exhaust.pop(c.rig, pop, 0.8)
		end
	end
	for player in others do
		if player.Parent ~= Players then
			forget(player)
		end
	end
end

function Exhaust.start()
	EngineSound.heard = own
	Players.PlayerRemoving:Connect(forget)
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since >= STEP then
			Exhaust.others(math.min(since, 0.1))
			since = 0
		end
	end)
end

return Exhaust
