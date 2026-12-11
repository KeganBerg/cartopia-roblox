--!strict
-- The new designs merged blocks get (server/TownView). A merged block used to be its one building's
-- model grown 2x (or 4x), so its door, windows and fence dwarfed the townspeople (a person is about
-- 5.3 studs tall). Now a merged home becomes a grand two- or three-storey manor and a merged shop
-- a flagship store with a big name sign, drawn at people scale to fill the whole block, in the
-- building's own colours (data.ts color/roof). Merged parks and gardens are their own model laid
-- out again at true size across the block (Grand.tiles).
--
-- Built at the origin facing +Z (the street side, as the web models face), ground at y = 0, in
-- studs. Windows are glass the night lights find by their "Window" tag (client/WindowLights).
-- Kept to a modest part count (the scaled models were 55-500 parts each).

local Grand = {}

-- Merged blocks that keep the grown model: their own scenes are built from it or sit inside it
-- (client/CentreLife, StoreDoorLife, SpeedwayLife, FairCrowd, ClubLife, CampusLife), or they're
-- open-air venues a building would make no sense of.
local KEEP: { [string]: boolean } = {
	gas = true, carwash = true, market = true, motel = true, club = true, stadium = true, funfair = true, trailer = true,
	academy = true, school = true, highschool = true, university = true,
	helipad = true, minigolf = true, pool = true, waterpark = true, junkyard = true, busdepot = true,
	parkade = true, cinema = true, racefab = true,
}

-- Decorations that merge (merge.ts MERGING_DECOR): laid out again at true size (Grand.tiles).
Grand.PARKS = {
	flowers = true, pumpkins = true, pond = true, playground = true, dogpark = true, skatepark = true,
	koi = true, garden = true, tennis = true, cornmaze = true,
}

-- Storey height, studs (a person is ~5.3).
local STOREY = 10
local SHOP_FLOOR = 12

-- Window glass: deep blue-green, polished so it mirrors the sky. Roblox's Glass material drawn solid
-- reads as flat pale grey (Kegan's tower, 2026-12-11), so windows are smooth and reflective instead.
local GLASS = Color3.fromHex("#2a4a63")
local REFLECT = 0.4
local TRIM = Color3.fromHex("#f4f1ea")
local STONE = Color3.fromHex("#b9b2a5")
local DOOR = Color3.fromHex("#4e342e")
local GOLD = Color3.fromHex("#f2c14e")
local HEDGE = Color3.fromHex("#4f8f3a")
local PATH = Color3.fromHex("#d9cfbd")
local LAMP = Color3.fromHex("#2b2f33")
local BULB = Color3.fromHex("#ffe7a8")
local WATER = Color3.fromHex("#5fb7e0")

type Opts = { shape: Enum.PartType?, wedge: boolean?, transparency: number?, reflect: number?, name: string? }

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, o: Opts?): BasePart
	local p: BasePart
	if o and o.wedge then
		p = Instance.new("WedgePart")
	else
		local q = Instance.new("Part")
		if o and o.shape then
			q.Shape = o.shape
		end
		p = q
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = math.max(size.X, size.Y, size.Z) > 1.5
	if o then
		p.Transparency = o.transparency or 0
		p.Reflectance = o.reflect or 0
		if o.name then
			p.Name = o.name
		end
	end
	p.Parent = parent
	return p
end

-- Makes a part a window: real-looking glass, tagged for the night lights (client/WindowLights).
-- `tint`: the colour it had, a little of which it keeps.
function Grand.glaze(p: BasePart, tint: Color3?)
	p.Color = if tint then GLASS:Lerp(tint, 0.18) else GLASS
	p.Material = Enum.Material.SmoothPlastic
	p.Reflectance = REFLECT
	p.Transparency = 0
	p:AddTag("Window")
end

-- The town's building windows (server/TownView): the solid glass panes the model build makes
-- (pale frames round "glass" that showed flat grey) become real glass; see-through glass (shop
-- fronts, greenhouses) only gets a little shine.
function Grand.glazeModel(model: Instance)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Material == Enum.Material.Glass then
			if p.Transparency < 0.3 then
				Grand.glaze(p, p.Color)
			elseif p.Reflectance < 0.15 then
				p.Reflectance = 0.15
			end
		end
	end
end

-- A glass pane the night lights can find.
local function pane(parent: Instance, size: Vector3, cf: CFrame): BasePart
	local p = part(parent, size, cf, GLASS, Enum.Material.SmoothPlastic, { name = "Window" })
	Grand.glaze(p)
	return p
end

