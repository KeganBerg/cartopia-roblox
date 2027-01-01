--!strict
-- Driving in the wet (shared/WetLook has the numbers, client/TownWeather the weather). While the roads are
-- soaked or slushy, every tire on one throws up spray: a low breath of mist that hangs a moment behind the
-- wheel and drops that arc out of it, more the faster you go. Puddles lie along the roads, here and there,
-- filling as the rain goes on and drying up after it; a wheel through one throws a sheet of water out to
-- the side. Slush is greyer, heavier and lower. Nothing on a dry road, indoors, in the air, or in a race that puts
-- the weather away (Coast to Coast keeps it).
--
-- It all stays low and thrown out to the sides, thin enough to see through, so the road ahead is always
-- clear from this player's own chase camera and from a car following (as client/DustFx, client/DriftFx).
-- Other players' cars near enough to see do it too: client/OtherCars calls WetRoads.car for theirs.
--
-- A puddle is one unseen flat part with a drawn picture on it (tools/auratex/wet.mjs), from a pool moved
-- along with the player: nothing is made while driving. Where they lie is worked out, not sent.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: { [string]: { id: number, grid: number? } }
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local WetLook = require(Shared:WaitForChild("WetLook"))
local Wheels = require(Shared:WaitForChild("Models"):WaitForChild("Wheels")) :: any
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local TownCamera = require(script.Parent:WaitForChild("TownCamera")) :: any
local TownWeather = require(script.Parent:WaitForChild("TownWeather")) :: any

local WetRoads = {}

local LOOK = 0.1 -- seconds between looks at what's under a car's wheels
local NEAR, NEAR_LOW = 220, 100 -- another player's spray past this isn't drawn
local MOST, MOST_LOW = 5, 2 -- cars throwing spray at once, this player's own first
-- Puddles: how many at once, how far off they're drawn, and how many squares are looked at a frame.
local POOL, POOL_LOW = 26, 12
local FAR, FAR_LOW = 175, 95
local LOOKS = 4
local LIFT = 0.07 -- over the road, so it never flickers into it
local LEVEL = 0.16 -- how far from flat the road under one may be

local WATER = Color3.fromHex("#d3dce4")
local SLUSHY = Color3.fromHex("#d9dee5")
-- What lies in a puddle: the sky, a grey one while it's raining.
local POND, MELT = Color3.fromHex("#b4c4d4"), Color3.fromHex("#8f9baa")

local lowAt, lowWas = -math.huge, false
local function isLow(): boolean
	local now = os.clock()
	if now - lowAt > 2 then
		lowAt, lowWas = now, Detail.low()
	end
	return lowWas
end

local folder: Folder? = nil
local function getFolder(): Folder
	local f = folder
	if f and f.Parent then
		return f
	end
	local made = Instance.new("Folder")
	made.Name = "WetRoads"
	made.Parent = workspace
	folder = made
	return made
end

local function unseen(name: string, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = size
	return p
end

local function has(key: string): boolean
	local pic = AuraTextures[key]
	return pic ~= nil and pic.id ~= 0
end

-- ---- The road under something --------------------------------------------------------------------

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true
ray.IgnoreWater = false
local leftOut = -math.huge
local function leaveOutPeople(now: number)
	if now - leftOut < 2 then
		return
	end
	leftOut = now
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	ray.FilterDescendantsInstances = list
end

local function isRoad(hit: RaycastResult): boolean
	local on = hit.Instance
	if on == workspace.Terrain then
		return hit.Material == Enum.Material.Asphalt
	end
	return on.Name == "Asphalt" or on:GetAttribute("Road") == true
end

-- The road's height at a spot, or nil if what's there isn't one. (Its painted lines are thin pieces lying
-- on it: looked through.)
local function roadAt(x: number, y: number, z: number, reach: number): (number?, boolean)
	local from = Vector3.new(x, y, z)
	for _ = 1, 3 do
		local hit = workspace:Raycast(from, Vector3.new(0, -reach, 0), ray)
		if not hit then
			return nil, false
		end
		if isRoad(hit) then
			return if hit.Normal.Y > 0.985 then hit.Position.Y else nil, true
		end
		local on = hit.Instance
		if on == workspace.Terrain or not on:IsA("BasePart") or on.Size.Y > 0.3 then
			return nil, true
		end
		from = hit.Position - Vector3.new(0, on.Size.Y + 0.02, 0)
	end
	return nil, true
