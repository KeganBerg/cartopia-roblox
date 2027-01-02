--!strict
-- What you pick up comes up in your hand for a moment before it's put away: it flies to your hand as it goes out
-- in front of you (client/Reach), turns there, and goes down to your pocket. Golden Keys, the far places' finds
-- (client/Finds) and the ice cave's crystals. On your own screen only, like the things themselves.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Reach = require(script.Parent:WaitForChild("Reach")) :: any

local Held = {}

local IN, STAY, AWAY = 0.34, 1, 0.3 -- seconds: to the hand, in it, to the pocket
local SIZE = 1.6 -- studs across, for someone with arms 2 studs long
local SPIN = 2.2 -- radians a second
local FAR = 22 -- studs: one further off than this isn't taken by hand

type Piece = { part: BasePart, at: CFrame, size: Vector3 }
type One = { model: Model, pieces: { Piece }, from: CFrame, big: number, t: number, off: number?, mine: any, side: number, last: CFrame? }
local one: One? = nil

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Where the hand holds it, from the chest: up and out to the side, or you'd hide it from your own camera behind you.
local function spot(b: any, side: number): Vector3
	local long = b.arm.upper.Magnitude + b.arm.fore.Magnitude
	return b.sAt + Vector3.new(0.36 * side, 0.36, -0.55) * long
end

local function stop()
	local o = one
	one = nil
	if o then
		o.model:Destroy()
	end
end

-- Takes `m` (made on this screen, its parts anchored and where they're seen) into your hand, then does away with it.
-- False if it can't (you're driving, or it's far off): it's still yours to see off.
function Held.take(m: Model, character: Model?): boolean
	local me = Players.LocalPlayer
	local c = character or (me and me.Character)
	local human = c and c:FindFirstChildOfClass("Humanoid")
	if not c or (human and (human.Sit or human.Health <= 0)) or (me and me:GetAttribute("FishingNow")) or (require(script.Parent:WaitForChild("Prefs")) :: any).reduceMotion() then
		return false
	end
	-- (A snack in the right hand: the left takes it, as client/Reach has it.)
	local side = if c:FindFirstChild("HubTreat") then -1 else 1
	local b = Reach.bones(c, side)
	local from = m:GetPivot()
	if not b or (from.Position - b.chest.CFrame.Position).Magnitude > FAR then
		return false
	end
	stop()
	local pieces: { Piece } = {}
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local at = from:ToObjectSpace(d.CFrame)
			table.insert(pieces, { part = d, at = at, size = d.Size })
			local r = Vector3.one * math.min(d.Size.Magnitude / 2, math.max(d.Size.X, d.Size.Y, d.Size.Z) * 0.6)
			low, high = low:Min(at.Position - r), high:Max(at.Position + r)
		elseif d:IsA("ParticleEmitter") then
			d.Enabled = false
		end
	end
	if #pieces == 0 then
		return false
	end
	-- (About its own middle, or it'd swing round the hand.)
	local mid = (low + high) / 2
	for _, p in pieces do
		p.at = CFrame.new(-mid) * p.at
	end
	local span = high - low
	local o: One = { model = m, pieces = pieces, from = from * CFrame.new(mid), big = math.max(span.X, span.Y, span.Z), t = 0, off = nil, mine = nil, side = side, last = nil }
	one = o
	local till = IN + STAY
	Reach.begin(function()
		local now = if one == o and o.t < till then Reach.bones(c, side) else nil
		return if now then now.chest.CFrame * spot(now, side) else nil
	end)
	o.mine = Reach.mine
	o.mine.side = side
	Held._who = c
	return true
end
Held._who = nil :: Model?

function Held.step(dt: number)
	local o = one
	if not o then
		return
	end
	o.t += dt
	local c = Held._who
	local b = if c and c.Parent and o.model.Parent then Reach.bones(c, o.side) else nil
	if not b then
		stop()
		return
	end
	-- (Put away early if the hand's wanted for something else.)
	if not o.off and (o.t > IN + STAY or Reach.mine ~= o.mine) then
		o.off = 0
	end
	local long = b.arm.upper.Magnitude + b.arm.fore.Magnitude
	local size = SIZE * long / 2
	local chest = b.chest.CFrame
	-- In the hand, standing on the palm.
	local held = chest * CFrame.new(spot(b, o.side) + Vector3.new(0, size * 0.44 + 0.07 * long, 0)) * CFrame.Angles(0, o.t * SPIN, 0)
	local cf, k = held, size / o.big
	if o.off then
		o.off += dt
		local w = smooth(o.off / AWAY)
		if w >= 1 then
			stop()
			return
		end
		cf = held:Lerp(chest * CFrame.new(Vector3.new(b.sAt.X * 0.8, b.sAt.Y - 1.15 * long, -0.15 * long)), w)
		k *= 1 - w
	elseif o.t < IN then
		local w = smooth(o.t / IN)
		cf = o.from:Lerp(held, w) + Vector3.new(0, 4 * w * (1 - w) * 0.35 * long, 0)
		k = 1 + (k - 1) * w
	end
	local parts, cfs = {}, {}
	for _, p in o.pieces do
		p.part.Size = p.size * k
		table.insert(parts, p.part)
		table.insert(cfs, cf * CFrame.new(p.at.Position * k) * p.at.Rotation)
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

function Held.start()
	RunService.RenderStepped:Connect(Held.step)
end

return Held