-- Windows along one face of a box: `face` is the face's middle with its outward normal as
-- LookVector (-Z), `width` its width, one row per storey from `y0`.
local function windowRow(parent: Instance, face: CFrame, width: number, storeys: number, y0: number, h: number, every: number, plain: boolean?)
	local n = math.max(1, math.floor(width / every))
	local step = width / n
	for s = 0, storeys - 1 do
		local y = y0 + s * h + h * 0.55
		for i = 0, n - 1 do
			local x = -width / 2 + step * (i + 0.5)
			-- A pale frame with the glass standing just proud of it: two parts a window (one, plain,
			-- round the back).
			if not plain then
				part(parent, Vector3.new(3.8, 5.8, 0.3), face * CFrame.new(x, y, -0.1), TRIM, Enum.Material.SmoothPlastic)
			end
			pane(parent, Vector3.new(3, 5, 0.3), face * CFrame.new(x, y, -0.2))
		end
	end
end

-- A gable roof over a box (ridge along X): two wedges back to back fill the gable ends too.
local function gable(parent: Instance, cx: number, cz: number, y: number, w: number, d: number, rise: number, color: Color3, ridgeGold: boolean)
	local over = 1
	local half = d / 2 + over
	-- A WedgePart slopes down toward its -Z: front half turned to face +Z, back half -Z.
	part(parent, Vector3.new(w + over * 2, rise, half), CFrame.new(cx, y + rise / 2, cz + half / 2) * CFrame.Angles(0, math.pi, 0), color, Enum.Material.RoofShingles, { wedge = true })
	part(parent, Vector3.new(w + over * 2, rise, half), CFrame.new(cx, y + rise / 2, cz - half / 2), color, Enum.Material.RoofShingles, { wedge = true })
	if ridgeGold then
		part(parent, Vector3.new(w + over * 2, 0.5, 0.6), CFrame.new(cx, y + rise + 0.1, cz), GOLD, Enum.Material.Foil, { reflect = 0.2 })
	end
end

-- A lamp post: pole and glowing lantern.
local function lamp(parent: Instance, x: number, z: number)
	part(parent, Vector3.new(0.5, 7, 0.5), CFrame.new(x, 3.5, z), LAMP, Enum.Material.Metal)
	part(parent, Vector3.new(1.2, 1.4, 1.2), CFrame.new(x, 7.6, z), BULB, Enum.Material.Neon)
end

local function lighter(c: Color3, k: number): Color3
	return c:Lerp(Color3.new(1, 1, 1), k)
end

local function darker(c: Color3, k: number): Color3
	return c:Lerp(Color3.new(0, 0, 0), k)
end

-- One block of a manor: walls, plinth, corner trim, floor bands, windows on three sides, roof.
local function wing(parent: Instance, cx: number, cz: number, w: number, d: number, storeys: number, wall: Color3, roof: Color3, gold: boolean, frontWindows: boolean)
	local h = storeys * STOREY
	part(parent, Vector3.new(w + 0.6, 1.2, d + 0.6), CFrame.new(cx, 0.6, cz), STONE, Enum.Material.Cobblestone)
	part(parent, Vector3.new(w, h, d), CFrame.new(cx, 1.2 + h / 2, cz), wall, Enum.Material.SmoothPlastic)
	-- Corner trim, up the two front corners (the back ones barely show).
	for _, sx in { -1, 1 } do
		part(parent, Vector3.new(1, h, 1), CFrame.new(cx + sx * (w / 2), 1.2 + h / 2, cz + d / 2), TRIM, Enum.Material.SmoothPlastic)
	end
	-- A band between the floors and a cornice under the roof.
	for s = 1, storeys do
		local y = 1.2 + s * STOREY
		local k = if s == storeys then 1.2 else 0.5
		part(parent, Vector3.new(w + k, 0.7, d + k), CFrame.new(cx, y - 0.35, cz), TRIM, Enum.Material.SmoothPlastic)
	end
	local up = CFrame.new(0, 1.2, 0)
	if frontWindows then
		windowRow(parent, up * CFrame.new(cx, 0, cz + d / 2) * CFrame.Angles(0, math.pi, 0), w - 2, storeys, 0, STOREY, 6.5)
	end
	windowRow(parent, up * CFrame.new(cx - w / 2, 0, cz) * CFrame.Angles(0, -math.pi / 2, 0), d - 4, storeys, 0, STOREY, 8)
	windowRow(parent, up * CFrame.new(cx + w / 2, 0, cz) * CFrame.Angles(0, math.pi / 2, 0), d - 4, storeys, 0, STOREY, 8)
	windowRow(parent, up * CFrame.new(cx, 0, cz - d / 2), w - 2, storeys, 0, STOREY, 8, true)
	gable(parent, cx, cz, 1.2 + h, w, d, math.min(d * 0.45, 9), roof, gold)