end

-- ---- Puddles -------------------------------------------------------------------------------------

type Wheel = { part: Part, jet: Attachment, mist: ParticleEmitter, drops: ParticleEmitter, sheet: ParticleEmitter?, on: boolean, y: number, inPuddle: boolean }
type Car = { wheels: { Wheel }, at: number, low: boolean, slush: number, mist: number, drops: number, seen: number, pace: number, share: number, cf: CFrame, amount: number }
local cars: { [string]: Car } = {}

-- What's known of a square: `y` where its puddle lies (nil: none here).
type Square = { p: WetLook.Puddle, y: number?, i: number, j: number, at: number, decal: number? }
type Pond = { part: Part, decal: Decal, square: Square?, shown: number, stirred: number }
local squares: { [string]: Square | false } = {}
local queue: { Square } = {} -- found, still to be looked at
local ponds: { Pond } = {}
local lying: { Square } = {} -- those with a puddle that's drawn
local lastI, lastJ = math.huge, math.huge

local function pond(i: number): Pond
	local got = ponds[i]
	if got and got.part.Parent then
		return got
	end
	local part = unseen("Puddle", Vector3.new(8, 0.05, 6))
	local d = Instance.new("Decal")
	d.Face = Enum.NormalId.Top
	d.Transparency = 1
	d.Parent = part
	part.Parent = getFolder()
	local made: Pond = { part = part, decal = d, square = nil, shown = 1, stirred = -math.huge }
	ponds[i] = made
	return made
end

