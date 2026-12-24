--!strict
-- The Diamond Exchange heist on this player's screen (shared/Exchange lays out its lasers; server/
-- Heists publishes the heist as the world's "ExchangeHeist" attribute):
--
--   - the laser hall's red beams, always: the low ones on, the blinking ones on and off, the
--     sweeping one sliding back and forth (in step with the server's, so what you see is what
--     trips the alarm); gone once the cage is open;
--   - the dock's roll-up door up once the alarm panel's hacked;
--   - the cage's gate lifted, and the key lamps green, once both keys are turned;
--   - the sirens flashing once the alarm's gone.
--
-- Built on this client only (the Exchange itself is client/Exchange's), and only near it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ex = require(Shared:WaitForChild("Exchange")) :: any
local Heists = require(Shared:WaitForChild("Heists")) :: any

local ExchangeHeist = {}

local NEAR = 300 -- studs from the Exchange's middle: the beams are drawn within this
local GATE_UP = 12 -- studs the cage's gate lifts
local LIFT = 1.6 -- seconds it takes

local function blockFrame(): CFrame
	local ox, oz = Ex.toWorld(0, 0)
	return CFrame.new(ox, Ex.STREET_Y, oz) * CFrame.Angles(0, Ex.YAW, 0)
end

local function beamPart(parent: Instance, len: number): BasePart
	local p = Instance.new("Part")
	p.Name = "Laser"
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromHex("#ff2a2a")
	p.Size = Vector3.new(0.12, 0.12, len)
	p.Parent = parent
	-- (A soft red glow round the core.)
	local glow = Instance.new("Part")
	glow.Name = "LaserGlow"
	glow.Anchored = true
	glow.CanCollide = false
	glow.CanTouch = false
	glow.CanQuery = false
	glow.CastShadow = false
	glow.Material = Enum.Material.Neon
	glow.Color = Color3.fromHex("#ff6b6b")
	glow.Transparency = 0.82
	glow.Size = Vector3.new(0.4, 0.4, len)
	glow.Parent = p
	return p
end

-- The beams in `parent`, posed by update(state, now): state is the attribute decoded, or nil.
function ExchangeHeist.scene(parent: Instance): { update: (any, number) -> (), destroy: () -> () }
	local frame = blockFrame()
	local LH = Ex.LASERS
	local len = LH.l1 - LH.l0 - 0.6
	local ml = (LH.l0 + LH.l1) / 2
	local m = Instance.new("Model")
	m.Name = "ExchangeLasers"
	m.Parent = parent
	local beams = {}
	for _, z in Ex.lasers() do
		table.insert(beams, { z = z, p = beamPart(m, len) })
	end
	local function update(state: any, now: number)
		local t = if state then now - (tonumber(state.t0) or now) else now
		local off = state ~= nil and state.vault == "open"
		for _, b in beams do
			local a = if off then nil else Heists.laserAt(b.z, t)
			local glow = b.p:FindFirstChild("LaserGlow") :: BasePart?
			if a then
				local cf = frame * CFrame.new(a, Ex.P + b.z.h, ml)
				b.p.CFrame = cf
				b.p.Transparency = 0
				if glow then
					glow.CFrame = cf
					glow.Transparency = 0.82
				end
			else
				b.p.Transparency = 1
				if glow then
					glow.Transparency = 1
				end
			end
		end
	end
	return {
		update = update,
		destroy = function()
			m:Destroy()
		end,
	}
end

-- The building's own moving parts in `model` (client/Exchange's): the roll-up door up once hacked,
-- the gate `lift` studs up, the sirens lit or not. `home` keeps each gate part's shut place.
function ExchangeHeist.building(model: Instance, state: any, lift: number, lit: boolean, home: { [BasePart]: CFrame })
	local hacked = state ~= nil and state.hacked == true
	local alarm = state ~= nil and state.alarm == true
	for _, d in model:GetDescendants() do
		if not d:IsA("BasePart") then
			continue
		end
		local n = d.Name
		if n == "Rollup" then
			d.LocalTransparencyModifier = if hacked then 1 else 0
			d.CanCollide = not hacked
		elseif n == "VaultGate" then
			local h = home[d]
			if not h then
				h = d.CFrame
				home[d] = h
			end
			local want = h + Vector3.new(0, lift, 0)
			if d.CFrame ~= want then
				d.CFrame = want
			end
			d.CanCollide = lift < 6
		elseif n == "KeyLamp" then
			-- (Red until the cage opens, then green.)
			local open = state ~= nil and state.vault == "open"
			d.Color = Color3.fromHex(if open then "#35e06a" else "#ff3b30")
		elseif n == "Siren" then
			local glow = alarm and lit
			d.Material = if glow then Enum.Material.Neon else Enum.Material.Glass
			d.Color = Color3.fromHex(if glow then "#ff2a3a" else "#7a1712")
		end
	end
end

-- The gate's lift `since` seconds after the cage opened (eased).
function ExchangeHeist.lift(since: number?): number
	if not since then
		return 0
	end
	local f = math.clamp(since / LIFT, 0, 1)
	return GATE_UP * (1 - math.cos(math.pi * f)) / 2
end

function ExchangeHeist.start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", math.huge)
		local mid = blockFrame().Position
		local state: any = nil
		local rawSeen: any = false
		local function read()
			local raw = world:GetAttribute("ExchangeHeist")
			if raw == rawSeen then
				return
			end
			rawSeen = raw
			local ok, v = pcall(HttpService.JSONDecode, HttpService, raw :: any)
			state = if type(raw) == "string" and ok and type(v) == "table" then v else nil
		end
		world:GetAttributeChangedSignal("ExchangeHeist"):Connect(read)
		read()

		local scene: any = nil
		local home: { [BasePart]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
		local openedAt: number? = nil
		local lit = false
		local tick = 0
		RunService.RenderStepped:Connect(function(dt: number)
			local cam = workspace.CurrentCamera
			local away = if cam then (cam.CFrame.Position - mid).Magnitude else math.huge
			if away > Ex.NEAR then
				if scene then
					scene.destroy()
					scene = nil
				end
				return
			end
			local now = workspace:GetServerTimeNow()
			if away < NEAR then
				scene = scene or ExchangeHeist.scene(workspace)
				scene.update(state, now)
			elseif scene then
				scene.destroy()
				scene = nil
			end
			local open = state ~= nil and state.vault == "open"
			if open and not openedAt then
				openedAt = now
			elseif not open then
				openedAt = nil
			end
			tick += dt
			if tick >= 0.25 or (openedAt and now - openedAt < LIFT + 0.3) then
				if tick >= 0.25 then
					tick = 0
					lit = not lit
				end
				local model = workspace:FindFirstChild("DiamondExchange")
				if model then
					pcall(ExchangeHeist.building, model, state, ExchangeHeist.lift(if openedAt then now - openedAt else nil), lit, home)
				end
			end
		end)
	end)
end

return ExchangeHeist
