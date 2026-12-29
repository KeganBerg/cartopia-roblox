--!strict
-- The townspeople's dogs: seven breeds modelled by tools/models/props/dogs.mjs (Catalog models
-- "dogs:<breed>:<piece>", shared/DogShapes has the joints), each in a few coats, moved here. Out
-- walking (client/TownLife) and sitting by someone (client/SideQuests' Biscuit).
--
-- A dog moves by where it's put: Dogs.pose is told where it stands each frame and works out how
-- fast it's going, so its paws land on the ground and stay there (each leg reaches for its paw's
-- spot, bending at the elbow or knee). Standing about, it looks round, sits down, gets up for a
-- sniff of the ground and sits again, wagging throughout.
--
-- Close up it's drawn in about 30 pieces; past NEAR studs in about eight, as one light body with
-- whole legs. Nothing is drawn till its meshes have reached this player.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local DogShapes = require(Shared:WaitForChild("DogShapes")) :: any
local Detail = require(script.Parent:WaitForChild("Detail"))

local Dogs = {}

type Coat = { coat: string, light: string?, mark: string?, eye: string?, inner: string? }
type Bit = { part: BasePart, bone: string, off: CFrame }
export type Dog = {
	parent: Instance,
	breed: string,
	coat: Coat,
	collar: string,
	k: number, -- its size, 1 as modelled
	seed: number,
	near: { Bit }?,
	far: { Bit }?,
	leash: { BasePart }?,
	leashLen: number,
	taut: number, -- how long each length of leash is drawn
	shown: string, -- "near", "far" or "" (out of sight)
	leashed: boolean, -- whether the leash is out
	round: number, -- how far round its neck the leash has pulled the collar's ring (radians, from the back)
	-- How it's moving: where it was, its speed, its stride, and how far into each pose it is.
	last: Vector3?,
	t: number,
	speed: number,
	stride: number,
	idle: number,
	walk: number,
	paws: { number }, -- how far each is into the walk: stopped, each steps back under the dog in its turn
	sit: number,
	sniff: number,
}

-- Each breed's coats (coat, light and mark: what dogs.mjs's regions are painted).
local COATS: { [string]: { Coat } } = {
	retriever = {
		{ coat = "#d9a35b", light = "#eccd97", mark = "#c08843" }, -- golden
		{ coat = "#ecd9b0", light = "#f8efdb", mark = "#d8bd8a" }, -- cream
		{ coat = "#6a4129", light = "#7d5136", mark = "#57341f" }, -- chocolate
		{ coat = "#2e2b2c", light = "#3b3738", mark = "#252223", eye = "#7a4a22" }, -- black
	},
	husky = {
		{ coat = "#59626d", light = "#f5f4f0", eye = "#6db4e0" },
		{ coat = "#2f3136", light = "#f5f4f0", eye = "#6db4e0" },
		{ coat = "#a9653a", light = "#f8f1e6", eye = "#6db4e0" },
	},
	corgi = {
		{ coat = "#d08a42", light = "#f8f4ec" },
		{ coat = "#b3683a", light = "#f8f4ec" },
		{ coat = "#37302e", light = "#f4eee4" },
	},
	beagle = {
		{ coat = "#b8763a", light = "#f6f1e6", mark = "#2f2826" },
		{ coat = "#c68d4e", light = "#f9f5ec", mark = "#a96b34" },
	},
	dachshund = {
		{ coat = "#2d2523", light = "#b3703a" },
		{ coat = "#8f4a26", light = "#a9602f" },
		{ coat = "#5a3825", light = "#c08a55" },
	},
	poodle = {
		{ coat = "#f3eee4" },
		{ coat = "#d9a878" },
		{ coat = "#8d8a8c" },
		{ coat = "#35302f", eye = "#7a4a22" },
	},
	dalmatian = {
		{ coat = "#f6f4ef", mark = "#28241f" },
		{ coat = "#f6f4ef", mark = "#28241f" },
		{ coat = "#f8f4ec", mark = "#6a412a" },
	},
}
local BREEDS = { "retriever", "corgi", "beagle", "husky", "dachshund", "dalmatian", "poodle", "retriever" }
Dogs.COATS = COATS

-- The colours every dog shares.
local FIXED: { [string]: string } = {
	nose = "#1f1816",
	eye = "#5a3417",
	pupil = "#0d0a09",
	glint = "#ffffff",
	tongue = "#e77f92",
	inner = "#dba79c",
	tag = "#ffd23f",
}

