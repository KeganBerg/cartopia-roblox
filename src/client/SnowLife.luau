--!strict
-- Life in Snowcrest Peaks (shared/SnowFolk says who and where): couples strolling round the plaza,
-- skaters on the rink, ice fishers, guests at the lodge's fire bowl, bathers in the hot springs, the
-- patrol; wood smoke curling off the chimneys and steam off the pools. Built once, the first time
-- you come up Whitepine Pass (nothing before), drawn only while you're there (the player's
-- InSnowcrest attribute, client/Snowcrest) and only the ones near the camera; phones get about half
-- of the people and thinner smoke. Also the mountains' soft wind (client/PlaceSounds' "snowcrest").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Folk = require(Shared:WaitForChild("SnowFolk")) :: any
local SnowPlaces = require(Shared:WaitForChild("SnowPlaces")) :: any
local TownLife = require(script.Parent.TownLife) :: any
local Detail = require(script.Parent.Detail) :: any

local SnowLife = {}

local player = Players.LocalPlayer
local HIDDEN = CFrame.new(0, -10000, 0)
local K = TownLife._K :: number -- studs per figure unit
local LEG = TownLife.LEG :: number
local PEOPLE_NEAR = 260 -- people drawn this close to the camera
local PUFF_NEAR = 750 -- smoke and steam this close
local BLADE = 0.3 -- a skate's blade lifts its boot this far off the ice

-- Something carried: rides on one of the figure's bones (TownLife.pose's order).
local ARM_R, SHIN_L, SHIN_R = 9, 6, 7
type Prop = { part: BasePart, bone: number, rest: CFrame, foot: boolean? }
type Person = { one: any, fig: any, stride: number, shown: boolean, props: { Prop } }
type Puff = { at: Vector3, emitter: ParticleEmitter }

local folk: { Person } = {}
local puffs: { Puff } = {}
local folder: Folder? = nil

