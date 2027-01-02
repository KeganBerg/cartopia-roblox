--!strict
-- Players on foot move with weight: yours and everyone's near the camera (shared/AvatarFeel has what goes on).
-- It's laid over Roblox's own animations each frame, whichever a player wears, so their walk stays their own.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")

local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local InView = require(script.Parent:WaitForChild("InView")) :: any
local Footsteps = require(script.Parent:WaitForChild("Footsteps"))
local Reach = require(script.Parent:WaitForChild("Reach"))
local ArmReach = require(Shared:WaitForChild("ArmReach"))
local Brace = require(Shared:WaitForChild("WindBrace"))
local Feel = require(Shared:WaitForChild("AvatarFeel"))
local Idle = require(Shared:WaitForChild("AvatarIdle"))
local Emote = require(Shared:WaitForChild("AvatarEmote"))

local AvatarMotion = {}

AvatarMotion.ON = true -- the off switch
-- How strong a tornado's wind is for someone on foot there, and the way to it (client/StormChase).
AvatarMotion.wind = nil :: ((at: Vector3) -> (number, Vector3))?

local NEAR, NEAR_LOW = 110, 55 -- studs from the camera
local JOINTS = { "Root", "Waist", "Neck", "LeftHip", "RightHip", "LeftKnee", "RightKnee", "LeftAnkle", "RightAnkle", "LeftShoulder", "RightShoulder", "LeftElbow", "RightElbow", "LeftWrist", "RightWrist" }

type Joint = { name: string, it: any, base: CFrame, put: CFrame? }
type Set = { character: Model, humanoid: Humanoid, root: BasePart, joints: { Joint }, body: Feel.Body, state: Feel.State, at: Vector3, feet: Footsteps.Feet?,
	idle: Idle.State, legs: Idle.Body, own: { [string]: boolean }, bow: number, bowSide: number, looked: number, free: boolean, cold: boolean,
	emote: Emote.State, told: string?, brace: Brace.State }

local sets: { [Player]: Set } = {}

local function reach(b: Instance?, top: string, foot: string): number?
	local a = b and b:FindFirstChild(top)
	local c = b and b:FindFirstChild(foot)
	if a and c and a:IsA("Attachment") and c:IsA("Attachment") then
		return math.max(0.2, math.abs(a.Position.Y - c.Position.Y))
	end
	return nil
end

