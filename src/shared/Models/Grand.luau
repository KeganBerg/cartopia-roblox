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
	-- The late game's landmarks (tools/townbuildings): a dome or a wave of a roof, not a shop front.
	grandhotel = true, aquarium = true, planetarium = true, symphony = true,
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
local BENCH = Color3.fromHex("#9a6b43")
local STEEL = Color3.fromHex("#b0bec5")
local GRILLE = Color3.fromHex("#4d5a61")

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
			else
				if p.Reflectance < 0.15 then
					p.Reflectance = 0.15
				end
				-- (client/WindowRooms puts a room behind it where the model has a wall there.)
				p:AddTag("SeeGlass")
			end
		end
	end
end

-- The library's upper windows behind its porch's gable come out: only their blue corners showed past it.
-- (`model` before it's turned and placed.)
function Grand.clearGable(model: Instance)
	local panes, gables = {}, {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			if p:HasTag("Window") then
				table.insert(panes, p)
			elseif p:IsA("MeshPart") and p.Size.X > 9 and p.Size.Y > 3 and p.Size.Y < 6 and p.Size.Z > 2 and p.Size.Z < 5 then
				table.insert(gables, p)
			end
		end
	end
	for _, p in panes do
		for _, g in gables do
			local a, b = p.CFrame.Position, g.CFrame.Position
			if math.abs(a.X - b.X) < g.Size.X / 2 and math.abs(a.Y - b.Y) < g.Size.Y / 2 and math.abs(a.Z - b.Z) < 4 then
				p:Destroy()
				break
			end
		end
	end
end

-- The lube shop's lamp over its bay: its bigger sizes put a window where it hangs, so it goes from those.
function Grand.clearLamp(model: Instance)
	local panes = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p:HasTag("Window") then
			table.insert(panes, p)
		end
	end
	for _, l in model:GetDescendants() do
		if l:IsA("Part") and l:HasTag("Lantern") and l.Shape == Enum.PartType.Block then
			for _, p in panes do
				local a, b = l.CFrame.Position, p.CFrame.Position
				if math.abs(a.X - b.X) < (l.Size.X + p.Size.X) / 2 - 0.1 and math.abs(a.Y - b.Y) < (l.Size.Y + p.Size.Y) / 2 - 0.1 and math.abs(a.Z - b.Z) < 1.5 then
					l:Destroy()
					break
				end
			end
		end
	end
end

-- The warm lamps on a building (over its doors, on its posts, its strings of bulbs): the web's glowing
-- material came across as a dull orange that never changed. They become pale glass that lights up at
-- dusk with the street lamps (client/WindowLights, "Lantern"); client/TownDetail builds the lantern
-- round the bigger ones.
local WARM_LAMPS = { Color3.fromHex("#7c5925"), BULB }
function Grand.lampModel(model: Instance)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Material == Enum.Material.Neon and p.Transparency < 0.5 and p:GetAttribute("Vehicle") == nil and not p:FindFirstChildWhichIsA("SurfaceGui") then
			local c = p.Color
			for _, w in WARM_LAMPS do
				if math.abs(c.R - w.R) + math.abs(c.G - w.G) + math.abs(c.B - w.B) < 0.04 then
					local s = p.Size
					local area = s.X * s.Y * s.Z / math.max(0.01, math.min(s.X, s.Y, s.Z))
					-- (A lit ceiling or a wide panel at a lamp's brightness would flare.)
					if p:IsA("MeshPart") and math.min(s.X, s.Y, s.Z) < 0.15 and math.max(s.X, s.Y, s.Z) < 1 then
						break -- (A traffic light's lens, a small dial.)
					end
					local hex = if area > 6 then "#a86a2a" else "#d9822c"
					p.Color = Color3.fromHex("#f0ede4"):Lerp(Color3.fromHex(hex), 0.3)
					p.Material = Enum.Material.SmoothPlastic
					p:SetAttribute("Night", hex)
					p:SetAttribute("Bulb", true) -- (client/Reflections leaves these out)
					p:AddTag("Lantern")
					break
				end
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
-- `plain`: glass only (the back). `wide`: how wide each pane is. `sills`: a stone sill under each.
-- `skip`: true for a window there's no room for (its storey from 0, how far along the face it is).
local function windowRow(parent: Instance, face: CFrame, width: number, storeys: number, y0: number, h: number, every: number, plain: boolean?, wide: number?, sills: boolean?, skip: ((storey: number, x: number) -> boolean)?)
	local n = math.max(1, math.floor(width / every))
	local step = width / n
	local w = wide or 3
	for s = 0, storeys - 1 do
		local y = y0 + s * h + h * 0.55
		for i = 0, n - 1 do
			local x = -width / 2 + step * (i + 0.5)
			if skip and skip(s, x) then
				continue
			end
			-- A pale frame with the glass standing just proud of it: two parts a window (one, plain,
			-- round the back).
			if not plain then
				part(parent, Vector3.new(w + 0.8, 5.8, 0.3), face * CFrame.new(x, y, -0.1), TRIM, Enum.Material.SmoothPlastic)
			end
			pane(parent, Vector3.new(w, 5, 0.3), face * CFrame.new(x, y, -0.2))
			if sills then
				part(parent, Vector3.new(w + 1.4, 0.45, 0.9), face * CFrame.new(x, y - 3, -0.3), STONE, Enum.Material.Concrete)
			end
		end
	end
end

-- The way out of a box's side walls (its -X and +X ones), for windowRow's `face`. (These two were
-- swapped once, which set the glass inside the wall: merged homes had blank white window frames
-- down both sides.)
local FACE_LEFT = CFrame.Angles(0, math.pi / 2, 0)
local FACE_RIGHT = CFrame.Angles(0, -math.pi / 2, 0)

-- A flat roof inside a parapet you can see over: four rims round a sunken floor. (One block with
-- the roof laid level with its top flickered between the two colours, over the whole roof.)
-- `cap`: the coping along its top (gold once levelled up). `top`: the top of the walls; returns the
-- height of the roof's floor.
local function parapetRoof(parent: Instance, cx: number, cz: number, top: number, w: number, d: number, rim: Color3, cap: Color3, capMat: Enum.Material, shine: number, floor: Color3): number
	local H, T = 2.2, 1
	local y = top + H / 2 - 0.4
	for _, sz in { -1, 1 } do
		part(parent, Vector3.new(w, H, T), CFrame.new(cx, y, cz + sz * (d - T) / 2), rim, Enum.Material.SmoothPlastic)
		part(parent, Vector3.new(w + 0.4, 0.6, T + 0.4), CFrame.new(cx, y + H / 2 + 0.3, cz + sz * (d - T) / 2), cap, capMat, { reflect = shine })
	end
	for _, sx in { -1, 1 } do
		part(parent, Vector3.new(T, H, d - T * 2), CFrame.new(cx + sx * (w - T) / 2, y, cz), rim, Enum.Material.SmoothPlastic)
		part(parent, Vector3.new(T + 0.4, 0.6, d - T * 2 - 0.4), CFrame.new(cx + sx * (w - T) / 2, y + H / 2 + 0.3, cz), cap, capMat, { reflect = shine })
	end
	part(parent, Vector3.new(w - T * 2, 1.2, d - T * 2), CFrame.new(cx, top + 0.4, cz), floor, Enum.Material.Concrete)
	return top + 1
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

-- A lamp post: a footed pole and a glowing lantern under a little cap.
local function lamp(parent: Instance, x: number, z: number)
	part(parent, Vector3.new(1.1, 0.9, 1.1), CFrame.new(x, 0.45, z), LAMP, Enum.Material.Metal)
	part(parent, Vector3.new(0.45, 7, 0.45), CFrame.new(x, 3.5, z), LAMP, Enum.Material.Metal)
	part(parent, Vector3.new(1.1, 1.3, 1.1), CFrame.new(x, 7.6, z), BULB, Enum.Material.Neon)
	part(parent, Vector3.new(1.6, 0.35, 1.6), CFrame.new(x, 8.4, z), LAMP, Enum.Material.Metal)
end

local function lighter(c: Color3, k: number): Color3
	return c:Lerp(Color3.new(1, 1, 1), k)
end

local function darker(c: Color3, k: number): Color3
	return c:Lerp(Color3.new(0, 0, 0), k)
end

-- How high a gable over a block `d` deep rises.
local function gableRise(d: number): number
	return math.min(d * 0.45, 9)
end

-- One block of a manor: walls, plinth, corner trim, floor bands, windows, roof. `skipFront`,
-- `skipLeft`, `skipRight`: windowRow's `skip` for those sides (a door, or the block next to it).
type Skip = (storey: number, x: number) -> boolean
local function wing(parent: Instance, cx: number, cz: number, w: number, d: number, storeys: number, wall: Color3, roof: Color3, gold: boolean, skipFront: Skip?, skipLeft: Skip?, skipRight: Skip?)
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
	windowRow(parent, up * CFrame.new(cx, 0, cz + d / 2) * CFrame.Angles(0, math.pi, 0), w - 2, storeys, 0, STOREY, 6.5, false, nil, false, skipFront)
	windowRow(parent, up * CFrame.new(cx - w / 2, 0, cz) * FACE_LEFT, d - 4, storeys, 0, STOREY, 8, false, nil, false, skipLeft)
	windowRow(parent, up * CFrame.new(cx + w / 2, 0, cz) * FACE_RIGHT, d - 4, storeys, 0, STOREY, 8, false, nil, false, skipRight)
	windowRow(parent, up * CFrame.new(cx, 0, cz - d / 2), w - 2, storeys, 0, STOREY, 8, true)
	gable(parent, cx, cz, 1.2 + h, w, d, gableRise(d), roof, gold)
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
	-- (No window behind the front door, nor where a wing or its roof stands against the wall.)
	local winged = ww >= 7
	local low = math.max(1, storeys - 1)
	local function behindWing(s: number, x: number): boolean
		return winged and (s < low or gableRise(bd - 3) * (1 - math.max(0, math.abs(x) - 4) / ((bd - 3) / 2 + 1)) > 2)
	end
	wing(model, 0, bz, mw, bd, storeys, wall, roof, gold, function(s: number, x: number): boolean
		return s == 0 and math.abs(x) < 4.6
	end, behindWing, behindWing)
	-- Wings, a storey lower and set back a little.
	if winged then
		local function never(): boolean
			return true
		end
		for _, sx in { -1, 1 } do
			wing(model, sx * (mw / 2 + ww / 2), bz - 1.5, ww, bd - 3, low, wall, roof, false, nil, if sx == 1 then never else nil, if sx == -1 then never else nil)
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
	-- A narrow porch has only its two outer columns: four would stand in front of the door.
	local thick = if pw < 16 then 1.4 else 1.6
	for i = 0, 3, if pw < 16 then 3 else 1 do
		local x = -pw / 2 + 1 + i * (pw - 2) / 3
		part(model, Vector3.new(ph - 1.2, thick, thick), CFrame.new(x, 1.2 + (ph - 1.2) / 2, pz) * CFrame.Angles(0, 0, math.pi / 2), TRIM, Enum.Material.Marble, { shape = Enum.PartType.Cylinder })
	end
	part(model, Vector3.new(pw + 1, 1.4, 6), CFrame.new(0, ph + 0.7, front + 2.5), TRIM, Enum.Material.SmoothPlastic)
	part(model, Vector3.new(pw + 1, 4, 3.25), CFrame.new(0, ph + 3.4, front + 3.9) * CFrame.Angles(0, math.pi, 0), roof, Enum.Material.RoofShingles, { wedge = true })
	part(model, Vector3.new(pw + 1, 4, 3.25), CFrame.new(0, ph + 3.4, front + 0.65), roof, Enum.Material.RoofShingles, { wedge = true })
	if gold then
		part(model, Vector3.new(0.4, 2, 2), CFrame.new(0, ph + 2.6, front + 5.4) * CFrame.Angles(0, math.pi / 2, 0), GOLD, Enum.Material.Foil, { shape = Enum.PartType.Cylinder, reflect = 0.2 })
	end
	part(model, Vector3.new(pw + 2, 1.2, 7), CFrame.new(0, 0.6, front + 3.5), STONE, Enum.Material.Marble)
	part(model, Vector3.new(pw - 2, 0.6, 2), CFrame.new(0, 0.3, front + 8), STONE, Enum.Material.Marble)
	part(model, Vector3.new(5, 8, 0.7), CFrame.new(0, 1.2 + 4, front + 0.25), DOOR, Enum.Material.WoodPlanks)
	part(model, Vector3.new(5.8, 8.6, 0.2), CFrame.new(0, 1.2 + 4.2, front + 0.05), TRIM, Enum.Material.SmoothPlastic)
	pane(model, Vector3.new(4, 1.6, 0.3), CFrame.new(0, 1.2 + 9, front + 0.2))
	part(model, Vector3.new(0.5, 0.5, 0.5), CFrame.new(1.6, 1.2 + 3.8, front + 0.7), GOLD, Enum.Material.Foil, { shape = Enum.PartType.Ball })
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
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.12, 0)
	pad.PaddingLeft = UDim.new(0.05, 0)
	pad.PaddingRight = UDim.new(0.05, 0)
	pad.Parent = label
	local SignText = require(script.Parent.Parent:WaitForChild("SignText")) :: any
	SignText.mark(label, "LuckiestGuy")
	label.Parent = gui
	gui.Parent = board
end

-- A planter box: a stone tub with a rim, a round shrub and a ring of flowers in the accent colour.
local function planter(parent: Instance, x: number, z: number, flowers: Color3)
	part(parent, Vector3.new(3.6, 1.6, 3.6), CFrame.new(x, 0.8, z), STONE, Enum.Material.Concrete)
	part(parent, Vector3.new(4.2, 0.5, 4.2), CFrame.new(x, 1.75, z), TRIM, Enum.Material.Concrete)
	part(parent, Vector3.new(0.6, 3.2, 3.2), CFrame.new(x, 2.2, z) * CFrame.Angles(0, 0, math.pi / 2), flowers, Enum.Material.LeafyGrass, { shape = Enum.PartType.Cylinder })
	part(parent, Vector3.new(3, 3, 3), CFrame.new(x, 3.5, z), HEDGE, Enum.Material.LeafyGrass, { shape = Enum.PartType.Ball })
end

-- A street bench, its back to the building.
local function bench(parent: Instance, x: number, z: number)
	part(parent, Vector3.new(5, 0.35, 1.5), CFrame.new(x, 1.6, z), BENCH, Enum.Material.WoodPlanks)
	part(parent, Vector3.new(5, 1.2, 0.3), CFrame.new(x, 2.6, z - 0.75), BENCH, Enum.Material.WoodPlanks)
	for _, sx in { -1, 1 } do
		part(parent, Vector3.new(0.4, 1.5, 1.3), CFrame.new(x + sx * 1.9, 0.75, z), LAMP, Enum.Material.Metal)
	end
end

-- Out front of a store or apartment block: a paved forecourt with planters, lamps and benches.
-- (Lot paving's top is 0.2: the forecourt stops short of the lot's edge, or their sides flicker.)
local function forecourt(model: Model, D: number, bw: number, front: number, accent: Color3)
	local fz = (front + D / 2) / 2
	local fd = D / 2 - front - 1.6
	if fd > 1 then
		part(model, Vector3.new(bw, 0.3, fd), CFrame.new(0, 0.15, front + fd / 2 + 0.5), PATH, Enum.Material.Pavement)
	end
	local flowers = if (accent.R + accent.G + accent.B) / 3 < 0.35 then Color3.fromHex("#e8505b") else accent
	for _, sx in { -1, 1 } do
		planter(model, sx * (bw / 2 - 3), fz + 0.6, flowers)
		lamp(model, sx * (bw / 4), fz + 1)
		if bw >= 60 then
			bench(model, sx * (bw * 3 / 8), fz + 0.6)
		end
	end
end

local function trimOf(wall: Color3): Color3
	return if (wall.R + wall.G + wall.B) / 3 > 0.75 then darker(wall, 0.25) else lighter(wall, 0.55)
end

-- Rooftop plant: an air-conditioning unit with its fan and a grille.
local function airUnit(parent: Instance, x: number, y: number, z: number, w: number)
	part(parent, Vector3.new(w, 2.8, 4), CFrame.new(x, y + 1.7, z), STEEL, Enum.Material.Metal)
	part(parent, Vector3.new(w + 0.4, 0.6, 4.4), CFrame.new(x, y + 0.3, z), LAMP, Enum.Material.Metal)
	part(parent, Vector3.new(w - 1, 1.7, 0.2), CFrame.new(x, y + 1.7, z + 2.02), GRILLE, Enum.Material.DiamondPlate)
	for i = 0, math.max(1, math.floor(w / 4)) - 1 do
		local n = math.max(1, math.floor(w / 4))
		local fx = x - w / 2 + w / n * (i + 0.5)
		part(parent, Vector3.new(0.5, 2.9, 2.9), CFrame.new(fx, y + 3.3, z) * CFrame.Angles(0, 0, math.pi / 2), GRILLE, Enum.Material.Metal, { shape = Enum.PartType.Cylinder })
		part(parent, Vector3.new(0.6, 0.9, 0.9), CFrame.new(fx, y + 3.4, z) * CFrame.Angles(0, 0, math.pi / 2), STEEL, Enum.Material.Metal, { shape = Enum.PartType.Cylinder })
	end
end

-- The stairs' little house on the roof: walls, a cap and a door out onto it (facing +Z).
local function stairHut(parent: Instance, x: number, y: number, z: number, wall: Color3, trim: Color3, mat: Enum.Material)
	part(parent, Vector3.new(8, 7, 6), CFrame.new(x, y + 3.5, z), wall, mat)
	part(parent, Vector3.new(9, 0.7, 7), CFrame.new(x, y + 7.35, z), trim, Enum.Material.SmoothPlastic)
	part(parent, Vector3.new(3.8, 6, 0.3), CFrame.new(x, y + 3, z + 3.05), TRIM, Enum.Material.SmoothPlastic)
	part(parent, Vector3.new(3, 5.6, 0.3), CFrame.new(x, y + 2.8, z + 3.2), DOOR, Enum.Material.WoodPlanks)
end

-- An old-town water tank: a wooden barrel on four legs, hooped, with a cone of a lid.
local function waterTank(parent: Instance, x: number, y: number, z: number)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(parent, Vector3.new(0.5, 4, 0.5), CFrame.new(x + sx * 1.7, y + 2, z + sz * 1.7), LAMP, Enum.Material.Metal)
		end
	end
	part(parent, Vector3.new(5, 0.5, 5), CFrame.new(x, y + 4.2, z), LAMP, Enum.Material.Metal)
	part(parent, Vector3.new(6, 5.4, 5.4), CFrame.new(x, y + 7.4, z) * CFrame.Angles(0, 0, math.pi / 2), BENCH, Enum.Material.WoodPlanks, { shape = Enum.PartType.Cylinder })
	for _, k in { 5.6, 9 } do
		part(parent, Vector3.new(0.35, 5.7, 5.7), CFrame.new(x, y + k, z) * CFrame.Angles(0, 0, math.pi / 2), LAMP, Enum.Material.Metal, { shape = Enum.PartType.Cylinder })
	end
	for i, r in { 6.2, 4.4, 2.4 } do
		part(parent, Vector3.new(0.6, r, r), CFrame.new(x, y + 10.1 + i * 0.6, z) * CFrame.Angles(0, 0, math.pi / 2), DOOR, Enum.Material.Metal, { shape = Enum.PartType.Cylinder })
	end
end

-- Old main-street trades: brick upstairs with a row of framed windows under little awnings and a
-- water tank on the roof. The rest are modern: ribbons of glass between floor bands, a skylight.
local RETRO: { [string]: boolean } = {
	pizza = true, donut = true, burger = true, icecream = true, diner = true, coffee = true, tacos = true,
	arcade = true, bowling = true, laundry = true, vet = true, postoffice = true, library = true,
	firehouse = true, police = true, bodyshop = true, engines = true, muffler = true,
}

-- Public offices: a plain flat canopy over the front rather than a shop's striped awning.
local CIVIC: { [string]: boolean } = { offices = true, hq = true, hospital = true, police = true, postoffice = true, library = true }

-- A merged shop: a flagship store. A glass shop floor with a striped awning and a big name sign,
-- floors above (RETRO), a parapet, rooftop plant and planters out front. `home`: an apartment
-- block instead (Apartments, Row Houses, Lofts…): a lobby door under a canopy, framed windows,
-- balconies, a roof garden, and only a small name plaque.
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
	-- The signs: the accent colour, or a deep shade of the walls where that's too pale for white letters.
	local board = if (accent.R + accent.G + accent.B) / 3 > 0.72 then darker(wall, 0.4) else accent
	local retro = home or RETRO[def.id] == true
	local mat = if home and def.id ~= "townhouse" then Enum.Material.SmoothPlastic elseif retro then Enum.Material.Brick else Enum.Material.SmoothPlastic
	local rimColor, rimMat, shine = if gold then GOLD else trim, if gold then Enum.Material.Foil else Enum.Material.SmoothPlastic, if gold then 0.15 else 0
	-- Upstairs windows: bigger and further apart along a big block's long sides.
	local every, wide = if bw >= 70 then 10 else 7.5, if bw >= 70 then 5 else 3.6
	part(model, Vector3.new(bw + 1, 1, bd + 1), CFrame.new(0, 0.5, bz), STONE, Enum.Material.Concrete)
	part(model, Vector3.new(bw, h, bd), CFrame.new(0, 1 + h / 2, bz), wall, mat)
	-- Corner piers up all four corners.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(model, Vector3.new(1.8, h - 0.2, 1.8), CFrame.new(sx * (bw / 2 - 0.6), 1 + h / 2, bz + sz * (bd / 2 - 0.6)), trim, Enum.Material.SmoothPlastic)
		end
	end
	-- A band round the building at each floor, the lowest one deeper.
	for s = 0, upper - 1 do
		local k = if s == 0 then 1.4 else 1
		part(model, Vector3.new(bw + k, 0.6, bd + k), CFrame.new(0, 1 + ground + s * STOREY, bz), trim, Enum.Material.SmoothPlastic)
	end
	local function sides(y: number, storeys: number)
		windowRow(model, CFrame.new(-bw / 2, y, bz) * FACE_LEFT, bd - 4, storeys, 0, STOREY, 8, false, wide)
		windowRow(model, CFrame.new(bw / 2, y, bz) * FACE_RIGHT, bd - 4, storeys, 0, STOREY, 8, false, wide)
		windowRow(model, CFrame.new(0, y, bz - bd / 2), bw - 4, storeys, 0, STOREY, every, true, wide)
	end
	if home then
		-- Lobby: a glass door in a stone surround under a canopy, framed windows either side.
		for _, sx in { -1, 1 } do
			local wx = (bw / 2 + 5) / 2
			windowRow(model, CFrame.new(sx * wx, 1, front) * CFrame.Angles(0, math.pi, 0), bw / 2 - 6, 1, 0, STOREY, every, false, wide, true)
		end
		part(model, Vector3.new(8.4, 8.8, 0.5), CFrame.new(0, 1 + 4.4, front + 0.15), STONE, Enum.Material.Concrete)
		part(model, Vector3.new(6.6, 7.8, 0.5), CFrame.new(0, 1 + 3.9, front + 0.3), DOOR, Enum.Material.WoodPlanks)
		for _, sx in { -1, 1 } do
			pane(model, Vector3.new(2.5, 6.4, 0.3), CFrame.new(sx * 1.6, 1 + 4, front + 0.5))
			part(model, Vector3.new(0.2, 1.8, 0.3), CFrame.new(sx * 0.25, 1 + 3.8, front + 0.75), GOLD, Enum.Material.Metal)
			part(model, Vector3.new(0.5, 8.7, 0.5), CFrame.new(sx * 4.2, 4.35, front + 4.4), LAMP, Enum.Material.Metal)
			-- A lantern on the wall either side.
			part(model, Vector3.new(0.8, 1.4, 0.8), CFrame.new(sx * 4.9, 1 + 6.4, front + 0.6), BULB, Enum.Material.Neon)
		end
		part(model, Vector3.new(10, 0.7, 5.2), CFrame.new(0, 9.1, front + 2.6), accent, Enum.Material.SmoothPlastic)
		part(model, Vector3.new(9, 0.6, 5.4), CFrame.new(0, 0.7, front + 3), STONE, Enum.Material.Marble)
		-- The name stands on the canopy's front edge.
		sign(model, Vector3.new(math.min(bw * 0.5, 22), 2.6, 0.4), CFrame.new(0, 10.8, front + 4.8), name, board, Color3.new(1, 1, 1))
		for _, sx in { -1, 1 } do
			part(model, Vector3.new(0.35, 2.4, 4), CFrame.new(sx * 4, 10.6, front + 2.6), LAMP, Enum.Material.Metal)
		end
		windowRow(model, CFrame.new(0, 1 + ground, front) * CFrame.Angles(0, math.pi, 0), bw - 4, upper, 0, STOREY, every, false, wide, true)
		-- Balconies: one on every other window, their own slab, glass front and rail each.
		local n = math.max(1, math.floor((bw - 4) / every))
		local step = (bw - 4) / n
		local cells = step + (if n >= 4 then 0.4 else -0.6)
		for s = 0, upper - 1 do
			local y = 1 + ground + s * STOREY
			for i = 0, n - 1 do
				local x = -(bw - 4) / 2 + step * (i + 0.5)
				-- The same from both ends, and none over the name on the first floor.
				if math.min(i, n - 1 - i) % 2 == 1 or (n < 4 and i ~= (n - 1) / 2) or (s == 0 and math.abs(x) < 13) then
					continue
				end
				part(model, Vector3.new(cells, 0.7, 3.4), CFrame.new(x, y + 0.65, front + 1.7), trim, Enum.Material.SmoothPlastic)
				part(model, Vector3.new(cells - 0.9, 2.2, 0.2), CFrame.new(x, y + 2.1, front + 3.2), GLASS, Enum.Material.SmoothPlastic, { transparency = 0.45, reflect = 0.15 })
				part(model, Vector3.new(cells, 0.35, 0.5), CFrame.new(x, y + 3.3, front + 3.2), LAMP, Enum.Material.Metal, { name = "BalconyRail" })
				for _, sx in { -1, 1 } do
					part(model, Vector3.new(0.3, 2.8, 3.2), CFrame.new(x + sx * (cells / 2 - 0.25), y + 2.1, front + 1.7), LAMP, Enum.Material.Metal, { transparency = 0.45 })
				end
				if (i + s) % 2 == 0 then
					part(model, Vector3.new(2, 1.5, 1.2), CFrame.new(x + cells / 2 - 1.8, y + 1.75, front + 2.3), HEDGE, Enum.Material.LeafyGrass)
				end
			end
		end
		sides(1, upper + 1)
	else
		-- Shop floor: glass bays on a dark riser between pillars, and a glass double door.
		local bays = math.max(3, math.floor(bw / 9))
		bays += (bays + 1) % 2 -- (an odd number, so the door has the middle one)
		local step = bw / bays
		part(model, Vector3.new(bw - 1, 1.6, 0.7), CFrame.new(0, 1.8, front + 0.2), darker(accent, 0.25), Enum.Material.SmoothPlastic)
		for i = 0, bays - 1 do
			if i ~= (bays - 1) / 2 then
				pane(model, Vector3.new(step - 1.6, SHOP_FLOOR - 5.4, 0.3), CFrame.new(-bw / 2 + step * (i + 0.5), 1 + 1.6 + (SHOP_FLOOR - 5.4) / 2, front + 0.2))
			end
		end
		for i = 0, bays do
			local x = -bw / 2 + step * i
			-- (Under a flat canopy they stop inside it, or their tops poke out over it.)
			local tall = if CIVIC[def.id] then SHOP_FLOOR - 2.5 else SHOP_FLOOR - 0.2
			part(model, Vector3.new(1.2, tall, 1), CFrame.new(x, 1 + tall / 2, front + 0.3), trim, Enum.Material.SmoothPlastic)
		end
		part(model, Vector3.new(step - 1, 8.6, 0.6), CFrame.new(0, 1 + 4.3, front + 0.35), TRIM, Enum.Material.SmoothPlastic)
		local leaf = math.min(3, (step - 2.4) / 2)
		for _, sx in { -1, 1 } do
			pane(model, Vector3.new(leaf, 7.6, 0.3), CFrame.new(sx * (leaf / 2 + 0.15), 1 + 3.9, front + 0.65))
			part(model, Vector3.new(0.25, 2.2, 0.35), CFrame.new(sx * 0.55, 1 + 3.8, front + 0.95), GOLD, Enum.Material.Metal)
		end
		part(model, Vector3.new(step - 1, 0.5, 3), CFrame.new(0, 0.55, front + 1.6), STONE, Enum.Material.Marble)
		if CIVIC[def.id] then
			part(model, Vector3.new(bw + 1, 0.9, 4), CFrame.new(0, 1 + SHOP_FLOOR - 2.6, front + 2.4), board, Enum.Material.SmoothPlastic)
			part(model, Vector3.new(bw + 1.4, 0.35, 4.3), CFrame.new(0, 1 + SHOP_FLOOR - 1.98, front + 2.45), trim, Enum.Material.SmoothPlastic)
		else
			-- A striped awning along the front, a stripe a bay or so, with a hanging edge.
			local stripes = math.clamp(math.floor(bw / 4.5), 5, 21)
			stripes += (stripes + 1) % 2
			local pale = if (accent.R + accent.G + accent.B) / 3 > 0.8 then lighter(wall, 0.15) else TRIM
			local sw = (bw + 1) / stripes
			for i = 0, stripes - 1 do
				local x = -(bw + 1) / 2 + sw * (i + 0.5)
				local c = if i % 2 == 0 then accent else pale
				part(model, Vector3.new(sw, 2.6, 4), CFrame.new(x, 1 + SHOP_FLOOR - 2, front + 2.7) * CFrame.Angles(0, math.pi, 0), c, Enum.Material.Fabric, { wedge = true })
				part(model, Vector3.new(sw, 0.9, 0.25), CFrame.new(x, 1 + SHOP_FLOOR - 3.6, front + 4.6), c, Enum.Material.Fabric)
			end
		end
		-- The name, big, over the shop floor on a framed board under three lamps.
		local nw = math.min(bw - 4, 46)
		part(model, Vector3.new(nw + 1, 5.6, 0.6), CFrame.new(0, 1 + SHOP_FLOOR + 3.8, front + 0.3), rimColor, rimMat, { reflect = shine })
		sign(model, Vector3.new(nw, 4.6, 0.6), CFrame.new(0, 1 + SHOP_FLOOR + 3.8, front + 0.6), name, board, Color3.new(1, 1, 1))
		for i = -1, 1 do
			part(model, Vector3.new(0.3, 0.3, 2), CFrame.new(i * nw * 0.32, 1 + SHOP_FLOOR + 7.3, front + 1), LAMP, Enum.Material.Metal)
			part(model, Vector3.new(1.4, 0.7, 0.8), CFrame.new(i * nw * 0.32, 1 + SHOP_FLOOR + 7, front + 2), BULB, Enum.Material.Neon)
		end
		-- Either side of it, where there's wall to spare.
		local spare = (bw - nw) / 2 - 3
		if spare >= 7 then
			for _, sx in { -1, 1 } do
				windowRow(model, CFrame.new(sx * (nw / 2 + 0.5 + spare / 2 + 0.6), 1 + ground, front) * CFrame.Angles(0, math.pi, 0), spare, 1, 0, STOREY, every, false, wide, true)
			end
		end
		-- Shop windows round the sides, and the staff door at the back.
		for _, sx in { -1, 1 } do
			part(model, Vector3.new(0.5, 7.4, bd - 7), CFrame.new(sx * (bw / 2 + 0.05), 1 + 6, bz), trim, Enum.Material.SmoothPlastic)
			pane(model, Vector3.new(0.5, 6.4, bd - 8), CFrame.new(sx * (bw / 2 + 0.2), 1 + 6, bz))
		end
		part(model, Vector3.new(4.6, 8, 0.4), CFrame.new(bw * 0.3, 1 + 4, bz - bd / 2 - 0.1), trim, Enum.Material.SmoothPlastic)
		part(model, Vector3.new(3.8, 7.4, 0.4), CFrame.new(bw * 0.3, 1 + 3.7, bz - bd / 2 - 0.25), DOOR, Enum.Material.Metal)
		if retro then
			if upper > 1 then
				windowRow(model, CFrame.new(0, 1 + ground + STOREY, front) * CFrame.Angles(0, math.pi, 0), bw - 4, upper - 1, 0, STOREY, every, false, wide, true)
				-- Little awnings over the first row, in the shop's colour.
				local n = math.max(1, math.floor((bw - 4) / every))
				for i = 0, n - 1 do
					local x = -(bw - 4) / 2 + (bw - 4) / n * (i + 0.5)
					part(model, Vector3.new(wide + 1.2, 1.4, 1.8), CFrame.new(x, 1 + ground + STOREY + 8.6, front + 1) * CFrame.Angles(0, math.pi, 0), accent, Enum.Material.Fabric, { wedge = true })
				end
			end
			sides(1 + ground, upper)
		else
			-- Office floors: a glass ribbon each, with mullions along it.
			for s = 0, upper - 1 do
				local y = 1 + SHOP_FLOOR + s * STOREY
				if s > 0 then
					pane(model, Vector3.new(bw - 4, STOREY - 3.6, 0.3), CFrame.new(0, y + STOREY / 2, front + 0.15))
					local n = math.max(2, math.floor((bw - 4) / 7))
					for i = 1, n - 1 do
						part(model, Vector3.new(0.5, STOREY - 3.4, 0.6), CFrame.new(-(bw - 4) / 2 + i * (bw - 4) / n, y + STOREY / 2, front + 0.3), trim, Enum.Material.SmoothPlastic)
					end
				end
				local n = math.max(2, math.floor((bd - 4) / 7))
				for _, sx in { -1, 1 } do
					pane(model, Vector3.new(0.3, STOREY - 3.6, bd - 4), CFrame.new(sx * (bw / 2 + 0.15), y + STOREY / 2, bz))
					for i = 1, n - 1 do
						part(model, Vector3.new(0.6, STOREY - 3.4, 0.5), CFrame.new(sx * (bw / 2 + 0.3), y + STOREY / 2, bz - (bd - 4) / 2 + i * (bd - 4) / n), trim, Enum.Material.SmoothPlastic)
					end
				end
				pane(model, Vector3.new(bw - 4, STOREY - 3.6, 0.3), CFrame.new(0, y + STOREY / 2, bz - bd / 2 - 0.15))
			end
		end
	end
	-- The top: a cornice and a parapet (gold once levelled up) round a sunken roof.
	local top = 1 + h
	part(model, Vector3.new(bw + 1, 0.8, bd + 1), CFrame.new(0, top - 0.8, bz), trim, Enum.Material.SmoothPlastic)
	local roof = parapetRoof(model, 0, bz, top, bw + 1.6, bd + 1.6, trim, rimColor, rimMat, shine, darker(wall, if retro then 0.55 else 0.45))
	local back = bz - bd / 2 + 6
	if home then
		-- A roof garden: decking, clipped hedges, parasol tables, and the stairs up to it.
		local deck = math.min(bw * 0.6, 60)
		part(model, Vector3.new(deck, 0.4, bd * 0.4), CFrame.new(0, roof + 0.2, bz + bd * 0.2), BENCH, Enum.Material.WoodPlanks)
		for _, sx in { -1, 1 } do
			local px = sx * (deck / 2 + math.min(2.4, (bw - deck) / 4))
			part(model, Vector3.new(2.4, 1.4, bd * 0.4), CFrame.new(px, roof + 0.7, bz + bd * 0.2), STONE, Enum.Material.Concrete)
			part(model, Vector3.new(1.9, 1.6, bd * 0.4 - 0.6), CFrame.new(px, roof + 2.1, bz + bd * 0.2), HEDGE, Enum.Material.LeafyGrass)
		end
		local tables = if big then 4 else 2
		for i = 0, tables - 1 do
			local x, z = -deck / 2 + deck / tables * (i + 0.5), bz + bd * 0.2
			part(model, Vector3.new(0.3, 7, 0.3), CFrame.new(x, roof + 3.5, z), TRIM, Enum.Material.Metal)
			part(model, Vector3.new(0.3, 3.4, 3.4), CFrame.new(x, roof + 2.6, z) * CFrame.Angles(0, 0, math.pi / 2), TRIM, Enum.Material.SmoothPlastic, { shape = Enum.PartType.Cylinder })
			part(model, Vector3.new(0.5, 6.4, 6.4), CFrame.new(x, roof + 6.6, z) * CFrame.Angles(0, 0, math.pi / 2), if i % 2 == 0 then accent else TRIM, Enum.Material.Fabric, { shape = Enum.PartType.Cylinder })
			part(model, Vector3.new(0.6, 3.4, 3.4), CFrame.new(x, roof + 7, z) * CFrame.Angles(0, 0, math.pi / 2), if i % 2 == 0 then accent else TRIM, Enum.Material.Fabric, { shape = Enum.PartType.Cylinder })
		end
		stairHut(model, -bw * 0.22, roof, back, wall, trim, mat)
		airUnit(model, bw * 0.24, roof, back - 0.5, if big then 9 else 5)
	else
		airUnit(model, -bw * 0.3, roof, back, if big then 9 else 5)
		if big then
			airUnit(model, bw * 0.08, roof, back, 9)
			stairHut(model, -bw * 0.12, roof, back, wall, trim, mat)
		end
		if retro then
			waterTank(model, bw * 0.3, roof, back)
		else
			-- A skylight: a glass ridge over the shop's stairwell.
			part(model, Vector3.new(bw * 0.2, 1.2, 6), CFrame.new(bw * 0.28, roof + 0.6, back), TRIM, Enum.Material.SmoothPlastic)
			for _, turn in { 0, math.pi } do
				local w = part(model, Vector3.new(bw * 0.2 - 0.6, 1.8, 2.7), CFrame.new(bw * 0.28, roof + 2.1, back + (if turn == 0 then -1.35 else 1.35)) * CFrame.Angles(0, turn, 0), GLASS, Enum.Material.SmoothPlastic, { wedge = true, name = "Window" })
				Grand.glaze(w)
			end
		end
		-- The rooftop sign, framed, on two braced posts just behind the parapet.
		local rw, z = math.min(bw * 0.7, 40), front - 2
		part(model, Vector3.new(rw + 1, 7, 0.4), CFrame.new(0, roof + 5.6, z - 0.2), rimColor, rimMat, { reflect = shine })
		part(model, Vector3.new(rw + 0.4, 6.4, 0.3), CFrame.new(0, roof + 5.6, z - 0.4), LAMP, Enum.Material.Metal)
		sign(model, Vector3.new(rw, 6, 0.6), CFrame.new(0, roof + 5.6, z), name, board, if gold and (board.R + board.G + board.B) / 3 < 0.5 then GOLD else Color3.new(1, 1, 1))
		for _, sx in { -1, 1 } do
			part(model, Vector3.new(0.7, 8.4, 0.7), CFrame.new(sx * rw * 0.36, roof + 4.2, z - 0.7), LAMP, Enum.Material.Metal)
			part(model, Vector3.new(0.4, 8, 0.4), CFrame.new(sx * rw * 0.36, roof + 3.4, z - 3) * CFrame.Angles(math.rad(33), 0, 0), LAMP, Enum.Material.Metal)
		end
	end
	forecourt(model, D, bw, front, accent)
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
	-- A tower keeps the game's own tower model, grown to the block (the Sky Tower, Pizza Tower...
	-- exactly as designed; Kegan 2026-12-11: "it needs to be exact"). Tall buildings read right
	-- grown; it's the low ones whose doors and fences dwarfed the townspeople.
	if not style or style == "tower" then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = `grand:{def.id}`
	if style == "manor" then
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
