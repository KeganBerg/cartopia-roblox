--!strict
-- The hub's props players can use (shared/HubPlaza puts an E prompt with attribute HubProp on
-- each): sit on a bench, make a wish at the fountain, tidy up at a bin, shake the big tree, and
-- grab a free cocoa, balloon or snack from a stall to carry about. All just for fun: no rewards,
-- nothing saved. client/HubProps plays each one's sound for the player who used it.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

local HubProps = {}

-- How long a treat from a stall stays in hand (s).
local HOLD_FOR = 180
-- A player can use a prop this often (s).
local GAP = 0.8
-- Sparkles let off each time (by kind).
local BURSTS = { fountain = 24, bin = 14, tree = 60 }

local last: { [Player]: number } = {}

local function piece(parent: Instance, name: string, shape: Enum.PartType, size: Vector3, colour: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.Color = colour
	p.Material = material or Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function weld(a: BasePart, b: BasePart, offset: CFrame)
	b.CFrame = a.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

local UP = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder standing up

-- The treat, built round `hand` (in the hand's own frame: -Y is down the arm, -Z is forward).
local function treat(kind: string, hand: BasePart): Model
	local m = Instance.new("Model")
	m.Name = "HubTreat"
	local grip = CFrame.new(0, -hand.Size.Y / 2 - 0.1, -0.3)
	if kind == "cocoa" then
		local mug = piece(m, "Mug", Enum.PartType.Cylinder, Vector3.new(1, 0.8, 0.8), Color3.fromHex("#f6ecd6"))
		weld(hand, mug, grip * CFrame.new(0, 0.3, 0) * UP)
		local drink = piece(m, "Cocoa", Enum.PartType.Cylinder, Vector3.new(0.1, 0.66, 0.66), Color3.fromHex("#6d3b1f"))
		weld(hand, drink, grip * CFrame.new(0, 0.78, 0) * UP)
		local cream = piece(m, "Cream", Enum.PartType.Ball, Vector3.new(0.5, 0.5, 0.5), Color3.new(1, 1, 1))
		weld(hand, cream, grip * CFrame.new(0, 0.9, 0))
		local steam = Instance.new("ParticleEmitter")
		steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
		steam.Rate = 3
		steam.Lifetime = NumberRange.new(1, 1.6)
		steam.Speed = NumberRange.new(0.6, 1)
		steam.Size = NumberSequence.new(0.2, 0.6)
		steam.Transparency = NumberSequence.new(0.6, 1)
		steam.Parent = cream
	elseif kind == "balloon" then
		local colours = { "#e53950", "#2f6fe4", "#ffb300", "#16a085", "#ff7aa8" }
		local colour = Color3.fromHex(colours[math.random(1, #colours)])
		local cord = piece(m, "String", Enum.PartType.Block, Vector3.new(0.06, 4.6, 0.06), Color3.new(1, 1, 1))
		weld(hand, cord, grip * CFrame.new(0, 2.3, 0))
		local ball = piece(m, "Balloon", Enum.PartType.Ball, Vector3.new(2.2, 2.6, 2.2), colour, Enum.Material.Glass)
		ball.Reflectance = 0.15
		weld(hand, ball, grip * CFrame.new(0, 5.6, 0))
		local knot = piece(m, "Knot", Enum.PartType.Ball, Vector3.new(0.4, 0.4, 0.4), colour)
		weld(hand, knot, grip * CFrame.new(0, 4.3, 0))
	else
		local box = piece(m, "SnackBox", Enum.PartType.Block, Vector3.new(0.8, 0.8, 0.5), Color3.fromHex("#e53950"))
		weld(hand, box, grip * CFrame.new(0, 0.3, 0))
		for k = -1, 1 do
			local fry = piece(m, "Fry", Enum.PartType.Block, Vector3.new(0.12, 0.7, 0.12), Color3.fromHex("#ffd23f"))
			weld(hand, fry, grip * CFrame.new(k * 0.22, 0.85, (k % 2) * 0.1))
		end
	end
	return m
end

local function hold(player: Player, kind: string)
	local character = player.Character
	if not character then
		return
	end
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if not (hand and hand:IsA("BasePart")) then
		return
	end
	local old = character:FindFirstChild("HubTreat")
	if old then
		old:Destroy()
	end
	local m = treat(kind, hand)
	m.Parent = character
	task.delay(HOLD_FOR, function()
		if m.Parent then
			m:Destroy()
		end
	end)
end

local function sit(player: Player, seat: Seat)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (humanoid and root) or humanoid.Health <= 0 or humanoid.SeatPart or seat.Occupant then
		return
	end
	if (root.Position - seat.Position).Magnitude > 14 then
		return
	end
	seat:Sit(humanoid)
end

function HubProps.start(world: Model)
	local hub = world:FindFirstChild("Hub")
	local plaza = hub and hub:FindFirstChild("Plaza")
	if not plaza then
		return
	end
	-- A taken seat hides its prompt: the Taken attribute tells each client (client/HubProps sets
	-- Enabled, since it also hides the hub's prompts while that player drives).
	for _, d in plaza:GetDescendants() do
		if d:IsA("Seat") then
			local prompt = d:FindFirstChildOfClass("ProximityPrompt")
			if prompt then
				d:GetPropertyChangedSignal("Occupant"):Connect(function()
					prompt:SetAttribute("Taken", d.Occupant ~= nil or nil)
				end)
			end
		end
	end
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		local kind = prompt:GetAttribute("HubProp")
		if typeof(kind) ~= "string" or not prompt:IsDescendantOf(plaza) then
			return
		end
		-- Not from a car: sitting on a bench while driving lifted the whole car onto it (the car
		-- is welded round the avatar), and E is also the key that gets you out.
		if player:GetAttribute("Driving") == true then
			return
		end
		local now = os.clock()
		if now - (last[player] or 0) < GAP then
			return
		end
		last[player] = now
		local at = prompt.Parent
		if kind == "bench" then
			if at and at:IsA("Seat") then
				sit(player, at)
			end
		elseif kind == "cocoa" or kind == "balloon" or kind == "snack" then
			hold(player, kind)
		elseif BURSTS[kind] and at then
			local a = at:FindFirstChildOfClass("Attachment")
			local e = a and a:FindFirstChild("Burst")
			if e and e:IsA("ParticleEmitter") then
				e:Emit(BURSTS[kind])
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		last[player] = nil
	end)
end

return HubProps
