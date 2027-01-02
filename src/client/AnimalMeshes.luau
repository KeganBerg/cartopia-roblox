--!strict
-- Draws and moves the sculpted animals shared/Animals lays out.
--
-- AnimalMeshes.part(p) makes one piece's part (client/Farmland.make asks for it, so everything drawn
-- with that gets them). Its mesh comes in one of the packs that arrive after the game has started: a
-- piece made before then is there but unseen, and shows once its mesh is in.
--
-- AnimalMeshes.bones(kind, k, state) says where each bone goes, from the animal's own middle, for how
-- it's moving: walking with each hoof planted till it's lifted, its head down in the grass, its tail
-- swishing, its wings beating. AnimalMeshes.moved(p, bones) is then where a piece goes.
--
-- An animal that lives where it stands (its pieces have `idle`: a farm's yard, a quay) is moved here
-- itself, while the camera's near.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local AnimalShapes = require(Shared:WaitForChild("AnimalShapes")) :: any
local Animals = require(Shared:WaitForChild("Animals")) :: any
local Detail = require(script.Parent.Detail)
local InView = require(script.Parent.InView)

local AnimalMeshes = {}

local MATERIALS: { [string]: Enum.Material } = { Metal = Enum.Material.Metal, Neon = Enum.Material.Neon, Glass = Enum.Material.Glass, Wood = Enum.Material.Wood, CorrodedMetal = Enum.Material.CorrodedMetal }
-- What the land's own things are made of (shared/Nature).
local NATURE: { [string]: Enum.Material } = { Slate = Enum.Material.Slate, Snow = Enum.Material.Snow, Grass = Enum.Material.Grass, Fabric = Enum.Material.Fabric }
local HIDDEN = CFrame.new(0, -10000, 0)

export type State = {
	walk: number?, -- 0 standing to 1 at a walk
	stride: number?, -- how many strides it's taken
	square: number?, -- 0 its legs as the walk has them to 1 square under it
	down: number?, -- 0 head up to 1 head in the grass
	nod: number?, -- its head's own small up and down (radians, up positive)
	look: number?, -- its head turned (radians, its left positive)
	tail: number?, -- its tail swung to a side (radians)
	turn: number?, -- the whole of it turned on its feet (radians)
	wing: number?, -- its wings up (radians), and their tips against them
	tip: number?,
	paddle: number?, -- a flipper's, a claw's or a fluke's swing, -1 to 1
}
type Bones = { [string]: CFrame }

---------------------------------------------------------------------------------------------------
-- The meshes.

type Sub = { template: MeshPart, turn: CFrame }
local subs: { [string]: Sub } = {}
local waiting: { { part: MeshPart, p: any, came: ((BasePart, CFrame) -> ())? } } = {}

local function sub(mesh: string): Sub?
	local hit = subs[mesh]
	if hit then
		Builder.sharpenPart(hit.template) -- (kept since before its full-detail mesh came)
		return hit
	end
	-- (The Velora Motor Museum's cars and things, shared/MotorHalls, come the same way under their own
	-- name, and so do the land's rocks, shrubs and grass, shared/Nature, and the shop signs' letters,
	-- shared/ShopSigns.)
	local id = if string.sub(mesh, 1, 6) == "motor:" or string.sub(mesh, 1, 7) == "nature:" or string.sub(mesh, 1, 8) == "letters:" then mesh else `animals:{mesh}`
	if not Builder.has(id) or not Builder.complete(id) then
		return nil
	end
	local model = Builder.build(id)
	local template = model and model:FindFirstChildWhichIsA("BasePart", true)
	if not template then
		return nil
	end
	local s = { template = template, turn = template.CFrame.Rotation }
	subs[mesh] = s
	return s
end

-- A piece's size along its mesh's own axes (Roblox may have stored it turned).
local function sizeOf(p: any, turn: CFrame): Vector3
	local function along(v: Vector3): number
		return math.abs(v.X) * p.w + math.abs(v.Y) * p.h + math.abs(v.Z) * p.d
	end
	return Vector3.new(along(turn.RightVector), along(turn.UpVector), along(turn.LookVector))
end

-- A size in a piece's own box, along the axes of its part turned in it.
function AnimalMeshes.along(turn: CFrame, size: Vector3): Vector3
	return sizeOf({ w = size.X, h = size.Y, d = size.Z }, turn)
end

-- How a piece's part is turned in the piece's own box.
function AnimalMeshes.turnOf(p: any): CFrame
	-- (Asked for every piece of every animal each frame: straight from what's been worked out. A mesh
	-- that isn't in yet has nothing to turn: its part isn't showing, and `arrive` works it out.)
	local s = if p.mesh then subs[p.mesh] else nil
	return if s then s.turn else CFrame.identity
end

-- One piece's part, not placed yet, and how it's turned in the piece's box. If its mesh isn't in yet,
-- `came` is told how it's turned once it is.
function AnimalMeshes.part(p: any, came: ((BasePart, CFrame) -> ())?): (BasePart, CFrame)
	local s = sub(p.mesh)
	local part: MeshPart
	if s then
		part = s.template:Clone()
		part.Size = sizeOf(p, s.turn)
		part.Transparency = p.t or 0
	else
		part = Instance.new("MeshPart")
		part.Size = Vector3.new(p.w, p.h, p.d)
		part.Transparency = 1
		table.insert(waiting, { part = part, p = p, came = came })
	end
	part.Name = p.n
	part.Color = Color3.fromHex(p.c)
	part.Material = if p.m then MATERIALS[p.m] or (string.sub(p.mesh, 1, 7) == "nature:" and NATURE[p.m]) or Enum.Material.SmoothPlastic else Enum.Material.SmoothPlastic
	part.Reflectance = p.refl or 0
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = p.shadow == true
	return part, if s then s.turn else CFrame.identity
end

-- Gives the pieces made before their meshes came their meshes, once they're in: as many as fit in
-- ARRIVE seconds (hundreds can come due at once as the game loads, and in one go they ran past
-- Roblox's time limit on a busy PC). False with more still to do.
local ARRIVE = 0.004
local function arrive(): boolean
	local from = os.clock()
	local notYet: { [string]: boolean } = {} -- (meshes found missing this time round: asked for once, not per piece)
	for i = #waiting, 1, -1 do
		local w = waiting[i]
		if (w.part :: any).Parent == nil and (w :: any).seen then
			table.remove(waiting, i) -- (dropped before its mesh came)
			continue
		end
		(w :: any).seen = true
		if notYet[w.p.mesh] then
			continue
		end
		local s = sub(w.p.mesh)
		if not s then
			notYet[w.p.mesh] = true
		elseif os.clock() - from > ARRIVE then
			return false
		else
			table.remove(waiting, i)
			pcall(function()
				w.part:ApplyMesh(s.template)
				w.part.Size = sizeOf(w.p, s.turn)
				w.part.CFrame *= s.turn
				w.part.Transparency = w.p.t or 0
				if w.came then
					w.came(w.part, s.turn)
				end
			end)
		end
	end
	return true
end

---------------------------------------------------------------------------------------------------
-- How they move. Worked out facing -z, their feet on y = 0; ahead is -z.

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local DUTY = 0.62 -- how much of a stride a hoof is on the ground

-- A leg's two turns (from straight down, ahead positive) from its top joint to the sole at (ty, tz),
-- z ahead, and where its knee is: always bent forward.
local function reach(y: number, z: number, ty: number, tz: number, a: number, b: number): (number, number, number, number)
	local dy, dz = y - ty, tz - z
	local d = math.clamp(math.sqrt(dy * dy + dz * dz), math.abs(a - b) + 0.01, (a + b) * 0.9995)
	local up = math.atan2(dz, dy) + math.acos(math.clamp((a * a + d * d - b * b) / (2 * a * d), -1, 1))
	local ky, kz = y - math.cos(up) * a, z + math.sin(up) * a
	return up, math.atan2(tz - kz, ky - ty), ky, kz
end

local function hoof(u: number): (number, number)
	u %= 1
	if u < DUTY then
		return 1 - 2 * u / DUTY, 0
	end
	local s = (u - DUTY) / (1 - DUTY)
	return -1 + 2 * s * s * (3 - 2 * s), math.sin(s * math.pi)
end

-- How far a kind goes in one stride (studs, at size k): its hooves stay where they land.
function AnimalMeshes.stride(kind: string, k: number): number
	return AnimalShapes[kind].joints.fore[2] * 0.52 / DUTY * k
end

local function about(j: { number }, k: number, turn: CFrame): CFrame
	local at = Vector3.new(j[1] * k, j[2] * k, j[3] * k)
	return CFrame.new(at) * turn * CFrame.new(-at)
end

-- How far each grazer's head goes down, and how far its neck goes down and forward with it.
local GRAZE: { [string]: { number } } = {
	cow = { 0.98, 0.3, 0.12 }, horse = { 1.42, 0.2, 0.25 }, stag = { 1.42, 0.14, 0.18 }, doe = { 1.42, 0.14, 0.18 },
	sheep = { 0.95, 0.35, 0.1 }, pig = { 0.42, 0.2, 0.1 }, hen = { 1.35, 0.1, 0 }, rooster = { 1.35, 0.1, 0 },
}
-- Where each leg is in the stride: hind left, fore left, hind right, fore right.
local LEGS: { { any } } = { { "h", "-", 0 }, { "f", "-", 0.25 }, { "h", "+", 0.5 }, { "f", "+", 0.75 } }

function AnimalMeshes.bones(kind: string, k: number, s: State): Bones
	local j = AnimalShapes[kind].joints
	local out: Bones = {}
	local square = s.square or 0
	local stepping, down = s.walk or 0, s.down or 0
	local walk = stepping * (1 - square)
	local body = if s.turn then CFrame.Angles(0, s.turn, 0) else CFrame.identity
	if j.foreShin and j.foreTop > 0 then
		-- On four legs.
		local swing = j.fore[2] * 0.26 * stepping
		local u = s.stride or 0
		-- (Lower on its legs as it walks, so its hooves reach; its shoulders down a little to graze.)
		local low = swing * swing * (1 - square) / j.fore[2] * 0.55 + j.fore[2] * 0.004
		local bob = math.cos(u * 4 * math.pi) * low * 0.25
		local dip = down * 0.045
		body *= CFrame.new(0, (bob - low) * k, 0) * CFrame.Angles(-dip, 0, math.sin(u * 2 * math.pi) * 0.012 * walk)
		for _, l in LEGS do
			local fore = l[1] == "f"
			local top = if fore then j.fore else j.hind
			local a, b = if fore then j.foreTop else j.hindTop, if fore then j.foreShin else j.hindShin
			local y, z = top[2] - low + bob, -top[3]
			y += math.sin(-dip) * z
			local ahead, lift = hoof(u + l[3])
			if square > 0 then
				-- (Stopped, or about to set off: each hoof in its turn steps under it, or out to where
				-- the walk has it. The ones in the air first, then the ones furthest behind.)
				local on = (u + l[3]) % 1
				local first = if on < DUTY then (1 - on / DUTY) * 0.5 else 0
				local done = smooth((square - first) / 0.5)
				lift = math.max(lift * (1 - done), math.sin(done * math.pi) * 0.5 * math.min(1, math.abs(ahead) * 3))
				ahead *= 1 - done
			end
			local up, lo, ky, kz = reach(y, z, lift * j.fore[2] * 0.13 * stepping, z + ahead * swing, a, b)
			out[`{l[1]}1{l[2]}`] = CFrame.new(0, y * k, -z * k) * CFrame.Angles(up, 0, 0) * CFrame.new(0, -top[2] * k, -top[3] * k)
			out[`{l[1]}2{l[2]}`] = CFrame.new(0, ky * k, -kz * k) * CFrame.Angles(lo, 0, 0) * CFrame.new(0, -b * k, -top[3] * k)
		end
	elseif j.fore then
		out["f1-"], out["f1+"] = body, body
		if down > 0 then
			-- (A hen tips forward on its legs to peck.)
			body *= about({ 0, j.fore[2], j.fore[3] }, k, CFrame.Angles(-0.3 * down, 0, 0))
		end
	end
	out.body = body
	if j.neck then
		local g = GRAZE[kind] or { 0, 0, 0 }
		local nod = (s.nod or 0) - down * g[1] + math.sin((s.stride or 0) * 4 * math.pi) * 0.035 * walk
		out.neck = body * CFrame.new(0, -down * g[2] * k, -down * g[3] * k) * about(j.neck, k, CFrame.Angles(0, (s.look or 0) * (1 - down * 0.7), 0) * CFrame.Angles(nod, 0, 0))
	end
	local paddle = s.paddle or 0
	if j.tail then
		out.tail = body * about(j.tail, k, if kind == "dolphin" then CFrame.Angles(paddle * 0.4, 0, 0) else CFrame.Angles(0, 0, s.tail or 0))
	end
	if j.wing then
		local wing, tip = s.wing or 0, s.tip or 0
		for _, side in { -1, 1 } do
			local n = if side > 0 then "wL" else "wR"
			local at = body * about({ j.wing[1] * -side, j.wing[2], j.wing[3] }, k, CFrame.Angles(0, 0, side * wing))
			out[n .. "1"] = at
			out[n .. "2"] = at * about({ j.tip[1] * -side, j.tip[2], j.tip[3] }, k, CFrame.Angles(0, 0, side * tip))
		end
	end
	if j.flipper then
		for _, side in { -1, 1 } do
			local n = if side > 0 then "L" else "R"
			out["front" .. n] = body * about({ j.flipper[1] * -side, j.flipper[2], j.flipper[3] }, k, CFrame.Angles(0, side * paddle * 0.42, side * math.abs(paddle) * 0.12))
			out["back" .. n] = body * about({ j.back[1] * -side, j.back[2], j.back[3] }, k, CFrame.Angles(0, side * paddle * -0.3, 0))
		end
	end
	if kind == "crab" then
		out.legs = body * CFrame.Angles(0, paddle * 0.1, paddle * 0.06)
		out.claws = body * CFrame.new(0, math.abs(paddle) * 0.05 * k, 0) * CFrame.Angles(0, paddle * 0.05, 0)
	end
	return out
end

-- Where a piece goes, from its place at rest (`rest`, its part not turned in it).
function AnimalMeshes.moved(p: any, rest: CFrame, bones: Bones): CFrame
	local bone = bones[p.bone] or bones.body
	local own = AnimalMeshes.own(p)
	-- (The animal's own frame, wherever and whichever way its pieces have been laid.)
	return rest * own:Inverse() * bone * own
end

-- A piece's place in its animal's own frame.
function AnimalMeshes.own(p: any): CFrame
	return if p.mesh then CFrame.new(p.mx, p.my, p.mz) else CFrame.new(p.u, p.y, p.v)
end

export type Set = { { part: BasePart, p: any } }

-- A whole animal's parts in `parent` (or only those `of` names), for a caller that moves it itself
-- (AnimalMeshes.draw).
function AnimalMeshes.set(parent: Instance, kind: string, k: number?, colours: { [string]: string }?, of: string?): Set
	local out: Set = {}
	for _, p in Animals.pieces(kind, colours, { k = k }) do
		if of and not string.find(of, string.match(p.mesh, ":(%w+):") :: string, 1, true) then
			continue
		end
		local part = AnimalMeshes.part(p)
		part.CFrame = HIDDEN
		part.Parent = parent
		table.insert(out, { part = part, p = p })
	end
	return out
end

-- Puts one of those at `at` (facing its -Z), its bones where they are, or out of sight (no `at`),
-- into BulkMoveTo's lists.
function AnimalMeshes.draw(set: Set, at: CFrame?, bones: Bones?, list: { BasePart }, cfs: { CFrame })
	for _, b in set do
		table.insert(list, b.part)
		if at then
			local bone = if bones then bones[b.p.bone] or bones.body else CFrame.identity
			table.insert(cfs, at * bone * AnimalMeshes.own(b.p) * AnimalMeshes.turnOf(b.p))
		else
			table.insert(cfs, HIDDEN)
		end
	end
end

---------------------------------------------------------------------------------------------------
-- What they do with themselves.

-- Up at `a`, held till `b`, and down again, each over `e` (seconds).
local function between(t: number, a: number, b: number, e: number): number
	return smooth((t - a) / e) * (1 - smooth((t - b) / e))
end

-- A number (0 to 1) for the nth turn of an animal's day, its own (`seed`).
local function chance(seed: number, n: number): number
	local x = math.sin(seed * 12.9898 + n * 78.233) * 43758.5453
	return x - math.floor(x)
end

local FLIES = { crow = true, gullfly = true, pelican = true, parrot = true, toucan = true }
local WARY = { stag = true, doe = true } -- (heads up more than down)

-- A walker standing about: its head in the grass, up for a look round, its tail going.
local function standing(kind: string, t: number, seed: number): State
	local c = 9 + seed % 5
	local n = math.floor((t + seed) / c)
	local at = (t + seed) % c
	local h = chance(seed, n)
	local up = if WARY[kind] then 0.45 else 0.22
	local down = between(at, 0.3, c * (1 - up), 0.9)
	local chew = math.sin(t * 5.2 + seed)
	return {
		down = down,
		nod = chew * 0.03 * down,
		look = between(at, c * (1 - up) + 0.5, c - 0.3, 0.6) * (h - 0.5) * 1.3 + math.sin(t * 0.5 + seed) * 0.1 * down,
		tail = math.sin(t * 2.6 + seed) * 0.28 * between((t + seed * 3) % 7, 0.2, 3.2, 0.5),
	}
end

-- A bird on its feet: looks one way and then another, all at once.
local function perched(t: number, seed: number): State
	local c = 2.6 + seed % 2
	local n = math.floor((t + seed) / c)
	local at = (t + seed) % c
	local a, b = chance(seed, n - 1) - 0.5, chance(seed, n) - 0.5
	return { turn = (a + (b - a) * smooth(at / 0.25)) * 0.8 }
end

local function pecking(t: number, seed: number): State
	local c = 4.2 + seed % 2
	local at = (t + seed) % c
	local n = math.floor((t + seed) / c)
	local a, b = chance(seed, n - 1) - 0.5, chance(seed, n) - 0.5
	local down = 0
	if chance(seed, n + 40) < 0.7 then
		-- (Three quick pecks.)
		down = between(at, 1.4, 2.9, 0.22) * (0.8 + 0.2 * math.cos((at - 1.4) * 4 * math.pi))
	end
	return { down = down, look = (a + (b - a) * smooth(at / 0.18)) * 1.4 * (1 - down), turn = (a + (b - a) * smooth(at / 0.3)) * 0.3 }
end

-- What an animal that lives where it stands is doing at t seconds.
function AnimalMeshes.idle(kind: string, t: number, seed: number): State
	if kind == "hen" or kind == "rooster" then
		return pecking(t, seed)
	elseif AnimalShapes[kind].joints.neck and AnimalShapes[kind].joints.fore then
		return standing(kind, t, seed)
	elseif kind == "turtle" then
		return { paddle = math.sin(t * 0.9 + seed) * 0.35 * between((t + seed) % 11, 1, 4, 0.8) }
	elseif kind == "gull" or kind == "eagle" or kind == "heron" or kind == "kingfisher" or kind == "owl" then
		return perched(t, seed)
	end
	return {}
end

-- A flying bird's wings at t seconds: a few beats, then a glide. `rate`: beats a second.
function AnimalMeshes.flap(t: number, seed: number, rate: number): State
	local beat = (t * rate + seed) * 2 * math.pi
	local on = 0.12 + 0.88 * smooth(math.sin(t * 0.55 + seed * 1.7) * 2 + 0.7)
	return { wing = 0.1 + math.sin(beat) * 0.55 * on, tip = -0.08 + math.sin(beat - 1.1) * 0.5 * on }
end

-- An animal out in a field (FarmProps.cell's: round a ring of radius r) at t seconds: where it is and
-- how it's moving. It walks on a little way, stops to graze, and walks on; a bird flies its ring.
local PACE: { [string]: number } = { sheep = 1.7, cow = 1.9, horse = 2.8, deer = 2.3 }
local EASE = 0.9
local GATHER = 0.9 -- how long its legs take to come square under it, or to step out again
function AnimalMeshes.roam(a: any, kind: string, t: number): (CFrame, State)
	local seed = a.phase * 7
	local s = if a.speed < 0 then -1 else 1
	local function on(th: number): CFrame
		-- (Up and down with the ground round its ring.)
		local function ground(x: number): number
			local rise = a.rise
			if not rise then
				return a.y
			end
			local u = x / (2 * math.pi) * #rise
			local i = math.floor(u)
			local h0, h1 = rise[i % #rise + 1], rise[(i + 1) % #rise + 1]
			return h0 + (h1 - h0) * (u - i)
		end
		local at = Vector3.new(a.x + math.cos(th) * a.r, ground(th), a.z + math.sin(th) * a.r)
		if a.rise then
			local slope = (ground(th + s * 0.25) - ground(th - s * 0.25)) / (0.5 * a.r)
			return CFrame.lookAt(at, at + Vector3.new(-math.sin(th) * s, slope, math.cos(th) * s))
		end
		return CFrame.lookAt(at, at + Vector3.new(-math.sin(th) * s, 0, math.cos(th) * s))
	end
	if FLIES[kind] then
		-- (Leaning into its turn.)
		return on(a.phase + t * a.speed) * CFrame.new(0, math.sin(t * 0.6 + seed) * 1.5, 0) * CFrame.Angles(0, 0, s * 0.22), AnimalMeshes.flap(t, seed, 1.5)
	end
	local pace = PACE[a.kind] or 2
	local walking = 3.5 + chance(seed, 1) * 3
	local still = 9 + chance(seed, 2) * 8
	local c = walking + still
	local n, at = math.floor((t + seed) / c), (t + seed) % c
	local whole = pace * (walking - EASE)
	local gone
	if at >= walking then
		gone = whole
	elseif at < EASE then
		gone = pace * at * at / (2 * EASE)
	elseif at > walking - EASE then
		local left = walking - at
		gone = whole - pace * left * left / (2 * EASE)
	else
		gone = pace * (at - EASE / 2)
	end
	local far = n * whole + gone
	local up = if WARY[kind] then 0.55 else 0.75 -- when its head comes up for a look round
	local rest = at - walking
	local down = if rest > 0 then between(rest, 0.3, still * up - 1.6, 0.9) + between(rest, still * up + 1.4, still - 1.3, 0.9) else 0
	local look = if rest > 0 then between(rest, still * up - 0.6, still * up + 1.2, 0.5) * (chance(seed, n) - 0.5) * 1.6 else 0
	return on(a.phase + s * far / a.r), {
		walk = 1,
		square = if rest > 0 then math.min(rest / GATHER, (c - at) / GATHER, 1) else 0,
		stride = far / AnimalMeshes.stride(kind, 1),
		down = down,
		nod = math.sin(t * 5.2 + seed) * 0.03 * down,
		look = look,
		tail = math.sin(t * 2.6 + seed) * 0.28 * between((t + seed) % 7, 0.2, 3.2, 0.5),
	}
end

---------------------------------------------------------------------------------------------------
-- The ones that live where they stand.

type Home = { kind: string, k: number, at: CFrame, seed: number, bits: { { part: BasePart, bone: string, off: CFrame, p: any } } }
local homes: { [string]: Home } = {}

-- Has a piece placed at `rest` moved with its animal from now on.
local function settle(p: any, part: BasePart, rest: CFrame)
	local own = AnimalMeshes.own(p)
	local at = rest * own:Inverse()
	local kind = string.match(p.mesh, "^%w+") :: string
	local key = string.format("%s %.1f %.1f %.1f", kind, at.X, at.Y, at.Z)
	local h = homes[key]
	if not h then
		h = { kind = kind, k = p.mk, at = at, seed = math.abs(at.X * 1.7 + at.Z * 2.3) % 31, bits = {} }
		homes[key] = h
	end
	local bit = { part = part, bone = p.bone, off = own, p = p }
	table.insert(h.bits, bit)
	part.Destroying:Once(function()
		local i = table.find(h.bits, bit)
		if i then
			table.remove(h.bits, i)
		end
		if #h.bits == 0 and homes[key] == h then
			homes[key] = nil
		end
	end)
end

-- One piece as a part at `rest` (client/Farmland.make).
function AnimalMeshes.make(p: any, rest: CFrame): BasePart
	local part, turn = AnimalMeshes.part(p)
	part.CFrame = rest * turn
	if p.idle then
		settle(p, part, rest)
	end
	return part
end

local NEAR, NEAR_LOW = 150, 80
local HOME_R = 12 + InView.SHADOW
local RATE, RATE_LOW = 1 / 60, 1 / 30

-- Moves every animal about `eye`; adds what moved to BulkMoveTo's lists.
-- (`see`, InView's, leaves out the ones off the screen.)
function AnimalMeshes.live(t: number, eye: Vector3, near: number, list: { BasePart }, cfs: { CFrame }, see: ((Vector3, number) -> boolean)?)
	for _, h in homes do
		if (h.at.Position - eye).Magnitude > near or (see and not see(h.at.Position, HOME_R)) then
			continue
		end
		local bones = AnimalMeshes.bones(h.kind, h.k, AnimalMeshes.idle(h.kind, t, h.seed))
		for _, b in h.bits do
			if b.part.Parent then
				table.insert(list, b.part)
				table.insert(cfs, h.at * (bones[b.bone] or bones.body) * b.off * AnimalMeshes.turnOf(b.p))
			end
		end
	end
end

local since, check = 0, 0
RunService.RenderStepped:Connect(function(dt)
	check += dt
	if check > 0.5 then
		-- (More to do: on with it next frame, not in half a second.)
		if #waiting == 0 or arrive() then
			check = 0
		end
	end
	since += dt
	local low = Detail.low()
	if since < (if low then RATE_LOW else RATE) - 0.002 or next(homes) == nil then
		return
	end
	since = 0
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local list: { BasePart } = {}
	local cfs: { CFrame } = {}
	AnimalMeshes.live(workspace:GetServerTimeNow() % 86400, cam.CFrame.Position, if low then NEAR_LOW else NEAR, list, cfs, InView.now())
	if #list > 0 then
		workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

return AnimalMeshes
