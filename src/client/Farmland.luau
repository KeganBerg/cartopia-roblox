--!strict
-- The farmsteads out in the farmland past the countryside's mountains (shared/Landscape.FARMS,
-- what stands on each from shared/FarmProps), drawn on this player's client by distance:
--
--   near (under NEAR studs)  every piece: porches, windows, fences, bales, tractors, cows, trees
--   mid  (under MID studs)   a farm's simple shape: house and barn as boxes with roofs, silos
--   further                  a farmstead keeps its simple shape at any distance (about 8 parts a
--                            farm), so farms never pop in on the horizon. Past the world's
--                            StreamingTargetRadius (1,024) the Terrain itself is gone and the
--                            countryside's far copy (horizon:landscape) stands 6 studs under the real
--                            ground, so these far shapes reach FOOTING studs down to meet it.
--                            (Fields and the hedgerows' trees past MID are in that far copy too:
--                            tools/landfar.) Everything else here still stops at its MID.
--
-- Each farm's pieces are made the first time it's needed. Near pieces are dropped again once the
-- camera is well away (OUT_NEAR), so only the farms round the player ever hold their detail; the
-- simple shapes are kept (a few parts each). Windmill sails turn while they're drawn.
--
-- The countryside's slopes get rocks, bushes and small stands of trees the same way, and the fields
-- round the player get their life cell by cell (FarmProps.cell): hedgerow
-- trees and copses (their crowns from further off), and up close bushes and animals: sheep, cows
-- and horses ambling round their pastures, deer by the copses, birds circling overhead.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Landscape = require(Shared:WaitForChild("Landscape")) :: any
local FarmProps = require(Shared:WaitForChild("FarmProps")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local FlatPaint = require(Shared:WaitForChild("FlatPaint")) :: any
local SunCloth = require(Shared:WaitForChild("SunCloth")) :: any
local Downtown = require(Shared:WaitForChild("Downtown")) :: any
local Metro = require(Shared:WaitForChild("Metro")) :: any
local BizSpots = require(Shared:WaitForChild("BizSpots")) :: any
local Island = require(Shared:WaitForChild("Island")) :: any
local IslandTown = require(Shared:WaitForChild("IslandTown")) :: any
local IslandCoast = require(Shared:WaitForChild("IslandCoast")) :: any
local IslandSpots = require(Shared:WaitForChild("IslandSpots")) :: any
local IslandEmber = require(Shared:WaitForChild("IslandEmber")) :: any
local EruptionKit = require(Shared:WaitForChild("EruptionKit")) :: any
local IslandJungle = require(Shared:WaitForChild("IslandJungle")) :: any
local IslandCover = require(Shared:WaitForChild("IslandCover")) :: any
local IslandSites = require(Shared:WaitForChild("IslandSites")) :: any
local IslandTemple = require(Shared:WaitForChild("IslandTemple")) :: any
local LostValley = require(Shared:WaitForChild("LostValley")) :: any
local Blackgull = require(Shared:WaitForChild("Blackgull")) :: any
local DesertTown = require(Shared:WaitForChild("DesertTown")) :: any
local RoadPaint = require(Shared:WaitForChild("RoadPaint")) :: any
local DesertSites = require(Shared:WaitForChild("DesertSites")) :: any
local DesertPlaces = require(Shared:WaitForChild("DesertPlaces")) :: any
local SnowTown = require(Shared:WaitForChild("SnowTown")) :: any
local SnowPlaces = require(Shared:WaitForChild("SnowPlaces")) :: any
local SnowLifts = require(Shared:WaitForChild("SnowLifts")) :: any
local SnowSlopes = require(Shared:WaitForChild("SnowSlopes")) :: any
local SnowWoods = require(Shared:WaitForChild("SnowWoods")) :: any
local IslandRaces = require(Shared:WaitForChild("IslandRaces")) :: any
local DesertRally = require(Shared:WaitForChild("DesertRally")) :: any
local DesertSpeed = require(Shared:WaitForChild("DesertSpeed")) :: any
local IceRaces = require(Shared:WaitForChild("IceRaces")) :: any
local SnowLake = require(Shared:WaitForChild("SnowLake")) :: any
local SnowLeapSite = require(Shared:WaitForChild("SnowLeapSite")) :: any
local ValePlaces = require(Shared:WaitForChild("ValePlaces")) :: any
local DesertHQ = require(Shared:WaitForChild("DesertHQ")) :: any
local DesertCover = require(Shared:WaitForChild("DesertCover")) :: any
local DesertQuests = require(Shared:WaitForChild("DesertQuests")) :: any
local IslandRentals = require(Shared:WaitForChild("IslandRentals")) :: any
local Fathom = require(Shared:WaitForChild("Fathom")) :: any
local Past = require(Shared:WaitForChild("Past")) :: any
local Route55 = require(Shared:WaitForChild("Route55")) :: any
local PastTown = require(Shared:WaitForChild("PastTown")) :: any
local GroundCover = require(Shared:WaitForChild("GroundCover")) :: any
local SignText = require(Shared:WaitForChild("SignText")) :: any
local Wires = require(Shared:WaitForChild("Wires")) :: any
local BarnSheds = require(Shared:WaitForChild("BarnSheds")) :: any
local BarnShed = require(Shared:WaitForChild("BarnShed")) :: any
local LostCarriage = require(Shared:WaitForChild("LostCarriage")) :: any
local SignalBox = require(Shared:WaitForChild("SignalBox")) :: any
local MetroEdge = require(Shared:WaitForChild("MetroEdge")) :: any
local Storms = require(Shared:WaitForChild("Storms")) :: any
local StormCenter = require(Shared:WaitForChild("StormCenter")) :: any
local RealCar = require(Shared:WaitForChild("RealCar")) :: any
local Facades = require(script.Parent.Facades)
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local WallArt = require(Shared:WaitForChild("WallArt")) :: any
local SignPhoto = require(script.Parent.SignPhoto)
local Detail = require(script.Parent.Detail)
local FadeIn = require(script.Parent.FadeIn)
local InView = require(script.Parent.InView)
local TownTrees = require(script.Parent.TownTrees)
local InsidePeople = require(script.Parent.InsidePeople)
local Knocks = require(script.Parent.Knocks)
local AnimalMeshes = require(script.Parent.AnimalMeshes)
local PlantSway = require(script.Parent.PlantSway)

local Farmland = {}

local NEAR, OUT_NEAR = 450, 560
-- City blocks (Velora's and Downtown Highvale's shopfronts, signs, benches) on phones and low
-- graphics settings (client/Detail): full detail only this close; their plain shapes past it.
local CITY_NEAR_LOW, CITY_OUT_NEAR_LOW = 250, 320
-- Small trimmings (FarmProps' "fine" pieces: tyre lugs, eyes, window bars, flowers) only this close.
local FINE, OUT_FINE = 170, 220
local FINE_LOW, OUT_FINE_LOW = 110, 150 -- (phones and low graphics settings: too small to see further off)
-- A wide landmark block (the Seaport's harbour, shared/Metro Spot.wide: 326 studs across, its
-- ship, cranes and yard far from its middle): its trimmings from across the block and the streets
-- round it, so the bollards, ropes, box doors and windows are there when seen from its edge.
local WIDE_FINE, OUT_WIDE_FINE = 400, 460
local WIDE_FINE_LOW, OUT_WIDE_FINE_LOW = 190, 230
local MID, OUT_MID = 1000, 1100
-- How far round a windmill's hub and a grazing animal the screen is checked before they're moved.
local BLADE_R = 30 + InView.SHADOW
local ANIMAL_R = 12 + InView.SHADOW
-- How far a farm's far shape reaches under its yard (the far copy of the land is 6 studs down).
local FOOTING = 8
-- Seconds of each frame that may go on building farms, cells and city blocks (client/Farmland's
-- queue), and how far ahead of the camera, in seconds at its speed, the detail is built.
local BUILD_BUDGET = 0.004
local LEAD = 1.5
-- Each half-second check, the look-ahead's speed closes this much of the gap when the player slows
-- (about 4 s to let go of what was built ahead after stopping).
local EASE_BACK = 0.25
-- A crossfade between a farm's simple shape and its detail: the one going takes this many times
-- FadeIn.TIME, so the one coming is nearly solid before the other has gone.
local CROSS = 1.6
local SINK = FarmProps.SINK -- the yard frame sits this far into the ground, so no gap shows under a wall
-- Downtown's buildings are tall: their simple shapes show from further off.
local CITY_MID, CITY_OUT_MID = 2600, 2800
-- The shops' own buildings along Velora's low streets (shared/Metro rowBuilding): their plain
-- shapes, window picture and all, out to here (phones and low graphics settings: ROW_MID_LOW), so
-- from a tower's roof the streets round it look as they do walked down. (Further off they're
-- small under the towers, and the street's core stands in for them: client/Horizon.city.)
local ROW_MID, ROW_OUT_MID = 1500, 1650
local ROW_MID_LOW, ROW_OUT_MID_LOW = 800, 900
-- A spot that says how close its detail is worth building (Farm.close: the old town's, whose streets
-- are all shops) drops it this much further out, and on phones builds it only this share as near.
local CLOSE_OUT, CLOSE_LOW = 50, 0.65
-- The hills right round a place far from the rest of the world: their plain shapes from anywhere in it.
local HILL_MID, HILL_OUT_MID = 2600, 2800
-- The ground cover (grass clumps, flowers, stones: shared/GroundCover) only right round the
-- player: cells whose nearest edge is within COVER studs (COVER_LOW on low graphics settings).
local COVER, COVER_LOW, COVER_OUT = 130, 70, 50
-- Mango Key's (shared/IslandCover): its cover cells this far out, and its extra-thick grass (the
-- DENSE cells) closer in, not at all on low graphics settings.
local ISLE_COVER, ISLE_COVER_LOW = 120, 64
local ISLE_DENSE, ISLE_DENSE_LOW = 56, 0
-- A farm or block that makes its own pieces (Farm.make) lets them go once it's this much farther
-- off than where its detail is dropped and nothing of it is being built: made again if it's needed.
local KEEP_PIECES = 250
-- The crops standing in the row fields (FarmProps.crops): taller, so drawn a little further out.
local CROPS, CROPS_LOW, CROPS_OUT = 170, 100, 50

type Farm = {
	at: Vector3,
	frame: CFrame,
	-- Its pieces. A farm or Velora block may have make() instead: its pieces are made when it's
	-- built and let go again once it's well away (piecesOf, KEEP_PIECES), as the whole city's
	-- pieces held at once were over 200 MB of Lua memory on every client.
	pieces: { any }?,
	make: (() -> { any })?,
	near: Model?,
	fine: Model?,
	mid: Model?,
	blades: { any },
	animals: { any }?,
	moving: { any },
	city: boolean?, -- a city block (CITY_NEAR_LOW on phones)
	midAt: number?, -- how far its simple shape shows (MID if nil)
	outMid: number?,
	rows: boolean?, -- a low street's shop buildings (ROW_MID, closer on phones)
	tower: boolean?, -- a tower's street floor and mast, seen from anywhere in the city's world
	footing: boolean?, -- its simple shape's walls reach FOOTING studs under the ground
	close: number?, -- how near its detail is built, if nearer than NEAR (CLOSE_LOW on phones)
	wide: boolean?, -- a wide landmark block: its fine pieces from further off (WIDE_FINE)
	gull: boolean?, -- on Blackgull, out at sea in its fog: only while the player's out there too
	valley: boolean?, -- in the Lost Valley, shut in by its cliffs: only while the player's in there too
	-- A tree (FarmProps "Model" piece) was left out of its near or mid shape while the trees'
	-- meshes were on their way: built again once they're here.
	redo: boolean?,
	recar: { [string]: boolean }?, -- vehicles drawn in blocks while their shapes load
	midGoing: boolean?, -- its simple shape is fading away (client/FadeIn.hide)
	cover: boolean?, -- a ground cover or crop cell (only its near pieces, built through the queue)
	gone: boolean?, -- dropped while it was being built: what that build made is cleared at the end
	version: (() -> string)?, -- its pieces are made again when this changes (shared/PastMarks)
	made: string?, -- (what it said when they were made)
	tag: string?, -- "farm:<seed>" or "shed:<id>": Farmland.built hears when its pieces are built
}

-- Told each time a tagged farm's (or barn find shed's) near, fine or mid pieces have been built
-- (client/BarnFinds shuts the week's barn doors in them): (tag, lod, model, frame).
Farmland.built = nil :: ((tag: string, lod: string, model: Model, frame: CFrame) -> ())?
-- And everyone else who wants to hear it (client/StormWreck tears a storm-hit farm's pieces away
-- as they're built): Farmland.onBuilt(fn).
local listeners: { (tag: string, lod: string, model: Model, frame: CFrame) -> () } = {}
function Farmland.onBuilt(fn: (tag: string, lod: string, model: Model, frame: CFrame) -> ())
	table.insert(listeners, fn)
end
-- Each tagged farm's pieces as they stand now, by lod (a dropped model has no Parent), and its frame.
Farmland.live = {} :: { [string]: { frame: CFrame, near: Model?, fine: Model?, mid: Model? } }

local function material(name: string?): Enum.Material
	if name then
		local ok, m = pcall(function()
			return (Enum.Material :: any)[name]
		end)
		if ok and m then
			return m
		end
	end
	return Enum.Material.SmoothPlastic
end

-- A piece's place in its frame: at (u, y, v), turned ry about up, rz about v, a sail's offset in
-- its turning plane (su, sy), then tilted rx about u.
local function rest(p: any): CFrame
	local cf = CFrame.new(p.u, p.y, p.v) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(0, 0, p.rz or 0)
	if p.su or p.sy then
		cf *= CFrame.new(p.su or 0, p.sy or 0, 0)
	end
	if p.rx then
		cf *= CFrame.Angles(p.rx, 0, 0)
	end
	return cf
end

-- A piece of a shop's sign: on a shop players can own, client/Business finds it by this tag and puts
-- the owner's own sign up in its place.
local function ownable(part: BasePart, seed: number)
	if BizSpots.isShop(seed) then
		part:SetAttribute("Biz", seed)
		part:AddTag("BizSign")
	end
end

-- What a shop sign does (client/SignLife): its light on the sidewalk, its moving pieces, its tubes.
local function signLife(part: BasePart, p: any, frame: CFrame)
	if p.order then
		part:SetAttribute("Order", p.order)
	end
	if p.tube then
		part:SetAttribute("Tube", true)
	end
	if p.signGlow then
		part:SetAttribute("GlowColor", Color3.fromHex(p.signGlow.c))
		part:SetAttribute("GlowAt", (frame * CFrame.new(p.signGlow.u, p.signGlow.y, p.signGlow.v)).Position)
		part:AddTag("SignGlow")
	end
	if p.live then
		part:SetAttribute("Live", p.live)
		part:SetAttribute("LiveK", p.liveK)
		part:AddTag("SignLive")
	end
end

-- One piece as a part, at frame (the yard's level, along the road, away from it).
local function make(p: any, frame: CFrame): (BasePart, CFrame)
	local part: BasePart
	if p.s == "Mesh" then
		-- One of the animals' (shared/Animals), or a shop sign's letter (shared/ShopSigns).
		local at = frame * rest(p)
		local mesh = AnimalMeshes.make(p, at)
		if p.lamp then
			mesh:SetAttribute("Night", p.lamp)
			mesh:AddTag("Lantern")
		end
		if p.sign then
			ownable(mesh, p.sign)
		end
		signLife(mesh, p, frame)
		return mesh, at
	end
	if p.s == "Wedge" then
		part = Instance.new("WedgePart")
	elseif p.s == "CornerWedge" then
		part = Instance.new("CornerWedgePart")
	elseif p.s == "Truss" then
		-- A climbable truss (a ladder's: unseen, a real ladder drawn on it by other pieces).
		part = Instance.new("TrussPart")
	else
		local q = Instance.new("Part")
		if p.s == "Cylinder" then
			q.Shape = Enum.PartType.Cylinder
		elseif p.s == "Ball" then
			q.Shape = Enum.PartType.Ball
		elseif p.s == "Egg" then
			-- A ball stretched to its size (a Ball part is always round): a sphere mesh on a block.
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = q
		end
		part = q
	end
	part.Name = p.n
	part.Anchored = true
	part.Size = Vector3.new(p.w, p.h, p.d)
	local cf = frame * rest(p)
	part.CFrame = cf
	if p.t then
		part.Transparency = p.t
	end
	part.Color = Color3.fromHex(p.c)
	part.Material = material(p.m)
	part.MaterialVariant = SunCloth.of(p.n, p.m, p.shade) or ""
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = p.solid == true
	part.CanTouch = false
	part.CanQuery = p.solid == true
	part.CastShadow = p.shadow == true
	if p.t then
		part.Transparency = p.t
	end
	if p.wire then
		-- A telephone wire: one smooth Beam from this invisible anchor to its far end (shared/Wires).
		local w = p.wire
		Wires.hang(part, cf.Position, (frame * CFrame.new(w.u, w.y, w.v)).Position, w.sag)
	end
	if p.lamp then
		-- A street lamp's glass: lit at night in this colour (client/WindowLights).
		part:SetAttribute("Night", p.lamp)
		part:AddTag("Lantern")
	end
	if p.room then
		-- A window of a building nobody can walk into, on a solid wall block: a furnished room is cut
		-- in behind it near the camera (client/WindowRooms), lit some nights (client/WindowLights).
		part:SetAttribute("RoomKind", p.room)
		-- (An abandoned one never lights: WindowLights only knows "Window".)
		part:AddTag(if string.sub(p.room, 1, 5) == "ruin:" then "SeeGlass" else "Window")
	end
	if p.light then
		-- A lamp that lights its surroundings (the Temple of the Sun's lanterns, braziers and lava).
		local l = Instance.new("PointLight")
		l.Range = p.light.range
		l.Brightness = p.light.brightness
		l.Color = Color3.fromHex(p.light.colour)
		l.Shadows = false
		l:SetAttribute("Full", p.light.brightness)
		l:AddTag("PlaceLight") -- (client/IslandTemple dims the shaft's from inside its vault)
		l.Parent = part
	end
	if p.fire then
		-- Soft flames licking up off it (a brazier's fire).
		local e = Instance.new("ParticleEmitter")
		e.Name = "Flames"
		e.Texture = "rbxasset://textures/particles/fire_main.dds"
		e.Color = ColorSequence.new(Color3.fromHex("#ffd27a"), Color3.fromHex("#ff5a1f"))
		e.LightEmission = 0.8
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
		e.Size = NumberSequence.new(1.2, 0.3)
		e.Lifetime = NumberRange.new(0.5, 0.8)
		e.Rate = 14
		e.Speed = NumberRange.new(2, 3.5)
		e.SpreadAngle = Vector2.new(12, 12)
		e.EmissionDirection = Enum.NormalId.Top
		e.Parent = part
	end
	if p.flow then
		-- Running lava over it, and the soft dark at the foot of a wall (client/LavaFlow).
		(require(script.Parent.LavaFlow) :: any).sheet(part, p.flow)
	end
	if p.soft then
		(require(script.Parent.LavaFlow) :: any).shade(part)
	end
	if p.fire or p.heat then
		-- Heat shimmers over a fire (client/HeatHaze).
		if p.flow then
			part:SetAttribute("HeatSoft", true) -- (close over you in a room: thinner)
		end
		part:AddTag("HeatSource")
	end
	if p.clock then
		-- A street clock's face: client/StreetClocks draws the dial and runs the hands.
		part:SetAttribute("ClockTrim", p.clock)
		part:AddTag("StreetClock")
	end
	if p.spray then
		-- Running water (a fountain's jet or splash): a spray out of the part's top, as the hub
		-- fountain's (shared/HubPlaza).
		local q = p.spray
		local at = Instance.new("Attachment")
		at.CFrame = CFrame.new(0, part.Size.Y / 2, 0)
		local e = Instance.new("ParticleEmitter")
		e.Name = "Spray"
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(Color3.fromHex("#e9f9ff"), Color3.fromHex("#7fd6ff"))
		e.LightEmission = 0.4
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.8, 0.35), NumberSequenceKeypoint.new(1, 1) })
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, q.size), NumberSequenceKeypoint.new(1, q.size * 1.6) })
		e.Acceleration = Vector3.new(0, -40, 0)
		e.EmissionDirection = Enum.NormalId.Top
		e.Drag = 0.4
		e.Rate = q.rate
		e.Speed = NumberRange.new(q.speed * 0.9, q.speed)
		e.Lifetime = NumberRange.new(q.life * 0.85, q.life)
		e.SpreadAngle = Vector2.new(q.spread, q.spread)
		e.Parent = at
		at.Parent = part
	end
	if p.knock then
		-- Part of something on the pavement a car knocks over (client/Knocks).
		Knocks.mark(part, p.knock, p.solid == true)
	end
	if p.hang then
		-- Strung between two lamps: down with either.
		Knocks.hang(part, p.hang)
	end
	if p.win then
		-- The window picture fitted to whole windows, and real ones up close (client/Facades).
		Facades.dress(part, (Catalog.TEXTURES or {}).tower, part.Color, p.seed or 0, nil, p.blind)
	end
	if p.art and WallArt[p.art] and WallArt[p.art].image ~= 0 then
		-- An old ad or a mural painted on a blank side wall: the brick shows through where it's worn.
		local d = Instance.new("Decal")
		d.Face = Enum.NormalId.Front
		Pictures.set(d, "Texture", WallArt[p.art].image)
		d:SetAttribute("Image", WallArt[p.art].name)
		d.Parent = part
	end
	if p.ramp then
		-- A slope to drive over (client/Crashes takes it for no wall).
		part:SetAttribute("Ramp", true)
	end
	if p.photo then
		-- A photograph of one of the cars (a poster's).
		SignPhoto.put(part, p.photo)
	end
	if p.text then
		-- Lettering on the part's front (and back, for a sign seen both ways). Shop signs choose
		-- their font, colour, outline and glow (shared/Storefront.sign); anything else gets the
		-- game's white Luckiest Guy with a dark outline.
		local font = Font.fromEnum(Enum.Font.LuckiestGuy)
		if p.font then
			local ok, f = pcall(function()
				return Font.fromEnum((Enum.Font :: any)[p.font])
			end)
			if ok and f then
				font = f
			end
		end
		-- (Pixels a stud: more, `px`, on small words read up close.)
		local px = p.px or 20
		for _, face in (if p.both then { Enum.NormalId.Front, Enum.NormalId.Back } else { Enum.NormalId.Front }) do
			local gui = Instance.new("SurfaceGui")
			gui.Face = face
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = px
			if p.glow then
				-- Lit letters: not shaded by the sun, bright at night.
				gui.LightInfluence = 0
				gui.Brightness = 2
			end
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.Text = p.text
			label.TextScaled = true
			label.TextColor3 = if p.tc then Color3.fromHex(p.tc) else Color3.new(1, 1, 1)
			label.FontFace = font
			-- (Dark letters take no outline they didn't ask for: a dark one round them ran the
			-- letters together, such as the desert pumps' numbers.)
			local c = label.TextColor3
			local dark = c.R * 0.3 + c.G * 0.59 + c.B * 0.11 <= 0.35
			local outline = if p.ts == "none" or (dark and not p.ts) then 0 else SignText.outline(p.h * px, p.tw or (if p.ts then 2 else 6))
			if outline > 0 then
				local stroke = Instance.new("UIStroke")
				stroke.Thickness = outline
				stroke.Color = Color3.fromHex(p.ts or "#0d1b2a")
				stroke.Parent = label
			end
			-- A clear margin round the words (and their outline) on every sign (shared/SignText).
			local px, py = SignText.inset(p.w * px, p.h * px, p.pad, outline)
			local pad = Instance.new("UIPadding")
			pad.PaddingTop = UDim.new(0, py)
			pad.PaddingBottom = UDim.new(0, py)
			pad.PaddingLeft = UDim.new(0, px)
			pad.PaddingRight = UDim.new(0, px)
			pad.Parent = label
			label.RichText = p.rich == true
			label.Parent = gui
			if p.ticker then
				-- A stock ticker (client/Tickers): the words at their own size in a strip `span`
				-- bands long, and a second copy after it, so they run round without a gap.
				local plain = string.gsub(p.text, "<[^>]->", "")
				local span = math.max(1.5, #plain * 0.62 * p.h / p.w)
				gui.ClipsDescendants = true
				label.Name = "TickA"
				label.Size = UDim2.fromScale(span, 1)
				label.TextXAlignment = Enum.TextXAlignment.Left -- signtext: scrolls (a ticker runs its words by)
				local copy = label:Clone()
				copy.Name = "TickB"
				copy.Position = UDim2.fromScale(span, 0)
				copy.Parent = gui
				SignText.centre(copy, p.font or "LuckiestGuy")
				part:SetAttribute("TickerSpan", span)
				part:AddTag("Ticker")
			end
			-- The capitals in the sign's middle, up and down too (shared/SignText).
			SignText.centre(label, p.font or "LuckiestGuy")
			gui.Parent = part
		end
	end
	signLife(part, p, frame)
	if p.sign then
		ownable(part, p.sign)
	elseif p.biz then
		-- A shop's name (shared/Storefront): a player's own business shows their name instead
		-- (client/Business finds it by this tag).
		part:SetAttribute("Biz", p.biz)
		if p.bizTall then
			part:SetAttribute("BizTall", true)
		end
		part:AddTag("BizSign")
	end
	return part, cf
end

-- A farm's far shape standing on the ground (house, barn, silo, windmill tower: an upright block
-- or cylinder whose foot is at the yard) is drawn FOOTING studs deeper, so seen from past where the
-- Terrain streams out it stands on the land's far copy rather than floating over it. (Nearer, the
-- extra length is under the ground.)
local function footing(part: BasePart, p: any, frame: CFrame)
	if p.rx then
		return
	end
	local upright = (p.s == "Block" and not p.rz) or (p.s == "Cylinder" and p.rz and math.abs(p.rz - math.pi / 2) < 1e-3)
	if not upright then
		return
	end
	local tall = if p.s == "Cylinder" then p.w else p.h
	if p.y - tall / 2 > 0.5 then
		return
	end
	if p.s == "Cylinder" then
		part.Size += Vector3.new(FOOTING, 0, 0)
	else
		part.Size += Vector3.new(0, FOOTING, 0)
	end
	part.CFrame = frame * CFrame.new(0, -FOOTING / 2, 0) * rest(p)
end

-- Phones and low graphics settings (client/Detail, looked at every update): far-off signs drawn
-- without their lettering (a few pixels across on a phone, and each is a costly SurfaceGui).
local plainFar = false

-- While client/Farmland's build queue runs (see drain), the clock time its frame's share ends: a
-- big farm or city block being built gives way there and carries on next frame (it's put in the
-- world only once it's whole, so nothing shows half made).
local deadline: number? = nil
local function giveWay()
	if deadline and os.clock() > deadline and coroutine.isyieldable() then
		coroutine.yield()
	end
end

-- A farm's pieces: made now if it makes its own (see Farm.make), and kept till it's well away.
local function piecesOf(f: Farm): { any }
	local got = f.pieces
	if got then
		return got
	end
	if f.version then
		f.made = f.version()
	end
	local made = if f.make then f.make() else {}
	f.pieces = made
	return made
end

local function build(f: Farm, lod: string, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = if lod == "near" then "Near" elseif lod == "fine" then "Fine" else "Mid"
	local spots: { any } = {}
	-- Vehicles (s = "Car": shared/RealCar): up close the real model in place of the blocks marked
	-- with its name (instead), once its shapes are in; the solid ones stay, unseen.
	local real: { [string]: boolean } = {}
	if lod ~= "mid" then
		for _, p in piecesOf(f) do
			if p.s == "Car" then
				if RealCar.ready({ [p.car] = true }) then
					real[p.car] = true
				else
					f.recar = f.recar or {};
					(f.recar :: any)[p.car] = true
				end
			end
		end
	end
	for _, p in piecesOf(f) do
		if p.lod == lod or (p.lod == "both" and lod ~= "fine") then
			if p.who then
				-- Where someone stands (a street vendor and their customers: shared/Vendors; road
				-- workers: shared/Roadworks), for
				-- client/InsidePeople to draw; no part of its own.
				table.insert(spots, { a = p.u, b = p.v, y = p.y, turn = p.ry or 0, role = p.who, dress = p.dress, keep = p.keep, stall = p.stall, leap = p.leap })
				continue
			end
			if p.s == "Car" then
				if real[p.car] then
					local car = RealCar.build({ model = p.car, color = Color3.fromHex(p.c), stripe = if p.c2 then Color3.fromHex(p.c2) else nil, rust = if p.rust then Color3.fromHex(p.rust) else nil, scale = p.sc, cf = f.frame * rest(p), name = p.n })
					if car then
						car.Parent = m
					end
					giveWay()
				end
				continue
			end
			local hidden = p.instead ~= nil and real[p.instead] == true
			if hidden and not p.solid then
				continue
			end
			if p.s == "Model" then
				-- One of the towns' trees (client/TownTrees); from mid range only its biggest pieces.
				local tree = TownTrees.build(p.tree, p.sc, { lite = lod == "mid" or p.lite, trunk = lod == "near", solid = lod ~= "mid" and p.solid, shadow = lod == "near", season = p.season })
				if tree then
					tree:PivotTo(f.frame * CFrame.new(p.u, p.y, p.v) * CFrame.Angles(0, p.ry or 0, 0))
					tree.Parent = m
				else
					f.redo = true
				end
				giveWay()
				continue
			end
			local part, cf = make(p, f.frame)
			if hidden then
				part.Transparency = 1
				part.CastShadow = false
			end
			if lod == "mid" then
				-- Far off: no shadows, nothing to bump into but the main walls.
				part.CastShadow = false
				if plainFar then
					for _, gui in part:GetChildren() do
						if gui:IsA("SurfaceGui") and gui:FindFirstChildOfClass("TextLabel") then
							gui:Destroy()
						end
					end
				end
				if f.footing then
					footing(part, p, f.frame)
				end
			end
			if p.a and f.animals then
				table.insert(f.moving, { part = part, animal = f.animals[p.a], p = p, own = AnimalMeshes.own(p) })
			end
			if p.spin then
				-- Turn about the hub: the blade's own frame, spun about its v axis.
				table.insert(f.blades, { part = part, base = f.frame * CFrame.new(p.u, p.y, p.v), spin = p.spin, rz = p.rz or 0, off = CFrame.new(p.su or 0, p.sy or 0, 0) } :: any)
			end
			if p.sway and lod ~= "mid" then
				PlantSway.add(m, part, p.sway, f.frame) -- (it leans off whoever comes through)
			end
			part.Parent = m
			if p.proud then
				-- Road paint: flush with the road up close.
				FlatPaint.mark(part, p.proud, p.low)
			end
			giveWay()
		end
	end
	m.Parent = parent
	if f.tag then
		local live = Farmland.live[f.tag] or { frame = f.frame }
		Farmland.live[f.tag] = live;
		(live :: any)[lod] = m
		if Farmland.built then
			task.spawn(pcall, Farmland.built, f.tag, lod, m, f.frame)
		end
		for _, fn in listeners do
			task.spawn(pcall, fn, f.tag, lod, m, f.frame)
		end
	end
	if #spots > 0 then
		InsidePeople.fill(m, f.frame, spots, math.floor(f.at.X * 7 + f.at.Z * 13) % 100000)
	end
	-- In with a short dissolve rather than popping up (client/FadeIn), and a city block's street
	-- lamps come up softly rather than flashing on as it's built after dark.
	FadeIn.show(m)
	return m
end

local function dropBlades(f: Farm, model: Model)
	for i = #f.blades, 1, -1 do
		if f.blades[i].part:IsDescendantOf(model) then
			table.remove(f.blades, i)
		end
	end
	for i = #f.moving, 1, -1 do
		if f.moving[i].part:IsDescendantOf(model) then
			table.remove(f.moving, i)
		end
	end
end

-- The field cells built round the player (for Farmland.animalsNear).
local liveCells: { [number]: any } = {}

-- (Things that move and are drawn from the same pieces: client/SnowLifts' chairs and cabins.)
Farmland.makePart = make
-- Whether the player's in the Lost Valley or its tunnel (client/LostValley says).
Farmland.valley = false
-- Or on Blackgull, its road or in its tunnel (client/Blackgull says).
Farmland.gull = false

-- The animals grazing in the fields within reach of p, drawn up close right now: { kind, at }
-- (client/PlaceSounds calls the moos and baas from them). Birds aren't counted.
function Farmland.animalsNear(p: Vector3, reach: number): { { kind: string, at: Vector3 } }
	local out = {}
	for _, c in liveCells do
		if c.near and c.animals then
			for _, a in c.animals do
				if a.kind ~= "bird" then
					local at = Vector3.new(a.x, a.y + 2, a.z)
					if (at - p).Magnitude < reach then
						table.insert(out, { kind = a.kind, at = at })
					end
				end
			end
		end
	end
	return out
end

function Farmland.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local folder = Instance.new("Folder")
		folder.Name = "Farmland"
		folder.Parent = workspace
		local farms: { Farm } = {}
		for _, f in Landscape.FARMS do
			local at = Vector3.new(f.x, f.y - SINK, f.z)
			table.insert(farms, {
				at = at,
				frame = CFrame.fromMatrix(at, Vector3.new(f.ax, 0, f.az), Vector3.yAxis),
				make = function()
					return FarmProps.pieces(f.kind, f.seed, Catalog.SEASON)
				end,
				tag = `farm:{f.seed}`,
				blades = {},
				moving = {},
				-- (Its simple shape from any distance: see the top.)
				midAt = math.huge,
				outMid = math.huge,
				footing = true,
			})
		end
		-- The barn finds' hidden old sheds in the woods (shared/BarnSheds, shared/BarnShed), drawn
		-- like farms; their simple shape only from MID (they're meant to be come across).
		for i, s in BarnSheds do
			local at = Vector3.new(s.x, s.y, s.z)
			local frame = CFrame.new(at) * CFrame.Angles(0, s.yaw, 0)
			table.insert(farms, {
				at = at,
				frame = frame,
				make = function()
					return BarnShed.pieces(i, s.y - s.low, Catalog.SEASON, function(u: number, v: number): number
						local p = frame * Vector3.new(u, 0, v)
						return Landscape.sample(p.X, p.Z).h - s.y
					end)
				end,
				blades = {},
				moving = {},
				tag = `shed:{s.id}`,
			})
		end
		-- The Line Zero carriage behind Wildflower Farm (shared/LostCarriage), drawn like a farm.
		do
			local S = LostCarriage.SITE
			local at = Vector3.new(S.x, S.y, S.z)
			local frame = CFrame.new(at) * CFrame.Angles(0, S.yaw, 0)
			table.insert(farms, {
				at = at,
				frame = frame,
				make = function()
					return LostCarriage.pieces(Catalog.SEASON, function(u: number, v: number): number
						local p = frame * Vector3.new(u, 0, v)
						return Landscape.sample(p.X, p.Z).h - S.y
					end)
				end,
				blades = {},
				moving = {},
				tag = "lostcarriage",
			})
		end
		-- And its signal box beside the highway into Velora (shared/SignalBox).
		do
			local S = SignalBox.site()
			local at = Vector3.new(S.x, S.y, S.z)
			local frame = CFrame.new(at) * CFrame.Angles(0, S.yaw, 0)
			table.insert(farms, {
				at = at,
				frame = frame,
				make = function()
					return SignalBox.pieces(Catalog.SEASON, function(u: number, v: number): number
						local p = frame * Vector3.new(u, 0, v)
						return MetroEdge.sample(p.X, p.Z).h - S.y
					end)
				end,
				blades = {},
				moving = {},
				tag = "signalbox",
			})
		end
		-- The camps at the foot of the rim's cliffs (shared/Landscape.CAMPS), drawn like farms.
		for _, c in Landscape.CAMPS do
			local at = Vector3.new(c.x, c.y - SINK, c.z)
			table.insert(farms, {
				at = at,
				frame = CFrame.fromMatrix(at, Vector3.new(c.ax, 0, c.az), Vector3.yAxis),
				pieces = FarmProps.camp(c.kind, c.name, c.seed, Catalog.SEASON),
				blades = {},
				moving = {},
				midAt = math.huge,
				outMid = math.huge,
				footing = true,
			})
			-- Its signpost by the Farm Loop, facing the road, its arrow pointing up the track.
			local post = c.post
			if post then
				local pat = Vector3.new(post.x, post.y - SINK, post.z)
				table.insert(farms, {
					at = pat,
					frame = CFrame.fromMatrix(pat, Vector3.new(post.dz, 0, -post.dx), Vector3.yAxis),
					pieces = FarmProps.campPost(c.name, Catalog.SEASON),
					blades = {},
					moving = {},
				})
			end
		end
		-- Dr. Rae's Storm Center by the Farm Loop (shared/StormCenter on its level lot,
		-- Landscape.STORM), drawn like a camp; tagged so client/Storms writes on its board.
		do
			local C = Storms.CENTER
			local at = Vector3.new(C.x, C.y, C.z)
			local frame = CFrame.fromMatrix(at, Vector3.new(C.ax, 0, C.az), Vector3.yAxis)
			table.insert(farms, {
				at = at,
				frame = frame,
				make = function()
					return StormCenter.pieces(Catalog.SEASON, function(u: number, v: number): number
						local p = frame * Vector3.new(u, 0, v)
						return Landscape.sample(p.X, p.Z).h - C.y
					end)
				end,
				blades = {},
				moving = {},
				tag = "stormcenter",
				midAt = math.huge,
				outMid = math.huge,
				footing = true,
			})
		end
		-- Downtown Highvale's buildings and blocks. (In a frame of their own: working them all out
		-- takes a while, as the player's town comes in.)
		task.wait()
		for _, s in Downtown.spots(Landscape, Catalog.SEASON) do
			local at = Vector3.new(s.x, s.y - SINK, s.z)
			table.insert(farms, {
				at = at,
				frame = CFrame.new(at),
				pieces = s.pieces,
				blades = {},
				moving = {},
				city = true,
				midAt = if s.tall > 0 then CITY_MID else nil,
				outMid = if s.tall > 0 then CITY_OUT_MID else nil,
			})
		end
		-- Velora City's detail (shared/Metro): sidewalks, shopfronts, signs, lamps, trees, parked
		-- cars, crossings, parks. Its towers themselves are client/Horizon's, drawn from anywhere.
		for _, s in Metro.spots(Catalog.SEASON, true) do
			local at = Vector3.new(s.x, s.y - SINK, s.z)
			table.insert(farms, {
				at = at,
				frame = CFrame.new(at) * CFrame.Angles(0, s.yaw, 0),
				make = s.make,
				blades = {},
				moving = {},
				city = true,
				-- (A tower's solid street floor shows from anywhere: the tower stands on it.)
				midAt = if s.far then math.huge elseif s.rows then ROW_MID elseif s.tall > 0 then CITY_MID else nil,
				outMid = if s.far then math.huge elseif s.rows then ROW_OUT_MID elseif s.tall > 0 then CITY_OUT_MID else nil,
				rows = s.rows,
				wide = s.wide,
				tower = s.far,
			})
		end
		-- Mango Key (shared/Island): the Coast Road's asphalt and lines, Port Sol's shops, square,
		-- promenade and pier (shared/IslandTown), and the coast's palms, walls, signs and the Sunset
		-- Lookout (shared/IslandCoast), and the coast spots along the road (shared/IslandSpots: Palm
		-- Beach, Turtle Beach, the Sea Stacks, Lighthouse Point, Snapper Bay, Coral Sands, Surf Point), and
		-- Mount Ember (its switchback road, car park, observatory, lava lake, lava tubes), the jungle
		-- (shared/IslandJungle), the airstrip and seaplane jetty (shared/IslandSites) and the open land's shrubs, agaves, young palms and boulders (shared/IslandCover), the races' start arches and
		-- best-time boards (shared/IslandRaces), the Island Rentals stand (shared/IslandRentals) and the
		-- Temple of the Sun's still pieces (shared/IslandTemple: the cave, the altar, the shaft, the vault).
		-- Then the Sundown Badlands: Cactus Junction (shared/DesertTown: the gas station, the Rusty Spur,
		-- Prickly Pete's, the Starlite Motor Inn, the water tower, the arch, poles and cacti), and the
		-- canyon rally's arches, boards, chevrons and crossbucks (shared/DesertRally), the salt
		-- flats' Speed Trap (shared/DesertSpeed), Rally HQ (shared/DesertHQ), and the open
		-- ground's plants, rocks and left-behinds (shared/DesertCover). Then Snowcrest Peaks:
		-- Alpenglow Village and Peak Fuel (shared/SnowTown), the places
		-- round its valley (shared/SnowPlaces), its lifts (shared/SnowLifts), what stands along its
		-- ski runs (shared/SnowSlopes), its ice races' gates and boards (shared/IceRaces), the lake's stand
		-- and tower (shared/SnowLake), Eagle Leap (shared/SnowLeapSite), its secret (shared/ValePlaces) and its pinewoods (shared/SnowWoods).
		-- (And the country roads' painted lines, shared/RoadPaint.)
		local places = { RoadPaint.spots(), Island.roadSpots(), IslandTown.spots(Catalog.SEASON), IslandCoast.spots(), IslandSpots.spots(), IslandEmber.spots(), EruptionKit.spots(), IslandJungle.spots(), IslandCover.spots(), IslandSites.spots(), IslandRaces.spots(), IslandRentals.spots(), IslandTemple.spots(), DesertTown.spots(Catalog.SEASON), DesertSites.spots(), DesertPlaces.spots(), DesertRally.spots(), DesertSpeed.spots(), DesertHQ.spots(), DesertQuests.spots(), DesertCover.spots(), SnowTown.spots(Catalog.SEASON), SnowPlaces.spots(), SnowLifts.spots(), SnowSlopes.spots(), IceRaces.spots(), SnowLake.spots(), SnowLeapSite.spots(), ValePlaces.spots(), SnowWoods.spots() }
		-- The suburbs round Velora: their streets' paint and drains (shared/SuburbStreets), and the
		-- homes' yards with the fence round them all (shared/SuburbYards).
		do
			local Edge = require(Shared:WaitForChild("MetroEdge")) :: any
			table.insert(places, (require(Shared:WaitForChild("SuburbStreets")) :: any).paint(Edge))
			table.insert(places, (require(Shared:WaitForChild("SuburbYards")) :: any).spots(Edge, Catalog.SEASON, Catalog.MEADOW))
		end
		if LostValley.OPEN then
			-- The Lost Valley behind the south-west cliffs: its gate, tunnel, camp and ruins
			-- (shared/ValleyPlaces), its temple (shared/ValleyTemple) and its jungle (shared/ValleyJungle).
			for _, name in { "ValleyPlaces", "ValleyTemple", "ValleyJungle" } do
				table.insert(places, (require(Shared:WaitForChild(name)) :: any).spots())
			end
		end
		if Blackgull.OPEN then
			-- Blackgull Prison out at sea behind the north cliffs: its gate, tunnel and road, and the
			-- island (shared/PrisonPlaces).
			table.insert(places, (require(Shared:WaitForChild("PrisonPlaces")) :: any).spots())
		end
		if Past.OPEN then
			-- The road to 1955 (shared/Route55), and Velora as it was then (shared/PastTown), far off
			-- from it all.
			table.insert(places, Route55.spots())
			table.insert(places, PastTown.spots())
			-- (And the park in today's Old Town where it starts, shared/OldTown.)
			table.insert(places, (require(Shared:WaitForChild("OldTown")) :: any).spots())
		end
		if Fathom.OPEN then
			-- The old tunnel's mouth in the Seaport's yard (shared/FathomGate), and the town on the sea
			-- floor it goes to (shared/FathomTown), far off from it all.
			table.insert(places, (require(Shared:WaitForChild("FathomGate")) :: any).spots())
			table.insert(places, (require(Shared:WaitForChild("FathomTown")) :: any).spots())
			-- (And where it comes up again, in a dune on Mango Key.)
			table.insert(places, (require(Shared:WaitForChild("FathomExit")) :: any).spots())
		end
		for _, list in places do
			for _, s in list do
				local at = Vector3.new(s.x, s.y - SINK, s.z)
				table.insert(farms, {
					at = at,
					frame = CFrame.new(at) * CFrame.Angles(0, s.yaw or 0, 0),
					make = s.make,
					pieces = s.pieces,
					blades = {},
					moving = {},
					city = s.city,
					wide = s.wide,
					close = s.close,
					midAt = if s.far then math.huge elseif s.hill then HILL_MID else s.reach,
					outMid = if s.far then math.huge elseif s.hill then HILL_OUT_MID elseif s.reach then s.reach + CLOSE_OUT else nil,
					valley = s.valley,
					gull = s.gull,
					version = s.version,
					tag = s.tag,
				})
			end
		end
		-- The fields' cells, made as the camera comes near and dropped once it's well away.
		local CELL = FarmProps.CELL
		local cells: { [number]: Farm } = {}
		liveCells = cells
		-- Farms and cells waiting to be built, by how far off they were asked for (see place).
		local queue: { [Farm]: number } = {}
		local function updateCells(eye: Vector3)
			local lo = math.floor((eye.X - OUT_MID) / CELL)
			local hi = math.floor((eye.X + OUT_MID) / CELL)
			local loz = math.floor((eye.Z - OUT_MID) / CELL)
			local hiz = math.floor((eye.Z + OUT_MID) / CELL)
			for ix = lo, hi do
				for iz = loz, hiz do
					local key = (ix + 1000) * 4096 + (iz + 1000)
					if not cells[key] then
						local mx = (ix + 0.5) * CELL
						local mz = (iz + 0.5) * CELL
						local m = math.max(math.abs(mx), math.abs(mz))
						if m < Landscape.INNER - CELL or m > Landscape.REACH + CELL then
							continue
						end
						local pieces, animals = FarmProps.cell(Landscape, ix, iz, Catalog.SEASON)
						cells[key] = {
							at = Vector3.new(mx, 0, mz),
							frame = CFrame.identity,
							pieces = pieces,
							blades = {},
							animals = animals,
							moving = {},
						}
					end
				end
			end
			for key, c in cells do
				local d = math.max(math.abs(c.at.X - eye.X), math.abs(c.at.Z - eye.Z))
				if d > OUT_MID + CELL then
					if c.near then
						c.near:Destroy()
					end
					if c.fine then
						c.fine:Destroy()
					end
					if c.mid then
						c.mid:Destroy()
					end
					c.gone = true
					queue[c] = nil
					cells[key] = nil
				end
			end
		end
		-- How far a cell is from the eye: to its nearest edge.
		local function cellDistance(c: Farm, eye: Vector3): number
			local dx = math.max(0, math.abs(c.at.X - eye.X) - CELL / 2)
			local dz = math.max(0, math.abs(c.at.Z - eye.Z) - CELL / 2)
			return math.sqrt(dx * dx + dz * dz)
		end
		-- Phones and low graphics settings (looked at every update): city blocks' detail closer in.
		local low = false
		local function wantsNear(f: Farm, d: number): boolean
			if f.city and low and not f.close then
				return if f.near then d < CITY_OUT_NEAR_LOW else d < CITY_NEAR_LOW
			end
			if f.close then
				local at = if low then f.close * CLOSE_LOW else f.close
				return d < (if f.near then at + CLOSE_OUT else at)
			end
			return if f.near then d < OUT_NEAR else d < NEAR
		end
		-- Whether its small trimmings show at d (a little further to drop them than to make them).
		local function wantsFine(f: Farm, d: number): boolean
			if f.wide then
				return if f.fine then d < (if low then OUT_WIDE_FINE_LOW else OUT_WIDE_FINE) else d < (if low then WIDE_FINE_LOW else WIDE_FINE)
			end
			return if f.fine then d < (if low then OUT_FINE_LOW else OUT_FINE) else d < (if low then FINE_LOW else FINE)
		end
		-- Whether its simple shape shows at d (a little further to drop it than to make it).
		local function wantsMid(f: Farm, d: number): boolean
			local shown = f.mid ~= nil and f.mid.Parent ~= nil
			-- (Out on Mango Key the towers aren't drawn (client/Horizon): their masts hung in the sky.)
			if f.tower and d > CITY_OUT_MID and player:GetAttribute("OnIsland") == true then
				return false
			end
			if f.rows and low then
				return d < (if shown then ROW_OUT_MID_LOW else ROW_MID_LOW)
			end
			return if shown then d < (f.outMid or OUT_MID) else d < (f.midAt or MID)
		end
		local function realize(f: Farm, d: number)
			if f.redo and TownTrees.ready() then
				-- (Its trees left out while their meshes loaded: its shapes again, with them.)
				f.redo = nil
				for _, key in { "near", "mid" } do
					local had = (f :: any)[key] :: Model?
					if had then
						dropBlades(f, had)
						FadeIn.stop(had)
						had:Destroy()
						;(f :: any)[key] = nil
					end
				end
			end
			if f.recar and RealCar.ready(f.recar) then
				-- (Its vehicles' shapes are in.)
				f.recar = nil
				for _, key in { "near", "fine" } do
					local had = (f :: any)[key] :: Model?
					if had then
						dropBlades(f, had)
						FadeIn.stop(had)
						had:Destroy();
						(f :: any)[key] = nil
					end
				end
			end
			local wantNear = wantsNear(f, d)
			local wantFine = wantNear and wantsFine(f, d)
			-- Every change of detail is a short dissolve (client/FadeIn), never a pop: what's built
			-- fades in, what's dropped fades out first, and a farm's simple shape fades away a little
			-- slower than its detail comes in over it, so nothing shows through in between.
			if wantFine and not f.fine then
				f.fine = build(f, "fine", folder)
			elseif not wantFine and f.fine then
				local fine = f.fine :: Model
				dropBlades(f, fine)
				FadeIn.out(fine)
				f.fine = nil
			end
			local wantMid = not wantNear and wantsMid(f, d)
			if wantNear and not f.near then
				f.near = build(f, "near", folder)
			elseif not wantNear and f.near then
				local near = f.near :: Model
				dropBlades(f, near)
				FadeIn.out(near, if wantMid then FadeIn.TIME * CROSS else nil)
				f.near = nil
			end
			if wantMid then
				if f.mid and f.midGoing then
					-- (On its way out: back again from where it is.)
					f.midGoing = nil
					FadeIn.show(f.mid :: Model)
				elseif not f.mid then
					f.mid = build(f, "mid", folder)
				elseif (f.mid :: Model).Parent == nil then
					local mid = f.mid :: Model
					mid.Parent = folder
					FadeIn.show(mid)
				end
			elseif f.mid and f.mid.Parent ~= nil and not f.midGoing then
				local mid = f.mid :: Model
				f.midGoing = true
				FadeIn.hide(mid, if wantNear then FadeIn.TIME * CROSS else nil, function()
					f.midGoing = nil
					mid.Parent = nil
				end)
			end
		end
		-- What's to be built waits in a queue, nearest first and what's in view before what's behind,
		-- and only BUILD_BUDGET seconds of each frame go on building it: a farm or city block too big
		-- for one frame's share is carried on with next frame (client/Farmland giveWay) and put in the
		-- world whole, so driving fast into the farmland or the city never stalls a frame. The grass,
		-- flowers and crops round the player go through the same queue. Dropping and hiding happen at
		-- once (they're cheap, and fade out: client/FadeIn).
		-- The farm (or cell) being built now, over as many frames as it takes (see giveWay).
		local busy: Farm? = nil
		local busyThread: thread? = nil
		local function place(f: Farm, d: number)
			if f == busy then
				return
			end
			local wantNear = wantsNear(f, d)
			local wantFine = wantNear and wantsFine(f, d)
			local wantMid = not wantNear and wantsMid(f, d)
			if (wantNear and not f.near) or (wantFine and not f.fine) or (wantMid and not f.mid) then
				queue[f] = d
			else
				queue[f] = nil
				realize(f, d)
			end
		end
		-- What's being built is finished: if it was dropped meanwhile, what it made goes too.
		local function finished(f: Farm)
			if f.gone then
				for _, key in { "near", "fine", "mid" } do
					local had = (f :: any)[key] :: Model?
					if had then
						FadeIn.stop(had)
						had:Destroy()
						;(f :: any)[key] = nil
					end
				end
			end
		end
		local function work(f: Farm, d: number)
			if f.cover then
				if not f.near and not f.gone then
					f.near = build(f, "near", folder)
				end
			else
				realize(f, d)
			end
			finished(f)
		end
		-- How soon something waiting is built: nearest first, and what the camera is looking towards
		-- before what's behind it (that's built too, a little later), so what comes into view next
		-- is there already.
		local look = Vector3.zAxis
		local eyeAt = Vector3.zero
		local function urgency(f: Farm, d: number): number
			local to = Vector3.new(f.at.X - eyeAt.X, 0, f.at.Z - eyeAt.Z)
			local m = to.Magnitude
			if m < 1 then
				return d
			end
			local facing = (to.X * look.X + to.Z * look.Z) / m -- 1 straight ahead .. -1 behind
			return d * (1.6 - 0.6 * facing)
		end
		local function drain(spent: number)
			local start = os.clock()
			deadline = start + BUILD_BUDGET - spent
			while os.clock() < (deadline :: number) do
				local t0 = busyThread
				if t0 then
					-- (Carry on with the one under way.)
					local ok, err = coroutine.resume(t0)
					if not ok then
						warn("Farmland build: " .. tostring(err))
					end
					if coroutine.status(t0) == "dead" then
						busy, busyThread = nil, nil
					else
						break
					end
					continue
				end
				local best, bestD, bestU = nil, math.huge, math.huge
				for f, d in queue do
					local u = urgency(f, d)
					if u < bestU then
						best, bestD, bestU = f, d, u
					end
				end
				if not best then
					break
				end
				queue[best] = nil
				local f, d = best :: Farm, bestD
				local t = coroutine.create(work)
				busy, busyThread = f, t
				local ok, err = coroutine.resume(t, f, d)
				if not ok then
					warn("Farmland build: " .. tostring(err))
				end
				if coroutine.status(t) == "dead" then
					busy, busyThread = nil, nil
				else
					break
				end
			end
			deadline = nil
		end
		-- Small cells drawn only right round the player, made and dropped as the player moves: the
		-- ground cover (grass clumps, flowers, stones) and the crops in the row fields.
		local function lowGraphics(): boolean
			return Detail.low()
		end
		local function nearCells(size: number, high: number, low: number, out: number, piecesOf: (number, number) -> { any }, area: ((Vector3) -> boolean)?)
			local list: { [number]: Farm } = {}
			local function update(eye: Vector3)
				local reach = if lowGraphics() then low else high
				local m = math.max(math.abs(eye.X), math.abs(eye.Z))
				-- Nothing to draw out of the land (or the area given), or with the camera high over
				-- it: drop them all.
				local away
				if area then
					away = not area(eye)
				else
					away = m < Landscape.INNER - reach - size or m > Landscape.REACH + reach + size or eye.Y > Landscape.sample(eye.X, eye.Z).h + 220
				end
				if away then
					reach = -1
				end
				if reach > 0 then
					for ix = math.floor((eye.X - reach) / size), math.floor((eye.X + reach) / size) do
						for iz = math.floor((eye.Z - reach) / size), math.floor((eye.Z + reach) / size) do
							local key = (ix + 1000) * 4096 + (iz + 1000)
							if list[key] then
								continue
							end
							local dx = math.max(0, ix * size - eye.X, eye.X - (ix + 1) * size)
							local dz = math.max(0, iz * size - eye.Z, eye.Z - (iz + 1) * size)
							if dx * dx + dz * dz > reach * reach then
								continue
							end
							local c: Farm = { at = Vector3.new((ix + 0.5) * size, 0, (iz + 0.5) * size), frame = CFrame.identity, pieces = piecesOf(ix, iz), blades = {}, moving = {}, cover = true }
							if #(c.pieces :: { any }) > 0 then
								-- (Built through the queue like the farms: a little each frame.)
								queue[c] = math.sqrt(dx * dx + dz * dz)
							end
							list[key] = c
						end
					end
				end
				for key, c in list do
					local dx = math.max(0, math.abs(c.at.X - eye.X) - size / 2)
					local dz = math.max(0, math.abs(c.at.Z - eye.Z) - size / 2)
					if reach < 0 or dx * dx + dz * dz > (reach + out) ^ 2 then
						if c.near then
							FadeIn.out(c.near)
							c.near = nil
						end
						c.gone = true
						queue[c] = nil
						list[key] = nil
					end
				end
			end
			return list, update
		end
		local GC = GroundCover.CELL
		local covers, updateCovers = nearCells(GC, COVER, COVER_LOW, COVER_OUT, function(ix: number, iz: number)
			return GroundCover.cell(ix, iz, Catalog.SEASON, lowGraphics())
		end)
		local function onIsland(eye: Vector3): boolean
			return Island.inBox(eye.X, eye.Z, 150) and eye.Y < Island.sample(eye.X, eye.Z).h + 220
		end
		local isleCovers, updateIsleCovers = nearCells(IslandCover.CELL, ISLE_COVER, ISLE_COVER_LOW, COVER_OUT, function(ix: number, iz: number)
			return IslandCover.cell(ix, iz)
		end, onIsland)
		local isleDense, updateIsleDense = nearCells(IslandCover.DENSE, ISLE_DENSE, ISLE_DENSE_LOW, 30, function(ix: number, iz: number)
			return IslandCover.dense(ix, iz)
		end, onIsland)
		local crops, updateCrops = nearCells(FarmProps.CROP_CELL, CROPS, CROPS_LOW, CROPS_OUT, function(ix: number, iz: number)
			return FarmProps.crops(Landscape, ix, iz, Catalog.SEASON)
		end)
		local wait = 0
		local spin = 0
		local lastEye: Vector3? = nil
		local pace = Vector3.zero -- the player's speed the look-ahead uses (see EASE_BACK)
		RunService.RenderStepped:Connect(function(dt)
			local cam = workspace.CurrentCamera
			if not cam then
				return
			end
			wait -= dt
			if wait <= 0 then
				local now = cam.CFrame.Position
				-- Where the camera will be LEAD seconds on at the player's speed: each farm and cell
				-- counts as near as the nearer of now and then, so what's ahead is built before it's
				-- reached. (The speed is the camera's focus, the player or their car: the camera itself
				-- swings round them when it's turned, and that swing used to count as driving, so
				-- looking behind built a street's detail that way and dropped it again on looking back.)
				local focus = cam.Focus.Position
				local moved = if lastEye then (focus - lastEye) / (0.5 - wait) else Vector3.zero
				lastEye = focus
				wait = 0.5
				low = Detail.low()
				plainFar = low
				local flat = Vector3.new(moved.X, 0, moved.Z)
				if flat.Magnitude > 400 then -- (a teleport, not driving)
					flat = Vector3.zero
					pace = Vector3.zero
				elseif flat.Magnitude >= pace.Magnitude then
					-- (Speeding up: the look-ahead follows at once.)
					pace = flat
				else
					-- Slowing or stopping: the look-ahead eases back over a few seconds, so what was
					-- built ahead is let go a little at a time and not all in one frame the moment the
					-- player stops (a ~120 ms hitch in Studio, 2026-12-18).
					pace = pace:Lerp(flat, EASE_BACK)
				end
				local ahead = now + pace * LEAD
				local eye = now
				local nx, ny, nz, ax, az = now.X, now.Y, now.Z, ahead.X, ahead.Z
				local function far(at: Vector3): number
					-- (Plain numbers: it's asked for every farm and city block there is.)
					local x, z = at.X, at.Z
					local d = math.sqrt(math.min((x - nx) * (x - nx) + (z - nz) * (z - nz), (x - ax) * (x - ax) + (z - az) * (z - az)))
					return math.max(d, math.abs(ny - at.Y) * 0.5)
				end
				for _, f in farms do
					if f.version and f.made and f ~= busy and f.made ~= f.version() then
						-- (It's changed: what's up fades out, and it's built again as it is now.)
						for _, key in { "near", "fine", "mid" } do
							local had = (f :: any)[key] :: Model?
							if had then
								dropBlades(f, had)
								FadeIn.out(had)
								;(f :: any)[key] = nil
							end
						end
						f.midGoing = nil
						f.pieces, f.made = nil, nil
					end
					local d = if (f.valley and not Farmland.valley) or (f.gull and not Farmland.gull) then math.huge else far(f.at)
					place(f, d)
					-- (Well away and nothing of it being built: its pieces go till they're needed.)
					if f.make and f.pieces and f ~= busy and not queue[f] and not f.near and not f.fine and d > OUT_NEAR + KEEP_PIECES then
						f.pieces = nil
					end
				end
				local m = math.max(math.abs(eye.X), math.abs(eye.Z))
				if m > Landscape.INNER - COVER - GC or next(covers) then
					updateCovers(eye)
				end
				if Island.inBox(eye.X, eye.Z, 300) or next(isleCovers) or next(isleDense) then
					updateIsleCovers(eye)
					updateIsleDense(eye)
				end
				if m > Landscape.COUNTRY - CROPS - FarmProps.CROP_CELL or next(crops) then
					updateCrops(eye)
				end
				if m > Landscape.INNER - OUT_MID - CELL or next(cells) then
					updateCells(eye)
					for _, c in cells do
						place(c, math.max(math.min(cellDistance(c, now), cellDistance(c, ahead)), math.abs(eye.Y) * 0.5))
					end
				end
			end
			eyeAt = cam.CFrame.Position
			look = cam.CFrame.LookVector
			drain(0)
			-- The sails of the windmills that are drawn (not the ones off the screen: they're turned
			-- to where they'd be the moment they come into view).
			spin += dt
			local see = InView.now()
			local list: { BasePart } = {}
			local cfs: { CFrame } = {}
			for _, f in farms do
				if #f.blades == 0 then
					continue
				end
				for _, b in f.blades do
					local bb = b :: any
					if see(bb.base.Position, BLADE_R) and bb.part.Parent and bb.part.Parent.Parent then
						table.insert(list, bb.part)
						table.insert(cfs, bb.base * CFrame.Angles(0, 0, bb.rz + spin * bb.spin * 2 * math.pi) * bb.off)
					end
				end
			end
			-- The animals round the player.
			for _, c in cells do
				if c.near and #c.moving > 0 then
					local poses: { [any]: { at: CFrame, bones: { [string]: CFrame } } | false } = {}
					for _, mv in c.moving do
						local a = mv.animal
						local now = poses[a]
						if now == false then
							continue
						end
						if not now then
							local at, state = AnimalMeshes.roam(a, a.model, spin)
							-- (Out of view, where it is and where it was last drawn: left till it isn't.)
							local was = a.drawnAt
							if was and not see(at.Position, ANIMAL_R) and not see(was, ANIMAL_R) then
								poses[a] = false
								continue
							end
							a.drawnAt = at.Position
							now = { at = at, bones = AnimalMeshes.bones(a.model, 1, state) }
							poses[a] = now
						end
						table.insert(list, mv.part)
						table.insert(cfs, now.at * (now.bones[mv.p.bone] or now.bones.body) * mv.own * AnimalMeshes.turnOf(mv.p))
					end
				end
			end
			if #list > 0 then
				workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end)
	end)
end

-- One FarmProps-style piece as a part in a frame (client/SideQuests draws the quests' things with it).
Farmland.make = make

return Farmland
