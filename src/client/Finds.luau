--!strict
-- The far places' hidden finds on the client (shared/Finds: Mango Key's seashells, the Sundown
-- Badlands' gold nuggets; server/Finds decides when one is reached):
--   - draws the ones this player hasn't found yet while they're there (def.on, the player's
--     attribute set by the place's own client module), standing up, turning slowly and bobbing;
--   - when the server says one is found it bursts, plays a soft sparkle and shows "🐚 7 / 30";
--   - the counter: a small pill in the top-centre stack (client/RacewayHud.layout), only while
--     there (no HUD button of its own: Kegan, 2026-12-23); tapping it opens the tracker
--     (client/FindsPanel). Popups/Shells and Popups/Nuggets show the prize card for all of them.
-- They're made on this player's screen only, so a found one simply isn't drawn, and they collide
-- with nothing.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion) :: any
local Juice = require(script.Parent.Juice)
local Held = require(script.Parent.Held) :: any

local Finds = {}

local SPIN = 0.9 -- radians a second
local NEAR = 500 -- only ones this close to the camera move

local player = Players.LocalPlayer

function Finds.part(m: Model, name: string, size: Vector3, cf: CFrame, color: Color3, mesh: Vector3?, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = material or Enum.Material.SmoothPlastic
	p.Reflectance = 0.06
	p.Color = color
	p.Size = if mesh then size * mesh else size
	p.CFrame = cf
	if mesh then
		-- (A sphere mesh fills the part's box, so it stretches into an egg or a flat dome: a Ball part
		-- is always round.)
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = p
	end
	p.Parent = m
	return p
end

local function root(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

export type Def = {
	set: any, -- shared/IslandShells, shared/DesertNuggets
	name: string,
	on: string, -- the player's attribute that's true while they're at the place
	icon: string, -- beside a hint, on a toast
	picture: ((parent: Instance, size: number, at: UDim2, z: number) -> GuiObject)?, -- the counter's, if not the icon
	pill: string, -- the counter's name in client/RacewayHud's stack
	panel: string, -- the tracker (Hud.open)
	light: Color3,
	sparkle: ColorSequence,
	model: (m: Model, s: any) -> Part, -- builds one in m round the origin; its main part
}

function Finds.new(def: Def): any
	local set = def.set
	local folder: Folder? = nil
	local models: { [string]: { model: Model, base: Vector3, phase: number } } = {}
	local known: { [string]: boolean }? = nil
	local pill: { holder: Frame, count: TextLabel }? = nil
	local Client = {}

	local function build(s: any): Model
		local m = Instance.new("Model")
		m.Name = `{def.name}_{s.id}`
		local core = def.model(m, s)
		m.PrimaryPart = core
		local light = Instance.new("PointLight")
		light.Color = def.light
		light.Range = 10
		light.Brightness = 1.1
		light.Shadows = false
		light.Parent = core
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Name = "Sparkle"
		sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkle.Color = def.sparkle
		sparkle.LightEmission = 1
		sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
		sparkle.Transparency = NumberSequence.new(0.15)
		sparkle.Lifetime = NumberRange.new(0.8, 1.3)
		sparkle.Rate = 4
		sparkle.Speed = NumberRange.new(0.6, 2)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Parent = core
		return m
	end

	local function found(): { [string]: boolean }?
		local text = player:GetAttribute(set.ATTR)
		if type(text) ~= "string" then
			return nil
		end
		return set.decode(text)
	end

	-- ---- The counter ------------------------------------------------------------------------------

	local function refreshPill()
		local p = pill
		local have = found()
		if p and have then
			local n = set.count(have)
			Ui.setText(p.count, `{n} / {set.TOTAL}`)
			Ui.setColor(p.count, if n >= set.TOTAL then Color3.fromHex("#ffd23f") else Ui.WHITE)
		end
	end

	local function showPill(on: boolean)
		local RacewayHud = require(script.Parent.RacewayHud) :: any
		if not on then
			if pill then
				pill.holder:Destroy()
				pill = nil
				RacewayHud.layout()
			end
			return
		end
		if pill then
			return
		end
		local parent = root()
		if not parent then
			return
		end
		local shadow, face = Ui.pill({
			Name = def.pill,
			ZIndex = 38,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 136),
			Size = UDim2.fromOffset(136, 44),
			Parent = parent,
		}, 22)
		if def.picture then
			def.picture(face, 36, UDim2.fromOffset(33, 22), face.ZIndex + 1)
		else
			Ui.emojiIcon({ Text = def.icon, TextSize = 26, Position = UDim2.fromOffset(16, 0), Size = UDim2.fromOffset(34, 44), Parent = face })
		end
		local count = Ui.text({ Name = "Count", Text = "", TextSize = 24, Position = UDim2.fromOffset(52, 0), Size = UDim2.new(1, -64, 1, 0), Stroke = 2, Parent = face })
		local tap = Instance.new("TextButton")
		tap.Name = "Tap"
		tap.Text = ""
		tap.BackgroundTransparency = 1
		tap.Size = UDim2.fromScale(1, 1)
		tap.ZIndex = face.ZIndex + 5
		tap.Parent = face
		Ui.onTap(tap, function()
			local Hud = require(script.Parent:WaitForChild("Hud")) :: any
			if Hud.open then
				Hud.open(def.panel)
			end
		end)
		pill = { holder = shadow, count = count }
		refreshPill()
		pcall(Motion.pop, shadow)
		RacewayHud.layout()
	end

	-- ---- In the world -------------------------------------------------------------------------------

	-- A found one comes up in your hand for a moment (client/Held), with a burst of sparkles; or, if you're
	-- driving, flies up and fades.
	local function collect(id: string)
		local entry = models[id]
		models[id] = nil
		if not entry then
			return
		end
		local m = entry.model
		local core = m.PrimaryPart
		local sparkle = core and core:FindFirstChild("Sparkle") :: ParticleEmitter?
		if sparkle then
			sparkle.Speed = NumberRange.new(6, 12)
			sparkle:Emit(30)
		end
		if Held.take(m) then
			return
		end
		local info = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") then
				TweenService:Create(p, info, { Transparency = 1, Position = p.Position + Vector3.new(0, 5, 0) }):Play()
			end
		end
		task.delay(1.4, function()
			m:Destroy()
		end)
	end

	local function clear()
		for id, e in models do
			e.model:Destroy()
			models[id] = nil
		end
	end

	local function there(): boolean
		return player:GetAttribute(def.on) == true
	end

	local function sync()
		local have = found()
		if not have then
			return -- not loaded yet
		end
		local first = known == nil
		local fresh = 0
		for _, s in set.LIST do
			if have[s.id] then
				if not first and not (known :: any)[s.id] then
					fresh += 1
				end
				if models[s.id] then
					collect(s.id)
				end
			end
		end
		known = have
		refreshPill()
		if not there() then
			clear()
			return
		end
		local f = folder
		if not f then
			f = Instance.new("Folder")
			f.Name = def.name
			f.Parent = workspace
			folder = f
		end
		for _, s in set.LIST do
			if not have[s.id] and not models[s.id] then
				local m = build(s)
				local base = Vector3.new(s.x, s.y, s.z)
				m:PivotTo(CFrame.new(base))
				m.Parent = f
				models[s.id] = { model = m, base = base, phase = (#s.id * 1.3) % (2 * math.pi) }
			end
		end
		if fresh > 0 then
			local n = set.count(have)
			local spot = Juice.playerSpot()
			if spot then
				Juice.world(spot, { size = 7 })
			end
			local Sfx = require(script.Parent.Sounds.Sfx) :: any
			Sfx.sparkle()
			local parent = root()
			if parent and n < set.TOTAL then
				local Hud = require(script.Parent:WaitForChild("Hud")) :: any
				if Hud.toast then
					Hud.toast(`{def.icon} {n} / {set.TOTAL}`)
				end
			end
		end
	end

	-- For the previews (tools/emulate/islandshells.luau).
	Client._sync = sync
	Client._pill = showPill
	Client._build = build

	function Client.start()
		local function came()
			local on = there()
			pcall(showPill, on)
			local ok, err = pcall(sync)
			if not ok then
				warn(`{def.name}:`, err)
			end
		end
		player:GetAttributeChangedSignal(set.ATTR):Connect(function()
			local ok, err = pcall(sync)
			if not ok then
				warn(`{def.name}:`, err)
			end
		end)
		player:GetAttributeChangedSignal(def.on):Connect(came)
		task.spawn(came)
		-- In a race (or a heist, a job...) the counter steps out of the stack and comes back after.
		task.spawn(function()
			local RaceLock = require(script.Parent.RaceLock) :: any
			while true do
				task.wait(0.5)
				local p = pill
				if p then
					local busy = RaceLock.active and RaceLock.active() == true
					if p.holder.Visible == busy then
						p.holder.Visible = not busy
						local RacewayHud = require(script.Parent.RacewayHud) :: any
						RacewayHud.layout()
					end
				end
			end
		end)
		RunService.RenderStepped:Connect(function()
			local cam = workspace.CurrentCamera
			if not cam or next(models) == nil then
				return
			end
			local at = cam.CFrame.Position
			local t = os.clock()
			for _, e in models do
				if (e.base - at).Magnitude < NEAR then
					local bob = math.sin(t * 1.6 + e.phase) * 0.35
					e.model:PivotTo(CFrame.new(e.base + Vector3.new(0, bob, 0)) * CFrame.Angles(0, t * SPIN + e.phase, 0))
				end
			end
		end)
	end

	return Client
end

return Finds
