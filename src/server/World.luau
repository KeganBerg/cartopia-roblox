--!strict
-- The shared world every player in a server plays in: a hub in the middle with plots round it,
-- one town to a plot, and roads between them to drive along. A player claims a free plot when they
-- join, and their town is built on it (server/TownView at the plot's origin).
--
-- Plots sit PITCH studs apart on a square grid round the hub: the 8 next to it first, then the 16
-- round those. A town's land reaches at most ~560 studs from its middle (land plots -2..4 of the
-- web game's grid), so neighbouring towns never touch, and the gaps between them carry the roads.
-- Each plot has a marker (Workspace.World.Plots.Plot<i>) with Index, Free and Owner attributes,
-- which the clients read for the claim screen.

-- Roblox's `game`, looked up so plain Luau (the tests) can load this too (as server/Towns does).
local roblox: any = (getfenv(1) :: any).game
local TownSquare = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TownSquare")) :: any
	else (require :: any)("../shared/TownSquare")
-- (Roblox only: it uses Color3 at load, which plain Luau lacks, and only World.build needs it.)
local HubPlaza = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("HubPlaza")) :: any
	else nil
-- The stunt park beside the hub (Roblox only: built from Roblox parts).
local StuntPark = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("StuntPark")) :: any
	else nil
-- Road paint that lies flush up close (Roblox only: tags its parts).
local FlatPaint = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FlatPaint")) :: any
	else nil
-- New Year's Eve: the Countdown Tower on the fountain and the fireworks racks (Roblox only).
local Fireworks = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Fireworks")) :: any
	else nil
-- Captain Ivy's Treasure Hunt stand on the meadow by the east road (Roblox only: Roblox parts).
local TreasureStand = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TreasureStand")) :: any
	else nil
-- The Lost Valley behind the -x/+z corner's cliffs, for the gap in the world's edge walls there.
local LostValley = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("LostValley")) :: any
	else (require :: any)("../shared/LostValley")
local Blackgull = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Blackgull")) :: any
	else (require :: any)("../shared/Blackgull")
local MeadowLand = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MeadowLand")) :: any
	else nil
-- Car Soccer beside the hub (Roblox only: built from Roblox parts).
local SoccerField = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SoccerField")) :: any
	else nil
-- The Lucky Roll machine in the hub (Roblox only: built from Roblox parts).
local RollMachine = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("RollMachine")) :: any
	else nil
-- The Trading Post booth in the hub (Roblox only: built from Roblox parts).
local TradingPost = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TradingPost")) :: any
	else nil
-- Motor Row's walk-in shops beside the hub (Roblox only: built from Roblox parts).
local MotorRow = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MotorRow")) :: any
	else nil
-- The hub's hourly events: the Meet Lot and the Raceway gate (drive through to the Grand Prix) (Roblox only).
local HubEvents = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("HubEvents")) :: any
	else nil
-- The Cartopia Dragway in the spare cell off the hub's +x, -z corner (Roblox only: built from parts;
-- its layout numbers are plain, so the ground's holes and road gaps use them everywhere).
local Dragway = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Dragway")) :: any
	else (require :: any)("../shared/Dragway")
-- Scrapyard Bowl, the demolition derby, in the spare cell off the hub's -x, -z corner (Roblox only:
-- built from parts; its layout is plain numbers).
local Derby = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Derby")) :: any
	else (require :: any)("../shared/Derby")
-- Sparkplug Customs, the build-your-own car workshop, in the spare cell off the hub's +x, +z
-- corner (Roblox only: built from parts; its layout is plain numbers).
local Sparkplug = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Sparkplug")) :: any
	else (require :: any)("../shared/Sparkplug")
-- The Hub Circuit in the spare cell off the hub's -x, +z corner (Roblox only: built from parts;
-- its layout is plain numbers).
local HubCircuit = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("HubCircuit")) :: any
	else (require :: any)("../shared/HubCircuit")
local TownLink = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TownLink")) :: any
	else (require :: any)("../shared/TownLink")
local RoadLook = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("RoadLook")) :: any
	else (require :: any)("../shared/RoadLook")
local SignText = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SignText")) :: any
	else (require :: any)("../shared/SignText")

local World = {}