-- Their hips, from the joint the pelvis turns on.
local function legs(character: Model, thigh: number, shin: number): Idle.Body
	local humanoid, root = character:FindFirstChildOfClass("Humanoid"), character:FindFirstChild("HumanoidRootPart")
	local top = root and root:FindFirstChild("RootRigAttachment")
	local pelvis = character:FindFirstChild("LowerTorso")
	local hip, mid = pelvis and pelvis:FindFirstChild("RightHipRigAttachment"), pelvis and pelvis:FindFirstChild("RootRigAttachment")
	local seat: number? = nil
	local foot = character:FindFirstChild("LeftFoot")
	local ankle = foot and foot:FindFirstChild("LeftAnkleRigAttachment")
	if hip and hip:IsA("Attachment") and foot and foot:IsA("BasePart") and ankle and ankle:IsA("Attachment") and pelvis and pelvis:IsA("BasePart") then
		seat = thigh + shin + ankle.Position.Y + foot.Size.Y / 2 - hip.Position.Y - pelvis.Size.Y / 2
	end
	if hip and mid and hip:IsA("Attachment") and mid:IsA("Attachment") then
		local sunk = 0
		if seat and humanoid and root and root:IsA("BasePart") and top and top:IsA("Attachment") and pelvis and pelvis:IsA("BasePart") then
			-- (Where the floor really is: some avatars' soles are a little way into it with their legs straight.)
			local real = humanoid.HipHeight + root.Size.Y / 2 + top.Position.Y - mid.Position.Y - pelvis.Size.Y / 2
			if math.abs(real - seat) < 0.5 then
				sunk, seat = math.max(0, seat - real), real
			end
		end
		return { wide = math.abs(hip.Position.X - mid.Position.X), rise = hip.Position.Y - mid.Position.Y, thigh = thigh, shin = shin, seat = seat, sunk = sunk }
	end
	return { wide = 0.5, rise = -0.2, thigh = thigh, shin = shin, seat = seat }
end

-- The animations they stand with (by number): Roblox's Animate script has them in folders by name. Anything else
-- playing (an emote, a wave, a tool) is left alone.
local function standing(character: Model): { [string]: boolean }
	local own: { [string]: boolean } = {}
	local animate = character:FindFirstChild("Animate")
	for _, name in { "idle", "mood" } do
		local f = animate and animate:FindFirstChild(name)
		for _, a in if f then f:GetChildren() else {} do
			local id = a:IsA("Animation") and string.match(a.AnimationId, "%d+")
			if id then
				own[id] = true
			end
		end
	end
	return own
end

-- Whether that's all they're doing.
local function free(s: Set): boolean
	local animator = s.humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return false
	end
	local any = false
	for _, t in animator:GetPlayingAnimationTracks() do
		if t.WeightTarget > 0.01 then
			local id = t.Animation and string.match(t.Animation.AnimationId, "%d+")
			if not id or not s.own[id] then
				return false
			end
			any = true
		end
	end
	return any
end

-- Their joints and legs (nil: not an R15 body, or not all here yet).
local function meet(character: Model): Set?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return nil
	end
	local thigh = reach(character:FindFirstChild("LeftUpperLeg"), "LeftHipRigAttachment", "LeftKneeRigAttachment")
	local shin = reach(character:FindFirstChild("LeftLowerLeg"), "LeftKneeRigAttachment", "LeftAnkleRigAttachment")
	local joints: { Joint }, seen: { [string]: boolean } = {}, {}
	-- (A Motor6D, or an AnimationConstraint on Roblox's newer avatars: both have a Transform.)
	for _, part in character:GetChildren() do
		if part:IsA("BasePart") then
			for _, j in part:GetChildren() do
				if (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) and table.find(JOINTS, j.Name) and not seen[j.Name] then
					seen[j.Name] = true
					table.insert(joints, { name = j.Name, it = j, base = CFrame.identity, put = nil })
				end
			end
		end
	end
	if not thigh or not shin or #joints < #JOINTS then
		return nil
	end
	return {
		character = character, humanoid = humanoid, root = root, joints = joints,
		body = { hip = (thigh + shin) * 1.28, thigh = thigh, shin = shin },
		state = Feel.new(), at = root.Position, feet = Footsteps.new(character),
		idle = Idle.new(math.random(1, 9000)), legs = legs(character, thigh, shin), own = standing(character), bow = 0, bowSide = 1,
		looked = 0, free = false, cold = false, emote = Emote.new(), told = nil, brace = Brace.new(math.random(1, 900)),
	}
end

local function same(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 1e-4 and (a.LookVector - b.LookVector).Magnitude < 1e-4 and (a.UpVector - b.UpVector).Magnitude < 1e-4
end

-- Back to their own animation alone. (A joint nobody's animating keeps what it was last given.)
local function off(joints: { Joint })
	for _, j in joints do
		if j.put and j.it.Parent and same(j.it.Transform, j.put) then
			j.it.Transform = j.base
		end
		j.put = nil
	end
end

type Own = { to: { [string]: CFrame }, share: number }
-- Lays `adds` over whatever their animations hold, and takes the joints in each of `owns` that much (`share`) of
-- the way to a turn of their own.
local function lay(joints: { Joint }, adds: { [string]: CFrame }, owns: { Own }?)
	for _, j in joints do
		local now: CFrame = j.it.Transform
		-- (Roblox sets a joint again only when an animation moves it: what's ours isn't put on twice.)
		if not (j.put and same(now, j.put)) then
			j.base = now
		end
		local add = adds[j.name]
		local put = if add then add * j.base else j.base
		for _, o in owns or {} do
			local own = o.to[j.name]
			if own then
				put = put:Lerp(own, o.share)
			end
		end
		j.it.Transform = put
		j.put = put
	end
end
AvatarMotion._lay, AvatarMotion._off, AvatarMotion._legs = lay, off, legs

-- The arm's turns that put the middle of a hand at `at`, its fingers along `along` and its palm to `palm` (all in the
-- chest's frame): the wrist goes half a hand short of it.
local function put(to: { [string]: CFrame }, b: Reach.Bones, e: number, at: Vector3, along: Vector3, palm: Vector3)
	local half = b.hand.Size.Y * 0.5
	local arm = { upper = b.arm.upper, fore = b.arm.fore + Vector3.new(0, half, 0) }
	local up, fore = ArmReach.solve(arm, at - along.Unit * half - b.sAt)
	local twist, wrist = ArmReach.flat(up * fore, e, along, palm)
	local name = if e < 0 then "Left" else "Right"
	to[name .. "Shoulder"], to[name .. "Elbow"], to[name .. "Wrist"] = up, fore * twist, wrist
end

-- Warming their hands: palms together in front of them and rubbed (`rub`, -1 to 1), or up at the mouth to be blown on
-- (`lift`, 0 to 1). (They hugged themselves at first, but no avatar's arms reach round its chest: it looked like
-- folded hands in Studio, 2027-01-02.)
function AvatarMotion.warm(character: Model, rub: number, lift: number): { [string]: CFrame }
	local to: { [string]: CFrame } = {}
	local head = character:FindFirstChild("Head")
	for _, e in { -1, 1 } do
		local b = Reach.bones(character, e)
		if b and head and head:IsA("BasePart") then
			local face = b.chest.CFrame:PointToObjectSpace(head.CFrame * Vector3.new(0, -head.Size.Y * 0.42, -head.Size.Z * 0.5))
			local hand = b.hand.Size
			local wide, long = math.min(hand.X, hand.Z), ArmReach.long(b.arm)
			local low = Vector3.new(0, b.sAt.Y - long * 0.3, -b.chest.Size.Z / 2 - long * 0.3)
			local high = Vector3.new(0, face.Y - hand.Y * 0.5, math.min(face.Z, -b.chest.Size.Z / 2) - wide * 0.55)
			local along = Vector3.new(-e * 0.1, 0.45 + lift * 0.4, -0.85 + lift * 0.45).Unit
			local at = low:Lerp(high, lift) + Vector3.new(e * wide * (0.5 + lift * 0.08), 0, 0) + along * (e * rub * long * 0.075)
			put(to, b, e, at, along, Vector3.new(-e, 0, 0))
		end
	end
	return to
end

-- Sat on the floor: each hand on its own knee, or as far down the shin from it as the arm goes easily. (A person's
-- proportions bring the knees up to the chest: there on top of them the hands were up under the chin. Studio, 2027-01-02.)
local EASY, DOWN = 0.86, 0.45
function AvatarMotion.rest(character: Model): { [string]: CFrame }
	local to: { [string]: CFrame } = {}
	for _, e in { -1, 1 } do
		local b = Reach.bones(character, e)
		local name = if e < 0 then "Left" else "Right"
		local shin = character:FindFirstChild(name .. "LowerLeg")
		local knee, ankle = shin and shin:FindFirstChild(name .. "KneeRigAttachment"), shin and shin:FindFirstChild(name .. "AnkleRigAttachment")
		if b and shin and shin:IsA("BasePart") and knee and knee:IsA("Attachment") and ankle and ankle:IsA("Attachment") then
			local lift = Vector3.new(0, 0, -shin.Size.Z * 0.5 - b.hand.Size.Y * 0.3)
			local function spot(u: number): Vector3
				return b.chest.CFrame:PointToObjectSpace(shin.CFrame * (knee.Position:Lerp(ankle.Position, u) + lift)) - b.sAt
			end
			local long = ArmReach.long(b.arm) * EASY
			local near, far = 0, DOWN
			if spot(far).Magnitude > long then
				for _ = 1, 6 do
					local mid = (near + far) / 2
					if spot(mid).Magnitude > long then
						far = mid
					else
						near = mid
					end
				end
			else
				near = far
			end
			-- (Fingers down the shin, palm on it.)
			local flat = b.chest.CFrame:ToObjectSpace(shin.CFrame)
			put(to, b, e, spot(near) + b.sAt, flat:VectorToWorldSpace(Vector3.new(0, -1, 0)), flat:VectorToWorldSpace(Vector3.new(0, 0, 1)))
		end
	end
	return to
end

-- How far what they wear on their head stands out in front of its middle (a helmet's visor, a big hat's brim): looked
-- up now and then, not each frame.
local front: { [Model]: { at: number, out: number } } = setmetatable({}, { __mode = "k" }) :: any
local function visor(character: Model, head: BasePart): number
	local f = front[character]
	if f and os.clock() - f.at < 2 then
		return f.out
	end
	local out = head.Size.Z * 0.5
	for _, a in character:GetChildren() do
		local handle = a:IsA("Accessory") and a:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") and handle.Transparency < 0.95 then
			local at = head.CFrame:ToObjectSpace(handle.CFrame)
			local half = handle.Size / 2
			local function reach(v: Vector3): number
				return math.abs(at.RightVector:Dot(v)) * half.X + math.abs(at.UpVector:Dot(v)) * half.Y + math.abs(at.LookVector:Dot(v)) * half.Z
			end
			-- (Only what's in front of the face: not a cape, nor a halo or a hat up over it.)
			local y, tall = at.Position.Y, reach(Vector3.yAxis)
			if at.Position.Magnitude < head.Size.Y * 1.2 and y - tall < head.Size.Y * 0.35 and y + tall > -head.Size.Y * 0.2 then
				out = math.max(out, reach(Vector3.zAxis) - at.Position.Z)
			end
		end
	end
	out = math.min(out, head.Size.Z * 1.25)
	front[character] = { at = os.clock(), out = out }
	return out
end

-- Their arm up across their face, in the wind.
function AvatarMotion.shield(character: Model, wind: any): { [string]: CFrame }
	local to: { [string]: CFrame } = {}
	local b = Reach.bones(character, wind.side)
	local head = character:FindFirstChild("Head")
	if b and head and head:IsA("BasePart") then
		local at = b.chest.CFrame:PointToObjectSpace(head.CFrame.Position) + Brace.hand(wind, head.Size, visor(character, head) + math.min(b.hand.Size.X, b.hand.Size.Z) * 0.5)
		-- (Fingers across the brow, palm out to the wind.)
		put(to, b, wind.side, at, Vector3.new(-wind.side * 0.9, 0.35, 0), Vector3.new(0, 0, -1))
	end
	return to
end

-- What `p` was last told to do (client/Emotes: "wave#12"), and whether they still may.
local function emote(p: Player, s: Set, dt: number, may: boolean)
	local told = p:GetAttribute("Emote") or ""
	if told ~= s.told then
		local first = s.told == nil
		s.told = told
		local what = string.match(told, "^%a+")
		if not what or not Emote.known(what) then
			Emote.stop(s.emote)
		elseif may and (not first or what == "sit") then
			-- (Someone who waved before you came by isn't waving now; someone sat still is.)
			Emote.begin(s.emote, what, first)
		end
	end
	if not may then
		Emote.stop(s.emote)
	end
	Emote.step(s.emote, dt)
end

local STANDING = {
	Running = true,
	RunningNoPhysics = true,
	Jumping = true,
	Freefall = true,
	Landed = true,
}

local function onFoot(p: Player, s: Set): boolean
	return p:GetAttribute("Ski") == nil and not s.root.Anchored and not s.humanoid.Sit and not s.humanoid.PlatformStand and s.humanoid.Health > 0 and STANDING[s.humanoid:GetState().Name] == true
end

local function stepOne(p: Player, s: Set, dt: number, seen: boolean, away: number, low: boolean)
	local at = s.root.Position
	-- (Put somewhere else: nothing they did with their legs.)
	if (at - s.at).Magnitude > 12 then
		s.state = Feel.new()
	end
	s.at = at
	local on = onFoot(p, s)
	Feel.step(s.state, s.root.AssemblyLinearVelocity, dt, on)
	if on and s.feet then
		Footsteps.step(s.feet, s.character, s.root, s.state.speed, s.state.sprint, s.state.landed, s.state.push, away, low, dt)
	end
	local own = p == Players.LocalPlayer
	local reaching = if own then Reach.mine ~= nil else Reach.theirs[p] ~= nil
	-- Standing still.
	local busy = s.state.speed > 1.5 or reaching or p:GetAttribute("FishingNow") == true
	emote(p, s, dt, on and not busy)
	local acting = s.emote.what ~= nil
	-- Near a tornado.
	local wind, from = 0, Vector3.zero
	if on and not acting and not p:GetAttribute("FishingNow") and AvatarMotion.wind then
		wind, from = AvatarMotion.wind(at)
	end
	Brace.step(s.brace, dt, wind, s.root.CFrame:VectorToObjectSpace(from), s.state.speed, not reaching and not s.character:FindFirstChild("HubTreat") and not s.character:FindFirstChildOfClass("Tool"))
	local braced = s.brace.on > 0
	local quiet = not acting and not braced and on and seen and Feel.still(s.state) and s.state.speed < 0.5 and not p:GetAttribute("FishingNow") and not reaching
	if quiet then
		s.looked -= dt
		if s.looked <= 0 then
			s.looked = 0.4
			s.free = free(s)
			s.cold = s.free and not s.character:FindFirstChild("HubTreat") and Footsteps.onSnow(s.character, s.root)
		end
	else
		s.looked, s.free = 0, false
	end
	Idle.step(s.idle, dt, quiet and s.free, s.cold)
	local owns: { Own } = {}
	local hug = Idle.arms(s.idle)
	if hug > 0 then
		table.insert(owns, { to = AvatarMotion.warm(s.character, Idle.warm(s.idle)), share = hug })
	end
	if acting then
		local pose, share = Emote.pose(s.emote, s.legs)
		table.insert(owns, { to = pose, share = share })
		if s.emote.what == "sit" then
			table.insert(owns, { to = AvatarMotion.rest(s.character), share = Emote.on(s.emote) })
		end
	end
	local shield = Brace.arm(s.brace)
	if shield > 0 then
		table.insert(owns, { to = AvatarMotion.shield(s.character, s.brace), share = shield })
	end
	-- (Their hand, on what they're opening.)
	local bent = 0
	if reaching then
		local right, left = Reach.bones(s.character, 1), Reach.bones(s.character, -1)
		if on and right and left and not p:GetAttribute("FishingNow") then
			local w, goal, side = Reach.step(dt, right.chest.CFrame, function(e: number)
				return if e < 0 then left.sAt else right.sAt
			end, right.arm, s.character:FindFirstChild("HubTreat") ~= nil, if own then nil else p)
			if w then
				local arm = (if side < 0 then left else right).arm
				s.bow, s.bowSide = ArmReach.bow(s.bow, arm, goal, dt), side
				bent = s.bow * w
				local up, fore = ArmReach.solve(arm, goal)
				local name = if side < 0 then "Left" else "Right"
				table.insert(owns, { to = { [name .. "Shoulder"] = up, [name .. "Elbow"] = fore }, share = w })
			end
		else
			Reach.drop(p)
		end
	end
	if bent == 0 then
		s.bow = 0
	end
	local idle = s.idle.on > 0
	if not on or (#owns == 0 and (not seen or (not idle and not braced and Feel.still(s.state)))) then
		off(s.joints)
		return
	end
	local adds = Feel.adds(s.state, s.body)
	if braced then
		for name, cf in Brace.adds(s.brace, s.legs) do
			adds[name] = if adds[name] then adds[name] * cf else cf
		end
	end
	if idle then
		for name, cf in Idle.adds(s.idle, s.legs) do
			adds[name] = if adds[name] then adds[name] * cf else cf
		end
	end
	if bent > 0.005 then
		local waist, neck = ArmReach.bent(bent, s.bowSide)
		adds.Waist = if adds.Waist then adds.Waist * waist else waist
		adds.Neck = if adds.Neck then adds.Neck * neck else neck
	end
	lay(s.joints, adds, owns)
end

local function forget(p: Player)
	local s = sets[p]
	sets[p] = nil
	if s and s.feet then
		Footsteps.drop(s.feet)
	end
end

local function step(dt: number)
	if not AvatarMotion.ON then
		return
	end
	local cam = workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else Vector3.zero
	local low = Detail.low()
	local near = if low then NEAR_LOW else NEAR
	local see = InView.now()
	for _, p in Players:GetPlayers() do
		local character = p.Character
		local s: Set? = sets[p]
		if s and (s.character ~= character or not s.root.Parent or not s.joints[1].it.Parent) then
			forget(p)
			s = nil
		end
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not character or not root or not root:IsA("BasePart") or (root.Position - eye).Magnitude > near then
			if s then
				off(s.joints)
				forget(p)
			end
			continue
		end
		if not s then
			s = meet(character)
			sets[p] = s :: any
		end
		if s then
			stepOne(p, s, dt, see(root.Position, 5 + InView.SHADOW), (root.Position - eye).Magnitude, low)
		end
	end
end
AvatarMotion._step, AvatarMotion._sets, AvatarMotion._one = step, sets, stepOne

function AvatarMotion.start()
	Reach.start()
	Players.PlayerRemoving:Connect(forget)
	-- Before physics: after Roblox's own animations have set the joints, before they're drawn.
	RunService.PreSimulation:Connect(step)
end

return AvatarMotion
