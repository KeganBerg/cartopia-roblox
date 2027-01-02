--!strict
-- Little 3D pictures for the homes menus, in ViewportFrames: a tier's flat furnished and cut open
-- like a doll's house (Panels/Homes' cards), and one piece of furniture (client/HomeFurnish's
-- cards), drawn from the same pieces as the real thing (shared/HomeRooms, shared/HomeFurniture).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Homes = require(Shared:WaitForChild("Homes")) :: any
local HomeRooms = require(Shared:WaitForChild("HomeRooms")) :: any
local HomeFurniture = require(Shared:WaitForChild("HomeFurniture")) :: any
local HomeShowCar = require(script.Parent:WaitForChild("HomeShowCar")) :: any

local HomePics = {}

local function makePart(): any
	return (require(script.Parent:WaitForChild("Interiors")) :: any).make
end

local function viewport(parent: GuiObject, back: string): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Picture"
	vp.BackgroundColor3 = Color3.fromHex(back)
	vp.BackgroundTransparency = 0
	vp.BorderSizePixel = 0
	vp.Size = UDim2.fromScale(1, 1)
	vp.Ambient = Color3.fromHex("#b8b8c8")
	vp.LightColor = Color3.fromHex("#fff2dc")
	vp.LightDirection = Vector3.new(-0.6, -1, -0.4)
	vp.Parent = parent
	return vp
end

local function put(vp: ViewportFrame, list: { any }, eye: Vector3, look: Vector3, fov: number?)
	local make = makePart()
	local m = Instance.new("Model")
	for _, piece in list do
		if piece.n == "FlatCeiling" or piece.n == "Ceiling" then
			continue
		end
		make(piece, CFrame.identity).Parent = m
	end
	HomeShowCar.dress(m)
	m.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = fov or 40
	cam.CFrame = CFrame.lookAt(eye, look)
	cam.Parent = vp
	vp.CurrentCamera = cam
end

-- ---- Each tier's card picture ------------------------------------------------------------------
-- Every home gets its own little room set (Kegan, 2026-12-18: "Same cards?"): its own sky, floor,
-- walls and light, and the pieces only that home unlocks (shared/Homes Item.home) set out round
-- its signature feature: the cafe's coffee bar, the warehouse's brick and steel, the neon
-- studio's arcade at night, the duplex's stairs up to its bed, the townhouse's three floors, the
-- penthouse's hot tub at sunset, the villa's indoor pool, the Crown Suite's car lift and helipad.
-- Rooms are drawn x across, z in from the glass (0) to the back wall (d); the camera stands out
-- past the glass, above and to the right.

type Scene = {
	w: number,
	d: number,
	sky: string, -- the picture's background
	ambient: string,
	light: string,
	floor: { string }, -- colour, material
	wall: { string },
	back: { string }?, -- a feature back wall
	deck: number?, -- balcony / terrace depth past the glass
	deckColour: string?,
	items: { { any } }, -- { id, x, z, r, paint index? }
	extra: ((k: any, o: Scene) -> ())?,
	eye: { number }, -- camera, as fractions of (w, span, span)
	look: { number }?, -- (x, y, z) it looks at; default the room's middle
	fov: number?,
	noWalls: boolean?,
}

local WHITE = "#f3eee6"
local SKIRT = "#d7ccc8"

