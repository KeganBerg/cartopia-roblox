--!strict
-- Your own town's buildings land with a little weight as you place, move, turn or merge them, and come up
-- out of the ground as you upgrade them (shared/Landing says how), with dust round the foot and a low thud.
-- One you clear away sinks into it.
-- On this screen only: the server has them in their place from the start. Only what your own doing changed:
-- nothing moves as a town loads, streams in or changes colour.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Landing = require(Shared:WaitForChild("Landing")) :: any
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: { [string]: { id: number, grid: number? } }
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Detail = require(script.Parent:WaitForChild("Detail"))

local BuildLand = {}

BuildLand.ON = true -- (false: they just appear, as they used to)
-- What you do that lands a building (client/Remote tells of each).
local ACTS: { [string]: boolean } = { placeBuilding = true, placeStored = true, moveBuilding = true, rotateBlock = true, mergeBlock = true, splitBlock = true, upgradeBuilding = true }
local WITHIN = 3 -- seconds after it that a building's redrawn because of it
local DUST = "#d6cfbf"

type Look = { x: number, z: number, turn: number, level: number, merged: number, tall: number }
type One = { model: Model, parts: { BasePart }, rest: { CFrame }, kind: string, far: number, t: number, off: number, down: boolean, shut: boolean, lot: { BasePart }, conn: RBXScriptConnection? }
local known: { [string]: Look } = {}
local ones: { One } = {}
BuildLand._ones = ones
local till = 0
-- Where one's just been put, in tiles: it lands even if it stood there before.
local put: { x: number, z: number }? = nil

-- You're about to do `name` (client/Remote.act).
function BuildLand.expect(name: string, ...: any)
	if not ACTS[name] then
		return
	end
	till = os.clock() + WITHIN
	put = nil
	local _, x, z = ...
	if (name == "placeBuilding" or name == "placeStored") and type(x) == "number" and type(z) == "number" then
		put = { x = x, z = z }
	end
end

-- (For tools/emulate/landing.luau: as if it were a while ago.)
function BuildLand._late()
	till = 0
end

-- Whether `p` is in a building on its way (what reads where its pieces are waits for it).
function BuildLand.moving(p: Instance): boolean
	for _, o in ones do
		if o.model == p or p:IsDescendantOf(o.model) then
			return true
		end
	end
	return false
end

function BuildLand.any(): boolean
	return #ones > 0
end

-- How far over its place `m` is now.
function BuildLand.off(m: Instance): number
	for _, o in ones do
		if o.model == m then
			return if #o.parts > 0 then o.off else 0
		end
	end
	return 0
end

-- Whether `m` is one of yours that what you've just done may have redrawn.
function BuildLand.expecting(m: Instance): boolean
	return BuildLand.ON and os.clock() <= till and m:GetAttribute("Owner") == Players.LocalPlayer.UserId
end

local function lookOf(m: Model): Look?
	local hit = m:FindFirstChild("Hit")
	if not hit or not hit:IsA("BasePart") then
		return nil
	end
	local function n(name: string, other: number): number
		local v = m:GetAttribute(name)
		return if type(v) == "number" then v else other
	end
	return { x = hit.CFrame.Position.X, z = hit.CFrame.Position.Z, turn = n("Turn", 0), level = n("Level", 1), merged = n("Merged", 1), tall = n("Height", hit.Size.Y) }
end