local NEAR = if Detail.low() then 50 else 90
local HIDDEN = CFrame.new(0, -10000, 0)
local LINKS = 16 -- lengths a leash is drawn in
local STEPS = 32 -- steps its curve is worked out in
local LEASH_THICK = 0.036
local ROUND = 2 -- how far round its neck a collar's ring slides (radians, from the back)

-- A breed and a coat (an index into its COATS) for a number, the same every time.
function Dogs.pick(h: number): (string, number)
	local breed = BREEDS[h % #BREEDS + 1]
	return breed, (h // 64) % #COATS[breed] + 1
end

local ROLE_OF: { [string]: string } = {}
for role, hex in DogShapes.ROLES do
	ROLE_OF[string.lower(string.sub(hex, 2))] = role
end

type Sub = { template: BasePart, cf: CFrame, size: Vector3, role: string }
local pieces: { [string]: { Sub } } = {}

-- A piece's meshes from its own joint, once they've all arrived.
local function subs(breed: string, piece: string): { Sub }?
	local id = `dogs:{breed}:{piece}`
	local hit = pieces[id]
	if hit then
		return hit
	end
	if not Builder.has(id) or not Builder.complete(id) then
		return nil
	end
	local model = Builder.build(id)
	if not model then
		return nil
	end
	local list: { Sub } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, { template = d, cf = d.CFrame, size = d.Size, role = ROLE_OF[string.lower(d.Color:ToHex())] or "coat" })
		end
	end
	pieces[id] = list
	return list
end

-- What each drawn piece hangs on. (Left legs are the right ones' own meshes: a leg's the same
-- either side.)
local NEAR_PIECES = {
	{ "body", "body" }, { "neck", "neck" }, { "head", "head" }, { "tail", "tail" },
	{ "foreUpper", "fu1" }, { "foreUpper", "fu2" }, { "foreLower", "fl1" }, { "foreLower", "fl2" },
	{ "hindUpper", "hu1" }, { "hindUpper", "hu2" }, { "hindLower", "hl1" }, { "hindLower", "hl2" },
	{ "paw", "fp1" }, { "paw", "fp2" }, { "paw", "hp1" }, { "paw", "hp2" },
}
local FAR_PIECES = {
	{ "farBody", "body" }, { "tail", "tail" }, { "farFore", "ff1" }, { "farFore", "ff2" }, { "farHind", "fh1" }, { "farHind", "fh2" },
}

local function make(dog: Dog, list: { { string } }): { Bit }?
	local bits: { Bit } = {}
	for _, x in list do
		if not subs(dog.breed, x[1]) then
			return nil
		end
	end
	for _, x in list do
		for _, sub in subs(dog.breed, x[1]) :: { Sub } do
			Builder.sharpenPart(sub.template) -- (kept since before its full-detail mesh came)
			local p = sub.template:Clone()
			p.Name = "Dog" .. x[1]
			p.Size = sub.size * dog.k
			p.CFrame = HIDDEN
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = false
			local hex = if sub.role == "collar" then dog.collar else (dog.coat :: any)[sub.role] or FIXED[sub.role] or dog.coat.coat
			p.Color = Color3.fromHex(hex)
			p.Material = if sub.role == "tag" then Enum.Material.Metal else Enum.Material.SmoothPlastic
			if sub.role == "nose" or sub.role == "eye" or sub.role == "pupil" then
				p.Reflectance = 0.04
			end
			p.Parent = dog.parent
			table.insert(bits, { part = p, bone = x[2], off = CFrame.new(sub.cf.Position * dog.k) * sub.cf.Rotation })
		end
	end
	return bits
end

-- A dog of a breed in a coat (an index into COATS), its parts to go in `parent`; collar is its
-- collar's and leash's colour, k its size.
function Dogs.new(parent: Instance, breed: string, coat: number, collar: string, k: number?, seed: number?): Dog
	local j = DogShapes.BREEDS[breed]
	local size = k or 1
	-- A leash long enough to hang a little from a grown-up's hand to this dog at their side.
	local drop = 2.3 - (j.neck[2] + j.collar[2]) * size
	return {
		parent = parent,
		breed = breed,
		coat = COATS[breed][coat] or COATS[breed][1],
		collar = collar,
		k = size,
		seed = seed or 0,
		near = nil,
		far = nil,
		leash = nil,
		leashLen = math.sqrt(drop * drop + 2.1 * 2.1) * 1.16,
		taut = 0,
		shown = "",
		leashed = false,
		round = 0,
		last = nil,
		t = -1,
		speed = 0,
		stride = (seed or 0) % 7 / 7,
		idle = 0,
		walk = 0,
		paws = { 0, 0, 0, 0 },
		sit = 0,
		sniff = 0,
	}
end

local function put(list: { BasePart }, cfs: { CFrame }, p: BasePart, cf: CFrame)
	table.insert(list, p)
	table.insert(cfs, cf)
end

local function away(bits: { Bit }?, list: { BasePart }, cfs: { CFrame })
	for _, b in bits or {} do
		put(list, cfs, b.part, HIDDEN)
	end
end

local function dropLeash(dog: Dog, list: { BasePart }, cfs: { CFrame })
	if dog.leashed then
		dog.leashed = false
		for _, p in dog.leash or {} do
			put(list, cfs, p, HIDDEN)
		end
	end
end

-- Puts a dog (and its leash) out of sight, into the lists BulkMoveTo takes.
function Dogs.hide(dog: Dog, list: { BasePart }, cfs: { CFrame })
	if dog.shown == "near" then
		away(dog.near, list, cfs)
	elseif dog.shown == "far" then
		away(dog.far, list, cfs)
	end
	dog.shown = ""
	dog.last = nil
	dropLeash(dog, list, cfs)
end

local function ease(x: number): number
	return x * x * (3 - 2 * x)
end

-- A leg's two turns: from joint (y, z) to an ankle at (ty, tz), lengths a then b, its middle joint
-- pushed ahead (bend = 1, a knee) or behind (-1, an elbow). Angles from straight down, ahead
-- positive, and where the middle joint is.
local function reach(y: number, z: number, ty: number, tz: number, a: number, b: number, bend: number): (number, number, number, number)
	local dy, dz = y - ty, tz - z
	local d = math.clamp(math.sqrt(dy * dy + dz * dz), math.abs(a - b) + 0.01, (a + b) * 0.998)
	local line = math.atan2(dz, dy)
	local up = line + bend * math.acos(math.clamp((a * a + d * d - b * b) / (2 * a * d), -1, 1))
	local ky, kz = y - math.cos(up) * a, z + math.sin(up) * a
	return up, math.atan2(tz - kz, ky - ty), ky, kz
end

-- How one paw goes at `u` (0 to 1) through a stride: ahead (-1 to 1) and lift (0 to 1). On the
-- ground (sliding back as the dog passes over it) for DUTY of the stride, then swung forward.
local DUTY = 0.56
local function step(u: number): (number, number)
	u %= 1
	if u < DUTY then
		return 1 - 2 * u / DUTY, 0
	end
	local s = (u - DUTY) / (1 - DUTY)
	return -1 + 2 * ease(s), math.sin(s * math.pi)
end

-- What a dog standing about does, `t` seconds after it stopped: sits, sniffs about, sits again.
local function mood(dog: Dog, t: number): string
	if t < 1.1 then
		return "stand"
	end
	local c = (t - 1.1 + dog.seed % 5) % 17
	return if c < 9.5 then "sit" elseif c < 10.5 then "stand" elseif c < 15.5 then "sniff" else "stand"
end

local function toward(x: number, goal: number, by: number): number
	return if x < goal then math.min(goal, x + by) else math.max(goal, x - by)
end

-- Poses a dog standing at `at` (its feet's middle, facing +z) at `now` seconds, into the lists
-- BulkMoveTo takes. eye is the camera's place, if there is one; hand where its leash is held, if
-- it's on one; doing, "sit" or "beg", keeps it at that.
function Dogs.pose(dog: Dog, at: CFrame, now: number, eye: Vector3?, hand: Vector3?, list: { BasePart }, cfs: { CFrame }, doing: string?)
	local near = eye == nil or (eye - at.Position).Magnitude < NEAR
	if near and not dog.near then
		dog.near = make(dog, NEAR_PIECES)
	elseif not near and not dog.far then
		dog.far = make(dog, FAR_PIECES)
	end
	local bits = if near then dog.near else dog.far
	if not bits then
		Dogs.hide(dog, list, cfs)
		return
	end
	local want = if near then "near" else "far"
	if dog.shown ~= want then
		if dog.shown ~= "" then
			away(if dog.shown == "near" then dog.near else dog.far, list, cfs)
		end
		dog.shown = want
	end

	local j = DogShapes.BREEDS[dog.breed]
	local leg = j.front[2] - j.ankle -- shoulder to ankle
	local k = dog.k
	-- How fast it's going, from where it was. (Moved somewhere else at once, it hasn't run there.)
	local first = dog.t < 0
	local dt = if first then 0 else math.clamp(now - dog.t, 0, 0.25)
	dog.t = now
	local here = at.Position
	local gone = 0
	if dog.last and dt > 0 then
		local d = (here - dog.last) * Vector3.new(1, 0, 1)
		gone = if d.Magnitude > 6 then 0 else d.Magnitude
		local v = gone / dt
		dog.speed += (v - dog.speed) * math.min(1, dt * 10)
	end
	dog.last = here
	local going = dog.speed > 0.35
	dog.idle = if going then 0 else dog.idle + dt
	-- A stride: how far a paw travels on the ground, longer legs further.
	local reachOut = (0.34 + 0.62 * leg) * k
	-- (By how far it went, not by its smoothed speed: that runs on as it slows, and its paws slid.)
	dog.stride = (dog.stride + gone * DUTY / reachOut) % 1
	local does = doing or (if going then "walk" else mood(dog, dog.idle))
	dog.walk = toward(dog.walk, if going then 1 else 0, dt * 5)
	dog.sit = toward(dog.sit, if does == "sit" or does == "beg" then 1 else 0, dt * (if going then 4 else 1.7))
	dog.sniff = toward(dog.sniff, if does == "sniff" then 1 else 0, dt * (if going then 4 else 1.6))
	if first and doing then
		dog.sit = 1
	end
	local walk, sit, sniff = ease(dog.walk), ease(dog.sit), ease(dog.sniff)

	-- The body: shoulders and hips, the hips down when sitting, the shoulders down to sniff.
	local y0, z1, z2 = j.front[2], j.front[3], j.hind[3]
	local len = z1 - z2
	local rump = j.ankle + 0.1 + (j.neck[2] - y0) * 0.72
	local lean = math.min(0.78, math.asin(math.clamp((y0 - rump) / len, 0, 0.95)))
	local headDown = 0.34
	local bow = math.min(leg * 0.24, math.max(0, j.neck[2] - headDown - 0.35))
	local turn = dog.stride * math.pi * 2
	local bob = math.abs(math.sin(turn)) * 0.045 * walk * (0.5 + leg / 2)
	local breath = math.sin(now * 5.2 + dog.seed) * 0.006 * (1 - walk)
	local sitY = rump + math.sin(lean) * len
	local shoulderY = y0 + (sitY - y0) * sit - bow * sniff + bob + breath
	local shoulderZ = z1 - 0.06 * sit
	local pitch = -lean * sit + math.asin(math.clamp(bow / len, 0, 0.5)) * sniff + math.sin(turn * 2) * 0.02 * walk
	local sway = math.sin(turn) * 0.035 * walk
	local function place(x: number, y: number, z: number): CFrame
		return CFrame.new(x * k, y * k, z * k)
	end
	local body = place(0, shoulderY, shoulderZ) * CFrame.Angles(pitch, 0, sway) * place(0, -y0, -z1)
	local bones: { [string]: CFrame } = {}
	bones.body = at * body

	-- The neck and head: up and looking about; down to the ground for a sniff, nosing side to side.
	local nl = math.sqrt(j.head[2] ^ 2 + j.head[3] ^ 2)
	local slope = math.atan2(j.head[2], j.head[3])
	-- (Head down, the neck comes forward and a little lower, so it covers the chest it's bent over and its
	-- round end doesn't hump up out of the back: more so on short legs, whose neck turns less.)
	local thick = (j.neck[2] - y0) * sniff
	local root = body * place(j.neck[1], j.neck[2] - thick * (if leg < 0.6 then 0.28 else 0.1), j.neck[3] + thick * 0.5)
	local dip = slope - math.asin(math.clamp((headDown * k - root.Position.Y) / (nl * k), -0.92, 0.9))
	local look = math.sin(now * 0.7 + dog.seed * 1.7) * 0.42 * (1 - walk) + math.sin(turn) * 0.04 * walk
	local cock = math.max(0, math.sin(now * 0.43 + dog.seed) - 0.72) * 1.1 * sit
	local nose = math.sin(now * 2.6 + dog.seed) * 0.22 * sniff
	-- (Sitting, the neck comes forward again so the dog looks ahead, not up.)
	local neckTurn = -pitch * 0.62 * sit + (dip - pitch) * sniff + math.sin(turn * 2 + 0.6) * 0.045 * walk
	local neck = root * CFrame.Angles(0, look * 0.35 * (1 - sniff) + nose * 0.6, 0) * CFrame.Angles(neckTurn, 0, 0)
	bones.neck = at * neck
	local up = if doing == "beg" then -0.3 else 0
	local headTurn = -(pitch + neckTurn) * (1 - sniff) + (0.62 - pitch - neckTurn) * sniff + up
	bones.head = at * neck * place(j.head[1], j.head[2], j.head[3]) * CFrame.Angles(headTurn, 0, 0) * CFrame.Angles(0, look * (1 - sniff) + nose, cock)

	-- The tail, wagging: briskly on the move, in happy sweeps while it waits.
	local excited = 0.5 + 0.5 * math.sin(now * 0.9 + dog.seed)
	local wag = math.sin(now * (8 + 5 * excited)) * (0.22 + 0.34 * excited * (1 - walk * 0.5))
	-- (Sitting, it lies along the ground.)
	local lift = -pitch * sit * 0.96 + 0.16 * walk + 0.1 * sniff
	bones.tail = at * body * place(j.tail[1], j.tail[2], j.tail[3]) * CFrame.Angles(0, math.pi + wag, 0) * CFrame.Angles(-lift, 0, 0)

	-- The legs, each paw first: diagonal pairs together, planted when it stands, the back paws
	-- under its hips and out to the sides when it sits.
	for i, s in { -1, 1 } do
		for f = 1, 2 do
			local front = f == 1
			local joint = if front then j.front else j.hind
			local base = body * place(joint[1] * s, joint[2], joint[3])
			local jy, jz = base.Position.Y / k, base.Position.Z / k
			local on = (dog.stride + (if (i == 1) == front then 0 else 0.5)) % 1
			local ahead, high = step(on)
			local n = i * 2 - 2 + f
			-- (Stopped: the paws in the air come down first, then the furthest behind step up.)
			if going then
				dog.paws[n] = toward(dog.paws[n], 1, dt * 5)
			elseif dog.idle > (if on < DUTY then (1 - on / DUTY) * 0.35 else 0) then
				dog.paws[n] = toward(dog.paws[n], 0, dt * 4)
			end
			local w = ease(dog.paws[n])
			high *= w
			if not going then
				high = math.max(high, math.sin(w * math.pi) * 0.5 * math.min(1, math.abs(ahead) * 3))
			end
			local rest = if front then z1 + 0.02 else z2 - 0.06
			local paw = rest + ahead * reachOut / k / 2 * w
			local out = 0
			if front then
				paw += -0.03 * sit + 0.1 * sniff * (if i == 1 then 1 else -0.4)
			else
				paw += (jz + (j.a2 + j.b2) * 0.62 - paw) * sit
				out = 0.09 * sit
			end
			local ankle = j.ankle + high * (0.07 + 0.13 * leg)
			local a, b = if front then j.a1 else j.a2, if front then j.b1 else j.b2
			if near then
				local t1, t2, ky, kz = reach(jy, jz, ankle, paw, a, b, if front then -1 else 1)
				-- (The leg may not quite reach: the paw goes where the leg ends.)
				local ey, ez = ky - math.cos(t2) * b, kz + math.sin(t2) * b
				local x = base.Position.X / k
				local which = if front then "f" else "h"
				bones[`{which}u{i}`] = at * CFrame.new(x * k, jy * k, jz * k) * CFrame.Angles(0, 0, s * out * 1.6) * CFrame.Angles(-t1, 0, 0)
				local kx = x + s * out * 0.8
				bones[`{which}l{i}`] = at * place(kx, ky, kz) * CFrame.Angles(-t2, 0, 0)
				bones[`{which}p{i}`] = at * place(kx, ey, ez) * CFrame.Angles(0, s * (0.06 + 1.4 * out), 0) * CFrame.Angles(high * 0.7, 0, 0)
			else
				local t = math.atan2(paw - jz, jy - ankle)
				-- (Sitting far off: the back legs folded forward under it.)
				bones[`{if front then "ff" else "fh"}{i}`] = at * CFrame.new(base.Position) * CFrame.Angles(-(if front then t else t + (1.2 - t) * sit), 0, 0)
			end
		end
	end
	for _, b in bits do
		put(list, cfs, b.part, bones[b.bone] * b.off)
	end

	-- The leash, hanging from the hand to the ring on its collar.
	if not hand or not near then
		dropLeash(dog, list, cfs)
		return
	end
	local links = dog.leash
	if not links then
		local made = {}
		for i = 1, LINKS do
			local p = Instance.new("Part")
			p.Name = "Leash"
			p.Shape = Enum.PartType.Cylinder
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = false
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
			-- (As its collar. Fabric's weave on something this thin came out near black, and speckled.)
			p.Material = Enum.Material.SmoothPlastic
			p.Color = Color3.fromHex(dog.collar)
			p.Size = Vector3.new(0.5, LEASH_THICK, LEASH_THICK)
			p.Parent = dog.parent
			made[i] = p
		end
		links = made
		dog.leash = made
	end
	-- (The ring slides round to the hand's side of its neck: left at the back, the leash of a dog behind
	-- its walker ran through its head.)
	local along = Vector3.new(j.head[1], j.head[2], j.head[3]).Unit
	local back = Vector3.new(j.collar[1], j.collar[2], j.collar[3])
	local middle = along * along:Dot(back)
	back -= middle
	local side = along:Cross(back)
	local pull = bones.neck:PointToObjectSpace(hand) / k - middle
	local goal = math.clamp(math.atan2(pull:Dot(side), pull:Dot(back)), -ROUND, ROUND)
	dog.round = if dog.leashed then dog.round + (goal - dog.round) * math.min(1, dt * 6) else goal
	dog.leashed = true
	local ring = bones.neck * ((middle + back * math.cos(dog.round) + side * math.sin(dog.round)) * k)
	local span = (ring - hand).Magnitude
	-- How far a leash that long sags across that gap (a shallow curve's length: d + 8 s² / 3d).
	local flat = math.max(0.4, ((ring - hand) * Vector3.new(1, 0, 1)).Magnitude)
	-- It never comes to the collar from below, through the dog's own neck: what's over is in the hand.
	local drop = math.max(0, hand.Y - ring.Y - flat * 0.1)
	local sag = math.min(math.sqrt(math.max(0, 3 * span * (dog.leashLen - span) / 8)), drop / 4)
	-- Walked along in small steps, then cut into lengths all the same (a hanging curve is steeper,
	-- so longer, at the hand's end; uneven lengths would poke past each other's ends).
	local floor = here.Y + 0.05
	local steps, far = { hand }, { 0 }
	for i = 1, STEPS do
		local u = i / STEPS
		local q = hand:Lerp(ring, u) - Vector3.new(0, 4 * sag * u * (1 - u), 0)
		q = Vector3.new(q.X, math.max(q.Y, floor), q.Z)
		steps[i + 1] = q
		far[i + 1] = far[i] + (q - steps[i]).Magnitude
	end
	local points = { hand }
	local longest, step = 0, 1
	for i = 1, LINKS do
		local want = far[STEPS + 1] * i / LINKS
		while step < STEPS and far[step + 1] < want do
			step += 1
		end
		local gap = math.max(1e-4, far[step + 1] - far[step])
		points[i + 1] = steps[step]:Lerp(steps[step + 1], math.clamp((want - far[step]) / gap, 0, 1))
		longest = math.max(longest, (points[i + 1] - points[i]).Magnitude)
	end
	-- (Resized only when it's changed enough to show: every length is as long as the longest, their
	-- ends inside each other.)
	if math.abs(longest + 0.015 - dog.taut) > 0.012 then
		dog.taut = longest + 0.015
		for _, p in links :: { BasePart } do
			p.Size = Vector3.new(dog.taut, LEASH_THICK, LEASH_THICK)
		end
	end
	for i, p in links :: { BasePart } do
		local a, b = points[i], points[i + 1]
		put(list, cfs, p, CFrame.lookAt((a + b) / 2, b, Vector3.new(0.13, 0.99, 0.05)) * CFrame.Angles(0, math.pi / 2, 0))
	end
end

return Dogs