-- Floor, the back and left walls with skirting and a window in the left one, the balcony.
local function room(k: any, o: Scene)
	local w, d = o.w, o.d
	k:box("Floor", 0, -0.6, d / 2, w, 0.6, d, o.floor[1], o.floor[2])
	if o.noWalls then
		return
	end
	local back = o.back or o.wall
	k:box("Wall", 0, 0, d + 0.5, w + 2, 12, 1, back[1], back[2])
	k:box("Wall", -w / 2 - 0.5, 0, d / 2, 1, 12, d, o.wall[1], o.wall[2])
	k:box("Skirting", 0, 0, d - 0.05, w, 0.6, 0.12, SKIRT, "SmoothPlastic")
	k:box("Skirting", -w / 2 + 0.05, 0, d / 2, 0.12, 0.6, d - 0.2, SKIRT, "SmoothPlastic")
	-- A window in the left wall, the sky through it.
	local wz, ww = d * 0.32, math.min(9, d * 0.36)
	k:box("WindowFrame", -w / 2 + 0.02, 3, wz, 0.08, 6.6, ww + 0.6, "#37474f", "Metal")
	k:box("WindowSky", -w / 2 + 0.08, 3.3, wz, 0.04, 6, ww, o.sky, "Neon").lamp = true
	k:box("WindowBar", -w / 2 + 0.11, 3.3, wz, 0.04, 6, 0.2, "#37474f", "Metal")
	-- The balcony past the glass, and a low glass rail along its edge.
	local deck = o.deck or 4
	k:box("Balcony", 0, -0.6, -deck / 2, w, 0.6, deck, o.deckColour or "#a1887f", "WoodPlanks")
	k:box("BalconyRail", 0, 0, -deck + 0.15, w, 2.6, 0.12, "#cfe6f2", "Glass").t = 0.6
	k:box("BalconyCap", 0, 2.6, -deck + 0.15, w, 0.14, 0.26, "#eceff1", "Metal")
end

-- A wall picture: a frame and a two-colour print, on the back wall at x.
local function art(k: any, d: number, x: number, y: number, s: number, c1: string, c2: string)
	k:box("ArtFrame", x, y, d - 0.08, s + 0.4, s * 0.75 + 0.4, 0.12, "#3e2723", "Wood")
	k:box("ArtPrint", x, y + 0.2, d - 0.16, s, s * 0.75, 0.04, c1, "SmoothPlastic")
	k:box("ArtPrint2", x + s * 0.18, y + 0.2 + s * 0.12, d - 0.19, s * 0.5, s * 0.36, 0.03, c2, "SmoothPlastic")
end

