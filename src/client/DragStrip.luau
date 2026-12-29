--!strict
-- The drag race screen, as the web game's DragRace (ui/Race.tsx) and RaceScene: the street fills
-- the screen with both cars on it, the controls float over it. Hold HOLD on the line to rev into
-- the yellow band, go at GO, then tap SHIFT with the needle in the green; BOOST once the tank
-- has filled. The race runs on Shared.DragRace at its fixed step, exactly as the server will
-- replay it from the presses sent at the end, and the result card shows what the server paid.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local ModelShelf = require(script.Parent.ModelShelf)
local race = require(Game.race) :: any
local data = require(Game.data) :: any
local DragRace = require(ReplicatedStorage.Shared.DragRace)
local Paint = require(ReplicatedStorage.Shared.Models.Paint)
local Builder = require(ReplicatedStorage.Shared.Models.Builder)
local Mods = require(ReplicatedStorage.Shared.Models.Mods)
local Grand = require(ReplicatedStorage.Shared.Models.Grand)
local Wheels = require(ReplicatedStorage.Shared.Models.Wheels)
local Panels = require(ReplicatedStorage.Shared.Models.Panels)
local Trim = require(ReplicatedStorage.Shared.Models.Trim)
local Skins = require(ReplicatedStorage.Shared.Models.Skins)
local Remote = require(script.Parent.Remote)
local Preload = require(script.Parent.Preload)
local Juice = require(script.Parent.Juice)
local clockRules = require(Game:WaitForChild("clock")) :: any
local ClockShift = require(script.Parent.ClockShift) :: any
local Ui = require(script.Parent.Ui)
local Arc = require(script.Parent.Arc)
local VenueDress = require(script.Parent.VenueDress)
local Exhaust = require(script.Parent.Exhaust) :: any
local ExhaustPops = require(ReplicatedStorage.Shared.ExhaustPops) :: any
local Detail = require(script.Parent.Detail) :: any
local Snapshot = require(script.Parent.Snapshot)
local Mastery = require(script.Parent.Mastery)
local Motion = require(script.Parent.Motion)
local WinScreen = require(script.Parent.WinScreen) :: any
local FinishFilm = require(ReplicatedStorage.Shared:WaitForChild("FinishFilm")) :: any
local TownCamera = require(script.Parent.TownCamera)
local DayNight = require(script.Parent.DayNight)
local RaceMusic = require(script.Parent.Sounds.Race)
local Sfx = require(script.Parent.Sounds.Sfx)
local Builder = require(ReplicatedStorage.Shared.Models.Builder) :: any
local venues = require(Game.scene_venues) :: any
local Dragway = require(ReplicatedStorage.Shared:WaitForChild("Dragway")) :: any
local DragMoments = require(script.Parent:WaitForChild("DragMoments")) :: any
local Players = game:GetService("Players")

local DragStrip = {}

-- The web's race scene in studs: 0.25 world units per metre of race, 10 studs per unit.
local S = 10 -- studs per web unit
local STUDS_PER_M = 0.25 * S
local LANE = 0.75 * S -- each car's lane, either side of the middle
local ROAD = 1.6 * S -- half the street's width (RaceVenues ROAD)
local WALK = 1.0 * S -- the sidewalk or shoulder (RaceVenues WALK)
local RUN_OUT = 150 * STUDS_PER_M -- past the line, where the cars slow to a stop
local DRESS = 150 * S -- how far past the finish the street is lined (RaceScene DRESS)
local CAR_SCALE = 1.4
local WINTER = (require(ReplicatedStorage.Shared.Models.Catalog) :: any).SEASON == "winter"
local ORIGIN = Vector3.new(-30000, 0, 0) -- far from every town and its countryside

