--!strict
-- The Lantern Trail by night (shared/Lantern; server/Lantern checks the lamps):
--   the pale ghost light over each west farm's field while the trail leads there (only at night),
--   drifting off to the next farm once you've reached it;
--   the miller's ghost by his windmill from midnight till dawn, his diary (the pages you found)
--   at a tap;
--   his five field lamps: E (or a tap) at each lights it, flames as the server says they burn.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lantern = require(Shared:WaitForChild("Lantern")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any

local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Puzzle = require(script.Parent.StarCircle) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local LanternUi = {}

local PAPER = Color3.fromHex("#efe2bf")
local WISP = Color3.fromHex("#cfe8ff")

local function stepNow(): number
	local p = Quests.decode(Players.LocalPlayer:GetAttribute("SideQuests") :: string?)
	return p.lantern or 0
end

local function midnight(): boolean
	return clock.isNight() and Lantern.midnight(clock.dayPhase())
end

-- ---------------------------------------------------------------------------------------------
-- The miller's diary: the pages found so far, as torn pages in the order they were found.

local W, H = 620, 456

-- (found: how many pages they have, for previews; else from their step.)
function LanternUi.diary(ctx: any, done: (() -> ())?, found: number?)
	local have = found or math.clamp(stepNow() - 3, 0, #Lantern.FOUND)
	local overlay, face = Puzzle.card(ctx, W, H)
	local function close()
		Kit.dismiss(overlay)
		if done then
			done()
		end
	end
	Kit.title(face, "📖 The miller's diary", 16, 28)
	Ui.text({ Text = "Light his lamps in the order of the pages", Body = true, TextSize = 19, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(20, 54), Size = UDim2.new(1, -40, 0, 24), Parent = face })
	local PW, PH, GAP = 180, 128, 16
	for k = 1, #Lantern.FOUND do
		local row = if k <= 3 then 0 else 1
		local col = if k <= 3 then k - 1 else k - 4
		local inRow = if row == 0 then 3 else 2
		local x = (W - (PW * inRow + GAP * (inRow - 1))) / 2 + col * (PW + GAP)
		local y = 92 + row * (PH + GAP)
		local tilt = if k % 2 == 0 then 1.5 else -1.5
		local got = k <= have
		local page = Lantern.FOUND[k]
		local sheet = Ui.new("Frame", {
			Name = `Page{k}`,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(PW, PH),
			Rotation = tilt,
			BackgroundColor3 = if got then PAPER else Color3.fromHex("#d9d4c8"),
			Parent = face,
		}, { Ui.corner(10), Ui.stroke(2.5, Puzzle.INK), Ui.gradient(if got then "#f6ecd0" else "#e2ddd2", if got then "#e2d2a6" else "#cfc9bc") })
		if got then
			Ui.text({ Text = `Page {page}`, TextSize = 24, TextColor3 = Color3.fromHex("#6b3f1f"), Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 28), Parent = sheet })
			local words = Ui.text({
				Text = Lantern.PAGES[page],
				Body = true,
				TextSize = 17,
				TextScaled = true,
				TextWrapped = true,
				TextColor3 = Puzzle.INK,
				Position = UDim2.fromOffset(10, 36),
				Size = UDim2.new(1, -20, 1, -44),
				Parent = sheet,
			})
			Ui.new("UITextSizeConstraint", { MaxTextSize = 17, MinTextSize = 11, Parent = words })
		else
			Ui.text({ Text = "?", TextSize = 46, TextColor3 = Color3.fromHex("#9a9486"), Size = UDim2.fromScale(1, 1), Parent = sheet })
		end
	end
	Kit.buttons(face, H - 60, { { text = "Close", go = close } })
end

-- ---------------------------------------------------------------------------------------------
-- In the world.

local function part(parent: Instance, name: string, shape: Enum.PartType, size: Vector3, colour: Color3, material: Enum.Material, t: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Shape = shape
	p.Size = size
	p.Color = colour
	p.Material = material
	p.Transparency = t or 0
	p.Parent = parent
	return p
end

-- The pale light: a soft glowing ball with a halo, a light and a few motes.
local function wisp(parent: Instance): Part
	local core = part(parent, "GhostLight", Enum.PartType.Ball, Vector3.new(1.6, 1.6, 1.6), WISP, Enum.Material.Neon, 0.05)
	local halo = part(core, "Halo", Enum.PartType.Ball, Vector3.new(4, 4, 4), WISP, Enum.Material.Neon, 0.82)
	halo:SetAttribute("Follow", true)
	local l = Instance.new("PointLight")
	l.Color = WISP
	l.Range = 22
	l.Brightness = 1.6
	l.Shadows = false
	l.Parent = core
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(WISP)
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(1, 2)
	e.Rate = 6
	e.Speed = NumberRange.new(0.5, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Parent = core
	return core
end

-- The miller's ghost: a pale see-through old man in his apron and cap, a lamp in his hand.
local function ghost(parent: Instance, at: Vector3, face: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "MillerGhost"
	local pale = Color3.fromHex("#d8ecff")
	local cf = CFrame.lookAt(at, Vector3.new(face.X, at.Y, face.Z))
	local function bit(name: string, shape: Enum.PartType, size: Vector3, off: Vector3, colour: Color3?, rot: CFrame?)
		local p = part(m, name, shape, size, colour or pale, Enum.Material.Neon, 0.55)
		p.CFrame = cf * CFrame.new(off) * (rot or CFrame.identity)
	end
	local UP = CFrame.Angles(0, 0, math.pi / 2) -- (a cylinder standing up)
	-- His body fades to a wisp where his legs would be.
	bit("Wisp", Enum.PartType.Ball, Vector3.new(1.2, 1.4, 1.2), Vector3.new(0, 0.7, 0.15))
	bit("Hem", Enum.PartType.Ball, Vector3.new(2.3, 1.5, 2), Vector3.new(0, 1.55, 0))
	bit("Robe", Enum.PartType.Cylinder, Vector3.new(2.6, 2.1, 2.1), Vector3.new(0, 2.75, 0), nil, UP)
	bit("Chest", Enum.PartType.Ball, Vector3.new(2.3, 1.6, 1.9), Vector3.new(0, 3.85, 0))
	bit("Apron", Enum.PartType.Block, Vector3.new(1.5, 2.2, 0.1), Vector3.new(0, 2.6, -1.02), Color3.fromHex("#f2f8ff"))
	bit("Head", Enum.PartType.Ball, Vector3.new(1.35, 1.45, 1.35), Vector3.new(0, 5.15, 0))
	bit("Nose", Enum.PartType.Ball, Vector3.new(0.35, 0.35, 0.35), Vector3.new(0, 5.1, -0.68))
	bit("Beard", Enum.PartType.Ball, Vector3.new(1.15, 1.1, 0.8), Vector3.new(0, 4.6, -0.42), Color3.fromHex("#f4f9ff"))
	bit("Cap", Enum.PartType.Ball, Vector3.new(1.55, 0.9, 1.55), Vector3.new(0, 5.75, 0.05))
	bit("CapPeak", Enum.PartType.Cylinder, Vector3.new(0.12, 1.1, 1.1), Vector3.new(0, 5.6, -0.7), nil, UP)
	bit("ArmL", Enum.PartType.Cylinder, Vector3.new(2.2, 0.55, 0.55), Vector3.new(-1.25, 3.3, 0), nil, UP * CFrame.Angles(0.15, 0, 0))
	bit("ArmR", Enum.PartType.Cylinder, Vector3.new(1.9, 0.55, 0.55), Vector3.new(1.3, 3.75, -0.55), nil, CFrame.Angles(0.9, 0, 0) * UP)
	bit("HandL", Enum.PartType.Ball, Vector3.new(0.55, 0.55, 0.55), Vector3.new(-1.3, 2.2, 0))
	local lamp = part(m, "Lamp", Enum.PartType.Block, Vector3.new(0.6, 0.8, 0.6), Color3.fromHex("#ffd88a"), Enum.Material.Neon, 0.1)
	lamp.CFrame = cf * CFrame.new(1.35, 3.85, -1.45)
	local l = Instance.new("PointLight")
	l.Color = Color3.fromHex("#ffd88a")
	l.Range = 18
	l.Brightness = 1.4
	l.Shadows = false
	l.Parent = lamp
	m.Parent = parent
	return m
end

local function anchor(parent: Instance, name: string, x: number, y: number, z: number): Part
	local a = part(parent, name, Enum.PartType.Block, Vector3.new(1, 1, 1), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1)
	a.Position = Vector3.new(x, y, z)
	return a
end

local function prompt(parent: BasePart, action: string, object: string, reach: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = 0
	p.MaxActivationDistance = reach
	p.RequiresLineOfSight = false
	p.Enabled = false
	p.Parent = parent
	return p
end

LanternUi.ghost, LanternUi.wisp = ghost, wisp -- (for previews)

function LanternUi.start(ctx: any)
	local remotes = ReplicatedStorage:WaitForChild("Cartopia", 30)
	local remote = remotes and remotes:WaitForChild("Lantern", 30) :: RemoteEvent?
	local q = Quests.byId.lantern
	local lay = Lantern.current()
	if not q or not lay then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "LanternTrail"
	folder.Parent = workspace
	local FIRST = 3 -- (the step of the first farm the light leads to)
	local MILL = FIRST + #lay.lights -- (the windmill at midnight)
	local LAMPS = MILL + 1 -- (the lamps)
	local mill = q.steps[MILL]
	local player = Players.LocalPlayer
	local open = false

	-- The ghost light.
	local light: Part? = nil
	local home: Vector3? = nil -- where it hangs now
	local flight: { from: Vector3, to: Vector3, t0: number }? = nil
	local function lightAt(k: number): Vector3
		local s = lay.lights[k]
		return Vector3.new(s.x, s.y + 6, s.z)
	end

	-- The miller.
	local miller: Model? = nil
	local millerAnchor = anchor(folder, "MillerSpot", mill.x, mill.y + 3, mill.z)
	local diaryPrompt = prompt(millerAnchor, "Read his diary", "The miller's ghost", 14)
	diaryPrompt.Triggered:Connect(function()
		if open then
			return
		end
		open = true
		pcall(Sfx.click)
		LanternUi.diary(ctx, function()
			open = false
		end)
	end)

	-- The lamps' flames and prompts.
	local flames: { Part } = {}
	local lampPrompts: { ProximityPrompt } = {}
	for i, lamp in Lantern.LAMPS do
		local s = lay.lamps[i]
		-- (The lantern hangs 1 along the lamp's frame from its spot, facing the mill: QuestProps.)
		local dx, dz = mill.x - s.x, mill.z - s.z
		local len = math.max(1e-3, math.sqrt(dx * dx + dz * dz))
		local vx, vz = dx / len, dz / len
		local ux, uz = vz, -vx
		local fx, fz = s.x + ux * 1, s.z + uz * 1
		local f = part(folder, `Flame_{lamp.id}`, Enum.PartType.Block, Vector3.new(0.5, 0.75, 0.5), Color3.fromHex("#ffcf7a"), Enum.Material.Neon, 1)
		f.Position = Vector3.new(fx, s.y + 3.05, fz)
		local l = Instance.new("PointLight")
		l.Color = Color3.fromHex("#ffcf7a")
		l.Range = 14
		l.Brightness = 0.9
		l.Shadows = false
		l.Enabled = false
		l.Parent = f
		table.insert(flames, f)
		local a = anchor(folder, `Lamp_{lamp.id}`, fx, s.y + 3, fz)
		local p = prompt(a, "Light the lamp", `Lamp by {lamp.name}`, Lantern.NEAR)
		p.Triggered:Connect(function()
			if remote then
				remote:FireServer("light", lamp.id)
			end
		end)
		table.insert(lampPrompts, p)
	end
	local function litTonight(): number
		local v = player:GetAttribute("LanternLit")
		if type(v) ~= "string" then
			return 0
		end
		local night, n = string.match(v, "^(%-?%d+):(%-?%d+)$")
		if not night or tonumber(night) ~= Quests.nightId(DateTime.now().UnixTimestampMillis) then
			return 0
		end
		return tonumber(n) or 0
	end

	if remote then
		remote.OnClientEvent:Connect(function(what: string, n: number?)
			if what == "lit" and n then
				pcall(Sfx.key)
				if n >= #Lantern.LAMPS then
					ctx.toast("🏮 All five lamps burn!")
				else
					ctx.toast(`🏮 Lamp lit ({n} of {#Lantern.LAMPS})`)
				end
			elseif what == "out" then
				pcall(Sfx.error)
				ctx.toast("The lamps gutter out. Wrong one! Try again tomorrow at midnight.")
			end
		end)
	end

	-- (Before midnight at the windmill: when he'll come.)
	local told = 0
	local step = stepNow()
	player:GetAttributeChangedSignal("SideQuests"):Connect(function()
		step = stepNow()
	end)
	local was = step
	RunService.Heartbeat:Connect(function()
		local night = clock.isNight()
		local mid = midnight()
		local t = os.clock()
		-- The light: over the farm the trail leads to, at night.
		local want: Vector3? = nil
		if night and step >= FIRST and step < MILL then
			want = lightAt(step - FIRST + 1)
		end
		if was ~= step then
			-- Reached a farm: it flies on to the next (or sinks toward the mill after the last).
			if light and home and step == was + 1 and step > FIRST and step <= MILL then
				local to = if want then want else Vector3.new(mill.x, mill.y + 12, mill.z)
				flight = { from = home, to = to, t0 = t }
			end
			was = step
		end
		if (want or flight) and not light then
			light = wisp(folder)
		end
		if light then
			local pos: Vector3
			if flight then
				local f = flight
				local a = math.clamp((t - f.t0) / 7, 0, 1)
				local e = a * a * (3 - 2 * a)
				pos = f.from:Lerp(f.to, e) + Vector3.new(0, math.sin(e * math.pi) * 40, 0)
				if a >= 1 then
					flight = nil
					home = want
				end
			elseif want then
				home = want
				pos = want
			else
				light:Destroy()
				light = nil
				home = nil
				pos = Vector3.zero
			end
			if light then
				local bob = Vector3.new(math.sin(t * 0.7) * 2.5, math.sin(t * 1.3) * 0.8, math.cos(t * 0.5) * 2.5)
				light.Position = pos + bob
				local halo = light:FindFirstChild("Halo") :: Part?
				if halo then
					halo.Position = light.Position
					halo.Transparency = 0.8 + math.sin(t * 2.2) * 0.06
				end
				-- (Past the last farm it fades into the mill.)
				if not want and not flight then
					light:Destroy()
					light = nil
				end
			end
		end
		-- The miller: from midnight till dawn, while his lamps wait.
		local show = mid and (step == MILL or step == LAMPS)
		if show and not miller then
			local lamps = lay.lamps
			miller = ghost(folder, Vector3.new(mill.x + 3, mill.y, mill.z), Vector3.new(lamps[3].x, mill.y, lamps[3].z))
		elseif not show and miller then
			miller:Destroy()
			miller = nil
		end
		if miller then
			local lift = math.sin(t * 1.1) * 0.25
			miller:PivotTo(miller:GetPivot() + Vector3.new(0, lift - (miller:GetAttribute("Lift") :: number? or 0), 0))
			miller:SetAttribute("Lift", lift)
		end
		diaryPrompt.Enabled = show and step >= MILL
		-- Not midnight yet at the windmill.
		if step == MILL and not mid and t - told > 60 then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and (root.Position - Vector3.new(mill.x, root.Position.Y, mill.z)).Magnitude < 40 then
				told = t
				local mins = math.max(1, math.ceil((clock.nextPhaseAt(Lantern.MID_FROM) - DateTime.now().UnixTimestampMillis) / 60000))
				ctx.toast(`The windmill creaks. The miller walks at midnight, in about {mins} min.`)
			end
		end
		-- The lamps.
		local done = step >= Quests.DONE
		local n = if done then 0 else litTonight()
		for i, f in flames do
			local on = not done and step == LAMPS and n >= i
			f.Transparency = if on then 0.1 + math.sin(t * 9 + i) * 0.05 else 1
			local l = f:FindFirstChildOfClass("PointLight")
			if l then
				l.Enabled = on
			end
			lampPrompts[i].Enabled = step == LAMPS and mid and n >= 0 and n < i
		end
	end)
end

return LanternUi