end

-- A merged home that's still a house: a grand manor (main house with a columned porch, wings either side, a garden
-- with a path, hedges and lamps; a fountain and gold trim as it levels up).
local function manor(model: Model, def: any, level: number, W: number, D: number)
	local wall = lighter(Color3.fromHex(def.color or "#fff3e0"), 0.05)
	local roof = Color3.fromHex(def.roof or "#6d4c41")
	local big = math.min(W, D) >= 70
	local gold = level >= 5
	local storeys = 2 + (if level >= 6 then 1 else 0) + (if big then 1 else 0)
	-- The house stands at the back of the lot with a front garden.
	local bw = W - 6
	local bd = math.clamp(D * 0.55, 18, 44)
	local bz = D / 2 - 3 - bd / 2
	bz = -bz -- back of the lot (-Z); the front (+Z) is the garden
	local mw = math.clamp(bw * 0.46, 16, 40)
	local ww = (bw - mw) / 2
	-- Main house.
	wing(model, 0, bz, mw, bd, storeys, wall, roof, gold, true)
	-- Wings, a storey lower and set back a little.
	if ww >= 7 then
		for _, sx in { -1, 1 } do
			wing(model, sx * (mw / 2 + ww / 2), bz - 1.5, ww, bd - 3, math.max(1, storeys - 1), wall, roof, false, true)
		end
	end
	-- Chimneys.
	local top = 1.2 + storeys * STOREY
	for _, sx in { -1, 1 } do
		part(model, Vector3.new(2.4, 7, 2.4), CFrame.new(sx * mw * 0.3, top + 4, bz - bd * 0.2), Color3.fromHex("#8d4e3c"), Enum.Material.Brick)
	end
	-- The porch: columns up two floors, an entablature and a pediment, steps and a double door.
	local front = bz + bd / 2
	local pw = math.min(mw * 0.6, 18)
	local ph = STOREY * 2 + 1.2
	local pz = front + 4
	for i = 0, 3 do
		local x = -pw / 2 + 1 + i * (pw - 2) / 3
		part(model, Vector3.new(ph - 1.2, 1.6, 1.6), CFrame.new(x, 1.2 + (ph - 1.2) / 2, pz) * CFrame.Angles(0, 0, math.pi / 2), TRIM, Enum.Material.Marble, { shape = Enum.PartType.Cylinder })
	end
	part(model, Vector3.new(pw + 1, 1.4, 6), CFrame.new(0, ph + 0.7, front + 2.5), TRIM, Enum.Material.SmoothPlastic)
	part(model, Vector3.new(pw + 1, 4, 3.25), CFrame.new(0, ph + 3.4, front + 3.9) * CFrame.Angles(0, math.pi, 0), roof, Enum.Material.RoofShingles, { wedge = true })
	part(model, Vector3.new(pw + 1, 4, 3.25), CFrame.new(0, ph + 3.4, front + 0.65), roof, Enum.Material.RoofShingles, { wedge = true })
	if gold then
		part(model, Vector3.new(0.4, 2, 2), CFrame.new(0, ph + 2.6, front + 5.4) * CFrame.Angles(0, math.pi / 2, 0), GOLD, Enum.Material.Foil, { shape = Enum.PartType.Cylinder, reflect = 0.2 })
	end
	part(model, Vector3.new(pw + 2, 1.2, 7), CFrame.new(0, 0.6, front + 3.5), STONE, Enum.Material.Marble)
	part(model, Vector3.new(pw - 2, 0.6, 2), CFrame.new(0, 0.3, front + 8), STONE, Enum.Material.Marble)
	part(model, Vector3.new(5, 8, 0.4), CFrame.new(0, 1.2 + 4, front + 0.15), DOOR, Enum.Material.WoodPlanks)
	part(model, Vector3.new(5.8, 8.6, 0.2), CFrame.new(0, 1.2 + 4.2, front + 0.05), TRIM, Enum.Material.SmoothPlastic)
	pane(model, Vector3.new(4, 1.6, 0.3), CFrame.new(0, 1.2 + 9, front + 0.2))
	part(model, Vector3.new(0.5, 0.5, 0.5), CFrame.new(1.6, 1.2 + 3.8, front + 0.5), GOLD, Enum.Material.Foil, { shape = Enum.PartType.Ball })
	-- The garden: a path to the street, hedges along the front, lamps at the gate.
	local gardenFront = D / 2 - 1.5
	local pathLen = gardenFront - (front + 9)
	if pathLen > 1 then
		part(model, Vector3.new(4, 0.3, pathLen), CFrame.new(0, 0.15, front + 9 + pathLen / 2), PATH, Enum.Material.Pavement)
	end
	local hedgeLen = (W - 6) / 2 - 4
	for _, sx in { -1, 1 } do
		part(model, Vector3.new(hedgeLen, 2.4, 1.8), CFrame.new(sx * (3 + hedgeLen / 2 + 0.5), 1.2, gardenFront - 0.9), HEDGE, Enum.Material.LeafyGrass)
		part(model, Vector3.new(1.8, 2.4, gardenFront - front - 2), CFrame.new(sx * (W / 2 - 3), 1.2, (gardenFront + front) / 2), HEDGE, Enum.Material.LeafyGrass)
		-- Gate posts with lanterns.
		part(model, Vector3.new(1.6, 4, 1.6), CFrame.new(sx * 3, 2, gardenFront - 0.9), STONE, Enum.Material.Cobblestone)
		part(model, Vector3.new(1, 1, 1), CFrame.new(sx * 3, 4.5, gardenFront - 0.9), if gold then GOLD else BULB, if gold then Enum.Material.Foil else Enum.Material.Neon, { shape = Enum.PartType.Ball })
		lamp(model, sx * 4.5, front + 9)
		-- A round shrub either side of the porch.
		part(model, Vector3.new(3, 3, 3), CFrame.new(sx * (pw / 2 + 3), 1.5, front + 2), HEDGE, Enum.Material.LeafyGrass, { shape = Enum.PartType.Ball })
	end
	-- A fountain in the garden once there's room for it (a big estate, or a well-grown one).
	local room = gardenFront - (front + 9)
	if room >= 12 and (big or level >= 7) then
		local fz = front + 9 + room / 2
		local r = math.min(room * 0.7, 14)
		part(model, Vector3.new(1.6, r, r), CFrame.new(0, 0.8, fz) * CFrame.Angles(0, 0, math.pi / 2), STONE, Enum.Material.Marble, { shape = Enum.PartType.Cylinder })
		part(model, Vector3.new(0.4, r - 1.4, r - 1.4), CFrame.new(0, 1.5, fz) * CFrame.Angles(0, 0, math.pi / 2), WATER, Enum.Material.Glass, { shape = Enum.PartType.Cylinder, transparency = 0.2, reflect = 0.3 })
		part(model, Vector3.new(1.2, 4, 1.2), CFrame.new(0, 2, fz), TRIM, Enum.Material.Marble)
		part(model, Vector3.new(1.4, 1.4, 1.4), CFrame.new(0, 4.6, fz), if gold then GOLD else TRIM, if gold then Enum.Material.Foil else Enum.Material.Marble, { shape = Enum.PartType.Ball })
	end