-- Main Street is lined with shops (RaceScene useStreet's FALLBACK row), a tree or palm after each.
local FALLBACK = { "pizza", "donut", "burger", "diner", "house", "motel", "carwash", "tires", "gas", "bowling", "icecream", "house" }

local LIT = { "#ff1744", "#ff1744", "#ffab00" } -- the countdown's lamps, lit
-- On the Cartopia Dragway (shared/Dragway) the cars stop short of its sand trap.
local DRAGWAY_RUN_OUT = Dragway.SHUTDOWN - Dragway.LENGTH - 25

-- The Cartopia Dragway's frame as the race screen's: its start line, local +z up the strip and +x
-- toward lane 1 (the strip's +u).
local function dragwayFrame(): CFrame
	return CFrame.new(Dragway.SX, Dragway.TOP, Dragway.SZ) * CFrame.Angles(0, math.pi, 0)
end
DragStrip.dragwayFrame = dragwayFrame

-- Everything of a player's character (their avatar and the car round it) that draws, shown or
-- hidden on this screen only.
local function setShown(character: Model?, shown: boolean)
	if not character then
		return
	end
	local v = if shown then 0 else 1
	for _, d in character:GetDescendants() do
		if (d:IsA("BasePart") or d:IsA("Decal")) and (d :: any).LocalTransparencyModifier ~= v then
			(d :: any).LocalTransparencyModifier = v
		end
	end
end

-- The views the 🎥 button (or C) steps through during a race (scene/raceCam.ts DRAG_VIEWS), the
-- pick kept for the next race. The chase is the race's own camera.
local VIEWS = { "chase", "far", "bumper", "tv" }
local VIEW_NAME = { chase = "Chase", far = "Wide", bumper = "Bumper", tv = "TV" }
local VIEW_GLIDE = 0.45 -- seconds to ease from one view to the next
local dragView = "chase"

-- Where a picked view other than the chase puts the camera (raceCam.ts dragViewCam), in studs from
-- the strip's origin: me at (x, z), the rival at (rx, rz), `nose` from my car's centre to its
-- bumper. Returns the camera, where it looks, and the extra field of view.
local function viewCam(v: string, x: number, z: number, rx: number, rz: number, nose: number, tall: boolean): (Vector3, Vector3, number)
	if v == "far" then
		-- High and well back over the middle of the road: both cars, both lanes and the street ahead.
		-- A rival falling far behind drops out of the frame rather than dragging the camera back.
		local lo = math.max(math.min(z, rz), z - 2.5 * S)
		local hi = math.min(math.max(z, rz), z + 5 * S)
		return Vector3.new(0, (if tall then 4.4 else 3.2) * S, lo - (if tall then 8.6 else 6.5) * S), Vector3.new(0, 0.2 * S, hi + (if tall then 4 else 1.2) * S), if tall then 0 else -2
	elseif v == "bumper" then
		-- Just off the front bumper at headlight height, looking down the lane.
		return Vector3.new(x, 0.3 * S, z + nose + 0.06 * S), Vector3.new(x * 0.85, 0.26 * S, z + nose + 12 * S), 6
	end
	-- TV: a broadcast camera up over the kerb on my side, panning with the pair a little ahead of them.
	local mid = (z + rz) / 2
	local spread = math.min(6 * S, math.abs(z - rz))
	return Vector3.new(ROAD + (if tall then 0.85 else 1.2) * S, (if tall then 3.1 else 2.4) * S, mid + (if tall then 4.4 else 4) * S + spread * 0.3),
		Vector3.new((x + rx) / 2, 0.25 * S, mid - 0.4 * S),
		if tall then -6 else -12
end

local function ease(t: number): number
	return if t <= 0 then 0 elseif t >= 1 then 1 else t * t * (3 - 2 * t)
end

local strip: Model? = nil
local horizon: Model? = nil
local stripKey = ""

local function part(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local function hex(h: string): Color3
	return Color3.fromHex(h)
end

local function library(kind: string, id: string): Model?
	local src = ModelShelf.find(kind, id)
	if not src then
		return nil
	end
	local m = src:Clone() :: Model
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	return m
end

-- Main Street's shop slots along both kerbs, to `untilZ` web units: where each sits, which
-- side and which shop (RaceScene useStreet).
function DragStrip.streetSlots(untilZ: number): { { z: number, side: number, def: string } }
	local slots = {}
	for _, side in { -1, 1 } do
		local z = -10 + (if side > 0 then 1.5 else 0)
		local i = if side > 0 then 3 else 0
		while z < untilZ do
			local def = FALLBACK[i % #FALLBACK + 1]
			i += 1
			local w = data.buildingDef(def).w * data.TILE
			table.insert(slots, { z = z + w / 2, side = side, def = def })
			z += w + 1.4
		end
	end
	return slots
end

-- Main Street's shops on their paving, facing the road, with a tree or palm in the gap after each
-- (RaceScene useStreet and StreetShops streetPieces). Each slot is its own model with its place
-- along the street (web units) as its Z attribute.
-- len: the strip's length in web units; origin: where the street starts (the strip's own).
local function mainStreet(into: Model, len: number, origin: Vector3?)
	local o = origin or ORIGIN
	for i, sl in DragStrip.streetSlots((DRESS / S + len) + 30) do
		local d = data.buildingDef(sl.def)
		local depth = d.h * data.TILE
		local turn = if sl.side < 0 then math.pi / 2 else -math.pi / 2
		local slot = Instance.new("Model")
		slot.Name = "Slot"
		slot:SetAttribute("Z", sl.z)
		local at = CFrame.new(o + Vector3.new(sl.side * (1.6 + 1.0 + depth / 2 + 0.1), 0, sl.z) * S) * CFrame.Angles(0, turn, 0)
		part({ Name = "Paving", Size = Vector3.new(d.w * data.TILE - 0.1, 0.05, depth - 0.1) * S, CFrame = at * CFrame.new(0, 0.2, 0), Color = hex("#eadfc8"), Material = Enum.Material.Pavement }, slot)
		local b = library("Buildings", sl.def)
		if b then
			-- (Real glass in its windows, lit at night, as the towns' own: server/TownView.)
			Grand.glazeModel(b)
			b:PivotTo(at)
			b.Parent = slot
		end
		-- (No green palms among winter's bare, snowy trees.)
		local tree = library("Buildings", if (i - 1) % 3 ~= 0 or WINTER then "tree" else "palm")
		if tree then
			tree:PivotTo(CFrame.new(o + Vector3.new(sl.side * (1.6 + 1.0 + 0.9), 0, sl.z + d.w + 0.7) * S))
			tree.Parent = slot
		end
		slot.Parent = into
	end
end
DragStrip.mainStreet = mainStreet

-- The countdown bar hanging under the START banner (RaceScene StartLights): three lamps, the reds
-- coming on with the count and all green at GO. Returns the bar and its lamps, left to right as the
-- drivers see them.
local function startLights(into: Model): (Model, { BasePart })
	local bar = Instance.new("Model")
	bar.Name = "StartLights"
	bar.Parent = into
	-- (A little lower on a phone, clear of the race's title.)
	local hang = if Detail.phone() then 2.38 else 2.5
	local at = function(x: number, y: number, z: number): CFrame
		return CFrame.new(ORIGIN + Vector3.new(x, hang + y, -0.85 + z) * S)
	end
	part({ Name = "Hanger", Size = Vector3.new(0.05, 0.42, 0.05) * S, CFrame = at(0, 0.38, 0), Color = hex("#263238") }, bar)
	part({ Name = "Box", Size = Vector3.new(1.25, 0.36, 0.14) * S, CFrame = at(0, 0, 0), Color = hex("#212121") }, bar)
	local lamps = {}
	for i = 0, 2 do
		local lamp = part({ Name = `Lamp{i + 1}`, Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.05, 0.26, 0.26) * S, CFrame = at((1 - i) * 0.38, 0, -0.08) * CFrame.Angles(0, math.pi / 2, 0), Color = hex("#3a1010") }, bar)
		lamps[i + 1] = lamp
	end
	return bar, lamps
end

-- The strip at a venue: the web game's own drag strip and scenery (Shared.Models.RaceScenery,
-- converted from RaceScene.tsx and RaceVenues.tsx), Main Street's shops, and the far horizon, which
-- rides along with the camera. Built once per venue, then kept.
-- dist: the race's distance ("quarter", "half" or "mile"); the longer strips are their own models,
-- their street and finish line further on, under the quarter mile's horizon. A build without
-- the longer one races on the quarter mile's street, the finish line just isn't drawn.
local function buildStrip(venueId: string, dist: string?, len: number): (Model, Model?)
	local long = if dist and dist ~= "quarter" and Builder.has(`race:{venueId}:{dist}`) then dist else nil
	-- (Built again once the venue's full-detail meshes have come in since, Builder.sharpenRaces.)
	local key = `{venueId}:{long or "quarter"}:{math.floor(len)}:{Builder.meshVersion}`
	if strip and stripKey == key then
		return strip, horizon
	end
	if strip then
		strip:Destroy()
	end
	local m = Instance.new("Model")
	m.Name = "DragStrip"
	local scene, far = Builder.venue(venueId, long)
	scene = scene or Builder.build("race:main")
	if scene then
		scene.Name = "Scene"
		scene:PivotTo(CFrame.new(ORIGIN))
		Detail.lightScenery(scene)
		scene.Parent = m
	end
	if far then
		far.Name = "Horizon"
		far:PivotTo(CFrame.new(ORIGIN))
		far.Parent = m
	end
	if venueId == "main" then
		mainStreet(m, (if long == "half" then 200 elseif long == "mile" then 400 else 100))
	end
	startLights(m)
	-- The Roblox-only dressing: the crowd by the start and finish (client/VenueDress).
	VenueDress.build(m, CFrame.new(ORIGIN), venueId, len, far)
	m.Parent = workspace
	strip, horizon, stripKey = m, far, key
	return m, far
end

-- Starts fetching the venue's shapes; the answer waits for them, up to `secs` since it began.
local function fetched(world: Instance, far: Model?): (number) -> ()
	return Preload.start({ world:FindFirstChild("Scene"), far })
end

-- The boost's glowing ribbon on the road behind a car (RaceScene's BoostTrail, BOOST_TRAIL): pale
-- gold at the car, burning to orange and fading out over 0.4 s, 0.55 units across.
local TRAIL_WIDTH = 0.55 * S
local function boostTrail(parent: Instance): (BasePart, Trail)
	local at = part({ Name = "BoostTrail", Size = Vector3.new(1, 1, 1), Transparency = 1 }, parent)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(-TRAIL_WIDTH / 2, 0, 0)
	a0.Parent = at
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(TRAIL_WIDTH / 2, 0, 0)
	a1.Parent = at
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color = ColorSequence.new(hex("#ffe082"), hex("#ff3d00"))
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 1) })
	trail.Lifetime = 0.4
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.FaceCamera = false
	trail.Enabled = false
	trail.Parent = at
	return at, trail
end

-- A car dressed as its owner has it (paint, panels, trim, hat, mods, skins), drawn 1.4 times its
-- town size as RaceScene draws racers, at the origin facing up the strip.
function DragStrip.carModel(model: string, job: Paint.Job, hat: any, mods: { string }?, panels: any, trim: any, skin: string?, modSkin: any): Model
	local m = library("Cars", model) or Instance.new("Model")
	Paint.apply(m, job, library("Stripes", model))
	Panels.apply(m, model, panels, job.finish, Builder.build)
	Trim.apply(m, model, trim, job.color)
	Paint.wearHat(m, model, hat, Builder.build)
	Mods.fit(m, model, mods, Builder.build)
	Skins.apply(m, skin, modSkin)
	-- The racers are drawn 1.4 times their town size, as RaceScene draws them.
	local pivot = m:GetPivot()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local rel = pivot:ToObjectSpace(d.CFrame)
			d.Size *= CAR_SCALE
			d.CFrame = pivot * (rel - rel.Position + rel.Position * CAR_SCALE)
		end
	end
	return m
end

-- A car on the strip, with its boost trail and wheelspin smoke.
-- Returns the car, its trail's part and trail, its smoke, and how far its back bumper sits
-- behind its pivot (studs).
local function placeCar(model: string, job: Paint.Job, hat: any, mods: { string }?, panels: any, trim: any, skin: string?, modSkin: any, x: number, parent: Instance): (Model, BasePart, Trail, ParticleEmitter, number)
	local m = DragStrip.carModel(model, job, hat, mods, panels, trim, skin, modSkin)
	m.Parent = parent
	local flame, trail = boostTrail(parent)
	local smokeAt = part({ Name = "Smoke", Size = Vector3.new(1, 1, 1), Transparency = 1 }, parent)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(235, 235, 235))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 9) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(0.6, 1)
	smoke.Rate = 40
	smoke.Speed = NumberRange.new(4, 8)
	smoke.SpreadAngle = Vector2.new(40, 20)
	smoke.EmissionDirection = Enum.NormalId.Back
	smoke.Enabled = false
	smoke.Parent = smokeAt
	m:PivotTo(CFrame.new(ORIGIN + Vector3.new(x, 0, 0)))
	m:SetAttribute("X", x)
	local back = 8 * CAR_SCALE
	if #m:GetChildren() > 0 then
		local box, size = m:GetBoundingBox()
		back = math.max(0, ORIGIN.Z - (box.Position.Z - size.Z / 2))
	end
	return m, flame, trail, smoke, back