local function newPart(parent: Instance, name: string, size: Vector3, color: string, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Color = Color3.fromHex(color)
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = HIDDEN
	p.Parent = parent
	return p
end

-- ---- What they wear ------------------------------------------------------------------------------

-- (Always winter up here, whatever the season back home.)
local COATS = { "#c62828", "#1f4e79", "#2e7d32", "#f9a825", "#6a3d8f", "#d9562b", "#24607a", "#8e1f4f", "#455a64" }
local BEANIES = { "#d32f2f", "#1976d2", "#388e3c", "#fbc02d", "#7b1fa2", "#f4f1ea" }
local TROUSERS = { "#263238", "#37474f", "#283593", "#4e342e", "#212121" }
local BOOTS = { "#5d4037", "#2b2b2b", "#7a4e2e" }
local SWIM = { "#ff6f61", "#1f8a8c", "#ffd54f", "#3f51b5", "#f48fb1", "#43a047" }
local HAIR = { "short", "bun", "ponytail", "curly", "buzz", "bun", "short" }
local HAIR_COLS = { "#3e2723", "#212121", "#6d4c41", "#fbc02d", "#bf360c", "#8d6e63" }
local MUGS = { "#c62828", "#f4f1ea", "#1f4e79", "#2e7d32" }

local function dress(p: any, o: any)
	local id = o.id
	p.type = "walker"
	local look, colors = p.look, p.colors
	look.keep = true -- (the figure's model carries parts of ours: skates, a mug)
	look.skirt = nil
	if o.dress == "swim" then
		look.top = "tee"
		look.hair = HAIR[id % #HAIR + 1]
		look.shorts = true
		look.shoes = colors.skin
		colors.shirt = SWIM[id % #SWIM + 1]
		colors.pants = colors.shirt
		colors.hair = HAIR_COLS[(id * 5) % #HAIR_COLS + 1]
		return
	end
	look.top = if id % 3 == 0 then "hoodie" else "jacket"
	look.coat = COATS[(id * 4) % #COATS + 1]
	look.trim = "#f4f1ea"
	look.hair = "beanie"
	look.shorts = false
	look.shoes = BOOTS[id % #BOOTS + 1]
	colors.hair = BEANIES[(id * 5) % #BEANIES + 1]
	colors.pants = TROUSERS[id % #TROUSERS + 1]
	if o.dress == "patrol" then
		look.top, look.coat = "jacket", "#c62828"
		colors.shirt, colors.pants, colors.hair = "#fafafa", "#212121", "#c62828"
	elseif o.dress == "crew" then
		look.top, look.coat = "jacket", "#ff7a00"
		colors.shirt, colors.pants, colors.hair = "#fdd835", "#263238", "#1e88e5"
	end
	if o.kind == "skate" then
		look.shoes = if id % 2 == 0 then "#fafafa" else "#2b2b2b"
	end
end

-- ---- Building ------------------------------------------------------------------------------------

local function buildFolk(parent: Instance)
	local phone = Detail.low()
	for i, o in Folk.people() do
		-- (Phones: every other one.)
		if phone and i % 2 == 0 then
			continue
		end
		local p = TownLife.person(`{o.id * 7919}:snowfolk`, "", { 0, 0 })
		dress(p, o)
		local fig = TownLife.figure(p, parent)
		for _, x in fig.model:GetDescendants() do
			if x:IsA("BasePart") then
				x.CanCollide = false
				x.CanTouch = false
				x.CanQuery = false
				x.CastShadow = false
			end
		end
		local props: { Prop } = {}
		if o.kind == "skate" then
			-- A steel blade under each boot, on two short posts.
			for _, bone in { SHIN_L, SHIN_R } do
				-- (From the sole, found in draw: a figure's legs change when its meshes come, TownLife.figure.)
				table.insert(props, { part = newPart(fig.model, "SkateBlade", Vector3.new(0.1, 0.14, 1.15), "#cfd8dc", Enum.Material.Metal), bone = bone, foot = true, rest = CFrame.new(0, -0.24, 0) })
				for _, e in { -0.3, 0.3 } do
					table.insert(props, { part = newPart(fig.model, "SkatePost", Vector3.new(0.12, 0.2, 0.16), "#90a4ae", Enum.Material.Metal), bone = bone, foot = true, rest = CFrame.new(0, -0.09, e) })
				end
			end
		elseif o.sip then
			-- A mug of something hot in the right hand, level while the arm's half raised.
			local hand = CFrame.new(0, -0.215 * fig.k, 0.035 * fig.k) * CFrame.Angles(0.95, 0, 0)
			local c = MUGS[o.id % #MUGS + 1]
			table.insert(props, { part = newPart(fig.model, "Mug", Vector3.new(0.5, 0.42, 0.42), c, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder), bone = ARM_R, rest = hand * CFrame.Angles(0, 0, math.pi / 2) })
			table.insert(props, { part = newPart(fig.model, "Cocoa", Vector3.new(0.03, 0.34, 0.34), "#5d3a22", Enum.Material.SmoothPlastic, Enum.PartType.Cylinder), bone = ARM_R, rest = hand * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, math.pi / 2) })
		end
		table.insert(folk, { one = o, fig = fig, stride = o.id, shown = true, props = props })
	end
end

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
-- A soft curl that swells and thins out as it drifts off.
local function puff(parent: Instance, name: string, at: Vector3, width: number, set: { [string]: any })
	local p = newPart(parent, name, Vector3.new(width, 0.2, width), "#ffffff", Enum.Material.SmoothPlastic)
	p.Transparency = 1
	p.CFrame = CFrame.new(at)
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = SMOKE
	e.EmissionDirection = Enum.NormalId.Top
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-14, 14)
	e.LightInfluence = 1
	for k, v in set do
		(e :: any)[k] = v
	end
	e.Enabled = false
	e.Parent = p
	table.insert(puffs, { at = at, emitter = e })
end

local function buildPuffs(parent: Instance)
	local thin = if Detail.low() then 0.5 else 1
	for _, c in Folk.chimneys() do
		local s = c[4]
		puff(parent, "ChimneySmoke", Vector3.new(c[1], c[2], c[3]), 0.8 * s, {
			Color = ColorSequence.new(Color3.fromHex("#eef1f4"), Color3.fromHex("#c3cbd2")),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.08, 0.6), NumberSequenceKeypoint.new(0.6, 0.82), NumberSequenceKeypoint.new(1, 1) }),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1 * s), NumberSequenceKeypoint.new(1, 6.5 * s) }),
			Lifetime = NumberRange.new(5, 7),
			Rate = 4 * thin,
			Speed = NumberRange.new(2.6, 3.8),
			SpreadAngle = Vector2.new(6, 6),
			Acceleration = Vector3.new(0.5, 0.1, 0.25),
		})
	end
	for _, c in SnowPlaces.steam() do
		local w = c[4]
		puff(parent, "PoolSteam", Vector3.new(c[1], c[2] + 0.2, c[3]), w * 0.8, {
			Color = ColorSequence.new(Color3.fromHex("#ffffff")),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.84), NumberSequenceKeypoint.new(0.6, 0.9), NumberSequenceKeypoint.new(1, 1) }),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2 + w * 0.08), NumberSequenceKeypoint.new(1, 6 + w * 0.2) }),
			Lifetime = NumberRange.new(4, 6),
			Rate = (2.5 + w * 0.35) * thin,
			Speed = NumberRange.new(1, 2),
			SpreadAngle = Vector2.new(14, 14),
			Acceleration = Vector3.new(0.25, 0.15, 0.1),
		})
	end
