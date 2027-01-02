--!strict
-- The townsfolk's and road traffic's cars, up close and far off (client/TownLife, client/WorldLife).
--
-- Each is the game's real car model (Builder), so a car built before its meshes reached this player
-- has stand-in boxes; CarDetail.upgrade swaps it for the real thing once they're all in.
--
-- Level of detail, so a road full of cars stays smooth on a phone: once a car's small pieces
-- (lights, mirrors, badges, hubcaps, handles) would be only a couple of pixels on screen, they're
-- hidden and the car stops casting shadows. Close up, everything shows. It goes by size on screen,
-- not distance, so the town's camera (standing well back, zoomed in) still sees the whole car.
-- The road's traffic goes one further (CarDetail.far): a car only a few dozen pixels long is drawn as
-- its far shape (tools/models/far.mjs), a few hundred triangles in a handful of pieces.
--
-- The body rides on its springs (shared/Suspension): it dips as the car brakes for a light, squats
-- pulling away and rolls round a corner, over wheels that stay on the road; a motorbike leans in.
--
-- The wheels roll with the car's speed and the front ones steer (shared/Models/Wheels), but only
-- on cars near enough to show their detail.
--
-- Each car's layout (every piece relative to its pivot) is kept as first seen, and a car whose
-- pieces have come apart from its pivot is put back together before its wheels are placed. The
-- town's cars are the server's models moved here on the client, and an update from the server
-- can land some pieces back where the server has them: before, that left the body somewhere else
-- and the wheels on the road on their own.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Models = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models")
local Builder = require(Models:WaitForChild("Builder")) :: any
local Wheels = require(Models:WaitForChild("Wheels"))
local Suspension = require(ReplicatedStorage.Shared:WaitForChild("Suspension"))
local Paint = require(Models:WaitForChild("Paint")) :: any
local CarSignals = require(script.Parent:WaitForChild("CarSignals"))
local Screen = require(script.Parent:WaitForChild("Detail")) :: any

local CarDetail = {}

