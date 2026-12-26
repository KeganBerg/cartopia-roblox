--!strict
-- Heat haze: the air shimmering over hot ground, only where it's hot.
--
--   - Over the road ahead: a few thin, near-invisible Glass sheets stand on the ground 80 to 300
--     studs in front of the camera, low and wide, and drift a little every frame. Roblox's Glass
--     bends whatever is behind it (high graphics only: HeatHaze.canBend), so the far road and horizon wobble like a
--     mirage. Nothing is closer than 80 studs, so the road you're steering along stays clear.
--   - Behind your own car's tail: one small Glass block that shimmers harder with the throttle,
--     like hot exhaust.
--   - Over fires, wherever they are: a small Glass sheet rippling just above the flames of the
--     nearest few parts tagged "HeatSource" (the Catacombs' and Endless Depths' torches, braziers
--     and fire jets while they burn, campfire embers, the Temple of the Sun's braziers), and a wide
--     band over the lava ahead of you (attribute HeatAlways: no flames to wait for). Each sheet
--     starts above the flames, so it never stands between you and the fire itself.
--   - Behind planes, helicopters and rockets flying over (client/SkyExtras calls HeatHaze.trail).
--   - Over your car's bonnet when you stop after a hard run (a hot engine), for a while.
--   - Over the Hub's fireworks mortars just after each fires (client/Fireworks calls HeatHaze.burst).
--
-- The road and exhaust shimmer: only in the Sundown Badlands (DayNight.desert) and on Mango Key
-- (DayNight.tropic), by day, out of doors and on the ground (not from the town's top-down view).
-- Never in the cold farms and town, except behind a car on boost, and never while it's snowing.
-- Fires shimmer anywhere. All of it is off unless graphics are set by hand to 9 or 10 (HeatHaze.canBend): other Glass
-- doesn't bend, it would only be a faint pane. Everything eases in and out, so it never pops. No
-- particles, no sound.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local ClockShift = require(script.Parent:WaitForChild("ClockShift")) :: any
local DayNight = require(script.Parent:WaitForChild("DayNight")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local TownWeather = require(script.Parent:WaitForChild("TownWeather")) :: any

local HeatHaze = {}

local player = Players.LocalPlayer

-- How see-through the Glass is at full heat: just enough to bend what's behind it, barely seen
-- itself. At no heat it's fully clear (Transparency 1: no bending at all).
HeatHaze.CLEAR = 0.985
-- The road sheets: how far ahead of the camera (studs), each wide enough to span the view there.
HeatHaze.AHEAD = { 80, 120, 170, 230, 300 }
-- Hidden when the camera is this high over the ground (top-down town view, roofs, flying).
HeatHaze.MAX_EYE = 45
-- Exhaust block: studs clear of the car's own back end (measured, carEnds) and above the road.
HeatHaze.TAIL_CLEAR = 1.4
HeatHaze.TAIL_UP = 1.6
-- Fires: how many shimmer at once (the nearest), and how near the camera they must be.
HeatHaze.FIRES = 6
HeatHaze.FIRE_REACH = 110
-- A heat source wider than this is a lava bed: one wide band over it, ahead of you.
HeatHaze.WIDE = 14
-- Hot engine: this many seconds near full speed makes it hot; it shimmers for HOT_FOR seconds once
-- you've stopped, easing out over the last third.
HeatHaze.HARD_RUN = 20
HeatHaze.HOT_FOR = 18
HeatHaze.BONNET = 0.65 -- how far to the car's nose from its middle the bonnet's middle is
HeatHaze.BONNET_UP = 4 -- the bonnet's top over the road
local FADE = 0.6 -- seconds to ease fully in or out

local folder: Folder? = nil
type Sheet = { part: Part, dist: number, phase: number, ground: number?, y: number?, amount: number, open: boolean }
local sheets: { Sheet } = {}
local tail: Part? = nil
local heat = 0 -- eased 0..1, the road sheets
local tailHeat = 0 -- eased 0..1, the exhaust
local driftAt = -math.huge -- when this car last drifted
-- The exhaust stays off this long after a drift, while the drift's smoke still hangs behind the car
-- (client/DriftFx's slowest puffs live 4.5 s): Glass hides any smoke seen through it.
HeatHaze.SMOKE_CLEAR = 5
type Plume = { part: Part, src: BasePart?, phase: number, amount: number, leaving: boolean }
local plumes: { Plume } = {}
local lastFires = -math.huge
-- Short-lived shimmers other modules hand in: a firework mortar's puff, a fly-over's engine trail.
-- Each keeps the same sheet all its life (slot), so sheets never swap between them mid-shimmer.
type Burst = { at: Vector3, w: number, born: number, life: number, trail: boolean, slot: number?, start: number, over: number? }
local bursts: { [string]: Burst } = {}
local burstSheets: { Part } = {}
local slotTaken: { [number]: boolean } = {}
local burstN = 0
local MAX_BURSTS = 4
local bonnet: Part? = nil
local bonnetHeat = 0
local hardRun = 0 -- seconds of the current run spent near full speed
local hotUntil = -math.huge
local lastGround = -math.huge
local eyeGround: number? = nil
local roofed = false -- a roof, canopy or ceiling over the camera: indoors, or in shade

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false
-- Only solid ground and buildings: not leaves, glass, people or the cars passing by.
rayParams.RespectCanCollide = true

-- Whether this player's Glass bends light at all. Seen in Studio (2026-12-26): it bends at graphics
-- levels 16 to 21; at 14 and under it bends nothing and shows as pale sheets. A game can't read what
-- Automatic is running at, so only a level set by hand to 9 or 10 bars counts.
function HeatHaze.canBend(): boolean
	if Detail.low() then
		return false
	end
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel
	end)
	return ok and level ~= Enum.SavedQualitySetting.Automatic and level.Value >= 9
end

local function glass(name: string, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.Glass
	p.Color = Color3.fromRGB(255, 246, 232)
	p.Transparency = 1
	p.Size = size
	p.Parent = folder
	return p
end

local function build()
	local f = Instance.new("Folder")
	f.Name = "HeatHaze"
	f.Parent = workspace
	folder = f
	for i, d in HeatHaze.AHEAD do
		-- Low and wide: a band on the road, taller further off so it reads at the same size.
		-- 3x the distance wide: past both sides of even a wide laptop screen, so no sheet's end shows.
		local part = glass("Shimmer", Vector3.new(d * 3, 0.8 + d * 0.012, 0.2))
		table.insert(sheets, { part = part, dist = d, phase = i * 1.37, ground = nil, y = nil, amount = 0, open = false })
	end
	tail = glass("ExhaustShimmer", Vector3.new(1.6, 1.1, 2.4))
	bonnet = glass("BonnetShimmer", Vector3.new(4, 3.5, 0.2))
	for _ = 1, MAX_BURSTS do
		table.insert(burstSheets, glass("BurstShimmer", Vector3.new(3, 4, 0.2)))
	end
	for i = 1, HeatHaze.FIRES do
		table.insert(plumes, { part = glass("FireShimmer", Vector3.new(2, 3, 0.2)), src = nil, phase = i * 2.11, amount = 0, leaving = false })
	end
end

-- Whether a heat source is burning now: lava always; a fire while any of its flames is lit (the
-- Catacombs' jets switch theirs on and off with the beat); embers with no flames always.
local function burning(src: BasePart): boolean
	if src:GetAttribute("HeatAlways") == true then
		return true
	end
	local has = false
	for _, c in src:GetChildren() do
		if c:IsA("ParticleEmitter") then
			has = true
			if c.Enabled then
				return true
			end
		end
	end
	return not has
end

-- Half the size of a part's box in the world's axes (a turned part too: Mount Ember's lava lake is a
-- cylinder on its side).
local function extent(src: BasePart): Vector3
	local cf, h = src.CFrame, src.Size / 2
	local function ab(v: Vector3): Vector3
		return Vector3.new(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
	end
	return ab(cf.RightVector) * h.X + ab(cf.UpVector) * h.Y + ab(cf.LookVector) * h.Z
end

-- The point of a part's world box nearest `p`.
local function nearestIn(src: BasePart, p: Vector3): Vector3
	local c, e = src.Position, extent(src)
	return Vector3.new(math.clamp(p.X, c.X - e.X, c.X + e.X), math.clamp(p.Y, c.Y - e.Y, c.Y + e.Y), math.clamp(p.Z, c.Z - e.Z, c.Z + e.Z))
end

-- How far a heat source counts as from the camera (a lava bed: from its nearest edge).
local function fireDistance(src: BasePart, camPos: Vector3): number
	return (camPos - nearestIn(src, camPos)).Magnitude
end

-- The nearest few burning heat sources, a few times a second.
local function pickFires(camPos: Vector3)
	local found: { { src: BasePart, d: number } } = {}
	for _, inst in CollectionService:GetTagged("HeatSource") do
		if inst:IsA("BasePart") and inst:IsDescendantOf(workspace) then
			local d = fireDistance(inst, camPos)
			if d < HeatHaze.FIRE_REACH and burning(inst) then
				table.insert(found, { src = inst, d = d })
			end
		end
	end
	table.sort(found, function(a, b)
		return a.d < b.d
	end)
	-- Keep a source on the plume it already has (no swapping mid-shimmer), then fill the rest.
	local want: { [BasePart]: boolean } = {}
	for i = 1, math.min(#found, HeatHaze.FIRES) do
		want[found[i].src] = true
	end
	for _, pl in plumes do
		-- (One that's gone out or fallen behind fades where it stands before its sheet moves on.)
		if pl.src then
			pl.leaving = not want[pl.src :: BasePart]
			want[pl.src :: BasePart] = nil
		end
	end
	for src in want do
		for _, pl in plumes do
			if not pl.src then
				pl.src = src
				pl.amount = 0
				pl.leaving = false
				break
			end
		end
	end
end

-- Ground height under (x, z), skipping people and cars; nil over nothing.
local function groundAt(x: number, z: number, top: number): RaycastResult?
	return workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -top + -400, 0), rayParams)
end

local function filter()
	local list: { Instance } = {}
	if folder then
		table.insert(list, folder)
	end
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(list, pl.Character)
		end
	end
	local driven = workspace:FindFirstChild("DrivenCar")
	if driven then
		table.insert(list, driven)
	end
	rayParams.FilterDescendantsInstances = list
end

-- How far the car you're driving reaches ahead of and behind the avatar root, measured once per car
-- (a kart and a limo are very different lengths).
local measured: Instance? = nil
local nose, rear = 9, 9
local function carEnds(root: BasePart)
	local car = workspace:FindFirstChild("DrivenCar")
	if not car or car == measured then
		return
	end
	local a, b = 0, 0
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local cf, h = root.CFrame:ToObjectSpace(d.CFrame), d.Size / 2
			local reach = math.abs(cf.RightVector.Z) * h.X + math.abs(cf.UpVector.Z) * h.Y + math.abs(cf.LookVector.Z) * h.Z
			a, b = math.max(a, reach - cf.Position.Z), math.max(b, reach + cf.Position.Z)
		end
	end
	if a > 2 and b > 2 then
		measured, nose, rear = car, math.min(a, 30), math.min(b, 30)
	end
end

-- How hot it is here and now, 0..1: warm places, by day, outdoors.
local function hotNow(): number
	if not (DayNight.desert or DayNight.tropic) then
		return 0
	end
	if DayNight.indoor ~= nil or DayNight.raceFog ~= nil then
		return 0
	end
	local phase = clock.dayPhase(ClockShift.now())
	local night, dusk = clock.nightAmount(phase), clock.duskAmount(phase)
	return math.clamp((1 - night) * (1 - dusk), 0, 1)
end

-- Snow falling here now (client/TownWeather's last frame; it stands down in the desert and on the island).
local function snowing(): boolean
	if DayNight.desert or DayNight.tropic then
		return false
	end
	local last = TownWeather.last
	local w = last and last.weather
	return w ~= nil and (tonumber(w.snow) or 0) > 0
end

local function ease(v: number, goal: number, dt: number): number
	local step = dt / FADE
	if v < goal then
		return math.min(goal, v + step)
	end
	return math.max(goal, v - step)
end

local function glassAt(p: Part, amount: number)
	p.Transparency = if amount <= 0.001 then 1 else 1 - (1 - HeatHaze.CLEAR) * amount
end

-- A short puff of shimmer standing on `at` (its foot), `width` wide, for `seconds` (a firework
-- mortar just fired). Anywhere, any weather; nothing on phones or low graphics.
function HeatHaze.burst(at: Vector3, width: number, seconds: number)
	burstN += 1
	local now = os.clock()
	bursts[`b{burstN}`] = { at = at, w = width, born = now, life = seconds, trail = false, start = now }
end

-- A moving engine's shimmer, centred on `at` this frame, `width` wide: call it every frame while it
-- flies, and with at = nil when it's gone (a fly-over's jet wash, client/SkyExtras). It also goes on
-- its own a moment after the calls stop.
function HeatHaze.trail(key: string, at: Vector3?, width: number)
	if not at then
		local gone = bursts[key]
		if gone and not gone.over then
			gone.over = os.clock()
		end
		return
	end
	local b = bursts[key]
	if b and not b.over then
		b.at, b.w, b.born = at, width, os.clock()
	else
		local now = os.clock()
		bursts[key] = { at = at, w = width, born = now, life = 0.3, trail = true, start = now }
	end
end

local function freeSlot(): number?
	for i = 1, MAX_BURSTS do
		if not slotTaken[i] then
			slotTaken[i] = true
			return i
		end
	end
	return nil
end

local function stepBursts(camPos: Vector3, t: number, off: boolean)
	local drawn: { [number]: boolean } = {}
	for key, b in bursts do
		local age = t - b.born
		if b.trail and not b.over and age > b.life then
			b.over = t -- (its calls stopped)
		end
		local ended = if b.trail then b.over ~= nil and t - (b.over :: number) > FADE else age > b.life
		if ended then
			bursts[key] = nil
		elseif not off then
			if not b.slot then
				-- (A fifth at once just goes without: never steals a sheet from one already showing.)
				b.slot = freeSlot()
				if b.trail then
					b.start = t
				elseif b.slot then
					b.born = t -- (swells in from now, however long since the call)
				else
					bursts[key] = nil
				end
			end
		end
		local i = b.slot
		if i and bursts[key] and not off then
			drawn[i] = true
			local p = burstSheets[i]
			local w = b.w
			local h = if b.trail then w * 0.6 else w * 1.6
			if math.abs(p.Size.X - w) > 0.01 or math.abs(p.Size.Y - h) > 0.01 then
				p.Size = Vector3.new(w, h, 0.2)
			end
			local at = if b.trail then b.at else b.at + Vector3.new(0, h * 0.5 + age * 2, 0)
			if not b.trail then
				-- Stood just behind the mortar as you see it, so the rocket's own trail rising out of
				-- it stays in front of the Glass (Glass hides particles seen through it).
				local away = Vector3.new(at.X - camPos.X, 0, at.Z - camPos.Z)
				if away.Magnitude > 0.5 then
					at += away.Unit * (w * 0.7)
				end
			end
			local face = Vector3.new(camPos.X, at.Y, camPos.Z)
			if (face - at).Magnitude < 0.5 then
				face = at + Vector3.zAxis
			end
			local ph = i * 1.7
			p.CFrame = CFrame.lookAt(at, face)
				* CFrame.new(math.sin(t * 6.1 + ph) * 0.05 * w, math.sin(t * 3.7 + ph) * 0.06 * h, 0)
				* CFrame.Angles(0, 0, math.sin(t * 4.3 + ph) * 0.05)
			-- A puff swells in fast and melts away; a trail eases in, then holds.
			local k = if b.trail
				then math.min(1, (t - b.start) / FADE) * (if b.over then math.max(0, 1 - (t - b.over) / FADE) else 1)
				else math.min(1, age / 0.15) * (1 - age / b.life)
			glassAt(p, k)
		end
	end
	-- Sheets no burst drew this frame go clear and free again.
	for j = 1, MAX_BURSTS do
		if not drawn[j] then
			glassAt(burstSheets[j], 0)
			slotTaken[j] = nil
		end
	end
	for _, b in bursts do
		if b.slot and not drawn[b.slot] then
			b.slot = nil
		end
	end
end

local function step(dt: number)
	local cam = workspace.CurrentCamera
	if not cam or not folder then
		return
	end
	local now = os.clock()
	local hot = if not HeatHaze.canBend() then 0 else hotNow()

	-- Grounds, a few times a second (the sheets drift between).
	local camPos = cam.CFrame.Position
	local look = cam.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.2 then
		flat = Vector3.new(0, 0, 0) -- looking straight down: no sheets
	else
		flat = flat.Unit
	end
	if hot > 0 and now - lastGround > 0.15 then
		lastGround = now
		filter()
		local top = camPos.Y + 80
		-- The ground under the camera itself (from the camera down, so a shop's floor, not its roof).
		local under = groundAt(camPos.X, camPos.Z, camPos.Y)
		eyeGround = if under then under.Position.Y else nil
		roofed = workspace:Raycast(camPos, Vector3.new(0, 80, 0), rayParams) ~= nil
		for _, s in sheets do
			local at = camPos + flat * s.dist
			local hit = groundAt(at.X, at.Z, top)
			s.ground = if hit then hit.Position.Y else nil
			-- Only over open, low ground: not on a wall or roof ahead, not over the sea.
			s.open = hit ~= nil
				and eyeGround ~= nil
				and math.abs(hit.Position.Y - (eyeGround :: number)) < 12
				and hit.Material ~= Enum.Material.Water
		end
	end

	local onGround = eyeGround ~= nil and not roofed and camPos.Y - (eyeGround :: number) < HeatHaze.MAX_EYE
	heat = ease(heat, if onGround and flat.Magnitude > 0 then hot else 0, dt)

	local t = now
	for _, s in sheets do
		local p = s.part
		-- Each band eases by itself: one that meets a wall, a hill or the sea ahead fades there.
		local wasOut = s.amount <= 0
		s.amount = ease(s.amount, if s.open and s.ground and flat.Magnitude > 0 then 1 else 0, dt)
		if s.ground and s.open then
			-- The ground's height eases too (it's only looked up a few times a second).
			local y = s.y
			s.y = if y and not wasOut then y + ((s.ground :: number) - y) * (1 - math.exp(-8 * dt)) else s.ground
		end
		local shownNow = heat * s.amount
		if shownNow > 0 and flat.Magnitude == 0 then
			glassAt(p, shownNow * math.clamp((s.dist - 60) / 60, 0.4, 1)) -- (looking down: fades where it stood)
		elseif shownNow > 0 and s.y then
			local at = camPos + flat * s.dist
			local h = p.Size.Y
			-- A slow sway sideways and a quicker ripple up and down, each sheet out of step.
			local side = flat:Cross(Vector3.yAxis)
			local wob = side * (math.sin(t * 0.55 + s.phase) * 2.2)
				+ Vector3.new(0, math.sin(t * 1.9 + s.phase * 2) * 0.18 * h, 0)
			local base = Vector3.new(at.X, (s.y :: number) + h * 0.5 - 0.15, at.Z) + wob
			local tilt = math.sin(t * 1.3 + s.phase) * 0.03
			p.CFrame = CFrame.lookAt(base, base - flat) * CFrame.Angles(tilt, 0, 0)
			-- Thinner close in, so the nearest sheet never stands out.
			glassAt(p, shownNow * math.clamp((s.dist - 60) / 60, 0.4, 1))
		else
			glassAt(p, 0)
		end
	end

	-- Fires, wherever they are.
	if not HeatHaze.canBend() then
		for _, pl in plumes do
			pl.src = nil
			pl.amount = 0
			glassAt(pl.part, 0)
		end
	else
		if now - lastFires > 0.25 then
			lastFires = now
			filter() -- (fresh for the exhaust's ground ray too, out of the desert)
			pickFires(camPos)
		end
		for _, pl in plumes do
			local src = pl.src
			if src and not src.Parent then
				-- Taken down with its place: fades where it was.
				pl.leaving = true
			end
			if src then
				pl.amount = ease(pl.amount, if pl.leaving then 0 else 1, dt)
			end
			if src and pl.leaving and pl.amount <= 0 then
				pl.src = nil
				glassAt(pl.part, 0)
			elseif src and not src.Parent then
				glassAt(pl.part, pl.amount)
			elseif src then
				local p = pl.part
				local ext = extent(src)
				local wide = math.max(ext.X, ext.Z) * 2
				local top = src.Position.Y + ext.Y
				local at: Vector3
				local w: number
				local h: number
				if wide > HeatHaze.WIDE then
					-- A lava bed: a wide band over the part of it about 26 studs ahead of you.
					local ahead = camPos + (if flat.Magnitude > 0 then flat else Vector3.zAxis) * 26
					local c = nearestIn(src, ahead)
					w, h = 36, 5
					at = Vector3.new(c.X, top + h * 0.5 + 0.4, c.Z)
				else
					-- A fire: a sheet starting just above where its flames end.
					local flames = src:FindFirstChildWhichIsA("ParticleEmitter") ~= nil
					w = math.clamp(wide * 1.3, 1.6, 10)
					h = math.clamp(w * 1.6, 2.5, 8)
					local lift = if flames then math.clamp(wide * 1.2, 1.5, 4) else 0.6
					at = Vector3.new(src.Position.X, top + lift + h * 0.5, src.Position.Z)
					-- And a little behind the fire as you see it, so rising embers stay in front of the
					-- Glass (it hides particles seen through it).
					local away = Vector3.new(at.X - camPos.X, 0, at.Z - camPos.Z)
					if away.Magnitude > 0.5 then
						at += away.Unit * (w * 0.5)
					end
				end
				if math.abs(p.Size.X - w) > 0.01 or math.abs(p.Size.Y - h) > 0.01 then
					p.Size = Vector3.new(w, h, 0.2)
				end
				-- Hot air rises fast and ragged: a quick flutter side to side, a little lean.
				local face = Vector3.new(camPos.X, at.Y, camPos.Z)
				if (face - at).Magnitude < 0.5 then
					face = at + Vector3.zAxis
				end
				local cf = CFrame.lookAt(at, face)
				cf = cf * CFrame.new(math.sin(t * 5.3 + pl.phase) * 0.06 * w, math.sin(t * 3.1 + pl.phase) * 0.08 * h, 0)
				p.CFrame = cf * CFrame.Angles(0, 0, math.sin(t * 4.1 + pl.phase) * 0.05)
				glassAt(p, pl.amount)
			end
		end
	end

	stepBursts(camPos, now, not HeatHaze.canBend())

	-- A hot engine: after a hard run, the air ripples over the bonnet once you stop.
	do
		local bp = bonnet :: Part
		local ch = player.Character
		local rt = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
		local driving = CarDrive.isActive()
		if driving and rt then
			carEnds(rt)
		end
		local speed = if driving then math.abs(CarDrive.speed()) else 0
		local eng = if driving then CarDrive.engine() else nil
		if eng and eng.top > 0 and speed > eng.top * 0.75 then
			hardRun += dt
		elseif speed < 4 and hardRun >= HeatHaze.HARD_RUN then
			-- Stopped after a hard run: hot for a while.
			hotUntil = now + HeatHaze.HOT_FOR
			hardRun = 0
		elseif not driving then
			hardRun = 0
		end
		local left = hotUntil - now
		local want = 0
		if driving and rt and speed < 8 and left > 0 and not not HeatHaze.canBend() and DayNight.indoor == nil then
			want = math.clamp(left / (HeatHaze.HOT_FOR / 3), 0, 1)
		end
		bonnetHeat = ease(bonnetHeat, want, dt)
		if bonnetHeat > 0 and rt then
			local front = rt.CFrame * CFrame.new(0, 0, -nose * HeatHaze.BONNET)
			local hit = groundAt(front.Position.X, front.Position.Z, front.Position.Y + 6)
			local y = (if hit then hit.Position.Y else front.Position.Y - 2) + HeatHaze.BONNET_UP
			local at = Vector3.new(front.Position.X, y + bp.Size.Y * 0.5, front.Position.Z)
			local face = Vector3.new(camPos.X, at.Y, camPos.Z)
			if (face - at).Magnitude < 0.5 then
				face = at + front.LookVector
			end
			bp.CFrame = CFrame.lookAt(at, face)
				* CFrame.new(math.sin(now * 4.7) * 0.15, math.sin(now * 2.9) * 0.2, 0)
				* CFrame.Angles(0, 0, math.sin(now * 3.3) * 0.04)
			glassAt(bp, bonnetHeat)
		else
			glassAt(bp, 0)
		end
	end

	-- Hot exhaust behind your own car.
	local tp = tail :: Part
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local engine = if CarDrive.isActive() then CarDrive.engine() else nil
	local want = 0
	-- Not while drifting or its smoke still hangs about: the smoke is the show then (and Glass would
	-- hide smoke behind it).
	if engine and (CarDrive.drifting() or math.abs(CarDrive.slip()) > math.rad(9)) then
		driftAt = now
	end
	if engine and root and not engine.air and now - driftAt > HeatHaze.SMOKE_CLEAR and not not HeatHaze.canBend() then
		if hot > 0 then
			want = hot * (0.55 + 0.45 * math.clamp(engine.throttle, 0, 1))
		end
		-- On boost the exhaust runs hot anywhere, cold town included, unless it's snowing.
		-- (Holding boost while parked doesn't count.)
		if engine.boost and math.abs(CarDrive.speed()) > 10 and not snowing() and DayNight.indoor == nil then
			want = 1
		end
	end
	tailHeat = ease(tailHeat, want, dt)
	if tailHeat > 0 and root then
		local back = root.CFrame * CFrame.new(0, 0, rear + HeatHaze.TAIL_CLEAR)
		local hit = groundAt(back.Position.X, back.Position.Z, back.Position.Y + 6)
		local y = if hit then hit.Position.Y + HeatHaze.TAIL_UP else back.Position.Y - 2
		local jig = 0.25 + 0.35 * tailHeat + (if engine and engine.boost then 0.4 else 0)
		local at = Vector3.new(back.Position.X, y, back.Position.Z)
			+ back.RightVector * math.sin(t * 7.3) * 0.12 * jig
			+ Vector3.new(0, math.sin(t * 11.1) * 0.15 * jig, 0)
		tp.CFrame = CFrame.new(at) * back.Rotation * CFrame.Angles(math.sin(t * 5.7) * 0.08, 0, 0)
		glassAt(tp, tailHeat)
	else
		glassAt(tp, 0)
	end
end

function HeatHaze.start()
	build()
	-- Just after the camera and the car move, so the sheets and the exhaust never trail a frame behind.
	RunService:BindToRenderStep("HeatHaze", Enum.RenderPriority.Camera.Value + 3, function(dt: number)
		local ok, err = pcall(step, math.min(dt, 0.1))
		if not ok then
			-- Say it once and stand down, rather than every frame.
			warn("HeatHaze:", err)
			RunService:UnbindFromRenderStep("HeatHaze")
		end
	end)
end

return HeatHaze
