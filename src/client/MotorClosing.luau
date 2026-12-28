--!strict
-- Closing Time at the Velora Motor Museum on this player's screen (shared/MotorNight has Marge's walk and
-- the three places to hide): she goes up and down the front gallery with her torch; press Hide in a green
-- ring, and go on to the next while the light's pointing away. Seen out in the open, she walks you back
-- to the first. client/MotorNight begins, steps and clears it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local M = require(Shared:WaitForChild("MotorMuseum")) :: any
local Night = require(Shared:WaitForChild("MotorNight")) :: any
local Pieces = require(Shared:WaitForChild("MotorNightKit")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local MotorKit = require(script.Parent.MotorKit) :: any
local QuestFolk = require(script.Parent.QuestFolk) :: any
local SandKit = require(script.Parent.SandKit) :: any

local Closing = {}

local GREEN, DIM = Color3.fromHex("#5ce39a"), Color3.fromHex("#4a5a6a")
local WARM = "#fff1c8"

local api: any = nil
local set: any = nil
local marge: any = nil
local torch: { from: Part, to: Part, beam: Beam, pool: Part, light: SpotLight }? = nil
local prompts: { ProximityPrompt } = {}
local began: number? = nil -- when Marge set off
local place = 0 -- how many of the places they've hidden in
local hidden: number? = nil -- the one they're in now
local since = 0 -- when they got into it
local seen = 0
local tries = 0
local asked = 0
local stride = 0

function Closing.on(): boolean
	return set ~= nil
end
function Closing.tries(): number
	return tries
end

local function comeOut()
	if not hidden then
		return
	end
	hidden = nil
	local _, root, humanoid = SandKit.body()
	if root then
		root.Anchored = false
	end
	if humanoid then
		humanoid.Sit = false
	end
end

local function hide(i: number)
	local _, root, humanoid = SandKit.body()
	if hidden or not root or not humanoid or SandKit.moving or not SandKit.afoot() then
		return
	end
	hidden, since = i, os.clock()
	local h = Night.HIDES[i]
	local s = MotorKit.spot(h.a, M.P - M.F, h.l, 0, 1)
	-- (Crouched right down, looking out at the gallery.)
	root.CFrame = CFrame.new(s.x, s.y + humanoid.HipHeight + root.Size.Y / 2 - 0.9, s.z) * CFrame.Angles(0, s.yaw, 0)
	root.Anchored = true
	humanoid.Sit = true
	SandKit.play("rescue-clunk", 1.6, 0.12)
	if i == 1 then
		api.ask("hide")
	end
	if i == place + 1 then
		place = i
		SandKit.play("bell", 0.9 + i * 0.12, 0.2)
	end
end

local function light(m: Model)
	local function part(name: string, size: Vector3, t: number): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
		p.Size = size
		p.Color = Color3.fromHex(WARM)
		p.Material = Enum.Material.Neon
		p.Transparency = t
		p.Parent = m
		return p
	end
	-- (The light at the end of her torch, where it lands, and the patch of floor it lights.)
	local from, to = part("TorchLight", Vector3.new(0.5, 0.5, 0.5), 0), part("TorchEnd", Vector3.new(0.5, 0.5, 0.5), 1)
	local pool = part("TorchPool", Vector3.new(0.08, 26, 26), 0.72)
	from.Shape = Enum.PartType.Ball
	pool.Shape = Enum.PartType.Cylinder
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = from, to
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Width0, beam.Width1 = 0.6, 24
	beam.FaceCamera = true
	beam.LightEmission, beam.LightInfluence = 0.9, 0
	beam.Color = ColorSequence.new(Color3.fromHex(WARM))
	beam.Transparency = NumberSequence.new(0.5, 0.9)
	beam.Parent = from
	local spot = Instance.new("SpotLight")
	spot.Color = Color3.fromHex(WARM)
	spot.Range, spot.Brightness, spot.Angle = 60, 3, 46
	spot.Face = Enum.NormalId.Front
	spot.Parent = from
	torch = { from = from, to = to, beam = beam, pool = pool, light = spot }
end

-- Marge sets off (night's here), or just the rings for now.
function Closing.begin(given: any)
	if set then
		return
	end
	api = given
	set = MotorKit.build("ClosingTime", Pieces.hides())
	place, hidden, began, seen, tries = 0, nil, nil, 0, 0
	for i, h in Night.HIDES do
		local p = MotorKit.prompt(set, `Hide{i}`, h.a, 2.6, h.l, "Hide", h.name, 7)
		p.Triggered:Connect(function()
			hide(i)
		end)
		prompts[i] = p
	end
end
function Closing.clear()
	comeOut()
	if set then
		set.model:Destroy()
	end
	set, marge, torch, began = nil, nil, nil, nil
	prompts = {}
end

-- p: the player in the block; night: whether it's dark yet (Marge only locks up then).
function Closing.step(dt: number, p: Vector3, night: boolean)
	local s = set
	if not s then
		return
	end
	local clock = os.clock()
	if night and not began then
		began = clock
		local m = Instance.new("Model")
		m.Name = "MargeOnHerRounds"
		m.Parent = s.model
		marge = QuestFolk.build("marge", Quests.LOOKS.marge, MotorKit.frame() * CFrame.new(0, M.P, Night.MARGE.l), m)
		QuestFolk.setHold(marge, "flashlight")
		SandKit.nameTag(m, marge.head, "Marge")
		light(m)
		SandKit.play("rescue-clunk", 0.7, 0.35)
	end
	-- The next place shines; the ones they've been in don't.
	for i in Night.HIDES do
		local next = i == place + 1 and (i == 1 or began ~= nil)
		MotorKit.paint(s.tags[`hide{i}`], if next then GREEN else DIM, if next then 0.1 + 0.25 * (0.5 + 0.5 * math.sin(clock * 4)) else 0.6)
		prompts[i].Enabled = hidden == nil and i <= place + 1 and (i == 1 or began ~= nil)
	end
	local _, root, humanoid = SandKit.body()
	if not root or not humanoid then
		hidden = nil
		return
	end
	if hidden and clock - since > 0.5 and (humanoid.MoveDirection.Magnitude > 0.2 or humanoid.Jump) then
		comeOut()
	end
	local at = began
	if not at then
		MotorKit.word(if hidden then "Stay there. She's locking up soon" else "Closing time! Hide in the green ring", if hidden then "#5ce39a" else "#ffd97a")
		return
	end
	-- Marge, her torch, and what it's on.
	local t = clock - at
	local g = Night.marge(t)
	stride += if g.walking then dt * 5.6 else 0
	local f = MotorKit.frame()
	local yaw = math.atan2(g.da, g.dl)
	if marge and torch then
		marge.base = f * CFrame.new(g.a, M.P, g.l) * CFrame.Angles(0, yaw, 0)
		marge.stride = if g.walking then stride else nil
		QuestFolk.update(marge, clock, nil)
		local lens = marge.held[3]
		local from = if lens then lens.part.CFrame.Position else f * Vector3.new(g.a + g.da * 1.7, M.P + 3.4, g.l + g.dl * 1.7)
		local far = f * Vector3.new(g.a + g.da * 34, M.P + 0.3, g.l + g.dl * 34)
		MotorKit.putPart(torch.from, CFrame.lookAt(from, far))
		MotorKit.putPart(torch.to, CFrame.new(far))
		MotorKit.putPart(torch.pool, CFrame.new(far) * CFrame.Angles(0, 0, math.pi / 2))
	end
	if hidden then
		seen = 0
		MotorKit.word(if place >= #Night.HIDES then "Listen... she's going home" elseif g.mood == "hm" then "Hm? What was that?" else "Go to the next ring when her light points away", if g.mood == "hm" then "#ff9a3d" else "#5ce39a")
		if place >= #Night.HIDES and clock - since > 2.5 and clock - asked > 1.5 then
			asked = clock
			api.ask("closing")
		end
		return
	end
	MotorKit.word(if g.mood == "hm" then "Hm? What was that?" else "Get to the green ring!", if g.mood == "hm" then "#ff9a3d" else "#ffffff")
	if place > 0 and M.hallAt(p.X, p.Z) == "ring" and p.Z > 76 and not SandKit.moving and Night.seen(t, p.X, p.Z) then
		seen += dt
		if seen > 0.3 then
			seen = 0
			tries += 1
			place = 0
			SandKit.sfx("error")
			local h = Night.HIDES[1]
			SandKit.move(MotorKit.spot(h.a, M.P - M.F, h.l, 0, 1), {
				colour = WARM,
				fade = 0.2,
				words = if tries >= Night.HINT_AFTER then "Follow behind her. She only lights what's in front 🔦" else "Marge saw you! Back to the first ring 🔦",
			})
		end
	else
		seen = 0
	end
end

return Closing