World.PITCH = 1400
World.ROAD_W = 44
local GROUND_TOP = -0.9 -- the towns' meadow level (TownView MEADOW_TOP)
local RINGS = 2
local HUB = 320 -- the hub's square, across (520 until 2026-12-09: too far to walk)
World.HUB = HUB
local LOT = 480 -- a new town's land, across (START_LAND: 3 by 3 plots of 160 studs)
local KERB = 3
local TOWN = 560 -- how far a town's land reaches from its middle (land plots -2..4)
-- The countryside past the last ring road (shared/Landscape, built by server/Landscape): the
-- ground reaches this far past the last ring road's middle. (tools/models/build.mjs and
-- client/Horizon read it too, to push the far land out past it.)
local OUTSKIRTS = 1200
World.OUTSKIRTS = OUTSKIRTS
-- Past the countryside's mountains: farmland you can drive out to (shared/Landscape's Farm Loop,
-- client/Farmland's farms), this much wider again. The world's edge (and the far land) is past it.
local FARMLAND = 1600
World.FARMLAND = FARMLAND
-- The plain ground under everything, only there so nothing falls out of the world: every bit of
-- it is covered (meadow, roads, the hub, the plots, the towns), so it lies far under all of them.
-- Even 0.5 studs under the meadow, it flickered through it far off. (client/Horizon's apron round
-- the ground's edge lies at -24.)
local BASE_TOP = -6

-- A server holds at most 20 players (Kegan, 2026-12-18; the place's server size is kept at 20 by
-- tools/store/serversize.mjs), so it has 20 plots: the hub's four diagonal neighbours aren't
-- plots any more (24 until then) but land kept for the hub to grow into (shared/TownSquare.SPARE).
World.SPARE = TownSquare.SPARE
local spare = TownSquare.spare

-- Grid cells (gx, gz) of the plots in claim order: nearest the hub first, then round each ring.
local CELLS: { { number } } = {}
for ring = 1, RINGS do
	local list = {}
	for gx = -ring, ring do
		for gz = -ring, ring do
			if math.max(math.abs(gx), math.abs(gz)) == ring and not spare(gx, gz) then
				table.insert(list, { gx, gz })
			end
		end
	end
	-- Sides before corners, then by angle, so the first plots sit closest to the hub.
	table.sort(list, function(a, b)
		local da, db = math.abs(a[1]) + math.abs(a[2]), math.abs(b[1]) + math.abs(b[2])
		if da ~= db then
			return da < db
		end
		return math.atan2(a[2], a[1]) < math.atan2(b[2], b[1])
	end)
	for _, c in list do
		table.insert(CELLS, c)
	end
end
World.COUNT = #CELLS

-- The middle of plot i (0-based): its x and z.
function World.originXZ(i: number): (number, number)
	local c = CELLS[i + 1]
	assert(c, `no plot {i}`)
	return c[1] * World.PITCH, c[2] * World.PITCH
end

-- The middle of plot i (0-based), on the ground.
function World.origin(i: number): Vector3
	local x, z = World.originXZ(i)
	return Vector3.new(x, 0, z)
end

-- The plot the world position (x, z) is on, or nil (the hub, or past the last ring).
function World.plotAtXZ(x: number, z: number): number?
	for i, c in CELLS do
		local dx, dz = x - c[1] * World.PITCH, z - c[2] * World.PITCH
		if math.abs(dx) < World.PITCH / 2 and math.abs(dz) < World.PITCH / 2 then
			return i - 1
		end
	end
	return nil
end

function World.plotAt(p: Vector3): number?
	return World.plotAtXZ(p.X, p.Z)
end

-- Where a player arrives when they drive over to plot i: on the road just outside the town,
-- on the side facing the hub.
function World.gate(i: number): CFrame
	local o = World.origin(i)
	local toHub = if o.Magnitude > 0 then -o.Unit else Vector3.new(0, 0, 1)
	-- Along the grid: the road runs in the gap between plots.
	local dir = if math.abs(toHub.X) >= math.abs(toHub.Z) then Vector3.new(math.sign(toHub.X), 0, 0) else Vector3.new(0, 0, math.sign(toHub.Z))
	local at = o + dir * (World.PITCH / 2)
	return CFrame.lookAt(at, o)
end

-- Where plot i's warp pad stands (warpPad below): the right half of the town square, at the
-- town's front on the hub side (the Crate Carousel has the left), facing the town.
function World.warp(i: number): CFrame
	-- Its slot on the town square (shared/TownSquare), lifted from the paving's top to y = 0.
	local pad = TownSquare.slots(World.origin(i)).pad
	return pad + Vector3.new(0, -pad.Position.Y, 0)
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = false
	-- Nothing in the game listens for touches, so Roblox needn't track them on the world's parts.
	p.CanTouch = false
	if name == "Road" then
		-- Every road's asphalt looks the same, wherever one piece meets the next (shared/RoadLook).
		RoadLook.paint(p)
	end
	p.Parent = parent
	return p
end

-- Builds the shared ground, roads, hub and plot markers into Workspace.World. meadow: the
-- ground's colour (the towns' own meadow colour, so the land between them matches); texture lays
-- the meadow's picture over a ground part (TownView.groundTexture); grass: the towns' lawn colour,
-- for the free plots and the hub's lawn; lawnTexture lays the towns' lawn picture over a free
-- plot's lawn (a flat colour read as bare dirt on the claim screen).
function World.build(parent: Instance, meadow: Color3, texture: ((BasePart) -> ())?, grass: Color3?, lawnTexture: ((BasePart) -> ())?): Folder
	local lawnColor = grass or Color3.fromHex("#a9b552")
	local ROAD = Color3.fromHex(RoadLook.HEX) -- the towns' asphalt (shared/RoadLook)
	local KERB_COLOR = Color3.fromHex("#d6d2c8")
	local EDGE = Color3.fromHex("#f5f5f0")
	local LINE = Color3.fromHex("#f2c94c")
	local PAVING = Color3.fromHex("#eadfc8") -- TownView's paving
	local PAVING_DARK = Color3.fromHex("#d2c3a3")
	local WOOD = Color3.fromHex("#8d6e63") -- Countryside's fence wood
	local root = Instance.new("Folder")
	root.Name = "World"
	-- The road grid, for the clients' traffic and roadside (client/WorldLife).
	root:SetAttribute("Pitch", World.PITCH)
	root:SetAttribute("RoadWidth", World.ROAD_W)
	root:SetAttribute("Rings", RINGS)
	root:SetAttribute("RoadTop", GROUND_TOP + 0.4)
	-- Ground and roads are kept on every client (they're few, flat parts): far towns stream in
	-- and out, the land between them never does.
	local ground = Instance.new("Model")
	ground.Name = "Ground"
	ground.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	ground.Parent = root
	-- Plain ground everywhere, sunk well under everything that lies on it, and the meadow's picture
	-- only where nothing does: a Texture must never lie under a road, lot, lawn or town, however
	-- far down, because from afar Roblox draws it through them (see TownView's ground layers). So
	-- the textured pieces fill the land between the roads, the hub's square and the towns: round
	-- each plot outside its town's land (+-560), round the hub's square and its spokes, and past
	-- the last ring. A free plot's town land gets its own pieces round its lawn, taken away when
	-- it's claimed (setOwner), when the town draws meadow on its own unbought land (TownView).
	local reach = (RINGS + 0.5) * World.PITCH + OUTSKIRTS + FARMLAND
	root:SetAttribute("Reach", reach)
	local TILE = 2000 -- a part is at most 2,048 studs
	local n = math.ceil(reach * 2 / TILE)
	local size = reach * 2 / n
	-- The plain ground only reaches a little past the last ring road: the countryside past it is
	-- Terrain, solid of itself, with a lake (that a flat floor would show through).
	local baseReach = (RINGS + 0.5) * World.PITCH + World.ROAD_W / 2 + KERB + 60
	local nb = math.ceil(baseReach * 2 / TILE)
	local bsize = baseReach * 2 / nb
	for ix = 0, nb - 1 do
		for iz = 0, nb - 1 do
			part(ground, "Base", Vector3.new(bsize, 4, bsize), CFrame.new(-baseReach + (ix + 0.5) * bsize, BASE_TOP - 2, -baseReach + (iz + 0.5) * bsize), meadow)
		end
	end
	-- Invisible walls round the ground's edge, so no one drives off the end of the world. They stop
	-- short of the -x/-z corner, where the highway out to Velora City runs through (shared/Metro:
	-- its own walls carry on either side of it), and of the +x/+z corner, where the Sundown Gap road
	-- runs out through its canyon to the desert (shared/Desert's walls carry on along the canyon).
	local GAP = 34 -- (the walls are 10 thick: their inner corners stay just outside the highway deck)
	local SUNDOWN_GAP = 58 -- (to just inside the canyon's walls, 42 out from the road's middle on the diagonal)
	-- (And of the +x/-z corner, where Whitepine Pass runs out through its gorge to Snowcrest Peaks:
	-- shared/Snowcrest's walls carry on along the gorge, the same width as the desert's canyon.)
	local WHITEPINE_GAP = 58
	-- (And round the -x/+z corner, where the Lost Valley's near end reaches in: its own wall stands
	-- round it, shared/LostValley, and rock behind that.)
	local LOST_GAP = if LostValley.OPEN then 280 else 0
	-- (And over the landing where Blackgull's tunnel comes out at the sea, behind the -z cliffs: its own
	-- walls stand round it, shared/Blackgull.)
	local GULL = if Blackgull.OPEN then { from = Blackgull.LANDING.x - 70, to = Blackgull.LANDING.x + 70 } else nil
	for side = 0, 3 do
		for k = 0, n - 1 do
			local a, b = -reach + k * size, -reach + (k + 1) * size
			local out = if side < 2 then reach else -reach
			if side >= 2 and k == 0 then
				a += GAP
			end
			if side < 2 and k == n - 1 then
				b -= SUNDOWN_GAP
			end
			if side == 0 and k == 0 then
				a += WHITEPINE_GAP
			end
			if side == 1 and k == 0 then
				a += LOST_GAP
			end
			if side == 2 and k == n - 1 then
				b -= LOST_GAP
			end
			if side == 3 and k == n - 1 then
				b -= WHITEPINE_GAP
			end
			local spans = { { a, b } }
			if GULL and side == 3 and a < GULL.to and b > GULL.from then
				spans = { { a, math.max(a, GULL.from) }, { math.min(b, GULL.to), b } }
			end
			for _, span in spans do
				local along, len = (span[1] + span[2]) / 2, span[2] - span[1]
				if len < 1 then
					continue
				end
				local wall = part(ground, "Edge", if side % 2 == 0 then Vector3.new(10, 200, len) else Vector3.new(len, 200, 10), if side % 2 == 0 then CFrame.new(out, 90, along) else CFrame.new(along, 90, out), meadow)
				wall.Transparency = 1
				wall.CanQuery = false
				wall.CanTouch = false
			end
		end
	end
	-- A textured piece over x0..x1, z0..z1 (in pieces of at most TILE), top at the towns' meadow.
	local function fill(into: Instance, x0: number, x1: number, z0: number, z1: number)
		if x1 - x0 < 1 or z1 - z0 < 1 then
			return
		end
		local nx, nz = math.ceil((x1 - x0) / TILE), math.ceil((z1 - z0) / TILE)
		local sx, sz = (x1 - x0) / nx, (z1 - z0) / nz
		for a = 0, nx - 1 do
			for b = 0, nz - 1 do
				local p = part(into, "Meadow", Vector3.new(sx, 1, sz), CFrame.new(x0 + (a + 0.5) * sx, GROUND_TOP - 0.5, z0 + (b + 0.5) * sz), meadow)
				if texture then
					texture(p)
				end
			end
		end
	end
	-- A square frame: inside +-outer of (cx, cz) but outside +-inner.
	local function frame(into: Instance, cx: number, cz: number, inner: number, outer: number)
		fill(into, cx - outer, cx + outer, cz + inner, cz + outer)
		fill(into, cx - outer, cx + outer, cz - outer, cz - inner)
		fill(into, cx + inner, cx + outer, cz - inner, cz + inner)
		fill(into, cx - outer, cx - inner, cz - inner, cz + inner)
	end
	local verge = World.PITCH / 2 - (World.ROAD_W / 2 + KERB) -- from a plot's middle to its roads' kerbs
	-- A textured piece over x0..x1, z0..z1 less the rectangles in holes (cut into pieces round each).
	local function fillMinus(into: Instance, x0: number, x1: number, z0: number, z1: number, holes: { { number } }, from: number?)
		local n = from or 1
		local h = holes[n]
		if not h then
			fill(into, x0, x1, z0, z1)
			return
		end
		local hx0, hx1, hz0, hz1 = math.max(x0, h[1]), math.min(x1, h[2]), math.max(z0, h[3]), math.min(z1, h[4])
		if hx0 >= hx1 or hz0 >= hz1 then
			fillMinus(into, x0, x1, z0, z1, holes, n + 1)
			return
		end
		for _, r in { { x0, x1, z0, hz0 }, { x0, x1, hz1, z1 }, { x0, hx0, hz0, hz1 }, { hx1, x1, hz0, hz1 } } do
			if r[2] - r[1] > 0.01 and r[4] - r[3] > 0.01 then
				fillMinus(into, r[1], r[2], r[3], r[4], holes, n + 1)
			end
		end
	end
	for i = 0, World.COUNT - 1 do
		local cx, cz = World.originXZ(i)
		-- The frame round the town, less its town square (paved below) and the spur out to its
		-- road (shared/TownLink).
		local holes = { { TownSquare.rectXZ(cx, cz) }, { TownLink.rectXZ(cx, cz) } }
		fillMinus(ground, cx - verge, cx + verge, cz + TOWN, cz + verge, holes)
		fillMinus(ground, cx - verge, cx + verge, cz - verge, cz - TOWN, holes)
		fillMinus(ground, cx + TOWN, cx + verge, cz - TOWN, cz + TOWN, holes)
		fillMinus(ground, cx - verge, cx - TOWN, cz - TOWN, cz + TOWN, holes)
		local own = Instance.new("Model")
		own.Name = `Plot{i}`
		own.Parent = ground
		frame(own, cx, cz, LOT / 2, TOWN)
	end
	-- The spare cells by the hub (World.SPARE): plain meadow out to their roads' kerbs.
	-- (Less the Dragway's paving, shared/Dragway, in the +x, -z one.)
	-- (None in the -x, +z one: the Hub Circuit lays its own mown lawn there, shared/HubCircuit.)
	for _, c in World.SPARE do
		local cx, cz = c[1] * World.PITCH, c[2] * World.PITCH
		if c[1] == -1 and c[2] == 1 then
			continue
		end
		-- (And Scrapyard Bowl's, shared/Derby, in the -x, -z one.)
		-- (And Sparkplug Customs', shared/Sparkplug, in the +x, +z one.)
		local cellHoles = if c[1] == 1 and c[2] == -1 then Dragway.holes() elseif c[1] == -1 and c[2] == -1 then Derby.holes() elseif c[1] == 1 and c[2] == 1 then Sparkplug.holes() else {}
		fillMinus(ground, cx - verge, cx + verge, cz - verge, cz + verge, cellHoles)
	end
	-- Round the hub's square, between its four spokes.
	local lotHoles = if HubEvents then HubEvents.holes() else {}
	-- (And Car Soccer's car park and its drive in, shared/SoccerField.)
	if SoccerField then
		for _, h in SoccerField.holes() do
			table.insert(lotHoles, h)
		end
	end
	-- (And Motor Row's car park and its sidewalk, shared/MotorRow.)
	if MotorRow then
		for _, h in MotorRow.holes() do
			table.insert(lotHoles, h)
		end
	end
	local spokeEdge = World.ROAD_W / 2 + KERB
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local function quad(a0: number, a1: number, b0: number, b1: number)
				-- (Less the Meet Lot's landing and road in, shared/HubEvents: they lie beside it.)
				fillMinus(ground, math.min(sx * a0, sx * a1), math.max(sx * a0, sx * a1), math.min(sz * b0, sz * b1), math.max(sz * b0, sz * b1), lotHoles)
			end
			quad(HUB / 2, verge, spokeEdge, verge)
			quad(spokeEdge, HUB / 2, HUB / 2, verge)
		end
	end
	-- (Past the last ring road is the countryside: server/Landscape.)

	-- Roads along every gap between plots, out to the last ring, and round the hub: the town's
	-- asphalt (TownView ASPHALT) between pale kerbs, white edge lines and a yellow middle line.
	-- (Matt paint, not Neon: from the zoomed-out view Neon glows into a smear.)
	--
	-- Nothing on a road lies on anything else: the paint is laid side by side with the asphalt at
	-- the same top, not over it, and the roads stop at every crossroads, which gets a plain square
	-- of its own. Layers stacked even a stud apart blend into one far from the camera (the paint
	-- speckled through the asphalt, and crossing roads through each other), and the world's roads
	-- are seen right out to the horizon.
	local roads = Instance.new("Model")
	roads.Name = "Roads"
	roads.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	roads.Parent = root
	local TOP = GROUND_TOP + 0.4 -- the road's top (RoadTop)
	local half = World.ROAD_W / 2
	local edgeAt = half - 2.5 -- the middle of each white edge line
	-- Bands across a road, from its middle out: { from, to, name, colour }.
	local BANDS = {
		{ 0, 0.6, "Line", LINE },
		{ 0.6, edgeAt - 0.5, "Road", ROAD },
		{ edgeAt - 0.5, edgeAt + 0.5, "Edge", EDGE },
		{ edgeAt + 0.5, half, "Road", ROAD },
	}
	-- One straight piece of road between two crossroads, a to b along x (alongX) or z, at `line`
	-- on the other axis. The paint bands are as thick as the asphalt, so every top is the same.
	-- gaps: { side, from, to } each leave that side's kerb open from..to along the road (a road in).
	local function road(a: number, b: number, line: number, alongX: boolean, gaps: { { number } }?)
		local length = b - a
		if length < 1 then
			return
		end
		local function strip(name: string, from: number, to: number, top: number, h: number, color: Color3, a0: number?, a1: number?)
			local s0, s1 = a0 or a, a1 or b
			if s1 - s0 < 0.01 then
				return
			end
			local len, mid = s1 - s0, (s0 + s1) / 2
			local across, offset = to - from, (from + to) / 2
			local sz = if alongX then Vector3.new(len, h, across) else Vector3.new(across, h, len)
			local at = if alongX then Vector3.new(mid, top - h / 2, line + offset) else Vector3.new(line + offset, top - h / 2, mid)
			local p = part(roads, name, sz, CFrame.new(at), color)
		end
		for _, band in BANDS do
			for _, side in { -1, 1 } do
				if band[1] == 0 and side == -1 then
					-- The middle line is one strip across the middle.
					continue
				end
				local from, to = if band[1] == 0 then -band[2] else (if side > 0 then band[1] else -band[2]), if band[1] == 0 then band[2] else (if side > 0 then band[2] else -band[1])
				strip(band[3], from, to, TOP, 1, band[4])
			end
		end
		for _, side in { -1, 1 } do
			local from = if side > 0 then half else -half - KERB
			-- This side's openings along the road, in order.
			local open = {}
			for _, g in gaps or {} do
				if g[1] == side and g[2] < b and g[3] > a then
					table.insert(open, g)
				end
			end
			table.sort(open, function(p, q)
				return p[2] < q[2]
			end)
			local at = a
			for _, g in open do
				strip("Kerb", from, from + KERB, GROUND_TOP + 0.1, 1, KERB_COLOR, at, math.max(at, g[2]))
				at = math.max(at, math.min(b, g[3]))
			end
			strip("Kerb", from, from + KERB, GROUND_TOP + 0.1, 1, KERB_COLOR, at, b)
		end
	end
	-- Where the roads along each line stop: every crossroads on it, and where a spoke from the hub
	-- meets the ring road round it.
	local lines: { number } = {}
	for k = -RINGS, RINGS + 1 do
		table.insert(lines, (k - 0.5) * World.PITCH)
	end
	local inner = World.PITCH / 2
	local cross = half + KERB -- a crossroads' square reaches this far each way from its middle
	for _, at in lines do
		for _, alongX in { true, false } do
			local stops = table.clone(lines)
			if math.abs(at) == inner then
				table.insert(stops, 0)
				table.sort(stops)
			end
			for j = 1, #stops - 1 do
				-- In pieces of at most 2,000 studs.
				local a, b = stops[j] + cross, stops[j + 1] - cross
				local pieces = math.ceil((b - a) / TILE)
				-- (The ring road's -z kerb opens where the Dragway's drives meet it, shared/Dragway.)
				local gaps = if alongX and at == Dragway.ROAD_LINE then Dragway.kerbGaps() else nil
				-- (And where Scrapyard Bowl's drive meets it, shared/Derby: the same line.)
				if alongX and at == Derby.ROAD_LINE then
					gaps = table.clone(gaps or {})
					for _, g in Derby.kerbGaps() do
						table.insert(gaps, g)
					end
				end
				-- (And its +z kerb where the Hub Circuit's way in leaves it, shared/HubCircuit.)
				if alongX and at == HubCircuit.ROAD_LINE then
					gaps = HubCircuit.kerbGaps()
				end
				-- (And the same kerb where Sparkplug Customs' apron meets it, shared/Sparkplug.)
				if alongX and at == Sparkplug.ROAD_LINE then
					gaps = table.clone(gaps or {})
					for _, g in Sparkplug.kerbGaps() do
						table.insert(gaps, g)
					end
				end
				for q = 0, pieces - 1 do
					road(a + (b - a) * q / pieces, a + (b - a) * (q + 1) / pieces, at, alongX, gaps)
				end
			end
			-- The crossroads squares along this line (each drawn once: on the lines along x).
			if alongX then
				for _, s in stops do
					part(roads, "Road", Vector3.new(cross * 2, 1, cross * 2), CFrame.new(s, TOP - 0.5, at), ROAD)
				end
			end
		end
	end
	-- The spokes meet the ring road on lines along z at x = +-inner too (z = 0): their squares.
	for _, x in { -inner, inner } do
		part(roads, "Road", Vector3.new(cross * 2, 1, cross * 2), CFrame.new(x, TOP - 0.5, 0), ROAD)
	end

	-- Four roads out of the hub's square to the ring road round it.
	-- (The +z one's +x kerb is open where the Meet Lot's road comes in, shared/HubEvents.)
	local spur = if HubEvents then HubEvents.SPUR else nil
	local spurGap = if spur then { 1, spur.z - spur.half - spur.kerb, spur.z + spur.half + spur.kerb } else nil
	-- (And the +x one's -z kerb where Car Soccer's car park drive comes in, shared/SoccerField.)
	local parkGap = if SoccerField then { -1, SoccerField.DRIVE.x - SoccerField.DRIVE.half, SoccerField.DRIVE.x + SoccerField.DRIVE.half } else nil
	-- (And Motor Row's two drives in, shared/MotorRow: world rectangles reaching into a spoke's kerb.)
	local function spokeGaps(d: number, alongX: boolean, extra: { number }?): { { number } }
		local out = {}
		if extra then
			table.insert(out, extra)
		end
		for _, r in if MotorRow then MotorRow.kerbGaps() else {} do
			-- r = { x0, x1, z0, z1 }: on this spoke if it lies along it, on its side of the line.
			local a0, a1, b0, b1 = if alongX then r[1] else r[3], if alongX then r[2] else r[4], if alongX then r[3] else r[1], if alongX then r[4] else r[2]
			if a0 * d > 0 and a1 * d > 0 and b1 >= -half - KERB and b0 <= half + KERB then
				table.insert(out, { if b0 + b1 > 0 then 1 else -1, a0, a1 })
			end
		end
		return out
	end
	for _, d in { 1, -1 } do
		road(math.min(d * HUB / 2, d * (inner - cross)), math.max(d * HUB / 2, d * (inner - cross)), 0, true, spokeGaps(d, true, if d > 0 then parkGap else nil))
		road(math.min(d * HUB / 2, d * (inner - cross)), math.max(d * HUB / 2, d * (inner - cross)), 0, false, spokeGaps(d, false, if d > 0 then spurGap else nil))
	end
	-- The Meet Lot's road in (shared/HubEvents.SPUR): from the +z spoke's edge along x to the lot,
	-- the same bands as the world roads (narrower), tilted to climb from the road's top to the
	-- lot's. Laid in a hole in the meadow (lotHoles), beside the spoke at the same top.
	if spur then
		local x0, x1 = spur.x0, spur.x1
		local rise = HubEvents.LOT.top - TOP
		local len = x1 - x0
		local slope = math.sqrt(len * len + rise * rise)
		local tilt = CFrame.new((x0 + x1) / 2, (TOP + HubEvents.LOT.top) / 2, spur.z) * CFrame.Angles(0, 0, math.atan2(rise, len))
		local e = spur.half - 2.5
		local function band(name: string, from: number, to: number, drop: number, color: Color3)
			part(roads, name, Vector3.new(slope, 1, to - from), tilt * CFrame.new(0, -drop - 0.5, (from + to) / 2), color)
		end
		band("Line", -0.6, 0.6, 0, LINE)
		for _, sd in { -1, 1 } do
			local function b2(name: string, p: number, q: number, drop: number, color: Color3)
				band(name, math.min(sd * p, sd * q), math.max(sd * p, sd * q), drop, color)
			end
			b2("Road", 0.6, e - 0.5, 0, ROAD)
			b2("Edge", e - 0.5, e + 0.5, 0, EDGE)
			b2("Road", e + 0.5, spur.half, 0, ROAD)
			b2("Kerb", spur.half, spur.half + spur.kerb, 0.3, KERB_COLOR)
		end
	end

	-- The hub: a paved square where everyone arrives and picks a plot, with a round lawn and a
	-- fountain in the middle.
	local hub = Instance.new("Model")
	hub.Name = "Hub"
	hub.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	hub.Parent = root
	local flat = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder standing up
	-- The square, and a darker band of paving round its edge beside it at the same top (laid on
	-- it, the band flickered from the towns round the hub).
	local band = 14
	-- (Roblox's own materials give the paving its texture: slabs, a brick edge, cobbles.)
	part(hub, "Square", Vector3.new(HUB - band * 2, 0.6, HUB - band * 2), CFrame.new(0, GROUND_TOP + 0.3, 0), PAVING, Enum.Material.Pavement)
	for _, side in { -1, 1 } do
		part(hub, "Border", Vector3.new(HUB, 0.6, band), CFrame.new(0, GROUND_TOP + 0.3, side * (HUB / 2 - band / 2)), PAVING_DARK, Enum.Material.Brick)
		part(hub, "Border", Vector3.new(band, 0.6, HUB - band * 2), CFrame.new(side * (HUB / 2 - band / 2), GROUND_TOP + 0.3, 0), PAVING_DARK, Enum.Material.Brick)
	end
	-- A round path round the lawn.
	local circle = part(hub, "Path", Vector3.new(1, 200, 200), CFrame.new(0, GROUND_TOP + 0.5, 0) * flat, PAVING_DARK, Enum.Material.Cobblestone)
	circle.Shape = Enum.PartType.Cylinder
	local lawn = part(hub, "Lawn", Vector3.new(1.4, 176, 176), CFrame.new(0, GROUND_TOP + 0.7, 0) * flat, lawnColor)
	lawn.Shape = Enum.PartType.Cylinder
	-- Paths across the lawn from each road to the fountain.
	part(hub, "Path", Vector3.new(176, 1.8, 22), CFrame.new(0, GROUND_TOP + 0.9, 0), PAVING, Enum.Material.Pavement)
	part(hub, "Path", Vector3.new(22, 1.8, 176), CFrame.new(0, GROUND_TOP + 0.9, 0), PAVING, Enum.Material.Pavement)
	-- The fountain, arches, lamps, benches, flower beds and trees (shared/HubPlaza), on the paving.
	local season = nil
	if roblox then
		local catalog = roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Models"):FindFirstChild("Catalog")
		season = if catalog then (require(catalog) :: any).SEASON else nil
	end
	-- (The Hall of Fame's corner, client/HallOfFame.CORNER, is kept clear of trees.)
	if HubPlaza then
		HubPlaza.build(hub, GROUND_TOP + 0.6, season, Vector3.new(1, 0, 1))
	end
	-- New Year's Eve (shared/Fireworks): the Countdown Tower stands on the fountain's crown (its
	-- jet off while it does) and the racks on the grass round the square, until DRESS_TO.
	if Fireworks and os.time() < Fireworks.DRESS_TO then
		local dressed = Fireworks.dress(hub, GROUND_TOP + 0.6)
		task.delay(math.max(1, Fireworks.DRESS_TO - os.time()), function()
			Fireworks.undress(hub, dressed)
		end)
	end
	-- The Lucky Roll machine in the old Sweet Treats stall slot (shared/RollMachine).
	if RollMachine then
		RollMachine.build(hub, GROUND_TOP + 0.6)
	end
	-- The Trading Post in the old Turbo Parts stall slot (shared/TradingPost).
	if TradingPost then
		TradingPost.build(hub, GROUND_TOP + 0.6)
	end
	-- Captain Ivy's Treasure Hunt stand (shared/TreasureStand), on the lowest ground under its deck.
	if TreasureStand and MeadowLand then
		local st = TreasureStand.STAND
		local low = math.huge
		for dx = -10, 10, 5 do
			for dz = -7, 7, 3.5 do
				low = math.min(low, MeadowLand.groundTop(st.x + dx, st.z + dz, season))
			end
		end
		TreasureStand.build(hub, MeadowLand.MEADOW_TOP + low)
	end
	-- The stunt park in the meadow off the hub's -x, +z corner (shared/StuntPark; scored by
	-- client/StuntPark, its board kept by server/Stunts).
	if StuntPark then
		StuntPark.build(root, season)
	end
	-- Car Soccer in the meadow off the hub's +x, -z corner (shared/SoccerField; the ball and the
	-- score are server/Soccer's).
	if SoccerField then
		SoccerField.build(root)
	end
	-- The Cartopia Dragway in the spare land off the hub's +x, -z corner (shared/Dragway; its races
	-- are run by server/Dragway).
	if roblox then
		Dragway.build(root)
	end
	-- Scrapyard Bowl, the demolition derby, off the hub's -x, -z corner (shared/Derby; its matches
	-- are run by server/Derby).
	if roblox then
		Derby.build(root)
	end
	-- Sparkplug Customs in the spare land off the hub's +x, +z corner (shared/Sparkplug; its
	-- builder is client/Workshop, its sales server/Workshop).
	if roblox then
		Sparkplug.build(root)
	end
	-- The Hub Circuit in the spare land off the hub's -x, +z corner (shared/HubCircuit; its Grand
	-- Prix grid is run by server/HubEvents).
	if roblox then
		HubCircuit.build(root, season)
	end
	-- Motor Row on the hub's -x road, with its car park off the road: a car showroom, a car wash
	-- and a paint shop (shared/MotorRow; their desks open menus, client/MotorRow).
	if MotorRow then
		MotorRow.build(root, season)
	end
	-- The hub events' places (shared/HubEvents, run by server/HubEvents): the Meet Lot off the
	-- hub's +x, +z corner and the Raceway gate over its -z road.
	if HubEvents then
		HubEvents.buildLot(root, season)
		HubEvents.buildGate(root, GROUND_TOP + 0.4)
	end

	-- Every plot's town square (shared/TownSquare): paving at the town's front, on the hub side,
	-- with a darker edge. The Crate Carousel on it is drawn by the clients (client/TownSquare).
	local squares = Instance.new("Model")
	squares.Name = "Squares"
	squares.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	squares.Parent = root
	for i = 0, World.COUNT - 1 do
		local f = TownSquare.frame(World.origin(i))
		local depth = TownSquare.FAR - TownSquare.NEAR
		-- The edge lies beside the paving at the same top, not on it (layers on layers flicker).
		local sq = part(squares, "Square", Vector3.new(TownSquare.WIDTH - 8, 0.6, depth - 8), f * CFrame.new(0, -0.3, 0), PAVING)
		sq:SetAttribute("Plot", i)
		for _, z in { -1, 1 } do
			part(squares, "Border", Vector3.new(TownSquare.WIDTH, 0.6, 4), f * CFrame.new(0, -0.3, z * (depth / 2 - 2)), PAVING_DARK)
		end
		for _, x in { -1, 1 } do
			part(squares, "Border", Vector3.new(4, 0.6, depth - 8), f * CFrame.new(x * (TownSquare.WIDTH / 2 - 2), -0.3, 0), PAVING_DARK)
		end
	end

	-- Every plot's spur (shared/TownLink): a short road from the world road in front of the town,
	-- beside its square, up to the edge of its land, where the town's own road tiles take over. It
	-- climbs gently from the world road's top to the town's asphalt (0.7 studs over 118), with
	-- sidewalks and white dashes down the middle as the town's own streets.
	local spurs = Instance.new("Model")
	spurs.Name = "Spurs"
	spurs.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	spurs.Parent = root
	for i = 0, World.COUNT - 1 do
		local ox, oz = World.originXZ(i)
		local ax, az, bx, bz = TownLink.spurXZ(ox, oz)
		local length = TownLink.FAR - TownLink.NEAR
		local rise = TownLink.TOWN_TOP - TownLink.ROAD_TOP
		local midTop = (TownLink.TOWN_TOP + TownLink.ROAD_TOP) / 2
		-- Looking from the world road toward the town, tipped up by the climb.
		local mid = Vector3.new((ax + bx) / 2, midTop, (az + bz) / 2)
		local f = CFrame.lookAt(mid, Vector3.new(ax, midTop, az)) * CFrame.Angles(math.atan2(rise, length), 0, 0)
		-- 1.2 deep, so it reaches down over the world road's kerb where it joins it.
		local road = part(spurs, "Road", Vector3.new(TownLink.WIDTH, 1.2, length), f * CFrame.new(0, -0.6, 0), ROAD)
		road:SetAttribute("Plot", i)
		for _, side in { -1, 1 } do
			-- Sidewalks as the town's road tiles have them (the web's walk pieces: 4 studs of
			-- paving, 0.6 over the asphalt, with a pale kerb along the road), so the spur runs on
			-- into the town's street without a seam. Nothing to bump into: wide cars pass.
			-- Both stand on the road's top, the paving beside the kerb (not in it): sides sharing
			-- the road's edge, or paving 0.04 inside the kerb, flickered.
			local walk = part(spurs, "Walk", Vector3.new(3.4, 0.6, length), f * CFrame.new(side * 8.3, 0.3, 0), PAVING, Enum.Material.Pavement)
			walk.CanCollide = false
			local kerb = part(spurs, "Kerb", Vector3.new(0.64, 0.7, length), f * CFrame.new(side * 6.28, 0.35, 0), Color3.fromHex("#cfd8dc"))
			kerb.CanCollide = false
		end
		-- Dashes down the middle, clear of the world road's edge line at the far end. Paint tops sit
		-- 0.3 over the asphalt (flat layers 0.25 apart at least).
		local n = 6
		for d = 0, n - 1 do
			local z = -length / 2 + 12 + d * (length - 24) / (n - 1)
			local dash = part(spurs, "Line", Vector3.new(0.8, 0.4, 9), f * CFrame.new(0, 0.1, z), EDGE)
			dash.CanCollide = false
			if FlatPaint then
				FlatPaint.mark(dash, 0.3)
			end
		end
	end

	-- Every plot: while it's free, a mown lawn the size of a new town's land (the web game's
	-- START_LAND, 3 by 3 plots), fenced, with a sign at the corner facing the camera. The lawn is
	-- kept on every client for the claim screen; the fence streams in as players come near.
	local plots = Instance.new("Folder")
	plots.Name = "Plots"
	plots.Parent = root
	for i = 0, World.COUNT - 1 do
		local o = World.origin(i)
		local m = Instance.new("Model")
		m.Name = `Plot{i}`
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		m:SetAttribute("Index", i)
		m:SetAttribute("Free", true)
		m:SetAttribute("Origin", o)
		-- (It's the ground there, so it's solid while the plot's free: the plain ground under it lies
		-- far down.)
		local pad = part(m, "Pad", Vector3.new(LOT, 1.3, LOT), CFrame.new(o + Vector3.new(0, GROUND_TOP + 0.3 - 0.65, 0)), lawnColor)
		m.PrimaryPart = pad
		if lawnTexture then
			lawnTexture(pad)
		end
		local fence = Instance.new("Model")
		fence.Name = "Fence"
		fence.Parent = m
		local half = LOT / 2
		for _, side in { -1, 1 } do
			for _, alongX in { true, false } do
				-- Posts every 60 studs and two rails, as Countryside's split-rail town line.
				local t = -half
				while t <= half + 0.01 do
					local at = if alongX then Vector3.new(t, 0, side * half) else Vector3.new(side * half, 0, t)
					part(fence, "Post", Vector3.new(1.6, 9, 1.6), CFrame.new(o + at + Vector3.new(0, GROUND_TOP + 4.5, 0)), WOOD)
					t += 120 -- (every 60 was 864 posts across the world's plots, all always loaded)
				end
				for _, y in { 3.5, 7 } do
					local at = if alongX then Vector3.new(0, 0, side * half) else Vector3.new(side * half, 0, 0)
					local sz = if alongX then Vector3.new(LOT, 0.9, 0.7) else Vector3.new(0.7, 0.9, LOT)
					part(fence, "Rail", sz, CFrame.new(o + at + Vector3.new(0, GROUND_TOP + y, 0)), WOOD)
				end
			end
		end
		-- The sign at the lawn's corner nearest the town camera (which looks from +x, +z).
		local corner = o + Vector3.new(half - 40, 0, half - 40)
		local face = CFrame.lookAt(corner, corner + Vector3.new(1, 0, 1))
		local board = part(m, "Board", Vector3.new(60, 24, 1.5), face * CFrame.new(0, GROUND_TOP + 26, 0), Color3.fromHex("#fff8e1"))
		for _, x in { -24, 24 } do
			part(m, "Post", Vector3.new(2, 26, 2), face * CFrame.new(x, GROUND_TOP + 13, 0.8), WOOD)
		end
		local surface = Instance.new("SurfaceGui")
		surface.Face = Enum.NormalId.Front
		surface.CanvasSize = Vector2.new(300, 120)
		surface.Parent = board
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = "FREE PLOT"
		label.TextScaled = true
		label.Font = Enum.Font.LuckiestGuy
		label.TextColor3 = Color3.fromHex("#2e7d32")
		SignText.sides(label)
		SignText.mark(label, "LuckiestGuy")
		label.Parent = surface
		m.Parent = plots
	end
	local warps = Instance.new("Folder")
	warps.Name = "Warps"
	warps.Parent = root
	for i = 0, World.COUNT - 1 do
		World.warpPad(warps, `Warp{i}`, World.warp(i), i)
	end
	root.Parent = parent
	return root
end

-- A warp pad: step or drive onto it (or tap it) and pick a town to warp to (client/Popups/Warp,
-- which also runs its arrows' lights). A chequered rim round a dark deck with four lit chevrons
-- pointing in, under a gate with WARP across it. (Stacked neon hoops turned over it until
-- 2026-12-28.) Nothing on it collides, so cars roll straight on. Its disc's top sits at +0.1, a little over the town square's paving (top -0.3); the portal
-- and chequers' tops at +0.35, clear of the disc so nothing flickers.
World.WARP_RADIUS = 18
function World.warpPad(parent: Instance, name: string, at: CFrame, plot: number?): Model
	local m = Instance.new("Model")
	m.Name = name
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	m:SetAttribute("Warp", true)
	if plot then
		m:SetAttribute("Plot", plot)
	end
	local flat = at * CFrame.Angles(0, 0, math.rad(90)) -- a cylinder's round faces point along its X
	local r = World.WARP_RADIUS
	local base = part(m, "Base", Vector3.new(0.5, r * 2, r * 2), flat * CFrame.new(-0.15, 0, 0), Color3.fromHex("#263238"))
	base.Shape = Enum.PartType.Cylinder
	base.CanCollide = false
	m.PrimaryPart = base
	-- The chequered rim, like a finish line bent into a circle. (Neighbouring tiles overlap near
	-- the rim's inside, so the black ones sit a hair higher: level, the overlaps would flicker.)
	local CHECKS = 12 -- (24 made 288 parts across the world's pads)
	for k = 0, CHECKS - 1 do
		local a = (k + 0.5) / CHECKS * math.pi * 2
		local tile = part(m, "Check", Vector3.new(4.4, 0.3, 8.2), at * CFrame.Angles(0, -a, 0) * CFrame.new(r - 2.4, if k % 2 == 0 then 0.45 else 0.5, 0), if k % 2 == 0 then Color3.new(1, 1, 1) else Color3.fromHex("#111111"))
		tile.CanCollide = false
	end
	-- The deck inside the rim (beside it, not under it: and both half a stud over the base, as flat
	-- layers any closer flicker), and four lit chevrons on it pointing to the middle.
	local deck = part(m, "Portal", Vector3.new(0.3, (r - 4.7) * 2, (r - 4.7) * 2), flat * CFrame.new(0.45, 0, 0), Color3.fromHex("#1c2a4d"))
	deck.Shape = Enum.PartType.Cylinder
	deck.CanCollide = false
	for k = 0, 3 do
		for _, sx in { -1, 1 } do
			local arrow = part(m, `Arrow{k + 1}`, Vector3.new(1.2, 0.2, 5.4), at * CFrame.Angles(0, k * math.pi / 2, 0) * CFrame.new(sx * 1.75, 0.72, 7.4) * CFrame.Angles(0, sx * math.rad(38), 0), Color3.fromHex("#5fd4ff"), Enum.Material.Neon)
			arrow.CanCollide = false
			arrow.CanQuery = false
		end
	end
	local light = Instance.new("PointLight")
	light.Color = Color3.fromHex("#a9e4ff")
	light.Range = 34
	light.Brightness = 1.2
	light.Shadows = false
	light.Parent = deck
	-- The gate over it: two pylons on concrete feet with a strip of light up each, and the lit
	-- board between them, its name on both sides.
	local GATE = r + 1.4
	for _, sx in { -1, 1 } do
		for _, q in {
			{ "GateFoot", 4.4, 1.6, 4.4, 0, 0.6, "#8d9399", Enum.Material.Concrete },
			{ "GatePost", 2.4, 20.6, 2.4, 0, 10.6, "#1a237e", Enum.Material.Metal },
			{ "GateStrip", 0.5, 14, 2.6, 0, 9.4, "#8fdcff", Enum.Material.Neon },
		} do
			local p = part(m, q[1] :: string, Vector3.new(q[2] :: number, q[3] :: number, q[4] :: number), at * CFrame.new(sx * GATE + (q[5] :: number), q[6] :: number, 0), Color3.fromHex(q[7] :: string), q[8] :: Enum.Material)
			p.CanCollide = false
			p.CanQuery = false
		end
	end
	local BOARD_W, BOARD_H = GATE * 2 + 3.4, 5
	local board = part(m, "GateBoard", Vector3.new(BOARD_W, BOARD_H, 1.8), at * CFrame.new(0, 19.4, 0), Color3.fromHex("#1a237e"), Enum.Material.Metal)
	board.CanCollide = false
	board.CanQuery = false
	for _, y in { -1, 1 } do
		local edge = part(m, "GateEdge", Vector3.new(BOARD_W + 0.4, 0.4, 2.2), at * CFrame.new(0, 19.4 + y * (BOARD_H / 2 + 0.1), 0), Color3.fromHex("#ffc531"), Enum.Material.Metal)
		edge.CanCollide = false
		edge.CanQuery = false
	end
	for _, side in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "GateWords"
		gui.Face = side
		gui.CanvasSize = Vector2.new(BOARD_W * 20, BOARD_H * 20)
		gui.LightInfluence = 0
		gui.MaxDistance = 700
		local words = Instance.new("TextLabel")
		words.Name = "Words"
		words.AnchorPoint = Vector2.new(0.5, 0.5)
		words.Position = UDim2.fromScale(0.5, 0.5)
		words.Size = UDim2.fromScale(0.84, 0.76)
		words.BackgroundTransparency = 1
		words.Text = "WARP TO ANY TOWN"
		words.TextScaled = true
		words.Font = Enum.Font.LuckiestGuy
		words.TextColor3 = Color3.new(1, 1, 1)
		words.Parent = gui
		SignText.centre(words, "LuckiestGuy")
		gui.Parent = board
	end
	-- The floating label over it, for finding it from afar (client/Popups/Warp hides it up close,
	-- where the gate's own board says it).
	local top = part(m, "Top", Vector3.new(1, 1, 1), at * CFrame.new(0, 23, 0), Color3.new(1, 1, 1))
	top.Transparency = 1
	top.CanCollide = false
	top.CanQuery = false
	local sign = Instance.new("BillboardGui")
	sign.Name = "Sign"
	sign.Size = UDim2.fromOffset(150, 44)
	sign.StudsOffset = Vector3.new(0, 3, 0)
	sign.MaxDistance = 500
	sign.LightInfluence = 0
	sign.Parent = top
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromHex("#1a237e")
	label.BackgroundTransparency = 0.1
	label.Text = "🌀 WARP PAD"
	label.TextScaled = true
	label.Font = Enum.Font.LuckiestGuy
	label.TextColor3 = Color3.new(1, 1, 1)
	SignText.mark(label, "LuckiestGuy")
	label.Parent = sign
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = label
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromHex("#80d8ff")
	stroke.Thickness = 2.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = label
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 5)
	pad.PaddingBottom = UDim.new(0, 5)
	pad.Parent = label
	-- Tapping it from anywhere in view opens the picker too.
	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = 2000
	click.Parent = base
	m.Parent = parent
	return m
end

-- Each claimed plot's meadow pieces, while they're out of the world.
local taken: { [number]: Instance } = {}

-- Marks plot i taken by a player (or free again with nil): the sign and pad step aside for the town.
function World.setOwner(root: Instance, i: number, userId: number?, name: string?)
	local m = root:FindFirstChild("Plots") and (root :: any).Plots:FindFirstChild(`Plot{i}`)
	if not m then
		return
	end
	m:SetAttribute("Free", userId == nil)
	-- The meadow over the town's land steps aside for the town's own ground.
	local ground = root:FindFirstChild("Ground")
	local fills = (ground and ground:FindFirstChild(`Plot{i}`)) or taken[i]
	if fills and ground then
		taken[i] = fills
		fills.Parent = if userId then nil else ground
	end
	m:SetAttribute("Owner", userId)
	m:SetAttribute("OwnerName", name)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Transparency = if userId then 1 else 0
			p.CanCollide = userId == nil
		elseif p:IsA("SurfaceGui") then
			-- A see-through part still shows its SurfaceGui: the FREE PLOT words go too.
			p.Enabled = userId == nil
		elseif p:IsA("Texture") then
			-- And its Texture: the lawn's picture would draw through the town's roads and lots.
			p.Transparency = if userId then 1 else 0
		end
	end
end

return World