end

-- A sign board with the business's name, in its colours.
local function sign(parent: Instance, size: Vector3, cf: CFrame, text: string, bg: Color3, fg: Color3)
	local board = part(parent, size, cf, bg, Enum.Material.SmoothPlastic, { name = "Sign" })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = fg
	label.TextStrokeTransparency = 0.4
	label.Text = string.upper(text)
	label.Font = Enum.Font.LuckiestGuy
	label.TextScaled = true
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.14, 0)
	pad.PaddingBottom = UDim.new(0.1, 0)
	pad.PaddingLeft = UDim.new(0.05, 0)
	pad.PaddingRight = UDim.new(0.05, 0)
	pad.Parent = label
	label.Parent = gui
	gui.Parent = board
end

-- Out front of a store, apartment block or tower: a paved forecourt with planters and lamps.
local function forecourt(model: Model, W: number, D: number, bw: number, front: number)
	local fz = (front + D / 2) / 2
	local fd = D / 2 - front - 1
	if fd > 1 then
		part(model, Vector3.new(bw, 0.3, fd), CFrame.new(0, 0.15, front + fd / 2 + 0.5), PATH, Enum.Material.Pavement)
	end
	for _, sx in { -1, 1 } do
		part(model, Vector3.new(4, 1.6, 4), CFrame.new(sx * (bw / 2 - 3), 0.8, fz), STONE, Enum.Material.Concrete)
		part(model, Vector3.new(3.6, 3.6, 3.6), CFrame.new(sx * (bw / 2 - 3), 3, fz), HEDGE, Enum.Material.LeafyGrass, { shape = Enum.PartType.Ball })
		lamp(model, sx * (bw / 4), fz)
	end
end

local function trimOf(wall: Color3): Color3
	return if (wall.R + wall.G + wall.B) / 3 > 0.75 then darker(wall, 0.25) else lighter(wall, 0.55)
end