local function look(s: Square, y: number): boolean
	local p = s.p
	local mid, found = roadAt(p.x, y + 7, p.z, 18)
	if not mid then
		return found
	end
	-- (Flat, and road all the way under it: not half on a verge, over a kerb or across a crossfall.)
	local c, sn = math.cos(p.turn), math.sin(p.turn)
	local low, high = mid, mid
	for k = 0, 3 do
		local u = if k == 0 then p.long * 0.44 elseif k == 1 then -p.long * 0.44 else 0
		local v = if k == 2 then p.wide * 0.44 elseif k == 3 then -p.wide * 0.44 else 0
		local h = roadAt(p.x + c * u + sn * v, mid + 1.5, p.z - sn * u + c * v, 3)
		if not h then
			return true
		end
		low, high = math.min(low, h), math.max(high, h)
	end
	if high - low > LEVEL then
		return true
	end
	-- (Rain doesn't fall under a bridge or in a tunnel.)
	if workspace:Raycast(Vector3.new(p.x, high + 1, p.z), Vector3.new(0, 70, 0), ray) then
		return true
	end
	s.y = high + LIFT
	return true
end

local function clearPuddles()
	if #lying == 0 and #queue == 0 and lastI == math.huge then
		return
	end
	table.clear(squares)
	table.clear(queue)
	table.clear(lying)
	lastI, lastJ = math.huge, math.huge
	for _, w in ponds do
		w.part:Destroy()
	end
	table.clear(ponds)
end

-- How far a car's spray hides what lies on the road at (x, z), 0..1: behind its back wheels, as far as it trails.
-- (Roblox would draw a puddle on top of the spray over it, so it fades out under one and comes back after.)
local function under(x: number, z: number): number
	local most = 0
	for _, c in cars do
		if c.amount > 0 then
			local at = c.cf:PointToObjectSpace(Vector3.new(x, c.cf.Position.Y, z))
			local behind = math.clamp((at.Z + 1) / 7, 0, 1) * math.clamp((40 - at.Z) / 10, 0, 1)
			most = math.max(most, behind * math.clamp((15 - math.abs(at.X)) / 5, 0, 1) * math.min(1, c.amount * 4))
		end
	end
	return most
end

local sortedAt = -math.huge
local function puddles(at: Vector3, road: WetLook.Road, now: number)
	local low = isLow()
	local far = if low then FAR_LOW else FAR
	local C = WetLook.CELL
	local i0, j0 = math.floor(at.X / C), math.floor(at.Z / C)
	if i0 ~= lastI or j0 ~= lastJ then
		lastI, lastJ = i0, j0
		local n = math.ceil(far / C)
		for i = i0 - n, i0 + n do
			for j = j0 - n, j0 + n do
				local key = `{i},{j}`
				if squares[key] == nil then
					local p = WetLook.puddle(i, j)
					local s: Square | false = if p then { p = p, y = nil, i = i, j = j, at = -1 } else false
					squares[key] = s
					if s then
						table.insert(queue, s)
					end
				end
			end
		end
		-- (Squares left well behind are forgotten.)
		for key, s in squares do
			local i, j = string.match(key, "^(-?%d+),(-?%d+)$")
			if math.abs((tonumber(i) :: number) - i0) > n + 2 or math.abs((tonumber(j) :: number) - j0) > n + 2 then
				squares[key] = nil
				if s then
					s.y = nil
					local q = table.find(queue, s)
					if q then
						table.remove(queue, q)
					end
				end
			end
		end
	end
	-- A few squares a frame, the longest waiting first; one with nothing under it yet (still coming in, or a
	-- car standing there) is looked at again.
	for _ = 1, math.min(LOOKS, #queue) do
		local s = table.remove(queue, 1) :: Square
		if now - s.at < 2 then
			table.insert(queue, s)
		else
			s.at = now
			if not look(s, at.Y) then
				table.insert(queue, s)
			end
		end
	end
	-- Which ones are drawn: the nearest, picked again a few times a second.
	if now - sortedAt > 0.25 then
		sortedAt = now
		local near: { { s: Square, d: number } } = {}
		for _, s in squares do
			if s and s.y then
				local d = math.sqrt((s.p.x - at.X) ^ 2 + (s.p.z - at.Z) ^ 2)
				if d < far and WetLook.filled(s.p, road.wet) > 0 then
					table.insert(near, { s = s, d = d })
				end
			end
		end
		table.sort(near, function(a, b)
			return a.d < b.d
		end)
		local most = if low then POOL_LOW else POOL
		table.clear(lying)
		-- (Fewer are drawn once the graphics go down.)
		for i = #ponds, most + 1, -1 do
			ponds[i].part:Destroy()
			ponds[i] = nil
		end
		local keep: { Pond? } = {}
		local fresh: { Square } = {}
		for n = 1, math.min(#near, most) do
			local s = near[n].s
			table.insert(lying, s)
			local mine: Pond? = nil
			for _, w in ponds do
				if w.square == s then
					mine = w
				end
			end
			if mine then
				table.insert(keep, mine)
			else
				table.insert(fresh, s)
			end
		end
		local n = 0
		for i = 1, most do
			local w = pond(i)
			if not table.find(keep, w) then
				n += 1
				local s = fresh[n]
				w.square = s
				if s then
					w.part.Size = Vector3.new(s.p.long, 0.05, s.p.wide)
					w.part.CFrame = CFrame.new(s.p.x, (s.y :: number) - 0.025, s.p.z) * CFrame.Angles(0, s.p.turn, 0)
					Pictures.set(w.decal, "Texture", AuraTextures[if s.p.kind == 1 then "puddle" else "puddletwo"].id)
				elseif w.shown ~= 1 then
					w.shown = 1
					w.decal.Transparency = 1
				end
			end
		end
	end
	local colour = POND:Lerp(MELT, road.slush)
	for _, w in ponds do
		local s = w.square
		if s then
			local d = math.sqrt((s.p.x - at.X) ^ 2 + (s.p.z - at.Z) ^ 2)
			local seen = WetLook.filled(s.p, road.wet) * math.clamp((far - d) / (far * 0.3), 0, 1)
			-- (Its water's thrown about a moment after a wheel's been through.)
			local calm = math.clamp((now - w.stirred) / 1.6, 0, 1)
			local t = 1 - 0.9 * seen * (0.45 + 0.55 * calm) * (1 - under(s.p.x, s.p.z))
			if math.abs(t - w.shown) > 0.02 or (t == 1 and w.shown ~= 1) then
				w.shown = t
				w.decal.Transparency = t
				w.decal.Color3 = colour
			end
		end
	end
end

-- The air a car drags along carries its spray with it: this much of its speed, so it trails out behind as one
-- plume, not a puff here and there where the tires were. (The mist is fixed to its wheel and blown back from
-- it, so it starts at the tire however fast the car goes; the drops fly free.)
local CARRY = 0.62
local OUT, RISE = 4, 5 -- studs a second out to the wheel's own side, and up
local BY, UP = 17, 13 -- the same out of a puddle

-- ---- Spray ---------------------------------------------------------------------------------------


-- Less spray is a thinner plume, never fewer puffs: with gaps between them they'd show one by one.
local function mistAt(share: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1 - 0.15 * share),
		NumberSequenceKeypoint.new(0.08, 1 - 0.3 * share),
		NumberSequenceKeypoint.new(0.45, 1 - 0.2 * share),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function misty(e: ParticleEmitter, low: boolean)
	e.Name = "Mist"
	if has("wetmist") then
		Pictures.set(e, "Texture", AuraTextures.wetmist.id)
	else
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	end
	-- (Roblox draws a particle twice as wide as its Size.)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.1, 0.2),
		NumberSequenceKeypoint.new(0.35, 2.6, 0.55),
		NumberSequenceKeypoint.new(1, 4.1, 0.75),
	})
	e.Transparency = mistAt(1)
	e.Lifetime = if low then NumberRange.new(0.35, 0.55) else NumberRange.new(0.5, 0.85)
	e.SpreadAngle = Vector2.new(6, 4)
	e.LockedToPart = true
	e.Drag = 1
	e.Acceleration = Vector3.new(0, -3, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-20, 20)
	e.ZOffset = 2.2 -- (drawn a little toward the camera, or the road cuts each puff off in a hard line)
