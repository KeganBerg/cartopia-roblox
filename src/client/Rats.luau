--!strict
-- The rats of the sewers under Velora (client/Sewer) and of Blackgull's halls (client/PrisonLife).

local AnimalMeshes = require(script.Parent.AnimalMeshes) :: any

local Rats = {}

-- A rat runs up and down a stretch of walkway: it trots, stops to sniff, turns round at the ends
-- and bolts from you, then ducks into a drain (fades out) and comes back later. Its feet stay on
-- the walkway, its speed eases, its tail sways.
export type Rat = {
	model: { BasePart }, -- its tail's links
	body: any, -- its sculpted body and head (client/AnimalMeshes)
	paws: { { set: any, at: CFrame, phase: number } },
	a: Vector3,
	b: Vector3,
	t: number,
	dir: number,
	yaw: number,
	speed: number,
	vel: number,
	wait: number,
	gone: number,
	fade: number,
	stride: number,
}
local TAIL_LINKS = 6
local TAIL_LINK = 0.36 -- studs each link
local TAIL_DROOP = { -0.5, -0.2, -0.04, 0, 0, 0 } -- each link's tilt down (radians)

function Rats.new(parent: Instance, a: Vector3, b: Vector3, seed: number): Rat
	local fur = if seed % 3 == 0 then "#5b4a42" elseif seed % 3 == 1 then "#4a403c" else "#6a5a50"
	local list: { BasePart } = {}
	-- The tail: rounded links, thick at the root and thin at the tip, joined end to end each
	-- frame by Rats.step.
	for k = 1, TAIL_LINKS do
		local d = 0.12 - (k - 1) * 0.014
		local p = Instance.new("Part")
		p.Name = "Tail"
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = Color3.fromHex("#d99a9a")
		p.Size = Vector3.new(d, d, TAIL_LINK * 1.35)
		p.CFrame = CFrame.new(a)
		p.Parent = parent
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		table.insert(list, p)
	end
	local paws = {}
	for _, s in { -1, 1 } do
		-- Feet: front and back on each side, scurrying in turn.
		for _, z in { 0.5, -0.55 } do
			table.insert(paws, { set = AnimalMeshes.set(parent, "rat", 1, nil, "paw"), at = CFrame.new(s * 0.29, 0, -z), phase = if (s < 0) == (z > 0) then 0 else math.pi })
		end
	end
	local r: Rat = { model = list, body = AnimalMeshes.set(parent, "rat", 1, { coat = fur }, "body head"), paws = paws, a = a, b = b, t = math.random(), dir = if seed % 2 == 0 then 1 else -1, yaw = 0, speed = 0, vel = 0, wait = math.random() * 2, gone = 0, fade = 0, stride = 0 }
	local h = (b - a).Unit * r.dir
	r.yaw = math.atan2(h.X, h.Z)
	return r
end

local function showRat(r: Rat, k: number)
	for _, p in r.model do
		p.Transparency = k
	end
	for _, b in r.body do
		b.part.LocalTransparencyModifier = k
	end
	for _, f in r.paws do
		for _, b in f.set do
			b.part.LocalTransparencyModifier = k
		end
	end
end