-- Dust out from under its four sides, and the thud. `k`: how hard, 0 to 1. `quiet`: only the dust.
-- `up`: billowing up off the whole lot instead, where something's just gone under.
local function touch(m: Model, k: number, quiet: boolean?, up: boolean?)
	local hit = m.PrimaryPart
	if not hit then
		return
	end
	local low = Detail.low()
	local foot = hit.CFrame.Position - Vector3.new(0, hit.Size.Y / 2, 0)
	local pic = AuraTextures.stormpuff -- (smokehaze's firm edges read as bubbles: Studio, 2027-01-02)
	local size = (3.6 + 3.6 * k) * (if up then 1.7 else 1)
	for i = 0, if up then 0 else 3 do
		local turn = CFrame.Angles(0, i * math.pi / 2, 0)
		local deep = if i % 2 == 0 then hit.Size.Z else hit.Size.X
		local wide = if i % 2 == 0 then hit.Size.X else hit.Size.Z
		local p = Instance.new("Part")
		p.Name = "LandDust"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Transparency = 1
		p.Size = Vector3.new(wide * 0.9, 0.2, 0.6)
		-- (The box is 0.9 of the lot, so this is just inside the lot's edge; the front faces out.)
		p.CFrame = CFrame.new(foot + Vector3.new(0, 0.7, 0)) * turn * CFrame.new(0, 0, -deep / 2)
		if up then
			p.Size = Vector3.new(hit.Size.X * 0.7, 0.2, hit.Size.Z * 0.7)
			p.CFrame = CFrame.new(foot + Vector3.new(0, 0.4, 0))
		end
		local e = Instance.new("ParticleEmitter")
		if pic and pic.id ~= 0 then
			Pictures.set(e, "Texture", pic.id)
		else
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		end
		e.Enabled = false
		e.ZOffset = 1
		e.Shape = Enum.ParticleEmitterShape.Box
		e.EmissionDirection = if up then Enum.NormalId.Top else Enum.NormalId.Front
		e.Lifetime = NumberRange.new(0.6, 1.1)
		e.Speed = if up then NumberRange.new(3, 11) else NumberRange.new(5 + 5 * k, 11 + 9 * k)
		e.SpreadAngle = if up then Vector2.new(50, 50) else Vector2.new(25, 12)
		e.Drag = 3.5
		e.Acceleration = Vector3.new(0, 2.5, 0)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-25, 25)
		e.LightInfluence = 1
		e.Color = ColorSequence.new(Color3.fromHex(DUST))
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.7 * size, 0.2 * size),
			NumberSequenceKeypoint.new(0.35, 1.7 * size, 0.3 * size),
			NumberSequenceKeypoint.new(1, 2.6 * size, 0.5 * size),
		})
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(if up then 0.06 else 0.12, 0.3 - 0.25 * k),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Parent = p
		p.Parent = workspace
		e:Emit(math.ceil((if up then math.clamp(wide * deep / 18, 10, 40) else math.clamp(wide / 2.6, 3, 16)) * (0.5 + 0.5 * k) * (if low then 0.5 else 1)))
		task.delay(1.4, p.Destroy, p)
	end
	if quiet then
		return
	end
	local Sounds = script.Parent:WaitForChild("Sounds")
	local Mixer = require(Sounds:WaitForChild("Mixer")) :: any
	local sp, at = (require(Sounds:WaitForChild("Sfx")) :: any).find(`step-land-{1 + #m.Name % 2}`)
	local s: Sound? = if at then Mixer.sound(sp.id, Mixer.effects, "Land") else nil
	if s then
		-- (A footfall's own low thud, slower for something heavier.)
		s.Parent = SoundService
		Mixer.region(s, at.start, at.length)
		s.PlaybackSpeed = 0.85 - 0.25 * k
		s.Volume = 0.25 + 0.25 * k
		s:Play()
		task.delay(at.length / s.PlaybackSpeed + 0.3, s.Destroy, s)
	end
end

-- Pieces something else moves (a rocket, a globe: client/LandmarkLife, client/GlobeSpin): the building stays put.
local function alive(m: Model): boolean
	for _, d in m:GetDescendants() do
		if d:GetAttribute("Live") ~= nil or d:HasTag("GlobeSpin") then
			return true
		end
	end
	return false
end

-- You're standing in it: it'd come down on you.
local function under(m: Model): boolean
	local me = Players.LocalPlayer
	local root = me and me.Character and me.Character:FindFirstChild("HumanoidRootPart")
	local hit = m.PrimaryPart
	if not hit or not root or not root:IsA("BasePart") then
		return false
	end
	local d = root.Position - hit.CFrame.Position
	return math.abs(d.X) < hit.Size.X / 2 + 4 and math.abs(d.Z) < hit.Size.Z / 2 + 4 and math.abs(d.Y) < hit.Size.Y / 2 + 12
end

local function add(o: One, d: Instance)
	-- (The tap box and the paving stay: the box is where everything else thinks it is.)
	if d:IsA("BasePart") and d.Name ~= "Hit" and d.Name ~= "Lot" and d.Name ~= "Embers" then
		table.insert(o.parts, d)
		table.insert(o.rest, d.CFrame)
	end
end

-- `dress`, put up in its place, goes along with `m` if that's on its way (client/TownDetail).
function BuildLand.ride(m: Model, dress: Instance)
	for _, o in ones do
		if o.model == m and #o.parts > 0 then
			for _, d in dress:GetDescendants() do
				local n = #o.parts
				add(o, d)
				if #o.parts > n then
					(d :: BasePart).CFrame += Vector3.new(0, o.off, 0)
				end
			end
		end
	end
end

local function shift(o: One, off: number)
	o.off = off
	local cfs = table.create(#o.parts) :: { CFrame }
	local up = Vector3.new(0, off, 0)
	for i, cf in o.rest do
		cfs[i] = cf + up
	end
	workspace:BulkMoveTo(o.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

local function again()
	(require(script.Parent:WaitForChild("TownDetail")) :: any).again()
end

function BuildLand.begin(m: Model, kind: string, far: number)
	local o: One = { model = m, parts = {}, rest = {}, kind = kind, far = far, t = 0, off = 0, down = false, shut = false, lot = {}, conn = nil }
	if not alive(m) and not under(m) then
		for _, d in m:GetDescendants() do
			add(o, d)
		end
		for _, dress in (require(script.Parent:WaitForChild("TownDetail")) :: any).on(m) do
			for _, d in dress:GetDescendants() do
				add(o, d)
			end
		end
		-- (What a season puts on it, a moment later.)
		o.conn = m.DescendantAdded:Connect(function(d)
			local n = #o.parts
			add(o, d)
			if #o.parts > n then
				(d :: BasePart).CFrame += Vector3.new(0, o.off, 0)
			end
		end)
	end
	-- (Its paving fades with the last of its roof, rather than going all at once.)
	if kind == "sink" then
		for _, d in m:GetChildren() do
			if d.Name == "Lot" and d:IsA("BasePart") then
				table.insert(o.lot, d)
			end
		end
	end
	table.insert(ones, o)
	shift(o, Landing.at(kind, far, 0) or 0)
	again()
end

-- You're clearing `m` away: it sinks. Seconds to wait before it's really taken (the server takes it at once).
function BuildLand.sink(m: Model): number
	if not BuildLand.ON or BuildLand.moving(m) or not m.PrimaryPart or (require(script.Parent:WaitForChild("Prefs")) :: any).reduceMotion() then
		return 0
	end
	local look = lookOf(m)
	if not look or alive(m) or under(m) then
		return 0
	end
	-- (Chimneys, aerials and the rest of what it's dressed in go under too.)
	local foot, top = m.PrimaryPart.CFrame.Position.Y - m.PrimaryPart.Size.Y / 2, look.tall
	for _, dress in (require(script.Parent:WaitForChild("TownDetail")) :: any).on(m) do
		for _, d in dress:GetDescendants() do
			if d:IsA("BasePart") then
				top = math.max(top, d.CFrame.Position.Y + d.Size.Y / 2 - foot)
			end
		end
	end
	local far = math.min(top, look.tall + 12) + 1.5
	BuildLand.begin(m, "sink", far)
	return Landing.sinking(far)
end

function BuildLand.step(dt: number)
	for i = #ones, 1, -1 do
		local o = ones[i]
		-- (A slow frame, as a big one is drawn, doesn't skip it.)
		o.t += math.min(dt, 1 / 20)
		local gone = o.model.Parent == nil
		if not gone and not o.down and o.t >= Landing.touch(o.kind, o.far) then
			o.down = true
			touch(o.model, if o.kind == "drop" then math.clamp(o.far / 9, 0.3, 1) else 0.15, o.kind == "sink")
		end
		-- (Sinking: a puff as it starts down, and a burst and the thud as the last of it goes under.)
		if not gone and o.kind == "sink" and not o.shut and o.t >= Landing.under(o.far) then
			o.shut = true
			touch(o.model, 0.7, false, true)
		end
		local off = if gone then nil else Landing.at(o.kind, o.far, o.t)
		if off then
			shift(o, off)
			for _, p in o.lot do
				p.LocalTransparencyModifier = Landing.paving(o.far, o.t)
			end
			continue
		end
		table.remove(ones, i)
		if o.conn then
			o.conn:Disconnect()
		end
		if not gone then
			shift(o, 0)
			for _, p in o.lot do
				p.LocalTransparencyModifier = 0
			end
			again()
		end
	end
end

-- One of your buildings has just been drawn.
function BuildLand.arrive(m: Instance)
	if not m:IsA("Model") or BuildLand.moving(m) then
		return
	end
	local now = lookOf(m)
	if not now then
		return
	end
	local was: Look? = known[m.Name]
	known[m.Name] = now
	if not BuildLand.ON or os.clock() > till then
		return
	end
	if put then
		-- (Any other drawn now isn't what you put: a neighbour turned by it.)
		local Town = require(script.Parent:WaitForChild("Town")) :: any
		local at, hit = Town.tileToWorld(put.x, put.z), m:FindFirstChild("Hit") :: BasePart
		if at and math.abs(at.X - now.x) <= hit.Size.X / 1.8 and math.abs(at.Z - now.z) <= hit.Size.Z / 1.8 then
			was = nil
		elseif not was then
			return
		end
	end
	if (require(script.Parent:WaitForChild("Prefs")) :: any).reduceMotion() then
		return
	end
	local kind, far = Landing.kind(was, now)
	if kind then
		BuildLand.begin(m, kind, far)
	end
end

function BuildLand.start()
	task.spawn(function()
		local Town = require(script.Parent:WaitForChild("Town")) :: any
		local folder: Folder? = Town.folder()
		while not folder do
			task.wait(0.5)
			folder = Town.folder()
		end
		local buildings = (folder :: Folder):WaitForChild("Buildings")
		for _, m in buildings:GetChildren() do
			BuildLand.arrive(m)
		end
		buildings.ChildAdded:Connect(BuildLand.arrive)
	end)
	RunService.RenderStepped:Connect(function(dt)
		if #ones > 0 then
			BuildLand.step(dt)
		end
	end)
end

return BuildLand