-- Shelves along the back wall with things on them.
local function shelves(k: any, d: number, x0: number, x1: number, ys: { number }, plants: boolean)
	local cols = { "#ef9a9a", "#90caf9", "#a5d6a7", "#ffe082", "#ce93d8" }
	for j, y in ys do
		k:box("Shelf", (x0 + x1) / 2, y, d - 0.6, x1 - x0, 0.2, 1.1, "#8d6e63", "Wood")
		local n = math.floor((x1 - x0) / 2.2)
		for i = 0, n - 1 do
			local x = x0 + 1.1 + i * 2.2
			if plants and (i + j) % 2 == 0 then
				k:pole("Pot", x, y + 0.2, d - 0.6, 0.7, 0.8, "#d7a86e", "SmoothPlastic")
				k:ball("Leaves", x, y + 1.25, d - 0.6, 1.1, "#66bb6a", "SmoothPlastic")
			else
				k:box("Jar", x, y + 0.2, d - 0.6, 0.6, 0.9 + (i % 2) * 0.3, 0.6, cols[1 + (i + j) % #cols], "Glass")
			end
		end
	end
end

-- Neon tubes along the top of the walls.
local function neonTrim(k: any, w: number, d: number, c1: string, c2: string)
	k:box("NeonTube", 0, 10.6, d - 0.12, w - 1, 0.25, 0.2, c1, "Neon").lamp = true
	k:box("NeonTube", -w / 2 + 0.12, 10.6, d / 2, 0.2, 0.25, d - 1, c2, "Neon").lamp = true
	k:box("NeonTube", 0, 0.3, d - 0.12, w - 1, 0.18, 0.18, c2, "Neon").lamp = true
end

-- The Sky Villa's indoor pool (as shared/HomeRooms draws it in the real villa).
local function pool(k: any, x0: number, x1: number, z0: number, z1: number)
	local wall = 1
	k:span("PoolDeck", x0 - 1, x1 + 1, 0, z0 - 1, z1 + 1, 0.12, "#e0d6cc", "Marble")
	for _, s in { { x0, x1, z0, z0 + wall }, { x0, x1, z1 - wall, z1 }, { x0, x0 + wall, z0, z1 }, { x1 - wall, x1, z0, z1 } } do
		k:span("PoolWall", s[1], s[2], 0, s[3], s[4], 1.6, "#f5f5f5", "Marble")
	end
	local i0, i1, j0, j1 = x0 + wall, x1 - wall, z0 + wall, z1 - wall
	k:span("PoolTiles", i0, i1, 0.12, j0, j1, 0.06, "#4fc3f7", "SmoothPlastic")
	for n = 1, 3 do
		local z = j0 + n * (j1 - j0) / 4
		k:span("PoolLane", i0 + 1, i1 - 1, 0.19, z - 0.12, z + 0.12, 0.02, "#0277bd", "SmoothPlastic")
	end
	local water = k:span("PoolWater", i0, i1, 0.2, j0, j1, 1.25, "#29b6f6", "Glass")
	water.t = 0.35
	local glow = k:span("PoolGlow", i0 + 0.5, i1 - 0.5, 0.21, j0 + 0.5, j1 - 0.5, 0.05, "#80deea", "Neon")
	glow.lamp = true
	for n = 0, 2 do
		k:span("PoolStep", i0, i0 + 3 - n, 0.2, j0, j1, 0.4 * (n + 1), "#e0f7fa", "Marble")
	end
	for _, z in { (j0 + j1) / 2 - 1, (j0 + j1) / 2 + 1 } do
		k:pole("LadderRail", i1 - 0.4, 0.2, z, 2.6, 0.15, "#cfd8dc", "Metal")
	end
	for n, c in { "#ffffff", "#ffcc80", "#80cbc4" } do
		k:rod("Towel", x1 - 2.5, 1.85, z0 + 0.5 + n * 0.55, 1.6, 0.5, c, "SmoothPlastic")
	end
end

-- The Crown Suite's car lift: steel deck, hazard edges, guide rails, glass, a real car on it
-- (client/HomeShowCar dresses the ShowCarSpot).
local function carLift(k: any, x: number, z: number)
	local lw, ld = 8, 15
	k:span("LiftPit", x - lw / 2 - 0.4, x + lw / 2 + 0.4, 0, z - ld / 2 - 0.4, z + ld / 2 + 0.4, 0.1, "#212121", "Metal")
	k:span("LiftDeck", x - lw / 2, x + lw / 2, 0.1, z - ld / 2, z + ld / 2, 0.45, "#90a4ae", "DiamondPlate")
	for n = 0, 7 do
		local v = z - ld / 2 + (n + 0.5) * ld / 8
		for _, e in { -1, 1 } do
			k:span("LiftHazard", x + e * (lw / 2 - 0.35) - 0.3, x + e * (lw / 2 - 0.35) + 0.3, 0.56, v - ld / 16, v + ld / 16, 0.03, if n % 2 == 0 then "#fdd835" else "#212121", "SmoothPlastic")
		end
	end
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local u, v = x + c[1] * (lw / 2 + 0.2), z + c[2] * (ld / 2 + 0.2)
		k:span("LiftRail", u - 0.3, u + 0.3, 0, v - 0.3, v + 0.3, 11, "#455a64", "Metal")
	end
	k:span("LiftBeacon", x - 1, x + 1, 11, z + ld / 2 - 0.3, z + ld / 2 + 0.3, 0.3, "#ffb300", "Neon").lamp = true
	k:box("ShowCarSpot", x, 0.65, z, 5, 0.1, 13, "#ffffff").t = 1
end

-- A helipad on the terrace: a dark disc, a yellow ring, a white H, landing lights.
local function helipad(k: any, x: number, z: number, r: number)
	k:pole("Helipad", x, 0, z, 0.15, r * 2, "#37474f", "Concrete")
	k:pole("HeliRing", x, 0.15, z, 0.03, r * 2 - 1.2, "#fdd835", "SmoothPlastic")
	k:pole("HeliInner", x, 0.17, z, 0.03, r * 2 - 2.4, "#37474f", "Concrete")
	k:box("HeliH", x - 2, 0.2, z, 0.9, 0.04, 5.5, "#fafafa", "SmoothPlastic")
	k:box("HeliH", x + 2, 0.2, z, 0.9, 0.04, 5.5, "#fafafa", "SmoothPlastic")
	k:box("HeliH", x, 0.2, z, 3.1, 0.04, 0.9, "#fafafa", "SmoothPlastic")
	for n = 0, 7 do
		local a = n * math.pi / 4
		k:ball("HeliLamp", x + math.cos(a) * (r - 0.3), 0.3, z + math.sin(a) * (r - 0.3), 0.5, "#69f0ae", "Neon").lamp = true
	end
end

-- One storey of the townhouse cut open from the front: floor, walls, and what's in it.
local function storey(k: any, y: number, w: number, d: number, floor: string, paint: string)
	k:box("Floor", 0, y - 0.8, d / 2, w, 0.8, d, floor, "WoodPlanks")
	k:box("Wall", 0, y, d + 0.5, w, 10, 1, paint, "SmoothPlastic")
	k:box("Skirting", 0, y, d - 0.05, w, 0.5, 0.12, SKIRT, "SmoothPlastic")
	k:box("Cornice", 0, y + 9.5, d - 0.05, w, 0.5, 0.15, "#efebe9", "SmoothPlastic")
end

-- One piece of furniture at (x, y, z), turned r quarter turns, in paint c.
local function place(list: { any }, id: string, x: number, y: number, z: number, r: number, c: number?)
	local it = Homes.item(id)
	if not it then
		return
	end
	local l = {}
	HomeFurniture.draw(HomeRooms.kit(l, x, z, r * math.pi / 2, 1), it, if it.tint then Homes.PAINT[c or 1] else nil)
	for _, piece in l do
		piece.y += y
		table.insert(list, piece)
	end
end

local SCENES: { [string]: Scene } = {
	-- The starter: a cosy loft over the shops, morning.
	loft = {
		w = 26, d = 20, sky = "#9cc8ef", ambient = "#b8b8c8", light = "#fff2dc",
		floor = { "#d7b98e", "WoodPlanks" }, wall = { WHITE }, back = { "#90caf9" },
		items = {
			{ "double-bed", 7, 14, 0, 11 }, { "nightstand", 12, 17, 0 }, { "sofa", -4, 7, 1, 2 },
			{ "rug", -8, 8, 1, 10 }, { "tv-unit", -12, 8, 3 }, { "beanbag", -8, 3, 0, 5 },
			{ "floor-lamp", 1, 12, 0, 1 }, { "plant", 11.5, 2.5, 0 },
		},
		extra = function(k, o)
			art(k, o.d, -5, 5, 4, "#ffcc80", "#ef5350")
			art(k, o.d, 1, 5.5, 3, "#a5d6a7", "#42a5f5")
		end,
		eye = { 0.45, 1.05, -0.85 },
	},
	-- Over a cafe: sage walls, plants on shelves, a breakfast bar and coffee, golden hour.
	cafe = {
		w = 24, d = 20, sky = "#ffcf99", ambient = "#c9b8a8", light = "#ffe0b2",
		floor = { "#c8a27a", "WoodPlanks" }, wall = { "#dfe9d6" }, back = { "#a5c79a" },
		items = {
			{ "breakfast-bar", -3, 13, 0 }, { "bar-stool", -5, 10.5, 0, 6 }, { "bar-stool", -1, 10.5, 0, 6 },
			{ "coffee-machine", -9, 18.5, 0 }, { "palm", 9.5, 17, 0 }, { "armchair", 6, 6, 3, 5 },
			{ "paper-lantern", 2.5, 4, 0, 4 }, { "arc-lamp", 9, 9, 3 }, { "round-rug", 5, 7, 0, 13 },
			{ "plant", -10, 3, 0 },
		},
		extra = function(k, o)
			shelves(k, o.d, -11, 3, { 5.5, 8 }, true)
		end,
		eye = { 0.45, 1.05, -0.85 },
	},
	-- Over a market: brick and steel, concrete floor, overcast light.
	market = {
		w = 26, d = 22, sky = "#b7cbdb", ambient = "#b0b4bc", light = "#f5f5f5",
		floor = { "#9e9e9e", "Concrete" }, wall = { "#b7553a", "Brick" }, back = { "#b7553a", "Brick" },
		items = {
			{ "sofa", -2, 9, 0, 6 }, { "rug", -2, 6, 0, 3 }, { "coffee-table", -2, 5, 0 },
			{ "tripod-lamp", -8, 10, 0 }, { "trophy-case", 7, 20.5, 0 }, { "vanity", -7, 20.5, 0 },
			{ "double-bed", 8, 13, 0, 9 }, { "plant", 11.5, 3, 0 },
		},
		extra = function(k, o)
			-- Steel columns and an I-beam along the top of the brick.
			for _, x in { -o.w / 2 + 0.6, 0, o.w / 2 - 0.6 } do
				k:box("Column", x, 0, o.d - 0.6, 0.8, 12, 0.8, "#37474f", "Metal")
			end
			k:box("Beam", 0, 11, o.d - 0.6, o.w, 1, 1, "#37474f", "Metal")
			k:box("Beam", -o.w / 2 + 0.6, 11, o.d / 2, 1, 1, o.d, "#37474f", "Metal")
			for _, x in { -6, 6 } do
				k:pole("PendantCord", x, 9, 12, 3, 0.08, "#212121")
				k:pole("PendantShade", x, 8.2, 12, 0.9, 1.6, "#ffb300", "Metal")
			end
		end,
		eye = { 0.45, 1.05, -0.85 },
	},
	-- Over a neon shop: night, purple walls, neon tubes, arcade machines and a gaming corner.
	neon = {
		w = 24, d = 20, sky = "#24164a", ambient = "#8a7ab8", light = "#d1b3ff",
		floor = { "#41365a", "WoodPlanks" }, wall = { "#4a3a6a" }, back = { "#2e2346" }, deckColour = "#4a3b5c",
		items = {
			{ "arcade-machine", -9, 18, 0 }, { "arcade-machine", -5.5, 18, 0 }, { "neon-sign", 3, 19.3, 0, 7 },
			{ "wine-fridge", 9.5, 18.5, 0 }, { "gaming-chair", 4, 8, 0, 8 }, { "game-console", 4, 11, 2 },
			{ "beanbag", -6, 7, 0, 7 }, { "lava-lamp", -10, 3, 0, 7 }, { "rug", -1, 8, 0, 8 },
		},
		extra = function(k, o)
			neonTrim(k, o.w, o.d, "#ff4fd8", "#00e5ff")
		end,
		eye = { 0.45, 1.05, -0.85 },
	},
	-- High in a tower: three rooms (bedroom, living room, kitchen), a big balcony, blue sky.
	apartment = {
		w = 40, d = 26, sky = "#8ec5f2", ambient = "#b8bccb", light = "#fff6e5",
		floor = { "#e3c9a0", "WoodPlanks" }, wall = { WHITE }, back = { "#cfd8dc" }, deck = 8,
		items = {
			{ "king-bed", -13, 15, 0, 12 }, { "nightstand", -18, 19, 0 }, { "wardrobe", -13, 24.5, 0 },
			{ "corner-sofa", 2, 10, 0, 3 }, { "rug", 2, 7, 0, 10 }, { "media-wall", 2, 24.5, 0 },
			{ "island", 14, 15, 0 }, { "aquarium", 14, 24.5, 0 }, { "armchair", -4, 3, 0, 5 },
			{ "plant", 18.5, 3, 0 }, { "armchair", -12, -4, 0, 2 }, { "armchair", 12, -4, 0, 2 },
		},
		extra = function(k, o)
			-- The bedroom's wall (with its doorway) and the kitchen's half wall.
			k:span("RoomWall", -6.8, -6.2, 0, 8, o.d, 12, WHITE)
			k:span("RoomWall", 7.2, 7.8, 0, 14, o.d, 4, WHITE)
		end,
		eye = { 0.4, 0.95, -0.8 },
	},
	-- Over a boutique, two floors: stairs up to the canopy bed on a gallery over the living room.
	duplex = {
		w = 30, d = 22, sky = "#f8bbd0", ambient = "#c8b8c4", light = "#fff0f4",
		floor = { "#d7c4b0", "WoodPlanks" }, wall = { "#fce4ec" }, back = { "#f48fb1" },
		items = {
			{ "sofa", -4, 6, 0, 3 }, { "rug", -4, 4, 0, 13 }, { "fireplace", 9, 21, 0 },
			{ "pool-table", 6, 8, 0 }, { "dj-booth", -9, 10.5, 0 }, { "plant", 13, 3, 0 },
		},
		extra = function(k, o)
			-- The gallery: a floor over the back half at the second storey, glass rail, the bed.
			local y, z0 = 12, 13
			k:span("Gallery", -o.w / 2, 2, y - 0.8, z0, o.d, 0.8, "#d7c4b0", "WoodPlanks")
			k:span("GalleryRail", -o.w / 2, 2, y, z0, z0 + 0.15, 2.8, "#cfe6f2", "Glass").t = 0.55
			k:span("GalleryCap", -o.w / 2, 2, y + 2.8, z0 - 0.05, z0 + 0.2, 0.15, "#c9a227", "Metal")
			k:span("Wall", -o.w / 2 - 1, o.w / 2 + 1, 12, o.d, o.d + 1, 11, "#f48fb1")
			k:span("Wall", -o.w / 2 - 1, -o.w / 2, 12, 0, o.d, 11, "#fce4ec")
			-- Stairs up the left wall to it.
			for n = 0, 11 do
				k:span("Stair", -o.w / 2, -o.w / 2 + 3.5, n, z0 - 12 + n, z0 - 11 + n, 1, "#8d6e63", "Wood")
			end
			place(k.out, "canopy-bed", -7, y, 18, 0, 12)
		end,
		eye = { 0.5, 1.0, -1.0 },
		look = { -1, 5, 10 },
	},
	-- Old Town: three floors cut open from the front, brick outside, a study at the top.
	townhouse = {
		w = 26, d = 18, sky = "#c5e1a5", ambient = "#bcbcbc", light = "#fff3e0",
		floor = { "#8d6e63", "WoodPlanks" }, wall = { "#f3e5d0" }, noWalls = true,
		items = {},
		extra = function(k, o)
			local w, d = o.w, o.d
			-- The brick house round the cut: sides, roof, the front step.
			for _, e in { -1, 1 } do
				k:box("Brick", e * (w / 2 + 0.75), -1, d / 2, 1.5, 33, d + 1, "#a0522d", "Brick")
			end
			k:box("Roof", 0, 32, d / 2, w + 3, 1.2, d + 2, "#5d4037", "Slate")
			k:box("Chimney", w / 2 - 3, 32, d - 3, 2.5, 4, 2.5, "#8d4a2b", "Brick")
			k:box("Ground", 0, -1.6, d / 2 - 3, w + 10, 0.8, d + 10, "#9e9e9e", "Cobblestone")
			local rooms = {
				{ y = 0, floor = "#8d6e63", paint = "#f3e5d0", items = { { "dining-table", -5, 9, 0 }, { "dining-chair", -9.5, 9, 3, 4 }, { "dining-chair", -0.5, 9, 1, 4 }, { "counter", 7, 16, 0 }, { "fridge", 11, 16, 0 } } },
				{ y = 11, floor = "#a1887f", paint = "#c8e6c9", items = { { "sofa", -2, 6, 0, 2 }, { "rug", -2, 9, 0, 10 }, { "fireplace", -2, 16.8, 0 }, { "armchair", 8, 9, 3, 5 }, { "floor-lamp", 10, 14, 0, 1 } } },
				{ y = 22, floor = "#6d4c41", paint = "#ffe0b2", items = { { "bookcase", -9, 16.8, 0 }, { "bookcase", -3.5, 16.8, 0 }, { "desk", 6, 12, 0 }, { "gaming-chair", 6, 9.5, 0, 9 }, { "globe-lamp", 10.5, 15, 0 } } },
			}
			for _, rm in rooms do
				storey(k, rm.y, w, d, rm.floor, rm.paint)
				for _, p in rm.items do
					place(k.out, p[1], p[2], rm.y, p[3], p[4], p[5])
				end
			end
		end,
		eye = { 0.22, 0.6, -2.0 },
		look = { 0, 15, 9 },
		fov = 40,
	},
	-- Top floor at sunset: marble, a bar and piano inside, the hot tub on the roof terrace.
	penthouse = {
		w = 46, d = 26, sky = "#ffab7a", ambient = "#d1a99a", light = "#ffd0a8",
		floor = { "#e8e0d8", "Marble" }, wall = { "#f6efe6" }, back = { "#5d4037", "Wood" }, deck = 12, deckColour = "#bcaaa4",
		items = {
			{ "hot-tub", 12, -6, 0 }, { "corner-sofa", -10, 10, 0, 3 }, { "rug", -10, 8, 0, 13 },
			{ "home-bar", 10, 23.5, 0 }, { "piano", 14, 12, 0 }, { "statue", -20, 22, 0 },
			{ "arc-lamp", -3, 13, 3 }, { "palm", 21, 23, 0 }, { "armchair", -14, -5, 0, 2 }, { "armchair", -8, -5, 0, 2 },
		},
		eye = { 0.35, 0.95, -0.95 },
		look = { 0, 0, 7 },
	},
	-- The Sky Villa: an indoor pool in the middle of the floor, bright and blue.
	villa = {
		w = 46, d = 28, sky = "#7fd6ff", ambient = "#b8c8d4", light = "#ffffff",
		floor = { "#f0ebe4", "Marble" }, wall = { "#ffffff" }, back = { "#b2dfdb" }, deck = 10, deckColour = "#d7ccc8",
		items = {
			{ "cinema-seats", -14, 22, 0, 3 }, { "sculpture", 20, 23, 0 }, { "koi-pond", -15, 7, 0 },
			{ "palm", -21, 25, 0 }, { "palm", 21, 3, 0 }, { "armchair", 4, -5, 0, 13 }, { "armchair", 9, -5, 0, 13 },
		},
		extra = function(k, o)
			pool(k, -2, 18, 6, 20)
		end,
		eye = { 0.35, 0.95, -0.95 },
		look = { 2, 0, 10 },
	},
	-- The Crown Suite at night: dark marble and gold, the car lift, a throne, the helipad outside.
	crown = {
		w = 46, d = 28, sky = "#141a33", ambient = "#6a6f8a", light = "#ffe9b0",
		floor = { "#263238", "Marble" }, wall = { "#2c2f3a" }, back = { "#1c1f29" }, deck = 16, deckColour = "#455a64",
		items = {
			{ "throne", -14, 18, 0, 7 }, { "trophy-wall", -12, 27, 0 }, { "fountain", 15, 18, 0 },
			{ "rug", -14, 14, 0, 7 },
		},
		extra = function(k, o)
			carLift(k, 1, 13)
			helipad(k, 9, -8, 7)
			k:box("GoldTrim", 0, 11.2, o.d - 0.05, o.w, 0.3, 0.1, "#d4a72c", "Neon").lamp = true
			k:box("GoldTrim", 0, 0.1, o.d - 0.05, o.w, 0.25, 0.1, "#d4a72c", "Metal")
		end,
		eye = { 0.35, 0.95, -0.95 },
		look = { 0, 0, 7 },
	},
}
HomePics.SCENES = SCENES

-- A tier's card picture: its own little room set (SCENES), cut open, no ceiling. zoom < 1 draws
-- it closer (a short, wide picture).
function HomePics.flat(parent: GuiObject, tier: string, zoom: number?): ViewportFrame
	local o = SCENES[tier] or SCENES.loft
	local vp = viewport(parent, o.sky)
	vp.Ambient = Color3.fromHex(o.ambient)
	vp.LightColor = Color3.fromHex(o.light)
	local list = {}
	local k = HomeRooms.kit(list, 0, 0, 0, 3)
	room(k, o)
	if o.extra then
		o.extra(k, o)
	end
	for _, p in o.items do
		place(list, p[1], p[2], 0, p[3], p[4], p[5])
	end
	local span = math.max(o.w, o.d)
	local look = o.look or { 0, 0, o.d * 0.45 }
	put(vp, list, Vector3.new(o.w * o.eye[1], span * o.eye[2], span * o.eye[3]), Vector3.new(look[1], look[2], look[3]), (o.fov or 40) * (zoom or 1))
	return vp
end

-- A crew's headquarters as it stands, in its colour (the HEADQUARTERS page's picture): from just inside
-- the door, its own rooms, without the small trimmings nobody would see.
-- parked: the show cars' looks, in their spaces' order.
function HomePics.headquarters(parent: GuiObject, look: any, parked: { any }?): ViewportFrame
	local Row = require(Shared:WaitForChild("CrewRow")) :: any
	local vp = viewport(parent, "#2a2530")
	vp.Ambient = Color3.fromHex("#a9a3ad")
	vp.LightColor = Color3.fromHex("#ffe9c8")
	vp.LightDirection = Vector3.new(-0.3, -1, 0.5)
	local list = {}
	for _, p in Row.room(look) do
		if p.tier ~= "fine" and not p.face then
			table.insert(list, p)
		end
	end
	-- (Further in once there's more at the back to see.)
	local z = if look.level >= 2 then 24 else 5
	put(vp, list, Vector3.new(0, 13, z), Vector3.new(0, 9.5, z + 55), 48)
	local Thumb = require(script.Parent:WaitForChild("Thumb")) :: any
	for n, c in parked or {} do
		local s = Row.space(n)
		if type(c) ~= "table" or n > 10 then
			continue
		end
		local ok, car = pcall(Thumb.carModel, c.model, { color = c.color, finish = c.finish, stripe = c.stripe }, c.hat, c.mods, c.skin, c.modSkin)
		if ok and car then
			car:PivotTo(CFrame.identity)
			car:ScaleTo(0.8)
			local box, size = car:GetBoundingBox()
			car:PivotTo(CFrame.new(s.x, Row.G + size.Y / 2, s.z) * CFrame.Angles(0, -s.side * math.pi / 2, 0) * CFrame.new(box.Position):Inverse())
			car.Parent = vp
		end
	end
	return vp
end

-- A piece off the wall, by itself and square on, filling its box: a prize card's.
function HomePics.hung(parent: GuiObject, id: string): ViewportFrame?
	local it = Homes.item(id)
	if not it then
		return nil
	end
	local vp = viewport(parent, "#e3ecf7")
	vp.BackgroundTransparency = 1
	local list = {}
	HomeFurniture.draw(HomeRooms.kit(list, 0, 0, 0, 1), it, nil)
	local low, high = math.huge, -math.huge
	for _, p in list do
		low, high = math.min(low, p.y - p.h / 2), math.max(high, p.y + p.h / 2)
	end
	local mid = (low + high) / 2
	local far = math.max(high - low, it.w) * 1.25
	put(vp, list, Vector3.new(far * 0.28, mid + far * 0.12, -far), Vector3.new(0, mid, 0), 40)
	return vp
end

-- A piece of furniture by itself, from a little over its front.
local function still(parent: GuiObject, it: any, sketch: (k: any) -> ()): ViewportFrame
	local vp = viewport(parent, "#e3ecf7")
	vp.BackgroundTransparency = 1
	local list = {}
	sketch(HomeRooms.kit(list, 0, 0, 0, 1))
	local top = 1
	for _, p in list do
		top = math.max(top, p.y + p.h / 2)
	end
	local size = math.max(it.w, it.d, top)
	put(vp, list, Vector3.new(size * 0.9, top * 0.6 + size * 0.75, -size * 1.35), Vector3.new(0, top * 0.4, 0), 40)
	return vp
end

-- One piece of furniture, turned a little towards you. colour: its paint (nil: its own).
function HomePics.item(parent: GuiObject, id: string, colour: string?): ViewportFrame?
	local it = Homes.item(id)
	if not it then
		return nil
	end
	if it.wall then
		return HomePics.hung(parent, id)
	end
	return still(parent, it, function(k: any)
		HomeFurniture.draw(k, it, colour or (if it.tint then Homes.PAINT[11] else nil))
	end)
end

-- A piece for a crew's headquarters (shared/CrewDecor): the crew's own ones in its colours.
function HomePics.crewItem(parent: GuiObject, id: string, look: any): ViewportFrame?
	local Decor = require(Shared:WaitForChild("CrewDecor")) :: any
	local it = Decor.item(id)
	return if it
		then still(parent, it, function(k: any)
			Decor.sketch(k, it, if it.tint then Homes.PAINT[11] else nil, look)
		end)
		else nil
end

return HomePics