-- One frame of a rat's life. `me`: where you are.
function Rats.step(r: Rat, dt: number, clock: number, me: Vector3)
	if r.gone > 0 then
		r.gone -= dt
		if r.gone > 0 then
			return
		end
		-- Back out of a drain at one end, heading in.
		r.t = if math.random() < 0.5 then 0 else 1
		r.dir = if r.t == 0 then 1 else -1
		local h = (r.b - r.a).Unit * r.dir
		r.yaw = math.atan2(h.X, h.Z)
		r.speed = 0
		r.vel = 0
		r.wait = 0.6
		r.fade = -1
	end
	local span = (r.b - r.a).Magnitude
	local pos = r.a:Lerp(r.b, r.t)
	local flat = Vector3.new(me.X - pos.X, 0, me.Z - pos.Z)
	local scared = flat.Magnitude < 10 and math.abs(me.Y - pos.Y) < 8
	local want = 0
	if scared then
		-- Run away from you (along its stretch).
		local away = if (r.b - r.a):Dot(flat) > 0 then -1 else 1
		r.dir = away
		r.wait = 0
		want = 13
	elseif r.wait > 0 then
		r.wait -= dt
	else
		-- Scurry, stop and sniff, scurry on.
		want = 6
		if math.random() < dt * 0.45 then
			r.wait = 0.35 + math.random() * 1.1
		end
	end
	-- Turn to face where it's going before running (quick but not a snap).
	local h = (r.b - r.a).Unit * r.dir
	local goal = math.atan2(h.X, h.Z)
	local diff = (goal - r.yaw + math.pi) % (2 * math.pi) - math.pi
	r.yaw += diff * math.min(1, dt * (if scared then 14 else 7))
	-- It only runs the way it faces: turning round, it slows to a stop first (no sliding backwards).
	local facing = math.cos(diff)
	local target = if facing > 0.8 then r.dir * want else 0
	r.vel += (target - r.vel) * math.min(1, dt * (if scared then 12 else 7))
	r.speed = math.abs(r.vel)
	r.t = math.clamp(r.t + r.vel * dt / span, 0, 1)
	if (r.t <= 0 and r.dir < 0) or (r.t >= 1 and r.dir > 0) then
		if scared or math.random() < 0.35 then
			-- Into the drain at the end: fade out, back in a while.
			if r.fade == 0 then
				r.fade = 1
			end
		else
			r.dir = -r.dir
			r.wait = 0.3 + math.random() * 0.8
		end
	end
	-- Fading in or out.
	if r.fade > 0 then
		r.fade = math.max(0, r.fade - dt * 3)
		showRat(r, 1 - r.fade)
		if r.fade <= 0 then
			r.gone = 4 + math.random() * 6
			showRat(r, 1)
			return
		end
	elseif r.fade < 0 then
		r.fade = math.min(0, r.fade + dt * 3)
		showRat(r, -r.fade)
	end
	pos = r.a:Lerp(r.b, r.t)
	r.stride += r.speed * dt * 2.6
	local moving = math.clamp(r.speed / 4, 0, 1)
	local bob = math.abs(math.sin(r.stride)) * 0.05 * moving
	local sniff = if r.speed < 0.5 then math.sin(clock * 14) * 0.03 else 0
	local base = CFrame.new(pos) * CFrame.Angles(0, r.yaw, 0)
	-- The tail's links, each from the end of the one before (in the rat's space): a lazy swish
	-- when it's still, trailing straighter and quicker when it runs; it droops to the floor.
	local links: { CFrame } = {}
	local at = Vector3.new(0, 0.3 + bob, -0.78)
	local amp = 0.2 - moving * 0.11
	local turn = 0
	for k = 1, TAIL_LINKS do
		turn += math.sin(clock * (3 + r.speed * 0.7) - k * 0.85) * amp
		local link = CFrame.new(at) * CFrame.Angles(0, turn, 0) * CFrame.Angles(TAIL_DROOP[k] or 0, 0, 0)
		links[k] = link * CFrame.new(0, 0, -TAIL_LINK / 2)
		at = (link * CFrame.new(0, 0, -TAIL_LINK)).Position
		if at.Y < 0.06 then
			at = Vector3.new(at.X, 0.06, at.Z)
		end
	end
	local list, cfs = table.create(#r.model), table.create(#r.model)
	for k, p in r.model do
		table.insert(list, p)
		table.insert(cfs, base * links[k])
	end
	-- Its body and head (an animal's front is its -Z).
	local front = base * CFrame.Angles(0, math.pi, 0)
	AnimalMeshes.draw(r.body, front * CFrame.new(0, bob, 0), AnimalMeshes.bones("rat", 1, { nod = sniff * 4 - 0.06 * moving, look = if r.speed < 0.5 then math.sin(clock * 1.3 + r.stride) * 0.35 else 0 }), list, cfs)
	for _, f in r.paws do
		local ph = r.stride + f.phase
		AnimalMeshes.draw(f.set, front * CFrame.new(0, math.max(0, math.sin(ph)) * 0.08 * moving, -math.cos(ph) * 0.14 * moving) * f.at, nil, list, cfs)
	end
	workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

return Rats
