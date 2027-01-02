--!strict
-- Ragdolls (Kegan, 2026-12-14): a townsperson's figure (client/TownLife) knocked flying by the
-- player's car goes limp and tumbles with Roblox's own physics, then lies where it lands.
--
-- A figure is drawn as many small parts, each on one of nine bones (TownLife.pose). For a ragdoll
-- each bone gets an invisible body (the hips ride on the torso's): eight solid boxes that collide
-- with the ground and walls, joined at the neck, shoulders, hips and knees by ball sockets that
-- only bend so far. The figure's parts are welded to their bone's body, so they tumble with it.
-- The parts are this player's own (made on their client), so the physics runs on their client:
-- nobody else sees it, as nobody else sees this player's townspeople.
--
--   Ragdoll.knock(fig, bones, velocity, spin)  the figure (posed this frame with `bones`) goes limp
--                                              and flies off at `velocity`
--   Ragdoll.where(r)                           its torso: where it is now
--   Ragdoll.still(r, dt)                       true once it's lain still a moment
--   Ragdoll.parts(r)                           each figure part's place now (to ease it back up)
--   Ragdoll.stop(r)                            back to an ordinary figure (parts anchored again)

local Players = game:GetService("Players")

local Ragdoll = {}

-- The figure's bones (client/TownLife): hips, torso, head, thighs, shins, arms.
local HIPS, TORSO, HEAD, THIGH_L, THIGH_R, SHIN_L, SHIN_R, ARM_L, ARM_R = 1, 2, 3, 4, 5, 6, 7, 8, 9
local SKIRT = 10 -- (hangs from the hips; a sitting figure's lap, the one after, is hidden on anyone standing)

export type Ragdoll = {
	bodies: { [number]: BasePart },
	bits: { { part: BasePart, bone: number, off: CFrame } },
	stuff: { Instance }, -- welds, sockets, attachments, bodies: cleared by stop()
	calm: number,
	age: number,
}

local function body(size: Vector3, cf: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = "RagdollBody"
	p.Size = size
	p.CFrame = cf
	p.Transparency = 1
	p.CanCollide = true
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Anchored = false
	-- Light and a little bouncy, with a good grip: it tumbles and slides to a stop, not rolling on.
	p.CustomPhysicalProperties = PhysicalProperties.new(0.6, 0.9, 0.15, 1, 1)
	p.Parent = parent
	return p
end

-- A ball socket at world point `at` between bodies a and b, its cone round `down` (the way the
-- limb hangs), opening `cone` degrees, twisting `twist` either way.
local function socket(a: BasePart, b: BasePart, at: Vector3, down: Vector3, cone: number, twist: number, out: { Instance })
	local look = CFrame.lookAt(at, at + down) -- (its -z along the limb)
	-- An attachment's axis is its x: turned so x runs down the limb.
	local frame = look * CFrame.Angles(0, math.pi / 2, 0)
	local a0 = Instance.new("Attachment")
	a0.CFrame = a.CFrame:ToObjectSpace(frame)
	a0.Parent = a
	local a1 = Instance.new("Attachment")
	a1.CFrame = b.CFrame:ToObjectSpace(frame)
	a1.Parent = b
	local s = Instance.new("BallSocketConstraint")
	s.Attachment0 = a0
	s.Attachment1 = a1
	s.LimitsEnabled = true
	s.UpperAngle = cone
	s.TwistLimitsEnabled = true
	s.TwistLowerAngle = -twist
	s.TwistUpperAngle = twist
	s.Restitution = 0
	s.Parent = a
	table.insert(out, a0)
	table.insert(out, a1)
	table.insert(out, s)
end

-- The figure `fig` (TownLife.figure) posed with `bones` (TownLife.pose's) goes limp, flying off
-- at `velocity` (studs a second) and turning at `spin` (radians a second).
function Ragdoll.knock(fig: any, bones: { CFrame }, velocity: Vector3, spin: Vector3): Ragdoll
	local K = fig.k :: number
	local THIGH, SHIN = fig.thigh :: number, fig.shin :: number -- (the body style's own legs)
	local stuff: { Instance } = {}
	local parent = fig.model :: Instance
	local bodies: { [number]: BasePart } = {}
	local torso = bones[TORSO]
	-- Torso (with the hips): from the seat to the shoulders.
	bodies[TORSO] = body(Vector3.new(0.2, 0.34, 0.13) * K, torso * CFrame.new(0, 0.14 * K, 0), parent)
	bodies[HEAD] = body(Vector3.new(0.17, 0.18, 0.17) * K, bones[HEAD] * CFrame.new(0, (if fig.human then 0.06 else 0) * K, 0), parent)
	for i, s in { -1, 1 } do
		local thigh, shin, arm = bones[3 + i], bones[5 + i], bones[7 + i]
		bodies[3 + i] = body(Vector3.new(0.1, THIGH, 0.1) * K, thigh * CFrame.new(0, -THIGH / 2 * K, 0), parent)
		bodies[5 + i] = body(Vector3.new(0.065, SHIN + 0.03, 0.08) * K, shin * CFrame.new(0, -(SHIN + 0.03) / 2 * K, 0.004 * K), parent)
		bodies[7 + i] = body(Vector3.new(0.085, 0.24, 0.085) * K, arm * CFrame.new(0, -0.11 * K, 0), parent)
		table.insert(stuff, bodies[3 + i])
		table.insert(stuff, bodies[5 + i])
		table.insert(stuff, bodies[7 + i])
		-- Hip, knee and shoulder.
		local hip = bones[HIPS] * CFrame.new(s * fig.hx * K, 0, 0)
		socket(bodies[TORSO], bodies[3 + i], hip.Position, -torso.UpVector, 75, 25, stuff)
		local knee = thigh * CFrame.new(0, -THIGH * K, 0)
		socket(bodies[3 + i], bodies[5 + i], knee.Position, -thigh.UpVector, 70, 10, stuff)
		local sh = torso * CFrame.new(s * fig.sx * K, fig.sy * K, 0)
		socket(bodies[TORSO], bodies[7 + i], sh.Position, -torso.UpVector, 110, 45, stuff)
	end
	table.insert(stuff, bodies[TORSO])
	table.insert(stuff, bodies[HEAD])
	local neck = torso * CFrame.new(0, (fig.neck - (if fig.human then 0 else 0.03)) * K, 0)
	socket(bodies[TORSO], bodies[HEAD], neck.Position, torso.UpVector, 35, 40, stuff)
	-- The bodies don't knock into each other where they join; nor into the player's own avatar
	-- (their car), which would shove it about.
	local list: { BasePart } = {}
	for _, b in bodies do
		table.insert(list, b)
	end
	for i = 1, #list do
		for j = i + 1, #list do
			local nc = Instance.new("NoCollisionConstraint")
			nc.Part0 = list[i]
			nc.Part1 = list[j]
			nc.Parent = list[i]
			table.insert(stuff, nc)
		end
	end
	local me = Players.LocalPlayer and Players.LocalPlayer.Character
	if me then
		for _, x in me:GetDescendants() do
			if x:IsA("BasePart") and x.CanCollide then
				for _, b in list do
					local nc = Instance.new("NoCollisionConstraint")
					nc.Part0 = b
					nc.Part1 = x
					nc.Parent = b
					table.insert(stuff, nc)
				end
			end
		end
	end
	-- The figure's parts ride on their bone's body.
	local bits = {}
	for _, bit in fig.bits do
		local bone = if bit.bone == HIPS or bit.bone == SKIRT then TORSO else bit.bone
		local p = bit.part :: BasePart
		if not bodies[bone] then
			table.insert(bits, { part = p, bone = bit.bone, off = bit.off })
			continue
		end
		-- (A bent forearm goes limp as it was bent.)
		p.CFrame = ((bit.fore and fig.fores and fig.fores[bit.bone]) or bones[bit.bone]) * bit.off
		p.Anchored = false
		p.Massless = true
		p.CanCollide = false
		local w = Instance.new("WeldConstraint")
		w.Part0 = bodies[bone]
		w.Part1 = p
		w.Parent = p
		table.insert(stuff, w)
		table.insert(bits, { part = p, bone = bit.bone, off = bit.off })
	end
	for _, b in list do
		b.AssemblyLinearVelocity = velocity
		b.AssemblyAngularVelocity = spin
	end
	return { bodies = bodies, bits = bits, stuff = stuff, calm = 0, age = 0 }
end

-- Where its torso is now.
function Ragdoll.where(r: Ragdoll): CFrame
	return r.bodies[TORSO].CFrame
end

-- True once it's lain still (barely moving) for a moment, or after a while whatever it's doing.
function Ragdoll.still(r: Ragdoll, dt: number): boolean
	r.age += dt
	local t = r.bodies[TORSO]
	if t.AssemblyLinearVelocity.Magnitude < 1.2 and t.AssemblyAngularVelocity.Magnitude < 1 then
		r.calm += dt
	else
		r.calm = 0
	end
	return r.calm > 0.6 or r.age > 7
end

-- Each figure part and where it is now.
function Ragdoll.parts(r: Ragdoll): ({ BasePart }, { CFrame })
	local list, cfs = {}, {}
	for _, b in r.bits do
		table.insert(list, b.part)
		table.insert(cfs, b.part.CFrame)
	end
	return list, cfs
end

-- Back to an ordinary figure: its parts anchored where they lie, the bodies and joints gone.
function Ragdoll.stop(r: Ragdoll)
	for _, b in r.bits do
		b.part.Anchored = true
		b.part.AssemblyLinearVelocity = Vector3.zero
	end
	for _, x in r.stuff do
		x:Destroy()
	end
	table.clear(r.stuff)
end

-- Whether the hips' bone index is folded into the torso's (for callers placing parts by bone).
Ragdoll.TORSO = TORSO

return Ragdoll