end

local function build()
	local f = Instance.new("Folder")
	f.Name = "SnowLife"
	f.Parent = workspace
	folder = f
	buildFolk(f)
	buildPuffs(f)
end

-- ---- Drawing -------------------------------------------------------------------------------------

local LEGS_STRAIGHT = { { 0, 0 }, { 0, 0 } }
local LEGS_SIT = { { -math.pi / 2, math.pi / 2 }, { -math.pi / 2, math.pi / 2 } }
local LEGS_FISH = { { -1.35, 1.2 }, { -1.5, 1.45 } }
local LEGS_SOAK = { { -1.35, 0.35 }, { -1.25, 0.2 } }

-- The right arm bringing the mug up for a sip now and then (up: 0 held .. 1 at the lips).
local function sipping(k: number): CFrame
	local up = math.max(0, math.sin(k * 0.42)) ^ 8
	return CFrame.Angles(-0.9 - up * 1.15, 0, 0) * CFrame.Angles(0, 0, -0.12 - up * 0.2)
end

local function hide(f: Person, list: { BasePart }, cfs: { CFrame })
	if not f.shown then
		return
	end
	f.shown = false
	f.fig.shown = true
	TownLife.hideFigure(f.fig, list, cfs)
	for _, p in f.props do
		table.insert(list, p.part)
		table.insert(cfs, HIDDEN)
	end
end

local function draw(f: Person, t: number, dt: number, eye: Vector3, list: { BasePart }, cfs: { CFrame })
	local o = f.one
	local x, y, z, yaw = Folk.at(o, t)
	local at = Vector3.new(x, y, z)
	if (at - eye).Magnitude > PEOPLE_NEAR then
		hide(f, list, cfs)
		return
	end
	f.shown = true
	local k = t + o.id * 3.7
	local base = CFrame.new(at) * CFrame.Angles(0, yaw, 0)
	local pose: any
	if o.kind == "walk" then
		f.stride += math.abs(o.speed) * dt / K * 14
		local swing = math.sin(f.stride) * 0.5
		local legs, arms = {}, {}
		for i, sd in { -1, 1 } do
			legs[i] = { swing * sd, math.max(0, math.cos(f.stride) * sd) * 0.55 }
			arms[i] = CFrame.Angles(-swing * sd * 0.75, 0, 0) * CFrame.Angles(0, 0, sd * 0.1)
		end
		-- (Couples turn to each other now and then.)
		local toward = if math.abs(o.side) > 1 and math.abs(o.side) < 2 then math.max(0, math.sin(k * 0.35)) ^ 4 * 0.7 * math.sign(o.side) else 0
		pose = { hip = LEG + math.abs(math.cos(f.stride)) * 0.02, lean = 0.05, twist = swing * 0.1, nod = -0.03, look = toward - swing * 0.08, legs = legs, arms = arms }
	elseif o.kind == "skate" then
		-- Long easy glides: one leg pushes out behind while the other carries, swaying over it.
		f.stride += dt * (1.4 + math.abs(o.speed) * 0.12)
		local s = math.sin(f.stride)
		local legs, arms = {}, {}
		for i, sd in { -1, 1 } do
			local push = math.max(0, s * sd)
			legs[i] = { -0.28 + push * 0.75, 0.45 - push * 0.1 }
			arms[i] = if o.id % 3 == 0
				then CFrame.Angles(0.55, 0, 0) * CFrame.Angles(0, 0, -sd * 0.22) -- (hands clasped behind)
				else CFrame.Angles(-s * sd * 0.6, 0, 0) * CFrame.Angles(0, 0, sd * 0.32)
		end
		base = CFrame.new(at) * CFrame.Angles(0, yaw + s * 0.1, 0) * CFrame.new(s * 0.35, BLADE, 0) * CFrame.Angles(0, 0, -s * 0.05)
		pose = { hip = LEG - 0.012, lean = 0.24, twist = -s * 0.12, nod = -0.2, look = 0, legs = legs, arms = arms }
	elseif o.kind == "sit" then
		base *= CFrame.new(0, 0.25 - TownLife.SIT_HIP * f.fig.k, 0)
		local rest = CFrame.Angles(-0.5, 0, 0)
		pose = { hip = TownLife.SIT_HIP, lean = -0.08, twist = 0, nod = 0.02, look = math.sin(k * 0.33) * 0.45, legs = LEGS_SIT, arms = { rest * CFrame.Angles(0, 0, 0.12), if o.sip then sipping(k) else rest * CFrame.Angles(0, 0, -0.12) } }
	elseif o.kind == "fish" then
		-- Bent over the hole, hands together, now and then a nod at the line.
		base *= CFrame.new(0, 0.25 - TownLife.SIT_HIP * f.fig.k, 0)
		local twitch = math.max(0, math.sin(k * 0.6)) ^ 14 * 0.25
		pose = { hip = TownLife.SIT_HIP, lean = 0.26, twist = 0, nod = 0.14 + math.sin(k * 0.5) * 0.04, look = math.sin(k * 0.21) * 0.15, legs = LEGS_FISH, arms = { CFrame.Angles(-0.85 - twitch, 0, 0) * CFrame.Angles(0, 0, 0.3), CFrame.Angles(-0.85 - twitch, 0, 0) * CFrame.Angles(0, 0, -0.3) } }
	elseif o.kind == "soak" then
		-- Sat back in the warm water, arms out along the rim, breathing slow.
		local breath = math.sin(k * 0.9) * 0.012
		base *= CFrame.new(0, 0.3 - TownLife.SIT_HIP * f.fig.k, 0)
		pose = { hip = TownLife.SIT_HIP + breath, lean = -0.2, twist = 0, nod = 0.02, look = math.sin(k * 0.24) * 0.35, legs = LEGS_SOAK, arms = { CFrame.Angles(0.15, 0, 0) * CFrame.Angles(0, 0, -1.15), CFrame.Angles(0.15, 0, 0) * CFrame.Angles(0, 0, 1.15) } }
	else
		-- Standing about, talking: a hand up now and then, weight shifting.
		local talk = math.max(0, math.sin(k * 0.55)) ^ 4
		pose = { hip = LEG, lean = 0.02, twist = math.sin(k * 0.3) * 0.08, nod = math.sin(k * 1.3) * 0.04 * talk, look = math.sin(k * 0.27) * 0.25, legs = LEGS_STRAIGHT, arms = { CFrame.Angles(-talk * 0.8, 0, 0) * CFrame.Angles(0, 0, -0.12), if o.sip then sipping(k) else CFrame.Angles(0, 0, 0.12) } }
	end
	local bones = TownLife.pose(f.fig, base, pose, eye, list, cfs)
	local sole = CFrame.new(0, -(f.fig.shin + f.fig.ankle) * f.fig.k, 0.02 * f.fig.k)
	for _, p in f.props do
		table.insert(list, p.part)
		table.insert(cfs, bones[p.bone] * (if p.foot then sole * p.rest else p.rest))
	end