end

local function droppy(e: ParticleEmitter)
	e.Name = "Drops"
	e.Texture = "rbxasset://textures/particles/forcefield_glow_main.dds"
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Squash = NumberSequence.new(1.1) -- (drawn long, the way it flies)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1, 0.05),
		NumberSequenceKeypoint.new(1, 0.07, 0.03),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.7, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(0.3, 0.5)
	e.SpreadAngle = Vector2.new(9, 7)
	e.Acceleration = Vector3.new(0, -42, 0)
	e.ZOffset = 0.6
end

-- The sheet out of a puddle: its picture stands on its foot, so it's thrown straight, never turned.
local function sheety(e: ParticleEmitter)
	e.Name = "Sheet"
	if has("watersheet") then
		Pictures.set(e, "Texture", AuraTextures.watersheet.id)
	end
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.1),
		NumberSequenceKeypoint.new(0.4, 3.5, 0.6),
		NumberSequenceKeypoint.new(1, 4.6, 0.7),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.25, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(0.34, 0.5)
	e.SpreadAngle = Vector2.new(5, 3)
	e.Acceleration = Vector3.new(0, -26, 0)
	e.ZOffset = 1.5
end

local function emitter(parent: Instance): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.Shape = Enum.ParticleEmitterShape.Box
	e.EmissionDirection = Enum.NormalId.Front
	e.LightInfluence = 1
	e.LightEmission = 0
	e.Parent = parent
	return e
end