end

-- A button on the result card: its words, its colour, and what it does once the race screen
-- has closed (instead of going back to the menu).
export type Button = { text: string, kind: string?, go: (() -> ())? }
-- What a mode adds to the race screen: its title, and the result card's heading, the rival's
-- words and buttons for a result (each left out for the usual ones).
-- view: draws extra lines on the result card from height y down (a time trial's best, the Daily
-- Run's par) and returns the height it reached.
export type Extras = {
	title: string?,
	icon: string?,
	view: ((card: Frame, res: any, y: number) -> number)?,
	heading: ((res: any) -> string?)?,
	quote: ((res: any) -> string?)?,
	buttons: ((res: any) -> { Button }?)?,
	live: Live?,
}

-- A live race against another player (client/Popups/Duel): their car is drawn from where their
-- game says it is, not raced here, and the result waits for their finish.
-- send: passes where my car is on to them; them: where theirs was last heard of ({ dist, speed,
-- burning, done, at = os.clock() when heard }), kept up to date by the caller; leave: the X.
export type Live = {
	send: (payload: any) -> (),
	them: { dist: number, speed: number, burning: boolean, done: boolean, at: number },
	leave: () -> (),
}

-- Opens the race. started: what Remote.race("start") answered ({ spec, rival, mode, venue });
-- car: the race car (an owned car); onExit: back to the race menu.
function DragStrip.run(ctx: any, started: any, car: any, onExit: () -> (), extras: Extras?)
	local spec, rival, venue = started.spec, started.rival, started.venue or {}
	local ex: Extras = extras or {}
	-- On the Cartopia Dragway (started.extra.dragway: my lane, 1 or 2) the race runs on the real
	-- strip in the Hub, not a far-off venue: no venue street, haze or horizon, and my real car is
	-- moved down my lane as the race goes, so everyone watching sees it.
	local drag: number? = if type(started.extra) == "table" and (started.extra.dragway == 1 or started.extra.dragway == 2) then started.extra.dragway else nil
	local FRAME = if drag then dragwayFrame() else CFrame.new(ORIGIN)
	local meX = if drag == 2 then -LANE else LANE
	local themX = -meX
	local runOutLen = if drag then DRAGWAY_RUN_OUT else RUN_OUT
	if drag then
		venue = table.clone(venue)
		venue.name, venue.icon = Dragway.NAME, "🏁"
	end
	local live = ex.live
	local r = DragRace.new(spec)
	-- The race is over for this screen: both across the line, or in a live race, me.
	local function over(): boolean
		return r.done or (live ~= nil and r.me.finished ~= nil)
	end
	local len = spec.track * STUDS_PER_M
	local look = venues.venue(venue.id or "main")
	local world: Instance, far: Model? = workspace, nil
	if drag then
		world = workspace:FindFirstChild("Dragway", true) or workspace
	else
		world, far = buildStrip(look.id, venue.dist, len)
		VenueDress.start()
	end
	-- The venue's haze, as RaceScene's fog: the far end of the road is lost in it.
	-- Roblox draws the sky in the fog's colour (the web keeps its blue sky dome out of the fog), so the
	-- venue's pale haze turned the whole sky white-grey and, under the result screen's dim, the race
	-- looked washed out (Kegan, 2026-12-13). The haze leans halfway to the venue's sky so the sky
	-- stays blue, and sits a quarter further out so the street keeps its colour.
	-- (The fog belongs to the race's cars folder: it can't outlive the race, DayNight.Fog.)
	local carsFolder = Instance.new("Folder")
	carsFolder.Name = "RaceCars"
	carsFolder.Parent = if drag then workspace else world
	local fog = if drag then nil else { color = hex(look.fog):Lerp(hex(look.sky), 0.5), near = look.fogNear * S * 1.25, far = look.fogFar * S * 1.25, owner = carsFolder }
	if fog then
		DayNight.setRaceFog(fog)
	end
	-- (Both cars' spoilers and custom panels, so neither comes out as grey boxes. A live race waits
	-- less, as the other player's countdown has already begun.)
	-- Meanwhile the venue's shapes download, so nobody races over a street with its ground missing.
	local here = if drag then nil else fetched(world, far)
	Remote.meshesForRacers({ car, rival }, if live then 1.5 else 4)
	if here then
		here(if live then 1.5 else 4)
	end
	local meModel, meFlame, meTrail, meSmoke, meBack = placeCar(car.model, Paint.jobOf(car), car.hat, car.mods, car.panels, car.trim, car.skin, car.modSkin, meX, carsFolder)
	local themModel, themFlame, themTrail, themSmoke, themBack = placeCar(rival.model, { color = rival.color }, nil, rival.mods, rival.panels, rival.trim, rival.skin, rival.modSkin, themX, carsFolder)
	-- Both cars' wheels roll down the strip (and blur at speed, client/MotionBlur).
	local meRig = Wheels.rig(meModel, car.model, meModel:GetPivot())
	local themRig = Wheels.rig(themModel, rival.model, themModel:GetPivot())
	-- Fire from the pipes on each change up, and a crackle as you lift off over the line (client/Exhaust).
	-- (Not a solo run's see-through ghost.)
	local fires = {}
	for i, c in { { meModel, car.model }, { themModel, rival.model } } :: { any } do
		if i == 1 or not spec.ghost then
			fires[i] = { rig = (Exhaust.fit(c[1], c[2], i == 1)), state = ExhaustPops.new(), gear = 0 }
		end
	end
	if meRig then
		meRig.own = true
	end
	if spec.ghost then
		-- A solo run's ghost: see-through, as the web's trial ghost.
		for _, d in themModel:GetDescendants() do
			if d:IsA("BasePart") then
				d.Transparency = math.max(d.Transparency, 0.6)
				d.CastShadow = false
			end
		end
	end
	local bar = world:FindFirstChild("StartLights") :: Model
	-- Each lamp of the countdown (on the Dragway's tree, the bulbs facing both lanes), and the
	-- Dragway's green GO bulbs.
	local lamps: { { BasePart } } = {}
	local goLamps: { BasePart } = {}
	for i = 1, 3 do
		lamps[i] = {}
		for _, name in { `Lamp{i}`, `Lamp{i}B` } do
			local l = bar and bar:FindFirstChild(name)
			if l and l:IsA("BasePart") then
				table.insert(lamps[i], l)
			end
		end
	end
	if drag and bar then
		for _, name in { "Go", "GoB" } do
			local l = bar:FindFirstChild(name)
			if l and l:IsA("BasePart") then
				table.insert(goLamps, l)
			end
		end
	end
	-- The Dragway's own moments round the race: staging officials, fans by the line, a win's
	-- flashing board and confetti (client/DragMoments; never in the race's way).
	local moments: any = nil
	if drag then
		local ok, m = pcall(DragMoments.start, FRAME, drag)
		if ok then
			moments = m
		else
			warn("DragMoments:", m)
		end
	end
	-- Whose real cars are on the strip: mine (moved down my lane by this screen) and, in a live
	-- race, the other racer's (moved by their game); both hidden here behind the race's own cars.
	local localPlayer = Players.LocalPlayer
	local myRoot: BasePart? = nil
	local myHumanoid: Humanoid? = nil
	local rootY = 0
	local themPlayer: Player? = nil
	if drag then
		local character = localPlayer.Character
		myRoot = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if myRoot then
			rootY = FRAME:PointToObjectSpace(myRoot.Position).Y
		end
		-- The race carries the car (as the stunt park's loop does): the avatar's own walking
		-- controls stand aside until it's over.
		myHumanoid = character and character:FindFirstChildOfClass("Humanoid")
		if myHumanoid then
			myHumanoid.PlatformStand = true
		end
		local vs = tonumber(started.extra.vs)
		themPlayer = if vs then Players:GetPlayerByUserId(vs) else nil
	end
	local function showReal(shown: boolean)
		if not drag then
			return
		end
		setShown(localPlayer.Character, shown)
		if themPlayer then
			setShown(themPlayer.Character, shown)
		end
	end

	-- The town's HUD steps aside for the race's own screen, laid out the same way (the web's
	-- 1280x800, scaled to fit); the race takes the camera.
	local root: Frame = ctx.gui
	local hudGui = root:FindFirstAncestorOfClass("ScreenGui") :: ScreenGui
	local raceGui = Ui.new("ScreenGui", { Name = "Race", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 10, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = hudGui.Parent })
	local screen = Ui.new("Frame", { Name = "RaceScreen", Size = root.Size, BackgroundTransparency = 1, Parent = raceGui })
	local hudScale = root:FindFirstChildOfClass("UIScale")
	local scale = Ui.new("UIScale", { Scale = if hudScale then hudScale.Scale else 1, Parent = screen })
	hudGui.Enabled = false
	TownCamera.setPaused(true)
	RaceMusic.set("drag", true)
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	local oldFov = cam.FieldOfView
	cam.FieldOfView = 55

	local conns: { RBXScriptConnection } = {}
	-- Follow the HUD's fit when the window changes.
	table.insert(conns, root:GetPropertyChangedSignal("Size"):Connect(function()
		screen.Size = root.Size
		scale.Scale = if hudScale then hudScale.Scale else 1
	end))
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		for _, c in conns do
			c:Disconnect()
		end
		RunService:UnbindFromRenderStep("DragStrip")
		raceGui:Destroy()
		carsFolder:Destroy()
		if moments then
			pcall(moments.stop)
		end
		hudGui.Enabled = true
		Juice.releaseMoney()
		if fog then
			DayNight.endRaceFog(fog)
		end
		if drag then
			showReal(true)
			local root = myRoot
			if root and root.Parent then
				root.AssemblyLinearVelocity = Vector3.zero
			end
			if myHumanoid and myHumanoid.Parent then
				myHumanoid.PlatformStand = false
			end
		end
		cam.FieldOfView = oldFov
		TownCamera.setPaused(false)
		RaceMusic.set("drag", false)
		onExit()
	end
	-- Closes the race screen and does `go` instead of going back to the menu.
	local function leave(go: () -> ())
		local back = onExit
		onExit = go
		close()
		onExit = back
	end

	-- ── Top: the title and the X ─────────────────────────────────────────────────────────────
	local title = ex.title or `Drag Race vs {rival.name}`
	local titleText = Ui.text({ Text = title, TextSize = 26, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.new(1, -200, 0, 34), Stroke = 2.5, Shadow = 3, Parent = screen })
	local quit = Ui.closeButton({ Name = "Leave", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 14), Size = UDim2.fromOffset(44, 44), Parent = screen }, function()
		if over() then
			return
		end
		if live then
			live.leave()
		end
		close()
	end)

	-- The camera button (CamButton.tsx): a tap (or C) steps to the next view, and its name flashes up.
	local camBtn = Ui.new("TextButton", { Name = "Camera", Text = "🎥", TextSize = 20, AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -70, 0, 16), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = Color3.fromHex("#102038"), BackgroundTransparency = 0.28, TextColor3 = Ui.WHITE, Parent = screen }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
	local camFlash = Ui.new("Frame", { Name = "CameraName", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 64), Size = UDim2.fromOffset(130, 30), BackgroundColor3 = Color3.fromHex("#102038"), BackgroundTransparency = 0.18, Visible = false, Parent = screen }, { Ui.corner(15) })
	local camFlashText = Ui.text({ Text = "", TextSize = 16, Size = UDim2.fromScale(1, 1), Parent = camFlash })
	local flashToken = 0
	local function stepView()
		dragView = VIEWS[(table.find(VIEWS, dragView) or 1) % #VIEWS + 1]
		Ui.setText(camFlashText, `🎥 {VIEW_NAME[dragView]}`)
		camFlash.Visible = true
		flashToken += 1
		local mine = flashToken
		task.delay(1.2, function()
			if flashToken == mine then
				camFlash.Visible = false
			end
		end)
	end
	camBtn.Activated:Connect(stepView)

	-- ── The lanes: how far along each car is ───────────────────────────────────────────────────
	local lanes = Ui.new("Frame", { Name = "Lanes", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 58), Size = UDim2.fromOffset(520, 64), BackgroundTransparency = 1, Visible = false, Parent = screen }, {
		Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local laneDots = {}
	for i, lane in { { name = `You   {data.carDef(car.model).name}`, color = car.color }, { name = `{rival.name}   {rival.carName}`, color = rival.color } } do
		local row = Ui.new("Frame", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = Color3.fromHex("#0d1b2a"), BackgroundTransparency = 0.35, Parent = lanes }, { Ui.corner(14), Ui.stroke(2, Ui.WHITE, 0.6) })
		-- The name on the left, its car's dot running along its own track on the right, so the dot
		-- never covers the name.
		Ui.text({ Text = lane.name, Body = true, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0.46, -18, 1, 0), TextTransparency = 0.15, Parent = row })
		local track = Ui.new("Frame", { Name = "Track", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.48, 0, 0.5, 0), Size = UDim2.new(0.52, -22, 0, 4), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.7, BorderSizePixel = 0, Parent = row }, { Ui.round() })
		Ui.new("Frame", { Name = "Finish", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(4, 20), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Parent = track })
		laneDots[i] = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(18, 18), BackgroundColor3 = Color3.fromHex(lane.color), ZIndex = 2, Parent = track }, { Ui.round(), Ui.stroke(2.5, Ui.WHITE) })
	end

	-- ── The venue chip, the countdown, and the calls ─────────────────────────────────────────
	-- (On the left, below Roblox's own buttons on a phone: in the middle it covered the start lights.)
	local chip = Ui.shadowed({ Name = "Venue", Position = UDim2.fromOffset(20, 100), Size = UDim2.fromOffset(330, 62), Parent = screen }, { radius = 16, stroke = 2.5, drop = 3, colors = "navy" })
	local chipFace = chip:FindFirstChild("Face") :: Frame
	Ui.text({ Text = venue.icon or "🏁", TextSize = 30, Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(44, 62), Parent = chipFace })
	Ui.text({ Text = venue.note or "Race venue", Body = true, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(60, 8), Size = UDim2.new(1, -66, 0, 18), TextColor3 = Color3.fromHex("#cfe0ff"), Parent = chipFace })
	Ui.text({ Text = venue.name or "Drag strip", TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(60, 27), Size = UDim2.new(1, -66, 0, 26), Shadow = 2, Parent = chipFace })

	local count = Ui.text({ Text = "", TextSize = 120, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.37), Size = UDim2.fromOffset(400, 140), Stroke = 5, Shadow = 6, Parent = screen })
	-- A keyboard and no touch screen: the hints name the keys.
	local keys = UserInputService.KeyboardEnabled and not UserInputService.TouchEnabled
	local hint = Ui.text({ Text = "", TextSize = 22, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.37, 66), Size = UDim2.fromOffset(600, 30), Stroke = 2.5, Shadow = 2, Parent = screen })
	local callLabel = Ui.text({ Text = "", TextSize = 46, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromOffset(700, 60), Stroke = 4, Shadow = 4, Parent = screen })
	local spinNote = Ui.text({ Text = "💨 Wheelspin", TextSize = 22, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 132), Size = UDim2.fromOffset(300, 30), Stroke = 2.5, Shadow = 2, Visible = false, Parent = screen })
	-- Each car's skill, flashed while it is working (Race.tsx skill-flash); the rival's takes the
	-- place of its boost note.
	local mySkill = spec.mySkill and data.SKILLS[spec.mySkill]
	local theirSkill = if live then nil else rival.skill and data.SKILLS[rival.skill]
	-- (Drawn in the controls, above BOOST and SHIFT, once those are made: up top on a phone the
	-- scaled-down screen put them under Roblox's own buttons.)
	local skillNote: TextLabel, theirNote: TextLabel

	-- ── Bottom: BOOST under the left thumb, the tach in the middle, SHIFT under the right ─────
	local bottom = Ui.new("Frame", { Name = "Controls", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.new(1, -40, 0, 190), BackgroundTransparency = 1, Parent = screen })

	local boostBtn = Ui.new("TextButton", { Name = "Boost", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -10), Size = UDim2.fromOffset(130, 130), BackgroundColor3 = Color3.fromHex("#1b1f24"), BackgroundTransparency = 0.15, Parent = bottom }, { Ui.round(), Ui.stroke(4, Color3.fromHex("#ff9100")) })
	-- The tank: an orange disc that grows from the middle as clean driving fills it.
	local boostFill = Ui.new("Frame", { Name = "Fill", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0, 0), BackgroundColor3 = Color3.fromHex("#ff6d00"), BorderSizePixel = 0, Parent = boostBtn }, { Ui.round() })
	Ui.text({ Text = "🔥", TextSize = 44, Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 50), ZIndex = 2, Parent = boostBtn })
	local boostText = Ui.text({ Text = "BOOST", TextSize = 20, Position = UDim2.fromOffset(0, 76), Size = UDim2.new(1, 0, 0, 24), Stroke = 2, ZIndex = 2, Parent = boostBtn })

	-- (Solid, as the HUD's dial is: the arc's colours are parted by rings of the dial's own colour.)
	local DIAL = Color3.fromHex("#1b1f24")
	local dialRing = Ui.stroke(4, Color3.fromHex("#cfd8dc"))
	local dial = Ui.new("Frame", { Name = "Tach", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(180, 180), BackgroundColor3 = DIAL, Parent = bottom }, { Ui.round(), dialRing })
	local phoneView = Detail.phone()
	if phoneView then
		Ui.new("UIScale", { Scale = 0.82, Parent = dial })
	end
	-- The arc: one solid curved line (client/Arc; Kegan, 2026-12-13: the dots were "terrible"),
	-- coloured for the shift band and the red line each time the band moves.
	local arc = Arc.new({ parent = dial, center = UDim2.fromScale(0.5, 0.5), radius = 70, thickness = 14, from = -210, to = 30, back = DIAL })
	local needle = Ui.new("Frame", { Name = "Needle", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(132, 6), BackgroundTransparency = 1, ZIndex = 3, Parent = dial })
	Ui.new("Frame", { Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = Color3.fromHex("#ff9100"), BorderSizePixel = 0, ZIndex = 3, Parent = needle }, { Ui.round() })
	-- The gear in the needle's hub and the speed in the dial's open bottom, so nothing floats over
	-- the cars.
	local hub = Ui.new("Frame", { Name = "Hub", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(48, 48), BackgroundColor3 = Color3.fromHex("#263238"), ZIndex = 4, Parent = dial }, { Ui.round(), Ui.stroke(3, Color3.fromHex("#eceff1")) })
	local gearText = Ui.text({ Name = "Gear", Text = "1", TextSize = 30, Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = hub })
	local speed = Ui.text({ Name = "Speed", Text = "0", TextSize = 34, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 28), Size = UDim2.fromOffset(100, 34), Stroke = 2, ZIndex = 5, Parent = dial })
	Ui.text({ Name = "Unit", Text = "KM/H", TextSize = 15, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 60), Size = UDim2.fromOffset(80, 18), TextColor3 = Color3.fromHex("#cfd8dc"), ZIndex = 5, Parent = dial })

	local shiftShadow, shiftFace = Ui.button({ Name = "Shift", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -6), Size = UDim2.fromOffset(200, 120), Parent = bottom }, "green", nil, { radius = 26, stroke = 4, drop = 6, dark = 0.35 })
	local _ = shiftShadow
	local shiftText = Ui.text({ Text = "HOLD ▶", TextSize = 36, Size = UDim2.fromScale(1, 1), Stroke = 3, Shadow = 3, Parent = shiftFace })
	skillNote = Ui.text({ Text = if mySkill then `{mySkill.icon} {mySkill.name}!` else "", TextSize = 24, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -148), Size = UDim2.fromOffset(320, 30), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromHex("#ffe082"), Stroke = 2.5, Shadow = 2, Visible = false, Parent = bottom })
	theirNote = Ui.text({ Text = `{rival.name}: 🔥 Boost!`, TextSize = 20, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -134), Size = UDim2.fromOffset(320, 28), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromHex("#ffab91"), Stroke = 2.5, Shadow = 2, Visible = false, Parent = bottom })
	local shiftGrad = shiftFace:FindFirstChildWhichIsA("UIGradient")

	-- ── Presses ───────────────────────────────────────────────────────────────────────────────
	local counting = false -- the countdown is running (after a moment to see the street)
	local held: InputObject? = nil
	local spaceHeld = false
	local filmT: number? = nil -- seconds since I crossed the line
	local hurry = false -- tapped since: straight to the result
	local function pressDown()
		if not counting or r.done or r.me.finished ~= nil then
			return
		end
		if not r.me.launched then
			if not r.held then
				DragRace.input(r, "down")
			end
		else
			-- A shift: the good click on a perfect (or smooth) one, as Race.tsx press.
			local perfect = r.perfect
			if DragRace.input(r, "down") then
				Sfx.shift(r.perfect > perfect)
			end
		end
	end
	local function pressUp()
		if r.held then
			DragRace.input(r, "up")
		end
	end
	local function fireBoost()
		if counting and r.tick >= DragRace.GO_TICK then
			if DragRace.input(r, "boost") then
				Sfx.boost()
			end
		end
	end
	local function isPress(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	-- Acts the instant a finger lands, and lets go when that finger lifts, wherever it is by then.
	table.insert(conns, shiftFace.InputBegan:Connect(function(input: InputObject)
		if isPress(input) and not held then
			held = input
			pressDown()
		end
	end))
	table.insert(conns, boostBtn.InputBegan:Connect(function(input: InputObject)
		if isPress(input) then
			fireBoost()
		end
	end))
	table.insert(conns, UserInputService.InputEnded:Connect(function(input: InputObject)
		if input == held or (held and input.UserInputType == Enum.UserInputType.MouseButton1 and held.UserInputType == Enum.UserInputType.MouseButton1) then
			held = nil
			if not spaceHeld then
				pressUp()
			end
		elseif input.KeyCode == Enum.KeyCode.Space then
			spaceHeld = false
			if not held then
				pressUp()
			end
		end
	end))
	table.insert(conns, UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		-- (Not the last taps on SHIFT, which land as the car crosses the line.)
		if filmT and filmT > 0.6 and (isPress(input) or input.KeyCode == Enum.KeyCode.Space) then
			hurry = true
		end
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Space then
			spaceHeld = true
			pressDown()
		elseif input.KeyCode == Enum.KeyCode.B or input.KeyCode == Enum.KeyCode.Up or input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
			fireBoost()
		elseif input.KeyCode == Enum.KeyCode.C then
			stepView()
		end
	end))

	-- ── The result card ───────────────────────────────────────────────────────────────────────
	local resultUp = false
	-- The card stands alone: no title, lanes or camera button behind it.
	local function clearTop()
		resultUp = true
		titleText.Visible = false
		lanes.Visible = false
		camBtn.Visible = false
		camFlash.Visible = false
	end
	local stage: any = nil -- the win screen (client/WinScreen)
	local function showResult(res: any)
		clearTop()
		local won = res.won
		if moments then
			pcall(moments.finish, won == true)
		end
		if won then
			Sfx.win()
		else
			Sfx.lose()
		end
		local margin = if res.theirTime < math.huge then math.abs(res.theirTime - res.myTime) else nil
		local heading = (ex.heading and ex.heading(res)) or (if won then "YOU WIN!" elseif margin and margin < 0.3 then "SO CLOSE!" else "OUTRUN!")
		local s = WinScreen.open({
			parent = screen,
			size = Vector2.new(screen.Size.X.Offset, screen.Size.Y.Offset),
			won = won == true,
			heading = heading,
			sub = `{if won then `You beat {rival.name}` else `{rival.name} took it`}{if margin then string.format(" by %.2fs", margin) else ""}`,
			stars = if won and type(res.stars) == "number" then res.stars else nil,
		})
		stage = s
		-- A won race's postcard (the web's SnapshotButton).
		if won then
			s:corner(Snapshot.button(s.card, s.overlay, screen, `🏆 Beat {rival.name}`))
		end
		s:versus({ { name = "You", time = res.myTime, won = won }, { name = rival.name, time = res.theirTime, won = not won } })
		-- What the rival says about it (Rivals.tsx RivalResult's bubble).
		local quote = ex.quote and ex.quote(res)
		if quote then
			s:quote(quote)
		end
		-- How the run went: launch, perfect shifts, top speed.
		local launch = res.launch or ""
		local launchWord = if launch:sub(1, 7) == "PERFECT" then "Perfect" elseif launch:sub(1, 4) == "Good" then "Good" elseif launch:sub(1, 5) == "WHEEL" then "Spin" else "Bogged"
		-- (Left out beside a big prize, so the panel stays readable on a phone.)
		if not (res.mastery or res.paint) then
			s:stats({
				{ icon = "🚦", text = launchWord },
				{ icon = "⚙️", text = `{res.perfect}/{math.max(res.shifts, 1)}` },
				{ icon = "💨", text = `{race.kmh(res.top)} km/h` },
			})
		end
		if ex.view then
			s:custom("Extra", function(f, y)
				return (ex.view :: any)(f, res, y)
			end)
		end
		-- (A solo run pays nothing, and the weekly boss no coins: no tile for those.)
		s:loot({
			{ pic = "coin", value = res.coins or 0 },
			{ pic = "bucks", value = res.bucks or 0 },
			{ pic = "trophy", icon = "🏆", value = res.trophies or 0 },
			{ pic = "xp", icon = "⭐", value = res.xp or 0, words = " XP" },
		})
		-- A paint rival's colour, won (PaintRivals.tsx PaintPrizePopup).
		if res.paint then
			local name = "Paint"
			for _, p in data.PAINTS do
				if p.color == res.paint then
					name = p.name
				end
			end
			s:custom("Paint", function(f, y)
				local words = `{name} unlocked`
				local w = 74 + Ui.textWidth(words, 24)
				local row = Ui.new("Frame", { Name = "PaintPrize", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(w, 48), BackgroundColor3 = Ui.WHITE, Parent = f }, { Ui.corner(16), Ui.stroke(3, Color3.fromHex("#ffb300")) })
				Ui.new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = Color3.fromHex(res.paint), Parent = row }, { Ui.round(), Ui.stroke(2.5, Ui.LINE) })
				Ui.text({ Text = words, TextSize = 24, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(54, 0), Size = UDim2.new(1, -56, 1, 0), Parent = row })
				return y + 58
			end)
		end
		-- What the race unlocked in mastery (ClassCups.tsx MasteryPrizePopup).
		if res.mastery then
			s:custom("Mastery", function(f, y)
				return Mastery.prize(f, res.mastery, y)
			end)
		end
		if not won and rival.pi > spec.myPi then
			s:hint(`Your PI {spec.myPi} < their PI {rival.pi}. Upgrade your car in the Garage.`)
		end
		local list = {}
		for _, b in (ex.buttons and ex.buttons(res)) or ({ { text = if won then "Collect" else "Back" } } :: { Button }) do
			table.insert(list, {
				text = b.text,
				kind = b.kind,
				go = function()
					if b.go then
						leave(b.go)
					else
						close()
					end
				end,
			})
		end
		s:buttons(list)
		s:play()
	end

	local function showFailed(why: string)
		clearTop()
		Sfx.lose()
		local overlay = Ui.new("Frame", { Name = "Result", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#0a1630"), BackgroundTransparency = 0.45, ZIndex = 45, Parent = screen })
		local _, card = Ui.shadowed({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(400, 220), Parent = overlay }, { radius = 24, stroke = 4, drop = 8, color = Ui.SHEET })
		Ui.text({ Text = "NO RESULT", TextSize = 34, Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 40), TextColor3 = Ui.INK, Parent = card })
		Ui.text({ Text = why, Body = true, TextSize = 16, Position = UDim2.fromOffset(20, 76), Size = UDim2.new(1, -40, 0, 50), TextWrapped = true, TextColor3 = Ui.MUTED, Parent = card })
		Ui.buy({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(180, 48), Parent = card }, "Back", "green", close, 20)
	end

	-- ── The loop: fixed steps of DragRace.DT, the picture every frame ─────────────────────────
	local acc = 0
	local wait = 1.2 -- seconds of the street before the countdown
	local sentFinish = false
	local runOut = { { z = 0, v = 0 }, { z = 0, v = 0 } } -- each car past the line, coasting to a stop
	local camPos: Vector3? = nil
	local chasePos: Vector3? = nil
	local lastAt: Vector3? = nil
	local shownView = dragView
	local glide: { pos: Vector3, at: Vector3, fov: number, t: number }? = nil
	-- From my car's centre to its front bumper, as the views frame it.
	local nose = meModel:GetExtentsSize().Z / 2
	local bandKey = ""
	local lastCall: number = -1
	local lastCount = -1 -- the count last beeped (3, 2, 1, then 0 at GO)
	local wasLaunched = false

	local function carZ(i: number, racer: any): number
		local ro = runOut[i]
		if racer.finished == nil then
			ro.z, ro.v = racer.dist * STUDS_PER_M, racer.speed * STUDS_PER_M
		end
		return ro.z
	end
	-- (A venue with no strip of its own races on Main Street's, as buildStrip has it.)
	local stripName = if not Builder.has(`race:{look.id}`) then "main" else `{look.id}{if venue.dist and venue.dist ~= "quarter" and Builder.has(`race:{look.id}:{venue.dist}`) then `:{venue.dist}` else ""}`
	-- The finish's own lamp, after dark.
	local fill: { at: Part, lamp: PointLight, full: number }? = nil
	do
		local night = clockRules.nightAmount(clockRules.dayPhase(ClockShift.now()))
		if night > 0.05 then
			local p = Instance.new("Part")
			p.Name, p.Size, p.Transparency = "FinishLamp", Vector3.one, 1
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			local l = Instance.new("PointLight")
			l.Color, l.Range, l.Brightness, l.Shadows = hex("#dfe8ff"), 44, 0.02, false
			l.Parent = p
			p.Parent = carsFolder
			fill = { at = p, lamp = l, full = 1.6 * night }
		end
	end
	-- The finish, filmed (shared/FinishFilm; filmT above): whether I was first, how each car brakes from there, and how far the camera has moved over for the win screen.
	local filming = Motion.live() or WinScreen.previewAt ~= nil
	local filmWon = false
	local brakes: { any } = { nil, nil }
	local brakeT = { 0, 0 }
	local aside = 0
	local function coast(dt: number, th: any)
		if r.me.finished ~= nil then
			if not filmT then
				filmT = 0
				-- (The coins wait too: flying in at the top left, they gave the win away.)
				Juice.holdMoney()
				filmWon = th.finished == nil or (not live and th.finished > r.me.finished)
			else
				filmT = (filmT :: number) + dt
			end
		end
		for i, racer in { r.me, th } do
			local ro = runOut[i]
			-- (On the real Dragway the strip's own run-out is short: braking there is as it was.)
			if filming and not drag then
				if racer.finished ~= nil then
					local b = brakes[i]
					if not b then
						local room = runOutLen * 0.92
						if i == 2 and brakes[1] then
							-- Second home: it pulls up well short of the winner's slide.
							room = math.max(25, brakes[1].length - 45)
						end
						-- (Mine stops where no lamp or palm stands by the camera.)
						b = FinishFilm.run(ro.v, room, if i == 1 and not filmWon then 1.1 else 1.3, if i == 1 then stripName else nil, not filmWon)
						brakes[i] = b
					end
					brakeT[i] += dt
					local z, v = FinishFilm.at(b, brakeT[i])
					ro.z, ro.v = len + z, v
				end
			elseif racer.finished ~= nil and ro.z < len + runOutLen then
				local left = math.max(1, len + runOutLen * 0.92 - ro.z)
				ro.v = math.max(0, ro.v - (ro.v * ro.v) / (2 * left) * dt)
				ro.z = math.min(len + runOutLen, ro.z + ro.v * dt)
			end
		end
	end

	-- A live rival where their game last said, carried on at their speed for a moment.
	local function liveThem(): any
		local l = (live :: Live).them
		local ahead = if l.done then 0 else math.min(0.3, os.clock() - l.at) * l.speed
		local dist = math.min(spec.track, l.dist + ahead)
		return { dist = dist, speed = l.speed, burning = l.burning, launched = dist > 0, finished = if l.done then 0 else nil }
	end
	local sendAcc = 0
	local sentDone = false
	local finishNote = "" -- under the race while the server checks it

	local function frame(dt: number)
		if wait > 0 then
			wait -= dt
			counting = wait <= 0
		else
			acc += math.min(0.1, dt)
			while acc >= DragRace.DT and not r.done do
				DragRace.step(r)
				acc -= DragRace.DT
			end
		end
		local me, th = r.me, if live then liveThem() else r.them
		coast(dt, th)
		-- Where my car is, for the other racer's screen, ten times a second.
		if live and counting and not sentDone then
			sendAcc += dt
			if sendAcc >= 0.1 or me.finished ~= nil then
				sendAcc = 0
				sentDone = me.finished ~= nil
				live.send({ t = DragRace.time(r), dist = me.dist, speed = me.speed, burning = me.burning == true, done = sentDone })
			end
		end
		local mz, tz = carZ(1, me), carZ(2, th)
		local meAt, themAt = FRAME * CFrame.new(meX, 0, mz), FRAME * CFrame.new(themX, 0, tz)
		-- A win ends in a slide: the nose comes round, away from the camera, the tyres smoking. (A loss
		-- rolls to a stop at a slight angle.)
		local sliding = false
		if filmT and brakes[1] then
			local k, smoking = FinishFilm.slide(brakes[1], filmT)
			local out = if meX > 0 then 1 else -1
			sliding = smoking and filmWon
			meAt = FRAME * CFrame.new(meX - out * FinishFilm.TUCK * k, 0, mz) * CFrame.Angles(0, -out * math.rad(if filmWon then FinishFilm.SLIDE else FinishFilm.SLANT) * k, 0)
		end
		meModel:PivotTo(meAt)
		themModel:PivotTo(themAt)
		if meRig then
			Wheels.follow(meRig, meModel, meAt, dt)
		end
		if themRig then
			Wheels.follow(themRig, themModel, themAt, dt)
		end
		for i, fire in fires do
			local racer = if i == 1 then me else th
			if fire.rig then
				local pop = ExhaustPops.step(fire.state, dt, fire.rig.level, 0.92, if racer.launched and racer.finished == nil then 1 else 0, (racer.gear or 0) > fire.gear, if racer.launched then 60 else 0, math.random)
				if pop then
					Exhaust.pop(fire.rig, pop, 0.8)
				end
			end
			fire.gear = racer.gear or 0
		end
		-- The venue's movers, and its fans on their feet as the cars come past (client/VenueDress).
		if not drag then
			VenueDress.step(dt, { mz, tz })
		end
		-- The trails ride just over the road at each car's back bumper.
		meFlame.CFrame = FRAME * CFrame.new(meX, 0.5, mz - meBack)
		meTrail.Enabled = me.burning == true
		themFlame.CFrame = FRAME * CFrame.new(themX, 0.5, tz - themBack)
		themTrail.Enabled = th.burning == true
		;(meSmoke.Parent :: BasePart).CFrame = meAt * CFrame.new(0, 0.6, (if sliding then -6 else -9) * CAR_SCALE)
		;(themSmoke.Parent :: BasePart).CFrame = FRAME * CFrame.new(themX, 0.6, tz - 9 * CAR_SCALE)
		-- The finish belongs to my car: a solo run's see-through ghost fades away.
		if spec.ghost and filmT and themModel.Parent then
			local gone = math.min(1, filmT / FinishFilm.START)
			for _, d in themModel:GetDescendants() do
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = gone
				end
			end
			if gone >= 1 then
				themModel.Parent = nil
				themTrail.Enabled = false
			end
		end
		-- After dark, a soft lamp off to the camera's side keeps a dark car readable at the finish.
		-- (It rides along from the start, barely lit: Roblox takes a second to light a lamp it has
		-- only just come near, and only lights those near the camera's focus.)
		if fill then
			fill.at.CFrame = FRAME * CFrame.new(FRAME:PointToObjectSpace(meAt.Position) + Vector3.new((if meX > 0 then 1 else -1) * 11, 13, 24))
			fill.lamp.Brightness = 0.02 + fill.full * (if filmT then WinScreen.smooth(filmT / 1.2) else 0)
			cam.Focus = meAt
		end
		-- On the Dragway, my real car keeps pace down my lane (everyone else's view of the race),
		-- and the real cars stay hidden behind the race's own.
		local root = myRoot
		if drag and root and root.Parent then
			local at = FRAME * Vector3.new(meX, rootY, mz)
			local fwd = FRAME:VectorToWorldSpace(Vector3.new(0, 0, 1))
			root.CFrame = CFrame.lookAt(at, at + fwd)
			root.AssemblyLinearVelocity = fwd * runOut[1].v
			root.AssemblyAngularVelocity = Vector3.zero
		end
		showReal(false)
		local t = DragRace.time(r)
		meSmoke.Enabled = r.spin or (me.launched and t < 0.6) or sliding
		themSmoke.Enabled = th.launched and t < 0.6

		-- The chase camera, off my rear bumper (RaceScene's chase view).
		local pace = math.min(1, me.speed / 80)
		local lead = math.max(mz, tz)
		-- It is tracked every frame, even under a picked view, so the view can hand back to it.
		local want = Vector3.new(meX * 0.5, 22, mz - 42 - pace * 8)
		chasePos = if chasePos then chasePos:Lerp(want, math.min(1, dt * 8)) else want
		local pos = chasePos :: Vector3
		-- (A phone's dial is big against the screen: looking a little lower there lifts the car clear.)
		local look = Vector3.new(meX * 0.3, if phoneView then 0.5 else 3, math.min(mz + 30 + (lead - mz) * 0.3, len + runOutLen + 40))
		local fov = 55
		-- The view picked by the 🎥 button (raceCam.ts dragViewCam).
		if dragView ~= "chase" then
			local vp = cam.ViewportSize
			local p, a, extra = viewCam(dragView, meX, mz, themX, tz, nose, vp.Y > vp.X)
			pos, look, fov = p, a, 55 + extra
		end
		-- A change of view glides over from where the camera was, carried along with the car.
		local carAt = Vector3.new(0, 0, mz)
		if dragView ~= shownView then
			shownView = dragView
			if camPos and lastAt then
				glide = { pos = camPos - carAt, at = lastAt - carAt, fov = cam.FieldOfView, t = 0 }
			end
		end
		local g = glide
		if g then
			g.t += dt
			local w = ease(g.t / VIEW_GLIDE)
			pos = (g.pos + carAt):Lerp(pos, w)
			look = (g.at + carAt):Lerp(look, w)
			fov = g.fov + (fov - g.fov) * w
			if w >= 1 then
				glide = nil
			end
		end
		-- Over the line: the finish shots, then the car held in the free part of the picture beside
		-- the win screen. (Reduced Motion keeps the chase till the result, then one still shot.)
		local shotAt: CFrame? = nil
		if filmT and (filming or stage) then
			local out = if meX > 0 then 1 else -1
			local shot, fx, fy, fz, filmFov = FinishFilm.camera(if filming then filmT else 60, filmWon and not drag, out, brakes[1] ~= nil)
			local from = Vector3.new(fx, fy, fz)
			if shot > 0 then
				if stage then
					aside = if filming and WinScreen.previewAt == nil then math.min(1, aside + dt / 0.8) else 1
				end
				local vp = cam.ViewportSize
				local place = WinScreen.layout(Vector2.new(screen.Size.X.Offset, screen.Size.Y.Offset))
				local w = WinScreen.smooth(aside)
				local car = FRAME:PointToObjectSpace(meAt.Position) + Vector3.new(0, 3, 0)
				pos, fov = car + from, filmFov
				look = car
				-- (An upright phone's picture is narrow: stood further back, the car fits its width.)
				if vp.X < vp.Y then
					pos = car + from * 1.7
				end
				shotAt = WinScreen.frame(FRAME * pos, FRAME * car, fov, vp.X / math.max(1, vp.Y), place.carX * w, place.carY * w)
			end
		end
		camPos, lastAt = pos, look
		cam.FieldOfView = fov
		cam.CFrame = shotAt or CFrame.lookAt(FRAME * pos, FRAME * look)

		-- The far hills and skyline ride along with the camera (RaceVenues Horizon).
		if far then
			far:PivotTo(FRAME * CFrame.new(0, 0, (camPos :: Vector3).Z))
		end

		-- The countdown bar: the reds come on with the count (amber on the last), all green at GO.
		-- It drops out of sight just before the camera reaches it, as on the web.
		local n = if r.tick < DragRace.GO_TICK then 3 - math.floor(r.tick * DragRace.DT / DragRace.COUNT_STEP) else 0
		if counting and n ~= lastCount and n >= 0 and n <= 3 then
			lastCount = n
			Sfx.countdown(n == 0)
		end
		if moments then
			moments.step(counting, r.me.launched == true, (r.tick - DragRace.GO_TICK) * DragRace.DT)
		end
		-- Off the line at GO: the launch's call gets a shift click (Race.tsx callLaunch).
		if r.me.launched and not wasLaunched then
			wasLaunched = true
			Sfx.shift(type(r.launch) == "string" and r.launch:sub(1, 7) == "PERFECT")
		end
		for i, set in lamps do
			for _, lamp in set do
				if drag then
					-- The Dragway's tree: its three ambers come on with the count, then GO alone.
					local on = counting and n > 0 and i <= 4 - n
					lamp.Color = Color3.fromHex(tostring(lamp:GetAttribute(if on then "On" else "Off")))
					lamp.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
				else
					local on = counting and (n == 0 or i <= 4 - n)
					lamp.Color = if not on then hex("#3a1010") elseif n == 0 then hex("#00e676") else hex(LIT[i])
					lamp.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
				end
			end
		end
		for _, lamp in goLamps do
			local on = counting and n == 0 and not over()
			lamp.Color = Color3.fromHex(tostring(lamp:GetAttribute(if on then "On" else "Off")))
			lamp.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
		if not drag and bar then
			local camAt = camPos :: Vector3
			local shown = camAt.Z < (-0.85 - 1.6) * S or camAt.Y < 2 * S or camAt.Y > 3.6 * S
			for _, d in bar:GetDescendants() do
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = if shown then 0 else 1
				end
			end
		end

		-- Overlay.
		chip.Visible = not counting or n > 0
		lanes.Visible = n == 0 and t > 0.8 and not resultUp
		for i, racer in { me, th } do
			laneDots[i].Position = UDim2.new(math.min(1, racer.dist / spec.track), 0, 0.5, 0)
		end
		-- (The launch's own call takes GO's place: the two used to draw over each other.)
		local called = r.call and (r.tick - r.callTick) * DragRace.DT <= 0.9
		Ui.setText(count, if counting and n > 0 then tostring(n) elseif counting and t < 0.5 and not called then "GO!" else "")
		Ui.setColor(count, if n == 0 then Color3.fromHex("#76ff03") else Ui.WHITE)
		local onLine = not me.launched
		local light = ""
		local b = if onLine then race.LAUNCH_BAND else race.shiftBand(me.gear, (spec.grip or {}).lo, (spec.grip or {}).hi)
		local rpm = me.rpm
		if me.finished == nil and not (not onLine and me.gear >= race.TOP_GEAR) then
			light = if rpm >= b.lo and rpm <= b.hi then "now" elseif rpm > b.hi then "late" elseif rpm >= b.lo - 0.12 then "soon" else ""
		end
		if live and sentFinish and finishNote ~= "" then
			finishNote = if th.finished == nil then `Waiting for {rival.name} to finish...` else "Checking the result..."
		end
		-- (On a keyboard the pedal is Space and BOOST is Shift: the screen only showed the buttons,
		-- laptop new-player run 2026-12-21. First gear says Space shifts, then Shift fires the boost till it's used.)
		local keyNote = ""
		if keys and not onLine and me.finished == nil and not over() then
			keyNote = if me.gear == 0 then "Tap Space when the ring turns green"
				elseif not me.boostUsed and (me.boost or 0) > 0 then "Press Shift to fire your boost"
				else ""
		end
		Ui.setText(hint, if sentFinish then (if filming and not live and (filmT or 0) < 4 then "" else finishNote) elseif onLine and counting and n > 0 then (if r.held then (if light == "now" then "Hold it there!" elseif light == "late" then "Too many revs!" else "Revving...") elseif keys then "Hold Space: revs in the green" else "Hold the pedal: revs in the green") else keyNote)
		if r.call and r.callTick ~= lastCall then
			lastCall = r.callTick
			Ui.setText(callLabel, r.call)
		end
		if r.call and (r.tick - r.callTick) * DragRace.DT > 0.9 then
			Ui.setText(callLabel, "")
		end
		spinNote.Visible = r.spin and callLabel.Text == ""
		local theirsOn = theirSkill ~= nil and r.theirSkillOn
		Ui.setText(theirNote, if theirsOn then `{rival.name}: {theirSkill.icon} {theirSkill.name}!` else `{rival.name}: 🔥 Boost!`)
		theirNote.Visible = not over() and (theirsOn or th.burning)
		skillNote.Visible = mySkill ~= nil and r.mySkillOn and not over()
		Ui.setText(speed, tostring(race.kmh(me.speed)))
		Ui.setText(gearText, tostring(me.gear + 1))
		needle.Rotation = -210 + math.min(1.05, rpm) * 240
		local key = `{onLine}{b.lo}{b.hi}`
		if key ~= bandKey then
			bandKey = key
			-- Grey, the band to hit, grey again, then the red line (which the band may run into).
			local grey, red = hex("#37474f"), 0.95
			local zones = { { t = 0, color = grey }, { t = b.lo, color = if onLine then hex("#ffd54f") else hex("#76ff03") } }
			if b.hi < red then
				table.insert(zones, { t = b.hi, color = grey })
			end
			if b.hi < 1 then
				table.insert(zones, { t = math.max(b.hi, red), color = hex("#ff1744") })
			end
			arc:paint(zones)
		end
		dialRing.Color = if light == "now" then hex("#76ff03") elseif light == "late" then hex("#ff1744") elseif light == "soon" then hex("#ffd54f") else hex("#cfd8dc")
		Ui.setText(shiftText, if onLine then "HOLD ▶" else "SHIFT ▲")
		-- Where the tutorial's pulse goes (client/Popups/Tutorial): the pedal on the line, then
		-- SHIFT each time its light says now (the web's .shift-btn.launch and .shift-btn.now).
		local tut = if me.finished ~= nil or r.done then nil elseif onLine then (if counting then "launch" else nil) elseif light == "now" then "shift-now" else nil
		if shiftFace:GetAttribute("Tut") ~= tut then
			shiftFace:SetAttribute("Tut", tut)
		end
		if shiftGrad then
			local c = if light == "now" then Ui.COLORS.green elseif light == "late" then Ui.COLORS.red elseif light == "soon" then Ui.COLORS.gold else (if onLine then Ui.COLORS.green else { "#5aa9ff", "#2263d6" })
			shiftGrad.Color = Ui.seq(c[1], c[2])
		end
		local spent = me.boostUsed and not me.burning
		local fill = if spent then 0 else math.clamp(me.boost, 0, 1)
		boostFill.Size = UDim2.fromScale(fill, fill)
		Ui.setText(boostText, if spent then "USED" else "BOOST")
		boostBtn.BackgroundTransparency = if spent then 0.5 else 0.15

		-- My race is run: the pedals leave the picture to the finish shots.
		if filming and filmT and filmT >= FinishFilm.START then
			bottom.Visible = false
			lanes.Visible = false
			camBtn.Visible = false
			titleText.Visible = false
		end
		-- Both across the line: the server races it again from the presses and pays it.
		if over() and not sentFinish then
			sentFinish = true
			bottom.Visible = false
			quit.Visible = false
			finishNote = "Checking the result..."
			task.spawn(function()
				-- (Asked for straight away, so the answer is in by the time the shot has played.)
				task.wait(0.2)
				local ok, res = Remote.race("finish", r.events, true)
				-- A win's slide gets its moment; a tap goes straight to the result.
				local hold = if filming and filmWon and not drag then 2.1 else 1.2
				while not closed and not hurry and (filmT or hold) < hold do
					task.wait()
				end
				if closed then
					return
				end
				finishNote = ""
				Ui.setText(hint, "")
				if ok then
					showResult(res)
				else
					showFailed(if res == "too quick" then "That race finished too fast to count." else "The race server couldn't check that race. Your fuel was spent; try again.")
				end
			end)
		end
	end
	RunService:BindToRenderStep("DragStrip", Enum.RenderPriority.Camera.Value + 2, frame)
	return close
end

return DragStrip