-- A merged shop: a flagship store. A glass shop floor with an awning and a big name sign, office
-- floors of window bands above, a parapet, rooftop plant and planters out front. `home`: an
-- apartment block instead (Apartments, Row Houses, Lofts…): a lobby door under a canopy, framed
-- windows and balconies, a roof garden, and only a small name plaque.
local function flagship(model: Model, def: any, level: number, W: number, D: number, name: string, home: boolean)
	local wall = Color3.fromHex(def.color or "#eceff1")
	local accent = Color3.fromHex(def.roof or "#455a64")
	local big = math.min(W, D) >= 70
	local gold = level >= 5
	local upper = 2 + (if level >= 6 then 1 else 0) + (if big then 2 else 0)
	local bw = W - 6
	local bd = math.clamp(D * 0.62, 18, 50)
	local bz = -(D / 2 - 3 - bd / 2)
	local front = bz + bd / 2
	local ground = if home then STOREY else SHOP_FLOOR
	local h = ground + upper * STOREY
	local trim = trimOf(wall)
	local mat = if def.id == "townhouse" then Enum.Material.Brick else Enum.Material.SmoothPlastic
	part(model, Vector3.new(bw + 0.6, 1, bd + 0.6), CFrame.new(0, 0.5, bz), STONE, Enum.Material.Concrete)
	part(model, Vector3.new(bw, h, bd), CFrame.new(0, 1 + h / 2, bz), wall, mat)
	if home then
		-- Lobby: a door under a canopy, framed windows either side, the name on a plaque.
		local up = CFrame.new(0, 1, 0)
		for _, sx in { -1, 1 } do
			local wx = (bw / 2 + 4) / 2
			windowRow(model, up * CFrame.new(sx * wx, 0, front) * CFrame.Angles(0, math.pi, 0), bw / 2 - 5, 1, 0, STOREY, 6.5)
		end
		part(model, Vector3.new(5, 8, 0.4), CFrame.new(0, 1 + 4, front + 0.15), DOOR, Enum.Material.WoodPlanks)
		pane(model, Vector3.new(3.6, 5, 0.3), CFrame.new(0, 1 + 4.2, front + 0.4))
		part(model, Vector3.new(9, 0.6, 5), CFrame.new(0, 1 + 8.8, front + 2.5), accent, Enum.Material.SmoothPlastic)
		for _, sx in { -1, 1 } do
			part(model, Vector3.new(0.5, 8.5, 0.5), CFrame.new(sx * 4, 1 + 4.25, front + 4.6), LAMP, Enum.Material.Metal)
		end
		sign(model, Vector3.new(math.min(bw * 0.5, 22), 2.6, 0.4), CFrame.new(0, 1 + 8.8 + 1.8, front + 0.25), name, accent, Color3.new(1, 1, 1))
		for s = 0, upper - 1 do
			local y = 1 + ground + s * STOREY
			windowRow(model, CFrame.new(0, y, front) * CFrame.Angles(0, math.pi, 0), bw - 2, 1, 0, STOREY, 6.5)
			-- A balcony along the middle of the front.
			part(model, Vector3.new(bw * 0.6, 0.5, 3), CFrame.new(0, y + 0.25, front + 1.5), trim, Enum.Material.SmoothPlastic)
			part(model, Vector3.new(bw * 0.6, 1.8, 0.25), CFrame.new(0, y + 1.4, front + 2.9), LAMP, Enum.Material.Metal, { transparency = 0.1 })
		end
		local sides = CFrame.new(0, 1, 0)
		windowRow(model, sides * CFrame.new(-bw / 2, 0, bz) * CFrame.Angles(0, -math.pi / 2, 0), bd - 4, upper + 1, 0, STOREY, 8)
		windowRow(model, sides * CFrame.new(bw / 2, 0, bz) * CFrame.Angles(0, math.pi / 2, 0), bd - 4, upper + 1, 0, STOREY, 8)
		windowRow(model, sides * CFrame.new(0, 0, bz - bd / 2), bw - 2, upper + 1, 0, STOREY, 8, true)
		for s = 1, upper do
			part(model, Vector3.new(bw + 0.8, 0.6, bd + 0.8), CFrame.new(0, 1 + ground + s * STOREY - STOREY, bz), trim, Enum.Material.SmoothPlastic)
		end
	else
		-- Shop floor: glass bays between pillars and a glass double door in the middle.
		local bays = math.max(2, math.floor(bw / 9))
		local step = bw / bays
		for i = 0, bays - 1 do
			local x = -bw / 2 + step * (i + 0.5)
			pane(model, Vector3.new(step - 1.6, SHOP_FLOOR - 3.5, 0.3), CFrame.new(x, 1 + (SHOP_FLOOR - 3.5) / 2 + 0.6, front + 0.2))
		end
		for i = 0, bays do
			local x = -bw / 2 + step * i
			part(model, Vector3.new(1.2, SHOP_FLOOR, 0.8), CFrame.new(x, 1 + SHOP_FLOOR / 2, front + 0.3), trim, Enum.Material.SmoothPlastic)
		end
		part(model, Vector3.new(5, 7.5, 0.4), CFrame.new(0, 1 + 3.75, front + 0.45), darker(accent, 0.35), Enum.Material.SmoothPlastic, { reflect = 0.3 })
		-- Awning along the front, in the accent colour.
		part(model, Vector3.new(bw + 1, 3, 3.5), CFrame.new(0, 1 + SHOP_FLOOR - 2.2, front + 1.75) * CFrame.Angles(0, math.pi, 0), accent, Enum.Material.Fabric, { wedge = true })
		-- The name, big, over the shop floor.
		local sw = math.min(bw - 4, 46)
		sign(model, Vector3.new(sw, 4.6, 0.6), CFrame.new(0, 1 + SHOP_FLOOR + 2.8, front + 0.35), name, accent, Color3.new(1, 1, 1))
		-- Office floors: a glass band each, with mullions across the front.
		for s = 0, upper - 1 do
			local y = 1 + SHOP_FLOOR + s * STOREY
			if s > 0 then
				pane(model, Vector3.new(bw - 3, STOREY - 4, 0.3), CFrame.new(0, y + STOREY / 2, front + 0.15))
				local n = math.max(2, math.floor((bw - 3) / 7))
				for i = 1, n - 1 do
					part(model, Vector3.new(0.6, STOREY - 4, 0.6), CFrame.new(-(bw - 3) / 2 + i * (bw - 3) / n, y + STOREY / 2, front + 0.3), trim, Enum.Material.SmoothPlastic)
				end
			end
			-- Bands round the sides and back (the front's first office floor is behind the sign).
			for _, sx in { -1, 1 } do
				pane(model, Vector3.new(0.3, STOREY - 4, bd - 4), CFrame.new(sx * (bw / 2 + 0.15), y + STOREY / 2, bz))
			end
			pane(model, Vector3.new(bw - 3, STOREY - 4, 0.3), CFrame.new(0, y + STOREY / 2, bz - bd / 2 - 0.15))
			part(model, Vector3.new(bw + 0.8, 0.6, bd + 0.8), CFrame.new(0, y + STOREY, bz), trim, Enum.Material.SmoothPlastic)
		end
	end
	-- The top: a parapet (gold once levelled up), then a rooftop sign and plant for a shop, a roof
	-- garden for homes.
	local top = 1 + h
	part(model, Vector3.new(bw + 1, 1.6, bd + 1), CFrame.new(0, top + 0.8, bz), if gold then GOLD else trim, if gold then Enum.Material.Foil else Enum.Material.SmoothPlastic, { reflect = if gold then 0.15 else 0 })
	part(model, Vector3.new(bw - 1, 0.4, bd - 1), CFrame.new(0, top + 1.4, bz), darker(wall, 0.4), Enum.Material.Concrete)
	if home then
		for _, sx in { -1, 1 } do
			part(model, Vector3.new(bw * 0.3, 2, 3), CFrame.new(sx * bw * 0.22, top + 2.4, bz + bd * 0.2), HEDGE, Enum.Material.LeafyGrass)
		end
		part(model, Vector3.new(8, 3, 6), CFrame.new(0, top + 3, bz - bd * 0.2), trim, Enum.Material.SmoothPlastic)
	else
		part(model, Vector3.new(6, 3, 4), CFrame.new(-bw * 0.25, top + 3, bz - bd * 0.2), Color3.fromHex("#b0bec5"), Enum.Material.Metal)
		part(model, Vector3.new(4, 2.4, 4), CFrame.new(bw * 0.22, top + 2.6, bz - bd * 0.15), Color3.fromHex("#90a4ae"), Enum.Material.Metal)
		local rw = math.min(bw * 0.7, 40)
		sign(model, Vector3.new(rw, 6, 0.6), CFrame.new(0, top + 5.5, front - 3), name, accent, if gold then GOLD else Color3.new(1, 1, 1))
		part(model, Vector3.new(0.6, 3, 0.6), CFrame.new(-rw * 0.3, top + 2.5, front - 3.4), LAMP, Enum.Material.Metal)
		part(model, Vector3.new(0.6, 3, 0.6), CFrame.new(rw * 0.3, top + 2.5, front - 3.4), LAMP, Enum.Material.Metal)
	end
	forecourt(model, W, D, bw, front)
end

-- A merged tower (Sky Tower, Pizza Tower, Glass Tower…): still a tower, taller and grander than
-- one alone. A glass lobby with the name over the doors, then a shaft of glass floors in three
-- setbacks with corner fins, and a crown with a spire and a beacon. `single`: one tower's height,
-- so the merged one stands half as tall again.
local function tower(model: Model, def: any, level: number, W: number, D: number, name: string, home: boolean, single: number)
	local wall = Color3.fromHex(def.color or "#eceff1")
	local accent = Color3.fromHex(def.roof or "#455a64")
	local trim = trimOf(wall)
	local gold = level >= 8
	local bw = W - 6
	local bd = math.clamp(D * 0.66, 20, 60)
	local bz = -(D / 2 - 3 - bd / 2)
	local front = bz + bd / 2
	-- Lobby: glass bays between pillars, a canopy and the name.
	local lobby = SHOP_FLOOR + 2
	part(model, Vector3.new(bw + 0.6, 1, bd + 0.6), CFrame.new(0, 0.5, bz), STONE, Enum.Material.Granite)
	part(model, Vector3.new(bw, lobby, bd), CFrame.new(0, 1 + lobby / 2, bz), trim, Enum.Material.SmoothPlastic)
	local bays = math.max(3, math.floor(bw / 8))
	local step = bw / bays
	for i = 0, bays - 1 do
		local x = -bw / 2 + step * (i + 0.5)
		pane(model, Vector3.new(step - 1.4, lobby - 5, 0.3), CFrame.new(x, 1 + (lobby - 5) / 2 + 0.6, front + 0.2))
	end
	part(model, Vector3.new(bw * 0.5, 0.8, 6), CFrame.new(0, 1 + 9.5, front + 3), accent, Enum.Material.SmoothPlastic)
	sign(model, Vector3.new(math.min(bw - 4, 40), 3.4, 0.5), CFrame.new(0, 1 + lobby - 1.9, front + 0.3), name, accent, if gold then GOLD else Color3.new(1, 1, 1))
	-- The shaft: three setbacks, each a box of the building's colour wrapped in glass floor bands.
	local total = math.max(single * 1.5, lobby + STOREY * 8)
	local floors = math.max(6, math.floor((total - lobby - 12) / STOREY))
	local tiers = { { 0.86, 0.55 }, { 0.68, 0.3 }, { 0.5, 0.15 } }
	local y = 1 + lobby
	local tw, td = bw, bd
	local done = 0
	for t, tier in tiers do
		local n = if t == #tiers then floors - done else math.max(1, math.floor(floors * tier[2] + 0.5))
		if n <= 0 then
			break
		end
		-- Slender, even on a wide lot: no wider than about half its height.
		local cap = math.max(26, total * 0.45)
		tw, td = math.min(bw, cap) * tier[1], math.min(bd, cap) * tier[1]
		local h = n * STOREY
		part(model, Vector3.new(tw, h, td), CFrame.new(0, y + h / 2, bz), wall, Enum.Material.SmoothPlastic)
		for f = 0, n - 1 do
			local fy = y + f * STOREY + STOREY / 2 + 0.6
			-- One pane a side each floor, so at night some floors glow and some don't.
			pane(model, Vector3.new(tw - 2.4, STOREY - 3, 0.3), CFrame.new(0, fy, bz + td / 2 + 0.15))
			pane(model, Vector3.new(tw - 2.4, STOREY - 3, 0.3), CFrame.new(0, fy, bz - td / 2 - 0.15))
			pane(model, Vector3.new(0.3, STOREY - 3, td - 2.4), CFrame.new(tw / 2 + 0.15, fy, bz))
			pane(model, Vector3.new(0.3, STOREY - 3, td - 2.4), CFrame.new(-tw / 2 - 0.15, fy, bz))
		end
		-- Corner fins up the tier and a ledge on top.
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part(model, Vector3.new(1.4, h, 1.4), CFrame.new(sx * tw / 2, y + h / 2, bz + sz * td / 2), trim, Enum.Material.SmoothPlastic)
			end
		end
		part(model, Vector3.new(tw + 1.6, 1, td + 1.6), CFrame.new(0, y + h + 0.5, bz), if gold and t == #tiers then GOLD else trim, if gold and t == #tiers then Enum.Material.Foil else Enum.Material.SmoothPlastic)
		y += h + 1
		done += n
	end
	-- The crown: a lit band, a spire and a red beacon (gold once it's high level).
	part(model, Vector3.new(tw * 0.7, 3, td * 0.7), CFrame.new(0, y + 1.5, bz), BULB, Enum.Material.Neon)
	part(model, Vector3.new(tw * 0.75, 1, td * 0.75), CFrame.new(0, y + 3.5, bz), trim, Enum.Material.SmoothPlastic)
	local spire = math.clamp(total * 0.18, 10, 30)
	part(model, Vector3.new(spire, 1.2, 1.2), CFrame.new(0, y + 4 + spire / 2, bz) * CFrame.Angles(0, 0, math.pi / 2), if gold then GOLD else Color3.fromHex("#cfd8dc"), if gold then Enum.Material.Foil else Enum.Material.Metal, { shape = Enum.PartType.Cylinder })
	part(model, Vector3.new(1.6, 1.6, 1.6), CFrame.new(0, y + 4.5 + spire, bz), Color3.fromHex("#ff3b30"), Enum.Material.Neon, { shape = Enum.PartType.Ball })
	if not home then
		-- A shop's tower carries its name high up the front too.
		local first = 1 + lobby + STOREY
		local fw = math.min(bd, math.max(26, total * 0.45)) * tiers[1][1]
		sign(model, Vector3.new(math.min(bw, math.max(26, total * 0.45)) * tiers[1][1] - 4, 5, 0.6), CFrame.new(0, first + STOREY * 0.5, bz + fw / 2 + 0.5), name, accent, if gold then GOLD else Color3.new(1, 1, 1))
	end
	forecourt(model, W, D, bw, front)
end

-- Homes that stay houses when merged become a manor; these multi-home names become an apartment
-- block instead (data.ts levelName / growth.ts GROWTH).
local BLOCK_NAMES = { "Apartments", "Row Houses", "Fourplex", "Lofts", "Terrace", "Court", "Lane", "Residences", "Condos", "Townhouse", "Duplex" }

-- Which design a merged building gets: "tower" (its level is a tower: by name, or a model much
-- taller than its lot is wide), "manor", "apartments" or "store"; nil keeps the grown model.
-- `name`: its name at this level (data.levelName), `single`: one building's model height (studs).
function Grand.style(def: any, name: string, single: number): string?
	if KEEP[def.id] or not (def.kind == "house" or def.kind == "business" or def.kind == "parts") then
		return nil
	end
	local lot = math.max(def.w or 1, def.h or 1) * 20
	if string.find(name, "Tower") or string.find(name, "Supertall") or single >= lot * 2.2 then
		return "tower"
	end
	if def.kind ~= "house" then
		return if def.id == "haunted" then "manor" else "store"
	end
	for _, n in BLOCK_NAMES do
		if string.find(name, n) then
			return "apartments"
		end
	end
	return "manor"
end

-- Whether a merged block of this building can get a new design (not one of the KEEP ones).
function Grand.has(def: any): boolean
	return Grand.style(def, def.name, 0) ~= nil
end

-- One building's model height (studs), from its parts as Catalog.MODELS lists them.
function Grand.height(parts: { { any } }?): number
	local top = 0
	for _, p in parts or {} do
		top = math.max(top, (p[3] :: number) + (p[10] :: number) / 2)
	end
	return top
end

-- The new design of a merged block, `w` by `d` studs (w along its front), or nil to keep the
-- grown model. `name`: the building's name at this level; `single`: one building's model height.
function Grand.build(def: any, level: number, w: number, d: number, name: string?, single: number?): Model?
	local title = name or def.name
	local style = Grand.style(def, title, single or 0)
	if not style then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = `grand:{def.id}`
	if style == "tower" then
		tower(model, def, level, w, d, title, def.kind == "house", single or 60)
	elseif style == "manor" then
		manor(model, def, level, w, d)
		if def.id == "cabin" then
			-- A log lodge: wooden walls.
			local wall = lighter(Color3.fromHex(def.color), 0.05)
			for _, p in model:GetDescendants() do
				if p:IsA("BasePart") and p.Color == wall and p.Material == Enum.Material.SmoothPlastic then
					p.Material = Enum.Material.WoodPlanks
				end
			end
		end
	else
		flagship(model, def, level, w, d, title, style == "apartments")
	end
	model.WorldPivot = CFrame.new()
	return model
end

-- Where to put copies of a park's own model, at true size, to fill a merged block: `w` by `d`
-- studs, each copy `cw` by `cd`. Returns their middles.
function Grand.tiles(w: number, d: number, cw: number, cd: number): { Vector3 }
	local nx, nz = math.max(1, math.floor(w / cw + 0.01)), math.max(1, math.floor(d / cd + 0.01))
	local out = {}
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			table.insert(out, Vector3.new(-w / 2 + cw * (i + 0.5), 0, -d / 2 + cd * (j + 0.5)))
		end
	end
	return out
end

return Grand