local function wheel(low: boolean): Wheel
	local part = unseen("Spray", Vector3.new(0.9, 0.3, 0.9))
	local jet = Instance.new("Attachment") -- the way water flies off the tire
	jet.Name = "Jet"
	jet.Parent = part
	local mist, drops = emitter(part), emitter(jet)
	misty(mist, low)
	droppy(drops)
	local sheet: ParticleEmitter? = nil
	if has("watersheet") then
		local e = emitter(jet)
		sheety(e)
		sheet = e
	end
	part.Parent = getFolder()
	return { part = part, jet = jet, mist = mist, drops = drops, sheet = sheet, on = false, y = 0, inPuddle = false }
end

local function colours(c: Car, slush: number)
	c.slush = slush
	local colour = ColorSequence.new(WATER:Lerp(SLUSHY, slush))
	for _, w in c.wheels do
		w.mist.Color = colour
		w.drops.Color = colour
		-- (Lumps of slush, not beads of water.)
		w.drops.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1 + 0.08 * slush, 0.05 + 0.05 * slush),
			NumberSequenceKeypoint.new(1, 0.07 + 0.06 * slush, 0.03),
		})
		if w.sheet then
			w.sheet.Color = colour
		end
	end
end

local function still(c: Car)
	if c.mist ~= 0 or c.drops ~= 0 then
		c.mist, c.drops, c.amount = 0, 0, 0
		for _, w in c.wheels do
			w.mist.Rate, w.drops.Rate = 0, 0
		end
	end
end

-- Lets what's in the air fall before a car's spray is put away.
function WetRoads.drop(key: string)
	local c = cars[key]
	if not c then
		return
	end
	cars[key] = nil
	still(c)
	for _, w in c.wheels do
		task.delay(1, w.part.Destroy, w.part)
	end
end

-- Where a car's wheels stand, in its avatar's frame (nose towards -Z): back ones first, then the front,
-- which only splash through puddles.
local function spots(rig: any): { { x: number, z: number } }
	local list = table.clone(Wheels.backs(rig))
	if rig then
		for _, corner in rig.corners do
			if corner.front and #list < 4 then
				table.insert(list, { x = -corner.centre.X, z = -corner.centre.Z })
			end
		end
	end
	return list
end

local function splash(c: Car, w: Wheel, k: number)
	if w.sheet then
		w.sheet:Emit(if c.low then 1 else 2)
	end
	w.drops:Emit(math.round((if c.low then 5 else 12) * (0.4 + 0.6 * k)))
	w.mist:Emit(if c.low then 1 else 2)
end