-- Pieces no bigger than this (studs, longest side, as built) count as small.
local SMALL = 1.6
-- Pixels a small piece spans on screen below which the car drops its detail, and above which it
-- gets it back (a gap, so it doesn't flicker at the edge).
local DROP, KEEP = 2.5, 3.2
-- The same for its far shape: below FAR it's drawn, above NEAR the real car is.
local FAR, NEAR = 4.5, 5.2

type Sway = { state: Suspension.State, last: CFrame, speed: number, ahead: number, side: number }

export type Detail = {
	model: Model,
	small: { BasePart },
	shadows: { BasePart },
	far: boolean,
	boxed: boolean,
	wheels: Wheels.Rig? | false, -- made the first time they turn (false: the car has none)
	parts: { BasePart }, -- every piece, and each relative to the pivot, as first seen
	rest: { CFrame },
	restScale: number,
	anchor: number, -- the biggest piece (the body), checked each frame
	sway: Sway?, -- its springs, while it's near enough to see them
	next: number, -- the next few pieces checked (a few each frame, round the car)
	whole: { BasePart }?, -- (with a far shape) the real car's pieces, and its far shape's
	shape: { BasePart }?,
	shaped: boolean, -- drawn as its far shape now
	foot: CarSignals.Feel, -- its foot on the brake, and its turn signals (client/CarSignals)
	blink: CarSignals.Blink,
	signal: number?, -- the side it's about to turn to (1 its right, -1 its left): set by whoever drives it
}

-- Sorts a freshly built car's pieces for CarDetail.lod. Call it before the car is scaled.
function CarDetail.track(model: Model): Detail
	local small, shadows = {}, {}
	local parts, rest = {}, {}
	local pivot = model:GetPivot()
	local anchor, biggest = 0, -1
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
			table.insert(rest, pivot:ToObjectSpace(d.CFrame))
			if d.Size.Magnitude > biggest then
				anchor, biggest = #parts, d.Size.Magnitude
			end
			local s = d.Size
			if math.max(s.X, s.Y, s.Z) <= SMALL then
				table.insert(small, d)
			end
			if d.CastShadow then
				table.insert(shadows, d)
			end
		end
	end
	return {
		model = model,
		small = small,
		shadows = shadows,
		far = false,
		boxed = Builder.boxed(model),
		wheels = nil,
		parts = parts,
		rest = rest,
		restScale = model:GetScale(),
		anchor = anchor,
		next = 1,
		whole = nil,
		shape = nil,
		shaped = false,
		foot = { on = false, still = 0, t = 0 },
		blink = CarSignals.blink(),
	}
end

-- Gives a car just tracked its far shape, if its meshes are here ("far:<car>"), in the car's own paint.
-- Call it before the car is scaled. The shape's pieces go last, so the car's own keep their places.
function CarDetail.far(d: Detail, id: string)
	local name = `far:{id}`
	if d.boxed or d.shape or not Builder.has(name) or not Builder.complete(name) then
		return
	end
	local m = Builder.build(name)
	if not m then
		return
	end
	local coat: BasePart? = nil
	for _, p in d.parts do
		if p:GetAttribute("Paint") then
			coat = p
			break
		end
	end
	local whole, shape = table.clone(d.parts), {}
	local pivot = d.model:GetPivot()
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			local rest = p.CFrame
			if coat and p:GetAttribute("Paint") then
				Paint.copyFinish(p, coat)
			end
			p.Name = "Far"
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
			p.CastShadow = false
			p.LocalTransparencyModifier = 1
			p.CFrame = pivot * rest
			p.Parent = d.model
			table.insert(shape, p)
			table.insert(d.parts, p)
			table.insert(d.rest, rest)
		end
	end
	m:Destroy()
	d.whole, d.shape = whole, shape
end

local function setFar(d: Detail, far: boolean)
	d.far = far
	for _, p in d.small do
		p.LocalTransparencyModifier = if far or d.shaped then 1 else 0
	end
	for _, p in d.shadows do
		p.CastShadow = not far and not d.shaped
	end
	if d.shape and d.shaped then
		for _, p in d.shape do
			p.CastShadow = not far
		end
	end
end

-- Draws a car as its far shape, or as itself again.
local function setShaped(d: Detail, shaped: boolean)
	d.shaped = shaped
	for _, p in d.shape :: { BasePart } do
		p.LocalTransparencyModifier = if shaped then 0 else 1
		p.CastShadow = shaped and not d.far
	end
	for _, p in d.whole :: { BasePart } do
		p.LocalTransparencyModifier = if shaped then 1 else 0
	end
	setFar(d, d.far)
end

-- The pieces of a car that are hidden for how far off it is.
function CarDetail.hidden(d: Detail): { BasePart }
	local out = {}
	for _, list in { if d.shaped then d.whole :: { BasePart } elseif d.far then d.small else {}, if d.shaped then {} else d.shape or {} } do
		for _, p in list do
			table.insert(out, p)
		end
	end
	return out
end

-- Shows and hides its pieces afresh, after something else (a fade) has had them.
function CarDetail.redraw(d: Detail)
	if d.shape then
		setShaped(d, d.shaped)
	else
		setFar(d, d.far)
	end
end

-- Shows or hides a car's small pieces for how far it is from the camera.
function CarDetail.lod(d: Detail, distance: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	-- Pixels a stud spans at that distance.
	local perStud = Screen.height() / (2 * math.max(distance, 1) * math.tan(math.rad(cam.FieldOfView) / 2))
	local px = SMALL * d.model:GetScale() * perStud
	if d.far and px > KEEP then
		setFar(d, false)
	elseif not d.far and px < DROP then
		setFar(d, true)
	end
	if d.shape then
		if d.shaped and px > NEAR then
			setShaped(d, false)
		elseif not d.shaped and px < FAR then
			setShaped(d, true)
		end
	end
end

-- A piece's place for the car standing at `pivot`, from its layout as first seen.
local function placeOf(d: Detail, pivot: CFrame, i: number, k: number): CFrame
	local r = d.rest[i]
	return pivot * (r - r.Position + r.Position * k)
end

-- Pieces checked each frame besides the body.
local CHECKS = 4

-- Puts a car's pieces back together round its pivot if they've come apart (see the top). Checks
-- the body and a few other pieces each frame, so any piece is looked at within a few frames.
local function settle(d: Detail, pivot: CFrame)
	local n = #d.parts
	if n == 0 then
		return
	end
	local k = d.model:GetScale() / d.restScale
	local function off(i: number): boolean
		local p = d.parts[i]
		return p.Parent ~= nil and (p.CFrame.Position - placeOf(d, pivot, i, k).Position).Magnitude > 0.5 * k + 0.05
	end
	local apart = off(d.anchor)
	for _ = 1, math.min(CHECKS, n) do
		if apart then
			break
		end
		local i = d.next
		d.next = i % n + 1
		-- A wheel is turned round its own middle, which doesn't move it, so it's checked too.
		apart = off(i)
	end
	if not apart then
		return
	end
	local list, cfs = {}, {}
	for i, p in d.parts do
		if p.Parent then
			table.insert(list, p)
			table.insert(cfs, placeOf(d, pivot, i, k))
		end
	end
	workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	-- Whatever the wheels had measured is off now too.
	if d.wheels then
		d.wheels = nil
	end
end

local FLIP = CFrame.Angles(0, math.pi, 0) -- car models face +Z, Suspension's cars -Z
-- Traffic speeds up and brakes gently: its springs show it more than the player's own car's do.
local SOFT = 1.2

-- Where a car's wheels stand and where its body is, for a car on the road at `pivot`: worked out from
-- how it moved since last time.
local function ride(d: Detail, pivot: CFrame, dt: number): (CFrame, CFrame)
	if d.far or d.shaped or d.boxed or dt <= 0 then
		d.sway = nil
		return pivot, pivot
	end
	local w = d.sway
	if not w then
		if not d.wheels then
			-- (Its wheels are found the first time they turn, a frame from now.)
			return pivot, pivot
		end
		local fresh: Sway = { state = Suspension.new(Wheels.spots(d.wheels)), last = pivot, speed = 0, ahead = 0, side = 0 }
		d.sway = fresh
		return pivot, pivot
	end
	local step = pivot.Position - w.last.Position
	local now, was = pivot.LookVector, w.last.LookVector
	w.last = pivot
	if step.Magnitude > 20 or now:Dot(was) < 0.8 then
		-- (Put somewhere else, or knocked spinning.)
		w.speed, w.ahead, w.side = 0, 0, 0
		w.state = Suspension.new(w.state.wheels)
		return pivot, pivot
	end
	-- (Its nose is +Z: against its LookVector.)
	local speed = -step:Dot(now) / dt
	local turn = (now.Z * was.X - now.X * was.Z) / dt -- to the right
	local ease = 1 - math.exp(-9 * dt)
	w.ahead += (math.clamp((speed - w.speed) / dt, -80, 80) - w.ahead) * ease
	w.side += (math.clamp(speed * turn, -80, 80) - w.side) * ease
	w.speed = speed
	Suspension.step(w.state, dt, { ahead = w.ahead * SOFT, side = w.side * (if w.state.bike then 1 else SOFT), y = 0, speed = speed })
	local stand = pivot * FLIP * Suspension.ground(w.state) * FLIP
	return stand, stand * FLIP * Suspension.body(w.state) * FLIP
end

-- Puts a car on the road at `pivot`, `distance` studs from the camera (call it each frame instead of
-- PivotTo): its detail, its body on its springs and its wheels rolling. Returns where it stands (a
-- motorbike's leaning into its bend), for whoever rides it.
function CarDetail.place(d: Detail, pivot: CFrame, distance: number?, dt: number): CFrame
	if distance then
		CarDetail.lod(d, distance)
	end
	local stand, body = ride(d, pivot, dt)
	d.model:PivotTo(body)
	if dt > 0 then
		local w = d.sway
		CarSignals.brake(d.model, w ~= nil and CarSignals.feel(d.foot, w.speed, w.ahead, dt))
		CarDetail.wheels(d, stand, dt, body)
		local p = d.parts[d.anchor]
		CarSignals.turn(d.blink, d.model, d.signal or 0, w ~= nil and p.Parent ~= nil, dt, p and p.CFrame * placeOf(d, CFrame.identity, d.anchor, d.model:GetScale() / d.restScale):Inverse())
	end
	return stand
end

-- Its brake lights and turn signals off: whoever drove it has got out.
function CarDetail.dark(d: Detail)
	d.signal = 0
	d.foot.on, d.foot.still, d.foot.t = false, 0, 0
	CarSignals.off(d.blink, d.model)
end
CarDetail.darkModel = function(model: Model)
	CarSignals.off(nil, model)
end

-- Rolls and steers a car's wheels for where it is now (call after moving it each frame, unless
-- CarDetail.place did). Cars too far off to show their detail are left be; a car the player has taken
-- isn't moving, so isn't called. First it makes sure the car is in one piece (`body` is where its body
-- stands, if that's not where its wheels do).
function CarDetail.wheels(d: Detail, pivot: CFrame, dt: number, body: CFrame?)
	settle(d, body or pivot)
	if d.far or d.shaped or d.boxed then
		if d.wheels then
			d.wheels.last = nil
		end
		return
	end
	if d.wheels and math.abs(d.model:GetScale() - d.wheels.scale) > 1e-3 then
		-- Grown or shrunk (fading in or out): rigged again at its new size.
		d.wheels = nil
	end
	if d.wheels == nil then
		-- (What it's built as: a city motorbike is its bike drawn without the rider, "bike:<id>".)
		local id = d.model:GetAttribute("Build") or d.model:GetAttribute("Model")
		-- Rigged from the car's layout as first seen, wheels straight.
		local k = d.model:GetScale() / d.restScale
		d.wheels = (type(id) == "string" and Wheels.rig(d.model, id, pivot, d.parts, function(i: number): CFrame
			return placeOf(d, pivot, i, k)
		end)) or false
	end
	if d.wheels then
		Wheels.follow(d.wheels, d.model, pivot, dt)
	end
end

-- Whether a car with stand-in boxes can now be built for real (all its meshes have arrived).
function CarDetail.ready(d: Detail): boolean
	return d.boxed and Builder.complete(d.model:GetAttribute("Model") :: string)
end

-- Puts `fresh` (a new build of the same car, tracked as `nd`) where the old one is, with its name,
-- attributes, size and place in the world, and drops the old one. Returns the new detail.
function CarDetail.swap(d: Detail, fresh: Model, nd: Detail): Detail
	local old = d.model
	fresh.Name = old.Name
	for k, v in old:GetAttributes() do
		fresh:SetAttribute(k, v)
	end
	if math.abs(fresh:GetScale() - old:GetScale()) > 1e-3 then
		fresh:ScaleTo(old:GetScale())
	end
	fresh:PivotTo(old:GetPivot())
	fresh.Parent = old.Parent
	old:Destroy()
	if d.far then
		setFar(nd, true)
	end
	if d.shaped and nd.shape then
		setShaped(nd, true)
	end
	return nd
end

return CarDetail