end

-- One frame (for client/SnowLife.start and the emulator); `eyeAt` the camera's position.
function SnowLife.attach(): (rawDt: number, eyeAt: Vector3?) -> ()
	local away = true
	local t = 0
	local nextPuffs = 0
	return function(rawDt: number, eyeAt: Vector3?)
		t += rawDt
		local on = player:GetAttribute("InSnowcrest") == true
		if not on and away then
			return
		end
		local list: { BasePart }, cfs: { CFrame } = {}, {}
		if not on then
			away = true
			for _, f in folk do
				hide(f, list, cfs)
			end
			for _, p in puffs do
				p.emitter.Enabled = false
			end
		else
			if not folder then
				build()
			end
			if away then
				away = false
				nextPuffs = 0
			end
			local cam = workspace.CurrentCamera
			local eye = eyeAt or (cam and cam.CFrame.Position) or Vector3.zero
			local dt = math.min(rawDt, 0.1)
			for _, f in folk do
				draw(f, t, dt, eye, list, cfs)
			end
			if t >= nextPuffs then
				nextPuffs = t + 0.5
				for _, p in puffs do
					local near = (p.at - eye).Magnitude < PUFF_NEAR
					if p.emitter.Enabled ~= near then
						p.emitter.Enabled = near
					end
				end
			end
		end
		if #list > 0 then
			workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

-- (client/SnowSkiers dresses its skiers the same.)
SnowLife.dress = dress

function SnowLife._folk(): ({ Person }, { Puff })
	return folk, puffs
end

function SnowLife.start()
	local step = SnowLife.attach()
	pcall(function()
		local PlaceSounds = require(script.Parent:WaitForChild("PlaceSounds")) :: any
		PlaceSounds.place("snowcrest", function(_p: Vector3): number
			return if player:GetAttribute("InSnowcrest") == true and player:GetAttribute("ExploringVale") ~= true then 1 else 0
		end)
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		step(dt)
	end)
end

return SnowLife