-- One car this frame: `rig` its wheels if they're known, `cf` its avatar root, `dist` from the camera.
function WetRoads.car(key: string, rig: any, cf: CFrame, speed: number, dist: number)
	local road = TownWeather.road() :: WetLook.Road
	local k = WetLook.spray(speed)
	local low = isLow()
	local now = os.clock()
	local c = cars[key]
	if road.wet <= 0 or dist > (if low then NEAR_LOW else NEAR) then
		WetRoads.drop(key)
		return
	end
	if k <= 0 then
		if c then
			still(c)
			if now - c.seen > 6 then
				WetRoads.drop(key)
			end
		end
		return
	end
	local at = spots(rig)
	if c and (c.low ~= low or #c.wheels ~= #at or not c.wheels[1].part.Parent) then
		WetRoads.drop(key)
		c = nil
	end
	if not c then
		if key ~= "me" then
			local n = 0
			for other in cars do
				if other ~= "me" then
					n += 1
				end
			end
			if n >= (if low then MOST_LOW else MOST) - 1 then
				return
			end
		end
		local made: Car = { wheels = {}, at = 0, low = low, slush = -1, mist = 0, drops = 0, seen = now, pace = -1, share = -1, cf = cf, amount = 0 }
		for i = 1, #at do
			made.wheels[i] = wheel(low)
		end
		cars[key] = made
		c = made
	end
	local car = c :: Car
	car.seen = now
	if math.abs(road.slush - car.slush) > 0.08 then
		colours(car, road.slush)
	end
	local looking = now - car.at > LOOK
	if looking then
		car.at = now
		leaveOutPeople(now)
	end
	-- Thrown up off the tire and out to its own side, carried along behind the car.
	local backs = math.min(2, #at - (if #at > 2 then #at - 2 else 0))
	local amount = k * road.wet
	local pace = math.max(speed, 0) * CARRY + 6
	local back = math.max(speed - pace, 6)
	local newPace = math.abs(pace - car.pace) > 4
	if newPace then
		car.pace = pace
	end
	local thick = amount * (1 - 0.3 * road.slush)
	local many = 0.65 + 0.35 * thick
	local mist = math.round((if low then 34 else 90) * many)
	local share = math.round(thick / many * 25) / 25
	if share ~= car.share then
		car.share = share
		local thin = mistAt(share)
		for _, w in car.wheels do
			w.mist.Transparency = thin
		end
	end
	local drops = math.round((if low then 26 else 90) * amount)
	for i, w in car.wheels do
		local s = at[i]
		local spot = cf * Vector3.new(s.x, 0, s.z)
		if looking then
			local y = roadAt(spot.X, cf.Position.Y + 1, spot.Z, 8)
			w.on = y ~= nil
			if y then
				w.y = y
			end
		end
		local side = if math.abs(s.x) < 0.3 then 0 else math.sign(s.x)
		local through = false
		if w.on then
			for _, q in lying do
				if math.abs(q.p.x - spot.X) < 8 and math.abs(q.p.z - spot.Z) < 8 and WetLook.filled(q.p, road.wet) > 0.4 and WetLook.inside(q.p, spot.X, spot.Z) then
					through = true
					if not w.inPuddle then
						for _, p in ponds do
							if p.square == q then
								p.stirred = now
							end
						end
					end
					break
				end
			end
		end
		local fling = if through then BY else OUT
		local v = cf.LookVector * pace * (if through then 0.75 else 1) + cf.RightVector * side * fling * (0.5 + 0.5 * k) + Vector3.new(0, (if through then UP else RISE * (1 - 0.35 * road.slush)) * (0.5 + 0.5 * k), 0)
		local from = Vector3.new(spot.X, w.y + 0.35, spot.Z) + cf.RightVector * side * 0.35 - cf.LookVector * 0.5
		local trail = cf.LookVector * -back + cf.RightVector * side * OUT + Vector3.new(0, RISE * (1 - 0.35 * road.slush), 0)
		w.part.CFrame = CFrame.lookAt(from, from + trail)
		w.jet.CFrame = w.part.CFrame:ToObjectSpace(CFrame.lookAt(from, from + v))
		if newPace then
			w.mist.Speed, w.drops.Speed = NumberRange.new(back * 0.65, back * 1.3), NumberRange.new(pace * 0.8, pace * 1.2)
			if w.sheet then
				w.sheet.Speed = NumberRange.new(pace * 0.8, pace * 0.95)
			end
		end
		if through and not w.inPuddle then
			splash(car, w, k)
		end
		w.inPuddle = through
		if i <= backs then
			local m, d = if w.on then mist else 0, if w.on then drops else 0
			if w.mist.Rate ~= m then
				w.mist.Rate = m
			end
			if w.drops.Rate ~= d then
				w.drops.Rate = d
			end
		end
	end
	car.mist, car.drops = mist, drops
	car.cf, car.amount = cf, amount
end

-- One frame (tools/emulate/wetroads.luau steps it by hand).
function WetRoads.step()
	local road = TownWeather.road() :: WetLook.Road
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if road.wet <= 0 or not root then
		clearPuddles()
		for key in cars do
			WetRoads.drop(key)
		end
		return
	end
	local now = os.clock()
	if has("puddle") and has("puddletwo") and TownCamera.isWalking() then
		leaveOutPeople(now)
		puddles(root.CFrame.Position, road, now)
	else
		clearPuddles()
	end
	if CarDrive.isActive() then
		WetRoads.car("me", CarDrive.wheels(), root.CFrame, CarDrive.speed(), 0)
	else
		WetRoads.drop("me")
	end
end

function WetRoads.start()
	RunService.Heartbeat:Connect(WetRoads.step)
end

return WetRoads
